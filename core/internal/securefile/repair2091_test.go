package securefile

import (
	"os"
	"path/filepath"
	"runtime"
	"testing"
)

// REPAIR 2091 (Low): WritePrivate content/permissions, Restrict
// tightening an existing loose secret file, and
// EnsurePrivateDir creating a private chain.
func TestWritePrivateAndRestrict(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "secret.json")
	if err := WritePrivate(path, []byte("s3cret")); err != nil {
		t.Fatal(err)
	}
	data, err := os.ReadFile(path)
	if err != nil || string(data) != "s3cret" {
		t.Fatalf("content = %q err=%v", data, err)
	}
	if runtime.GOOS != "windows" {
		info, err := os.Stat(path)
		if err != nil {
			t.Fatal(err)
		}
		if perm := info.Mode().Perm(); perm != 0o600 {
			t.Fatalf("WritePrivate perm = %o, want 600", perm)
		}
		// Loosen, then Restrict tightens without rewriting.
		if err := os.Chmod(path, 0o644); err != nil {
			t.Fatal(err)
		}
		if err := Restrict(path); err != nil {
			t.Fatal(err)
		}
		info, err = os.Stat(path)
		if err != nil {
			t.Fatal(err)
		}
		if perm := info.Mode().Perm(); perm != 0o600 {
			t.Fatalf("Restrict perm = %o, want 600", perm)
		}
	}
}

func TestEnsurePrivateDirChain(t *testing.T) {
	leaf := filepath.Join(t.TempDir(), "a", "b", "private")
	if err := EnsurePrivateDir(leaf); err != nil {
		t.Fatal(err)
	}
	if info, err := os.Stat(leaf); err != nil || !info.IsDir() {
		t.Fatalf("leaf not created: %v", err)
	}
	if runtime.GOOS != "windows" {
		for _, dir := range []string{filepath.Join(filepath.Dir(filepath.Dir(leaf))), filepath.Dir(leaf), leaf} {
			info, err := os.Stat(dir)
			if err != nil {
				t.Fatal(err)
			}
			if perm := info.Mode().Perm(); perm != 0o700 {
				t.Fatalf("created dir %s perm = %o, want 700", dir, perm)
			}
		}
	}
	// Idempotent on an existing private dir.
	if err := EnsurePrivateDir(leaf); err != nil {
		t.Fatal(err)
	}
}
