'use strict';
/* REPAIR 2094 (rescan 2093 L1 + L2, lane B) — converge trim
 * fake-applied + custom SOCKS port proxyNotePort wiring;
 * kill-seam empty-enumeration honesty + cachedApi rotated
 * token fallback to kill + death verification after
 * terminate.
 * Fixtures are REAL shapes: reg.exe query output (CRLF,
 * four-space columns, value verbatim), the Go helper's
 * read-back JSON ({enabled,server,ours,taken,takenBy} —
 * core/cmd/ember-sysproxy), Go's 401 guard body
 * (dashboard.go: StatusUnauthorized "login required")
 * served over real local HTTP through the driver's real
 * _json, and the Toolhelp32 snapshot through the validating
 * fake-koffi with an OpenProcess-refused core row. */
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
const tmpJournal = () => path.join(
  fs.mkdtempSync(path.join(os.tmpdir(), 'ember2094b-')), 'converge-journal.json');

async function main() {
  const { Converge, EMBER_KNOWN_SOCKS_PORTS, EMBER_SYSTEM_PROXY_BYPASS,
    emberSystemProxyClaim, parseRegQueryValue, configuredSocksNotePort } =
    require(path.join(hostDir, 'converge'));
  const { buildConvergeDeps } = require(path.join(hostDir, 'integration'));
  const { createProcessSeam, createKillAdoptedCore } = require(path.join(hostDir, 'reap'));
  const { MozillaCoreApi, MozillaCoreProcess } =
    require(path.join(hostDir, 'mozilla-arman-driver'));

  /* ================= L1a: reg.exe exact value, no trim ================= */
  const regOut = (name, type, value) =>
    '\r\nHKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings\r\n' +
    '    ' + name + '    ' + type + '    ' + value + '\r\n\r\n';
  ok(parseRegQueryValue(regOut('ProxyOverride', 'REG_SZ', EMBER_SYSTEM_PROXY_BYPASS),
    'ProxyOverride') === EMBER_SYSTEM_PROXY_BYPASS,
    'L1 exact ProxyOverride parses byte-identical');
  ok(parseRegQueryValue(regOut('ProxyOverride', 'REG_SZ', EMBER_SYSTEM_PROXY_BYPASS + ' '),
    'ProxyOverride') === EMBER_SYSTEM_PROXY_BYPASS + ' ',
    'L1 trailing space in ProxyOverride is PRESERVED (no trim)');
  ok(parseRegQueryValue(regOut('ProxyServer', 'REG_SZ', 'socks=127.0.0.1:10808 '),
    'ProxyServer') === 'socks=127.0.0.1:10808 ',
    'L1 trailing space in ProxyServer is preserved');
  ok(parseRegQueryValue(regOut('ProxyEnable', 'REG_DWORD', '0x1'), 'ProxyEnable') === '0x1',
    'L1 ProxyEnable DWORD parses');
  ok(parseRegQueryValue(regOut('AutoConfigURL', 'REG_SZ', ''), 'AutoConfigURL') === '',
    'L1 empty AutoConfigURL is the empty string (no PAC), not absent');
  ok(parseRegQueryValue(regOut('ProxyServer', 'REG_SZ', 'socks=127.0.0.1:10808'),
    'ProxyOverride') === null,
    'L1 absent value parses null');
  /* The rescan scenario end to end at claim level: JS must
   * agree with Go isOurs — trailing space = NOT ours. */
  const shape = (over) => ({ enabled: true, server: 'socks=127.0.0.1:10808',
    port: 10808, override: EMBER_SYSTEM_PROXY_BYPASS, script: '', ...over });
  ok(emberSystemProxyClaim(shape({}), EMBER_KNOWN_SOCKS_PORTS, null).ours === true,
    'L1 exact full shape still claims');
  ok(emberSystemProxyClaim(shape({ override: EMBER_SYSTEM_PROXY_BYPASS + ' ' }),
    EMBER_KNOWN_SOCKS_PORTS, null).ours === false,
    'L1 trailing-space bypass does NOT claim (JS == Go isOurs)');
  ok(emberSystemProxyClaim(shape({ server: 'socks=127.0.0.1:10808 ' }),
    EMBER_KNOWN_SOCKS_PORTS, null).ours === false,
    'L1 trailing-space server does NOT claim');

  const runConverge = async (proxy, opts) => {
    opts = opts || {};
    const journalPath = tmpJournal();
    const state = { released: [], logs: [] };
    const deps = { log: { log: (l) => state.logs.push(l) }, journalPath,
      knownSocksPorts: EMBER_KNOWN_SOCKS_PORTS,
      readSystemProxy: async () => proxy,
      proxyNotePort: async () => (opts.notePort != null ? opts.notePort : null),
      releaseSystemProxy: opts.release || (async (server) => {
        state.released.push(server);
        return { enabled: false, server: '', ours: false, taken: true, takenBy: '' };
      }),
      isListening: async () => false };
    const sum = await new Converge(deps).runConverge();
    return { state, sum, journalPath };
  };
  {
    const r = await runConverge(shape({ override: EMBER_SYSTEM_PROXY_BYPASS + ' ' }));
    ok(r.state.released.length === 0 && !fs.existsSync(r.journalPath),
      'L1 converge leaves trailing-space proxy exactly as found (no fake applied)');
  }
  /* Helper read-back no-op: ours:false but claimed server
   * still enabled (Go restore disagreed silently). */
  {
    const r = await runConverge(shape({}), { release: async (server) =>
      ({ enabled: true, server, ours: false, taken: true, takenBy: server }) });
    const j = JSON.parse(fs.readFileSync(r.journalPath, 'utf8'));
    const e = j.entries.find((x) => x.step === 'system-proxy');
    ok(r.sum.steps[0].changed === 0 && !!e && e.status === 'pending' &&
       r.state.logs.some((l) => /FAILED/.test(l) && /no-op/.test(l)),
      'L1 helper no-op read-back is a FAILED release (journal pending, never applied)',
      JSON.stringify(r.state.logs));
  }
  /* Backup restored to a foreign proxy: applied. */
  {
    const r = await runConverge(shape({}), { release: async () =>
      ({ enabled: true, server: 'proxy.corp.example:8080', ours: false,
         taken: true, takenBy: 'proxy.corp.example:8080' }) });
    const j = JSON.parse(fs.readFileSync(r.journalPath, 'utf8'));
    const e = j.entries.find((x) => x.step === 'system-proxy');
    ok(r.sum.steps[0].changed === 1 && !!e && e.status === 'applied',
      'L1 backup restored to foreign proxy settles applied');
  }

  /* ================= L1b: custom SOCKS port note wiring ================= */
  ok(configuredSocksNotePort({ socksPort: 7890 }) === 7890,
    'L1 configured custom socksPort is the note port');
  ok(configuredSocksNotePort({ socksPort: '7890' }) === 7890,
    'L1 string socksPort from import/restore still notes');
  ok(configuredSocksNotePort({ socksPort: 35281 }) === null,
    'L1 HTTP API port 35281 never notes (M4)');
  ok(configuredSocksNotePort({ socksPort: 10960 }) === null,
    'L1 ping-slot range never notes');
  ok(configuredSocksNotePort({ socksPort: 80 }) === null &&
     configuredSocksNotePort({}) === null &&
     configuredSocksNotePort(null) === null,
    'L1 invalid/absent socksPort notes nothing (fixed block only)');
  {
    /* Full production wiring shape: buildConvergeDeps over a
     * proxySeam carrying proxyNotePort (main.js supplies it
     * from settings.socksPort). */
    const journalPath = tmpJournal();
    const released = [];
    const deps = buildConvergeDeps({ log: { log: () => {} }, journalPath,
      proxySeam: {
        readSystemProxy: async () => shape({ server: 'socks=127.0.0.1:7890', port: 7890 }),
        releaseSystemProxy: async (server) => { released.push(server);
          return { enabled: false, server: '', ours: false, taken: true, takenBy: '' }; },
        isListening: async () => false,
        proxyNotePort: () => configuredSocksNotePort({ socksPort: 7890 }),
      } });
    ok(typeof deps.proxyNotePort === 'function' && deps.proxyNotePort() === 7890,
      'L1 integration forwards proxyNotePort from the seam');
    const sum = await new Converge(deps).runConverge();
    ok(released.length === 1 && released[0] === 'socks=127.0.0.1:7890' &&
       sum.steps[0].changed === 1,
      'L1 stranded custom-port proxy is claimed and restored at launch',
      JSON.stringify(released));
    /* Same proxy, no configured note: foreign, untouched. */
    const r2 = await runConverge(shape({ server: 'socks=127.0.0.1:7890', port: 7890 }));
    ok(r2.state.released.length === 0,
      'L1 custom port without the configured note is not claimed');
  }
  {
    const mainSrc = fs.readFileSync(path.join(electronDir, 'main.js'), 'utf8');
    ok(mainSrc.includes('proxyNotePort()') &&
       mainSrc.includes('configuredSocksNotePort((loadState() || {}).settings)'),
      'L1 main seam supplies proxyNotePort from settings.socksPort');
    const regFn = mainSrc.slice(mainSrc.indexOf('function _regQueryValue'),
      mainSrc.indexOf('const wininetProxySeam'));
    ok(regFn.includes('parseRegQueryValue(stdout, name)') && !regFn.includes('.trim()'),
      'L1 main registry read uses the exact parser (no trim)');
  }

  /* ================= L2a: enumeration honesty (reap) ================= */
  {
    /* koffi load failure: listProcesses REJECTS, never []. */
    const seam = createProcessSeam({ platform: 'win32', log: () => {},
      koffi: { load: () => { throw new Error('koffi native missing'); } } });
    let err = null;
    try { await seam.listProcesses(); } catch (e) { err = e; }
    ok(!!err && /process enumeration failed/.test(err.message),
      'L2 koffi failure rejects enumeration (never an empty clear)',
      err && err.message);
  }
  {
    /* Toolhelp32 through fake-koffi: an OpenProcess-refused
     * core row stays listed as a same-basename suspect. */
    const { createFakeKoffi } = require(path.join(__dirname, 'fake-koffi.cjs'));
    const fake = createFakeKoffi();
    fake.__fake.state.snapshot = [
      { pid: 111, image: 'C:\\ember\\xray.exe' },
      { pid: 333, image: 'C:\\ember\\core\\firefox-vpn-core.exe' },
      { pid: 444, image: 'C:\\Windows\\System32\\svchost.exe' },
    ];
    const wrapped = { ...fake, load: (dll) => {
      const lib = fake.load(dll);
      return { func: (sig) => {
        const fn = lib.func(sig);
        if (/OpenProcess\(/.test(sig)) {
          return (access, inherit, pid) => (pid === 333 || pid === 444)
            ? null : fn(access, inherit, pid);
        }
        return fn;
      } };
    } };
    const seam = createProcessSeam({ platform: 'win32', koffi: wrapped, log: () => {} });
    const list = await seam.listProcesses();
    const core = list.find((p) => p.pid === 333);
    ok(!!core && core.image === null && core.exeName === 'firefox-vpn-core.exe',
      'L2 OpenProcess-refused core stays listed as suspect (image null + basename)',
      JSON.stringify(list));
    const xray = list.find((p) => p.pid === 111);
    ok(!!xray && xray.image === 'C:\\ember\\xray.exe' && xray.exeName === 'xray.exe',
      'L2 readable rows carry image + basename');
    /* Kill-adopted over that seam: suspect cannot be opened,
     * so clear can NEVER be proven — false, not fake-true.
     * The invisible svchost (different basename) is not the
     * blocker; the core suspect is. */
    const kill = createKillAdoptedCore({ listProcesses: () => seam.listProcesses(),
      killProcess: (pid, image) => seam.killProcess(pid, image),
      enableDebugPrivilege: async () => true, log: () => {},
      sleep: async () => {}, verifyTimeoutMs: 0 });
    ok(await kill('C:\\ember\\core\\firefox-vpn-core.exe') === false,
      'L2 unreadable same-basename core blocks a proven clear (false)');
    ok(fake.__fake.faults.length === 0,
      'L2 fake-koffi drive recorded zero native faults',
      fake.__fake.faults.join(' | '));
  }

  /* ================= L2b: killAdoptedCore proof shapes ================= */
  const EXE = 'C:\\ember\\core\\firefox-vpn-core.exe';
  {
    /* Enumeration throws -> propagates, never clear. */
    const kill = createKillAdoptedCore({
      listProcesses: async () => { throw new Error('process enumeration failed: snapshot'); },
      killProcess: async () => true, log: () => {} });
    let err = null;
    try { await kill(EXE); } catch (e) { err = e; }
    ok(!!err && /enumeration failed/.test(err.message),
      'L2 enumeration failure propagates from kill seam (no fake clear)');
  }
  {
    /* Proven empty + invisible foreign basename -> true.
     * SeDebugPrivilege BEFORE first enumeration. */
    const order = [];
    const kill = createKillAdoptedCore({
      enableDebugPrivilege: async () => { order.push('priv'); return true; },
      listProcesses: async () => { order.push('list');
        return [{ pid: 444, image: null, exeName: 'svchost.exe' },
                { pid: 555, image: 'C:\\other\\thing.exe', exeName: 'thing.exe' }]; },
      killProcess: async () => { order.push('kill'); return true; },
      log: () => {} });
    ok(await kill(EXE) === true && order[0] === 'priv' && !order.includes('kill'),
      'L2 proven-empty (foreign invisible only) clears; privilege before enumeration',
      JSON.stringify(order));
  }
  {
    /* Terminate claims success but process still listed:
     * death NOT verified -> false. */
    let lists = 0;
    const kill = createKillAdoptedCore({
      listProcesses: async () => { lists++;
        return [{ pid: 333, image: EXE, exeName: 'firefox-vpn-core.exe' }]; },
      killProcess: async () => true, log: () => {},
      sleep: async () => {}, verifyTimeoutMs: 250 });
    ok(await kill(EXE) === false && lists >= 2,
      'L2 terminate-without-death is false (re-enumeration decides)');
  }
  {
    /* Dies by the verification poll -> true. */
    let procs = [{ pid: 333, image: EXE, exeName: 'firefox-vpn-core.exe' }];
    const kill = createKillAdoptedCore({
      listProcesses: async () => procs.slice(),
      killProcess: async (pid) => { procs = procs.filter((p) => p.pid !== pid); return true; },
      log: () => {}, sleep: async () => {}, verifyTimeoutMs: 1000 });
    ok(await kill(EXE) === true,
      'L2 killed exact core verified gone clears');
  }
  {
    /* Suspect resolves readable-as-foreign after the
     * expected-image kill attempt -> true, and the attempt
     * carried the exact expected image (seam re-verifies). */
    let first = true;
    const attempts = [];
    const kill = createKillAdoptedCore({
      listProcesses: async () => {
        if (first) { first = false;
          return [{ pid: 333, image: null, exeName: 'firefox-vpn-core.exe' }]; }
        return [{ pid: 333, image: 'C:\\other\\firefox-vpn-core.exe',
                  exeName: 'firefox-vpn-core.exe' }];
      },
      killProcess: async (pid, image) => { attempts.push([pid, image]); return false; },
      log: () => {}, sleep: async () => {}, verifyTimeoutMs: 1000 });
    ok(await kill(EXE) === true && attempts.length >= 1 && attempts[0][1] === EXE,
      'L2 suspect proven foreign clears; kill attempt carried exact expected image');
  }
  {
    /* Verification enumeration fails after terminate -> false. */
    let first = true;
    const kill = createKillAdoptedCore({
      listProcesses: async () => {
        if (first) { first = false;
          return [{ pid: 333, image: EXE, exeName: 'firefox-vpn-core.exe' }]; }
        throw new Error('process enumeration failed: snapshot');
      },
      killProcess: async () => true, log: () => {},
      sleep: async () => {}, verifyTimeoutMs: 1000 });
    ok(await kill(EXE) === false,
      'L2 failed death-verification enumeration is false, never clear');
  }

  /* ================= L2c: converge orphans honesty ================= */
  {
    /* Terminate-but-still-listed orphan: occupied, no change. */
    const logs = [];
    const conv = new Converge({ log: { log: (l) => logs.push(l) },
      journalPath: tmpJournal(), sleep: async () => {},
      listProcesses: async () => [{ pid: 111, image: 'C:\\app\\xray\\xray.exe', exeName: 'xray.exe' }],
      enginePaths: ['C:\\app\\xray\\xray.exe'], ownedPids: async () => new Set(),
      enableDebugPrivilege: async () => true,
      killProcess: async () => true });
    const sum = await conv.runConverge();
    ok(sum.steps[1].changed === 0 && sum.occupied.length === 1 &&
       sum.occupied[0].pid === 111 &&
       logs.some((l) => /still listed after termination/.test(l)),
      'L2 converge counts no kill without verified death (occupied evidence)',
      JSON.stringify(logs));
  }
  {
    /* Unreadable same-basename suspect: occupied, never
     * killed on a basename. */
    const logs = [];
    const killed = [];
    const conv = new Converge({ log: { log: (l) => logs.push(l) },
      journalPath: tmpJournal(), sleep: async () => {},
      listProcesses: async () => [{ pid: 222, image: null, exeName: 'xray.exe' }],
      enginePaths: ['C:\\app\\xray\\xray.exe'], ownedPids: async () => new Set(),
      enableDebugPrivilege: async () => true,
      killProcess: async (pid) => { killed.push(pid); return true; } });
    const sum = await conv.runConverge();
    ok(killed.length === 0 && sum.occupied.length === 1 && sum.occupied[0].pid === 222 &&
       logs.some((l) => /could NOT be read/.test(l)),
      'L2 converge names unreadable engine suspect occupied, never basename-kills',
      JSON.stringify(logs));
  }
  {
    /* Enumeration failure fails the orphans step loudly and
     * the chain continues (lantern step still runs). */
    const logs = [];
    const conv = new Converge({ log: { log: (l) => logs.push(l) },
      journalPath: tmpJournal(),
      listProcesses: async () => { throw new Error('process enumeration failed: snapshot'); },
      enginePaths: ['C:\\app\\xray\\xray.exe'], ownedPids: async () => new Set(),
      enableDebugPrivilege: async () => true,
      killProcess: async () => true,
      lanternState: async () => ({ running: false, pid: 0 }) });
    const sum = await conv.runConverge();
    ok(!!sum.steps[1].error && /enumeration failed/.test(sum.steps[1].error) &&
       logs.some((l) => /converge lantern:/.test(l)),
      'L2 converge enumeration failure is a named step failure, chain continues',
      JSON.stringify(sum.steps));
  }

  /* ================= L2d: cachedApi rotated token -> kill ================= */
  {
    const goSrc = fs.readFileSync(path.join(electronDir, '..',
      'core/internal/service/dashboard.go'), 'utf8');
    ok(goSrc.includes('writeError(w, http.StatusUnauthorized, "login required")'),
      'L2 fixture matches Go guard 401 shape (login required)');
    const server = http.createServer((req, res) => {
      res.writeHead(401, { 'content-type': 'application/json' });
      res.end(JSON.stringify({ error: 'login required' }));
    });
    await new Promise((r) => server.listen(0, '127.0.0.1', r));
    try {
      const api = new MozillaCoreApi(
        { baseUri: 'http://127.0.0.1:' + server.address().port, token: 'stale-rotated' });
      let seamArg = null;
      const proc = new MozillaCoreProcess({ executable: EXE, dataDir: 'y',
        killAdoptedCore: async (exe) => { seamArg = exe; return true; } });
      let err = null;
      try { await proc.stop(api); } catch (e) { err = e; }
      ok(err === null && seamArg === EXE,
        'L2 adopted stop on real 401 falls back to kill seam and clears',
        err && String(err.message || err));
      const proc2 = new MozillaCoreProcess({ executable: EXE, dataDir: 'y',
        killAdoptedCore: async () => false });
      let threw = false;
      try { await proc2.stop(api); } catch { threw = true; }
      ok(threw, 'L2 401 + kill seam cannot clear still throws honestly');
      const proc3 = new MozillaCoreProcess({ executable: EXE, dataDir: 'y' });
      threw = false;
      try { await proc3.stop(api); } catch { threw = true; }
      ok(threw, 'L2 401 without kill seam throws (no silent success)');
    } finally {
      await new Promise((r) => server.close(r));
    }
    /* A non-auth refusal does NOT fall back to kill. */
    let killCalls = 0;
    const proc4 = new MozillaCoreProcess({ executable: EXE, dataDir: 'y',
      killAdoptedCore: async () => { killCalls++; return true; } });
    const { MozillaCoreApiError } = require(path.join(hostDir, 'mozilla-arman-driver'));
    let threw = false;
    try {
      await proc4.stop({ exitCore: async () => {
        throw new MozillaCoreApiError(500, 'boom', { error: 'boom' }); } });
    } catch { threw = true; }
    ok(threw && killCalls === 0,
      'L2 non-401 refusal throws without kill fallback');
  }

  console.log('--- repair2094-laneB: ' + count + ' checks, ' + fails + ' failures');
  process.exit(fails ? 1 : 0);
}
main().catch((e) => { console.error('SUITE ERROR', e); process.exit(1); });
