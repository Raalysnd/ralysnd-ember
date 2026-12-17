package securefile

import (
	"os"
	"path/filepath"
	"testing"
)

// H28: secret files round-trip, and legacy plaintext still reads and
// migrates on read.
func TestSecretRoundTripAndLegacy(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "credentials.json")
	if err := os.WriteFile(path, []byte("legacy"), 0o600); err != nil {
		t.Fatal(err)
	}
	if data, err := ReadSecret(path); err != nil || string(data) != "legacy" {
		t.Fatalf("legacy read: %q %v", data, err)
	}
	if err := WriteSecret(path, []byte("secret")); err != nil {
		t.Fatal(err)
	}
	if data, err := ReadSecret(path); err != nil || string(data) != "secret" {
		t.Fatalf("round trip: %q %v", data, err)
	}
}

// Legacy plaintext migrates on read / sweep: after migration the
// secret still reads back, and on Windows the file carries the
// DPAPI magic instead of the plaintext.
func TestLegacySecretMigratesOnRead(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "secret.key")
	if err := os.WriteFile(path, []byte("legacy-plaintext"), 0o600); err != nil {
		t.Fatal(err)
	}
	data, err := ReadSecret(path)
	if err != nil || string(data) != "legacy-plaintext" {
		t.Fatalf("legacy read: %q %v", data, err)
	}
	raw, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	if _, ok, _ := platformProtect([]byte("x")); ok {
		if string(raw) == "legacy-plaintext" {
			t.Fatal("legacy plaintext was not migrated on read")
		}
	}
	if data, err := ReadSecret(path); err != nil || string(data) != "legacy-plaintext" {
		t.Fatalf("read after migration: %q %v", data, err)
	}
	// The sweep is a quiet no-op for missing/protected files.
	if done, err := MigrateSecret(filepath.Join(dir, "absent")); done || err != nil {
		t.Fatalf("migrate absent: done=%v err=%v", done, err)
	}
	if done, err := MigrateSecret(path); err != nil || done {
		t.Fatalf("migrate already-migrated: done=%v err=%v", done, err)
	}
}
