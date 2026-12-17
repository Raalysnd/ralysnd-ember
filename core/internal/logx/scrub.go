package logx

import "regexp"

// REPAIR 2092 (B-L1): the Go log path scrubbed only the account
// name in home paths (hideUserName). A secret that reached a log
// line inside an error — a JSON body echoed by a server, a URL
// with userinfo, a quoted credential — went to the disk file and
// the dashboard log view verbatim, and a profile path for any
// other account (or with a space in the name, "C:\Users\Jane
// Doe\…", where only the first word matched the account name)
// kept the surname. scrubLogLine is applied to every line
// logEvent emits, verbose included: detailed logs widen what is
// logged about destinations (Target, Err), never credentials.
//
// The shapes, mirroring the host's disk scrubber
// (electron/host/host-log.js) and the forms its probe leaked:
//   - credential labels with :, =, or a space, quoted or not,
//     JSON included: {"password":"…"}, 'privateKey': '…',
//     token abc123, password=hunter2;
//   - Authorization schemes: Bearer …, Basic …;
//   - URL userinfo: scheme://user:pass@host;
//   - UNC paths: \\server\share\… (server and share hidden, the
//     rest of the path kept for diagnosis);
//   - any account's profile path: C:\Users\<name>\…,
//     /home/<name>/…, /Users/<name>/… — the whole name segment,
//     spaces included;
//   - email addresses (the local part; Email() already does this
//     at call sites, this catches the ones inside errors).
//
// A single-label destination without a port ("dial myserver") is
// deliberately not scrubbed here: in Go's own log lines that
// shape is ordinary prose, and destinations are already gated
// by Target/Verbose at the call sites that know them.

// credentialLabelPattern is the shared secret-bearing label
// list for the space-separated forms below, joined/camel
// spellings included (secret-key, secret_key, secretKey,
// session-id). One list, so the explicit and bare forms
// cannot drift apart.
const credentialLabelPattern = `password|passwd|private[\s_-]?key|secret[\s_-]?key|session[\s_-]?id|secret|token|api[\s_-]?key|auth|session`

var (
	// credentialLabel matches a secret-bearing label, optionally
	// quoted (JSON), then its separator and value. The value is
	// a quoted string or a run without whitespace, quotes, or
	// the delimiters that end a field in log lines and JSON.
	credentialRE = regexp.MustCompile(`(?i)(["']?(?:password|passwd|pwd|private[_-]?key|secret[_-]?key|secret|token|access[_-]?token|refresh[_-]?token|api[_-]?key|auth|authorization|cookie|session[_-]?id|session)["']?(?:\s+(?:key|value|id))?(?:\s+is)?\s*[:=]\s*)("[^"]*"|'[^']*'|[^\s"',;\]}]+)`)
	// credentialSpaceRE is the space-separated form ("token
	// abc123short"). REPAIR 2094 (rescan 2093 L3): the
	// separator may carry a middle noun and a copula/colon —
	// "secret key is <value>", "token value is <value>",
	// "secret key: <value>" leaked verbatim when only the
	// label+value shape matched. The value must look like a
	// credential, not prose: at least 8 characters with a
	// digit or a symbol, so "token expires" and "secret key
	// is missing" stay readable.
	credentialSpaceRE = regexp.MustCompile(`(?i)\b(` + credentialLabelPattern + `)(\s+(?:is\s+(?:key|value|id)\s+|(?:key|value|id|token|cookie)(?:\s+is\s*[:=]?\s+|\s*[:=]\s*|\s+)|is\s*[:=]?\s+|[:=]\s*)?)([A-Za-z0-9_\-./+=]{8,})`)
	// credentialExplicitRE is the explicit-separator form:
	// the separator itself names the value ("secretKey value
	// is abc123s", "secret is key hunter2", "token value
	// abc123", quoted or not). REPAIR 2094 CI Locks: that
	// form leaked when the value fell under the bare form's
	// 8-character floor, while the host disk scrubber
	// (DISK_SCRUB_CRED_SPACE_RE) redacted it — the explicit
	// separator already says the next token IS the secret,
	// so only the digit-or-symbol prose guard applies
	// ("secretKey value is missing" stays readable), with a
	// 3-character floor against stray fragments. A quoted
	// value is redacted outright, unterminated included
	// (fail-closed, JS parity).
	credentialExplicitRE = regexp.MustCompile(`(?i)\b(` + credentialLabelPattern + `)(\s+(?:is\s+(?:key|value|id)\s+|(?:key|value|id|token|cookie)(?:\s+is\s*[:=]?\s+|\s*[:=]\s*|\s+)|is\s*[:=]?\s+|[:=]\s*))("[^"]*"?|'[^']*'?|[A-Za-z0-9_\-./+=]{3,})`)
	bearerRE             = regexp.MustCompile(`(?i)\b(Bearer|Basic)\s+[A-Za-z0-9_\-./+=]+`)
	urlUserinfoRE        = regexp.MustCompile(`([a-zA-Z][a-zA-Z0-9+.-]*://)[^\s/@:]+(?::[^\s/@]*)?@`)
	uncRE                = regexp.MustCompile(`\\\\[^\\\s]+\\[^\\\s]+`)
	profileWinRE         = regexp.MustCompile(`(?i)([a-z]:\\Users\\)[^\\]+`)
	profileUnixRE        = regexp.MustCompile(`(/(?:home|Users)/)[^/\s]+`)
	emailRE              = regexp.MustCompile(`[A-Za-z0-9._%+-]+@([A-Za-z0-9.-]+\.[A-Za-z]{2,})`)
)

// scrubLogLine is s with credentials, UNC servers/shares,
// profile names, and email local parts replaced by ****.
func scrubLogLine(s string) string {
	// Bearer/Basic first: "Authorization: Bearer <token>" would
	// otherwise lose only the word Bearer to the label rule and
	// keep the token.
	s = bearerRE.ReplaceAllString(s, "$1 ****")
	s = credentialRE.ReplaceAllString(s, "${1}****")
	// Explicit-separator form first: its short values are
	// under the bare form's 8-character floor, and a bare
	// match starting at the same label would otherwise read
	// the middle noun/copula as the value and keep the line.
	s = credentialExplicitRE.ReplaceAllStringFunc(s, func(m string) string {
		parts := credentialExplicitRE.FindStringSubmatch(m)
		if parts[3][0] != '"' && parts[3][0] != '\'' && !looksLikeCredential(parts[3]) {
			return m
		}
		return parts[1] + parts[2] + "****"
	})
	s = credentialSpaceRE.ReplaceAllStringFunc(s, func(m string) string {
		parts := credentialSpaceRE.FindStringSubmatch(m)
		if !looksLikeCredential(parts[3]) {
			return m
		}
		return parts[1] + parts[2] + "****"
	})
	s = urlUserinfoRE.ReplaceAllString(s, "${1}****@")
	s = uncRE.ReplaceAllString(s, `\\****\****`)
	s = profileWinRE.ReplaceAllString(s, "${1}****")
	s = profileUnixRE.ReplaceAllString(s, "${1}****")
	s = emailRE.ReplaceAllString(s, "****@$1")
	return s
}

// looksLikeCredential reports whether a space-separated value
// after a credential label carries a digit or a symbol — a real
// token/password shape — rather than being the next word of a
// sentence.
func looksLikeCredential(value string) bool {
	for _, r := range value {
		if (r >= '0' && r <= '9') || r == '_' || r == '-' || r == '.' || r == '/' || r == '+' || r == '=' {
			return true
		}
	}
	return false
}
