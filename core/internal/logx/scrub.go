package logx

import (
	"regexp"
	"strings"
)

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
// GRAMMAR for every form below — the same grammar as the host
// disk scrubber (DISK_CRED_LABEL in electron/host/host-log.js),
// so the two cannot drift apart. REPAIR 2094 (rescan 2094 L1):
// the old enumerated list leaked every compound whose stem was
// not at a word boundary — auth_token, authToken, token-value,
// tokenValue, client_secret, db_password, access_token,
// refreshToken — and cookie/authorization had no space form at
// all. A label is compound prefix (joined auth_token /
// my_custom_token, spaced client secret, camel clientSecret /
// myCustomToken) + stem + compound/camel suffix (token-value,
// tokenValue, secretKey, auth_cookie). REPAIR 2094 (rescan
// 56e526f L1): the suffix/stem lists were still enumerations
// (tokenString, token_type, secret_answer, credentials,
// pass_phrase, jwt, bearer/digest labels, key_id,
// verification_code ... leaked) and the caps (<=3 prefix
// segments, segment <=32) leaked a_b_c_d_token and >32-char
// segments. A suffix is now any generic joined/camel segment
// (deny by default, diagnostic values guarded), stems cover
// the export secret-material family, caps are segment <=48,
// <=6 prefix segments, <=6 suffixes; RE2 is linear-time
// regardless. The generic camel/acronym suffix and camel
// stem are case-sensitive ((?-i:...)) so author/secretary
// stay prose. Key alone is not a camel stem
// (monkey/keyboard stay prose); known key compounds are
// stems.
const credentialStemPattern = `pass[\s_-]?(?:phrase|word|wd|code|key)|authenticator|authorization|auth|credentials?|signature|(?:private|public|master|encryption|signing|access|client|app|user|shared|api|secret|session|bearer|refresh|csrf|xsrf|preshared)[\s_-]?(?:key|token|secret|password|cookie)|key[\s_-]?(?:id|pair|store|file|tab|chain|ring)|session(?:[\s_-]?id)?|(?:verification|recovery|backup|security|access|unlock|reset|verify|one[\s_-]?time|two[\s_-]?factor|multi[\s_-]?factor)[\s_-]?code|onetimecode|twofactor|multifactor|token|secret|cookie|csrf|xsrf|jwt|bearer|digest|basic|mnemonic|seed|vault|nonce|cnonce|salt|wallet|recovery|backup|verification|refresh|2fa|mfa|pwd|psk|otp|pin`
const credentialStemCamelPattern = `Passphrase|Password|Passwd|Passcode|Passkey|Authorization|Authenticator|Credentials|Credential|Signature|PrivateKey|PublicKey|MasterKey|EncryptionKey|SigningKey|AccessKey|ClientKey|ApiKey|SecretKey|KeyId|KeyID|KeyPair|KeyStore|VerificationCode|RecoveryCode|BackupCode|SecurityCode|AccessCode|UnlockCode|ResetCode|VerifyCode|OneTimeCode|TwoFactorCode|MultiFactorCode|Token|Secret|Cookie|Auth|Session|Jwt|Bearer|Digest|Basic|Mnemonic|Seed|Vault|Nonce|Salt|Wallet|Recovery|Backup|Verification|Refresh`
const credentialSuffixPattern = `(?:[_-][A-Za-z][A-Za-z0-9]{0,47}|(?-i:[A-Z][a-z0-9]{1,47})|(?-i:[A-Z]{1,32})|(?-i:key|value|id|token|secret|password|passwd|cookie|auth|session|code|hash|string|text|field|header|data|answer|type|expiry|expiration|phrase|word|name|label|content|payload|body|material|bytes|hint|question|credential|credentials|signature|jwt|bearer|digest|basic|seed|mnemonic|vault|nonce|salt|refresh|s)){1,6}`
const credentialLabelPattern = `(?:(?:[A-Za-z0-9]{1,48}[_ -]){1,6}(?:` + credentialStemPattern + `)(?:` + credentialSuffixPattern + `)?|[A-Za-z][a-z0-9]{0,47}(?:(?-i:[A-Z])[a-z0-9]{0,47}){0,5}?(?-i:` + credentialStemCamelPattern + `)(?:` + credentialSuffixPattern + `)?|(?:` + credentialStemPattern + `)(?:` + credentialSuffixPattern + `)?)`
const credentialMiddlePattern = `key|value|id|token|cookie|string|text|field|header|data|answer|type|expiry|phrase|word|code|hash|name|label|content`
const credentialCopulaPattern = `is|was|are|were|equals`

var (
	// credentialRE matches a secret-bearing label, optionally
	// quoted (JSON), then its separator and value. The value is
	// a quoted string (unterminated included, fail-closed like
	// the host disk scrubber) or a run without whitespace,
	// quotes, or the delimiters that end a field in log lines
	// and JSON.
	credentialRE = regexp.MustCompile(`(?i)(["']?\b(?:` + credentialLabelPattern + `)["']?(?:\s+(?:` + credentialMiddlePattern + `))?["']?(?:\s+(?:` + credentialCopulaPattern + `))?["']?\s*[:=]\s*)(\[(?:redacted|host|ip|ip6|url|path|email|sid|uuid|user|phone)\]|"[^"]*"?|'[^']*'?|[^\s"',;\]}]+)`)
	// credentialSpaceRE is the bare space-separated form
	// ("token abc123"). REPAIR 2094 (rescan 2093 L3): the
	// separator may carry a middle noun and a copula/colon —
	// "secret key is <value>", "token value is <value>",
	// "secret key: <value>" leaked verbatim when only the
	// label+value shape matched. REPAIR 2094 (rescan 2094 L1):
	// the old 8-character floor + digit-or-symbol guard leaked
	// short and purely alphabetic values the host disk
	// scrubber redacts (token abc123, secret hunter2, secret
	// is hunterx); the guard is now the host's diagnostic-word
	// set (isDiagnosticValue), so "token expires", "secret key
	// is missing" and "auth_token is missing" stay readable
	// while any other value after the label redacts, quoted
	// values outright.
	credentialSpaceRE = regexp.MustCompile(`(?i)\b(` + credentialLabelPattern + `)(\s+(?:(?:` + credentialCopulaPattern + `)\s+(?:` + credentialMiddlePattern + `)\s+|(?:` + credentialMiddlePattern + `)(?:\s+(?:` + credentialCopulaPattern + `)\s*[:=]?\s+|\s*[:=]\s*|\s+)|(?:` + credentialCopulaPattern + `)\s*[:=]?\s+|[:=]\s*)?)("[^"]*"?|'[^']*'?|[A-Za-z0-9][A-Za-z0-9_\-./+=~%]*)`)
	// credentialExplicitRE is the explicit-separator form:
	// the separator itself names the value ("secretKey value
	// is abc123s", "secret is key hunter2", "token value
	// abc123", quoted or not). It runs before the bare form so
	// a bare match cannot read the middle noun/copula as the
	// value and keep the line. The diagnostic-word guard is
	// the only prose protection ("secretKey value is missing"
	// stays readable; "secret is hunterx" redacts — the old
	// digit-or-symbol guard leaked purely alphabetic values).
	// A quoted value is redacted outright, unterminated
	// included (fail-closed, JS parity).
	credentialExplicitRE = regexp.MustCompile(`(?i)\b(` + credentialLabelPattern + `)(\s+(?:(?:` + credentialCopulaPattern + `)\s+(?:` + credentialMiddlePattern + `)\s+|(?:` + credentialMiddlePattern + `)(?:\s+(?:` + credentialCopulaPattern + `)\s*[:=]?\s+|\s*[:=]\s*|\s+)|(?:` + credentialCopulaPattern + `)\s*[:=]?\s+|[:=]\s*))("[^"]*"?|'[^']*'?|[A-Za-z0-9][A-Za-z0-9_\-./+=~%]*)`)
	// credentialGateRE is a cheap superset pre-check: every
	// label in the grammar contains one of these stem
	// substrings, so a line without any of them (the common
	// log line) skips the three credential regexes entirely.
	credentialGateRE = regexp.MustCompile(`(?i)token|secret|pass|auth|cookie|session|credential|signature|csrf|xsrf|pwd|psk|otp|pin|key|jwt|bearer|digest|basic|seed|mnemonic|vault|nonce|salt|wallet|recovery|backup|verification|refresh|security|access|unlock|reset|verify|code|2fa|mfa`)
	bearerRE         = regexp.MustCompile(`(?i)\b(Bearer|Basic|Digest)\s+([A-Za-z0-9_\-./+=]+)`)
	urlUserinfoRE    = regexp.MustCompile(`([a-zA-Z][a-zA-Z0-9+.-]*://)[^\s/@:]+(?::[^\s/@]*)?@`)
	uncRE            = regexp.MustCompile(`\\\\[^\\\s]+\\[^\\\s]+`)
	profileWinRE     = regexp.MustCompile(`(?i)([a-z]:\\Users\\)[^\\]+`)
	profileUnixRE    = regexp.MustCompile(`(/(?:home|Users)/)[^/\s]+`)
	emailRE          = regexp.MustCompile(`[A-Za-z0-9._%+-]+@([A-Za-z0-9.-]+\.[A-Za-z]{2,})`)
)

// scrubCredentialLabels applies the assign, explicit-separator
// and bare space forms. Explicit before bare: a bare match
// starting at the same label would otherwise read the middle
// noun/copula as the value and keep the line.
func scrubCredentialLabels(s string) string {
	// Assign form carries the diagnostic-word guard too
	// (56e526f L1 generic suffix: token_only=false,
	// token_count=5, session_state=connected are diagnostic
	// fields; a quoted value always redacts). Index-based
	// like scrubSpaceForm.
	s = scrubAssignForm(s)
	s = scrubSpaceForm(credentialExplicitRE, s)
	s = scrubSpaceForm(credentialSpaceRE, s)
	return s
}

// scrubAssignForm redacts the value group of every
// credentialRE match (prefix, value) unless the value is a
// diagnostic word / plain number.
func scrubAssignForm(s string) string {
	matches := credentialRE.FindAllStringSubmatchIndex(s, -1)
	if matches == nil {
		return s
	}
	var b strings.Builder
	b.Grow(len(s))
	last := 0
	for _, m := range matches {
		b.WriteString(s[last:m[0]])
		if isDiagnosticValue(s[m[4]:m[5]], true) {
			b.WriteString(s[m[0]:m[1]])
		} else {
			b.WriteString(s[m[2]:m[3]])
			b.WriteString("****")
		}
		last = m[1]
	}
	b.WriteString(s[last:])
	return b.String()
}

// scrubSpaceForm redacts the value group of every match of a
// space form (label, separator, value) unless the value is a
// diagnostic word. Index-based: ReplaceAllStringFunc plus a
// FindStringSubmatch per match re-ran the regex on every match,
// which a stem-dense shaped line ("auth token " repeated)
// turned into the scrubber's dominant cost.
func scrubSpaceForm(re *regexp.Regexp, s string) string {
	matches := re.FindAllStringSubmatchIndex(s, -1)
	if matches == nil {
		return s
	}
	var b strings.Builder
	b.Grow(len(s))
	last := 0
	for _, m := range matches {
		// m: [full, label, separator, value] index pairs.
		b.WriteString(s[last:m[0]])
		if isDiagnosticValue(s[m[6]:m[7]], false) {
			b.WriteString(s[m[0]:m[1]])
		} else {
			b.WriteString(s[m[2]:m[3]])
			b.WriteString(s[m[4]:m[5]])
			b.WriteString("****")
		}
		last = m[1]
	}
	b.WriteString(s[last:])
	return b.String()
}

// scrubLogLine is s with credentials, UNC servers/shares,
// profile names, and email local parts replaced by ****.
func scrubLogLine(s string) string {
	// Bearer/Basic first: "Authorization: Bearer <token>" would
	// otherwise lose only the word Bearer to the label rule and
	// keep the token.
	s = bearerRE.ReplaceAllStringFunc(s, func(m string) string {
		parts := bearerRE.FindStringSubmatch(m)
		// Scheme value must not be a label/diagnostic noun:
		// "bearer token is <value>" leaked when the scheme rule
		// ate token as the credential and left the real value;
		// the credential-label rules below own that shape.
		switch strings.ToLower(parts[2]) {
		case "token", "auth", "secret", "password", "cookie",
			"session", "value", "key", "code", "id", "is", "was",
			"are", "were", "equals", "missing",
			"expired", "expires", "invalid", "required",
			"failed", "refreshed":
			return m
		}
		return parts[1] + " ****"
	})
	if credentialGateRE.MatchString(s) {
		s = scrubCredentialLabels(s)
	}
	s = urlUserinfoRE.ReplaceAllString(s, "${1}****@")
	s = uncRE.ReplaceAllString(s, `\\****\****`)
	s = profileWinRE.ReplaceAllString(s, "${1}****")
	s = profileUnixRE.ReplaceAllString(s, "${1}****")
	s = emailRE.ReplaceAllString(s, "****@$1")
	return s
}

// diagnosticValues is the host disk scrubber's diagnostic-word
// set (DISK_SCRUB_DIAG_VALUES in electron/host/host-log.js),
// verbatim: a value after a credential label that IS one of
// these words is prose ("token expires", "auth_token is
// missing"); anything else is treated as the secret it names.
// Keep the two lists in sync.
var diagnosticValues = func() map[string]bool {
	m := make(map[string]bool)
	for _, w := range strings.Fields(`expires expired required invalid missing failed failure changed reset strength auth authentication mode check checks policy consent banner started closed opened established locked unlocked enabled disabled accepted denied timeout ok success successful ready available unavailable present absent found set unset empty none null true false is was are the a an not no for to of in on at by with from this that it its new old current valid verified verification login user username account service services file files key keys value values length count type name id code status error errors attempt attempts retry retries limit limits window windows bucket buckets rate rates header headers field fields based using used use uses point points node nodes host hosts server servers endpoint endpoints relay relays list lists total version result results reason reasons path paths interface adapter route routes table tables names ids types address addresses resolved resolving connecting connected disconnected online offline unknown exit exits dial dialing via through without tcp udp http https socks proxy proxies tunnel tunnels link links hop hops peer peers gateway gateways dns ip ipv4 ipv6 port ports latency ping pings ms second seconds minute minutes state states phase phases rotation rotated management generation derivation exchange agreement refresh refreshed renewal renew correct incorrect wrong basic bearer digest balance sealed unsealed strict relaxed enforced optional mandatory always never auto manual default custom primary secondary active inactive healthy unhealthy pending open granted blocked allowed permitted forbidden were equals token secret password cookie session auth credential credentials signature jwt seed mnemonic vault nonce salt wallet recovery backup verification refresh string text data answer expiry phrase word label content hash`) {
		m[w] = true
	}
	return m
}()

// isDiagnosticValue reports whether a space-separated value
// after a credential label is a diagnostic word rather than a
// secret. A quoted value is never diagnostic (fail-closed, JS
// parity).
func isDiagnosticValue(value string, assign bool) bool {
	if value == "" || value[0] == '"' || value[0] == '\'' {
		return false
	}
	// Assign form: Authorization: Bearer <value> — the scheme
	// word is part of the credential, never diagnostic there
	// (JS isDiskDiagValue parity).
	if assign {
		switch strings.ToLower(strings.TrimRight(value, ".=")) {
		case "bearer", "basic", "digest":
			return false
		}
	}
	// Trailing = trimmed: the assign rule already redacted
	// secret key=<value> to secret key=****; re-judging value
	// key= as a secret mangled it to secret ********.
	bare := strings.TrimRight(value, ".=")
	if diagnosticValues[strings.ToLower(bare)] {
		return true
	}
	// A plain number is a diagnostic field (token_count=5),
	// never the secret itself (JS isDiskDiagValue parity).
	digits, dots := 0, 0
	for i := 0; i < len(bare); i++ {
		switch {
		case bare[i] >= '0' && bare[i] <= '9':
			digits++
		case bare[i] == '.':
			dots++
		default:
			return false
		}
	}
	return digits > 0 && dots <= 1
}
