package service

import (
	"fmt"
	"testing"
	"time"
)

// REPAIR 2091 round 2 (Low, M14 residue): traffic proof
// expires at provenMaxAge instead of keeping Connected forever
// under a silently dead tunnel.
func TestTrafficProvenExpires(t *testing.T) {
	d := &Daemon{}
	engine := &proxyEngine{}
	d.engine = engine
	d.markProven(engine)
	if !d.trafficProven(engine) {
		t.Fatal("fresh proof not reported")
	}
	d.mu.Lock()
	d.provenAt = d.provenAt.Add(-provenMaxAge - time.Second)
	d.mu.Unlock()
	if d.trafficProven(engine) {
		t.Fatal("expired proof still reported as Connected")
	}
	d.mu.Lock()
	cleared := d.provenEngine == nil && d.provenAt.IsZero()
	renewalDue := !d.proofRetryAt.IsZero()
	d.mu.Unlock()
	if !cleared {
		t.Fatal("expired proof was ignored but not cleared")
	}
	if !renewalDue {
		t.Fatal("expired proof did not schedule a renewal test")
	}
	// A renewed proof works again and cancels the renewal.
	d.markProven(engine)
	if !d.trafficProven(engine) {
		t.Fatal("renewed proof not reported")
	}
	d.mu.Lock()
	renewalDue = !d.proofRetryAt.IsZero()
	d.mu.Unlock()
	if renewalDue {
		t.Fatal("renewed proof left a renewal test scheduled")
	}
}

// Proof is cleared on a network change and when the proxy is
// turned off; clearProven for another engine leaves it, and
// clearProven(nil) withdraws any proof (engine stop wiring).
func TestTrafficProvenClearedOnNetworkChangeAndOff(t *testing.T) {
	d := &Daemon{}
	engine := &proxyEngine{}
	d.engine = engine

	d.markProven(engine)
	d.clearProven(&proxyEngine{})
	if !d.trafficProven(engine) {
		t.Fatal("clearProven for another engine cleared this proof")
	}
	d.networkChange(false)
	if d.trafficProven(engine) {
		t.Fatal("proof survived a network change")
	}

	d.markProven(engine)
	d.setOn(false)
	if d.trafficProven(engine) {
		t.Fatal("proof survived turning the proxy off")
	}

	d.off = false
	d.markProven(engine)
	d.clearProven(nil)
	if d.trafficProven(engine) {
		t.Fatal("clearProven(nil) did not withdraw the proof")
	}
}

// REPAIR 2091 round 2 (Low): pruning a legacy flooded
// revocation file keeps the latest expiries and the cap, in
// one sort instead of a scan per eviction.
func TestPruneSignedOutLegacyFlood(t *testing.T) {
	now := time.Now()
	const flood = 50000
	set := make(map[string]time.Time, flood)
	for i := range flood {
		set[fmt.Sprintf("tok%d", i)] = now.Add(time.Duration(i) * time.Second)
	}
	if !pruneSignedOut(set, now) {
		t.Fatal("prune reported no change on a flooded set")
	}
	if len(set) != maxSignedOut {
		t.Fatalf("set size = %d, want %d", len(set), maxSignedOut)
	}
	if _, ok := set[fmt.Sprintf("tok%d", flood-1)]; !ok {
		t.Fatal("latest-expiring revocation evicted")
	}
	if _, ok := set[fmt.Sprintf("tok%d", flood-maxSignedOut-1)]; ok {
		t.Fatal("an earliest-expiring revocation was kept past the cap")
	}
	if pruneSignedOut(set, now) {
		t.Fatal("prune of an already-pruned set reported a change")
	}
}

// REPAIR 2091 round 2 (Low): deny-local applies to every
// unauthenticated SOCKS listener (explicit no_auth included,
// in any mode), not only system-proxy "set" mode; the phone's
// private-dashboard boundary is the one exception, and an
// authenticated listener keeps local access.
func TestDenyLocalListenerWiring(t *testing.T) {
	for _, c := range []struct {
		user             string
		privateDashboard bool
		want             bool
	}{
		{"", false, true},  // no_auth / set-mode waiver / none configured
		{"", true, false},  // phone private dashboard: per-app routing is the boundary
		{"u", false, false}, // authenticated: local access is the login holder's
		{"u", true, false},
	} {
		if got := denyLocalListener(c.user, c.privateDashboard); got != c.want {
			t.Errorf("denyLocalListener(%q, %v) = %v, want %v", c.user, c.privateDashboard, got, c.want)
		}
	}
}
