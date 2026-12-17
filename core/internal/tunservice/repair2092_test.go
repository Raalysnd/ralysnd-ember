package tunservice

import (
	"context"
	"errors"
	"io"
	"net/netip"
	"sync/atomic"
	"testing"

	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
)

// REPAIR 2092 (D-M2): stale ownership proof — marker, registry
// Owner, and ClientDir all surviving a real Firefox VPN install
// over Ember's legacy one — no longer classifies the foreign
// binary in the legacy folder as Ember's. The proof must be
// bound to the live binary.
func TestStaleLegacyProofIsForeign(t *testing.T) {
	const (
		serviceDir = `C:\Program Files\Ralysnd Ember\TunService`
		root       = `C:\Program Files\Ralysnd Ember`
		legacy     = `C:\Program Files\Firefox VPN`
	)
	stale := ownershipProof{
		BinaryPath:        legacy + `\firefox-vpn-tun.exe`,
		Marker:            true,
		RegistryOwner:     true,
		ClientDirRecorded: true,
		// BinaryBound false: the live binary is not Ember's.
	}
	if got := classifyService(stale, serviceDir, root, legacy); got != ownershipForeign {
		t.Fatalf("stale proof classified %v, want foreign", got)
	}
	bound := stale
	bound.BinaryBound = true
	if got := classifyService(bound, serviceDir, root, legacy); got != ownershipLegacyEmber {
		t.Fatalf("bound proof classified %v, want legacy Ember", got)
	}
	if !binaryBranded([]byte("...Ralysnd Ember TUN...")) {
		t.Fatal("Ember-branded binary not recognised")
	}
	if binaryBranded([]byte("Firefox VPN TUN")) {
		t.Fatal("foreign binary recognised as Ember-branded")
	}
	// Legacy folder cleanup: proven, or marker + bound exe;
	// a stale marker alone never cleans.
	for _, tc := range []struct {
		proven, marker, bound, want bool
	}{
		{true, false, false, true},
		{false, true, true, true},
		{false, true, false, false},
		{false, false, true, false},
		{false, false, false, false},
	} {
		if got := legacyCleanupAllowed(tc.proven, tc.marker, tc.bound); got != tc.want {
			t.Errorf("legacyCleanupAllowed(%v,%v,%v) = %v, want %v",
				tc.proven, tc.marker, tc.bound, got, tc.want)
		}
	}
}

// REPAIR 2092 (B-L2): a superseded filter set whose Close fails
// at refresh is kept and retried at session close — its permits
// (a removed skipped program's DNS egress included) are never
// silently leaked, and closeComplete stays false while it is
// still unclosed.
func TestFilterRefreshKeepsFailedCloseForRetry(t *testing.T) {
	oldWait := closeRetryWait
	closeRetryWait = 0
	defer func() { closeRetryWait = oldWait }()

	var oldCloses atomic.Int32
	oldFilters := closerFunc(func() error {
		// Fail the refresh-time retries; succeed when the
		// session close retries.
		if oldCloses.Add(1) <= closeAttempts {
			return errors.New("filter engine busy")
		}
		return nil
	})
	var starts atomic.Int32
	srv := NewServer(Config{Version: "1", Self: `C:\svc\firefox-vpn-tun.exe`})
	srv.startFilters = func(uint32, uint64, []string, bool) (io.Closer, error) {
		if starts.Add(1) == 1 {
			return oldFilters, nil
		}
		return closerFunc(func() error { return nil }), nil
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	sess := &session{
		server: srv, dev: &fakeDevice{}, index: 42, luid: 7,
		self: srv.cfg.Self, client: `C:\app\core\firefox-vpn-core.exe`,
		ctx: ctx, cancel: cancel,
	}
	if err := sess.route(); err != nil {
		t.Fatal(err)
	}
	sess.mu.Lock()
	sess.refreshFiltersLocked()
	pending := len(sess.pendingFilterCloses)
	sess.mu.Unlock()
	if pending != 1 {
		t.Fatalf("pending filter closes after failed refresh close: %d, want 1", pending)
	}
	if sess.closeComplete() {
		t.Fatal("session reported close-complete with a superseded filter set unclosed")
	}
	sess.close()
	if !sess.closeComplete() {
		t.Fatal("session close did not retry and finish the superseded filter set")
	}
	if got := oldCloses.Load(); got != closeAttempts+1 {
		t.Fatalf("old filter close attempts: %d, want %d", got, closeAttempts+1)
	}
}

// REPAIR 2092 (B-L2): a filter-refresh start failure is retried
// before the stale set is left in place.
func TestFilterRefreshRetriesStart(t *testing.T) {
	oldWait := closeRetryWait
	closeRetryWait = 0
	defer func() { closeRetryWait = oldWait }()

	var starts atomic.Int32
	srv := NewServer(Config{Version: "1", Self: "svc"})
	srv.startFilters = func(uint32, uint64, []string, bool) (io.Closer, error) {
		// Route's start, then two refresh failures, then success.
		if n := starts.Add(1); n == 2 || n == 3 {
			return nil, errors.New("filter engine busy")
		}
		return closerFunc(func() error { return nil }), nil
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	sess := &session{
		server: srv, dev: &fakeDevice{}, index: 1, luid: 2,
		ctx: ctx, cancel: cancel,
	}
	if err := sess.route(); err != nil {
		t.Fatal(err)
	}
	sess.mu.Lock()
	sess.refreshFiltersLocked()
	sess.mu.Unlock()
	if got := starts.Load(); got != 4 {
		t.Fatalf("filter starts: %d, want 4 (route + 2 failures + success)", got)
	}
	sess.close()
	if !sess.closeComplete() {
		t.Fatal("session did not close completely")
	}
}

// REPAIR 2092 (C low8): the relay's per-flow program-list
// lookup cache — direct verdicts stay direct across packets
// without re-running lookupPath, and replacing the program
// list (a fresh set instance) applies on the very next
// packet, as does re-adding the program.
func TestRelayLookupCache2092(t *testing.T) {
	fakeOwners(t, map[uint16]string{1000: `C:\Games\Game.exe`})
	s, _ := coreSession(t, tunapi.Program{Name: "game.exe"})
	r := &udpRelay{sess: s, source: port(1000)}
	dst := netip.MustParseAddrPort("1.2.3.4:3478")
	if got := r.route(dst); got != udpDirect {
		t.Fatalf("listed program route = %v, want direct", got)
	}
	if !r.lookupKnown || !r.lookupOK {
		t.Fatal("lookup cache not populated after first packet")
	}
	cachedSet := r.lookupSet
	if got := r.route(dst); got != udpDirect {
		t.Fatalf("second packet route = %v, want direct (cached)", got)
	}
	if r.lookupSet != cachedSet {
		t.Fatal("lookup cache set instance changed without a list replacement")
	}
	s.setPrograms([]tunapi.Program{{Name: "other.exe"}}, "")
	if got := r.route(dst); got == udpDirect {
		t.Fatal("removed program still direct — list replacement did not invalidate the cache")
	}
	s.setPrograms([]tunapi.Program{{Name: "game.exe"}}, "")
	if got := r.route(dst); got != udpDirect {
		t.Fatalf("re-added program route = %v, want direct", got)
	}
}
