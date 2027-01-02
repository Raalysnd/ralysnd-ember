'use strict';
/* REPAIR 2091 lane A (Electron/host/renderer) regression locks:
 * rescan-windows-2090 High 1, Medium 1-9 + 18 (Electron parts),
 * Electron Lows. Behavioural where a stub can reach; source pins
 * for main.js/renderer shapes that need a window. */
const fs = require('fs');
const os = require('os');
const path = require('path');

let pass = 0, fail = 0;
function check(name, cond, extra) {
  if (cond) { pass++; console.log('  ok   ' + name); }
  else { fail++; console.log('  FAIL ' + name + (extra ? ' :: ' + extra : '')); }
}
const electronDir = path.join(__dirname, '..');
const hostDir = path.join(electronDir, 'host');
const read = (p) => fs.readFileSync(path.join(electronDir, p), 'utf8').replace(/\r\n/g, '\n');
const mainSrc = read('main.js');
const appSrc = read('renderer/app.js');

function extractFn(src, name) {
  const start = src.indexOf('function ' + name + '(');
  if (start < 0) throw new Error(name + ' not found');
  let depth = 0, i = src.indexOf('{', start);
  for (; i < src.length; i++) {
    if (src[i] === '{') depth++;
    else if (src[i] === '}' && --depth === 0) return src.slice(start, i + 1);
  }
  throw new Error('unbalanced ' + name);
}

async function main() {
  /* High 1 + test-env Lows: packaged guards. */
  check('H1 shoot is dev-only (isPackaged guard)',
    /const SHOOT = !app\.isPackaged &&/.test(mainSrc));
  check('Low NO_SYSTEM is dev-only', /const NO_SYSTEM = !app\.isPackaged &&/.test(mainSrc));
  check('Low EMBER2050_TEST withheld packaged unless ALLOW_PACKAGED + marker file [2095]',
    /EMBER2050_TEST_ALLOW_PACKAGED === '1' &&/.test(mainSrc) && mainSrc.includes('ember-test-control.allow'));
  check('H1 renderer lock still gates on meta.shoot (now dev-only)',
    /if \(meta\.shoot\) \{ appLocked = false; return; \}/.test(appSrc));

  /* Medium 1: SSRF hop classification (extracted verbatim). */
  const ssrf = {};
  new Function('exports',
    extractFn(mainSrc, 'fetchTextHostClass') + '\n' +
    extractFn(mainSrc, 'fetchTextHopRefusal') + '\n' +
    'exports.cls = fetchTextHostClass; exports.refusal = fetchTextHopRefusal;')(ssrf);
  check('M1 private/LAN/metadata hosts classified private',
    ['192.168.1.1', '10.0.0.5', '172.16.0.9', '169.254.169.254', '100.64.1.1',
     'metadata.google.internal', 'myserver', 'nas.local', 'fe80::1', 'fd00::1',
     '::ffff:192.168.0.1'].every((h) => ssrf.cls(h) === 'private'));
  check('M1 loopback + public classified',
    ssrf.cls('127.0.0.1') === 'loopback' && ssrf.cls('::1') === 'loopback' &&
    ssrf.cls('sub.example.com') === 'public' && ssrf.cls('8.8.8.8') === 'public');
  check('M1 public->loopback redirect refused, own metrics allowed',
    !!ssrf.refusal(new URL('http://127.0.0.1:49202/connections'), 'public') &&
    ssrf.refusal(new URL('http://127.0.0.1:49202/connections'), 'loopback') === null &&
    !!ssrf.refusal(new URL('http://127.0.0.1:8080/admin'), 'loopback') &&
    !!ssrf.refusal(new URL('http://192.168.1.1/sub'), 'public'));
  check('M1 redirect hop re-validated in fetchTextNet',
    /fetchTextHopRefusal\(next, originalClass, originalOrigin\)/.test(mainSrc) &&
    /https to http redirect downgrade/.test(mainSrc));
  /* Round 2: mapped/compatible/NAT64/6to4 embedded IPv4 in
   * the hex spelling WHATWG URL actually yields, plus loose
   * IPv4 spellings classified without the URL parser. */
  const urlCls = (u) => ssrf.cls(new URL(u).hostname);
  check('M1r2 mapped/compatible/NAT64 hex forms classify by embedded IPv4',
    urlCls('http://[::ffff:7f00:1]/') === 'loopback' &&
    urlCls('http://[::ffff:a9fe:a9fe]/') === 'private' &&
    urlCls('http://[::7f00:1]/') === 'loopback' &&
    urlCls('http://[64:ff9b::a9fe:a9fe]/') === 'private' &&
    urlCls('http://[64:ff9b:1:a9fe:a9:fe00::]/') === 'private' &&
    urlCls('http://[2002:7f00:1::]/') === 'loopback' &&
    urlCls('http://[::ffff:808:808]/') === 'public' &&
    urlCls('http://[64:ff9b::808:808]/') === 'public' &&
    urlCls('http://[2606:4700:4700::1111]/') === 'public');
  check('M1r2 mapped loopback/metadata refused as redirect and first hop',
    !!ssrf.refusal(new URL('http://[::ffff:7f00:1]:49202/connections'), 'public') &&
    !!ssrf.refusal(new URL('http://[::ffff:a9fe:a9fe]/latest/meta-data/'), 'private') &&
    !!ssrf.refusal(new URL('http://[64:ff9b::a9fe:a9fe]/'), 'public'));
  check('M1r2 loose IPv4 spellings classify (hex/decimal/octal/short)',
    ssrf.cls('0x7f000001') === 'loopback' && ssrf.cls('2130706433') === 'loopback' &&
    ssrf.cls('0177.0.0.1') === 'loopback' && ssrf.cls('127.1') === 'loopback' &&
    ssrf.cls('0xa9fea9fe') === 'private' && ssrf.cls('999.1.1.1') === 'private' &&
    ssrf.cls('123.example.com') === 'public');

  /* Medium 2: proc/start arg confinement. */
  const { ProcManager } = require(path.join(hostDir, 'proc-manager'));
  const pm = new ProcManager({
    log: { log: () => {} },
    appDataDir: () => 'C:\\App\\user-data',
    lanternDataDir: () => 'C:\\ProgramData\\Lantern',
  });
  const validate = (key, args) => {
    try {
      pm._validateSpec({}, args, { key, exePath: 'C:\\App\\core\\x.exe' });
      return true;
    } catch { return false; }
  };
  check('M2 mozillaCore -data-dir under app data allowed',
    validate('mozillaCore', ['-app', '-data-dir', 'C:\\App\\user-data']));
  check('M2 mozillaCore -data-dir elsewhere refused (incl. .. escape)',
    !validate('mozillaCore', ['-app', '-data-dir', 'C:\\evil']) &&
    !validate('mozillaCore', ['-app', '-data-dir', 'C:\\App\\user-data\\..\\evil']));
  check('M2 lanternd exact bundled path allowed',
    validate('lanternd', ['run', '--data-path', 'C:\\ProgramData\\Lantern',
      '--log-path', 'C:\\ProgramData\\Lantern\\logs']));
  check('M2 lanternd any-*/lantern refused',
    !validate('lanternd', ['run', '--data-path', 'C:\\evil\\lantern',
      '--log-path', 'C:\\evil\\lantern\\logs']));

  /* Medium 3: PID-reuse image forwarded + long-path buffer. */
  const { buildConvergeDeps } = require(path.join(hostDir, 'integration'));
  let killedWith = null;
  const deps = buildConvergeDeps({
    log: { log: () => {} },
    processSeam: {
      listProcesses: async () => [],
      enableDebugPrivilege: async () => true,
      killProcess: async (pid, image) => { killedWith = [pid, image]; return true; },
    },
  });
  await deps.killProcess(4242, 'C:\\App\\xray\\xray.exe');
  check('M3 converge kill forwards the enumerated image',
    JSON.stringify(killedWith) === JSON.stringify([4242, 'C:\\App\\xray\\xray.exe']));
  const reapSrc = read('host/reap.js');
  check('M3 image buffer grows past 129 chars (1024 -> reported, cap 32768)',
    /let chars = 1024/.test(reapSrc) && /size\[0\] > 32768/.test(reapSrc) &&
    !/const size = \[130\]/.test(reapSrc));

  /* Medium 4 + 8: Mozilla stop escalation + stderr cap. */
  const { MozillaCoreProcess } = require(path.join(hostDir, 'mozilla-arman-driver'));
  const core = new MozillaCoreProcess({ executable: 'core.exe', dataDir: '/tmp' });
  const fakeChild = {
    pid: 777, exitCode: null, signalCode: null,
    stdin: { end: (cb) => cb && cb() },
    kill(sig) { if (sig === 'SIGKILL') this.exitCode = 1; },
  };
  core._process = fakeChild;
  core._running = true;
  await core.stop(null); // polite + SIGTERM ignored, SIGKILL lands (~5 s)
  check('M4 stop escalates to SIGKILL, never orphans silently',
    fakeChild.exitCode === 1 && core._process === null && core._running === false);
  const mozSrc = read('host/mozilla-arman-driver.js');
  check('M8 stderr pending capped + offset scan (no O(n^2) re-slice)',
    /STDERR_PENDING_CAP = 64 \* 1024/.test(mozSrc) &&
    /indexOf\('\\n', start\)/.test(mozSrc) &&
    /did not stop — it is still running/.test(mozSrc));

  /* Medium 5 + 18: TUN ownership on every stop path + sync stop. */
  const { TunManager } = require(path.join(hostDir, 'tun-manager'));
  const mkTun = (startResult) => {
    const calls = [];
    const tm = new TunManager({
      proc: { addLineHook: () => {} }, log: { log: () => {} }, emit: () => {},
      tunService: {
        /* REPAIR 2092 (A-M1): present + Ember-owned, so the
         * demand-start ownership gate passes to startService. */
        query: async () => ({ absent: false, state: 1 }),
        isEmberOwnedService: async () => true,
        startService: async () => startResult,
        stopService: async () => { calls.push('stop'); return { stopped: true }; },
        stopServiceSync: () => { calls.push('stopSync'); return { stopped: true }; },
      },
    });
    return { tm, calls };
  };
  {
    const { tm, calls } = mkTun({ started: false, alreadyRunning: true, absent: false });
    await tm.serviceStart();
    const r = await tm.serviceStop();
    const r2 = tm.serviceStopSync();
    check('M5/2109 pre-existing Ember-owned TUN service is adopted and stopped once',
      r.ok === true && r2.skipped === 'not-ours' && calls.join() === 'stop');
  }
  {
    const { tm, calls } = mkTun({ started: true, absent: false });
    await tm.serviceStart();
    await tm.serviceStop();
    check('M5 host-started TUN service is stopped', calls.join() === 'stop');
  }
  {
    const { tm, calls } = mkTun({ started: true, absent: false });
    await tm.serviceStart();
    const r = tm.serviceStopSync();
    check('M18 sync settle stop reaches an owned service',
      r.ok === true && calls.join() === 'stopSync');
  }
  const { QuitSettle } = require(path.join(hostDir, 'quit-settle'));
  {
    const order = [];
    const qs = new QuitSettle({
      proc: { killAllSync: () => order.push('killAllSync') },
      tun: { serviceStopSync: () => order.push('tunStopSync') },
      log: { log: () => {} },
    });
    qs.syncSettle();
    check('M18 quit sync settle stops TUN service',
      order.join('>') === 'killAllSync>tunStopSync', order.join('>'));
  }
  {
    /* Round 2 Low: sync order mirrors async — TUN stop
     * BEFORE kill-switch disarm and proxy restore. */
    const order = [];
    const qs = new QuitSettle({
      proc: { killAllSync: () => order.push('killAllSync') },
      tun: { serviceStopSync: () => order.push('tunStopSync') },
      killswitch: { disarmSync: () => order.push('disarmSync') },
      sysproxy: { restoreSync: () => order.push('restoreSync') },
      log: { log: () => {} },
    });
    qs.syncSettle();
    check('Lowr2 sync settle: TUN stop before disarm/restore',
      order.join('>') === 'killAllSync>tunStopSync>disarmSync>restoreSync',
      order.join('>'));
  }
  const { createWinService } = require(path.join(hostDir, 'win-service'));
  {
    const ws = createWinService({ runSync: () => ({ code: 1062 }) });
    check('M18 win-service sync stop: 1062 = already stopped',
      ws.stopServiceSync('FirefoxVPNTun', 1000).stopped === true);
  }

  /* Medium 6: disk scrub fail-closed. */
  const { scrubChildLineForDisk } = require(path.join(hostDir, 'host-log'));
  const scrubbed = scrubChildLineForDisk(
    'dial [2001:db8::1]:443 from C:\\Users\\rayan\\app user@example.com ' +
    'tcp:myserver:443 -> nasbox:8080 token=Ab3dEf6hIjKlMnOpQrStUv ' +
    'bearer abcdef123456 fe80::1%eth0 plain words stay');
  check('M6 IPv6/user-path/email/single-label/short-token scrubbed',
    !/2001:db8|rayan|example\.com|myserver|nasbox|Ab3dEf6h|abcdef123456|fe80/.test(scrubbed) &&
    scrubbed.includes('plain words stay'), scrubbed);
  check('M6 diagnostics labels survive (port:/code:)',
    scrubChildLineForDisk('port:10808 code:0').includes('port:10808'));
  check('M6r2 numeric-only full-form IPv6 scrubbed, time/port survive',
    !scrubChildLineForDisk('dial 2001:4860:4860:0:0:0:0:8888 ok').includes('2001:4860') &&
    scrubChildLineForDisk('at 12:34:56 port:10808').includes('12:34:56'));

  /* Medium 7 + 9: state backup + quit tail pins. */
  check('M7 .bak rotation gated on known-good main (async parse + sync flag)',
    /stateFileOnDiskGood/.test(mainSrc) &&
    /never overwrite\s*\n?\s*\* the good backup with a corrupt main/.test(mainSrc));
  check('M9 quit: total budget + no TEMP sweep + dirty-only flush',
    /quitDeadlineMs = (?:Date\.now\(\)|quitStartedMs) \+ 15000/.test(mainSrc) &&
    (mainSrc.match(/skipTempSweep: true/g) || []).length >= 4 &&
    /sync state flush took/.test(mainSrc));

  /* Medium 18 updater + Lows pins. */
  check('M18 updater skips draft/prerelease',
    /if \(rel\.draft \|\| rel\.prerelease\) continue;/.test(mainSrc));
  check('Low sign-in URL logs are host-only + will-redirect guard',
    /urlHostOnly\(popupUrl\)/.test(mainSrc) &&
    /win\.webContents\.on\('will-redirect', navGuard\)/.test(mainSrc) &&
    !/slice\(0, 120\)/.test(mainSrc));
  check('Low Mozilla log poll pauses while hidden',
    /!win\.isVisible\(\)\) \{/.test(mainSrc));
  check('Low app-lock fail-closed + lockout + locked-from-boot',
    /let appLocked = true;/.test(appSrc) &&
    /Fail CLOSED/.test(appSrc) &&
    /Too many wrong PINs/.test(mainSrc)); /* 2092 A-M2: lockout is main-side */
  const httpApiSrc = read('host/http-api.js');
  check('Low token idle expiry + bootstrap re-mint',
    /TOKEN_IDLE_MS/.test(httpApiSrc) && /tokenIdleExpired\(\)/.test(httpApiSrc) &&
    /bootstrap mints a FRESH token/.test(httpApiSrc));
  {
    /* Round 2 Low: idle recovery re-mints in place (cookie
     * plant), no renderer reload / state loss; reload is
     * only the plant-failure fallback. */
    const { createHttpApi } = require(path.join(hostDir, 'http-api'));
    const api = createHttpApi({ log: { log: () => {} }, tokenIdleMs: 50 });
    const freshBefore = api.refreshIdleToken();
    await new Promise((r) => setTimeout(r, 80));
    const minted = api.refreshIdleToken();
    check('Lowr2 refreshIdleToken: null while fresh, fresh cookie after idle',
      freshBefore === null && minted && minted.name === 'ember_api' &&
      /^[0-9a-f]{48}$/.test(minted.value) &&
      api.tokenIdleExpired() === false && api.refreshIdleToken() === null);
    check('Lowr2 main plants cookie in place, reload only as fallback',
      /session\.cookies\.set\(/.test(mainSrc) &&
      /idle cookie plant FAILED/.test(mainSrc));
  }
  const pmSrc = read('host/proc-manager.js');
  check('Low proc log flood rate cap (hooks still see every line)',
    /log flood: /.test(pmSrc) && /w\.sent >= 200/.test(pmSrc));
  const v2Src = read('host/v2ray-manager.js');
  check('Low capped validate/metrics accumulations',
    /stderr = \(stderr \+ String\(d\)\)\.slice\(-4000\)/.test(v2Src) &&
    /metrics endpoint response exceeds the 4 MiB cap/.test(v2Src));

  /* Geo prewarm: async hash fills the cache, assetDir then hits. */
  const { createGeoAssets } = require(path.join(hostDir, 'geo-assets'));
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ember-geo-'));
  try {
    const geo = createGeoAssets({ dir: tmp, minBytes: 1 });
    const cur = path.join(tmp, 'current');
    fs.mkdirSync(cur, { recursive: true });
    const crypto = require('crypto');
    const files = {};
    for (const f of ['geoip.dat', 'geosite.dat']) {
      const buf = Buffer.alloc(2048, 7);
      fs.writeFileSync(path.join(cur, f), buf);
      files[f] = { bytes: buf.length, sha256: crypto.createHash('sha256').update(buf).digest('hex') };
    }
    fs.writeFileSync(path.join(cur, 'meta.json'),
      JSON.stringify({ version: 'test', updatedAt: 1, files }));
    await geo.prewarm();
    check('Low geo hash prewarm async; validated pair then served',
      geo.assetDir() === cur && geo.status().source === 'updated');
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }

  /* Cross-lane (installer): shared Lantern kept + missing
   * helper never traps uninstall after disarm. */
  const UC = require(path.join(hostDir, 'uninstall-cleanup'));
  {
    const pd = fs.mkdtempSync(path.join(os.tmpdir(), 'uc-laneA-'));
    try {
      fs.mkdirSync(path.join(pd, 'Ralysnd Ember'), { recursive: true });
      fs.mkdirSync(path.join(pd, 'Lantern'), { recursive: true });
      const lines = [];
      const r = await UC.createCleanup({
        /* killswitch disarm succeeds; sysproxy helper then
         * vanishes (spawn ENOENT) — must not fail the run. */
        run: async (file, args) => {
          if (String(file).includes('ember-sysproxy')) {
            return { code: -1, stdout: '', stderr: 'spawn ember-sysproxy.exe ENOENT' };
          }
          return { code: 0, stdout: '', stderr: '' };
        },
        log: (l) => lines.push(String(l)),
        /* Helpers stat as present; sysproxy then vanishes at
         * spawn. Everything else is the real fs. */
        fsx: Object.assign({}, fs, {
          statSync: (p) => String(p).includes('ember-')
            ? { isFile: () => true } : fs.statSync(p),
        }),
        scExe: 'sc.exe', programData: pd, installRoot: pd,
        tapctlPath: '/nope/tapctl.exe',
        pollMs: 1, stopTimeoutMs: 20, goneTimeoutMs: 20,
      }).runCleanup({ deleteData: true });
      check('XL delete-data keeps shared %ProgramData%\\Lantern wholesale',
        r.ok && fs.existsSync(path.join(pd, 'Lantern')) &&
        !fs.existsSync(path.join(pd, 'Ralysnd Ember')), JSON.stringify(r.failures));
      check('XL missing sysproxy helper after disarm does not trap uninstall',
        r.ok && lines.some((l) => l.includes('missing helper never traps')),
        lines.join('|'));
    } finally {
      fs.rmSync(pd, { recursive: true, force: true });
    }
  }

  console.log(`\nrepair2091-laneA: ${pass} passed, ${fail} failed`);
  process.exit(fail ? 1 : 0);
}

main().catch((e) => { console.error(e); process.exit(1); });
