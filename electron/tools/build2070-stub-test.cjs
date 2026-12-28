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

/* G. finalMask (owner PC log): every sub-shipped shape builds,
 * never hard-fails connect. Real-shaped Spider profile link. */
{
  const vm = require('vm');
  const src = fs.readFileSync(path.join(electronDir, 'renderer', 'profiles.js'), 'utf8');
  const sandbox = { console, URL, URLSearchParams, TextDecoder, TextEncoder,
    atob: (x) => Buffer.from(x, 'base64').toString('binary'),
    btoa: (x) => Buffer.from(x, 'binary').toString('base64') };
  sandbox.window = sandbox;
  vm.createContext(sandbox);
  vm.runInContext(src, sandbox, { filename: 'profiles.js' });
  const P = sandbox.EmberProfiles;
  const UUID = '11111111-2222-3333-4444-555555555555';
  const enc = encodeURIComponent;
  const fmObj = { tcp: [{ type: 'fragment',
    settings: { packets: 'tlshello', lengths: '100', delays: '10' } }] };
  /* BUILD 2072 re-pin: shipped core rejects string lengths/
   * delays (binary-proven) — normalized to []Int32Range. */
  const fmWant = { tcp: [{ type: 'fragment',
    settings: { packets: 'tlshello', lengths: ['100'], delays: ['10'] } }] };
  const shapes = [
    ['object JSON', enc(JSON.stringify(fmObj)), fmWant],
    ['double-encoded JSON', enc(JSON.stringify(JSON.stringify(fmObj))), fmWant],
    ['double-URL-encoded', enc(enc(JSON.stringify(fmObj))), fmWant],
    ['base64 JSON', enc(Buffer.from(JSON.stringify(fmObj)).toString('base64')), fmWant],
    ['base64url JSON', enc(Buffer.from(JSON.stringify(fmObj)).toString('base64url')), fmWant],
    ['bare mask array', enc(JSON.stringify(fmObj.tcp)), fmWant],
    ['bare single mask', enc(JSON.stringify(fmObj.tcp[0])), fmWant],
    ['udp mask array', enc(JSON.stringify([{ type: 'mkcp-legacy', settings: { value: 'seed1' } }])),
      { udp: [{ type: 'mkcp-legacy', settings: { value: 'seed1' } }] }],
  ];
  for (const [name, fm, want] of shapes) {
    let got = null; let err = null;
    try {
      const prof = P.parseLink('vless://' + UUID +
        '@gw.example.net:443?security=reality&type=tcp&pbk=PK&sid=SID&fm=' + fm +
        '#Spider-smart-gate-998df6-gw-FF');
      got = P.buildXrayConfig(prof, {}).outbounds
        .find((o) => o.tag === 'proxy').streamSettings.finalmask;
    } catch (e) { err = e; }
    ok(!err && JSON.stringify(got) === JSON.stringify(want),
      'G: finalMask ' + name + ' normalized', err ? err.message : JSON.stringify(got));
  }
  for (const [name, fm] of [['notjson', 'notjson'], ['number', '42'],
      ['empty object string', enc('{}')], ['null string', 'null']]) {
    let err = null;
    try {
      const prof = P.parseLink('vless://' + UUID +
        '@gw.example.net:443?security=tls&type=tcp&fm=' + fm + '#Spider-x');
      P.buildXrayConfig(prof, {});
    } catch (e) { err = e; }
    ok(!err, 'G: finalMask ' + name + ' never hard-fails connect',
      err && err.message);
  }
  /* Spellings: finalmask / finalMask query + stored params. */
  for (const key of ['finalmask', 'finalMask']) {
    const prof = P.parseLink('vless://' + UUID +
      '@gw.example.net:443?security=tls&type=tcp&' + key + '=' +
      enc(JSON.stringify(fmObj)) + '#x');
    const got = P.buildXrayConfig(prof, {}).outbounds
      .find((o) => o.tag === 'proxy').streamSettings.finalmask;
    ok(JSON.stringify(got) === JSON.stringify(fmWant),
      'G: query spelling ' + key + ' honored');
  }
  const stored = P.parseLink('vless://' + UUID +
    '@gw.example.net:443?security=tls&type=tcp#x');
  stored.params.finalmask = JSON.stringify(fmObj);
  const gotStored = P.buildXrayConfig(stored, {}).outbounds
    .find((o) => o.tag === 'proxy').streamSettings.finalmask;
  ok(JSON.stringify(gotStored) === JSON.stringify(fmWant),
    'G: stored params.finalmask string honored');
}

/* H. Lantern adapter identification (owner PC: tun0 + filter
 * drivers) + stale TUN retry pin. */
{
  const { identifyLanternAdapter } = require(path.join(electronDir, 'host', 'integration.js'));
  const base = new Map([[1, 'Wi-Fi\u0000']]);
  const wifi = { index: 1, alias: 'Wi-Fi' };
  const identifyOr = (table) => {
    try { return identifyLanternAdapter(table, base); } catch { return -1; }
  };
  ok(identifyOr([wifi,
    { index: 9, alias: 'tun0' },
    { index: 10, alias: 'tun0-WireSock VPN Client Filter Driver-0000' },
    { index: 11, alias: 'tun0-WinpkFilter NDIS LightWeight Filter-0000' }]) === 9,
    'H: tun0 + WireSock/WinpkFilter variants -> tun0');
  ok(identifyOr([wifi,
    { index: 9, alias: 'Lantern', description: 'Wintun Userspace Tunnel' },
    { index: 10, alias: 'Ethernet-WireSock VPN Client Filter Driver-0000' }]) === 9,
    'H: known filter driver excluded even off another base');
  let refused = false;
  try {
    identifyLanternAdapter([wifi, { index: 9, alias: 'A' }, { index: 10, alias: 'B' }], base);
  } catch (e) { refused = /refusing to guess/.test(e.message); }
  ok(refused, 'H: truly ambiguous adapters -> named refusal, never a guess');
  const ctl = fs.readFileSync(path.join(electronDir, 'renderer', 'controllers.js'), 'utf8');
  ok(/stale TUN address/.test(ctl) && /object already exists/.test(ctl) &&
    /staleTunRetried/.test(ctl),
    'H: stale TUN address -> daemon disconnect + one retry');
  /* I. Mozilla regression lock: core-TUN stage order unchanged
   * (owner-OK path), stages named in log/error. */
  const i1 = ctl.indexOf("stage('tun-service-start'");
  const i2 = ctl.indexOf("stage('tun-settings'");
  const i3 = ctl.indexOf("stage('core-tun-on'");
  const i4 = ctl.indexOf("stage('wait-core-tun'");
  const i5 = ctl.indexOf('stage: traffic-proof');
  ok(i1 > 0 && i1 < i2 && i2 < i3 && i3 < i4 && i4 < i5,
    'I: Mozilla core-TUN order service->settings->tun-on->wait->proof');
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


/* ---- J: Lantern live page + server list (owner photo) ---- */
{
  const ctrlSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'controllers.js'), 'utf8');
  ok(/async liveStats\(\)/.test(ctrlSrc) && /sessionDownBytes/.test(ctrlSrc),
    'J1 controller liveStats derives session bytes from adapter counters');
  ok(/paintLanternServers/.test(appSrc) && /data-lantern-server/.test(appSrc) &&
    /selectServer\(id\)/.test(appSrc),
    'J2 server list loads and tap selects via tracked selectServer');
  ok(/startLanternLivePolling/.test(appSrc) && /lantern-speed/.test(appSrc) &&
    /telemetryEvery\(tick, 2000\)/.test(appSrc),
    'J3 live polling paints speed/session while page open (REPAIR 2090: visibility-paused)');
  ok(/\.gcard, \.panel/.test(appSrc) && /\.ptitle/.test(appSrc),
    'J4 cardByHead finds panel-shaped Lantern cards (decoration root)');
  const pingChipHtml = new Function(
    extractFn(appSrc, 'function pingChipHtml') + '\n;return pingChipHtml;')();
  ok(pingChipHtml(50).includes('pingplain ping-good') && pingChipHtml(120).includes('pingplain ping-good') &&
    pingChipHtml(121).includes('pingplain ping-mid') && pingChipHtml(399).includes('pingplain ping-mid') &&
    pingChipHtml(400).includes('pingplain ping-bad') && pingChipHtml(null).includes('pingplain ping-none'),
    'J5 ping thresholds <=120 green, 121-399 amber, >=400 red, null grey');
}


/* ---- K: V2Ray sample2 + Mozilla chips + perf budgets ---- */
{
  const tpl = JSON.parse(fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8'));
  const css = fs.readFileSync(path.join(electronDir, 'renderer', 'app.css'), 'utf8');
  ok(/grid-template-columns:0\.72fr 1\.35fr/.test(css) && tpl.v2ray.includes('v2ray-grid'),
    'K1 sample2 grid 0.72fr/1.35fr exact');
  ok(tpl.v2ray.includes('Selected config') && tpl.v2ray.includes('Add configs') &&
    tpl.v2ray.includes('Routing &amp; DNS') && tpl.v2ray.includes('Subscriptions') &&
    tpl.v2ray.includes('class="legend"') && tpl.v2ray.includes('data-subupdate'),
    'K2 sample2 cards: selected/add/routing-session/subscriptions/legend/update');
  ok(/delayHtml/.test(appSrc) && /pingChipHtml\(p\.ms\)/.test(appSrc),
    'K3 Mozilla ping coloured via shared chip');
  ok(/liveProfileIndex/.test(appSrc) && /now - liveProfileIndexAt < 500/.test(appSrc),
    'K4 perf: live profile index cached 500ms (no per-row full scan)');
  ok(/searchDebounce/.test(appSrc) && /setTimeout\(\(\) => paintV2raySubs/.test(appSrc),
    'K5 perf: search repaint debounced');
  ok(/storeById\.get\(r\.id\)/.test(appSrc) &&
    !/\(store\.profiles \|\| \[\]\)\.find\(\(p\) => p\.id === r\.id\)/.test(appSrc),
    'K6 perf: rowMsOf map lookup, no per-row find');
  ok(/class="grouphead"/.test(appSrc) && /pingone/.test(appSrc),
    'K7 sample2 grouphead + per-row Ping');
}

portChecks().then(() => {
  console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
    : ('\nall ' + count + ' checks passed'));
  process.exit(fails ? 1 : 0);
}).catch((e) => { console.log('FAIL harness: ' + ((e && e.stack) || e)); process.exit(1); });
