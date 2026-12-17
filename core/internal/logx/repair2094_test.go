package logx

import (
	"strings"
	"testing"
	"time"
	"unicode/utf8"
)

// REPAIR 2094 (rescan 2093 M1): the ring held messages verbatim
// and unbounded — one shaped long line rode the dashboard API
// to the Electron main process, which scrubbed up to 200 per
// poll tick synchronously (multi-second freeze). Ring messages
// are now capped samples with the dropped tail counted; the
// stderr/file line is unchanged.
func TestHubCapsRingMessage(t *testing.T) {
	h := newLogHub()
	h.add(time.Now(), "INFO", "short line")
	h.add(time.Now(), "INFO", strings.Repeat("a", 100*1024))
	h.add(time.Now(), "INFO", strings.Repeat("word ", 1000)+"tailsecret")
	// A multibyte rune split by the byte cap must not survive
	// as invalid UTF-8.
	h.add(time.Now(), "INFO", strings.Repeat("é", 2000))

	entries := h.Since(0)
	if len(entries) != 4 {
		t.Fatalf("entries = %d, want 4", len(entries))
	}
	if entries[0].Message != "short line" {
		t.Errorf("short message changed: %q", entries[0].Message)
	}
	for i, e := range entries[1:] {
		if len(e.Message) > logMessageMaxBytes+64 {
			t.Errorf("entry %d message %d bytes, cap %d", i+1, len(e.Message), logMessageMaxBytes)
		}
		if !strings.Contains(e.Message, "[truncated ") {
			t.Errorf("entry %d missing truncation marker: %q", i+1, e.Message[len(e.Message)-40:])
		}
		if !utf8.ValidString(e.Message) {
			t.Errorf("entry %d message is not valid UTF-8", i+1)
		}
	}
	if strings.Contains(entries[2].Message, "tailsecret") {
		t.Errorf("dropped tail leaked into ring sample: %q", entries[2].Message)
	}
	// Subscribers see the same capped entry as Since.
	ch, unsub := h.Subscribe()
	defer unsub()
	h.add(time.Now(), "INFO", strings.Repeat("b", 10000))
	select {
	case e := <-ch:
		if len(e.Message) > logMessageMaxBytes+64 {
			t.Errorf("subscriber message %d bytes, cap %d", len(e.Message), logMessageMaxBytes)
		}
	default:
		t.Fatal("subscriber got no entry")
	}
}

// REPAIR 2094 (rescan 2093 L3): `secret key is <value>` and
// `token value is <value>` reached disk/ring verbatim — the
// space form only matched label+value, so the middle noun and
// copula shielded the secret. Prose stays readable.
func TestScrubLogLineSecretKeyForms(t *testing.T) {
	cases := map[string]string{
		`secret key is hunter2value`:   `secret key is ****`,
		`token value is abc123secret`:  `token value is ****`,
		`secret key: hunter2value`:     `secret key: ****`,
		`secret key=hunter2value`:      `secret key=****`,
		`session id is abc123session`:  `session id is ****`,
		`api key is abc123keyvalue`:    `api key is ****`,
		`private key is abc123keymat`:  `private key is ****`,
		`auth token is abc123tok`:      `auth token is ****`,
		`secretKey: abc123secret`:      `secretKey: ****`,
		`{"secretKey":"abc123secret"}`: `{"secretKey":****}`,
		`secret key is: hunter2value`:  `secret key is: ****`,
		`token value is: abc123secret`: `token value is: ****`,
		`secret-key is hunter2value`:   `secret-key is ****`,
		`secret_key is hunter2value`:   `secret_key is ****`,
		`session-id is abc123session`:  `session-id is ****`,
		`secretKey is abc123secret`:    `secretKey is ****`,
		`secretKey value is abc123secret`:   `secretKey value is ****`,
		`secret is key hunter2value`:   `secret is key ****`,
		// Explicit-separator values under the bare form's
		// 8-character floor (CI Locks: abc123s leaked in Go
		// while the JS disk scrubber redacted it).
		`secretKey value is abc123s`:      `secretKey value is ****`,
		`secret key is hunter2`:           `secret key is ****`,
		`token value is abc123`:           `token value is ****`,
		`auth token is abc123`:            `auth token is ****`,
		`secret is key hunter2`:           `secret is key ****`,
		`secretKey value is "abc123s"`:    `secretKey value is ****`,
		`secretKey value is 'abc123s'`:    `secretKey value is ****`,
		// Prose and ordinary fields are not credentials.
		`secret key is missing`:                `secret key is missing`,
		`secretKey value is missing`:           `secretKey value is missing`,
		`token value is invalid`:               `token value is invalid`,
		`secret key rotation failed`:           `secret key rotation failed`,
		`dashboard listening token_only=false`: `dashboard listening token_only=false`,
	}
	for in, want := range cases {
		if got := scrubLogLine(in); got != want {
			t.Errorf("scrub %q:\n got %q\nwant %q", in, got, want)
		}
	}
}
