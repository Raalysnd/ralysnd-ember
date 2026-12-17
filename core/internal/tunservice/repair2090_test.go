package tunservice

import (
	"context"
	"errors"
	"io"
	"net/netip"
	"sync"
	"testing"

	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
)

// B3: a duplicate route must not kill a healthy TUN, route after close
// fails, and close racing route removes the filters route installed.
func TestSessionRouteCloseRaceAndDuplicate(t *testing.T) {
	for range 50 {
		dev := &fakeDevice{}
		var filtersClosed int
		var mu sync.Mutex
		srv := NewServer(Config{Version: "1", Self: `C:\svc\firefox-vpn-tun.exe`})
		srv.startFilters = func(uint32, uint64, []string, bool) (io.Closer, error) {
			return closerFunc(func() error { mu.Lock(); filtersClosed++; mu.Unlock(); return nil }), nil
		}
		ctx, cancel := context.WithCancel(context.Background())
		sess := &session{server: srv, dev: dev, index: 42, luid: 7, self: srv.cfg.Self, client: `C:\app\core\firefox-vpn-core.exe`, ctx: ctx, cancel: cancel}
		var wg sync.WaitGroup
		wg.Add(2)
		go func() { defer wg.Done(); _ = sess.route() }()
		go func() { defer wg.Done(); sess.close() }()
		wg.Wait()
		sess.close()
		mu.Lock()
		closed := filtersClosed
		mu.Unlock()
		if dev.started.Load() && closed == 0 {
			t.Fatal("filters leaked after route/close race")
		}
		if err := sess.route(); err == nil {
			t.Fatal("route after close succeeded")
		}
	}
	// Duplicate route is a no-op success.
	dev := &fakeDevice{}
	srv := NewServer(Config{Version: "1", Self: "svc"})
	srv.startFilters = func(uint32, uint64, []string, bool) (io.Closer, error) {
		return closerFunc(func() error { return nil }), nil
	}
	ctx, cancel := context.WithCancel(context.Background())
	sess := &session{server: srv, dev: dev, index: 1, luid: 2, ctx: ctx, cancel: cancel}
	if err := sess.route(); err != nil {
		t.Fatal(err)
	}
	if err := sess.route(); err != nil {
		t.Fatalf("duplicate route: %v", err)
	}
	sess.close()
}

type closerFunc func() error

func (f closerFunc) Close() error { return f() }

// B5: client identity — known exe in the recorded app folder only,
// matching its install-time hash pin (REPAIR 2091, High 4).
func TestClientIdentity(t *testing.T) {
	oldHash := hashClientFile
	hashClientFile = func(string) (string, error) { return "aa", nil }
	defer func() { hashClientFile = oldHash }()
	s := NewServer(Config{
		Self:                  `C:\Program Files\Firefox VPN\firefox-vpn-tun.exe`,
		RequireClientIdentity: true,
		ClientDir:             `C:\Apps\Ember\core`,
		InstallDir:            `C:\Program Files\Firefox VPN`,
		ClientHashes: map[string]string{
			"firefox-vpn-core.exe": "aa",
			"ember-tun-bridge.exe": "aa",
			"firefox-vpn-tun.exe":  "aa",
		},
	})
	for path, want := range map[string]bool{
		`C:\Apps\Ember\core\firefox-vpn-core.exe`:          true,
		`C:\Apps\Ember\core\ember-tun-bridge.exe`:          true,
		`C:\Program Files\Firefox VPN\firefox-vpn-tun.exe`: true,
		`C:\Users\x\Downloads\firefox-vpn-core.exe`:        false,
		`C:\Apps\Ember\core\evil.exe`:                      false,
		`C:\Apps\Ember\core\sub\firefox-vpn-core.exe`:      false,
	} {
		if got := s.clientIdentityOK(path); got != want {
			t.Errorf("clientIdentityOK(%q) = %v, want %v", path, got, want)
		}
	}
}

// H25: a path-named program matches only that exact executable; an
// unidentified program in only-mode fails closed into the VPN.
func TestProgramPathExactAndOnlyFailClosed(t *testing.T) {
	set := newProgramSet([]tunapi.Program{{Name: "steam.exe", Path: `C:\Steam\steam.exe`}}, tunapi.ProgramsSkip)
	if _, ok := set.lookupPath(`C:\Users\x\Downloads\steam.exe`); ok {
		t.Fatal("same-named program elsewhere matched a path entry")
	}
	if _, ok := set.lookupPath(`c:/steam/STEAM.EXE`); !ok {
		t.Fatal("exact path (case/separator-insensitive) did not match")
	}
	only := &session{}
	setOnly := programSet{names: map[string]bool{}, paths: map[string]bool{}, only: true}
	only.programs.Store(&setOnly)
	old := findProgram
	findProgram = func(bool, netip.AddrPort) (string, error) { return "", errors.New("unknown") }
	defer func() { findProgram = old }()
	if only.directTCP(netip.MustParseAddrPort("198.18.0.2:1234")) {
		t.Fatal("unidentified program went direct in only-mode")
	}
}

// Medium: only IPv6-plausible open errors retry without IPv6.
func TestIPv6DisabledError(t *testing.T) {
	if !ipv6DisabledError(errors.New("set ipv6 address: Element not found.")) {
		t.Fatal("ipv6 error not recognised")
	}
	if ipv6DisabledError(errors.New("access denied")) {
		t.Fatal("unrelated error would retry without IPv6")
	}
}

// B5 residual: a legacy install with NO recorded ClientDir fails
// closed for every client — name-only identity from any folder
// is the hole — and a service copy outside its install folder
// does not make its own folder trusted.
func TestClientIdentityFailsClosedWithoutRecordedDir(t *testing.T) {
	legacy := NewServer(Config{
		Self:                  `C:\Program Files\Firefox VPN\firefox-vpn-tun.exe`,
		RequireClientIdentity: true,
		InstallDir:            `C:\Program Files\Firefox VPN`,
	})
	for _, path := range []string{
		`C:\Apps\Ember\core\firefox-vpn-core.exe`,
		`C:\Program Files\Firefox VPN\firefox-vpn-tun.exe`,
		`C:\Users\x\Downloads\firefox-vpn-core.exe`,
	} {
		if legacy.clientIdentityOK(path) {
			t.Errorf("legacy (no ClientDir) accepted %q, want fail closed", path)
		}
	}
	// A relative or root ClientDir is not a recorded folder.
	for _, dir := range []string{`Apps\Ember`, `C:\`, `C:`} {
		s := NewServer(Config{
			Self:                  `C:\Program Files\Firefox VPN\firefox-vpn-tun.exe`,
			RequireClientIdentity: true,
			ClientDir:             dir,
			InstallDir:            `C:\Program Files\Firefox VPN`,
		})
		if s.clientIdentityOK(`C:\Apps\Ember\core\firefox-vpn-core.exe`) {
			t.Errorf("ClientDir %q accepted a client, want fail closed", dir)
		}
	}
	// Service copy in a user-writable folder: its neighbours are
	// not trusted even with a recorded ClientDir elsewhere.
	oldHash := hashClientFile
	hashClientFile = func(string) (string, error) { return "aa", nil }
	defer func() { hashClientFile = oldHash }()
	moved := NewServer(Config{
		Self:                  `C:\Users\x\Downloads\firefox-vpn-tun.exe`,
		RequireClientIdentity: true,
		ClientDir:             `C:\Apps\Ember\core`,
		InstallDir:            `C:\Program Files\Firefox VPN`,
		ClientHashes:          map[string]string{"ember-tun-bridge.exe": "aa"},
	})
	if moved.clientIdentityOK(`C:\Users\x\Downloads\firefox-vpn-tun.exe`) {
		t.Error("a client beside a moved service copy was trusted")
	}
	if !moved.clientIdentityOK(`C:\Apps\Ember\core\ember-tun-bridge.exe`) {
		t.Error("the recorded app folder must still be accepted")
	}
	// A ..-dressed path is the folder it resolves to.
	recorded := NewServer(Config{
		Self:                  `C:\Program Files\Firefox VPN\firefox-vpn-tun.exe`,
		RequireClientIdentity: true,
		ClientDir:             `C:\Apps\Ember\core`,
		InstallDir:            `C:\Program Files\Firefox VPN`,
	})
	if recorded.clientIdentityOK(`C:\Apps\Ember\core\..\..\Downloads\firefox-vpn-core.exe`) {
		t.Error("a .. path out of the app folder was accepted as inside it")
	}
}
