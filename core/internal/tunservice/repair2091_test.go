package tunservice

import (
	"errors"
	"io"
	"net/netip"
	"testing"
	"time"

	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
)

// REPAIR 2091 (High 2): ownership classification — Ember's
// folder and root are Ember's, the legacy folder only with
// proof, everything else foreign.
func TestClassifyServiceOwnership(t *testing.T) {
	const (
		serviceDir = `C:\Program Files\Ralysnd Ember\TunService`
		root       = `C:\Program Files\Ralysnd Ember`
		legacy     = `C:\Program Files\Firefox VPN`
	)
	cases := []struct {
		name  string
		proof ownershipProof
		want  serviceOwnership
	}{
		{"ember service folder", ownershipProof{BinaryPath: serviceDir + `\firefox-vpn-tun.exe`}, ownershipEmber},
		{"ember root", ownershipProof{BinaryPath: root + `\core\firefox-vpn-tun.exe`}, ownershipEmber},
		{"case and separators", ownershipProof{BinaryPath: `c:/program files/ralysnd ember/tunservice/firefox-vpn-tun.exe`}, ownershipEmber},
		{"legacy with marker", ownershipProof{BinaryPath: legacy + `\firefox-vpn-tun.exe`, Marker: true, BinaryBound: true}, ownershipLegacyEmber},
		{"legacy with registry owner", ownershipProof{BinaryPath: legacy + `\firefox-vpn-tun.exe`, RegistryOwner: true, BinaryBound: true}, ownershipLegacyEmber},
		{"legacy with client dir", ownershipProof{BinaryPath: legacy + `\firefox-vpn-tun.exe`, ClientDirRecorded: true, BinaryBound: true}, ownershipLegacyEmber},
		{"legacy without proof is foreign", ownershipProof{BinaryPath: legacy + `\firefox-vpn-tun.exe`}, ownershipForeign},
		{"elsewhere with marker is foreign", ownershipProof{BinaryPath: `C:\Users\x\firefox-vpn-tun.exe`, Marker: true, RegistryOwner: true}, ownershipForeign},
		{"root lookalike", ownershipProof{BinaryPath: `C:\Program Files\Ralysnd Ember Evil\firefox-vpn-tun.exe`}, ownershipForeign},
		{"dotdot escape", ownershipProof{BinaryPath: `C:\Program Files\Ralysnd Ember\..\Firefox VPN\firefox-vpn-tun.exe`}, ownershipForeign},
		{"empty", ownershipProof{}, ownershipForeign},
	}
	for _, tc := range cases {
		if got := classifyService(tc.proof, serviceDir, root, legacy); got != tc.want {
			t.Errorf("%s: classify = %v, want %v", tc.name, got, tc.want)
		}
	}
}

func TestParseServiceBinaryPath(t *testing.T) {
	cases := map[string]string{
		`"C:\Program Files\Ralysnd Ember\TunService\firefox-vpn-tun.exe" service`: `C:\Program Files\Ralysnd Ember\TunService\firefox-vpn-tun.exe`,
		`C:\Program Files\Firefox VPN\firefox-vpn-tun.exe service`:                 `C:\Program Files\Firefox VPN\firefox-vpn-tun.exe`,
		`C:\tools\firefox-vpn-tun.EXE`:                                             `C:\tools\firefox-vpn-tun.EXE`,
		``:                                                                         ``,
		`  "C:\a b\svc.exe"  `:                                                     `C:\a b\svc.exe`,
	}
	for in, want := range cases {
		if got := parseServiceBinaryPath(in); got != want {
			t.Errorf("parse %q = %q, want %q", in, got, want)
		}
	}
}

// REPAIR 2091 (High 4): a client in the right folder with the
// wrong bytes (or no pin) is refused.
func TestClientHashPin(t *testing.T) {
	oldHash := hashClientFile
	defer func() { hashClientFile = oldHash }()
	hashes := map[string]string{`C:\Apps\Ember\core\ember-tun-bridge.exe`: "aa"}
	hashClientFile = func(path string) (string, error) {
		if h, ok := hashes[path]; ok {
			return h, nil
		}
		return "bb", nil
	}
	base := Config{
		Self:                  `C:\Program Files\Ralysnd Ember\TunService\firefox-vpn-tun.exe`,
		RequireClientIdentity: true,
		ClientDir:             `C:\Apps\Ember\core`,
		InstallDir:            `C:\Program Files\Ralysnd Ember\TunService`,
	}
	pinned := NewServer(Config{
		Self:                  base.Self,
		RequireClientIdentity: true,
		ClientDir:             base.ClientDir,
		InstallDir:            base.InstallDir,
		ClientHashes:          map[string]string{"ember-tun-bridge.exe": "aa", "firefox-vpn-core.exe": "aa"},
	})
	if !pinned.clientIdentityOK(`C:\Apps\Ember\core\ember-tun-bridge.exe`) {
		t.Fatal("pinned client refused")
	}
	if pinned.clientIdentityOK(`C:\Apps\Ember\core\firefox-vpn-core.exe`) {
		t.Fatal("planted same-named client with wrong bytes accepted")
	}
	unpinned := NewServer(base)
	if unpinned.clientIdentityOK(`C:\Apps\Ember\core\ember-tun-bridge.exe`) {
		t.Fatal("client with no pin accepted")
	}
	// The TUN exe beside the service compares with the running
	// service file (both hash "bb" here), so a service update
	// does not lock out its own removal.
	if !pinned.clientIdentityOK(`C:\Program Files\Ralysnd Ember\TunService\firefox-vpn-tun.exe`) {
		t.Fatal("service's own executable refused beside itself")
	}
}

// REPAIR 2091 (Medium 15), round 2: a reused port is re-judged
// by its new program — at the next owner revalidation (ownerTTL)
// and, for a new flow, on its first packet (see the round-2
// relay tests). The judging cache alone never sends a packet
// direct; the relay's fresh lookup does that.
func TestUDPOwnerCachePortReuse(t *testing.T) {
	owner := programOwner{pid: 111, path: `C:\Games\steam.exe`}
	old := findOwner
	findOwner = func(bool, netip.AddrPort) (programOwner, error) { return owner, nil }
	defer func() { findOwner = old }()

	s, _ := coreSession(t, tunapi.Program{Name: "steam.exe"})
	source := port(51000)
	dst := netip.MustParseAddrPort("203.0.113.7:27015")
	if got := s.udpRoute(source, dst); got != udpDirect {
		t.Fatalf("listed program verdict = %v, want direct", got)
	}
	// The port is reused by another program; once the cached
	// identity ages past ownerTTL it is revalidated and the
	// new program does not inherit the direct verdict.
	owner = programOwner{pid: 222, path: `C:\Users\x\Downloads\other.exe`}
	s.owners.mu.Lock()
	entry := s.owners.seen[source]
	entry.at = entry.at.Add(-2 * ownerTTL)
	s.owners.seen[source] = entry
	s.owners.mu.Unlock()
	if got := s.udpRoute(source, dst); got == udpDirect {
		t.Fatal("reused port inherited the previous program's direct verdict")
	}
}

// REPAIR 2091 (Low): name/pattern entries pin to the first
// full path/folder in skip mode; only mode keeps basename
// matching (failing safe into the VPN).
func TestProgramNamePinning(t *testing.T) {
	set := newProgramSet([]tunapi.Program{{Name: "steam.exe"}}, "")
	if _, ok := set.lookupPath(`C:\Games\Steam\steam.exe`); !ok {
		t.Fatal("first steam.exe did not match")
	}
	if _, ok := set.lookupPath(`C:\Users\x\Downloads\steam.exe`); ok {
		t.Fatal("lookalike steam.exe matched after pinning")
	}
	if _, ok := set.lookupPath(`c:\games\steam\STEAM.EXE`); !ok {
		t.Fatal("pinned steam.exe stopped matching")
	}

	patterns := newProgramSet([]tunapi.Program{{Name: "steam*"}}, "")
	if _, ok := patterns.lookupPath(`C:\Games\Steam\steamwebhelper.exe`); !ok {
		t.Fatal("first pattern match failed")
	}
	if _, ok := patterns.lookupPath(`C:\Games\Steam\bin\steamhelper.exe`); !ok {
		t.Fatal("pattern helper below the pinned folder did not match")
	}
	if _, ok := patterns.lookupPath(`C:\Users\x\steam.exe`); ok {
		t.Fatal("pattern lookalike in another folder matched")
	}

	only := newProgramSet([]tunapi.Program{{Name: "steam.exe"}}, tunapi.ProgramsOnly)
	if _, ok := only.lookupPath(`C:\Games\Steam\steam.exe`); !ok {
		t.Fatal("only-mode first match failed")
	}
	if _, ok := only.lookupPath(`D:\Moved\steam.exe`); !ok {
		t.Fatal("only-mode must keep basename matching (fail safe into the VPN)")
	}

	// A path entry decides its name: no basename fallback.
	byPath := newProgramSet([]tunapi.Program{
		{Name: "steam.exe"},
		{Path: `C:\Games\Steam\steam.exe`},
	}, "")
	if _, ok := byPath.lookupPath(`C:\Users\x\steam.exe`); ok {
		t.Fatal("name entry reopened basename matching beside a path entry")
	}
}

// REPAIR 2091 (Low): session close retries a failing device
// and filter close instead of consuming the cleanup.
type flakyCloser struct {
	failures int
	closes   int
}

func (f *flakyCloser) Close() error {
	f.closes++
	if f.failures > 0 {
		f.failures--
		return errors.New("transient")
	}
	return nil
}

func TestSessionCloseRetry(t *testing.T) {
	oldWait := closeRetryWait
	closeRetryWait = time.Millisecond
	defer func() { closeRetryWait = oldWait }()

	dev := &flakyDevice{flakyCloser: flakyCloser{failures: 2}}
	filters := &flakyCloser{failures: 1}
	s := &session{dev: dev, filters: filters}
	s.close()
	if dev.closes != 3 || filters.closes != 2 {
		t.Fatalf("closes dev=%d filters=%d, want 3/2 (retried)", dev.closes, filters.closes)
	}
	if !s.devClosed || !s.filtersClosed {
		t.Fatal("successful retry did not mark closed")
	}
	s.close()
	if dev.closes != 3 || filters.closes != 2 {
		t.Fatal("second close re-closed a closed session")
	}

	// A close that keeps failing stays retryable.
	stuck := &flakyDevice{flakyCloser: flakyCloser{failures: 99}}
	s2 := &session{dev: stuck}
	s2.close()
	if s2.devClosed {
		t.Fatal("failed close marked closed; cleanup consumed")
	}
	stuck.failures = 0
	s2.close()
	if !s2.devClosed {
		t.Fatal("later close did not retry the failed device close")
	}
}

type flakyDevice struct {
	flakyCloser
}

func (d *flakyDevice) Interface() (string, uint32, uint64, error) { return "test", 1, 1, nil }
func (d *flakyDevice) Start() error                               { return nil }
func (d *flakyDevice) ResetFlows()                                {}

var _ io.Closer = (*flakyCloser)(nil)
