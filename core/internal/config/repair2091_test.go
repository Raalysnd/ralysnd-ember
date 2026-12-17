package config

import (
	"errors"
	"testing"
)

// REPAIR 2091 (Low): a crypto/rand failure while generating
// the SOCKS login fails closed — an error, never a quiet
// unauthenticated config.
func TestEnsureProxyAuthRandFailure(t *testing.T) {
	old := proxyAuthRand
	proxyAuthRand = func([]byte) (int, error) { return 0, errors.New("no entropy") }
	defer func() { proxyAuthRand = old }()

	cfg := Default()
	cfg.Proxy.Username, cfg.Proxy.Password, cfg.Proxy.NoAuth = "", "", false
	changed, err := ensureProxyAuth(&cfg)
	if err == nil {
		t.Fatal("rand failure produced no error (fail-open)")
	}
	if changed || cfg.Proxy.Username != "" || cfg.Proxy.Password != "" {
		t.Fatal("rand failure left a half-generated login")
	}
}
