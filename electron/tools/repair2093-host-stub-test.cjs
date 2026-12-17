'use strict';
/* REPAIR 2093 (rescan 2092, host lane) — M2 converge proxy
 * claim full shape, M3 409 powered_off contract, L4 adopted
 * api-null stop honesty/retry, L1 JS disk scrub forms.
 * Fixtures are REAL shapes: the Go helper's exact bypass
 * (pinned against core/internal/desktop/sysproxy_windows.go),
 * v2rayN's default system proxy, and Go's exact 409 body
 * (dashboard_api.go handleAppExit) served over a real local
 * HTTP server through the driver's real _json — never an
 * invented error shape (the 2092 stub's `new Error(
 * 'powered_off')` is exactly what let M3 ship). */
const fs = require('fs');
const os = require('os');
const path = require('path');
const http = require('http');
const hostDir = path.join(__dirname, '..', 'host');
const electronDir = path.join(__dirname, '..');
let fails = 0, count = 0;
const ok = (cond, name, extra) => {
  count++;
  console.log((cond ? 'ok   ' : 'FAIL ') + name + (cond ? '' : (extra ? ' :: ' + extra : '')));
  if (!cond) fails++;
};

async function main() {
  /* ================= M2: converge full-shape claim ================= */
  const { Converge, EMBER_KNOWN_SOCKS_PORTS, EMBER_SYSTEM_PROXY_BYPASS,
    emberSystemProxyClaim } = require(path.join(hostDir, 'converge'));
  /* The JS bypass constant is pinned byte-identical to Go's. */
  const goSrc = fs.readFileSync(path.join(electronDir, '..',
    'core/internal/desktop/sysproxy_windows.go'), 'utf8');
  const goBypass = /const systemProxyBypass = "([^"]+)"/.exec(goSrc);
  ok(!!goBypass && goBypass[1] === EMBER_SYSTEM_PROXY_BYPASS,
    'M2 JS bypass constant == Go systemProxyBypass (no drift)',
    goBypass && goBypass[1]);

  const emberShape = (server) => ({ enabled: true, server,
    port: Number(/:(\d+)$/.exec(server)[1]),
    override: EMBER_SYSTEM_PROXY_BYPASS, script: '' });
  const mk = (proxy, opts) => {
    opts = opts || {};
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2093-'));
    const journalPath = path.join(dir, 'converge-journal.json');
    const state = { released: [], logs: [] };
    const deps = { log: { log: (l) => state.logs.push(l) }, journalPath,
      knownSocksPorts: EMBER_KNOWN_SOCKS_PORTS,
      readSystemProxy: async () => proxy,
      releaseSystemProxy: opts.release || (async (server) => {
        state.released.push(server); return { ours: false }; }),
      isListening: async () => !!opts.listening };
    return { deps, state, journalPath };
  };
  const run = async (proxy, opts) => {
    const f = mk(proxy, opts);
    const sum = await new Converge(f.deps).runConverge();
    return { ...f, sum };
  };

  /* Ember's own stranded shapes: both server forms Ember writes. */
  for (const server of ['socks=127.0.0.1:10808', '127.0.0.1:10810', 'socks=127.0.0.1:20862']) {
    const r = await run(emberShape(server));
    ok(r.state.released.length === 1 && r.state.released[0] === server &&
       r.sum.steps[0].changed === 1,
      'M2 Ember full shape released via restore of exact server: ' + server,
      JSON.stringify(r.state.released));
    const j = JSON.parse(fs.readFileSync(r.journalPath, 'utf8'));
    const e = j.entries.find((x) => x.step === 'system-proxy');
    ok(!!e && e.status === 'applied' && e.preState.server === server &&
       e.preState.override === EMBER_SYSTEM_PROXY_BYPASS && e.preState.script === '',
      'M2 journal pre-state carries the full shape: ' + server);
  }
  /* THE rescan scenario: v2rayN closed, its default proxy dead.
   * Same endpoint, foreign bypass (v2rayN writes its own) and/or
   * a PAC — never claimed, never disabled, no journal. */
  const foreign = [
    ['v2rayN default, foreign bypass',
      { enabled: true, server: 'socks=127.0.0.1:10808', port: 10808,
        override: 'localhost;127.*;<local>', script: '' }],
    ['v2rayN default, no bypass value',
      { enabled: true, server: 'socks=127.0.0.1:10808', port: 10808,
        override: null, script: null }],
    ['Ember endpoint+bypass but PAC set',
      { ...emberShape('socks=127.0.0.1:10808'),
        script: 'http://127.0.0.1:10809/pac' }],
    ['bypass near-miss (trailing entry)',
      { ...emberShape('socks=127.0.0.1:10808'),
        override: EMBER_SYSTEM_PROXY_BYPASS + ';example.com' }],
    ['localhost form Ember never writes',
      { ...emberShape('127.0.0.1:10808'), server: 'localhost:10808' }],
    ['per-protocol form Ember never writes',
      { ...emberShape('127.0.0.1:10808'),
        server: 'http=127.0.0.1:10808;https=127.0.0.1:10808' }],
    ['seam reports no bypass/PAC fields (old shape)',
      { enabled: true, server: 'socks=127.0.0.1:10808', port: 10808 }],
    ['HTTP API port 35281 is never claimed',
      emberShape('127.0.0.1:35281')],
    ['foreign port with Ember bypass',
      emberShape('socks=127.0.0.1:7890')],
  ];
  for (const [name, proxy] of foreign) {
    const r = await run(proxy);
    ok(r.state.released.length === 0 && !fs.existsSync(r.journalPath),
      'M2 foreign left exactly as found: ' + name,
      JSON.stringify(r.state.released));
  }
  /* Live listener: ours but not stranded. */
  {
    const r = await run(emberShape('socks=127.0.0.1:10808'), { listening: true });
    ok(r.state.released.length === 0, 'M2 Ember shape with live listener kept');
  }
  /* Helper still reports ours:true → failed release, journal pending. */
  {
    const r = await run(emberShape('socks=127.0.0.1:10808'),
      { release: async () => ({ ours: true }) });
    const j = JSON.parse(fs.readFileSync(r.journalPath, 'utf8'));
    const e = j.entries.find((x) => x.step === 'system-proxy');
    ok(r.sum.steps[0].changed === 0 && !!e && e.status === 'pending',
      'M2 restore reporting ours:true is a failed release (journal pending)');
  }
  /* Claim unit legs: script absent (null) is the no-PAC state. */
  ok(emberSystemProxyClaim({ ...emberShape('127.0.0.1:10810'), script: null },
    EMBER_KNOWN_SOCKS_PORTS, null).ours === true,
    'M2 absent AutoConfigURL (null) claims with exact bypass');
  /* Integration forwards the exact server to the seam. */
  {
    const { buildConvergeDeps } = require(path.join(hostDir, 'integration'));
    let got = null;
    const deps = buildConvergeDeps({ log: { log: () => {} },
      proxySeam: { readSystemProxy: async () => null,
        releaseSystemProxy: async (server) => { got = server; },
        isListening: async () => false } });
    await deps.releaseSystemProxy('socks=127.0.0.1:10808');
    ok(got === 'socks=127.0.0.1:10808',
      'M2 integration forwards the claimed server to the release seam');
  }
  /* Main seam: reads bypass+PAC, releases via helper restore,
   * never a bare ProxyEnable=0 reg write. */
  {
    const mainSrc = fs.readFileSync(path.join(electronDir, 'main.js'), 'utf8');
    const seam = mainSrc.slice(mainSrc.indexOf('const wininetProxySeam'),
      mainSrc.indexOf('/* R-36 test-control'));
    ok(seam.includes("_regQueryValue('ProxyOverride')") &&
       seam.includes("_regQueryValue('AutoConfigURL')"),
      'M2 main seam reads ProxyOverride + AutoConfigURL');
    ok(seam.includes("sysproxyRun('restore', { server: srv })") &&
       !seam.includes("'ProxyEnable', '/t', 'REG_DWORD', '/d', '0'"),
      'M2 main release restores the backup via the helper (no bare disable)');
  }

  /* ================= M3: 409 powered_off contract ================= */
  const { MozillaCoreApi, MozillaCoreProcess, MozillaCoreApiError } =
    require(path.join(hostDir, 'mozilla-arman-driver'));
  /* Go's exact 409 body (dashboard_api.go handleAppExit,
   * ExitApp == nil leg), served by a real HTTP server. */
  const go409 = JSON.stringify({ exiting: false, powered_off: true,
    error: 'the proxy is off, but this copy is not hosted by the tray or ' +
      'the desktop app; stop it where it runs (its terminal, or systemd)' });
  const goSrcDash = fs.readFileSync(path.join(electronDir, '..',
    'core/internal/service/dashboard_api.go'), 'utf8');
  ok(goSrcDash.includes('"powered_off": true') &&
     goSrcDash.includes('the proxy is off, but this copy is not hosted'),
    'M3 fixture matches the Go 409 source shape');
  const seen = [];
  const server = http.createServer((req, res) => {
    seen.push(req.method + ' ' + req.url);
    res.writeHead(409, { 'content-type': 'application/json' });
    res.end(go409);
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  try {
    const api = new MozillaCoreApi(
      { baseUri: 'http://127.0.0.1:' + server.address().port, token: 't' });
    let err = null;
    try { await api.exitCore(); } catch (e) { err = e; }
    ok(err instanceof MozillaCoreApiError && err.statusCode === 409,
      'M3 _json throws MozillaCoreApiError 409 for the Go body');
    ok(!!err && err.body && err.body.powered_off === true &&
       err.body.exiting === false,
      'M3 _json preserves powered_off/exiting fields on the error',
      err && JSON.stringify(err.body));
    ok(!!err && /the proxy is off/.test(err.message),
      'M3 error message still carries Go\'s error text');
    /* Adopted stop (no child) over the REAL api + REAL body:
     * powered_off is stopped, not a thrown failure. */
    const proc = new MozillaCoreProcess({ executable: 'x', dataDir: 'y' });
    let stopErr = null;
    try { await proc.stop(api); } catch (e) { stopErr = e; }
    ok(stopErr === null, 'M3 adopted stop treats real 409 powered_off as stopped',
      stopErr && String(stopErr.message || stopErr));
    ok(seen.filter((s) => s === 'POST /api/app/exit').length === 2,
      'M3 exit POST reached the core twice (direct + stop)');
  } finally {
    await new Promise((r) => server.close(r));
  }
  /* A 409 WITHOUT powered_off is still a refusal, thrown. */
  {
    const proc = new MozillaCoreProcess({ executable: 'x', dataDir: 'y' });
    const api = { exitCore: async () => {
      throw new MozillaCoreApiError(409, 'busy', { exiting: false }); } };
    let threw = false;
    try { await proc.stop(api); } catch { threw = true; }
    ok(threw, 'M3 409 without powered_off still throws');
  }

  /* ================= L4: adopted api-null stop ================= */
  {
    /* api null + kill seam proves none/killed -> stopped. */
    let seamArg = null;
    const proc = new MozillaCoreProcess({ executable: 'C:\\app\\core\\firefox-vpn-core.exe',
      dataDir: 'y', killAdoptedCore: async (exe) => { seamArg = exe; return true; } });
    let err = null;
    try { await proc.stop(null); } catch (e) { err = e; }
    ok(err === null && seamArg === 'C:\\app\\core\\firefox-vpn-core.exe',
      'L4 api-null stop uses exact-path kill seam and succeeds when proven clear',
      err && String(err.message || err));
    /* Seam cannot clear -> honest throw, never success. */
    const proc2 = new MozillaCoreProcess({ executable: 'x', dataDir: 'y',
      killAdoptedCore: async () => false });
    let threw = false;
    try { await proc2.stop(null); } catch { threw = true; }
    ok(threw, 'L4 api-null stop throws when adopted core cannot be proven stopped');
    /* No seam at all -> honest throw. */
    const proc3 = new MozillaCoreProcess({ executable: 'x', dataDir: 'y' });
    threw = false;
    try { await proc3.stop(null); } catch { threw = true; }
    ok(threw, 'L4 api-null stop without kill seam throws (no silent success)');
    /* Main: retry locate + cached-api fallback + honest log/throw. */
    const mainSrc = fs.readFileSync(path.join(electronDir, 'main.js'), 'utf8');
    const stopFn = mainSrc.slice(mainSrc.indexOf('async function mozillaStopDriverCore'),
      mainSrc.indexOf('/* BUILD 2060: the tailer'));
    ok(stopFn.includes('attempt < 3') && stopFn.includes('cachedApi') &&
       stopFn.includes('mozilla stop FAILED'),
      'L4 main stop retries locate, falls back to cached api, logs failure');
    /* REPAIR 2094 (L2): the seam logic moved to reap.js
     * createKillAdoptedCore (enumeration honesty + death
     * verification, driven real-shape in repair2094-laneB);
     * main wires it over the process seam. */
    ok(mainSrc.includes('killAdoptedCore: createKillAdoptedCore({') &&
       mainSrc.includes('killProcess: (pid, image) => processSeam.killProcess(pid, image)'),
      'L4 main wires exact-image-path kill seam (PID-reuse re-verified)');
  }

  /* ================= L1: JS disk scrub forms ================= */
  const { scrubChildLineForDisk } = require(path.join(hostDir, 'host-log'));
  const leaks = [
    ['JSON password', '{"password":"hunter2secret","user":"bob"}', 'hunter2secret'],
    ['JSON privateKey', '{"privateKey":"abc123keymaterial"}', 'abc123keymaterial'],
    ['JSON token', '{"token":"tokvalue123","ok":true}', 'tokvalue123'],
    ['UNC server/share', 'open \\\\fileserver\\secretshare\\doc.txt failed', 'fileserver'],
    ['UNC share', 'open \\\\fileserver\\secretshare\\doc.txt failed', 'secretshare'],
    ['spaced profile surname', 'C:\\Users\\Jane Doe\\AppData\\x.log', 'Doe'],
    ['spaced profile first name', 'C:\\Users\\Jane Doe\\AppData\\x.log', 'Jane'],
    ['dial host', 'dial myserver failed', 'myserver'],
    ['dial host:port', 'dial myserver:443 failed', 'myserver'],
    ['token space value', 'token abc123shortvalue', 'abc123shortvalue'],
    ['exit host', 'exit myserver', 'myserver'],
    ['exit: host', 'exit: myserver', 'myserver'],
    ['JSON escaped-quote value', JSON.stringify({ password: 'a"bsecretvalue' }), 'bsecretvalue'],
    ['UNC spaced share', 'open \\\\fileserver\\my secret share\\doc.txt failed', 'secret'],
  ];
  for (const [name, line, secret] of leaks) {
    const out = scrubChildLineForDisk(line);
    ok(!out.includes(secret), 'L1 disk scrub hides ' + name, out);
  }
  const prose = [
    'exit code 1',
    'the token expires soon',
    'normal diagnostic line port:10808 pid:1234',
  ];
  for (const line of prose) {
    ok(scrubChildLineForDisk(line) === line,
      'L1 disk scrub keeps prose: ' + line, scrubChildLineForDisk(line));
  }

  console.log('--- repair2093-host: ' + count + ' checks, ' + fails + ' failures');
  process.exit(fails ? 1 : 0);
}
main().catch((e) => { console.error('SUITE ERROR', e); process.exit(1); });
