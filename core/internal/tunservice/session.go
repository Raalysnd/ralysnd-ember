package tunservice

import (
	"context"
	"errors"
	"io"
	"net"
	"net/netip"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"github.com/armanlife/firefox-vpn-client/core/internal/egress"
	"github.com/armanlife/firefox-vpn-client/core/internal/logx"
	"github.com/armanlife/firefox-vpn-client/core/internal/tun"
	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
	"github.com/armanlife/firefox-vpn-client/core/internal/tunstack"
)

// session is one core's TUN: the adapter, then its routes and stack and
// the DNS filters.
type session struct {
	owner   *tunapi.Conn
	server  *Server
	dev     device
	filters io.Closer
	dns     *tun.FakeDNS
	dial    tun.Dialer
	// associate opens a UDP association with the core, for the UDP it takes:
	// udpPorts.
	associate tun.UDPDialer
	udpPorts  atomic.Pointer[[]tunapi.PortRange]
	// protocol is the protocol version the core speaks.
	protocol int
	// trusted pass the DNS filters: the service, the core, and (in skip
	// mode) each skipped program whose path the client named.
	trusted []string
	// self and client are the always-trusted paths, kept so a programs
	// update can rebuild trusted and refresh the filters mid-session.
	self, client string
	// mu serializes route, close, and filter refresh: a close racing a
	// route waits for it and then removes what route installed, so DNS
	// filters can never be installed after close looked (the leak that
	// left Wi-Fi dead until the app reopened). state: 0 open, 1 routed,
	// 2 closed. devClosed/filtersClosed make close repeatable for a
	// placeholder closed before its device existed.
	mu            sync.Mutex
	// closeMu serializes close() itself: a background retry and
	// an explicit retry (open/Close) must not close the device
	// or filters concurrently.
	closeMu       sync.Mutex
	state         int
	devClosed     bool
	filtersClosed bool
	// pendingFilterCloses are superseded filter sets whose Close
	// failed at refresh time (REPAIR 2092, B-L2). They stay
	// referenced here — including any since-removed skipped
	// program's DNS-egress permit — and close() retries them;
	// closeComplete is false while any remain, so the server's
	// pending-close retry keeps the session reachable instead
	// of leaking the old dynamic-session filters until the
	// service process ends.
	pendingFilterCloses []io.Closer
	egressGen     uint64
	// programs skip the VPN (programs.go); owners keeps UDP ports' ones.
	programs atomic.Pointer[programSet]
	owners   owners
	// live: the core was told the TUN is routed, so it reads what comes
	// unasked; told holds the programs whose refused UDP it was told of.
	live   atomic.Bool
	toldMu sync.Mutex
	told   map[string]bool
	// noIPv6: the adapter has no IPv6 (the computer turned it off), so the
	// filters block IPv6 outside it.
	noIPv6 bool
	name   string
	index  uint32
	luid   uint64
	ctx    context.Context
	cancel context.CancelFunc
}

// dialTimeout bounds a connection through the core, which may first wake
// and connect to Mozilla.
const dialTimeout = 30 * time.Second

// dnsIdle ends a DNS-over-TCP connection that long after it opened.
const dnsIdle = 10 * time.Second

// adapterCheck is how often the adapter is looked for while the TUN runs.
var adapterCheck = 2 * time.Second

// The service's own sockets for the programs that skip the VPN leave
// outside the adapter, as the core's do; replaced in tests.
var (
	setEgress   = egress.SetTun
	clearEgress = egress.ClearTunIf
	// dialDirect connects a program that skips the VPN directly, a name
	// through the physical network's DNS.
	dialDirect tun.Dialer = func(ctx context.Context, target string) (net.Conn, error) {
		return egress.ClientDialer(0).DialContext(ctx, "tcp", target)
	}
)

// Errors that refuse a flow; they are only logged.
var (
	errFilterAddress = errors.New("an address of the filtering DNS")
	errForgotten     = errors.New("a fake address the DNS no longer knows")
)

// newSession opens the adapter for the core client, speaking protocol,
// whose open message m names its SOCKS5 server and the programs that skip
// the VPN.
func newSession(s *Server, owner *tunapi.Conn, client string, protocol int, m tunapi.Message) (*session, error) {
	dial, err := tun.SOCKS5Dialer(m.Proxy, m.Username, m.Password)
	if err != nil {
		return nil, err
	}
	ctx, cancel := context.WithCancel(context.Background())
	sess := &session{
		owner:  owner,
		server: s,
		dns:    tun.NewDesktopFakeDNS(),
		dial:   dial,
		associate: func(ctx context.Context) (*tun.UDPAssociation, error) {
			return tun.SOCKS5Associate(ctx, m.Proxy, m.Username, m.Password)
		},
		protocol: protocol,
		trusted:  []string{s.cfg.Self, client},
		self:     s.cfg.Self,
		client:   client,
		ctx:      ctx,
		cancel:   cancel,
	}
	// A program that skips the VPN also skips its DNS handling: it
	// resolves names itself, outside the TUN, with plain DNS. Trust
	// its path past the DNS filters, or that DNS is blocked/hijacked
	// and a skipped engine core (xray.exe resolving its upstreams)
	// never connects. Only mode is the opposite: listed programs use
	// the VPN, so their DNS stays filtered like everyone else's.
	if m.ProgramsMode == "" || m.ProgramsMode == tunapi.ProgramsSkip {
		for _, p := range m.Programs {
			if p.Path != "" {
				sess.trusted = append(sess.trusted, p.Path)
			}
		}
	}
	sess.setPrograms(m.Programs, m.ProgramsMode)
	sess.setUDPPorts(m.UDPPorts)
	cfg := tunstack.Config{
		Name:  AdapterName,
		Inet4: adapterV4,
		Inet6: adapterV6,
		MTU:   uint32(sessionMTU(m.MTU)),
		Handler: tunstack.Handler{
			DNS:     sess.dns.Answer,
			TCP:     func(f *tunstack.Flow) { sess.forward(f.Source, f.Destination, f.Accept, f.Refuse) },
			TakeUDP: sess.takeUDP,
			UDP:     sess.relayUDP,
		},
	}
	dev, err := s.openDevice(cfg)
	if err != nil && ipv6DisabledError(err) {
		// IPv6 may be turned off on the computer (DisabledComponents), and
		// the adapter then gets no IPv6 address. Only an error that
		// plausibly says so retries without IPv6; anything else is
		// reported as itself instead of masked by a second failure.
		logx.Warn("opening the TUN adapter with IPv6 failed; opening it without, with IPv6 blocked err=%s", logx.Err(err))
		cfg.Inet6 = netip.Prefix{}
		cfg.BlockIPv6 = true
		sess.noIPv6 = true
		dev, err = s.openDevice(cfg)
	}
	if err != nil {
		cancel()
		return nil, err
	}
	sess.dev = dev
	if sess.name, sess.index, sess.luid, err = dev.Interface(); err != nil {
		_ = dev.Close()
		cancel()
		return nil, err
	}
	sess.egressGen = setEgress(sess.index, sess.luid)
	return sess, nil
}

func (s *session) iface() (string, uint32, uint64) { return s.name, s.index, s.luid }

// route starts the DNS filters first (fail-closed: DNS is blocked or
// hijacked before any route can carry it out), then the stack and the
// routes, and watches the adapter. A second route on a routed session is
// a no-op success, never a reason to tear the healthy TUN down; route
// after close is an error. mu is held throughout, so a concurrent close
// runs strictly after and removes everything installed here.
func (s *session) route() error {
	s.mu.Lock()
	defer s.mu.Unlock()
	switch s.state {
	case 1:
		return nil
	case 2:
		return errors.New("the TUN session is closed")
	}
	filters, err := s.server.startFilters(s.index, s.luid, s.trusted, s.noIPv6)
	if err != nil {
		return err
	}
	s.filters, s.filtersClosed = filters, false
	if err := s.dev.Start(); err != nil {
		if closeWithRetry("removing the DNS filters", filters.Close) {
			s.filters, s.filtersClosed = nil, true
		} else {
			// Kept, so close() retries the removal instead of
			// leaking the filters.
			s.filters, s.filtersClosed = filters, false
		}
		return err
	}
	s.state = 1
	go s.watch()
	return nil
}

// refreshFiltersLocked replaces the DNS filters with ones trusting the
// current program list. The new filters start before the old close, so
// there is no unfiltered window. REPAIR 2092 (B-L2): the start is
// retried before giving up (a transient BFE failure used to leave the
// stale-trusted set — a removed program's permit included — in place
// on a log line alone), and a failed close of the old set is retried
// and then kept in pendingFilterCloses for close() to retry, never
// dropped. Caller holds mu; routed only.
func (s *session) refreshFiltersLocked() {
	if s.state != 1 {
		return
	}
	// An earlier refresh may have left a superseded set unclosed;
	// try again now that the filter engine is being touched anyway.
	s.retryPendingFilterClosesLocked()
	var filters io.Closer
	var err error
	for attempt := range closeAttempts {
		if filters, err = s.server.startFilters(s.index, s.luid, s.trusted, s.noIPv6); err == nil {
			break
		}
		if attempt+1 < closeAttempts {
			time.Sleep(closeRetryWait)
		}
	}
	if err != nil {
		logx.Error("refreshing the DNS filters failed after %d attempts; the previous filters stay err=%s", closeAttempts, logx.Err(err))
		return
	}
	old := s.filters
	s.filters, s.filtersClosed = filters, false
	if old != nil && !closeWithRetry("removing the superseded DNS filters", old.Close) {
		s.pendingFilterCloses = append(s.pendingFilterCloses, old)
	}
}

// retryPendingFilterClosesLocked retries closing superseded filter
// sets kept by refreshFiltersLocked, dropping the ones that now
// close. Caller holds mu.
func (s *session) retryPendingFilterClosesLocked() {
	if len(s.pendingFilterCloses) == 0 {
		return
	}
	kept := s.pendingFilterCloses[:0]
	for _, pending := range s.pendingFilterCloses {
		if err := pending.Close(); err != nil {
			kept = append(kept, pending)
		}
	}
	s.pendingFilterCloses = kept
}

// watch ends the session when the adapter goes away (disabled in the
// network settings, or removed), so the core can tell the user.
func (s *session) watch() {
	t := time.NewTicker(adapterCheck)
	defer t.Stop()
	for {
		select {
		case <-s.ctx.Done():
			return
		case <-t.C:
			if !s.server.adapterUp(s.index) {
				s.server.lost(s)
				return
			}
		}
	}
}

// closeAttempts bounds the retries of a failing adapter or
// filter close (REPAIR 2091, Low): a transient close error —
// a driver still releasing the adapter, BFE momentarily busy —
// used to be logged once and forgotten, leaving routes or WFP
// filters behind. Each close is retried a few times; a close
// that still fails keeps its flag clear, so a later close()
// (the server's teardown calls it again) retries instead of
// believing the cleanup happened.
const closeAttempts = 3

var closeRetryWait = 200 * time.Millisecond

func closeWithRetry(what string, closeFn func() error) bool {
	var err error
	for attempt := range closeAttempts {
		if err = closeFn(); err == nil {
			return true
		}
		if attempt+1 < closeAttempts {
			time.Sleep(closeRetryWait)
		}
	}
	logx.Warn("%s failed after %d attempts err=%s", what, closeAttempts, logx.Err(err))
	return false
}

// close removes the routes and the adapter first, then the filters, so
// DNS never leaves while the adapter still carries the traffic. It is
// repeatable: a placeholder closed before its device existed does not
// consume the cleanup of the real session.
func (s *session) close() {
	s.closeMu.Lock()
	defer s.closeMu.Unlock()
	s.mu.Lock()
	s.state = 2
	dev, filters := s.dev, s.filters
	closeDev := dev != nil && !s.devClosed
	closeFilters := filters != nil && !s.filtersClosed
	gen := s.egressGen
	s.mu.Unlock()
	if s.cancel != nil {
		s.cancel()
	}
	if closeDev {
		if closeWithRetry("closing the TUN adapter", dev.Close) {
			s.mu.Lock()
			s.devClosed = true
			s.mu.Unlock()
			clearEgress(gen)
			logx.Info("TUN stopped")
		}
	}
	if closeFilters {
		if closeWithRetry("removing the DNS filters", filters.Close) {
			s.mu.Lock()
			s.filtersClosed = true
			s.mu.Unlock()
		}
	}
	// REPAIR 2092 (B-L2): superseded filter sets whose close
	// failed at refresh time are retried here, with the same
	// retry bound; any that still fail stay pending, so
	// closeComplete stays false and the server keeps retrying
	// instead of leaking their permits.
	s.mu.Lock()
	pending := s.pendingFilterCloses
	s.pendingFilterCloses = nil
	s.mu.Unlock()
	var kept []io.Closer
	for _, old := range pending {
		if !closeWithRetry("removing the superseded DNS filters", old.Close) {
			kept = append(kept, old)
		}
	}
	if len(kept) > 0 {
		s.mu.Lock()
		s.pendingFilterCloses = append(s.pendingFilterCloses, kept...)
		s.mu.Unlock()
	}
}

// closeComplete reports whether everything close() had to remove
// is gone. A session that is not complete must stay reachable
// (Server.retireSession keeps the reference and retries): dropping
// it would strand the adapter or the DNS filters with nobody left
// to remove them.
func (s *session) closeComplete() bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	return (s.dev == nil || s.devClosed) && (s.filters == nil || s.filtersClosed) &&
		len(s.pendingFilterCloses) == 0
}

// forward carries an app's connection from src to dst: DNS over TCP is
// answered here; a connection to a fake address goes to its name (to a
// real address, to that address), through the core, or directly when its
// program skips the VPN; the app's handshake completes only once that
// connected, so a failure resets it at once.
func (s *session) forward(src, dst netip.AddrPort, accept func() (net.Conn, error), refuse func(error)) {
	if dst.Port() == 53 {
		conn, err := accept()
		if err != nil {
			return
		}
		defer conn.Close()
		_ = conn.SetDeadline(time.Now().Add(dnsIdle))
		_ = s.dns.ServeStream(conn)
		return
	}
	if isFilterAddress(dst.Addr()) {
		// A filtering DNS's answer that an app kept from before the TUN
		// leads nowhere: refused, so the app asks the DNS again.
		refuse(errFilterAddress)
		return
	}
	target, ok := s.dns.Target(dst)
	if !ok {
		refuse(errForgotten)
		return
	}
	dial := s.dial
	if s.directTCP(src) {
		dial = dialDirect
	}
	ctx, cancel := context.WithTimeout(s.ctx, dialTimeout)
	upstream, err := dial(ctx, target)
	cancel()
	if err != nil {
		refuse(err)
		if s.ctx.Err() == nil {
			logx.Debug("TUN connection failed target=%s err=%s", logx.Target(target), logx.Err(err))
		}
		return
	}
	conn, err := accept()
	if err != nil {
		_ = upstream.Close()
		return
	}
	tun.Relay(conn, upstream)
}

// ipv6DisabledError reports whether err plausibly means IPv6 is turned
// off on the computer.
func ipv6DisabledError(err error) bool {
	if err == nil || errors.Is(err, tunstack.ErrNoDriver) {
		return false
	}
	text := strings.ToLower(err.Error())
	for _, hint := range []string{"ipv6", "inet6", "element not found", "address family", "disabledcomponents"} {
		if strings.Contains(text, hint) {
			return true
		}
	}
	return false
}
