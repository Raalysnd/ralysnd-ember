package tunservice

import (
	"context"
	"net"
	"net/netip"
	"slices"
	"sync"
	"time"

	"github.com/armanlife/firefox-vpn-client/core/internal/egress"
	"github.com/armanlife/firefox-vpn-client/core/internal/logx"
	"github.com/armanlife/firefox-vpn-client/core/internal/tun"
	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
	"github.com/armanlife/firefox-vpn-client/core/internal/tunstack"
)

// UDP in the TUN: a flow is one app port's packets. Its program may skip the
// VPN (programs.go): each packet then goes to its destination outside the
// TUN, a fake address by its name, which the physical network's DNS resolves.
// The other packets go to the core, on a SOCKS5 UDP association, when Mozilla
// carries their port (the core's list, open's UDPPorts); they keep their name
// there, which Mozilla's proxy resolves. Either way the replies come back to
// the app from the address it sent to. Replaced in tests.
var (
	listenUDPDirect = egress.ListenUDP
	lookupDirect    = egress.LookupNetIP
)

const (
	// udpLookupTimeout bounds resolving a fake address's name.
	udpLookupTimeout = 5 * time.Second
	// udpAssociateTimeout bounds asking the core for an association.
	udpAssociateTimeout = 5 * time.Second
	// udpAssociateRetry is how long packets are dropped after that failed.
	udpAssociateRetry = 2 * time.Second
	// maxUDPPeers bounds a flow's peer maps.
	maxUDPPeers = 1024
)

// packetFlow is the part of tunstack.PacketFlow the relay uses; tests fake
// it.
type packetFlow interface {
	Accept()
	Read(b []byte) (int, netip.AddrPort, error)
	Write(b []byte, from netip.AddrPort) error
}

// udpRelay carries one flow: one socket per address family for the packets
// that go directly, opened when the app first sends to one, and an association
// with the core for the others, likewise.
type udpRelay struct {
	sess   *session
	flow   packetFlow
	source netip.AddrPort
	// names are the real addresses of the fake ones the app sent to.
	names map[netip.Addr]netip.Addr
	mu    sync.Mutex
	// back maps a real address the app's packets went to back to the one
	// it sent them to; vpnBack does for a target at the core.
	back         map[netip.AddrPort]netip.AddrPort
	v4, v6       *net.UDPConn
	vpnBack      map[string]netip.AddrPort
	assoc        *tun.UDPAssociation
	assocRetryAt time.Time
	closed       bool
	// owner is this flow's program identity, looked up fresh on
	// the flow's first packet and revalidated at most once per
	// ownerTTL after that (route): the socket-table scan is
	// never per packet, and a new flow never inherits the
	// previous flow's verdict for a reused port.
	owner      programOwner
	ownerAt    time.Time
	ownerKnown bool
	// REPAIR 2092 (C low8): the program-list lookup for this
	// flow's owner, cached against the exact programSet
	// instance it was computed from. lookupPath paid
	// normalizePath allocations + pin mutex on EVERY packet
	// (and twice on the refused path); the answer can only
	// change when the owner identity changes (revalidation)
	// or the list is replaced (setPrograms stores a fresh
	// set, pins included — a pin, once taken, never moves
	// within a set). Carried/port/call are still judged per
	// packet, so UDP-port changes apply at once.
	lookupSet     *programSet
	lookupOwner   programOwner
	lookupUDPOnly bool
	lookupOK      bool
	lookupKnown   bool
}

// relayUDP carries a flow takeUDP took until it ends.
func (s *session) relayUDP(f *tunstack.PacketFlow) { s.relay(f.Source, f) }

func (s *session) relay(source netip.AddrPort, f packetFlow) {
	r := &udpRelay{
		sess:    s,
		flow:    f,
		source:  source,
		names:   map[netip.Addr]netip.Addr{},
		back:    map[netip.AddrPort]netip.AddrPort{},
		vpnBack: map[string]netip.AddrPort{},
	}
	defer r.close()
	f.Accept()
	b := make([]byte, 65535)
	for {
		n, dst, err := f.Read(b)
		if err != nil {
			return
		}
		switch r.route(dst) {
		case udpDirect:
			r.sendDirect(dst, b[:n])
		case udpThroughVPN:
			r.sendVPN(dst, b[:n])
		}
	}
}

// sendDirect sends a packet outside the TUN.
func (r *udpRelay) sendDirect(dst netip.AddrPort, p []byte) {
	peer, ok := r.resolve(dst)
	if !ok {
		return
	}
	conn, err := r.socket(peer.Addr())
	if err != nil {
		logx.Debug("TUN: no direct UDP socket for dst=%s err=%s", peer, logx.Err(err))
		return
	}
	r.mu.Lock()
	if len(r.back) >= maxUDPPeers {
		r.back = map[netip.AddrPort]netip.AddrPort{}
	}
	r.back[peer] = dst
	r.mu.Unlock()
	_, _ = conn.WriteToUDPAddrPort(p, peer)
}

// sendVPN gives a packet to the core: to the name a fake address stands for,
// which Mozilla's proxy resolves.
func (r *udpRelay) sendVPN(dst netip.AddrPort, p []byte) {
	target, ok := r.sess.dns.Target(dst)
	if !ok {
		return
	}
	a := r.association()
	if a == nil {
		return
	}
	r.mu.Lock()
	if len(r.vpnBack) >= maxUDPPeers {
		r.vpnBack = map[string]netip.AddrPort{}
	}
	r.vpnBack[target] = dst
	r.mu.Unlock()
	if err := a.Send(target, p); err != nil {
		logx.Debug("TUN: sending UDP to the core failed err=%s", logx.Err(err))
	}
}

// association is the flow's association with the core, opened when first
// needed and again after the core closed it.
func (r *udpRelay) association() *tun.UDPAssociation {
	r.mu.Lock()
	if r.assoc != nil || r.closed || time.Now().Before(r.assocRetryAt) {
		a := r.assoc
		r.mu.Unlock()
		return a
	}
	r.mu.Unlock()
	ctx, cancel := context.WithTimeout(r.sess.ctx, udpAssociateTimeout)
	a, err := r.sess.associate(ctx)
	cancel()
	r.mu.Lock()
	defer r.mu.Unlock()
	if err != nil {
		r.assocRetryAt = time.Now().Add(udpAssociateRetry)
		if r.sess.ctx.Err() == nil {
			logx.Debug("TUN: no UDP association with the core err=%s", logx.Err(err))
		}
		return nil
	}
	if r.closed {
		a.Close()
		return nil
	}
	r.assoc = a
	go r.readVPN(a)
	return a
}

// readVPN writes each reply from the core to the app, from the address it
// sent to; the association may end (the core restarted), and the next packet
// opens a new one.
func (r *udpRelay) readVPN(a *tun.UDPAssociation) {
	b := make([]byte, 65535)
	for {
		n, from, err := a.Recv(b)
		if err != nil {
			a.Close()
			r.mu.Lock()
			if r.assoc == a {
				r.assoc = nil
			}
			r.mu.Unlock()
			return
		}
		r.mu.Lock()
		to, ok := r.vpnBack[from]
		r.mu.Unlock()
		if ok {
			_ = r.flow.Write(b[:n], to)
		}
	}
}

// resolve is where a packet to dst really goes: dst, or the address of the
// name a fake one stands for; not a filtering DNS's answer.
func (r *udpRelay) resolve(dst netip.AddrPort) (netip.AddrPort, bool) {
	addr := dst.Addr().Unmap()
	if isFilterAddress(addr) {
		return netip.AddrPort{}, false
	}
	if !tun.IsFake(addr) {
		return netip.AddrPortFrom(addr, dst.Port()), true
	}
	if peer, ok := r.names[addr]; ok {
		return netip.AddrPortFrom(peer, dst.Port()), true
	}
	name, ok := r.sess.dns.Name(addr)
	if !ok {
		return netip.AddrPort{}, false
	}
	ctx, cancel := context.WithTimeout(r.sess.ctx, udpLookupTimeout)
	addrs, err := lookupDirect(ctx, name)
	cancel()
	if err != nil || len(addrs) == 0 {
		logx.Debug("TUN: resolving name=%s for direct UDP failed err=%s", name, logx.Err(err))
		return netip.AddrPort{}, false
	}
	// IPv4 first: the app sent from IPv4, to a fake IPv4 address.
	peer := addrs[0].Unmap()
	for _, a := range addrs {
		if a.Unmap().Is4() {
			peer = a.Unmap()
			break
		}
	}
	if len(r.names) >= maxUDPPeers {
		r.names = map[netip.Addr]netip.Addr{}
	}
	r.names[addr] = peer
	return netip.AddrPortFrom(peer, dst.Port()), true
}

// socket is the flow's socket for addr's family.
func (r *udpRelay) socket(addr netip.Addr) (*net.UDPConn, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	slot := &r.v4
	if addr.Is6() {
		slot = &r.v6
	}
	if *slot != nil {
		return *slot, nil
	}
	conn, err := listenUDPDirect(addr)
	if err != nil {
		return nil, err
	}
	*slot = conn
	go r.readBack(conn)
	return conn, nil
}

// readBack writes each reply to the app, from the address it sent to.
func (r *udpRelay) readBack(conn *net.UDPConn) {
	b := make([]byte, 65535)
	for {
		n, from, err := conn.ReadFromUDPAddrPort(b)
		if err != nil {
			return
		}
		from = netip.AddrPortFrom(from.Addr().Unmap(), from.Port())
		r.mu.Lock()
		to, ok := r.back[from]
		if !ok {
			// Unsolicited: only from an address the app already sent
			// to (a call's other end answering from another port).
			// Anything else is dropped, never injected into the app.
			for peer := range r.back {
				if peer.Addr() == from.Addr() {
					to, ok = from, true
					break
				}
			}
		}
		r.mu.Unlock()
		if !ok {
			continue
		}
		_ = r.flow.Write(b[:n], to)
	}
}

func (r *udpRelay) close() {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.closed = true
	for _, c := range []*net.UDPConn{r.v4, r.v6} {
		if c != nil {
			_ = c.Close()
		}
	}
	if r.assoc != nil {
		r.assoc.Close()
	}
}

// udpVerdict is what happens to a UDP packet.
type udpVerdict int

const (
	udpRefused udpVerdict = iota
	udpDirect
	udpThroughVPN
)

// carriesUDP reports whether UDP to dst goes through the VPN: to an address on
// the internet (a fake one stands for a name), on a port the core says Mozilla
// carries.
func (s *session) carriesUDP(dst netip.AddrPort) bool {
	addr := dst.Addr().Unmap()
	if isFilterAddress(addr) || !(tun.IsFake(addr) || (addr.IsGlobalUnicast() && !addr.IsPrivate())) {
		return false
	}
	ports := s.udpPorts.Load()
	if ports == nil {
		return false
	}
	for _, r := range *ports {
		if dst.Port() >= r.From && dst.Port() <= r.To {
			return true
		}
	}
	return false
}

// setUDPPorts replaces the ports whose UDP goes to the core: at open, and
// while the TUN runs (udp_ports), when WARP starts or stops carrying UDP to
// any port. A flow decides per packet, so the next packet follows them.
func (s *session) setUDPPorts(ports []tunapi.PortRange) {
	ports = slices.Clone(ports)
	s.udpPorts.Store(&ports)
}

// udpRoute decides on a packet from an app's port to dst. A program whose
// traffic skips the VPN sends it directly, and one whose UDP alone does, but
// not QUIC (port 443), so that it falls back to TCP through the VPN. Anything
// else goes through the VPN if it can; otherwise it is refused, and a call or
// a game told to the core (the app offers to send the program directly).
//
// This is the flow-judging decision (takeUDP, once when a flow starts
// and again for each refused packet): the owner may come from the
// ownerTTL cache, because a direct answer here only takes the flow —
// the relay revalidates the owner fresh on the flow's first packet
// before anything is sent direct (udpRelay.route), so a port reused
// within the TTL cannot leak through this cache.
func (s *session) udpRoute(source, dst netip.AddrPort) udpVerdict {
	set := s.programSet()
	carried := s.carriesUDP(dst)
	call := callLike(dst)
	if set.size() == 0 && !set.only {
		if carried {
			return udpThroughVPN
		}
		if !call {
			return udpRefused
		}
	}
	owner, _ := s.owners.udp(source)
	return s.udpRouteFor(set, owner.path, dst, carried, call)
}

// route is udpRoute for a packet of this flow, with the flow's own
// cached owner identity: looked up fresh on the first packet (a new
// flow is always judged by the program that owns the port now, never
// by a previous flow's program), then revalidated at most once per
// ownerTTL. Between revalidations no socket-table scan runs, however
// many packets the flow carries; at a revalidation a changed pid or
// path — the port taken over by another program — is judged as the
// new program from that packet on. The program-list lookup is
// cached per (owner, set instance) (C low8, see udpRelay); the
// rest of the verdict — carried ports, QUIC port, call shape —
// is still computed per packet, and a replaced program list is
// a new set instance, so list and UDP-port changes apply at
// once.
func (r *udpRelay) route(dst netip.AddrPort) udpVerdict {
	s := r.sess
	setPtr := s.programs.Load()
	set := programSet{}
	if setPtr != nil {
		set = *setPtr
	}
	carried := s.carriesUDP(dst)
	call := callLike(dst)
	if set.size() == 0 && !set.only {
		if carried {
			return udpThroughVPN
		}
		if !call {
			return udpRefused
		}
	}
	if !r.ownerKnown || time.Since(r.ownerAt) >= ownerTTL {
		r.owner = s.owners.udpFresh(r.source)
		r.ownerAt, r.ownerKnown = time.Now(), true
	}
	if !r.lookupKnown || r.lookupSet != setPtr || r.lookupOwner != r.owner {
		r.lookupUDPOnly, r.lookupOK = set.lookupPath(r.owner.path)
		r.lookupSet, r.lookupOwner, r.lookupKnown = setPtr, r.owner, true
	}
	return s.udpRouteForLookup(set, r.owner.path, dst, carried, call, r.lookupUDPOnly, r.lookupOK)
}

// udpRouteFor is udpRoute's verdict for the program at path.
// The list is consulted ONCE (REPAIR 2092, C low8: the refused
// path used to lookupPath a second time per packet).
func (s *session) udpRouteFor(set programSet, path string, dst netip.AddrPort, carried, call bool) udpVerdict {
	udpOnly, ok := set.lookupPath(path)
	return s.udpRouteForLookup(set, path, dst, carried, call, udpOnly, ok)
}

// udpRouteForLookup is udpRouteFor with the program-list answer
// (udpOnly, ok) already computed — the relay's per-flow cache
// supplies it without re-running lookupPath per packet.
func (s *session) udpRouteForLookup(set programSet, path string, dst netip.AddrPort, carried, call, udpOnly, ok bool) udpVerdict {
	if set.only {
		// BUILD 2063 (O-2): only listed programs use the VPN;
		// identified unlisted UDP goes direct on every port
		// (including DNS and QUIC — the app chose direct for
		// it); listed UDP follows the normal carried/refused
		// rules below. Unidentified UDP fails closed: it is
		// treated as listed, never sent outside unknown.
		if path != "" && !ok {
			return udpDirect
		}
		if carried {
			return udpThroughVPN
		}
		return udpRefused
	}
	if ok && (!udpOnly || dst.Port() != 443) {
		return udpDirect
	}
	if carried {
		return udpThroughVPN
	}
	if !ok && call && !tunapi.SystemProgram(path) {
		if name := programName(path); name != "" {
			s.tellRefused(name, path)
		}
	}
	return udpRefused
}
