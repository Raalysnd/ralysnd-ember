/* BUILD 2104 locks: scan 2026-12-30 H1/H2, M1-M7, safe Lows.
 * H1 dead second Connect/detail block removed from Home;
 *    Session detail ids wired. H2 sing-box LAN auth invariant.
 * M1 Settings raw markup. M2 reserved secrets route deny.
 * M3 brand above dragstrip. M4 Lantern pill real state.
 * M5 vault bulk write time-sliced. M6 paint memo + render skip.
 * M7 boot paint-first. Lows: toggle centre, shellOpen allowlist,
 * updater concurrent guard + Content-Range, sub timer gate,
 * Mozilla credit full line. */
const fs = require('fs'), assert = require('assert'), path = require('path');
const os = require('os'), vm = require('vm'), crypto = require('crypto');
const R = p => fs.readFileSync(path.join(__dirname, '..', p), 'utf8');
const app = R('renderer/app.js'), main = R('main.js');
const httpApiSrc = R('host/http-api.js'), css = R('renderer/app.css');
const t = JSON.parse(R('renderer/templates.json'));
const pkg = JSON.parse(R('package.json'));
assert.strictEqual(pkg.emberBuild, 2107, 'emberBuild 2104');

/* ---------- H1: dead detail block gone, inventory exact ---------- */
for (const k of ['home', 'home-connected']) {
  for (const dead of ['home-status-panel-detail', 'home-pill-detail',
    'route-connect-detail', 'route-connect-word-detail',
    'home-switch-server-detail', 'route-connect-sub-detail']) {
    assert(!t[k].includes('id="' + dead + '"'), k + ': dead id gone: ' + dead);
  }
  assert.strictEqual((t[k].match(/id="route-connect"/g) || []).length, 1,
    k + ': exactly one Connect (Poster bottom bar)');
  /* Expected-control inventory: every id on Home is accounted
   * for — painted by app.js or a static label. A new baked id
   * fails here until it is wired or inventoried. */
  const ids = [...t[k].matchAll(/ id="([^"]+)"/g)].map(m => m[1]).sort();
  const expected = ['home-down', 'home-down-detail', 'home-fastest',
    'home-fastest-wrap', 'home-lat', 'home-lat-detail', 'home-pill',
    'home-proof', 'home-proof-dns', 'home-proof-engine',
    'home-proof-exit', 'home-proof-kill', 'home-proof-route',
    'home-proof-time', 'home-proof-traffic', 'home-proof-verified',
    'home-sel-engine', 'home-sel-meta', 'home-sel-name',
    'home-sel-ping', 'home-sel-sub', 'home-selected',
    'home-status-panel', 'home-switch-server', 'home-up',
    'home-up-detail', 'map-cap', 'poster-home-bottom-ping',
    'poster-home-city', 'poster-home-country', 'poster-home-dot',
    'poster-home-eyebrow', 'poster-home-name', 'poster-home-ping',
    'poster-home-session', 'rail-status-sub', 'rail-status-word',
    'route-connect', 'route-connect-sub', 'route-connect-word'].sort();
  assert.deepStrictEqual(ids, expected, k + ': Home id inventory');
  for (const id of expected) {
    assert(app.includes("'" + id + "'") || app.includes('"' + id + '"') ||
      ['home-selected', 'home-fastest-wrap'].includes(id),
      k + ': id wired in app.js: ' + id);
  }
}
assert(app.includes("set('home-up-detail'") &&
  app.includes("set('home-down-detail'") &&
  app.includes("set('home-lat-detail'"), 'H1 session detail ids painted');

/* ---------- H2: sing-box LAN invariant (real profiles.js) ---------- */
global.window = { __emberSettings: {} };
eval(R('renderer/profiles.js'));
const EP = global.window.EmberProfiles;
const hy2 = EP.parseLink('hysteria2://passw0rd@hy.example.net:443?sni=hy.example.net#Fixture%20HY2');
assert.throws(() => EP.buildSingboxConfig(hy2, { lanSharing: true }),
  /unauthenticated sing-box/, 'H2 LAN without auth refuses');
assert.throws(() => EP.buildSingboxConfig(hy2,
  { lanSharing: true, lanAuth: { user: 'u' } }),
  /unauthenticated sing-box/, 'H2 LAN with half auth refuses');
{
  const cfg = EP.buildSingboxConfig(hy2, { lanSharing: true,
    lanAuth: { user: 'lanuser', pass: 'lanpass' } });
  assert.strictEqual(cfg.inbounds[0].listen, '0.0.0.0', 'H2 LAN listen');
  assert.deepStrictEqual(cfg.inbounds[0].users,
    [{ username: 'lanuser', password: 'lanpass' }], 'H2 users emitted');
}
for (const addr of ['0.0.0.0', '192.168.1.5', '::']) {
  const cfg = EP.buildSingboxConfig(hy2,
    { lanSharing: false, listenAddress: addr });
  assert.strictEqual(cfg.inbounds[0].listen, '127.0.0.1',
    'H2 restored ' + addr + ' with LAN off clamps to loopback');
  assert(!cfg.inbounds[0].users, 'H2 no users on loopback');
}
{
  const cfg = EP.buildSingboxConfig(hy2, { listenAddress: '127.0.0.1' });
  assert.strictEqual(cfg.inbounds[0].listen, '127.0.0.1', 'H2 loopback kept');
  const cfg2 = EP.buildSingboxConfig(hy2,
    { lanSharing: false, lanAuth: { user: 'u', pass: 'p' } });
  assert(!cfg2.inbounds[0].users, 'H2 auth not emitted while LAN off');
}
assert.strictEqual((app.match(/lanAuth: lanPass \? \{ user: settingGet\('lanAuthUser'\), pass: lanPass \} : null \}\)\); \/\/ BUILD 2104 H-2/g) || []).length, 2,
  'H2 both sing-box connect sites pass lanAuth (donor + toggle)');

/* ---------- M1 / M3 / M4 template+css / credit / toggle ---------- */
assert(t.settings.includes('<div class="poster-settings-more" style='),
  'M1 settings markup fixed');
assert(!t.settings.includes('poster-settings-more"> style='),
  'M1 no raw style text');
assert(/\.brand\{z-index:291\}/.test(css), 'M3 brand above dragstrip');
assert(/#win-dragstrip\{[^}]*-webkit-app-region:drag/.test(css),
  'M3 dragstrip still drags elsewhere');
assert(/\.brand\{[^}]*-webkit-app-region:no-drag/.test(css),
  'M3 brand no-drag');
for (const k of Object.keys(t)) {
  assert(t[k].includes('class="brand"'), k + ': brand present (all pages)');
}
assert(t.lantern.includes('<span class="pill off" id="lantern-pill"><span class="dot"></span>Disconnected</span>'),
  'M4 pill not baked Ready');
assert(t.mozilla.includes('Mozilla VPN engine &middot; complete client'),
  '2106 Mozilla subtitle neutral (no source name)');
/* BUILD 2106 M1: only patterniha named as source in
 * About/Credits/Mozilla subtitle; the Licences dialog +
 * licences/ folder are exempt and untouched, so strip the
 * licences bind line before the absence check. */
{
  const aboutCredits = app.split('\n').filter(l =>
    l.includes("bind('account-about'") || l.includes("bind('account-credits'") ||
    l.includes('data-action="account-credits"')).join('\n');
  assert(aboutCredits.length > 0 && !aboutCredits.includes('armanlife'),
    '2106 armanlife absent from About/Credits');
  assert(!JSON.stringify(t).includes('armanlife'), '2106 armanlife absent from templates');
  assert(app.includes("bind('account-about'") && app.includes("(meta.build || 2107)"),
    '2106 About build dynamic from meta.build');
  assert(!app.includes('Windows build 2104'), '2106 stale build 2104 gone');
  assert(app.includes("emberDialog('Source: patterniha. Ember shell and service are original work.'"),
    '2106 Credits dialog patterniha-only');
  assert(app.includes('<div class="d">patterniha</div>'), '2106 Credits row patterniha only');
  assert(main.includes('build: CURRENT_BUILD'), '2106 meta.build single-sourced');
  assert(!fs.existsSync(path.join(__dirname, '..', 'renderer', 'mozilla-credit-fragment.html')),
    '2106 dead credit fragment deleted');
}
assert(/\.tgl::after\{left:4px;top:4px\}/.test(css) &&
  /\.tgl\.on::after\{left:28px\}/.test(css), 'Low toggle handle centred');

/* M4 functional: real paintPoster2102 against stub DOM. */
{
  const start = app.indexOf('function paintPoster2102(eng)');
  let depth = 0, end = -1;
  for (let i = app.indexOf('{', start); i < app.length; i++) {
    if (app[i] === '{') depth++;
    else if (app[i] === '}' && --depth === 0) { end = i + 1; break; }
  }
  const fnSrc = app.slice(start, end);
  const words = { lantern: 'Idle' };
  const pill = { className: '', innerHTML: '' };
  const paint = new Function('document', 'engineState', 'isConnectedWord',
    'isInFlightWord', fnSrc + '\nreturn paintPoster2102;')(
    { getElementById: (id) => (id === 'lantern-pill' ? pill : null),
      querySelectorAll: () => [] },
    { get: (e) => words[e] },
    (w) => String(w).trim().toLowerCase() === 'connected',
    (w) => ['starting', 'connecting', 'registering', 'reconnecting', 'stopping']
      .includes(String(w).trim().toLowerCase()));
  const cases = [['Idle', 'pill off', 'Disconnected'],
    ['Connecting', 'pill warn', 'Connecting…'],
    ['Connected', 'pill ok', 'Connected'],
    ['Unproven', 'pill warn', 'Unproven'],
    ['Failed', 'pill warn', 'Failed'],
    ['Stopping', 'pill warn', 'Stopping…']];
  for (const [word, cls, label] of cases) {
    words.lantern = word;
    paint('lantern');
    assert.strictEqual(pill.className, cls, 'M4 ' + word + ' class');
    assert(pill.innerHTML.endsWith(label), 'M4 ' + word + ' label: ' + pill.innerHTML);
  }
}

/* ---------- M6 / M7 / sub-timer source locks ---------- */
assert(app.includes('paintV2raySubsNow._cache2104'), 'M6 paint memo cache');
assert(app.includes('listKey2104') && app.includes('chipsKey2104'),
  'M6 filter + chip memo keys (profiles/query/ping)');
assert(app.includes('samePaint2104'), 'M6 render skips identical swap');
assert(app.includes('window.__emberRehydratePromise = rehydrateProfileCredentials().catch(() => {});\n  window.__emberSettings'),
  'M7 boot starts rehydrate without awaiting before paint');
assert(!/try \{ await rehydrateProfileCredentials\(\); \} catch \{\}\n  window\.__emberSettings/.test(app),
  'M7 boot no longer awaits rehydrate pre-paint');
assert(app.includes('await window.__emberRehydratePromise; // BUILD 2102: never connect'),
  'M7 connect still waits for rehydrate');
assert(app.includes("if (!(store.subscriptions || []).some(rec => rec && rec.autoUpdate === true)) return;"),
  'Low sub-auto tick gated when feature off');

/* ---------- M5 + Lows source locks (main) ---------- */
assert(main.includes('async function secretSetManyInner2104') &&
  main.includes('verifySecretsOnDiskAsync2104') &&
  main.includes('secretSetManyQueue2104'), 'M5 async sliced bulk write');
assert((main.match(/await secretSetMany\(\{/g) || []).length === 3,
  'M5 app-lock callers await bulk write');
assert(main.includes("https:\\/\\/(github\\.com|accounts\\.firefox\\.com)"),
  'Low shellOpen https allowlist');
assert(main.includes('updateDownloadActive2104') &&
  main.includes('an update download is already in progress'),
  'Low updater concurrent guard');
assert(main.includes("res.headers['content-range']") &&
  main.includes('mismatched Content-Range'), 'Low Content-Range validation');
assert(httpApiSrc.includes('RESERVED_SECRET_KEYS_2104') &&
  httpApiSrc.includes("'appLockPinHash', 'appLockLegacyResetRequired'"),
  'M2 reserved set');
assert(!/function secretGet\(key\) \{[^}]*appLockPinHash/.test(main) &&
  !/function secretSet\(key, value\) \{[^}]*appLockPinHash/.test(main),
  'M2 deny is route-layer only, not inside secretGet/Set');

/* ---------- M2 functional: real routes + real app-lock block ---------- */
async function m2() {
  const { createHttpApi } = require('../host/http-api.js');
  const vault = {};
  const state = { settings: {} };
  const block = main.slice(main.indexOf("const APP_LOCK_PIN_KEY = 'appLockPinHash';"),
    main.indexOf('/* ---------- window controls'));
  const ctx = {
    crypto, SHOOT: false, secretsCorrupt: false,
    hostLog: { log: () => {} },
    loadState: () => state,
    readSecrets: () => vault,
    secretGet: (k) => (k in vault && vault[k] !== '' ? vault[k] : null),
    secretSet: (k, v) => { if (v === '' || v == null) delete vault[k]; else vault[k] = v; },
    secretSetMany: async (entries) => {
      for (const [k, v] of Object.entries(entries)) {
        if (v === '' || v == null) delete vault[k]; else vault[k] = v;
      }
      return { written: Object.keys(entries) };
    },
  };
  const F = new Function(...Object.keys(ctx),
    block + '\nreturn { appLockIsLocked, appLockStatus, appLockUnlock,' +
    ' appLockResetLegacyPin, appLockVerifyCurrent, appLockSetPin, appLockRemovePin };')
    (...Object.values(ctx));
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2104-'));
  const api = createHttpApi({
    log: { log: () => {} },
    rendererDir: path.join(__dirname, '..', 'renderer'),
    portFilePath: path.join(tmp, 'api.json'),
    secretGet: ctx.secretGet, secretSet: ctx.secretSet,
    secretHas: (k) => k in vault && vault[k] !== '',
    secretDelete: (k) => { delete vault[k]; },
    secretKeys: () => ({ keys: Object.keys(vault), corrupt: false }),
    secretGetMany: async () => ({ values: {}, errors: {} }),
    secretSetMany: ctx.secretSetMany,
    secretDeleteMany: async (keys) => {
      for (const k of keys) delete vault[k];
      return { deleted: keys };
    },
    appLock: { isLocked: F.appLockIsLocked, status: F.appLockStatus,
      unlock: F.appLockUnlock, resetLegacyPin: F.appLockResetLegacyPin,
      verifyCurrent: F.appLockVerifyCurrent, setPin: F.appLockSetPin,
      removePin: F.appLockRemovePin },
  });
  try {
    const started = await api.start();
    const base = 'http://127.0.0.1:' + started.port;
    const boot = await fetch(base + api.bootstrapPath());
    const cookie = String(boot.headers.get('set-cookie') || '').split(';')[0];
    assert(/ember_api=/.test(cookie), 'M2 bootstrap cookie');
    const call = async (method, p, body) => {
      const r = await fetch(base + p, { method,
        headers: { Cookie: cookie, Origin: base,
          ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}) },
        ...(body !== undefined ? { body: JSON.stringify(body) } : {}) });
      return r.json();
    };
    /* PIN set through the main-side route first. */
    let r = await call('POST', '/api/app-lock/set-pin', { newPin: '1234' });
    assert(r.ok && r.result.set === true, 'M2 PIN set flow intact');
    assert(vault.appLockPinHash, 'M2 hash stored main-side');
    /* The 5 denied verbs, for both reserved keys. */
    for (const key of ['appLockPinHash', 'appLockLegacyResetRequired']) {
      r = await call('GET', '/api/secrets/' + key);
      assert(r.ok === false && /reserved/.test(r.error), 'M2 GET denied ' + key);
      r = await call('PUT', '/api/secrets/' + key, { value: 'x' });
      assert(r.ok === false && /reserved/.test(r.error), 'M2 PUT denied ' + key);
      r = await call('DELETE', '/api/secrets/' + key);
      assert(r.ok === false && /reserved/.test(r.error), 'M2 DELETE denied ' + key);
      r = await call('POST', '/api/secrets/bulk', { entries: { [key]: 'x' } });
      assert(r.ok === false && /reserved/.test(r.error), 'M2 bulk set denied ' + key);
      r = await call('POST', '/api/secrets/bulk-delete', { keys: [key] });
      assert(r.ok === false && /reserved/.test(r.error), 'M2 bulk delete denied ' + key);
    }
    assert(vault.appLockPinHash, 'M2 hash untouched by denied verbs');
    /* exists stays; lanAuthPass/webdavPass untouched. */
    r = await call('GET', '/api/secrets/appLockPinHash/exists');
    assert(r.ok && r.result.exists === true, 'M2 exists true kept');
    r = await call('PUT', '/api/secrets/lanAuthPass', { value: 'lanpw' });
    assert(r.ok, 'M2 lanAuthPass PUT untouched');
    r = await call('GET', '/api/secrets/lanAuthPass');
    assert(r.ok && r.result === 'lanpw', 'M2 lanAuthPass GET untouched');
    r = await call('PUT', '/api/secrets/webdavPass', { value: 'davpw' });
    assert(r.ok, 'M2 webdavPass PUT untouched');
    r = await call('POST', '/api/secrets/bulk', { entries: { 'cred:a': 'v' } });
    assert(r.ok, 'M2 bulk cred write untouched');
    /* PIN verify/remove flow intact after the deny. */
    r = await call('POST', '/api/app-lock/verify-current', { pin: '1234' });
    assert(r.ok && r.result.verified === true, 'M2 PIN verify intact');
    r = await call('POST', '/api/app-lock/remove-pin', { pin: '1234' });
    assert(r.ok && r.result.removed === true, 'M2 PIN remove intact');
    r = await call('GET', '/api/secrets/appLockPinHash/exists');
    assert(r.ok && r.result.exists === false, 'M2 exists false after remove');
  } finally {
    try { await api.stop(); } catch {}
    fs.rmSync(tmp, { recursive: true, force: true });
  }
}

/* ---------- M5 functional: real vault block, sliced + queued ---------- */
async function m5() {
  const vaultTmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2104-vault-'));
  try {
    const start = main.indexOf('/* ---------- secrets (safeStorage) ---------- */');
    const end = main.indexOf('/* ---------- updater (pinned guard from build 2040) ---------- */');
    assert(start >= 0 && end > start, 'M5 vault block extractable');
    let encN = 0;
    const spin = () => { const t0 = process.hrtime.bigint();
      while (process.hrtime.bigint() - t0 < 100000n) {} }; // ~0.1 ms
    const ctx = { console, fs, path, Buffer, crypto,
      setImmediate, setTimeout,
      app: { getPath: () => vaultTmp },
      safeStorage: {
        encryptString: (s) => { spin(); return Buffer.from('enc:' + (++encN) + ':' + String(s), 'utf8'); },
        decryptString: (b) => { spin();
          const s = String(b).toString('utf8');
          if (!/^enc:\d+:/.test(s)) throw new Error('DPAPI integrity failure');
          return s.replace(/^enc:\d+:/, ''); },
      } };
    vm.createContext(ctx);
    vm.runInContext(main.slice(start, end), ctx);
    vm.runInContext('this.__v = { secretSetMany, secretSet, secretGet };', ctx);
    const entries = {};
    for (let i = 0; i < 600; i++) entries['cred:p' + i] = '{"uuid":"u' + i + '"}';
    let timerFired = false;
    setTimeout(() => { timerFired = true; }, 0);
    const p = ctx.__v.secretSetMany(entries);
    assert(p && typeof p.then === 'function', 'M5 bulk write is async');
    /* A concurrent single-key write during the yields must survive
     * the bulk apply (fresh-read merge, not a stale snapshot). */
    ctx.__v.secretSet('lanAuthPass', 'concurrent');
    const r = await p;
    assert.strictEqual(r.written.length, 600, 'M5 all 600 written+verified');
    assert(timerFired, 'M5 main yielded during bulk write (timer fired)');
    assert.strictEqual(ctx.__v.secretGet('cred:p599'), '{"uuid":"u599"}',
      'M5 value reads back');
    assert.strictEqual(ctx.__v.secretGet('lanAuthPass'), 'concurrent',
      'M5 concurrent single write preserved');
    /* Queue: two concurrent bulk writes both land. */
    const [a, b] = await Promise.all([
      ctx.__v.secretSetMany({ 'cred:q1': 'a' }),
      ctx.__v.secretSetMany({ 'cred:q2': 'b' })]);
    assert(a.written.length === 1 && b.written.length === 1, 'M5 queue settles both');
    assert.strictEqual(ctx.__v.secretGet('cred:q1'), 'a', 'M5 queued write A landed');
    assert.strictEqual(ctx.__v.secretGet('cred:q2'), 'b', 'M5 queued write B landed');
    /* Unchanged dedup still skips. */
    const again = await ctx.__v.secretSetMany({ 'cred:q1': 'a' });
    assert.strictEqual(again.written.length, 0, 'M5 dedup unchanged');
  } finally { fs.rmSync(vaultTmp, { recursive: true, force: true }); }
}

/* ---------- Owner 2103 verdict locks (crash/frame/toolbar/
 * errors/connect) + pre-delivery gate ---------- */
assert(main.includes("ELECTRON_RUN_AS_NODE: '1'"),
  'probe sleeper runs as Node, never a second Ember instance');
assert(main.includes('thickFrame: false'), 'no DWM thick frame');
assert(main.includes('Menu.setApplicationMenu(null)'), 'no classic menu bar');
assert(main.includes('render-process-gone'), 'renderer crash recovery wired');
assert(main.includes('child-process-gone'), 'child crash logging wired');
assert(!app.includes('Math.max(raw, 0.8)'), 'no scale floor clipping toolbar');
assert(app.includes('routeBtn.onclick'), 'route pill connect wired with catch');
assert(app.includes('showSvcError._t2104'), 'errors expire, never sticky forever');
assert(JSON.stringify(pkg.build.asarUnpack || []).includes('koffi'),
  'koffi native unpacked for packaged job assignment');
const wf = fs.readFileSync(path.join(__dirname, '..', '..', '.github/workflows/windows.yml'), 'utf8');
assert(wf.includes('preflight2104.cjs'), 'CI preflight gate wired');
assert(wf.indexOf('Preflight') < wf.indexOf('name: Smoke'),
  'preflight runs before Smoke/upload');
const pre = R('tools/preflight2104.cjs');
for (const leg of ['captureScreenshot', 'control-inventory', 'xrayTrafficLeg',
  'console/page error', 'koffi']) {
  assert(pre.includes(leg), 'preflight leg present: ' + leg);
}

(async () => {
  await m2();
  await m5();
  console.log('repair2104 OK');
})().catch((e) => { console.error(e); process.exit(1); });
