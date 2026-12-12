'use strict';
/* BUILD 2070 — strict-2069 fix locks (S-1/S-2/S-3).
 * S-1 Medium privacy: Export/Copy scrub was fail-open (TLD
 * allowlist). Locks pin the EXACT leaked shapes from the
 * strict report plus the variant-analysis siblings (renderer
 * problem-report mirror, tcp single-label, numeric-only IPv6,
 * Cookie tail, user:pass@, quoted password, destination keys)
 * against BOTH scrub copies with one corpus, and pin the
 * survivors so over-redaction cannot silently eat diagnostics.
 * S-2 Low: findFreePort crossing 65535 threw raw
 * ERR_SOCKET_BAD_PORT; now wraps once / named portInUse.
 * S-3 Low: local sweep runner omitted 21 CI suites; the lists
 * are pinned equal (runner = ps1 + 2 contract suites). */
const fs = require('fs');
const net = require('net');
const os = require('os');
const path = require('path');
const electronDir = path.join(__dirname, '..');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };

const { scrubLogLineForExport, scrubLogText, exportServiceLogText } =
  require(path.join(electronDir, 'host', 'host-log'));

/* Renderer mirror, extracted exactly as repair2056 does. */
function extractFn(src, marker) {
  const a = src.indexOf(marker);
  if (a < 0) throw new Error('extract: marker not found: ' + marker);
  let depth = 0, end = -1;
  for (let i = src.indexOf('{', a); i < src.length; i++) {
    if (src[i] === '{') depth++;
    else if (src[i] === '}') { depth--; if (depth === 0) { end = i + 1; break; } }
  }
  if (end < 0) throw new Error('extract: no end for ' + marker);
  return src.slice(a, end);
}
const appSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'app.js'), 'utf8');
let scrubReportLogLine = null;
try {
  /* new Function, not eval: in strict-mode eval the extracted
   * function declaration shadows the outer binding and the
   * assignment never escapes — the mirror checks would skip
   * silently (mutation M6 survived exactly that way). */
  scrubReportLogLine = new Function(
    extractFn(appSrc, 'function scrubReportLogLine') +
    '\n;return scrubReportLogLine;')();
} catch (e) { ok(false, 'harness: renderer scrub extracts', String((e && e.message) || e)); }
ok(typeof scrubReportLogLine === 'function',
  'harness: renderer scrub actually loaded (mirror checks cannot skip)');

/* A. S-1 exact leaked shapes — neither copy may leak them. */
const LEAKS = [
  ['accepted tcp:cdn.example.cloud:443', ['cdn.example.cloud', 'example.cloud']],
  ['host.example.technology', ['example.technology']],
  ['sni=secret.example.digital', ['secret.example.digital']],
  ['proxy-ams.example.network:443', ['example.network']],
  ['myserver.home.arpa:53', ['home.arpa']],
  ['a.example.zip', ['example.zip']],
  ['a.example.mov', ['example.mov']],
  ['example.go', ['example.go']],
  ['example.md', ['example.md']],
  ['C:\\Users\\alice\\AppData\\Local\\Ember\\x.log', ['alice']],
  ['/home/alice/.config/ember', ['alice']],
  ['Authorization: Basic dXNlcjpwYXNz', ['dXNlcjpwYXNz']],
  ['proxy Basic dXNlcjpwYXNz retry', ['dXNlcjpwYXNz']],
  ['Authorization: Digest username="u1", response="abc123"', ['u1', 'abc123']],
  ['Proxy-Authorization: NTLM TlRMTVNTUAABAAA=', ['TlRMTVNTUAABAAA=']],
  ['::ffff:203.0.113.7', ['203.0.113.7', '::ffff']],
  ['[::ffff:203.0.113.7]:443', ['203.0.113.7']],
  ['S-1-5-21-1111111111-2222222222-3333333333-1001', ['S-1-5-21']],
  ['\\\\fileserver\\share\\secret.txt', ['fileserver', 'secret.txt']],
  ['accepted tcp:myserver:443', ['myserver']],
  ['dial 2001:0:0:0:0:0:0:1', ['2001:0:0']],
  ['dial fe80::1ff:fe23:4567', ['fe80']],
  ['Cookie: session=abc123; other=def456', ['abc123', 'def456']],
  ['user:pass123@host.example.cloud', ['pass123', 'example.cloud']],
  ['password: "hunter two" end', ['hunter', 'two']],
  ['host=dc1 sni=secretbox', ['dc1', 'secretbox']],
  ['HKCU\\Software\\Ember\\token', ['Software']],
  ['host/dc1.corp.local@REALM', ['corp.local', 'REALM']],
  ['urn_abc123secret', ['abc123secret']],
  ['a.b@example.com', ['a.b@', 'example.com']],
  ['https://sub.example.net/path?token=SECRET1', ['example.net', 'SECRET1']],
  ['uuid 123e4567-e89b-12d3-a456-426614174000', ['123e4567']],
  ['203.0.113.7:443', ['203.0.113.7']],
  ['example.cloud/secret/path?q=1', ['example.cloud', 'secret/path']],
  ['{"password":"hunter2","token":"abc123"}', ['hunter2', 'abc123']],
  ['host example%2Ecloud', ['example', 'cloud']],
  ['C:\\Users\\John Doe\\AppData\\Local', ['John', 'Doe']],
];
for (const [line, needles] of LEAKS) {
  for (const [name, fn] of [['host', scrubLogLineForExport],
    ['report', scrubReportLogLine]]) {
    if (!fn) continue;
    const out = fn(line);
    for (const needle of needles) {
      ok(!out.includes(needle), 'A/' + name + ': scrubbed ' + needle, line + ' => ' + out);
    }
  }
}

/* B. Survivors: diagnostics the scrub must not eat. */
for (const [name, fn] of [['host', scrubLogLineForExport],
  ['report', scrubReportLogLine]]) {
  if (!fn) continue;
  const line = fn('time 12:34:56 file service.log proc.exit xray.exe ' +
    'geoip.dat accepted tcp:localhost:1080 plain line 2070');
  for (const keep of ['12:34:56', 'service.log', 'proc.exit', 'xray.exe',
    'geoip.dat', 'localhost', 'accepted', 'plain line 2070']) {
    ok(line.includes(keep), 'B/' + name + ': survives ' + keep, line);
  }
}

/* C. Export header claim is true of the exported text. */
{
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2070-'));
  const file = path.join(tmp, 'service.log');
  fs.writeFileSync(file, LEAKS.map(([l]) => l).join('\n') + '\n');
  const r = exportServiceLogText(file, {});
  ok(r.ok && r.text.includes('destinations and credentials removed'),
    'C: export header claim present');
  for (const [, needles] of LEAKS) {
    for (const needle of needles) {
      ok(!r.text.includes(needle), 'C: export has no ' + needle);
    }
  }
  ok(scrubLogText('a.example.cloud\nb.example.zip').includes('[host]'),
    'C: scrubLogText multi-line');
  try { fs.rmSync(tmp, { recursive: true, force: true }); } catch {}
}

/* D. S-3: runner list == ps1 list + the 2 contract suites. */
{
  const ps1 = fs.readFileSync(path.join(electronDir, '..', 'scripts',
    'build-windows.ps1'), 'utf8');
  const ps1List = [...ps1.match(/\$stubSuites = @\(([\s\S]*?)\n\)/)[1]
    .matchAll(/'([\w.-]+\.cjs)'/g)].map((m) => m[1]);
  const runner = fs.readFileSync(path.join(__dirname,
    'run-stub-suites.cjs'), 'utf8');
  const runnerList = [...runner.match(/const SUITES = \[([\s\S]*?)\];/)[1]
    .matchAll(/'([\w.-]+\.cjs)'/g)].map((m) => m[1]);
  const contract = ['http-api-contract-suite.cjs', 'contract-suite.cjs'];
  ok(JSON.stringify(runnerList) === JSON.stringify([...ps1List, ...contract]),
    'D: runner == ps1 (' + ps1List.length + ') + 2 contract suites, same order',
    'ps1=' + ps1List.length + ' runner=' + runnerList.length +
    ' missing=' + ps1List.filter((s) => !runnerList.includes(s)).join(','));
  ok(ps1List.includes('build2070-stub-test.cjs'),
    'D: build2070 suite registered in CI ps1 list');
}

/* E. Stamps 2070 where pinned. */
{
  ok(appSrc.includes('BUILD 2070') && !appSrc.includes('BUILD 2069</div>'),
    'E: rail footer stamp 2070');
  const tpl = fs.readFileSync(path.join(electronDir, 'renderer',
    'templates.json'), 'utf8');
  ok(!tpl.includes('2069'), 'E: no 2069 stamp in templates');
}

/* F. S-2: port scan ceiling — wrap / named portInUse, never raw. */
async function portChecks() {
  const drv = require(path.join(electronDir, 'host', 'mozilla-arman-driver'));
  const { isFreePort, findFreePort } = drv._internals;
  for (const bad of [65536, 70000, 0, -1, 1.5, NaN]) {
    ok((await isFreePort(bad)) === false, 'F: isFreePort(' + bad + ') false, no throw');
  }
  let err = null;
  try { await findFreePort(70000); } catch (e) { err = e; }
  ok(err && err.name === 'MozillaCoreUnavailable' && err.problem === 'portInUse',
    'F: findFreePort(70000) -> named portInUse', err && (err.name + '/' + err.code));
  /* Occupy 65535 (when the host lets us), then a scan starting
   * there must wrap to a real free port instead of throwing
   * ERR_SOCKET_BAD_PORT. If 65535 cannot be bound here (in use
   * already counts as occupied; a bind refusal for other
   * reasons skips only the wrap assertion). */
  const blocker = net.createServer();
  const bound = await new Promise((resolve) => {
    blocker.once('error', (e) => resolve(e && e.code === 'EADDRINUSE'));
    blocker.listen(65535, '127.0.0.1', () => resolve(true));
  });
  if (bound) {
    let port = null; err = null;
    try { port = await findFreePort(65535); } catch (e) { err = e; }
    ok(err === null && Number.isInteger(port) && port >= 1 && port <= 65535 &&
      port !== 65535,
      'F: findFreePort(65535 occupied) wraps to free ' + port,
      err && (err.name + '/' + err.code + ' ' + err.message));
  } else {
    console.log('ok   F: wrap check skipped (65535 unbindable on this host)');
    count++;
  }
  try { blocker.close(); } catch {}
}

portChecks().then(() => {
  console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
    : ('\nall ' + count + ' checks passed'));
  process.exit(fails ? 1 : 0);
}).catch((e) => { console.log('FAIL harness: ' + ((e && e.stack) || e)); process.exit(1); });
