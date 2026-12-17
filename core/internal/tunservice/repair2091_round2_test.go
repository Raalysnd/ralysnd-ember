package tunservice

import (
	"net/netip"
	"sync/atomic"
	"testing"
	"time"

	"github.com/armanlife/firefox-vpn-client/core/internal/tunapi"
)

// REPAIR 2091 round 2 (Medium 15 perf): a direct UDP flow's
// owner is looked up once per flow and revalidated at most once
// per ownerTTL — never per packet. A new flow is judged fresh,
// and a pid/path change is re-judged at revalidation.
func TestUDPFlowOwnerCachedPerFlow(t *testing.T) {
	owner := programOwner{pid: 111, path: `C:\Games\steam.exe`}
	var lookups atomic.Int32
	old := findOwner
	findOwner = func(bool, netip.AddrPort) (programOwner, error) {
		lookups.Add(1)
		return owner, nil
	}
	defer func() { findOwner = old }()

	s, _ := coreSession(t, tunapi.Program{Name: "steam.exe"})
	source := port(51001)
	dst := netip.MustParseAddrPort("203.0.113.7:27015")
	flow := &udpRelay{sess: s, source: source}
	for range 100 {
		if got := flow.route(dst); got != udpDirect {
			t.Fatalf("listed program verdict = %v, want direct", got)
		}
	}
	if n := lookups.Load(); n != 1 {
		t.Fatalf("%d owner lookups for 100 packets of one flow, want 1", n)
	}

	// The port is taken over by another program mid-flow: the
	// cached identity holds only until ownerTTL, then the new
	// pid/path is re-judged and does not go direct.
	owner = programOwner{pid: 222, path: `C:\Users\x\Downloads\other.exe`}
	if got := flow.route(dst); got != udpDirect || lookups.Load() != 1 {
		t.Fatalf("within TTL: verdict %v lookups %d, want direct/1 (bounded cache)", got, lookups.Load())
	}
	flow.ownerAt = flow.ownerAt.Add(-2 * ownerTTL)
	if got := flow.route(dst); got == udpDirect {
		t.Fatal("reused port kept the direct verdict after revalidation")
	}
	if n := lookups.Load(); n != 2 {
		t.Fatalf("%d lookups after revalidation, want 2", n)
	}

	// A new flow on the same port is judged fresh on its first
	// packet, even while the shared owner cache is still warm:
	// it never inherits the previous flow's program.
	owner = programOwner{pid: 111, path: `C:\Games\steam.exe`}
	if got := s.udpRoute(source, dst); got == udpDirect {
		t.Fatal("judging cache should still hold the other program here")
	}
	newFlow := &udpRelay{sess: s, source: source}
	if got := newFlow.route(dst); got != udpDirect {
		t.Fatalf("new flow verdict = %v, want direct for the program that owns the port now", got)
	}
	if n := lookups.Load(); n != 3 {
		t.Fatalf("%d lookups, want 3 (new flow looked up fresh)", n)
	}
}

// Only-mode's direct verdict for an unlisted program is cached
// per flow the same way (it was the other per-packet scan).
func TestUDPOnlyModeOwnerCachedPerFlow(t *testing.T) {
	var lookups atomic.Int32
	old := findOwner
	findOwner = func(bool, netip.AddrPort) (programOwner, error) {
		lookups.Add(1)
		return programOwner{pid: 333, path: `C:\Games\game.exe`}, nil
	}
	defer func() { findOwner = old }()

	s, _ := coreSession(t)
	s.setPrograms([]tunapi.Program{{Name: "steam.exe"}}, tunapi.ProgramsOnly)
	flow := &udpRelay{sess: s, source: port(51002)}
	dst := netip.MustParseAddrPort("203.0.113.7:27015")
	for range 50 {
		if got := flow.route(dst); got != udpDirect {
			t.Fatalf("unlisted program in only mode = %v, want direct", got)
		}
	}
	if n := lookups.Load(); n != 1 {
		t.Fatalf("%d owner lookups for 50 packets, want 1", n)
	}
}

// REPAIR 2091 round 2 (Low): a session whose close keeps
// failing stays referenced and is retried until it completes;
// it is not dropped with its adapter/filters still installed.
func TestSessionCloseRetryKeepsReference(t *testing.T) {
	oldWait, oldDelay := closeRetryWait, sessionCloseRetryDelay
	closeRetryWait = time.Millisecond
	sessionCloseRetryDelay = time.Millisecond
	defer func() { closeRetryWait, sessionCloseRetryDelay = oldWait, oldDelay }()

	// Fails the first close's 3 attempts and one more, then
	// succeeds on the background retry.
	dev := &flakyDevice{flakyCloser: flakyCloser{failures: 4}}
	sess := &session{dev: dev}
	server := NewServer(Config{})
	server.retireSession(sess)
	if sess.closeComplete() {
		t.Fatal("session reported complete while its device close was failing")
	}
	server.mu.Lock()
	_, pending := server.pendingClose[sess]
	server.mu.Unlock()
	if !pending {
		t.Fatal("failed session close dropped the reference; no retry possible")
	}
	if server.Idle() {
		t.Fatal("server idle while a session close is still pending")
	}
	deadline := time.Now().Add(5 * time.Second)
	for !sess.closeComplete() {
		if time.Now().After(deadline) {
			t.Fatal("background retry never completed the session close")
		}
		time.Sleep(time.Millisecond)
	}
	server.mu.Lock()
	_, pending = server.pendingClose[sess]
	server.mu.Unlock()
	if pending {
		t.Fatal("completed session still pending")
	}
	if !server.Idle() {
		t.Fatal("server not idle after the close completed")
	}
}

// Past the background retries the reference is still kept, and
// an explicit retry (open/Close) can finish it later.
func TestSessionClosePendingSurvivesRetries(t *testing.T) {
	oldWait, oldDelay := closeRetryWait, sessionCloseRetryDelay
	closeRetryWait = time.Millisecond
	sessionCloseRetryDelay = time.Hour // background retry stays out of the way
	defer func() { closeRetryWait, sessionCloseRetryDelay = oldWait, oldDelay }()

	dev := &flakyDevice{flakyCloser: flakyCloser{failures: 99}}
	sess := &session{dev: dev}
	server := NewServer(Config{})
	server.retireSession(sess)
	server.retryPendingClose()
	if sess.closeComplete() {
		t.Fatal("stuck device reported closed")
	}
	server.mu.Lock()
	_, pending := server.pendingClose[sess]
	server.mu.Unlock()
	if !pending {
		t.Fatal("stuck session dropped instead of kept pending")
	}
	dev.failures = 0
	server.retryPendingClose()
	if !sess.closeComplete() {
		t.Fatal("later retry did not finish the close")
	}
	server.mu.Lock()
	_, pending = server.pendingClose[sess]
	server.mu.Unlock()
	if pending {
		t.Fatal("finished session still pending")
	}
}
