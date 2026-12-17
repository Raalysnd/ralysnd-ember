package service

import (
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

// REPAIR 2092 (B-L3): a crypto/rand failure making the TUN
// listener login fails closed — no known "tun" / zero-bytes
// login is cached or served, and a later call retries.
func TestTunCredentialsFailClosedOnRandFailure(t *testing.T) {
	d := newTestDaemon(t)
	old := tunRand
	defer func() { tunRand = old }()
	tunRand = func([]byte) (int, error) { return 0, errors.New("no randomness") }
	if user, password, err := d.tunCredentials(); err == nil || user != "" || password != "" {
		t.Fatalf("credentials on rand failure: %q %q err=%v", user, password, err)
	}
	if _, _, _, err := d.OpenTunListener(); err == nil {
		t.Fatal("TUN listener opened without a login")
	}
	d.tun.mu.Lock()
	listener := d.tun.listener
	d.tun.mu.Unlock()
	if listener != nil {
		t.Fatal("TUN listener left open after rand failure")
	}
	// Nothing weak was cached: with randomness back, a real
	// login is made.
	tunRand = old
	user, password, err := d.tunCredentials()
	if err != nil || user != "tun" || len(password) < 24 {
		t.Fatalf("credentials after recovery: %q len=%d err=%v", user, len(password), err)
	}
}

// REPAIR 2092 (B-L4): per-address lockout with doubling delay,
// a bounded bcrypt concurrency, and success clearing failures.
func TestDashboardLoginLimiter(t *testing.T) {
	limiter := newLoginLimiter()
	now := time.Now()
	limiter.now = func() time.Time { return now }
	const ip = "192.0.2.9"
	for i := 1; i < maxLoginFailures; i++ {
		limiter.recordFailure(ip)
		if _, ok := limiter.check(ip); !ok {
			t.Fatalf("locked after %d failures, want lock at %d", i, maxLoginFailures)
		}
	}
	limiter.recordFailure(ip)
	retry, ok := limiter.check(ip)
	if ok || retry <= 0 || retry > loginLockBase {
		t.Fatalf("after %d failures: ok=%v retry=%v", maxLoginFailures, ok, retry)
	}
	// Another address is unaffected.
	if _, ok := limiter.check("192.0.2.10"); !ok {
		t.Fatal("a different address was locked out too")
	}
	// The lock expires, the next failure doubles it.
	now = now.Add(loginLockBase + time.Second)
	if _, ok := limiter.check(ip); !ok {
		t.Fatal("lockout did not expire")
	}
	limiter.recordFailure(ip)
	if retry, ok := limiter.check(ip); ok || retry <= loginLockBase || retry > 2*loginLockBase {
		t.Fatalf("doubled lock: ok=%v retry=%v", ok, retry)
	}
	// Success forgets the address.
	limiter.recordSuccess(ip)
	if _, ok := limiter.check(ip); !ok {
		t.Fatal("success did not clear the lockout")
	}
	// Bcrypt concurrency is capped, without waiting.
	for i := 0; i < maxConcurrentLogins; i++ {
		if !limiter.acquire() {
			t.Fatalf("slot %d refused", i)
		}
	}
	if limiter.acquire() {
		t.Fatal("login concurrency above the cap was allowed")
	}
	for i := 0; i < maxConcurrentLogins; i++ {
		limiter.release()
	}
}

// REPAIR 2092 (B-L4): the dashboard password minimum is 12.
func TestDashboardPasswordMinimum(t *testing.T) {
	if _, _, err := PanelLogin("admin", "elevenchars"); err == nil {
		t.Fatal("an 11-character dashboard password was accepted")
	}
	if _, _, err := PanelLogin("admin", "twelvechars!"); err != nil {
		t.Fatalf("a 12-character dashboard password was refused: %v", err)
	}
	if _, err := HashDashboardPassword("short"); err == nil {
		t.Fatal("hashing a short dashboard password was accepted")
	}
}

// REPAIR 2092 (B-M2): app-exit powers the proxy off even when
// this copy has no exit hook (an adopted/manual core), so a
// tunnel the host drove is never left up ownerless; the 409
// names that only the process remains.
func TestAppExitPowersOffWithoutExitHook(t *testing.T) {
	d := newTestDaemon(t)
	d.localToken = "exit-token"
	d.SetOn(true)
	if !d.IsOn() {
		t.Fatal("proxy did not turn on")
	}
	handler := newDashboardServer(d).handler()
	req := httptest.NewRequest(http.MethodPost, "/api/app/exit", strings.NewReader("{}"))
	req.Host = "127.0.0.1:10820"
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set(localTokenHeader, d.localToken)
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusConflict {
		t.Fatalf("exit without hook: got %d, want 409 (%s)", rec.Code, rec.Body.String())
	}
	if d.IsOn() {
		t.Fatal("proxy still on after app-exit without an exit hook")
	}
	if !strings.Contains(rec.Body.String(), `"powered_off":true`) {
		t.Fatalf("409 does not report the power-off: %s", rec.Body.String())
	}
}
