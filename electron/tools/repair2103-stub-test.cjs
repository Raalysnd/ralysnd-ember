/* BUILD 2103 locks: scan Lows L-1/L-2/L-3.
 * L-1 stale "Servers page" copy -> V2Ray page.
 * L-2 Home selected-config ping = plain coloured number+ms.
 * L-3 app-lock PIN hash never enters the renderer: main
 * verify-current / set-pin / remove-pin (wrong PIN, legacy
 * upgrade, legacy same-PIN refusal, lockout, locked gate). */
const fs = require('fs'), assert = require('assert'), path = require('path');
const crypto = require('crypto');
const R = p => fs.readFileSync(path.join(__dirname, '..', p), 'utf8');
const app = R('renderer/app.js'), main = R('main.js');
const httpApi = R('host/http-api.js');
const t = JSON.parse(R('renderer/templates.json'));
const pkg = JSON.parse(R('package.json'));
assert.strictEqual(pkg.emberBuild, 2108, 'emberBuild 2108'); /* BUILD 2108 pin */

// L-1
for (const k of ['home', 'home-connected']) {
  assert(!t[k].includes('Servers page'), k + ': no stale Servers page copy');
  assert(t[k].includes('Import a config on the V2Ray page.'), k + ': V2Ray page copy');
  assert(t[k].includes('import one on the V2Ray page.'), k + ': fastest-empty V2Ray copy');
}

// L-2: Home selected ping routes through the shared chip;
// thresholds green <=120, amber 121-399, red >=400.
assert(app.includes('pingEl.innerHTML = pingChipHtml(pingMs);'),
  'home-sel-ping uses pingChipHtml');
assert(!/pingHealth\(pingMs\)/.test(app), 'no health word on Home selected ping');
const chipSrc = app.slice(app.indexOf('function pingChipHtml'),
  app.indexOf('function buildServerRow'));
const pingChipHtml = new Function(chipSrc + '\nreturn pingChipHtml;')();
assert(pingChipHtml(120).includes('ping-good') && pingChipHtml(120).includes('120 <small>ms</small>'), '120 green plain');
assert(pingChipHtml(121).includes('ping-mid'), '121 amber');
assert(pingChipHtml(399).includes('ping-mid'), '399 amber');
assert(pingChipHtml(400).includes('ping-bad'), '400 red');
assert(!/Fast|Slow/.test(pingChipHtml(80) + pingChipHtml(500)), 'no Fast/Slow words');
assert(pingChipHtml(null).includes('ping-none'), 'unmeasured grey dash');

// L-3 renderer: no hash fetch/write, no renderer PIN crypto.
assert(!app.includes('secretsGet(APP_LOCK_PIN_KEY)'), 'renderer never fetches PIN hash');
assert(!app.includes('secretsSet(APP_LOCK_PIN_KEY'), 'renderer never writes PIN hash');
assert(!app.includes('pinVerifyAndUpgrade') && !app.includes('pinHashCreate'),
  'renderer PIN verify/hash helpers deleted');
for (const route of ['verify-current', 'set-pin', 'remove-pin']) {
  assert(app.includes("apiPost('/api/app-lock/" + route + "'"), 'renderer posts ' + route);
  assert(httpApi.includes("pattern: ['api', 'app-lock', '" + route + "']"),
    'route exists: ' + route);
}
const allow = httpApi.slice(httpApi.indexOf('const APP_LOCK_ALLOW'),
  httpApi.indexOf(']);', httpApi.indexOf('const APP_LOCK_ALLOW')));
for (const route of ['verify-current', 'set-pin', 'remove-pin', 'reset-legacy-pin']) {
  assert(!allow.includes(route), route + ' NOT in locked allowlist');
}
assert(main.includes('verifyCurrent: appLockVerifyCurrent') &&
  main.includes('setPin: appLockSetPin') &&
  main.includes('removePin: appLockRemovePin'), 'main deps wired');

// L-3 behaviour: real main app-lock block, stub vault/state.
const block = main.slice(main.indexOf("const APP_LOCK_PIN_KEY = 'appLockPinHash';"),
  main.indexOf('/* ---------- window controls'));
function makeMain(seed, settings) {
  const vault = Object.assign({}, seed || {});
  const state = { settings: settings || {} };
  const ctx = {
    crypto, SHOOT: false, secretsCorrupt: false,
    hostLog: { log: () => {} },
    loadState: () => state,
    readSecrets: () => vault,
    secretGet: (k) => (k in vault && vault[k] !== '' ? vault[k] : null),
    secretSet: (k, v) => { if (v === '' || v == null) delete vault[k]; else vault[k] = v; },
    secretSetMany: (entries) => {
      for (const [k, v] of Object.entries(entries)) {
        if (v === '' || v == null) delete vault[k]; else vault[k] = v;
      }
      return { written: Object.keys(entries) };
    },
  };
  const F = new Function(...Object.keys(ctx),
    block + '\nreturn { appLockVerifyCurrent, appLockSetPin, appLockRemovePin,' +
    ' appLockUnlock, appLockStatus, unlockSession: () => { appLockSessionUnlocked = true; } };')
    (...Object.values(ctx));
  return { vault, state, F };
}
const legacy = crypto.createHash('sha256').update('1234').digest('hex');

(async () => {
  // First set, wrong PIN, change, remove.
  {
    const { vault, F } = makeMain({});
    assert.strictEqual((await F.appLockSetPin({ newPin: '123' })).set, false, 'short PIN refused');
    assert.strictEqual((await F.appLockSetPin({ newPin: '1234' })).set, true, 'first set');
    assert(/^v2:[0-9a-f]{32}:210000:[0-9a-f]{64}$/.test(vault.appLockPinHash), 'v2 hash stored main-side');
    assert.strictEqual((await F.appLockVerifyCurrent('9999')).verified, false, 'wrong PIN refused');
    assert.strictEqual((await F.appLockVerifyCurrent('1234')).verified, true, 'correct PIN verifies');
    assert.strictEqual((await F.appLockSetPin({ currentPin: '9999', newPin: '5678' })).set, false,
      'set-pin re-verifies current itself');
    assert.strictEqual((await F.appLockSetPin({ currentPin: '1234', newPin: '5678' })).set, true, 'change PIN');
    assert.strictEqual((await F.appLockVerifyCurrent('1234')).verified, false, 'old PIN dead');
    assert.strictEqual((await F.appLockRemovePin('0000')).removed, false, 'remove wrong PIN refused');
    assert.strictEqual((await F.appLockRemovePin('5678')).removed, true, 'remove PIN');
    assert(!vault.appLockPinHash, 'hash gone after remove');
  }
  // Legacy: verify upgrades + marker; same PIN refused; different clears.
  {
    const { vault, F } = makeMain({ appLockPinHash: legacy });
    const v = await F.appLockVerifyCurrent('1234');
    assert(v.verified === true && v.legacyPin === true, 'legacy verify + demand named');
    assert(String(vault.appLockPinHash).startsWith('v2:'), 'legacy hash upgraded on verify');
    assert.strictEqual(vault.appLockLegacyResetRequired, '1', 'legacy marker persisted');
    const same = await F.appLockSetPin({ currentPin: '1234', newPin: '1234' });
    assert(same.set === false && same.samePin === true, 'legacy same-PIN refused');
    assert.strictEqual((await F.appLockSetPin({ currentPin: '1234', newPin: '5678' })).set, true,
      'legacy different PIN completes');
    assert(!vault.appLockLegacyResetRequired, 'marker cleared on different PIN');
  }
  // Legacy, no marker, set directly (no prior verify): same refused.
  {
    const { vault, F } = makeMain({ appLockPinHash: legacy });
    const same = await F.appLockSetPin({ currentPin: '1234', newPin: '1234' });
    assert(same.set === false && same.samePin === true, 'legacy-format same-PIN refused without marker');
    assert.strictEqual((await F.appLockSetPin({ currentPin: '1234', newPin: '5678' })).set, true,
      'legacy-format different PIN completes');
    assert(!vault.appLockLegacyResetRequired, 'no marker left');
  }
  // Wrong legacy PIN: no upgrade, no marker.
  {
    const { vault, F } = makeMain({ appLockPinHash: legacy });
    assert.strictEqual((await F.appLockVerifyCurrent('9999')).verified, false, 'wrong legacy refused');
    assert.strictEqual(vault.appLockPinHash, legacy, 'no upgrade on wrong PIN');
    assert(!vault.appLockLegacyResetRequired, 'no marker on wrong PIN');
  }
  // Lockout: 5 wrong -> correct PIN also refused with retryAfterMs.
  {
    const { F } = makeMain({});
    await F.appLockSetPin({ newPin: '1234' });
    let last = null;
    for (let i = 0; i < 5; i++) last = await F.appLockVerifyCurrent('9999');
    assert(last.verified === false && last.retryAfterMs > 0, '5th wrong trips lockout');
    const during = await F.appLockVerifyCurrent('1234');
    assert(during.verified === false && during.retryAfterMs > 0, 'correct PIN refused during lockout');
    const setDuring = await F.appLockSetPin({ currentPin: '1234', newPin: '5678' });
    assert(setDuring.set === false && setDuring.retryAfterMs > 0, 'set-pin refused during lockout');
  }
  // Armed + locked session: Settings routes refuse; unlock opens them.
  {
    const { F } = makeMain({ appLockPinHash: legacy }, { appLock: true });
    assert.strictEqual((await F.appLockVerifyCurrent('1234')).verified, false, 'locked session verify refused');
    assert.strictEqual((await F.appLockSetPin({ currentPin: '1234', newPin: '5678' })).set, false,
      'locked session set refused');
    assert.strictEqual((await F.appLockUnlock('1234')).unlocked, true, 'unlock still works');
    assert.strictEqual((await F.appLockVerifyCurrent('1234')).verified, true, 'unlocked session verifies');
  }
  console.log('repair2103 OK');
})().catch((e) => { console.error(e); process.exit(1); });
