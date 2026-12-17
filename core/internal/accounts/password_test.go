package accounts

import (
	"bytes"
	"errors"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
	"time"

	"github.com/armanlife/firefox-vpn-client/core/internal/fxa"
	"github.com/armanlife/firefox-vpn-client/core/internal/securefile"
)

func TestPasswordIsEncryptedAndSurvivesTokenUpdates(t *testing.T) {
	dir := t.TempDir()
	store, err := OpenStore(dir)
	if err != nil {
		t.Fatal(err)
	}
	acc, _, err := store.Add("user@example.com", &fxa.SavedTokens{AccessToken: "a1", RefreshToken: "r1", ObtainedAt: time.Now(), ExpiresIn: 3600}, time.Now())
	if err != nil {
		t.Fatal(err)
	}
	if _, err := store.Password(acc.ID); !errors.Is(err, ErrNoPassword) || store.HasPassword(acc.ID) {
		t.Fatalf("a new account has no password, got %v", err)
	}
	const secret = "correct horse battery staple"
	if err := store.SetPassword(acc.ID, secret); err != nil {
		t.Fatal(err)
	}
	credPath := filepath.Join(dir, "accounts", acc.ID, "credentials.json")
	raw, err := os.ReadFile(credPath)
	if err != nil {
		t.Fatal(err)
	}
	// The plaintext password must never appear in the on-disk bytes,
	// whatever wrapping the platform applies. Compare as bytes: on
	// Windows the file is a binary DPAPI blob, not text.
	if bytes.Contains(raw, []byte(secret)) {
		t.Fatalf("the plaintext password is in the credentials file on disk (%d bytes)", len(raw))
	}
	if runtime.GOOS == "windows" {
		// On Windows the whole credentials file is DPAPI-protected
		// (securefile.WriteSecret): the EMBER-DPAPI1 magic followed by
		// a binary blob. The inner JSON, including the v1: password
		// blob, must not be visible in the clear.
		magic := []byte("EMBER-DPAPI1\n")
		if !bytes.HasPrefix(raw, magic) || len(raw) <= len(magic) {
			head := raw
			if len(head) > len(magic) {
				head = head[:len(magic)]
			}
			t.Fatalf("the Windows credentials file must be in DPAPI format (EMBER-DPAPI1 + blob), got prefix %q, %d bytes", head, len(raw))
		}
		if bytes.Contains(raw, []byte(`"password": "v1:`)) {
			t.Fatal("the DPAPI blob exposes the inner credentials JSON in the clear")
		}
	}
	// Unwrapped (DPAPI-unprotected on Windows, the file itself
	// elsewhere), the contents must hold only the v1: encrypted
	// password, never the plaintext.
	plain, err := securefile.ReadSecret(credPath)
	if err != nil {
		t.Fatal(err)
	}
	if bytes.Contains(plain, []byte(secret)) || !bytes.Contains(plain, []byte(`"password": "v1:`)) {
		t.Fatalf("the password must be stored encrypted:\n%s", plain)
	}

	// Refreshed tokens keep the password, and the tokens still read back.
	if err := store.SaveCredentials(acc.ID, &fxa.SavedTokens{AccessToken: "a2", RefreshToken: "r2", ObtainedAt: time.Now(), ExpiresIn: 3600}); err != nil {
		t.Fatal(err)
	}
	if got, err := store.Password(acc.ID); err != nil || got != secret {
		t.Fatalf("password after a token update: %q %v", got, err)
	}
	if creds, err := store.Credentials(acc.ID); err != nil || creds.RefreshToken != "r2" {
		t.Fatalf("tokens after setting a password: %+v %v", creds, err)
	}

	// Another key cannot decrypt it.
	if err := os.WriteFile(filepath.Join(dir, "accounts", secretKeyFileName), []byte(strings.Repeat("ab", 32)), 0o600); err != nil {
		t.Fatal(err)
	}
	if _, err := store.Password(acc.ID); err == nil {
		t.Fatal("a different key must not decrypt the password")
	}
	if err := store.SetPassword(acc.ID, ""); err != nil || store.HasPassword(acc.ID) {
		t.Fatalf("clearing the password: %v", err)
	}
	if list, err := store.List(); err != nil || len(list) != 1 {
		t.Fatalf("the key file must not appear as an account: %v %v", list, err)
	}
}
