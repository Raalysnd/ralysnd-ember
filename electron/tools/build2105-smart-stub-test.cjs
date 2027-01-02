'use strict';
/* BUILD 2105 locks: owner-picked 15 smart features, ALL default
 * OFF, each with real logic; Poster templates carry no smart
 * markup (section is injected into Settings); no WARP on Windows;
 * connect paths only observed (hooks), never re-implemented. */
const fs = require('fs'), assert = require('assert'), path = require('path');
const R = p => fs.readFileSync(path.join(__dirname, '..', p), 'utf8');
const app = R('renderer/app.js'), main = R('main.js');
const smartSrc = R('renderer/smart-features.js');
const idx = R('renderer/index.html');
const templates = R('renderer/templates.json');
const pkg = JSON.parse(R('package.json'));
assert.strictEqual(pkg.emberBuild, 2109, 'emberBuild 2105');
const S = require('../renderer/smart-features.js');
assert.strictEqual(S.FEATURES.length, 15, 'exactly 15 features');
assert(idx.includes('smart-features.js'), 'smart module loaded');
assert(!templates.includes('smart-features'), 'Poster templates unchanged by smart UI');
assert(!/warp/i.test(smartSrc), 'no WARP on Windows smart lane');

/* default OFF in renderer + main defaults */
for (const f of S.FEATURES) {
  assert(app.includes(f.key + ': false'), 'app default OFF ' + f.key);
  assert(main.includes(f.key + ': false'), 'main default OFF ' + f.key);
  assert(!app.includes(f.key + ': true') && !main.includes(f.key + ': true'),
    'never default ON ' + f.key);
}
/* wiring seams present, connect funnel reused not duplicated */
for (const seam of ['smartHooks2105', 'sm.init(smartHooks2105())', 'sm.recordPing',
  'sm.onProofFailure', 'sm.paintSettings()', 'sm.paintBanner()',
  'fetchSubscriptionBodyHealed2105', "settingGet('smartSelfHealSub')"]) {
  assert(app.includes(seam), 'seam: ' + seam);
}
assert(smartSrc.includes('H.toggleConnect'), 'guardian switch rides toggleConnect');
assert(smartSrc.includes('smartTimer2106 = setInterval(function () {'),
  'slow timer present (2106: gated, inside syncSmartTimer2106)');
assert(smartSrc.includes('document.hidden'), 'timer pauses while hidden');
/* BUILD 2106 L2: timer armed only while any feature ON. */
assert(smartSrc.includes('function syncSmartTimer2106()'), '2106 timer sync exists');
assert(smartSrc.includes('var want = anyEnabled();'), '2106 timer gated on anyEnabled');
assert(smartSrc.includes('clearInterval(smartTimer2106)'), '2106 last-disable stops timer');
assert((smartSrc.match(/syncSmartTimer2106\(\);/g) || []).length >= 3,
  '2106 timer synced at init + toggle + paint');
assert.strictEqual((smartSrc.match(/setInterval\(/g) || []).length, 1,
  '2106 exactly one interval site (inside sync)');
/* BUILD 2107 M1: persistProfilesSoon must persist ONCE via the
 * app.js hook and never re-arm. Behavioural: load the renderer
 * module in a vm with fake timers, drive a graveyard revive
 * through the engineState handler, fire the 1 s timer. */
assert(smartSrc.includes('H.persistProfiles().catch(function () {})'),
  '2107 persist rides the persistProfiles hook');
assert.strictEqual((smartSrc.match(/persistProfilesSoon\(\)/g) || []).length, 5,
  '2107 no recursive persistProfilesSoon call (def + 4 callers)');
assert(app.includes('pingProfileInto, persistProfiles,'),
  '2107 smartHooks2105 exposes persistProfiles');
{
  const vm = require('vm');
  const timers = [];
  const sandbox = {
    console, TextEncoder, TextDecoder, atob, btoa, URL,
    crypto: require('crypto').webcrypto,
    setTimeout: (fn, ms) => { timers.push({ fn, ms }); return timers.length; },
    clearTimeout: () => {},
    setInterval: () => 99, clearInterval: () => {},
    document: { hidden: false, querySelector: () => null,
      getElementById: () => null,
      createElement: () => ({ style: {}, classList: { toggle() {}, add() {} },
        appendChild() {} }) },
  };
  sandbox.window = sandbox;
  vm.createContext(sandbox);
  vm.runInContext(smartSrc, sandbox);
  const api2107 = sandbox.EmberSmart;
  assert(api2107 && typeof api2107.init === 'function', '2107 vm module init');
  const sel = { id: 'a', name: 'A', ping: 80, quarantined: true, failStreak: 3 };
  const store = { profiles: [sel] };
  let persistCalls = 0, handler = null;
  api2107.init({
    getStore: () => store,
    settingGet: k => k === 'smartGraveyard',
    storeSet: async () => {},
    persistProfiles: async () => { persistCalls++; },
    selectedProfile: () => sel,
    countryCodeOf: () => 'DE',
    engineState: { on: fn => { handler = fn; } },
    showSvcNote: () => {}, showSvcError: () => {},
  });
  assert(handler, '2107 engineState handler registered');
  handler('v2ray', 'connected');
  assert.strictEqual(sel.quarantined, false, '2107 revive clears quarantine');
  const persistTimers = () => timers.filter(t => t.ms === 1000);
  assert.strictEqual(persistTimers().length, 1, '2107 one persist timer armed');
  sel.quarantined = true;
  handler('v2ray', 'connected');
  assert.strictEqual(persistTimers().length, 1, '2107 persist coalesced, not stacked');
  persistTimers()[0].fn();
  assert.strictEqual(persistCalls, 1, '2107 persistProfiles called exactly once');
  assert.strictEqual(persistTimers().length, 1, '2107 persist timer does not re-arm');
}

const now = Date.now();
let st = S.emptyState();
/* 1 time machine + 2 DNA + 11 weather share history */
for (let i = 0; i < 10; i++) {
  st = S.record(st, { kind: 'ping', profileId: 'a', country: 'DE', ms: 80, ok: true, at: now - i * 3600000 });
  st = S.record(st, { kind: 'ping', profileId: 'b', country: 'NL', ms: 300, ok: i < 3, at: now - i * 3600000 });
}
const tm = S.timeMachine(st);
assert(tm.some(r => r.country === 'DE' && r.success === 1), 'time machine DE bucket');
assert.strictEqual(S.dnaScore(st, 'nope'), null, 'DNA unknown without history');
assert(S.dnaScore(st, 'a').score > S.dnaScore(st, 'b').score, 'DNA ranks survivor higher');
assert.strictEqual(S.weather(st, 'a', now).risk, 'low', 'weather low for stable');
assert(['watch', 'storm'].includes(S.weather(st, 'b', now).risk), 'weather flags failing');
/* caps: history never grows unbounded (privacy/perf) */
let big = S.emptyState();
for (let i = 0; i < 3000; i++) big = S.record(big, { kind: 'ping', profileId: 'x', ok: true, at: now });
assert.strictEqual(big.events.length, 2000, 'events capped at 2000');

/* 3 guardian / 9 call-safe / 10 game lock picks */
const profs = [
  { id: 'a', name: 'A', ping: 80, protocol: 'vless' },
  { id: 'b', name: 'B', ping: 300, protocol: 'trojan' },
  { id: 'c', name: 'C', ping: 40, protocol: 'vless', quarantined: true },
];
assert.strictEqual(S.pickBest(st, profs, 'guardian', 'b').profile.id, 'a', 'guardian fallback');
assert.strictEqual(S.pickBest(st, profs, 'game', null).profile.id, 'a',
  'game pick excludes quarantined fastest');
const call = S.pickBest(st, profs, 'call', null);
assert(call && call.jitter && call.jitter.samples >= 3, 'call-safe uses jitter samples');
assert.strictEqual(S.gameLockVerdict({ profileId: 'a', ping: 80 }, 90, true, 250).keep, true);
assert.strictEqual(S.gameLockVerdict({ profileId: 'a', ping: 80 }, 400, true, 250).keep, false);
assert.strictEqual(S.gameLockVerdict({ profileId: 'a', ping: 80 }, null, false, 250).keep, false);

/* 8 graveyard quarantine -> due -> revive */
let g = S.emptyState();
for (let i = 0; i < 3; i++) g = S.graveyardApply(g, 'z', false, now).state;
assert(g.graveyard.z.since, 'quarantined after 3 fails');
assert.strictEqual(S.graveyardDue(g, now).length, 0, 'not due before 6h');
assert.deepStrictEqual(S.graveyardDue(g, now + 7 * 3600000), ['z'], 'due after 6h');
assert.strictEqual(S.graveyardApply(g, 'z', true, now).action, 'revived', 'success revives');
assert.strictEqual(S.pickBest(g, [{ id: 'z', ping: 10 }], 'game', null), null,
  'graveyard excluded from auto-select');

/* 12 stealth schedule incl. midnight wrap + parser */
const rules = S.parseStealthRules('0-8 vless; 8-18 trojan; 18-0 ss; junk');
assert.strictEqual(rules.length, 3, 'stealth rules parsed');
assert.strictEqual(S.stealthRuleAt(rules, 3).protocol, 'vless');
assert.strictEqual(S.stealthRuleAt(rules, 20).protocol, 'ss');
assert.strictEqual(S.stealthRuleAt([{ fromHour: 22, toHour: 6, protocol: 'vless' }], 2).protocol, 'vless',
  'wrap-midnight rule');

/* 7 network hash: raw identifier never stored */
const h = S.networkHash('HomeWifi-5G');
assert(h.startsWith('net-') && !h.includes('home'), 'network hashed');
assert.strictEqual(h, S.networkHash(' homewifi-5g '), 'hash stable');

/* 13 passport sudden change + dedupe */
let pp = S.emptyState();
pp = S.passportApply(pp, { country: 'DE', ip: '1.2.3.4', engine: 'v2ray' }, now).state;
let r2 = S.passportApply(pp, { country: 'DE', ip: '1.2.3.4', engine: 'v2ray' }, now + 1000);
assert.strictEqual(r2.added, false, 'passport dedupes same exit');
let r3 = S.passportApply(r2.state, { country: 'IR', ip: '5.6.7.8', engine: 'v2ray' }, now + 60000);
assert.strictEqual(r3.sudden, true, 'sudden country change alerts');
let r4 = S.passportApply(r3.state, { country: 'NL', ip: '9.9.9.9', engine: 'v2ray' }, now + 3600000);
assert.strictEqual(r4.sudden, false, 'slow change is not sudden');

/* 5 route chain from real state only */
const chain = S.routeChain({ chainName: 'Hop1', pool: true, engine: 'V2Ray',
  profileName: 'A', exitCountry: 'DE', exitIp: '1.2.3.4' });
assert.strictEqual(chain.length, 5, 'route chain hops');
assert(chain[4].label.includes('DE'), 'route exit labelled');
assert(S.routeChain({})[1].label.includes('not proven'), 'unproven exit honest');

/* 4 energy honest counters */
const e = S.energyStats(1073741824, 3600000, null);
assert.strictEqual(Math.round(e.gbPerHour), 1, 'GB/hour from bytes+time');
assert.strictEqual(e.cpuPct, null, 'CPU null when unmeasurable, never faked');
assert.strictEqual(S.energyStats(10, 0, 5), null, 'no elapsed -> null');

/* 15 self-healing fetch order + path report */
(async () => {
  const healed = await S.healFetch([
    { path: 'direct', run: async () => { throw new Error('down'); } },
    { path: 'via-proxy', run: async () => ({ text: 'ok' }) },
    { path: 'mirror', run: async () => ({ text: 'mirror' }) },
  ]);
  assert.strictEqual(healed.path, 'via-proxy', 'heal falls to proxy');
  assert.deepStrictEqual(healed.tried, ['direct', 'via-proxy'], 'heal reports tried paths');
  await assert.rejects(() => S.healFetch([
    { path: 'direct', run: async () => { throw new Error('x'); } },
  ]), /every path/, 'heal failure names paths');

  /* 14 offline vault round-trip + wrong password + short password */
  const payload = { profiles: [{ id: 'a', name: 'A' }], settings: { smartConfigDna: true } };
  const sealed = await S.vaultExport(payload, 'correct horse battery');
  assert(!sealed.includes('"A"') && !sealed.includes('correct'), 'vault ciphertext only');
  assert.deepStrictEqual(await S.vaultImport(sealed, 'correct horse battery'), payload,
    'vault round-trip');
  await assert.rejects(() => S.vaultImport(sealed, 'wrong password!'), /wrong or the file is damaged/);
  await assert.rejects(() => S.vaultExport(payload, 'short'), /at least 8/);
  await assert.rejects(() => S.vaultImport('{"nope":1}', 'whatever123'), /not an Ember vault/);

  /* ping paint: plain coloured number + ms (owner rule) */
  assert(S.pingHtml(80).includes('80 ms') && S.pingHtml(80).includes('--green'));
  assert(S.pingHtml(500).includes('--red'));
  assert(!S.pingHtml(null).includes('ms'), 'no fake ping');

  console.log('build2105-smart-stub-test: OK (15 features, default OFF, logic locks)');
})().catch(err => { console.error(err); process.exit(1); });
