'use strict';
/* BUILD 2069 (Worker C) — service.log SHAREABLE locks.
 * Owner could not copy service.log while the app ran: the
 * elevated host creates it owned by Administrators and the
 * 2055 DACL (SY/BA/OW only) denies his non-elevated Explorer.
 * Locks: (A) SDDL builders grant READ to exactly the app
 * user's SID — file FR, dir non-inheritable FRFX (siblings
 * never inherit), invalid/absent SID = base 2055 SDDL, no
 * IU/AU widening; (B) HostLog applies the user ACEs through
 * the protector seam, probe failure degrades to base;
 * (C) export reads .old+live WHILE the writer holds the file
 * open and scrubs destinations/credentials; tail cap;
 * missing file named error; (D) route + buttons wired. */
const fs = require('fs');
const os = require('os');
const path = require('path');
const hostDir = path.join(__dirname, '..', 'host');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };

const { HostLog, SDDL_LOG_DIR, SDDL_LOG_FILE, isUserSid, sddlLogDirFor,
  sddlLogFileFor, scrubLogLineForExport, scrubLogText, exportServiceLogText,
  serviceLogViewText, LOG_VIEW_LINES } =
  require(path.join(hostDir, 'host-log'));
const SID = 'S-1-5-21-1111111111-2222222222-3333333333-1001';

/* A. SDDL builders */
ok(sddlLogFileFor(SID) === SDDL_LOG_FILE + '(A;;FR;;;' + SID + ')', 'A: file SDDL = 2055 base + user FR');
ok(sddlLogDirFor(SID) === SDDL_LOG_DIR + '(A;;FRFX;;;' + SID + ')', 'A: dir SDDL = 2055 base + user FRFX');
ok(!/\(A;[^)]*OICI[^)]*FR/.test(sddlLogDirFor(SID).slice(SDDL_LOG_DIR.length)),
  'A: dir user ACE is NON-inheritable (siblings never inherit)');
for (const bad of [null, undefined, '', 'IU', 'S-1-5-21-x', SID + ')(A;;FA;;;WD', 42]) {
  ok(sddlLogFileFor(bad) === SDDL_LOG_FILE && sddlLogDirFor(bad) === SDDL_LOG_DIR && !isUserSid(bad),
    'A: invalid SID ' + JSON.stringify(bad) + ' -> base SDDL, no grant');
}
ok(!/;;;(IU|AU|WD|BU)\)/.test(sddlLogFileFor(SID) + sddlLogDirFor(SID)),
  'A: no IU/AU/WD/BU widening (destinations stay private)');

/* B. HostLog applies user ACEs; probe failure -> base */
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2069c-'));
function captureProtector() {
  const calls = [];
  return { calls, applySddl: (p, s) => { calls.push([p, s]); return null; } };
}
{
  const prot = captureProtector();
  const log = new HostLog({ filePath: path.join(tmp, 'a', 'service.log'),
    stderr: { write() {} }, protector: prot, userSid: SID });
  log.log('hello');
  const dirCall = prot.calls.find(([p]) => p === path.join(tmp, 'a'));
  const fileCall = prot.calls.find(([p]) => p.endsWith('service.log'));
  ok(dirCall && dirCall[1] === sddlLogDirFor(SID), 'B: dir tightened with user FRFX', JSON.stringify(prot.calls));
  ok(fileCall && fileCall[1] === sddlLogFileFor(SID), 'B: file tightened with user FR');
  log.close();
}
{
  const prot = captureProtector();
  const log = new HostLog({ filePath: path.join(tmp, 'b', 'service.log'),
    stderr: { write() {} }, protector: prot,
    userSidProbe: () => { throw new Error('no token'); } });
  ok(log.userSid === null, 'B: probe failure -> userSid null (fail-soft)');
  ok(prot.calls.every(([, s]) => s === SDDL_LOG_DIR || s === SDDL_LOG_FILE),
    'B: probe failure -> base 2055 SDDL only');
  log.close();
}

/* C. Export while writer holds the file; scrub */
{
  const file = path.join(tmp, 'c', 'service.log');
  const log = new HostLog({ filePath: file, stderr: { write() {} },
    protector: captureProtector(), userSid: SID });
  fs.writeFileSync(file + '.old',
    '2026-12-13T00:00:00Z old generation line\n');
  log.log('ember-service: xray stdout: accepted tcp:example.com:443 [127.0.0.1:51000 -> 203.0.113.7:443]');
  log.log('shell connect https://sub.example.net/path?token=SECRET1 failed uuid 123e4567-e89b-12d3-a456-426614174000');
  log.log('authorization: Bearer SECRET2 password=SECRET3 api_key: SECRET4');
  const r = exportServiceLogText(file, {}); // writer still open
  ok(r.ok && r.lines >= 4, 'C: export reads .old+live while writer holds it', JSON.stringify(r).slice(0, 200));
  ok(r.text.includes('old generation line'), 'C: .old generation included');
  for (const leak of ['example.com', '203.0.113.7', 'sub.example.net', 'SECRET1', 'SECRET2', 'SECRET3', 'SECRET4',
    '123e4567-e89b-12d3-a456-426614174000']) {
    ok(!r.text.includes(leak), 'C: scrubbed ' + leak);
  }
  ok(r.text.includes('accepted') && r.text.includes('[host]') && r.text.includes('[ip]'),
    'C: diagnostic words survive scrub');
  const tail = exportServiceLogText(file, { tailLines: 1 });
  ok(tail.ok && tail.lines === 1, 'C: tail cap for clipboard');
  log.close();
  const missing = exportServiceLogText(path.join(tmp, 'nope', 'service.log'), {});
  ok(!missing.ok && /not found/.test(missing.error), 'C: missing log -> named error');
  ok(scrubLogLineForExport('plain line 2069') === 'plain line 2069', 'C: plain line untouched');
}

/* D. Wiring: route, main handler, renderer buttons */
{
  const http = fs.readFileSync(path.join(hostDir, 'http-api.js'), 'utf8');
  ok(http.includes("pattern: ['api', 'logs', 'export']") && http.includes("needFn('exportServiceLog')"),
    'D: POST /api/logs/export route');
  const main = fs.readFileSync(path.join(__dirname, '..', 'main.js'), 'utf8');
  ok(main.includes('async function exportServiceLog') && main.includes("app.getPath('downloads')")
    && main.includes('exportServiceLogTextAsync(hostLog.filePath') /* BUILD 2084 freeze: yielding async scrub */, 'D: main export handler, Downloads default');
  const app = fs.readFileSync(path.join(__dirname, '..', 'renderer', 'app.js'), 'utf8');
  ok(app.includes('data-action="logs-export"') && app.includes('data-action="logs-copy"')
    && app.includes("apiPost('/api/logs/export'") && app.includes('navigator.clipboard.writeText(r.text)'),
    'D: Logs page Export log + Copy log buttons wired');
}

/* E. Full-log view (owner PC: Logs page showed 10 lines) */
{
  const file = path.join(tmp, 'e', 'service.log');
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const many = Array.from({ length: LOG_VIEW_LINES + 50 }, (_, i) => 'line ' + i);
  fs.writeFileSync(file + '.old', many.slice(0, 100).join('\n') + '\n');
  fs.writeFileSync(file, many.slice(100).join('\n') + '\n');
  const v = serviceLogViewText(file, {});
  ok(v.ok && v.lines === LOG_VIEW_LINES && v.totalLines === LOG_VIEW_LINES + 50 && v.truncated,
    'E: view = newest ' + LOG_VIEW_LINES + ' of full .old+live, total named');
  ok(v.text.endsWith('line ' + (LOG_VIEW_LINES + 49)), 'E: view ends at newest line');
  const app = fs.readFileSync(path.join(__dirname, '..', 'renderer', 'app.js'), 'utf8');
  ok(app.includes("let logsSource = 'service.log'") && app.includes("apiGet('/api/logs/service')")
    && app.includes("apiGet('/api/lantern/logs')") && app.includes("'service.log', 'lantern', 'all'"),
    'E: Logs page defaults to full service.log, lantern source present');
  const http = fs.readFileSync(path.join(hostDir, 'http-api.js'), 'utf8');
  ok(http.includes("pattern: ['api', 'logs', 'service']"), 'E: GET /api/logs/service route');
}

/* F. Lantern log: scrubbed tail, in export */
{
  ok(!scrubLogText('proxy 203.0.113.9:443 host example.com token=SECRET9').includes('203.0.113.9')
    && !scrubLogText('token=SECRET9').includes('SECRET9'), 'F: scrubLogText scrubs lantern lines');
  const main = fs.readFileSync(path.join(__dirname, '..', 'main.js'), 'utf8');
  ok(main.includes('scrubLogTextAsync(tail.join') /* BUILD 2084 freeze */ && main.includes('slice(-1000)'),
    'F: lanternLogs returns scrubbed 1000-line tail');
  ok(main.includes('Lantern daemon log (') && main.includes('await lanternLogs()'),
    'F: export includes Lantern daemon log section');
}

/* G. BUILD 2069 adversarial F2: IPv6 / email / wider TLD scrub */
{
  const line = scrubLogText('dial [2001:db8::1]:443 fe80::1ff:fe23:4567 user a.b@example.com host x.example.gov:443 time 12:34:56 file service.log');
  ok(!line.includes('2001:db8') && !line.includes('fe80') && !line.includes('a.b@')
    && !line.includes('example.gov'), 'G: IPv6/email/gov host scrubbed', line);
  ok(line.includes('12:34:56') && line.includes('service.log'), 'G: timestamps and filenames survive scrub', line);
}

try { fs.rmSync(tmp, { recursive: true, force: true }); } catch {}
console.log(fails ? ('\n' + fails + '/' + count + ' FAILED') : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
