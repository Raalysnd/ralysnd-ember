package config

import (
	"os"
	"path/filepath"
	"testing"
)

// Low: listen validation checks the port.
func TestValidateListenPort(t *testing.T) {
	for _, addr := range []string{"127.0.0.1:99999", "127.0.0.1:-1", "127.0.0.1:http", "127.0.0.1:"} {
		if err := validateListen("proxy.listen", addr); err == nil {
			t.Errorf("%q accepted", addr)
		}
	}
	for _, addr := range []string{"127.0.0.1:10810", "0.0.0.0:0", "[::1]:10820", "localhost:10820"} {
		if err := validateListen("proxy.listen", addr); err != nil {
			t.Errorf("%q refused: %v", addr, err)
		}
	}
}

// SOCKS loopback auth is the default: Load generates a random
// pair once and persists it; an explicit no_auth opt-out and a
// user-chosen pair are both left alone.
func TestLoadGeneratesSocksAuthByDefault(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "config.json")
	cfg, _, err := Load(path)
	if err != nil {
		t.Fatal(err)
	}
	if cfg.Proxy.Username == "" || cfg.Proxy.Password == "" || !cfg.Proxy.AutoAuth {
		t.Fatalf("no generated SOCKS login: %+v", cfg.Proxy)
	}
	again, _, err := Load(path)
	if err != nil {
		t.Fatal(err)
	}
	if again.Proxy.Username != cfg.Proxy.Username || again.Proxy.Password != cfg.Proxy.Password {
		t.Fatal("the generated login must persist, not rotate per start")
	}

	// Explicit opt-out stays off.
	cfg.Proxy.Username, cfg.Proxy.Password, cfg.Proxy.AutoAuth = "", "", false
	cfg.Proxy.NoAuth = true
	if err := Save(path, cfg); err != nil {
		t.Fatal(err)
	}
	again, _, err = Load(path)
	if err != nil {
		t.Fatal(err)
	}
	if again.Proxy.Username != "" || !again.Proxy.NoAuth {
		t.Fatalf("no_auth opt-out not honoured: %+v", again.Proxy)
	}

	// A legacy config with no login gains one on load.
	legacy := filepath.Join(dir, "legacy.json")
	if err := os.WriteFile(legacy, []byte(`{"proxy":{"listen":"127.0.0.1:10810"}}`), 0o600); err != nil {
		t.Fatal(err)
	}
	cfg, _, err = Load(legacy)
	if err != nil {
		t.Fatal(err)
	}
	if cfg.Proxy.Username == "" || cfg.Proxy.Password == "" {
		t.Fatalf("legacy config gained no SOCKS login: %+v", cfg.Proxy)
	}
}
