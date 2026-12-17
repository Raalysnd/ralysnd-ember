// Package tunservice is the TUN service (cmd/firefox-vpn-tun): it serves
// the tunapi protocol on the service's channel and runs one TUN session at
// a time, for the core that opened it, until that core closes it or its
// connection ends. Every TCP flow goes to the core's SOCKS5 server on
// loopback, but those of the programs that skip the VPN (programs.go):
// their traffic is the only one the service sends to the internet itself,
// directly, outside the TUN.
package tunservice

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"io"
	"net"
	"net/netip"
	"os"
	"strings"
	"sync"
	"time"

	"github.com/armanlife/firefox-vpn-client/core/internal/logx"
	"github.com/armanlife/firefox-vpn-client/core/internal/tun"
	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
	"github.com/armanlife/firefox-vpn-client/core/internal/tunstack"
)

const (
	// maxServiceConns bounds simultaneous pipe clients.
	maxServiceConns = 32
	// helloTimeout bounds the first message.
	helloTimeout = 15 * time.Second
)

// adapterMTU is the TUN adapter's MTU ceiling; AdapterName (adapter_*.go)
// its name. BUILD 2062 (B-1): the session default is NOT 9000 — a
// 9000-byte MTU on a DPI network that drops ICMP Fragmentation-Needed
// silently kills bulk traffic while small packets pass (the PMTU
// blackhole behind "connected but nothing works"). The default session
// MTU is 1400; 9000 remains only the upper bound for an explicit ask.
const adapterMTU = 9000

// defaultSessionMTU is the MTU a session gets when the caller asks for
// 0 (automatic) or an out-of-range value. 1400 leaves headroom for
// tunnel overhead on a 1500-byte path and keeps the TCP MSS bounded
// by the same value (tunstack segments by MTU; there is no separate
// MSS-clamp hook in the stack, so the MTU is the clamp).
const defaultSessionMTU = 1400

// sessionMTU is the MTU a core asks for (tun.mtu), within bounds, or
// defaultSessionMTU when the ask is 0 (automatic) or out of range.
func sessionMTU(asked int) int {
	if asked < 1280 || asked > adapterMTU {
		return defaultSessionMTU
	}
	return asked
}

var (
	// adapterV4 is the adapter's address in tun.DesktopNet; Windows sends
	// DNS to the next one, which the stack answers like any DNS.
	adapterV4 = netip.MustParsePrefix("198.18.0.1/30")
	// adapterV6 routes IPv6 into the adapter too, so that it never leaves
	// outside the VPN.
	adapterV6 = netip.MustParsePrefix("fdfe:dcba:9876::1/126")
)

// Config is what the service does beyond the protocol.
type Config struct {
	// Version is the service's program version.
	Version string
	// Self is the service's executable: the filters let it through.
	Self string
	// Update checks the executable at path and makes it the service, to
	// run once this process ends; nil refuses updates.
	Update func(path string) error
	// Uninstall removes the service, which ends once Serve returns; nil
	// refuses.
	Uninstall func() error
	// RequireClientIdentity (Windows): only the app's own executables
	// may use the service, not any program of an allowed user. The
	// pipe's access list is per-user, so without this any same-user
	// program could route the system through its own SOCKS, exempt
	// itself from the DNS filters, or uninstall the service.
	RequireClientIdentity bool
	// ClientDir is the app folder recorded at install time (in
	// HKLM, written by the elevated install); identity clients
	// must live there. It is REQUIRED: empty (an install from
	// before it was recorded, or a value that is not an absolute
	// folder) fails closed — a name-only check would let any
	// same-user program renamed to an app executable drive the
	// SYSTEM service. The clients recover by running the
	// elevated install once, which records the folder.
	ClientDir string
	// InstallDir is the service's own install folder (Program
	// Files, administrators only). A client beside the service
	// is accepted only when the service actually lives there:
	// a service copy run from a user-writable folder must not
	// make that folder trusted.
	InstallDir string
	// ClientHashes pins each client executable's SHA-256 (hex,
	// by lower-case file name), recorded by the elevated
	// install from the app folder it installed from (REPAIR
	// 2091, High 4). Path+name identity alone trusts any
	// same-named executable planted in a user-writable client
	// folder (a portable/custom install) with full control of
	// this SYSTEM service; the pin means the file must also be
	// byte-for-byte the one the administrator installed. A
	// client with no pin, or a mismatched one, is refused —
	// the app's recovery is the elevated reinstall, which
	// re-pins (after an app update, one UAC prompt). The
	// residual is unsigned binaries themselves (owner-held):
	// the pin is recorded at install, not signed, so it stops
	// planting, not a replaced app folder the user then
	// reinstalls from.
	ClientHashes map[string]string
}

// clientExecutables are the app's own pipe clients.
var clientExecutables = map[string]bool{
	"firefox-vpn-core.exe": true,
	"ember-tun-bridge.exe": true,
	"firefox-vpn-tun.exe":  true,
}

// clientIdentityOK reports whether the program at path may use the
// service: a known app executable, in the recorded app folder or the
// service's own folder when one is known, byte-for-byte the
// executable the elevated install pinned (ClientHashes).
// Update and uninstall are stricter (adminClientOK).
func (s *Server) clientIdentityOK(path string) bool {
	if !s.cfg.RequireClientIdentity {
		return true
	}
	name := strings.ToLower(programName(path))
	if !clientExecutables[name] {
		return false
	}
	if !s.clientDirOK(path) {
		return false
	}
	return s.clientHashOK(name, path)
}

// hashClientFile is the SHA-256 (hex) of the file at path;
// tests replace it.
var hashClientFile = func(path string) (string, error) {
	f, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer f.Close()
	h := sha256.New()
	if _, err := io.Copy(h, f); err != nil {
		return "", err
	}
	return hex.EncodeToString(h.Sum(nil)), nil
}

// clientHashOK verifies path against the install-time pin for
// name. The TUN executable beside the service itself is
// compared with the running service's own file instead: a
// service update replaces that file (signed, applyUpdate)
// without an install to re-pin it, and it must still be able
// to ask for its own removal.
func (s *Server) clientHashOK(name, path string) bool {
	want := strings.ToLower(strings.TrimSpace(s.cfg.ClientHashes[name]))
	if name == "firefox-vpn-tun.exe" && absoluteWinDir(s.cfg.InstallDir) &&
		normalizePath(dirOf(path)) == normalizePath(s.cfg.InstallDir) &&
		normalizePath(dirOf(s.cfg.Self)) == normalizePath(s.cfg.InstallDir) {
		selfHash, err := hashClientFile(s.cfg.Self)
		if err != nil {
			return false
		}
		want = selfHash
	}
	if want == "" {
		logx.Warn("TUN service: no hash pin recorded for client %s; refusing until the app reinstalls the service", name)
		return false
	}
	got, err := hashClientFile(path)
	if err != nil {
		logx.Warn("TUN service: hashing client %s failed err=%s", name, logx.Err(err))
		return false
	}
	if got != want {
		logx.Warn("TUN service: client %s does not match its install-time hash pin; refusing", name)
		return false
	}
	return true
}

func (s *Server) clientDirOK(path string) bool {
	// Fail closed on a legacy install with no recorded folder:
	// name-only identity is exactly the hole this check exists
	// to close. The recorded folder must be absolute and not a
	// drive root (a root would trust every program on it).
	if !absoluteWinDir(s.cfg.ClientDir) {
		return false
	}
	clientDir := normalizePath(dirOf(path))
	if clientDir == normalizePath(s.cfg.ClientDir) {
		return true
	}
	// Beside the service counts only in the real install
	// folder, and only once a ClientDir is recorded (above).
	if absoluteWinDir(s.cfg.InstallDir) &&
		normalizePath(dirOf(s.cfg.Self)) == normalizePath(s.cfg.InstallDir) &&
		clientDir == normalizePath(s.cfg.InstallDir) {
		return true
	}
	return false
}

// absoluteWinDir reports whether dir is an absolute Windows
// folder below a drive or UNC root ("C:\Apps\Ember",
// "\\server\share\Ember"), never a root itself, a relative
// path, or a bare drive.
func absoluteWinDir(dir string) bool {
	d := strings.ReplaceAll(strings.TrimSpace(dir), "/", `\`)
	d = strings.TrimSuffix(d, `\`)
	if len(d) < 4 {
		return false
	}
	if strings.HasPrefix(d, `\\`) {
		// UNC: \\server\share\folder — at least three parts.
		return len(strings.Split(strings.TrimPrefix(d, `\\`), `\`)) >= 3
	}
	// Drive: X:\folder — a letter, colon, backslash, then more.
	c := d[0]
	return (c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z') && d[1] == ':' && d[2] == '\\'
}

// adminClientOK: update and uninstall take the same identity as a
// session (the core and the bridge ask for updates; the TUN program
// asks for uninstall). The update payload itself is signature-checked
// (readSigned), so identity here stops drive-by removal/replacement
// attempts by unrelated same-user programs.
func (s *Server) adminClientOK(path string) bool {
	return s.clientIdentityOK(path)
}

func dirOf(path string) string {
	if i := strings.LastIndexAny(path, `/\`); i >= 0 {
		return path[:i]
	}
	return ""
}

// device is the part of tunstack.Device the server uses; tests fake it.
type device interface {
	Interface() (name string, index uint32, luid uint64, err error)
	Start() error
	ResetFlows()
	Close() error
}

// Server serves the protocol.
type Server struct {
	cfg Config
	// Replaced in tests.
	openDevice   func(tunstack.Config) (device, error)
	startFilters func(index uint32, luid uint64, programs []string, blockIPv6 bool) (io.Closer, error)
	adapterUp    func(index uint32) bool
	clientPath   func(net.Conn) (string, error)
	// allowed reports whether a client may use the service (a Unix
	// socket's peer; on Windows the pipe's access list decided).
	allowed func(net.Conn) bool

	mu       sync.Mutex
	session  *session
	// pendingClose holds sessions whose close did not finish
	// (adapter or filters still there) until a retry completes
	// it: the reference is kept, never dropped, so the cleanup
	// the flags promise can actually happen (REPAIR 2091
	// round 2). The value counts background retries spent.
	pendingClose map[*session]int
	closing      bool
	listener     net.Listener
	conns        map[*tunapi.Conn]struct{}
	// ended is closed once an update or an uninstall asks the process to
	// end; reason says which.
	ended  chan struct{}
	reason string
}

// NewServer returns a server for cfg.
func NewServer(cfg Config) *Server {
	return &Server{
		cfg: cfg,
		openDevice: func(c tunstack.Config) (device, error) {
			return tunstack.Open(c)
		},
		startFilters: startFilters,
		adapterUp:    adapterUp,
		allowed:      tunapi.Allowed,
		clientPath: func(c net.Conn) (string, error) {
			pid, err := tunapi.ClientProcess(c)
			if err != nil {
				return "", err
			}
			return tunapi.ProcessPath(pid)
		},
		conns: map[*tunapi.Conn]struct{}{},
		ended: make(chan struct{}),
	}
}

// Ended is closed when an update or an uninstall wants the process to
// end; Reason then says which.
func (s *Server) Ended() <-chan struct{} { return s.ended }

// Idle reports whether no session runs and no client is connected.
// A session still waiting for its close to finish is not idle
// while its background retries remain: the service stays up to
// retry removing its adapter/filters, but a close that never
// succeeds does not keep the service resident forever — past
// the retry budget the reference is kept for the next open or
// shutdown, and idle-stop may proceed.
func (s *Server) Idle() bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.session != nil || len(s.conns) != 0 {
		return false
	}
	for _, retries := range s.pendingClose {
		if retries < sessionCloseRetries {
			return false
		}
	}
	return true
}

// Reason is why the server ended: "updated" or "uninstalled".
func (s *Server) Reason() string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.reason
}

// Serve accepts clients on ln until Close.
func (s *Server) Serve(ln net.Listener) error {
	s.mu.Lock()
	if s.closing {
		s.mu.Unlock()
		ln.Close()
		return net.ErrClosed
	}
	s.listener = ln
	s.mu.Unlock()
	for {
		raw, err := ln.Accept()
		if err != nil {
			s.mu.Lock()
			closing := s.closing
			s.mu.Unlock()
			if closing || errors.Is(err, net.ErrClosed) {
				return nil
			}
			return err
		}
		go s.serveConn(raw)
	}
}

// Close ends the session, the connections, and Serve.
func (s *Server) Close() {
	s.mu.Lock()
	s.closing = true
	ln := s.listener
	sess := s.session
	s.session = nil
	conns := make([]*tunapi.Conn, 0, len(s.conns))
	for c := range s.conns {
		conns = append(conns, c)
	}
	s.mu.Unlock()
	if ln != nil {
		ln.Close()
	}
	s.retireSession(sess)
	// Earlier sessions whose close never finished get another
	// attempt now, while the process is still here to make it.
	s.retryPendingClose()
	for _, c := range conns {
		c.Close()
	}
}

// end closes the server and tells the process to end.
func (s *Server) end(reason string) {
	s.mu.Lock()
	first := s.reason == ""
	if first {
		s.reason = reason
	}
	s.mu.Unlock()
	if !first {
		return
	}
	s.Close()
	close(s.ended)
}

func (s *Server) serveConn(raw net.Conn) {
	c := tunapi.NewConn(raw)
	s.mu.Lock()
	if s.closing || len(s.conns) >= maxServiceConns {
		s.mu.Unlock()
		c.Close()
		return
	}
	s.conns[c] = struct{}{}
	s.mu.Unlock()
	defer func() {
		s.mu.Lock()
		delete(s.conns, c)
		s.mu.Unlock()
		// A session ends with its core's connection, whatever the reason.
		s.closeSession(c)
		c.Close()
	}()

	// A client that never says hello must not hold a connection slot
	// (or a goroutine) forever.
	_ = raw.SetReadDeadline(time.Now().Add(helloTimeout))
	hello, err := c.Receive()
	_ = raw.SetReadDeadline(time.Time{})
	if err != nil {
		return
	}
	if hello.Type != tunapi.TypeHello {
		_ = c.Send(tunapi.Errorf(tunapi.CodeBadRequest, "say hello first"))
		return
	}
	// Nothing for a user who did not install the service, whatever the
	// protocol (update and uninstall work in every one); told why, so the
	// app installs it for this user.
	if !s.allowed(raw) {
		logx.Warn("a user who did not install the service connected")
		_ = c.Send(tunapi.Errorf(tunapi.CodeNotAllowed, "the TUN service was installed for another user"))
		return
	}
	if s.cfg.RequireClientIdentity {
		path, err := s.clientPath(raw)
		if err != nil || !s.clientIdentityOK(path) {
			logx.Warn("a program that is not the app connected to the TUN service path=%s", path)
			_ = c.Send(tunapi.Errorf(tunapi.CodeNotAllowed, "only the app may use the TUN service"))
			return
		}
	}
	protocol := tunapi.Common(hello.Protocol, hello.MinProtocol)
	compatible := protocol != 0
	reply := tunapi.Hello(s.cfg.Version)
	if !compatible {
		reply = tunapi.Errorf(tunapi.CodeProtocol, "no common protocol: the service speaks %d to %d, the client %d to %d", tunapi.MinProtocol, tunapi.Protocol, hello.MinProtocol, hello.Protocol)
		reply.Protocol, reply.MinProtocol, reply.Version = tunapi.Protocol, tunapi.MinProtocol, s.cfg.Version
		logx.Warn("a client of version %s speaks no common protocol", hello.Version)
	}
	if err := c.Send(reply); err != nil {
		return
	}
	for {
		m, err := c.Receive()
		if err != nil {
			return
		}
		var out tunapi.Message
		switch m.Type {
		case tunapi.TypeUpdate:
			out = s.update(c, m.Path)
		case tunapi.TypeUninstall:
			out = s.uninstall(c)
		case tunapi.TypeOpen, tunapi.TypeRoute, tunapi.TypeClose, tunapi.TypePrograms, tunapi.TypeUDPPorts:
			if !compatible {
				out = tunapi.Errorf(tunapi.CodeProtocol, "no common protocol")
				break
			}
			switch m.Type {
			case tunapi.TypeOpen:
				out = s.open(c, m, protocol)
			case tunapi.TypeRoute:
				out = s.route(c)
			case tunapi.TypePrograms:
				out = s.programs(c, m.Programs, m.ProgramsMode)
			case tunapi.TypeUDPPorts:
				out = s.udpPorts(c, m.UDPPorts)
			default:
				s.closeSession(c)
				out = tunapi.Message{Type: tunapi.TypeClosed}
			}
		default:
			out = tunapi.Errorf(tunapi.CodeBadRequest, "unknown message %q", m.Type)
		}
		sendErr := c.Send(out)
		if out.Type == tunapi.TypeRouted && sendErr == nil {
			// From now on the core reads what comes unasked.
			if sess := s.sessionOf(c); sess != nil {
				sess.live.Store(true)
			}
		}
		// An update or uninstall that already happened must end the
		// process even when its reply could not be delivered;
		// otherwise the replaced/removed service keeps running.
		if out.Type == tunapi.TypeUpdating {
			s.end("updated")
			return
		}
		if out.Type == tunapi.TypeUninstalling {
			s.end("uninstalled")
			return
		}
		if sendErr != nil {
			return
		}
	}
}

func (s *Server) open(c *tunapi.Conn, m tunapi.Message, protocol int) tunapi.Message {
	if m.ProgramsMode != "" && m.ProgramsMode != tunapi.ProgramsSkip && m.ProgramsMode != tunapi.ProgramsOnly {
		return tunapi.Errorf(tunapi.CodeBadRequest, "unknown programs mode %q", m.ProgramsMode)
	}
	// The service connects nowhere but to the core on this computer.
	if proxy, err := netip.ParseAddrPort(m.Proxy); err != nil || !proxy.Addr().IsLoopback() {
		return tunapi.Errorf(tunapi.CodeBadRequest, "the proxy must be a loopback address and port, not %q", m.Proxy)
	}
	client, err := s.clientPath(c.Raw())
	if err != nil {
		return tunapi.Errorf(tunapi.CodeOpenFailed, "finding the client's program: %s", err)
	}
	// A previous session whose close never finished gets another
	// attempt before this one starts over its adapter/filters.
	s.retryPendingClose()
	s.mu.Lock()
	if s.session != nil {
		owner := s.session.owner
		s.mu.Unlock()
		if owner != c {
			return tunapi.Errorf(tunapi.CodeBusy, "another program's TUN session runs")
		}
		return tunapi.Errorf(tunapi.CodeBadRequest, "the TUN session is already open")
	}
	// Taken now, so a second client meanwhile gets busy.
	placeholder := &session{owner: c}
	s.session = placeholder
	s.mu.Unlock()

	sess, err := newSession(s, c, client, protocol, m)
	s.mu.Lock()
	if s.session == placeholder {
		s.session = sess
	}
	current := s.session == sess
	s.mu.Unlock()
	if err != nil {
		s.mu.Lock()
		if s.session == placeholder {
			s.session = nil
		}
		s.mu.Unlock()
		logx.Error("opening the TUN adapter failed err=%s", logx.Err(err))
		if errors.Is(err, tunstack.ErrNoDriver) {
			return tunapi.Errorf(tunapi.CodeNoDriver, "%s", err)
		}
		return tunapi.Errorf(tunapi.CodeOpenFailed, "%s", err)
	}
	if !current {
		// The server closed meanwhile.
		s.retireSession(sess)
		return tunapi.Errorf(tunapi.CodeOpenFailed, "the service is stopping")
	}
	name, index, luid := sess.iface()
	logx.Info("TUN adapter opened name=%q index=%d client=%s", name, index, client)
	return tunapi.Message{Type: tunapi.TypeOpened, Interface: &tunapi.Interface{Name: name, Index: index, LUID: luid}}
}

func (s *Server) route(c *tunapi.Conn) tunapi.Message {
	s.mu.Lock()
	sess := s.session
	s.mu.Unlock()
	if sess == nil || sess.owner != c || sess.dev == nil {
		return tunapi.Errorf(tunapi.CodeBadRequest, "open the TUN session first")
	}
	if err := sess.route(); err != nil {
		s.closeSession(c)
		logx.Error("starting the TUN failed err=%s", logx.Err(err))
		return tunapi.Errorf(tunapi.CodeRouteFailed, "%s", err)
	}
	logx.Info("TUN started: all traffic goes to the core")
	return tunapi.Message{Type: tunapi.TypeRouted}
}

// programs replaces the programs that skip the VPN in c's session.
func (s *Server) programs(c *tunapi.Conn, programs []tunapi.Program, mode string) tunapi.Message {
	if mode != "" && mode != tunapi.ProgramsSkip && mode != tunapi.ProgramsOnly {
		return tunapi.Errorf(tunapi.CodeBadRequest, "unknown programs mode %q", mode)
	}
	sess := s.sessionOf(c)
	if sess == nil || sess.dev == nil {
		return tunapi.Errorf(tunapi.CodeBadRequest, "open the TUN session first")
	}
	sess.setPrograms(programs, mode)
	return tunapi.Message{Type: tunapi.TypeProgramsSet}
}

// udpPorts replaces the ports whose UDP goes to the core in c's session.
func (s *Server) udpPorts(c *tunapi.Conn, ports []tunapi.PortRange) tunapi.Message {
	sess := s.sessionOf(c)
	if sess == nil || sess.dev == nil {
		return tunapi.Errorf(tunapi.CodeBadRequest, "open the TUN session first")
	}
	sess.setUDPPorts(ports)
	logx.Info("TUN: UDP ports through the VPN updated ranges=%d", len(ports))
	return tunapi.Message{Type: tunapi.TypeUDPPortsSet}
}

// sessionOf is c's session, or nil.
func (s *Server) sessionOf(c *tunapi.Conn) *session {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.session == nil || s.session.owner != c {
		return nil
	}
	return s.session
}

// closeSession ends c's session, if it has one.
func (s *Server) closeSession(c *tunapi.Conn) {
	s.mu.Lock()
	sess := s.session
	if sess == nil || sess.owner != c {
		s.mu.Unlock()
		return
	}
	s.session = nil
	s.mu.Unlock()
	s.retireSession(sess)
}

// sessionCloseRetryDelay spaces the background retries of a
// session close that keeps failing; sessionCloseRetries bounds
// them. Past the bound the reference is still kept (pendingClose)
// and the next open or server Close retries again — the session
// is never simply forgotten with its filters still installed.
// Tests shorten the delay.
var sessionCloseRetryDelay = 5 * time.Second

const sessionCloseRetries = 12

// retireSession closes sess and, when the close did not finish,
// keeps the reference in pendingClose and retries it in the
// background. REPAIR 2091 round 2 (Low): the flags stayed clear
// on failure, promising a later retry, but closeSession dropped
// the only reference, so no later retry could ever happen.
func (s *Server) retireSession(sess *session) {
	if sess == nil {
		return
	}
	sess.close()
	if sess.closeComplete() {
		s.mu.Lock()
		delete(s.pendingClose, sess)
		s.mu.Unlock()
		return
	}
	s.mu.Lock()
	if s.pendingClose == nil {
		s.pendingClose = map[*session]int{}
	}
	_, known := s.pendingClose[sess]
	if !known {
		s.pendingClose[sess] = 0
	}
	s.mu.Unlock()
	if !known {
		logx.Warn("the TUN session did not finish closing; keeping it to retry the cleanup")
		go s.retrySessionClose(sess)
	}
}

// retrySessionClose retries one pending session's close with
// spacing until it completes or the retry budget is spent.
func (s *Server) retrySessionClose(sess *session) {
	for range sessionCloseRetries {
		time.Sleep(sessionCloseRetryDelay)
		s.mu.Lock()
		_, pending := s.pendingClose[sess]
		s.mu.Unlock()
		if !pending {
			return // an explicit retry finished it meanwhile
		}
		sess.close()
		if sess.closeComplete() {
			s.mu.Lock()
			delete(s.pendingClose, sess)
			s.mu.Unlock()
			logx.Info("the TUN session finished closing on retry")
			return
		}
		s.mu.Lock()
		if _, ok := s.pendingClose[sess]; ok {
			s.pendingClose[sess]++
		}
		s.mu.Unlock()
	}
	logx.Warn("the TUN session still has not finished closing after %d retries; it stays pending for the next open or shutdown", sessionCloseRetries)
}

// retryPendingClose makes one immediate attempt on every pending
// session (at open, so a new session does not start over the old
// one's filters when they can now be removed, and at Close).
func (s *Server) retryPendingClose() {
	s.mu.Lock()
	pending := make([]*session, 0, len(s.pendingClose))
	for sess := range s.pendingClose {
		pending = append(pending, sess)
	}
	s.mu.Unlock()
	for _, sess := range pending {
		sess.close()
		if sess.closeComplete() {
			s.mu.Lock()
			delete(s.pendingClose, sess)
			s.mu.Unlock()
		}
	}
}

// lost ends sess after its adapter went away, telling its core.
func (s *Server) lost(sess *session) {
	s.mu.Lock()
	if s.session != sess {
		s.mu.Unlock()
		return
	}
	s.session = nil
	s.mu.Unlock()
	logx.Warn("the TUN adapter went away; the TUN is stopped")
	s.retireSession(sess)
	_ = sess.owner.Send(tunapi.Message{Type: tunapi.TypeFailed, Code: tunapi.CodeAdapterLost, Message: "the TUN adapter was disabled or removed"})
}

func (s *Server) update(c *tunapi.Conn, path string) tunapi.Message {
	if s.cfg.RequireClientIdentity {
		if client, err := s.clientPath(c.Raw()); err != nil || !s.adminClientOK(client) {
			logx.Warn("a program that may not update the TUN service asked path=%s", client)
			return tunapi.Errorf(tunapi.CodeNotAllowed, "only the app's TUN program may update the service")
		}
	}
	if s.cfg.Update == nil {
		return tunapi.Errorf(tunapi.CodeUpdateRefused, "this service takes no updates")
	}
	if err := s.cfg.Update(path); err != nil {
		logx.Warn("an update was refused path=%s err=%s", path, logx.Err(err))
		return tunapi.Errorf(tunapi.CodeUpdateRefused, "%s", err)
	}
	logx.Info("updated from path=%s; restarting", path)
	return tunapi.Message{Type: tunapi.TypeUpdating}
}

func (s *Server) uninstall(c *tunapi.Conn) tunapi.Message {
	if s.cfg.RequireClientIdentity {
		if client, err := s.clientPath(c.Raw()); err != nil || !s.adminClientOK(client) {
			logx.Warn("a program that may not remove the TUN service asked path=%s", client)
			return tunapi.Errorf(tunapi.CodeNotAllowed, "only the app's TUN program may remove the service")
		}
	}
	if s.cfg.Uninstall == nil {
		return tunapi.Errorf(tunapi.CodeUninstallFailed, "this service cannot remove itself")
	}
	// Remove first: a failed uninstall must not kill a healthy session
	// on its way to failing.
	if err := s.cfg.Uninstall(); err != nil {
		logx.Error("removing the service failed err=%s", logx.Err(err))
		return tunapi.Errorf(tunapi.CodeUninstallFailed, "%s", err)
	}
	s.mu.Lock()
	sess := s.session
	s.session = nil
	s.mu.Unlock()
	s.retireSession(sess)
	logx.Info("the service is removed")
	return tunapi.Message{Type: tunapi.TypeUninstalling}
}

// isFilterAddress is tun.IsFilterAddress, for the session.
var isFilterAddress = tun.IsFilterAddress

// adapterUp reports whether the interface index is there and up.
func adapterUp(index uint32) bool {
	iface, err := net.InterfaceByIndex(int(index))
	return err == nil && iface.Flags&net.FlagUp != 0
}
