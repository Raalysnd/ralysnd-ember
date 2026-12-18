package logx

import (
	"strings"
	"testing"
)

// AUDIT 2094 (M8): the Go scrubber mirrors the host disk
// scrubber's widened shapes — obfuscated credential labels,
// single-label destinations, bare identity values, profile
// remarks, encoded IPs — with diagnostic prose preserved.
func TestScrubLogLineAudit2094Shapes(t *testing.T) {
	secret := "hunter2x"
	for _, line := range []string{
		"pаssword=" + secret,          // Cyrillic homoglyph
		"ｐａｓｓｗｏｒｄ=" + secret,          // fullwidth
		"pässword=" + secret,          // accented
		"pass\u200bword=" + secret,    // zero-width inside label
		"tok\u200ben " + secret,       // zero-width split label
		"password\u200b=" + secret,    // zero-width before separator
		"password=hunt\u200ber2x",     // zero-width inside value
		"pass\x1b[0mword=" + secret,   // ANSI inside label
		"server myserver",
		"host: myserver",
		"sni=myserver",
		"server=myserver",
		"exit\u200bmyserver",
		"dial münchen-server",
		"host: münchen",
		"dial 2130706433",
		"dial 017700000001",
		"server 2130706433:443",
		"connect 0x7f.0.0.1",
		"dial 0x7f000001",
		"user: alice",
		"username=alice",
		"user=alice",
		"login: alice",
		"uid=12345",
		"profile=Germany Frankfurt 01 protocol=vless",
		"subscription=My Provider DE",
	} {
		out := scrubLogLine(line)
		for _, leak := range []string{secret, "hunt", "myserver",
			"münchen", "2130706433", "017700000001", "0x7f",
			"alice", "12345", "Frankfurt", "Provider"} {
			if strings.Contains(out, leak) {
				t.Errorf("scrubLogLine(%q) = %q, leaks %q", line, out, leak)
			}
		}
	}
	for _, line := range []string{
		"token expires", "exit code 0", "server ready",
		"host is missing", "user is missing",
		"username is required", "server unreachable",
		"account joined", "server 443", "short line",
		"wait… done",
	} {
		if out := scrubLogLine(line); out != line {
			t.Errorf("scrubLogLine(%q) = %q, want prose preserved", line, out)
		}
	}
}
