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
		`secret key is hunter2value`:      `secret key is ****`,
		`token value is abc123secret`:     `token value is ****`,
		`secret key: hunter2value`:        `secret key: ****`,
		`secret key=hunter2value`:         `secret key=****`,
		`session id is abc123session`:     `session id is ****`,
		`api key is abc123keyvalue`:       `api key is ****`,
		`private key is abc123keymat`:     `private key is ****`,
		`auth token is abc123tok`:         `auth token is ****`,
		`secretKey: abc123secret`:         `secretKey: ****`,
		`{"secretKey":"abc123secret"}`:    `{"secretKey":****}`,
		`secret key is: hunter2value`:     `secret key is: ****`,
		`token value is: abc123secret`:    `token value is: ****`,
		`secret-key is hunter2value`:      `secret-key is ****`,
		`secret_key is hunter2value`:      `secret_key is ****`,
		`session-id is abc123session`:     `session-id is ****`,
		`secretKey is abc123secret`:       `secretKey is ****`,
		`secretKey value is abc123secret`: `secretKey value is ****`,
		`secret is key hunter2value`:      `secret is key ****`,
		// Explicit-separator values under the bare form's
		// 8-character floor (CI Locks: abc123s leaked in Go
		// while the JS disk scrubber redacted it).
		`secretKey value is abc123s`:   `secretKey value is ****`,
		`secret key is hunter2`:        `secret key is ****`,
		`token value is abc123`:        `token value is ****`,
		`auth token is abc123`:         `auth token is ****`,
		`secret is key hunter2`:        `secret is key ****`,
		`secretKey value is "abc123s"`: `secretKey value is ****`,
		`secretKey value is 'abc123s'`: `secretKey value is ****`,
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

// REPAIR 2094 (rescan 2094 L1): compound/camel credential
// labels leaked in Go — auth_token/authToken/tokenValue/
// client_secret/db_password (stem not at a word boundary),
// access_token/refreshToken, cookie/authorization space forms
// (absent from the space list), purely alphabetic explicit
// values (digit-or-symbol guard) and short bare values
// (8-character floor) — while the host disk scrubber redacted
// them. The label is now the host's grammar (compound prefix +
// stem + compound/camel suffix) and the prose guard is the
// host's diagnostic-word set. Every form named in
// rescan-windows-2094-2026-12-18.md is locked here; the JS
// side is locked in repair2094-laneA-stub-test.cjs.
func TestScrubLogLineCompoundCamelForms(t *testing.T) {
	cases := map[string]string{
		`auth_token is abc123tok`:         `auth_token is ****`,
		`authToken is abc123tok`:          `authToken is ****`,
		`token-value is abc123tok`:        `token-value is ****`,
		`token_value is abc123tok`:        `token_value is ****`,
		`session_token is abc123tok`:      `session_token is ****`,
		`bearer_token is abc123tok`:       `bearer_token is ****`,
		`csrf_token is abc123tok`:         `csrf_token is ****`,
		`api_token is abc123tok`:          `api_token is ****`,
		`auth_cookie is abc123tok`:        `auth_cookie is ****`,
		`session_cookie is abc123tok`:     `session_cookie is ****`,
		`tokenValue is abc123tok`:         `tokenValue is ****`,
		`secretValue is abc123tok`:        `secretValue is ****`,
		`passwordValue is abc123tok`:      `passwordValue is ****`,
		`cookieValue is abc123tok`:        `cookieValue is ****`,
		`authorizationValue is abc123tok`: `authorizationValue is ****`,
		`client_secret is abc123tok`:      `client_secret is ****`,
		`clientSecret is abc123tok`:       `clientSecret is ****`,
		`shared_secret is abc123tok`:      `shared_secret is ****`,
		`app_secret is abc123tok`:         `app_secret is ****`,
		`master_password is abc123tok`:    `master_password is ****`,
		`user_password is abc123tok`:      `user_password is ****`,
		`db_password is abc123tok`:        `db_password is ****`,
		`login_password is abc123tok`:     `login_password is ****`,
		`access_token is abc123tok`:       `access_token is ****`,
		`refresh_token is abc123tok`:      `refresh_token is ****`,
		`accessToken is abc123tok`:        `accessToken is ****`,
		`refreshToken is abc123tok`:       `refreshToken is ****`,
		`cookie is abc123tok`:             `cookie is ****`,
		`cookie value is abc123tok`:       `cookie value is ****`,
		`authorization is abc123tok`:      `authorization is ****`,
		`secret is hunterx`:               `secret is ****`,
		`password is hunterx`:             `password is ****`,
		`secretKey value is hunterx`:      `secretKey value is ****`,
		`token abc123`:                    `token ****`,
		`secret hunter2`:                  `secret ****`,
		`password hunter2`:                `password ****`,
		// Same grammar, other separators / prefix shapes.
		`auth_token=abc123tok`:         `auth_token=****`,
		`clientSecret: abc123tok`:      `clientSecret: ****`,
		`{"auth_token":"abc123tok"}`:   `{"auth_token":****}`,
		`client secret is abc123tok`:   `client secret is ****`,
		`my_custom_token is abc123tok`: `my_custom_token is ****`,
		`myCustomToken is abc123tok`:   `myCustomToken is ****`,
		`auth_token abc123tok`:         `auth_token ****`,
		`tokenValue=abc123tok`:         `tokenValue=****`,
		`bearer token is abc123tok`:    `bearer token is ****`,
		`basic auth is abc123tok`:      `basic auth is ****`,
		// Prose and ordinary fields are not credentials.
		`secret key is missing`:         `secret key is missing`,
		`secretKey value is missing`:    `secretKey value is missing`,
		`token value is invalid`:        `token value is invalid`,
		`exit code 1`:                   `exit code 1`,
		`auth_token is missing`:         `auth_token is missing`,
		`client_secret is missing`:      `client_secret is missing`,
		`tokenValue is invalid`:         `tokenValue is invalid`,
		`cookie is missing`:             `cookie is missing`,
		`password is correct`:           `password is correct`,
		`token expires`:                 `token expires`,
		`secret key rotation failed`:    `secret key rotation failed`,
		`monkey is banana`:              `monkey is banana`,
		`keyboard is us`:                `keyboard is us`,
		`author is alice`:               `author is alice`,
		`token_only=false`:              `token_only=false`,
		`the access token expires soon`: `the access token expires soon`,
		`OAuth token refreshed`:         `OAuth token refreshed`,
		`refresh token is required`:     `refresh token is required`,
		`session closed`:                `session closed`,
		`cookie policy is required`:     `cookie policy is required`,
		`token count is 5`:              `token count is 5`,
		`auth Basic dXNlcjpwYXNz`:       `auth Basic ****`,
		`invalid refresh token`:         `invalid refresh token`,
		`no refresh token available`:    `no refresh token available`,
	}
	for in, want := range cases {
		if got := scrubLogLine(in); got != want {
			t.Errorf("scrub %q:\n got %q\nwant %q", in, got, want)
		}
	}
	// Perf bound: a stem-dense shaped line at ring-cap size and
	// a common prose line both stay in single-digit/low-double
	// milliseconds (grammar runs bounded, RE2 linear, gate
	// skips stem-free lines). Generous ceiling for CI load.
	for name, line := range map[string]string{
		"stem-dense": strings.Repeat("auth token ", 186),
		"prose":      strings.Repeat("the quick brown fox jumps over ", 66),
		"underscore": strings.Repeat("a_", 1024),
		"camel":      strings.Repeat("aA", 1024),
	} {
		start := time.Now()
		for i := 0; i < 20; i++ {
			scrubLogLine(line)
		}
		if ms := time.Since(start).Milliseconds(); ms > 2000 {
			t.Errorf("scrub perf %s: 20 lines took %dms", name, ms)
		}
	}
	if strings.Contains(scrubLogLine(strings.Repeat("my_custom_auth_token is abc123tok ", 60)), "abc123tok") {
		t.Errorf("compound repeat leaked secret")
	}
}

// REPAIR 2094 (rescan 56e526f L1): suffix/stem/caps residual —
// tokenString/token_type/secret_answer (suffix outside the
// old list), credentials/pass_phrase/jwt/bearer/digest/
// key_id/verification_code family (stem outside the old
// list), a_b_c_d_token and >32-char segments (caps) leaked
// in Go while the host export redacted them. Generic
// joined/camel suffix + complete secret-material stems +
// raised caps, mirrored from the host disk scrubber; the JS
// side is locked in repair2094-laneA-stub-test.cjs.
func TestScrubLogLineSuffixStemCapsForms(t *testing.T) {
	labels := []string{
		"tokenString", "secretText", "passwordField", "authHeader",
		"cookieHeader", "authorization_header", "tokenData",
		"secretData", "secret_answer", "token_type", "token_expiry",
		"credentials", "pass_phrase", "jwt", "bearer", "digest",
		"basic", "key_id", "keyId", "verification_code",
		"recovery_code", "backup_code", "one_time_code",
		"two_factor_code", "security_code", "access_code",
		"a_b_c_d_token", strings.Repeat("x", 40) + "_token",
		"token_" + strings.Repeat("y", 40), "myCustomTokenString",
		"verificationCode", "passPhrase", "myJwt", "myCredentials",
		"seed", "mnemonic", "vault", "nonce", "salt", "keypair",
		"passkey", "2fa", "mfa", "authenticator", "presharedkey",
		"clientsecret", "bearertoken", "token_foo", "secret_bar",
		"tokenStringValue", "token string", "secret answer",
	}
	for _, label := range labels {
		for _, line := range []string{
			label + " is abc123secret",
			label + ": abc123secret",
			label + "=abc123secret",
			label + " abc123secret",
			`{"` + label + `":"abc123secret"}`,
		} {
			if got := scrubLogLine(line); strings.Contains(got, "abc123secret") {
				t.Errorf("scrub %q leaked: %q", line, got)
			}
		}
	}
	cases := map[string]string{
		`credentials are abc123secret`: `credentials are ****`,
		`tokens are abc123secret`:      `tokens are ****`,
		`bearer equals abc123secret`:   `bearer equals ****`,
		`author is alice`:              `author is alice`,
		`secretary is alice`:           `secretary is alice`,
		`tokenizer is ready`:           `tokenizer is ready`,
		`token_only=false`:             `token_only=false`,
		`token_count=5`:                `token_count=5`,
		`token count is 5`:             `token count is 5`,
		`session_state=connected`:      `session_state=connected`,
		`invalid refresh token`:        `invalid refresh token`,
		`no refresh token available`:   `no refresh token available`,
		`seed count`:                   `seed count`,
		`vault sealed`:                 `vault sealed`,
		`jwt expired`:                  `jwt expired`,
		`backup is ready`:              `backup is ready`,
		`verification is required`:     `verification is required`,
		`recovery mode`:                `recovery mode`,
		`digest is missing`:            `digest is missing`,
		`credentials are missing`:      `credentials are missing`,
		`key_id is missing`:            `key_id is missing`,
	}
	for in, want := range cases {
		if got := scrubLogLine(in); got != want {
			t.Errorf("scrub %q:\n got %q\nwant %q", in, got, want)
		}
	}
}

// REPAIR 2094 (rescan 63e08d4 L1): a plain number was
// diagnostic for EVERY label, so otp is 123456 / pin=1234 /
// verification_code: 654321 / password is 12345678 leaked
// in Go and on disk while export redacted them; labels
// beyond the grammar caps (7+ prefix segments, >48-char
// segment, 7+ suffixes, glued tokenfoo) leaked the same
// way. Numeric is diagnostic only for a diagnostic field
// (token_count=5 stays prose); beyond-cap/glued labels
// close via the linear fallback scan. JS side locked in
// repair2094-laneA-stub-test.cjs.
func TestScrubLogLineNumericAndCapsForms(t *testing.T) {
	for _, line := range []string{
		"otp is 123456", "otp: 123456", "otp=123456",
		"pin is 1234", "pin=1234", "pin: 1234",
		"verification_code is 654321", "verification_code: 654321",
		"password is 12345678", "token is 123456",
		"secret is 123456", "password is 1234.5", "token is 3.14",
		"pin is -1234", "pin=1,234", "key_id=12345",
		`{"verification_code":654321}`, `pin: "1234"`,
	} {
		got := scrubLogLine(line)
		for _, secret := range []string{"123456", "1234", "654321", "3.14"} {
			if strings.Contains(got, secret) {
				t.Errorf("scrub %q leaked %q: %q", line, secret, got)
			}
		}
	}
	labels := []string{
		"a_b_c_d_e_f_g_token", "token_a_b_c_d_e_f_g", "tokenfoo",
		"footoken", strings.Repeat("x", 60) + "_token",
		"token_" + strings.Repeat("y", 60),
		"myVeryLongCustomPrefixTokenStringValue",
		strings.Repeat("aB", 10) + "Token",
	}
	for _, label := range labels {
		for _, line := range []string{
			label + " is abc123secret",
			label + ": abc123secret",
			label + "=abc123secret",
			label + " abc123secret",
			`{"` + label + `":"abc123secret"}`,
		} {
			if got := scrubLogLine(line); strings.Contains(got, "abc123secret") {
				t.Errorf("scrub %q leaked: %q", line, got)
			}
		}
	}
	cases := map[string]string{
		`token_count=5`:              `token_count=5`,
		`token count is 5`:           `token count is 5`,
		`token_only=false`:           `token_only=false`,
		`session_state=connected`:    `session_state=connected`,
		`otp_attempts=3`:             `otp_attempts=3`,
		`pin_length=4`:               `pin_length=4`,
		`token type is 2`:            `token type is 2`,
		`token expiry is 1735689600`: `token expiry is 1735689600`,
		`author is alice`:            `author is alice`,
		`secretary is alice`:         `secretary is alice`,
		`tokenizer is ready`:         `tokenizer is ready`,
		`seed is planted`:            `seed is planted`,
		`backup is complete`:         `backup is complete`,
		`refresh is scheduled`:       `refresh is scheduled`,
		`shipping is fast`:           `shipping is fast`,
		`hairpin is bent`:            `hairpin is bent`,
		`seedling is green`:          `seedling is green`,
		`basically is fine`:          `basically is fine`,
		`exit code 1`:                `exit code 1`,
	}
	for in, want := range cases {
		if got := scrubLogLine(in); got != want {
			t.Errorf("scrub %q:\n got %q\nwant %q", in, got, want)
		}
	}
	for name, line := range map[string]string{
		"fallback": strings.Repeat("a_b_c_d_e_f_g_token is abc123tok ", 60),
		"glued":    strings.Repeat("tokenfoo is abc123tok ", 80),
	} {
		start := time.Now()
		for i := 0; i < 20; i++ {
			scrubLogLine(line)
		}
		if ms := time.Since(start).Milliseconds(); ms > 2000 {
			t.Errorf("scrub perf %s: 20 lines took %dms", name, ms)
		}
		if strings.Contains(scrubLogLine(line), "abc123tok") {
			t.Errorf("scrub %s shape leaked secret", name)
		}
	}
}

// REPAIR 2094 (rescan final3 L1): infix + compound glued
// forms — the first infix fix checked only the first stem
// occurrence and only when both glued sides were
// non-prose, and compounds were not glued stems:
// mytokenizer, apikeyfoo, xapikeyy, presharedkeyfoo,
// xpresharedkey, my<stem>{izer,ing,er,s}, stokenfoo,
// ingtokenfoo, stokenstokenfoo leaked in Go while export
// redacted them, and no regression test pinned any infix
// form. Structural rule: compound occurrence anywhere
// qualifies, plain stem occurrence anywhere but the head
// qualifies, head plain stem + prose suffix stays prose
// (tokenizer/author/secretary/seedling/basically), named
// prose words excepted (hairpin, shipping, spin …), every
// occurrence checked, joined form judged too. JS side
// locked in repair2094-laneA-stub-test.cjs.
func TestScrubLogLineInfixGluedCompoundForms(t *testing.T) {
	labels := []string{
		"mytokenizer", "apikeyfoo", "xapikeyy", "presharedkeyfoo",
		"xpresharedkey", "stokenfoo", "ingtokenfoo", "ssecretfoo",
		"stokenstokenfoo", "mytokens", "mysecrets", "mypasswords",
		"mytokening", "mytokener", "myapikey", "sapikey",
		"ingapikey", "apikeyizer", "stoken", "ingtoken",
		"my-tokenizer", "api-keyfoo", "tokenizertokenfoo",
		// final2 named forms, closed then, pinned now:
		"usertokenfoo", "mytokenvalue", "xtokeny",
		"aaapasswordbbb", "myotpcode", "xpinx", "theauthheader",
	}
	for _, label := range labels {
		for _, line := range []string{
			label + " is abc123secret",
			label + ": abc123secret",
			label + "=abc123secret",
			label + " abc123secret",
			`{"` + label + `":"abc123secret"}`,
		} {
			if got := scrubLogLine(line); strings.Contains(got, "abc123secret") {
				t.Errorf("scrub %q leaked: %q", line, got)
			}
		}
	}
	// Systematic: every glued stem infix with prose affixes,
	// every compound in every glued shape.
	for _, stem := range strings.Fields(`authorization authenticator credentials credential passphrase signature verification password passcode passkey recovery mnemonic refresh session cookie secret bearer digest wallet backup token vault nonce cnonce basic seed salt auth csrf xsrf jwt pwd psk otp pin 2fa mfa`) {
		for _, pre := range []string{"my", "s", "ing", "x"} {
			for _, suf := range []string{"izer", "ing", "er", "s"} {
				line := pre + stem + suf + " is abc123secret"
				if got := scrubLogLine(line); strings.Contains(got, "abc123secret") {
					t.Errorf("scrub %q leaked: %q", line, got)
				}
			}
		}
	}
	for _, c := range strings.Fields(`privatekey publickey masterkey encryptionkey signingkey accesskey clientkey appkey userkey sharedkey apikey secretkey sessionkey bearerkey refreshkey csrfkey xsrfkey presharedkey keyid keypair keystore keyfile keytab keychain keyring passphrase password passcode passkey securitycode accesscode unlockcode resetcode verifycode onetimecode twofactorcode multifactorcode sessionid`) {
		for _, label := range []string{
			c + "foo", "x" + c, "x" + c + "y", "my" + c,
			c + "izer", "s" + c, "my" + c + "s", "s" + c + "foo",
		} {
			line := label + " is abc123secret"
			if got := scrubLogLine(line); strings.Contains(got, "abc123secret") {
				t.Errorf("scrub %q leaked: %q", line, got)
			}
		}
	}
	cases := map[string]string{
		`tokenizer is ready`:  `tokenizer is ready`,
		`author is alice`:     `author is alice`,
		`secretary is alice`:  `secretary is alice`,
		`seedling is green`:   `seedling is green`,
		`basically is fine`:   `basically is fine`,
		`hairpin is bent`:     `hairpin is bent`,
		`shipping is fast`:    `shipping is fast`,
		`spin is fast`:        `spin is fast`,
		`assault is alice`:    `assault is alice`,
		`basalt is alice`:     `basalt is alice`,
		`saltwater is alice`:  `saltwater is alice`,
		`kingpin is alice`:    `kingpin is alice`,
		`linchpin is alice`:   `linchpin is alice`,
		`clothespin is alice`: `clothespin is alice`,
		`linseed is alice`:    `linseed is alice`,
		`flaxseed is alice`:   `flaxseed is alice`,
		`birdseed is alice`:   `birdseed is alice`,
		`pinpoint is alice`:   `pinpoint is alice`,
		`pinpoints is alice`:  `pinpoints is alice`,
		`pinterest is alice`:  `pinterest is alice`,
		`pinata is alice`:     `pinata is alice`,
		`token_count=5`:       `token_count=5`,
		`otp_attempts=3`:      `otp_attempts=3`,
	}
	for in, want := range cases {
		if got := scrubLogLine(in); got != want {
			t.Errorf("scrub %q:\n got %q\nwant %q", in, got, want)
		}
	}
	for name, line := range map[string]string{
		"infix":    strings.Repeat("mytokenizer is abc123tok ", 80),
		"compound": strings.Repeat("xapikeyy is abc123tok ", 80),
		"joined":   strings.Repeat("my-tokenizer is abc123tok ", 80),
	} {
		start := time.Now()
		for i := 0; i < 20; i++ {
			scrubLogLine(line)
		}
		if ms := time.Since(start).Milliseconds(); ms > 2000 {
			t.Errorf("scrub perf %s: 20 lines took %dms", name, ms)
		}
		if strings.Contains(scrubLogLine(line), "abc123tok") {
			t.Errorf("scrub %s shape leaked secret", name)
		}
	}
}
