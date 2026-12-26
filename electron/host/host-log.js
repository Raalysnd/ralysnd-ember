'use strict';
/* BUILD 2050 (R-31/R-32) — the host log: successor of the Go
 * service's service.log (core/cmd/ember-service/logfile.go).
 *
 * Same path (%ProgramData%\Ralysnd Ember\service.log), same
 * rotation constants, same tee discipline:
 *   - startup roll: a file already >= 1 MiB at open is renamed
 *     to service.log.old (one generation kept) before writing;
 *   - mid-life roll: the rotating writer rolls to .old whenever
 *     the active file would pass 4 MiB;
 *   - tee: every record is attempted on BOTH stderr and the file,
 *     independently — a dead stderr must never starve the file
 *     (2043 adversarial H1, logfile.go logTee).
 * Best-effort by design (as in Go): any failure leaves stderr-only
 * logging and never blocks the host starting.
 *
 * Also home of the shell.log successor (R-32): sanitizeShellLine
 * flattens CR/LF and caps at 500 chars — the exact sanitisation
 * the service applied to the shell.log verb (server.go) — and
 * HostLog.shell(line) writes it with the `shell:` lineage.
 * AUDIT 2094 (M7): shell lines are renderer-supplied and
 * interpolate profile names and free-form errors, so shell()
 * additionally runs the disk scrubber (scrubShellLine) — the
 * raw line never reaches disk. */
const fs = require('fs');
const path = require('path');
const { createProtector } = require('./protected-store');

const STARTUP_ROLL_BYTES = 1 << 20;   // serviceLogMaxBytes (logfile.go)
const MIDLIFE_ROLL_BYTES = 4 << 20;   // serviceLogRotateBytes (logfile.go)
const SHELL_LINE_CAP = 500;           // shell.log verb cap (server.go)

/* BUILD 2055 (WS4, P-2/W-H2) — the service-log DACL contract:
 * a PROTECTED DACL (inheritance cut) granting full control to
 * SYSTEM + BUILTIN\Administrators + the OWNER only, pinned on
 * the log directory (inheritable, so rotations inherit it) and
 * on the log files themselves. Applied through protected-
 * store.js's proven koffi/advapi32 mechanism (applySddl — the
 * same ConvertSD → SetNamedSecurityInfoW PROTECTED_DACL chain
 * the stores use). Best-effort exactly like the rest of this
 * module: a tightening failure is logged loudly and never
 * blocks startup or logging; off Windows the applier is a
 * safe no-op. */
const SDDL_LOG_DIR = 'D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;FA;;;OW)';
const SDDL_LOG_FILE = 'D:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;FA;;;OW)';

/* BUILD 2069 (Worker C) — service.log must be COPYABLE by the
 * owner while the app runs (owner: «فایل service.log نمیشه کپی
 * کنم برات بفرستم اررور میده»). Root cause is the DACL above,
 * not a sharing lock: Node/libuv opens append with
 * FILE_SHARE_READ|WRITE|DELETE, but the host is ELEVATED, so a
 * file it creates is owned by BUILTIN\Administrators and OW
 * resolves to BA — the owner's non-elevated Explorer token
 * carries BA deny-only, so the copy dies access-denied (the
 * directory ACEs deny traversal the same way). Fix: grant
 * READ to the one person running the app — the host token's
 * TokenUser SID (still the person's own SID when elevated) —
 * and nobody else: the log carries engine stdout (xray
 * 'accepted' destination lines land via proc-manager), so an
 * IU/AU-wide grant would leak destinations to every local
 * account (privacy law). The directory ACE is NON-inheritable
 * (list+traverse only) so sibling files in the log directory
 * (state, vault, API port file) never inherit the grant; the
 * file ACE is read-only on service.log/.old themselves.
 * Leaves behind: this read ACE on the log dir/files persists
 * after quit/reboot, exactly like the 2055 DACL it extends;
 * no service, tunnel, firewall rule or auto-connect. */
const USER_SID_RE = /^S-1-\d+(?:-\d+)+$/;
function isUserSid(sid) { return typeof sid === 'string' && USER_SID_RE.test(sid); }
function sddlLogDirFor(userSid) {
  return isUserSid(userSid) ? SDDL_LOG_DIR + '(A;;FRFX;;;' + userSid + ')' : SDDL_LOG_DIR;
}
function sddlLogFileFor(userSid) {
  return isUserSid(userSid) ? SDDL_LOG_FILE + '(A;;FR;;;' + userSid + ')' : SDDL_LOG_FILE;
}
/* TokenUser SID probe (win32 only) — the lantern-manager
 * principal probe's proven koffi shape, narrowed to the SID.
 * Fail-soft: any failure returns null and the base 2055 DACL
 * stands (the Export button below still works). */
function probeTokenUserSid(opts) {
  const o = opts || {};
  if ((o.platform || process.platform) !== 'win32') return null;
  try {
    const koffi = o.koffi || require('koffi');
    const adv = koffi.load('advapi32.dll');
    const k32 = koffi.load('kernel32.dll');
    const OpenProcessToken = adv.func('bool __stdcall OpenProcessToken(void *ProcessHandle, uint32 DesiredAccess, _Out_ void **TokenHandle)');
    const GetTokenInformation = adv.func('bool __stdcall GetTokenInformation(void *TokenHandle, int TokenInformationClass, void *TokenInformation, uint32 TokenInformationLength, _Out_ uint32 *ReturnLength)');
    const ConvertSid = adv.func('bool __stdcall ConvertSidToStringSidW(void *Sid, _Out_ void **StringSid)');
    const GetCurrentProcess = k32.func('void* __stdcall GetCurrentProcess()');
    const CloseHandle = k32.func('bool __stdcall CloseHandle(void *hObject)');
    const LocalFree = k32.func('void* __stdcall LocalFree(void *hMem)');
    const tokOut = [null];
    if (!OpenProcessToken(GetCurrentProcess(), 0x0008 /* TOKEN_QUERY */, tokOut)) return null;
    try {
      const lenOut = [0];
      GetTokenInformation(tokOut[0], 1 /* TokenUser */, null, 0, lenOut);
      if (!lenOut[0]) return null;
      const buf = Buffer.alloc(lenOut[0]);
      if (!GetTokenInformation(tokOut[0], 1, buf, buf.length, lenOut)) return null;
      const strOut = [null];
      const ptr = koffi.decode(buf, 0, 'void *');
      if (!ConvertSid(ptr, strOut) || !strOut[0]) return null;
      try {
        const sid = koffi.decode(strOut[0], koffi.array('char16', 256));
        return isUserSid(sid) ? sid : null;
      } finally { try { LocalFree(strOut[0]); } catch {} }
    } finally { try { CloseHandle(tokOut[0]); } catch {} }
  } catch { return null; }
}

function defaultLogPath(env) {
  // BUILD 2095 M-3: validated ProgramData (see program-data.js).
  if ((env && env.ProgramData) || process.platform === 'win32') {
    return path.join(require('./program-data').validatedProgramData(env || process.env),
      'Ralysnd Ember', 'service.log');
  }
  // Dev/test hosts (the shipped app is Windows-only): a
  // 'C:\ProgramData' relative dir would be litter — use tmp.
  return path.join(require('os').tmpdir(), 'Ralysnd Ember', 'service.log');
}

/* Rotating append writer — a faithful port of rotatingLogWriter:
 * size tracked from the file's size at open (no per-record stat);
 * a rotation failure never blocks logging (the write falls
 * through to the current file); a lost handle is re-opened on
 * the next write instead of dropping records forever. */
class RotatingLogWriter {
  /* onRotate (BUILD 2055, adversarial W10) fires after a
   * successful mid-life rotation created a FRESH log file —
   * HostLog uses it to re-tighten the new file's DACL, which
   * otherwise would only carry the directory's inherited ACEs
   * (same trustees, but not the protected flag) until the
   * next host start re-ran the construction-time pass. */
  constructor(filePath, maxBytes, onRotate) {
    this.path = filePath;
    this.max = maxBytes;
    this.fd = null;
    this.written = 0;
    this.onRotate = typeof onRotate === 'function' ? onRotate : null;
    /* REPAIR 2094 (CI 50179791783): close() SEALS the writer.
     * The lost-handle retry in write() below reopens the file
     * after a close, so a log line issued after the
     * uninstall-cleanup close (boundary/uncaught/manager
     * lines during the duties) silently re-acquired
     * service.log — and Windows then refused delete-data's
     * rmSync with EPERM on the open file, ACL recovery or
     * not. A sealed writer never reopens. */
    this.closed = false;
    this._open();
  }
  _open() {
    try {
      this.fd = fs.openSync(this.path, 'a');
      try { this.written = fs.fstatSync(this.fd).size; } catch { this.written = 0; }
    } catch { this.fd = null; }
  }
  write(str) {
    if (this.closed) return;                  // sealed by close(): never reopen
    if (this.fd === null) this._open();       // retry, as Go's Write does
    if (this.written > 0 && this.written + Buffer.byteLength(str) > this.max) {
      this._rotate();
    }
    if (this.fd === null) return;             // drop this record silently (Go parity)
    try {
      const buf = Buffer.from(str);
      fs.writeSync(this.fd, buf);
      this.written += buf.length;
    } catch { /* the log package ignores write errors; so do we */ }
  }
  _rotate() {
    const old = this.path + '.old';
    try { if (this.fd !== null) fs.closeSync(this.fd); } catch {}
    this.fd = null;
    try { fs.unlinkSync(old); } catch {}      // rename cannot replace on Windows
    try {
      fs.renameSync(this.path, old);
    } catch {
      this._open();                            // reopen the original, keep writing
      if (this.fd === null) {                  // fall back to the generation path
        try { this.fd = fs.openSync(old, 'a'); this.written = 0; } catch {}
      }
      return;
    }
    this._open();
    if (this.fd === null) {                    // fresh file unreachable: append to .old
      try { this.fd = fs.openSync(old, 'a'); this.written = 0; } catch {}
    } else {
      this.written = 0;
      if (this.onRotate) { try { this.onRotate(); } catch { /* best-effort, as all of this module */ } }
    }
  }
  close() {
    this.closed = true;
    if (this.fd !== null) { try { fs.closeSync(this.fd); } catch {} this.fd = null; }
  }
}

/* The shell.log sanitisation (R-32): CR/LF flattened to spaces,
 * capped at 500 chars. Pure — the stub suite pins it directly. */
function sanitizeShellLine(line) {
  // server.go, verbatim: TrimSpace, then each CR/LF char mapped
  // to a space (runs are NOT collapsed), then a 500-BYTE cap.
  const flat = String(line == null ? '' : line).trim().replace(/[\r\n]/g, ' ');
  const buf = Buffer.from(flat, 'utf8');
  return buf.length > SHELL_LINE_CAP ? buf.subarray(0, SHELL_LINE_CAP).toString('utf8') : flat;
}

/* BUILD 2056 (WS-C, C2/C3) — the service-log tail reader behind
 * the read-only 'shell.logTail' svc verb: the problem report's
 * FIRST log section. It scans up to the last TAIL_SCAN_LINES
 * lines of service.log.old (the older generation, when present)
 * followed by service.log, and splits them with the host side's
 * ONE problem-class definition (the renderer's LogsController
 * carries the mirror definition — C3: one shared definition per
 * side):
 *   problems — every problem-class line in the scan window,
 *     capped at TAIL_PROBLEM_CAP (the newest kept), retained
 *     separately so access spam can never evict a decisive line;
 *   recent — the general tail, capped at TAIL_GENERAL_CAP, in
 *     which access-class records (xray 'accepted … [a -> b]' and
 *     kin) are capped at TAIL_ACCESS_CAP lines.
 * Read-only: it opens nothing for writing and logs nothing, and
 * it never throws — a read failure comes back as { error } so
 * the report degrades to a named line instead of failing (C2). */
const TAIL_SCAN_LINES = 4000;
const TAIL_PROBLEM_CAP = 300;
const TAIL_GENERAL_CAP = 200;
const TAIL_ACCESS_CAP = 10;
const LOG_PROBLEM_RE = /error|fail|exit|refused|timeout|timed out|panic|\b409\b|denied|fatal|crash/i;
const LOG_ACCESS_RE = /\baccepted\b.+\[[^\]]*->/;
/* BUILD 2056 (WS-E2): a proc.exit record the host itself
 * caused (cause=host-stop, proc-manager's service.log line)
 * is a stop, not a problem — the class test carves it out so
 * a clean teardown never lands in the report's Problems
 * block. A signal death (cause=signal) and numeric exits
 * stay problem-class via the 'exit' word, as before.
 * Mirrored in controllers.js, the renderer's copy. */
const LOG_HOST_STOP_EXIT_RE = /proc\.exit\b.*\bcause=host-stop\b/;
function isProblemLogLine(line) {
  const text = String(line == null ? '' : line);
  if (LOG_HOST_STOP_EXIT_RE.test(text)) return false;
  return LOG_PROBLEM_RE.test(text);
}
function isAccessLogLine(line) {
  /* REPAIR 2094 (rescan 2093 M1): test a bounded sample only —
   * `.+` after `accepted` backtracks over the whole line when no
   * bracket follows, and this runs per child/Mozilla-ring line
   * on main. The access marker sits near the line head in every
   * real shape; a marker past the sample still gets the capped,
   * scrubbed disk sample instead of verbatim disk text. */
  return LOG_ACCESS_RE.test(String(line == null ? '' : line).slice(0, 2048));
}
/* The C3 split: problems are collected over the WHOLE scan
 * window (not just the tail); the general tail walks backwards
 * so the access cap cannot starve the non-access lines behind
 * it. Both arrays come back chronological. */
function splitLogLines(lines, problemCap, generalCap, accessCap) {
  const problems = [];
  for (const line of lines) if (isProblemLogLine(line)) problems.push(line);
  const recentRev = [];
  let access = 0;
  for (let i = lines.length - 1; i >= 0 && recentRev.length < generalCap; i--) {
    const line = lines[i];
    if (isAccessLogLine(line)) { if (access >= accessCap) continue; access++; }
    recentRev.push(line);
  }
  return { problems: problems.slice(-problemCap), recent: recentRev.reverse() };
}
function readServiceLogTail(filePath, opts) {
  try {
    flushHostLogFor(filePath); // REPAIR 2092: batched writes land first
    const scan = opts && opts.scanLines ? opts.scanLines : TAIL_SCAN_LINES;
    let all = [];
    let found = false;
    /* REPAIR 2092 (lane C, M2): tail-window reads, the
     * serviceLogViewText shape — the report path used to
     * sync-read both generations whole (up to 8 MiB, measured
     * 118 ms on main). The newest `scan` lines live in the
     * last 2 MiB of each generation for any realistic line
     * length; older lines beyond the window are outside the
     * scan window by definition. */
    const WINDOW = 2 << 20;
    for (const p of [filePath + '.old', filePath]) {
      let fd = null;
      try {
        fd = fs.openSync(p, 'r');
        const size = fs.fstatSync(fd).size;
        const start = Math.max(0, size - WINDOW);
        const buf = Buffer.alloc(size - start);
        if (buf.length) fs.readSync(fd, buf, 0, buf.length, start);
        found = true;
        let text = buf.toString('utf8');
        if (start > 0) {
          const nl = text.indexOf('\n');
          text = nl >= 0 ? text.slice(nl + 1) : '';
        }
        all = all.concat(text.split(/\r?\n/).filter((l) => l.length));
      } catch { /* a missing generation is not an error */ }
      finally { if (fd !== null) { try { fs.closeSync(fd); } catch {} } }
    }
    if (!found) {
      return { problems: [], recent: [], error: 'the service log file was not found at ' + filePath };
    }
    return splitLogLines(all.slice(-scan), TAIL_PROBLEM_CAP, TAIL_GENERAL_CAP, TAIL_ACCESS_CAP);
  } catch (e) {
    return { problems: [], recent: [], error: String((e && e.message) || e) };
  }
}

/* BUILD 2069 (Worker C) — the shareable export. The raw log
 * contains destinations (engine stdout, xray 'accepted'
 * lines) and must never be the thing the app hands out
 * verbatim (privacy law); the export scrubs every line with
 * the problem report's 2063 M-5 rules (URLs/IPs/hosts/UUIDs)
 * plus credential-shaped assignments, host-side so no caller
 * can skip it. The owner's own Explorer copy of the raw file
 * (now possible via the user-SID read ACE) stays his choice. */
/* BUILD 2070 (S-1, privacy): the 2069 scrub was FAIL-OPEN —
 * hostnames redacted only when the TLD was allowlisted, so
 * cdn.example.cloud / .technology / .digital / .network /
 * .home.arpa / .zip / .mov destinations, the Windows username
 * in C:\Users\<name>, an Authorization: Basic base64, the
 * IPv4 tail of ::ffff:203.0.113.7, user SIDs and UNC paths
 * all survived into a file whose header claimed "destinations
 * and credentials removed". Now DENY-BY-DEFAULT: every dotted
 * token is a destination unless it is a known-safe literal —
 * a two-label filename whose extension is not a TLD shape
 * (service.log, xray.exe; .zip/.mov are TLDs, never allowed),
 * one of the app's own dotted event names, or a short numeric
 * decimal. Credential shapes (auth schemes incl. Basic,
 * cookie headers, quoted assignment values, user:pass@,
 * known key prefixes), profile paths, SIDs, UNC paths and
 * every IPv6 form (mapped, numeric-only, ::-compressed) are
 * redacted by shape, not by enumeration. Over-redaction is
 * the accepted cost: a shareable log that hides a filename
 * beats one that leaks a destination. BUILD 2071 (T-2): the
 * assignment rules now run BEFORE user:pass@/email (the old
 * order ate {"secret":"p@ss w0rd"} up to the @ and leaked the
 * quoted tail), and the key stems cover auth/passphrase/
 * credential/key/sig/signature plus compound forms
 * (client_secret, session_id, x-api-key, privateKey) — the
 * shapes strict-2070 still leaked. The renderer's
 * scrubReportLogLine (app.js) is the mirror copy — same rules,
 * self-contained there for its extraction harness. */
const SCRUB_SAFE_EXT = new Set(['log', 'txt', 'json', 'exe', 'dll', 'dat',
  'db', 'ini', 'cfg', 'yaml', 'yml', 'toml', 'png', 'jpg', 'jpeg',
  'gif', 'svg', 'ico', 'html', 'css', 'js', 'cjs', 'mjs', 'ts',
  'ps1', 'bat', 'cmd', 'tmp', 'old', 'bak', 'sys', 'msi', 'asar', 'pak']
  /* .go/.md deliberately absent: both are ccTLDs (example.go is a destination) */);
const SCRUB_SAFE_DOTTED = new Set(['proc.exit', 'proc.output', 'proc.start',
  'proc.state', 'proc.states', 'proc.stop', 'proc.write', 'proc.close-stdin',
  'tun.start', 'tun.state', 'tun.stop', 'tun.service-start',
  'tun.service-stop', 'lantern.call', 'lantern.start', 'lantern.state',
  'lantern.stop', 'shell.log', 'service.log', 'service.log.old']);
function scrubDottedToken(token) {
  const slash = token.indexOf('/');
  const bare = slash >= 0 ? token.slice(0, slash) : token;
  const port = /:\d+$/.exec(bare);
  const host = port ? bare.slice(0, -port[0].length) : bare;
  const labels = host.split('.');
  if (labels.every((l) => /^\d+$/.test(l))) {
    return labels.length >= 3 ? '[ip]' : bare; // partial IPv4 vs decimal
  }
  const lower = host.toLowerCase();
  /* BUILD 2072 (U-1): a dotted token WITH a port is a
   * destination (accepted tcp:secret.log:443), never a
   * filename — the safe-extension exception is gated out
   * of destination context. */
  if (port) return '[host]' + port[0];
  if (SCRUB_SAFE_DOTTED.has(lower)) return bare;
  if (labels.length === 2 && SCRUB_SAFE_EXT.has(labels[1].toLowerCase())) {
    return bare;
  }
  return '[host]';
}
/* PERF (owner lag report 2026-12-17): the export scrubber
 * costs ~300 us/line (measured) — far too heavy for the
 * per-child-line disk path at access-line rates. This fast
 * disk scrubber redacts the same classes that matter on
 * disk (destinations, IPs, URLs, UUIDs, long tokens,
 * credential label=value) with a handful of regexes.
 * Reports/exports still use the full scrubber. */
/* REPAIR 2094 (rescan 2093 M1): every run that precedes a
 * required delimiter is BOUNDED to its real-world maximum
 * (scheme 32, email local 64, UNC server/share 255, IPv6 text
 * 45 + zone 64, host label 63, single-label host 63). The old
 * unbounded runs were quadratic on shaped lines with no
 * delimiter to find (\a\a…, a.a.a…, "password":"\a…: 8 KiB
 * ~104 ms, 100 KiB ~15 s, sync on main). A bounded run makes
 * each start position cost O(bound), i.e. linear in line
 * length; scrubChildLineForDisk also caps the sample first.
 * A value longer than its bound still loses its tail to the
 * match that starts inside it (or to the long-token rule) —
 * only a prefix of an over-long local/label can survive, and
 * real locals/labels never exceed these maxima. */
/* REPAIR 2094 (rescan 2094 L1): credential labels are a
 * GRAMMAR, not a list — compound prefix (auth_token,
 * client_secret, db_password, my_custom_token; spaced
 * client secret; camel clientSecret, myCustomToken) + stem
 * + compound/camel suffix (token-value, tokenValue,
 * secretKey, auth_cookie). The old enumerated list leaked
 * every compound whose stem was not at a word boundary
 * (auth_token, authToken, tokenValue, client_secret …) on
 * disk, and the Go list leaked the same family plus
 * access/refresh/cookie/authorization space forms. One
 * grammar, mirrored in core/internal/logx/scrub.go. Every
 * run is bounded so a shaped line stays linear at the
 * 2048-char disk cap. Key alone is not a camel stem
 * (monkey/keyboard stay prose); known key compounds are.
 * REPAIR 2094 (rescan 2094 head 56e526f L1): the suffix
 * list and stem list were still enumerations — tokenString,
 * secretText, passwordField, authHeader, token_type,
 * secret_answer (suffixes outside the list), credentials,
 * pass_phrase, jwt, bearer/digest as labels, key_id and
 * verification/recovery/backup/one_time/two_factor_code
 * (stems outside the list) leaked on disk/Go while export
 * redacted them, and the caps (<=3 prefix segments,
 * segment <=32) leaked a_b_c_d_token and >32-char segments.
 * Structural close, same grammar in Go: (1) a suffix is a
 * known credential noun (glued/camel/joined) OR any generic
 * joined/camel segment (token_foo, tokenFoo) — deny by
 * default like export; glued lowercase prose (author,
 * secretary, tokenizer) is not a suffix, and diagnostic
 * values (token_only=false, token_count is 5) survive via
 * the diagnostic-word guard on every form, assign included.
 * (2) Stems cover the export secret-material family
 * (seed/mnemonic/vault/nonce/salt/wallet/recovery/backup/
 * verification/authenticator/refresh/jwt/bearer/digest/
 * basic/2fa/mfa, key-id/pair/store compounds, code
 * compounds, credentials plural, pass_phrase/passcode/
 * passkey). (3) Caps raised past real labels (segment
 * <=48, <=6 prefix segments, <=6 suffixes) — still bounded,
 * perf-probed in lane A; labels beyond those caps and glued
 * unknown suffixes (tokenfoo) are closed by the linear
 * fallback scan below (scrubDiskFallbackLabels), not by
 * raising caps again. The generic camel/acronym suffix and
 * the camel stem are case-sensitive so author/secretary do
 * not partition into suffix segments.
 * REPAIR 2094 (CI 50203067723 Locks): the Go RE2 spelling
 * (?-i:...) is a SyntaxError in older Node ("Invalid
 * group") — inline modifiers are not portable JS, and
 * \p{Lu} under the iu flags matches lowercase too (case
 * folding), so neither spelling can carry case-sensitivity
 * here. Instead the credential regexes run WITHOUT the i
 * flag: every case-insensitive part (stem, middle, copula,
 * placeholder) is expanded letter-by-letter to [xX] classes
 * by ciPat, and the camel stem / camel+acronym+glued
 * suffixes stay literal case-sensitive. Go keeps (?i) with
 * (?-i:...) — same behaviour, each in its own dialect. */
function ciPat(pat) {
  let out = '';
  let inClass = false;
  for (let i = 0; i < pat.length; i++) {
    const c = pat[i];
    if (c === '\\') { out += c + pat[++i]; continue; }
    if (c === '[') inClass = true;
    else if (c === ']') inClass = false;
    if (!inClass && c >= 'a' && c <= 'z') {
      out += '[' + c + c.toUpperCase() + ']';
    } else if (!inClass && c >= 'A' && c <= 'Z') {
      out += '[' + c.toLowerCase() + c + ']';
    } else out += c;
  }
  return out;
}
const DISK_CRED_STEM = ciPat(String.raw`pass[\s_-]?(?:phrase|word|wd|code|key)|authenticator|authorization|auth|credentials?|signature|(?:private|public|master|encryption|signing|access|client|app|user|shared|api|secret|session|bearer|refresh|csrf|xsrf|preshared)[\s_-]?(?:key|token|secret|password|cookie)|key[\s_-]?(?:id|pair|store|file|tab|chain|ring)|session(?:[\s_-]?id)?|(?:verification|recovery|backup|security|access|unlock|reset|verify|one[\s_-]?time|two[\s_-]?factor|multi[\s_-]?factor)[\s_-]?code|onetimecode|twofactor|multifactor|token|secret|cookie|csrf|xsrf|jwt|bearer|digest|basic|mnemonic|seed|vault|nonce|cnonce|salt|wallet|recovery|backup|verification|refresh|2fa|mfa|pwd|psk|otp|pin`);
const DISK_CRED_STEM_CAMEL = String.raw`Passphrase|Password|Passwd|Passcode|Passkey|Authorization|Authenticator|Credentials|Credential|Signature|PrivateKey|PublicKey|MasterKey|EncryptionKey|SigningKey|AccessKey|ClientKey|ApiKey|SecretKey|KeyId|KeyID|KeyPair|KeyStore|VerificationCode|RecoveryCode|BackupCode|SecurityCode|AccessCode|UnlockCode|ResetCode|VerifyCode|OneTimeCode|TwoFactorCode|MultiFactorCode|Token|Secret|Cookie|Auth|Session|Jwt|Bearer|Digest|Basic|Mnemonic|Seed|Vault|Nonce|Salt|Wallet|Recovery|Backup|Verification|Refresh`;
const DISK_CRED_SUFFIX = String.raw`(?:[_-][A-Za-z][A-Za-z0-9]{0,47}|[A-Z](?:[a-z]|[0-9]){1,47}|[A-Z]{1,32}|key|value|id|token|secret|password|passwd|cookie|auth|session|code|hash|string|text|field|header|data|answer|type|expiry|expiration|phrase|word|name|label|content|payload|body|material|bytes|hint|question|credential|credentials|signature|jwt|bearer|digest|basic|seed|mnemonic|vault|nonce|salt|refresh|s){1,6}`;
const DISK_CRED_LABEL = String.raw`(?:(?:[A-Za-z0-9]{1,48}[_ -]){1,6}(?:${DISK_CRED_STEM})(?:${DISK_CRED_SUFFIX})?|[A-Za-z][a-z0-9]{0,47}(?:[A-Z][a-z0-9]{0,47}){0,5}?(?:${DISK_CRED_STEM_CAMEL})(?:${DISK_CRED_SUFFIX})?|(?:${DISK_CRED_STEM})(?:${DISK_CRED_SUFFIX})?)`;
/* Middle noun + copula shared by the assign and space forms
 * (token string is …, secret answer is …, credentials are
 * …). Mirrored in scrub.go. */
const DISK_CRED_MIDDLE = ciPat(String.raw`key|value|id|token|cookie|string|text|field|header|data|answer|type|expiry|phrase|word|code|hash|name|label|content`);
const DISK_CRED_COPULA = ciPat(String.raw`is|was|are|were|equals`);
const DISK_SCRUB_RES = [
  [/\b[a-z][a-z0-9+.-]{0,31}:\/\/[^\s'")]+/gi, '[url]'],
  /* REPAIR 2091 (Medium 6): fail-closed classes the fast
   * scrubber missed — email, profile paths (username), every
   * IPv6 shape, auth-scheme credentials. */
  [/\b[^\s@'")]{1,64}@[^\s@'")]+/g, '[email]'],
  /* REPAIR 2093 (L1/B-L1): the profile segment is the WHOLE
   * account name, spaces included (C:\Users\Jane Doe\… leaked
   * the surname — the old class stopped at the space), and
   * JSON-escaped separators (C:\\Users\\Jane Doe\\…) match too.
   * The segment ends at the next separator/quote/comma; with
   * no trailing separator it eats to end-of-line, fail-closed
   * like the Go scrubber's [^\\]+ (core/internal/logx). Runs
   * before the UNC rule so \\server\Users\Jane Doe\… loses
   * the name as well as the server. Linear: one negated class. */
  [/([A-Za-z]:[\\/]{1,2}Users[\\/]{1,2})[^\\/'"),;]+/gi, '$1[user]'],
  [/([\\/]{1,2}Users[\\/]{1,2})[^\\/'"),;]+/gi, '$1[user]'],
  /* REPAIR 2093 (L1): UNC \\server\share\… — server and share
   * hidden, the rest of the path kept for diagnosis. */
  [/\\\\[^\\\s'")]{1,255}\\[^\\'"),;]{1,255}/g, '\\\\[host]\\\\[share]'],
  [/(\/home\/)[^/\s'")]+/g, '$1[user]'],
  [/\[[0-9a-fA-F:.]{0,44}:[0-9a-fA-F:.]{0,44}\](?::\d{1,5})?/g, '[ip]'],
  [/\b[0-9a-fA-F]{0,4}::[0-9a-fA-F:.]{0,45}(?:%[A-Za-z0-9_-]{1,64})?/g, '[ip]'],
  /* REPAIR 2091 round 2 (Low): full-form IPv6 with NO a-f
   * letter (2001:4860:4860:0:0:0:0:8888) leaked — the old
   * rule demanded a hex letter. 6-8 colon groups is an
   * address (or a MAC) by shape; diagnostics carry one
   * colon (port:10808), times two (12:34:56). */
  [/\b[0-9a-fA-F]{1,4}(?::[0-9a-fA-F]{1,4}){5,7}(?:%[A-Za-z0-9_-]{1,64})?\b/g, '[ip]'],
  /* Scheme value must not be a label/diagnostic noun:
   * bearer token is <value> leaked when the scheme rule ate
   * token as the credential and left the real value; the
   * credential-label rule below owns that shape. */
  [/\b(?:bearer|basic|digest)\s+(?!(?:token|auth|secret|password|cookie|session|value|key|code|id|is|was|are|were|equals|missing|expired|expires|invalid|required|failed|refreshed)(?![A-Za-z0-9+/=_.-]))[A-Za-z0-9+/=_.-]{4,}/gi, '[redacted]'],
  [/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/gi, '[uuid]'],
  [/\b(?:\d{1,3}\.){3}\d{1,3}(?::\d{1,5})?\b/g, '[ip]'],
  /* AUDIT 2094 (M8): encoded IPs — hex integer/dotted
   * (0x7f000001, 0x7f.0.0.1) and octal dotted forms are
   * addresses by shape; the dotted-host rule kept them
   * because the last label is numeric. A bare decimal
   * integer IP (2130706433) is redacted after a destination
   * label below (standalone it is indistinguishable from an
   * epoch/id). */
  [/\b0x[0-9a-fA-F]{1,8}(?:\.[0-9a-fA-F]{1,4}){0,3}\b/g, '[ip]'],
  [/\b0[0-7]{2,}(?:\.\d{1,3}){1,3}\b/g, '[ip]'],
  /* Dotted host: ONE maximal dotted token per match, decided
   * by callback (last label alphabetic, 2+ — the old TLD
   * shape; versions/decimals like 1.2.3 stay). The old
   * (?:label\.)+tld form backtracked over every label split
   * on a.a.a… lines (quadratic); the maximal token is
   * consumed once, match or keep. */
  [/\b[a-z0-9-]{1,63}(?:\.[a-z0-9-]{1,63})+(:\d{1,5})?/gi,
    (m, port) => {
      const host = port ? m.slice(0, -port.length) : m;
      const last = host.slice(host.lastIndexOf('.') + 1);
      return /^[a-z]{2,}$/i.test(last) ? '[host]' + (port || '') : m;
    }],
  /* Single-label destination host (tcp:myserver:443,
   * -> myserver:443) — no dot for the host rule to catch. */
  [/\b(tcp|udp):[a-z0-9][a-z0-9-]{0,62}:(\d{1,5})\b/gi, '$1:[host]:$2'],
  [/(->\s*)[a-z0-9][a-z0-9-]{0,62}:(\d{1,5})\b/gi, '$1[host]:$2'],
  /* REPAIR 2093 (L1): quoted label and/or value — JSON
   * {"password":"…"} / {"privateKey":"…"} and 'token': '…'
   * leaked verbatim because the quote sat between the label
   * and the colon. The value is a quoted string or a run
   * ending at whitespace/quote/comma/brace, so following JSON
   * fields survive. REPAIR 2094: an unterminated quoted value
   * now redacts to end-of-line (fail-closed) instead of
   * failing the match after backtracking every escape — and
   * the secret no longer survives just for missing its
   * closing quote. */
  /* REPAIR 2094 (56e526f L1): the assign form carries the
   * same diagnostic-word guard as the space form — with a
   * generic suffix grammar, token_only=false / token_count=5
   * / session_state=connected are diagnostic fields, not
   * secrets; a quoted value always redacts (fail-closed). */
];
/* The credential assign form, run only behind the gate below
 * and BEFORE the long-token rule: a >32-char label segment
 * (xxxx..._token is <value>) is itself a 40+ token run, and
 * redacting the label first left the value standing. */
const DISK_SCRUB_CRED_ASSIGN_RE = new RegExp(
  String.raw`(["']?\b(${DISK_CRED_LABEL})\b["']?(?:\s+(${DISK_CRED_MIDDLE}))?["']?(?:\s+(?:${DISK_CRED_COPULA}))?["']?\s*[:=]\s*)(\[(?:${ciPat('redacted|host|ip|ip6|url|path|email|sid|uuid|user|phone')})\]|"(?:\\.|[^"\\])*(?:"|$)|'(?:\\.|[^'\\])*(?:'|$)|[-+]?\d{1,3}(?:,\d{3})+(?:\.\d+)?|[^\s"',;\]}]+)`, 'g');
/* Cheap superset gate (Go credentialGateRE mirrors it): every
 * label in the grammar contains one of these stem substrings,
 * so a stem-free line (the common log line, and the shaped
 * aA/a_/word-repeat lines the wider grammar backtracked on)
 * skips both credential regexes entirely. */
const DISK_SCRUB_CRED_GATE_RE = /token|secret|pass|auth|cookie|session|credential|signature|csrf|xsrf|pwd|psk|otp|pin|key|jwt|bearer|digest|basic|seed|mnemonic|vault|nonce|salt|wallet|recovery|backup|verification|refresh|security|access|unlock|reset|verify|code|2fa|mfa/i;
/* Labels that legitimately precede :<number> in diagnostics —
 * never a single-label destination. */
const DISK_SCRUB_SAFE_LABELS = new Set(['port', 'code', 'pid', 'exit', 'state',
  'http', 'https', 'tcp', 'udp', 'socks', 'listen', 'index', 'ms', 'id',
  'argc', 'size', 'count', 'timeout', 'version', 'build', 'line', 'error']);
/* REPAIR 2093 (L1): space-separated label values leaked
 * verbatim (dial <host>, token <value>, exit <host>) — only
 * the label[:=]value shape was covered. Two extra linear
 * passes redact the value after a credential/destination
 * label, guarded by a diagnostic-word set so ordinary prose
 * survives byte-identical (exit code 0, token expires,
 * password required, dial failed, session closed). A value
 * that IS a diagnostic word is kept; anything else after
 * these labels is treated as the secret/host it names.
 * Callbacks run only on label matches — the common line pays
 * two regex scans and nothing else (lag priority). */
const DISK_SCRUB_DIAG_VALUES = new Set(('expires expired required invalid ' +
  'missing failed failure changed reset strength auth authentication mode ' +
  'check checks policy consent banner started closed opened established ' +
  'locked unlocked enabled disabled accepted denied timeout ok success ' +
  'successful ready available unavailable present absent found set unset ' +
  'empty none null true false is was are the a an not no for to of in on ' +
  'at by with from this that it its new old current valid verified ' +
  'verification login user username account service services file files ' +
  'key keys value values length count type name id code status error ' +
  'errors attempt attempts retry retries limit limits window windows ' +
  'bucket buckets rate rates header headers field fields based using ' +
  'used use uses point points node nodes host hosts server servers ' +
  'endpoint endpoints relay relays list lists total version result ' +
  'results reason reasons path paths interface adapter route routes ' +
  'table tables names ids types address addresses resolved resolving ' +
  'connecting connected disconnected online offline unknown exit exits ' +
  'dial dialing via through without tcp udp http https socks proxy ' +
  'proxies tunnel tunnels link links hop hops peer peers gateway ' +
  'gateways dns ip ipv4 ipv6 port ports latency ping pings ms second ' +
  'seconds minute minutes state states phase phases rotation ' +
  'rotated management generation derivation exchange agreement reason ' +
  'refresh refreshed renewal renew correct incorrect wrong ' +
  'basic bearer digest balance sealed unsealed strict relaxed enforced ' +
  'optional mandatory always never auto manual default custom primary ' +
  'secondary active inactive healthy unhealthy pending open granted ' +
  'blocked allowed permitted forbidden were equals token secret password ' +
  'cookie session auth credential credentials signature jwt seed mnemonic ' +
  'vault nonce salt wallet recovery backup verification refresh string ' +
  'text data answer expiry phrase word label content hash ' +
  'complete completed scheduled planted done finished ' +
  /* AUDIT 2094 (M8): destination/identity prose the widened
   * label rules below must not eat (server unreachable, host
   * listening, account joined). Mirrored in scrub.go. */
  'unreachable reachable listening bound joined refused').split(' '));
/* Diagnostic-value judgement shared by the assign and space
 * forms (Go isDiagnosticValue mirrors it): a quoted value is
 * never diagnostic; a bare diagnostic word is prose.
 * REPAIR 2094 (rescan 63e08d4 L1): a plain number is NOT
 * diagnostic by itself — the old guard applied to every
 * label, so otp is 123456 / pin=1234 / verification_code:
 * 654321 / password is 12345678 leaked on disk/Go while
 * export redacted them. A number is diagnostic only when
 * the label (or its middle noun) names a diagnostic field
 * — token_count=5, token_only=false, session_state=…,
 * otp_attempts=3, pin_length=4, token_expiry=<ts> stay
 * prose (task rule: token_count=5 stays); a pure secret
 * label with a numeric value is the secret. */
const DISK_DIAG_SUFFIXES = new Set(('count only state status attempts ' +
  'attempt length size total limit limits rate window retries retry ' +
  'errors failures failure version index age ttl duration timeout ' +
  'interval offset expiry expiration type').split(' '));
function diskLabelParts(label) {
  const parts = [];
  for (const seg of String(label || '').split(/[^A-Za-z0-9]+/)) {
    if (!seg) continue;
    for (const part of seg
      .replace(/([a-z0-9])([A-Z])/g, '$1 $2')
      .replace(/([A-Z]+)([A-Z][a-z])/g, '$1 $2').split(' ')) {
      parts.push(part.toLowerCase());
    }
  }
  return parts;
}
function isDiskDiagContext(label, sep) {
  const parts = diskLabelParts(label);
  if (parts.length && DISK_DIAG_SUFFIXES.has(parts[parts.length - 1])) {
    return true;
  }
  for (const word of String(sep || '').toLowerCase().split(/[^a-z]+/)) {
    if (DISK_DIAG_SUFFIXES.has(word)) return true;
  }
  return false;
}
function isDiskDiagValue(value, assign, label, sep) {
  if (!value || value[0] === '"' || value[0] === "'") return false;
  if (/^\[(?:redacted|host|ip|ip6|url|path|email|sid|uuid|user|phone)\]$/i
    .test(value)) return true;
  const bare = value.replace(/[. =,]+$/, '');
  /* Assign form: Authorization: Bearer <value> — the scheme
   * word is part of the credential, never diagnostic there
   * (Go parity); the space form keeps it as prose. */
  if (assign && /^(?:bearer|basic|digest)$/i.test(bare)) return false;
  if (DISK_SCRUB_DIAG_VALUES.has(bare.toLowerCase())) return true;
  return /^[-+]?\d[\d,]*(?:\.\d+)?$/.test(bare) &&
    isDiskDiagContext(label, sep);
}
/* REPAIR 2094 (rescan 63e08d4 L1 caps): labels beyond the
 * grammar caps — 7+ prefix segments (a_b_c_d_e_f_g_token),
 * a >48-char segment, 7+ suffixes (token_a_b_c_d_e_f_g),
 * camel chains past the caps — and glued unknown suffixes
 * (tokenfoo) leaked on disk/Go while export redacted them.
 * Raising caps again only moves the leak; this linear
 * fallback scan closes the class: every single-token label
 * (joined/camel/glued, any segment count or length) is
 * judged by its parts — a stem part, a stem compound, or a
 * glued stem qualifies — and its separator+value is then
 * judged exactly like the main forms. Known prose
 * derivations stay prose (author, secretary, tokenizer,
 * seedling, basically, hairpin …): deny-by-default like
 * export, with the prose exceptions named. Mirrored in
 * scrub.go (scrubFallbackLabels).
 * REPAIR 2094 (rescan final3 L1): the first infix fix only
 * checked the FIRST stem occurrence and only when both
 * glued sides were non-prose, so mytokenizer, my<stem>
 * {izer,ing,er,s}, stokenfoo, ingtokenfoo and
 * stokenstokenfoo still leaked, and compounds were not
 * glued stems at all, so apikeyfoo, xapikeyy,
 * presharedkeyfoo and xpresharedkey leaked in every glued
 * shape. Structural rule now: a compound occurrence
 * anywhere in a segment (exact/head/tail/infix, any affix
 * — a compound is never a prose derivation) qualifies; a
 * plain stem occurrence anywhere but the head (infix or
 * tail, any affix) qualifies; a head plain stem qualifies
 * unless its suffix is a prose derivation (tokenizer,
 * author, secretary, seedling, basically). Every
 * occurrence is checked, not just the first, and the
 * separator-joined form is judged as a segment too
 * (my-tokenizer, api-keyfoo). Named prose words are the
 * only exception (shipping, hairpin, spin …). */
const DISK_FALLBACK_STEM_PARTS = new Set(('passphrase password passwd ' +
  'passcode passkey authorization authenticator credentials credential ' +
  'signature token secret cookie session csrf xsrf jwt bearer digest ' +
  'basic mnemonic seed vault nonce cnonce salt wallet recovery backup ' +
  'verification refresh pwd psk otp pin 2fa mfa auth').split(' '));
const DISK_FALLBACK_COMPOUNDS = new Set(('privatekey publickey ' +
  'masterkey encryptionkey signingkey accesskey clientkey appkey ' +
  'userkey sharedkey apikey secretkey sessionkey bearerkey refreshkey ' +
  'csrfkey xsrfkey presharedkey keyid keypair keystore keyfile keytab ' +
  'keychain keyring passphrase password passcode passkey securitycode ' +
  'accesscode unlockcode resetcode verifycode onetimecode ' +
  'twofactorcode multifactorcode sessionid').split(' '));
const DISK_FALLBACK_GLUED_STEMS = ('authorization authenticator ' +
  'credentials credential passphrase signature verification password ' +
  'passcode passkey recovery mnemonic refresh session cookie secret ' +
  'bearer digest wallet backup token vault nonce cnonce basic seed ' +
  'salt auth csrf xsrf jwt pwd psk otp pin 2fa mfa').split(' ');
const DISK_FALLBACK_COMPOUND_LIST = [...DISK_FALLBACK_COMPOUNDS];
const DISK_FALLBACK_PROSE_WORDS = new Set(('assault basalt shipping saltwater ' +
  'hairpin kingpin linchpin clothespin linseed flaxseed birdseed ' +
  'pinpoint pinpoints pinterest pinata spin').split(' '));
const DISK_FALLBACK_PROSE_SUFFIXES = new Set(('s es ed d ing er ers ' +
  'est ly ness ity ities or ors ary aries ive ively izer izers ize ' +
  'ized izing ism ist less ful able ible al ally ic ical ion ions ' +
  'ation ations ment ments ority entic enticate enticated entication ' +
  'orize orized orizes orizing orization ling ned ning').split(' '));
function diskFallbackLabelQualifies(token) {
  const parts = diskLabelParts(token);
  for (let i = 0; i < parts.length; i++) {
    if (DISK_FALLBACK_STEM_PARTS.has(parts[i])) return true;
    if (i + 1 < parts.length &&
        DISK_FALLBACK_COMPOUNDS.has(parts[i] + parts[i + 1])) return true;
  }
  const segs = token.split(/[_-]+/).filter(Boolean);
  if (segs.length > 1) segs.push(segs.join(''));
  for (const seg of segs) {
    const lower = seg.toLowerCase();
    if (DISK_FALLBACK_PROSE_WORDS.has(lower)) continue;
    for (const compound of DISK_FALLBACK_COMPOUND_LIST) {
      if (lower.includes(compound)) return true;
    }
    for (const stem of DISK_FALLBACK_GLUED_STEMS) {
      let at = lower.indexOf(stem);
      while (at !== -1) {
        if (at > 0) return true;
        const suffix = lower.slice(stem.length);
        if (!suffix || !DISK_FALLBACK_PROSE_SUFFIXES.has(suffix)) {
          return true;
        }
        at = lower.indexOf(stem, at + 1);
      }
    }
  }
  return false;
}
const DISK_FALLBACK_TOKEN_RE = /[A-Za-z0-9]+(?:[_-][A-Za-z0-9]+)*/g;
const DISK_FALLBACK_SEP_RE = new RegExp(String.raw`^(["']?(?:\s+(?:(?:${DISK_CRED_COPULA})\s+(?:${DISK_CRED_MIDDLE})\s+|(?:${DISK_CRED_MIDDLE})(?:\s+(?:${DISK_CRED_COPULA})\s*[:=]?\s+|\s*[:=]\s*|\s+)|(?:${DISK_CRED_COPULA})\s*[:=]?\s+|\s*[:=]\s*)?|[:=]\s*))(\[(?:${ciPat('redacted|host|ip|ip6|url|path|email|sid|uuid|user|phone')})\]|"(?:\\.|[^"\\])*(?:"|$)|'(?:\\.|[^'\\])*(?:'|$)|[-+]?[A-Za-z0-9][A-Za-z0-9_\-./+=~%,]*)`);
function scrubDiskFallbackLabels(text) {
  let out = '';
  let last = 0;
  DISK_FALLBACK_TOKEN_RE.lastIndex = 0;
  let m;
  while ((m = DISK_FALLBACK_TOKEN_RE.exec(text)) !== null) {
    const token = m[0];
    const end = m.index + token.length;
    if (!diskFallbackLabelQualifies(token)) continue;
    const rest = text.slice(end);
    const sep = DISK_FALLBACK_SEP_RE.exec(rest);
    if (!sep) continue;
    const value = sep[2];
    if (isDiskDiagValue(value, /[:=]/.test(sep[1]), token, sep[1])) continue;
    out += text.slice(last, end) + sep[1] + '[redacted]';
    last = end + sep[0].length;
    DISK_FALLBACK_TOKEN_RE.lastIndex = last;
  }
  return out + text.slice(last);
}
/* REPAIR 2094 (rescan 2093 L3): the separator may carry a
 * middle noun AND a copula/colon — `secret key is <value>`,
 * `token value is <value>`, `secret key: <value>`, `session
 * id is <value>` leaked verbatim because the old form ate
 * ONE middle word (key/value) and then read `is` as the
 * diagnostic value, keeping the whole match. The middle noun
 * and the is/[:=] are both part of the separator now, so the
 * value judged against the diagnostic set is the real one:
 * `secret key is missing` still survives byte-identical. */
/* REPAIR 2094 (rescan 2094 L1): joined/camel labels
 * (secret-key, secret_key, secretKey, session-id), the
 * `is:` copula-colon, and `secret is key <value>` leaked;
 * compound-prefix/camel-suffix labels (auth_token,
 * authToken, tokenValue, client_secret) leaked the same
 * way — the label grammar above covers the whole family. */
const DISK_SCRUB_CRED_SPACE_RE = new RegExp(
  String.raw`\b(${DISK_CRED_LABEL})(\s+(?:(?:${DISK_CRED_COPULA})\s+(?:${DISK_CRED_MIDDLE})\s+|(?:${DISK_CRED_MIDDLE})(?:\s+(?:${DISK_CRED_COPULA})\s*[:=]?\s+|\s*[:=]\s*|\s+)|(?:${DISK_CRED_COPULA})\s*[:=]?\s+|[:=]\s*)?)("[^"]*(?:"|$)|'[^']*(?:'|$)|[-+]?[A-Za-z0-9][A-Za-z0-9_\-./+=~%,]*)`, 'g');
/* AUDIT 2094 (M8): the disk scrubber now shares the export
 * scrubber's normalization pre-pass (bounded: it runs only
 * when the capped sample carries a non-ASCII/control byte —
 * the common ASCII child line pays one regex test). NFKD +
 * diacritic strip folds fullwidth/circled/accented labels
 * (ｐａｓｓｗｏｒｄ, pässword), the homoglyph map folds
 * Cyrillic/Greek lookalikes (pаssword), and ANSI/control/
 * zero-width/bidi characters become a sentinel. The export
 * scrubber lets that sentinel sit inside labels AND act as a
 * separator via zwPat patterns; the disk grammar is too
 * large to expand that way at child-line rates, so the
 * sentinel is resolved per token instead: a token split by
 * sentinels is REJOINED when the joined form is a credential/
 * destination/identity/profile label or a diagnostic word
 * (pass<ZW>word, tok<ZW>en, miss<ZW>ing), SPLIT when its
 * first part alone is such a label (exit<ZW>myserver,
 * password<ZW>hunter2), and rejoined otherwise (a value or
 * prose word split mid-way: hunt<ZW>er2, my<ZW>server).
 * Leftover sentinels become spaces (password<ZW>=…).
 * The ellipsis is protected from NFKD behind \u0002 exactly
 * as in export and restored after scrubbing. Mirrored in
 * core/internal/logx/scrub.go (normalizeScrubInput). */
const DISK_HOMOGLYPH = { 'а': 'a', 'е': 'e', 'о': 'o', 'р': 'p',
  'с': 'c', 'х': 'x', 'у': 'y', 'і': 'i', 'ј': 'j', 'ѕ': 's',
  'һ': 'h', 'ԁ': 'd', 'А': 'A', 'В': 'B', 'Е': 'E', 'К': 'K',
  'М': 'M', 'Н': 'H', 'О': 'O', 'Р': 'P', 'С': 'C', 'Т': 'T',
  'Х': 'X', 'І': 'I', 'Ј': 'J', 'Ѕ': 'S', 'α': 'a', 'ε': 'e',
  'ι': 'i', 'κ': 'k', 'ν': 'v', 'ο': 'o', 'ρ': 'p', 'τ': 't',
  'χ': 'x', 'υ': 'u', 'ω': 'w', 'Α': 'A', 'Β': 'B', 'Ε': 'E',
  'Η': 'H', 'Ι': 'I', 'Κ': 'K', 'Μ': 'M', 'Ν': 'N', 'Ο': 'O',
  'Ρ': 'P', 'Τ': 'T', 'Χ': 'X', 'Ζ': 'Z', 'օ': 'o', 'ս': 'u' };
/* AUDIT 2094 (M8): single-label destinations after labels
 * other than dial/exit/lookup leaked (server myserver,
 * host: myserver, sni=myserver), as did bare identity values
 * (user: alice, username=alice). The label families below
 * mirror the export DEST_WORDS / identity stems, narrowed to
 * the shapes child/shell lines actually carry; the
 * diagnostic-word guard keeps prose (server ready, host is
 * missing, user is missing) byte-identical. */
const DISK_DEST_LABELS = new Set(('dial dialing exit lookup hostname ' +
  'servername destination endpoint upstream gateway resolver backend ' +
  'target remote server host sni peer node relay origin domain address')
  .split(' '));
const DISK_IDENTITY_LABELS = new Set('username user login account uid'
  .split(' '));
const DISK_PROFILE_LABELS = new Set('profile subscription remark'
  .split(' '));
function normalizeDiskScrubInput(text) {
  if (!/[^\x09\x20-\x7E]/.test(text)) return text;
  let out = text;
  if (out.includes('\u001b')) {
    out = out
      .replace(/\u001b\][^\u0007\u001b]*(?:\u0007|\u001b\\)?/g, '\u0001')
      .replace(/\u001b\[[0-9;?]*[ -/]*[@-~]/g, '\u0001')
      .replace(/\u001b[ -/]*[@-~]/g, '\u0001');
  }
  /* Each fold is gated on its character class being present:
   * the ungated chain measured ~1.4 ms on a shaped
   * non-ASCII line at the 2048-char cap. */
  if (/[\u0000-\u0008\u000b-\u001f\u007f-\u009f]/.test(out)) {
    out = out.replace(/[\u0000-\u0008\u000b-\u001f\u007f-\u009f]/g, '\u0001');
  }
  out = out.replace(/\u2026/g, '\u0002').normalize('NFKD');
  if (/[\u0300-\u036f]/.test(out)) out = out.replace(/[\u0300-\u036f]/g, '');
  if (/[\u0370-\u03ff\u0400-\u04ff\u0560-\u058f]/.test(out)) {
    out = out.replace(/[аеорсхуіјѕһԁАВЕКМНОРСТХІЈЅαειικνορτχυωΑΒΕΗΙΚΜΝΟΡΤΧΖօս]/g,
      (ch) => DISK_HOMOGLYPH[ch] || ch);
  }
  if (/[\u00ad\u061c\u180e\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]/.test(out)) {
    out = out.replace(/[\u00ad\u061c\u180e\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]/g,
      '\u0001');
  }
  /* Sentinel-token resolution only when a sentinel exists,
   * anchored at a token boundary: the unanchored form
   * backtracked quadratically over a long folded token
   * (ü×2048 measured 12 ms/line). */
  if (!out.includes('\u0001')) return out;
  out = out.replace(/(^|[^A-Za-z0-9_-])([A-Za-z0-9_-]+(?:\u0001+[A-Za-z0-9_-]+)+)/g,
    (match, prefix, token) => prefix + (() => {
    const parts = token.split(/\u0001+/);
    const joined = parts.join('');
    const lower = joined.toLowerCase();
    if (DISK_DEST_LABELS.has(lower) || DISK_IDENTITY_LABELS.has(lower) ||
        DISK_PROFILE_LABELS.has(lower) ||
        DISK_SCRUB_DIAG_VALUES.has(lower) ||
        diskFallbackLabelQualifies(joined)) return joined;
    const first = parts[0].toLowerCase();
    if (DISK_DEST_LABELS.has(first) || DISK_IDENTITY_LABELS.has(first) ||
        DISK_PROFILE_LABELS.has(first) ||
        diskFallbackLabelQualifies(parts[0])) return parts.join(' ');
    return joined;
    })());
  return out.replace(/\u0001/g, ' ');
}
const DISK_SCRUB_DEST_SPACE_RE = new RegExp(
  String.raw`\b(${[...DISK_DEST_LABELS].join('|')})` +
  String.raw`((?:\s*[:=]\s*|\s+(?:(?:to|via|through|tcp|udp|node|host|server|endpoint|is)\s+){0,2}))` +
  String.raw`([A-Za-z0-9\u0080-\uFFFF][^\s"',;\]}:=]{0,254})(:\d{1,5})?`, 'gi');
const DISK_SCRUB_IDENTITY_RE = new RegExp(
  String.raw`\b(${[...DISK_IDENTITY_LABELS].join('|')})` +
  String.raw`((?:\s*[:=]\s*|\s+(?:is\s+)?))` +
  String.raw`("[^"]*(?:"|$)|'[^']*(?:'|$)|[^\s"',;\]}:=]{1,254})`, 'gi');
/* Profile/subscription names are free-form multi-word
 * remarks (routinely embedding server hostnames, locations
 * and account labels — AUDIT 2094 M7): no token boundary
 * inside the value can be trusted, so an assign-form value
 * is redacted to end-of-line, fail-closed. The trailing
 * diagnostic fields on the same line are the accepted cost. */
const DISK_SCRUB_PROFILE_RE =
  /\b(profile|subscription|remark)(\s*[:=]\s*).+/gi;
/* REPAIR 2094 (rescan 2093 M1): the disk sample is capped
 * BEFORE any scrub regex runs. Child lines arrive capped at
 * 8 KiB (proc-manager MAX_LINE) and Mozilla ring messages are
 * capped in the Go hub, but this scrubber is the last line of
 * defence for every caller — an uncapped shaped line froze
 * main for seconds. 2048 chars keeps the diagnostic head;
 * the dropped tail is counted in the marker, never scrubbed
 * or written. The sample is cut back to its last whitespace
 * (when one sits in the back half) so a token split by the
 * cap cannot leave its head behind unjudged (a local part
 * whose @ fell in the dropped tail). */
const DISK_SCRUB_MAX_CHARS = 2048;
function scrubChildLineForDisk(text) {
  let out = String(text == null ? '' : text);
  let dropped = 0;
  if (out.length > DISK_SCRUB_MAX_CHARS) {
    let sample = out.slice(0, DISK_SCRUB_MAX_CHARS);
    const ws = Math.max(sample.lastIndexOf(' '), sample.lastIndexOf('\t'));
    if (ws > DISK_SCRUB_MAX_CHARS / 2) sample = sample.slice(0, ws);
    dropped = out.length - sample.length;
    out = sample;
  }
  /* AUDIT 2094 (M8): normalization before every rule, so an
   * obfuscated label is judged in its folded form. */
  out = normalizeDiskScrubInput(out);
  out = out.replace(DISK_SCRUB_PROFILE_RE, '$1$2[redacted]');
  for (const [re, rep] of DISK_SCRUB_RES) out = out.replace(re, rep);
  if (DISK_SCRUB_CRED_GATE_RE.test(out)) {
    out = out.replace(DISK_SCRUB_CRED_ASSIGN_RE,
      (m, prefix, label, middle, value) =>
        isDiskDiagValue(value, true, label, middle) ? m : prefix + '[redacted]');
    out = out.replace(DISK_SCRUB_CRED_SPACE_RE, (m, label, sep, value) =>
    /* Trailing = trimmed: the assign rule already redacted
     * secret key=<value> to secret key=[redacted]; re-judging
     * value key= as a secret mangled it to secret
     * [redacted][redacted] (idempotence, Go parity). */
      isDiskDiagValue(value, false, label, sep) ? m : label + sep + '[redacted]');
    out = scrubDiskFallbackLabels(out);
  }
  /* No trailing \b (2094): a 40+ token run ending in -/_/=
   * backtracked from every word-boundary start inside it.
   * After the credential forms (above) so a long label
   * segment cannot shield its value. */
  out = out.replace(/\b[A-Za-z0-9+/=_-]{40,}/g, '[token]');
  out = out.replace(DISK_SCRUB_DEST_SPACE_RE, (m, label, sep, value, port) => {
    const bare = value.replace(/[.]+$/, '').toLowerCase();
    /* A short number after a destination label is a port/
     * count (server 443); a 7+-digit one is an encoded
     * integer IP (dial 2130706433, AUDIT 2094 M8). localhost
     * names no destination. */
    if (bare === 'localhost' ||
        DISK_SCRUB_DIAG_VALUES.has(bare) ||
        (/^\d+$/.test(bare) && bare.length < 7)) return m;
    return label + sep + '[host]' + (port || '');
  });
  out = out.replace(DISK_SCRUB_IDENTITY_RE, (m, label, sep, value) =>
    isDiskDiagValue(value, /[:=]/.test(sep), label, sep)
      ? m : label + sep + '[redacted]');
  /* Generic single-label host:port (dial myserver:443). */
  out = out.replace(/\b([a-z][a-z0-9-]{1,30}):(\d{2,5})\b/gi, (m, label, port) =>
    DISK_SCRUB_SAFE_LABELS.has(label.toLowerCase()) ? m : '[host]:' + port);
  /* REPAIR 2091 (Medium 6): short tokens (16-39 chars) — the
   * old rule only caught 40+. A standalone mixed letter+digit
   * run with token punctuation, mixed case, or several digits
   * is redacted; plain words and hyphenated names survive. */
  out = out.replace(/\b[A-Za-z0-9+/=_-]{16,39}\b/g, (m) => {
    if (!/[A-Za-z]/.test(m) || !/\d/.test(m)) return m;
    const digits = (m.match(/\d/g) || []).length;
    const tokenish = /[+/=_]/.test(m) || (/[a-z]/.test(m) && /[A-Z]/.test(m)) ||
      digits >= 3 || /^[0-9a-fA-F]+$/.test(m);
    return tokenish ? '[token]' : m;
  });
  out = out.replace(/\u0002/g, '\u2026');
  return dropped > 0
    ? out + ' \u2026[truncated ' + dropped + ' chars]' : out;
}
/* AUDIT 2094 (M7): the shell.log successor's disk form —
 * R-32 sanitisation (flatten + 500-byte cap) THEN the disk
 * scrubber, so a renderer-supplied profile name / free-form
 * error never reaches service.log raw. */
function scrubShellLine(line) {
  return scrubChildLineForDisk(sanitizeShellLine(line));
}
function scrubLogLineForExport(text) {
  /* BUILD 2084 (freeze): compile the scrub machinery ONCE
   * and reuse it — rebuilding ~50 huge regexes per call
   * froze the window on every report/export line. The
   * machinery is stateless across calls (every /g regex
   * runs through String.replace, which resets lastIndex;
   * the pending scan resets its own). */
  if (scrubLogLineForExport._run2084) return scrubLogLineForExport._run2084(text);
  /* BUILD 2079 (AB-2): label normalization is structural, not
   * enumerated — NFKD + Latin diacritic strip (fullwidth /
   * circled / accented labels: ｐａｓｓｗｏｒｄ, éxit), Cyrillic/
   * Greek homoglyph folding (pаssword), and zero-width / soft-
   * hyphen / bidi controls become a sentinel (\u0001) that may
   * sit between the letters of any label/diagnostic word
   * (zwPat transforms every word-list pattern) AND is itself a
   * separator (exit<ZWSP>myserver) — the two readings that
   * removal-only or space-only handling each leaked. The
   * ellipsis is protected from NFKD (… -> ...) behind \u0002
   * so it stays a separator and survives byte-identical. */
  const zwPat = (pat) => pat.replace(
    /\\u[0-9a-fA-F]{4}|\\x[0-9a-fA-F]{2}|\\.|([A-Za-z0-9])(?=[A-Za-z0-9])/g,
    (m, ch) => (ch ? ch + '\u0001?' : m));
  const HOMOGLYPH = { 'а': 'a', 'е': 'e', 'о': 'o', 'р': 'p',
    'с': 'c', 'х': 'x', 'у': 'y', 'і': 'i', 'ј': 'j', 'ѕ': 's',
    'һ': 'h', 'ԁ': 'd', 'А': 'A', 'В': 'B', 'Е': 'E', 'К': 'K',
    'М': 'M', 'Н': 'H', 'О': 'O', 'Р': 'P', 'С': 'C', 'Т': 'T',
    'Х': 'X', 'І': 'I', 'Ј': 'J', 'Ѕ': 'S', 'α': 'a', 'ε': 'e',
    'ι': 'i', 'κ': 'k', 'ν': 'v', 'ο': 'o', 'ρ': 'p', 'τ': 't',
    'χ': 'x', 'υ': 'u', 'ω': 'w', 'Α': 'A', 'Β': 'B', 'Ε': 'E',
    'Η': 'H', 'Ι': 'I', 'Κ': 'K', 'Μ': 'M', 'Ν': 'N', 'Ο': 'O',
    'Ρ': 'P', 'Τ': 'T', 'Χ': 'X', 'Ζ': 'Z', 'օ': 'o', 'ս': 'u' };
  /* BUILD 2081 (AD-2): ANSI escape sequences (CSI/OSC/Fe) and
   * C0/C1 controls become the sentinel — a control separator
   * (password<ESC>[0m=abc, password<BEL>: abc, password<CR>: abc)
   * is a separator like any other, never a shield. */
  const normalizeScrubInput = (line) => line
    .replace(/\u001b\][^\u0007\u001b]*(?:\u0007|\u001b\\)?/g, '\u0001')
    .replace(/\u001b\[[0-9;?]*[ -/]*[@-~]/g, '\u0001')
    .replace(/\u001b[ -/]*[@-~]/g, '\u0001')
    .replace(/[\u0000-\u0008\u000b-\u001f\u007f-\u009f]/g, '\u0001')
    .replace(/\u2026/g, '\u0002').normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[аеорсхуіјѕһԁАВЕКМНОРСТХІЈЅαειικνορτχυωΑΒΕΗΙΚΜΝΟΡΤΧΖօս]/g,
      (ch) => HOMOGLYPH[ch] || ch)
    .replace(/[\u00ad\u061c\u180e\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]/g,
      '\u0001');
  /* BUILD 2075 (X-1): keyword FAMILIES defined once, driving
   * every rule site (space / [:=|] / quoted-pair / JSON / XML)
   * in both copies — the synonym whack-a-mole (exit/node/relay
   * destinations, mnemonic/seed/recovery/backup credentials)
   * came from each site carrying its own list. Compound labels
   * (seed_phrase, backup_code, exit_node) match via the stem;
   * multiword labels (seed phrase, exit node <value>) via the
   * phrase/role extensions. Diagnostic value words (exit code
   * -1, node ready, relay failed, recovery mode) survive. */
  /* BUILD 2076 (Y-1): private/masterkey-class stems + 2fa/jwt/
   * psw/keypair/vault join the family; the label extension is
   * a credential CHAIN (private key, auth token, user name,
   * vault token) so a second label cannot shield the value. */
  const CRED_STEMS = zwPat('mnemonic|seed|recovery|backup|wallet|' +
    'verification|authenticator|token|secret|password|passwd|' +
    'passphrase|passcode|pass[_-]?word|passw|psw|credential|signature|' +
    'authorization|session|cookie|csrf|nonce|cnonce|salt|response|' +
    'api[_-]?key|private[_-]?key|public[_-]?key|presharedkey|apikey|' +
    'master[_-]?key|encryption[_-]?key|signing[_-]?key|access[_-]?key|' +
    'privatekey|publickey|private|keypair|vault|jwt|2fa|refresh|' +
    'pwd|otp|psk|login|account|phone|mobile|' +
    'email|uid|mfa|pin|auth|user|username|keystore|keys|mykey|' +
    /* BUILD 2077 (Z-1): passkey-class credential labels. */
    'passkey|pass[_-]?key|onetimecode|one[_-]?time[_-]?code|yubikey|key[_-]?id|keyid|' +
    'fido|biometric|bearer|basic|digest|xsrf|webauthn|smartcard|twofactor|' +
    /* BUILD 2078 (AA-2): combination/cipher/keyfile-class and
     * accesscode/productkey-class credential synonyms. */
    'combination|cipher|key[_-]?(?:file|tab|chain|ring)|' +
    'access[_-]?code|security[_-]?code|unlock[_-]?code|' +
    'reset[_-]?code|verify[_-]?code|product[_-]?key|cd[_-]?key');
  /* BUILD 2077 (Z-1): label normalization — multiword credential
   * compounds are ONE label (pass phrase / key pair / pass code /
   * basic auth / two factor / one time code), so the second word
   * cannot shield the value as a diagnostic tail. */
  /* BUILD 2078 (AA-1/AA-2): spaced keyfile/accesscode compounds
   * are one label too, and a label may be a dotted token whose
   * segment is the credential word (config.password, my.token)
   * — the dotted token no longer shields the value behind it. */
  /* BUILD 2079 (AB-2): malformed dotted labels (.password,
   * password..x, password., my..password) are labels too —
   * leading/repeated/trailing dots in prefix and suffix. */
  const CRED_LABEL = zwPat(String.raw`(?:\.+|(?:[\w-]+\.+)+)?(?:pass[\s_-](?:phrase|code|key)|` +
    String.raw`(?:pass|key|access|security|unlock|reset|verify|product|cd|two|one)\.+` +
    String.raw`(?:word|phrase|code|key|pair|factor|file|tab|chain|ring|time)|` +
    String.raw`key[\s_-](?:pair|file|tab|chain|ring)|` +
    String.raw`(?:access|security|unlock|reset|verify|product|cd)[\s_-](?:code|key)|` +
    String.raw`basic[\s_-]auth|(?:two|2)[\s_-]factor|one[\s_-]time[\s_-]code|` +
    String.raw`multi[\s_-]factor|[\w\u0001-]*?(?:${CRED_STEMS})[\w\u0001-]*)` +
    String.raw`(?:[\s_-](?:phrase|code|words?|key|name|pair|factor|value|id|${CRED_STEMS})){0,2}` +
    String.raw`(?:\.+[\w-]+)*\.*`);
  const DEST_WORDS = zwPat('hostname|servername|destination|next[-_]?hop|' +
    'host|sni|server|peer|endpoint|dest|upstream|gateway|dns|connect|' +
    'resolved|dial|via|target|address|remote|domain|through|proxy|' +
    'from|exit|node|relay|egress|ingress|hop|backend|outbound|' +
    'accepted|connecting|connected|resolving|' +
    'inbound|entry|origin|route|tunnel|bridge|' +
    /* BUILD 2076 (Y-1): location/selected-class destinations. */
    'location|site|region|city|country|selected|current|primary|' +
    'fallback|using|pop|edge|cluster|downstream|resolver|forwarder|' +
    'zone|datacenter|colo|shard|replica|instance|machine|box|chosen|' +
    'active|preferred|standby|leader|follower|worker|agent|client|' +
    'device|handset|locality|venue|branch|office|' +
    /* BUILD 2077 (Z-1): place/hub/pool-class synonyms. */
    'place|area|territory|district|province|locale|continent|hub|' +
    'center|centre|facility|station|terminal|point|portal|front|' +
    'cdn|mirror|cache|socks|frontend|pool|group|town|county|' +
    'borough|suburb|metro|datacentre|language|' +
    /* BUILD 2078 (AA-2): realm/uplink/channel/link/switch. */
    'realm|uplink|downlink|channel|link|switch|' +
    /* BUILD 2079 (AB-2): interface/adapter/path/outlet/circuit
     * destinations (interface up / adapter ready / circuit
     * breaker / path MTU survive via DIAG). */
    'interface|adapter|path|outlet|circuit');
  /* prefix is [\w]*? (no hyphen/dot): ember-host: log prefix
   * and proc.exit event names are not destinations. */
  /* BUILD 2078 (AA-1): dotted destination labels (exit.node,
   * config.exit, net.exit, my.exit) and possessive-hyphen
   * labels (my-exit, my-hub) are labels — ember-host stays a
   * log prefix, not a destination (prefix class is possessive
   * only, and a dotted token of label words alone is kept by
   * scrubDotted below so proc.exit survives). */
  /* BUILD 2080 (AC-2): hyphen/underscore-compound destination
   * labels (network-interface, tun-interface, network-adapter,
   * wan-path) are labels. BUILD 2081 (AD-2): the compound prefix
   * is ANY word chain, not a closed family — wifi-interface,
   * wi-fi-interface, usb-adapter, cellular-path, wifi-host are
   * labels exactly like network-interface (the closed family
   * was the residual). A diagnostic tail still survives
   * (wifi-interface ready). The one exception is the app's own
   * log prefix ember-host: — like the proc.exit safe dotted
   * names, it is a prefix, not a label, and the problem report
   * must carry host lines (repair2056 markers); a destination
   * inside the host message still redacts by its own label
   * (ember-host: connecting to myserver). */
  const DEST_COMPOUND_PREFIX = zwPat('network|tun|wan|lan|vpn|' +
    'ethernet|wireless|virtual|physical');
  const DEST_LABEL = zwPat(String.raw`(?:\.+|(?:[\w-]+\.+)+)?(?:(?:my|our|your|the|this|that)-)?` +
    String.raw`(?:(?!ember[-_]+host(?![\w-]))[\w\u0001]+(?:[-_\u0001]+[\w\u0001]+)*[-_\u0001]+(?:${DEST_WORDS})|` +
    String.raw`(?:(?:${DEST_COMPOUND_PREFIX})[-_]{1,2})?[\w\u0001]*?(?:${DEST_WORDS}))` +
    String.raw`[\w-]*(?:\.+[\w-]+)*\.*`);
  const DIAG = zwPat('failed|failure|error|expired|expires|invalid|missing|required|' +
    'started|stopped|closed|denied|timeout|ok|success|successfully|' +
    'established|locked|successful|enabled|disabled|mode|check|ready|' +
    'code|status|count|balance|address|point|header|policy|table|version|' +
    'active|inactive|healthy|unhealthy|online|offline|available|' +
    'completed|complete|done|created|restored|verified|generated|' +
    'unavailable|reachable|unreachable|' +
    /* BUILD 2076 (Y-1): diagnostics for the new label families
     * (selected config, current version, edge case, vault
     * sealed, password changed/strength, location services). */
    'config|case|sealed|unsealed|resolution|changed|reset|incorrect|' +
    'wrong|correct|valid|strength|empty|masked|hidden|prompt|rotation|' +
    'refresh|refreshed|renewal|renew|' +
    'connections|settings|name|queue|granted|blocked|busy|idle|' +
    'pending|retry|list|state|total|size|service|services|ping|latency|speed|' +
    'connected|connecting|disconnected|election|learning|office|lag|' +
    'language|match|mismatch|low|high|full|open|listening|bound|' +
    'attached|detached|registered|enrolled|paired|synced|updated|' +
    'installed|removed|added|deleted|renamed|moved|copied|saved|' +
    'loaded|imported|exported|main|develop|release|stable|beta|alpha|' +
    'latest|default|custom|auto|manual|' +
    /* BUILD 2077 (Z-1): diagnostics for the synonym families
     * (cache hit, front end, point of sale, group policy) —
     * safe under whole-value consumption: a tail is kept only
     * when EVERY word is diagnostic. */
    'hit|miss|end|holder|desk|chat|window|stage|now|time|date|' +
    'level|manager|port|use|used|in|on|at|to|for|of|with|by|' +
    'items|item|elapsed|duration|uptime|attempt|attempts|retries|' +
    'signal|quality|health|load|usage|network|connection|' +
    'interface|adapter|driver|system|platform|build|channel|' +
    'profile|profiles|members|member|role|roles|permission|' +
    'permissions|control|controls|option|options|feature|features|' +
    'supported|unsupported|protocol|method|methods|type|types|kind|' +
    'format|handshake|authentication|logout|validation|' +
    'confirmation|notification|alert|warning|notice|message|' +
    'messages|event|events|log|logs|debug|trace|info|detail|' +
    'details|summary|report|diagnostic|diagnostics|test|tests|' +
    'checks|scan|probe|jitter|rtt|rate|average|avg|min|max|' +
    'minimum|maximum|peak|sum|amount|value|values|result|results|' +
    'output|input|request|requests|reply|packet|packets|stream|' +
    'streams|flow|flows|traffic|data|payload|headers|body|content|' +
    'file|files|folder|directory|path|paths|names|title|' +
    'description|label|labels|tag|tags|id|ids|identifier|hash|' +
    'digest|checksum|fingerprint|certificate|cert|present|absent|' +
    'detected|configured|unconfigured|set|unset|provided|' +
    'specified|entered|accepted|rejected|matched|length|color|' +
    'colour|computing|sale|localhost|unknown|refused|reset|' +
    'dropped|lost|timed|workers|clients|servers|nodes|hosts|peers|' +
    'endpoints|devices|machines|instances|replicas|shards|clusters|' +
    'regions|zones|sites|locations|cities|countries|groups|pools|' +
    'hubs|centers|stations|terminals|facilities|mirrors|caches|' +
    'portals|frontends|areas|districts|provinces|territories|' +
    'continents|places|points|locales|plain|line|lines|text|word|words|and|or|' +
    /* BUILD 2078 (AA-1/AA-2): heartbeat/suite/down + engine
     * names (proc.exit tun-xray code -1) + field words. Safe
     * under whole-value consumption. */
    'heartbeat|suite|suites|down|up|field|fields|later|again|soon|' +
    'tun|xray|lantern|' +
    'mozilla|v2ray|ember|net|proc|' +
    /* BUILD 2079 (AB-2): circuit breaker / path MTU survivors. */
    'breaker|mtu');
  const reDiag = new RegExp(zwPat('^(?:' + DIAG + ')$'), 'i');
  /* Destination values that are role/protocol words, not a
   * destination (selected server, using tcp, primary dns) —
   * dest rules only; the credential EOL rule keeps plain DIAG
   * so "seed server abc" still redacts to EOL. */
  const reDiagDest = new RegExp(zwPat('^(?:' + DIAG + '|' + DEST_WORDS +
    '|dns|tcp|udp|tls|http|https|grpc|ssh|true|false|null|none)$'), 'i');
  /* BUILD 2076 (Y-1): ONE separator family for every rule site
   * (assign incl. full-width, ->, >, /, #, ;, is/was, dash,
   * space) and bracketed labels ([node] myserver, [seed] abc)
   * — separator drift between sites was the residual class.
   * The destination role chain is the whole DEST family plus
   * name/config/version, so server location myserver and
   * selected config myserver collapse to label + value. */
  /* BUILD 2077 (Z-1): UNIFORM separator class for every rule
   * site — assign (incl. full-width, :=, ::, =>), arrows (->,
   * =>, unicode arrow), > / # ;, opening bracket/paren/brace/
   * angle, no-space quote, comma, -- and en/em dash, is/was/
   * equals, space. Separator drift was the residual class. */
  /* BUILD 2078 (AA-2): unicode small/ratio colons and small
   * equals join assign; encoded separators (%3D/%3A/&#61;/
   * &equals; assign-form, %20/&#32;/&nbsp; space-form) and
   * punct separators (~ + & % \) join the uniform class —
   * separator drift was the residual class again. */
  const SEP_ASSIGN = String.raw`\s*["'\u2018\u201c\u00ab\u2039]?\s*(?::=|::|=>|[:=|\uFF1A\uFF1D\uFE55\u2236\uFE66\u205A]+)\s*`;
  const SEP_ENCODED = String.raw`\s*(?:%3[da]|&#(?:61|58);|&#x3[da];|&equals;|&colon;)\s*` +
    String.raw`|\s*(?:%20|%09|&#(?:32|9);|&nbsp;)\s*`;
  /* BUILD 2079 (AB-2): …(\u0002-protected) $ ! ? * ^ join the
   * punct separators as a run (exit** myserver); an HTML
   * comment is a separator (exit<!--x-->myserver); the
   * zero-width sentinel is a separator (exit<ZWSP>myserver). */
  const SEP_PUNCT = String.raw`\s*[~+&%\\\u30FB\u00B7\u2022\u0002$!?*^]+\s*`;
  const SEP_COMMENT = String.raw`\s*<!--[^]*?-->\s*`;
  const SEP_SENTINEL = String.raw`\s*\u0001+\s*`;
  /* BUILD 2078 (AA-1): a closing delimiter directly after the
   * label is a separator too (exit ) myserver, seed ] bravo). */
  const SEP_CLOSE = String.raw`\s*[;)\x7d\]]\s*`;
  const SEP_ARROW = String.raw`\s*(?:->|=>|→|⇒|➜|➔|⟶|[>/#;])\s*`;
  const SEP_OPEN = String.raw`\s*[\[(\x7b<]\s*`;
  const SEP_QUOTE = String.raw`["'\u0060\u2018\u2019\u201c\u201d\u00ab\u00bb\u2039\u203a]`;
  const SEP_COMMA = String.raw`\s*,\s*`;
  const SEP_DASH = String.raw`\s+(?:--|[-–—−])\s+|\s*--\s*|\s*[–—−]\s*`;
  const SEP_WORD = String.raw`\s+(?:is|was|equals)\s+`;
  const SEP_ANY = `(?:${SEP_COMMENT}|${SEP_SENTINEL}|${SEP_ASSIGN}|${SEP_ENCODED}|${SEP_ARROW}|${SEP_OPEN}|` +
    `${SEP_QUOTE}|${SEP_COMMA}|${SEP_DASH}|${SEP_WORD}|${SEP_PUNCT}|${SEP_CLOSE}|[-_]|\\s+)`;
  /* BUILD 2077 (Z-1): WHOLE-VALUE consumption. A credential or
   * destination label consumes its entire value tail (quoted
   * token or bare words, stopping before the next structured
   * field word[:=] or a structural delimiter). The tail
   * survives only when EVERY word is diagnostic (password
   * required, token missing, exit code -1, selected config) —
   * a diagnostic first word no longer shields the rest (seed
   * alpha bravo charlie, token expired abc, secret correct
   * horse all redact whole). Assign/quoted/bracket credential
   * values redact unless bool/null/placeholder (existing
   * fail-closed rule); destination tails may also be role/
   * protocol words (selected server, using tcp). */
  const VAL_TOKEN = String.raw`"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|` +
    String.raw`\u201c[^\u201d]*\u201d|\u2018[^\u2019]*\u2019|` +
    String.raw`\u00ab[^\u00bb]*\u00bb|[^\s,;\x7d\])>]+`;
  const VAL_TAIL = String.raw`(?:${VAL_TOKEN})` +
    String.raw`(?:(?:\s+|,\s*)(?![\w-]+\s*[:=])(?!["'][\w-]+["']\s*[:=])(?![,;\x7d\])>])(?:${VAL_TOKEN}))*`;
  /* BUILD 2078 (AA-1): quoted labels ('exit' myserver,
   * "password" abc) are labels, like bracketed ones. */
  /* BUILD 2079 (AB-2): smart-quoted (‘exit’ “exit” «exit»
   * ‹exit›) and markdown-star (**exit**) labels are labels. */
  const LBL_OPEN = String.raw`(?:[\[({*]+|["'\u0060\u2018\u201c\u00ab\u2039\u201a\u201e])?`;
  const LBL_CLOSE = String.raw`(?:[\])}*]+|["'\u0060\u2019\u201d\u00bb\u203a])?`;
  const reCredWhole = new RegExp(zwPat(String.raw`(?<![\w-])(${LBL_OPEN}(?:${CRED_LABEL}` +
    String.raw`|(?:[\w-]+[_-])?(?:key|sig|pass)(?:[_-][\w-]+|\d+)?|code)${LBL_CLOSE})`) +
    String.raw`(${SEP_ANY})(${VAL_TAIL})`, 'gi');
  const reDestWhole = new RegExp(zwPat(String.raw`(?<![\w.-])(${LBL_OPEN}(?:(?:connecting|connected|connect|dialing|dial|resolving|` +
    String.raw`resolved|accepted)(?:\s+(?:to|via|through))?|${DEST_LABEL})${LBL_CLOSE})`) +
    String.raw`(${SEP_ANY})(${VAL_TAIL})`, 'gi');
  /* BUILD 2078 (AA-1): trailing sentence punctuation is not
   * part of a word (exit ready. node ready survives) and a
   * hyphenated tail word is judged by its parts (tun-xray is
   * engine words; correct-horse still redacts). */
  const tailWords = (tail) => tail.replace(/["'`\u2018\u2019\u201c\u201d\u00ab\u00bb\u2039\u203a]/g, ' ')
    .replace(/\u0001/g, '')
    .split(/[\s,;]+/)
    .flatMap((w) => { const bare = w.replace(/^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$/gu, '');
      /* BUILD 2081 (AD-1): wrapper-only tokens (|, #, -, ->, **)
       * are not value words — a diagnostic head behind them
       * (exit: | ready, exit: # ready) survives like exit: ready. */
      if (!/[\p{L}\p{N}]/u.test(bare)) return [];
      return /^[A-Za-z]+(?:-[A-Za-z]+)+$/.test(bare) ? bare.split('-') : [bare]; })
    .filter(Boolean);
  const isPlaceholder = (w) =>
    /^\[(?:redacted|host|ip|ip6|url|path|email|sid|uuid|user|phone)\]$/i.test(w) ||
    /^\*{3,}$/.test(w) || /^<hidden>$/i.test(w) ||
    /^\$\{?[A-Z_][A-Z0-9_]*\}?$/.test(w);
  const isBoolWord = (w) => /^(?:true|false|null|none)$/i.test(w) ||
    /^(?:redacted|host|ip|ip6|url|path|email|sid|uuid|user|phone)$/i.test(w) ||
    isPlaceholder(w);
  const isDiagWord = (w) => reDiag.test(w) || isBoolWord(w) ||
    /^(?:yes|no|the|a|an)$/i.test(w) ||
    /^-?\d+(?:\.\d+)?(?:ms|s|sec|secs|m|min|mins|h|kb|mb|gb|tb|%|items?|bytes?)$/i.test(w) ||
    /^\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2})?(?:\.\d+)?Z?)?$/.test(w) ||
    /^\d{1,2}:\d{2}(?::\d{2})?$/.test(w) ||
    /^(?:tcp|udp):localhost(?::\d+)?$/i.test(w) ||
    /^[\w-]+\.(?:log|txt|json|exe|dll|dat|db|ini|cfg|yaml|yml|toml|png|jpg|jpeg|gif|svg|ico|html|css|js|cjs|mjs|ts|ps1|bat|cmd|tmp|old|bak|sys|msi|asar|pak)$/i.test(w) ||
    /^(?:tls|ssl)(?:[_-][\w]+)+$/i.test(w) || /^aes-?\d+(?:-gcm)?$/i.test(w);
  const isNumericWord = (w) => /^-?\d+(?:\.\d+)?$/.test(w);
  /* A following label word is not a value (accepted localhost
   * auth failed, password auth failed): tails made only of
   * diagnostic/label words survive; any other word redacts. */
  const reLabelWord = new RegExp(zwPat('^(?:' + CRED_STEMS +
    '|pass|key|code|phrase|pair|factor|name|words?)$'), 'i');
  /* BUILD 2079 (AB-2): a bracketed placeholder is our own
   * output, not a label ([email] extra is idempotent). */
  const isPlaceholderLabel = (k) =>
    /^\[(?:redacted|host|ip|ip6|url|path|email|sid|uuid|user|phone)\]$/i.test(k);
  /* BUILD 2080 (AC-1): an HTML comment in the tail is a
   * diagnostic boundary, not a value (exit: <!--x--> survives
   * byte-identical; exit: <!--x--> myserver still redacts). */
  const stripTailComments = (tail) => tail
    .replace(/<!--[^]*?(?:-->|$)/g, ' ')
    /* the '<' of a comment can be eaten as SEP_OPEN, leaving
     * a '!--x--' tail fragment (exit <!--x--> at EOL) */
    .replace(/^!--[^]*?(?:-->|$)/, ' ');
  /* BUILD 2081 (AD-2): a diagnostic word in VALUE position
   * behind a malformed dotted label (seed..alpha, seed.. alpha,
   * exit..config) is the value, not a diagnostic — only strong
   * state words (ready/required/up/ok/...) and label words stay
   * glued/kept there (exit..node, exit..ready,
   * password..required survive); weak diagnostic nouns and
   * channel words (alpha/beta/stable/config/name/count/...)
   * redact fail-closed. */
  const reStrongSeg = new RegExp(zwPat('^(?:ready|required|missing|' +
    'expired|invalid|failed|failure|error|ok|up|down|connected|' +
    'disconnected|connecting|established|locked|enabled|disabled|' +
    'success|successful|successfully|denied|timeout|started|stopped|' +
    'closed|open|healthy|unhealthy|online|offline|available|' +
    'unavailable|reachable|unreachable|completed|complete|done|' +
    'verified|sealed|unsealed|changed|reset|incorrect|wrong|correct|valid|' +
    'refresh|refreshed|renewal|renew|' +
    'empty|masked|hidden|granted|blocked|busy|idle|pending|active|' +
    'inactive|listening|bound|attached|detached|registered|enrolled|' +
    'paired|synced|updated|installed|removed|added|deleted|renamed|' +
    'moved|copied|saved|loaded|imported|exported|hit|miss|present|' +
    'absent|detected|configured|unconfigured|set|unset|provided|' +
    'specified|entered|accepted|rejected|matched|localhost|unknown|' +
    'refused|dropped|lost|heartbeat|later|again|soon|true|false|' +
    'null|none|yes|no|' + DEST_WORDS + '|' + CRED_STEMS +
    '|pass|key|code|phrase|pair|factor|words?)$'), 'i');
  /* BUILD 2082 (AE-2): spaced dots are the same malformed
   * dotted label (seed .. alpha redacts like seed..alpha). */
  const weakDiagTail = (label, words, tail) =>
    (/\.$/.test(label.replace(/[\[({\]})"'`\u2018\u2019\u201c\u201d\u00ab\u00bb\u2039\u203a*\u0001]/g, '')) ||
     /^\s*\.+/.test(tail || '')) &&
    words.some((w) => isDiagWord(w) && !reStrongSeg.test(w));
  /* REPAIR 2094 (rescan 2094 L1): the copula inside a tail
   * (secretKey value is missing, token value is invalid,
   * auth_token is missing) is separator prose, not a
   * value word — without it those prose lines redacted
   * in export while disk kept them. */
  const isCopulaWord = (w) => /^(?:is|was|equals)$/i.test(w);
  const credTailKeep = (label, sep, tail) => {
    const words = tailWords(stripTailComments(tail));
    if (!words.length) return true;
    if (words.every(isBoolWord)) return true;
    const codeLabel = /^[\[(\x7b*"'\u2018\u201c\u00ab\u2039]?code[\])\x7d*"'\u2019\u201d\u00bb\u203a]?$/i.test(label);
    if (codeLabel && !/[:=|]/.test(sep) &&
        words.every(isNumericWord)) return true;
    /* assign/quoted credential values fail closed; a bracketed
     * diagnostic head (password (retry)) is a shield, not a
     * value — BUILD 2080 (AC-1) so it survives as a diagnostic
     * line under a pending label. */
    if (weakDiagTail(label, words, tail)) return false;
    const allDiag = words.every((w) => isDiagWord(w) || isCopulaWord(w) ||
      isNumericWord(w) || reLabelWord.test(w));
    if (/[:=|\uFF1A\uFF1D\uFE55\u2236\uFE66\u205A~+&%\\\u0002$!?*^]/.test(sep) ||
        /equals|%3[da]|&#(?:61|58);|&#x3[da];|&equals;|&colon;|<!--/i.test(sep) ||
        (/["'`\u2018\u201c\u00ab\u2039]/.test(sep) && !allDiag) ||
        (/[\[(\x7b<]/.test(sep) && !allDiag) ||
        (/^["'`\u2018\u201c\u00ab\u2039]/.test(tail) && !allDiag)) return false;
    let diagSeen = false;
    for (const w of words) {
      if (isDiagWord(w) || isCopulaWord(w)) { diagSeen = true; continue; }
      if (isNumericWord(w) || reLabelWord.test(w)) continue;
      return false;
    }
    return diagSeen;
  };
  const destTailKeep = (label, sep, tail) => {
    const words = tailWords(stripTailComments(tail));
    if (!words.length) return true;
    const bareLabel = label.replace(/[\[({\]})"'`\u2018\u2019\u201c\u201d\u00ab\u00bb\u2039\u203a*\u0001]/g, '');
    if (/^(?:locale|language)$/i.test(bareLabel) &&
        /^[A-Za-z]{1,3}(?:[-_][A-Za-z]{2})?(?:\.UTF-8)?$/i.test(tail.trim())) return true;
    /* locale_en-US: greedy label ate locale_en, sep -, tail US */
    if (/^(?:locale|language)[_-][A-Za-z]{2,3}$/i.test(bareLabel) &&
        /^[-_]$/.test(sep) &&
        /^[A-Za-z]{2}$/.test(tail.trim())) return true;
    if (weakDiagTail(label, words, tail)) return false;
    return words.every((w) => isDiagWord(w) || isCopulaWord(w) || isNumericWord(w) ||
      reDiagDest.test(w) || reLabelWord.test(w));
  };
  /* BUILD 2077 (Z-1): underscore/hyphen compounds — a known
   * label segment followed by an unknown suffix is label+value
   * (password_abc, exit-myserver, selected_config_myserver);
   * known suffix words stay compound labels (seed_phrase,
   * exit_code, session_id, group_policy, locale_en-US). */
  const COMPOUND_FIRST = zwPat('masterkey|privatekey|publickey|' +
    'encryptionkey|signingkey|accesskey|apikey|presharedkey|' +
    'mnemonic|seed|recovery|backup|wallet|' +
    'verification|authenticator|token|secret|password|passwd|' +
    'passphrase|passcode|pass|passkey|credential|signature|' +
    'authorization|session|cookie|csrf|xsrf|nonce|salt|api|private|' +
    'public|master|encryption|signing|access|keypair|vault|jwt|2fa|' +
    'refresh|pwd|otp|psk|login|account|phone|mobile|email|uid|mfa|' +
    'pin|auth|user|username|keystore|bearer|basic|two|one|key|code|' +
    'sig|yubikey|fido|biometric|webauthn|smartcard|onetimecode|data|next|' +
    /* BUILD 2078 (AA-2): new synonym stems compound too. */
    'combination|cipher|keyfile|keytab|keychain|keyring|accesscode|' +
    'securitycode|unlockcode|resetcode|verifycode|productkey|cdkey');
  /* BUILD 2080 (AC-2): a compound destination label with a
   * glued hyphen/underscore value (network-interface-myserver)
   * is label+value, like exit-myserver. */
  /* BUILD 2081 (AD-2): any word chain ending in a destination
   * word is a compound label with a glued value
   * (wifi-interface-myserver, wifi-host-myserver). */
  const reCompound = new RegExp(zwPat(String.raw`(?<![\w-])` +
    String.raw`((?:[\w\u0001]+(?:[-_\u0001]+[\w\u0001]+)*[-_\u0001]+(?:${DEST_WORDS})|${COMPOUND_FIRST}|${DEST_WORDS}))([_-]+)`) +
    String.raw`([A-Za-z0-9\u0001]+(?:[_-][A-Za-z0-9\u0001]+)*)` +
    String.raw`((?:[ \t]+${VAL_TAIL})?)`, 'gi');
  const reKnownPart = new RegExp(zwPat('^(?:' + DIAG + '|' + DEST_WORDS +
    '|phrase|words?|key|name|pair|factor|id|hash|fingerprint|cert|' +
    'token|secret|password|auth|code|time|public|private|' +
    'cookie|value|authorization|session|passwd|passphrase|' +
    'credential|signature|csrf|xsrf|bearer|otp|pin|psk|pwd|' +
    'file|tab|chain|ring)$'), 'i');
  const compoundScrub = (m, first0, sep, suffix0, tail) => {
    const first = first0.replace(/\u0001/g, '');
    const suffix = suffix0.replace(/\u0001/g, '');
    if (/^(?:locale|language)$/i.test(first) &&
        /^[A-Za-z]{2,3}(?:[_-][A-Za-z]{2})?$/.test(suffix)) return m;
    const parts = suffix.split(/([_-])/);
    let keep = first;
    for (let i = 0; i < parts.length; i += 2) {
      const part = parts[i];
      if (reKnownPart.test(part) || /^\d+$/.test(part)) {
        keep += (i === 0 ? sep : parts[i - 1]) + part;
        continue;
      }
      const destFirst = new RegExp('^(?:[\\w]+(?:[-_]+[\\w]+)*[-_]+(?:' +
        DEST_WORDS + ')|' + DEST_WORDS + ')$', 'i').test(first) &&
        !new RegExp('^(?:' + COMPOUND_FIRST + ')$', 'i').test(first);
      return keep + (i === 0 ? sep : parts[i - 1]) +
        (destFirst ? '[host]' : '[redacted]'); /* tail consumed */
    }
    if (tail && tail.trim()) {
      const words = tailWords(tail);
      const keepTail = words.every((w) => isDiagWord(w) || isCopulaWord(w) ||
        isNumericWord(w) || reDiagDest.test(w) || reLabelWord.test(w));
      if (!keepTail) {
        /* REPAIR 2094 (rescan 2094 L1): compound credential
         * label + copula (auth_token is <value>, client_secret
         * is <value>) — the copula is separator, not value:
         * prose (auth_token is missing) survives above, the
         * secret redacts behind the preserved copula, and a
         * credential suffix makes it [redacted] even when the
         * first segment is a destination word (client_secret
         * was [host], auth_cookie lost its suffix). */
        const credSuffix = parts.some((part) =>
          /^(?:token|secret|password|passwd|passphrase|cookie|auth|authorization|session|credential|signature|csrf|xsrf|key|value|hash)$/i.test(part));
        const destFirst = !credSuffix && new RegExp('^(?:[\\w]+(?:[-_]+[\\w]+)*[-_]+(?:' +
          DEST_WORDS + ')|' + DEST_WORDS + ')$', 'i').test(first) &&
          !new RegExp('^(?:' + COMPOUND_FIRST + ')$', 'i').test(first);
        const copula = /^([ \t]+(?:is|was|equals)[ \t]+)/i.exec(tail);
        return first + sep + suffix + (copula ? copula[1] : ' ') +
          (destFirst ? '[host]' : '[redacted]');
      }
    }
    return m;
  };
  /* BUILD 2080 (AC-2): glued dotted label+value
   * (exit..myserver, exit...myserver, password...abc123secret,
   * and the single-dot tail form exit.myserver correct horse
   * where the value hid inside the label token) — a dotted
   * value segment that is not diagnostic/label/placeholder/
   * numeric is split off with a space so the whole-value
   * rules judge it (and its tail) as the label's value.
   * Diagnostic segments stay glued (exit..node, exit..ready,
   * password..required, proc.exit survive byte-identical). */
  const reGluedDotted = new RegExp(zwPat(String.raw`(?<![\w.@/-])(?<!tcp:|udp:)` +
    String.raw`((?:[\w-]+\.+)*?[\w-]*?(?:${CRED_STEMS}|${DEST_WORDS}|pass|key|code)[\w-]*)` +
    String.raw`(\.+)(["'\u2018\u201c\u00ab\u2039\[]?[\w][\w-]*)`) +
    String.raw`((?:[ \t]+${VAL_TAIL})?)`, 'gi');
  /* BUILD 2081 (AD-2): a compound label (wifi-interface,
   * wifi-password) is a label part-wise even when its prefix
   * word is not a known shield word. */
  const reCompoundLabel = new RegExp(zwPat('^[\\w\\u0001]+(?:[-_.\\u0001]+[\\w\\u0001]+)*[-_.\\u0001]+(?:' +
    DEST_WORDS + '|' + CRED_STEMS + '|pass|key|code)(?:[-_.]+[\\w]+)*$'), 'i');
  const gluedDottedScrub = (m, label, dots, value, tail) => {
    const bareValue = value.replace(/^["'\u2018\u201c\u00ab\u2039\[]/, '');
    const keepSeg = reStrongSeg.test(bareValue) || isBoolWord(bareValue) ||
      /^-?\d+(?:\.\d+)*$/.test(bareValue) ||
      SCRUB_SAFE_EXT.has(bareValue.toLowerCase());
    if (shieldWordKeep(value) && keepSeg) return m;
    /* the label part must be only known label/diagnostic
     * segments — a hostname segment that merely contains a
     * stem (myserver.home.arpa) is a destination token for
     * the dotted rule, not a glued label+value */
    const parts = label.replace(/\u0001/g, '').split(/[.\s_-]+/)
      .filter(Boolean);
    if (!parts.length || (!reCompoundLabel.test(label.replace(/\u0001/g, '')) &&
        !parts.every((part) =>
      reShieldWord.test(part) || reLabelWord.test(part) ||
      /^(?:my|our|your|the|this|that|wan|lan|vpn|ethernet|wireless|virtual|physical)$/i.test(part)))) return m;
    if (shieldWordKeep(value)) {
      /* weak diagnostic segment in value position (seed..alpha):
       * redact it and judge its tail whole, like a value. */
      const placeholder = new RegExp('(?:' + CRED_STEMS + ')', 'i')
        .test(label) ? '[redacted]' : '[host]';
      if (tail && tail.trim()) {
        const words = tailWords(tail);
        const keepTail = words.every((w) => isDiagWord(w) ||
          isNumericWord(w) || reDiagDest.test(w) || reLabelWord.test(w));
        return label + dots + ' ' + placeholder + (keepTail ? tail : '');
      }
      return label + dots + ' ' + placeholder;
    }
    return label + dots + ' ' + value + (tail || '');
  };
  /* BUILD 2078 (AA-1): DELIMITER / FIELD-BOUNDARY SHIELD.
   * The whole-value tail stops at a delimiter and before the next
   * structured field, so a value after the boundary survived
   * (seed alpha; bravo, exit ready; myserver, password
   * abc;123secret, exit ready status=ok myserver, exit ready
   * status=myserver). Structural fix: after the whole-value
   * rules, a label + diagnostic/placeholder head + one or
   * more boundaries (delimiter or structured field, quoted
   * keys included) + remainder is re-judged whole — the
   * boundary fields and every remainder word survive only
   * when diagnostic/label/numeric/placeholder; anything else
   * is replaced. Survivors (exit ready status=ok, exit code
   * -1; node ready, JSON status field) stay byte-identical. */
  const reShieldWord = new RegExp(zwPat('^(?:' + DIAG + '|' + DEST_WORDS +
    '|pass|key|code|phrase|pair|factor|name|words?|true|false|null|' +
    'none|yes|no|the|a|an|tcp|udp|tls|http|https|grpc|ssh)$'), 'i');
  const shieldWordKeep = (w) => {
    const bare = w.replace(/^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$/gu, '')
      .replace(/\u0001/g, '');
    if (!bare) return true;
    if (isPlaceholder(bare) || isBoolWord(bare)) return true;
    if (/^\d{1,3}(?:\.\d{1,3}){3}$/.test(bare)) return false; // IPv4
    if (/^\d+(?:\.\d+){1,2}$/.test(bare)) return true; // version/decimal
    if (isNumericWord(bare) || isDiagWord(bare)) return true;
    return bare.split('-').every((part) => !part ||
      reShieldWord.test(part) || reLabelWord.test(part) ||
      isNumericWord(part) || isDiagWord(part));
  };
  /* BUILD 2080 (AC-1): HTML comments inside a shield boundary
   * survive byte-identical; the parts around them are judged. */
  const scrubShieldRest = (rest, placeholder) => rest
    .split(/(<!--[^]*?-->)/g)
    .map((part) => (/^<!--/.test(part) ? part : scrubShieldPart(part, placeholder)))
    .join('');
  const scrubShieldPart = (rest, placeholder) => rest
    .replace(/^(\s*[:=]\s*)("[^"]*"|'[^']*'|\u201c[^\u201d]*\u201d|\u2018[^\u2019]*\u2019|[^\s,;\x7d\])>]+)/,
      (m, eq, v) => eq + (shieldWordKeep(v.replace(/^["'\u2018\u201c\u00ab\u2039]|["'\u2019\u201d\u00bb\u203a]$/g, ''))
        ? v : placeholder))
    .replace(/(["'\u2018\u201c\u00ab\u2039]?)([\w-]+)(["'\u2019\u201d\u00bb\u203a]?)(\s*[:=]\s*)("[^"]*"|'[^']*'|\u201c[^\u201d]*\u201d|\u2018[^\u2019]*\u2019|[^\s,;\x7d\])>]+)/g,
      (m, q, k, q2, eq, v) => {
        if (v.includes('::') || v.startsWith(':')) return m; // IPv6, later rule
        const bare = v.replace(/^["'\u2018\u201c\u00ab\u2039]|["'\u2019\u201d\u00bb\u203a]$/g, '');
        return shieldWordKeep(bare) ? m : q + k + q2 + eq + placeholder;
      })
    .replace(/"[^"]*"|'[^']*'|\u201c[^\u201d]*\u201d|\u2018[^\u2019]*\u2019|[^\s,;\x7d\])>]+/g, (tok) => {
      if (/[:=]/.test(tok)) return tok; // field handled above
      const bare = tok.replace(/^["'\u2018\u201c\u00ab\u2039]|["'\u2019\u201d\u00bb\u203a]$/g, '');
      if (/^[\[(\x7b<]+$/.test(tok) || /^[\])\x7d>]+$/.test(tok)) return tok;
      if (/^<\/?[\w.-]+$/.test(tok)) return tok; // XML tag in shield boundary
      return shieldWordKeep(bare) ? tok : placeholder;
    });
  const SHIELD_HEAD_WORD = zwPat(String.raw`(?:\[(?:redacted|host|ip|ip6|url|path|email|sid|uuid|user|phone)\]|` +
    String.raw`-?\d+(?:\.\d+)*(?:ms|s|sec|secs|m|min|mins|h|kb|mb|gb|tb|%|items?|bytes?)?|` +
    String.raw`["'\u0060\u2018\u201c\u00ab\u2039]?(?:${DIAG}|${DEST_WORDS}|pass|key|code|phrase|pair|factor|name|words?|` +
    /* BUILD 2081 (AD-1): punctuated quoted head ("ready...") and
     * backtick-quoted head (`ready`) are diagnostic heads. */
    String.raw`true|false|null|none|yes|no|the|a|an)[.,;!?]*["'\u0060\u2019\u201d\u00bb\u203a]?(?:-[\w]+)*)`);
  const SHIELD_FIELD = String.raw`["'\u2018\u201c\u00ab\u2039]?[\w-]+["'\u2019\u201d\u00bb\u203a]?\s*[:=]\s*(?:"[^"]*"|'[^']*'|\u201c[^\u201d]*\u201d|[^\s,;\x7d\])>]+)`;
  /* BUILD 2079 (AB-1): a bracketed diagnostic group is a shield
   * boundary (exit ready (status ok) myserver, [status ok] /
   * {status ok} / <status ok>, seed alpha (beta) gamma,
   * password required (retry) correct horse) and the
   * placeholder group is one too (exit [redacted] myserver) —
   * the group content and the remainder are re-judged whole;
   * one nesting level is allowed ((status ok)). */
  const SHIELD_BRACKET = String.raw`\s*(?:\((?:[^()]|\([^()]*\))*\)|` +
    String.raw`\[(?:[^\[\]]|\[[^\[\]]*\])*\]|` +
    String.raw`\{(?:[^{}]|\{[^{}]*\})*\}|` +
    String.raw`<(?:[^<>]|<[^<>]*>)*>)\s*`;
  const SHIELD_BOUNDARY = String.raw`(?:${SHIELD_BRACKET}|\s*[;,)\x7d\]]\s*|\s*[:=]\s*(?:"[^"]*"|'[^']*'|[^\s,;\x7d\])>]+)|\s+${SHIELD_FIELD}|\s*,\s*${SHIELD_FIELD})+`;
  /* A tail that STARTS with a diagnostic-named field
   * (exit status=ok myserver, [host] status=ok [host]) is
   * the shield rule's, not whole-value's — consuming it
   * whole broke idempotence. A value:port tail is not a
   * diagnostic field name and still redacts whole. */
  const tailFieldStart = (tail) => {
    const fm = /^["'\u2018\u201c\u00ab\u2039]?([\w-]+)["'\u2019\u201d\u00bb\u203a]?\s*[:=]/.exec(tail);
    return !!fm && (reDiag.test(fm[1]) || reLabelWord.test(fm[1]) ||
      reDiagDest.test(fm[1]));
  };
  const reCredShield = new RegExp(zwPat(String.raw`(?<![\w-])(${LBL_OPEN}(?:${CRED_LABEL}` +
    String.raw`|code)${LBL_CLOSE})`) + String.raw`(${SEP_ANY})` +
    String.raw`(${SHIELD_HEAD_WORD}(?:[ \t]+${SHIELD_HEAD_WORD})*)?` +
    String.raw`(${SHIELD_BOUNDARY})(.*)$`, 'gi');
  const reDestShield = new RegExp(zwPat(String.raw`(?<![\w.-])(${LBL_OPEN}(?:${DEST_LABEL})` +
    String.raw`${LBL_CLOSE})`) + String.raw`(${SEP_ANY})` +
    String.raw`(${SHIELD_HEAD_WORD}(?:[ \t]+${SHIELD_HEAD_WORD})*)?` +
    String.raw`(${SHIELD_BOUNDARY})(.*)$`, 'gi');
  /* BUILD 2078 (AA-1): a dotted token made only of label /
   * diagnostic / filename words is a label or event name, not
   * a destination (exit.node, config.exit, proc.exit) — keep
   * it so the redacted value behind it stays idempotent.
   * Any non-label segment (exit.myserver, secret.example.com)
   * still fails closed to [host]. */
  const reLabelSeg = new RegExp(zwPat('^(?:' + DIAG + '|' + DEST_WORDS +
    '|pass|key|code|phrase|pair|factor|name|words?|my|our|your|' +
    'this|that|start|stop|state|states|output|write|close-stdin|' +
    'service-start|service-stop|call|old|log|txt|json|exe|dll|dat|' +
    'db|ini|cfg|yaml|yml|toml|png|jpg|jpeg|gif|svg|ico|html|css|' +
    'js|cjs|mjs|ts|ps1|bat|cmd|tmp|bak|sys|msi|asar|pak)$'), 'i');
  const scrubDotted = (token) => {
    if (/^[A-Za-z]{1,3}(?:[-_][A-Za-z]{2})?\.UTF-8$/i.test(token)) return token;
    if (!token.includes('/') && !/:\d+$/.test(token)) {
      /* BUILD 2080 (AC-2): empty segments (exit..node) judge
       * by their non-empty segments. */
      const segs = token.split('.').filter(Boolean);
      if (segs.length >= 2 && segs.every((seg) => reLabelSeg.test(seg) ||
          reLabelWord.test(seg))) return token;
    }
    return scrubDottedToken(token);
  };
  /* BUILD 2076 (Y-1): phone digit class incl. Persian and
   * Arabic-Indic digits; slash is a phone separator. Targeted
   * class (no digit transliteration) keeps survivors
   * byte-identical. */
  /* BUILD 2077 (Z-1): fullwidth digits join the class; 00-intl,
   * bare country-code and parenthesized-trunk shapes below. */
  const DIGITS = '0-9\u06F0-\u06F9\u0660-\u0669\uFF10-\uFF19';
  const ZERO = '0\u06F0\u0660\uFF10';
  const NINE = '9\u06F9\u0669\uFF19';
  const EIGHT = '8\u06F8\u0668\uFF18';
  const digitCount = (s) =>
    (s.match(new RegExp('[' + DIGITS + ']', 'g')) || []).length;
  const scrubOnce = (inputLine) => {
    const rawLine = normalizeScrubInput(String(inputLine == null ? '' : inputLine));
    /* BUILD 2072 (U-1): PEM armour + bare key-body lines. */
    if (/-----BEGIN |-----END /.test(rawLine) ||
        /^[A-Za-z0-9+/=]{40,}$/.test(rawLine.trim())) return '[redacted]';
    return rawLine
    .replace(/%2e/gi, '.')
    /* BUILD 2078 (AA-2): percent-encoded label letters
     * (%70assword=...) decode so the label rules see them;
     * only ASCII alphanumerics decode, %25 etc stay. */
    .replace(/%([0-9a-f]{2})/gi, (m, hex) => {
      const ch = String.fromCharCode(parseInt(hex, 16));
      return /[A-Za-z0-9]/.test(ch) ? ch : m;
    })
    .replace(/\b(?:[a-z][a-z0-9+.-]*):\/\/[^\s'"]+/gi, '[url]')
    .replace(/(?<![\w:])\/\/[^\s'"]+/g, '[path]')
    .replace(/\\\\[^\s'"]+/g, '[path]')
    .replace(/\b(proxy-authorization|authorization)(\s*:\s*).*/gi, '$1$2[redacted]')
    .replace(/\b(set-cookie|cookie)(\s*:\s*).*/gi, '$1$2[redacted]')
    /* BUILD 2077 (Z-1): Basic/Bearer/Digest are credential
     * labels now (whole-value rule); the scheme rule keeps the
     * remaining schemes so bearer token / basic auth compounds
     * are not decapitated before the label rule runs. */
    .replace(/\b(NTLM|Negotiate|GSSAPI|SPNEGO)\s+\S+/gi, '$1 [redacted]')
    /* BUILD 2075 (X-1): ssh cert + phone shapes run BEFORE the
     * unified credential rule (cert-authority carries the auth
     * stem; phone +98 912… must not lose its tail to the phone
     * label). Bare local mobile 09xx… and call/whatsapp/sms +
     * digit-sequence (10-15 digits) redact by shape. */
    .replace(/\b(?:cert-authority[^\s]*\s+)?(ssh-(?:ed25519|rsa|dss)(?:-cert-v01@openssh\.com)?|ecdsa-sha2-[\w-]+(?:@openssh\.com)?|sk-[\w@.-]+)\s+\S+(?:\s+\S+)?/gi, '$1 [redacted]')
    .replace(new RegExp('[+\\uFF0B][' + DIGITS + '][' + DIGITS +
        '\\s()./-]{6,}[' + DIGITS + ']', 'g'),
      (m) => { const d = digitCount(m);
        return d >= 10 && d <= 15 ? '[phone]' : m; })
    /* BUILD 2077 (Z-1): 00-international (00989123456789),
     * parenthesized trunk ((0912) 345 6789, (0098) 912…), bare
     * country-code mobile (989123456789, 98 912 345 6789).
     * Prefix-specific shapes: build/version/epoch numbers with
     * no phone prefix survive. */
    .replace(new RegExp('(?<![' + DIGITS + '(])[' + ZERO + '][' + ZERO +
        '][' + DIGITS + '][' + DIGITS + '\\s()./-]{6,}[' + DIGITS + ']',
        'g'),
      (m) => { const d = digitCount(m);
        return d >= 12 && d <= 17 ? '[phone]' : m; })
    .replace(new RegExp('\\([' + ZERO + '][' + DIGITS +
        ']{3}\\)\\s*[' + DIGITS + ']{3}[\\s/-]?[' + DIGITS +
        ']{4}(?![' + DIGITS + '])', 'g'), '[phone]')
    .replace(new RegExp('\\([' + ZERO + '][' + ZERO + '][' + DIGITS +
        ']{2}\\)\\s*[' + DIGITS + '][' + DIGITS +
        '\\s/-]{6,}[' + DIGITS + ']', 'g'),
      (m) => { const d = digitCount(m);
        return d >= 12 && d <= 17 ? '[phone]' : m; })
    .replace(new RegExp('(?<![' + DIGITS + '])[' + NINE + '][' + EIGHT +
        '][\\s/-]?[' + NINE + '][' + DIGITS + ']{2}[\\s/-]?[' +
        DIGITS + ']{3}[\\s/-]?[' + DIGITS + ']{4}(?![' + DIGITS +
        '])', 'g'), '[phone]')
    .replace(new RegExp('(?<![' + DIGITS + '])[' + ZERO + '][' +
      DIGITS + ']{2,3}[\\s/-][' + DIGITS + ']{3,4}[\\s/-][' +
      DIGITS + ']{4}(?![' + DIGITS + '])', 'g'), '[phone]')
    .replace(new RegExp('(?<![' + DIGITS + '])[' + ZERO + ']' +
      '[' + NINE + '][' + DIGITS + ']{2}[\\s/.-]?[' + DIGITS +
      ']{3}[\\s/.-]?[' + DIGITS + ']{4}(?![' + DIGITS + '])', 'g'),
      '[phone]')
    .replace(new RegExp('\\b(call|whatsapp|sms|telegram|signal|' +
        'contact|tel|phone|mobile|dial)([\\s:=]+)(\\+?[' + DIGITS +
        '][' + DIGITS + '\\s()./-]{8,}[' + DIGITS + '])', 'gi'),
      (m, k, sep, val) => { const d = digitCount(val);
        return d >= 10 && d <= 15 ? k + sep + '[phone]' : m; })
    /* BUILD 2078 (AA-2): US dashed (202-555-0123), bare
     * trunkless/landline/country forms (9123456789,
     * 02122334455, 12025550123) and bare grouped international
     * (44 20 7946 0018). Prefix/length-gated: epoch (10 digits
     * from 1), build and version numbers survive. */
    .replace(new RegExp('(?<![' + DIGITS + '-])[' + DIGITS +
        ']{3}[ \u2013\u2014-][' + DIGITS + ']{3}[ \u2013\u2014-][' + DIGITS + ']{4}(?![' +
        DIGITS + '-])', 'g'), '[phone]')
    .replace(new RegExp('(?<![' + DIGITS + '])(?:[' + ZERO + '][' +
        DIGITS + ']{10}|[' + NINE + '][' + DIGITS + ']{9}|1[' +
        DIGITS + ']{10}|[2-8][' + DIGITS + ']{11,14})(?![' +
        DIGITS + '])', 'g'), '[phone]')
    .replace(new RegExp('(?<![' + DIGITS + '])[' + DIGITS +
        ']{2,3}(?:[ -][' + DIGITS + ']{2,4}){2,3}(?![' + DIGITS +
        '])', 'g'),
      (m) => { const d = digitCount(m);
        const last = m.split(/[ -]/).pop();
        return d >= 11 && d <= 15 && digitCount(last) === 4
          ? '[phone]' : m; })
    .replace(/\b\d{4}[\s-]\d{4}[\s-]\d{4}[\s-]\d{4}\b/g, '[redacted]')
    .replace(/\(\d{3}\)\s?\d{3}[-.]\d{4}\b/g, '[phone]')
    .replace(/\b1[-. ]\d{3}[-. ]\d{3}[-. ]\d{4}\b/g, '[phone]')
    /* BUILD 2076 (Y-1): XML pairs before the assign/EOL rules
     * (the > separator would otherwise eat the closing tag).
     * BUILD 2078 (AA-1): attributes no longer shield the body
     * (<password type="text">abc</password>, <exit name="x">
     * myserver</exit>) — attributes of a labelled tag are
     * dropped with the body, and unpaired/self-closing tags
     * (<exit name="myserver"/>, <password type="text">abc)
     * fail closed the same way. */
    .replace(new RegExp(String.raw`<(${CRED_LABEL})(?:\s+[^<>]*?)?>([^<]*)</\1>`, 'gi'),
      '<$1>[redacted]</$1>')
    .replace(new RegExp(String.raw`<(${DEST_LABEL})(?:\s+[^<>]*?)?>([^<]*)</\1>`, 'gi'),
      '<$1>[host]</$1>')
    /* BUILD 2079 (AB-2): self-closing/unpaired XML + space
     * (<exit/> myserver, <password/> abc) — the following tail
     * is the value and is judged (diagnostic tails survive,
     * field boundaries preserved); a body token's following
     * tail is judged the same way. */
    .replace(new RegExp(String.raw`<(${CRED_LABEL})(?:\s+[^<>]*?)?(/?)>([^\s<]*)((?:[ \t]+${VAL_TAIL})?)`, 'gi'),
      (m, k, slash, body, tail) => '<' + k + slash + '>' +
        (body ? '[redacted]' : '') +
        (tail && tail.trim()
          ? (credTailKeep(k, ' ', tail.trim()) ? tail : ' [redacted]') : ''))
    .replace(new RegExp(String.raw`<(${DEST_LABEL})(?:\s+[^<>]*?)?(/?)>([^\s<]*)((?:[ \t]+${VAL_TAIL})?)`, 'gi'),
      (m, k, slash, body, tail) => '<' + k + slash + '>' +
        (body ? '[host]' : '') +
        (tail && tail.trim()
          ? (destTailKeep(k, ' ', tail.trim()) ? tail : ' [host]') : ''))
    /* BUILD 2077 (Z-1): compound label+value, then whole-value
     * credential consumption (diag-shield only when the whole
     * tail is diagnostic; see credTailKeep). */
    .replace(reGluedDotted, gluedDottedScrub)
    .replace(reCompound, compoundScrub)
    .replace(reCredWhole,
      (m, k, sep, tail) => (isPlaceholderLabel(k) || tailFieldStart(tail) ? m
        : credTailKeep(k, sep, tail) ? m : k + sep + '[redacted]'))
    /* BUILD 2073 (V-1): space-form credential keys (pwd/otp/
     * session/cookie/psk/login/account/phone/mobile/publickey
     * + value) and OpenSSH key lines leaked — the assignment
     * rule needs [:=|]. Keyword-allowlist only (never value
     * shape: version/build/ms numbers survive); diagnostic
     * value words (login failed, session started) survive. */
    /* BUILD 2074 (W-1): OpenSSH cert key types
     * (ssh-ed25519-cert-v01@openssh.com, ecdsa-…-cert-v01@…)
     * and cert-authority lines leaked the key body. */
    /* BUILD 2074 (W-1): underscore compounds (session_id,
     * api_key, private_key, public_key) and space forms
     * (authorization/signature/nonce/csrf + value) leaked;
     * pwd - secret / pwd [secret] / "pwd" "secret" too.
     * Diagnostic value words still survive. */
    /* BUILD 2074 (W-1): spaced/bare phone shapes (phone +98
     * 912 345 6789, mobile 0912 345 6789, call +989…) —
     * plausibility-gated (+ or trunk-0 grouped, 10-15
     * digits) so build/version/ms numbers survive. */
    .replace(new RegExp(String.raw`(["'])(${CRED_LABEL})\1(\s+)(["'])(?:(?!\4).)*\4`, 'gi'),
      '$1$2$1$3[redacted]')
    .replace(new RegExp(String.raw`(["'])(${DEST_LABEL})\1(\s+)(["'])(?:(?!\4).)*\4`, 'gi'),
      '$1$2$1$3[host]')
    .replace(/\b([\w-]*[a-z]Key[\w-]*)(\s*["']?\s*[:=]\s*)("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\S+)/g, '$1$2[redacted]')
    .replace(/\b[^\s/@:]+:[^\s/@]+\u0001?@[^\s/]+/g, '[redacted]')
    .replace(/[\w.+-]+\u0001?@\[[^\]]*\](?::\d+)?/g, '[email]')
    .replace(/\b[\w.+-]+\u0001?@[\w-]+(?:\.[\w-]+)*\b/g, '[email]')
    .replace(/\b(?:urn_|sk-|ghp_|gho_|ghu_|ghs_|ghr_|github_pat_|glpat-|xox[bap]-)[\w-]+/g, '[redacted]')
    /* BUILD 2077 (Z-1): whole-value destination consumption
     * (diag/role/protocol tails survive whole; any other word
     * in the tail redacts the whole value). */
    .replace(reDestWhole,
      (m, k, sep, tail) => (isPlaceholderLabel(k) || tailFieldStart(tail) ? m
        : destTailKeep(k, sep, tail) ? m : k + sep + '[host]'))
    /* BUILD 2078 (AA-1): delimiter/field-boundary shield —
     * re-judge boundary + remainder behind a diagnostic head. */
    .replace(reCredShield,
      (m, k, sep, head, boundary, rest) => (isPlaceholderLabel(k) ? m
        : k + sep + (head || '') +
          scrubShieldRest(boundary + rest, '[redacted]')))
    .replace(reDestShield,
      (m, k, sep, head, boundary, rest) =>
        (isPlaceholderLabel(k) ||
         /^["'`\u2018\u201c\u00ab\u2039\[({*]?localhost["'`\u2019\u201d\u00bb\u203a\])}*]?$/i.test(k) ? m
          : k + sep + (head || '') +
            scrubShieldRest(boundary + rest, '[host]')))
    .replace(/\bHK(?:CU|LM|CR|U|CC)\\[^\s'"]+/g, '[path]')
    .replace(/@[\w-]+/g, '@[host]')
    .replace(/(\\Users\\)[^\\]+?(?=\\)/gi, '$1[user]')
    .replace(/(\\Users\\|\/home\/|\/Users\/)[^\\/\s'"]+/gi, '$1[user]')
    .replace(/\bS-1-\d+(?:-\d+)+\b/g, '[sid]')
    .replace(/\[[0-9a-f:.]*:[0-9a-f:.]*\](?::\d+)?/gi, '[ip6]')
    .replace(/(?<![\w:])(?:(?:[0-9a-f]{1,4}:)+:|::)[0-9a-f:]*(?:\.\d{1,3}){0,3}(?:%[\w-]+)?/gi, '[ip6]')
    .replace(/\b[0-9a-f]{1,4}(?::[0-9a-f]{1,4}){3,7}(?:\.\d{1,3}){0,3}\b/gi, '[ip6]')
    .replace(/\b\d{1,3}(?:\.\d{1,3}){3}(?::\d+)?\b/g, '[ip]')
    .replace(/\b(tcp|udp):([a-z0-9_.-]+)(:\d+)?(?:\/[^\s'"]*)?/gi,
      (m, scheme, label, port) => (label.toLowerCase() === 'localhost'
        ? m : scheme + ':[host]' + (port || '')))
    .replace(/\b([a-z][a-z0-9_-]*):(\d{2,5})\b/gi,
      (m, label, port) => (/^(?:level|pid|status|port|code|exit|line|version|build|count|total|size|bytes|ms|sec|timeout|attempt|retry|id|type|mode|state|word|engine|protocol|network|security|method|http|https|tcp|udp|ws|grpc|localhost)$/i.test(label) ||
        /^[a-z]\d+$/i.test(label) ? m : '[host]:' + port))
    .replace(/[\p{L}\p{N}_\u0001-]+(?:\.+[\p{L}\p{N}_\u0001-]+)+(?::\d+)?(?:\/[^\s'"]*)?/gu, scrubDotted)
    .replace(/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/gi, '[uuid]')
    .replace(/\u0001/g, ' ').replace(/\u0002/g, '\u2026');
  };
  /* BUILD 2079 (AB-1): multi-line split — a label at end of
   * line with the value on the next line (exit:\nmyserver,
   * password:\nabc123secret) leaked both, scrub being
   * per-line. A line ending in a cred/dest label (optionally
   * + diagnostic/bracketed head + separator, or a self-closing
   * XML label) makes the next line be judged as that label's
   * value via a synthetic label+line scrub; diagnostic next
   * lines survive. Export routes through here (scrubLogText). */
  /* BUILD 2080 (AC-1): a diagnostic head at EOL is pending
   * too — separators and diagnostic heads (shield word,
   * bracketed group, diagnostic field, HTML comment) may
   * interleave in any order after the label (exit: ready,
   * exit ready, exit: (status ok), exit: status=ok,
   * exit: "status ok", exit: <!--x-->). A non-diagnostic
   * word after the label is a same-line value, never pending. */
  /* BUILD 2082 (AE-1): a field head pends whatever its value
   * (exit: mode=fast, exit: foo=bar) — the value is redacted
   * same-line by the shield rule, the next line is judged. */
  const PENDING_FIELD = String.raw`["'\u0060\u2018\u201c\u00ab\u2039]?[\w-]+["'\u0060\u2019\u201d\u00bb\u203a]?[ \t]*[:=][ \t]*(?:${SHIELD_HEAD_WORD}|"[^"]*"|'[^']*'|\u0060[^\u0060]*\u0060|[\w][\w.-]*)`;
  /* BUILD 2081 (AD-1): every separator/wrapper that can surround
   * a diagnostic head at EOL is pending tail — punct runs
   * (ready..., ...), angle/bullet/pipe/hash/underscore wrappers
   * (> ready, - ready, # ready, __ready__), arrows, dashes and
   * the zero-width/control sentinel (ready<ZWSP>, ANSI-tailed
   * head). A head the scrubber keeps must pend. */
  /* BUILD 2082 (AE-1): ANY run of non-alphanumeric characters
   * is pending-tail separator — unbalanced brackets ((ready,
   * ready)), emoji/bullet/CJK-punct wrappers (✅ ready,
   * • ready, ready。) pend exactly like balanced/quoted heads.
   * The head word itself must still be diagnostic. */
  /* BUILD 2082 (AE-1 regression fix): a field/head tail token
   * must be preceded by a separator (space or symbol run) —
   * otherwise the any-value field does a label-split itself
   * (password: abc -> label passwor + field d: abc), every
   * same-line value pends, and the chain leaks a later
   * phone/card line judged as a diagnostic mid. */
  /* BUILD 2082: a diagnostic-start tail (field/head/bracket/
   * comment first) pends whatever follows it (mode=fast,other,
   * ready other) — the trailing word is diagnostic-structure
   * tail, not a same-line value consuming the pending. */
  const PENDING_TAIL = String.raw`(?:(?:(?:[ \t]+(?:${PENDING_FIELD}|${SHIELD_HEAD_WORD}[.,;!?]*|<!--[^]*?-->|${SHIELD_BRACKET.trim()}|[^\p{L}\p{N}\s]+)|[ \t]*(?:<!--[^]*?-->|${SHIELD_BRACKET.trim()}|[^\p{L}\p{N}\s]+(?:[ \t]*(?:${PENDING_FIELD}|${SHIELD_HEAD_WORD}[.,;!?]*))?)))*|(?:[ \t]+(?:${PENDING_FIELD}|${SHIELD_HEAD_WORD}(?![\p{L}\p{N}])|<!--[^]*?-->|${SHIELD_BRACKET.trim()})|[ \t]*(?:<!--[^]*?-->|${SHIELD_BRACKET.trim()}|(?:[^\p{L}\p{N}\s]+[ \t]*)+(?:${PENDING_FIELD}|${SHIELD_HEAD_WORD}(?![\p{L}\p{N}])|<!--[^]*?-->|${SHIELD_BRACKET.trim()}))).*)[ \t]*$`;
  /* BUILD 2084 (freeze): the monolithic rePending regex is
   * GONE — compiling it alone froze the window for seconds
   * on first export/report, and matching it backtracked
   * catastrophically on ordinary log lines. pendingMatch2084
   * below (label regex + procedural tail DP) replaces it
   * with the same grammar. PENDING_TAIL above stays as the
   * grammar record the DP implements. */
  const rePendingXml = new RegExp(String.raw`<(${CRED_LABEL}|${DEST_LABEL})(?:\s+[^<>]*?)?/?>[ \t]*$`, 'i');

  /* BUILD 2084 (freeze): rePending unanchored backtracks
   * catastrophically on ordinary long log lines (owner export
   * header line: 3.6 s; whole 2,075-line export >113 s on the
   * main thread = Not Responding). Semantics unchanged: a
   * pending match must start at a token boundary (the
   * lookbehind) and its label must contain a cred/dest stem
   * (or a multiword-label first word, or 'code'), so candidate
   * starts are exactly the token starts containing a stem;
   * the SAME regex, sticky-anchored at each candidate in
   * ascending order, returns the same leftmost match. Short
   * lines keep the original unanchored exec verbatim. */
  const PENDING_STEM_SCAN = (() => {
    const words = new Set(['pass', 'key', 'access', 'security',
      'unlock', 'reset', 'verify', 'product', 'cd', 'two', 'one',
      'multi', 'basic', 'code', 'api', 'public', 'master',
      'encryption', 'signing', 'time', 'next']);
    for (const w of (CRED_STEMS + '|' + DEST_WORDS).split('|')) {
      const bare = w.replace(/\\u0001\?/g, '')
        .replace(/\[_-\]\?/g, '').replace(/[^a-z0-9]/gi, '');
      if (bare.length >= 2) words.add(bare.toLowerCase());
    }
    return new RegExp(Array.from(words)
      .map((w) => w.split('').join('\\u0001?')).join('|'), 'gi');
  })();
  const rePendingLabel2084 = new RegExp(zwPat(
    String.raw`(?<![\w.-])(${LBL_OPEN}(?:${CRED_LABEL}|${DEST_LABEL}|code)${LBL_CLOSE})`), 'iyu');
  const rePendingField2084 = new RegExp(PENDING_FIELD, 'iyu');
  const rePendingHead2084 = new RegExp(SHIELD_HEAD_WORD, 'iyu');
  const rePendingBracket2084 = new RegExp(
    SHIELD_BRACKET.trim().slice(3, -3), 'iyu');
  const rePendingComment2084 = /<!--[^]*?-->/iyu;
  const rePendingPunct2084 = /[^\p{L}\p{N}\s]+/iyu;
  /* BUILD 2084 (freeze): PENDING_TAIL validated procedurally
   * (memoised token DP) instead of by the backtracking regex.
   * Grammar preserved: alt-B diagnostic-start item pends
   * whatever follows; otherwise every tail item must be a
   * field / diagnostic head / comment / bracket / punct run. */
  const pendingTailValid2084 = (tail) => {
    const len = tail.length;
    const matchAt = (re, pos) => {
      re.lastIndex = pos;
      const m = re.exec(tail);
      return m ? pos + m[0].length : -1;
    };
    const spacesAt = (pos) => {
      let i = pos;
      while (i < len && (tail[i] === ' ' || tail[i] === '\t')) i++;
      return i - pos;
    };
    const headEnds = (pos, punctSuffix) => {
      const end = matchAt(rePendingHead2084, pos);
      if (end < 0) return [];
      const ends = [end];
      /* BUILD 2084: shorter head readings (the regex
       * backtracks its [.,;!?]* / quote / -word suffixes:
       * ready,other pends via head 'ready' before ','). */
      for (let i = end; i > pos; i--) {
        if ('.,;!?'.includes(tail[i - 1]) ||
            '"\'`\u2019\u201d\u00bb\u203a'.includes(tail[i - 1])) {
          ends.push(i - 1);
        } else break;
      }
      const dash = tail.slice(pos, end).lastIndexOf('-');
      if (dash > 0) ends.push(pos + dash);
      if (punctSuffix) {
        let i = end;
        while (i < len && '.,;!?'.includes(tail[i])) i++;
        if (i > end) ends.push(i);
      }
      return ends;
    };
    // Alt-B: one diagnostic-start item, then anything.
    const bStart = () => {
      const sp = spacesAt(0);
      const p = sp;
      if (matchAt(rePendingComment2084, p) >= 0 ||
          matchAt(rePendingBracket2084, p) >= 0) return true;
      if (sp > 0) {
        if (matchAt(rePendingField2084, p) >= 0) return true;
        for (const end of headEnds(p, false)) {
          if (end >= len || !/[\p{L}\p{N}]/u.test(tail[end])) return true;
        }
      }
      // punct run(s) then a diagnostic item
      let pos = p;
      for (;;) {
        const end = matchAt(rePendingPunct2084, pos);
        if (end < 0) return false;
        pos = end + spacesAt(end);
        if (matchAt(rePendingField2084, pos) >= 0 ||
            matchAt(rePendingComment2084, pos) >= 0 ||
            matchAt(rePendingBracket2084, pos) >= 0) return true;
        for (const hend of headEnds(pos, false)) {
          if (hend >= len || !/[\p{L}\p{N}]/u.test(tail[hend])) return true;
        }
        if (matchAt(rePendingPunct2084, pos) < 0) return false;
      }
    };
    if (bStart()) return true;
    // Alt-A: every item diagnostic-ish, to EOL.
    const memo = new Map();
    const itemEnds = (pos) => {
      const ends = new Set();
      const sp = spacesAt(pos);
      const p = pos + sp;
      const add = (end) => { if (end > pos) ends.add(end); };
      add(matchAt(rePendingComment2084, p));
      add(matchAt(rePendingBracket2084, p));
      if (sp > 0) {
        add(matchAt(rePendingField2084, p));
        for (const end of headEnds(p, true)) add(end);
      }
      const punctEnd = matchAt(rePendingPunct2084, p);
      if (punctEnd >= 0) {
        for (let i = p + 1; i <= punctEnd; i++) add(i);
        const q = punctEnd + spacesAt(punctEnd);
        add(matchAt(rePendingField2084, q));
        for (const end of headEnds(q, true)) add(end);
      }
      return ends;
    };
    const canA = (pos) => {
      if (pos + spacesAt(pos) >= len) return true;
      if (memo.has(pos)) return memo.get(pos);
      memo.set(pos, false); // cycle guard; items always advance
      let ok = false;
      for (const end of itemEnds(pos)) {
        if (canA(end)) { ok = true; break; }
      }
      memo.set(pos, ok);
      return ok;
    };
    return canA(0);
  };
  const pendingMatch2084 = (norm) => {
    const starts = new Set();
    PENDING_STEM_SCAN.lastIndex = 0;
    let sm;
    while ((sm = PENDING_STEM_SCAN.exec(norm))) {
      let i = sm.index;
      while (i > 0 && /[\w.\-_\u0001]/.test(norm[i - 1])) i--;
      while (i > 0 && /[\[({*"'`\u2018\u201c\u00ab\u2039\u201a\u201e]/.test(norm[i - 1])) i--; // opener run (} balances extraction brace count)
      starts.add(i);
      if (sm.index === PENDING_STEM_SCAN.lastIndex) PENDING_STEM_SCAN.lastIndex++;
    }
    for (const start of Array.from(starts).sort((a, b) => a - b)) {
      rePendingLabel2084.lastIndex = start;
      const m = rePendingLabel2084.exec(norm);
      if (!m) continue;
      // Longest label first, then shortened forms (extension
      // word / dotted segment stripped) — the original regex
      // backtracks to shorter labels the same way.
      let label = m[1];
      for (;;) {
        const end = start + label.length;
        if (pendingTailValid2084(norm.slice(end))) {
          m[1] = label;
          return m;
        }
        const cut = Math.max(label.lastIndexOf(' '),
          label.lastIndexOf('\t'), label.lastIndexOf('.'));
        if (cut <= 0) break;
        label = label.slice(0, cut);
      }
    }
    return null;
  };
  const pendingLabelOf = (line) => {
    const norm = normalizeScrubInput(line);
    const xm = rePendingXml.exec(norm);
    if (xm) return xm[1].replace(/\u0001/g, '');
    const m = pendingMatch2084(norm);
    if (!m) return null;
    const label = m[1].replace(/\u0001/g, '');
    if (SCRUB_SAFE_DOTTED.has(label.toLowerCase())) return null;
    if (isPlaceholderLabel(label)) return null;
    /* a glued value token (abc123secret, myserver) is not a
     * pending label: every label part must be a known
     * label/diagnostic word. */
    const bareLabel = label.replace(/[\[({\]})"'`\u2018\u2019\u201c\u201d\u00ab\u00bb\u2039\u203a*]/g, '');
    const parts = bareLabel.split(/[.\s_-]+/).filter(Boolean);
    if (!parts.length) return null;
    const partOk = (part) => reShieldWord.test(part) ||
      reLabelWord.test(part) ||
      /^(?:my|our|your|the|this|that|wan|lan|vpn|ethernet|wireless|virtual|physical)$/i.test(part) ||
      /* BUILD 2081 (AD-1/AD-2): stem+digit labels (password123,
       * exit123) are labels. */
      new RegExp(zwPat('^(?:' + CRED_STEMS + '|' + DEST_WORDS +
        '|pass|key|code)\\d+$'), 'i').test(part);
    if (parts.every(partOk)) return label;
    /* BUILD 2081 (AD-2): a compound label (wifi-interface,
     * wifi-password) pends even with an unknown prefix word;
     * BUILD 2081 (AD-1): an explicit assign separator after a
     * stem-bearing token (myexit:, abc123secret:) makes it a
     * label — fail-closed, the next line is judged. */
    if (reCompoundLabel.test(bareLabel)) return label;
    const tail = norm.slice(m.index + m[1].length);
    if (/[:=|]/.test(tail)) return label;
    return null;
  };
  /* BUILD 2081 (AD-1): a line that is purely diagnostic —
   * every token a diagnostic/label/numeric/placeholder word
   * behind any wrapper (markdown **ready**, bullet * ready,
   * quote > ready, pipe | ready, comment <!--x--> ready,
   * backtick, punct runs, ZWSP/ANSI tails, diagnostic fields
   * status=ok) — survives byte-identical under a pending label
   * and retains it, whichever label is pending. Judging it as
   * the pending label's value (the credential-pending leak)
   * is structurally impossible here. */
  const isDiagnosticLine = (line) => {
    const norm = normalizeScrubInput(line)
      .replace(/\u0001/g, ' ').replace(/\u0002/g, '...');
    const bare = stripTailComments(norm).trim();
    if (!bare) return true;
    /* BUILD 2082 (AE-2): a line of ONLY weak diagnostic nouns
     * (alpha, config, channel count) is not a diagnostic line —
     * the pending label judges it (a dotted pending label
     * redacts it, seed..\nalpha; a plain label keeps it as a
     * diagnostic-word value). One strong/label/numeric token
     * makes the line diagnostic. */
    let strong = false;
    const allDiag = bare.split(/\s+/).every((tok) => {
      const field = /^["'`\u2018\u201c\u00ab\u2039]?([\w-]+)["'`\u2019\u201d\u00bb\u203a]?\s*[:=]\s*(.+)$/.exec(tok);
      if (field) {
        const v = field[2].replace(/^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$/gu, '');
        if (reStrongSeg.test(v) || isNumericWord(v)) strong = true;
        return shieldWordKeep(field[1]) && shieldWordKeep(field[2]);
      }
      const bareTok = tok.replace(/^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$/gu, '');
      if (!bareTok) return true;
      if (reStrongSeg.test(bareTok) || isNumericWord(bareTok) ||
          isBoolWord(bareTok) || (isDiagWord(bareTok) && /\d/.test(bareTok)))
        strong = true;
      return shieldWordKeep(tok) || isDiagWord(bareTok);
    });
    /* BUILD 2082: a line the scrubber redacts on its own
     * (bare phone/card under a pending label) is a value,
     * never a diagnostic mid — numeric tokens alone do
     * not make it diagnostic. */
    const alone = scrubOnce(line.trim());
    if (alone !== line.trim() &&
        /\[(?:phone|redacted|host|ip|ip6|email|url|path|sid|uuid|user)\]/.test(alone))
      return false;
    return allDiag && strong;
  };
  /* BUILD 2081 (AD-1): a middle line with diagnostic structure
   * (a diagnostic word, a diagnostic-keyed field, a comment or
   * bracket group) that the pending label redacts (mode=fast,
   * ready ===) was not the value — pending is retained so the
   * real value on the next line is still judged. A bare value
   * line clears pending as before. */
  const hasDiagnosticStructure = (line) => {
    const norm = normalizeScrubInput(line)
      .replace(/\u0001/g, ' ').replace(/\u0002/g, '...');
    if (/<!--/.test(norm) || /[\[(\x7b<]/.test(norm)) return true;
    return norm.split(/\s+/).some((tok) => {
      const field = /^["'`\u2018\u201c\u00ab\u2039]?([\w-]+)["'`\u2019\u201d\u00bb\u203a]?\s*[:=]/.exec(tok);
      /* BUILD 2082 (AE-2): any field-shaped mid (foo=bar, x=1)
       * is diagnostic structure — pending is retained. */
      if (field) return true;
      return shieldWordKeep(tok) && /[\p{L}\p{N}]/u.test(tok);
    });
  };
  /* BUILD 2084 (freeze): the line loop is a generator so
   * the async export path can yield to the event loop
   * between slices (window stays responsive); the sync
   * path drains it exactly as before. */
  function* scrubGen2084(text) {
  const rawText = String(text == null ? '' : text);
  if (!rawText.includes('\n')) return scrubOnce(rawText);
  const outLines = [];
  let pending = null;
  /* REPAIR 2092 (lane C, M2): yield on a TIME budget, not a
   * line count — 10 lines measured ~186 ms slices when the
   * machinery is cold (19 ms/line), so the async path still
   * froze the window in slices. 4 ms slices keep the message
   * pump live; Date.now() per line is noise next to scrubOnce. */
  let sliceStart = Date.now();
  for (const line of rawText.split(/\r?\n/)) {
    let scrubbed;
    /* BUILD 2080 (AC-1): pending survives blank and diagnostic
     * lines until a value is judged — a blank line, or a line
     * the pending label keeps byte-identical (ready,
     * (status ok), status=ok, <!--x-->, [redacted]), does not
     * clear it; diagnostic lines survive. A judged value (or
     * any other line) clears it; a line that is itself a
     * pending label replaces it. */
    let keptDiagnostic = false;
    if (pending && line.trim() && !/[\p{L}\p{N}]/u.test(line)) {
      /* a punctuation-only separator line (---, ***, ===) is
       * diagnostic: it survives and pending is retained */
      keptDiagnostic = true;
      scrubbed = line;
    } else if (pending && line.trim() && isDiagnosticLine(line)) {
      /* BUILD 2081 (AD-1): purely diagnostic line — byte-identical
       * survivor, pending retained (see isDiagnosticLine). */
      keptDiagnostic = true;
      scrubbed = line;
    } else if (pending && line.trim()) {
      /* BUILD 2082 (AE-1): judge via label + ': ' so a pending
       * label that itself scrubs (wifi-interface-foo, compound
       * extension redacted) still prefixes the synthetic line;
       * if it does not, fail closed with a placeholder — never
       * judge the value line alone (the AE-1 fallback leak). */
      const synth = scrubOnce(pending + ': ' + line.trim());
      let judged = synth.startsWith(pending + ': ')
        ? synth.slice(pending.length + 2)
        : (new RegExp('(?:' + CRED_STEMS + ')', 'i').test(pending)
          ? '[redacted]' : '[host]');
      /* BUILD 2082: judged verbatim but scrubbed alone to a
       * placeholder ('exit'%3Dmyserver under a pending label)
       * is a value the synth shielded — use the alone result. */
      if (judged === line.trim()) {
        const alone = scrubOnce(line.trim());
        if (alone !== line.trim() &&
            /\[(?:phone|redacted|host|ip|ip6|email|url|path|sid|uuid|user)\]/.test(alone))
          judged = alone;
      }
      keptDiagnostic = judged === line.trim() ||
        hasDiagnosticStructure(line);
      scrubbed = /^\s*/.exec(line)[0] + judged;
    } else {
      scrubbed = scrubOnce(line);
    }
    outLines.push(scrubbed);
    if (Date.now() - sliceStart >= 4) { yield; sliceStart = Date.now(); }
    const own = pendingLabelOf(line);
    if (own) pending = own;
    else if (!line.trim() || keptDiagnostic) { /* retain pending */ }
    else pending = null;
  }
  return outLines.join('\n');
  }
  scrubLogLineForExport._run2084 = (t) => {
    const gen = scrubGen2084(t);
    let step = gen.next();
    while (!step.done) step = gen.next();
    return step.value;
  };
  scrubLogLineForExport._runAsync2084 = async (t) => {
    const gen = scrubGen2084(t);
    let step = gen.next();
    while (!step.done) {
      await new Promise((r) => setTimeout(r, 0));
      step = gen.next();
    }
    return step.value;
  };
  return scrubLogLineForExport._run2084(text);
}
const EXPORT_COPY_LINES = 500; // clipboard tail cap (file export is whole)
const LOG_VIEW_LINES = 2000;   // Logs page full-log tail cap
/* readServiceLogLines(filePath) → { found, lines[] } — .old
 * then the live file (the writer's share mode permits the
 * read while logging); a missing generation is tolerated. */
function readServiceLogLines(filePath) {
  let all = [];
  let found = false;
  for (const p of [filePath + '.old', filePath]) {
    try {
      const text = fs.readFileSync(p, 'utf8');
      found = true;
      all = all.concat(text.split(/\r?\n/).filter((l) => l.length));
    } catch { /* a missing generation is not an error */ }
  }
  return { found, lines: all };
}
function scrubLogText(text) {
  /* BUILD 2079 (AB-1): whole-text scrub so a label at EOL
   * judges the next line's value (multi-line split). */
  return scrubLogLineForExport(String(text == null ? '' : text));
}
/* exportServiceLogText(filePath, opts) → { ok, text, lines }
 * | { ok:false, error }. Scrubbed (shareable). opts.tailLines
 * caps to the newest N. */
/* BUILD 2083 (D1): the fail-closed scrub (2070-2082) makes the
 * export body near-unreadable on a real PC log (timestamps,
 * exit codes, stage names, error classes all redacted) — the
 * owner's gj.txt could not support diagnosis. Privacy does not
 * weaken: the body scrub is unchanged. Diagnosability comes
 * from this structured summary parsed from the RAW lines but
 * emitting ONLY allowlisted fields: counts, engine names,
 * stage names from a fixed vocabulary, HTTP status codes,
 * numeric exit/adapter/residue values, timestamps. No
 * destinations, hostnames, IPs, paths, usernames, credentials,
 * profile names or free text ever enter the summary. */
const DIAG_STAGES = ['tun-service-start', 'tun-settings',
  'core-tun-on', 'wait-core-tun', 'traffic-proof'];
function diagnosticSummaryLines(rawLines) {
  const lines = Array.isArray(rawLines) ? rawLines : [];
  const out = ['--- diagnostic summary (allowlisted fields only) ---'];
  const stamps = [];
  for (const l of lines) {
    const m = /^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})/.exec(String(l));
    if (m) stamps.push(m[1]);
  }
  out.push('log lines: ' + lines.length +
    (stamps.length ? ' · time range: ' + stamps[0] + ' .. ' +
      stamps[stamps.length - 1] : ''));
  for (const engine of ['v2ray', 'mozilla', 'lantern']) {
    const fails = lines.filter((l) =>
      String(l).includes('FAILED engine=' + engine)).length;
    out.push(engine + ' FAILED count: ' + fails);
  }
  const stages = DIAG_STAGES.filter((s) =>
    lines.some((l) => String(l).includes('mozilla connect stage: ' + s)));
  out.push('mozilla stages reached: ' + (stages.join(', ') || 'none'));
  const http = {};
  for (const l of lines) {
    for (const m of String(l).matchAll(/\b(?:status=|HTTP )(\d{3})\b/g)) {
      http[m[1]] = (http[m[1]] || 0) + 1;
    }
  }
  const httpKeys = Object.keys(http).sort();
  out.push('http status codes: ' + (httpKeys.length
    ? httpKeys.map((k) => k + 'x' + http[k]).join(', ') : 'none'));
  const nums = (re) => {
    const seen = [];
    for (const l of lines) {
      for (const m of String(l).matchAll(re)) {
        if (!seen.includes(m[1])) seen.push(m[1]);
      }
    }
    return seen.slice(0, 12);
  };
  out.push('tun-residue values: ' +
    (nums(/tun-residue=(\d+)/g).join(', ') || 'none'));
  out.push('adapter indices: ' +
    (nums(/\bindex=(\d+)\b/g).join(', ') || 'none'));
  out.push('socks ports: ' +
    (nums(/socksPort=(\d+)/g).join(', ') || 'none'));
  out.push('proof failures: ' + lines.filter((l) =>
    /proof FAILED|proof-fail|Traffic proof timed/i.test(String(l))).length);
  out.push('stale-tun signals: ' + lines.filter((l) =>
    /already exists|tun interface/i.test(String(l))).length);
  /* BUILD 2088: connect-stage lines verbatim from the RAW log,
   * re-emitted ONLY in the allowlisted shape (engine/stage/
   * attempt/result/ms/err-class from fixed vocabularies) — the
   * body scrub ate stage+result+error class, so the 2087 owner
   * log could not say WHICH proof stage failed or why. No
   * destinations, IPs, paths or free text can enter: every
   * field is regex-clamped to its vocabulary. */
  const stageLines = [];
  for (const l of lines) {
    const m = /connect-stage engine=([A-Za-z0-9_-]+) stage=(socks-proof|tun-proof|proof-gate)(?: attempt=(\d+))? result=(ok|fail|unproven-kept-up|proven-late)(?: ms=(\d+))?(?: err=([a-z-]+))?/.exec(String(l));
    if (m) stageLines.push('connect-stage engine=' + m[1].toLowerCase() +
      ' stage=' + m[2] + (m[3] ? ' attempt=' + m[3] : '') +
      ' result=' + m[4] + (m[5] ? ' ms=' + m[5] : '') +
      (m[6] ? ' err=' + m[6] : ''));
  }
  out.push('connect stages (last 12): ' +
    (stageLines.slice(-12).join(' | ') || 'none'));
  const toggleWords = [];
  for (const l of lines) {
    const m = /toggleConnect engine=(v2ray|mozilla|lantern) state=(Idle|Starting|Connecting|Connected|Unproven|Stopping|Failed) running=(true|false)/.exec(String(l));
    if (m) toggleWords.push(m[1] + ':' + m[2] + ':running=' + m[3]);
  }
  out.push('toggle entries (last 8): ' +
    (toggleWords.slice(-8).join(' | ') || 'none'));
  out.push('--- end diagnostic summary ---');
  return out;
}
/* REPAIR 2092 (lane C, M2): the file export was unbounded —
 * both generations whole (up to ~80k lines) at ~1-19 ms/line
 * scrub cost. The newest EXPORT_MAX_LINES carry the diagnosis
 * (the diagnostic summary counts what was exported); the
 * header names any truncation honestly. Clipboard tail (500)
 * is far below the cap and unaffected. */
const EXPORT_MAX_LINES = 20000;
function exportSelection(lines, o) {
  const cap = o.tailLines && o.tailLines > 0 ? o.tailLines
    : (o.maxLines && o.maxLines > 0 ? o.maxLines : EXPORT_MAX_LINES);
  const all = lines.length > cap ? lines.slice(-cap) : lines;
  return { all, truncatedFrom: lines.length > cap ? lines.length : 0 };
}
function exportHeader(all, truncatedFrom) {
  /* BUILD 2086: stamp the build in the export header — an
   * owner report must say which build produced it. */
  return 'Ralysnd Ember — service log export (scrubbed: destinations and credentials removed)\n' +
    'Build: 2096\n' +
    'Generated: ' + new Date().toISOString() + '\n' +
    (truncatedFrom
      ? 'Truncated: newest ' + all.length + ' of ' + truncatedFrom +
        ' lines exported (export cap; older lines omitted)\n'
      : '') +
    diagnosticSummaryLines(all).join('\n') + '\n\n';
}
function exportServiceLogText(filePath, opts) {
  const o = opts || {};
  flushHostLogFor(filePath);
  const { found, lines } = readServiceLogLines(filePath);
  if (!found) return { ok: false, error: 'the service log file was not found at ' + filePath };
  const { all, truncatedFrom } = exportSelection(lines, o);
  return { ok: true, lines: all.length, truncatedFrom,
    text: exportHeader(all, truncatedFrom) + scrubLogText(all.join('\n')) + '\n' };
}
/* BUILD 2084 (freeze): async twins — same output, but the
 * scrub yields to the event loop every 10 lines so the main
 * process (and the window) never stops responding during an
 * export / copy / Lantern-log read. The sync forms stay for
 * the stub suites and small tails. */
/* REPAIR 2092 (lane C, M2): the export scrub runs in a worker
 * thread. The machinery compile alone measured 1.0-2.0 s of
 * synchronous main-thread work on first use, and the scrub
 * itself 1-19 ms/line — time-sliced yielding kept the window
 * alive but still burned the main thread for the whole export.
 * The worker is this same module (workerData.scrubWorker; the
 * branch at the bottom of the file), spawned lazily, reused
 * across exports (compile paid once, off-main), unref'd so it
 * never holds quit, and idle-terminated after 60 s. ANY worker
 * failure (asar loading, spawn refusal, crash, timeout) falls
 * back to the time-sliced in-process async scrub — the export
 * still completes, just on the main thread in 4 ms slices.
 * The worker also does the file read/split/summary for the
 * export path, so the 8 MiB read+split leaves main too. */
let scrubWorker = null;
let scrubWorkerSeq = 0;
let scrubWorkerIdleTimer = null;
const scrubWorkerPending = new Map();
function scrubWorkerFailAll(err) {
  for (const [, p] of scrubWorkerPending) p.reject(err);
  scrubWorkerPending.clear();
}
function getScrubWorker() {
  if (scrubWorker) return scrubWorker;
  const { Worker } = require('worker_threads');
  const w = new Worker(__filename, { workerData: { scrubWorker: true } });
  w.unref();
  w.on('message', (m) => {
    const p = m && scrubWorkerPending.get(m.id);
    if (!p) return;
    scrubWorkerPending.delete(m.id);
    if (m.ok) p.resolve(m.result);
    else p.reject(new Error(m.error || 'scrub worker failed'));
  });
  const die = (err) => {
    if (scrubWorker === w) scrubWorker = null;
    scrubWorkerFailAll(err instanceof Error ? err : new Error('scrub worker exited'));
  };
  w.on('error', die);
  w.on('exit', (code) => { if (code !== 0) die(new Error('scrub worker exit ' + code)); });
  scrubWorker = w;
  return w;
}
function scrubWorkerCall(msg, timeoutMs) {
  return new Promise((resolve, reject) => {
    let w;
    try { w = getScrubWorker(); } catch (e) { reject(e); return; }
    const id = ++scrubWorkerSeq;
    const timer = setTimeout(() => {
      scrubWorkerPending.delete(id);
      // A wedged worker is terminated; the caller falls back.
      if (scrubWorker === w) scrubWorker = null;
      try { w.terminate(); } catch {}
      reject(new Error('scrub worker timed out'));
    }, timeoutMs);
    if (timer.unref) timer.unref();
    scrubWorkerPending.set(id, {
      resolve: (v) => { clearTimeout(timer); resolve(v); },
      reject: (e) => { clearTimeout(timer); reject(e); },
    });
    if (scrubWorkerIdleTimer) { clearTimeout(scrubWorkerIdleTimer); scrubWorkerIdleTimer = null; }
    try { w.postMessage(Object.assign({ id }, msg)); }
    catch (e) { scrubWorkerPending.delete(id); clearTimeout(timer); reject(e); }
    scrubWorkerIdleTimer = setTimeout(() => {
      scrubWorkerIdleTimer = null;
      if (scrubWorker === w && scrubWorkerPending.size === 0) {
        scrubWorker = null;
        try { w.terminate(); } catch {}
      }
    }, 60000);
    if (scrubWorkerIdleTimer.unref) scrubWorkerIdleTimer.unref();
  });
}
/* REPAIR 2094 (CI 50179791783): the uninstall-cleanup
 * release. A live scrub worker holds no fd between calls
 * (its reads are sync + transient), but an in-flight export
 * read of service.log/.old racing delete-data's rmSync is
 * exactly the open-handle class that EPERMs on Windows —
 * terminate it and fail its pending calls (callers fall
 * back to the main-thread scrub) before any tree delete. */
function terminateScrubWorker() {
  if (scrubWorkerIdleTimer) { clearTimeout(scrubWorkerIdleTimer); scrubWorkerIdleTimer = null; }
  const w = scrubWorker;
  scrubWorker = null;
  scrubWorkerFailAll(new Error('scrub worker terminated for uninstall cleanup'));
  if (w) { try { w.terminate(); } catch {} }
}
async function scrubLogTextAsync(text) {
  const t = String(text == null ? '' : text);
  if (!t) return t;
  try {
    // Generous bound: cold compile + ~20 ms/line worst case.
    const lines = t.split('\n').length;
    return await scrubWorkerCall({ type: 'scrub', text: t },
      30000 + lines * 25);
  } catch {
    scrubLogLineForExport(t.slice(0, 0) + '\n'); // build machinery once
    return scrubLogLineForExport._runAsync2084(t);
  }
}
async function exportServiceLogTextAsync(filePath, opts) {
  const o = opts || {};
  flushHostLogFor(filePath);
  try {
    return await scrubWorkerCall(
      { type: 'export', filePath, tailLines: o.tailLines || 0, maxLines: o.maxLines || 0 },
      30000 + EXPORT_MAX_LINES * 25);
  } catch {
    const { found, lines } = readServiceLogLines(filePath);
    if (!found) return { ok: false, error: 'the service log file was not found at ' + filePath };
    const { all, truncatedFrom } = exportSelection(lines, o);
    return { ok: true, lines: all.length, truncatedFrom,
      text: exportHeader(all, truncatedFrom) +
        (await scrubLogTextAsync(all.join('\n'))) + '\n' };
  }
}
/* BUILD 2069 (Worker C, owner PC photos): the Logs page showed
 * only the in-memory event stream (8 mozilla / 10 total lines
 * on his PC) — not the service.log on disk. serviceLogViewText
 * is the FULL log (.old + live, newest LOG_VIEW_LINES) for
 * in-app display to the owner himself: raw, exactly like the
 * engine lines the page already showed; anything leaving the
 * app (export/copy) goes through the scrubbed export above. */
function serviceLogViewText(filePath, opts) {
  flushHostLogFor(filePath);
  const o = opts || {};
  const cap = o.tailLines || LOG_VIEW_LINES;
  /* BUILD 2084 (freeze): read only the tail bytes of each
   * generation (newest LOG_VIEW_LINES live in the last
   * 1 MiB) instead of sync-reading up to 8 MiB whole on the
   * main thread. totalLines counts the lines in the read
   * window; truncated says older lines exist beyond it. */
  const WINDOW = 1 << 20;
  let lines = [];
  let found = false;
  let byteCut = false;
  for (const p of [filePath + '.old', filePath]) {
    let fd = null;
    try {
      fd = fs.openSync(p, 'r');
      const size = fs.fstatSync(fd).size;
      const start = Math.max(0, size - WINDOW);
      const buf = Buffer.alloc(size - start);
      if (buf.length) fs.readSync(fd, buf, 0, buf.length, start);
      found = true;
      let text = buf.toString('utf8');
      if (start > 0) {
        byteCut = true;
        const nl = text.indexOf('\n');
        text = nl >= 0 ? text.slice(nl + 1) : '';
      }
      lines = lines.concat(text.split(/\r?\n/).filter((l) => l.length));
    } catch { /* a missing generation is not an error */ }
    finally { if (fd !== null) { try { fs.closeSync(fd); } catch {} } }
  }
  if (!found) return { ok: false, error: 'the service log file was not found at ' + filePath };
  const tail = lines.length > cap ? lines.slice(-cap) : lines;
  return { ok: true, text: tail.join('\n'), lines: tail.length, totalLines: lines.length,
    truncated: byteCut || lines.length > cap };
}

/* REPAIR 2092 (lane C, low 5): live HostLog registry by file
 * path, so readers (export / tail / view / clear) can flush
 * batched writes before reading — a log line written a
 * millisecond before Export must be in the export. */
const liveHostLogs = new Map(); // filePath -> Set<HostLog>
function flushHostLogFor(filePath) {
  const set = liveHostLogs.get(filePath);
  if (set) for (const hl of [...set]) { try { hl.flush(); } catch {} }
}
/* REPAIR 2094 (CI 50179791783): close EVERY live HostLog
 * (module hostLog in main.js, the cleanup's own logger,
 * any second instance) and terminate the scrub worker —
 * the one release the delete-data path runs before rmSync,
 * so no instance's service.log/service.log.old fd (the
 * writer's single fd may sit on either generation) and no
 * worker read can hold the trees open. Idempotent. */
function closeAllHostLogs() {
  for (const set of [...liveHostLogs.values()]) {
    for (const hl of [...set]) { try { hl.close(); } catch {} }
  }
  terminateScrubWorker();
}

class HostLog {
  /* opts: { filePath, stderr, protector, platform, koffi } —
   * stderr is any {write(str)} (defaults to process.stderr);
   * protector is a protected-store createProtector() result
   * (the WS4 DACL applier seam — injectable for tests, exactly
   * as the managers take deps.protector); platform/koffi are
   * forwarded to createProtector when no protector is given. */
  constructor(opts) {
    opts = opts || {};
    this.filePath = opts.filePath || defaultLogPath(process.env);
    this.stderr = opts.stderr || process.stderr;
    this.protector = opts.protector || null;
    this._protectorOpts = { platform: opts.platform, koffi: opts.koffi };
    /* BUILD 2069 (Worker C): the person running the app, for
     * the copyable-log read ACE. Injectable (opts.userSid /
     * opts.userSidProbe) for the stub suite; probed once. */
    this.userSid = isUserSid(opts.userSid) ? opts.userSid
      : (typeof opts.userSidProbe === 'function'
        ? (() => { try { const s = opts.userSidProbe(); return isUserSid(s) ? s : null; } catch { return null; } })()
        : probeTokenUserSid(this._protectorOpts));
    this.writer = null;
    try {
      fs.mkdirSync(path.dirname(this.filePath), { recursive: true });
      // Startup roll (Go: at initServiceLog, before the writer opens).
      try {
        const st = fs.statSync(this.filePath);
        if (st.size >= STARTUP_ROLL_BYTES) fs.renameSync(this.filePath, this.filePath + '.old');
      } catch {}
      this.writer = new RotatingLogWriter(this.filePath, MIDLIFE_ROLL_BYTES,
        () => this._tightenLogAcl());
      if (this.writer.fd === null) this.writer = null;
    } catch { this.writer = null; }
    this._pending = [];
    this._pendingBytes = 0;
    this._flushScheduled = false;
    this._closed = false; // REPAIR 2094: sealed by close(), see RotatingLogWriter
    this._stderrDropped = 0;
    if (!liveHostLogs.has(this.filePath)) liveHostLogs.set(this.filePath, new Set());
    liveHostLogs.get(this.filePath).add(this);
    this._tightenLogAcl();
    if (this.writer) this.log('ember-host: logging to ' + this.filePath);
    this.flush(); // init records (incl. DACL failures) land immediately
  }
  /* WS4: pin the log DACL once the directory and files exist
   * (after the startup roll + writer open above): the directory
   * with the inheritable SDDL, then service.log and — when
   * present — service.log.old with the file SDDL. Every failure
   * is logged by name and swallowed: logging continues exactly
   * as before (this module's best-effort discipline). */
  _tightenLogAcl() {
    try {
      const prot = this.protector ||
        (this.protector = createProtector(this._protectorOpts));
      const targets = [[path.dirname(this.filePath), sddlLogDirFor(this.userSid)]];
      if (fs.existsSync(this.filePath)) targets.push([this.filePath, sddlLogFileFor(this.userSid)]);
      if (fs.existsSync(this.filePath + '.old')) targets.push([this.filePath + '.old', sddlLogFileFor(this.userSid)]);
      for (const [p, sddl] of targets) {
        let err = null;
        try { err = prot.applySddl(p, sddl); } catch (e) { err = e; }
        if (err) {
          this.log('ember-host: service.log DACL tightening FAILED for ' + p + ': ' +
            String((err && err.message) || err));
        }
      }
    } catch (e) {
      try {
        this.log('ember-host: service.log DACL tightening FAILED: ' +
          String((e && e.message) || e));
      } catch {}
    }
  }
  /* One record, tee'd: stderr attempted AND file attempted,
   * independently — neither leg's failure skips the other.
   * REPAIR 2092 (lane C, low 5): records batch within the
   * event-loop turn (setImmediate flush, 256 KiB force-flush)
   * instead of a writeSync + stderr.write per record — under
   * the 200 lines/s/proc cap that was hundreds of AV-visible
   * sync writes/s into %ProgramData%. Latency to disk stays
   * sub-turn; flush() is called by every reader path and by
   * close(), so no evidence is held back from an export.
   * The stderr tee drops (counted) when stderr is a pipe
   * nobody drains (writableLength > 1 MiB) instead of
   * buffering unbounded in memory. */
  write(line) {
    const rec = new Date().toISOString() + ' ' + line + '\n';
    /* REPAIR 2094: after close() the file leg is sealed —
     * records go to stderr only and can never reopen
     * service.log under delete-data's rmSync. */
    if (this._closed) {
      try { this.stderr.write(rec); } catch {}
      return;
    }
    if (!this._pending) { this._pending = []; this._pendingBytes = 0; }
    this._pending.push(rec);
    this._pendingBytes += rec.length;
    /* Crash-evidence lines flush NOW (with everything queued
     * before them): an uncaught-exception path that logs and
     * exits in the same turn must not lose the record. The
     * lantern FFI breadcrumbs are the same class (ffi2050
     * G4): a native abort inside the next koffi call must
     * leave the pre-step line on disk — batching them to
     * setImmediate would lose exactly that evidence. They
     * are low-rate (per call, not per packet). */
    if (this._pendingBytes >= 256 * 1024 ||
        /FAILED|panic|FATAL|uncaught|exception|lantern-(auth|transport|call):/i.test(line)) {
      this.flush(); return;
    }
    if (!this._flushScheduled) {
      this._flushScheduled = true;
      setImmediate(() => { this._flushScheduled = false; this.flush(); });
    }
  }
  flush() {
    if (!this._pending || !this._pending.length) return;
    const chunk = this._pending.join('');
    this._pending = [];
    this._pendingBytes = 0;
    try {
      const wl = this.stderr && this.stderr.writableLength;
      if (typeof wl === 'number' && wl > 1024 * 1024) {
        this._stderrDropped = (this._stderrDropped || 0) + 1;
      } else this.stderr.write(chunk);
    } catch {}
    if (this.writer && !this._closed) { try { this.writer.write(chunk); } catch {} }
  }
  log(line) { this.write(String(line)); }
  /* R-32: the renderer's shell.log successor — a direct host-log
   * write with the service verb's sanitisation and prefix.
   * AUDIT 2094 (M7): scrubbed for disk first (profile names /
   * free-form errors are renderer-supplied). */
  shell(line) { this.write('ember-service: shell: ' + scrubShellLine(line)); }
  close() {
    if (this._closed) return;
    this.flush(); // pending records land BEFORE the seal
    this._closed = true;
    const set = liveHostLogs.get(this.filePath);
    if (set) { set.delete(this); if (!set.size) liveHostLogs.delete(this.filePath); }
    if (this.writer) this.writer.close();
  }
}

/* BUILD 2062 (O-6): log clearing follows the CURRENT Android rule
 * (2171 clear-all) — Clear deletes the on-disk log, no archive kept.
 * LOG_CLEAR_RULE is the one-line flip: set it to 'archive' (the 2100
 * rule) and clearServiceLog rotates service.log to service.log.old
 * instead of truncating it. The M-1 owner decision is still open;
 * 2171 clear-all is the behaviour until he says otherwise. */
const LOG_CLEAR_RULE = 'clear-all'; // 'clear-all' (2171) | 'archive' (2100)
function clearServiceLog(opts) {
  const o = opts || {};
  const rule = o.archive === true ? 'archive' : (o.rule || LOG_CLEAR_RULE);
  const file = defaultLogPath(process.env);
  flushHostLogFor(file); // batched records land before the clear
  const old = file + '.old';
  const out = { cleared: false, rule, file };
  try {
    if (rule === 'archive') {
      try { fs.unlinkSync(old); } catch {}
      try { fs.renameSync(file, old); out.archived = true; } catch (e) { out.error = 'could not archive the log: ' + String(e.message || e); return out; }
    } else {
      try { fs.truncateSync(file, 0); } catch (e) {
        // The live writer may hold the file on Windows; a delete of
        // the (unlocked) .old generation still goes through.
        out.error = 'could not truncate the live log (it may be held open): ' + String(e.message || e);
      }
      try { fs.unlinkSync(old); out.deletedOld = true; } catch {}
    }
    out.cleared = !out.error;
    return out;
  } catch (e) { out.error = String(e.message || e); return out; }
}

/* REPAIR 2092 (lane C, M2): scrub worker entry — this module
 * re-required inside a worker thread (see scrubWorkerCall).
 * Only the scrub/export computations run here; no HostLog is
 * constructed and nothing touches the DACL machinery. */
try {
  const wt = require('worker_threads');
  if (!wt.isMainThread && wt.workerData && wt.workerData.scrubWorker) {
    wt.parentPort.on('message', (m) => {
      try {
        let result;
        if (m.type === 'scrub') {
          result = scrubLogText(m.text);
        } else if (m.type === 'export') {
          const { found, lines } = readServiceLogLines(m.filePath);
          if (!found) {
            result = { ok: false, error: 'the service log file was not found at ' + m.filePath };
          } else {
            const { all, truncatedFrom } = exportSelection(lines,
              { tailLines: m.tailLines || 0, maxLines: m.maxLines || 0 });
            result = { ok: true, lines: all.length, truncatedFrom,
              text: exportHeader(all, truncatedFrom) + scrubLogText(all.join('\n')) + '\n' };
          }
        } else throw new Error('unknown scrub worker message');
        wt.parentPort.postMessage({ id: m.id, ok: true, result });
      } catch (e) {
        wt.parentPort.postMessage({ id: m.id, ok: false,
          error: String((e && e.message) || e) });
      }
    });
  }
} catch { /* worker_threads unavailable: main-thread fallback stands */ }

module.exports = { HostLog, RotatingLogWriter, sanitizeShellLine, defaultLogPath, clearServiceLog, LOG_CLEAR_RULE, flushHostLogFor, closeAllHostLogs, terminateScrubWorker, EXPORT_MAX_LINES,
  STARTUP_ROLL_BYTES, MIDLIFE_ROLL_BYTES, SHELL_LINE_CAP, SDDL_LOG_DIR, SDDL_LOG_FILE,
  /* BUILD 2056 (WS-C): the shell.logTail reader + its split. */
  readServiceLogTail, splitLogLines, isProblemLogLine, isAccessLogLine,
  TAIL_SCAN_LINES, TAIL_PROBLEM_CAP, TAIL_GENERAL_CAP, TAIL_ACCESS_CAP,
  /* BUILD 2069 (Worker C): copyable log — user-SID read ACE
   * builders + probe, scrubbed export. */
  isUserSid, sddlLogDirFor, sddlLogFileFor, probeTokenUserSid,
  scrubLogLineForExport, scrubChildLineForDisk, scrubShellLine, DISK_SCRUB_MAX_CHARS, scrubLogText, scrubLogTextAsync, exportServiceLogText, exportServiceLogTextAsync, EXPORT_COPY_LINES, diagnosticSummaryLines,
  readServiceLogLines, serviceLogViewText, LOG_VIEW_LINES };
