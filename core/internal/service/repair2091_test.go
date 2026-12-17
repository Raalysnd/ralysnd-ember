package service

import (
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// REPAIR 2091 (Medium 13): junk logouts neither enter the
// revocation set nor write it to disk; a real logout does, and
// repeating it writes nothing more.
func TestDashboardJunkLogoutFlood(t *testing.T) {
	d := newTestDaemon(t)
	c := newDashboardClient(t, d)
	signedOut := filepath.Join(d.paths.Dir, "dashboard-signed-out.json")

	junk := newDashboardClient(t, d)
	for i := range 50 {
		junk.cookie = &http.Cookie{Name: sessionCookieName, Value: fmt.Sprintf("9999999999.junk%d", i)}
		if rec := junk.do(http.MethodDelete, "/api/session", nil); rec.Code != http.StatusOK {
			t.Fatalf("junk logout %d: %d", i, rec.Code)
		}
	}
	if _, err := os.Stat(signedOut); !os.IsNotExist(err) {
		t.Fatalf("junk logouts wrote the revocation file (stat err=%v)", err)
	}
	// The real session is untouched by the flood.
	if rec := c.do(http.MethodGet, "/api/status", nil); rec.Code != http.StatusOK {
		t.Fatalf("real session after junk flood: %d", rec.Code)
	}
	// A real logout persists; repeating it does not rewrite.
	if rec := c.do(http.MethodDelete, "/api/session", nil); rec.Code != http.StatusOK {
		t.Fatal(rec.Code)
	}
	first, err := os.Stat(signedOut)
	if err != nil {
		t.Fatalf("real logout did not persist: %v", err)
	}
	time.Sleep(10 * time.Millisecond)
	if rec := c.do(http.MethodDelete, "/api/session", nil); rec.Code != http.StatusOK {
		t.Fatal(rec.Code)
	}
	second, err := os.Stat(signedOut)
	if err != nil {
		t.Fatal(err)
	}
	if !second.ModTime().Equal(first.ModTime()) {
		t.Fatal("repeat logout rewrote the revocation file")
	}
}

// The revocation set is capped, earliest expiries evicted.
func TestPruneSignedOutCap(t *testing.T) {
	now := time.Now()
	set := map[string]time.Time{}
	for i := range maxSignedOut + 100 {
		set[fmt.Sprintf("tok%d", i)] = now.Add(time.Duration(i) * time.Minute)
	}
	set["expired"] = now.Add(-time.Hour)
	if !pruneSignedOut(set, now) {
		t.Fatal("prune reported no change")
	}
	if len(set) != maxSignedOut {
		t.Fatalf("set size = %d, want %d", len(set), maxSignedOut)
	}
	if _, ok := set["expired"]; ok {
		t.Fatal("expired revocation kept")
	}
	if _, ok := set[fmt.Sprintf("tok%d", maxSignedOut+99)]; !ok {
		t.Fatal("latest-expiring revocation evicted")
	}
}

// REPAIR 2091 (Low): api_relay is redacted in settings GET
// (userinfo/path/query may carry the relay secret) and the
// redacted value round-trips without losing the stored URL.
func TestAPIRelayRedacted(t *testing.T) {
	if got := redactRelayURL(""); got != "" {
		t.Fatalf("empty relay redacted to %q", got)
	}
	got := redactRelayURL("https://user:secret@relay.example:8443/path?key=abc#frag")
	if strings.Contains(got, "secret") || strings.Contains(got, "abc") || strings.Contains(got, "path") {
		t.Fatalf("relay redaction leaked: %q", got)
	}
	if !strings.HasPrefix(got, "https://relay.example:8443/") {
		t.Fatalf("relay redaction lost scheme/host: %q", got)
	}

	d := newTestDaemon(t)
	cfg := d.config()
	cfg.Network.APIRelay = "https://user:secret@relay.example/path?key=abc"
	if _, err := d.updateSettings(cfg, nil); err != nil {
		t.Fatal(err)
	}
	c := newDashboardClient(t, d)
	rec := c.do(http.MethodGet, "/api/settings", nil)
	if rec.Code != http.StatusOK {
		t.Fatalf("settings: %d %s", rec.Code, rec.Body)
	}
	if strings.Contains(rec.Body.String(), "secret") || strings.Contains(rec.Body.String(), "key=abc") {
		t.Fatal("settings leaked the api_relay secret")
	}
	settings := decodeBody[settingsView](t, rec)
	if rec := c.do(http.MethodPut, "/api/settings", map[string]any{"config": settings.Config}); rec.Code != http.StatusOK {
		t.Fatalf("saving redacted settings: %d %s", rec.Code, rec.Body)
	}
	if got := d.config().Network.APIRelay; got != cfg.Network.APIRelay {
		t.Fatalf("relay round-trip lost the stored URL: %q", got)
	}
}

// REPAIR 2091 (Medium 14): Connected only after traffic proof.
func TestTrafficProvenGate(t *testing.T) {
	d := newTestDaemon(t)
	engine := &proxyEngine{}
	d.mu.Lock()
	d.engine = engine
	d.mu.Unlock()
	if d.trafficProven(engine) {
		t.Fatal("unproven engine reported proven")
	}
	var st TrayStatus
	st.State.Phase = PhaseRunning
	if got := st.Summary(); got == "Connected" {
		t.Fatal("tray said Connected before proof")
	}
	d.markProven(engine)
	if !d.trafficProven(engine) {
		t.Fatal("proven engine not reported proven")
	}
	st.TrafficProven = true
	if got := st.Summary(); !strings.HasPrefix(got, "Connected") {
		t.Fatalf("proven summary = %q, want Connected…", got)
	}
	d.clearProven(engine)
	if d.trafficProven(engine) {
		t.Fatal("cleared proof still reported")
	}
	// Proof for a replaced engine does not carry over.
	other := &proxyEngine{}
	d.markProven(other)
	if d.trafficProven(other) {
		t.Fatal("proof recorded for a non-current engine")
	}
}
