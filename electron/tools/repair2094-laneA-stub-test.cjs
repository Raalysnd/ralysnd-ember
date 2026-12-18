'use strict';
/* REPAIR 2094 lane A (rescan 2093 M1 + L3) — disk scrub
 * quadratic + Mozilla ring/poller freeze, secret key/token
 * value forms.
 * M1 before (live probe, this VM): shaped line \a\a… or
 * "password":"\a… cost 8 KiB ~113 ms, 16 KiB ~410 ms,
 * 100 KiB ~17 s sync on main; a.a.a… was worse (100 KiB
 * ~37 s). After: sample capped at 2048 chars before any
 * regex, every run before a required delimiter bounded to
 * its real maximum, ring messages capped in the Go hub
 * (core/internal/logx, Go tests there), poller caps on
 * ingest and scrubs in time-budgeted slices.
 * L3 before: `secret key is <value>` / `token value is
 * <value>` reached disk verbatim. */
const fs = require('fs');
const path = require('path');
const hostDir = path.join(__dirname, '..', 'host');
const electronDir = path.join(__dirname, '..');
let fails = 0, count = 0;
const ok = (cond, name, extra) => {
  count++;
  console.log((cond ? 'ok   ' : 'FAIL ') + name + (cond ? '' : (extra ? ' :: ' + extra : '')));
  if (!cond) fails++;
};

function main() {
  const { scrubChildLineForDisk, isAccessLogLine, DISK_SCRUB_MAX_CHARS } =
    require(path.join(hostDir, 'host-log'));

  /* ================= L3: secret key / token value forms ================= */
  const leaks = [
    ['secret key is', 'secret key is hunter2value', 'hunter2value'],
    ['token value is', 'token value is abc123secret', 'abc123secret'],
    ['secret key:', 'secret key: hunter2value', 'hunter2value'],
    ['secret key=', 'secret key=hunter2value', 'hunter2value'],
    ['secret is', 'secret is hunter2value', 'hunter2value'],
    ['token is', 'token is abc123secret', 'abc123secret'],
    ['session id is', 'session id is abc123session', 'abc123session'],
    ['api key is', 'api key is abc123keyvalue', 'abc123keyvalue'],
    ['access token value is', 'access token value is abc123tok', 'abc123tok'],
    ['auth token is', 'auth token is abc123tok', 'abc123tok'],
    ['password value is', 'password value is hunter2value', 'hunter2value'],
    ['private key is', 'private key is abc123keymat', 'abc123keymat'],
    ['secretKey:', 'secretKey: abc123secret', 'abc123secret'],
    ['JSON secretKey', '{"secretKey":"abc123secret"}', 'abc123secret'],
    ['secret key is:', 'secret key is: hunter2value', 'hunter2value'],
    ['token value is:', 'token value is: abc123secret', 'abc123secret'],
    ['secret-key is', 'secret-key is hunter2value', 'hunter2value'],
    ['secret_key is', 'secret_key is hunter2value', 'hunter2value'],
    ['session-id is', 'session-id is abc123session', 'abc123session'],
    ['secretKey is', 'secretKey is abc123secret', 'abc123secret'],
    ['secretKey value is', 'secretKey value is abc123secret', 'abc123secret'],
    ['secret is key', 'secret is key hunter2value', 'hunter2value'],
    /* Short explicit-separator values: Go leaked these under
     * its bare-form 8-char floor (CI Locks) while this
     * scrubber redacted them — same cases locked in
     * core/internal/logx/repair2094_test.go. */
    ['secretKey value is short', 'secretKey value is abc123s', 'abc123s'],
    ['secret key is short', 'secret key is hunter2', 'hunter2'],
    ['token value is short', 'token value is abc123', 'abc123'],
    ['auth token is short', 'auth token is abc123', 'abc123'],
    ['secret is key short', 'secret is key hunter2', 'hunter2'],
    ['secretKey value is quoted short', 'secretKey value is "abc123s"', 'abc123s'],
    ['unterminated JSON password', '"password":"hunter2secret', 'hunter2secret'],
  ];
  for (const [name, line, secret] of leaks) {
    const out = scrubChildLineForDisk(line);
    ok(!out.includes(secret), 'L3 disk scrub hides ' + name, out);
  }
  const prose = [
    'secret key is missing',
    'secretKey value is missing',
    'token value is invalid',
    'secret key rotation failed',
    'password policy is required',
    'session closed',
    'exit code 1',
    'the token expires soon',
    'normal diagnostic line port:10808 pid:1234',
    'version 1.2.3 build 2093',
    'at 12:34:56 port:10808',
  ];
  for (const line of prose) {
    ok(scrubChildLineForDisk(line) === line,
      'L3 disk scrub keeps prose: ' + line, scrubChildLineForDisk(line));
  }

  /* ============ L1 (rescan 2094): compound/camel labels ============
   * The enumerated label list leaked every compound whose stem
   * was not at a word boundary (auth_token on disk AND export,
   * authToken/tokenValue/client_secret/… on disk; Go leaked the
   * same family plus access/refresh/cookie/authorization space
   * forms, alphabetic explicit values and short bare values —
   * locked in core/internal/logx/repair2094_test.go). The label
   * is now a grammar (compound prefix + stem + compound/camel
   * suffix) shared by disk, export and Go. Every form named in
   * rescan-windows-2094-2026-12-18.md is locked here on disk,
   * host export and the renderer mirror, prose included. */
  {
    const { scrubLogLineForExport } =
      require(path.join(hostDir, 'host-log'));
    const appSrc = fs.readFileSync(
      path.join(electronDir, 'renderer', 'app.js'), 'utf8');
    const extractFn = (src, marker) => {
      const a = src.indexOf(marker);
      let depth = 0;
      for (let i = src.indexOf('{', a); i < src.length; i++) {
        if (src[i] === '{') depth++;
        else if (src[i] === '}') { depth--; if (!depth) return src.slice(a, i + 1); }
      }
      throw new Error('extract: ' + marker);
    };
    const scrubReportLogLine = new Function(
      extractFn(appSrc, 'function scrubReportLogLine') +
      '\n;return scrubReportLogLine;')();
    const compoundLeaks = [
      'auth_token is abc123tok', 'authToken is abc123tok',
      'token-value is abc123tok', 'token_value is abc123tok',
      'session_token is abc123tok', 'bearer_token is abc123tok',
      'csrf_token is abc123tok', 'api_token is abc123tok',
      'auth_cookie is abc123tok', 'session_cookie is abc123tok',
      'tokenValue is abc123tok', 'secretValue is abc123tok',
      'passwordValue is abc123tok', 'cookieValue is abc123tok',
      'authorizationValue is abc123tok', 'client_secret is abc123tok',
      'clientSecret is abc123tok', 'shared_secret is abc123tok',
      'app_secret is abc123tok', 'master_password is abc123tok',
      'user_password is abc123tok', 'db_password is abc123tok',
      'login_password is abc123tok', 'access_token is abc123tok',
      'refresh_token is abc123tok', 'accessToken is abc123tok',
      'refreshToken is abc123tok', 'cookie is abc123tok',
      'cookie value is abc123tok', 'authorization is abc123tok',
      'secret is hunterx', 'password is hunterx',
      'secretKey value is hunterx', 'token abc123',
      'secret hunter2', 'password hunter2',
      /* Same grammar, other separators / prefix shapes. */
      'auth_token=abc123tok', 'clientSecret: abc123tok',
      '{"auth_token":"abc123tok"}', 'client secret is abc123tok',
      'my_custom_token is abc123tok', 'myCustomToken is abc123tok',
      'auth_token abc123tok', 'tokenValue=abc123tok',
      'secret key=hunter2value', 'token value=abc123tok',
      'bearer token is abc123tok', 'basic auth is abc123tok',
    ];
    for (const line of compoundLeaks) {
      const secret = line.includes('hunter') ? 'hunter' : 'abc123';
      const disk = scrubChildLineForDisk(line);
      const exp = scrubLogLineForExport(line);
      const rep = scrubReportLogLine(line);
      ok(!disk.includes(secret) && !exp.includes(secret) &&
         !rep.includes(secret) && exp === rep,
        'L1 compound scrub hides: ' + line, disk + ' | ' + exp + ' | ' + rep);
    }
    const compoundProse = [
      'secret key is missing', 'secretKey value is missing',
      'token value is invalid', 'exit code 1',
      'auth_token is missing', 'client_secret is missing',
      'tokenValue is invalid', 'cookie is missing',
      'auth_cookie is missing', 'master_password is missing',
      'password is correct', 'token expires',
      'secret key rotation failed', 'monkey is banana',
      'keyboard is us',
      'the access token expires soon', 'OAuth token refreshed',
      'refresh token is required', 'session closed',
      'cookie policy is required', 'token count is 5',
      'secret key=[redacted]',
    ];
    /* Disk-only prose: export's older label shape over-redacts
     * these fail-closed (author, token_only) — no leak, and
     * widening that shape is out of this lane's scope. */
    for (const line of ['author is alice', 'token_only=false']) {
      ok(scrubChildLineForDisk(line) === line,
        'L1 compound disk keeps prose: ' + line, scrubChildLineForDisk(line));
    }
    for (const line of compoundProse) {
      ok(scrubChildLineForDisk(line) === line &&
         scrubLogLineForExport(line) === line &&
         scrubReportLogLine(line) === line,
        'L1 compound scrub keeps prose: ' + line,
        scrubChildLineForDisk(line) + ' | ' + scrubLogLineForExport(line));
    }
    /* REPAIR 2094 (CI 50227078074): an account-labelled email
     * is redacted whole, domain included — Go scrubLogLine
     * gives 'account **** failed' (repair2092_test.go); disk,
     * export and renderer must likewise hide both the local
     * part and the domain, export === renderer. */
    {
      const line = 'account hamid@yahoo.com failed';
      const disk = scrubChildLineForDisk(line);
      const exp = scrubLogLineForExport(line);
      const rep = scrubReportLogLine(line);
      ok(!disk.includes('hamid') && !disk.includes('yahoo') &&
         !exp.includes('hamid') && !exp.includes('yahoo') &&
         !rep.includes('hamid') && !rep.includes('yahoo') &&
         exp === rep,
        'account email fully redacted (disk/export/renderer)',
        disk + ' | ' + exp + ' | ' + rep);
    }
    /* Perf: compound-shaped lines at the disk cap stay bounded
     * (grammar runs are segment/count bounded; sample capped). */
    const compoundShapes = [
      ['underscore-chain', 'a_'.repeat(1024)],
      ['camel-chain', 'aA'.repeat(1024)],
      ['spaced-words', 'word '.repeat(410)],
      ['spaced-stems', 'auth token '.repeat(186)],
      ['compound-repeat', 'my_custom_auth_token is abc123tok '.repeat(60)],
    ];
    for (const [name, line] of compoundShapes) {
      const t0 = Date.now();
      for (let i = 0; i < 200; i++) scrubChildLineForDisk(line);
      const ms = Date.now() - t0;
      ok(ms < 2000, 'L1 perf 200 compound ' + name + ' lines < 2000ms',
        ms + 'ms');
      ok(!scrubChildLineForDisk(line).includes('abc123tok'),
        'L1 compound shape hides secret: ' + name);
    }
  }


  /* ============ L1 (rescan 56e526f): suffix/stem/caps ============
   * tokenString/secretText/passwordField/authHeader/token_type/
   * secret_answer (suffix outside the old list), credentials/
   * pass_phrase/jwt/bearer/digest/key_id/verification_code
   * family (stem outside the old list), a_b_c_d_token and
   * >32-char segments (caps) leaked on disk/Go while export
   * redacted them. Generic joined/camel suffix + complete
   * secret-material stems + raised caps, mirrored in Go
   * (repair2094_test.go). */
  {
    const { scrubLogLineForExport } =
      require(path.join(hostDir, 'host-log'));
    const appSrc = fs.readFileSync(
      path.join(electronDir, 'renderer', 'app.js'), 'utf8');
    const extractFn = (src, marker) => {
      const a = src.indexOf(marker);
      let depth = 0;
      for (let i = src.indexOf('{', a); i < src.length; i++) {
        if (src[i] === '{') depth++;
        else if (src[i] === '}') { depth--; if (!depth) return src.slice(a, i + 1); }
      }
      throw new Error('extract: ' + marker);
    };
    const scrubReportLogLine = new Function(
      extractFn(appSrc, 'function scrubReportLogLine') +
      '\n;return scrubReportLogLine;')();
    const labels = [
      'tokenString', 'secretText', 'passwordField', 'authHeader',
      'cookieHeader', 'authorization_header', 'tokenData',
      'secretData', 'secret_answer', 'token_type', 'token_expiry',
      'credentials', 'pass_phrase', 'jwt', 'bearer', 'digest',
      'basic', 'key_id', 'keyId', 'verification_code',
      'recovery_code', 'backup_code', 'one_time_code',
      'two_factor_code', 'security_code', 'access_code',
      'a_b_c_d_token', 'x'.repeat(40) + '_token',
      'token_' + 'y'.repeat(40), 'myCustomTokenString',
      'verificationCode', 'passPhrase', 'myJwt', 'myCredentials',
      'seed', 'mnemonic', 'vault', 'nonce', 'salt', 'keypair',
      'passkey', '2fa', 'mfa', 'authenticator', 'presharedkey',
      'clientsecret', 'bearertoken', 'token_foo', 'secret_bar',
      'tokenStringValue', 'token string', 'secret answer',
    ];
    for (const label of labels) {
      for (const line of [label + ' is abc123secret',
        label + ': abc123secret', label + '=abc123secret',
        label + ' abc123secret',
        JSON.stringify({ [label]: 'abc123secret' })]) {
        const disk = scrubChildLineForDisk(line);
        const exp = scrubLogLineForExport(line);
        const rep = scrubReportLogLine(line);
        ok(!disk.includes('abc123secret') && !exp.includes('abc123secret') &&
           !rep.includes('abc123secret'),
          'L1-56e suffix/stem/caps scrub hides: ' + line,
          disk + ' | ' + exp + ' | ' + rep);
      }
    }
    for (const line of ['credentials are abc123secret',
      'tokens are abc123secret', 'bearer equals abc123secret']) {
      ok(!scrubChildLineForDisk(line).includes('abc123secret'),
        'L1-56e copula scrub hides: ' + line, scrubChildLineForDisk(line));
    }
    const prose56 = [
      'author is alice', 'secretary is alice', 'tokenizer is ready',
      'token_only=false', 'token_count=5', 'token count is 5',
      'session_state=connected', 'invalid refresh token',
      'no refresh token available', 'seed count', 'vault sealed',
      'jwt expired', 'backup is ready', 'verification is required',
      'recovery mode', 'digest is missing',
      'credentials are missing', 'key_id is missing',
    ];
    for (const line of prose56) {
      ok(scrubChildLineForDisk(line) === line,
        'L1-56e disk keeps prose: ' + line, scrubChildLineForDisk(line));
    }
    const shapes56 = [
      ['camel-chain', 'aA'.repeat(1024)],
      ['suffix-chain', 'tokenValue'.repeat(200)],
      ['prefix-chain', 'a_b_c_d_e_f_token is abc123tok '.repeat(60)],
      ['key-repeat', 'key '.repeat(512)],
    ];
    for (const [name, line] of shapes56) {
      const t0 = Date.now();
      for (let i = 0; i < 200; i++) scrubChildLineForDisk(line);
      const ms = Date.now() - t0;
      ok(ms < 2000, 'L1-56e perf 200 ' + name + ' lines < 2000ms', ms + 'ms');
      ok(!scrubChildLineForDisk(line).includes('abc123tok'),
        'L1-56e shape hides secret: ' + name);
    }
  }

  /* ============ L1 (rescan 63e08d4): numeric + caps ============
   * A plain number was diagnostic for EVERY label, so
   * otp is 123456 / pin=1234 / verification_code: 654321 /
   * password is 12345678 leaked on disk/Go while export
   * redacted them; labels beyond the grammar caps (7+
   * prefix segments, >48-char segment, 7+ suffixes, glued
   * tokenfoo) leaked the same way. Numeric is diagnostic
   * only for a diagnostic field (token_count=5 stays
   * prose); beyond-cap/glued labels close via the linear
   * fallback scan. Mirrored in Go (repair2094_test.go).
   * Also locks the CI 50203067723 SyntaxError: the disk
   * grammar must load on Node without inline regex
   * modifiers ((?-i:...) is Go RE2, not portable JS) —
   * requiring host-log above already proves it loads; the
   * author/secretary prose below proves case-sensitivity
   * survived without them. */
  {
    const numericLeaks = [
      'otp is 123456', 'otp: 123456', 'otp=123456',
      'pin is 1234', 'pin=1234', 'pin: 1234',
      'verification_code is 654321', 'verification_code: 654321',
      'password is 12345678', 'token is 123456',
      'secret is 123456', 'password is 1234.5', 'token is 3.14',
      'pin is -1234', 'pin=1,234', 'key_id=12345',
      '{"verification_code":654321}', 'pin: "1234"',
    ];
    for (const line of numericLeaks) {
      const disk = scrubChildLineForDisk(line);
      ok(!/123456|1234|654321|3\.14/.test(disk),
        'L1-63e numeric secret hides: ' + line, disk);
    }
    const capLabels = [
      'a_b_c_d_e_f_g_token', 'token_a_b_c_d_e_f_g', 'tokenfoo',
      'footoken', 'x'.repeat(60) + '_token',
      'token_' + 'y'.repeat(60),
      'myVeryLongCustomPrefixTokenStringValue',
      'aB'.repeat(10) + 'Token',
    ];
    for (const label of capLabels) {
      for (const line of [label + ' is abc123secret',
        label + ': abc123secret', label + '=abc123secret',
        label + ' abc123secret',
        JSON.stringify({ [label]: 'abc123secret' })]) {
        const disk = scrubChildLineForDisk(line);
        ok(!disk.includes('abc123secret'),
          'L1-63e beyond-cap/glued hides: ' + line.slice(0, 70), disk);
      }
    }
    const prose63 = [
      'token_count=5', 'token count is 5', 'token_only=false',
      'session_state=connected', 'otp_attempts=3',
      'pin_length=4', 'token type is 2',
      'token expiry is 1735689600',
      'author is alice', 'secretary is alice',
      'tokenizer is ready', 'seed is planted',
      'backup is complete', 'refresh is scheduled',
      'shipping is fast', 'hairpin is bent',
      'seedling is green', 'basically is fine',
      'exit code 1',
    ];
    for (const line of prose63) {
      ok(scrubChildLineForDisk(line) === line,
        'L1-63e disk keeps prose: ' + line, scrubChildLineForDisk(line));
    }
    const shapes63 = [
      ['fallback-repeat', 'a_b_c_d_e_f_g_token is abc123tok '.repeat(60)],
      ['glued-repeat', 'tokenfoo is abc123tok '.repeat(80)],
    ];
    for (const [name, line] of shapes63) {
      const t0 = Date.now();
      for (let i = 0; i < 200; i++) scrubChildLineForDisk(line);
      const ms = Date.now() - t0;
      ok(ms < 2000, 'L1-63e perf 200 ' + name + ' lines < 2000ms',
        ms + 'ms');
      ok(!scrubChildLineForDisk(line).includes('abc123tok'),
        'L1-63e shape hides secret: ' + name);
    }
  }

  /* ============ L1 (rescan final3): infix + compound glued ====
   * The first infix fix checked only the first stem
   * occurrence and only when both glued sides were
   * non-prose, and compounds were not glued stems:
   * mytokenizer, apikeyfoo, xapikeyy, presharedkeyfoo,
   * xpresharedkey, my<stem>{izer,ing,er,s}, stokenfoo,
   * ingtokenfoo, stokenstokenfoo leaked on disk/Go while
   * export redacted them, and no regression test pinned
   * any infix form. Structural rule: compound occurrence
   * anywhere qualifies, plain stem occurrence anywhere but
   * the head qualifies, head plain stem + prose suffix
   * stays prose (tokenizer/author/secretary/seedling/
   * basically), named prose words excepted (hairpin,
   * shipping, spin …), every occurrence checked, joined
   * form judged too. Mirrored in Go (repair2094_test.go). */
  {
    const infixLabels = [
      'mytokenizer', 'apikeyfoo', 'xapikeyy', 'presharedkeyfoo',
      'xpresharedkey', 'stokenfoo', 'ingtokenfoo', 'ssecretfoo',
      'stokenstokenfoo', 'mytokens', 'mysecrets', 'mypasswords',
      'mytokening', 'mytokener', 'myapikey', 'sapikey',
      'ingapikey', 'apikeyizer', 'stoken', 'ingtoken',
      'my-tokenizer', 'api-keyfoo', 'tokenizertokenfoo',
      /* final2 named forms, closed then, pinned now: */
      'usertokenfoo', 'mytokenvalue', 'xtokeny',
      'aaapasswordbbb', 'myotpcode', 'xpinx', 'theauthheader',
    ];
    for (const label of infixLabels) {
      for (const line of [label + ' is abc123secret',
        label + ': abc123secret', label + '=abc123secret',
        label + ' abc123secret',
        JSON.stringify({ [label]: 'abc123secret' })]) {
        const disk = scrubChildLineForDisk(line);
        ok(!disk.includes('abc123secret'),
          'L1-final3 infix/compound glued hides: ' + line, disk);
      }
    }
    /* Systematic: every glued stem infix with prose affixes,
     * every compound in every glued shape. */
    const gluedStems = ('authorization authenticator credentials ' +
      'credential passphrase signature verification password ' +
      'passcode passkey recovery mnemonic refresh session cookie ' +
      'secret bearer digest wallet backup token vault nonce ' +
      'cnonce basic seed salt auth csrf xsrf jwt pwd psk otp pin ' +
      '2fa mfa').split(' ');
    const stemLeaks = [];
    for (const stem of gluedStems) {
      for (const pre of ['my', 's', 'ing', 'x']) {
        for (const suf of ['izer', 'ing', 'er', 's']) {
          const line = pre + stem + suf + ' is abc123secret';
          if (scrubChildLineForDisk(line).includes('abc123secret')) {
            stemLeaks.push(line);
          }
        }
      }
    }
    ok(stemLeaks.length === 0,
      'L1-final3 my/s/ing/x<stem>{izer,ing,er,s} all hide (' +
      gluedStems.length * 16 + ' shapes)', stemLeaks.join(' | '));
    const compounds = ('privatekey publickey masterkey ' +
      'encryptionkey signingkey accesskey clientkey appkey ' +
      'userkey sharedkey apikey secretkey sessionkey bearerkey ' +
      'refreshkey csrfkey xsrfkey presharedkey keyid keypair ' +
      'keystore keyfile keytab keychain keyring passphrase ' +
      'password passcode passkey securitycode accesscode ' +
      'unlockcode resetcode verifycode onetimecode ' +
      'twofactorcode multifactorcode sessionid').split(' ');
    const compoundLeaks = [];
    for (const c of compounds) {
      for (const label of [c + 'foo', 'x' + c, 'x' + c + 'y',
        'my' + c, c + 'izer', 's' + c, 'my' + c + 's',
        's' + c + 'foo']) {
        const line = label + ' is abc123secret';
        if (scrubChildLineForDisk(line).includes('abc123secret')) {
          compoundLeaks.push(line);
        }
      }
    }
    ok(compoundLeaks.length === 0,
      'L1-final3 compounds glued in every shape hide (' +
      compounds.length * 8 + ' shapes)', compoundLeaks.join(' | '));
    const proseFinal3 = [
      'tokenizer is ready', 'author is alice',
      'secretary is alice', 'seedling is green',
      'basically is fine', 'hairpin is bent',
      'shipping is fast', 'spin is fast',
      'assault is alice', 'basalt is alice',
      'saltwater is alice', 'kingpin is alice',
      'linchpin is alice', 'clothespin is alice',
      'linseed is alice', 'flaxseed is alice',
      'birdseed is alice', 'pinpoint is alice',
      'pinpoints is alice', 'pinterest is alice',
      'pinata is alice', 'token_count=5', 'otp_attempts=3',
    ];
    for (const line of proseFinal3) {
      ok(scrubChildLineForDisk(line) === line,
        'L1-final3 disk keeps prose: ' + line,
        scrubChildLineForDisk(line));
    }
    const shapesFinal3 = [
      ['infix-repeat', 'mytokenizer is abc123tok '.repeat(80)],
      ['compound-repeat', 'xapikeyy is abc123tok '.repeat(80)],
      ['joined-repeat', 'my-tokenizer is abc123tok '.repeat(80)],
    ];
    for (const [name, line] of shapesFinal3) {
      const t0 = Date.now();
      for (let i = 0; i < 200; i++) scrubChildLineForDisk(line);
      const ms = Date.now() - t0;
      ok(ms < 2000, 'L1-final3 perf 200 ' + name + ' lines < 2000ms',
        ms + 'ms');
      ok(!scrubChildLineForDisk(line).includes('abc123tok'),
        'L1-final3 shape hides secret: ' + name);
    }
  }

  /* ================= M1: sample cap before scrub ================= */
  ok(DISK_SCRUB_MAX_CHARS === 2048, 'M1 disk sample cap is 2048 chars');
  const longTail = 'head ok ' + 'x'.repeat(5000) + ' secret key is tailsecret99';
  const capped = scrubChildLineForDisk(longTail);
  ok(!capped.includes('tailsecret99') && /\[truncated \d+ chars\]/.test(capped),
    'M1 over-cap tail dropped and counted, never written', capped.slice(-60));
  ok(capped.length <= DISK_SCRUB_MAX_CHARS + 64,
    'M1 capped output bounded', 'len=' + capped.length);
  /* A token split by the cap: cut back to the last whitespace
   * so its head is not left unjudged on disk. */
  const split = 'word '.repeat(300) + 'johnsmith@' + 'example.com ' + 'y'.repeat(3000);
  const splitOut = scrubChildLineForDisk(split);
  ok(!splitOut.includes('johnsmith'),
    'M1 cap-split token head not left behind', splitOut.slice(-80));
  ok(scrubChildLineForDisk('short line') === 'short line',
    'M1 under-cap line untouched (no marker)');

  /* ================= M1: linear regexes (perf probe) ================= */
  /* Generous ceiling: before the fix the 100 KiB shapes cost
   * 6-37 s each on this VM; after, single-digit ms. The cap
   * alone would pass these, so also probe AT the cap with a
   * full tick of shaped lines (the poller flood shape). */
  const shapes = [
    ['backslash-a', (n) => '\\a'.repeat(n / 2)],
    ['password-json', (n) => '"password":"' + '\\a'.repeat((n - 13) / 2)],
    ['dot-a', (n) => 'a.'.repeat(n / 2)],
    ['colon-hex', (n) => 'abcd:'.repeat(n / 5)],
    ['dash-a', (n) => 'a-'.repeat(n / 2)],
    ['bracket-colon', (n) => '[a:'.repeat(n / 3)],
    ['tcp-repeat', (n) => 'tcp:a-'.repeat(n / 6)],
  ];
  for (const [name, make] of shapes) {
    for (const kib of [8, 16, 100]) {
      const s = make(kib * 1024);
      const t0 = Date.now();
      scrubChildLineForDisk(s);
      const ms = Date.now() - t0;
      ok(ms < 500, 'M1 perf ' + name + ' ' + kib + 'KiB < 500ms', ms + 'ms');
    }
  }
  {
    const line = '\\a'.repeat(4096); // one shaped 8 KiB child line
    const t0 = Date.now();
    for (let i = 0; i < 200; i++) scrubChildLineForDisk(line);
    const ms = Date.now() - t0;
    ok(ms < 2000, 'M1 perf 200 shaped 8KiB lines (one tick) < 2000ms', ms + 'ms');
  }
  {
    const s = 'accepted ' + 'a'.repeat(100 * 1024);
    const t0 = Date.now();
    isAccessLogLine(s);
    const ms = Date.now() - t0;
    ok(ms < 500, 'M1 perf isAccessLogLine 100KiB < 500ms', ms + 'ms');
    ok(isAccessLogLine('accepted tcp:1.2.3.4:443 [x -> y]') === true,
      'M1 access shape still detected inside the sample');
  }

  /* ================= M1: poller + ring source pins ================= */
  const mainSrc = fs.readFileSync(path.join(electronDir, 'main.js'), 'utf8');
  /* final5 L-4 reshaped retain to one backward pass; the
   * cap still applies to every retained message on ingest
   * (behaviour locked in repair2094-final5-stub-test.cjs). */
  ok(/MOZILLA_LOG_MSG_CAP = 2048/.test(mainSrc) &&
     /newestFirst\.reverse\(\)\.map\(mozillaLogCapMessage\)/.test(mainSrc),
    'M1 poller caps ring message on ingest');
  ok(/async function mozillaLogScrubToDisk/.test(mainSrc) &&
     /MOZILLA_LOG_SCRUB_BUDGET_MS = 8/.test(mainSrc) &&
     /await mozillaLogScrubToDisk\(kept, gen\)/.test(mainSrc) &&
     /await mozillaLogScrubToDisk\(emit, gen\)/.test(mainSrc),
    'M1 poller disk scrub is async time-budgeted (seed + tick)');
  const hubSrc = fs.readFileSync(path.join(electronDir, '..',
    'core/internal/logx/loghub.go'), 'utf8');
  ok(/logMessageMaxBytes = 2048/.test(hubSrc),
    'M1 Go ring message cap present (behaviour in Go tests)');

  console.log('--- repair2094-laneA: ' + count + ' checks, ' + fails + ' failures');
  process.exit(fails ? 1 : 0);
}
main();
