package logx

import (
	"os"
	"strings"
	"testing"
)

// REPAIR 2092 (B-L1): the forms the host disk-scrubber probe
// leaked — JSON/quoted secrets, UNC paths, a profile name with a
// space, the space-separated token — must not survive a Go log
// line either, while ordinary prose stays readable.
func TestScrubLogLine(t *testing.T) {
	// REPAIR 2094 (CI 50227078074): the account-labelled email
	// below is redacted whole, domain included — the account
	// label rule eats the full address before emailRE runs.
	// Privacy-correct; JS parity (disk/export/renderer hide
	// hamid and yahoo) locked in repair2094-laneA-stub-test.cjs.
	cases := map[string]string{
		`{"password":"hunter2secret"}`:            `{"password":****}`,
		`{"privateKey":"abc123short"}`:           `{"privateKey":****}`,
		`'token': 'abc123short'`:                 `'token': ****`,
		`password=hunter2secret`:                 `password=****`,
		`token abc123short`:                      `token ****`,
		`Authorization: Bearer abc.def-123`:      `Authorization: **** ****`,
		`auth Basic dXNlcjpwYXNz`:                `auth Basic ****`,
		`dial https://user:pass123@example.com/x`: `dial https://****@example.com/x`,
		`open \\server\share\file.txt`:           `open \\****\****\file.txt`,
		`dir=C:\Users\Jane Doe\AppData\x`:    `dir=C:\Users\****\AppData\x`,
		`dir=/home/someone-else/.config`:         `dir=/home/****/.config`,
		`account hamid@yahoo.com failed`:         `account **** failed`,
		// Prose and ordinary fields are not credentials.
		`the access token expires soon`:                       `the access token expires soon`,
		`dashboard listening listen=127.0.0.1:10820 token_only=false`: `dashboard listening listen=127.0.0.1:10820 token_only=false`,
		`proxy turned on=true`:                                `proxy turned on=true`,
	}
	for in, want := range cases {
		if got := scrubLogLine(in); got != want {
			t.Errorf("scrub %q:\n got %q\nwant %q", in, got, want)
		}
	}
}

// The scrubber is wired into every emitted line, not just
// available: a secret inside a logged error never reaches the
// output (disk file and dashboard log view share the line).
func TestLoggerScrubsSecrets(t *testing.T) {
	var b strings.Builder
	SetOutput(&b)
	defer SetOutput(os.Stderr)
	Warn(`login failed body={"password":"hunter2secret"} path=\\nas\share\x`)
	out := b.String()
	for _, leaked := range []string{"hunter2secret", "nas", "share"} {
		if strings.Contains(out, leaked) {
			t.Fatalf("log line leaked %q: %q", leaked, out)
		}
	}
	if !strings.Contains(out, "****") {
		t.Fatalf("log line not scrubbed: %q", out)
	}
}
