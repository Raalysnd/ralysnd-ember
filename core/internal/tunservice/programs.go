package tunservice

import (
	"net/netip"
	"path"
	"strings"
	"sync"
	"time"

	"github.com/armanlife/firefox-vpn-client/core/internal/logx"
	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
)

// Programs that skip the VPN (tunapi.Program, the core's tun.programs): the
// service finds the program behind an app's new connection by its address
// on the adapter (findProgram: the system's table of sockets), and sends a
// chosen program's traffic directly, outside the TUN (egress), instead of to
// the core: its TCP and UDP, or its UDP alone. Other programs' UDP goes through
// the VPN on the ports Mozilla carries (udp.go) and is refused on the others; a
// refused call or game is told to the core once per program (tellRefused), so
// the app can offer to send it directly.

// programSet is the programs that skip the VPN: by lower-case file name,
// each to whether only its UDP skips it, and the patterns (with * or ?) in
// their order. A name wins over a pattern.
type programSet struct {
	names map[string]bool
	// paths are entries the client named by full path: only that exact
	// executable matches, never a same-named program elsewhere (a
	// lookalike steam.exe in a download folder must not skip the VPN).
	paths    map[string]bool
	patterns []tunapi.Program
	// only (BUILD 2063, O-2): the list is inverted — only these
	// programs use the VPN; every other program goes direct.
	only bool
	// pins bind name/pattern entries to the first full path (or
	// folder) seen this session, in skip mode (REPAIR 2091,
	// Low: basename matching). A name-only entry is how the
	// app lists programs whose folder it does not know, and
	// the engine cores the bridge skips by name; matching the
	// basename anywhere let any same-named program in any
	// folder skip the VPN. Now the first program of that name
	// to connect pins its exact path, and a same-named program
	// elsewhere no longer matches. The residual is the race
	// itself: a lookalike that connects before the real
	// program pins itself — naming the path (which the app
	// does for chosen programs and trusted cores) removes it.
	// Only mode does NOT pin: there a match keeps traffic IN
	// the VPN and a non-match sends it direct, so pinning
	// could push the real program (or its updated folder)
	// outside — the leak direction. Basename matching there
	// fails safe.
	pins *programPins
}

type programPins struct {
	// RWMutex (REPAIR 2092, C low8): pins are write-once per
	// name/pattern, so the steady-state check is a read lock;
	// the write lock is taken only on first sight.
	mu        sync.RWMutex
	byName    map[string]string // lower-case name -> normalized full path
	byPattern map[string]string // pattern -> normalized folder
}

func newProgramSet(programs []tunapi.Program, mode string) programSet {
	set := programSet{
		names: map[string]bool{}, paths: map[string]bool{},
		only: mode == tunapi.ProgramsOnly,
		pins: &programPins{byName: map[string]string{}, byPattern: map[string]string{}},
	}
	// A name the client also named by path is decided by the
	// path alone: a same-named entry must not reopen basename
	// matching for it.
	pathNames := map[string]bool{}
	for _, p := range programs {
		if strings.TrimSpace(p.Path) != "" {
			pathNames[strings.ToLower(programName(strings.TrimSpace(p.Path)))] = true
		}
	}
	for _, p := range programs {
		switch name := strings.TrimSpace(p.Name); {
		case name == "" && strings.TrimSpace(p.Path) == "":
		case strings.TrimSpace(p.Path) != "":
			set.paths[normalizePath(p.Path)] = p.UDPOnly
		case strings.ContainsAny(name, "*?"):
			set.patterns = append(set.patterns, tunapi.Program{Name: name, UDPOnly: p.UDPOnly})
		case pathNames[strings.ToLower(name)]:
			// Decided by its path entry, above.
		default:
			set.names[strings.ToLower(name)] = p.UDPOnly
		}
	}
	return set
}

func (s programSet) size() int { return len(s.names) + len(s.paths) + len(s.patterns) }

// lookup reports whether the program named name skips the VPN, and whether
// only its UDP does.
func (s programSet) lookup(name string) (udpOnly, ok bool) {
	if name == "" {
		return false, false
	}
	if udpOnly, ok := s.names[strings.ToLower(name)]; ok {
		return udpOnly, true
	}
	for _, p := range s.patterns {
		if tunapi.MatchProgram(p.Name, name) {
			return p.UDPOnly, true
		}
	}
	return false, false
}

// normalizePath compares executable paths without case or separator
// style (Windows paths arrive with either), with "." and ".."
// segments collapsed so a path cannot dress itself as another
// folder ("C:\Apps\Ember\core\..\..\Downloads\x.exe" is the
// Downloads program, never the app's).
func normalizePath(p string) string {
	p = strings.TrimSpace(strings.ReplaceAll(p, `\`, "/"))
	if p == "" {
		return ""
	}
	return strings.ToLower(strings.ReplaceAll(path.Clean(p), "/", `\`))
}

// lookupPath reports whether the program at path is listed: an exact
// path entry, or a name/pattern entry. In skip mode a
// name/pattern entry is pinned to the first full path/folder
// seen (see programSet.pins); in only mode it matches by name
// wherever the program lives, failing safe into the VPN.
func (s programSet) lookupPath(path string) (udpOnly, ok bool) {
	if path == "" {
		return false, false
	}
	// REPAIR 2092 (C low8): normalizePath allocates (separator
	// rewrites + Clean + ToLower); skip it entirely when no
	// path entries exist — the common name/pattern-only list
	// paid it on every UDP packet.
	if len(s.paths) > 0 {
		if udpOnly, ok := s.paths[normalizePath(path)]; ok {
			return udpOnly, true
		}
	}
	name := programName(path)
	lower := strings.ToLower(name)
	if udpOnly, ok := s.names[lower]; ok {
		if s.only || s.pinName(lower, path) {
			return udpOnly, true
		}
		return false, false
	}
	for _, p := range s.patterns {
		if tunapi.MatchProgram(p.Name, name) {
			if s.only || s.pinPattern(p.Name, path) {
				return p.UDPOnly, true
			}
			return false, false
		}
	}
	return false, false
}

// pinName binds a name entry to path's exact normalized form on
// first sight and reports whether path is that program. A bare
// name (no folder) cannot pin and matches as before; the
// service's owner lookup always returns a full path.
func (s programSet) pinName(name, path string) bool {
	if s.pins == nil || !strings.ContainsAny(path, `/\`) {
		return true
	}
	normalized := normalizePath(path)
	s.pins.mu.RLock()
	pinned, ok := s.pins.byName[name]
	s.pins.mu.RUnlock()
	if ok {
		return pinned == normalized
	}
	s.pins.mu.Lock()
	defer s.pins.mu.Unlock()
	if pinned, ok := s.pins.byName[name]; ok {
		return pinned == normalized
	}
	s.pins.byName[name] = normalized
	return true
}

// pinPattern binds a pattern entry to the folder of its first
// match; later matches must live in that folder or below it
// (a program's helpers), never in an unrelated folder.
func (s programSet) pinPattern(pattern, path string) bool {
	if s.pins == nil || !strings.ContainsAny(path, `/\`) {
		return true
	}
	dir := normalizePath(dirOf(path))
	match := func(pinned string) bool {
		return dir == pinned || strings.HasPrefix(dir, pinned+`\`)
	}
	s.pins.mu.RLock()
	pinned, ok := s.pins.byPattern[pattern]
	s.pins.mu.RUnlock()
	if ok {
		return match(pinned)
	}
	s.pins.mu.Lock()
	defer s.pins.mu.Unlock()
	if pinned, ok := s.pins.byPattern[pattern]; ok {
		return match(pinned)
	}
	s.pins.byPattern[pattern] = dir
	return true
}

// programName is the file name of an executable's path.
func programName(path string) string {
	if i := strings.LastIndexAny(path, `/\`); i >= 0 {
		return path[i+1:]
	}
	return path
}

// programOwner is the identity of the program behind a socket: its
// process and that process's executable. The pair is what a cached
// UDP verdict is bound to — a port taken over by another program
// differs in pid, in path, or both, so revalidation re-judges it.
// (The same pid at the same path is the same program restarted,
// whose verdict is the same either way, so no process-start stamp
// is needed to tell verdicts apart.)
type programOwner struct {
	pid  uint32
	path string
}

// ownerPath is the executable of the program whose socket has source
// as its local address ("" with an error when none is found).
func ownerPath(udp bool, source netip.AddrPort) (string, error) {
	owner, err := ownerIdentity(udp, source)
	return owner.path, err
}

// findOwner is ownerIdentity; tests replace it. findProgram is the
// path alone, for the TCP decision (once per connection, never per
// packet); tests replace it too.
var findOwner = ownerIdentity

var findProgram = func(udp bool, source netip.AddrPort) (string, error) {
	owner, err := findOwner(udp, source)
	return owner.path, err
}

// owners keeps the programs of UDP ports a moment: a port whose UDP is
// refused is asked about again with each packet.
type owners struct {
	mu   sync.Mutex
	seen map[netip.AddrPort]ownerEntry
}

type ownerEntry struct {
	owner programOwner
	at    time.Time
}

const (
	// ownerTTL is how long a UDP flow's program identity is
	// trusted before it is revalidated against the socket
	// table. REPAIR 2091 round 2 (Medium 15 perf): the first
	// 2091 fix revalidated a direct verdict on EVERY packet —
	// a full socket-table scan plus ProcessPath per packet of
	// a split-tunnel call/game or an only-mode program, a
	// CPU/battery regression in exactly the high-rate case.
	// The identity is now cached per flow (udpRelay.route)
	// and in this table, for at most ownerTTL: the scan runs
	// at most once a second per flow, never per packet. A new
	// flow always starts with a fresh lookup, so a reused
	// port's new program is judged as itself before any of
	// its packets go direct; within a live flow a takeover
	// is caught at the next revalidation, at most ownerTTL
	// later, when the pid/path no longer match.
	ownerTTL = time.Second
	// maxOwners bounds owners.
	maxOwners = 4096
)

// udp is the program of the UDP port source, and whether the
// answer came from the cache. This is the flow-judging answer
// (takeUDP): a cached direct answer there only takes the flow;
// the relay revalidates fresh before sending anything direct
// (udpRelay.route), so the cache cannot leak a packet.
func (o *owners) udp(source netip.AddrPort) (programOwner, bool) {
	now := time.Now()
	o.mu.Lock()
	if e, ok := o.seen[source]; ok && now.Sub(e.at) < ownerTTL {
		o.mu.Unlock()
		return e.owner, true
	}
	o.mu.Unlock()
	return o.udpFresh(source), false
}

// udpFresh looks the port's program up now, ignoring and
// refreshing the cache: the owner at this moment, so a reused
// port is judged by its new program, never its old one.
func (o *owners) udpFresh(source netip.AddrPort) programOwner {
	owner := lookOwner(true, source)
	o.mu.Lock()
	if o.seen == nil || len(o.seen) >= maxOwners {
		o.seen = map[netip.AddrPort]ownerEntry{}
	}
	o.seen[source] = ownerEntry{owner: owner, at: time.Now()}
	o.mu.Unlock()
	return owner
}

// lookOwner is findOwner, the zero identity when it finds none.
func lookOwner(udp bool, source netip.AddrPort) programOwner {
	owner, err := findOwner(udp, source)
	if err != nil {
		logx.Debug("TUN: no program found for source=%s udp=%v err=%s", source, udp, logx.Err(err))
		return programOwner{}
	}
	return owner
}

// lookProgram is findProgram, "" when it finds none.
func lookProgram(udp bool, source netip.AddrPort) string {
	path, err := findProgram(udp, source)
	if err != nil {
		logx.Debug("TUN: no program found for source=%s udp=%v err=%s", source, udp, logx.Err(err))
		return ""
	}
	return path
}

// programSet is the session's programs that skip the VPN.
func (s *session) programSet() programSet {
	if p := s.programs.Load(); p != nil {
		return *p
	}
	return programSet{}
}

// setPrograms replaces the programs that skip the VPN: for the TCP
// connections that open from now on, and every UDP flow, which is judged
// again (a program just added may call at once; one just removed stops).
func (s *session) setPrograms(programs []tunapi.Program, mode string) {
	set := newProgramSet(programs, mode)
	s.programs.Store(&set)
	// The DNS filters trust skipped programs by path; a mid-session
	// update must reach them too, or a newly skipped engine's DNS stays
	// blocked and a removed program keeps its exemption.
	s.mu.Lock()
	s.trusted = []string{s.self, s.client}
	if mode == "" || mode == tunapi.ProgramsSkip {
		for _, p := range programs {
			if p.Path != "" {
				s.trusted = append(s.trusted, p.Path)
			}
		}
	}
	s.refreshFiltersLocked()
	s.mu.Unlock()
	if s.dev != nil {
		s.dev.ResetFlows()
	}
	if set.only {
		logx.Info("TUN: per-app only mode count=%d (only these programs use the VPN)", set.size())
	} else {
		logx.Info("TUN: programs that skip the VPN count=%d", set.size())
	}
}

// directTCP reports whether the TCP connection from source is sent
// directly: its program's whole traffic skips the VPN.
func (s *session) directTCP(source netip.AddrPort) bool {
	set := s.programSet()
	if set.only {
		// BUILD 2063 (O-2): only listed programs use the VPN; an
		// identified unlisted program goes direct — that is the
		// mode's contract, stated in the UI. An UNIDENTIFIED
		// program fails closed into the VPN: not knowing whose
		// traffic it is must never send it outside.
		path := lookProgram(false, source)
		if path == "" {
			return false
		}
		if _, ok := set.lookupPath(path); ok {
			return false
		}
		logx.Debug("TUN: program=%s connects directly (per-app only mode)", programName(path))
		return true
	}
	if set.size() == 0 {
		return false
	}
	path := lookProgram(false, source)
	name := programName(path)
	if udpOnly, ok := set.lookupPath(path); ok && !udpOnly {
		logx.Debug("TUN: program=%s connects directly", name)
		return true
	}
	return false
}

// takeUDP decides on a port's first UDP packet to dst: it starts a flow when
// it goes anywhere (udpRoute).
func (s *session) takeUDP(source, dst netip.AddrPort) bool {
	return s.udpRoute(source, dst) != udpRefused
}

// callLike reports whether UDP to dst looks like a call or a game: to an
// address on the internet (a fake one stands for a name), and not QUIC
// (443), DNS (53, 853), or the clock (123).
func callLike(dst netip.AddrPort) bool {
	switch dst.Port() {
	case 53, 123, 443, 853:
		return false
	}
	addr := dst.Addr().Unmap()
	return addr.IsGlobalUnicast() && !addr.IsPrivate()
}

// tellRefused tells the core, once per program in the session, that a
// program's UDP that looks like a call or a game was refused (protocol 2),
// with the program's executable. Until the TUN is routed the core waits for
// its replies, so nothing is sent then; the next refused packet tells it.
func (s *session) tellRefused(name, path string) {
	if s.protocol < 2 || !s.live.Load() {
		return
	}
	key := strings.ToLower(name)
	s.toldMu.Lock()
	if s.told[key] {
		s.toldMu.Unlock()
		return
	}
	if s.told == nil {
		s.told = map[string]bool{}
	}
	s.told[key] = true
	s.toldMu.Unlock()
	logx.Info("TUN: UDP of program=%s refused (Mozilla does not carry its port)", name)
	// Off the packet path: the core may be slow to read.
	go func() { _ = s.owner.Send(tunapi.Message{Type: tunapi.TypeUDPRefused, Program: name, Path: path}) }()
}
