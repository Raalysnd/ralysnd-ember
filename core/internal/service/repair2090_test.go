package service

import (
	"net/http"
	"strings"
	"testing"
)

// H21: no dashboard username no longer means no authentication, and
// settings never return plaintext secrets; the sentinel round-trips.
func TestDashboardAlwaysAuthenticatedAndSecretsRedacted(t *testing.T) {
	d := newTestDaemon(t)
	cfg := d.config()
	cfg.Proxy.Username = "proxyuser"
	cfg.Proxy.Password = "proxy-secret"
	cfg.Network.UpstreamProxyUsername = "upstreamuser"
	cfg.Network.UpstreamProxyPassword = "upstream-secret"
	cfg.Network.BootstrapRelayKey = "relay-secret"
	if _, err := d.updateSettings(cfg, nil); err != nil {
		t.Fatal(err)
	}
	anon := newDashboardClient(t, d)
	anon.cookie = nil
	if rec := anon.do(http.MethodGet, "/api/settings", nil); rec.Code != http.StatusUnauthorized {
		t.Fatalf("unauthenticated settings: %d", rec.Code)
	}
	if rec := anon.do(http.MethodGet, "/api/status", nil); rec.Code != http.StatusUnauthorized {
		t.Fatalf("unauthenticated status: %d", rec.Code)
	}
	c := newDashboardClient(t, d)
	rec := c.do(http.MethodGet, "/api/settings", nil)
	if rec.Code != http.StatusOK {
		t.Fatalf("settings: %d %s", rec.Code, rec.Body)
	}
	for _, secret := range []string{"proxy-secret", "upstream-secret", "relay-secret"} {
		if strings.Contains(rec.Body.String(), secret) {
			t.Fatalf("settings leaked %q", secret)
		}
	}
	settings := decodeBody[settingsView](t, rec)
	if settings.Config.Proxy.Password != secretUnchanged {
		t.Fatalf("proxy password = %q, want the sentinel", settings.Config.Proxy.Password)
	}
	// Round-trip: saving the redacted settings keeps the secrets.
	if rec := c.do(http.MethodPut, "/api/settings", map[string]any{"config": settings.Config}); rec.Code != http.StatusOK {
		t.Fatalf("saving redacted settings: %d %s", rec.Code, rec.Body)
	}
	got := d.config()
	if got.Proxy.Password != "proxy-secret" || got.Network.UpstreamProxyPassword != "upstream-secret" || got.Network.BootstrapRelayKey != "relay-secret" {
		t.Fatal("the sentinel round-trip lost a stored secret")
	}
}

// Medium: logout survives a restart of the dashboard server.
func TestDashboardLogoutSurvivesRestart(t *testing.T) {
	d := newTestDaemon(t)
	c := newDashboardClient(t, d)
	cookie := c.cookie
	if rec := c.do(http.MethodDelete, "/api/session", nil); rec.Code != http.StatusOK {
		t.Fatal(rec.Code)
	}
	restarted := newDashboardClient(t, d)
	restarted.cookie = cookie
	if rec := restarted.do(http.MethodGet, "/api/status", nil); rec.Code != http.StatusUnauthorized {
		t.Fatalf("signed-out cookie revived after restart: %d", rec.Code)
	}
}
