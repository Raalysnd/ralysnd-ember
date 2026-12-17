package securefile

import (
	"os"
	"path/filepath"
	"testing"
)

// H28: secret files round-trip, and legacy plaintext still reads so an
// upgrade migrates on next write.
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
