'use strict';
/* Ralysnd Ember — renderer SPA. Screens are the owner's approved HTML renders
 * (templates.json, extracted mechanically from windows-parity/renders);
 * this file wires them: hash routing, the rail, live engine state words,
 * real toggles (persisted under the canonical camelCase settings keys of
 * main.js DEFAULT_STATE — slug keys are abolished), connect bars, the
 * tri-state service bar, profile import + the V2Ray page, and
 * the guarded updater.
 *
 * Repair 2042: every visible control is either wired to a real action,
 * or disabled with a stated reason (.dis + title). No dead controls. */
const { controllers: CTRLS, engineState, wireServiceEvents, isConnectedWord, reconcile,
  svc, apiGet, apiPost, apiPut, subscribePush, mozillaSignInView, openExternalUrl } = window.EmberControllers;

/* ---------- BUILD 2059 (R-HTTP): store / secrets over HTTP ----------
 * Thin wrappers over the shared fetch helper (controllers.js):
 * store keys ride the path, values ride {value} (K1–K3); secrets
 * ride /api/secrets/:key (K4–K6 — the renderer reads vault values
 * back in live flows: lanAuthPass for the Xray config build,
 * the app-lock PIN hash never enters the renderer —
 * BUILD 2103: main verifies/sets it; pins §5.3). */
async function storeSet(key, value) { return apiPut('/api/store/' + encodeURIComponent(key), { value }); }
async function storeGet(key) {
  return (key === undefined || key === null)
    ? apiGet('/api/store')
    : apiGet('/api/store/' + encodeURIComponent(key));
}
async function secretsGet(key) { return apiGet('/api/secrets/' + encodeURIComponent(key)); }
/* BUILD 2099 (hang fix): one bulk vault read for boot rehydration. */
async function secretsGetMany(keys) { return apiPost('/api/secrets/bulk-get', { keys }); }
async function secretsHas(key) {
  const r = await apiGet('/api/secrets/' + encodeURIComponent(key) + '/exists');
  return typeof r === 'boolean' ? r : !!(r && r.exists);
}
async function secretsSet(key, value) { return apiPut('/api/secrets/' + encodeURIComponent(key), { value }); }
async function secretsDelete(key) { return apiDelete('/api/secrets/' + encodeURIComponent(key)); }
/* BUILD 2062 FIX (C-3/C-2): bulk vault verbs — one read/modify/write
 * per persist, not one full-vault rewrite per key; bulk delete for
 * dropped profiles. */
async function secretsSetMany(entries) { return apiPost('/api/secrets/bulk', { entries }); }
async function secretsDeleteMany(keys) { return apiPost('/api/secrets/bulk-delete', { keys }); }
async function secretsListKeys() { return apiGet('/api/secrets'); }
function isMissingRouteError(e) {
  /* BUILD 2062 FIX (FIX5 MATRIX4-2): the host's needFn throws
   * 'http-api: host dependency <verb> is not wired' when a bulk
   * verb is absent (an older host without it) — that text did NOT
   * match this regex, so vaultPutMany threw instead of falling
   * back to per-key writes. 'host dependency … is not wired'
   * means exactly 'this host lacks that verb', never a data
   * failure, so matching it cannot mask a real vault error: a
   * corrupt vault or a dead host throws a different text and
   * still rethrows (locked by the C-1 'vault unavailable' test). */
  return /Unknown service method|HTTP 404|HTTP 405|Cannot POST|not found|host dependency .* is not wired/i.test(String((e && e.message) || e));
}
/* BUILD 2062 FIX (C-1/C-3): the vault write cache + bulk writer.
 * vaultedValues remembers the plaintext last CONFIRMED on disk per
 * vault key, so a persist only writes entries whose value actually
 * changed — a single ping (which changes no secret) writes nothing
 * to the vault at all. vaultPutMany tries the bulk verb first and
 * falls back to per-key writes with verify-back on an older host;
 * it returns { written, failed } per key, never throws for a
 * per-key failure — the caller keeps the inline credential for
 * every failed key (C-1) instead of stripping it. A whole-call
 * failure (corrupt vault, host down) still throws, and the caller
 * then keeps ALL inline credentials. */
const vaultedValues = new Map();
/* BUILD 2062 FIX (review R3-W4): the vault file's fingerprint.
 * The key-presence revalidation (R2-W4) cannot see a same-key-set
 * value swap — every cached key is still present, so the cache is
 * trusted and the swapped (wrong) value survives while the good
 * inline copy is stripped. The host inventory now carries the
 * file's mtimeMs+size (the same pair its readSecrets cache keys
 * on); a moved fingerprint drops the whole cache, so the write
 * below re-stores everything and the host decrypt-compare dedup
 * decides per key. An inventory without a fingerprint (older
 * host) keeps the old key-presence behaviour. */
let vaultFingerprint = null; // { mtimeMs, size } of ember-secrets.json as last reported
async function revalidateVaultCache() {
  let inv = null;
  try { inv = await secretsListKeys(); } catch {}
  if (!inv || inv.corrupt || !Array.isArray(inv.keys)) return inv;
  const fp = (typeof inv.mtimeMs === 'number' && typeof inv.size === 'number') ? { mtimeMs: inv.mtimeMs, size: inv.size } : null;
  if (fp && vaultFingerprint && (fp.mtimeMs !== vaultFingerprint.mtimeMs || fp.size !== vaultFingerprint.size)) vaultedValues.clear();
  if (fp) vaultFingerprint = fp;
  const onDisk = new Set(inv.keys);
  for (const k of vaultedValues.keys()) {
    if (!onDisk.has(k)) { vaultedValues.clear(); break; }
  }
  return inv;
}
async function adoptVaultFingerprint() {
  /* After OUR OWN write: adopt the new fingerprint as the baseline
   * WITHOUT invalidating — the file moved, but the move is ours
   * and vaultedValues already holds the written values. (Without
   * this, our own write would look like an external swap on the
   * next persist and the C-3 dedup would never hold.) */
  vaultFingerprint = null;
  await revalidateVaultCache();
}
async function vaultPutMany(entries, opts) {
  /* BUILD 2062 FIX (review R2-W4 + R3-W4): revalidate before
   * trusting the cache — the host's key inventory must still
   * contain every key we believe is vaulted, and the vault file's
   * fingerprint must not have moved (an external rewrite with the
   * same key set but different values). Any failure drops the
   * whole cache so the write below re-stores everything. A failed
   * inventory read fails open to the old behaviour (the host
   * verify-back still guards the write itself). One extra
   * round-trip per persist — the orphan sweep already makes one
   * on every clean persist, so this adds no new order of cost. */
  /* REPAIR 2092 integration: lane C's skip-revalidate-when-
   * unchanged was reverted — it broke the R2-W4/R3-W4 locks:
   * an externally deleted/swapped vault entry stayed broken
   * (credentials stripped on disk, vault wrong) for up to
   * 5 min, and a crash in that window lost them. The M3
   * win that remains is the split cache + Set membership +
   * orphan-sweep throttle; one loopback inventory round-
   * trip per persist is the price of the healing lock. */
  await revalidateVaultCache();
  const changed = {};
  for (const [k, v] of Object.entries(entries || {})) {
    if (vaultedValues.get(k) !== v) changed[k] = v;
  }
  const keys = Object.keys(changed);
  if (!keys.length) return { written: [], failed: [] };
  let r;
  try {
    r = await secretsSetMany(changed);
  } catch (e) {
    if (!isMissingRouteError(e)) throw e;
    const written = [];
    for (const k of keys) {
      await secretsSet(k, changed[k]);
      const back = await secretsGet(k).catch(() => null);
      if (back === changed[k]) written.push(k);
      else throw new Error('The vault write did not verify on disk for key ' + k + ' — the value may not be stored.');
    }
    r = { written };
  }
  const written = new Set((r && r.written) || []);
  const failed = keys.filter(k => !written.has(k));
  for (const k of written) vaultedValues.set(k, changed[k]);
  await adoptVaultFingerprint();
  return { written: keys.filter(k => written.has(k)), failed };
}
async function vaultDeleteMany(keys) {
  const list = (keys || []).filter(k => typeof k === 'string' && k);
  if (!list.length) return { deleted: [] };
  let out;
  try {
    const r = await secretsDeleteMany(list);
    for (const k of list) vaultedValues.delete(k);
    out = r || { deleted: list };
  } catch (e) {
    if (!isMissingRouteError(e)) throw e;
    for (const k of list) { try { await secretsDelete(k); } catch {} vaultedValues.delete(k); }
    out = { deleted: list };
  }
  await adoptVaultFingerprint();
  return out;
}

const LOGS = window.EmberControllers.logs;
const BYEDPI = window.EmberControllers.byedpi;
const ZAPRET_STRATEGIES = window.EmberControllers.ZAPRET_STRATEGIES || [];
const EP = window.EmberProfiles;
const ENGINES = ['v2ray', 'mozilla', 'lantern'];
const ENGINE_LABEL = { v2ray: 'V2Ray', mozilla: 'Mozilla', lantern: 'Lantern' };
/* BUILD 2071 (T-4): the SAME thresholds as pingChipHtml for the
 * text health marks (Home selected-config + fastest rows were
 * binary <=120 green / else amber, so a 500 ms config painted
 * amber on Home and red on every engine page). Rounded first,
 * exactly like the chip, so class and displayed number agree;
 * unmeasured/non-finite is 'unknown', never green. */
function pingHealth(ms) {
  /* BUILD 2072 (U-6): 0/negative is no-result, never green
   * Fast (Mozilla's ms>0 sentinel rule, now shared). */
  if (ms == null || ms === '' || typeof ms === 'boolean' ||
      Array.isArray(ms) || !Number.isFinite(Number(ms)) ||
      Number(ms) <= 0) {
    return { cls: 'h-no', label: 'Untested' };
  }
  const v = Math.round(Number(ms));
  if (v <= 120) return { cls: 'h-ok', label: 'Fast' };
  if (v < 400) return { cls: 'h-slow', label: 'Slow' };
  return { cls: 'h-bad', label: 'Very slow' };
}
/* BUILD 2067 fix ADV10-1 (adversarial round-10 High): a
 * profile's `engine` is a FACE ('v2ray' Xray core or
 * 'singbox' sing-box core); the state WORD for both faces
 * lives on 'v2ray' (ENGINES). Every word-level derivation
 * from a profile or from the persisted selection must map
 * face -> word first. The Servers kebab used to persist
 * selectedEngine='singbox' and call toggleConnect('singbox')
 * — a dead toggle (no branch matches; SingboxEngine start
 * without a config path throws) that poisoned Home
 * engineOf, the Ctrl+Alt+E shortcut and auto-connect until
 * an engine chip was re-picked, and its Disconnect label
 * stopped a live sing-box session outside the funnel
 * (trafficSession/hop/kill-switch cleanup never ran).
 * wordOfFace is the one mapping; selectedWordEngine reads
 * the persisted selection through it, so a store already
 * poisoned by the old kebab heals on read (boot also
 * re-persists the healed word). Genuine Xray/mozilla/
 * lantern values pass through unchanged. */
function wordOfFace(face) { return face === 'singbox' ? 'v2ray' : face; }
function profileWord(p) { return wordOfFace((p && p.engine) || 'v2ray'); }
function selectedWordEngine() {
  const w = wordOfFace(store.selectedEngine);
  return ENGINES.includes(w) ? w : 'mozilla';
}
let templates = {}, store = {}, meta = {}, currentScreen = 'home';
let serversFilter = 'all', serversQuery = '';

const DEMO_PROFILES = [
  { id: 'demo-1', name: 'Frankfurt — VLESS', protocol: 'vless', address: 'de.example.net', port: 443, security: 'tls', engine: 'v2ray', group: 'My servers', ping: 84 },
  { id: 'demo-2', name: 'Netherlands — Trojan', protocol: 'trojan', address: 'nl.example.net', port: 443, security: 'tls', engine: 'v2ray', group: 'My servers', ping: 96 },
  { id: 'demo-3', name: 'Plain HTTP proxy', protocol: 'http', address: 'proxy.example.net', port: 8080, security: 'none', engine: 'v2ray', group: 'My servers', ping: 121 },
];

/* Canonical settings (main.js DEFAULT_STATE.settings, camelCase).
 * SETTING_DEFAULTS mirrors main's defaults for keys an older state
 * file may lack; sniffing/fakeDns/routingPreset/domainStrategy are
 * renderer-consumed keys (the Xray config builder reads them) with
 * v2rayNG-matching defaults. */
const SETTING_DEFAULTS = {
  killSwitch: false, autoConnect: false, // BUILD 2063 (H-4): smartRouting dead key removed (no consumer, no row)
  byedpiHop: false, dailyProblemReport: false, appLock: false,
  // BUILD 2048 (scan F-17/F-15e): dead keys sessionBudget /
  // batteryReport / leakTestOnConnect (zero readers — the live
  // budget is sessionBudgetMb below) and the write-only
  // system-proxy key (no consumer ever existed) removed, mirroring
  // main.js DEFAULT_STATE.
  tunMode: true,
  mozillaBootstrap: 'off', // BUILD 2049 (Item 1): mirrors main.js DEFAULT_STATE.settings — the Mozilla bootstrap donor choice
  remoteDns: 'https://8.8.8.8/dns-query', localDns: '8.8.8.8', socksPort: 10808, // BUILD 2063 (C-2): v2rayNG verbatim
  startOnBoot: false, closeToTray: false,
  sniffing: true, fakeDns: false, routingPreset: 'global', domainStrategy: 'AsIs', // BUILD 2063 (C-1)
  dnsSplit: false, dnsHijack53: true, // BUILD 2086 (PattNG delta): dns-out hijack is PattNG/v2rayNG default shape, DEFAULT ON
  customRules: [], // BUILD 2063 (F-1): user routing rules, empty = preset only (mirror main.js)
  // 2042 Phase 3 (UI-S-A keys; consumers in profiles.js / controllers.js).
  // BUILD 2095 (scan Low 5): duplicate autoConnect/localDns keys removed.
  dnsPreset: 'google', dnsTransport: 'doh',
  listenAddress: '127.0.0.1', lanSharing: false, lanAuthUser: '',
  dpiLabEnabled: false, dpiLabStrategy: '',
  // UI-S-B2 keys (mirror main.js DEFAULT_STATE.settings).
  trafficAccounting: true, sessionBudgetMb: 0,
  subscriptionAutoUpdate: false, subRefreshHours: 24, hwid: '',
  globalShortcut: false,
  // BUILD 2062 (appearance/H-4): mirror of main.js DEFAULT_STATE.settings.
  autoReconnect: false, reconnectDelaySec: 10, reconnectAttempts: 3,
  inTunnelDnsOnly: false, clearLogOnExit: false, updateCheckOnLaunch: false,
  notifications: false, fragmentRandomGeometry: false,
  // BUILD 2063 (W-E, O-2): per-app routing, DEFAULT OFF (mirror main.js).
  perAppEnabled: false, perAppMode: 'exclude', perAppApps: [],
  // BUILD 2063 (W-F, H-4/F-5/lows): engine-section switches now wired
  // (mirror main.js). udpRelay/sniffHttp/sniffTls default ON = the
  // pre-2063 emitted shape + v2rayNG; everything Ember-added OFF.
  udpRelay: true, sniffHttp: true, sniffTls: true, sniffQuic: false,
  sniffRouteOnly: false, blockQuic: false,
  httpInbound: false, httpPort: 10811,
  muxXudpConcurrency: 0, muxXudpProxyUdp443: 'reject',
  poolEnabled: false, poolStrategy: 'leastPing', poolCount: 8,
  poolSubId: '', poolCatchAll: true,
  chainEnabled: false, chainProfileId: '',
  serversSort: 'group', webdavUrl: '', webdavUser: '',
  // FIX-ROUND2: the owner's standing exception (Android 2151) —
  // the connected-but-blocked alert ships DEFAULT ON, unlike
  // every other Ember-added feature. Consumer: blockedWatcher
  // in this file. (main.js DEFAULT_STATE.settings needs the same
  // key for the persisted default — coordinator wiring item.)
  connectedButBlocked: true,
  // BUILD 2105 smart features (owner-picked 15) — ALL default OFF;
  // consumer: renderer/smart-features.js (mirror main.js).
  smartExitTimeMachine: false, smartConfigDna: false, smartSilentGuardian: false,
  smartEnergy: false, smartRouteMap: false, smartRescueQr: false,
  smartNetworkMode: false, smartGraveyard: false, smartCallSafe: false,
  smartGamePingLock: false, smartConfigWeather: false, smartStealthSchedule: false,
  smartExitPassport: false, smartOfflineVault: false, smartSelfHealSub: false,
};
function settingGet(key) {
  const s = store.settings || {};
  return s[key] !== undefined ? s[key] : SETTING_DEFAULTS[key];
}
async function persistSetting(key, value) {
  store.settings = store.settings || {};
  const had2098 = Object.prototype.hasOwnProperty.call(store.settings, key);
  const prev2098 = store.settings[key];
  store.settings[key] = value;
  window.__emberSettings = store.settings;
  try {
    await storeSet('settings', store.settings);
  } catch (e) {
    /* BUILD 2098 (scan Low): rollback the in-memory value too —
     * the optimistic toggle repainted the old state while
     * settingGet kept returning the new one, so the next tap
     * read the wrong state. Only roll back if nobody newer
     * wrote the key meanwhile. */
    if (store.settings[key] === value) {
      if (had2098) store.settings[key] = prev2098;
      else delete store.settings[key];
      window.__emberSettings = store.settings;
    }
    throw e;
  }
}
/* BUILD 2105: smart-features hooks — the ONE seam between app.js
 * and renderer/smart-features.js. Read-only observation + the
 * existing selection/connect funnels; no new connect path. */
function smartHooks2105() {
  return {
    getStore: () => store, settingGet, persistSetting, storeSet, esc,
    selectedProfile, countryCodeOf, pingProfileInto, persistProfiles,
    showProfileQr, emberPrompt, emberConfirm, showSvcNote, showSvcError,
    toggleConnect, engineState,
    selectProfile: async (p) => {
      store.selectedProfileId = p.id;
      await storeSet('selectedProfileId', p.id);
      const word = profileWord(p);
      store.selectedEngine = word;
      await storeSet('selectedEngine', word);
    },
    sessionSnapshot: () => {
      const eng = ['v2ray', 'mozilla', 'lantern'].find(e => isConnectedWord(engineState.get(e))) || null;
      const hop = settingGet('chainEnabled') === true
        ? (store.profiles || []).find(x => x && x.id === settingGet('chainProfileId')) : null;
      return { trafficSession, startedAt: eng ? (sessionStartByEngine[eng] || null) : null,
        exitIp: (typeof window !== 'undefined' && window.__emberExitIp) || null,
        chainName: hop ? hop.name : null, pool: settingGet('poolEnabled') === true,
        engineWord: eng, engineLabel: eng ? (ENGINE_LABEL[eng] || eng) : null };
    },
    importVaultPayload: async (payload) => {
      if (!payload || !Array.isArray(payload.profiles)) throw new Error('Vault payload has no profiles.');
      const incoming = payload.profiles.filter(x => x && x.id && x.name);
      const have = new Set((store.profiles || []).map(x => x.id));
      const fresh = incoming.filter(x => !have.has(x.id));
      store.profiles = [...(store.profiles || []), ...fresh];
      if (payload.settings && typeof payload.settings === 'object') {
        store.settings = Object.assign({}, store.settings, payload.settings);
        window.__emberSettings = store.settings;
        await storeSet('settings', store.settings);
      }
      await persistProfiles();
      return 'Vault imported: ' + fresh.length + ' new config(s), ' +
        (incoming.length - fresh.length) + ' already present.';
    },
  };
}
function smart2105() {
  return (typeof window !== 'undefined' && window.EmberSmart) || null;
}
/* BUILD 2062 (B-3) FIX-ROUND-1 (C-1/C-3): profiles are persisted
 * WITHOUT credentials — but ONLY after the vault write is verified.
 * The old shape swallowed vault failures and then overwrote
 * ember-state.json with the credential-stripped form, destroying
 * the only copy of the credential. Now: all changed secrets go to
 * the vault in ONE bulk write (secretSetMany — one
 * read/modify/write, and unchanged secrets are not re-written at
 * all, so a single ping costs no vault I/O); the public form is
 * persisted only after the write verifies, and every profile whose
 * vault write did NOT verify keeps its credentials INLINE in the
 * state file with a loud error — a plaintext credential the user
 * still has beats a vaulted credential that never existed. Returns
 * true when every secret verified, false when any was kept inline.
 * On a clean persist, orphaned cred:* vault entries (profiles that
 * no longer exist) are swept (C-2 backstop). */
/* BUILD 2062 FIX (review R2-W6): persists are serialised through
 * one promise chain. Two overlapping persistProfiles() calls could
 * interleave at the vault await and the stale one would win on
 * disk (B's state change lost from the state file until the next
 * persist healed it — a crash in between lost it for good). Each
 * queued run re-reads store.profiles / store.subscriptions when
 * it runs, so no update is lost; a failed run never blocks the
 * chain (the chain swallows rejections, the caller still sees
 * its own run's result). No persist ever calls another persist,
 * so the chain cannot deadlock on re-entrancy. */
let persistChain = Promise.resolve();
function serializePersist(fn) {
  const run = persistChain.then(fn, fn);
  persistChain = run.catch(() => {});
  return run;
}
/* REPAIR 2092 (lane C, M3): splitProfileSecrets measured
 * ~318 ms for 5,215 profiles (deep credential walk) and ran
 * on EVERY persist — traffic persists every 10 s froze the
 * renderer ~0.3 s each time with a DarkPX-class store. Cache
 * the split per profile object, fingerprinted by the
 * profile's own JSON (5.5 ms for 5,215): any in-place
 * mutation (ping, traffic counters, edit) changes the
 * fingerprint and re-splits only that profile. The cached
 * pub is never mutated by callers except the vault-failure
 * merge below, which invalidates the entry. */
const splitCache2092 = new WeakMap();
let lastOrphanSweep2092 = { at: 0, count: -1 };
function splitCached2092(p) {
  let fp = null;
  try { fp = JSON.stringify(p); } catch { fp = null; }
  if (fp !== null) {
    const hit = splitCache2092.get(p);
    if (hit && hit.fp === fp) return hit;
  }
  const { pub, secrets } = EP.splitProfileSecrets(p);
  const entry = { fp, pub, secrets,
    secretsJson: Object.keys(secrets).length ? JSON.stringify(secrets) : null };
  if (fp !== null) splitCache2092.set(p, entry);
  return entry;
}
async function persistProfiles() {
  return serializePersist(async () => {
  const storeAtStart = store;
  const list = store.profiles || [];
  const pairs = [];
  const toWrite = {};
  for (const p of list) {
    const entry = splitCached2092(p);
    pairs.push({ p, pub: entry.pub, secrets: entry.secrets });
    if (entry.secretsJson !== null) toWrite[entry.pub.credRef] = entry.secretsJson;
  }
  let failedKeys = new Set();
  let vaultError = null;
  try {
    const r = await vaultPutMany(toWrite);
    failedKeys = new Set(r.failed || []);
  } catch (e) { vaultError = e; failedKeys = new Set(Object.keys(toWrite)); }
  /* ADV13-1: the snapshot above predates the vault await —
   * a profile deleted in that window must not revive on
   * disk (a crash before the delete's own queued persist
   * would resurrect it). Filter to current identity
   * before storeSet; profiles ADDED in the window are not
   * in the snapshot and ride their own queued persist
   * (serialised behind this one), which re-reads the
   * store. A restore swaps the whole store object — it
   * owns the state now, so this stale persist writes
   * nothing at all. */
  if (store !== storeAtStart) return true;
  const currentProfiles = store.profiles || [];
  /* REPAIR 2092 (M3): Set membership — includes() was O(n^2)
   * (27M comparisons at 5,215 profiles, ~8 ms measured). */
  const liveSet = new Set(currentProfiles);
  const livePairs = pairs.filter(({ p }) => liveSet.has(p));
  if (failedKeys.size || vaultError) {
    for (const { p, pub, secrets } of livePairs) {
      if (secrets && Object.keys(secrets).length && failedKeys.has(pub.credRef)) {
        const merged = EP.mergeProfileSecrets(pub, secrets);
        Object.keys(merged).forEach(k => { pub[k] = merged[k]; });
        splitCache2092.delete(p); // pub mutated: cache entry invalid
      }
    }
    showSvcError(new Error('The encrypted vault could not be written' + (vaultError ? ' (' + String(vaultError.message || vaultError) + ')' : '') + ' — credentials stay in the local state file until the vault works again.'));
  }
  await storeSet('profiles', livePairs.map(x => x.pub));
  /* REPAIR 2092 (M3): orphan sweep is a key-list round-trip;
   * run it when the profile count moved or every 5 min, not
   * on every traffic persist. */
  if (!failedKeys.size && !vaultError &&
      (livePairs.length !== lastOrphanSweep2092.count ||
       Date.now() - lastOrphanSweep2092.at >= 5 * 60 * 1000)) {
    lastOrphanSweep2092 = { at: Date.now(), count: livePairs.length };
    await sweepOrphanVaultCredentials();
  }
  return !(failedKeys.size || vaultError);
  });
}
/* BUILD 2062 FIX (C-2): sweep vault entries for profiles that no
 * longer exist. Best-effort, never throws; skipped entirely when
 * the key list cannot be read or the vault reports corrupt (an
 * empty list from a corrupt file is not evidence of orphans). */
async function sweepOrphanVaultCredentials() {
  try {
    const r = await secretsListKeys();
    if (!r || r.corrupt || !Array.isArray(r.keys)) return;
    const live = new Set((store.profiles || []).map(p => 'cred:' + String(p.id || '')));
    const orphans = r.keys.filter(k => typeof k === 'string' && k.indexOf('cred:') === 0 && !live.has(k));
    if (orphans.length) await vaultDeleteMany(orphans);
  } catch {}
}
/* Delete one profile's vault entry (called when the profile itself
 * is deleted; a stale vault entry would otherwise keep the
 * credential on disk after the profile is gone). */
async function deleteProfileCredentials(id) {
  vaultedValues.delete('cred:' + String(id || ''));
  try { await secretsDelete('cred:' + String(id || '')); } catch {}
}
/* BUILD 2062 FIX (C-2): delete many profiles' vault entries in one
 * bulk call (the subscription-sync path drops thousands at once). */
async function deleteManyProfileCredentials(ids) {
  const keys = (ids || []).map(id => 'cred:' + String(id || ''));
  if (!keys.length) return;
  try { await vaultDeleteMany(keys); }
  catch { for (const k of keys) { try { await secretsDelete(k); } catch {} vaultedValues.delete(k); } }
}
/* ADV16-1 delete-by-id sibling: Delete removes ONE
 * occurrence — the clicked object, else the first
 * same-id entry. The old filter(x => x.id !== p.id)
 * removed every duplicate copy (pre-ADV16-1 stores can
 * already hold them) and its credential, so cleaning
 * up one duplicate row destroyed the config. The
 * credential, the registry member and the selection
 * are touched only when no same-id copy remains;
 * with a copy left, selection by id still names it.
 * The splice is synchronous (SA-0c: before any await)
 * so no racing sync sees the deleted profile live. */
async function removeOneProfile(p) {
  const list = store.profiles || [];
  let idx = list.indexOf(p);
  if (idx < 0 && p && p.id) idx = list.findIndex(x => x && x.id === p.id);
  if (idx < 0) return false;
  const removedEntry = list[idx];
  list.splice(idx, 1);
  store.profiles = list;
  const remains = !!(p && p.id &&
    list.some(x => x && x.id === p.id));
  /* ADV17-1: forget by identity too, regardless of
   * id — an id-less adopted member ref survived the
   * id-only forget and the next failed Update-all
   * resurrected the deleted profile (store, disk and
   * re-vaulted credential). The exact deleted object
   * always leaves the member lists (even when a
   * same-id copy remains: that copy re-adopts on the
   * next paint instead of the card painting the
   * deleted object's stale fields); the id-based
   * forget, credential and selection run only when
   * no same-id copy remains. */
  const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
  if (S && typeof S.forgetProfileRef === 'function') {
    try { if (p) S.forgetProfileRef(p); } catch {}
    try { if (removedEntry && removedEntry !== p) S.forgetProfileRef(removedEntry); } catch {}
  }
  if (!remains) {
    if (S && typeof S.forgetProfile === 'function' && p && p.id) {
      try { S.forgetProfile(p.id); } catch {}
    }
    if (p && p.id) await deleteProfileCredentials(p.id);
    if (p && store.selectedProfileId === p.id) {
      store.selectedProfileId = list.length ? list[0].id : null;
      await storeSet('selectedProfileId', store.selectedProfileId);
    }
  }
  await persistProfiles();
  return true;
}
/* BUILD 2062 (B-3) FIX-ROUND-1 (C-1): boot rehydration + migration,
 * two-phase. For each stored profile: if it carries a credRef, read
 * the secrets from the vault and merge them into the in-memory
 * profile (and remember the confirmed value, so the first persist
 * does not re-write unchanged secrets); if it still carries
 * credentials inline (pre-2062 store), those ARE the secrets — the
 * merge keeps them in memory. The migration write goes through
 * persistProfiles()/persistSubscriptions(), which vault + VERIFY
 * before stripping: a failed vault write leaves the inline
 * credentials in the state file (nothing is destroyed) and the
 * migration simply retries on the next boot. Returns nothing;
 * failures leave the profile credential-less in memory (connect
 * then fails with a plain sentence) rather than breaking boot. */
async function rehydrateProfileCredentials() {
  const list = store.profiles || [];
  let migrated = false;
  /* BUILD 2099 (hang fix): ONE bulk vault read for every credRef.
   * The old loop awaited a separate HTTP round-trip per profile
   * BEFORE first paint — thousands of serialized requests with a
   * big subscription, the app sitting Not Responding. Main
   * decrypts in yielding slices; the merge loop below yields too.
   * A bulk failure falls back to the old per-key reads (slower,
   * never lossy). */
  let bulkValues = null;
  const credRefs = [];
  for (const p of list) if (p.credRef) credRefs.push(String(p.credRef));
  if (credRefs.length) {
    try {
      const r = await secretsGetMany(credRefs);
      if (r && r.values && typeof r.values === 'object') bulkValues = r.values;
    } catch { bulkValues = null; }
  }
  let merged2099 = 0;
  for (const p of list) {
    let secrets = null;
    if (p.credRef) {
      try {
        const raw = bulkValues ? bulkValues[String(p.credRef)]
          : await secretsGet(String(p.credRef));
        if (typeof raw === 'string' && raw) { secrets = JSON.parse(raw); vaultedValues.set(String(p.credRef), raw); }
      } catch { secrets = null; }
    }
    if (++merged2099 % 512 === 0) await new Promise(r => setTimeout(r, 0));
    const inline = EP.profileSecretsOf(p);
    if (Object.keys(inline).length) { secrets = Object.assign({}, secrets || {}, inline); migrated = true; }
    if (secrets && Object.keys(secrets).length) {
      const merged = EP.mergeProfileSecrets(p, secrets);
      Object.keys(merged).forEach(k => { p[k] = merged[k]; });
    }
  }
  // Migrate subscription URLs inline → vault, then strip — via
  // persistSubscriptions(), which keeps the URL inline when the
  // vault write does not verify (see its header). The flag only
  // records that an inline URL was SEEN; the strip happens in the
  // persist below, only on a verified vault write.
  for (const sub of (store.subscriptions || [])) {
    if (typeof sub.url === 'string' && sub.url) migrated = true;
    if (typeof sub.fallbackUrl === 'string' && sub.fallbackUrl) migrated = true;
  }
  if (migrated) {
    await persistProfiles().catch(() => {});
    await persistSubscriptions().catch(() => {});
  }
}

/* ---------- BUILD 2055 (WS3, P-1): the kill-switch driver ----------
 * settings.killSwitch (default OFF — the owner's default-OFF law)
 * guards a live tunnel session with persistent service-side rules:
 * while armed, traffic may leave only through the tunnel interface
 * (plus the engine/service executables, so the tunnel can
 * re-establish, and loopback). The renderer drives the service
 * through the fixed host contract — svc('killswitch.arm',
 * {engine}) / svc('killswitch.disarm', {}) / svc('killswitch.state',
 * {}) → {armed, interfaceIndex} — and follows USER INTENT exactly
 * (the Android CoreService semantics: protection holds on
 * UNEXPECTED death; only user intent releases it):
 *   - a covered engine stamps Connected → arm (the engineState
 *     listener registered in boot, next to the adoption listener);
 *   - a user-initiated disconnect of the LAST covered session
 *     (toggleConnect's disconnect paths call
 *     killSwitchUserDisconnected) → disarm;
 *   - an unexpected engine/proc death (wireServiceEvents'
 *     proc.exit handling in controllers.js) → NO disarm. That is
 *     the point of the feature;
 *   - the Settings toggle flipped ON while a covered session is
 *     Connected → arm for that session; flipped OFF → disarm
 *     (killSwitchOnToggleFlip, called from wireToggles right after
 *     the standard persistSetting);
 *   - at shell start, a stale armed state with no live covered
 *     session is released (killSwitchReconcileOnBoot) — a previous
 *     life may have died holding it.
 * Coverage is EXACTLY the engines the host can resolve a tunnel
 * adapter index for. KILLSWITCH_ENGINES must match the host
 * resolver's coverage; an engine outside it is never armed, its
 * disconnect never disarms, and the Settings copy says so plainly. */
/* BUILD 2063 (W-E, H-3): Lantern is covered too — the host
 * identifies its adapter by baseline diff (integration.js
 * identifyLanternAdapter) and refuses by name when it cannot;
 * killSwitchArm surfaces that refusal, so an unprotected
 * Lantern session is never silent. */
const KILLSWITCH_ENGINES = ['v2ray', 'mozilla', 'lantern'];
function killSwitchCovered(engine) { return KILLSWITCH_ENGINES.includes(engine); }
function killSwitchAnyCoveredLive() {
  return KILLSWITCH_ENGINES.some(e => isConnectedWord(engineState.get(e)));
}
/* Connect-window phase per engine: 'pending' (armed at connect
 * START with the Go helper's arm-pending ruleset — engine
 * programs + loopback only, everything else blocked, no
 * interface permit because the adapter does not exist yet) or
 * 'armed' (the full ruleset at Connected). The phase only ever
 * upgrades within a session: a Reconnecting word re-arms
 * pending underneath, but the phase stays 'armed', so an
 * unexpected death still holds protection. A session that ends
 * Idle/Failed while still only 'pending' never established a
 * tunnel: its guard is released (killSwitchOnWord), or a failed
 * connect would leave the machine blocked with no session to
 * disconnect. */
/* killSwitchArmFailed (REPAIR 2094 lane B, audit H2/M2):
 * engines whose last arm FAILED, so the Home proof row can
 * say NOT armed instead of reading the setting alone.
 * Cleared on a successful arm and on disarm. */
const killSwitchPhase = {}, killSwitchArmFailed = {}, killSwitchTeardownInFlight = {};
function killSwitchAnyCoveredBusy() {
  /* 'stopping' is a disconnect in progress, not a session to
   * protect — it must not hold the guard after user intent. */
  return KILLSWITCH_ENGINES.some(e => {
    const w = String(engineState.get(e) || '').trim().toLowerCase();
    return isConnectedWord(w) ||
      (isInFlightWord(w) && w !== 'stopping');
  });
}
/* BUILD 2055 (W7): EVERY kill-switch service call from this
 * driver (arm, disarm, state) goes through ONE serialized
 * promise chain, so calls land at the service in the order the
 * driver issued them — a fast disarm can never overtake a slow
 * in-flight arm from the toggle-flip path and leave the service
 * armed after the user's release already "ran". Each caller
 * gets its OWN promise (its own result / rejection, so every
 * existing error surface is unchanged); a failed call settles
 * the chain link but never breaks the chain for later calls. */
let killSwitchChain = Promise.resolve();
function killSwitchCall(method, params) {
  const run = killSwitchChain.then(() => svc(method, params));
  killSwitchChain = run.then(() => {}, () => {});
  return run;
}
async function killSwitchArm(engine, pending) {
  if (!killSwitchCovered(engine)) return true;
  if (settingGet('killSwitch') !== true) return true;
  try {
    /* REPAIR 2094 final5 (part 2): a live ByeDPI hop chains
     * through ciadpi for the whole session — declare it so
     * the full arm permits ciadpi instead of killing the hop
     * at Connected. */
    await killSwitchCall('killswitch.arm', pending ? { engine, pending: true }
      : { engine, hop: engine === 'v2ray' && settingGet('byedpiHop') === true });
    /* Phase stamps only AFTER the helper confirms — the old
     * shape stamped 'armed' before the await, so a failed arm
     * still read as protected everywhere the phase is read. */
    if (pending) {
      if (killSwitchPhase[engine] !== 'armed') killSwitchPhase[engine] = 'pending';
    } else killSwitchPhase[engine] = 'armed';
    delete killSwitchArmFailed[engine];
    shellLog('shell killswitch ' + (pending ? 'pending-armed (connect window)' : 'armed') +
      ' engine=' + engine);
    try { if (typeof paintHome === 'function') paintHome(); } catch {}
    return true;
  } catch (e) {
    /* Never silent, never claim protection: the failure is named
     * on the face's own error surface (Mozilla's page error line
     * via paintMozillaError, plus the sticky bar every face's
     * failures use — the mozillaAction shape). A pending guard
     * that DID land stays in force (phase stays 'pending': the
     * connect-window ruleset blocks everything but the engine,
     * so the session fails closed); with no guard held the
     * phase reads 'failed'. Callers decide teardown/refusal —
     * killSwitchGateConnect refuses the connect,
     * a full-arm failure disconnects a live session. */
    if (killSwitchPhase[engine] !== 'pending' &&
        killSwitchPhase[engine] !== 'armed') {
      killSwitchPhase[engine] = 'failed';
    }
    killSwitchArmFailed[engine] = true;
    const err = new Error('Kill switch could not be armed for ' + (ENGINE_LABEL[engine] || engine) +
      ' — this session is NOT protected by the kill switch: ' + (e && e.message ? e.message : String(e)));
    if (engine === 'mozilla') paintMozillaError(err);
    showSvcError(err);
    shellLog('shell killswitch ARM FAILED engine=' + engine + ' error=' + (e && e.message ? e.message : String(e)));
    try { if (typeof paintHome === 'function') paintHome(); } catch {}
    /* Full-arm failure on a LIVE session (Connected word,
     * boot adoption, Settings flip-on): fail closed by
     * disconnecting through the normal funnel (which also
     * releases the switch as user intent) instead of leaving
     * the session up unprotected — or, when a pending guard
     * is holding, blocked under a Connected word. Pending-arm
     * failure is the connect gate's refusal, never a teardown
     * of an attempt that has not started. Guarded against
     * re-entry: the disconnect's word transitions never arm. */
    if (!pending && typeof toggleConnect === 'function' &&
        typeof engineState !== 'undefined' &&
        isConnectedWord(engineState.get(engine)) &&
        !killSwitchTeardownInFlight[engine]) {
      killSwitchTeardownInFlight[engine] = true;
      shellLog('shell killswitch ARM FAILED on live session engine=' + engine +
        ' — disconnecting (fail closed)');
      Promise.resolve().then(() => toggleConnect(engine))
        .catch((te) => shellLog('shell killswitch fail-closed disconnect FAILED engine=' +
          engine + ' error=' + (te && te.message ? te.message : String(te))))
        .finally(() => { delete killSwitchTeardownInFlight[engine]; });
    }
    return false;
  }
}
/* REPAIR 2094 lane B (audit H2): the connect gate. When the
 * kill switch setting is ON, the pending (connect-window)
 * ruleset must LAND before any TUN/core/daemon connect work
 * starts — the word-transition listener alone raced the
 * connect paths, leaving a direct DNS/traffic window on
 * every connect and profile/engine switch. Arm failure
 * refuses the connect (fail closed): no core starts
 * unprotected under a setting that reads On. The listener's
 * own pending arm may already be queued on the serialized
 * chain; this call queues behind it as a confirming retry. */
async function killSwitchGateConnect(engine) {
  if (!killSwitchCovered(engine)) return;
  if (settingGet('killSwitch') !== true) return;
  const ok = await killSwitchArm(engine, true);
  if (!ok) {
    throw new Error('Kill switch is on but could not be armed for ' +
      (ENGINE_LABEL[engine] || engine) +
      ' — connect refused so traffic cannot leave unprotected. Turn the kill switch off in Settings to connect without it, or fix the cause above and retry.');
  }
}
/* REPAIR 2094 final4 L2: release a connect-window (pending)
 * guard whose attempt ended without connecting — but only when
 * no covered session is live or in flight. A phase of 'armed'
 * (a session that did connect) is NEVER released here:
 * unexpected death holds protection. The word listener calls
 * this on Idle/Failed; the Mozilla branch calls it on its
 * non-proceed returns, because a cancel during prepare paints
 * Idle while the donor face is still busy (the listener's
 * busy-check then holds the guard) and the donor's later Idle
 * carries no Mozilla phase to release — without this call the
 * pending ruleset would strand, blocking the machine with no
 * session to disconnect. A newer attempt is busy by word, so
 * its guard is never released from under it. */
function killSwitchReleasePendingIfIdle(engine, reason) {
  if (settingGet('killSwitch') !== true) return false;
  if (killSwitchPhase[engine] !== 'pending' &&
      killSwitchPhase[engine] !== 'failed') return false;
  if (killSwitchAnyCoveredBusy()) return false;
  /* REPAIR 2094 final5 (part 2): killSwitchDisarm clears
   * EVERY engine's phase — releasing this engine's pending
   * guard must never silently drop another engine's held
   * 'armed' guard (unexpected-death protection). */
  if (KILLSWITCH_ENGINES.some(e => e !== engine &&
      killSwitchPhase[e] === 'armed')) return false;
  delete killSwitchPhase[engine];
  killSwitchDisarm(reason).catch(() => {});
  return true;
}
/* REPAIR 2094 final5 M-1: release a prepare-window guard
 * (Prepare now / manual ping) once the prepare settles —
 * only when nothing covered is busy and no engine holds an
 * armed guard. The pending phase may sit on mozilla (the
 * gate) or v2ray (a toggle-flip arm during the donor
 * window); either way it is the prepare's guard to release,
 * never a live session's. */
function killSwitchReleasePrepareGuard(reason) {
  if (settingGet('killSwitch') !== true) return false;
  if (killSwitchAnyCoveredBusy()) return false;
  if (KILLSWITCH_ENGINES.some(e => killSwitchPhase[e] === 'armed')) return false;
  if (!KILLSWITCH_ENGINES.some(e =>
      killSwitchPhase[e] === 'pending' || killSwitchPhase[e] === 'failed')) return false;
  killSwitchDisarm(reason).catch(() => {});
  return true;
}
/* REPAIR 2094 final7 L-2: release a donor SPAWN-gate guard
 * and retire its ownership flag only when the guard is
 * actually gone (released here, or no pending/failed phase
 * remains). A refused release (a covered attempt is busy /
 * armed — the guard now protects THAT attempt) keeps the
 * flag, so the donor stop / a later settle retries instead
 * of the pending ruleset stranding with no owner. */
function killSwitchReleaseDonorSpawnGuard(reason) {
  const released = killSwitchReleasePrepareGuard(reason);
  if (released || !KILLSWITCH_ENGINES.some(e =>
      killSwitchPhase[e] === 'pending' || killSwitchPhase[e] === 'failed')) {
    mozillaDonorSpawnGuardArmed = false;
  }
  return released;
}
async function killSwitchDisarm(reason) {
  for (const e of KILLSWITCH_ENGINES) {
    delete killSwitchPhase[e];
    delete killSwitchArmFailed[e];
  }
  try {
    await killSwitchCall('killswitch.disarm', {});
    shellLog('shell killswitch disarmed (' + reason + ')');
  } catch (e) {
    showSvcError(new Error('Kill switch could not be disarmed (' + reason + ') — protection may still be holding: ' +
      (e && e.message ? e.message : String(e))));
    shellLog('shell killswitch DISARM FAILED (' + reason + ') error=' + (e && e.message ? e.message : String(e)));
  }
}
/* User intent: toggleConnect's disconnect paths call this AFTER
 * the engine's own stop has settled. An uncovered engine's
 * disconnect never disarms; a covered disconnect disarms only
 * when no other covered session is still Connected. */
async function killSwitchUserDisconnected(engine) {
  if (!killSwitchCovered(engine)) return;
  /* Nothing was armed while the setting is OFF (killSwitchArm
   * gates on it), so there is nothing to release — and a
   * needless disarm could paint a false "protection may still
   * be holding" error on a switch that was never on. */
  if (settingGet('killSwitch') !== true) return;
  if (killSwitchAnyCoveredBusy()) return;
  await killSwitchDisarm('user disconnect of ' + engine);
}
/* The Settings toggle flipped: ON arms for any live covered
 * session; OFF releases the switch outright (user intent). */
async function killSwitchOnToggleFlip(on) {
  if (!on) { await killSwitchDisarm('kill switch turned off in Settings'); return; }
  /* M-1: flipping ON during a Prepare/ping donor window
   * arms the pending guard for it (mozilla word is Idle,
   * so the loop below would miss it). */
  if (typeof mozillaPrepareFlights !== 'undefined' && mozillaPrepareFlights.size > 0 &&
      !isConnectedWord(engineState.get('mozilla'))) {
    await killSwitchArm('mozilla', true);
  }
  for (const e of KILLSWITCH_ENGINES) {
    if (isConnectedWord(engineState.get(e))) {
      await killSwitchArm(e);
    }
    else if (isInFlightWord(engineState.get(e)) &&
        String(engineState.get(e)).trim().toLowerCase() !== 'stopping') {
      await killSwitchArm(e, true);
    }
  }
}
/* Startup reconcile: no session is expected at a fresh start, so
 * an armed state found here is stale (a previous life died
 * holding it) and is released, with the release logged. A state
 * error is logged and never blocks startup. */
async function killSwitchReconcileOnBoot() {
  let st = null;
  try { st = await killSwitchCall('killswitch.state', {}); }
  catch (e) {
    shellLog('shell killswitch reconcile: state check failed: ' + (e && e.message ? e.message : String(e)));
    return;
  }
  if (st && (st.armed || st.pending) && !killSwitchAnyCoveredLive()) {
    try {
      await killSwitchCall('killswitch.disarm', {});
      shellLog('shell killswitch reconcile: released a stale kill switch left armed by a previous session — no live covered session at start');
    } catch (e) {
      shellLog('shell killswitch reconcile: stale release failed: ' + (e && e.message ? e.message : String(e)));
    }
  }
}

function route() {
  const h = (location.hash || '#/home').replace('#/', '');
  /* BUILD 2069 (owner: V2Ray pages were two, confusing — make
   * one): the Servers page is merged into the V2Ray page
   * (PattNG/v2rayNG shape: one grouped list, subscription
   * picker, per-subscription Ping). The old '#/servers' hash
   * stays as an alias landing on the merged page. */
  if (h === 'servers') return 'v2ray';
  return ['home', 'home-connected', ...ENGINES, 'settings', 'account', 'logs'].includes(h) ? h : 'home';
}
function engineOf(screen) {
  if (ENGINES.includes(screen)) return screen;
  if (screen === 'home' || screen === 'home-connected') return homeWordEngine();
  return null;
}
/* BUILD 2067 fix ADV12-1 (adversarial round-12 Medium):
 * Home is a GLOBAL surface (like the rail, ADV11-1), but
 * it derived from the SELECTED engine — connect V2Ray,
 * pick Mozilla in the rail, return Home and EXIT painted
 * "— · No tunnel", the route button offered Connect /
 * Mozilla and the hero stated no traffic is routed, while
 * the rail painted CONNECTED · V2Ray over the live
 * tunnel. The boot listener adopting selectedEngine on
 * Connected only covered connect-time; a later deliberate
 * pick re-opened it. Home (and the tab-page chrome, which
 * has no engine of its own) now derives from the LIVE
 * engine when any word is Connected — the rail's exact
 * derivation, shared here so the two global surfaces can
 * never disagree — else from an in-flight attempt (the
 * same false-disconnected shape one step earlier: V2Ray
 * Connecting + Mozilla picked painted Disconnected /
 * Connect Mozilla over the resolving attempt, inviting a
 * second connect; the route button now paints
 * Connecting… for the attempt engine and its click is
 * that attempt's deliberate cancel, exactly as on the
 * engine page; Stopping likewise names the engine being
 * stopped instead of a false idle). Connected beats
 * in-flight (a live tunnel is the trust fact; a second
 * engine connecting beside it is the switch transient
 * the rail already reports as the live one) — with the
 * one ADV13-2 exception below. Within a tier the
 * SELECTED engine wins when it carries the word; a
 * deliberate pick of a live engine likewise names that
 * engine.
 * Only when the selection carries no live/resolving word
 * does the first such engine (ENGINES order) derive.
 * The selected engine (ADV10-1 word-mapped) derives Home
 * only pre-connect, when nothing is live or resolving.
 * Engine pages keep their own engine (engineOf above):
 * their Connect is that engine's deliberate control.
 * Selected-labelled surfaces keep the selection even
 * while live (paintHome's Selected-config card, the
 * disconnected footer, Settings' engine section, the
 * Ctrl+Alt+E shortcut's documented selected-engine
 * toggle) — only the global status paint + its click
 * target follow the live session. */
function liveWordEngine() {
  const sel = selectedWordEngine();
  if (isConnectedWord(engineState.get(sel))) return sel;
  return ENGINES.find(e => isConnectedWord(engineState.get(e))) || null;
}
/* BUILD 2067 fix ADV13-2 + ADV14-3 (adversarial
 * round-14 Low): the Mozilla bootstrap donor window.
 * QA's within-tier selected-wins only covered
 * both-Connecting and both-Connected: in the real
 * sequence the donor V2Ray face reaches Connected
 * beside Mozilla Connecting, so the Connected tier
 * won outright, and the boot listener then adopted
 * selectedEngine='v2ray' on the donor transition —
 * Home/rail named the donor scaffolding and the
 * route button Disconnect killed it mid-bootstrap
 * instead of cancelling the Mozilla attempt the
 * user started. ADV13-2 inferred scaffolding from
 * the V2Ray word at Mozilla connect entry; ADV14-3
 * proved identity-by-absence wrong both ways: a
 * manual/auto-reconnect V2Ray connect during the
 * Mozilla flight (donor off/relay) was mislabelled
 * donor, and the Prepare-now / manual-ping-gate
 * donor windows (Mozilla Idle, no connect flight)
 * were uncovered — Home/rail named the donor,
 * route Disconnect killed it mid-prepare, adoption
 * stole selectedEngine. Identity now marks at
 * donor SPAWN, never borrowed: startV2rayDonorFace
 * sets v2rayDonorScaffolding (an identity token
 * naming the spawned face) immediately before
 * issuing the owned start — after the final
 * borrow/refuse recheck, synchronous config build
 * only between mark and issue, so the Connected
 * transition inside start() already sees it and no
 * user attempt can interleave or be joined. Borrow
 * and refuse paths never mark. The token clears
 * token-guarded on spawn failure, in
 * stopV2rayDonorFace's finally (face-identity
 * guarded), and in the boot word listener when the
 * v2ray word leaves Connected+in-flight (manual
 * disconnect/cancel/core death bypass the donor
 * stop hook) — a later genuine session is never
 * mislabelled. While the token stands, Home/tab
 * chrome/route click derive Mozilla and the boot
 * listener does not adopt the donor; the rail
 * paints by the Mozilla word (Connecting/Stopping
 * attempt, Idle prepare window, Connected session
 * with the donor secondary — never a false
 * CONNECTED Mozilla, protection still reads the
 * live fact). Mozilla Failed ends the window: a
 * leftover donor derives as live V2Ray so the user
 * can disconnect it (RB-2c). The predicate does
 * not require a live/in-flight v2ray word: the
 * mark-to-first-word gap is scaffolding too. */
let v2rayDonorScaffolding = null; // ADV14-3 identity token {face} | null
/* REPAIR 2094 final6 M-2: true when the donor SPAWN gate
 * (startV2rayDonorFace) armed the prepare-window guard
 * itself because no caller had — the donor stop then owns
 * releasing it. A funnel/gated-prepare guard never sets
 * this, so their release paths are untouched. */
let mozillaDonorSpawnGuardArmed = false;
function clearV2rayDonorScaffolding(token) {
  if (!token || v2rayDonorScaffolding === token) {
    v2rayDonorScaffolding = null;
  }
}
function mozillaBootstrapAttempt() {
  return !!(v2rayDonorScaffolding &&
    String(engineState.get('mozilla') || '').trim().toLowerCase() !== 'failed' &&
    String(engineState.get('v2ray') || '').trim().toLowerCase() !== 'failed');
}
/* BUILD 2067 fix ADV15-2 (adversarial round-15 Low):
 * the Prepare-now/ping-gate donor window outranked a
 * THIRD live engine — Lantern Connected, Mozilla Idle,
 * donor token standing: Home/tab/route derived Mozilla
 * PREPARING and the rail headlined Mozilla, hiding the
 * live Lantern tunnel and its Home Disconnect for the
 * whole prepare window (donor wait bound 60 s +
 * prepare). The prepare derivation now yields to a
 * Connected non-v2ray/non-mozilla engine: it is the
 * live trust fact and its Disconnect stays reachable;
 * the donor stays secondary (nav dot/tag, Mozilla
 * page's own Preparing paint) and the token/adoption
 * guard stand untouched. Connect-flight semantics are
 * preserved exactly: Mozilla Connecting/Starting/
 * Registering/Reconnecting/Stopping beside Lantern +
 * donor still derives Mozilla (route click cancels
 * the attempt the user started, ADV13-2), and Mozilla
 * Connected still names its own session with the
 * donor secondary (SB-2f). Only the Idle prepare
 * window — no Mozilla attempt, no Mozilla session —
 * yields, and only to a Connected third engine: a
 * merely Connecting Lantern does not preempt the
 * prepare paint, and donor-only prepare (no third
 * engine live) is unchanged (ADV14-3). */
function bootstrapPrepareYieldEngine() {
  if (!mozillaBootstrapAttempt()) return null;
  const mozillaWord = engineState.get('mozilla');
  if (isConnectedWord(mozillaWord) ||
      isInFlightWord(mozillaWord)) return null;
  return ENGINES.find(e => e !== 'v2ray' && e !== 'mozilla' &&
    isConnectedWord(engineState.get(e))) || null;
}
function homeWordEngine() {
  const prepareYield = bootstrapPrepareYieldEngine(); // ADV15-2
  if (prepareYield) return prepareYield;
  if (mozillaBootstrapAttempt()) return 'mozilla'; // ADV13-2
  const live = liveWordEngine();
  if (live) return live;
  /* BUILD 2089: an Unproven engine's core is LIVE — Home must
   * paint its Disconnect, never another engine's Connect over
   * the running core (owner: buttons unclear when connected). */
  const unproven = ENGINES.find(e =>
    String(engineState.get(e) || '').trim().toLowerCase() === 'unproven');
  if (unproven) return unproven;
  const sel = selectedWordEngine();
  if (isInFlightWord(engineState.get(sel))) return sel;
  return ENGINES.find(e => isInFlightWord(engineState.get(e))) || sel;
}
function esc(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])); }
/* BUILD 2047 (item 2): the in-flight state words — while an
 * engine carries one of these, the connect has NOT resolved and
 * the UI must say so unmistakably (pulsing card button + explicit
 * "Connecting… <Engine>" status line, painted by
 * paintConnectStatus / refreshConnectBar). */
const IN_FLIGHT_WORDS = ['starting', 'connecting', 'registering', 'reconnecting', 'stopping'];
function isInFlightWord(word) {
  return IN_FLIGHT_WORDS.includes(String(word || '').trim().toLowerCase());
}
/* BUILD 2047 (item 3): scroll + focus preservation across the
 * full-page render() path. render() replaces #app's innerHTML,
 * which used to throw Settings (and every other .content page)
 * back to scrollTop 0 on every tap that re-rendered. The state
 * is captured before the swap and restored after wiring, but
 * ONLY for a re-render of the same screen — a navigation to a
 * different screen still starts at the top, as it should. */
function captureScrollState() {
  const c = emberScroller2109();
  return {
    screen: currentScreen,
    top: c ? c.scrollTop : 0,
    activeId: (document.activeElement && document.activeElement.id) || null,
  };
}
function restoreScrollState(saved) {
  if (!saved || saved.screen !== currentScreen || !saved.top) return false;
  const c = emberScroller2109();
  if (!c) return false;
  c.scrollTop = saved.top;
  return true;
}
function disableWithReason(el, reason) {
  if (!el) return;
  el.classList.add('dis'); el.title = reason; el.style.cursor = 'not-allowed';
  el.onclick = null;
  /* BUILD 2102: a grey control must say why — aria + visible row text. */
  if (el.setAttribute) { el.setAttribute('aria-disabled', 'true'); el.setAttribute('aria-label', reason); }
  const row2102 = el.closest ? el.closest('.srow,.krow') : null;
  const desc2102 = row2102 ? row2102.querySelector('.d,.ds') : null;
  if (desc2102 && !desc2102.dataset.reasonShown2102) {
    desc2102.dataset.reasonShown2102 = '1';
    desc2102.textContent = (desc2102.textContent ? desc2102.textContent + ' ' : '') + 'Unavailable: ' + reason;
  }
}
/* BUILD 2071 (T-1): the inverse of disableWithReason. A control
 * its painter (re)binds must not keep the dead affordance an
 * earlier generic sweep stamped on it (.dis dim + not-allowed
 * cursor + "no action bound" title) — the V2Ray Add-configs
 * chips were clickable but presented dead. Clears exactly the
 * affordances disableWithReason sets, marks the element
 * painter-owned so later sweeps skip it, and restores the
 * pointer cursor. */
function enableBound(el) {
  if (!el) return;
  el.classList.remove('dis');
  if (el.removeAttribute) { el.removeAttribute('title'); el.removeAttribute('aria-disabled'); el.removeAttribute('aria-label'); } else el.title = '';
  if (el.getAttribute && el.getAttribute('tabindex') === '-1') el.setAttribute('tabindex', '0');
  el.style.cursor = 'pointer';
  if (el.dataset) el.dataset.emberWired = '1';
}

/* ---------- profiles ---------- */
function selectedProfile() {
  return (store.profiles || []).find(p => p.id === store.selectedProfileId) || null;
}
/* BUILD 2060 (D-I7): when the V2Ray page's subscription
 * picker has a selection (a subscription, not 'all'), the
 * connect path reads the selection from
 * EmberV2raySubs.visibleProfiles(): the store's own selection
 * wins when it is visible; otherwise the connect narrows to
 * the picked subscription's best measured profile (fastest
 * ping), else its first profile. The store's copy is
 * preferred when the same id is stored (it carries
 * engine/quarantine state). Returns null when the picker is
 * 'all' or the module is absent — the caller then falls back
 * to selectedProfile(). */
function selectedProfileFromPicker() {
  const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
  if (!S || typeof S.visibleProfiles !== 'function' || typeof S.getPicker !== 'function' || typeof S.bestOf !== 'function') return null;
  const picked = S.getPicker();
  if (!picked || picked === 'all') return null;
  const visible = S.visibleProfiles() || [];
  if (!visible.length) return null;
  const sel = selectedProfile();
  if (sel && visible.some((p) => p.id === sel.id)) return sel;
  const best = S.bestOf(picked);
  const candidate = (best && best.profile) || visible[0];
  if (!candidate) return null;
  return (store.profiles || []).find((p) => p.id === candidate.id) || candidate;
}
/* BUILD 2060 (D-I7): subscription updates feed fetched
 * profiles into store.profiles, so the connect path, the
 * V2Ray page and traffic accounting all see the same
 * profiles the V2Ray page pings. A refresh REPLACES that
 * subscription's members in the store (by subId) — it never
 * appends a second copy. Profiles the user imported by hand
 * (no subId) are never touched; a dangling selection is
 * re-pointed at the first stored profile. */
/* BUILD 2062 (H-1): traffic-counter carry-over. A refresh
 * re-parses subscription bodies into FRESH profile objects, which
 * used to reset every per-config upBytes/downBytes to zero ("Per-
 * config traffic counted and kept" silently reset on every
 * update). Before any replacement, carry the counters from the old
 * objects to the fresh ones by the same identity key selection
 * already uses (subId + name + address + port). */
function profileIdentityKey(p) {
  /* BUILD 2064 (M-1): custom identity includes the raw JSON
   * hash — same name/first-server customs are distinct. */
  if (EP.isCustomProfile && EP.isCustomProfile(p)) {
    return [p.subId || '', p.protocol, EP.customConfigHash(p.configText)].join('|');
  }
  return [p.subId || '', p.name || '', p.address || '', p.port || ''].join('|');
}
function carryTrafficCounters(freshList, oldList) {
  const byKey = new Map();
  for (const p of (oldList || [])) {
    const k = profileIdentityKey(p);
    if (!byKey.has(k)) byKey.set(k, p);
  }
  for (const p of (freshList || [])) {
    const old = byKey.get(profileIdentityKey(p));
    if (old) { p.upBytes = old.upBytes || 0; p.downBytes = old.downBytes || 0; }
  }
  return freshList;
}
/* BUILD 2064 fix F4 (adversarial L-b residual): group->record
 * quota sync must not clobber a FRESHER record. A group
 * fetched earlier this session used to overwrite a record
 * refreshed later via importSubscription on any quotaAt
 * mismatch. pickSubscriptionQuota decides freshness (the
 * same pick the card renders); only a group-side win (or a
 * tie) writes. Returns true when the record changed. */
function syncGroupQuotaToRecord(grp, rec) {
  if (!grp || !rec) return false;
  if (EP.pickSubscriptionQuota(grp, rec).source !== 'group') return false;
  const grpAt = Number(grp.quotaAt) || Number(grp.updatedAt) || 0;
  if (JSON.stringify(rec.quota || null) === JSON.stringify(grp.quota || null) &&
      (Number(rec.quotaAt) || 0) === grpAt) return false;
  rec.quota = grp.quota || null;
  rec.quotaAt = grpAt;
  return true;
}
/* ADV16-1: profile id IS identity in this store —
 * credRef is cred:<id>, selection is selectedProfileId,
 * the vault sweep keys on id — so two entries with one
 * non-empty id are one profile twice, never two
 * profiles. First occurrence wins (the store copy; an
 * adopted registry member is that same object/id).
 * Identity dedupe too: a legacy id-less profile adopted
 * as a member is the same object in both lists.
 * Distinct id-less profiles are never collapsed —
 * nothing proves they are the same profile. */
function dedupeProfilesById(list) {
  const seenIds = new Set(), seenRefs = new Set(), out = [];
  for (const p of (list || [])) {
    if (!p) continue;
    if (seenRefs.has(p)) continue;
    if (p.id && seenIds.has(p.id)) continue;
    seenRefs.add(p);
    if (p.id) seenIds.add(p.id);
    out.push(p);
  }
  return out;
}
async function syncSubsProfilesToStore() {
  const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
  if (!S || typeof S.allSubscriptions !== 'function' || typeof S.profilesOf !== 'function') return 0;
  /* BUILD 2060 (coordinator fix): a re-parse assigns fresh random
   * ids on every UPDATE, so the stored selectedProfileId used to
   * dangle and selection silently jumped to keep[0] — the user's
   * pick was lost on every refresh. Preserve the pick by identity
   * (subId + name + address + port) instead. */
  const selBefore = selectedProfile();
  const selKey = selBefore ? profileIdentityKey(selBefore) : null;
  const oldProfiles = store.profiles || [];
  /* ADV15-1: the registry holds only built-ins + legacy
   * localStorage subs — a subscription imported through
   * the app's own door is store-only (record + profiles,
   * never a registry entry), so this sync has no fresh
   * members for it and must preserve its profiles
   * verbatim. Keeping only !subId + registry members
   * made manual Update-all deterministically destroy
   * every imported subscription's profiles, and the
   * bulk delete below took their vault credentials too.
   * Store-only = a store record exists and no registry
   * entry does; a subId with neither is an orphan and
   * still drops, and a registry sub's old members still
   * drop in favour of its fresh/hydrated members. */
  const registrySubs = S.allSubscriptions() || [];
  const registryIds = new Set(registrySubs.map((s) => s && s.id));
  const storeSubIds = new Set((store.subscriptions || [])
    .filter(Boolean).map((x) => x.id));
  /* ADV16-1: a group-only profile (!subId, group ===
   * a registry sub's name — legacy shape or a manual
   * group named DarkPX/Ermao) is adopted by
   * hydrateFromStore as that sub's member. On a failed
   * fetch the member survives, so the !subId keep
   * clause AND the member push below each carried it:
   * +1 copy per failed Update-all, persisted,
   * self-amplifying after restart. Dedupe keep by id
   * (also heals copies already persisted) and exclude
   * member ids already kept. */
  const keep = dedupeProfilesById(oldProfiles.filter((p) => !p.subId ||
    (storeSubIds.has(p.subId) && !registryIds.has(p.subId))));
  /* ADV14-2: a non-built-in registry sub with no store
   * record was Removed (or never adopted) — syncing it
   * re-added profiles + credentials and the quota loop
   * recreated its record. Built-ins may legitimately
   * have no record and keep syncing. syncableSub below
   * re-reads the store per call: the quota loop runs
   * after awaits, so a Remove during the persist is
   * seen there too. */
  const syncableSub = (sub) => !!sub.builtin ||
    (store.subscriptions || []).some(x => x && x.id === sub.id);
  let added = 0;
  const keptIds = new Set(keep.filter((p) => p.id).map((p) => p.id));
  const keptRefs = new Set(keep);
  for (const sub of registrySubs) {
    if (!syncableSub(sub)) continue;
    const fresh = carryTrafficCounters(S.profilesOf(sub.id) || [], oldProfiles); // BUILD 2062 (H-1)
    for (const p of fresh) {
      if (!p || keptRefs.has(p) || (p.id && keptIds.has(p.id))) continue; // ADV16-1
      keptRefs.add(p);
      if (p.id) keptIds.add(p.id);
      keep.push(p);
      added++;
    }
  }
  store.profiles = keep;
  let reselected = false;
  if (selKey) {
    const same = keep.find((p) => profileIdentityKey(p) === selKey);
    if (same && same.id !== store.selectedProfileId) { store.selectedProfileId = same.id; reselected = true; }
  }
  if ((!store.selectedProfileId || !keep.some((p) => p.id === store.selectedProfileId)) && keep.length) {
    store.selectedProfileId = keep[0].id;
    reselected = true;
  }
  if (reselected) await storeSet('selectedProfileId', store.selectedProfileId);
  /* M-R10: persist FIRST, delete after — a crash between must
   * not leave old profiles on disk with credentials deleted.
   * Orphaned entries are swept by persistProfiles' backstop.
   * BUILD 2062 FIX (C-2): a re-parse assigns fresh ids, so the
   * replaced members' vault entries must go with them, or
   * every Update orphans ~5,215 cred:* entries — one bulk
   * call (the sweep is the backstop, not the plan).
   * ADV15-1: the drop set is computed AFTER the persist
   * against the CURRENT store, never from every old subId
   * profile. A failed registry fetch leaves hydrated
   * same-id members in keep — bulk-deleting their ids
   * stripped the credentials the persist had just
   * re-vaulted, leaving them credential-less after
   * restart — and store-only survivors (above) are live
   * profiles, not drops. Only an old subId profile whose
   * id is no longer in the store loses its credential;
   * the re-read also spares an id re-imported during the
   * persist await and still collects a survivor removed
   * in that window. */
  await persistProfiles();
  const liveIds = new Set((store.profiles || []).map((p) => p && p.id));
  const droppedIds = [...new Set(oldProfiles
    .filter((p) => p.subId && !liveIds.has(p.id))
    .map((p) => p.id))];
  if (droppedIds.length) await deleteManyProfileCredentials(droppedIds);
  /* BUILD 2064 (L-2): persist each fetched quota on its store
   * record — built-ins included (a record is created for a
   * built-in only when its panel actually sent a header, so
   * no phantom records appear). A fetch with no header clears
   * a stale quota. Only subs fetched this session (group with
   * updatedAt) write; untouched subs keep their record. */
  let quotaTouched = false;
  const quotaGroups = (typeof S.subscriptionGroups === 'function') ? (S.subscriptionGroups() || []) : [];
  for (const sub of S.allSubscriptions()) {
    if (!syncableSub(sub)) continue; // ADV14-2: no record recreation for a removed sub
    const grp = quotaGroups.find(g => g.id === sub.id) || null;
    if (grp && grp.updatedAt) {
      let rec = (store.subscriptions || []).find(x => x && x.id === sub.id);
      if (!rec && grp.quota) {
        rec = normalizeSubscription({ id: sub.id, name: sub.name, updatedAt: grp.updatedAt,
          hwid: '', autoUpdate: false, lastFetchedAt: grp.updatedAt });
        store.subscriptions = [...(store.subscriptions || []), rec];
      }
      if (syncGroupQuotaToRecord(grp, rec)) quotaTouched = true; // F4 L-b
    }
  }
  if (quotaTouched) await persistSubscriptions();
  if (currentScreen === 'v2ray') renderV2rayList();
  return added;
}
/* BUILD 2067 fix ADV10-2 (adversarial round-10 Medium):
 * face-aware selected-profile derivation. This used to
 * return the selected profile only when its face matched
 * the word exactly, else the FIRST Xray profile — so with
 * a sing-box profile selected (the normal row-click path)
 * Home SELECTED CONFIG / EXIT / session / map, the rail
 * sub-line, the route connect sub-line, the disconnected
 * footer, the V2Ray selected-config card and the V2Ray
 * Ping chip all named (and pinged) an unrelated Xray
 * profile while Connect ran the sing-box one. The 'v2ray'
 * word owns BOTH faces: the selected profile wins when it
 * runs on either face, and the fallback is the first
 * profile on either face. Other engines are unchanged.
 * Audit: every consumer is word-level (paint/ping/footer/
 * rail/route/card/donor+toggle fallback, where the spawn
 * then branches on p.engine itself) — none needs an
 * Xray-only profile; pool/chain/hop candidate filters
 * keep their own explicit sing-box exclusions. */
function selectedProfileFor(engine) {
  const faces = engine === 'v2ray' ? ['v2ray', 'singbox'] : [engine];
  const sel = selectedProfile();
  if (sel && faces.includes(sel.engine)) return sel;
  return (store.profiles || []).find(p => faces.includes(p.engine)) || null;
}
/* BUILD 2067 fix ADV11-1 (adversarial round-11 Medium):
 * connected paint derives from the SESSION, never the
 * selection. Every connected surface (EXIT/session/map,
 * rail sub, route connect sub, Home proof/session panel)
 * used selectedProfileFor, so connect A then click row B
 * (selection only, no reconnect) renamed the live exit to
 * B while the tunnel and trafficSession stayed A — exit
 * identity is the trust surface of a VPN. The picker-best
 * connect (selectedProfileFromPicker) had the same shape
 * with no reselect at all. connectedProfileFor is the one
 * session derivation for paint (and liveProfileSession /
 * v2raySessionProfile identity):
 *  - non-v2ray engines have no profile session (Mozilla's
 *    location pick restarts+reproves the core on the pick;
 *    Lantern's exit is the daemon's selected()) — null, so
 *    painters name the engine only, never a stray profile;
 *  - the attempt stamp (v2rayAttemptProfile, set by the
 *    toggle/donor after the connect profile is resolved,
 *    BEFORE the core start) wins while it stands: the
 *    Connected word paints inside start(), before the
 *    funnel assigns trafficSession, and a stale
 *    trafficSession from a dropped session must not shadow
 *    the reconnect attempt. The stamp is cleared
 *    token-guarded once trafficSession is assigned, on
 *    failure/cancel, and when the word leaves
 *    Connected+in-flight (boot listener);
 *  - else trafficSession's profile — or null when that
 *    profile was deleted: the session identity is known,
 *    so paint degrades to the engine label, never to the
 *    selected B;
 *  - else a boot-adopted session (no stamp, no
 *    trafficSession): the SELECTED profile, face-checked
 *    only — never selectedProfileFor's first-profile
 *    fallback, which would invent an exit. The boot
 *    listener stamps that identity at the Connected
 *    transition, so a later reselect cannot rename it;
 *    with no stampable identity (no/dangling selection, a
 *    legacy no-engine or non-face selected profile) it
 *    stamps an explicit UNKNOWN marker instead (ADV12-3):
 *    the derivation degrades to engine-only and a later
 *    select cannot rename a session whose identity was
 *    never known. The unknown marker is not an attempt,
 *    so a trafficSession identity appearing later (late
 *    core recovery) outranks it; an attempt stamp still
 *    outranks a stale trafficSession.
 * Selected-profile derivation remains for pre-connect
 * surfaces only (selected-config cards, Ping chip,
 * disconnected footer, idle route sub). trafficSession /
 * v2rayAttemptProfile are declared with the traffic
 * accounting below; this only runs after boot. */
function connectedProfileFor(engine) {
  if (engine !== 'v2ray') return null;
  const byId = (id) => {
    const p = (store.profiles || []).find(x => x.id === id);
    return (p && (p.engine === 'v2ray' || p.engine === 'singbox')) ? p : null;
  };
  if (v2rayAttemptProfile &&
      !(v2rayAttemptProfile.unknown &&
        trafficSession && trafficSession.engine === 'v2ray')) {
    return byId(v2rayAttemptProfile.profileId);
  }
  if (trafficSession && trafficSession.engine === 'v2ray') {
    return byId(trafficSession.profileId);
  }
  const sel = selectedProfile();
  return (sel && (sel.engine === 'v2ray' || sel.engine === 'singbox')) ? sel : null;
}
async function addProfiles(list) {
  store.profiles = [...(store.profiles || []), ...list];
  if (!store.selectedProfileId && list.length) {
    store.selectedProfileId = list[0].id;
    await storeSet('selectedProfileId', store.selectedProfileId);
  }
  await persistProfiles();
  if (currentScreen === 'v2ray') renderV2rayList();
}

/* ---------- import (B-3) ---------- */
async function importLinksText(text) {
  /* BUILD 2064 (M-1): pasted JSON — a full Xray config, a
   * single outbound, or an array of either — imports as
   * verbatim custom profile(s). Nothing is reduced to a
   * first outbound; bad entries are named, never dropped
   * silently. (QR payloads ride this same path.) */
  const trimmedImport = String(text || '').trim();
  if (trimmedImport.startsWith('{') || trimmedImport.startsWith('[')) {
    const parsed = EP.parseCustomJsonList(trimmedImport);
    /* JSON-lines also starts with '{': a whole-text syntax
     * failure falls through to the per-line path below. */
    if (parsed.profiles.length || !/valid JSON/.test(parsed.errors[0] || '')) {
    if (!parsed.profiles.length) throw new Error(parsed.errors[0] || 'Nothing importable in that JSON.');
    const deduped = EP.dedupeProfiles(parsed.profiles);
    await addProfiles(deduped.profiles);
    return deduped.profiles.length + ' custom config(s) imported' +
      (deduped.duplicates ? ' (' + deduped.duplicates + ' duplicate(s) skipped)' : '') +
      (parsed.errors.length ? ' — ' + parsed.errors.length + ' entr' +
        (parsed.errors.length === 1 ? 'y' : 'ies') + ' skipped: ' + parsed.errors[0] : '');
    }
  }
  /* BUILD 2062 (O-5): a pasted Clash YAML block (proxies:) imports
   * through the bundled YAML parser, not the link parser. */
  if (/^proxies\s*:/m.test(String(text || ''))) {
    const parsed = EP.parseClashYaml(text);
    if (!parsed.profiles.length) throw new Error(parsed.errors[0] || 'Nothing importable in that Clash file.');
    await addProfiles(parsed.profiles);
    return parsed.profiles.length + ' config(s) imported' + (parsed.duplicates ? ' (' + parsed.duplicates + ' duplicate(s) skipped)' : '') + (parsed.errors.length ? ' — ' + parsed.errors.length + ' entr' + (parsed.errors.length === 1 ? 'y' : 'ies') + ' skipped: ' + parsed.errors[0] : '');
  }
  const lines = String(text || '').split(/\r?\n/).map(s => s.trim()).filter(Boolean);
  const added = [], errs = [];
  for (const line of lines) {
    /* BUILD 2064 (M-1): a compact JSON line among links is a
     * custom config/outbound; its error never echoes it. */
    if (line.startsWith('{')) {
      try { added.push(EP.parseCustomJson(line)); }
      catch (e) { errs.push('JSON config: ' + e.message); }
      continue;
    }
    try { added.push(EP.parseLink(line)); } catch (e) { errs.push(e.message); }
  }
  if (!added.length) throw new Error(errs[0] || 'Nothing importable in that text.');
  /* BUILD 2062 (H-1): the same dedup as subscription bodies —
   * pasting one link twice must not create two configs. */
  const deduped = EP.dedupeProfiles(added);
  await addProfiles(deduped.profiles);
  return deduped.profiles.length + ' config(s) imported' + (deduped.duplicates ? ' (' + deduped.duplicates + ' duplicate(s) skipped)' : '') + (errs.length ? ' — ' + errs.length + ' line(s) skipped: ' + errs[0] : '');
}
/* Subscriptions (UI-S-B2 task 5): entries are
 * {id, name, url, updatedAt, hwid, autoUpdate, lastFetchedAt} —
 * the B2 fields are additive; older entries are extended in place
 * by normalizeSubscription. HWID mirrors Android exactly
 * (src2 sub_fetcher.dart): a non-empty hwid is sent as the
 * `x-hwid` request header — nothing else, no User-Agent games.
 * A subscription's own hwid wins; new subscriptions inherit the
 * global settings.hwid as their default. */
function normalizeSubscription(s) {
  if (!s || typeof s !== 'object') return s;
  if (s.hwid === undefined) s.hwid = '';
  if (s.autoUpdate === undefined) s.autoUpdate = false;
  if (s.lastFetchedAt === undefined) s.lastFetchedAt = s.updatedAt || 0;
  /* BUILD 2063 (F-4): per-subscription periodic auto-update
   * state (default OFF, 24 h interval). */
  if (s.autoIntervalHours === undefined) s.autoIntervalHours = 24;
  if (s.lastAutoAt === undefined) s.lastAutoAt = 0;
  if (s.nextAutoAt === undefined) s.nextAutoAt = 0;
  if (s.autoFailures === undefined) s.autoFailures = 0;
  if (s.lastAutoError === undefined) s.lastAutoError = '';
  /* BUILD 2064 (L-2): panel quota/expiry from the last fetch's
   * subscription-userinfo header; null = none reported. */
  if (s.quota === undefined) s.quota = null;
  if (s.quotaAt === undefined) s.quotaAt = 0; // F2 L-b: quota freshness
  return s;
}
async function fetchSubscriptionBody(url, hwid, opts) {
  // BUILD 2062 (O-3): the host v2ray.fetchSubscription verb honours
  // the certificate pin + fallback URL. When it is unavailable AND a
  // pin/fallback is set, fail loudly instead of fetching unpinned
  // through the plain fetch-text path.
  const o = opts || {};
  if (o.pin || o.fallbackUrl) {
    try {
      const r = await CTRLS.svc('v2ray.fetchSubscription', { url, hwid: hwid || '', pin: o.pin || '', fallbackUrl: o.fallbackUrl || '', fallbackPin: o.fallbackPin || '' });
      /* BUILD 2064 (L-2): {text, quota} — quota parsed from the
       * host fetch's subscription-userinfo header. */
      if (r && typeof r.text === 'string') {
        return { text: r.text, quota: EP.parseSubscriptionUserinfo(r.subscriptionUserinfo) };
      }
      throw new Error('Subscription fetch returned no text');
    } catch (e) {
      const m = String((e && e.message) || e);
      if (/Unknown service method|HTTP 404|HTTP 405|Cannot POST|not found/i.test(m)) {
        throw new Error('This subscription has a certificate pin / fallback URL, but the host fetch that checks them is not available in this build — fetch refused rather than unpinned.');
      }
      throw e;
    }
  }
  // The main-process fetch (no CORS limit on subscription hosts).
  const headers = hwid ? { 'x-hwid': hwid } : undefined;
  const r = await apiPost('/api/net/fetch-text', { url, headers });
  if (!r.ok) throw new Error('Subscription fetch failed: ' + r.error);
  /* BUILD 2064 (L-2): main surfaces only subscription-userinfo. */
  const hdr = r.headers && (r.headers['subscription-userinfo'] || r.headers['Subscription-Userinfo']);
  return { text: r.text, quota: EP.parseSubscriptionUserinfo(hdr) };
}
/* BUILD 2105 self-healing subscription (default OFF): extends the
 * existing fetch — direct, one direct retry, via the active V2Ray
 * SOCKS proxy, then the mirror/fallback URL — and reports the path.
 * Pin/fallback semantics of the once-fetch are preserved: a pinned
 * subscription never falls to an unpinned path. */
async function fetchSubscriptionBodyHealed2105(url, hwid, opts) {
  const o = opts || {};
  const smart = smart2105();
  if (!smart || settingGet('smartSelfHealSub') !== true) {
    return fetchSubscriptionBody(url, hwid, opts);
  }
  const fetchers = [
    { path: 'direct', run: () => fetchSubscriptionBody(url, hwid, opts) },
    { path: 'direct-retry', run: () => fetchSubscriptionBody(url, hwid, opts) },
  ];
  if (!o.pin && isConnectedWord(engineState.get('v2ray'))) {
    fetchers.push({ path: 'via-proxy', run: async () => {
      const r = await apiPost('/api/net/fetch-text-via-socks',
        { socksPort: Number(settingGet('socksPort')) || 10808, url,
          capBytes: 16 * 1024 * 1024, timeoutMs: 60000,
          headers: hwid ? { 'x-hwid': hwid } : undefined });
      if (!r || !r.ok || typeof r.text !== 'string') {
        throw new Error('Subscription fetch via proxy failed: ' + ((r && r.error) || 'no text'));
      }
      const hdr = r.headers && (r.headers['subscription-userinfo'] || r.headers['Subscription-Userinfo']);
      return { text: r.text, quota: EP.parseSubscriptionUserinfo(hdr) };
    } });
  }
  if (o.fallbackUrl && !o.fallbackPin) {
    fetchers.push({ path: 'mirror', run: () =>
      fetchSubscriptionBody(o.fallbackUrl, hwid, {}) });
  }
  const healed = await smart.healFetch(fetchers);
  try { smart.noteSubHeal(healed.path, healed.tried); } catch {}
  return healed.result;
}
/* BUILD 2062 (B-3): subscription URLs may carry tokens, so they are
 * credentials too — they live in the DPAPI vault under 'suburl:<id>'
 * and NEVER in ember-state.json. store.subscriptions keeps
 * {id, name, updatedAt, hwid, autoUpdate, lastFetchedAt} only.
 * subscriptionUrl(sub) resolves the fetch URL (vault first, legacy
 * inline url second); persistSubscriptions() vaults + strips. */
async function subscriptionUrl(sub) {
  if (!sub) return '';
  if (typeof sub.url === 'string' && sub.url) return sub.url;
  try {
    const v = await secretsGet('suburl:' + String(sub.id || ''));
    if (typeof v === 'string' && v) return v;
  } catch {}
  return '';
}
/* BUILD 2062 (B-3) FIX-ROUND-1 (C-1): subscription URLs are
 * vaulted under 'suburl:<id>' (fallback under 'suburlfb:<id>') in
 * ONE bulk write, verified before stripping — the same rule as
 * persistProfiles: a URL whose vault write did not verify STAYS
 * inline in the state record with a loud error, never silently
 * dropped. Returns true when every URL verified. */
async function persistSubscriptions() {
  return serializePersist(async () => {
  const storeAtStart = store;
  const subs = store.subscriptions || [];
  const pairs = [];
  const toWrite = {};
  for (const sub of subs) {
    const pub = Object.assign({}, sub);
    /* BUILD 2063 (NEW-1 sibling): scrub a URL-shaped name (legacy
     * name = url) out of the persisted record and out of profile
     * groups that copied it — the URL itself is vaulted below. */
    let nameScrubbed = false;
    if (typeof pub.name === 'string' && /^https?:\/\//i.test(pub.name)) {
      const oldName = pub.name;
      pub.name = safeSubscriptionName(oldName, '');
      nameScrubbed = true;
      let groupFixed = false;
      for (const prof of (store.profiles || [])) {
        if (prof.group === oldName) { prof.group = pub.name; groupFixed = true; }
      }
      if (groupFixed) persistProfiles().catch(() => {});
    }
    if (typeof sub.url === 'string' && sub.url) toWrite['suburl:' + String(sub.id || '')] = sub.url;
    if (typeof sub.fallbackUrl === 'string' && sub.fallbackUrl) toWrite['suburlfb:' + String(sub.id || '')] = sub.fallbackUrl;
    pairs.push({ sub, pub, nameScrubbed });
  }
  let failedKeys = new Set();
  let vaultError = null;
  try {
    const r = await vaultPutMany(toWrite);
    failedKeys = new Set(r.failed || []);
  } catch (e) { vaultError = e; failedKeys = new Set(Object.keys(toWrite)); }
  /* ADV13-1: the snapshot predates the vault await — a
   * subscription deleted in that window was resurrected
   * by the assign below (and its URL re-vaulted by the
   * write above, after the delete's own vault delete).
   * Filter the snapshot to current identity before any
   * assign/storeSet, preserve records added in the
   * window (extras — their own queued persist vaults
   * their URLs, so they stay out of this storeSet), and
   * vault-delete the dropped pairs' URL keys when no
   * current record carries that id (a delete-then-re-add
   * or restore copy with the same id keeps its URL).
   * The assign keeps the LIVE records, not the pub
   * copies: swapping in copies broke every identity
   * membership guard holding a record across a persist
   * (QB/ADV13-1) and discarded field updates made in
   * the window. Strip confirmed URLs off the live
   * record in place instead — same stripped shape the
   * pub copy used to impose. A restore swaps the whole
   * store object and owns the state; write nothing. */
  if (store !== storeAtStart) return true;
  const currentSubs = store.subscriptions || [];
  const livePairs = pairs.filter(({ sub }) => currentSubs.includes(sub));
  const droppedPairs = pairs.filter(({ sub }) => !currentSubs.includes(sub));
  const extras = currentSubs.filter(x => !pairs.some(({ sub }) => sub === x));
  for (const { sub, pub, nameScrubbed } of livePairs) {
    const urlKey = 'suburl:' + String(sub.id || '');
    const fbKey = 'suburlfb:' + String(sub.id || '');
    // Strip only what the vault confirmed; a failed URL stays
    // inline (and the in-memory record keeps working).
    if (failedKeys.has(urlKey)) { if (typeof sub.url === 'string') pub.url = sub.url; }
    else { delete pub.url; delete sub.url; }
    if (failedKeys.has(fbKey)) { if (typeof sub.fallbackUrl === 'string') pub.fallbackUrl = sub.fallbackUrl; }
    else { delete pub.fallbackUrl; delete sub.fallbackUrl; }
    if (nameScrubbed) sub.name = pub.name;
  }
  if (failedKeys.size || vaultError) {
    showSvcError(new Error('The encrypted vault could not be written' + (vaultError ? ' (' + String(vaultError.message || vaultError) + ')' : '') + ' — subscription URLs stay in the local state file until the vault works again.'));
  }
  const pubs = livePairs.map(x => x.pub);
  store.subscriptions = [...livePairs.map(x => x.sub), ...extras];
  await storeSet('subscriptions', pubs);
  const orphanKeys = [];
  for (const { sub } of droppedPairs) {
    if (currentSubs.some(x => x && x.id === sub.id)) continue;
    orphanKeys.push('suburl:' + String(sub.id || ''), 'suburlfb:' + String(sub.id || ''));
  }
  if (orphanKeys.length) await vaultDeleteMany(orphanKeys).catch(() => {});
  return !(failedKeys.size || vaultError);
  });
}
/* Resolve a subscription's vaulted fallback URL ('' when none). */
async function subscriptionFallbackUrl(sub) {
  if (!sub) return '';
  if (typeof sub.fallbackUrl === 'string' && sub.fallbackUrl) return sub.fallbackUrl;
  try {
    const v = await secretsGet('suburlfb:' + String(sub.id || ''));
    if (typeof v === 'string' && v) return v;
  } catch {}
  return '';
}
/* BUILD 2063 (NEW-5): a plain-http subscription URL travels
 * unencrypted — and it may carry a token. Never silent: the
 * user confirms once at add time. Returns false to abort. */
async function confirmPlainHttpSubscription(url) {
  if (!/^http:\/\//i.test(String(url || ''))) return true;
  return emberConfirm('This subscription URL uses plain http, not https. ' +
    'The URL itself (which may carry a private token) and the config list will travel unencrypted, ' +
    'and a certificate pin cannot be checked. Add it anyway?');
}
async function importSubscription(url, existing) {
  /* BUILD 2062 FIX (scan M-3): re-adding a URL that is already a
   * subscription refetches THAT subscription instead of creating
   * a second record for the same URL. The stored URL is resolved
   * from the vault (subscriptionUrl), so a vaulted URL is caught
   * too — the same gap as v2ray-subs addSubscription. */
  if (!existing && url) {
    for (const s of (store.subscriptions || [])) {
      if (s && (await subscriptionUrl(s)) === url) { existing = s; break; }
    }
  }
  const sub = existing ? normalizeSubscription(existing)
    : { id: 'sub-' + Date.now(), name: safeSubscriptionName('', url), updatedAt: 0, pin: '',
        hwid: settingGet('hwid') || '', autoUpdate: false, lastFetchedAt: 0 };
  // A refetch resolves the vaulted URL when the caller did not pass one.
  if (!url) url = await subscriptionUrl(sub);
  if (!url) throw new Error('Subscription "' + sub.name + '" has no URL stored — add it again.');
  const fallbackUrl = await subscriptionFallbackUrl(sub);
  const fetchedSub = await fetchSubscriptionBodyHealed2105(url, sub.hwid || '', { pin: sub.pin || '', fallbackUrl, fallbackPin: sub.fallbackPin || '' });
  /* ADV13-1: QB guarded the callers before this fetch,
   * but the fetch itself is the long await — a
   * subscription deleted while it was held was
   * re-imported as orphaned profiles under the dead
   * subId, credentials re-vaulted, while the record
   * stayed deleted. Identity membership recheck (the
   * QB shape: delete-then-re-add is a different record
   * and is not this import's to refresh) before ANY
   * mutation. A fresh import (no existing) has no
   * record to delete yet and proceeds. The note is the
   * honest outcome — boot/auto callers ignore it,
   * manual re-add shows it; never an error for an
   * expected delete race. */
  if (existing && !(store.subscriptions || []).includes(sub)) {
    return 'Subscription was removed while it was fetching — import skipped.';
  }
  const body = fetchedSub.text;
  /* BUILD 2064 (L-2): persist the panel quota on the record; a
   * fetch with no header clears a stale quota instead of
   * presenting it as current. */
  sub.quota = fetchedSub.quota || null;
  sub.quotaAt = Date.now(); // F2 L-b: record quota is the fresh one now
  const { profiles, errors, duplicates } = EP.parseSubscriptionBody(body);
  if (!profiles.length) throw new Error('No usable configs in that subscription' + (errors.length ? ' (' + errors.length + ' unparseable lines)' : ''));
  if (existing) {
    // Refetch replaces the subscription's previous group members:
    // by subId for profiles imported since B-3, by the old group
    // (which WAS the URL) for legacy profiles. The removed members'
    // vault entries are deleted with them.
    const removed = (store.profiles || []).filter(p => p.subId ? p.subId === sub.id : p.group === url);
    store.profiles = (store.profiles || []).filter(p => p.subId ? p.subId !== sub.id : p.group !== url);
    /* ADV16-1 sibling: a same-id copy outside this
     * subscription (duplicate-id store) keeps its
     * credential — delete only ids no longer live. */
    for (const p of removed) {
      if (p.id && (store.profiles || []).some(x => x && x.id === p.id)) continue;
      await deleteProfileCredentials(p.id);
    }
    carryTrafficCounters(profiles, removed); // BUILD 2062 (H-1): counters survive the refetch
    /* ADV13-1 sibling: the credential-delete loop above
     * is another await window — a delete landing there
     * (after the post-fetch recheck passed) must not
     * let addProfiles resurrect the profiles either.
     * No await between this recheck and the append
     * inside addProfiles. */
    if (!(store.subscriptions || []).includes(sub)) {
      return 'Subscription was removed while it was fetching — import skipped.';
    }
  }
  profiles.forEach(p => { p.subId = sub.id; p.group = sub.name; });
  await addProfiles(profiles);
  sub.updatedAt = Date.now(); sub.lastFetchedAt = Date.now();
  /* BUILD 2062 FIX (B-3): the fresh import sets name = url but
   * never set sub.url — persistSubscriptions() below only vaults
   * sub.url, so the URL was never stored anywhere and every later
   * refresh died with "has no URL stored". The URL is the
   * credential: put it on the record HERE so the persist vaults
   * it (and strips it from the stored form) — without this line
   * a subscription works once and can never refresh. */
  sub.url = url;
  if (!existing) {
    /* BUILD 2062 FIX (C-1): no direct vault write here — the
     * persist below vaults the URL in bulk and keeps it inline
     * when the vault write does not verify. */
    store.subscriptions = [...(store.subscriptions || []), sub];
  }
  await persistSubscriptions();
  // BUILD 2062 (H-1): the dedup report — duplicates skipped, not silently swallowed.
  return profiles.length + ' config(s) imported from the subscription' + (duplicates ? ' (' + duplicates + ' duplicate(s) skipped)' : '');
}
/* Boot refresh (task 5): when subscriptionAutoUpdate is on,
 * refetch every subscription whose lastFetchedAt is older than
 * subRefreshHours. Boot-check only — no timers. Failures are
 * noted, never fatal to boot. */
async function refreshSubscriptionsOnBoot() {
  if (settingGet('subscriptionAutoUpdate') !== true) return;
  const intervalMs = Math.max(1, Number(settingGet('subRefreshHours') || 24)) * 3600 * 1000;
  const now = Date.now();
  for (const s of (store.subscriptions || []).map(normalizeSubscription)) {
    /* ADV11-2 audit sibling: re-read the toggle between
     * awaited fetches — turning subscriptionAutoUpdate
     * off mid-loop stops the remaining boot refresh. */
    if (settingGet('subscriptionAutoUpdate') !== true) break;
    /* ADV12-4: the loop iterates a snapshot taken before
     * sequential awaited fetches — a subscription deleted
     * while an earlier fetch ran was still fetched next
     * iteration, re-importing its profiles as orphans
     * under a dead subId. Same identity recheck
     * subAutoTick carries (normalizeSubscription returns
     * the live record, so includes() is exact; a
     * delete-then-re-add is a different record and is not
     * this loop's to refresh). Per-sub autoUpdate is not
     * a boot opt-out by design — the global toggle above
     * governs — so only membership is rechecked. */
    if (!(store.subscriptions || []).includes(s)) continue;
    if (now - (s.lastFetchedAt || 0) < intervalMs) continue;
    try {
      const url = await subscriptionUrl(s);
      /* ADV12-4: subscriptionUrl awaits the vault — a
       * delete landing in that window must not start the
       * import either. */
      if (!(store.subscriptions || []).includes(s)) continue;
      await importSubscription(url, s);
    }
    catch (e) { showSvcNote('Subscription refresh failed for ' + s.name + ': ' + (e.message || e)); }
  }
}

/* BUILD 2063 (F-4): per-subscription periodic auto-update.
 * The boot refresh above stays (global toggle); this is the
 * per-subscription timer PattNG has (SubscriptionUpdater):
 * each subscription record may carry autoUpdate + interval
 * (default OFF / 24 h), the scheduler ticks once a minute,
 * fetches due subscriptions SEQUENTIALLY (never a burst),
 * and records honest last/next/failure state on the record.
 * Refresh goes through the same paths as a manual update —
 * EmberV2raySubs.updateSubscription + targeted store sync
 * for registry/built-in subs (dedup in the parser, vault
 * split in persistProfiles, traffic counters carried H-1),
 * importSubscription for store-only subs. Jitter/backoff
 * math is EmberV2raySubs.subAutoNextAfter. */
let subAutoTimer = null;
let subAutoRunning = false;
async function syncOneSubToStore(subId) {
  const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
  if (!S) return 0;
  const fresh = S.profilesOf(subId) || [];
  const old = (store.profiles || []).filter(x => x && x.subId === subId);
  carryTrafficCounters(fresh, old); // H-1
  const selBefore = selectedProfile();
  const selKey = selBefore ? profileIdentityKey(selBefore) : null;
  /* ADV16-1 sibling: same dedupe — a group-only profile
   * adopted as this sub's member survives the subId
   * filter above and must not be concatenated again. */
  store.profiles = dedupeProfilesById(
    (store.profiles || []).filter(x => !(x && x.subId === subId)).concat(fresh));
  if (selKey) {
    const same = store.profiles.find(x => profileIdentityKey(x) === selKey);
    if (same && same.id !== store.selectedProfileId) {
      store.selectedProfileId = same.id;
      await storeSet('selectedProfileId', same.id);
    }
  }
  await persistProfiles(); // NEW-1 vault split; M-R10 persist before delete
  /* ADV16-1 sibling (ADV15-1 shape): only ids no longer
   * live after the persist lose their credential — an
   * old member id that survived (adopted group-only
   * copy kept above, or a same-id fresh member) must
   * not be stripped by the bulk delete. */
  const liveIds = new Set((store.profiles || []).map(x => x && x.id));
  const droppedIds = [...new Set(old
    .filter(x => x.id && !liveIds.has(x.id)).map(x => x.id))];
  if (droppedIds.length) await deleteManyProfileCredentials(droppedIds);
  /* BUILD 2064 (L-2): quota from the auto-update fetch. */
  const grp = (typeof S.subscriptionGroups === 'function')
    ? (S.subscriptionGroups() || []).find(g => g.id === subId) : null;
  if (grp && grp.updatedAt) {
    const rec = (store.subscriptions || []).find(x => x && x.id === subId);
    if (syncGroupQuotaToRecord(grp, rec)) await persistSubscriptions(); // F4 L-b
  }
  return fresh.length;
}
async function autoUpdateOneSubscription(rec) {
  const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
  const inRegistry = S && S.findSubscription && S.findSubscription(rec.id);
  if (inRegistry) {
    await S.updateSubscription(rec.id);
    /* ADV13-1 registry sibling: rec came from the store
     * due list, so identity membership is exact here —
     * a subscription deleted during the registry fetch
     * must not be synced back into the store from
     * whatever the registry returned. (syncOneSubToStore
     * itself cannot check this: a built-in may have no
     * store record at all.) */
    const stillMember = (store.subscriptions || []).includes(rec);
    if (!stillMember) return;
    await syncOneSubToStore(rec.id);
  } else {
    const url = await subscriptionUrl(rec);
    /* ADV12-4 sibling: subAutoTick rechecks membership
     * before this call, but subscriptionUrl awaits the
     * vault — a delete landing there must not start the
     * import (same guard as the boot refresh). */
    if (!(store.subscriptions || []).includes(rec)) return;
    await importSubscription(url, rec);
  }
}
async function subAutoTick() {
  if (subAutoRunning || v2raySubsUpdating) return;
  /* BUILD 2104 (scan Low): the 60 s tick does no work at all
   * while no subscription has auto-update on (the default). */
  if (!(store.subscriptions || []).some(rec => rec && rec.autoUpdate === true)) return;
  const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
  if (!S || typeof S.subAutoDue !== 'function') return;
  const due = (store.subscriptions || []).map(normalizeSubscription)
    .filter(rec => S.subAutoDue(rec, Date.now()));
  if (!due.length) return;
  subAutoRunning = true;
  try {
    for (const rec of due) {
      /* ADV11-2 audit sibling: the due list is captured
       * before sequential awaited fetches — a subscription
       * whose autoUpdate was turned off (or which was
       * deleted) while an earlier fetch ran must not be
       * fetched on the stale capture. normalizeSubscription
       * mutates the live record, so the flag read here is
       * current; the skipped sub stays due for a later
       * tick if re-enabled. */
      if (rec.autoUpdate !== true ||
          !(store.subscriptions || []).includes(rec)) continue;
      const at = Date.now();
      try {
        await autoUpdateOneSubscription(rec);
        rec.lastAutoAt = at;
        rec.lastFetchedAt = at;
        rec.updatedAt = at;
        rec.autoFailures = 0;
        rec.lastAutoError = '';
        rec.nextAutoAt = S.subAutoNextAfter(rec, at, true);
      } catch (e) {
        rec.autoFailures = (Number(rec.autoFailures) || 0) + 1;
        rec.lastAutoError = String((e && e.message) || e).slice(0, 200);
        rec.nextAutoAt = S.subAutoNextAfter(rec, at, false);
        showSvcNote('Auto-update failed for ' + rec.name + ': ' + rec.lastAutoError +
          ' — retrying later (backoff).');
      }
      await persistSubscriptions();
    }
  } finally {
    subAutoRunning = false;
    if (currentScreen === 'v2ray') paintV2raySubs().catch(() => {});
  }
}
function startSubAutoUpdateScheduler() {
  if (subAutoTimer) return;
  /* First tick after a 30-90 s jitter so boot never storms;
   * then once a minute. The timer is renderer-local: it
   * leaves nothing behind after quit. */
  const first = setTimeout(() => { subAutoTick().catch(() => {}); },
    30000 + Math.floor(Math.random() * 60000));
  if (first && typeof first.unref === 'function') first.unref();
  subAutoTimer = setInterval(() => { subAutoTick().catch(() => {}); }, 60000);
  if (subAutoTimer && typeof subAutoTimer.unref === 'function') subAutoTimer.unref();
}
/* QR image import (2042): decode a QR code from a picked image in
 * the renderer (window.EmberQr, renderer/qr.js + jsQR) and feed the
 * payload — a proxy link, or several one per line — to the same
 * importLinksText flow as Paste link. */
/* BUILD 2072 (U-2/A3): Import file opens a REAL config-file
 * picker (.json/.txt/.yaml/.yml/.conf) and feeds the file
 * text to the same importLinksText path as Paste (links,
 * Xray JSON, Clash YAML). Size-capped, BOM-stripped; cancel
 * is a no-op; a bad file errors by name and imports nothing. */
function pickConfigFile() {
  let inp = document.getElementById('ember-config-import');
  if (!inp) {
    inp = document.createElement('input');
    inp.type = 'file'; inp.id = 'ember-config-import';
    inp.accept = '.json,.txt,.yaml,.yml,.conf,text/plain,application/json';
    inp.style.display = 'none';
    document.body.appendChild(inp);
    inp.onchange = async () => {
      const file = inp.files && inp.files[0];
      inp.value = '';
      if (!file) return;
      try {
        if (file.size > 10 * 1024 * 1024) {
          throw new Error('That file is over 10 MB — config files are far smaller; nothing was imported.');
        }
        const text = String(await file.text()).replace(/^\uFEFF/, '');
        if (!text.trim()) throw new Error('That file is empty — nothing was imported.');
        showSvcNote(await importLinksText(text));
      } catch (e) { showSvcError(e); }
    };
  }
  inp.click();
}
function pickQrImageFile() {
  let inp = document.getElementById('ember-qr-import');
  if (!inp) {
    inp = document.createElement('input');
    inp.type = 'file'; inp.id = 'ember-qr-import'; inp.accept = 'image/*';
    inp.style.display = 'none';
    document.body.appendChild(inp);
    inp.onchange = async () => {
      const file = inp.files && inp.files[0];
      inp.value = '';
      if (!file) return;
      try {
        if (!window.EmberQr) throw new Error('QR import is unavailable in this build.');
        const payload = await window.EmberQr.decodeFromFile(file);
        if (!payload) { await emberConfirm('No QR code found in that image.'); return; }
        showSvcNote(await importLinksText(payload));
      } catch (e) { showSvcError(e); }
    };
  }
  inp.click();
}

/* ---------- small popup menu (kebab / import) ---------- */
function closeMenu() { const m = document.getElementById('ember-menu'); if (m) m.remove(); }
function showMenu(anchor, items, opts2109) {
  closeMenu();
  const m = document.createElement('div');
  m.className = 'ember-menu'; m.id = 'ember-menu';
  if (opts2109 && opts2109.searchable) {
    const search2109 = document.createElement('input');
    search2109.className = 'fieldbox ember-menu-search'; search2109.type = 'search';
    search2109.placeholder = opts2109.placeholder || 'Search…'; search2109.setAttribute('aria-label', search2109.placeholder);
    search2109.style.cssText = 'width:100%;box-sizing:border-box;margin-bottom:6px';
    search2109.onclick = ev => ev.stopPropagation();
    search2109.oninput = () => { const q = search2109.value.trim().toLowerCase();
      m.querySelectorAll('.ember-menu-item').forEach(d => { d.style.display = !q || d.textContent.toLowerCase().includes(q) ? '' : 'none'; }); };
    m.appendChild(search2109);
    setTimeout(() => { try { search2109.focus(); } catch {} }, 0);
  }
  for (const it of items) {
    const d = document.createElement('div');
    d.className = 'ember-menu-item'; d.textContent = it.label;
    /* BUILD 2098 (a11y): menu items are keyboard-reachable. */
    if (typeof d.setAttribute === 'function') { d.setAttribute('tabindex', '0'); d.setAttribute('role', 'menuitem'); }
    d.onclick = ev => { ev.stopPropagation(); closeMenu(); it.fn(); };
    d.onkeydown = ev => {
      if (ev.key === 'Enter' || ev.key === ' ') { ev.preventDefault(); d.click(); }
      if (ev.key === 'Escape') closeMenu();
    };
    m.appendChild(d);
  }
  if (typeof m.setAttribute === 'function') m.setAttribute('role', 'menu');
  document.body.appendChild(m);
  const r = anchor.getBoundingClientRect();
  /* BUILD 2098 (scan Low): flip/clamp inside the viewport —
   * a kebab near the bottom/right opened off-screen. */
  const mw = m.offsetWidth || 190, mh = m.offsetHeight || 0;
  m.style.left = Math.max(8, Math.min(r.left, window.innerWidth - mw - 8)) + 'px';
  m.style.top = (r.bottom + 4 + mh <= window.innerHeight - 8
    ? r.bottom + 4
    : Math.max(8, r.top - mh - 4)) + 'px';
  setTimeout(() => document.addEventListener('click', closeMenu, { once: true }), 0);
}

/* ---------- in-app dialogs (2042) ----------
 * Electron does not implement window.prompt/confirm (they silently
 * return null/false), which silently killed the import, rename,
 * delete and update flows that used them. These DOM dialogs are the
 * replacements; both return Promises. */
function emberDialog(message, withInput, initial, inputType, imageDataUrl, opts) {
  /* BUILD 2048 (A-9): a dialog may carry a KIND (opts.kind).
   * Only 'signin'-kind dialogs are programmatically dismissable
   * (see dismissEmberDialog) — a generic prompt/confirm open
   * during navigation must survive render() instead of being
   * cancelled out from under the user. */
  const dialogKind = (opts && opts.kind) || null;
  return new Promise(resolve => {
    const wrap = document.createElement('div');
    wrap.className = 'ember-dialog-wrap';
    const panel = document.createElement('div');
    panel.className = 'ember-dialog';
    if (panel.setAttribute) { panel.setAttribute('role', 'dialog'); panel.setAttribute('aria-modal', 'true'); }
    const prevFocus2102 = document.activeElement;
    const label = document.createElement('div');
    label.className = 'ember-dialog-msg'; label.textContent = message;
    label.id = 'ember-dialog-msg-2102'; if (panel.setAttribute) panel.setAttribute('aria-labelledby', label.id);
    panel.appendChild(label);
    /* BUILD 2048J (H4): an optional image rendered IN the
     * dialog — the Mozilla need_captcha prompt carries the
     * core's captcha data-URL here, so the challenge the user
     * must answer is the one on screen, not an image in a
     * window main already closed. */
    if (imageDataUrl) {
      const img = document.createElement('img');
      img.className = 'ember-dialog-captcha'; img.src = imageDataUrl;
      img.alt = 'CAPTCHA challenge from the Mozilla core';
      panel.appendChild(img);
    }
    let input = null;
    if (withInput) {
      input = document.createElement('input');
      input.className = 'ember-dialog-input'; input.type = inputType || 'text';
      input.value = initial || '';
      panel.appendChild(input);
    }
    const row = document.createElement('div');
    row.className = 'ember-dialog-row';
    const cancel = document.createElement('button');
    cancel.className = 'ember-dialog-btn'; cancel.textContent = 'Cancel';
    const ok = document.createElement('button');
    ok.className = 'ember-dialog-btn ok'; ok.textContent = 'OK';
    row.appendChild(cancel); row.appendChild(ok);
    panel.appendChild(row);
    wrap.appendChild(panel);
    document.body.appendChild(wrap);
    const done = val => {
      if (emberDialog._dismiss === dismiss) { emberDialog._dismiss = null; emberDialog._dismissKind = null; }
      wrap.remove(); document.removeEventListener('keydown', onKey, true);
      if (prevFocus2102 && prevFocus2102.focus) { try { prevFocus2102.focus(); } catch {} }
      resolve(val);
    };
    /* BUILD 2048 G5 (N3): a programmatic dismiss — the
     * sign-in answer prompt must not outlive its race (the
     * flow's deadline/cancel settles the race, and render()
     * or the flow's settle dismisses the dialog itself,
     * resolving it as a dismissal). Only the LATEST open
     * dialog is dismissable this way. BUILD 2048 (A-9): the
     * dismiss is recorded WITH its kind; dismissEmberDialog
     * only fires it for 'signin'-kind dialogs. */
    const dismiss = () => done(withInput ? null : false);
    emberDialog._dismiss = dismiss;
    emberDialog._dismissKind = dialogKind;
    const onKey = ev => {
      if (ev.key === 'Escape') { ev.stopPropagation(); done(withInput ? null : false); }
      if (ev.key === 'Enter' && !(ev.target && ev.target.tagName === 'BUTTON')) { ev.stopPropagation(); done(withInput ? input.value : true); }
      /* BUILD 2102 focus trap: Tab cycles inside the dialog only. */
      if (ev.key === 'Tab') {
        const focusables = panel.querySelectorAll ? [...panel.querySelectorAll('button,input,[tabindex]')] : []
          .filter(el => !el.disabled && el.offsetParent !== null);
        if (!focusables.length) return;
        const first = focusables[0], last = focusables[focusables.length - 1];
        if (ev.shiftKey && document.activeElement === first) { ev.preventDefault(); last.focus(); }
        else if (!ev.shiftKey && document.activeElement === last) { ev.preventDefault(); first.focus(); }
      }
    };
    document.addEventListener('keydown', onKey, true);
    cancel.onclick = () => done(withInput ? null : false);
    ok.onclick = () => done(withInput ? input.value : true);
    if (wrap.addEventListener) wrap.addEventListener('mousedown', ev => { if (ev.target === wrap) done(withInput ? null : false); });
    if (input) { if (input.focus) input.focus(); if (input.select) input.select(); } else if (ok.focus) ok.focus();
  });
}
/* BUILD 2048 G5 (N3): dismiss the currently open emberDialog
 * (if any) as a dismissal — used by render() and by the
 * Mozilla sign-in flow's settle paths so an answer prompt
 * never outlives the race that opened it.
 * BUILD 2048 (A-9): SCOPED to the sign-in prompt — only a
 * dialog opened with kind 'signin' is dismissed here. The
 * pre-fix singleton dismissed ANY open dialog (rename, HWID,
 * budget prompts…) whenever a service event re-rendered,
 * silently cancelling it and losing typed input. Generic
 * prompts/confirms survive render() now. */
function dismissEmberDialog() {
  if (typeof emberDialog._dismiss === 'function' && emberDialog._dismissKind === 'signin') emberDialog._dismiss();
}
const emberPrompt = (message, initial, inputType, imageDataUrl, opts) => emberDialog(message, true, initial, inputType, imageDataUrl, opts);
const emberConfirm = message => emberDialog(message, false);

/* ---------- account page ---------- */
/* BUILD 2048 (A-10): extractRail() is DELETED — it had zero
 * callers and the rail it extracted no longer exists anywhere
 * (the shipped templates carry the Center Stage frame, A-5). */

/* ---------- Center Stage frame (BUILD 2044, F5 fidelity) ----------
 * The approved win-cs compositions have NO left rail: the EMBER
 * wordmark in the top bar is Home, the top-right overlay icons
 * are Servers / Settings / Account, and the three engines ride
 * the top strip (route4 TOPSTRIP, BUILD 2059 Phase 5). BUILD 2048 (A-5): templates.json
 * SHIPS this frame — the markup render() paints is already the
 * post-frame shape (brand in the titlebar, no rail, no wide
 * CONNECT bar, Home carries the
 * corner stats + emergency link, Servers carries the wideband
 * .srvhead, every stage is the rail + main shell). railHTML()
 * below is the single source the shipped templates were baked
 * from, and the JS-rendered pages (account, logs) append it
 * directly; applyFrame() is a verifying no-op. */
const DOCK_ORDER = ['v2ray', 'mozilla', 'lantern'];
const DOCK_ICONS = {
  v2ray: '<path d="M13 2 4.5 13.5H11L9.5 22 19 10h-6.5L13 2z"/>',
  mozilla: '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c2.7 2.6 4 5.6 4 9s-1.3 6.4-4 9c-2.7-2.6-4-5.6-4-9s1.3-6.4 4-9z"/>',
  lantern: '<rect x="7" y="3" width="10" height="18" rx="3"/><path d="M10 8h4M10 16h4"/>',
};
function railHTML(active) {
  /* BUILD 2102 Poster: numbered top nav 01..06 in the approved
   * render order (Home, V2Ray, Mozilla, Lantern, Settings,
   * Account), below the drag strip so every item is clickable.
   * Templates bake the identical markup. */
  const item = (screen, num, label, eng) =>
    '<div class="nitem' + (screen === active ? ' on' : '') + '" data-screen="' + screen + '"' +
    (eng ? ' data-eng="' + eng + '"' : '') + '><span class="pnum">' + num + '</span>' +
    '<span class="lb">' + label + '</span><span class="tag"></span>' +
    (eng ? '<span class="ddot"></span>' : '') + '</div>';
  return '<div class="rail"><div class="brand" title="Home">' +
    '<img class="brandshield" src="assets/logo.png" alt="">' +
    '<div class="brandwords"><div class="name">EMBER</div>' +
    '<div class="sub">Windows &middot; Poster</div></div></div>' +
    '<nav class="nav" aria-label="Main">' +
    item('home', '01', 'Home', null) + item('v2ray', '02', 'V2Ray', 'v2ray') +
    item('mozilla', '03', 'Mozilla', 'mozilla') + item('lantern', '04', 'Lantern', 'lantern') +
    item('settings', '05', 'Settings', null) + item('account', '06', 'Account', null) +
    '</nav><div class="railfoot"><div class="st" id="rail-status-word" style="color:#8E8E94">DISCONNECTED</div>' +
    '<div class="d" id="rail-status-sub">No tunnel.</div>' +
    '<div class="ver">RALYSND EMBER &middot; BUILD 2109</div></div></div>';
}
function shellHTML(active, mainHTML) {
  return '<div class="stage"><div class="app">' + railHTML(active) +
    '<div class="main">' + mainHTML + '</div></div></div>';
}
/* Session start per engine, for the Home corner SESSION clock.
 * Written by the engineState listener in boot(); a boot-adopted
 * session starts its clock at adoption (honest: unknown before). */
const sessionStartByEngine = {};
function fmtElapsed(ms) {
  const s = Math.max(0, Math.floor(ms / 1000));
  const hh = String(Math.floor(s / 3600)).padStart(2, '0');
  const mm = String(Math.floor((s % 3600) / 60)).padStart(2, '0');
  const ss = String(s % 60).padStart(2, '0');
  return hh + ':' + mm + ':' + ss;
}
/* applyFrame: BUILD 2048 (A-5) — a VERIFYING no-op. The frame
 * used to be built here by mutating the templates' rejected
 * rail/wide-bar markup on every render; the shipped templates
 * (and the JS-rendered account/logs pages) now carry the final
 * Center Stage frame directly, so there is nothing to mutate.
 * What remains is the drift alarm the mutation era lacked: if
 * a future template edit resurrects the old frame or drops a
 * frame marker, this names it in the console instead of the
 * mutation silently papering over it. The final-DOM lock lives
 * in repair2048m-stub-test.cjs (A-5). */
function applyFrame() {
  const stage = document.querySelector('#app .stage');
  if (!stage) return;
  const drift = [];
  if (!stage.querySelector('.rail')) drift.push('rail-missing');
  if (!stage.querySelector('.main')) drift.push('main-missing');
  if (!stage.querySelector('.brand')) drift.push('brand-missing');
  if (stage.querySelector('.topstrip')) drift.push('topstrip-retired');
  if (stage.querySelector('.floatcard')) drift.push('floatcard-retired');
  if (stage.querySelector('.botshade')) drift.push('botshade-retired');
  if (stage.querySelector('.route-arc')) drift.push('route-arc-retired');
  if (stage.querySelector('.titlebar')) drift.push('titlebar-retired');
  if (stage.querySelector('.map')) drift.push('fullbleed-map-retired');
  if (drift.length && typeof console !== 'undefined' && typeof console.warn === 'function') {
    console.warn('Ember frame drift on ' + currentScreen + ': ' + drift.join(', '));
  }
}

/* ---------- shared titlebar (Round-1 F2) ----------
 * The JS-rendered pages (account, logs) carry the SAME titlebar
 * markup as the templates: the .brand EMBER wordmark (Home)
 * plus the .tr utility icons. (The #win-min/#win-max/#win-close
 * window controls are NOT here — see the F3 note below.) One
 * constant, used by both
 * renderers; render() calls wireWindowControls() on every render,
 * so the controls bind on these pages exactly as on templated ones. */
/* BUILD 2044 (F3): the #win-min/#win-max/#win-close buttons are
 * NOT part of this markup any more. They live in the unscaled
 * #win-controls overlay in index.html (outside the fitStage-
 * scaled .stage): -webkit-app-region hit regions inside a
 * transform-scaled subtree are computed in unscaled coordinates,
 * which is the prime suspect for the owner's dead window
 * controls at 1280x720 effective (scale 0.8) — the 2042 proofs
 * ran at scale 1.0, where the two coordinate systems coincide.
 * render() also strips any .winbtns the templates still carry,
 * so the overlay holds the only #win-* elements in the DOM. */

function accountHTML() {
  /* BUILD 2102 Poster Account: the approved list rows (Mozilla
   * account / About / Credits / Privacy / Licences), each a real
   * action, with the live detail panels below in scroll. Display
   * name "Ralysnd" only — never the owner's full name. */
  return shellHTML('account', `<div class="poster-scroll">
<div class="eyebrow poster-eyebrow">EMBER &mdash; IDENTITY</div>
<div class="poster-title-row"><h1 class="poster-h1">ACCOUNT</h1></div>
<section class="panel poster-account">
 <div class="poster-acctrow" data-action="account-open-mozilla"><div><div class="t">Mozilla account</div><div class="d" id="acct-moz-title">Account state unknown</div></div><span class="pill" id="acct-moz-pill"><span class="dot"></span><span id="acct-moz-pill-txt">Unknown</span></span><span class="poster-chev">&rsaquo;</span></div>
 <div class="poster-acctrow" data-action="account-about"><div><div class="t">About Ralysnd Ember</div><div class="d">Version <span id="acct-ver">2109</span> &middot; Windows</div></div><span class="poster-chev">&rsaquo;</span></div>
 <div class="poster-acctrow" data-action="account-credits"><div><div class="t">Credits</div><div class="d">patterniha</div></div><span class="poster-chev">&rsaquo;</span></div>
 <div class="poster-acctrow" data-action="account-privacy"><div><div class="t">Privacy</div><div class="d">No telemetry &middot; no activity logging</div></div><span class="poster-chev">&rsaquo;</span></div>
 <div class="poster-acctrow" data-action="account-licences"><div><div class="t">Licences</div><div class="d">Open-source components</div></div><span class="poster-chev">&rsaquo;</span></div>
</section>
<div style="display:flex;gap:10px;margin-top:16px;flex-wrap:wrap"><span class="btn btn-ghost" data-action="account-edit-profile">Firefox account settings</span><span class="btn btn-ghost" data-action="update">Check for updates</span></div>
<div class="poster-secondary"><div class="grid" style="grid-template-columns:1fr 1fr;min-height:0">
 <div style="display:flex;flex-direction:column;gap:16px;min-height:0">
  <div class="panel" style="padding:24px">
   <div class="phead"><span class="ptitle">Profile</span></div>
   <div style="display:flex;gap:16px;align-items:center">
    <div style="width:64px;height:64px;border-radius:50%;flex:none;background:linear-gradient(135deg,#FF7A29,#B34700);display:flex;align-items:center;justify-content:center;font-size:26px;font-weight:700;color:#fff">R</div>
    <div><div style="font-size:21px;font-weight:700">Ralysnd</div>
    <div class="note" style="margin-top:3px">Ember account &middot; Windows</div></div>
   </div>
   <div class="kv" style="margin-top:14px"><span class="k">Account type</span><span class="v">Local profile on this machine</span></div>
   <div class="kv"><span class="k">Cloud account</span><span class="v">None — Ember has no account server</span></div>
  </div>
  <div class="panel">
   <div class="phead"><span class="ptitle">Session</span></div>
   <div class="note">Signing out removes the local session and the stored Mozilla sign-in on this machine. Subscriptions and configs stay on the device.</div>
   <div style="display:flex;gap:10px;margin-top:16px"><span class="btn btn-red" data-action="account-signout">Sign out</span></div>
   <div class="kv" style="margin-top:12px"><span class="k">Windows &middot; this device</span><span class="v" style="color:#3ED598">Active now</span></div>
  </div>
 </div>
 <div style="display:flex;flex-direction:column;gap:16px;min-height:0">
  <div class="panel">
   <div class="phead"><span class="ptitle">Mozilla account</span></div>
   <div class="note" id="acct-moz-note">Checking the Mozilla core&hellip;</div>
   <div class="kv" style="margin-top:10px"><span class="k">Subscription</span><span class="v" id="acct-moz-sub">&mdash;</span></div>
   <div class="kv"><span class="k">Guardian relay</span><span class="v" id="acct-moz-relay">&mdash;</span></div>
  </div>
  <div class="panel">
   <div class="phead"><span class="ptitle">This device</span></div>
   <div class="kv"><span class="k">Build</span><span class="v">Windows &middot; 2109</span></div>
   <div class="kv"><span class="k">Engines on this build</span><span class="v">V2Ray &middot; Mozilla &middot; Lantern</span></div>
   <div class="kv"><span class="k">Configs</span><span class="v">Built-in DarkPX + Ermao</span></div>
   <div class="kv"><span class="k">Update status</span><span class="v" id="update-word">Not checked yet.</span></div>
   <div class="kv"><span class="k">Ember host</span><span class="v" id="acct-svc">State unknown.</span></div><span id="acct-svc-val"></span>
   <div class="kv"><span class="k">Data stored locally</span><span class="v">Configs &middot; session stats &middot; logs &middot; Mozilla sign-in &middot; Lantern data</span></div>
   <div style="display:flex;gap:10px;margin-top:16px">
    <span class="btn btn-ghost" data-action="account-clear-stats">Clear session stats</span>
    <span class="btn btn-ghost" data-action="account-export-diag">Export diagnostics</span>
   </div>
  </div>
 </div>
</div></div></div>`);
}

/* BUILD 2049 (Item 1, D6): the Mozilla status refresh cadence
 * while the Mozilla page is open — the mobile host polls
 * /api/status continuously (2 s foreground); the page paint
 * re-reads status on the same cadence so pass_expires_at is
 * current when a connect tap lands. The interval is owned by
 * render(): started by the Mozilla page paint, stopped by
 * every render (stopMozillaStatusPolling above). */
/* BUILD 2060: the status poll is the new controller's own
 * startStatusPolling (2 s cadence, accounts every 3rd tick) —
 * ONE poll, not app.js's telemetryEvery loop on top of it.
 * The adapter's onStatusHook repaints the account card while
 * the Mozilla page is shown; render() still stops the poll
 * on every render, the page paint restarts it. */
function stopMozillaStatusPolling() {
  if (CTRLS.mozilla) CTRLS.mozilla.stopStatusPolling();
}
function startMozillaStatusPolling() {
  stopMozillaStatusPolling();
  if (CTRLS.mozilla) CTRLS.mozilla.startStatusPolling();
}
function render() {
  /* BUILD 2048 G5 (N3): a re-render dismisses an open SIGN-IN
   * answer prompt — it must not outlive the page/race that
   * opened it (it resolves as a dismissal). BUILD 2048 (A-9):
   * dismissEmberDialog is scoped to that prompt's kind; generic
   * prompts/confirms survive the re-render. */
  dismissEmberDialog();
  // (BUILD 2059 Phase 2 scan-to-zero F1: the stopUrPolling() call
  // died here — UR polling died with the UR engine in Phase 1
  // and the call made every render() throw ReferenceError.)
  stopMozillaStatusPolling(); // BUILD 2049 (D6): the Mozilla status refresh lives only while its page is shown
  // BUILD 2047 (item 3): capture scroll/focus BEFORE the swap.
  const savedScroll = captureScrollState();
  const prevScreen = currentScreen;
  currentScreen = route();
  /* BUILD 2048J (M4) + BUILD 2053 (Mozilla, M4): navigating
   * AWAY from the Mozilla page ABANDONS an in-flight sign-in —
   * the poll is tied to the page's lifecycle, so following
   * stops and the view closes, but page-leave is lifecycle
   * teardown, NOT a deliberate user cancel: NO core session
   * DELETE (abandonSignInFlow; the core's own 15-min bound
   * ends the abandoned session). */
  if (prevScreen === 'mozilla' && currentScreen !== 'mozilla' &&
      CTRLS.mozilla && typeof CTRLS.mozilla.abandonSignInFlow === 'function') {
    CTRLS.mozilla.abandonSignInFlow().catch(() => {});
  }
  let html;
  if (currentScreen === 'account') html = accountHTML();
  else if (currentScreen === 'logs') html = logsHTML();
  else html = templates[currentScreen] || templates.home;
  /* BUILD 2102 perf: keep the persistent Poster nav node across
   * page changes — only .main swaps, nav active state updates in
   * place. Full innerHTML only on first paint / frame change. */
  const appRoot2102 = document.getElementById('app');
  const oldRail2102 = appRoot2102.querySelector ? appRoot2102.querySelector('.rail') : null;
  const oldMain2102 = appRoot2102.querySelector ? appRoot2102.querySelector('.main') : null;
  let swapped2102 = false;
  /* BUILD 2104 (scan M-6): a same-screen re-render whose
   * template HTML is byte-identical to the last paint keeps
   * the live DOM (scroll, focus, painted state) instead of
   * rebuilding .main; wiring/refresh below still run, so
   * state-driven paints stay current. */
  const samePaint2104 = prevScreen === currentScreen && oldRail2102 && oldMain2102 &&
    render._lastHtml2104 === html && render._lastScreen2104 === currentScreen;
  if (samePaint2104) {
    swapped2102 = true;
  } else if (oldRail2102 && oldMain2102 && typeof document.createElement === 'function') {
    const tpl2102 = document.createElement('template');
    tpl2102.innerHTML = html;
    const newMain2102 = tpl2102.content && tpl2102.content.querySelector ? tpl2102.content.querySelector('.main') : null;
    if (newMain2102) {
      oldMain2102.replaceWith(newMain2102);
      oldRail2102.querySelectorAll('.nitem[data-screen]').forEach(item => {
        item.classList.toggle('on', item.getAttribute('data-screen') === currentScreen ||
          (currentScreen === 'home-connected' && item.getAttribute('data-screen') === 'home'));
      });
      swapped2102 = true;
    }
  }
  if (!swapped2102) appRoot2102.innerHTML = html;
  render._lastHtml2104 = html; render._lastScreen2104 = currentScreen;
  const splash2102 = document.getElementById('boot-splash');
  if (splash2102 && splash2102.remove) splash2102.remove();
  // BUILD 2048 (A-5): the painted markup IS the approved Center
  // Stage frame — templates.json ships it and the JS-rendered
  // pages build it (the unscaled overlay in index.html owns the
  // window controls, so no template carries .winbtns). The old
  // runtime mutation (strip .winbtns/.rail/.bar, inject brand/
  // dock) is gone; applyFrame() only VERIFIES the final frame.
  applyFrame();
  if (window.__shootConnected) {
    engineState.set('v2ray', currentScreen === 'home-connected' ? 'Connected' : 'Idle');
  }
  /* BUILD 2089 shoot hook: force one engine word for state renders. */
  if (window.__shootWord) engineState.set(window.__shootWord.engine, window.__shootWord.word);
  fitStage();
  /* BUILD 2105 optimization: re-assigning the same src every
   * render can restart image decode; only set it when changed. */
  document.querySelectorAll('.map img').forEach(img => {
    if (!/map_backdrop_home\.webp$/.test(img.src || '')) img.src = 'assets/map_backdrop_home.webp';
  });
  wireRail(); wireTopbar(); wireWindowControls(); wireControls(); refreshRailStates(); refreshConnectBar(); refreshServiceBar();
  let cardJump2108 = false;
  if (pendingCardScroll && currentScreen === 'settings') {
    const t = pendingCardScroll; pendingCardScroll = null; cardJump2108 = true; scrollToCard(t);
  } else {
    // BUILD 2047 (item 3): a same-screen re-render keeps the
    // user's scroll offset (and focus, when the focused element
    // survives the swap with the same id). A pending card jump
    // above is an explicit navigation and wins over the restore.
    restoreScrollState(savedScroll);
    if (savedScroll.activeId) {
      const f = document.getElementById(savedScroll.activeId);
      if (f && f.focus) f.focus();
    }
  }
  if (prevScreen !== currentScreen && !cardJump2108) {
    const ps2102 = document.querySelector('.poster-scroll');
    if (ps2102) ps2102.scrollTop = 0;
    if (window.scrollTo) window.scrollTo(0, 0);
  }
  const v = document.getElementById('acct-ver'); if (v && meta.version) v.textContent = meta.version;
  decorateA11y2095(); // BUILD 2095 M-5
}

/* BUILD 2095 (scan M-5): keyboard/screen-reader access.
 * Controls are div/span with click handlers (approved sample
 * markup); after every render they are decorated in place —
 * tabindex, role and an aria-label from their visible text —
 * and Enter/Space activates the focused control exactly like
 * a click. Switches expose role=switch + aria-checked from
 * their .on class. Native buttons/inputs are left alone. */
function decorateA11y2095(roots2099) {
  /* BUILD 2098 (scan Medium): the 2095 selector missed profile
   * rows, single-Ping chips, filter/subscription chips, kebabs
   * and Mozilla location rows. Async paints are covered by the
   * MutationObserver below. */
  const sel = '[data-action],[data-screen],[data-profile],' +
    '[data-pingone],[data-chip],[data-subping],[data-substop],' +
    '[data-subkebab],[data-expand],[data-clearfilters],[data-country],' +
    '[data-code],[data-per-app-mode],[data-pool-strategy],[data-donor],' +
    '.btn,.nitem,.tgl,.seg span,.chipbtn,.icobtn,.pingone,' +
    '.chip,.pchip,.kebab,.mozilla-location-row,.poster-acctrow,.srvrow,' +
    '.ember-menu-item,.winbtn,.brand,.avatar';
  /* BUILD 2099 (UI smoothness): async paints decorate ONLY the
   * subtrees they added. The 2098 observer re-scanned the whole
   * document on every paint — with a 200-row server list that is
   * thousands of selector matches per repaint, paid on the frame
   * the user is trying to scroll. render() still passes no roots
   * and decorates everything (new page). */
  const targets2099 = [];
  if (Array.isArray(roots2099) && roots2099.length) {
    for (const root of roots2099) {
      if (!root || root.nodeType !== 1) continue;
      if (typeof root.matches === 'function' && root.matches(sel)) targets2099.push(root);
      if (typeof root.querySelectorAll === 'function') {
        root.querySelectorAll(sel).forEach(el => targets2099.push(el));
      }
    }
  } else {
    document.querySelectorAll(sel).forEach(el => targets2099.push(el));
  }
  targets2099.forEach(el => {
    if (el.tagName === 'BUTTON' || el.tagName === 'INPUT' || el.tagName === 'A') return;
    /* BUILD 2102: no duplicate tab stops — a control nested inside
     * another decorated control (row + its toggle, card + button)
     * is reached through its parent or its own handler only when
     * it is the toggle itself. */
    if (!el.classList.contains('tgl') && el.parentElement &&
        el.parentElement.closest('[data-action],[data-screen]') &&
        el.parentElement.closest('[data-action],[data-screen]') !== el) return;
    if (typeof el.setAttribute !== 'function' || typeof el.hasAttribute !== 'function') return;
    if (!el.hasAttribute('tabindex')) el.setAttribute('tabindex', '0');
    const isSwitch = el.classList.contains('tgl');
    if (!el.hasAttribute('role')) el.setAttribute('role', isSwitch ? 'switch' : 'button');
    if (isSwitch) el.setAttribute('aria-checked', el.classList.contains('on') ? 'true' : 'false');
    /* BUILD 2098: selected chips/rows expose pressed state. */
    if (el.classList.contains('chip') || el.classList.contains('pill') ||
        el.classList.contains('pchip') || el.hasAttribute('data-profile')) {
      el.setAttribute('aria-pressed',
        (el.classList.contains('on') || el.classList.contains('sel')) ? 'true' : 'false');
    }
    if (el.getAttribute('aria-disabled') === 'true') el.setAttribute('tabindex', '-1');
    if (!el.hasAttribute('title') && el.scrollWidth > el.clientWidth + 2 && el.textContent.trim()) {
      el.setAttribute('title', el.textContent.replace(/\s+/g, ' ').trim());
    }
    if (!el.hasAttribute('aria-label')) {
      const row = el.closest('.srow');
      const label = (isSwitch && row)
        ? ((row.querySelector('.t') || {}).textContent || '')
        : (el.getAttribute('title') || el.textContent || '');
      const clean = label.replace(/\s+/g, ' ').trim().slice(0, 80);
      if (clean) el.setAttribute('aria-label', clean);
    }
  });
}
/* BUILD 2098 (scan Medium): async paints (subscription list,
 * Mozilla locations, engine panels) replace innerHTML after
 * render() — decorate those too, coalesced to one rAF. Only
 * childList is observed, so decoration itself never retriggers. */
if (typeof MutationObserver === 'function' && typeof document !== 'undefined' && document.body) {
  let a11yQueued2098 = false;
  const a11yRoots2099 = [];
  const a11yObserver2098 = new MutationObserver((muts) => {
    /* Only when a paint added elements — text ticks never pay.
     * BUILD 2099: remember WHICH subtrees were added and decorate
     * only those (see decorateA11y2095). */
    for (const m of muts) {
      for (const n of Array.from(m.addedNodes || [])) {
        if (n && n.nodeType === 1) a11yRoots2099.push(n);
      }
    }
    if (!a11yRoots2099.length || a11yQueued2098) return;
    a11yQueued2098 = true;
    requestAnimationFrame(() => {
      a11yQueued2098 = false;
      decorateA11y2095(a11yRoots2099.splice(0, a11yRoots2099.length));
    });
  });
  a11yObserver2098.observe(document.body, { childList: true, subtree: true });
  /* BUILD 2102: aria state follows class paints (stale aria fix). */
  const ariaObserver2102 = new MutationObserver((muts) => {
    for (const m of muts) {
      const el = m.target;
      if (!el || !el.classList) continue;
      if (el.classList.contains('tgl')) el.setAttribute('aria-checked', el.classList.contains('on') ? 'true' : 'false');
      if (el.classList.contains('chip') || el.classList.contains('pchip') || el.classList.contains('srvrow')) {
        el.setAttribute('aria-pressed', (el.classList.contains('on') || el.classList.contains('sel')) ? 'true' : 'false');
      }
      if (el.classList.contains('nitem')) {
        if (el.classList.contains('on')) el.setAttribute('aria-current', 'page');
        else el.removeAttribute('aria-current');
      }
    }
  });
  ariaObserver2102.observe(document.body, { attributes: true, attributeFilter: ['class'], subtree: true });
}
if (typeof document.addEventListener === 'function') document.addEventListener('keydown', (e) => {
  if (e.key !== 'Enter' && e.key !== ' ') return;
  const el = e.target;
  if (!el || el === document.body) return;
  if (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA' || el.tagName === 'SELECT' ||
      el.tagName === 'BUTTON' || el.isContentEditable) return;
  if (el.getAttribute && el.getAttribute('role') &&
      (el.getAttribute('role') === 'button' || el.getAttribute('role') === 'switch')) {
    e.preventDefault();
    el.click();
    if (el.getAttribute('role') === 'switch') {
      setTimeout(() => el.setAttribute('aria-checked',
        el.classList.contains('on') ? 'true' : 'false'), 0);
    }
  }
});

// The stage is a fixed 1440x900 composition; scale it to the
// window by the SMALLER of the two axis ratios and centre the
// scaled box on both axes. The stage is absolutely positioned
// with transform-origin 0 0, so left/top place the scaled box
// directly: left = (vw - 1440*s)/2, top = (vh - 900*s)/2. At
// 1440x900 that is scale 1 with zero offset — pixel-identical
// to the unscaled composition. (Scaling by width alone, with
// the stage anchored top-left, clipped the bottom ~80px at
// 1280x720: the home state bar and the rail ACCOUNT footer.)
// The .svcbar is position:fixed OUTSIDE the stage, so it is
// unaffected by the scale and stays visible/clickable.
let fitStageQueued2092 = false;
let fitStageLast2092 = '';
function fitStage() {
  /* BUILD 2108 (owner framing verdict): the stage IS the window.
   * No fixed 1440x900 composition, no scale, no letterbox frame:
   * CSS sizes .stage to 100vw/100vh and every Poster measure is
   * fluid. This only clears any stale transform/sizer a previous
   * build's DOM could carry, then records the size. */
  const key = window.innerWidth + 'x' + window.innerHeight;
  const stage = document.querySelector('.stage');
  if (!stage) return;
  if (key === fitStageLast2092 && !stage.style.transform) return;
  fitStageLast2092 = key;
  stage.style.transform = '';
  stage.style.left = '';
  stage.style.top = '';
  const appEl = typeof document.getElementById === 'function' ? document.getElementById('app') : null;
  if (appEl) { appEl.style.overflow = ''; appEl.style.display = ''; }
  const sizer = typeof document.getElementById === 'function' ? document.getElementById('stage-sizer-2095') : null; /* BUILD 2108 port: stub-safe guard */
  if (sizer && stage.parentNode === sizer && appEl) { appEl.appendChild(stage); sizer.remove(); }
}
function fitStageOnResize2092() {
  if (fitStageQueued2092) return;
  fitStageQueued2092 = true;
  requestAnimationFrame(() => { fitStageQueued2092 = false; fitStage(); });
}
window.addEventListener('resize', fitStageOnResize2092);
if (window.visualViewport) window.visualViewport.addEventListener('resize', fitStageOnResize2092);

/* BUILD 2044 (F5 fidelity): the rail rows are gone — the same
 * per-engine state now rides the DOCK items: .sel marks the
 * engine in focus (its own page; on Home/Settings the selected
 * engine, as the win-cs samples show; nothing selected on
 * Servers/Account/Logs), the state dot lights on a live engine,
 * and the item tooltip carries the exact state word the rail
 * used to print (Connected reads ON, the open page's idle engine
 * reads Open). The protection word still goes to the tray via
 * setProtection, exactly as the rail foot did. */
/* BUILD 2062 (appearance): the win-fresh samples paint the rail
 * footer PER SCREEN when disconnected — Home shows the session
 * counters, Servers the config count, Settings the optional-features
 * state, V2Ray/Mozilla/Lantern their readiness, Account the sign-in
 * state. Every value below is real state; a value with no live
 * source falls back to the plain "No tunnel." form, never an
 * invented one. */
let mozillaAccountState = 'unknown'; // 'signed-in' | 'not-signed-in' | 'unknown' — set by the async account painters
/* BUILD 2067 (A2-L1): account-paint generation epoch, the same
 * proven shape as mozillaLocationsPaintGen. paintMozillaAccount
 * (and its Account-page sibling paintAccountMozilla, which sets
 * the same mozillaAccountState) awaited ensureCoreRunning +
 * guardianStatus and then painted with no generation check, so
 * a 2 s-poll paint started before sign-out could resolve after
 * sign-out's repaint and paint "Signed in" + signed-in state
 * over the signed-out card until the next poll. Every account
 * paint that proceeds bumps + captures this epoch and rechecks
 * it after its awaits (success and catch) before painting or
 * setting state — last-started-wins for overlapping paints, so
 * the post-sign-in repaint still lands over a held pre-sign-in
 * poll paint. Sign-out bumps it at the start of the delete
 * (epoch boundary, beside the locations epoch bump), and a
 * paint STARTING while the delete is in flight refuses without
 * bumping — exactly like paintMozillaLocations — except
 * sign-out's own repaint, so a poll paint issued during the
 * delete with a pre-delete snapshot can never outrank it. A
 * paint that finds no card/elements returns before bumping: it
 * paints nothing and must not consume the epoch (the sign-out
 * start bump + refusal already cover the held-paint case). */
let mozillaAccountPaintGen = 0;
const OPTIONAL_FEATURE_KEYS = ['killSwitch', 'autoConnect', 'startOnBoot', 'closeToTray', 'byedpiHop', 'dailyProblemReport', 'appLock', 'subscriptionAutoUpdate', 'lanSharing', 'mux', 'fragment', 'fakeDns', 'dpiLabEnabled'];
function disconnectedFooter() {
  const n = (store.profiles || []).length;
  const screen = (typeof currentScreen === 'string' && currentScreen) || 'home';
  if (screen === 'home') {
    /* ADV12-1 audit: disconnected-only surface — pinned to
     * the SELECTED engine's counters pre-connect, never the
     * in-flight attempt engine Home now derives from. */
    const p = selectedProfileFor(selectedWordEngine());
    return 'No tunnel. Session ' + fmtBytes(p ? (p.upBytes || 0) : 0) + ' up / ' + fmtBytes(p ? (p.downBytes || 0) : 0) + ' down.';
  }
  if (screen === 'settings') {
    const on = OPTIONAL_FEATURE_KEYS.filter(k => !!settingGet(k)).length + (Number(settingGet('sessionBudgetMb') || 0) > 0 ? 1 : 0);
    return on === 0 ? 'No tunnel. All optional features off.' : 'No tunnel. ' + on + ' optional feature' + (on === 1 ? '' : 's') + ' on.';
  }
  if (screen === 'v2ray') return 'No tunnel. V2Ray ready \u2014 ' + n + ' configs.';
  if (screen === 'mozilla') {
    return 'No tunnel. Mozilla ready' + (mozillaAccountState === 'signed-in' ? ' \u2014 signed in.' : mozillaAccountState === 'not-signed-in' ? ' \u2014 not signed in.' : '.');
  }
  if (screen === 'lantern') {
    let last = null;
    try { last = (typeof window !== 'undefined' && window.__emberLanternLastExit) || null; } catch {}
    return 'No tunnel. Lantern ready' + (last ? ' \u2014 last exit ' + last + '.' : '.');
  }
  if (screen === 'account') {
    return 'No tunnel. ' + (mozillaAccountState === 'signed-in' ? 'Signed in.' : mozillaAccountState === 'not-signed-in' ? 'Not signed in.' : 'Mozilla account unknown.');
  }
  return 'No tunnel. ' + n + ' configs ready.';
}
function refreshRailStates() {
  /* BUILD 2060 win-fresh: the engine state words live on the rail
   * nav items (.nitem[data-eng] .tag + .ddot) and in the rail
   * footer (#rail-status-word/#rail-status-sub), not on a top-strip
   * dock. Same vocabulary as before (Connected on the proof word,
   * the real in-flight word while connecting, Failed on a failed
   * engine, Ready otherwise) and the same exact-word liveness rule
   * (audit C4: 'Disconnected' must never light the live dot). */
  const stateWord = eng => {
    const word = engineState.get(eng);
    if (isConnectedWord(word)) return 'Connected';
    if (isInFlightWord(word)) return word;
    return String(word).trim().toLowerCase() === 'failed' ? 'Failed' : 'Ready';
  };
  document.querySelectorAll('.nitem[data-eng]').forEach(item => {
    const eng = item.getAttribute('data-eng');
    if (!eng) return;
    const word = engineState.get(eng);
    const liveWord = isConnectedWord(word);
    const busyWord = isInFlightWord(word);
    const dot = item.querySelector('.ddot');
    if (dot) { dot.classList.toggle('live', liveWord); dot.classList.toggle('busy', busyWord); }
    const tag = item.querySelector('.tag');
    if (tag) tag.textContent = stateWord(eng);
    item.title = (ENGINE_LABEL[eng] || eng) + ' — ' + word;
  });
  /* BUILD 2060 win-fresh (P20): the approved sample tags the V2Ray nav
   * item with its subscription config count ("24 servers"), not a state
   * word — the live dot still carries the state. The state word
   * returns when there are no subscription configs. */
  const vtag = document.querySelector('.nitem[data-eng="v2ray"] .tag');
  if (vtag) {
    const VS = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
    let vn = 0;
    try { vn = (VS ? (VS.subscriptionGroups() || []) : []).reduce((a, g) => a + ((g.profiles || []).length), 0); } catch (e) { vn = 0; }
    if (vn > 0) vtag.textContent = vn + ' servers';
  }
  document.querySelectorAll('[data-eng-state]').forEach(el => {
    const eng = el.getAttribute('data-eng-state');
    const word = stateWord(eng);
    el.textContent = word;
    el.style.color = word === 'Connected' ? 'var(--orange)' : (word === 'Failed' ? 'var(--red)' : 'var(--green)');
  });
  /* ADV11-1: the rail is global status — its sub-line names
   * the LIVE engine's session, not the screen/selected
   * engine (navigating to another engine page while a
   * tunnel is up renamed CONNECTED's sub-line to that
   * engine + the selected profile). */
  /* ADV13-2 + ADV14-3: during the bootstrap donor
   * window the rail names Mozilla, never the donor
   * as the headline and never a false CONNECTED
   * Mozilla: the word follows the Mozilla word
   * (CONNECTING/STOPPING attempt, PREPARING in the
   * Idle Prepare-now/ping-gate window, CONNECTED
   * only when Mozilla itself is), the donor stays
   * visible secondarily in the sub-line and its nav
   * dot/tag, and the protection word below still
   * reads the live fact. ADV15-2: the Idle prepare
   * window yields the headline to a Connected third
   * engine (Lantern) — CONNECTED + its session sub,
   * never PREPARING Mozilla over the live tunnel and
   * never the donor's profile even when v2ray is the
   * selected engine (liveWordEngine's selected-wins
   * would name the donor). Connect flight / Stopping
   * / Mozilla Connected keep the Mozilla headline. */
  const prepareYield = bootstrapPrepareYieldEngine();
  const liveEng = prepareYield || liveWordEngine(); // ADV12-1: one live derivation, rail + Home
  const live = !!liveEng;
  const bootstrap = mozillaBootstrapAttempt() && !prepareYield;
  const mozillaWord = String(engineState.get('mozilla') || '')
    .trim().toLowerCase();
  const bootstrapStopping = bootstrap && mozillaWord === 'stopping';
  const bootstrapConnected = bootstrap && mozillaWord === 'connected';
  const bootstrapPreparing = bootstrap && !bootstrapConnected &&
    !isInFlightWord(engineState.get('mozilla'));
  /* BUILD 2089: rail word follows the same live fact as the
   * buttons — Unproven core up reads UNPROVEN (amber), an
   * in-flight attempt CONNECTING/STOPPING, never DISCONNECTED
   * over a running core/attempt. */
  const railUnproven = !live && ENGINES.some(e =>
    String(engineState.get(e) || '').trim().toLowerCase() === 'unproven');
  const railFlight = !live && !railUnproven
    ? ENGINES.map(e => String(engineState.get(e) || '').trim().toLowerCase())
        .find(w => isInFlightWord(w)) : null;
  const wEl = document.getElementById('rail-status-word');
  if (wEl) {
    wEl.textContent = bootstrapConnected ? 'CONNECTED'
      : bootstrapStopping ? 'STOPPING'
      : bootstrapPreparing ? 'PREPARING'
      : bootstrap ? 'CONNECTING'
      : live ? 'CONNECTED'
      : railUnproven ? 'UNPROVEN'
      : railFlight ? (railFlight === 'stopping' ? 'STOPPING' : 'CONNECTING')
      : 'DISCONNECTED';
    wEl.style.color = bootstrap && !bootstrapConnected ? '#FF7A29'
      : live ? '#3ED598'
      : railUnproven ? '#FFB347'
      : railFlight ? '#FF7A29' : '#8E8E94';
    wEl.classList.toggle('lit', live && (!bootstrap || bootstrapConnected));
  }
  const sEl = document.getElementById('rail-status-sub');
  if (sEl) {
    const pr = live ? connectedProfileFor(liveEng) : null;
    const prLive = pr ? liveProfileOf(pr) : null;
    const prMs = (prLive && prLive.ms != null) ? prLive.ms : (pr ? pr.ping : null);
    sEl.textContent = bootstrapConnected
      ? 'Mozilla · connected — Guardian pass preparing via V2Ray bootstrap donor'
      : bootstrapStopping
      ? 'Mozilla · stopping — V2Ray bootstrap donor still up'
      : bootstrapPreparing
      ? 'Mozilla · preparing Guardian pass via V2Ray bootstrap donor'
      : bootstrap
      ? 'Mozilla · connecting via V2Ray bootstrap donor'
      : live
      ? (ENGINE_LABEL[liveEng] || liveEng) + ' · ' + (pr ? cityCountryOf(pr) : '—') + (prMs != null ? ' · ' + prMs + ' ms' : '') + (pr ? ' · ' + fmtBytes(pr.upBytes || 0) + ' up / ' + fmtBytes(pr.downBytes || 0) + ' down' : '')
      : disconnectedFooter();
  }
  apiPost('/api/protection', { word: live ? 'Protected' : 'Not protected' }).catch(() => {}); // P-6: fire-and-forget, never depends on a reply
}

/* ---------- honest page painting (Round-1 F5: the fiction purge) ----------
 * Templates carry honest empty states only. Every dynamic slot is
 * painted here at render time from real state — store.profiles,
 * store.settings, store.subscriptions,
 * the controllers / engineState — or left at its empty state.
 * Nothing below invents a value: a slot with no real source
 * paints '—'. */
function fmtStat(bytes) {
  const s = fmtBytes(bytes || 0);
  const m = /^([\d.]+)\s*(.*)$/.exec(s);
  return m ? { n: m[1], u: m[2] } : { n: s, u: '' };
}
function setStat(card, label, value) {
  if (!card) return;
  /* BUILD 2070: panel stat shape (Lantern Speed & data). */
  card.querySelectorAll('.statlbl').forEach(l => {
    if (l.textContent.trim().toLowerCase() !== label) return;
    const n = l.parentElement && l.parentElement.querySelector('.statnum');
    if (!n) return;
    n.textContent = value === null ? '\u2014' : fmtBytes(value);
  });
  card.querySelectorAll('.stat').forEach(st => {
    const l = st.querySelector('.l'); const n = st.querySelector('.n');
    if (l && n && l.textContent.trim().toLowerCase() === label) {
      if (value === null) { n.innerHTML = '—'; return; }
      const f = fmtStat(value);
      n.innerHTML = esc(f.n) + (f.u ? '<small> ' + esc(f.u) + '</small>' : '');
    }
  });
}
function cardByHead(root, re) {
  /* BUILD 2070: Lantern/home/settings templates use .panel +
   * .ptitle, V2Ray/Mozilla use .gcard + .head .micro. The
   * gcard-only search silently found nothing on the Lantern
   * page — one root of its decorative dashes. */
  return [...root.querySelectorAll('.gcard, .panel')].find(c => {
    const h = c.querySelector('.head .micro') || c.querySelector('.ptitle');
    return h && re.test(h.textContent);
  }) || null;
}
function setCard(card, tag, big, line) {
  if (!card) return;
  const t = card.querySelector('.head .tag');
  if (t && tag !== null) t.textContent = tag;
  const b = card.querySelector('.big');
  if (b && big !== null) b.textContent = big;
  const l = card.querySelector('.line');
  if (l && line !== null) l.textContent = line;
}
function krowVal(nameRe) {
  const row = [...document.querySelectorAll('#app .krow')].find(r => {
    const nm = r.querySelector('.nm');
    return nm && nameRe.test(nm.textContent);
  });
  return row ? row.querySelector('.val') : null;
}
/* FIX-ROUND5: the last suffix composed for each screen, cached so
 * the engineState listener can re-compose ONLY this line when a
 * state word changes under a page that stays open (a disconnect
 * completing on its own engine page left the sentence reading
 * "Status connected — …" while the pill already said CONNECT).
 * Keyed by screen: each engine page's suffix is its own. */
const heroSubSuffixByScreen = {};
function setHeroSub(suffix) {
  if (suffix !== undefined) heroSubSuffixByScreen[currentScreen] = suffix;
  else suffix = heroSubSuffixByScreen[currentScreen];
  const sub = document.querySelector('#app .hero .sub');
  if (!sub) return;
  const eng = engineOf(currentScreen);
  const word = eng ? engineState.get(eng) : 'Idle';
  const wtxt = word === 'Idle' ? 'disconnected' : String(word).toLowerCase();
  // BUILD 2044 (F5 fidelity): the sample's sub-line LEADS with
  // the state word ("DISCONNECTED — 24 CONFIGS READY · …"); the
  // tracked-caps styling is in CSS (.hero .sub).
  sub.innerHTML = '<b>' + esc(wtxt) + '</b>' + (suffix ? ' — ' + esc(suffix) : '');
}
/* The Home corner stats, from real state only (BUILD 2044, F5
 * fidelity — they replace the old bottom info bar):
 * SESSION = the connected profile's persisted traffic counters
 * + the session clock (sessionStartByEngine); EXIT = the
 * connected profile's name + its last ping. Exit IP has no live
 * source in the shell (no exit probe) and stays '—'. The
 * home-connected exit marker shows only while connected, and
 * its label is the real profile name — never the template's
 * baked sample place. */
function paintBarCells(eng, connected, inFlight) {
  /* ADV11-1: EXIT/session/map name the session profile.
   * ADV13-3: in-flight is the same identity tier — the
   * attempt stamp (connectedProfileFor), never the
   * selection or selectedProfileFor's first-profile
   * fallback, which invented an exit when the selection
   * was deleted/dangling/non-face during a connect
   * while the route sub named the attempt profile.
   * Selected captions only truly pre-connect. */
  const p = (connected || inFlight) ? connectedProfileFor(eng) : null;
  const sessText = 'UP ' + (p ? fmtBytes(p.upBytes || 0) : '—') +
    ' · DOWN ' + (p ? fmtBytes(p.downBytes || 0) : '—');
  const sess = document.getElementById('cs-session');
  if (sess) {
    const t = sess.querySelector('.cs-sess-time');
    sess.innerHTML = sessText +
      ' · <span class="cs-sess-time">' + (t ? t.textContent : '00:00:00') + '</span>';
  }
  /* BUILD 2059 Phase 5 (route4 TOPSTRIP): the top strip's
   * SESSION / EXIT stats carry the same real values as the Home
   * chips — one source, three surfaces (Home chips, rail footer,
   * status panel), never a second (invented) number. */
  const rSess = document.getElementById('route-session');
  if (rSess) {
    /* The strip's compact form (the sample's "0 MB up · 0 MB down"):
     * a live session's real counters, zero when there is none. */
    rSess.textContent = fmtBytes(p ? (p.upBytes || 0) : 0) + ' up · ' + fmtBytes(p ? (p.downBytes || 0) : 0) + ' down';
  }
  /* BUILD 2062 (appearance, B-2): the middle slot is the live exit
   * IP from the through-tunnel proof (window.__emberExitIp, set by
   * fetchThroughSocksProof's cdn-cgi/trace fetch). No proof yet, or
   * the probe failed — the slot stays '—', never an invented IP. */
  let exitIp = null;
  /* ADV11-1 audit: the exit IP is the V2Ray proof's — never
   * paint it under a Mozilla/Lantern exit name. */
  try { exitIp = eng === 'v2ray' ? ((typeof window !== 'undefined' && window.__emberExitIp) || (typeof window !== 'undefined' && window.__emberV2rayProof && window.__emberV2rayProof.exitIp) || null) : null; } catch {}
  const exitText = connected
    ? (p ? p.name : (ENGINE_LABEL[eng] || eng)) + ' · ' + (exitIp || '—') + ' · ' +
      (p && p.ping != null ? p.ping + ' ms' : '—')
    : '— · No tunnel';
  const exit = document.getElementById('cs-exit');
  if (exit) exit.textContent = exitText;
  const rExit = document.getElementById('route-exit');
  if (rExit) {
    /* The strip's compact form: the exit NAME only (the chip
     * above carries name · ping in full). */
    rExit.textContent = connected ? (p ? p.name : (ENGINE_LABEL[eng] || eng)) : '— · No tunnel';
  }
  /* BUILD 2060 win-fresh: no route arc — the map is one 252px card
   * on Home. Its caption carries the route text and the card lights
   * (.lit) only on the same proof-earned Connected word that lights
   * the connect controls. Nothing paints connected that isn't proven. */
  /* ADV11-1 + ADV13-3: the selected profile captions
   * only the pre-connect (not-lit) route; connected or
   * in-flight, the caption is the session/attempt's,
   * never the selection's or a first-profile invention. */
  const sel = (connected || inFlight) ? null : selectedProfileFor(eng);
  const cap = document.getElementById('map-cap');
  const mapCard = cap ? cap.closest('.mapcard') : document.querySelector('.mapcard');
  if (mapCard) mapCard.classList.toggle('lit', connected);
  if (cap) {
    const exitName = cityCountryOf(p || sel || {});
    const liveCap = p ? liveProfileOf(p) : null;
    const capMs = (liveCap && liveCap.ms != null) ? liveCap.ms : (p ? p.ping : null);
    cap.innerHTML = connected
      ? 'Tehran <span>&rarr;</span> ' + esc(exitName || (ENGINE_LABEL[eng] || eng)) + ' &nbsp;<span style="color:#FF7A29">&middot; Route lit &middot; ' + (capMs != null ? capMs + ' ms' : '&mdash;') + '</span>'
      : 'Home <span>&middot; Tehran</span> &nbsp;&rarr;&nbsp; Exit <span>&middot; ' + esc(exitName || 'not selected') + ' &middot; not lit</span>';
  }
}
const ROUTING_LABELS = { 'global': 'Global', 'bypass-lan': 'Bypass LAN', 'bypass-iran': 'Bypass Iran', 'direct-all': 'Direct all' };
/* BUILD 2060 (D-I7, 2g): the V2Ray page's subscription section
 * (approved subs2 sample): a picker strip (All + one pill per
 * subscription + UPDATE) and one card per subscription group —
 * per-group Ping, server rows with the real measured ms (or the
 * real error, never a placeholder), a Best footer, and "+N more
 * in Servers". NO global sweep control anywhere on the page:
 * ping is per-group (or per selected profile, the Ping chip in
 * the Selected config card). Rows are the first 6 of the group
 * in subscription order; the flag circle is the country code from
 * the host's 2-letter prefix (de1 -> DE) with the protocol glyph
 * as fallback — the sample's DE/NL/GB codes ARE data (the demo
 * hosts carry them), and the same derivation paints Home. See P20/P21.
 * The module's members start empty: the first paint kicks one
 * background fetch of all subscriptions, then feeds the
 * fetched profiles into store.profiles. */
let v2raySubsUpdating = false;
/* BUILD 2084 (freeze): coalesce re-entrant subscription
 * paints — ping progress, search, engine-word and selection
 * paints used to stack full ~1,300-profile repaints back to
 * back on the renderer thread (Not Responding). A paint
 * requested while one runs marks dirty and repaints ONCE
 * after; awaiters still resolve after the final paint. */
let v2raySubsPaintPromise = null;
let v2raySubsPaintDirty = false;
async function paintV2raySubs() {
  /* BUILD 2102 perf: ping progress repainted the whole list every
   * ~500ms. Coalesce bursts to one paint per 500ms with a trailing
   * paint, so results still land but the list stops thrashing. */
  const now2102 = Date.now();
  if (now2102 - (paintV2raySubs._last2102 || 0) < 500 && (paintV2raySubs._last2102 || 0)) {
    if (!paintV2raySubs._trailing2102) {
      paintV2raySubs._trailing2102 = setTimeout(() => {
        paintV2raySubs._trailing2102 = null;
        paintV2raySubs._last2102 = 0;
        paintV2raySubs().catch(() => {});
      }, 500 - (now2102 - (paintV2raySubs._last2102 || 0)));
    }
    return;
  }
  paintV2raySubs._last2102 = now2102;
  if (v2raySubsPaintPromise) {
    v2raySubsPaintDirty = true;
    return v2raySubsPaintPromise;
  }
  v2raySubsPaintPromise = (async () => {
    do {
      v2raySubsPaintDirty = false;
      await paintV2raySubsNow();
    } while (v2raySubsPaintDirty);
  })();
  try { await v2raySubsPaintPromise; }
  finally { v2raySubsPaintPromise = null; }
}
async function paintV2raySubsNow() {
  const mount = document.getElementById('v2ray-subs');
  if (!mount) return;
  liveProfileIndexAt = 0; // fresh index once per paint, O(1) rows after
  /* BUILD 2060 win-fresh: the picker strip renders into
   * #v2ray-picker (beside the engine seg, as in the sample) and
   * the group cards into #v2ray-subs below it. Without a picker
   * mount (older callers/tests) the picker stays in the mount. */
  const pickerMount = document.getElementById('v2ray-picker'); // BUILD 2070 sample2: no picker strip
  const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
  if (!S) { mount.innerHTML = '<div class="line">Subscription groups are not available in this build.</div>'; return; }
  /* BUILD 2062 FIX (matrix MATRIX3-1): the live groups carry only
   * what was fetched in THIS session (members are empty until a
   * refresh runs), so at boot the cards claimed "0 servers ·
   * Updated never / No servers yet" while the store already held
   * the subscriptions' configs with a real updatedAt. Fall back
   * to the persisted subscription record + store profiles until a
   * live refresh supersedes them — the same family as the Home
   * Subscription fallback (MATRIX2-2). The empty state shows
   * only when the store genuinely has nothing for that
   * subscription. Live groups (a refresh ran this session) win
   * untouched; persisted rows carry the stored ping as ms (or
   * null when never measured — never a placeholder). */
  const persistedSubs = store.subscriptions || [];
  const persistedProfiles = store.profiles || [];
  /* BUILD 2063 (STRICTC-1): hydrate the module's members from the
   * persisted store so the PING button measures the very profiles
   * the card displays — at boot, before any Update this session.
   * Live fetched members win inside hydrateFromStore; the fallback
   * mapping below stays as a belt for shapes hydration cannot see. */
  if (typeof S.hydrateFromStore === 'function') {
    try { S.hydrateFromStore(persistedProfiles, persistedSubs); } catch (e) { /* paint must not die on hydration */ }
  }
  /* ADV17-2: the paint fallback dedupes ACROSS groups,
   * mirroring hydrate's first-wins adoption — one
   * profile paints on one card, the card whose Ping
   * can measure it. Hydrate adopts a group-only
   * profile into the first same-name sub only, but
   * the fallback used to paint it on every same-name
   * card, so a user sub named DarkPX showed the
   * builtin's profile while its Ping measured zero
   * members. Claimed ids seed from live groups (as
   * hydrate seeds adoptedIds from live members) and
   * grow with each fallback pick; a group-only
   * profile is attributed to the first group with
   * its name only (covers id-less profiles, whose
   * live row carries no id to claim). */
  const rawGroups = S.subscriptionGroups() || [];
  const paintClaimedIds = new Set(), paintClaimedRefs = new Set();
  rawGroups.forEach((g) => {
    (g.profiles || []).forEach((r) => {
      if (r && r.id) paintClaimedIds.add(r.id);
    });
    /* ADV18-1: live ROWS are plain objects with no
     * ref to claim, so an id-less profile held as a
     * live member of a non-first group (clone adopted
     * it while the builtin was live; builtin then
     * emptied) was claimed by neither set and the
     * first-name fallback painted it on the empty
     * first card too, while that card's Ping measured
     * zero members. Seed claimed refs (and ids) from
     * the live members themselves, per group — the
     * same seeding hydrateFromStore does from its
     * member lists. */
    if (typeof S.profilesOf === 'function') {
      try {
        (S.profilesOf(g.id) || []).forEach((p) => {
          if (!p) return;
          paintClaimedRefs.add(p);
          if (p.id) paintClaimedIds.add(p.id);
        });
      } catch (e) { /* paint must not die on claiming */ }
    }
  });
  const firstGroupIdByName = new Map();
  rawGroups.forEach((g) => {
    if (!firstGroupIdByName.has(g.name)) firstGroupIdByName.set(g.name, g.id);
  });
  const groups = rawGroups.map((g) => {
    if ((g.profiles || []).length) return g;
    const rec = persistedSubs.find((s) => s && s.id === g.id) || persistedSubs.find((s) => s && s.name === g.name) || null;
    /* ADV16-1: same adoption shape as hydrate — a
     * duplicate-id store must not paint/count twice. */
    const mine = dedupeProfilesById(persistedProfiles.filter((p) => p &&
      !paintClaimedRefs.has(p) && !(p.id && paintClaimedIds.has(p.id)) &&
      (p.subId === g.id || (!p.subId && p.group === g.name &&
        firstGroupIdByName.get(g.name) === g.id))));
    mine.forEach((p) => {
      paintClaimedRefs.add(p);
      if (p.id) paintClaimedIds.add(p.id);
    });
    if (!mine.length) return g;
    const rows = mine.map((p) => ({
      id: p.id, name: p.name, protocol: p.protocol, security: p.security,
      address: p.address, port: p.port,
      ms: (typeof p.ping === 'number') ? p.ping : null,
      error: null, viaTunnel: false, selected: false,
    }));
    const measured = rows.filter((r) => typeof r.ms === 'number' && r.ms > 0).sort((a, b) => a.ms - b.ms);
    return Object.assign({}, g, {
      profiles: rows,
      updatedAt: (rec && (rec.updatedAt || rec.lastFetchedAt)) || g.updatedAt || null,
      best: measured.length ? { name: measured[0].name, ms: measured[0].ms } : null,
    });
  });
  let picker = S.getPicker();
  /* BUILD 2109 H-UI3: Poster has no picker strip mount, so a
   * persisted non-'all' filter had no clear control and hid
   * every other subscription forever. Without the strip the
   * filter cannot stand — reset it (persisted) to All. */
  if (!pickerMount && picker !== 'all') { try { S.setPicker('all'); } catch {} picker = 'all'; }
  if (picker !== 'all' && !groups.some(g => g.id === picker)) { try { S.setPicker('all'); } catch {} picker = 'all'; }
  const sel = selectedProfile();
  const fmtTime = (ts) => {
    if (!ts) return 'never';
    const d = new Date(ts);
    return String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0');
  };
  const pills = ['<span class="pill' + (picker === 'all' ? ' on' : '') + '" data-picker="all" data-ember-wired="1">All subscriptions</span>']
    .concat(groups.map((g) => '<span class="pill' + (picker === g.id ? ' on' : '') + '" data-picker="' + esc(g.id) + '" data-ember-wired="1">' + esc(g.name) + '</span>')).join('');
  /* BUILD 2069 (one V2Ray page, PattNG/v2rayNG shape): this
   * painter IS the single config list — one grouped list, the
   * picker filters it, per-subscription Ping rides each group
   * header, and every row carries the full row actions (the old
   * Servers page's kebab: connect / ping / edit / share / QR /
   * rename / delete / restore). The old 6-row preview cards +
   * separate full list are gone; nothing is listed twice.
   * Hand-imported configs (no subscription) form the Imported
   * group under "All subscriptions" — v2rayNG's default group —
   * with no Ping button (Ping is per-subscription) and no
   * subscription kebab. Search / protocol Filter / chips narrow
   * the same list; rows cap at 12 per group ("+N more" expands)
   * and 200 rendered rows total (B-4), as the old list did. */
  const q = (typeof serversQuery === 'string') ? serversQuery : '';
  const protoFilter = (typeof serversFilter === 'string') ? serversFilter : 'all';
  const chip = (typeof serversGroup === 'string') ? serversGroup : 'all';
  const filtering = !!(q || protoFilter !== 'all' || chip !== 'all');
  /* BUILD 2104 (scan M-6): memoize the O(N) paint derivations.
   * Cache lives on the function (self-contained for extracted
   * harnesses); keys are profiles identity + length + a ping
   * checksum, so a repaint for selection/engine-word/search
   * reuses them while any profile/ping change busts the key. */
  const paintCache2104 = paintV2raySubsNow._cache2104 ||
    (paintV2raySubsNow._cache2104 = { byIdFor: null, byIdLen: -1, byId: null,
      chipsKey: '', chips: null, lists: new Map(), listsFor: null });
  if (paintCache2104.listsFor !== persistedProfiles) {
    paintCache2104.lists.clear(); paintCache2104.listsFor = persistedProfiles;
  }
  let storeById;
  if (paintCache2104.byIdFor === persistedProfiles &&
      paintCache2104.byIdLen === persistedProfiles.length && paintCache2104.byId) {
    storeById = paintCache2104.byId;
  } else {
    storeById = new Map(persistedProfiles.filter((p) => p && p.id).map((p) => [p.id, p]));
    paintCache2104.byIdFor = persistedProfiles;
    paintCache2104.byIdLen = persistedProfiles.length;
    paintCache2104.byId = storeById;
  }
  const rowMsOf = (r) => (typeof r.ms === 'number') ? r.ms
    : (typeof serverRowMs === 'function' && r && r.id)
      ? serverRowMs(storeById.get(r.id) || r) : null;
  const passFilters = (r) => {
    if (protoFilter !== 'all' && r.protocol !== protoFilter) return false;
    if (q && !((r.name || '') + ' ' + (r.address || '') + ' ' + (r.protocol || '')).toLowerCase().includes(q)) return false;
    if (chip === 'fast') { const m = rowMsOf(r); return m != null && m < 100; }
    if (chip === 'v2ray') return !r.engine || r.engine === 'v2ray' || r.engine === 'singbox';
    return true;
  };
  const sortFastest = (typeof settingGet === 'function') && settingGet('serversSort') === 'fastest';
  let shown = picker === 'all' ? groups.slice() : groups.filter((g) => g.id === picker);
  if (picker === 'all') {
    /* A profile still carrying a known subscription's subId is
     * that subscription's member (possibly stale beside a live
     * refresh, awaiting sync) — never re-labelled Imported. */
    const imported = dedupeProfilesById(persistedProfiles.filter((p) => p &&
      !paintClaimedRefs.has(p) && !(p.id && paintClaimedIds.has(p.id)) &&
      !(p.subId && groups.some((g) => g.id === p.subId))));
    if (imported.length) {
      const rows = imported.map((p) => ({
        id: p.id, name: p.name, protocol: p.protocol, security: p.security,
        address: p.address, port: p.port, engine: p.engine,
        ms: (typeof p.ping === 'number') ? p.ping : null,
        error: null, viaTunnel: false, selected: false,
      }));
      const measured = rows.filter((r) => typeof r.ms === 'number' && r.ms > 0).sort((a, b) => a.ms - b.ms);
      shown.push({ id: 'imported', name: 'Imported', builtin: false, imported: true,
        profiles: rows, updatedAt: null, error: null,
        best: measured.length ? { name: measured[0].name, ms: measured[0].ms } : null });
    }
  }
  const RENDER_CAP = 200; // B-4 cap, carried over from the old list
  const GROUP_ROWS = (typeof SERVERS_GROUP_ROWS === 'number') ? SERVERS_GROUP_ROWS : 12;
  let renderedRows = 0;
  const groupById = new Map();
  const cards = shown.map((g) => {
    groupById.set(g.id, g);
    /* BUILD 2104 M-6: filtered (+sorted) list memo per group.
     * Key: query/proto/chip/sort + group length + ms/error
     * checksum + id/name/address length sums — a ping result,
     * rename-to-different-length, add/remove or query change
     * busts it; a selection/engine repaint reuses it. */
    const gRows2104 = g.profiles || [];
    let msSum2104 = 0, errN2104 = 0, idHash2104 = 0, lenSum2104 = 0;
    for (const r2104 of gRows2104) {
      if (typeof r2104.ms === 'number') msSum2104 += r2104.ms;
      if (r2104.error) errN2104++;
      const id2104 = String(r2104.id || '');
      for (let i2104 = 0; i2104 < id2104.length; i2104++) idHash2104 = (idHash2104 * 31 + id2104.charCodeAt(i2104)) | 0;
      lenSum2104 += String(r2104.name || '').length + String(r2104.address || '').length;
    }
    const listKey2104 = [g.id, q, protoFilter, chip, sortFastest ? 1 : 0,
      gRows2104.length, msSum2104, errN2104, idHash2104, lenSum2104].join('|');
    let list = paintCache2104.lists.get(listKey2104);
    if (!list) {
      list = gRows2104.filter(passFilters);
      if (sortFastest) {
        list = list.slice().sort((a, b) => {
          const ma = rowMsOf(a), mb = rowMsOf(b);
          return (ma == null ? Infinity : ma) - (mb == null ? Infinity : mb);
        });
      }
      if (paintCache2104.lists.size > 64) paintCache2104.lists.clear();
      paintCache2104.lists.set(listKey2104, list);
    }
    if (filtering && !list.length) return '';
    const expanded = (typeof serversExpanded !== 'undefined') && serversExpanded.has(g.id);
    const showN = Math.min(expanded ? list.length : GROUP_ROWS, list.length,
      Math.max(0, RENDER_CAP - renderedRows));
    const rows = list.slice(0, showN).map((r, i) => {
      renderedRows++;
      const isSel = sel && r.id === sel.id;
      const ms = (typeof r.ms === 'number' && r.ms > 0) ? r.ms + ' ms' : (r.error ? 'Failed' : '\u2014');
      /* BUILD 2060 win-fresh (P20) + BUILD 2062 (scan M-2):
       * Fast (<=120 ms) / Slow marks; profileFlag gates the
       * country chip on the real ISO set. This plain row is the
       * fallback for a live-only member not yet synced to the
       * store; store rows are upgraded to buildServerRow (full
       * kebab actions) after the paint, below. */
      const flag = profileFlag(r);
      const health = isSel ? '<div class="h sel">Selected</div>'
        : (typeof r.ms === 'number' && r.ms > 0) ? ('<div class="h ' + pingHealth(r.ms).cls + '">' + pingHealth(r.ms).label + '</div>')
        : r.error ? '<div class="h" style="color:var(--red)">' + esc(String(r.error).slice(0, 40)) + '</div>' : '';
      return '<div data-srvslot="' + esc(r.id) + '"><div class="krow' + (isSel ? ' sel' : '') + '" data-profile="' + esc(r.id) + '" data-ember-wired="1">' +
        '<span class="flag">' + esc(flag) + '</span>' +
        '<div class="t"><div class="nm">' + esc(r.name) + (isSel ? ' \u25cf' : '') + '</div><div class="ds">' + esc(PROTO_LABEL[r.protocol] || (r.protocol || '').toUpperCase()) + (r.security ? ' \u00b7 ' + esc(secLabel(r.security)) : '') + ' \u00b7 ' + esc(r.address + ':' + r.port) + '</div></div>' +
        (typeof r.ms === 'number' && r.ms > 0 ? pingChipHtml(r.ms) : '<span class="pingplain ping-none">' + esc(r.error ? 'Failed' : '\u2014 ms') + '</span>') +
        '<span class="pingone" data-pingone="' + esc(r.id) + '" data-ember-wired="1">Ping</span></div></div>';
    }).join('');
    const extra = Math.max(0, list.length - showN);
    const autoRec = (store.subscriptions || []).find(x => x && x.id === g.id);
    const autoMeta = (autoRec && autoRec.autoUpdate === true)
      ? ' \u00b7 Auto-update every ' + (Number(autoRec.autoIntervalHours) || 24) + ' h' +
        (autoRec.nextAutoAt ? ', next ' + fmtTime(autoRec.nextAutoAt) : '') +
        (autoRec.autoFailures ? ' \u00b7 ' + autoRec.autoFailures + ' failed attempt(s), backing off' : '')
      : '';
    /* BUILD 2064 (L-2) + fix F2 (adversarial L-b): quota from
     * whichever source was fetched later (group vs record — a
     * store-only refresh updates only the record); a quota left
     * beside a fetch error is labelled last-known, never
     * presented as current. No header ever = no quota text. */
    const quotaRec = (store.subscriptions || []).find(x => x && x.id === g.id);
    const quotaPick = EP.pickSubscriptionQuota(g, quotaRec || null);
    const quotaStale = quotaPick.quota && (g.quotaStale === true ||
      (quotaPick.source === 'record' && !!(quotaRec && quotaRec.lastAutoError) &&
        quotaPick.at <= (Number(quotaRec.lastAutoAt) || 0)));
    const quotaText = EP.subscriptionQuotaText(quotaPick.quota, Date.now()) +
      (quotaStale ? ' (last known — refresh failed)' : '');
    const meta = (g.profiles || []).length + ' server' + ((g.profiles || []).length === 1 ? '' : 's') +
      (g.imported ? ' \u00b7 imported by hand'
        : ' \u00b7 Updated ' + fmtTime(g.updatedAt) + autoMeta +
          (quotaText ? ' \u00b7 ' + esc(quotaText) : '') +
          (g.error ? ' \u00b7 ' + esc(String(g.error).slice(0, 60)) : '')) +
      (filtering ? ' \u00b7 ' + list.length + ' shown' : '');
    const foot = '<div class="sgfoot"><span>Best: ' + (g.best ? '<b>' + esc(g.best.name) + ' \u2014 ' + g.best.ms + ' ms</b>' : '<b>not measured yet</b>') +
      '</span>' + (extra
        ? '<span data-expand="' + esc(g.id) + '" data-ember-wired="1" style="cursor:pointer">+' + extra + ' more in this group \u2014 tap to show all</span>'
        : '<span>Showing all ' + list.length + ' in this group</span>') + '</div>';
    /* BUILD 2063 (P-1/NEW-4): while this subscription's ping run
     * is live, its button is Stop with real progress (done/total)
     * — requestStop had no UI caller before. Win-fresh shapes
     * only: Ping is btn-o, Stop is the existing btn-red variant.
     * BUILD 2069: the subscription kebab (auto-update / pin /
     * fallback / remove) rides the same header — it used to live
     * only on the Servers page. Imported gets neither. */
    const pingSt = (typeof S.pingState === 'function') ? S.pingState() : { running: false };
    const pingBtn = g.imported ? ''
      : (pingSt.running && pingSt.subId === g.id)
        ? '<span class="btn btn-red" data-substop="' + esc(g.id) + '" data-ember-wired="1">Stop \u00b7 ' + pingSt.done + '/' + pingSt.total + '</span>'
        : '<span class="chipbtn o" data-subping="' + esc(g.id) + '" data-ember-wired="1">Ping</span>';
    /* BUILD 2072 (U-10): Imported carries its sample2 ⋮ too
     * (real menu in the subkebab handler below). */
    const kebab = '<span class="kebab" data-subkebab="' + esc(g.id) + '" data-ember-wired="1" title="' +
      (g.imported ? 'Imported options' : 'Subscription options') + '">\u22ee</span>';
    return '<div class="grouphead"><div class="t"><div class="nm">' +
      esc((g.builtin ? 'Built-in \u00b7 ' : '') + g.name) + '</div><div class="ds">' + meta +
      '</div></div>' +
      pingBtn + kebab + '</div>' +
      (rows || '<div class="line">No servers yet \u2014 tap Update to fetch this subscription.</div>') + foot;
  }).filter(Boolean).join('');
  if (pickerMount) pickerMount.innerHTML = '<div class="subpicker"><span class="pl">Subscriptions</span><div class="pills">' + pills +
    '</div><span class="btn btn-o" data-subupdate="1" data-ember-wired="1">Update</span></div>';
  /* Filter chips (All / V2Ray / Fast < 100 ms, real counts).
   * BUILD 2069: the old Mozilla / Lantern chips are gone — they
   * only linked to the engine pages the rail and seg already
   * reach, and this list is V2Ray configs only. */
  const chipsEl = document.getElementById('srv-chips');
  if (chipsEl) {
    const all = store.profiles || [];
    /* BUILD 2104 M-6: chip counts memo (profiles + ping key). */
    let pingSum2104 = 0;
    for (const p2104 of all) { if (!p2104) continue;
      if (typeof p2104.ping === 'number') pingSum2104 += p2104.ping;
      if (typeof p2104.lastPingMs === 'number') pingSum2104 += p2104.lastPingMs * 3; }
    const chipsKey2104 = all.length + '|' + pingSum2104;
    let chipCounts2104 = (paintCache2104.chipsFor === all &&
      paintCache2104.chipsKey === chipsKey2104) ? paintCache2104.chips : null;
    if (!chipCounts2104) {
      chipCounts2104 = {
        all: all.length,
        v2ray: all.filter((p) => (p.engine || 'v2ray') === 'v2ray' || p.engine === 'singbox').length,
        fast: all.filter((p) => { const m = (typeof serverRowMs === 'function') ? serverRowMs(p) : null; return m != null && m < 100; }).length,
      };
      paintCache2104.chipsFor = all;
      paintCache2104.chipsKey = chipsKey2104;
      paintCache2104.chips = chipCounts2104;
    }
    const chipDefs = [
      ['all', 'All \u00b7 ' + chipCounts2104.all],
      ['v2ray', 'V2Ray \u00b7 ' + chipCounts2104.v2ray],
      ['fast', 'Fast < 100 ms \u00b7 ' + chipCounts2104.fast],
    ];
    chipsEl.innerHTML = chipDefs.map(([k, label]) =>
      '<span class="chip' + (chip === k ? ' on' : '') + '" data-chip="' + k + '" data-ember-wired="1">' + esc(label) + '</span>').join('');
    chipsEl.querySelectorAll('[data-chip]').forEach((el) => {
      el.style.cursor = 'pointer';
      el.onclick = () => { serversGroup = el.dataset.chip; paintV2raySubs().catch(() => {}); };
    });
  }
  const capNote = renderedRows >= RENDER_CAP
    ? '<div class="line" style="grid-column:1 / -1">Showing the first ' + RENDER_CAP + ' rows \u2014 use the filter or search to narrow the list.</div>' : '';
  mount.innerHTML = (cards ||
    (filtering
      ? '<div class="line">No configs match \u2014 <span data-clearfilters="1" data-ember-wired="1" style="cursor:pointer;color:var(--orange)">clear search and filters</span>.</div>'
      : '<div class="line">No subscriptions yet.</div>')) + capNote;
  /* Upgrade store rows to the full row (kebab actions, traffic,
   * quarantine badge); live-only rows keep the plain select row. */
  if (typeof buildServerRow === 'function') {
    mount.querySelectorAll('[data-srvslot]').forEach((slot) => {
      const p = storeById.get(slot.dataset.srvslot);
      if (p && slot.replaceWith) slot.replaceWith(buildServerRow(p));
    });
  }
  /* BUILD 2072 (U-5): live-only fallback rows (not upgraded
   * to buildServerRow) get a real Ping handler — TCP ping
   * the row's address, write the result back to the live
   * row, repaint. Never a labelled-but-inert control. */
  mount.querySelectorAll('[data-pingone]').forEach((el) => {
    el.style.cursor = 'pointer';
    el.onclick = async (ev) => {
      ev.stopPropagation();
      const id = el.dataset.pingone;
      let liveRow = null;
      for (const g of groupById.values()) {
        liveRow = (g.profiles || []).find((r) => r.id === id) || liveRow;
        if (liveRow) break;
      }
      if (!liveRow) { showSvcError(new Error('That config is no longer in the list — refresh and tap Ping again.')); return; }
      const probe = { name: liveRow.name, address: liveRow.address, port: liveRow.port };
      try { await pingProfileInto(probe, el); } catch (e) { showSvcError(e); }
      if (typeof probe.ping === 'number' && probe.ping > 0) liveRow.ms = probe.ping;
      paintV2raySubs().catch(() => {});
    };
  });
  mount.querySelectorAll('[data-expand]').forEach((el) => {
    el.onclick = () => { serversExpanded.add(el.dataset.expand); paintV2raySubs().catch(() => {}); };
  });
  mount.querySelectorAll('[data-clearfilters]').forEach((el) => {
    el.onclick = () => {
      serversQuery = ''; serversFilter = 'all'; serversGroup = 'all';
      const inp = document.getElementById('srv-q'); if (inp) inp.value = '';
      paintV2raySubs().catch(() => {});
    };
  });
  mount.querySelectorAll('[data-subkebab]').forEach((el) => {
    el.style.cursor = 'pointer';
    el.onclick = (ev) => {
      ev.stopPropagation();
      const g = groupById.get(el.dataset.subkebab);
      if (!g || typeof showMenu !== 'function') return;
      if (g.imported) {
        const items = [];
        const measured = (g.profiles || [])
          .filter((r) => typeof r.ms === 'number' && r.ms > 0)
          .sort((a, b) => a.ms - b.ms);
        if (measured.length) items.push({ label: 'Select fastest measured', fn: async () => {
          store.selectedProfileId = measured[0].id;
          await storeSet('selectedProfileId', measured[0].id);
          paintV2raySubs().catch(() => {});
        } });
        items.push({ label: 'Import file\u2026', fn: () => pickConfigFile() });
        items.push({ label: 'Remove all imported configs', fn: async () => {
          if (!(await emberConfirm('Remove all ' + (g.profiles || []).length + ' imported config(s)?'))) return;
          const ids = new Set((g.profiles || []).map((r) => r.id));
          store.profiles = (store.profiles || []).filter((p) => !ids.has(p.id));
          if (ids.has(store.selectedProfileId)) {
            store.selectedProfileId = (store.profiles[0] || {}).id || null;
            await storeSet('selectedProfileId', store.selectedProfileId);
          }
          await persistProfiles();
          renderV2rayList();
        } });
        showMenu(el, items);
        return;
      }
      if (typeof subscriptionMenuItems !== 'function') return;
      showMenu(el, subscriptionMenuItems({ subId: g.id, name: g.name, builtin: !!g.builtin,
        profiles: (g.profiles || []).map((r) => storeById.get(r.id) || r) }));
    };
  });
  (pickerMount || mount).querySelectorAll('[data-picker]').forEach((el) => {
    el.style.cursor = 'pointer';
    el.onclick = () => { S.setPicker(el.dataset.picker); paintV2raySubs().catch(() => {}); };
  });
  const upd = document.querySelector('[data-subupdate]');
  if (upd) {
    upd.style.cursor = 'pointer';
    upd.onclick = async () => {
      if (v2raySubsUpdating) return;
      v2raySubsUpdating = true;
      const oldLabel = upd.textContent;
      /* BUILD 2062 (H-10): the button narrates the run — which
       * subscription is fetching, what each one yielded — instead
       * of a bare "Updating…" for a 1.2 MB / ~5,215-config fetch.
       * The label is the only live element mid-run (the cards
       * re-render on completion below). */
      const fmtBytesShort = (n) => (n >= 1024 * 1024 ? (n / (1024 * 1024)).toFixed(1) + ' MB' : Math.max(1, Math.round(n / 1024)) + ' KB');
      try {
        await S.updateAllSubscriptions((m) => {
          if (!m || !m.sub) return;
          if (m.phase === 'fetching') upd.textContent = 'Fetching ' + m.sub.name + '… (' + (m.index + 1) + ' of ' + m.total + ')';
          else if (m.phase === 'done') upd.textContent = m.sub.name + ': ' + fmtBytesShort(m.bytes || 0) + ' → ' + m.count + ' configs';
          else if (m.phase === 'failed') upd.textContent = m.sub.name + ': failed — continuing…';
        });
        await syncSubsProfilesToStore();
        /* BUILD 2063 (F-4): a manual update resets auto-update
         * backoff and re-arms the next slot from now. */
        const S2 = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
        let touched = false;
        for (const rec of (store.subscriptions || []).map(normalizeSubscription)) {
          if (rec.autoUpdate === true && S2 && S2.subAutoNextAfter) {
            rec.autoFailures = 0; rec.lastAutoError = '';
            rec.lastAutoAt = Date.now();
            rec.nextAutoAt = S2.subAutoNextAfter(rec, Date.now(), true);
            touched = true;
          }
        }
        if (touched) await persistSubscriptions();
      } catch (e) { showSvcError(e); }
      v2raySubsUpdating = false;
      upd.textContent = oldLabel;
      paintV2raySubs().catch(() => {});
      /* BUILD 2062 FIX (MATRIX-2): the rail footer + Servers nav tag
       * kept the pre-Update config count until the next navigation
       * (paintV2raySubs/paintEnginePage never refreshed them). */
      refreshRailStates();
      if (currentScreen === 'v2ray') paintEnginePage();
    };
  }
  mount.querySelectorAll('[data-subping]').forEach((el) => {
    el.style.cursor = 'pointer';
    el.onclick = async () => {
      if (S.pingInFlight()) { showSvcNote('A ping run is already in progress.'); return; }
      /* BUILD 2063 (P-1): repaint at most twice a second during a
       * full-subscription run (a DarkPX pass settles ~1,247 profiles;
       * repainting per profile would jank the page), and paint once
       * immediately so the Stop button + progress appear at once. */
      let lastPaint = 0;
      const progressPaint = (m) => {
        try { const sm = smart2105(); if (sm && sm.recordPing && m && m.profile && m.result)
          sm.recordPing(m.profile, typeof m.result.ms === 'number' ? m.result.ms : null,
            typeof m.result.ms === 'number'); } catch {}
        if (!m || !m.done) return;
        const t = Date.now();
        if (t - lastPaint < 500 && m.done < m.total) return;
        lastPaint = t;
        paintV2raySubs().catch(() => {});
      };
      const run = S.pingSubscription(el.dataset.subping, progressPaint);
      paintV2raySubs().catch(() => {});
      try {
        const r = await run;
        /* Results land on the store copies (hydrated members ARE the
         * store profiles; fetched members were synced into the store
         * on Update) — persist so a restart keeps the measurements. */
        try { await persistProfiles(); } catch (e) { /* results still painted below */ }
        if (r && r.empty) showSvcNote(r.note);
        else if (r && r.stopped) showSvcNote('Ping stopped \u2014 measured ' + r.measured + ', failed ' + r.failed + ' of ' + r.total + ' in this subscription.');
        else if (r) showSvcNote('Ping done \u2014 ' + r.measured + ' measured, ' + r.failed + ' failed of ' + r.total + (r.best ? '; best ' + r.best.ms + ' ms.' : '.'));
      } catch (e) { showSvcError(e); }
      paintV2raySubs().catch(() => {});
    };
  });
  mount.querySelectorAll('[data-substop]').forEach((el) => {
    el.style.cursor = 'pointer';
    el.onclick = () => {
      /* Instant cancel: host kills the run's in-flight cores; the
       * ping run settles and its handler paints the final state. */
      el.textContent = 'Stopping\u2026';
      if (typeof S.requestStop === 'function') S.requestStop();
    };
  });
  mount.querySelectorAll('[data-profile]').forEach((el) => {
    el.style.cursor = 'pointer';
    el.onclick = async () => {
      /* BUILD 2097: selection paints locally in the click
       * frame; the store write rides behind it instead of
       * gating a full list repaint. */
      const prevSel2098 = store.selectedProfileId;
      store.selectedProfileId = el.dataset.profile;
      mount.querySelectorAll('[data-profile]').forEach((r) =>
        r.classList.toggle('sel', r === el));
      paintEnginePage();
      /* BUILD 2098 (scan Low): a failed save was swallowed —
       * the selection looked saved and reverted on restart.
       * Roll back and name the failure. */
      storeSet('selectedProfileId', store.selectedProfileId).catch((e) => {
        if (store.selectedProfileId === el.dataset.profile) {
          store.selectedProfileId = prevSel2098;
          mount.querySelectorAll('[data-profile]').forEach((r) =>
            r.classList.toggle('sel', r.dataset.profile === prevSel2098));
          paintEnginePage();
        }
        showSvcError(new Error('Could not save the selected config: ' +
          String((e && e.message) || e)));
      });
    };
  });
  /* BUILD 2062 (B-4/H-10): NO silent auto-fetch. The first paint
   * used to fetch BOTH built-ins in the background (DarkPX alone is
   * a 1.2 MB body / ~5,215 configs parsed in the renderer, then
   * written to the store) with no progress shown. Subscriptions are
   * fetched only when the user taps Update — the button shows its
   * progress via the updating flag, and each group card says so
   * ("No servers yet — tap Update to fetch this subscription"). */
}
function paintEnginePage() {
  const eng = currentScreen;
  if (!ENGINES.includes(eng)) return;
  const profiles = store.profiles || [];
  // BUILD 2044 (F5 fidelity): engines whose branch below does
  // not compose its own hero suffix (lantern) keep the template's baked one —
  // seed the suffix cache from it (minus the old "Status <b>…</b>
  // —" lead) so setHeroSub normalises the line and later state
  // changes re-compose it instead of dropping it.
  if (heroSubSuffixByScreen[eng] === undefined) {
    const sub0 = document.querySelector('#app .hero .sub');
    const m = sub0 && /—\s*([\s\S]*)$/.exec(sub0.textContent || '');
    if (m) heroSubSuffixByScreen[eng] = m[1].trim();
  }
  if (eng === 'v2ray') {
    const mine = profiles.filter(p => p.engine === 'v2ray' || p.engine === 'singbox'); // ADV10-2: both faces count
    const p = selectedProfileFor('v2ray');
    setHeroSub(mine.length
      ? mine.length + ' config(s) on this machine; the selected one runs on the Connect button.'
      : 'no configs yet; use Add config or Add subscription above.');
    /* BUILD 2060 win-fresh (P21): the approved sample's hint is the
     * subscription config count, and the selected-config card is the
     * engine tag + country-prefixed name + protocol · security ·
     * address · ms · Built-in · group. */
    const vhint = document.querySelector('#app .head .hint');
    /* BUILD 2070 sample2 hint verbatim; count lives in railfoot.
     * (Perf: no subscriptionGroups() rebuild just for a hint.) */
    const card = cardByHead(document, /selected config/i);
    if (p) {
      const live = liveProfileOf(p);
      const pingMs = (live && live.ms != null) ? live.ms : p.ping;
      const grp = (live && live.group) || p.group;
      const bits = [(PROTO_LABEL[p.protocol] || p.protocol) + (p.security ? ' · ' + secLabel(p.security) : ''),
        p.address ? p.address + ':' + p.port : 'verbatim JSON']; // BUILD 2064 (M-1)
      if (grp) bits.push(((live && live.builtin) || String(p.subId || '').indexOf('builtin-') === 0 ? 'Built-in · ' : '') + grp);
      setCard(card, 'V2Ray', displayNameOf(p) + ' \u25cf', bits.join(' · '));
      const chipEl = document.getElementById('v2ray-selected-ping');
      if (chipEl) chipEl.innerHTML = pingChipHtml(pingMs != null ? pingMs : null);
      const noteEl = document.getElementById('v2ray-selected-ping-note');
      if (noteEl) noteEl.textContent = pingMs != null
        ? 'TCP ping \u2014 not through the tunnel.' : 'Not measured yet \u2014 tap Ping.';
    } else {
      const chipEl = document.getElementById('v2ray-selected-ping');
      if (chipEl) chipEl.innerHTML = pingChipHtml(null);
    }
    paintV2rayConnectChip(); // BUILD 2089: same mapping as route button
    const bytesEl = document.getElementById('v2ray-session-bytes');
    if (bytesEl) bytesEl.textContent =
      fmtBytes(profiles.reduce((a, x) => a + (x.upBytes || 0), 0)) + ' / ' +
      fmtBytes(profiles.reduce((a, x) => a + (x.downBytes || 0), 0));
    const exitEl = document.getElementById('v2ray-session-exit');
    if (exitEl) exitEl.textContent =
      (typeof window !== 'undefined' && window.__emberExitIp && isConnectedWord(engineState.get('v2ray')))
        ? window.__emberExitIp : '\u2014';
    paintV2raySubs().catch(() => {});
    /* BUILD 2062 (appearance): the win-fresh V2Ray sample has ONE
     * "Routing & DNS" card, not two krows — the values live on
     * #v2ray-routing-val / #v2ray-dns-val now, and the card navigates
     * to Settings (the full DNS/Routing panels live there, in
     * Advanced) exactly as the old rows did. */
    const rtVal = document.getElementById('v2ray-routing-val');
    if (rtVal) rtVal.innerHTML = esc(ROUTING_LABELS[settingGet('routingPreset')] || 'Global') + ' <span class="chev">›</span>';
    const dnsVal = document.getElementById('v2ray-dns-val');
    if (dnsVal) {
      const dp = settingGet('dnsPreset');
      dnsVal.innerHTML = esc(dp === 'cloudflare' ? 'Cloudflare' : dp === 'custom' ? 'Custom' : 'Global') + ' <span class="chev">›</span>';
    }
    const rdCard = document.getElementById('v2ray-routing-dns');
    if (rdCard && !rdCard.dataset.emberWired) { rdCard.dataset.emberWired = '1'; rdCard.style.cursor = 'pointer'; rdCard.onclick = () => { location.hash = '#/settings'; }; }
  } else if (eng === 'mozilla') {
    setHeroSub('account state is read from the running core.');
    paintMozillaAccount();
    startMozillaStatusPolling(); // BUILD 2049 (D6): status refresh while the page is open
    paintMozillaLocations().catch(() => {});
    const sess = cardByHead(document, /session/i);
    setStat(cardByHead(document, /speed/i), 'upload', null); setStat(cardByHead(document, /speed/i), 'download', null);
  } else if (eng === 'lantern') {
    /* BUILD 2059 Phase 3 (H4, B-LAN): the "Private server" card
     * branch is DELETED — it rendered "Added" + "Use this server" /
     * "Remove" chips via innerHTML with NO click wiring, and its
     * copy ("Lantern exits through your server") was false:
     * private servers are not supported (B-LAN) and the host API
     * has no such route (controllers.js addPrivateServer throws
     * naming that). The Settings rows carry the honest disabled
     * state instead. */
    const sess = cardByHead(document, /session/i);
    setStat(cardByHead(document, /speed/i), 'upload', null); setStat(cardByHead(document, /speed/i), 'download', null);
    /* BUILD 2070: server list card (Mozilla-page style) +
     * live speed line, mounted once per page paint. */
    if (!document.getElementById('lantern-servers')) {
      const speedCard = cardByHead(document, /speed/i);
      const card = document.createElement('div');
      card.className = 'panel';
      card.innerHTML = '<div class="phead"><span class="ptitle">Servers</span></div>' +
        '<div class="note">Tap a server to select it. Ping chips use the same colours as Mozilla and V2Ray.</div>' +
        '<div id="lantern-servers" class="scroll" style="max-height:300px;overflow-y:auto;padding-right:4px"><div class="note">Loading servers\u2026</div></div>' +
        '<div class="kv"><span class="k">Live speed</span><span class="v" id="lantern-speed">\u2014</span></div>';
      if (speedCard && speedCard.parentNode) speedCard.parentNode.insertBefore(card, speedCard);
      else if (sess && sess.parentNode) sess.parentNode.appendChild(card);
    }
    paintLanternServers().catch(() => {});
    startLanternLivePolling();
    CTRLS.lantern.selected().then(sel => {
      const val = krowVal(/server selection/i);
      if (val && sel) val.innerHTML = esc(sel.name || sel.id || sel.serverId || 'Automatic') + ' <span class="chev">›</span>';
      const set = (id, txt) => { const el = document.getElementById(id); if (el) el.textContent = txt; };
      if (sel) {
        set('lantern-exit', sel.name || sel.id || 'Automatic');
        set('lantern-last-exit', sel.name || sel.id || '—');
        set('lantern-latency', sel.ping != null ? sel.ping + ' ms' : (sel.latency != null ? sel.latency + ' ms' : '—'));
      }
    }).catch(() => {});
    paintLanternSessions(); // BUILD 2062 (H-6): Recent sessions + week chart + time totals
  }
  // Engines without their own setHeroSub call above get the
  // normalised line from the seeded suffix.
  if (eng === 'lantern') setHeroSub();
  paintUnprovenAdoptionBanner(eng);
}
/* BUILD 2062 (M-4): a boot-adopted session whose proof failed is
 * painted Idle with no explanation — this banner IS the
 * explanation. It sits at the top of the engine page while the
 * flag stands, names the unproven state, and offers the one safe
 * action: stop the orphaned child (Disconnect), after which the
 * engine is Idle for real and a fresh Connect re-proves. The
 * flag clears on any engine transition, so the banner never
 * outlives the state. */
function paintUnprovenAdoptionBanner(eng) {
  const mount = document.querySelector('#app .scroll, #app .content') || document.querySelector('#app');
  if (!mount) return;
  const old = document.getElementById('unproven-adoption-banner');
  if (old) old.remove();
  const EC = window.EmberControllers || {};
  const rec = EC.unprovenAdoptions && EC.unprovenAdoptions[eng];
  if (!rec) return;
  const label = rec.ctrl === 'singbox' ? 'sing-box' : (eng === 'lantern' ? 'Lantern' : eng === 'mozilla' ? 'Mozilla' : 'V2Ray');
  const div = document.createElement('div');
  div.id = 'unproven-adoption-banner';
  div.style.cssText = 'margin:0 0 12px;padding:10px 12px;border:1px solid rgba(255,179,71,.5);border-radius:10px;background:rgba(255,179,71,.08);font-size:13px;line-height:1.5;color:var(--text);display:flex;gap:10px;align-items:center;justify-content:space-between;';
  const span = document.createElement('span');
  span.textContent = label + ' is still running from before the restart, but its connection could not be re-verified — ' + (rec.reason || 'the tunnel did not re-verify') + '. Disconnect to stop it, then connect again to verify.';
  const btn = document.createElement('button');
  btn.className = 'btn btn-ghost';
  btn.textContent = 'Disconnect';
  btn.onclick = async () => {
    btn.disabled = true; btn.textContent = 'Disconnecting…';
    try {
      const ctrls = (window.EmberControllers || {}).controllers || {};
      if (eng === 'lantern' && ctrls.lantern && typeof ctrls.lantern.disconnect === 'function') await ctrls.lantern.disconnect();
      else if (rec.ctrl && ctrls[rec.ctrl] && typeof ctrls[rec.ctrl].stop === 'function') await ctrls[rec.ctrl].stop();
      else throw new Error('No stop path for this engine.');
      showSvcNote('Stopped the unverified session. Connect again to verify.');
    } catch (e) {
      showSvcError('Could not stop the unverified session: ' + (e && e.message ? e.message : e));
      btn.disabled = false; btn.textContent = 'Disconnect';
    }
  };
  div.appendChild(span); div.appendChild(btn);
  mount.prepend(div);
}
/* BUILD 2049 (Item 1, D3) + WS-C (review H-6): the V2Ray
 * donor's hooks — the handoff's donor lifecycle needs a
 * SELECTED Xray config, which only app.js can build. WS-C:
 * the donor starts the v2ray FACE directly at controller
 * level — never through the toggleConnect funnel, whose catch
 * swallows a failure into the emergency dialog and leaves the
 * handoff burning its full 60 s donor wait on a donor that
 * already failed. The preparation mirrors the funnel's v2ray
 * branch exactly (selection, sing-box profiles, ByeDPI hop,
 * traffic session), every failure THROWS to the handoff
 * (fail-fast), and the starter RETURNS the controller it
 * actually started — the same object the donor wait reads
 * and the donor stop stops. */
/* BUILD 2062 (B-2): the V2Ray through-tunnel proof options, shared
 * by every V2Ray/sing-box connect site (donor face + toggle funnel).
 * BUILD 2069: TUN rises FIRST (v2rayNG shape, controllers.js
 * ProcEngine._startAttempt) so the core outbound is never captured
 * mid-flow; extraProof is the same
 * real-HTTPS-fetch honesty gate Mozilla uses (fetchThroughSocksProof
 * via /api/net/speed-test, 1000 bytes from speed.cloudflare.com).
 * A failed proof tears the start down exactly like any other proof
 * failure (ProcEngine._startImpl catch: tun stopped, proc stopped,
 * word 'Failed' with the proof's plain sentence) — 'Connected' is
 * never stamped on a tunnel that carried no bytes. The proof result
 * (ms) is kept on window.__emberV2rayProof for the Home page. */
/* BUILD 2063 (W-E, O-2): the per-app rule for a connect, or
 * null when off (the default). Applies to the TUN sessions
 * Ember owns (V2Ray/sing-box/Mozilla via the bridge); Lantern
 * owns its own TUN and its daemon API has no per-app surface,
 * so Lantern is not per-app routed — the Settings panel says
 * so plainly. Host validation (tun-manager normalizePerApp)
 * is the authority; this only shapes the rule. */
function perAppOpts() {
  if (settingGet('perAppEnabled') !== true) return null;
  const apps = Array.isArray(settingGet('perAppApps')) ? settingGet('perAppApps') : [];
  return { mode: settingGet('perAppMode') === 'include' ? 'include' : 'exclude', apps: apps.slice() };
}
/* BUILD 2063 (F-1): ONE connect-opts builder for both V2Ray
 * connect sites (donor face + toggleConnect), so a setting
 * can never reach one site and miss the other (the toggle
 * site had already drifted: no C-3 DNS opts, no
 * http/wireguard/masque protocols). Custom routing rules
 * ride here; probe configs (ping / speed / DNS ping)
 * deliberately exclude them — a measurement must not be
 * steered by the rules it is measuring around. */
/* BUILD 2063 (F-5): balancer pool members for a connect —
 * the fastest measured Xray profiles of the chosen
 * subscription (settings.poolSubId, '' = the selected
 * profile's subscription), capped by settings.poolCount.
 * Fewer than 2 eligible members is a named connect error,
 * never a silent single-outbound "pool". Default OFF. */
function poolProfilesForConnect(profile) {
  if (settingGet('poolEnabled') !== true) return null;
  const subId = String(settingGet('poolSubId') || '') || (profile && profile.subId) || '';
  const count = Math.max(2, Math.min(32, Number(settingGet('poolCount')) || 8));
  /* M-R7: ONLY measured members — unmeasured/failed profiles
   * never enter the observatory pool on a "fastest measured"
   * claim. */
  const measuredMs = x => (typeof x.ping === 'number' ? x.ping
    : (typeof x.lastPingMs === 'number' ? x.lastPingMs : null));
  const members = (store.profiles || [])
    /* BUILD 2064 (M-1): custom profiles never join the pool. */
    .filter(x => x && x.engine !== 'singbox' && !EP.isCustomProfile(x) && !x.quarantined &&
      measuredMs(x) !== null &&
      (!profile || x.id !== profile.id) &&
      (subId ? x.subId === subId : true))
    .sort((a, b) => measuredMs(a) - measuredMs(b))
    .slice(0, count);
  if (members.length < 2) {
    throw new Error('Balancer pool is on but only ' + members.length +
      ' measured eligible Xray profile(s) are available' + (subId ? ' in the chosen subscription' : '') +
      ' — update/ping a subscription first, pick another pool source in Settings, or turn the pool off.');
  }
  return { profiles: members, strategy: settingGet('poolStrategy') || 'leastPing' };
}
/* BUILD 2063 (F-5): the chain hop profile, or null. A hop
 * that vanished / is sing-box / is the selected profile
 * itself is a named connect error, never silently dropped. */
function chainProfileForConnect(profile) {
  if (settingGet('chainEnabled') !== true) return null;
  const id = String(settingGet('chainProfileId') || '');
  const hop = (store.profiles || []).find(x => x && x.id === id) || null;
  if (!hop) throw new Error('Proxy chain is on but no hop profile is chosen — pick one in Settings (Routing) or turn the chain off.');
  if (profile && hop.id === profile.id) throw new Error('Proxy chain hop cannot be the selected profile itself — pick a different hop in Settings.');
  if (hop.engine === 'singbox') throw new Error('Chain hop "' + hop.name + '" runs on the sing-box core and cannot be an Xray chain hop — pick an Xray profile.');
  /* BUILD 2064 (M-1): custom profiles cannot be the hop. */
  if (EP.isCustomProfile(hop)) throw new Error('Chain hop "' + hop.name + '" is a custom profile and cannot be a chain hop — pick a regular Xray profile in Settings.');
  if (hop.quarantined) throw new Error('Chain hop "' + hop.name + '" is quarantined — restore it on the V2Ray page or pick another hop.');
  return hop;
}
/* BUILD 2063 (PattNG low): per-session metrics port — a
 * random loopback port instead of the fixed 49201, so a
 * second Ember/xray instance cannot collide with this
 * session's accounting endpoint. The traffic poller reads
 * window.__emberMetricsPort (controllers.js). */
function allocateMetricsPort() {
  /* M-R8: never the ping slot range (10950-10981), the SOCKS/
   * HTTP inbounds, or the sing-box clash port; and the poller
   * global is set only after a SUCCESSFUL connect (callers),
   * so a failed/second connect cannot repoint accounting. */
  const excluded = new Set([10808, 10810, 10811, 20862, 49201, 49202]);
  let port = 0;
  do { port = 20000 + Math.floor(Math.random() * 40000); }
  while (excluded.has(port) || (port >= 10950 && port <= 10981));
  return port;
}
function noteMetricsPortConnected(port) {
  try { window.__emberMetricsPort = port; } catch {}
}
function xrayConnectOpts(extra, profile) {
  return Object.assign({
    remoteDns: settingGet('remoteDns'),
    domainStrategy: settingGet('domainStrategy'),
    routingPreset: settingGet('routingPreset'),
    sniffing: settingGet('sniffing'),
    fakeDns: settingGet('fakeDns'),
    dnsPreset: settingGet('dnsPreset'),
    dnsTransport: settingGet('dnsTransport'),
    localDns: settingGet('localDns'),
    listenAddress: settingGet('listenAddress'),
    lanSharing: settingGet('lanSharing'),
    trafficAccounting: settingGet('trafficAccounting'),
    dnsHosts: settingGet('dnsHosts') || [],
    dnsSplit: settingGet('dnsSplit') === true, // BUILD 2063 (C-3), default OFF
    dnsHijack53: settingGet('dnsHijack53') !== false, // BUILD 2086 PattNG default
    inTunnelDnsOnly: settingGet('inTunnelDnsOnly') === true,
    customRules: customRulesList(), // BUILD 2063 (F-1)
    fragment: settingGet('fragment') ? { enabled: true, randomGeometry: !!settingGet('fragmentRandomGeometry') } : undefined,
    mux: settingGet('mux') === true,
    // BUILD 2063 (W-F): H-4 switches + lows + F-5 pool/chain.
    udpRelay: settingGet('udpRelay') !== false,
    sniffHttp: settingGet('sniffHttp') !== false,
    sniffTls: settingGet('sniffTls') !== false,
    sniffQuic: settingGet('sniffQuic') === true,
    sniffRouteOnly: settingGet('sniffRouteOnly') === true,
    blockQuic: settingGet('blockQuic') === true,
    httpInbound: settingGet('httpInbound') === true,
    httpPort: (() => { const hp = Number(settingGet('httpPort')) || 10811;
      return (hp >= 10950 && hp <= 10981) || hp === 10808 ? 10811 : hp; })(), // M-R8 slot-range collision
    muxXudpConcurrency: Number(settingGet('muxXudpConcurrency')) || 0,
    muxXudpProxyUdp443: settingGet('muxXudpProxyUdp443') || 'reject',
    metricsPort: allocateMetricsPort(),
    pool: poolProfilesForConnect(profile || null),
    poolCatchAll: settingGet('poolCatchAll') !== false,
    chainProfile: chainProfileForConnect(profile || null),
  }, extra || {});
}
function singboxConnectOpts(extra) {
  return Object.assign({
    remoteDns: settingGet('remoteDns'),
    dnsPreset: settingGet('dnsPreset'),
    dnsTransport: settingGet('dnsTransport'),
    localDns: settingGet('localDns'),
    listenAddress: settingGet('listenAddress'),
    lanSharing: settingGet('lanSharing'),
    customRules: customRulesList(), // BUILD 2063 (F-1): translated, untranslatable fails by name
  }, extra || {});
}
/* BUILD 2064 (M-1): the custom-profile connect plan, shared
 * by both V2Ray connect sites (donor face + toggleConnect).
 * Incompatible Ember features refuse BY NAME before anything
 * starts (no ByeDPI hop is ever started for a custom
 * profile); the verbatim build itself refuses privacy /
 * conflict shapes by name (profiles.js). The proof path is
 * unchanged: ProcEngine SOCKS proof on the controller port,
 * TUN bridge, through-TUN proof — Connected is still earned
 * only by traffic. */
function customConnectPlan(p, socksPort, proxyMode, lanAuth) {
  const bad = [];
  if (settingGet('poolEnabled') === true) bad.push('the balancer pool');
  if (settingGet('chainEnabled') === true) bad.push('the proxy chain');
  if (settingGet('byedpiHop') === true) bad.push('the ByeDPI hop');
  if (p.protocol === EP.CUSTOM_PROTOCOL &&
      customRulesList().some(r => r && r.enabled !== false)) bad.push('custom routing rules');
  if (p.protocol === EP.CUSTOM_OUTBOUND_PROTOCOL) {
    if (settingGet('fragment') === true) bad.push('fragment');
    if (settingGet('mux') === true) bad.push('mux');
  }
  if (bad.length) {
    throw new Error('"' + p.name + '" is a ' +
      (p.protocol === EP.CUSTOM_PROTOCOL ? 'verbatim custom config' : 'custom outbound') +
      ' — ' + bad.join(', ') + ' cannot apply to it. Turn ' +
      (bad.length === 1 ? 'it' : 'them') + ' off in Settings, or pick a regular profile.');
  }
  const opts = xrayConnectOpts({
    socksPort, lanAuth: lanAuth || null, hop: null,
    proofUdp: !proxyMode,
  }, p);
  return EP.buildCustomXrayConfig(p, opts);
}
/* After a custom connect proves: state plainly what ran,
 * what Ember added, and whether counters exist. The
 * metrics port is noted only when counters are real; 0 =
 * honestly unavailable (the poller stays quiet). */
function noteCustomConnected(p, built) {
  noteMetricsPortConnected(built.trafficAvailable ? built.metricsPort : 0);
  shellLog('shell custom connect profile=' + p.name + ' protocol=' + p.protocol +
    ' proofInbound=' + (built.proofInbound.tag || '(untagged)') +
    ' injected=' + built.proofInbound.injected +
    ' trafficAvailable=' + built.trafficAvailable);
  if (p.protocol === EP.CUSTOM_PROTOCOL) {
    showSvcNote('Custom config connected verbatim — Ember DNS, routing preset and sniffing settings do not apply to it. ' +
      'LAN sharing and the HTTP inbound do not apply to a full custom config either. ' +
      (built.proofInbound.injected
        ? 'Ember added its loopback proof SOCKS inbound (' + EP.EMBER_PROOF_INBOUND_TAG + ') for the tunnel proof. '
        : 'Your loopback SOCKS inbound is used for the tunnel proof. ') +
      (built.trafficAvailable ? 'Traffic counters come from the config\'s own stats/metrics.'
        : 'Traffic counters are unavailable: the config has no stats/metrics section' +
          (Number(settingGet('sessionBudgetMb')) > 0
            ? ', so the session data budget cannot be enforced for it.' : '.')));
  } else {
    showSvcNote('Custom outbound connected — your outbound runs as written; Ember DNS and routing apply around it.');
  }
}
/* H-R6: does per-app routing send Ember's own process (the
 * proof fetch runs in the main process) direct? Include mode
 * tunnels only listed apps; exclude mode bypasses listed. */
function perAppShellDirect() {
  const perApp = perAppOpts();
  if (!perApp) return false;
  const shellNames = ['ralysnd ember.exe', 'ember.exe', 'electron.exe'];
  const listed = (perApp.apps || []).some(a => shellNames.includes(String(a).toLowerCase()));
  return perApp.mode === 'include' ? !listed : listed;
}
function v2rayProofOpts(socksPort) {
  const port = Number(socksPort) || 10808;
  return {
    extraProof: async () => {
      const r = await CTRLS.fetchThroughSocksProof(port, 'V2Ray');
      try { window.__emberV2rayProof = { ok: true, ms: (r && r.ms) || null, exitIp: (r && r.exitIp) || null, at: Date.now() }; } catch {}
      return r;
    },
    /* BUILD 2063 (K-2) + fix H-R6: through-TUN proof after
     * the bridge rises, exit-IP compared against the SOCKS
     * exit; per-app shell-direct replaces (never fakes) it. */
    tunProof: async () => {
      const r = await CTRLS.fetchThroughTunProof('V2Ray',
        { socksPort: port, shellDirect: perAppShellDirect() });
      try { window.__emberV2rayTunProof = { ok: true, ms: (r && r.ms) || null, exitIp: (r && r.exitIp) || null, at: Date.now() }; } catch {}
      return r;
    },
  };
}
/* BUILD 2062 (M-3): the sing-box clash API secret — 32 hex chars
 * from crypto randomness, fresh on every connect. Falls back to
 * Math.random only if crypto is unavailable (never in Electron);
 * the secret is per-session either way and never persisted. */
function newClashSecret() {
  try {
    const b = new Uint8Array(16);
    (window.crypto || self.crypto).getRandomValues(b);
    return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
  } catch {
    let s = '';
    for (let i = 0; i < 32; i++) s += '0123456789abcdef'[Math.floor(Math.random() * 16)];
    return s;
  }
}
/* ADV8-1 audit sibling: how long the donor start waits for
 * a pre-existing V2Ray attempt (either face) to settle
 * before refusing — the donor wait's own 60 s class. A seam
 * so locks can compress it. */
let v2rayDonorFaceWaitMs = 65000;
async function startV2rayDonorFace() {
  const sb = CTRLS.singbox; // sing-box second core (hy2/tuic/naive/snell/anytls profiles)
  if (CTRLS.v2ray.running) { CTRLS.v2ray.borrowed = true; return CTRLS.v2ray; }
  if (sb && sb.running) { sb.borrowed = true; return sb; }
  /* ADV8-1 audit sibling: a face CONNECTING (flight/ops,
   * running still false) used to fall through and spawn the
   * OTHER core beside the user's attempt — two cores, one
   * word, TUN conflict. Wait (bounded) for the pre-existing
   * attempt to settle: if it lands Connected it is the
   * user's session, borrowed, never owned/stopped by the
   * handoff; if it settles dead the spawn below proceeds;
   * if it is still in flight at the bound, refuse honestly
   * instead of spawning a second core.
   * ADV10-4: the toggle's PRE-CONTROLLER window is the same
   * attempt with no face evidence yet — a user Xray toggle
   * (lanSharing/byedpiHop on) paints Connecting and claims
   * its token, then awaits lanPass/hop before any face
   * registers a flight/op. Face-only checks spawned owned
   * (borrowed=false) in that window; the toggle then
   * resumed (its token still current) and its start()
   * single-flight-JOINED the donor flight, so the handoff
   * owned and stopped the user's joined session. An
   * in-flight v2ray word is therefore attempt evidence
   * too: the entry wait polls it (a pre-controller attempt
   * has no op to await) until a face lands live (borrow),
   * the attempt settles dead / the word leaves the
   * in-flight family (spawn proceeds), or the bound
   * expires (refuse). A stale in-flight word with no
   * attempt behind it waits the bound and refuses honestly
   * rather than spawning over a word that claims a connect
   * is resolving. */
  const v2rayAttemptPending = () =>
    [CTRLS.v2ray, sb].some(v2rayFaceActive) ||
    isInFlightWord(engineState.get('v2ray'));
  if (v2rayAttemptPending()) {
    const waitDeadline = Date.now() + v2rayDonorFaceWaitMs;
    for (;;) {
      const live = [CTRLS.v2ray, sb].find(face => face && face.running);
      if (live) { live.borrowed = true; return live; }
      if (!v2rayAttemptPending()) break;
      const remainingMs = waitDeadline - Date.now();
      if (remainingMs <= 0) {
        throw new Error('V2Ray is still connecting — the Mozilla bootstrap donor cannot start a second core beside it.');
      }
      const ops = [];
      for (const face of [CTRLS.v2ray, sb].filter(v2rayFaceActive)) {
        if (face._unsettledOps) ops.push(...face._unsettledOps);
      }
      let timer = null;
      const waitStarted = Date.now();
      await Promise.race([
        Promise.all(ops.map(op => op.settledPromise)),
        new Promise(resolve => {
          timer = setTimeout(resolve, Math.min(remainingMs, 250));
        }),
      ]);
      if (timer) clearTimeout(timer);
      /* Spin guard: a flight-only face (no ops) or a
       * pre-controller word resolves the race instantly —
       * poll on a pause instead of busy-looping to the
       * deadline. */
      if (Date.now() - waitStarted < 25) {
        await new Promise(resolve => setTimeout(resolve, 25));
      }
    }
  }
  const sel = selectedProfile();
  const p = (sel && (sel.engine === 'v2ray' || sel.engine === 'singbox')) ? sel : selectedProfileFor('v2ray');
  if (!p) throw new Error('No V2Ray config selected — import one on the V2Ray page first.');
  if (p.quarantined) throw new Error('Profile "' + p.name + '" is quarantined — restore it on the V2Ray page first.');
  /* REPAIR 2094 final6 M-2 (spawn gate): the prepare-window
   * guard used to be armed only by gated callers of
   * mozillaPrepareTracked. Two paths reached this spawn
   * without one: a force caller joining a gated flight
   * (guard released by the first caller before the force
   * re-run — now also held by reference count) and
   * pingLocations' internal prepareIfNeeded when the pass
   * expired after the gated prepare settled. Gate at the
   * spawn itself: with the kill switch on, no guard held
   * and nothing covered busy, arm pending BEFORE the core
   * starts; arm failure refuses the spawn. A borrowed
   * donor never reaches here (entry returns above), and a
   * funnel/gated prepare already holds phase 'pending'.
   * final7 L-2: the gate + its recheck sit INSIDE the
   * spawn try below — they used to exit above it, so a
   * gate failure (phase 'failed' / half-landed guard, no
   * gated caller hold on the internal-ping path) and the
   * still-connecting refusal both stranded the pending
   * ruleset with no session to disconnect. The catch now
   * releases the guard on every spawn exit; the ownership
   * flags are stamped BEFORE the gate await so the
   * failure exit is covered too. */
  let spawnGuardArmed = false;
  const donorStampToken = {};
  let donorScaffoldToken = null;
  try {
  if (settingGet('killSwitch') === true && !killSwitchAnyCoveredBusy() &&
      !KILLSWITCH_ENGINES.some(e =>
        killSwitchPhase[e] === 'pending' || killSwitchPhase[e] === 'armed')) {
    spawnGuardArmed = true;
    mozillaDonorSpawnGuardArmed = true;
    await killSwitchGateConnect('mozilla');
    /* The arm await is an interleave window: a user connect
     * landing in it is borrowed/refused exactly like the
     * ADV9-3 issue recheck, never spawned beside. A live
     * face is borrowed and the guard stays for that
     * session (the donor stop releases it); a refusal
     * throws into the catch, which releases the guard
     * unless the interleaved attempt is busy by word —
     * then the guard protects that attempt and its word
     * listener / the donor stop releases it. */
    const liveAfterGate = [CTRLS.v2ray, sb].find(face => face && face.running);
    if (liveAfterGate) { liveAfterGate.borrowed = true; return liveAfterGate; }
    if ([CTRLS.v2ray, sb].some(v2rayFaceActive) ||
        isInFlightWord(engineState.get('v2ray'))) {
      throw new Error('V2Ray is still connecting — the Mozilla bootstrap donor cannot start a second core beside it.');
    }
  }
  /* ADV11-1: stamp the attempt profile before either face
   * starts, so Connected paint inside start() names this
   * profile, not a reselected row. Cleared token-guarded
   * below once trafficSession carries the identity, on
   * borrow/refuse, and — ADV12-2 — in the catch around
   * the whole post-stamp body: a pre-start throw (sing-box
   * config build, startWithConfig reject, custom-plan
   * throw, ByeDPI hop-start throw, Xray start reject)
   * emits no word transition (donor entry requires an
   * Idle word), so the word listener could never clear
   * the leaked stamp and a later un-stamped Connected
   * (late core recovery) kept the donor identity. Every
   * donor exit now clears token-guarded; a newer attempt
   * that stamped during the donor awaits keeps its stamp.
   * ADV14-3: donorScaffoldToken (declared with the gate
   * above) is marked only at owned spawn issue below
   * (never on borrow/refuse); the outer catch clears it
   * token-guarded on any spawn failure. */
  /* BUILD 2104 (scan H-2): LAN auth is fetched BEFORE the stamp
   * and shared by the sing-box and Xray donor paths — sing-box
   * used to listen on 0.0.0.0 with no users. The await is a
   * pre-stamp interleave window, so recheck faces/word after it
   * (borrow a live user session, refuse an in-flight attempt)
   * exactly like the kill-switch gate recheck above. When LAN
   * sharing is off there is no await and the sing-box path
   * stays synchronous entry-to-start. */
  const lanPass = settingGet('lanSharing')
    ? await secretsGet('lanAuthPass').catch(() => null) : null;
  if (settingGet('lanSharing') && (!settingGet('lanAuthUser') || !lanPass)) {
    throw new Error('Allow LAN connections is on but no LAN username/password is set — refusing to expose an unauthenticated proxy. Set LAN auth in Settings or turn LAN sharing off.');
  }
  if (lanPass) {
    const liveAfterLan = [CTRLS.v2ray, sb].find(face => face && face.running);
    if (liveAfterLan) { liveAfterLan.borrowed = true; return liveAfterLan; }
    if ([CTRLS.v2ray, sb].some(v2rayFaceActive) ||
        isInFlightWord(engineState.get('v2ray'))) {
      throw new Error('V2Ray is still connecting — the Mozilla bootstrap donor cannot start a second core beside it.');
    }
  }
  v2rayAttemptProfile = { profileId: p.id, token: donorStampToken };
    const proxyMode = settingGet('tunMode') === false;
    if (p.engine === 'singbox') {
      /* BUILD 2062 (M-3): the per-session clash API secret — 32
       * hex chars from crypto randomness, fresh on EVERY connect,
       * never persisted (it rides only the ephemeral
       * singbox-config.json, deleted on stop, and renderer
       * memory). The poller reads it off the controller instance. */
      const clashSecret = newClashSecret();
      const sbCfg = EP.buildSingboxConfig(p, singboxConnectOpts({ clashSecret,
        lanAuth: lanPass ? { user: settingGet('lanAuthUser'), pass: lanPass } : null })); // BUILD 2104 H-2
      CTRLS.singbox.clashSecret = clashSecret;
      /* ADV14-3: mark scaffolding at spawn issue — the
       * entry checks proved no live/active face and no
       * in-flight word, config build above is
       * synchronous, so this spawn joins nobody and the
       * Connected transition inside startWithConfig
       * already carries the donor identity. */
      donorScaffoldToken = { face: sb };
      v2rayDonorScaffolding = donorScaffoldToken;
      await sb.startWithConfig(JSON.stringify(sbCfg, null, 1), { proxyMode, mtu: Number(settingGet('tunnelMtu')) || 0, perApp: perAppOpts(), ...v2rayProofOpts(20862) });
      trafficSession = { engine: 'v2ray', profileId: p.id, bytes: 0, down: 0, lastPersist: Date.now() };
      clearV2rayAttemptProfile(donorStampToken); // ADV11-1
      sb.borrowed = false; // ADV8-1: freshly spawned by the handoff — owned
      return sb;
    }
    if (!['vless', 'vmess', 'trojan', 'ss', 'socks', 'http', 'wireguard', 'masque',
      EP.CUSTOM_PROTOCOL, EP.CUSTOM_OUTBOUND_PROTOCOL].includes(p.protocol)) { // BUILD 2063 (C-5) + 2064 (M-1)
      clearV2rayAttemptProfile(donorStampToken); // ADV11-1: no spawn, no stamp
      throw new Error('Profile "' + p.name + '" (' + p.protocol + ') cannot run on the Xray engine.');
    }
    /* ADV9-3: the entry check above is check-to-issue stale
     * across this path's two awaits (the lanPass vault read,
     * the ByeDPI hop start — both opt-in, default off). A
     * user connect landing in either window used to meet an
     * unconditional spawn: beside a live sing-box session
     * (two cores, one word), or JOINING the user's Xray
     * flight (start() single-flights) and stamping
     * borrowed=false, so the handoff owned and stopped the
     * user's session — the exact harm the borrowed mark
     * exists to prevent. Recheck both faces after EACH
     * await, immediately before issue: a live face is the
     * user's session, borrowed and returned untouched (no
     * spawn, no trafficSession overwrite); an active-but-
     * not-live face refuses honestly instead of joining or
     * spawning beside it. The sing-box donor path needs no
     * recheck: entry-to-startWithConfig is synchronous and
     * it registers its connect op in the same tick.
     * ADV10-4: the recheck is not faces-only — a user toggle
     * that entered its pre-controller window during either
     * donor await has painted Connecting but registered no
     * flight/op, so an in-flight word with no live/active
     * face refuses here too; spawning owned would let the
     * toggle join this flight and the handoff stop the
     * user's session. Only synchronous config build sits
     * between the final recheck and start() registering its
     * flight, so no toggle can slip between them. */
    const recheckFacesAtIssue = () => {
      const live = [CTRLS.v2ray, sb].find(face => face && face.running);
      /* ADV11-1: borrow/refuse spawns nothing — the donor
       * stamp must not shadow the user's session paint.
       * Token-guarded: a user attempt that stamped during
       * the donor awaits keeps its stamp. */
      if (live) { clearV2rayAttemptProfile(donorStampToken); live.borrowed = true; return live; }
      if ([CTRLS.v2ray, sb].some(v2rayFaceActive) ||
          isInFlightWord(engineState.get('v2ray'))) {
        clearV2rayAttemptProfile(donorStampToken);
        throw new Error('V2Ray is still connecting — the Mozilla bootstrap donor cannot start a second core beside it.');
      }
      return null;
    };
    /* BUILD 2104 H-2: lanPass was fetched pre-stamp above and
     * is shared with the sing-box donor path. */
    let issueFace = recheckFacesAtIssue();
    if (issueFace) return issueFace;
    const donorSocksPort = (CTRLS.v2ray.cfg && CTRLS.v2ray.cfg.socksPort) || settingGet('socksPort');
    /* BUILD 2064 (M-1): custom profiles build verbatim through
     * the shared plan (named refusals before anything starts);
     * the proof path below is the same one regular profiles
     * earn Connected through. */
    const customBuilt = EP.isCustomProfile(p)
      ? customConnectPlan(p, donorSocksPort, proxyMode,
          lanPass ? { user: settingGet('lanAuthUser'), pass: lanPass } : null)
      : null;
    let hop = null;
    if (!customBuilt && settingGet('byedpiHop') === true) {
      await BYEDPI.startForHop();
      v2rayHopActive = true;
      hop = { host: '127.0.0.1', port: BYEDPI.socksPort };
    }
    /* ADV9-3: second recheck, after the hop await and
     * OUTSIDE the spawn try — a borrow returns and a refuse
     * throws without the catch stopping the hop: the user's
     * Xray attempt may be chained through this very hop
     * (startForHop single-flights, the funnel chains the
     * same port), and stopping it would kill their connect
     * (the ADV4-3 class). v2rayHopActive stays set, so the
     * user's own disconnect/cancel stops the hop; beside a
     * borrowed sing-box session it rides until that same
     * disconnect. Only synchronous config build sits
     * between this recheck and start() being issued, and
     * start() registers its flight synchronously, so no
     * user attempt can interleave or be joined. */
    issueFace = recheckFacesAtIssue();
    if (issueFace) return issueFace;
    /* ADV14-3: mark scaffolding at spawn issue — the
     * recheck above proved no live/active face and no
     * in-flight word in this same tick, only
     * synchronous config build sits between the mark
     * and start() registering its flight, so this
     * spawn joins nobody, nobody can join it as a
     * predating user attempt, and the Connected
     * transition inside start() already carries the
     * donor identity. A manual/auto connect in the
     * pre-spawn awaits above was borrowed/refused by
     * the recheck and never marked. */
    donorScaffoldToken = { face: CTRLS.v2ray };
    v2rayDonorScaffolding = donorScaffoldToken;
    try {
      if (customBuilt) {
        await CTRLS.v2ray.start([], JSON.stringify(customBuilt.config, null, 1), { proxyMode, mtu: Number(settingGet('tunnelMtu')) || 0, perApp: perAppOpts(), ...v2rayProofOpts(donorSocksPort) });
        noteCustomConnected(p, customBuilt);
      } else {
        const connectOpts = xrayConnectOpts({
          socksPort: donorSocksPort,
          lanAuth: lanPass ? { user: settingGet('lanAuthUser'), pass: lanPass } : null,
          hop,
        }, p); // BUILD 2063 (F-1/F-5)
        const cfg = EP.buildXrayConfig(p, connectOpts);
        await CTRLS.v2ray.start([], JSON.stringify(cfg, null, 1), { proxyMode, mtu: Number(settingGet('tunnelMtu')) || 0, perApp: perAppOpts(), ...v2rayProofOpts(donorSocksPort) });
        noteMetricsPortConnected(connectOpts.trafficAccounting === false ? 0 : connectOpts.metricsPort); // M-R8: only on success; 0 = counters off by setting
      }
    } catch (e) {
      if (v2rayHopActive) { v2rayHopActive = false; await BYEDPI.stopForHop().catch(() => {}); }
      throw e;
    }
    trafficSession = { engine: 'v2ray', profileId: p.id, bytes: 0, down: 0, lastPersist: Date.now() };
    clearV2rayAttemptProfile(donorStampToken); // ADV11-1
    /* ADV8-1 + ADV9-3 + ADV10-4: freshly spawned by the
     * handoff — owned. Truthful only because the issue
     * recheck proved no live/active face and no in-flight
     * word (no pre-controller toggle attempt) and start()
     * was issued synchronously after it, so this spawn
     * joined nobody and nobody can join it as a user
     * attempt that predates it. */
    CTRLS.v2ray.borrowed = false;
    return CTRLS.v2ray;
  } catch (e) {
    clearV2rayAttemptProfile(donorStampToken); // ADV12-2: no donor exit leaks the stamp
    clearV2rayDonorScaffolding(donorScaffoldToken); // ADV14-3: failed spawn is no scaffolding
    /* final6 M-2 + final7 L-2: a spawn-gate guard whose
     * spawn failed — gate failure and the post-gate
     * still-connecting refusal included, both inside this
     * try now — is released here (no donor stop will
     * come); a gated caller's hold keeps it for that
     * caller's release, and a busy interleaved attempt
     * keeps it (flag retained) for its own settle. */
    if (spawnGuardArmed && mozillaPrepareGuardHolds <= 0) {
      killSwitchReleaseDonorSpawnGuard('mozilla donor spawn failed');
    }
    throw e;
  }
}
/* The donor stop (WS-C, H-6): stops the SAME object the start
 * started, through the same cleanup the funnel's own v2ray
 * disconnect performs — the face's stop, the ByeDPI hop
 * teardown, and the traffic session's end. */
async function stopV2rayDonorFace(face) {
  /* ADV14-3: capture the scaffolding token this stop
   * retires; cleared in the finally, token-guarded,
   * only when it names this face (or no face was
   * handed back — the stop-active-faces path). A
   * newer donor's token is never cleared by a stale
   * stop, and the token stands through teardown so
   * the Stopping word still derives Mozilla. */
  const scaffoldToken = v2rayDonorScaffolding;
  try {
  if (face && typeof face.stop === 'function') await face.stop();
  /* ADV4-2 audit: no face handed back — stop the ACTIVE
   * face(s) (a sing-box donor still connecting has
   * running=false; keying on running stopped Xray and
   * left sing-box to resurrect). */
  else await stopV2rayFaces();
  if (v2rayHopActive) { v2rayHopActive = false; await BYEDPI.stopForHop().catch(() => {}); }
  await endTrafficSession();
  } finally {
    if (scaffoldToken && (!face || scaffoldToken.face === face)) {
      clearV2rayDonorScaffolding(scaffoldToken);
    }
    /* final6 M-2 + final7 L-2: release a spawn-gate guard
     * now the donor is down — unless a gated prepare
     * caller still holds it (its settle releases) or a
     * covered session is busy (the release re-checks both
     * and the ownership flag survives a refusal). */
    if (mozillaDonorSpawnGuardArmed && mozillaPrepareGuardHolds <= 0) {
      killSwitchReleaseDonorSpawnGuard('mozilla donor stopped');
    }
  }
}
let mozillaSysproxyBad = false; // H-1 steady-state taken/failed flag
function wireMozillaDonorHooks() {
  if (!CTRLS.mozilla) return;
  CTRLS.mozilla.donorStartHook = async donor => {
    if (donor !== 'v2ray') return null;
    return startV2rayDonorFace();
  };
  CTRLS.mozilla.donorStopHook = async (donor, face) => {
    if (donor !== 'v2ray') return;
    await stopV2rayDonorFace(face);
  };
  /* BUILD 2060: the controller's status poll reports each tick
   * through this hook — repaint the account card while the
   * Mozilla page is shown (the old loop's 2 s repaint). */
  let mozPaintSig = null;
  CTRLS.mozilla.onStatusHook = (status, accounts) => {
    /* REPAIR 2094 final5 H-1: a taken/failed system proxy
     * mid-session must reach the renderer — the Home proof
     * row goes red and the user is told once, on any screen.
     * (Connect-time proof is in controllers.js; this is the
     * steady-state guard.) */
    try {
      const bad = !!(status && (status.system_proxy_taken ||
        status.system_proxy_apply_state === 'failed')) &&
        settingGet('tunMode') === false &&
        isConnectedWord(engineState.get('mozilla'));
      if (bad && !mozillaSysproxyBad) {
        mozillaSysproxyBad = true;
        showSvcNote('Proxy mode: the Windows system proxy is no longer Ember\'s' +
          (status.system_proxy_taken && status.system_proxy_taken.by
            ? ' (another program: ' + status.system_proxy_taken.by + ')' : '') +
          ' — apps may be going direct. Disconnect and reconnect, or use VPN · TUN capture mode.');
        try { if (typeof paintHome === 'function') paintHome(); } catch {}
      } else if (!bad && mozillaSysproxyBad) {
        mozillaSysproxyBad = false;
        try { if (typeof paintHome === 'function') paintHome(); } catch {}
      }
    } catch {}
    if (currentScreen !== 'mozilla') return;
    /* PERF: 2 s poll must not repaint an unchanged card. */
    let sig = null;
    /* BUILD 2097: signature only from what the card shows
     * (account, pass expiry, state) — raw status carries
     * counters/timestamps, so the old sig changed every
     * 2 s tick and repainted + re-fetched constantly. */
    try {
      const acct = status && status.active_account;
      sig = JSON.stringify([
        acct && (acct.email || acct.name || ''),
        status && status.pass_expires_at,
        status && (status.state || status.status || ''),
        accounts && accounts.length,
      ]);
    } catch {}
    if (sig !== null && sig === mozPaintSig) return;
    mozPaintSig = sig;
    paintMozillaAccount().catch(() => {});
  };
}
wireMozillaDonorHooks();
/* BUILD 2065 F2c (A2-5): when the core KNOWN-reports no
 * account, Prepare now / Sign out / Refresh pings look
 * actionable but can only fail — disable them with the reason.
 * Unknown (core unreachable) disables nothing: Refresh is the
 * retry, and a transient read must not lock controls. Sign in
 * always stays live. Re-enabling rebinds Refresh (disable
 * nulls onclick). */
function paintMozillaSignedOutControls() {
  const signedOut = mozillaAccountState === 'not-signed-in';
  let reenable = false;
  document.querySelectorAll('#app .chipbtn').forEach(btn => {
    const label = btn.textContent.trim();
    if (!/^(prepare now|sign out)$/i.test(label)) return;
    if (signedOut) {
      disableWithReason(btn, 'Sign in first — there is no Mozilla account on the core yet.');
    } else if (btn.classList.contains('dis')) {
      /* BUILD 2065 F3 (Moz3-1): chips rebuilt under a
       * stale signed-out state must come back live when
       * the fresh status is signed-in/unknown — clear
       * the disabled paint and rebind below (disable
       * nulled onclick), exactly like Refresh. */
      btn.classList.remove('dis'); btn.removeAttribute('title');
      btn.style.cursor = 'pointer';
      reenable = true;
    }
  });
  if (reenable && currentScreen === 'mozilla') wireChipbtns();
  document.querySelectorAll('[data-action="mozilla-refresh-pings"]').forEach(b => {
    if (signedOut) {
      disableWithReason(b, 'Sign in first — locations load after sign-in.');
    } else {
      b.classList.remove('dis'); b.removeAttribute('title'); b.style.cursor = 'pointer';
      b.onclick = () => { paintMozillaLocations({ freshTest: true }).catch(e => showSvcError(e)); };
    }
  });
}
/* Mozilla account card from the core's own status (guardianStatus):
 * signed in only when the core reports an active account; the pass
 * is fresh only when its reported expiry is in the future. Any
 * failure (core not running, dashboard login) paints the honest
 * unknown state with the error as the reason.
 * BUILD 2067 GB (adversarial round-2 ADV2-4): the template card
 * render() rebuilds is NEUTRAL pre-read — tag "Unknown", big
 * "Account state unknown", the Account-page sibling's shape.
 * This paint is async and can be held or epoch-superseded, so
 * the template must not assert "Not signed in" before any read
 * while mozillaAccountState/the rail footer retain signed-in
 * (the 2 s poll healing it does not excuse the false assertion).
 * Only a landed paint below asserts signed-in/out. Locked in
 * mozilla2066-repaint-race-test.cjs (ADV2-4). */
async function paintMozillaAccount(opts) {
  /* BUILD 2067 (A2-L1): no account paint may start over the
   * delete round-trip (its status snapshot can predate the
   * delete); sign-out's own repaint is the one exception, and
   * a refused paint must not bump the epoch or it would
   * invalidate that repaint. */
  if (mozillaSigningOut && !(opts && opts.fromSignOut)) return;
  const card = cardByHead(document, /account/i);
  if (!card) return;
  const paintGen = ++mozillaAccountPaintGen;
  const paintCurrent = () => paintGen === mozillaAccountPaintGen;
  /* BUILD 2067 FB (adversarial Low ADV-4): capture the
   * screen at paint start. setHeroSub stores its suffix
   * under currentScreen, so a held paint resolving after
   * navigating away wrote the Mozilla suffix under the
   * navigated-to screen. The hero suffix is per-screen:
   * write it only while still on the captured screen
   * (away-and-back is that screen's own suffix, correct
   * to write; the epoch above still drops superseded
   * paints). Card/state paint is unchanged — account
   * state is global truth, wherever it lands. The other
   * setHeroSub callers are synchronous (paintEnginePage,
   * the engine-state re-compose) under the current
   * screen by construction, so this is the only class. */
  const paintScreen = currentScreen;
  const setHeroSubIfCurrent = suffix => {
    if (currentScreen === paintScreen) setHeroSub(suffix);
  };
  // BUILD 2044 (F2): the card always offers the real sign-in
  // action — including when the core is down (starting the core
  // is part of the action). Rebuilt here because the account
  // state above is painted asynchronously, after wireControls
  // ran; wireChipbtns is re-run so the new buttons are live.
  const fr = card.querySelector('.footrow');
  /* BUILD 2084 (freeze): the 2 s status poll rebuilt this row
   * + re-wired every chipbtn in the document on every tick.
   * Rebuild only when the row is not already the wired
   * Sign-in row (fresh render); signed-out paint below still
   * runs every tick. */
  if (fr && !(fr.dataset && fr.dataset.acctRow2084 === '1')) {
    fr.innerHTML = '<span class="chipbtn o">Sign in</span><span class="chipbtn">Prepare now</span><span class="chipbtn">Sign out</span>';
    if (fr.dataset) fr.dataset.acctRow2084 = '1';
    wireChipbtns();
    /* A2-5: apply the LAST KNOWN account state at once — the
     * 2 s poll rebuilds this row, and signed-out chips must not
     * flicker live/clickable while the status read is in flight. */
    paintMozillaSignedOutControls();
  } else if (fr) {
    paintMozillaSignedOutControls();
  }
  try {
    /* BUILD 2049 (Item 1, D7): the paint ENSURES the core is
     * running first — "did not answer" is reserved for a core
     * that genuinely fails to answer after being started, not
     * for a merely stopped one. */
    await CTRLS.mozilla.ensureCoreRunning();
    const st = await CTRLS.mozilla.guardianStatus();
    /* A2-L1: a newer paint (or sign-out) superseded this one
     * while the status read was in flight — its snapshot may
     * predate the delete/sign-in, so it paints nothing and
     * sets no state. */
    if (!paintCurrent()) return;
    if (typeof paintGuardianPanel === 'function') paintGuardianPanel(st);
    const acct = st && st.active_account && (st.active_account.email || st.active_account.name);
    const exp = st && st.pass_expires_at ? Number(st.pass_expires_at) : 0;
    /* BUILD 2049 (Item 1, D6): freshness is the ONE shared
     * ≥5-minute predicate — the same one the connect gate
     * consults — not "any life left". */
    const fresh = window.EmberControllers.mozillaPassFreshEnough(exp, Date.now());
    mozillaAccountState = acct ? 'signed-in' : 'not-signed-in';
    if (acct) {
      setCard(card, 'Signed in', acct,
        'Guardian pass ' + (exp ? (fresh ? 'is fresh (expires ' + new Date(exp * 1000).toLocaleString() + ')' : 'is not fresh enough — the next connect bootstraps first, or Prepare renews it now') : 'state not reported by the core') +
        '. Sign-in tokens stay in the protected vault, never in plain files.');
      setHeroSubIfCurrent('signed in as ' + acct + ' — Guardian pass ' + (fresh ? 'fresh.' : 'not fresh.'));
    } else {
      setCard(card, 'Not signed in', 'Not signed in',
        'The core reports no active account. Sign-in tokens stay in the protected vault, never in plain files.');
      setHeroSubIfCurrent('not signed in — the core reports no active account.');
    }
    // G5 (contract): bootstrap / connect failure reasons from
    // GET /api/status are surfaced on the page in the core's own
    // words — never a silent dead panel.
    const failWords = [];
    if (st && st.connect_failure) failWords.push('Last connect failure (core): ' + st.connect_failure);
    if (st && st.proxy && st.proxy.wake_error) failWords.push('Mozilla connect error (core): ' + st.proxy.wake_error);
    if (failWords.length) paintMozillaError(new Error(failWords.join(' · ')));
    paintMozillaSignedOutControls();
    const gVal = krowVal(/guardian pass/i);
    if (gVal && exp) gVal.innerHTML = (fresh ? 'Fresh' : 'Not fresh') + ' <span class="chev">›</span>';
    paintMozillaBootstrapCard(st);
  } catch (e) {
    /* A2-L1: a superseded paint's failure must not paint
     * Unknown over the newer paint's truth either. */
    if (!paintCurrent()) return;
    if (typeof paintGuardianPanel === 'function') paintGuardianPanel(null);
    setCard(card, 'Unknown', 'Account state unknown',
      'The Mozilla core did not answer: ' + (e.message || e) +
      ' Sign in starts the core and opens Mozilla\u2019s own sign-in page; this app verifies the sign-in itself.');
    setHeroSubIfCurrent('account state unknown — the core did not answer.');
    paintMozillaSignedOutControls(); // last known state governs; unknown alone disables nothing
  }
}

/* The Connect button mirrors the current engine's state word; the word
 * flips between CONNECT and DISCONNECT. On Home the approved hero
 * state word (.heroword, Round-1 F3) carries the SAME live word —
 * written here, from the same engineState word, on every refresh:
 * Connected → CONNECTED, Idle → DISCONNECTED, any other state word
 * verbatim uppercased. The .herosub line carries the engine name. */
/* BUILD 2047 (item 2): the explicit in-flight status line —
 * "Connecting… <Engine>" (or "Stopping… <Engine>") rendered as
 * its own element under the hero / hero-wrap while the engine's
 * state word is in flight, and removed the moment the word
 * resolves (Connected / Idle / Failed / …). Created on demand
 * because render() rebuilds the DOM on every navigation. */
function paintConnectStatus(eng, word) {
  let el = document.getElementById('connect-status');
  if (!isInFlightWord(word)) { if (el) el.remove(); return; }
  if (!el) {
    /* BUILD 2059 Phase 5 (route4 TOPSTRIP): on Home the readout
     * sits bottom-left now, so the status line rides INSIDE it,
     * after the state word's sub-line — below the readout it
     * would land on the status panel's band. On engine pages
     * it still sits under the hero, as before. */
    const readout = document.querySelector('#app .readout');
    if (readout) {
      el = document.createElement('div');
      el.id = 'connect-status';
      el.className = 'connect-status';
      const sub = readout.querySelector('.herosub');
      readout.insertBefore(el, sub ? sub.nextSibling : readout.firstChild);
    } else {
      const anchor = document.querySelector('#app .hero');
      if (!anchor || !anchor.parentNode) return;
      el = document.createElement('div');
      el.id = 'connect-status';
      el.className = 'connect-status';
      anchor.parentNode.insertBefore(el, anchor.nextSibling);
    }
  }
  el.textContent = (String(word).trim().toLowerCase() === 'stopping' ? 'Stopping… ' : 'Connecting… ') +
    (ENGINE_LABEL[eng] || eng);
}
/* BUILD 2060 win-fresh: the Connect button, painted from the SAME
 * engineState word as every other connect surface. .lit (the
 * orange button) is bound to isConnectedWord — the proof-earned state;
 * in-flight words get .connecting only. On screens with no
 * engine of their own (Servers / Settings / Account / Logs)
 * the card follows the selected engine, as the samples show it
 * present on every page. */
/* BUILD 2089 (owner verdict: buttons unclear when connected):
 * ONE state→button mapping for EVERY connect surface (route
 * button on Home/V2Ray/Mozilla/Lantern + the V2Ray page chip).
 * The label names what a tap DOES, never just the state:
 *   Idle/Failed   Connect (tap connects)      solid orange
 *   Connecting…   Cancel connect (tap cancels) pulsing
 *   Stopping      Stopping… (tap refused)      dim, disabled
 *   Unproven      Disconnect (tap stops core)  amber outline
 *   Connected     Disconnect (tap disconnects) red outline (.lit)
 * Pre-2089 the chip only knew Connected (Unproven/Connecting
 * read Connect while a tap disconnected/cancelled, and it went
 * stale — repainted only on render, never on state change),
 * Stopping read "Connecting…", and Unproven Disconnect wore
 * the idle solid-orange Connect face. */
function connectButtonState(word, eng) {
  const w = String(word || '').trim().toLowerCase();
  if (w === 'connected') return { label: 'Disconnect', cls: 'lit', enabled: true };
  if (w === 'unproven') return { label: 'Disconnect', cls: 'unproven', enabled: true };
  if (w === 'stopping') return { label: 'Stopping…', cls: 'stopping', enabled: false };
  if (isInFlightWord(w)) return { label: 'Cancel connect', cls: 'connecting', enabled: true };
  return { label: eng === 'lantern' ? 'Connect with Lantern' : 'Connect', cls: '', enabled: true };
}
/* The V2Ray page's second connect surface, painted from the
 * same mapping on every refreshConnectBar (state-change
 * listener included) — the two buttons can never disagree. */
function paintV2rayConnectChip() {
  const chip = document.getElementById('v2ray-connect-chip');
  if (!chip) return;
  const st = connectButtonState(engineState.get('v2ray'), 'v2ray');
  chip.textContent = st.label;
  chip.classList.toggle('lit', st.cls === 'lit');
  chip.classList.toggle('unproven', st.cls === 'unproven');
  chip.classList.toggle('connecting', st.cls === 'connecting');
  chip.classList.toggle('stopping', st.cls === 'stopping');
  chip.classList.toggle('fill', st.cls === '');
  if (typeof chip.setAttribute === 'function') {
    if (st.enabled) { if (typeof chip.removeAttribute === 'function') chip.removeAttribute('aria-disabled'); }
    else chip.setAttribute('aria-disabled', 'true');
  }
  if (chip.style) {
    chip.style.pointerEvents = st.enabled ? '' : 'none';
    chip.style.cursor = st.enabled ? 'pointer' : 'default';
  }
}
function paintRouteBar(barEng) {
  if (!barEng) return;
  const word = engineState.get(barEng);
  const connected = isConnectedWord(word);
  const inFlight = isInFlightWord(word);
  /* ADV14-3: the Prepare-now/ping-gate donor window —
   * Mozilla Idle while donor scaffolding is up. The
   * route control names Mozilla Preparing (click =
   * Mozilla connect joining the prepare), never a
   * Disconnect that kills the scaffolding, and the
   * pill never reads No tunnel over the live donor. */
  const bootstrapPreparing = barEng === 'mozilla' && !connected &&
    !inFlight && mozillaBootstrapAttempt();
  const btn = document.getElementById('route-connect');
  /* BUILD 2066 GA (M-1R): the hero Connect is disabled while a
   * Mozilla sign-out delete is in flight — connecting against
   * an account being deleted must not even look tappable. A
   * settled Connected session keeps its Disconnect live (a
   * deliberate disconnect during sign-out is always allowed);
   * toggleConnect's own guard is the enforcement, this is the
   * honest face. mozillaSigningOut is declared with the panel
   * state below; this painter only runs after boot. */
  const signOutBlocksConnect = barEng === 'mozilla' && mozillaSigningOut && !connected;
  /* BUILD 2089: label/colour/enabled from the one mapping;
   * bootstrapPreparing keeps its Preparing… face (tap joins
   * the prepare as a Mozilla connect). */
  const bst = connectButtonState(word, barEng);
  const unproven = String(word || '').trim().toLowerCase() === 'unproven';
  if (btn) {
    btn.classList.toggle('lit', bst.cls === 'lit');
    btn.classList.toggle('unproven', bst.cls === 'unproven');
    btn.classList.toggle('stopping', bst.cls === 'stopping');
    btn.classList.toggle('connecting', bst.cls === 'connecting' || bootstrapPreparing);
    btn.classList.toggle('dis', signOutBlocksConnect || !bst.enabled);
    if (typeof btn.setAttribute === 'function') {
      if (signOutBlocksConnect || !bst.enabled) btn.setAttribute('aria-disabled', 'true');
      else if (typeof btn.removeAttribute === 'function') btn.removeAttribute('aria-disabled');
    }
    if (btn.style) btn.style.pointerEvents = (signOutBlocksConnect || !bst.enabled) ? 'none' : '';
  }
  const w = document.getElementById('route-connect-word');
  if (w) w.textContent = bootstrapPreparing ? 'Preparing…' : bst.label;
  const s = document.getElementById('route-connect-sub');
  if (s) {
    /* ADV11-1: connected/in-flight the sub-line names the
     * session/attempt profile; selected only pre-connect. */
    const p = (connected || inFlight || bootstrapPreparing)
      ? connectedProfileFor(barEng) : selectedProfileFor(barEng);
    /* BUILD 2060 win-fresh (P21): the approved Lantern sample has no
     * sub-line under its button — a bare engine label reads as a
     * stray word, so Lantern with no profile shows nothing there. */
    s.textContent = signOutBlocksConnect
      ? 'Sign-out in progress — Connect waits for it to finish'
      : p ? (ENGINE_LABEL[barEng] || barEng) + ' · ' + p.name : (barEng === 'lantern' ? '' : (ENGINE_LABEL[barEng] || barEng));
  }
  /* BUILD 2060 win-fresh: the Home status pill + panel follow the
   * same proof word — full orange only on Connected. */
  const pill = document.getElementById('home-pill');
  if (pill) {
    pill.className = connected ? 'pill ok' : ((inFlight || bootstrapPreparing || unproven) ? 'pill warn' : 'pill off');
    pill.innerHTML = '<span class="dot"></span>' + (connected ? 'Traffic proven' : (unproven ? 'Traffic unproven' : (String(word || '').trim().toLowerCase() === 'stopping' ? 'Stopping…' : (inFlight ? 'Connecting…' : (bootstrapPreparing ? 'Preparing…' : 'No tunnel')))));
  }
  const statusPanel = document.getElementById('home-status-panel');
  if (statusPanel) statusPanel.classList.toggle('lit', connected);
}
/* BUILD 2102 Poster paint: giant exit city, eyebrow, ring and
 * plain ping follow the same proof word as every other surface.
 * Full orange ring ONLY on Connected; Unproven amber; in-flight
 * amber-dim; idle grey. Never invents an exit: no profile = the
 * state word itself. */
function paintPoster2102(eng) {
  if (!eng || typeof document === 'undefined') return;
  const word = String(engineState.get(eng) || 'Idle');
  const w = word.trim().toLowerCase();
  const connected = isConnectedWord(word);
  const unproven = w === 'unproven';
  const busy = isInFlightWord(word);
  document.querySelectorAll('.poster-ring').forEach(ring => {
    const ringEng = ring.getAttribute('data-ring');
    const e2 = ringEng === 'home' ? eng : ringEng;
    const w2 = String(engineState.get(e2) || 'Idle').trim().toLowerCase();
    ring.classList.toggle('lit', w2 === 'connected');
    ring.classList.toggle('unproven', w2 === 'unproven');
    ring.classList.toggle('busy', isInFlightWord(w2));
  });
  document.querySelectorAll('.poster-ringword').forEach(el => {
    const ringEng = el.getAttribute('data-ringword');
    const e2 = ringEng === 'home' ? eng : ringEng;
    const w2 = String(engineState.get(e2) || 'Idle');
    el.textContent = isConnectedWord(w2) ? 'CONNECTED'
      : w2.trim().toLowerCase() === 'unproven' ? 'UNPROVEN'
      : isInFlightWord(w2) ? w2.toUpperCase() : 'DISCONNECTED';
  });
  /* BUILD 2104 (scan M-4): the Lantern status pill follows the
   * real Lantern word — it was baked "Ready" (pill ok) whatever
   * the engine state. Painted before the Home-city early return
   * so the Lantern page (no city) still gets it. */
  const lanternPill2104 = document.getElementById('lantern-pill');
  if (lanternPill2104) {
    const lw2104 = String(engineState.get('lantern') || 'Idle').trim().toLowerCase();
    const lState2104 = isConnectedWord(lw2104) ? ['pill ok', 'Connected']
      : lw2104 === 'unproven' ? ['pill warn', 'Unproven']
      : lw2104 === 'stopping' ? ['pill warn', 'Stopping…']
      : isInFlightWord(lw2104) ? ['pill warn', 'Connecting…']
      : (lw2104 === 'failed' || lw2104 === 'error') ? ['pill warn', 'Failed']
      : ['pill off', 'Disconnected'];
    lanternPill2104.className = lState2104[0];
    lanternPill2104.innerHTML = '<span class="dot"></span>' + lState2104[1];
  }
  const city = document.getElementById('poster-home-city');
  if (!city) return;
  const p = (connected || unproven || busy) ? connectedProfileFor(eng) : selectedProfileFor(eng);
  const live = p ? liveProfileOf(p) : null;
  const ms = live && live.ms != null ? live.ms : (p ? p.ping : null);
  const eyebrow = document.getElementById('poster-home-eyebrow');
  if (eyebrow) {
    eyebrow.textContent = connected ? 'CONNECTED — EXIT'
      : unproven ? 'UNPROVEN — EXIT NOT PROVEN'
      : busy ? word.toUpperCase() + ' — ' + (ENGINE_LABEL[eng] || eng).toUpperCase()
      : 'DISCONNECTED — NO EXIT';
    eyebrow.classList.toggle('amber', unproven || busy);
  }
  city.textContent = (connected || unproven)
    ? String((p && (cityCountryOf(p).split(',')[0] || p.name)) || ENGINE_LABEL[eng] || eng).toUpperCase()
    : busy ? word.toUpperCase() : 'DISCONNECTED';
  const country = document.getElementById('poster-home-country');
  if (country) country.textContent = p
    ? cityCountryOf(p) + ' · ' + (ENGINE_LABEL[eng] || eng)
    : 'Pick an engine and connect';
  const pingHtml = pingChipHtml(ms != null && ms > 0 ? ms : null); /* BUILD 2109 L-UI1 one ping style */
  const bigPing = document.getElementById('poster-home-ping');
  if (bigPing) bigPing.innerHTML = pingHtml + ' <small>ping</small>';
  const bottomPing = document.getElementById('poster-home-bottom-ping');
  if (bottomPing) bottomPing.innerHTML = pingHtml;
  const name = document.getElementById('poster-home-name');
  if (name) name.textContent = p ? displayNameOf(p) : 'No config selected';
  const dot = document.getElementById('poster-home-dot');
  if (dot) { dot.classList.toggle('lit', connected); dot.classList.toggle('unproven', unproven || busy); }
}
function refreshConnectBar() {
  const eng = engineOf(currentScreen);
  if (!eng) {
    /* BUILD 2059 Phase 5 (route4 TOPSTRIP): tab pages have no
     * engine of their own, but the strip + card are top chrome
     * on every page — paint their cells from the Home/global
     * derivation (ADV12-1: live/in-flight engine, selected
     * only pre-connect) instead of leaving the baked "—"
     * placeholders or a false No-tunnel over a live session. */
    const sel = homeWordEngine();
    paintBarCells(sel, isConnectedWord(engineState.get(sel)),
      isInFlightWord(engineState.get(sel)) ||
      (sel === 'mozilla' && mozillaBootstrapAttempt())); // ADV13-3 + ADV14-3
    paintRouteBar(sel);
    paintV2rayConnectChip(); // BUILD 2089: chip follows state, never stale
    paintPoster2102(sel);
    return;
  }
  const word = engineState.get(eng);
  // BUILD 2047 (item 2): explicit status line for the whole
  // in-flight window, from tap to Connected/Failed. (The
  // pulse itself rides the card button's .connecting, painted
  // in paintRouteBar — BUILD 2051 scalefix: the engine-page
  // ring is REMOVED by owner order 2026-12-01; the card button
  // is the only connect control on every page.)
  const inFlight = isInFlightWord(word);
  /* ADV14-3: Prepare-now/ping-gate donor window on the
   * Mozilla-derived Home — hero names Preparing, not
   * Disconnected/No-traffic over the live donor. */
  const bootstrapPreparing = eng === 'mozilla' &&
    !isConnectedWord(word) && !inFlight && mozillaBootstrapAttempt();
  paintConnectStatus(eng, word);
  // Exact word only (audit C4): 'Disconnected' contains 'connected'
  // and must keep the pill on CONNECT, never flip it to DISCONNECT.
  const connected = isConnectedWord(word);
  // BUILD 2059 Phase 5 (route4 TOPSTRIP): the hero word burns
  // ember-orange ONLY on the proof-earned Connected word
  // (.readout.lit, the sample's connected state); idle it stays
  // white tracked caps. The sub-line composes the sample's
  // shape: ENGINE · PLACE — CONFIG · TAP THE POWER BUTTON TO …
  document.querySelectorAll('.heroword').forEach(w => {
    w.textContent = connected ? 'Connected'
      : (bootstrapPreparing ? 'Preparing'
        : (word === 'Idle' ? 'Disconnected' : word));
  });
  const homePanel = document.getElementById('home-status-panel');
  if (homePanel) homePanel.classList.toggle('lit', connected);
  document.querySelectorAll('.herosub').forEach(el => {
    /* BUILD 2060 win-fresh (P21): the approved Home sample's sub-line
     * is a fixed sentence per state, not the engine · profile ·
     * tap-… composition. */
    el.textContent = inFlight
      ? (String(word).trim().toLowerCase() === 'stopping' ? 'Stopping… ' : 'Connecting… ') + (ENGINE_LABEL[eng] || eng)
      : bootstrapPreparing
        ? 'Preparing Guardian pass via V2Ray bootstrap donor…'
        : connected
        ? 'Tunnel proven live — real traffic passed through the exit. Full orange only because the proof is in.'
        : String(word || '').trim().toLowerCase() === 'unproven'
        ? 'Core is up and accepting traffic — proof has not passed yet, so no full orange. Tap to disconnect.'
        : 'No traffic is routed. Pick an engine and connect — nothing leaves this machine until the tunnel is proven.';
  });
  paintBarCells(eng, connected, inFlight || bootstrapPreparing); // ADV13-3 + ADV14-3
  if ((currentScreen === 'home' || currentScreen === 'home-connected') && typeof paintHome === 'function') paintHome();
  // BUILD 2051 scalefix (owner order 2026-12-01): the .pill
  // paint loop is GONE with the ring it painted. The honesty
  // rule it carried — full-orange ONLY on the exact-word,
  // proof-earned Connected — now binds solely to the card
  // button's .lit in paintRouteBar (isConnectedWord), and
  // in-flight words get .connecting there. One control, one
  // paint path.
  paintRouteBar(eng);
  paintV2rayConnectChip(); // BUILD 2089: both buttons, one mapping
  paintPoster2102(eng);
}

/* BUILD 2044 (F5 fidelity): the frame wiring that replaces the
 * rail's — the EMBER wordmark (Home), the dock items (the old
 * engine rows' exact behaviour: select + navigate; on Settings
 * the pick only re-renders so the engine section follows), and
 * the home emergency link. The top-bar overlay icons are wired
 * separately in wireTopbar (they persist across renders). */
function wireRail() {
  const brand = document.querySelector('#app .rail .brand');
  if (brand) brand.onclick = () => { location.hash = '#/home'; };
  const pickEngine = async (eng) => {
    const was = currentScreen;
    await storeSet('selectedEngine', eng); store.selectedEngine = eng;
    // On Settings the engine pick only re-renders the page: the
    // engine section follows the selected engine (task UI-S-B1-4).
    if (was === 'settings' || was === eng) { render(); return; }
    location.hash = '#/' + eng;
  };
  document.querySelectorAll('.nitem[data-screen]').forEach(item => {
    const screen = item.getAttribute('data-screen');
    if (!screen) return;
    item.style.cursor = 'pointer';
    item.onclick = async () => {
      const eng = item.getAttribute('data-eng');
      if (eng) { await pickEngine(eng); return; }
      if (currentScreen === screen) render();
      else location.hash = '#/' + screen;
    };
  });
  document.querySelectorAll('.seg span[data-eng]').forEach(item => {
    const eng = item.getAttribute('data-eng');
    if (!eng) return;
    item.style.cursor = 'pointer';
    item.onclick = async () => { await pickEngine(eng); };
  });
  /* The Home emergency link (.emlink) is gone from the win-fresh
   * templates (the approved samples carry none), but the wiring
   * stays: any surface that renders one still drives toggleConnect
   * for the screen's engine (repair2048g G-HOME-EMERGENCY-LINK). */
  const em = [...document.querySelectorAll('.emlink')][0];
  if (em) em.onclick = () => toggleConnect(engineOf(currentScreen));
}
/* The #win-utils overlay (index.html) is the tab navigation:
 * Settings icon button + the Account avatar (BUILD 2069: the
 * Servers icon went with the V2Ray page — configs live on
 * the V2Ray page now). The elements persist across renders,
 * so clicks bind once; the .on active-tab rim is re-painted
 * on every render. */
function wireTopbar() {
  const set = document.getElementById('util-settings');
  const acct = document.getElementById('util-account');
  if (set && !set.dataset.wired) { set.dataset.wired = '1'; set.onclick = () => { location.hash = '#/settings'; }; }
  if (acct && !acct.dataset.wired) { acct.dataset.wired = '1'; acct.onclick = () => { location.hash = '#/account'; }; }
  if (set) set.classList.toggle('on', currentScreen === 'settings');
  if (acct) acct.classList.toggle('on', currentScreen === 'account');
}

/* ---------- toggles: canonical keys only ---------- */
/* Returns {key} for a bound toggle, {custom:'lanAuth'} for the derived
 * LAN-auth toggle, {disabled: reason} for an honest dead-end, or null
 * when the row is handled elsewhere. A toggle is LIVE only when a real
 * consumer reads its key: profiles.js buildXrayConfig's opts, a
 * controller gate, a main-process side effect, or boot behaviour in
 * this file. Everything else is disabled-with-reason — never a
 * write-only switch (owner rule, UI-S-B1 task 3).
 * BUILD 2063 (H-4): every disabled-with-reason branch was
 * inventoried — the five real Settings rows (UDP relay,
 * Sniff HTTP/TLS/QUIC, Block QUIC) are WIRED above; every
 * other branch named a label absent from every template
 * (unreachable backstop) and was REMOVED. The final
 * fallthrough stays as a guard: an unknown future toggle
 * disables with a reason instead of pretending to work.
 * ctx = { engineSection: bool, engine: <selected engine id> } for
 * rows inside the Settings .engine-section card. */
function engineToggleBinding(l, engine) {
  if (engine === 'v2ray') {
    if (/^sniffing$/.test(l)) return { key: 'sniffing' };
    /* BUILD 2063 (H-4): the five dead engine-section toggles
     * are wired to buildXrayConfig now (xrayConnectOpts). */
    if (/udp relay/.test(l)) return { key: 'udpRelay' };
    if (/sniff http/.test(l)) return { key: 'sniffHttp' };
    if (/sniff tls/.test(l)) return { key: 'sniffTls' };
    if (/sniff quic/.test(l)) return { key: 'sniffQuic' };
    if (/route-only|route only/.test(l)) return { key: 'sniffRouteOnly' };
    if (/block quic/.test(l)) return { key: 'blockQuic' };
    if (/http inbound/.test(l)) return { key: 'httpInbound' };
  }
  // BUILD 2055 (WS3): the kill switch is wired — the driver at
  // the top of this file consumes settings.killSwitch (arm on a
  // covered Connected stamp, disarm on user disconnect / toggle
  // off). Coverage is V2Ray + Mozilla only, named in the row copy.
  if (/kill switch/.test(l)) return { key: 'killSwitch' };
  return { disabled: 'No behaviour is bound to this switch for ' + (ENGINE_LABEL[engine] || 'this engine') + ' in this build.' };
}
function toggleBinding(label, ctx) {
  const l = label.toLowerCase();
  if (ctx && ctx.engineSection) return engineToggleBinding(l, ctx.engine);
  if (/start on boot|start with windows/.test(l)) return { key: 'startOnBoot' }; // BUILD 2062 (appearance/H-4): the sample's wording is "Start with Windows" 
  if (/close to tray/.test(l)) return { key: 'closeToTray' };
  // BUILD 2055 (WS3): the kill switch DOES have a consumer now —
  // the driver at the top of this file reads settings.killSwitch
  // and arms/disarms the service's persistent rules by user
  // intent, so this row is a live toggle on the canonical key.
  if (/kill switch/.test(l)) return { key: 'killSwitch' };
  /* BUILD 2062 (appearance/H-4): the Privacy card's "Block outside
   * the tunnel" is the same guarantee as the kill switch (no traffic
   * leaks around the VPN) — one key, shown in two cards. */
  if (/block outside the tunnel/.test(l)) return { key: 'killSwitch' };
  if (/in-tunnel dns only/.test(l)) return { key: 'inTunnelDnsOnly' };
  if (/dns split/.test(l)) return { key: 'dnsSplit' }; // M-R6 C-3 UI, default OFF
  if (/hijack port 53/.test(l)) return { key: 'dnsHijack53' }; // M-R6
  if (/clear connection log on exit/.test(l)) return { key: 'clearLogOnExit' };
  if (/check for updates/.test(l)) return { key: 'updateCheckOnLaunch' };
  if (/^minimize to tray/.test(l)) return { key: 'closeToTray' };
  if (/^notifications$/.test(l)) return { key: 'notifications' };
  if (/daily problem report/.test(l)) return { key: 'dailyProblemReport' };
  if (/fakedns/.test(l)) return { key: 'fakeDns' };
  if (/sniffing/.test(l)) return { key: 'sniffing' };
  if (/connected but blocked/.test(l)) return { key: 'connectedButBlocked' };
  if (/share on lan|allow lan/.test(l)) return { key: 'lanSharing' };
  if (/^routing rules$/.test(l)) return { custom: 'routingRules' };
  if (/^dns$/.test(l)) return { custom: 'dnsTransport' };
  if (/^dns over https$/.test(l)) return { custom: 'dnsTransport' };
  if (/^fragment$/.test(l)) return { key: 'fragment' };
  if (/chain \/ detour/.test(l)) return { key: 'chainEnabled' };
  if (/^inbound$/.test(l)) return { key: 'httpInbound' };
  if (/auto-update subscriptions/.test(l)) return { key: 'subscriptionAutoUpdate' };
  if (/require username and password/.test(l)) return { custom: 'lanAuth' };
  if (/connect on startup|auto-connect/.test(l)) return { key: 'autoConnect' };
  /* BUILD 2062 (appearance/H-4): Auto-reconnect IS implemented now
   * (app.js auto-reconnect watcher: re-dials the same engine after
   * an unexpected drop, bounded by reconnectAttempts / delay) — the
   * 2048 note above is superseded. The 3-card row's label
   * "Reconnect automatically" binds the same key. */
  if (/^auto-reconnect/.test(l)) return { key: 'autoReconnect' };
  if (/^reconnect automatically/.test(l)) return { key: 'autoReconnect' };
  if (/fragmentation \(sing-box\)/.test(l)) return { disabled: 'Fragmentation is not emitted by the sing-box config builder in this build (buildSingboxConfig has no fragmentation option) — no setting consumes this switch.' };
  if (/session data budget/.test(l)) return { custom: 'sessionBudget' };
  if (/byedpi desync hop/.test(l)) return { key: 'byedpiHop' };
  /* BUILD 2062 (appearance/H-4, M-1): TLS fragmentation and Mux were
   * dead toggles (keys existed, zero consumers). They are wired now:
   * the connect sites pass fragment/mux into buildXrayConfig. */
  if (/^tls fragmentation$/.test(l)) return { key: 'fragment' };
  if (/^mux$/.test(l)) return { key: 'mux' };
  if (/randomized fragment geometry/.test(l)) return { key: 'fragmentRandomGeometry' };
  if (/update on launch|refresh subscriptions when ember opens/.test(l)) return { key: 'subscriptionAutoUpdate' };
  return { disabled: 'No behaviour is bound to this switch in this build.' };
}
/* The LAN-auth toggle is DERIVED state, not a settings key: auth is
 * on exactly when a LAN username is set AND the vault holds the LAN
 * password ('lanAuthPass'). Turning it off clears both. */
async function wireLanAuthToggle(tgl) {
  const hasPass = await secretsHas('lanAuthPass').catch(() => false);
  const on = !!(settingGet('lanAuthUser') && hasPass);
  tgl.classList.toggle('on', on);
  tgl.style.cursor = 'pointer';
  tgl.onclick = async () => {
    try {
      if (tgl.classList.contains('on')) {
        await secretsSet('lanAuthPass', '');
        await persistSetting('lanAuthUser', '');
        tgl.classList.remove('on');
        showSvcNote('LAN proxy auth off — username and password cleared.');
        render();
      } else {
        const user = await emberPrompt('LAN proxy username:', settingGet('lanAuthUser') || '');
        if (!user || !user.trim()) return;
        const pass = await emberPrompt('LAN proxy password (stored in the encrypted vault):', '', 'password');
        if (!pass) return;
        await persistSetting('lanAuthUser', user.trim());
        await secretsSet('lanAuthPass', pass);
        tgl.classList.add('on');
        showSvcNote('LAN proxy auth on — applies on the next V2Ray connect.');
        render();
      }
    } catch (e) { showSvcError(e); }
  };
}
/* BUILD 2063 (W-E, O-2): per-app routing panel. Win-fresh
 * classes only (srow/pchip/btn/fieldbox/note). The rule:
 * exclude = listed apps bypass the tunnel; include = only
 * listed apps use it. Applies on the next V2Ray/Mozilla
 * connect (the TUN session carries it; nothing persists in
 * WFP/routes after quit — the session dies with the tunnel).
 * Lantern owns its own TUN with no per-app API, and the kill
 * switch (when on) blocks direct traffic, overriding bypass
 * — both stated in the panel, never silently. */
function perAppSummary() {
  if (settingGet('perAppEnabled') !== true) return 'Off';
  const apps = Array.isArray(settingGet('perAppApps')) ? settingGet('perAppApps') : [];
  return (settingGet('perAppMode') === 'include' ? 'Only ' : 'Bypass ') + apps.length + (apps.length === 1 ? ' app' : ' apps');
}
function togglePerAppPanel(row, paintSummary) {
  const existing = row.parentNode.querySelector('#per-app-panel');
  if (existing) { existing.remove(); return; }
  const panel = document.createElement('div');
  panel.id = 'per-app-panel';
  panel.style.cssText = 'margin:8px 0 4px;border:1px solid var(--line2);border-radius:9px;padding:10px 12px';
  row.after(panel);
  const renderPanel = () => {
    const on = settingGet('perAppEnabled') === true;
    const mode = settingGet('perAppMode') === 'include' ? 'include' : 'exclude';
    const apps = Array.isArray(settingGet('perAppApps')) ? settingGet('perAppApps') : [];
    panel.innerHTML =
      '<div class="srow" style="justify-content:space-between;border-top:none"><div><div class="t">Per-app routing</div>' +
      '<div class="d note">Applies on the next V2Ray or Mozilla connect. Lantern is not per-app routed (its daemon owns its tunnel).</div></div>' +
      '<span class="tgl' + (on ? ' on' : '') + '" id="per-app-toggle" data-ember-wired="1" style="cursor:pointer"></span></div>' +
      '<div class="pchips">' +
      '<span class="pchip' + (mode === 'exclude' ? ' sel' : '') + '" data-per-app-mode="exclude" style="cursor:pointer">Listed apps bypass</span>' +
      '<span class="pchip' + (mode === 'include' ? ' sel' : '') + '" data-per-app-mode="include" style="cursor:pointer">Only listed apps</span></div>' +
      '<div style="margin-top:8px">' + (apps.length ? apps.map(a =>
        '<div class="kv"><span class="k">' + esc(a) + '</span><span class="v" data-per-app-remove="' + esc(a) + '" style="cursor:pointer">Remove</span></div>').join('')
        : '<div class="note">No apps listed yet — add an executable file name, for example telegram.exe.</div>') + '</div>' +
      '<div style="display:flex;gap:7px;margin-top:8px"><input class="fieldbox" id="per-app-input" placeholder="app.exe" style="flex:1">' +
      '<span class="btn btn-o" id="per-app-add" style="cursor:pointer">Add</span></div>' +
      '<div class="note" style="margin-top:8px">File name only, ending .exe. In Only mode, unlisted and unidentified apps go direct. ' +
      'The kill switch, when on, blocks direct traffic and overrides bypass. Nothing is left behind after quit: the rule lives in the tunnel session only.</div>';
    panel.querySelector('#per-app-toggle').onclick = async () => {
      const next = !(settingGet('perAppEnabled') === true);
      const list = Array.isArray(settingGet('perAppApps')) ? settingGet('perAppApps') : [];
      if (next && settingGet('perAppMode') === 'include' && !list.length) {
        showSvcError(new Error('Add at least one app first — Only mode with an empty list would tunnel nothing.'));
        return;
      }
      await persistSetting('perAppEnabled', next);
      paintSummary(); renderPanel();
      showSvcNote('Per-app routing ' + (next ? 'on' : 'off') + ' — applies on the next V2Ray or Mozilla connect.');
    };
    panel.querySelectorAll('[data-per-app-mode]').forEach(chip => {
      chip.onclick = async () => { await persistSetting('perAppMode', chip.getAttribute('data-per-app-mode')); paintSummary(); renderPanel(); };
    });
    panel.querySelectorAll('[data-per-app-remove]').forEach(el => {
      el.onclick = async () => {
        const name = el.getAttribute('data-per-app-remove');
        const list = (settingGet('perAppApps') || []).filter(a => a !== name);
        await persistSetting('perAppApps', list);
        if (!list.length && settingGet('perAppMode') === 'include' && settingGet('perAppEnabled') === true) {
          await persistSetting('perAppEnabled', false);
          showSvcNote('Per-app routing turned off — Only mode needs at least one app.');
        }
        paintSummary(); renderPanel();
      };
    });
    const add = async () => {
      const input = panel.querySelector('#per-app-input');
      const name = String(input.value || '').trim();
      if (!name) return;
      if (/[\\/:*?"<>|]/.test(name) || !/^[A-Za-z0-9][A-Za-z0-9 ._+\-]{0,127}\.exe$/i.test(name)) {
        showSvcError(new Error('"' + name + '" is not an executable file name (name only, ending .exe, no path).'));
        return;
      }
      const list = Array.isArray(settingGet('perAppApps')) ? settingGet('perAppApps').slice() : [];
      if (!list.some(a => a.toLowerCase() === name.toLowerCase())) list.push(name);
      await persistSetting('perAppApps', list);
      paintSummary(); renderPanel();
    };
    panel.querySelector('#per-app-add').onclick = add;
    panel.querySelector('#per-app-input').onkeydown = e => { if (e.key === 'Enter') add(); };
  };
  renderPanel();
}
/* BUILD 2062 (appearance/H-4, O-4): prompt-based editor for the
 * custom DNS hosts list. Text form: "host=ip[,ip]; host2=ip".
 * Parsed + validated by profiles.js parseDnsHostsText (throws
 * naming the bad entry); empty text clears the list. Applies on
 * the next V2Ray connect. */
async function editDnsHosts() {
  const cur = (settingGet('dnsHosts') || []).map(e => e.host + '=' + (Array.isArray(e.addresses) ? e.addresses.join(',') : e.addresses)).join('; ');
  const v = await emberPrompt('Custom DNS hosts — one per entry, host=ip[,ip], entries separated by ";". Empty clears the list:', cur);
  if (v == null) return;
  try {
    const list = EP.parseDnsHostsText(v);
    await persistSetting('dnsHosts', list);
    showSvcNote(list.length ? ('Custom DNS hosts saved: ' + list.length + ' host(s) — applies on the next V2Ray connect.') : 'Custom DNS hosts cleared.');
    render();
  } catch (e) { showSvcError(e); }
}

/* ---------- BUILD 2063 (F-1): custom routing rules editor ----------
 * Settings → Routing card gains a "Custom routing rules" row
 * (injected like the per-app panel, win-fresh srow/pchip/btn
 * shapes only). Rules persist in settings.customRules (the
 * user-rule shape profiles.js validateRoutingRule owns) and
 * apply on the next V2Ray connect — Xray field rules, and
 * translated sing-box route rules for sing-box profiles.
 * Every mutation validates the whole list before persisting;
 * an invalid rule is shown inline and never saved. */
function customRulesList() {
  const v = settingGet('customRules');
  return Array.isArray(v) ? v : [];
}
function customRulesSummary() {
  const list = customRulesList();
  if (!list.length) return 'None';
  const on = list.filter(r => r && r.enabled !== false).length;
  return list.length + (list.length === 1 ? ' rule' : ' rules') + ' · ' + on + ' on';
}
function routingRuleSummary(r) {
  const parts = [];
  const list = v => Array.isArray(v) ? v : (v ? [v] : []);
  if (list(r.domain).length) parts.push(list(r.domain).join(', '));
  if (list(r.ip).length) parts.push(list(r.ip).join(', '));
  if (r.port) parts.push('port ' + r.port);
  if (list(r.network).length) parts.push(list(r.network).join('+'));
  if (list(r.protocol).length) parts.push(list(r.protocol).join(', '));
  if (list(r.inboundTag).length) parts.push('in ' + list(r.inboundTag).join(', '));
  const dest = r.balancerTag ? 'balancer ' + r.balancerTag : (r.outboundTag || 'proxy');
  const s = (parts.join(' · ') || 'no matcher') + ' → ' + dest;
  return s.length > 110 ? s.slice(0, 107) + '…' : s;
}
let routingEditIndex = -1; // -1 list only, -2 new rule, >=0 editing that index
function injectRoutingRulesRow() {
  const card = findCard('Routing');
  if (!card || card.querySelector('#custom-rules-row')) return;
  const row = document.createElement('div');
  row.className = 'srow'; row.id = 'custom-rules-row';
  row.innerHTML = '<div><div class="t">Custom routing rules</div>' +
    '<div class="d">Your rules run before the preset — domain / IP / port / protocol to proxy, direct, block or a balancer</div></div>' +
    '<span class="val" id="custom-rules-val" style="cursor:pointer"></span>';
  card.appendChild(row);
  const panel = document.createElement('div');
  panel.id = 'custom-rules-panel';
  panel.style.cssText = 'display:none;margin:8px 0 4px;border:1px solid var(--line2);border-radius:9px;padding:10px 12px';
  card.appendChild(panel);
  const paint = () => {
    const val = row.querySelector('#custom-rules-val');
    if (val) val.textContent = customRulesSummary() + ' ›';
  };
  paint();
  const toggle = () => {
    const open = panel.style.display !== 'none';
    panel.style.display = open ? 'none' : 'block';
    if (!open) { routingEditIndex = -1; renderRoutingPanel(panel, paint); }
  };
  row.style.cursor = 'pointer';
  row.onclick = e => {
    if (e && e.target && e.target.closest && e.target.closest('#custom-rules-panel')) return;
    toggle();
  };
  panel.onclick = e => { if (e) e.stopPropagation(); };
}

/* BUILD 2063 (F-5): balancer pool + proxy chain panel in the
 * Routing card (per-app / custom-rules injection shape,
 * win-fresh solid panel). Both DEFAULT OFF. The pool is the
 * fastest measured Xray profiles of the chosen subscription;
 * the observatory probes each member through its own outbound
 * (leastPing 3m / leastLoad burst 5m) — stated in the panel.
 * The chain dials the selected profile (and pool members)
 * through one hop profile. Applies on the next V2Ray connect;
 * sing-box profiles cannot join either (named at connect). */
function poolChainSummary() {
  const bits = [];
  bits.push(settingGet('poolEnabled') === true
    ? 'Pool on · ' + (settingGet('poolStrategy') || 'leastPing') + ' · up to ' + (Number(settingGet('poolCount')) || 8)
    : 'Pool off');
  if (settingGet('chainEnabled') === true) {
    const hop = (store.profiles || []).find(x => x && x.id === settingGet('chainProfileId'));
    bits.push('Chain via ' + (hop ? hop.name : 'no hop chosen'));
  }
  return bits.join(' · ');
}
function injectPoolChainRow() {
  const card = findCard('Routing');
  if (!card || card.querySelector('#pool-chain-row')) return;
  const row = document.createElement('div');
  row.className = 'srow'; row.id = 'pool-chain-row';
  row.innerHTML = '<div><div class="t">Balancer pool &amp; proxy chain</div>' +
    '<div class="d">Balance across the fastest configs of a subscription, and/or dial through a hop config first</div></div>' +
    '<span class="val" id="pool-chain-val" style="cursor:pointer"></span>';
  card.appendChild(row);
  const panel = document.createElement('div');
  panel.id = 'pool-chain-panel';
  panel.style.cssText = 'display:none;margin:8px 0 4px;border:1px solid var(--line2);border-radius:9px;padding:10px 12px';
  card.appendChild(panel);
  const paint = () => {
    const val = row.querySelector('#pool-chain-val');
    if (val) val.textContent = poolChainSummary() + ' ›';
  };
  paint();
  const renderPanel = () => {
    const poolOn = settingGet('poolEnabled') === true;
    const strategy = settingGet('poolStrategy') || 'leastPing';
    const count = Number(settingGet('poolCount')) || 8;
    const chainOn = settingGet('chainEnabled') === true;
    const hop = (store.profiles || []).find(x => x && x.id === settingGet('chainProfileId'));
    const subId = String(settingGet('poolSubId') || '');
    const subRec = (store.subscriptions || []).find(x => x && x.id === subId);
    const stratChip = v => '<span class="pchip' + (strategy === v ? ' sel' : '') +
      '" data-pool-strategy="' + v + '" style="cursor:pointer">' + v + '</span>';
    panel.innerHTML =
      '<div class="srow" style="justify-content:space-between;border-top:none"><div><div class="t">Balancer pool</div>' +
      '<div class="d note">Fastest measured Xray configs of the source subscription. Health probes run through each member (leastPing every 3 min, leastLoad burst every 5 min).</div></div>' +
      '<span class="tgl' + (poolOn ? ' on' : '') + '" id="pool-toggle" data-ember-wired="1" style="cursor:pointer"></span></div>' +
      '<div class="pchips">' + stratChip('leastPing') + stratChip('leastLoad') + stratChip('random') + stratChip('roundRobin') + '</div>' +
      '<div class="kv"><span class="k">Pool size</span><span class="v" id="pool-count" style="cursor:pointer">up to ' + count + ' ›</span></div>' +
      '<div class="kv"><span class="k">Pool source</span><span class="v" id="pool-source" style="cursor:pointer">' +
        esc(subId ? (subRec ? subRec.name : subId) : 'Selected config\'s sub') + ' ›</span></div>' +
      '<div class="srow" style="justify-content:space-between"><div><div class="t">Pool carries all traffic</div>' +
      '<div class="d note">Off = the pool serves only routing rules with a balancer tag; the selected config carries the rest.</div></div>' +
      '<span class="tgl' + (settingGet('poolCatchAll') !== false ? ' on' : '') + '" id="pool-catchall" style="cursor:pointer"></span></div>' +
      '<div class="srow" style="justify-content:space-between"><div><div class="t">Proxy chain</div>' +
      '<div class="d note">Dial the selected config (and pool members) through one hop config first.</div></div>' +
      '<span class="tgl' + (chainOn ? ' on' : '') + '" id="chain-toggle" data-ember-wired="1" style="cursor:pointer"></span></div>' +
      '<div class="kv"><span class="k">Hop config</span><span class="v" id="chain-hop" style="cursor:pointer">' +
        esc(hop ? hop.name : 'Not chosen') + ' ›</span></div>' +
      '<div class="note" style="margin-top:8px">Applies on the next V2Ray connect. Rules with a balancer tag resolve to this pool. ' +
      'Sing-box and custom configs cannot join the pool or be the hop. Nothing is left behind after quit.</div>';
    const rerender = () => { paint(); renderPanel(); };
    panel.querySelector('#pool-toggle').onclick = async () => {
      await persistSetting('poolEnabled', !poolOn); rerender();
      showSvcNote('Balancer pool ' + (!poolOn ? 'on' : 'off') + ' — applies on the next V2Ray connect.');
    };
    panel.querySelectorAll('[data-pool-strategy]').forEach(chip => {
      chip.onclick = async () => { await persistSetting('poolStrategy', chip.getAttribute('data-pool-strategy')); rerender(); };
    });
    panel.querySelector('#pool-count').onclick = async () => {
      const opts = [2, 4, 8, 16, 32];
      const next = opts[(opts.indexOf(count) + 1) % opts.length] || 8;
      await persistSetting('poolCount', next); rerender();
    };
    panel.querySelector('#pool-source').onclick = e => {
      const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
      const subs = S && S.allSubscriptions ? S.allSubscriptions() : (store.subscriptions || []);
      const items = [{ label: "Selected config's subscription", fn: async () => { await persistSetting('poolSubId', ''); rerender(); } }]
        .concat(subs.map(sub => ({ label: sub.name, fn: async () => { await persistSetting('poolSubId', sub.id); rerender(); } })));
      showMenu(e.currentTarget, items);
    };
    panel.querySelector('#pool-catchall').onclick = async () => {
      await persistSetting('poolCatchAll', settingGet('poolCatchAll') === false); rerender();
    };
    panel.querySelector('#chain-toggle').onclick = async () => {
      await persistSetting('chainEnabled', !chainOn); rerender();
      showSvcNote('Proxy chain ' + (!chainOn ? 'on' : 'off') + ' — applies on the next V2Ray connect.');
    };
    panel.querySelector('#chain-hop').onclick = e => {
      /* BUILD 2064 (M-1): custom profiles are never hop candidates. */
      const candidates = (store.profiles || []).filter(x => x && x.engine !== 'singbox' && !EP.isCustomProfile(x) && !x.quarantined);
      if (!candidates.length) { showSvcError(new Error('No Xray configs available to be the hop — import one on the V2Ray page first.')); return; }
      showMenu(e.currentTarget, candidates.map(x => ({
        label: x.name + ' (' + (x.protocol || '?') + ')',
        fn: async () => { try { await persistSetting('chainProfileId', x.id); rerender(); } catch (err) { showSvcError(err); rerender(); } },
      })), { searchable: true, placeholder: 'Search hop configs…' });
    };
  };
  row.style.cursor = 'pointer';
  row.onclick = e => {
    if (e && e.target && e.target.closest && e.target.closest('#pool-chain-panel')) return;
    const open = panel.style.display !== 'none';
    panel.style.display = open ? 'none' : 'block';
    if (!open) renderPanel();
  };
  panel.onclick = e => { if (e) e.stopPropagation(); };
}
function openRoutingRulesEditor() {
  gotoSettingsCard('Routing');
  setTimeout(() => {
    injectRoutingRulesRow();
    const panel = document.getElementById('custom-rules-panel');
    const row = document.getElementById('custom-rules-row');
    if (panel && panel.style.display === 'none' && row) row.click();
    if (row) row.scrollIntoView({ block: 'center' });
  }, 60);
}
function renderRoutingPanel(panel, paintSummary) {
  const list = customRulesList();
  const escAttr = esc;
  let html = '';
  if (!list.length && routingEditIndex !== -2) {
    html += '<div class="note">No custom rules yet. Add one to steer matching traffic to the proxy, direct, or block — ' +
      'for example domain <b>ads.example.com</b> → block, or <b>domain:ir</b> → direct. ' +
      'Rules apply on the next V2Ray connect.</div>';
  }
  list.forEach((r, i) => {
    const on = r.enabled !== false;
    html += '<div class="kv" style="align-items:flex-start;gap:10px">' +
      '<div style="flex:1;min-width:0"><div style="font-weight:600;font-size:13px">' +
      esc(r.name || ('Rule ' + (i + 1))) + (on ? '' : ' <span style="color:var(--faint)">(off)</span>') + '</div>' +
      '<div class="note" style="font-size:11.5px;word-break:break-all">' + esc(routingRuleSummary(r)) + '</div></div>' +
      '<span class="tgl' + (on ? ' on' : '') + '" data-cr-toggle="' + i + '" data-ember-wired="1" title="Enable / disable" style="cursor:pointer"></span>' +
      '<span class="v" data-cr-up="' + i + '" title="Move up" style="cursor:pointer' + (i === 0 ? ';opacity:.3' : '') + '">↑</span>' +
      '<span class="v" data-cr-down="' + i + '" title="Move down" style="cursor:pointer' + (i === list.length - 1 ? ';opacity:.3' : '') + '">↓</span>' +
      '<span class="v" data-cr-edit="' + i + '" style="cursor:pointer;color:var(--orange)">Edit</span>' +
      '<span class="v" data-cr-del="' + i + '" style="cursor:pointer;color:var(--red)">Delete</span></div>';
  });
  if (routingEditIndex === -1) {
    html += '<div style="margin-top:10px;display:flex;gap:8px;align-items:center">' +
      '<span class="btn btn-o" id="cr-add" style="cursor:pointer">Add rule</span>' +
      '<span class="note">First match wins, in list order, before the preset. ' +
      'Rules steer connections; DNS lookups still follow the DNS settings. ' +
      'Sing-box profiles run translated rules — geosite/geoip/balancer rules fail that connect by name instead of being dropped.</span></div>';
  } else {
    const r = routingEditIndex === -2
      ? { name: '', enabled: true, domain: [], ip: [], port: '', network: [], protocol: [], inboundTag: [], outboundTag: 'proxy', balancerTag: '' }
      : list[routingEditIndex];
    const lines = v => (Array.isArray(v) ? v : []).join('\n');
    const chip = (group, val, label) =>
      '<span class="pchip' + ((r[group] || []).includes(val) ? ' sel' : '') +
      '" data-cr-chip="' + group + ':' + val + '" style="cursor:pointer">' + label + '</span>';
    const dest = r.balancerTag ? 'balancer' : (r.outboundTag || 'proxy');
    html += '<div style="margin-top:10px;border-top:1px solid var(--line);padding-top:10px">' +
      '<div class="micro-o">' + (routingEditIndex === -2 ? 'New rule' : 'Edit rule') + '</div>' +
      '<div style="display:grid;grid-template-columns:1fr 1fr;gap:8px 12px;margin-top:8px">' +
      '<label class="note">Name<input class="fieldbox" id="cr-name" value="' + escAttr(r.name || '') + '" placeholder="Block ads" autocomplete="off"></label>' +
      '<label class="note">Send to<select class="fieldbox" id="cr-dest" style="width:100%">' +
      [['proxy', 'Proxy'], ['direct', 'Direct'], ['block', 'Block'], ['balancer', 'Balancer tag…']]
        .map(([v, l]) => '<option value="' + v + '"' + (dest === v ? ' selected' : '') + '>' + l + '</option>').join('') +
      '</select></label>' +
      '<label class="note" id="cr-balancer-wrap" style="' + (dest === 'balancer' ? '' : 'display:none') +
      '">Balancer tag<input class="fieldbox" id="cr-balancer" value="' + escAttr(r.balancerTag || '') + '" placeholder="pool-1" autocomplete="off">' +
      '<span class="note">Resolves to the balancer pool below when the pool is on; with the pool off it routes via the selected profile.</span></label>' +
      '<label class="note">Domains, one per line (bare = suffix; full: / keyword: / regexp: / geosite:)' +
      '<textarea class="fieldbox" id="cr-domain" rows="3" style="width:100%" placeholder="ads.example.com&#10;geosite:category-ads-all">' +
      esc(lines(r.domain)) + '</textarea></label>' +
      '<label class="note">IPs / CIDRs / geoip:, one per line' +
      '<textarea class="fieldbox" id="cr-ip" rows="3" style="width:100%" placeholder="10.0.0.0/8&#10;geoip:ir">' +
      esc(lines(r.ip)) + '</textarea></label>' +
      '<label class="note">Ports (443, 80,443, 1000-2000)<input class="fieldbox" id="cr-port" value="' +
      escAttr(r.port || '') + '" placeholder="8443" autocomplete="off"></label>' +
      '<label class="note">Inbound tag (socks-in, or http-in with the HTTP inbound on)<input class="fieldbox" id="cr-inbound" value="' +
      escAttr((r.inboundTag || []).join(', ')) + '" placeholder="socks-in" autocomplete="off"></label>' +
      '<div class="note">Network<div class="pchips">' + chip('network', 'tcp', 'TCP') + chip('network', 'udp', 'UDP') + '</div></div>' +
      '<div class="note">Sniffed protocol<div class="pchips">' +
      chip('protocol', 'http', 'HTTP') + chip('protocol', 'tls', 'TLS') +
      chip('protocol', 'quic', 'QUIC') + chip('protocol', 'bittorrent', 'BitTorrent') + '</div></div>' +
      '</div>' +
      '<div class="note" id="cr-error" style="color:var(--red);margin-top:8px;display:none"></div>' +
      '<div style="margin-top:10px;display:flex;gap:8px">' +
      '<span class="btn btn-o" id="cr-save" style="cursor:pointer">Save rule</span>' +
      '<span class="btn" id="cr-cancel" style="cursor:pointer">Cancel</span></div></div>';
  }
  panel.innerHTML = html;
  const rerender = () => { paintSummary(); renderRoutingPanel(panel, paintSummary); };
  const persist = async next => {
    const norm = EP.validateRoutingRules(next);
    await persistSetting('customRules', norm);
    rerender();
  };
  panel.querySelectorAll('[data-cr-toggle]').forEach(el => {
    el.onclick = async () => {
      const i = Number(el.getAttribute('data-cr-toggle'));
      const next = customRulesList().map((r, j) => j === i ? Object.assign({}, r, { enabled: r.enabled === false }) : r);
      try { await persist(next); showSvcNote('Routing rule ' + (next[i].enabled ? 'on' : 'off') + ' — applies on the next V2Ray connect.'); }
      catch (e) { showSvcError(e); }
    };
  });
  const move = async (i, d) => {
    const next = customRulesList().slice();
    const j = i + d;
    if (j < 0 || j >= next.length) return;
    [next[i], next[j]] = [next[j], next[i]];
    try { await persist(next); } catch (e) { showSvcError(e); }
  };
  panel.querySelectorAll('[data-cr-up]').forEach(el => { el.onclick = () => move(Number(el.getAttribute('data-cr-up')), -1); });
  panel.querySelectorAll('[data-cr-down]').forEach(el => { el.onclick = () => move(Number(el.getAttribute('data-cr-down')), 1); });
  panel.querySelectorAll('[data-cr-edit]').forEach(el => {
    el.onclick = () => { routingEditIndex = Number(el.getAttribute('data-cr-edit')); rerender(); };
  });
  panel.querySelectorAll('[data-cr-del]').forEach(el => {
    el.onclick = async () => {
      const i = Number(el.getAttribute('data-cr-del'));
      const r = customRulesList()[i];
      if (!(await emberConfirm('Delete routing rule "' + (r.name || ('Rule ' + (i + 1))) + '"?'))) return;
      try { await persist(customRulesList().filter((_, j) => j !== i)); showSvcNote('Routing rule deleted — applies on the next V2Ray connect.'); }
      catch (e) { showSvcError(e); }
    };
  });
  const add = panel.querySelector('#cr-add');
  if (add) add.onclick = () => { routingEditIndex = -2; rerender(); };
  const cancel = panel.querySelector('#cr-cancel');
  if (cancel) cancel.onclick = () => { routingEditIndex = -1; rerender(); };
  panel.querySelectorAll('[data-cr-chip]').forEach(el => {
    el.onclick = () => el.classList.toggle('sel');
  });
  const destSel = panel.querySelector('#cr-dest');
  if (destSel) destSel.onchange = () => {
    const wrap = panel.querySelector('#cr-balancer-wrap');
    if (wrap) wrap.style.display = destSel.value === 'balancer' ? '' : 'none';
  };
  const save = panel.querySelector('#cr-save');
  if (save) save.onclick = async () => {
    const errEl = panel.querySelector('#cr-error');
    const chips = group => [...panel.querySelectorAll('[data-cr-chip^="' + group + ':"]')]
      .filter(c => c.classList.contains('sel')).map(c => c.getAttribute('data-cr-chip').slice(group.length + 1));
    const dest = panel.querySelector('#cr-dest').value;
    const cur = routingEditIndex >= 0 ? customRulesList()[routingEditIndex] : null;
    const rule = {
      id: (cur && cur.id) || ('rule-' + Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 8)),
      name: panel.querySelector('#cr-name').value.trim(),
      enabled: cur ? cur.enabled !== false : true,
      domain: panel.querySelector('#cr-domain').value.split(/[\n,]+/).map(s => s.trim()).filter(Boolean),
      ip: panel.querySelector('#cr-ip').value.split(/[\n,]+/).map(s => s.trim()).filter(Boolean),
      port: panel.querySelector('#cr-port').value.trim(),
      network: chips('network'), protocol: chips('protocol'),
      inboundTag: panel.querySelector('#cr-inbound').value.split(/[\n,]+/).map(s => s.trim()).filter(Boolean),
      outboundTag: dest === 'balancer' ? '' : dest,
      balancerTag: dest === 'balancer' ? panel.querySelector('#cr-balancer').value.trim() : '',
    };
    try {
      const next = customRulesList().slice();
      if (routingEditIndex === -2) next.push(rule); else next[routingEditIndex] = rule;
      await persist(next);
      routingEditIndex = -1;
      rerender();
      showSvcNote('Routing rule saved — applies on the next V2Ray connect.');
    } catch (e) {
      if (errEl) { errEl.textContent = String(e.message || e); errEl.style.display = 'block'; }
      else showSvcError(e);
    }
  };
}

/* ---------- BUILD 2063 (F-2/F-3): profile editor, share, QR ----------
 * Full-field editor over profiles.js profileEditorFields.
 * Secrets render masked (Show secrets reveals), autocomplete
 * off, nothing is logged; save goes through applyProfileEdits
 * (validation + link regeneration) and persistProfiles (the
 * vault split — credentials never persist plaintext). */
function openProfileEditor(original) {
  /* BUILD 2064 (M-1): a blank custom profile (id '') is new. */
  const isNew = !original || !original.id;
  const isCustom = !!(original && EP.isCustomProfile(original));
  /* A custom config that connect would refuse (privacy /
   * conflict gate) says so in the editor, before connect. */
  let customRefusal = '';
  if (isCustom && original.id) {
    /* L-d: preview with the real socksPort setting, so the
     * refusal shown here is the one connect would hit. */
    try { EP.buildCustomXrayConfig(original,
      { socksPort: Number(settingGet('socksPort')) || 10808, proofUdp: true }); }
    catch (e) { customRefusal = String(e.message || e); }
  }
  let values = EP.profileEditorValues(original || EP.blankProfile('vless'));
  let showSecrets = false;
  const wrap = document.createElement('div');
  wrap.className = 'ember-dialog-wrap';
  wrap.id = 'profile-editor-wrap';
  const panel = document.createElement('div');
  panel.className = 'ember-dialog';
  panel.style.cssText = 'width:min(760px,94vw);max-height:88vh;overflow:auto;scrollbar-color:#3a3a3e transparent'; // matrix cosmetic Low
  wrap.appendChild(panel);
  document.body.appendChild(wrap);
  const close = () => { wrap.remove(); document.removeEventListener('keydown', onKey, true); };
  const onKey = ev => { if (ev.key === 'Escape') { ev.stopPropagation(); close(); } };
  document.addEventListener('keydown', onKey, true);
  wrap.addEventListener('mousedown', ev => { if (ev.target === wrap) close(); });
  const collect = () => {
    const out = Object.assign({}, values);
    panel.querySelectorAll('[data-pe-key]').forEach(el => {
      const k = el.getAttribute('data-pe-key');
      if (el.getAttribute('data-pe-masked') === '1') return; // M-R4: masked JSON keeps its real value
      out[k] = el.type === 'checkbox' ? el.checked : el.value;
    });
    return out;
  };
  const renderForm = () => {
    const fields = EP.profileEditorFields(values.protocol || 'vless');
    const sections = [];
    for (const f of fields) if (!sections.includes(f.section)) sections.push(f.section);
    const fieldHtml = f => {
      const v = values[f.key];
      const req = f.required ? ' *' : '';
      if (f.type === 'bool') {
        return '<label class="note" style="display:flex;gap:8px;align-items:center;padding-top:18px">' +
          '<input type="checkbox" data-pe-key="' + f.key + '"' + (v ? ' checked' : '') +
          ' style="accent-color:var(--orange);width:16px;height:16px">' + esc(f.label) + '</label>';
      }
      if (f.type === 'select') {
        return '<label class="note">' + esc(f.label) + req +
          '<select class="fieldbox" data-pe-key="' + f.key + '" style="width:100%">' +
          f.options.map(([val, lab]) => '<option value="' + esc(val) + '"' +
            (String(v == null ? '' : v) === String(val) ? ' selected' : '') + '>' + esc(lab) + '</option>').join('') +
          '</select></label>';
      }
      if (f.type === 'json') {
        /* M-R4: secret JSON (headers/finalMask/xhttpExtra/
         * echOutbound) stays masked behind Show secrets; the
         * placeholder never overwrites the real value. */
        if (f.secret && !showSecrets) {
          const has = v != null && v !== '' && !(typeof v === 'object' && !Object.keys(v).length);
          return '<label class="note" style="grid-column:1 / -1">' + esc(f.label) + req +
            '<textarea class="fieldbox" data-pe-key="' + f.key + '" data-pe-masked="1" rows="' + (f.rows || 3) + '" style="width:100%" autocomplete="off" spellcheck="false" readonly>' +
            (has ? '•••••••• (hidden — Show secrets reveals)' : '') + '</textarea></label>';
        }
        return '<label class="note" style="grid-column:1 / -1">' + esc(f.label) + req +
          '<textarea class="fieldbox" data-pe-key="' + f.key + '" rows="' + (f.rows || 3) + '" style="width:100%" autocomplete="off" spellcheck="false">' +
          esc(typeof v === 'object' && v ? JSON.stringify(v, null, 1) : (v || '')) + '</textarea></label>';
      }
      /* M-R4: mask by the secret FLAG (path/serviceName are
       * secret text fields), not only by type password. */
      const type = (f.type === 'password' || f.secret) && !showSecrets ? 'password' : 'text';
      return '<label class="note">' + esc(f.label) + req +
        '<input class="fieldbox" data-pe-key="' + f.key + '" type="' + type + '" value="' +
        esc(v == null ? '' : v) + '" autocomplete="off" spellcheck="false"></label>';
    };
    const unknown = original
      ? Object.keys(original.params || {}).filter(k =>
          !fields.some(f => f.key === k) &&
          !['shadowTls', 'outboundProtocol'].includes(k))
      : [];
    panel.innerHTML =
      '<div class="micro-o">' + (isNew ? 'Add profile manually' : 'Edit profile') + '</div>' +
      '<div style="font-size:17px;font-weight:700;margin-top:4px">' +
      esc(isNew && !isCustom ? 'New profile' : ((original && original.name) || 'Profile')) + '</div>' +
      '<div class="note" style="margin-top:4px">' +
      (isCustom
        ? (original.protocol === EP.CUSTOM_PROTOCOL
          ? 'This config runs <b>verbatim</b> — every outbound, routing and DNS section as written. ' +
            'Ember DNS, routing preset, sniffing and traffic-accounting settings do not apply to it; ' +
            'Ember only reuses your loopback SOCKS inbound or adds its named proof SOCKS inbound (' +
            EP.EMBER_PROOF_INBOUND_TAG + ') for the tunnel proof. The balancer pool, proxy chain, ByeDPI hop ' +
            'and custom routing rules refuse by name while this profile is selected. ' +
            'The raw JSON stays in the encrypted vault.'
          : 'This outbound runs <b>as written</b>, unknown keys kept. Ember DNS, routing preset and ' +
            'custom routing rules apply around it; the balancer pool, proxy chain, ByeDPI hop, mux and ' +
            'fragment refuse by name while this profile is selected. The raw JSON stays in the encrypted vault.') +
          (customRefusal ? ' <b>Connect will refuse this config: ' + esc(customRefusal) + '</b>' : '')
        : 'Every field the link parsers carry. ' +
          'Credentials stay in the encrypted vault; the share link is regenerated from these fields on save. ' +
          'Saving checks the profile builds a valid core config — it does not test the connection.') +
      (original && original.subId
        ? ' <b>This is a subscription profile: the next subscription update overwrites these edits.</b>' : '') +
      (unknown.length ? ' Extra stored fields kept as-is: ' + esc(unknown.join(', ')) + '.' : '') +
      '</div>' +
      sections.map(sec =>
        '<div class="micro" style="margin-top:14px">' + esc(sec) + '</div>' +
        '<div style="display:grid;grid-template-columns:1fr 1fr;gap:8px 12px;margin-top:6px">' +
        fields.filter(f => f.section === sec).map(fieldHtml).join('') + '</div>').join('') +
      '<div class="note" id="pe-error" style="color:var(--red);margin-top:10px;display:none"></div>' +
      '<div style="display:flex;gap:8px;align-items:center;margin-top:14px">' +
      '<span class="pchip' + (showSecrets ? ' sel' : '') + '" id="pe-show-secrets" style="cursor:pointer">Show secrets</span>' +
      '<span style="flex:1"></span>' +
      '<span class="btn" id="pe-cancel" style="cursor:pointer">Cancel</span>' +
      '<span class="btn btn-o" id="pe-save" style="cursor:pointer">' + (isNew ? 'Add profile' : 'Save profile') + '</span></div>';
    const protoSel = panel.querySelector('[data-pe-key="protocol"]');
    if (protoSel) protoSel.onchange = () => {
      values = collect();
      values.protocol = protoSel.value;
      const blank = EP.profileEditorValues(EP.blankProfile(protoSel.value));
      for (const k of Object.keys(blank)) if (values[k] === undefined || values[k] === '') values[k] = blank[k];
      if (!values.port) values.port = blank.port;
      if (blank.security === 'tls' && values.security === 'none') values.security = 'tls';
      renderForm();
    };
    panel.querySelector('#pe-show-secrets').onclick = () => {
      values = collect(); showSecrets = !showSecrets; renderForm();
    };
    panel.querySelector('#pe-cancel').onclick = close;
    panel.querySelector('#pe-save').onclick = async () => {
      const errEl = panel.querySelector('#pe-error');
      try {
        const edited = EP.applyProfileEdits(original, collect());
        if (isNew) {
          await addProfiles([edited]);
          store.selectedProfileId = edited.id;
          await storeSet('selectedProfileId', edited.id);
        } else {
          /* ADV18-2: replace the exact original, plus
           * every same-id copy (duplicate-id legacy
           * store) — but a falsy edited id must never
           * match every id-less profile. Duplicate
           * copies then collapse to the one edited
           * profile (scoped: unrelated duplicate-id
           * copies are untouched). */
          let editedKept = false;
          store.profiles = (store.profiles || [])
            .map(p => (p === original ||
              (edited.id && p && p.id === edited.id)) ? edited : p)
            .filter(p => {
              if (p !== edited) return true;
              if (editedKept) return false;
              editedKept = true;
              return true;
            });
          /* ADV17-1 sibling: member entries referencing
           * the pre-edit object swap to the edited copy,
           * so paint/ping see current fields instead of
           * the deleted-from-store original's stale ones.
           * ADV18-2: swapProfileRef also swaps same-id
           * member entries, mirroring the store map
           * above — editing the non-member duplicate
           * copy used to leave the member stale, and a
           * failed Update-all sync pushed it back over
           * the edit. */
          const subsMod = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
          if (subsMod && typeof subsMod.swapProfileRef === 'function') {
            try { subsMod.swapProfileRef(original, edited); } catch {}
          }
          await persistProfiles();
        }
        close();
        showSvcNote((isNew ? 'Profile added: "' : 'Profile saved: "') + edited.name +
          (EP.isCustomProfile(edited)
            ? '" — the raw JSON is in the vault; applies on the next connect.'
            : '" — credentials are in the vault; applies on the next connect.'));
        refreshRailStates();
        if (currentScreen === 'v2ray') renderV2rayList(); else render();
      } catch (e) {
        if (errEl) { errEl.textContent = String(e.message || e); errEl.style.display = 'block'; }
        else showSvcError(e);
      }
    };
    const first = panel.querySelector('[data-pe-key="name"]');
    if (first) first.focus();
  };
  renderForm();
}
async function copyShareLink(p) {
  try {
    const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
    if (S && typeof S.copyProfileLink === 'function') await S.copyProfileLink(p);
    else if (navigator.clipboard && navigator.clipboard.writeText) {
      await navigator.clipboard.writeText(EP.buildShareLink(p));
    } else throw new Error('Clipboard is unavailable in this build.');
    showSvcNote(EP.isCustomProfile(p)
      ? 'Custom config JSON copied for "' + p.name + '" — it contains the profile credentials; share it only with who should use it.'
      : 'Share link copied for "' + p.name + '" — it contains the profile credentials; share it only with who should use it.');
  } catch (e) { showSvcError(e); }
}
function showProfileQr(p) {
  let link;
  try { link = EP.buildShareLink(p); } catch (e) { showSvcError(e); return; }
  const wrap = document.createElement('div');
  wrap.className = 'ember-dialog-wrap';
  wrap.id = 'profile-qr-wrap';
  const panel = document.createElement('div');
  panel.className = 'ember-dialog';
  panel.style.cssText = 'width:min(380px,92vw);text-align:center';
  panel.innerHTML =
    '<div class="micro-o">Share QR code</div>' +
    '<div style="font-size:16px;font-weight:700;margin-top:4px">' + esc(p.name || 'Profile') + '</div>' +
    '<div class="note" style="margin:6px 0 12px">Scan with another Ember / Xray client. ' +
    'The code carries the profile credentials.' +
    (EP.isCustomProfile(p) ? ' A custom config only fits a QR code when its JSON is small.' : '') + '</div>' +
    '<canvas id="profile-qr-canvas" style="background:#fff;border-radius:10px"></canvas>' +
    '<div class="note" id="profile-qr-error" style="color:var(--red);margin-top:8px;display:none"></div>' +
    '<div style="display:flex;gap:8px;justify-content:center;margin-top:14px">' +
    '<span class="btn" id="profile-qr-copy" style="cursor:pointer">' +
    (EP.isCustomProfile(p) ? 'Copy config JSON' : 'Copy share link') + '</span>' +
    '<span class="btn btn-o" id="profile-qr-close" style="cursor:pointer">Close</span></div>';
  wrap.appendChild(panel);
  document.body.appendChild(wrap);
  const close = () => { wrap.remove(); document.removeEventListener('keydown', onKey, true); };
  const onKey = ev => { if (ev.key === 'Escape') { ev.stopPropagation(); close(); } };
  document.addEventListener('keydown', onKey, true);
  wrap.addEventListener('mousedown', ev => { if (ev.target === wrap) close(); });
  panel.querySelector('#profile-qr-close').onclick = close;
  panel.querySelector('#profile-qr-copy').onclick = () => copyShareLink(p);
  const canvas = panel.querySelector('#profile-qr-canvas');
  if (!window.EmberQr || typeof window.EmberQr.encodeToCanvas !== 'function') {
    const err = panel.querySelector('#profile-qr-error');
    err.textContent = 'QR generation is unavailable in this build — use ' +
      (EP.isCustomProfile(p) ? 'Copy config JSON.' : 'Copy share link.');
    err.style.display = 'block';
    return;
  }
  window.EmberQr.encodeToCanvas(link, canvas, 264).catch(e => {
    const err = panel.querySelector('#profile-qr-error');
    if (err) { err.textContent = String(e.message || e); err.style.display = 'block'; }
    canvas.style.display = 'none';
  });
}

/* Session data budget (UI-S-B2 task 2): the toggle is backed by
 * settings.sessionBudgetMb — ON means a budget > 0 is set (prompt
 * for MB when turning on); OFF zeroes it. The traffic loop in
 * onTrafficDelta disconnects + notes when a session passes it. */
function wireSessionBudgetToggle(tgl) {
  const on = Number(settingGet('sessionBudgetMb') || 0) > 0;
  tgl.classList.toggle('on', on);
  tgl.style.cursor = 'pointer';
  tgl.onclick = async () => {
    try {
      if (tgl.classList.contains('on')) {
        await persistSetting('sessionBudgetMb', 0);
        tgl.classList.remove('on');
        showSvcNote('Session data budget off.');
      } else {
        const v = await emberPrompt('Session data budget in MB (disconnects the V2Ray session when passed):',
          String(settingGet('sessionBudgetMb') || 500));
        if (v == null) return;
        const mb = Math.floor(Number(v));
        if (!Number.isFinite(mb) || mb <= 0) { showSvcError(new Error('Budget must be a positive number of MB.')); return; }
        await persistSetting('sessionBudgetMb', mb);
        tgl.classList.add('on');
        showSvcNote('Session data budget set to ' + mb + ' MB — applies to V2Ray sessions.');
      }
    } catch (e) { showSvcError(e); }
  };
}
/* FIX-ROUND3: a settings .srow is the natural click target, not
 * just its small right-edge control. bindSrowToggleRow makes the
 * WHOLE row act as the toggle: the row handler delegates to the
 * knob's own onclick AT CLICK TIME (custom wirings assign theirs
 * asynchronously, and the launcher-shortcuts row wraps the
 * makeToggle onclick afterwards — both must be picked up), and
 * ignores clicks that originate on the knob itself, whose own
 * handler (plus the stopPropagation in the standard wiring)
 * already fired — one click never toggles twice. Rows carrying
 * their own inner controls (inputs, selects, .fieldbox, chip
 * groups) keep those controls' clicks: no row action is bound,
 * mirroring the settings chevron loop's early-return guard. */
function bindSrowToggleRow(row, tgl) {
  if (!row || !tgl || !row.classList.contains('srow')) return;
  if (row.querySelector('input, select, textarea, .fieldbox, .pchip')) return;
  row.style.cursor = 'pointer';
  row.onclick = e => {
    if (e && e.target && e.target.closest && e.target.closest('.tgl')) return;
    if (tgl.onclick) tgl.onclick(e);
  };
}
/* FIX-ROUND3 companion for val-action rows: bind fn to BOTH the
 * .val control and its whole .srow. The val's own click stops
 * propagation and the row handler ignores val-origin clicks, so
 * one click runs fn exactly once. */
function bindSrowValRow(row, val, fn) {
  if (!row || !val || !row.classList.contains('srow')) return;
  row.style.cursor = 'pointer';
  row.onclick = e => {
    if (e && e.target && e.target.closest && e.target.closest('.val')) return;
    fn(e);
  };
}
/* BUILD 2102: poster XRAY FEATURES / Settings rows whose state is
 * not a plain boolean key. Routing rules on = bypass-lan preset,
 * off = global (v2rayNG default); DNS on = DoH transport, off = TCP.
 * Both persist the same canonical keys the Settings chips write. */
function wirePosterCustomToggle2102(tgl, kind) {
  const isOn = () => kind === 'routingRules'
    ? settingGet('routingPreset') !== 'global' && settingGet('routingPreset') !== 'direct-all'
    : settingGet('dnsTransport') === 'doh';
  tgl.classList.toggle('on', isOn());
  tgl.style.cursor = 'pointer';
  tgl.onclick = async e => {
    if (e && e.stopPropagation) e.stopPropagation();
    const on = !isOn();
    tgl.classList.toggle('on', on);
    try {
      if (kind === 'routingRules') await persistSetting('routingPreset', on ? 'bypass-lan' : 'global');
      else await persistSetting('dnsTransport', on ? 'doh' : 'tcp');
    } catch (err) { tgl.classList.toggle('on', !on); showSvcError(err); }
  };
}
function wireToggles() {
  document.querySelectorAll('#app .tgl').forEach(tgl => {
    /* BUILD 2109 H-UI1: painter-owned toggles (Smart15, DPI/
     * shortcut makeToggle, per-app/pool/chain, routing) carry
     * data-ember-wired from creation. A same-screen re-render
     * keeps the live DOM, so this sweep must never strip their
     * .on or disableWithReason over their live handler. */
    if (tgl.dataset && tgl.dataset.emberWired) return;
    // Round-1 F5 painting rule: a template-baked 'on' class must
    // NEVER survive a render. Strip first; the binding below then
    // applies the live state (key-bound toggles), the derived state
    // (custom wirings), or off+disabled (disabled-with-reason rows).
    tgl.classList.remove('on');
    const row = tgl.closest('.krow,.srow,.growhead');
    const label = row ? ((row.querySelector('.nm,.t') || {}).textContent || '') : '';
    const inEngineSection = !!(row && row.closest('.engine-section'));
    const b = toggleBinding(label.trim(), { engineSection: inEngineSection, engine: selectedWordEngine() });
    if (b && b.custom === 'lanAuth') { wireLanAuthToggle(tgl); bindSrowToggleRow(row, tgl); return; }
    if (b && b.custom === 'sessionBudget') { wireSessionBudgetToggle(tgl); bindSrowToggleRow(row, tgl); return; }
    if (b && (b.custom === 'routingRules' || b.custom === 'dnsTransport')) { wirePosterCustomToggle2102(tgl, b.custom); bindSrowToggleRow(row, tgl); return; }
    if (!b || b.disabled) {
      disableWithReason(tgl, b ? b.disabled : 'No behaviour is bound to this switch in this build.');
      return;
    }
    tgl.classList.toggle('on', !!settingGet(b.key));
    tgl.style.cursor = 'pointer';
    tgl.onclick = async e => {
      if (e && e.stopPropagation) e.stopPropagation();
      /* BUILD 2062 FIX (MATRIX-5): the new state is read from the
       * SETTING, not from this element's own class — two toggles
       * share the killSwitch key (Connection + Privacy cards), and
       * reading the clicked element left the twin stale (one on,
       * one off, until a re-render). After persisting, every toggle
       * bound to the same key is repainted from the setting, so
       * both always show the same state. */
      const on = !settingGet(b.key);
      /* BUILD 2102 (security): LAN sharing without a vault password
       * was an unauthenticated SOCKS on the network. Refuse to turn
       * it on until LAN auth is set (Settings > Advanced). */
      if (b.key === 'lanSharing' && on) {
        const hasPass2102 = await secretsHas('lanAuthPass').catch(() => false);
        if (!settingGet('lanAuthUser') || !hasPass2102) {
          showSvcError(new Error('Allow LAN connections needs a username and password first — set them in Settings (Require username and password), then turn LAN on. Nothing was shared.'));
          return;
        }
      }
      /* BUILD 2097 (owner: buttons feel dead): paint the
       * flip in the click frame, persist behind it; a
       * failed persist repaints the old state. */
      syncTogglesForKey(b.key, on);
      try { await persistSetting(b.key, on); }
      catch (e) { syncTogglesForKey(b.key, !on); showSvcError(e); return; } /* BUILD 2109 M-UI2 toast+repaint, no silent throw */
      // BUILD 2055 (WS3): the kill-switch toggle takes effect at
      // flip time, not just at the next connect — ON arms for a
      // live covered session, OFF disarms (user intent).
      if (b.key === 'killSwitch') await killSwitchOnToggleFlip(on);
    };
    bindSrowToggleRow(row, tgl);
  });
}
/* BUILD 2062 FIX (MATRIX-5): repaint every .tgl bound to one settings
 * key from the setting value — the single source of truth for twin
 * toggles (killSwitch in the Connection + Privacy cards). */
function syncTogglesForKey(key, value) {
  document.querySelectorAll('#app .tgl').forEach(other => {
    const r = other.closest('.krow,.srow,.growhead');
    const label = r ? ((r.querySelector('.nm,.t') || {}).textContent || '') : '';
    const inEngineSection = !!(r && r.closest('.engine-section'));
    let b;
    try { b = toggleBinding(label.trim(), { engineSection: inEngineSection, engine: selectedWordEngine() }); } catch { return; }
    if (b && b.key === key) other.classList.toggle('on', !!value);
  });
}

/* ---------- chip buttons on engine pages ---------- */
async function pingProfileInto(p, el) {
  if (!p) { showSvcError(new Error('No profile selected to ping.')); return; }
  /* BUILD 2064 (M-1): no single server to TCP-ping — named,
   * never a ping to an empty host or a misleading number. */
  if (!p.address || !p.port) {
    showSvcError(new Error('"' + p.name + '" has no single server address to TCP-ping — use the subscription Ping for a through-tunnel measurement.'));
    return;
  }
  const old = el.textContent;
  el.textContent = 'Pinging…';
  const r = await apiPost('/api/net/tcp-ping', { host: p.address, port: p.port, timeoutMs: 3000 }).catch(e => ({ ok: false, error: String(e.message || e) }));
  el.textContent = r.ok ? 'Ping · ' + r.ms + ' ms' : 'Ping · failed';
  try { const sm = smart2105(); if (sm && sm.recordPing) sm.recordPing(p, r.ok ? r.ms : null, !!r.ok); } catch {}
  if (r.ok) { p.ping = r.ms; await persistProfiles(); }
  setTimeout(() => { el.textContent = old; }, 4000);
}
/* BUILD 2067 fix ADV7-3 (adversarial round-7 Medium): cycles
 * are serialized on one chain (the killSwitchCall shape) —
 * a second tap recomputes from the first tap's landed pick
 * instead of both computing the same next — and each tap
 * captures its cycle guard synchronously, before queueing,
 * so a connect/disconnect landing while it waits or while
 * its reads hold makes it settle as an honest no-op below
 * instead of switching the server under the newer session.
 * The stored chain swallows each link's outcome so one
 * refused/failed cycle never kills later taps; the tap's
 * own promise still carries its error to the row's toast. */
let lanternCycleChain = Promise.resolve();
let lanternLiveLatencyMs = null; // BUILD 2072 (U-7), reset 2073 (V-4)
/* BUILD 2074 (W-4): one repaint for every latency-bearing
 * node — cycle-switch and no-ms row-tap reset the variable
 * but left the previous server's ms in the DOM. null
 * clears lantern-latency, lantern-last-latency and the
 * speed-card latency statnum to the honest dash. */
function paintLanternLatency(ms) {
  if (typeof document === 'undefined') return; // extraction harnesses
  const set = (id, txt) => { const el = document.getElementById(id); if (el) el.textContent = txt; };
  const txt = ms == null ? '\u2014' : Math.round(ms) + ' ms';
  set('lantern-latency', txt);
  set('lantern-last-latency', txt);
  const sc = cardByHead(document, /speed/i);
  if (sc) sc.querySelectorAll('.statlbl').forEach(l => {
    if (l.textContent.trim().toLowerCase() === 'latency') {
      const n = l.parentElement && l.parentElement.querySelector('.statnum');
      if (n) n.textContent = txt;
    }
  });
}
async function cycleLanternServer(valEl) {
  const guard = CTRLS.lantern.cycleGuard();
  const run = async () => {
    const servers = await CTRLS.lantern.servers();
    const list = Array.isArray(servers) ? servers : (servers && (servers.servers || servers.data)) || [];
    if (!list.length) throw new Error('The Lantern daemon returned no servers.');
    const sel = await CTRLS.lantern.selected().catch(() => null);
    const curId = sel && (sel.id || sel.serverId);
    const idx = list.findIndex(s => (s.id || s.serverId) === curId);
    const next = list[(idx + 1) % list.length];
    /* ADV7-3 guard at issue: recheck gen+word in the same
     * synchronous block that issues the tracked POST (no
     * await between), so the computation above can never
     * land under a session that started, finished
     * starting, or was adopted after the tap. A stale tap
     * issues nothing and paints nothing — the row keeps
     * showing the session's real server. */
    if (CTRLS.lantern.cycleGuardStale(guard)) {
      const e = new Error('Lantern server selection unchanged — Lantern connected, disconnected, or changed state while the server list was loading. Tap again to cycle from the current state.');
      e.cancelled = true;
      throw e;
    }
    /* BUILD 2067 fix ADV2-2 (adversarial round-2 Medium): the
     * cycle pick is a mutating daemon POST and must be
     * settlement-tracked like the connect-path pick — issued
     * directly it landed under a newer session and switched
     * its server. selectServer registers it, so a reconnect
     * gates on its settlement. Cycling while connected
     * keeps working (ADV7-3 guard above is about the stale
     * computation, not the Connected word). */
    await CTRLS.lantern.selectServer(next.id || next.serverId);
    lanternLiveLatencyMs = null; // BUILD 2073 (V-4): switch resets
    paintLanternLatency(null); // BUILD 2074 (W-4): repaint/clear DOM
    if (valEl) valEl.innerHTML = esc(next.name || next.id || 'Selected') + ' <span class="chev">›</span>';
  };
  const p = lanternCycleChain.then(run, run);
  lanternCycleChain = p.then(() => {}, () => {});
  return p;
}
function wireChipbtns() {
  document.querySelectorAll('#app .chipbtn').forEach(btn => {
    if (btn.dataset.action) return; // update handled elsewhere
    /* BUILD 2054 (F1): a chip its painter already bound carries
     * data-ember-wired — the sweep must NEVER claim it. The
     * pre-2054 sweep re-ran from the 2 s Mozilla status poll
     * and its Mozilla catch-all stubbed the locations panel's
     * Ping chip (and the sign-in Verify chip) within one tick
     * of their paint: live for ≤2 s, then dead with a "not
     * wired" tooltip, and zero ping calls ever reached the
     * core (the owner's 2053 session). Painter-owned chips are
     * skipped here, unconditionally. */
    if (btn.dataset.emberWired) return;
    /* BUILD 2071 (T-1): data-act / .tbtn chips are painter-bound
     * by wireV2rayList after this sweep (Add subscription / Add
     * config / Import file) — claiming them here stamped the
     * dead affordance the rebind never cleared. Skip them; the
     * rebind also enableBound()s, so either order is safe. */
    /* BUILD 2072 (N3): skip only the painter-bound shapes
     * (known data-act addsub/filter; .tbtn on the V2Ray
     * page wireV2rayList owns). An unknown data-act chip or
     * a .tbtn elsewhere falls through to label matching /
     * disableWithReason — unbound never presents live. */
    if (btn.dataset.act === 'addsub' || btn.dataset.act === 'filter' ||
        (currentScreen === 'v2ray' && btn.classList &&
         btn.classList.contains && btn.classList.contains('tbtn'))) return;
    const label = btn.textContent.trim();
    const go = fn => { enableBound(btn); btn.onclick = () => { Promise.resolve().then(fn).catch(e => showSvcError(e)); }; };
    if (currentScreen === 'v2ray' && /^(connect|disconnect)$/i.test(label)) {
      go(() => toggleConnect('v2ray'));
    } else if (currentScreen === 'v2ray' && /all configs/i.test(label)) {
      /* BUILD 2069: one page — the chip scrolls the single list
       * to the selected config's row (or to the list top when
       * nothing is selected / the row is filtered out). */
      go(() => {
        const row = document.querySelector('#v2ray-subs .krow.sel, #v2ray-subs .srvrow.sel');
        if (row && row.scrollIntoView) row.scrollIntoView({ block: 'center' });
        else { const m = document.getElementById('v2ray-subs'); if (m) m.scrollTop = 0; }
      });
    } else if (currentScreen === 'v2ray' && /^ping$/i.test(label)) {
      go(() => pingProfileInto(selectedProfileFor('v2ray'), btn));
    } else if (currentScreen === 'mozilla' && /prepare/i.test(label)) {
      go(async () => { await mozillaAction(mozillaPrepare)(); render(); });
    } else if (currentScreen === 'mozilla' && /sign in/i.test(label)) {
      go(mozillaAction(mozillaSignIn));
    } else if (currentScreen === 'mozilla' && /sign out/i.test(label)) {
      go(mozillaAction(mozillaSignOut));
    } else if (currentScreen === 'mozilla') {
      /* BUILD 2054 (F1): NO catch-all disable on the Mozilla
       * page. Every Mozilla chip is either label-matched above
       * or painter-bound (data-ember-wired, skipped at the top);
       * an unmatched chip is left exactly as its painter left
       * it — the pre-2054 catch-all is what killed the locations Ping chip. */
    } else if (currentScreen === 'lantern') {
      disableWithReason(btn, 'Private servers are not in the host Lantern API allow-list yet.');
    } else {
      disableWithReason(btn, 'No action is bound to this button in this build.');
    }
  });
}

/* ---------- chevron rows (.krow .val) on engine pages ---------- */
function wireKrows() {
  if (currentScreen === 'settings' || currentScreen === 'account' || currentScreen === 'logs') return;
  document.querySelectorAll('#app .krow').forEach(row => {
    /* BUILD 2054 (F1): the Mozilla locations panel's rows are
     * painter-bound (row click = pick, per-row Ping chip) —
     * the generic row wiring must never claim or stub them. */
    if (row.closest && row.closest('#mozilla-locations')) return;
    const nm = ((row.querySelector('.nm') || {}).textContent || '').trim();
    const val = row.querySelector('.val');
    if (!val || val.querySelector('.tgl')) return; // toggle rows handled by wireToggles
    if (val.dataset && val.dataset.emberWired) return; // painter-owned value
    const go = fn => { val.style.cursor = 'pointer'; row.style.cursor = 'pointer'; row.onclick = () => { Promise.resolve().then(fn).catch(e => showSvcError(e)); }; };
    // BUILD 2044 (owner acceptance bar): a row whose value is
    // pure INFORMATION (a bundled core, a config-owned DNS) is
    // not a control — strip the chevron affordance and present
    // the value as plain text rather than a dimmed pseudo-button.
    const info = () => { const c = val.querySelector('.chev'); if (c) c.remove(); val.style.cursor = 'default'; row.style.cursor = 'default'; };
    if (currentScreen === 'lantern' && /server selection/i.test(nm)) go(() => cycleLanternServer(val));
    else if (currentScreen === 'v2ray' && /subscriptions/i.test(nm)) go(() => {
      const m = document.getElementById('v2ray-subs'); if (m) m.scrollTop = 0;
    });
    else if (currentScreen === 'v2ray' && /(routing|dns)/i.test(nm)) go(() => { location.hash = '#/settings'; });
    else if (/core/i.test(nm)) info();
    else if (currentScreen === 'mozilla' && /guardian pass/i.test(nm)) {
      // Live Guardian status from the core dashboard API (task 1).
      val.textContent = 'Check ›';
      go(async () => {
        val.textContent = 'Checking…';
        try {
          const st = await CTRLS.mozilla.guardianStatus();
          val.textContent = guardianStatusText(st) + ' ›';
        } catch (e) { val.textContent = 'Retry ›'; paintMozillaError(e); showSvcError(e); }
      });
    }
    else if (currentScreen === 'mozilla' && /sign-in/i.test(nm)) {
      go(mozillaAction(mozillaSignIn));
    }
    else if (currentScreen === 'mozilla') {
      /* BUILD 2054 (F1): no catch-all disable on the Mozilla
       * page (see wireChipbtns) — an unmatched Mozilla row is
       * left as painted; the pre-2054 stub here was the krow
       * half of the dead-control mechanism. */
    }
    else if (currentScreen === 'v2ray') info();
    else disableWithReason(val, 'Nothing to configure here in this build.');
  });
}

/* ---------- window controls (frameless titlebar, task 2) ---------- */
let winMaxGlyph = null;
function setMaxGlyph(maxed) {
  const b = document.getElementById('win-max');
  if (!b) return;
  if (winMaxGlyph === null) winMaxGlyph = b.innerHTML;
  b.innerHTML = maxed
    ? '<svg width="11" height="11" viewBox="0 0 11 11" fill="none" stroke="currentColor" stroke-width="1.2"><rect x="3" y="1.5" width="6.5" height="6.5"/><path d="M8 3.5v6H1.5v-6"/></svg>'
    : winMaxGlyph;
  b.title = maxed ? 'Restore' : 'Maximize';
}
function wireWindowControls() {
  const min = document.getElementById('win-min');
  const max = document.getElementById('win-max');
  const close = document.getElementById('win-close');
  if (min) min.onclick = () => { apiPost('/api/window/minimize', {}).catch(() => {}); };
  if (close) close.onclick = () => { apiPost('/api/window/close', {}).catch(() => {}); };
  if (max) max.onclick = () => {
    // FIX-ADV L5: the glyph is written ONLY by the
    // 'win:maximized' push (see boot's subscribePush wiring)
    // — the toggle's result must not also write it: two
    // writers race, and a stale result landing after the
    // event paints the wrong glyph.
    apiPost('/api/window/maximize-toggle', {}).catch(() => {});
  };
}

/* ---------- settings helpers ---------- */
function cardTitleOf(el) {
  const c = el.classList && el.classList.contains('setcard') ? el : (el.closest ? el.closest('.setcard') : null);
  if (!c) return '';
  const hd = c.querySelector('.hd .micro-o');
  return hd ? hd.textContent.trim() : '';
}
function rowLabelOf(row) { return ((row.querySelector('.t') || {}).textContent || '').trim(); }
function findCard(title) {
  return [...document.querySelectorAll('#app .setcard')].find(c => cardTitleOf(c) === title) || null;
}
let pendingCardScroll = null;
function scrollToCard(title) {
  const card = [...document.querySelectorAll('#app .setcard')]
    .find(c => cardTitleOf(c).toLowerCase() === String(title).toLowerCase());
  if (!card) return;
  card.scrollIntoView({ block: 'start' });
  /* BUILD 2108: nested scrollers + async paints overshoot the
   * jump (card landed above the viewport); settle it under the
   * nav on the next frame. Navigation only. */
  setTimeout(() => {
    const live = [...document.querySelectorAll('#app .setcard')]
      .find(c => cardTitleOf(c).toLowerCase() === String(title).toLowerCase());
    if (!live) return;
    const top = live.getBoundingClientRect().top;
    if (top < 130 || top > window.innerHeight - 160) live.scrollIntoView({ block: 'center' });
  }, 400);
}
function gotoSettingsCard(title) {
  pendingCardScroll = title;
  if (currentScreen === 'settings') { pendingCardScroll = null; scrollToCard(title); }
  else location.hash = '#/settings';
}
/* Replace a static .fieldbox div with a real input bound by label. */
function bindFieldbox(fb, get, set) {
  const input = document.createElement('input');
  input.className = 'fieldbox ember-input';
  input.value = get();
  input.spellcheck = false;
  fb.replaceWith(input);
  input.onchange = async () => { await set(input.value.trim()); };
  return input;
}
function fieldboxInput(labelRe) {
  return [...document.querySelectorAll('#app input.fieldbox')]
    .find(i => { const r = i.closest('.srow'); return r && labelRe.test(rowLabelOf(r)); }) || null;
}
/* Turn a .val span into a live toggle bound to a settings key.
 * Used where UI-T shipped a chevron row for what is really a switch
 * (DPI Lab enable). Re-renders after the flip so
 * dependent rows refresh their live/disabled state. */
function makeToggle(valEl, key) {
  const t = document.createElement('span');
  t.className = 'tgl' + (settingGet(key) ? ' on' : '');
  t.dataset.emberWired = '1'; /* BUILD 2109 H-UI1 */
  t.style.cursor = 'pointer';
  // FIX-ROUND3: capture the settings row BEFORE replaceWith
  // detaches valEl, then give the whole row the toggle's behaviour
  // (covers the launcher-shortcuts, quarantine
  // and DPI-Lab-enable rows). The row handler delegates to
  // t.onclick at click time, so a later wrap of t.onclick (the
  // launcher row's applyShortcut follow-up) is honoured.
  const srow = valEl.closest ? valEl.closest('.srow') : null;
  valEl.replaceWith(t);
  t.onclick = async e => {
    if (e && e.stopPropagation) e.stopPropagation();
    const on = !settingGet(key);
    t.classList.toggle('on', on);
    try { await persistSetting(key, on); }
    catch (err) { t.classList.toggle('on', !on); showSvcError(err); return; }
    render();
  };
  bindSrowToggleRow(srow, t);
  return t;
}

/* ---------- per-engine Settings section (task 4) ----------
 * The .engine-section card's rows follow store.selectedEngine.
 * Every row is either bound to a real consumer (the same bindings
 * the engine pages use) or disabled-with-reason. No fiction. */
const ENGINE_SECTION_ROWS = {
  /* BUILD 2063 (H-4): the five formerly-dead toggles are wired
   * to buildXrayConfig (xrayConnectOpts) and return as live
   * rows; route-only + HTTP inbound join them (PattNG lows).
   * The dead Tunnel-bridge val stays removed (no consumer). */
  v2ray: [
    { t: 'Sniffing', d: 'Sniff the destination of each connection', type: 'tgl' },
    { t: 'UDP relay', d: 'Relay UDP through the selected server', type: 'tgl' },
    { t: 'Sniff HTTP', d: 'Sniff HTTP host headers', type: 'tgl' },
    { t: 'Sniff TLS', d: 'Sniff TLS SNI', type: 'tgl' },
    { t: 'Sniff QUIC', d: 'Sniff QUIC — off by default', type: 'tgl' },
    { t: 'Sniff route-only', d: 'Sniff for routing only, never rewrite the destination', type: 'tgl' },
    { t: 'Block QUIC', d: 'Block all UDP/443 so apps fall back to TCP', type: 'tgl' },
    { t: 'HTTP inbound', d: 'Also listen for HTTP proxy clients on the HTTP port (Advanced)', type: 'tgl' },
  ],
  mozilla: [
    { t: 'Core', d: 'Bundled Mozilla core (firefox-vpn-core)', type: 'val', val: 'Bundled', act: 'info' },
    { t: 'Guardian pass', d: 'Guardian pass status from the running core (dashboard API)', type: 'val', val: 'Check ›', act: 'guardianStatus' },
    { t: 'Prepare / pass refresh', d: 'Fetch a fresh Guardian pass before it expires (core dashboard API)', type: 'val', val: 'Prepare ›', act: 'mozillaPrepare' },
    { t: 'Sign-in & account', d: 'Sign in on Mozilla\u2019s own page; the app verifies it and loads locations in-app (no dashboard)', type: 'val', val: 'Sign in ›', act: 'mozillaSignIn' },
    { t: 'Core web dashboard', d: 'Diagnostics only \u2014 the core\u2019s own web panel; sign-in and locations live in the app', type: 'val', val: 'Open \u203a', act: 'mozillaDashboard' },
  ],
  /* BUILD 2062 (appearance/H-4, M-1): Lantern's Smart routing toggle
   * and Private-servers val were both dead (no host allow-list).
   * Removed; Server selection is the only live row. */
  lantern: [
    { t: 'Server selection', d: 'Which Lantern server carries the session — cycles the daemon list', type: 'val', val: 'Cycle ›', act: 'lanternServer' },
  ],
};
function buildEngineSection() {
  const sec = document.querySelector('#app .engine-section');
  if (!sec) return;
  const eng = selectedWordEngine();
  const sub = document.querySelector('#app .hero .sub b');
  if (sub) sub.textContent = ENGINE_LABEL[eng] || eng;
  const rows = ENGINE_SECTION_ROWS[eng];
  if (!rows) return;
  sec.innerHTML = '<div class="hd"><span class="micro-o">Engine section · ' + esc(ENGINE_LABEL[eng] || eng) + '</span></div>' +
    rows.map(r => '<div class="srow"><div><div class="t">' + esc(r.t) + '</div><div class="d">' + esc(r.d) + '</div></div>' +
      (r.type === 'tgl'
        ? '<span class="tgl"></span>'
        : '<span class="val" data-act="' + esc(r.act || '') + '"' + (r.reason ? ' data-reason="' + esc(r.reason) + '"' : '') + '>' + esc(r.val || '›') + '</span>') +
      '</div>').join('');
}
/* Mozilla Guardian helpers (UI-S-B2 task 1): status + prepare go
 * through controllers.mozilla → the core dashboard API. Every
 * failure state is shown honestly: core not running, the 401
 * dashboard-login caveat, or the API's own error text. */
function guardianStatusText(st) {
  if (!st) return 'No status from the core.';
  const parts = [];
  if (st.pass_expires_at) parts.push('pass expires ' + new Date(st.pass_expires_at * 1000).toLocaleString());
  else parts.push('no stored pass');
  const acct = st.active_account && (st.active_account.email || st.active_account.name);
  if (acct) parts.push('account ' + acct);
  const phase = st.state && (st.state.phase || st.state.code);
  if (phase) parts.push('proxy ' + phase);
  const pass = st.proxy && st.proxy.pass;
  if (pass && typeof pass === 'object') {
    const usage = pass.usage || pass.requests || pass.count;
    if (usage !== undefined) parts.push('Guardian usage ' + usage);
  }
  return parts.join(' · ');
}
async function refreshGuardianRow(val, row) {
  const dEl = row ? row.querySelector('.d') : null;
  try {
    const st = await CTRLS.mozilla.guardianStatus();
    if (dEl) dEl.textContent = guardianStatusText(st);
    if (val) val.textContent = 'Refresh ›';
    return st;
  } catch (e) {
    if (dEl) dEl.textContent = e.message;
    if (val) val.textContent = 'Retry ›';
    return null;
  }
}
/* Mozilla sign-in (BUILD 2048E — owner spec 2026-11-30): the
 * core's dashboard web panel is NOT the sign-in surface. The
 * flow is the first Windows app's (the old Flutter host): the
 * app asks the core for a sign-in link (POST /api/signin
 * {browser:true} — the FxA authorize URL on Mozilla's OWN site),
 * opens it in the system browser, and the APP verifies the
 * sign-in itself by polling GET /api/signin/{id} at the old
 * host's 1 s cadence until the core reports it done; then the
 * server list loads in-app (paintMozillaLocations). A system
 * browser cannot hand the OAuth code back on its own, so when
 * Mozilla's page finishes, the user pastes its final address
 * into the verify box the flow paints on this page; the app
 * parses it (parseMozillaSignInRedirect — the old host's
 * WebView intercept, by hand) and answers the core through
 * POST /api/signin/{id}/browser. Failures paint the core's own
 * words (paintMozillaError), never a generic panel error.
 * The dashboard session link survives ONLY as mozillaDashboard
 * Link below — the diagnostics affordance the old host also
 * exposed as its Settings "Web dashboard" row. */
/* BUILD 2047 (item 10): Mozilla failures must be visible ON
 * the Mozilla page, not only in the transient service bar — the
 * core's own error text is painted verbatim into the account
 * card (created on demand; render() rebuilds the page, so a
 * later successful paint replaces it). mozillaAction wraps an
 * action so any failure is painted AND rethrown (the caller's
 * existing showSvcError path still runs). */
function paintMozillaError(err) {
  const card = cardByHead(document, /account/i);
  if (!card) return;
  let el = card.querySelector('.mozilla-error');
  if (!el) {
    el = document.createElement('div');
    el.className = 'line mozilla-error';
    card.appendChild(el);
  }
  el.textContent = 'Mozilla core error: ' + (err && err.message ? err.message : String(err));
}
function mozillaAction(fn) {
  return async () => {
    try { return await fn(); }
    catch (e) { paintMozillaError(e); throw e; }
  };
}
/* BUILD 2048J (H3): the page's sign-in is single-flight — a
 * second tap joins the in-flight flow instead of starting a
 * second core session. The session id is NOT kept here at all:
 * it is per-flow controller state (CTRLS.mozilla.activeSignInId()),
 * so the paste hand-back below can only ever answer the live
 * flow's own session, never a settled or foreign one. */
let mozillaSignInFlight = null;
async function mozillaSignIn() {
  if (mozillaSignInFlight) return mozillaSignInFlight;
  /* BUILD 2066 FB (M-1): a sign-in must not race the account
   * delete either — refuse honestly until sign-out settles. */
  if (mozillaSigningOut) {
    throw new Error('Sign-out is still in progress — wait for it to finish, then sign in.');
  }
  const p = (async () => {
    const st = await CTRLS.mozilla.mozillaSignInFlow({
      /* BUILD 2060: the adapter opens its own app-controlled
       * sign-in view (main intercepts the success navigation
       * and the flow hands code+state to the core) — no view or
       * browser options are passed any more; the adapter owns
       * the view, and there is no external-browser fallback.
       * The paste hand-back painted by paintMozillaSignInVerify
       * is the only other way in. */
      // Intermediate need_* steps are answered in-app: the core's
      // own message is the prompt; the typed value goes back via
      // POST /api/signin/{id} {value}. BUILD 2048J (H4): a
      // need_captcha step carries the core's captcha image
      // (state.captcha, a data-URL) INTO the prompt — the image
      // is rendered in the dialog itself. A dismissed prompt
      // returns null, which the flow treats as a cancel.
      answerPrompt: async s => {
        const label = (s && (s.message || s.error)) || 'Mozilla asks for a code to continue the sign-in:';
        const v = await emberPrompt(label + (s && s.step === 'need_captcha' ? ' (CAPTCHA — type the characters in the image shown in this prompt.)' : ''), '', undefined, (s && s.captcha) || undefined, { kind: 'signin' });
        return v == null ? null : String(v).trim();
      },
      onState: s => {
        if (s && s.step === 'need_browser') paintMozillaSignInVerify();
      },
    });
    showSvcNote('Mozilla sign-in verified in the app' +
      (st && st.email ? ' — account ' + st.email : '') + '.');
    /* BUILD 2066 GA (L-2R bound): the account context just
     * changed — a stale-handler intent recorded against the
     * pre-sign-in panel (choice/Test/Stop) must not carry into
     * the new account's paints; the post-sign-in load paints
     * and auto-measures on its own (arman _load). */
    mozillaPendingIntent = null;
    await paintMozillaAccount();
    await paintMozillaLocations();
    return st;
  })();
  mozillaSignInFlight = p;
  try { return await p; }
  finally {
    /* BUILD 2048 G5 (N3): the flow has settled — an answer
     * prompt it opened must not outlive it. */
    dismissEmberDialog();
    if (mozillaSignInFlight === p) { mozillaSignInFlight = null; }
  }
}
/* The verify box (BUILD 2048E): while a sign-in waits at
 * need_browser, Mozilla's own page is open in the system
 * browser and the app is polling the core. A system browser
 * cannot hand the OAuth code back by itself, so when Mozilla's
 * page finishes, its final address (…/oauth/success/…?code=…)
 * is pasted here; the app parses it with
 * parseMozillaSignInRedirect and answers the core through
 * CTRLS.mozilla.signInAnswerBrowser (POST /api/signin/{id}/
 * browser) — the old host's WebView intercept, by hand. The
 * running poll then observes the core's verdict. */
function paintMozillaSignInVerify() {
  const card = cardByHead(document, /account/i);
  if (!card || card.querySelector('.mozilla-verify')) return;
  const box = document.createElement('div');
  box.className = 'line mozilla-verify';
  box.innerHTML = 'Sign in on Mozilla\u2019s page in your browser — this app is checking with the core until it verifies. ' +
    'If Mozilla\u2019s page finishes at an address starting with accounts.firefox.com/oauth/success, paste that address here: ' +
    '<input class="mozilla-verify-input" type="text" placeholder="https://accounts.firefox.com/oauth/success/\u2026" style="width:100%">' +
    '<span class="chipbtn o mozilla-verify-btn" data-ember-wired="1">Verify</span>';
  card.appendChild(box);
  const btn = box.querySelector('.mozilla-verify-btn');
  const input = box.querySelector('.mozilla-verify-input');
  /* BUILD 2060 (D-I6): the box is NEVER disabled during a
   * view flow. The old guards existed to stop a paste
   * cross-answering a DIFFERENT session; the new flow holds
   * exactly ONE pending promise, so a paste can only answer
   * the current flow's own session. */
  if (btn) btn.onclick = async () => {
    try {
      const parsed = window.EmberControllers.parseMozillaSignInRedirect(input && input.value);
      if (!parsed) throw new Error('That is not Mozilla\u2019s sign-in success address — finish the sign-in on Mozilla\u2019s page and paste the address it lands on.');
      const sessionId = CTRLS.mozilla.activeSignInId();
      if (!sessionId) throw new Error('No sign-in is waiting — tap Sign in first.');
      await CTRLS.mozilla.signInAnswerBrowser(sessionId, parsed);
      /* L4: the pasted address (it carries the OAuth code) is
       * cleared from the DOM after use, and the box locks. */
      if (input) { input.value = ''; input.disabled = true; }
      showSvcNote('Answer sent to the core — the app keeps polling until the core verifies the sign-in.');
    } catch (e) { paintMozillaError(e); showSvcError(e); }
  };
}
/* BUILD 2065 (Mozilla full copy — armanlife servers_page.dart
 * _load/_test/_choose, Ember face only): opening the list loads
 * locations + the chosen country, then AUTO-measures when an
 * account exists and the last measurement is missing or older
 * than 10 minutes (fresh:false — slow locations keep their last
 * figure). The Test delay button measures everything
 * (fresh:true) and becomes Stop while a run is live. Runs are
 * single-flight by run-id: a new run supersedes AND aborts the
 * old one (Moz-4 abort chain to the core ctx), late records
 * dropped.
 * Recommended (country '') and Fastest (country 'fastest') are
 * choice rows above the countries, exactly as arman; choosing
 * the already-chosen row or while a choice is saving is a no-op.
 * The ping gate is arman's: an account must exist. There is NO
 * forced bootstrap prepare before ping (that was the 2064 PC
 * failure: list, no ping, then a bootstrap error) — the core's
 * offPass acquires the Guardian pass itself. Moz-2: the AUTO
 * test never prepares (page open must not start a donor); a
 * MANUAL test still runs the NON-forced prepareIfNeeded first
 * so a configured donor prepares through the frozen bootstrap
 * handoff, single-flight-joined with any connect prepare. */
let mozillaPingInFlight = false;
function emberScroller2109() {
  /* BUILD 2109 M-LAY4: the real Poster scroller is .poster-scroll;
   * .scroll/.content are legacy shapes. One resolver, used by
   * capture/restore and async paints, so scroll state is read
   * from and written to the same element (banner excluded). */
  return document.querySelector('#app .poster-scroll, #app .scroll, #app .content');
}

let mozillaPingRunId = 0;
let mozillaPingAbort = null; // Moz-4: Stop aborts the live stream
let mozillaChosenCountry = null; // Moz-3: null = unknown, '' = Recommended
let mozillaChooseBusy = null;
const MOZILLA_PING_STALE_MS = 10 * 60 * 1000; // arman _pingStale
/* BUILD 2066 (A-M2): every paintMozillaLocations call is a new
 * closure over the SAME panel element, so a repaint (empty list,
 * fetch error, sign-out, header Refresh) must supersede an
 * in-flight ping from the previous closure — otherwise its late
 * streamed records and its finally resurrect old clickable rows
 * over the empty/error/signed-out state and the painted state
 * lies about the core. The paint generation is the epoch guard:
 * each paint bumps it and captures it; paintRows, streamed
 * records, the run's catch/finally and stale panel handlers all
 * check it, so only the newest paint may touch the panel. */
let mozillaLocationsPaintGen = 0;
function supersedeMozillaPing() {
  mozillaPingRunId++;
  if (mozillaPingAbort) { try { mozillaPingAbort.abort(); } catch {} mozillaPingAbort = null; }
  mozillaPingInFlight = false;
}
/* BUILD 2066 FB (adversarial M-1/L-2/L-3): sign-out is a
 * guarded window, not just a ping supersede. While the account
 * delete round-trip runs, the paint epoch is bumped (old closure
 * stale), the panel is visibly disabled, every panel handler and
 * any new paint refuse, a second sign-out joins the flight, and
 * an already-issued choose save is awaited BEFORE the delete so
 * setLocation can never race it. A stale handler during a repaint
 * fetch records its intent against the in-flight paint generation
 * instead of plain-repainting: Test keeps freshTest, a row tap
 * keeps its choice, per-row Ping keeps its code, and Stop records
 * a stop the in-flight paint honours at its ping decision — a
 * stale Stop must never resurrect an auto-ping. The newest ready
 * paint's paintRows is registered so a choose save landing after
 * a repaint can refresh the ● marker in place without superseding
 * (downgrading) a newer fresh ping; the chosen-write generation
 * stops a settings read that started before the save from
 * overwriting the saved country when it lands after it. */
let mozillaSigningOut = false;
let mozillaSignOutFlight = null;
let mozillaChooseFlight = null;
/* BUILD 2066 GA (M-1R): first-started-wins ordering between
 * sign-out and the account-creating/using flows. Sign-out
 * REFUSES while a sign-in, a Guardian-pass prepare, or a
 * connect is in flight (awaiting a sign-in could hang on the
 * browser indefinitely, and a sign-in completing after the
 * delete would recreate the removed account); symmetrically,
 * sign-in/prepare/connect refuse to START during the delete
 * (fb guards + toggleConnect's Mozilla branch). Every
 * prepareIfNeeded call in this file goes through the tracked
 * wrapper so sign-out can see it; registration and the
 * sign-out flag set are both synchronous in their tick, so
 * the check-then-start ordering cannot interleave. */
let mozillaPrepareFlights = new Set();
let mozillaConnectFlight = null;
/* REPAIR 2094 final6 M-2: prepare-window guard holds are
 * reference-counted. A force caller joining a gated manual
 * ping's flight used to evaluate gated=false (donor busy),
 * so when the ping settled and released the guard, the
 * controller's force re-run spawned the donor unguarded.
 * Every gated caller now holds the guard for its whole
 * tracked call — join + force re-run included — and only
 * the last hold releases it. */
let mozillaPrepareGuardHolds = 0;
function mozillaPrepareTracked(opts) {
  if (mozillaSigningOut) {
    throw new Error('Sign-out is still in progress — wait for it to finish, then prepare.');
  }
  /* Token registered BEFORE the prepare is invoked: its
   * synchronous prefix must never observe an empty flight set
   * (a reentrant sign-out from a synchronous paint/handler in
   * that prefix would otherwise pass the refusal check). */
  const token = {};
  mozillaPrepareFlights.add(token);
  /* REPAIR 2094 final5 M-1: Prepare now / manual ping reach
   * the bootstrap donor (a real V2Ray core/TUN) outside the
   * connect funnel, so they never passed the kill-switch
   * gate — with the switch On, other apps' traffic/DNS went
   * direct for the whole donor window, and an arm failure
   * left the donor up unprotected. Callers outside the
   * funnel pass killSwitchGate:true: the pending guard
   * (mozilla set, donor programs permitted) lands BEFORE
   * prepareIfNeeded can spawn anything, arm failure refuses
   * the prepare, and the guard releases when the prepare
   * settles (never over a busy/armed session). The connect
   * funnel already gated before its prepare and holds the
   * guard into the session, so it does not pass the flag. */
  const gate = !!(opts && opts.killSwitchGate);
  const prepareOpts = gate
    ? Object.assign({}, opts, { killSwitchGate: undefined }) : opts;
  const p = (async () => {
    /* A live/in-flight covered session already holds its
     * guard (and the donor then borrows it) — arming pending
     * over its full ruleset would cut its interface permit
     * and strand the pending phase. Gate only the bare
     * prepare window. final6 M-2: the hold is taken BEFORE
     * the gate decision and counted even when this caller
     * does not arm (a joining force caller) — the guard
     * then cannot be released by an earlier caller settling
     * while this caller's prepare (or its force re-run) is
     * still to spawn the donor. */
    if (gate) mozillaPrepareGuardHolds++;
    try {
      const gated = gate && !killSwitchAnyCoveredBusy() &&
        !KILLSWITCH_ENGINES.some(e => killSwitchPhase[e] === 'armed');
      if (gated) await killSwitchGateConnect('mozilla');
      return await CTRLS.mozilla.prepareIfNeeded(prepareOpts);
    } finally {
      if (gate) {
        mozillaPrepareGuardHolds--;
        if (mozillaPrepareGuardHolds <= 0) {
          mozillaPrepareGuardHolds = 0;
          /* final7 L-2: donor-spawn helper, so a spawn-gate
           * guard released by this settle also retires its
           * ownership flag. */
          killSwitchReleaseDonorSpawnGuard('mozilla prepare/ping finished');
        }
      }
    }
  })();
  const settle = () => { mozillaPrepareFlights.delete(token); };
  p.then(settle, settle);
  return p;
}
let mozillaPendingIntent = null; // {gen, epoch, freshTest, pingCodes, chooseCountry, stop}
let mozillaLatestPaintRows = null;
let mozillaChosenWriteGen = 0;
/* BUILD 2066 HA (L-2R2): intent epoch. A carried stale-handler
 * intent is OLDER than any direct action the user takes on the
 * live panel afterwards, but the paint decision consumes it
 * after an awaited status read — a direct choose/Test/Ping/
 * Stop landing in that window used to be overwritten by the
 * older carried intent (choose DE re-applied after direct NL;
 * a direct Stop resurrected into the carried freshTest). Every
 * direct live-panel action bumps this epoch; an intent is
 * stamped with the epoch at recording and is honoured only
 * while the epoch is unchanged. Stale-handler recording itself
 * never bumps (it IS the intent), decision-started runs never
 * bump (they apply the intent/auto decision), and a header
 * freshTest repaint never bumps (GA lock: a carried stop is
 * newer intent than the measurement that repaint was started
 * for). */
let mozillaIntentEpoch = 0;
function mozillaIntentForCurrentPaint() {
  if (!mozillaPendingIntent || mozillaPendingIntent.gen !== mozillaLocationsPaintGen ||
      mozillaPendingIntent.epoch !== mozillaIntentEpoch) {
    mozillaPendingIntent = {
      gen: mozillaLocationsPaintGen, epoch: mozillaIntentEpoch, freshTest: false,
      pingCodes: null, chooseCountry: undefined, stop: false,
    };
  }
  return mozillaPendingIntent;
}
function takeMozillaIntent(paintGen) {
  if (!mozillaPendingIntent || mozillaPendingIntent.gen !== paintGen) return null;
  const intent = mozillaPendingIntent;
  mozillaPendingIntent = null;
  /* L-2R2: a direct action after this intent was recorded
   * superseded it — drop it whole, never apply the older
   * choice/measurement/stop over the newer direct one. */
  if (intent.epoch !== mozillaIntentEpoch) return null;
  return intent;
}
function setMozillaPanelSigningOut(panel, disabled) {
  if (!panel) return;
  if (panel.classList) panel.classList.toggle('dis', !!disabled);
  if (typeof panel.setAttribute === 'function') {
    if (disabled) panel.setAttribute('aria-disabled', 'true');
    else if (typeof panel.removeAttribute === 'function') panel.removeAttribute('aria-disabled');
  }
  if (panel.style) panel.style.pointerEvents = disabled ? 'none' : '';
}
/* BUILD 2109 M-UI4: coalesce concurrent location paints.
 * Render + status poll + header refresh could each start a
 * paint (and its core fetch) over the same panel; plain
 * repaints now join the in-flight one, and a freshTest/intent
 * arriving mid-flight queues exactly one follow-up instead of
 * racing a second fetch. */
let mozillaPaintInFlight2109 = null, mozillaPaintQueued2109 = null;
function paintMozillaLocations(opts) {
  const wantsFresh2109 = !!(opts && (opts.freshTest || opts.intent));
  if (mozillaPaintInFlight2109) {
    if (wantsFresh2109) mozillaPaintQueued2109 = opts;
    return mozillaPaintInFlight2109;
  }
  mozillaPaintInFlight2109 = (async () => {
    try { return await paintMozillaLocationsNow2109(opts); }
    finally {
      mozillaPaintInFlight2109 = null;
      if (mozillaPaintQueued2109) { const q = mozillaPaintQueued2109; mozillaPaintQueued2109 = null;
        paintMozillaLocations(q).catch(() => {}); }
    }
  })();
  return mozillaPaintInFlight2109;
}
async function paintMozillaLocationsNow2109(opts) {
  /* BUILD 2066 FB (M-1): no paint (header Refresh, render,
   * status poll) may fetch/start a ping over the panel while
   * the account delete is in flight; sign-out's own repaint
   * runs after the flag clears. */
  if (mozillaSigningOut) return;
  if (currentScreen !== 'mozilla') return;
  const rowsHost = document.querySelector('#mozilla-servers-live') || document.querySelector('#app .rows') || document.querySelector('#app .cards');
  if (!rowsHost) return;
  /* A2-2: the template's static note ("Server list loads…")
   * must not stay above the live list contradicting it. */
  const staleNote = rowsHost.querySelector(':scope > .note');
  if (staleNote) staleNote.remove();
  let panel = document.getElementById('mozilla-locations');
  if (!panel) {
    panel = document.createElement('div');
    panel.className = 'mozilla-locations-panel';
    panel.id = 'mozilla-locations';
    rowsHost.appendChild(panel);
  }
  /* BUILD 2066 (A-M2): this paint supersedes any ping run the
   * previous paint closure started (empty/error/signed-out
   * repaints included — they start no run of their own, which
   * is exactly how late records used to resurrect old rows).
   * A header Refresh during a ping therefore aborts that run
   * and its freshTest run below replaces it. */
  const paintGen = ++mozillaLocationsPaintGen;
  supersedeMozillaPing();
  const paintCurrent = () => paintGen === mozillaLocationsPaintGen;
  /* BUILD 2066 FB (M-1/L-2/L-3): this paint is the live one —
   * clear any sign-out disable and remember the chosen-write
   * generation so a save landing during the fetch is not
   * overwritten by this paint's older settings read.
   * BUILD 2066 GA (L-2R): a pending stale-handler intent is
   * CARRIED across a superseding repaint (re-keyed to this
   * paint's gen), never dropped at paint start — a second
   * plain repaint (header refresh-status render, navigation
   * re-render) used to silently lose a preserved choice/Test
   * and resurrect an auto-ping past a stale Stop, the exact
   * L-2 harm one repaint later. The intent is still consumed
   * exactly once at this paint's decision (takeMozillaIntent),
   * its retry flag carries with it so the empty/error
   * retry-once bound holds, and sign-out still clears it. An
   * explicit retry intent this paint was started to carry is
   * MERGED with any pending intent, never wholesale-replacing
   * it: a carried stop wins over a retry's freshTest, so no
   * interleaving can resurrect a measurement past a Stop. */
  setMozillaPanelSigningOut(panel, false);
  /* BUILD 2066 HA (L-2R2): an intent a direct action has
   * superseded (epoch moved since recording) is dropped at
   * carry/merge too, and a surviving intent keeps its ORIGINAL
   * epoch — re-stamping it here would resurrect it past a
   * direct action taken before this repaint. */
  if (mozillaPendingIntent && mozillaPendingIntent.epoch !== mozillaIntentEpoch) {
    mozillaPendingIntent = null;
  }
  const retryIntent = (opts && opts.intent && opts.intent.epoch === mozillaIntentEpoch)
    ? opts.intent : null;
  mozillaPendingIntent = retryIntent
    ? {
        gen: paintGen,
        epoch: mozillaIntentEpoch,
        freshTest: !!(retryIntent.freshTest || (mozillaPendingIntent && mozillaPendingIntent.freshTest)),
        pingCodes: (mozillaPendingIntent && mozillaPendingIntent.pingCodes) || retryIntent.pingCodes || null,
        chooseCountry: mozillaPendingIntent && mozillaPendingIntent.chooseCountry !== undefined
          ? mozillaPendingIntent.chooseCountry : retryIntent.chooseCountry,
        stop: !!(retryIntent.stop || (mozillaPendingIntent && mozillaPendingIntent.stop)),
        retried: !!(retryIntent.retried || (mozillaPendingIntent && mozillaPendingIntent.retried)),
      }
    : mozillaPendingIntent
      ? { ...mozillaPendingIntent, gen: paintGen }
      : null;
  const chosenWriteGenAtStart = mozillaChosenWriteGen;
  let pingErrorText = '';
  let fetchErrorText = '';
  let summaryText = '';
  let pingedAtMs = null;
  let pending = new Set();
  let doneCount = 0;
  let totalCount = 0;
  let current = [];
  const isRec = loc => String((loc && loc.code) || '').toUpperCase() === 'REC';
  const delayText = loc => {
    const p = window.EmberControllers.mozillaLocationPing(loc);
    if (pending.has(String(loc.code || '').toUpperCase())) return 'Testing…';
    if (p.ms > 0) return p.ms + ' ms';
    if (p.error) {
      const reason = p.error.length > 90 ? p.error.slice(0, 87) + '…' : p.error;
      return 'No answer — ' + reason;
    }
    return '—';
  };
  /* BUILD 2070 (owner): Mozilla ping gets the same green/yellow/
   * red chip as V2Ray/Lantern (<=120 / 121-399 / >=400). */
  const delayHtml = loc => {
    const p = window.EmberControllers.mozillaLocationPing(loc);
    if (pending.has(String(loc.code || '').toUpperCase())) return 'Testing\u2026';
    if (p.ms > 0) return pingChipHtml(p.ms);
    return esc(delayText(loc));
  };
  const agoText = () => {
    if (summaryText) return summaryText;
    if (!pingedAtMs) return '';
    const mins = Math.max(0, Math.round((Date.now() - pingedAtMs) / 60000));
    return 'Tested ' + (mins < 1 ? 'just now' : mins + ' min ago') + '.';
  };
  const paintRows = () => {
    /* BUILD 2066 (A-M2): a superseded paint closure never
     * touches the panel again — streamed records, choose/stop
     * handlers and run finally blocks all funnel through here. */
    if (!paintCurrent()) return;
    /* Moz-4: streamed repaints rebuild innerHTML per record —
     * keep the reader's scroll position across the rebuild. */
    const scroller = emberScroller2109();
    const scrollTop = scroller ? scroller.scrollTop : null;
    const rec = current.find(isRec) || null;
    const countries = window.EmberControllers.sortMozillaLocationsByPing(current.filter(l => !isRec(l)));
    /* Moz-3: null chosen = settings unreadable — no ● anywhere,
     * never a faked Recommended. */
    const chosenKnown = mozillaChosenCountry !== null && mozillaChosenCountry !== undefined;
    const chosen = chosenKnown ? String(mozillaChosenCountry).toLowerCase() : null;
    const busyFor = country => mozillaChooseBusy !== null &&
      String(mozillaChooseBusy).toLowerCase() === String(country).toLowerCase();
    const choiceRow = (country, title, sub, loc) =>
      '<div class="krow mozilla-location-row mozilla-choice-row' + (busyFor(country) ? ' mozilla-choose-busy' : '') +
      '" data-country="' + esc(country) + '"' + (mozillaChooseBusy !== null ? ' aria-disabled="true"' : '') + '>' +
      '<div class="t"><div class="nm">' + esc(title) + (chosen !== null && chosen === country.toLowerCase() ? ' ●' : '') + '</div>' +
      '<div class="ds">' + esc(sub) + '</div></div>' +
      '<div class="val">' + (busyFor(country) ? 'Saving…' : (loc ? delayHtml(loc) : '')) + '</div></div>';
    const progress = mozillaPingInFlight
      ? '<div class="ds mozilla-ping-progress">' + (totalCount > 0 ? 'Testing delay ' + Math.min(doneCount, totalCount) + '/' + totalCount + '…' : 'Testing delay…') + '</div>'
      : (agoText() ? '<div class="ds mozilla-ping-progress">' + esc(agoText()) + '</div>' : '');
    panel.innerHTML = '<div class="mozilla-locations-head"><div class="t"><div class="nm">Mozilla Locations</div>' +
      '<div class="ds mozilla-locations-note">Loaded in the app from the Mozilla core. Tap a location to choose it; delay is measured through the core.</div></div>' +
      '<span class="chipbtn o mozilla-test-delay" data-ember-wired="1">' + (mozillaPingInFlight ? 'Stop' : 'Test delay') + '</span></div>' +
      '<div class="mozilla-ping-error"' + (pingErrorText ? '' : ' style="display:none"') + '>' + esc(pingErrorText) + '</div>' +
      (fetchErrorText ? '<div class="mozilla-ping-error">' + esc(fetchErrorText) + '</div>' : '') +
      (chosenKnown ? '' : '<div class="mozilla-ping-progress">Chosen location could not be read from the core — tap a location to set it.</div>') +
      progress +
      '<div class="mozilla-location-rows">' +
      choiceRow('', 'Recommended', 'Mozilla picks the location for you', rec) +
      choiceRow('fastest', 'Fastest', 'The lowest measured delay', null) +
      countries.map(loc =>
        '<div class="krow mozilla-location-row' + (busyFor(loc.code || '') ? ' mozilla-choose-busy' : '') +
        '" data-code="' + esc(loc.code || '') + '"' + (mozillaChooseBusy !== null ? ' aria-disabled="true"' : '') + '>' +
        '<div class="t"><div class="nm">' + esc(loc.city || loc.name || loc.code || '') + (chosen !== null && chosen === String(loc.code || '').toLowerCase() ? ' ●' : '') + '</div>' +
        '<div class="ds">' + esc(loc.name || '') + (loc.server ? ' · ' + esc(loc.server) : '') + '</div></div>' +
        '<div class="val">' + (busyFor(loc.code || '') ? 'Saving…' : delayHtml(loc)) + ' <span class="pingone mozilla-ping-one" data-ember-wired="1" data-code="' + esc(loc.code || '') + '">Ping</span></div></div>'
      ).join('') + '</div>';
    wirePanel();
    if (scroller && scrollTop !== null) scroller.scrollTop = scrollTop;
  };
  const pingGate = async auto => {
    let st = null, coreErr = null;
    try { st = await CTRLS.mozilla.guardianStatus(); } catch (e) { coreErr = e; }
    if (coreErr) {
      /* BUILD 2066 (A-M3): tagged so an AUTO run can swallow a
       * transient status failure instead of painting "core
       * unreachable" over a healthy loaded list; a manual test
       * still surfaces it verbatim. */
      const err = new Error('The Mozilla core is unreachable — ping cannot run until the core answers: ' + (coreErr.message || coreErr));
      err.mozillaCoreUnreachable = true;
      throw err;
    }
    const counts = (st && st.accounts) || {};
    if (!st || (!st.active_account && !(Number(counts.total) > 0))) {
      throw new Error('Sign in first — the Mozilla core cannot ping locations without an account (it measures through a Guardian pass).');
    }
    /* BUILD 2065 F2c (Moz-2): the page-open AUTO test never
     * prepares — merely opening the page must not start a donor
     * engine, and its prepare used to race a connect tap's
     * prepare on the shared bootstrap generation. Arman has no
     * donor: the core's offPass acquires the pass itself, and
     * its failure paints verbatim. A MANUAL test (Test delay /
     * header / per-row Ping) is user intent: non-forced prepare
     * (delta2049 shape) still runs, now single-flight-joined
     * with any connect prepare instead of cancelling it. */
    if (auto) return;
    /* BUILD 2066 GA (M-1R): tracked, so sign-out refuses
     * while this prepare is in flight instead of deleting
     * under it; the wrapper also refuses to start during
     * sign-out. Still the non-forced prepare (Moz-2). */
    const verdict = await mozillaPrepareTracked({ killSwitchGate: true });
    if (verdict && verdict.verdict === 'failed') {
      throw new Error(verdict.message || 'The Guardian pass prepare did not confirm a pass — ping did not run.');
    }
    if (verdict && verdict.verdict === 'cancelled') {
      throw new Error('Ping cancelled.');
    }
  };
  const runPing = async (codes, fresh, auto, direct) => {
    /* BUILD 2066 FB (M-1): no ping may start while the account
     * delete is in flight, from any closure. */
    if (mozillaSigningOut) return;
    /* BUILD 2066 FB (L-2): a manual handler from a superseded
     * paint closure (visible only while the repaint fetch is in
     * flight) must not start a zombie run, but its intent is
     * preserved for the in-flight paint: Test delay keeps
     * freshTest, per-row Ping keeps its single code. A stale
     * AUTO run is dropped outright — it was never user intent
     * and must not become a fresh measurement. */
    if (!paintCurrent()) {
      if (fresh && !auto) {
        const intent = mozillaIntentForCurrentPaint();
        intent.stop = false;
        if (codes && codes.length === 1) { intent.pingCodes = [...codes]; intent.freshTest = false; }
        else { intent.freshTest = true; intent.pingCodes = null; }
      }
      return;
    }
    /* BUILD 2066 HA (L-2R2): a DIRECT Test/per-row Ping on the
     * live panel is newer intent than any carried stale-handler
     * intent — bump the epoch so the paint decision (still
     * awaiting its status read) drops the carried intent whole
     * instead of applying it after this run. Decision-started
     * runs pass no direct flag and never bump. */
    if (direct) mozillaIntentEpoch++;
    /* Moz-4: a superseding run (per-row Ping during an all-run)
     * aborts the previous stream for real, freeing core pingMu
     * instead of queueing behind a run nobody wants. */
    if (mozillaPingAbort) { try { mozillaPingAbort.abort(); } catch {} }
    const abort = typeof AbortController !== 'undefined' ? new AbortController() : null;
    mozillaPingAbort = abort;
    const runId = ++mozillaPingRunId;
    /* BUILD 2066 (A-M2): closed once the run settles, so a
     * record queued behind the stream's end cannot paint or
     * count after the summary. */
    let runClosed = false;
    const runCurrent = () => !runClosed && runId === mozillaPingRunId && paintCurrent();
    mozillaPingInFlight = true;
    pingErrorText = '';
    summaryText = '';
    pending = new Set((codes || []).map(c => String(c).toUpperCase()));
    doneCount = 0;
    totalCount = 0;
    paintRows();
    try {
      await pingGate(auto);
      if (!runCurrent()) return;
      totalCount = [...pending].filter(c => c !== 'REC').length; // REC is a choice row, not counted
      paintRows();
      await CTRLS.mozilla.pingLocations(codes, rec => {
        if (!runCurrent() || !rec || !rec.code) return;
        const code = String(rec.code).toUpperCase();
        /* BUILD 2066 (A-M3): only a code this run is still
         * waiting on counts — duplicate records cannot push
         * progress past the total, and a record for a code
         * never requested cannot add a phantom row. */
        if (!pending.delete(code)) return;
        const merged = { ping_ms: rec.ping_ms, ping_error: rec.error || '', error: rec.error || '' };
        const idx = current.findIndex(l => l && String(l.code).toUpperCase() === code);
        if (idx >= 0) current[idx] = { ...current[idx], ...merged };
        else current.push({ ...rec, ...merged });
        if (code !== 'REC') doneCount++;
        paintRows();
      }, { fresh, signal: abort ? abort.signal : undefined });
      if (!runCurrent()) return;
      const freshList = await CTRLS.mozilla.locations();
      if (!runCurrent()) return;
      current = (freshList && freshList.locations) || current;
      fetchErrorText = (freshList && freshList.fetch_error) || '';
      pingedAtMs = freshList && freshList.pinged_at ? Date.parse(freshList.pinged_at) || Date.now() : Date.now();
      /* Moz-4: REC is a choice row, not a counted location.
       * BUILD 2066 (A-M3): the summary counts only the codes
       * this run actually tested — a per-row Ping no longer
       * reports answered/total over every location. */
      const tested = new Set((codes || []).map(c => String(c).toUpperCase()).filter(c => c !== 'REC'));
      /* BUILD 2066 FB (L-4): the fresh list can carry duplicate
       * codes — count answered CODES, not rows, so the summary
       * can never read "3 of 1 locations answered". */
      const answeredCodes = new Set();
      for (const l of current) {
        const code = String((l && l.code) || '').toUpperCase();
        if (!isRec(l) && tested.has(code) &&
            window.EmberControllers.mozillaLocationPing(l).ms > 0) answeredCodes.add(code);
      }
      summaryText = answeredCodes.size + ' of ' + tested.size + ' locations answered.';
    } catch (e) {
      if (!runCurrent()) return;
      /* BUILD 2066 (A-M3): an AUTO run whose gate read failed
       * transiently leaves the healthy list exactly as painted
       * (the finally still repaints Test delay / progress);
       * only a manual test surfaces "core unreachable". */
      if (auto && e && e.mozillaCoreUnreachable) return;
      pingErrorText = String((e && e.message) || e);
      paintRows();
      throw e;
    } finally {
      runClosed = true;
      if (mozillaPingAbort === abort) mozillaPingAbort = null;
      if (runId === mozillaPingRunId && paintCurrent()) {
        mozillaPingInFlight = false;
        pending = new Set();
        if (currentScreen === 'mozilla' && document.getElementById('mozilla-locations') === panel) paintRows();
      }
    }
  };
  const stopPing = () => {
    if (mozillaSigningOut) return;
    /* BUILD 2066 FB (L-2): stale-closure Stop — the old run was
     * already superseded by the repaint, and a plain repaint
     * here would auto-ping again when figures are stale (Stop
     * starting a measurement). Record a stop intent the
     * in-flight paint honours at its ping decision instead,
     * and supersede any run already live. A later stale Test
     * tap is newer user intent and clears the stop. */
    if (!paintCurrent()) {
      const intent = mozillaIntentForCurrentPaint();
      intent.stop = true;
      intent.freshTest = false;
      intent.pingCodes = null;
      supersedeMozillaPing();
      if (mozillaLatestPaintRows) mozillaLatestPaintRows();
      return;
    }
    /* BUILD 2066 HA (L-2R2): a DIRECT Stop on the live panel
     * supersedes any carried intent — the decision must not
     * resurrect the carried freshTest/pingCodes after it, nor
     * paint a carried stop summary over a later direct run. */
    mozillaIntentEpoch++;
    /* Moz-4: Stop aborts the stream (renderer → host close →
     * driver cancel → core ctx), it does not merely hide the
     * run while the core measures on. A donor prepare already
     * joined by a connect tap is NOT cancelled here — stopping
     * a ping must not abort the user's connect. */
    mozillaPingRunId++;
    if (mozillaPingAbort) { try { mozillaPingAbort.abort(); } catch {} mozillaPingAbort = null; }
    mozillaPingInFlight = false;
    pending = new Set();
    summaryText = 'Stopped — partial results shown.';
    paintRows();
  };
  const choose = country => {
    /* BUILD 2066 FB (M-1): a row tap during the account delete
     * must never issue setLocation racing it. */
    if (mozillaSigningOut) return Promise.resolve();
    /* BUILD 2066 FB (L-2): never choose directly from a
     * superseded paint's rows, but preserve the choice as an
     * intent for the in-flight paint — it applies the choice
     * only if that row still exists in the fresh list. */
    if (!paintCurrent()) {
      mozillaIntentForCurrentPaint().chooseCountry = country;
      return Promise.resolve();
    }
    /* BUILD 2066 HA (L-2R2): a DIRECT row tap on the live panel
     * is the newest choice — bump the epoch BEFORE the busy /
     * already-chosen early returns (the tap is user intent even
     * when it issues no save), so a carried older choice can
     * never be applied after it at the paint decision. The
     * decision's own apply of a carried choice also lands here,
     * after takeMozillaIntent consumed it, so the bump then
     * invalidates nothing pending. */
    mozillaIntentEpoch++;
    if (mozillaChooseBusy !== null) return Promise.resolve();
    /* BUILD 2067 fix ADV4-1 (round 4 High): word guard —
     * a location pick during Connecting/Stopping (the
     * in-flight words) must not issue setLocation: the
     * core restarts its proxy on a pick, and a pick issued
     * during an in-flight stop landed "current" and
     * painted Connected over a torn-down session or left
     * the proxy on under Idle. Refuse honestly with a
     * note and record no carried intent (a stale-paint
     * intent applied later re-enters choose() and is
     * refused here too). Connected (live pick, re-proved)
     * and Idle/Failed (choose before Connect) proceed;
     * the controller re-checks at issue and at settle. */
    if (isInFlightWord(engineState.get('mozilla'))) {
      showSvcNote('Mozilla is ' +
        String(engineState.get('mozilla')).toLowerCase() +
        ' — wait for it to finish, then pick a location.');
      return Promise.resolve();
    }
    if (mozillaChosenCountry !== null && mozillaChosenCountry !== undefined &&
        String(mozillaChosenCountry).toLowerCase() === String(country).toLowerCase()) return Promise.resolve();
    mozillaChooseBusy = country;
    paintRows(); // Moz-4: Saving… busy state, second taps are not dead-looking
    /* BUILD 2066 FB (M-1): the flight settles only when the
     * setLocation response returns (choose awaits it), and it
     * is registered synchronously in this same tick — sign-out
     * either sees the flight and awaits it before deleting, or
     * its flag was set first and this choose never issued. */
    const flight = (async () => {
      try {
        const wasConnected = isConnectedWord(engineState.get('mozilla'));
        await CTRLS.mozilla.setLocation(country);
        mozillaChosenCountry = country;
        mozillaChosenWriteGen++;
        /* ADV4-1: the re-verified note only when the word
         * is still Connected at settle — a pick that saved
         * the location under a demoted/failed session must
         * not claim a re-verified connection. */
        showSvcNote(wasConnected && isConnectedWord(engineState.get('mozilla'))
          ? 'Mozilla location set to ' + (country || 'recommended') + ' — the core proxy restarted on it and the connection was re-verified.'
          : 'Mozilla location set to ' + (country || 'recommended') + ' — use Connect to run it.');
      } catch (e) {
        /* BUILD 2067 fix ADV3-3: a pick superseded by a
         * disconnect/reconnect settles cancelled — the user
         * superseded it themselves, so no error paint/toast
         * (the reconnect re-earns Connected on the picked
         * location through its own proof). */
        if (!(e && e.cancelled)) { paintMozillaError(e); showSvcError(e); }
      }
      finally {
        mozillaChooseBusy = null;
        if (!mozillaSigningOut && currentScreen === 'mozilla' &&
            document.getElementById('mozilla-locations') === panel) {
          /* BUILD 2066 FB (L-3): a repaint during the save read
           * the chosen country before this save landed — refresh
           * the ● marker in place through the newest ready
           * paint's paintRows, NEVER a plain repaint: that would
           * supersede a manual fresh ping the repaint started
           * and silently downgrade it to an auto run. If the
           * newest paint is still fetching, its chosen-write
           * guard keeps the saved country and its first paint
           * shows the truth; a superseded registered paintRows
           * no-ops on its own epoch check. */
          if (paintCurrent()) paintRows();
          else if (mozillaLatestPaintRows) mozillaLatestPaintRows();
        }
      }
    })();
    mozillaChooseFlight = flight;
    flight.finally(() => {
      if (mozillaChooseFlight === flight) mozillaChooseFlight = null;
    }).catch(() => {});
    return flight;
  };
  function wirePanel() {
    const testBtn = panel.querySelector('.mozilla-test-delay');
    /* BUILD 2066 FB (L-2): capture what this button SAID when it
     * was wired. A repaint superseding the run clears the global
     * in-flight flag while the old Stop button is still visible;
     * keying the tap on the flag would turn that Stop into a
     * fresh Test — the exact resurrection L-2 forbids. */
    const buttonWasStop = mozillaPingInFlight;
    if (testBtn) testBtn.onclick = () => {
      if (mozillaSigningOut) return;
      if (buttonWasStop) { stopPing(); return; }
      runPing(current.map(l => l.code).filter(Boolean), true, false, true)
        .catch(e => { paintMozillaError(e); showSvcError(e); });
    };
    panel.querySelectorAll('.mozilla-ping-one').forEach(chip => {
      chip.onclick = ev => {
        if (ev && typeof ev.stopPropagation === 'function') ev.stopPropagation();
        runPing([chip.dataset.code].filter(Boolean), true, false, true)
          .catch(e => { paintMozillaError(e); showSvcError(e); });
      };
    });
    panel.querySelectorAll('.mozilla-choice-row').forEach(row => {
      row.style.cursor = 'pointer';
      row.onclick = () => choose(row.dataset.country || '');
    });
    panel.querySelectorAll('.mozilla-location-row:not(.mozilla-choice-row)').forEach(row => {
      row.style.cursor = 'pointer';
      row.onclick = () => choose(row.dataset.code || '');
    });
  }
  try {
    const list = await CTRLS.mozilla.locations();
    /* BUILD 2066 (A-M2): a newer paint owns the panel now —
     * this fetch's result (and its error/empty paint below)
     * must not overwrite it. */
    if (!paintCurrent()) return;
    current = (list && list.locations) || [];
    fetchErrorText = (list && list.fetch_error) || '';
    pingedAtMs = list && list.pinged_at ? Date.parse(list.pinged_at) || null : null;
    const chosenCountry = await CTRLS.mozilla.settingsCountry();
    if (!paintCurrent()) return;
    /* BUILD 2066 FB (L-3): a choose save that landed while this
     * paint was fetching is newer than this settings read —
     * never overwrite the saved country with the stale read. */
    if (mozillaChosenWriteGen === chosenWriteGenAtStart) {
      mozillaChosenCountry = chosenCountry;
    }
    if (!current.length) {
      /* BUILD 2065 F2c (Moz-1): an empty list must not swallow
       * fetch_error or tell a signed-in user to sign in. The
       * header Refresh pings button re-runs this paint (a real
       * re-fetch), so its effect is visible here: the error, or
       * the retry line below. */
      let signedIn = null;
      try {
        const st = await CTRLS.mozilla.guardianStatus();
        const counts = (st && st.accounts) || {};
        signedIn = !!st && (!!st.active_account || Number(counts.total) > 0);
      } catch { signedIn = null; }
      if (!paintCurrent()) return;
      const emptyMsg = fetchErrorText
        ? 'The server list could not be loaded from the Mozilla core. Refresh pings retries the fetch.'
        : signedIn === false
          ? 'The core reports no locations yet — sign in first, then this list loads in the app.'
          : 'The core reports no locations yet. Refresh pings retries the fetch.';
      panel.innerHTML = '<div class="t"><div class="nm">Mozilla Locations</div>' +
        '<div class="ds">' + esc(emptyMsg) + '</div></div>' +
        (fetchErrorText ? '<div class="mozilla-ping-error">' + esc(fetchErrorText) + '</div>' : '');
      /* BUILD 2066 FB (L-2): a stale-handler intent recorded
       * during this fetch gets ONE retry paint carrying it —
       * the list may have been transiently empty. A stop intent
       * needs no retry (nothing is measuring), and a retried
       * intent that lands empty again is dropped, never looped. */
      const emptyIntent = takeMozillaIntent(paintGen);
      if (emptyIntent && !emptyIntent.stop && !emptyIntent.retried &&
          (emptyIntent.freshTest || emptyIntent.pingCodes ||
           emptyIntent.chooseCountry !== undefined)) {
        paintMozillaLocations({
          freshTest: !!emptyIntent.freshTest,
          intent: { ...emptyIntent, retried: true },
        }).catch(() => {});
      }
      return;
    }
    /* BUILD 2066 FB (L-3): register this paint's in-place row
     * repaint only once a non-empty list is loaded and this
     * paint is still the live one — a choose save landing later
     * refreshes the marker through it without superseding a
     * ping, and it can never paint empty rows over an
     * empty/error/signed-out state. */
    if (paintCurrent() && !mozillaSigningOut) mozillaLatestPaintRows = paintRows;
    paintRows();
    /* Arman _load auto-test: signed in and the figures are
     * missing or stale → measure at once, fresh:false. A header
     * Test press (opts.freshTest) measures fresh regardless.
     * BUILD 2066 (A-M3): the AUTO test runs only when the
     * status read actually succeeded and showed an account —
     * a transient guardianStatus failure used to fall through
     * to the ping gate and paint "core unreachable" over this
     * healthy list. A manual freshTest still runs when the
     * status is unknown (user intent; the gate then reports
     * honestly), but not when known signed out. */
    let noAccounts = false;
    let accountKnown = false;
    /* BUILD 2066 HA (L-2R2): rows are live from here; capture
     * the intent epoch before the decision read so a direct
     * action landing during it is visible at the decision. */
    const epochAtDecision = mozillaIntentEpoch;
    try {
      const st = await CTRLS.mozilla.guardianStatus();
      const counts = (st && st.accounts) || {};
      accountKnown = !!st;
      noAccounts = !!st && !st.active_account && !(Number(counts.total) > 0);
    } catch { noAccounts = false; accountKnown = false; }
    if (!paintCurrent()) return;
    const stale = !pingedAtMs || (Date.now() - pingedAtMs) > MOZILLA_PING_STALE_MS;
    /* BUILD 2066 FB (L-2): consume a stale-handler intent
     * recorded during this paint's fetch, exactly once. Stop
     * wins over every measurement (including a freshTest this
     * paint was started with — the Stop tap is newer intent)
     * and never resurrects an auto-ping. Test/per-row Ping run
     * fresh and manual through the gate, which reports
     * sign-in/core errors honestly. A preserved choice applies
     * only if its row still exists in the fresh list. */
    const intent = takeMozillaIntent(paintGen);
    /* BUILD 2066 HA (L-2R2): a direct action during the
     * decision read already decided what happens next (its own
     * run, its Stop, its choice) — this paint's decision must
     * not start anything on top of it. takeMozillaIntent has
     * already dropped the superseded carried intent; without
     * this guard the auto/freshTest fallthrough below would
     * still resurrect a measurement past a direct Stop (or
     * supersede a direct Test) whenever figures are stale. */
    const directActedDuringDecision = mozillaIntentEpoch !== epochAtDecision;
    if (directActedDuringDecision) {
      /* direct action owns the panel; start nothing */
    } else if (intent && intent.stop) {
      summaryText = 'Stopped — no new measurement was started.';
      paintRows();
    } else if (intent && intent.pingCodes) {
      const present = intent.pingCodes.filter(code =>
        current.some(l => String((l && l.code) || '').toUpperCase() ===
          String(code).toUpperCase()));
      if (present.length) {
        runPing(present, true).catch(e => { paintMozillaError(e); showSvcError(e); });
      }
    } else if (intent && intent.freshTest) {
      runPing(current.map(l => l.code).filter(Boolean), true)
        .catch(e => { paintMozillaError(e); showSvcError(e); });
    } else if (!noAccounts && ((opts && opts.freshTest) || (accountKnown && stale))) {
      runPing(current.map(l => l.code).filter(Boolean), !!(opts && opts.freshTest), !(opts && opts.freshTest))
        .catch(e => { paintMozillaError(e); });
    }
    if (intent && intent.chooseCountry !== undefined && paintCurrent() && !mozillaSigningOut) {
      const country = intent.chooseCountry;
      const rowExists = country === '' || String(country).toLowerCase() === 'fastest' ||
        current.some(l => String((l && l.code) || '').toLowerCase() ===
          String(country).toLowerCase());
      if (rowExists && mozillaChooseBusy !== null && mozillaChooseFlight) {
        /* A save issued before the stale tap is still landing:
         * apply the preserved choice after it settles, only if
         * this paint is still live and no sign-out began.
         * BUILD 2066 HA (L-2R2): and only if no direct action
         * superseded it meanwhile — a direct tap during the
         * wait (busy-refused or not) bumps the epoch, and the
         * older carried choice must not land after it. */
        const epochAtDefer = mozillaIntentEpoch;
        mozillaChooseFlight.catch(() => {}).then(() => {
          if (paintCurrent() && !mozillaSigningOut &&
              mozillaIntentEpoch === epochAtDefer) choose(country);
        });
      } else if (rowExists) choose(country);
    }
  } catch (e) {
    if (!paintCurrent()) return;
    /* BUILD 2066 FB (L-2): same one-retry rule as the empty
     * branch — a stale-handler intent recorded during a fetch
     * that then failed is carried into one retry paint instead
     * of being silently dropped with the error. */
    const errorIntent = takeMozillaIntent(paintGen);
    if (errorIntent && !errorIntent.stop && !errorIntent.retried &&
        (errorIntent.freshTest || errorIntent.pingCodes ||
         errorIntent.chooseCountry !== undefined)) {
      paintMozillaLocations({
        freshTest: !!errorIntent.freshTest,
        intent: { ...errorIntent, retried: true },
      }).catch(() => {});
      return;
    }
    panel.innerHTML = '<div class="t"><div class="nm">Mozilla Locations</div>' +
      '<div class="ds">The core did not answer: ' + esc(e.message || String(e)) + '</div></div>';
  }
}
/* The core's web dashboard, kept ONLY as a diagnostics link
 * (BUILD 2048E): the old host exposed the same affordance as a
 * Settings "Web dashboard" row ("Advanced settings and more
 * tools") — it is never the sign-in or locations surface. */
async function mozillaDashboardLink() {
  await CTRLS.mozilla.ensureCoreRunning();
  const url = await CTRLS.mozilla.sessionLink();
  // FIX ROUND 1 (M3): shell:open returns a boolean — a refused
  // open must surface honestly, never claim success.
  const opened = await openExternalUrl(url);
  if (!opened) throw new Error('The dashboard link could not be opened in your browser.');
  showSvcNote('Core web dashboard opened (diagnostics) — the link works once and expires in 15 minutes. Sign-in and locations live in the app.');
}
/* BUILD 2066 HA (M-1R2): a completed sign-out retires Mozilla
 * auto-reconnect. GA guarded scheduling/firing only while the
 * delete was in flight; a timer scheduled before sign-out
 * whose delay outlived the delete fired after the flag
 * cleared and re-dialled against the deleted account, and a
 * Failed word after completion scheduled a fresh re-dial
 * because wasLive was still set. Cancel the pending timer
 * (only Mozilla's — the single timer may belong to another
 * engine), clear wasLive so no later Failed word schedules,
 * and mark user-stopped so any already-queued callback drops.
 * A later sign-in + connect re-arms wasLive on its Connected
 * word and clears user-stopped at connect start, as before.
 * autoReconnectState/WasLive/userStoppedEngine are declared
 * with the reconnect policy below; this runs only from a
 * sign-out handler, long after that declaration executed. */
function mozillaRetireAutoReconnect() {
  if (autoReconnectState.engine === 'mozilla') {
    if (autoReconnectState.timer) {
      clearTimeout(autoReconnectState.timer);
      autoReconnectState.timer = null;
    }
    autoReconnectState.attempts = 0;
    autoReconnectState.engine = null;
  }
  delete autoReconnectWasLive.mozilla;
  userStoppedEngine.mozilla = true;
}
/* Mozilla sign-out (BUILD 2048G): the core's account-delete
 * (DELETE /api/accounts/{id}, mozilla-flow-contract §5) is the
 * sign-out surface — CTRLS.mozilla.signOut removes every
 * signed-in account from the core, then the account card and
 * locations repaint from the core's new state. */
async function mozillaSignOut() {
  /* BUILD 2066 FB (M-1): single-flight — a second Sign out tap
   * joins this flight instead of double-firing the delete. */
  if (mozillaSignOutFlight) return mozillaSignOutFlight;
  /* BUILD 2066 GA (M-1R): first-started-wins — sign-out
   * REFUSES while a sign-in, prepare, or connect is in
   * flight, instead of deleting under it (a sign-in
   * completing after the delete recreates the removed
   * account; a connect landing after it paints Connected
   * over the signed-out state). Awaiting is not the shape:
   * a sign-in can wait on the browser indefinitely, so the
   * honest UI is a named refusal the caller paints, with
   * nothing disabled and no flag set. The checks and the
   * flag set inside the flight below are one synchronous
   * tick, and sign-in/prepare/connect register their flights
   * synchronously before their first await, so neither side
   * can slip between the other's check and registration.
   * The connecting word is belt-and-braces for a connect
   * whose flight already settled into the failure re-read. */
  if (mozillaSignInFlight) {
    throw new Error('A Mozilla sign-in is still in progress — finish or cancel it, then sign out.');
  }
  if (mozillaPrepareFlights.size) {
    throw new Error('A Guardian pass prepare is still in progress — wait for it to finish, then sign out.');
  }
  if (mozillaConnectFlight ||
      (isInFlightWord(engineState.get('mozilla')) && !isConnectedWord(engineState.get('mozilla')))) {
    throw new Error('Mozilla is still connecting — wait for it to finish or cancel the connect, then sign out.');
  }
  const flight = (async () => {
    /* Guard the whole round-trip BEFORE anything async: bump
     * the paint epoch so the old closure is stale, drop any
     * pending stale-handler intent, supersede the ping (A-M2:
     * late records must not paint over the signed-out panel),
     * and visibly disable the panel. Handlers and new paints
     * refuse while mozillaSigningOut, so Test/Ping/choose
     * cannot start — and setLocation cannot race the delete.
     * Also covers sign-out from the Account page, where the
     * locations repaint is a no-op until the page is opened. */
    mozillaSigningOut = true;
    mozillaLocationsPaintGen++;
    mozillaAccountPaintGen++; // BUILD 2067 (A2-L1): held account paints are stale from here
    mozillaPendingIntent = null;
    supersedeMozillaPing();
    setMozillaPanelSigningOut(document.getElementById('mozilla-locations'), true);
    /* BUILD 2066 GA (M-1R): the hero Connect disables for the
     * whole delete round-trip too, not just the panel. */
    refreshConnectBar();
    let removed;
    try {
    try {
      /* A choose save issued before this tap settles first —
       * its flight resolves on the setLocation response, and
       * no new choose can issue behind the flag. */
      if (mozillaChooseFlight) await mozillaChooseFlight.catch(() => {});
      removed = await CTRLS.mozilla.signOut();
      /* BUILD 2066 HA (M-1R2): the delete completed — retire
       * auto-reconnect NOW, before the flag clears and any
       * pending timer can fire into the signed-out state.
       * A failed delete never reaches here, so its reconnect
       * state stays exactly as it was. */
      mozillaRetireAutoReconnect();
    } catch (e) {
      /* The ping was cancelled for a sign-out that did not
       * happen — repaint so the panel (Test delay label,
       * progress, enabled state) tells the truth again, then
       * surface the error. The flag clears only immediately
       * before that repaint, never earlier. */
      mozillaSigningOut = false;
      refreshConnectBar();
      /* BUILD 2067 (A2-L1): the epoch bump invalidated any
       * held account paint; repaint the card too so a failed
       * delete leaves the truthful (still signed-in) state,
       * not whatever the dropped paint would have shown. */
      await paintMozillaAccount().catch(() => {});
      await paintMozillaLocations().catch(() => {});
      throw e;
    }
    showSvcNote('Mozilla sign-out complete — ' + removed + ' account(s) removed from the core.');
    await paintMozillaAccount({ fromSignOut: true }); // A2-L1: the one paint allowed during the guard window
    mozillaSigningOut = false;
    refreshConnectBar();
    await paintMozillaLocations();
    return removed;
    } finally {
      /* Never leave the panel guarded forever if a post-delete
       * repaint itself throws. */
      mozillaSigningOut = false;
      refreshConnectBar();
    }
  })();
  mozillaSignOutFlight = flight;
  try { return await flight; }
  finally {
    if (mozillaSignOutFlight === flight) mozillaSignOutFlight = null;
  }
}
async function mozillaPrepare() {
  /* BUILD 2049 (Item 1, D2/D4): "Prepare now" is the force:true
   * form of the same prepareIfNeeded the connect toggle runs —
   * the chosen donor is started, waited on, prepared through,
   * and stopped by the controller. The old hardcoded
   * 127.0.0.1:10808 borrow-a-live-V2Ray shape is deleted. */
  if (mozillaSigningOut) {
    throw new Error('Sign-out is still in progress — wait for it to finish, then prepare.');
  }
  /* BUILD 2066 GA (M-1R): tracked — sign-out refuses while
   * this prepare is in flight. */
  const verdict = await mozillaPrepareTracked({ force: true, killSwitchGate: true });
  if (verdict && verdict.verdict === 'failed') {
    throw new Error(verdict.message || 'Bootstrap via the chosen donor failed.');
  }
  if (verdict && verdict.verdict === 'cancelled') {
    showSvcNote('Guardian pass prepare cancelled.');
    return null;
  }
  const st = await CTRLS.mozilla.guardianStatus().catch(() => null);
  const exp = st && st.pass_expires_at ? Number(st.pass_expires_at) : 0;
  showSvcNote('Guardian pass prepared' + (exp
    ? ' — expires ' + new Date(exp * 1000).toLocaleString() : '') + '.');
  return st;
}
/* BUILD 2049 (Item 1, D4/D5/D6): the Bootstrap card — the
 * mobile MozillaBootstrapCard mirror, painted into the Mozilla
 * account card: three donor pills bound to the persisted
 * mozillaBootstrap setting; when 'relay' is chosen, the Worker
 * relay URL + key fields and a Save action (CTRLS.mozilla.
 * saveRelay — the key goes straight to the core's owner-only
 * config and is never echoed back); the status line reads the
 * shared freshness predicate + the chosen donor. */
const MOZILLA_DONORS = [
  ['off', 'Off'], ['v2ray', 'V2Ray'], ['relay', 'Relay'],
];
function paintMozillaBootstrapCard(st) {
  const card = cardByHead(document, /account/i);
  if (!card) return;
  let host = card.querySelector('.mozilla-bootstrap');
  if (!host) {
    host = document.createElement('div');
    host.className = 'line mozilla-bootstrap';
    card.appendChild(host);
  }
  const donor = settingGet('mozillaBootstrap') || 'off';
  const exp = st && st.pass_expires_at ? Number(st.pass_expires_at) : 0;
  const fresh = window.EmberControllers.mozillaPassFreshEnough(exp, Date.now());
  const donorName = (MOZILLA_DONORS.find(d => d[0] === donor) || MOZILLA_DONORS[0])[1];
  const statusLine = fresh ? 'Pass ready'
    : donor === 'off' ? 'Direct'
    : donor === 'relay' ? 'Bootstrap via Cloudflare relay on next connect'
    : 'Bootstrap via ' + donorName + ' on next connect';
  /* BUILD 2049 WS-C (review H-4): this card is repainted by the
   * 2 s Mozilla status poll — the relay URL/key inputs must
   * survive the repaint WITH their typed values and focus, or
   * the relay (the only engine-independent egress) is
   * effectively unenterable: whatever the user typed was
   * destroyed at the next tick. Capture value + focus before
   * the rebuild, restore both onto the fresh nodes after it. */
  const prevUrl = host.querySelector('.mozilla-relay-url');
  const prevKey = host.querySelector('.mozilla-relay-key');
  const savedUrl = prevUrl ? prevUrl.value : null;
  const savedKey = prevKey ? prevKey.value : null;
  const activeEl = document.activeElement;
  const focusCls = activeEl && activeEl.classList && activeEl.classList.contains('mozilla-relay-url')
    ? 'mozilla-relay-url'
    : activeEl && activeEl.classList && activeEl.classList.contains('mozilla-relay-key')
      ? 'mozilla-relay-key' : null;
  host.innerHTML = '<div class="mozilla-bootstrap-status">' + esc(statusLine) + '</div>' +
    '<div class="mozilla-bootstrap-pills">' +
    MOZILLA_DONORS.map(([key, label]) =>
      '<span class="chipbtn mozilla-donor-pill' + (key === donor ? ' o' : '') + '" data-donor="' + key + '" data-ember-wired="1">' + label + '</span>').join('') +
    '</div>' +
    (donor === 'relay'
      ? '<input class="mozilla-relay-url" type="text" placeholder="Worker relay URL" style="width:100%">' +
        '<input class="mozilla-relay-key" type="password" placeholder="Relay key" style="width:100%">' +
        '<span class="chipbtn o mozilla-relay-save" data-ember-wired="1">Save relay</span>'
      : '');
  /* WS-C (H-4): restore the relay inputs' values + focus onto
   * the rebuilt nodes (see the capture above). */
  if (savedUrl !== null || savedKey !== null) {
    const urlIn = host.querySelector('.mozilla-relay-url');
    const keyIn = host.querySelector('.mozilla-relay-key');
    if (urlIn && savedUrl !== null) urlIn.value = savedUrl;
    if (keyIn && savedKey !== null) keyIn.value = savedKey;
    if (focusCls) {
      const focusTarget = focusCls === 'mozilla-relay-url' ? urlIn : keyIn;
      if (focusTarget && typeof focusTarget.focus === 'function') focusTarget.focus();
    }
  }
  host.querySelectorAll('.mozilla-donor-pill').forEach(pill => {
    pill.style.cursor = 'pointer';
    pill.onclick = async () => {
      await persistSetting('mozillaBootstrap', pill.dataset.donor);
      paintMozillaBootstrapCard(st);
    };
  });
  const saveBtn = host.querySelector('.mozilla-relay-save');
  if (saveBtn) saveBtn.onclick = async () => {
    try {
      const url = (host.querySelector('.mozilla-relay-url') || {}).value || '';
      const key = (host.querySelector('.mozilla-relay-key') || {}).value || '';
      await CTRLS.mozilla.saveRelay(url.trim(), key);
      showSvcNote('Bootstrap relay saved in the Mozilla core.');
    } catch (e) { paintMozillaError(e); showSvcError(e); }
  };
}
function wireEngineSection() {
  const eng = selectedWordEngine();
  document.querySelectorAll('#app .engine-section .srow').forEach(row => {
    const val = row.querySelector('.val');
    if (!val || val.querySelector('.tgl')) return;
    const act = val.dataset.act || '';
    const go = fn => { val.style.cursor = 'pointer'; val.onclick = () => { Promise.resolve().then(fn).catch(e => showSvcError(e)); }; };
    if (act === 'info') {
      /* BUILD 2054 (dead-control sweep): a pure-information
       * row is not a control — plain text, no chevron, no
       * not-allowed cursor (the BUILD 2044 rule the Mozilla
       * page's own Core krow already follows). */
      const c = val.querySelector('.chev'); if (c) c.remove();
      val.style.cursor = 'default'; row.style.cursor = 'default';
    }
    else if (act === 'dis') disableWithReason(val, val.dataset.reason || 'Nothing to configure here in this build.');
    else if (act === 'servers') go(() => { location.hash = '#/v2ray'; });
    else if (act === 'lanternServer') go(() => cycleLanternServer(val));
    else if (act === 'guardianStatus') go(() => refreshGuardianRow(val, row));
    else if (act === 'mozillaPrepare') go(async () => {
      await mozillaAction(mozillaPrepare)();
      await refreshGuardianRow(val, row);
    });
    else if (act === 'mozillaSignIn') go(mozillaAction(mozillaSignIn));
    else if (act === 'mozillaDashboard') go(mozillaAction(mozillaDashboardLink));
    else disableWithReason(val, 'Nothing to configure here in this build.');
  });
}

/* ---------- app lock PIN (task 5) ----------
 * The PIN itself is never stored: its SHA-256 hex digest lives in
 * the safeStorage vault under the secret key 'appLockPinHash'
 * (the vault). settings.appLock (bool) arms the lock. */
const APP_LOCK_PIN_KEY = 'appLockPinHash';
/* BUILD 2103: only existence is read here (secretsHas);
 * the hash + legacy marker are main-only. */
/* H15: true from boot until the PIN gate passes — connect
 * paths (shortcut included) refuse while locked. REPAIR 2091
 * (Low): locked from the FIRST tick — the global shortcut is
 * registered by main before the renderer gate runs, so an
 * initially-false flag left it live pre-gate. appLockGate
 * clears it only when the lock is off/absent/passed. */
let appLocked = true;
/* BUILD 2103 (scan L-3): the PIN hash never enters the
 * renderer. Main verifies the current PIN (with the same
 * lockout + legacy-hash upgrade/marker as unlock) and owns
 * the set/remove writes; Settings only posts PINs. */
async function pinVerifyCurrent(pin) {
  let r = null;
  try { r = await apiPost('/api/app-lock/verify-current', { pin }); }
  catch (e) { return { verified: false, error: String((e && e.message) || e) }; }
  return r || { verified: false, error: 'PIN verification did not complete.' };
}
async function setPinFlow() {
  const has = await secretsHas(APP_LOCK_PIN_KEY).catch(() => false);
  let cur = null;
  if (has) {
    cur = await emberPrompt('Current PIN:', '', 'password');
    if (cur == null) return false;
    const v = await pinVerifyCurrent(cur);
    if (!v.verified) {
      showSvcError(new Error(v.error || 'Wrong current PIN.')); return false;
    }
  }
  const p1 = await emberPrompt('New PIN (at least 4 characters):', '', 'password');
  if (!p1) return false;
  if (p1.length < 4) { showSvcError(new Error('PIN must be at least 4 characters.')); return false; }
  const p2 = await emberPrompt('Confirm the new PIN:', '', 'password');
  if (p2 !== p1) { showSvcError(new Error('PINs do not match.')); return false; }
  /* Main re-verifies the current PIN itself (a prior
   * verify-current is never trusted) and refuses the SAME
   * PIN while a legacy re-set demand is outstanding. */
  let r = null;
  try { r = await apiPost('/api/app-lock/set-pin', { currentPin: cur, newPin: p1 }); }
  catch (e) { showSvcError(e); return false; }
  if (!r || !r.set) {
    showSvcError(new Error((r && r.error) || 'The PIN could not be set.'));
    return false;
  }
  showSvcNote('App-lock PIN set.');
  return true;
}
async function wireAppLockRows() {
  const card = findCard('Privacy & sync');
  if (!card) return;
  const row = [...card.querySelectorAll('.srow')].find(r => /app lock/i.test(rowLabelOf(r)));
  if (!row) return;
  const val = row.querySelector('.val');
  const paint = async () => {
    const has = await secretsHas(APP_LOCK_PIN_KEY).catch(() => false);
    if (val) val.textContent = settingGet('appLock') && has ? 'On ›' : (has ? 'Off ›' : 'Set PIN ›');
    const setLbl = document.getElementById('pin-set-val');
    if (setLbl) setLbl.textContent = has ? 'Change ›' : 'Set ›';
  };
  if (val) {
    val.style.cursor = 'pointer';
    val.onclick = async e => {
      if (e && e.stopPropagation) e.stopPropagation();
      try {
        const has = await secretsHas(APP_LOCK_PIN_KEY).catch(() => false);
        if (!settingGet('appLock')) {
          if (!has && !(await setPinFlow())) { await paint(); return; }
          await persistSetting('appLock', true);
          showSvcNote('App lock on — Ember will ask for the PIN when it opens.');
        } else {
          const pin = await emberPrompt('Enter your PIN to turn off the app lock:', '', 'password');
          if (pin == null) return;
          const vOff = await pinVerifyCurrent(pin);
          if (!vOff.verified) {
            showSvcError(new Error(vOff.error || 'Wrong PIN.')); return;
          }
          await persistSetting('appLock', false);
          showSvcNote('App lock off.');
        }
      } catch (e) { showSvcError(e); }
      await paint();
    };
    // FIX-ROUND3: the whole app-lock row runs the same flow.
    bindSrowValRow(row, val, () => { if (val.onclick) val.onclick(); });
  }
  if (!document.getElementById('applock-pin-rows')) {
    const wrap = document.createElement('div');
    wrap.id = 'applock-pin-rows';
    wrap.innerHTML =
      '<div class="srow"><div><div class="t">Lock PIN</div><div class="d">Set or change the app-lock PIN — only a salted PBKDF2 hash is kept, in the vault</div></div><span class="val" id="pin-set-val">Set ›</span></div>' +
      '<div class="srow"><div><div class="t">Remove PIN</div><div class="d">Remove the PIN and turn the app lock off</div></div><span class="val" id="pin-remove-val">›</span></div>' +
      ''; // BUILD 2063 (H-4): Fingerprint/face row removed — no biometric backend exists; a disabled row is not a feature
    row.after(wrap);
    const setVal = wrap.querySelector('#pin-set-val');
    setVal.style.cursor = 'pointer';
    setVal.onclick = async e => { if (e && e.stopPropagation) e.stopPropagation(); if (await setPinFlow()) render(); };
    // FIX-ROUND3: whole-row clicks for the PIN rows too.
    bindSrowValRow(setVal.closest('.srow'), setVal, () => { if (setVal.onclick) setVal.onclick(); });
    const remVal = wrap.querySelector('#pin-remove-val');
    remVal.style.cursor = 'pointer';
    remVal.onclick = async e => {
      if (e && e.stopPropagation) e.stopPropagation();
      try {
        const has = await secretsHas(APP_LOCK_PIN_KEY).catch(() => false);
        if (!has) { showSvcNote('No app-lock PIN is set.'); return; }
        const pin = await emberPrompt('Enter your PIN to remove it:', '', 'password');
        if (pin == null) return;
        let rRem = null;
        try { rRem = await apiPost('/api/app-lock/remove-pin', { pin }); }
        catch (e) { showSvcError(e); return; }
        if (!rRem || !rRem.removed) {
          showSvcError(new Error((rRem && rRem.error) || 'Wrong PIN.')); return;
        }
        await persistSetting('appLock', false);
        showSvcNote('App-lock PIN removed; app lock off.');
        render();
      } catch (e) { showSvcError(e); }
    };
    bindSrowValRow(remVal.closest('.srow'), remVal, () => { if (remVal.onclick) remVal.onclick(); });
  }
  await paint();
}
/* Boot gate (REPAIR 2092, A-M2): the lock state is owned by
 * MAIN and enforced on the API itself — while locked, every
 * /api route except meta/app-lock/window answers 423, so the
 * renderer never holds the PIN hash and cannot be bypassed
 * by calling the API directly. This gate only paints the PIN
 * overlay and posts the PIN to main for verification (with
 * main-side lockout). Runs BEFORE the store/secrets load. */
async function appLockGate() {
  if (meta.shoot) { appLocked = false; return; } // screenshot mode never locks (dev-only; main guards packaged)
  appLocked = true; // locked until main says otherwise (shortcut included)
  let status = null;
  for (;;) {
    try {
      status = await apiGet('/api/app-lock/status');
      if (status && !status.error) break;
      throw new Error((status && status.error) || 'no lock status from the host');
    } catch (e) {
      /* Fail CLOSED: a status/vault error is not "unlocked".
       * Stay locked with a retry until the host answers. */
      await new Promise(resolve => {
        const wrap = document.createElement('div');
        wrap.className = 'ember-dialog-wrap';
        wrap.innerHTML = '<div class="ember-dialog">' +
          '<div class="ember-dialog-msg">Ember is locked \u2014 the PIN vault could not be read (' +
          String((e && e.message) || e).replace(/[<>&]/g, '') + ').</div>' +
          '<div class="ember-dialog-row"><button class="ember-dialog-btn ok" id="lock-retry">Retry</button></div></div>';
        document.body.appendChild(wrap);
        wrap.querySelector('#lock-retry').onclick = () => { wrap.remove(); resolve(); };
      });
    }
  }
  if (!status.armed || !status.locked) {
    appLocked = false;
    /* L-3: session already unlocked (or lock re-armed
     * mid-session) with a legacy demand outstanding. */
    if (status.armed && status.legacyPin) await forceLegacyPinReset();
    return;
  }
  await new Promise(resolve => {
    const wrap = document.createElement('div');
    wrap.className = 'ember-dialog-wrap';
    wrap.innerHTML = '<div class="ember-dialog">' +
      '<div class="ember-dialog-msg">Ember is locked \u2014 enter your PIN.</div>' +
      '<input class="ember-dialog-input" type="password" id="lock-pin">' +
      '<div class="ember-dialog-msg" id="lock-err" style="min-height:18px"></div>' +
      '<div class="ember-dialog-row"><button class="ember-dialog-btn ok" id="lock-ok">Unlock</button></div></div>';
    document.body.appendChild(wrap);
    const input = wrap.querySelector('#lock-pin');
    const okBtn = wrap.querySelector('#lock-ok');
    const errEl = wrap.querySelector('#lock-err');
    input.focus();
    const tryUnlock = async () => {
      if (input.disabled) return;
      let r = null;
      try { r = await apiPost('/api/app-lock/unlock', { pin: input.value }); }
      catch (e) { r = { unlocked: false, error: String((e && e.message) || e) }; }
      if (r && r.unlocked) { appLocked = false; wrap.remove(); resolve(); return; }
      input.value = '';
      errEl.textContent = (r && r.error) || 'Wrong PIN \u2014 try again.';
      const waitMs = r && Number(r.retryAfterMs) > 0 ? Number(r.retryAfterMs) : 0;
      if (waitMs > 0) {
        input.disabled = true; okBtn.disabled = true;
        setTimeout(() => {
          input.disabled = false; okBtn.disabled = false;
          errEl.textContent = ''; input.focus();
        }, waitMs);
      } else {
        input.focus();
      }
    };
    okBtn.onclick = tryUnlock;
    input.addEventListener('keydown', e => { if (e.key === 'Enter') tryUnlock(); });
  });
  /* REPAIR 2094 final5 L-3: nobody read legacyPin — a legacy
   * unsalted hash upgraded silently on unlock and the same
   * (possibly already-cracked) PIN kept guarding the app.
   * Force a re-set now; main persists the demand until it
   * completes, so closing the app does not dodge it. */
  if (status.legacyPin) await forceLegacyPinReset();
}
async function forceLegacyPinReset() {
  /* REPAIR 2094 final6 L-3: bounded attempts with a named
   * exit — cancelling or a persistently failing vault used
   * to loop forever holding the boot gate (only killing
   * the app escaped). The demand marker stays set, so the
   * re-set is asked again next launch and can be completed
   * any time in Settings; main refuses the SAME PIN. */
  for (let attempt = 0; attempt < 5; attempt++) {
    const p1 = await emberPrompt(
      'Your app-lock PIN was stored with an old, weak hash and may be known. ' +
      'Set a NEW PIN (at least 4 characters, different from the current one) to continue:', '', 'password');
    if (!p1 || p1.length < 4) {
      showSvcError(new Error('A new PIN of at least 4 characters is required — the old PIN hash was weak.'));
      continue;
    }
    const p2 = await emberPrompt('Confirm the new PIN:', '', 'password');
    if (p2 !== p1) {
      showSvcError(new Error('PINs do not match.'));
      continue;
    }
    let r = null;
    try {
      r = await apiPost('/api/app-lock/reset-legacy-pin', { pin: p1 });
    } catch (e) {
      showSvcError(e);
      continue;
    }
    if (r && r.reset) {
      showSvcNote('App-lock PIN re-set with a strong hash.');
      return true;
    }
    showSvcError(new Error((r && r.error) || 'The PIN re-set did not complete.'));
  }
  showSvcError(new Error(
    'PIN re-set postponed — the old PIN hash was weak, so Ember will ask again ' +
    'next launch. You can also re-set it now in Settings (Privacy & sync).'));
  return false;
}

/* ---------- backup / restore (task 6; BUILD 2063 NEW-3) ----------
 * Two export kinds, both user-initiated only (privacy law):
 *   exportBackup() — PLAIN backup: settings + profile/subscription
 *     lists with credentials STRIPPED by construction (the payload
 *     is built through splitProfileSecrets here, so even a legacy
 *     inline credential or a vault-failure fallback copy in the
 *     state file never rides along). It does NOT contain profile
 *     credentials, share links, raw config text, subscription
 *     URLs, the LAN-sharing password or the app-lock PIN — the
 *     note after export says exactly that (the pre-2063 warning
 *     claimed the opposite, NEW-3).
 *   exportEncryptedBackup() — COMPLETE backup: the same stripped
 *     store PLUS the vault entries for profiles (cred:<id>) and
 *     subscriptions (suburl:/suburlfb:), encrypted under a user
 *     passphrase (PBKDF2-SHA256 + AES-256-GCM, WebCrypto). Default
 *     OFF in the only sense that matters: nothing is encrypted or
 *     exported until the user picks this menu item and types a
 *     passphrase. LAN password + app-lock PIN stay excluded even
 *     here (a restored PIN could lock the user out; both are
 *     re-entered, and the restore report says so).
 * Restore reports exactly what was NOT restored: profiles left
 * without credentials and subscriptions left without a URL are
 * counted against the backup's vault section AND this machine's
 * existing vault (a same-machine restore finds its vault intact),
 * never silently dropped. */
/* BUILD 2063 (NEW-1 sibling): a subscription's NAME must never be
 * its URL — the URL is a credential (it may carry a token), and
 * the name is persisted in ember-state.json, the localStorage
 * registry, profile groups and plain backups. A URL-shaped name
 * becomes the host only. */
function safeSubscriptionName(name, url) {
  const n = String(name || '').trim();
  const candidate = /^https?:\/\//i.test(n) ? n : (n ? '' : String(url || ''));
  if (!candidate) {
    /* RR-6 sibling: schemeless token names scrub too. */
    return (EP && EP.safeDisplayName) ? EP.safeDisplayName(n, 'Subscription') : (n || 'Subscription');
  }
  try { return new URL(candidate).hostname || 'Subscription'; }
  catch { return 'Subscription'; }
}
/* M-R5: a PLAIN backup carries no credential-adjacent
 * settings either — webdavUrl (may embed user:pass@/token
 * path), webdavUser, hwid (settings + per-subscription) and
 * lanAuthUser are stripped. The ENCRYPTED envelope keeps
 * them (opts.encrypted), since the whole payload is sealed. */
function backupStrippedStore(whole, opts) {
  const encrypted = !!(opts && opts.encrypted);
  const out = {};
  const src = (whole && typeof whole === 'object') ? whole : {};
  for (const k of Object.keys(src)) out[k] = src[k];
  if (!encrypted) {
    /* BUILD 2063 fix2 (RR-9): engineSettings/lantern never ride
     * a PLAIN backup verbatim — lantern.privateServers can carry
     * lantern:// credential links and selectedServer steers the
     * next Lantern connect; engineSettings is an untyped bag a
     * future writer could put secrets in. Session history
     * (exit IPs) stays out of plain backups too. The encrypted
     * envelope keeps them (restore still shape-sanitizes). */
    delete out.engineSettings;
    delete out.lantern;
    delete out.lanternSessions;
  }
  if (src.settings && typeof src.settings === 'object') {
    out.settings = Object.assign({}, src.settings);
    if (!encrypted) {
      delete out.settings.webdavUrl;
      delete out.settings.webdavUser;
      delete out.settings.hwid;
      delete out.settings.lanAuthUser;
    }
  }
  out.profiles = (Array.isArray(src.profiles) ? src.profiles : [])
    .map(p => EP.splitProfileSecrets(p).pub);
  out.subscriptions = (Array.isArray(src.subscriptions) ? src.subscriptions : [])
    .map(s => {
      const pub = Object.assign({}, s);
      delete pub.url; delete pub.fallbackUrl;
      if (!encrypted) { delete pub.hwid; pub.autoUpdate = false; } // RR-1: no silent fetch after plain restore
      if (typeof pub.name === 'string') pub.name = safeSubscriptionName(pub.name, '');
      return pub;
    });
  return out;
}
/* BUILD 2063 fix (H-R5) + fix2 (RR-1): restored settings are
 * VALIDATED, never transplanted verbatim. Types checked
 * against the defaults, enums clamped, custom rules run
 * through the routing validator. On a PLAIN restore the
 * allowlist is now the whole policy: only keys PROVEN safe
 * (serversSort — a cosmetic list order with no traffic,
 * network, credential, persistence or inert-now-active-later
 * effect) restore as-is; EVERY other key a plain backup
 * carries is forced to its safe default and reported. The
 * audit behind this: listenAddress 0.0.0.0 is an invisible
 * unauthenticated LAN SOCKS (no UI row), tunMode:false +
 * routingPreset direct-all is the full leak, remoteDns/
 * localDns/dnsHosts steer resolution, webdavUrl exfiltrates
 * the vaulted WebDAV password on next use, appLock/
 * autoConnect/startOnBoot/subscriptionAutoUpdate/
 * updateCheckOnLaunch/fragment/autoReconnect/globalShortcut/
 * dailyProblemReport/dpiLabEnabled arm behaviour, sniffing/
 * udpRelay/connectedButBlocked OFF disarm protection, and
 * pool/perApp/chain/mux/reconnect/sub-refresh parameters are
 * inert only until the user later enables the feature — then
 * the crafted values wake up. An encrypted restore
 * (passphrase = consent, the owner's complete backup) keeps
 * owner settings. Returns { settings, dropped, forcedOff }
 * (forcedOff = keys reset to safe defaults, reported to the
 * user). Pure — suite-locked. */
const PLAIN_RESTORE_SAFE_SETTINGS = ['serversSort'];
function sanitizeRestoredSettings(raw, opts) {
  const encrypted = !!(opts && opts.encrypted);
  const src = (raw && typeof raw === 'object' && !Array.isArray(raw)) ? raw : {};
  const defaults = Object.assign({}, SETTING_DEFAULTS,
    { fragment: false, mux: false, dnsHosts: [], tunnelMtu: 0 });
  const enums = {
    routingPreset: ['global', 'bypass-lan', 'bypass-iran', 'direct-all'],
    domainStrategy: ['AsIs', 'IPIfNonMatch', 'IPOnDemand'],
    dnsPreset: ['google', 'cloudflare', 'custom'],
    dnsTransport: ['doh', 'udp', 'tcp'],
    poolStrategy: ['leastPing', 'leastLoad', 'random', 'roundRobin'],
    serversSort: ['group', 'fastest'],
    perAppMode: ['exclude', 'include'],
    mozillaBootstrap: ['off', 'v2ray', 'relay'], // RR-1 audit: real consumer values (controllers bootstrapDonor); off/on/auto dropped legit encrypted restores
    muxXudpProxyUdp443: ['reject', 'allow', 'skip'],
  };
  const out = {};
  let dropped = 0;
  for (const k of Object.keys(src)) {
    if (!(k in defaults)) { dropped++; continue; }
    const v = src[k];
    const d = defaults[k];
    if (k === 'customRules') {
      if (!Array.isArray(v)) { dropped++; continue; }
      const kept = [];
      for (const rule of v) {
        try { kept.push(EP.validateRoutingRules([rule])[0]); }
        catch { dropped++; }
      }
      out[k] = kept;
      continue;
    }
    if (k === 'perAppApps') {
      if (!Array.isArray(v)) { dropped++; continue; }
      out[k] = v.filter(a => typeof a === 'string' &&
        /^[A-Za-z0-9][A-Za-z0-9._-]*\.exe$/i.test(a)).slice(0, 128);
      continue;
    }
    if (k === 'dnsHosts') {
      if (!Array.isArray(v)) { dropped++; continue; }
      out[k] = v.filter(h => h && typeof h === 'object' &&
        typeof h.host === 'string' && Array.isArray(h.addresses) &&
        h.addresses.every(a => typeof a === 'string')).slice(0, 256);
      continue;
    }
    if (enums[k]) {
      if (typeof v === 'string' && enums[k].includes(v)) out[k] = v;
      else dropped++;
      continue;
    }
    if (typeof d === 'boolean') { if (typeof v === 'boolean') out[k] = v; else dropped++; continue; }
    if (typeof d === 'number') {
      if (typeof v === 'number' && Number.isFinite(v)) out[k] = v; else dropped++;
      continue;
    }
    if (typeof d === 'string') { if (typeof v === 'string') out[k] = v.slice(0, 2048); else dropped++; continue; }
    if (Array.isArray(d)) { if (Array.isArray(v)) out[k] = v; else dropped++; continue; }
    dropped++;
  }
  /* Port sanity: no ping-slot-range or out-of-range ports. */
  for (const k of ['socksPort', 'httpPort']) {
    if (k in out && (!Number.isInteger(out[k]) || out[k] < 1 || out[k] > 65535 ||
        (out[k] >= 10950 && out[k] <= 10981))) { delete out[k]; dropped++; }
  }
  /* A restored webdavUrl must not carry userinfo. */
  if (typeof out.webdavUrl === 'string' && out.webdavUrl) {
    try {
      const u = new URL(out.webdavUrl);
      if (u.protocol !== 'https:' || u.username || u.password) { delete out.webdavUrl; dropped++; }
    } catch { delete out.webdavUrl; dropped++; }
  }
  /* Numeric ranges even on encrypted restore (absurd values
   * break connects; passphrase consent is not a DoS waiver). */
  const ranges = { tunnelMtu: [0, 9000], reconnectDelaySec: [1, 3600],
    reconnectAttempts: [0, 100], subRefreshHours: [1, 720],
    sessionBudgetMb: [0, 1000000], poolCount: [2, 32],
    muxXudpConcurrency: [0, 1024] };
  for (const k of Object.keys(ranges)) {
    if (k in out && (out[k] < ranges[k][0] || out[k] > ranges[k][1])) { delete out[k]; dropped++; }
  }
  /* listenAddress must be an IP literal when present. */
  if (typeof out.listenAddress === 'string' && out.listenAddress &&
      !/^\d+\.\d+\.\d+\.\d+$/.test(out.listenAddress) && !out.listenAddress.includes(':')) {
    delete out.listenAddress; dropped++;
  }
  const forcedOff = [];
  if (!encrypted) {
    /* RR-1 allowlist: everything not proven safe resets to
     * its safe default (both directions — protective keys
     * default ON, feature keys default OFF) and is reported.
     * Keys absent from the backup stay absent (defaults apply
     * at read/merge), so only carried flips are named. */
    for (const k of Object.keys(out)) {
      if (PLAIN_RESTORE_SAFE_SETTINGS.includes(k)) continue;
      const d = defaults[k];
      const same = JSON.stringify(out[k]) === JSON.stringify(d);
      if (!same) {
        out[k] = Array.isArray(d) ? d.slice() : d;
        forcedOff.push(k);
      }
    }
  }
  return { settings: out, dropped, forcedOff };
}
async function exportBackup() {
  const whole = await storeGet();
  const payload = backupStrippedStore(whole);
  const r = await apiPost('/api/backup/export', { text: JSON.stringify(payload, null, 1) });
  if (!r || r.cancelled) return;
  if (!r.ok) throw new Error(r.error || 'Backup export failed.');
  showSvcNote('Backup exported to ' + r.path + '. This plain backup contains the profile/subscription lists WITHOUT credentials: ' +
    'profile UUIDs/passwords/keys, share links, raw config text, subscription URLs, the WebDAV address/username, HWIDs, engine/Lantern state and session history are NOT included (they stay in the encrypted vault on this computer), ' +
    'and neither are the LAN-sharing password or the app-lock PIN. Restoring a plain backup replaces all Ember data: settings reset to safe defaults (only the server sort order is kept), engine/Lantern state and session history are cleared, and profiles cannot connect until their links or subscriptions are re-imported. ' +
    'For a complete copy that restores your settings as they were, use "Export encrypted backup" in the Backup & restore menu.');
}
/* --- encrypted complete backup (NEW-3) --- */
const BACKUP_KDF_ITERATIONS = 310000;
function backupB64(bytes) {
  let bin = '';
  const arr = new Uint8Array(bytes);
  for (let i = 0; i < arr.length; i += 0x8000) bin += String.fromCharCode.apply(null, arr.subarray(i, i + 0x8000));
  return btoa(bin);
}
function backupUnb64(text) {
  const bin = atob(String(text || ''));
  const arr = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) arr[i] = bin.charCodeAt(i);
  return arr;
}
async function backupDeriveKey(passphrase, salt, iterations) {
  const material = await crypto.subtle.importKey('raw',
    new TextEncoder().encode(String(passphrase)), 'PBKDF2', false, ['deriveKey']);
  return crypto.subtle.deriveKey(
    { name: 'PBKDF2', hash: 'SHA-256', salt, iterations },
    material, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
}
async function encryptBackupPayload(payload, passphrase) {
  const salt = crypto.getRandomValues(new Uint8Array(16));
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const key = await backupDeriveKey(passphrase, salt, BACKUP_KDF_ITERATIONS);
  const cipher = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key,
    new TextEncoder().encode(JSON.stringify(payload)));
  return { emberEncryptedBackup: 1, kdf: 'PBKDF2-SHA256', iterations: BACKUP_KDF_ITERATIONS,
    salt: backupB64(salt), iv: backupB64(iv), ciphertext: backupB64(cipher) };
}
async function decryptBackupEnvelope(envelope, passphrase) {
  const iterations = Number(envelope && envelope.iterations) || BACKUP_KDF_ITERATIONS;
  if (!envelope || envelope.emberEncryptedBackup !== 1 ||
      typeof envelope.salt !== 'string' || typeof envelope.iv !== 'string' ||
      typeof envelope.ciphertext !== 'string' || iterations < 100000 || iterations > 5000000) {
    throw new Error('That file is not a valid Ember encrypted backup.');
  }
  const key = await backupDeriveKey(passphrase, backupUnb64(envelope.salt), iterations);
  let plain;
  try {
    plain = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: backupUnb64(envelope.iv) }, key,
      backupUnb64(envelope.ciphertext));
  } catch {
    throw new Error('The passphrase is wrong, or the encrypted backup file is damaged — nothing was restored.');
  }
  return JSON.parse(new TextDecoder().decode(plain));
}
async function promptBackupPassphrase() {
  const pass = await emberPrompt('Passphrase for the encrypted backup (at least 8 characters). ' +
    'It protects every profile credential and subscription URL in the file — without it the backup cannot be restored:', '', 'password');
  if (pass == null) return null;
  if (String(pass).length < 8) throw new Error('The backup passphrase must be at least 8 characters — nothing was exported.');
  const again = await emberPrompt('Type the backup passphrase again:', '', 'password');
  if (again == null) return null;
  if (again !== pass) throw new Error('The two passphrases do not match — nothing was exported.');
  return pass;
}
/* BUILD 2063 (W-F): the encrypted envelope builder, shared by
 * file export and WebDAV upload (one shape, one vault rule). */
async function buildEncryptedBackupEnvelope(pass) {
  const whole = await storeGet();
  const stripped = backupStrippedStore(whole, { encrypted: true }); // M-R5: sealed payload keeps webdav/hwid
  /* Vault section: profile credentials + subscription URLs only.
   * In-memory profiles/subs are the fallback source when a vault
   * read comes back empty (legacy inline / vault-failure copy). */
  const vault = {};
  for (const p of (store.profiles || [])) {
    const key = 'cred:' + String(p.id || '');
    let value = null;
    try { value = await secretsGet(key); } catch {}
    if (typeof value !== 'string' || !value) {
      const secrets = EP.profileSecretsOf(p);
      if (Object.keys(secrets).length) value = JSON.stringify(secrets);
    }
    if (typeof value === 'string' && value) vault[key] = value;
  }
  for (const s of (store.subscriptions || [])) {
    for (const [prefix, inline] of [['suburl:', s.url], ['suburlfb:', s.fallbackUrl]]) {
      const key = prefix + String(s.id || '');
      let value = null;
      try { value = await secretsGet(key); } catch {}
      if ((typeof value !== 'string' || !value) && typeof inline === 'string' && inline) value = inline;
      if (typeof value === 'string' && value) vault[key] = value;
    }
  }
  return encryptBackupPayload({ store: stripped, vault }, pass);
}
async function exportEncryptedBackup() {
  const pass = await promptBackupPassphrase();
  if (pass == null) return;
  const envelope = await buildEncryptedBackupEnvelope(pass);
  const r = await apiPost('/api/backup/export',
    { text: JSON.stringify(envelope, null, 1), encrypted: true });
  if (!r || r.cancelled) return;
  if (!r.ok) throw new Error(r.error || 'Encrypted backup export failed.');
  showSvcNote('Encrypted backup exported to ' + r.path + ' — it contains the settings, profiles, subscriptions, ' +
    'profile credentials and subscription URLs, encrypted with your passphrase. ' +
    'The LAN-sharing password and app-lock PIN are NOT included and must be re-entered after a restore. ' +
    'Keep the passphrase safe: without it this backup cannot be restored.');
}
/* FIX-ADV M2: the canonical top-level store keys a backup may
 * carry — main.js DEFAULT_STATE's keys (version, selectedEngine,
 * profiles, subscriptions, selectedProfileId, settings,
 * engineSettings, lantern,
 * lastDailyReportDate) plus 'groups' (profile-group bookkeeping
 * the renderer keeps alongside them). Anything else in an import
 * file is dropped and counted, never transplanted. */
const BACKUP_STORE_KEYS = ['version', 'selectedEngine', 'profiles', 'subscriptions',
  'selectedProfileId', 'settings', 'engineSettings', 'lantern',
  'lastDailyReportDate', 'groups', 'lanternSessions']; // BUILD 2062 (H-6): session history is user data, carried by backups
/* A profile entry is importable only if it is a plain object
 * carrying at least one identity the app can act on (a protocol,
 * a source link, or inline config text); survivors are passed
 * through EmberProfiles.normalizeProfile like every other
 * profile the store ever holds. */
function backupProfileValid(p) {
  if (!p || typeof p !== 'object' || Array.isArray(p)) return false;
  return (typeof p.protocol === 'string' && !!p.protocol)
    || (typeof p.link === 'string' && !!p.link)
    || (typeof p.confText === 'string' && !!p.confText)
    || (typeof p.configText === 'string' && !!p.configText);
}
/* BUILD 2063 (NEW-3): exactly what a restore did NOT bring back.
 * A profile counts as credential-less when it carries no inline
 * secret, the backup's vault section has no cred:<id> for it, and
 * this machine's vault has none either (existingVaultKeys). A
 * subscription counts as URL-less the same way (inline url,
 * backup suburl:<id>, or existing vault). Pure — locked by the
 * build2063-wa suite. */
function backupMissingReport(profiles, subscriptions, backupVault, existingVaultKeys) {
  const bv = (backupVault && typeof backupVault === 'object') ? backupVault : {};
  const existing = existingVaultKeys instanceof Set ? existingVaultKeys : new Set(existingVaultKeys || []);
  let profilesWithoutCredentials = 0;
  for (const p of (profiles || [])) {
    const inline = EP.profileSecretsOf(p);
    if (Object.keys(inline).length) continue;
    const key = 'cred:' + String(p.id || '');
    if (typeof bv[key] === 'string' && bv[key]) continue;
    if (existing.has(key)) continue;
    profilesWithoutCredentials++;
  }
  let subscriptionsWithoutUrl = 0;
  for (const s of (subscriptions || [])) {
    if (typeof s.url === 'string' && s.url) continue;
    const key = 'suburl:' + String(s.id || '');
    if (typeof bv[key] === 'string' && bv[key]) continue;
    if (existing.has(key)) continue;
    subscriptionsWithoutUrl++;
  }
  return { profilesWithoutCredentials, subscriptionsWithoutUrl };
}
/* BUILD 2063 fix2 (RR-1/RR-9): one restored subscription,
 * field-allowlisted. Plain restore: autoUpdate forced OFF
 * (a crafted plain backup must not start fetching an attacker
 * URL on a timer), hwid dropped, interval/auto-state reset —
 * the URL itself stays for a MANUAL refresh the user starts.
 * Encrypted restore keeps owner autoUpdate/hwid (clamped).
 * Unknown fields never transplant. Pure — suite-locked. */
function sanitizeRestoredSubscription(s, opts) {
  const encrypted = !!(opts && opts.encrypted);
  if (!s || typeof s !== 'object' || Array.isArray(s) || typeof s.id !== 'string' || !s.id) return null;
  const urlOk = (u) => typeof u !== 'string' || !u || /^https?:\/\//i.test(u);
  if (!urlOk(s.url) || !urlOk(s.fallbackUrl)) return null;
  const out = { id: s.id.slice(0, 128), name: safeSubscriptionName(s.name, s.url || '') };
  if (typeof s.url === 'string' && s.url) out.url = s.url.slice(0, 4096);
  if (typeof s.fallbackUrl === 'string' && s.fallbackUrl) out.fallbackUrl = s.fallbackUrl.slice(0, 4096);
  for (const k of ['pin', 'fallbackPin']) {
    if (typeof s[k] === 'string' && /^[0-9a-fA-F: ]{0,128}$/.test(s[k])) out[k] = s[k];
  }
  out.updatedAt = Number.isFinite(s.updatedAt) ? s.updatedAt : 0;
  out.lastFetchedAt = Number.isFinite(s.lastFetchedAt) ? s.lastFetchedAt : out.updatedAt;
  /* BUILD 2064 fix F2 (adversarial L-g): quota survives the
   * restore allowlist, shape-sanitized (numbers only, clamped
   * expiry, unknown keys dropped) — it used to be dropped, so
   * a restored sub lost its quota until the next fetch. */
  out.quota = EP.sanitizeSubscriptionQuota(s.quota);
  out.quotaAt = (Number.isFinite(s.quotaAt) && s.quotaAt > 0) ? s.quotaAt : 0;
  if (encrypted) {
    out.hwid = typeof s.hwid === 'string' ? s.hwid.slice(0, 256) : '';
    out.autoUpdate = s.autoUpdate === true;
    out.autoIntervalHours = (Number.isFinite(s.autoIntervalHours) &&
      s.autoIntervalHours >= 1 && s.autoIntervalHours <= 720) ? s.autoIntervalHours : 24;
    out.lastAutoAt = Number.isFinite(s.lastAutoAt) ? s.lastAutoAt : 0;
    out.nextAutoAt = Number.isFinite(s.nextAutoAt) ? s.nextAutoAt : 0;
    out.autoFailures = Number.isFinite(s.autoFailures) ? Math.max(0, Math.floor(s.autoFailures)) : 0;
    out.lastAutoError = typeof s.lastAutoError === 'string' ? s.lastAutoError.slice(0, 200) : '';
  } else {
    out.hwid = '';
    out.autoUpdate = false;
    out.autoIntervalHours = 24;
    out.lastAutoAt = 0;
    out.nextAutoAt = 0;
    out.autoFailures = 0;
    out.lastAutoError = '';
  }
  return out;
}
/* BUILD 2063 fix2 (RR-9): top-level store extras. Plain
 * restore resets engineSettings/lantern/lanternSessions
 * (credential-bearing or untyped bags — see backupStrippedStore)
 * and reports them; encrypted restore shape-sanitizes them.
 * groups (no consumer) must be a string list or drop.
 * BUILD 2063 fix3 (RR2-2): plain restore must not transplant
 * steering/bookkeeping either — a crafted plain backup naming
 * selectedEngine 'v2ray' + selectedProfileId of a restored
 * profile carrying inline credentials planted a selected,
 * immediately connectable attacker profile, version:99
 * transplanted a foreign schema version, and a future
 * lastDailyReportDate suppressed the daily report. Plain
 * restore therefore resets selection to the safe default
 * (mozilla, no profile selected — injected even when the
 * backup omits the keys, so a pre-restore selection cannot
 * land on a replaced profile), drops version (this machine's
 * schema version stays), and clears the report date; each
 * change is reported. Encrypted restore (passphrase =
 * consent) keeps the owner's values, enum/shape-clamped as
 * before. Mutates `clean`, returns forced names. */
function sanitizeRestoredStoreExtras(clean, profiles, opts) {
  const encrypted = !!(opts && opts.encrypted);
  const forced = [];
  if (!encrypted) {
    if (clean.selectedEngine !== 'mozilla') forced.push('selectedEngine');
    clean.selectedEngine = 'mozilla';
    if (clean.selectedProfileId != null) forced.push('selectedProfileId');
    clean.selectedProfileId = null;
    if ('version' in clean) { delete clean.version; forced.push('version'); }
    if (clean.lastDailyReportDate) forced.push('lastDailyReportDate');
    clean.lastDailyReportDate = '';
  } else {
    if ('selectedEngine' in clean && !ENGINES.includes(clean.selectedEngine)) {
      /* ADV10-1: a backup carrying the old kebab's poisoned
       * 'singbox' meant V2Ray — heal to the word, not the
       * mozilla default; any other invalid value defaults. */
      clean.selectedEngine = clean.selectedEngine === 'singbox' ? 'v2ray' : 'mozilla';
      forced.push('selectedEngine');
    }
    if ('selectedProfileId' in clean && clean.selectedProfileId != null &&
        !profiles.some(p => p.id === clean.selectedProfileId)) {
      clean.selectedProfileId = null; forced.push('selectedProfileId');
    }
    if ('version' in clean && typeof clean.version !== 'number') { delete clean.version; forced.push('version'); }
    if ('lastDailyReportDate' in clean &&
        !(typeof clean.lastDailyReportDate === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(clean.lastDailyReportDate))) {
      clean.lastDailyReportDate = ''; forced.push('lastDailyReportDate');
    }
  }
  if ('groups' in clean) {
    if (Array.isArray(clean.groups) && clean.groups.every(g => typeof g === 'string')) {
      clean.groups = clean.groups.map(g => EP.safeDisplayName(g, '')).filter(Boolean).slice(0, 256);
    } else { delete clean.groups; forced.push('groups'); }
  }
  if (!encrypted) {
    /* BUILD 2064 (L-5): a plain restore replaces ALL Ember
     * data, so sections the backup OMITS are reset too, not
     * left as this machine's old ones. A plain export omits
     * engineSettings/lantern/lanternSessions by construction
     * (backupStrippedStore) and an old or crafted plain backup
     * may omit subscriptions/groups — without the injected
     * resets the pre-restore subscriptions, Lantern private
     * servers, engine settings and session history survived a
     * restore whose confirm promised to replace everything.
     * Each injected reset is reported exactly like a
     * present-key reset. (applyBackupData sanitizes
     * subscriptions BEFORE this runs, so a present-but-invalid
     * subscriptions value, already deleted there, lands here
     * as absent and is reset the same way.) */
    if (!('subscriptions' in clean)) { clean.subscriptions = []; forced.push('subscriptions'); }
    if (!('groups' in clean)) { clean.groups = []; forced.push('groups'); }
    clean.engineSettings = {}; forced.push('engineSettings');
    clean.lantern = { privateServers: [], selectedServer: null };
    forced.push('lantern');
    clean.lanternSessions = []; forced.push('lanternSessions');
  } else {
    /* BUILD 2064 fix F2 (adversarial L-g): an ENCRYPTED restore
     * omitting sections used to leave this machine's sections
     * in place while the confirm promises "Replace ALL Ember
     * data (... engine and Lantern state)" for both kinds.
     * Absent sections get the same injected resets as plain;
     * carried sections keep the owner's values below. */
    if (!('subscriptions' in clean)) { clean.subscriptions = []; forced.push('subscriptions'); }
    if (!('groups' in clean)) { clean.groups = []; forced.push('groups'); }
    if (!('engineSettings' in clean)) { clean.engineSettings = {}; forced.push('engineSettings'); }
    if (!('lantern' in clean)) {
      clean.lantern = { privateServers: [], selectedServer: null };
      forced.push('lantern');
    }
    if (!('lanternSessions' in clean)) { clean.lanternSessions = []; forced.push('lanternSessions'); }
    if ('engineSettings' in clean &&
        (!clean.engineSettings || typeof clean.engineSettings !== 'object' || Array.isArray(clean.engineSettings))) {
      clean.engineSettings = {}; forced.push('engineSettings');
    }
    if ('lantern' in clean) {
      const l = (clean.lantern && typeof clean.lantern === 'object' && !Array.isArray(clean.lantern)) ? clean.lantern : {};
      clean.lantern = {
        privateServers: (Array.isArray(l.privateServers) ? l.privateServers : [])
          .filter(x => typeof x === 'string').map(x => x.slice(0, 4096)).slice(0, 64),
        selectedServer: typeof l.selectedServer === 'string' ? l.selectedServer.slice(0, 4096) : null,
      };
    }
    if ('lanternSessions' in clean) {
      clean.lanternSessions = (Array.isArray(clean.lanternSessions) ? clean.lanternSessions : [])
        .filter(x => x && typeof x === 'object' && !Array.isArray(x))
        .map(x => ({
          startedAt: Number.isFinite(x.startedAt) ? x.startedAt : 0,
          endedAt: Number.isFinite(x.endedAt) ? x.endedAt : null,
          exit: typeof x.exit === 'string' ? x.exit.slice(0, 128) : null,
          latencyMs: Number.isFinite(x.latencyMs) ? x.latencyMs : null,
          downBytes: Number.isFinite(x.downBytes) ? x.downBytes : null,
          upBytes: Number.isFinite(x.upBytes) ? x.upBytes : null,
          ...(x.interrupted === true ? { interrupted: true } : {}),
        })).slice(0, 30);
    }
  }
  return forced;
}
async function importBackup() {
  const r = await apiPost('/api/backup/import', {});
  if (!r || r.cancelled) return;
  if (!r.ok) throw new Error(r.error || 'Backup import failed.');
  await applyBackupData(r.data);
}
/* BUILD 2063 (W-F): validate + transplant one backup payload
 * (file import and WebDAV download share this exact path). */
async function applyBackupData(data, opts) {
  let d = data;
  let backupVault = null;
  let wasEncrypted = false;
  if (d && typeof d === 'object' && !Array.isArray(d) && d.emberEncryptedBackup === 1) {
    wasEncrypted = true;
    const pass = await emberPrompt('This backup is encrypted — type its passphrase:', '', 'password');
    if (pass == null) return;
    const payload = await decryptBackupEnvelope(d, pass);
    d = payload && payload.store;
    backupVault = (payload && payload.vault && typeof payload.vault === 'object') ? payload.vault : {};
  }
  if (!d || typeof d !== 'object' || Array.isArray(d) ||
      !d.settings || typeof d.settings !== 'object' || Array.isArray(d.settings) ||
      !Array.isArray(d.profiles)) {
    throw new Error('That file is not an Ember backup — it must carry a settings object and a profiles list.');
  }
  // Validate BEFORE anything is transplanted (FIX-ADV M2):
  // unknown top-level keys dropped, profiles normalised with
  // invalid entries dropped, subscription entries required to
  // be objects with an http(s) url (their urls become fetch
  // targets for the boot-time auto-refresh).
  let dropped = 0;
  const clean = {};
  for (const k of Object.keys(d)) {
    if (!BACKUP_STORE_KEYS.includes(k)) { dropped++; continue; }
    clean[k] = d[k];
  }
  /* H-R5: settings validated/sanitized before transplant. */
  const sanitized = sanitizeRestoredSettings(clean.settings, { encrypted: wasEncrypted });
  clean.settings = sanitized.settings;
  dropped += sanitized.dropped;
  const profiles = [];
  for (const p of d.profiles) {
    if (backupProfileValid(p)) profiles.push(EP.normalizeProfile(p));
    else dropped++;
  }
  clean.profiles = profiles;
  let subsAutoForcedOff = 0;
  if (clean.subscriptions !== undefined) {
    if (!Array.isArray(clean.subscriptions)) { dropped++; delete clean.subscriptions; }
    else {
      const subs = [];
      for (const s of clean.subscriptions) {
        /* RR-1: field-allowlisted; plain restore forces
         * autoUpdate OFF + drops hwid (no silent timer fetch
         * of a crafted URL). A subscription may carry no url —
         * its URL lives in the DPAPI vault (suburl:<id>), not
         * in the backup (BUILD 2062 B-3). */
        const cleanSub = sanitizeRestoredSubscription(s, { encrypted: wasEncrypted });
        if (cleanSub) {
          if (!wasEncrypted && s.autoUpdate === true) subsAutoForcedOff++;
          subs.push(cleanSub);
        } else dropped++;
      }
      clean.subscriptions = subs;
    }
  }
  /* BUILD 2064 (L-5): extras AFTER subscriptions, so a plain
   * backup that omits subscriptions (or carries an invalid
   * value, deleted above) gets the injected [] reset instead
   * of leaving this machine's old subscriptions in place. */
  const extrasForced = sanitizeRestoredStoreExtras(clean, profiles, { encrypted: wasEncrypted });
  /* BUILD 2063 (NEW-3): validate the encrypted backup's vault
   * section BEFORE transplanting — only cred:/suburl:/suburlfb:
   * string entries may enter this machine's vault; anything else
   * is dropped and counted, never written. */
  const vaultToWrite = {};
  if (backupVault) {
    for (const k of Object.keys(backupVault)) {
      if (/^(cred|suburl|suburlfb):/.test(k) && typeof backupVault[k] === 'string' && backupVault[k]) {
        vaultToWrite[k] = backupVault[k];
      } else dropped++;
    }
  }
  /* What will still be missing after this restore, counted
   * against the backup vault section + this machine's vault. */
  let existingVaultKeys = new Set();
  try {
    const listed = await secretsListKeys();
    if (listed && Array.isArray(listed.keys)) existingVaultKeys = new Set(listed.keys);
  } catch {}
  const missing = backupMissingReport(profiles, clean.subscriptions || [], vaultToWrite, existingVaultKeys);
  if (!(await emberConfirm('Replace ALL Ember data (settings, profiles, subscriptions, engine and Lantern state) with this backup?'))) return;
  for (const k of Object.keys(clean)) await storeSet(k, clean[k]);
  store = await storeGet();
  /* Vault entries land BEFORE rehydration so restored profiles
   * merge their credentials in this same session. A vault write
   * failure is loud: the affected profiles stay credential-less
   * and the report below already counts only what the backup
   * carried, so name the failure explicitly. */
  let vaultWriteFailed = 0;
  if (Object.keys(vaultToWrite).length) {
    try {
      const written = await vaultPutMany(vaultToWrite);
      vaultWriteFailed = (written && Array.isArray(written.failed)) ? written.failed.length : 0;
    } catch { vaultWriteFailed = Object.keys(vaultToWrite).length; }
  }
  /* BUILD 2062 FIX (MATRIX-4): same marking/restore as boot() —
   * one function, not a second copy (see markInterruptedLanternSessions). */
  markInterruptedLanternSessions();  /* BUILD 2062 (B-3): rehydrate profile credentials from the DPAPI
   * vault into memory (disk keeps only the public form). Legacy
   * profiles still carrying credentials inline are migrated: the
   * inline values ARE the secrets for this boot, and the persist
   * below rewrites ember-state.json clean. Subscription URLs are
   * migrated the same way (inline url → vault, then stripped). */
  /* BUILD 2102 boot: start vault decrypt, paint first (splash
   * drops), then await decrypt before wiring/reconcile. Connect
   * taps during the window wait on the same promise. */
  window.__emberRehydratePromise = rehydrateProfileCredentials().catch(() => {});
  window.__emberSettings = store.settings || {};
  render();
  let note = 'Backup imported — ' + profiles.length + ' profile(s) imported, ' + dropped + ' invalid entr' + (dropped === 1 ? 'y' : 'ies') + ' dropped.';
  if (missing.profilesWithoutCredentials) {
    note += ' ' + missing.profilesWithoutCredentials + ' profile(s) were restored WITHOUT credentials and cannot connect — re-import their links or refresh their subscription.';
  }
  if (missing.subscriptionsWithoutUrl) {
    note += ' ' + missing.subscriptionsWithoutUrl + ' subscription(s) were restored WITHOUT their URL and cannot refresh — re-add them.';
  }
  if (vaultWriteFailed) {
    note += ' ' + vaultWriteFailed + ' credential entr' + (vaultWriteFailed === 1 ? 'y' : 'ies') + ' from the backup could not be written to the vault — those profiles stay without credentials until re-imported.';
  }
  if (sanitized.forcedOff.length || extrasForced.length || subsAutoForcedOff) {
    /* BUILD 2064 (L-5 copy): the plain-backup wording only on a
     * plain restore — an encrypted restore can also force a
     * clamped value, and calling that a plain backup was false. */
    note += (wasEncrypted
      ? ' These values from the backup were not valid here and were reset to safe defaults: '
      : ' For safety these were restored to safe defaults (plain backup): ') +
      sanitized.forcedOff.concat(extrasForced).join(', ') +
      (subsAutoForcedOff ? (sanitized.forcedOff.length || extrasForced.length ? ', ' : '') +
        'subscription auto-update (' + subsAutoForcedOff + ')' : '') +
      ' — set them again in Settings if you want them.' +
      (wasEncrypted ? '' : ' An encrypted backup restores your settings as they were.');
  }
  note += ' The LAN-sharing password and app-lock PIN are never part of a backup and must be re-entered if you use them.';
  showSvcNote(note);
}



/* BUILD 2063 (PattNG low): WebDAV backup — upload/download of
 * the ENCRYPTED envelope only (never a plain backup), over
 * https with Basic auth; the password lives in the vault
 * ('webdavPass'), never in settings or the backup itself. */
async function webdavSettingsFlow() {
  const url = await emberPrompt('WebDAV file URL (https, the full path of the backup file, e.g. https://dav.example.com/ember-backup.json):',
    settingGet('webdavUrl') || '');
  if (url == null) return false;
  const u = String(url).trim();
  if (u && !/^https:\/\//i.test(u)) {
    showSvcError(new Error('WebDAV URL must start with https:// — plain http would send your password and backup unencrypted.'));
    return false;
  }
  if (u) {
    try {
      const parsed = new URL(u);
      if (parsed.username || parsed.password) {
        showSvcError(new Error('WebDAV URL must not embed a username/password — enter them in the next steps so the password stays in the vault.'));
        return false;
      }
    } catch {
      showSvcError(new Error('WebDAV URL is not a valid URL.'));
      return false;
    }
  }
  await persistSetting('webdavUrl', u);
  if (!u) { showSvcNote('WebDAV backup cleared.'); return false; }
  const user = await emberPrompt('WebDAV username:', settingGet('webdavUser') || '');
  if (user == null) return false;
  await persistSetting('webdavUser', String(user).trim());
  const pass = await emberPrompt('WebDAV password (stored only in the encrypted vault; empty keeps the saved one):', '', 'password');
  if (pass == null) return false;
  if (pass) await secretsSet('webdavPass', pass);
  showSvcNote('WebDAV backup settings saved.');
  return true;
}
async function webdavCreds() {
  const url = String(settingGet('webdavUrl') || '');
  if (!url) {
    if (!(await webdavSettingsFlow())) return null;
  }
  const pass = await secretsGet('webdavPass').catch(() => null);
  return { url: String(settingGet('webdavUrl') || ''), user: String(settingGet('webdavUser') || ''), pass: pass || '' };
}
async function webdavUploadBackup() {
  const creds = await webdavCreds();
  if (!creds || !creds.url) return;
  const pass = await promptBackupPassphrase();
  if (pass == null) return;
  const envelope = await buildEncryptedBackupEnvelope(pass);
  const r = await apiPost('/api/net/webdav',
    { url: creds.url, method: 'PUT', user: creds.user, pass: creds.pass, body: JSON.stringify(envelope) });
  if (!r || !r.ok) throw new Error((r && r.error) || 'WebDAV upload failed.');
  showSvcNote('Encrypted backup uploaded to WebDAV (' + new URL(creds.url).hostname + '). ' +
    'It contains profile credentials and subscription URLs encrypted with your passphrase — keep the passphrase safe.');
}
async function webdavDownloadBackup() {
  const creds = await webdavCreds();
  if (!creds || !creds.url) return;
  const r = await apiPost('/api/net/webdav',
    { url: creds.url, method: 'GET', user: creds.user, pass: creds.pass });
  if (!r || !r.ok) throw new Error((r && r.error) || 'WebDAV download failed.');
  let data;
  try { data = JSON.parse(r.text); }
  catch { throw new Error('The WebDAV file is not an Ember backup (not JSON).'); }
  /* M-R11: WebDAV carries the ENCRYPTED envelope only — a
   * plain file on the DAV server must not transplant
   * settings (H-R5). Plain backups restore from a local
   * file the user picks, never from the network. */
  if (!data || typeof data !== 'object' || data.emberEncryptedBackup !== 1) {
    throw new Error('The WebDAV file is not an encrypted Ember backup — plain backups are refused over WebDAV. Upload an encrypted backup first, or restore the plain file locally.');
  }
  await applyBackupData(data);
}
/* ---------- DPI Lab strategy scan (BUILD 2047, item 11) ----------
 * The REAL Senpai-class scan, built from what already ships: for
 * each zapret strategy, start ciadpi with it (ByeDpiController —
 * which itself waits for the SOCKS to answer), run ONE small real
 * fetch through its SOCKS (127.0.0.1:20864) via the speedTest
 * bridge, record pass/fail + elapsed + the verbatim error, then
 * stop ciadpi before the next strategy. Sequential throughout.
 * Afterwards the previously running strategy is restored if the
 * lab was running; if it was stopped, the lab is left stopped.
 * No result is invented: a strategy that errors shows its error. */
const DPI_SCAN_URL = 'https://speed.cloudflare.com/__down?bytes=1000';
let dpiScanCancelRequested = false;
let dpiScanAbort = null;
function dpiScanResultText(label, r) {
  if (!r) return label + ' — not run';
  if (r.ok) return label + ' — works · ' + r.ms + ' ms';
  return label + ' — fails: ' + (r.error || 'unknown error');
}
async function scanDpiStrategies(onLine) {
  /* BUILD 2067 fix ADV7-4 (adversarial round-7 Low): claim
   * the scan on the controller synchronously at entry —
   * refusing a hop in use (owned OR shared Lab ciadpi) and
   * a second scan — so a V2Ray hop connect during the scan
   * refuses honestly instead of adopting the scan's ciadpi
   * and having the next stopVerified kill it under the
   * session. Released in the outer finally, after the
   * restore below, so the hop can never start into a
   * restore still in flight. */
  BYEDPI.beginDpiScan();
  try {
  const wasRunning = BYEDPI.running;
  const prevStrategy = BYEDPI.strategy;
  const results = [];
  dpiScanCancelRequested = false;
  dpiScanAbort = new AbortController();
  try {
    for (const s of ZAPRET_STRATEGIES) {
      /* ADV7-4 belt-and-braces: hop adoption refuses while
       * the scan flag is held, so a hop in use here means
       * ownership changed outside that door — stop
       * marching and never stop/restart ciadpi under it. */
      if (dpiScanCancelRequested || BYEDPI.hopInUse) {
        results.push({ id: s.id, label: s.label, ok: false,
          error: BYEDPI.hopInUse
            ? 'not run — ciadpi became the V2Ray ByeDPI hop'
            : 'not run — scan cancelled' });
        if (onLine) onLine(results[results.length - 1], results.slice());
        continue;
      }
      const t0 = Date.now();
      let r;
      try {
        // Adversarial fix (2047 review H2): the stop between
        // strategies must be VERIFIED at the service — a
        // surviving ciadpi would answer the next strategy's
        // fetch on the shared port (false pass) or make its
        // proc.start refuse (false fail). If it will not die,
        // the scan aborts honestly instead of marching on.
        if (BYEDPI.running && !(await BYEDPI.stopVerified())) {
          throw new Error('ciadpi did not stop — scan aborted rather than risk a false result for this strategy');
        }
        await BYEDPI.start(s.id); // start() itself waits for the SOCKS to answer
        const fr = await apiPost('/api/net/speed-test', { socksPort: BYEDPI.socksPort, url: DPI_SCAN_URL },
            undefined, { signal: dpiScanAbort.signal })
          .catch(e => ({ ok: false, error: dpiScanCancelRequested ? 'scan cancelled' : String(e.message || e) }));
        r = fr && fr.ok
          ? { ok: true, ms: Date.now() - t0 }
          : { ok: false, error: (fr && fr.error) || 'fetch through the ciadpi SOCKS failed' };
      } catch (e) {
        r = { ok: false, error: String(e.message || e) };
      } finally {
        /* ADV7-4: never stop ciadpi under a hop session. */
        try { if (BYEDPI.running && !BYEDPI.hopInUse) await BYEDPI.stopVerified(); } catch { /* verified stop attempted between strategies */ }
      }
      const entry = { id: s.id, label: s.label, ...r };
      results.push(entry);
      if (onLine) onLine(entry, results.slice());
    }
  } finally {
    // Restore the lab's previous state exactly: running strategy
    // back on, or stopped stays stopped. ADV7-4: never
    // restart a strategy under a hop session.
    if (wasRunning && prevStrategy && !BYEDPI.running && !BYEDPI.hopInUse) {
      try { await BYEDPI.start(prevStrategy); }
      catch (e) {
        if (onLine) onLine(null, results.slice(),
          'Restore of the previously running strategy (' + prevStrategy + ') failed: ' + (e.message || e));
      }
    }
  }
  return results;
  } finally {
    BYEDPI.endDpiScan();
  }
}

/* ---------- DPI Lab card (task 7) ---------- */
function wireDpiLabCard(card) {
  /* BUILD 2109 H-UI2: same-screen re-render keeps the DOM and
   * wireSettingsPage re-runs — replace any prior lab wrap by
   * id instead of appending a duplicate card every render. */
  const priorWrap2109 = card.querySelector('#dpi-lab-wrap');
  if (priorWrap2109) priorWrap2109.remove();
  const rows = [...card.querySelectorAll('.srow')];
  const first = rows.find(r => rowLabelOf(r) === 'DPI Strategy Lab');
  if (first) { const val = first.querySelector('.val'); if (val) makeToggle(val, 'dpiLabEnabled'); }
  // BUILD 2047 (item 11): the Senpai rows are no longer disabled —
  // they are the strategy scan's entry point, wired below once
  // the scan UI exists.
  const wrap = document.createElement('div');
  wrap.id = 'dpi-lab-wrap'; wrap.dataset.emberWired = '1';
  wrap.className = 'srow';
  wrap.style.display = 'block';
  wrap.innerHTML = '<div class="t">Strategy</div>' +
    '<div class="pchips" id="dpi-strats">' +
    ZAPRET_STRATEGIES.map((s, i) => '<span class="pchip' + (i === 0 ? ' sel' : '') + '">' + esc(s.label) + '</span>').join('') +
    '</div><div class="d" id="dpi-state" style="margin-top:6px"></div>' +
    '<div style="margin-top:8px"><button class="chipbtn o" data-action="dpi-toggle">' + (BYEDPI.running ? 'Stop' : 'Start') + '</button></div>' +
    '<div class="t" style="margin-top:12px">Strategy scan (Senpai)</div>' +
    '<div class="d">Starts each strategy in turn, fetches a real page through it, and reports works / fails per strategy.</div>' +
    '<div class="d" id="dpi-scan-results" style="margin-top:6px"></div>' +
    '<div style="margin-top:8px"><button class="chipbtn o" data-action="dpi-scan">Run strategy scan</button> ' +
    '<button class="chipbtn" data-action="dpi-scan-cancel" style="display:none">Cancel scan</button></div>';
  card.appendChild(wrap);
  let selected = ZAPRET_STRATEGIES.some(s => s.id === settingGet('dpiLabStrategy'))
    ? settingGet('dpiLabStrategy') : ((ZAPRET_STRATEGIES[0] || {}).id || null);
  wrap.querySelectorAll('#dpi-strats .pchip').forEach(c => {
    const s = ZAPRET_STRATEGIES.find(x => x.id === selected);
    c.classList.toggle('sel', !!s && c.textContent === s.label);
  });
  wireChipGroup(wrap.querySelector('#dpi-strats'), async name => {
    const s = ZAPRET_STRATEGIES.find(x => x.label === name);
    if (s) { selected = s.id; try { await persistSetting('dpiLabStrategy', s.id); } catch (e) { showSvcError(e); } }
  });
  const stateEl = wrap.querySelector('#dpi-state');
  const btn = wrap.querySelector('[data-action="dpi-toggle"]');
  const enabledNow2109 = () => settingGet('dpiLabEnabled') === true; const enabled = enabledNow2109();
  stateEl.textContent = BYEDPI.hopInUse
    ? 'Running as the V2Ray ByeDPI hop — disconnect V2Ray before starting or stopping the DPI Lab.'
    : BYEDPI.running
    ? 'Running — strategy ' + (BYEDPI.strategy || '') + ' · ciadpi SOCKS on 127.0.0.1:20864 (no TUN; point an app at it).'
    : (enabled ? 'Stopped. Start runs ciadpi with the chosen desync strategy.'
               : 'The DPI Lab is off — turn it on above first.');
  /* BUILD 2067 fix ADV8-2: the toggle button is disabled
   * WITH its reason while a hop rides ciadpi or a scan is
   * active (never a dead button); BYEDPI.toggle refuses
   * the same shapes at the controller door, so a tap that
   * races a state change still surfaces the honest error
   * toast instead of killing ciadpi under the hop or
   * being overridden by the scan. wireToggleBtn re-runs
   * after a scan so the button re-enables in place. */
  const wireToggleBtn = () => {
    btn.classList.remove('dis'); btn.title = ''; btn.style.cursor = '';
    if (btn.removeAttribute) btn.removeAttribute('aria-disabled');
    if (!enabledNow2109() && !BYEDPI.running) {
      disableWithReason(btn, 'The DPI Lab is off — turn it on above first (settings.dpiLabEnabled).');
    } else if (BYEDPI.hopInUse) {
      disableWithReason(btn, 'ciadpi is currently the V2Ray ByeDPI hop — disconnect V2Ray before starting or stopping the DPI Lab.');
    } else if (BYEDPI.dpiScanActive) {
      disableWithReason(btn, 'The DPI strategy scan is running — cancel the scan before starting or stopping the DPI Lab.');
    } else {
      btn.onclick = async () => {
        if (!enabledNow2109() && !BYEDPI.running) { showSvcError(new Error('The DPI Lab is off — turn it on above first.')); wireToggleBtn(); return; }
        try {
          await BYEDPI.toggle(selected);
          showSvcNote(BYEDPI.running ? 'DPI Lab running — ciadpi SOCKS on 127.0.0.1:20864.' : 'DPI Lab stopped.');
        } catch (e) { showSvcError(e); }
        render();
      };
    }
  };
  wireToggleBtn();
  /* BUILD 2047 (item 11): the strategy scan UI + the Senpai rows
   * as its entry point. No render() after a scan — render would
   * wipe the results; the state line is repainted in place. */
  const scanResultsEl = wrap.querySelector('#dpi-scan-results');
  const scanBtn = wrap.querySelector('[data-action="dpi-scan"]');
  const cancelBtn = wrap.querySelector('[data-action="dpi-scan-cancel"]');
  let dpiScanning = false;
  const paintScanResults = list => {
    scanResultsEl.innerHTML = list.map(e => {
      if (e && e.ok && typeof e.ms === 'number') {
        const cls = e.ms <= 120 ? 'ping-good' : (e.ms <= 399 ? 'ping-mid' : 'ping-bad');
        return '<div class="dpi-result"><span class="lbl">' + esc(e.label) + ' — works</span>' +
          pingChipHtml(e.ms) +
          '<button class="chipbtn o" data-dpi-use="' + esc(e.id) + '">Use</button></div>';
      }
      return '<div class="dpi-result"><span class="lbl">' + esc(dpiScanResultText(e.label, e)) + '</span></div>';
    }).join('');
    scanResultsEl.querySelectorAll('[data-dpi-use]').forEach(b => {
      b.onclick = async () => {
        selected = b.getAttribute('data-dpi-use');
        /* BUILD 2109 M-UI1: Use persists — a re-render/relaunch
         * keeps the chosen strategy, not the first chip. */
        try { await persistSetting('dpiLabStrategy', selected); } catch (e) { showSvcError(e); }
        const strat = ZAPRET_STRATEGIES.find(x => x.id === selected);
        wrap.querySelectorAll('#dpi-strats .pchip').forEach(c =>
          c.classList.toggle('sel', !!strat && c.textContent === strat.label));
        stateEl.textContent = 'Selected strategy: ' + (strat ? strat.label : selected) +
          ' — press Start to run it (ciadpi SOCKS on 127.0.0.1:20864).';
      };
    });
  };
  const startScan = async () => {
    if (dpiScanning) return;
    dpiScanning = true;
    scanBtn.classList.add('dis'); cancelBtn.style.display = ''; cancelBtn.classList.remove('dis');
    /* ADV8-2: disable the Lab toggle for the scan's
     * duration, with the reason — Cancel scan is the
     * honoured stop; the toggle re-enables below. */
    disableWithReason(btn, 'The DPI strategy scan is running — cancel the scan before starting or stopping the DPI Lab.');
    scanResultsEl.textContent = 'Scanning — each strategy is started, fetched through, and stopped in turn…';
    try {
      const list = await scanDpiStrategies((entry, all, note) => {
        if (entry) paintScanResults(all);
        if (note) scanResultsEl.innerHTML += '<div>' + esc(note) + '</div>';
      });
      if (list.length) paintScanResults(list);
    } catch (e) {
      scanResultsEl.textContent = 'Scan failed: ' + (e.message || e);
    }
    dpiScanning = false;
    scanBtn.classList.remove('dis'); cancelBtn.style.display = 'none';
    stateEl.textContent = BYEDPI.running
      ? 'Running — strategy ' + (BYEDPI.strategy || '') + ' · ciadpi SOCKS on 127.0.0.1:20864 (no TUN; point an app at it).'
      : 'Stopped.';
    btn.textContent = BYEDPI.running ? 'Stop' : 'Start';
    wireToggleBtn(); // ADV8-2: re-enable (or re-disable with reason) after the scan
  };
  if (!enabledNow2109() && !BYEDPI.running) {
    disableWithReason(scanBtn, 'The DPI Lab is off — turn it on above first (settings.dpiLabEnabled).');
  } else {
    scanBtn.style.cursor = 'pointer';
    scanBtn.onclick = () => { if (!enabledNow2109() && !BYEDPI.running) { showSvcError(new Error('The DPI Lab is off — turn it on above first.')); return; } startScan().catch(e => showSvcError(e)); };
    cancelBtn.style.cursor = 'pointer';
    cancelBtn.onclick = () => {
      dpiScanCancelRequested = true;
      cancelBtn.classList.add('dis');
      /* Immediate: abort the in-flight probe and stop ciadpi
       * now, not after the current strategy times out. */
      try { if (dpiScanAbort) dpiScanAbort.abort(); } catch {}
      try { if (BYEDPI.running && !BYEDPI.hopInUse) BYEDPI.stopVerified().catch(() => {}); } catch {}
    };
  }
  rows.forEach(r => {
    if (/senpai/i.test(rowLabelOf(r))) {
      const v = r.querySelector('.val');
      if (!v) return;
      if (!enabledNow2109() && !BYEDPI.running) {
        disableWithReason(v, 'The DPI Lab is off — turn it on above first (settings.dpiLabEnabled).');
        return;
      }
      v.textContent = 'Scan ›';
      v.style.cursor = 'pointer';
      v.onclick = e => { if (e && e.stopPropagation) e.stopPropagation(); wrap.scrollIntoView({ block: 'center' }); startScan().catch(() => {}); };
      bindSrowValRow(r, v, () => { wrap.scrollIntoView({ block: 'center' }); startScan().catch(() => {}); });
    }
  });
  rows.forEach(r => {
    if (/open the strategy lab/i.test(rowLabelOf(r))) {
      const v = r.querySelector('.val');
      if (v) {
        v.style.cursor = 'pointer';
        v.onclick = e => { if (e && e.stopPropagation) e.stopPropagation(); wrap.scrollIntoView({ block: 'center' }); };
        // FIX-ROUND3: the whole row scrolls to the lab, not just .val.
        bindSrowValRow(r, v, () => wrap.scrollIntoView({ block: 'center' }));
      }
    }
  });
}

/* ---------- Logs page (task 8) ---------- */
/* BUILD 2069 (Worker C): default source is the FULL
 * service.log on disk — the in-memory event stream showed
 * only 10 lines on the owner's PC. 'lantern' tails the
 * daemon's own lantern.log (scrubbed host-side); 'all' +
 * engine keys remain the live stream. */
let logsSource = 'service.log';
let logsFileCache = {};   // source -> {text, lines, totalLines, note}
let logsFetchSeq = 0;
async function fetchFileLog(source) {
  const seq = ++logsFetchSeq;
  try {
    if (source === 'service.log') {
      const r = await apiGet('/api/logs/service');
      if (seq !== logsFetchSeq) return;
      logsFileCache[source] = r && r.ok
        ? { text: r.text, lines: r.lines, totalLines: r.totalLines, truncated: r.truncated }
        : { text: '', lines: 0, note: (r && r.error) || 'service log unreadable' };
    } else if (source === 'lantern') {
      const r = await apiGet('/api/lantern/logs');
      if (seq !== logsFetchSeq) return;
      logsFileCache[source] = { text: (r && r.logs) || '', lines: (r && r.lines) || 0,
        truncated: !!(r && r.truncated), note: (r && r.note) || null, file: (r && r.file) || null };
    }
  } catch (e) {
    if (seq === logsFetchSeq) logsFileCache[source] = { text: '', lines: 0, note: String((e && e.message) || e) };
  }
  if (logsSource === source) fillLogs();
}
function logsHTML() {
  // BUILD 2060 win-fresh: no cs sample for Logs — the same Control
  // Deck language applies (rail + header + panels).
  return shellHTML('logs', `<div class="head"><div><div class="eyebrow">Tab &middot; Diagnostics</div><h1>Logs</h1><div class="hint">The full service.log on disk, the Lantern daemon log, and the live engine stream. Export/Copy save a scrubbed copy you can send.</div></div></div>
<div class="panel" style="flex:1;min-height:0;display:flex;flex-direction:column">
  <div class="rows" style="margin-top:0">
    <div class="krow"><div class="t"><div class="nm">Source</div><div class="d">Log sources received from the host event stream.</div></div>
    <div class="val"><span class="pchips" id="logs-srcs"></span></div></div>
    <div class="krow"><div class="t"><div class="nm">Lines</div><div class="d" id="logs-count">&mdash;</div></div>
    <div class="val"><button class="chipbtn" data-action="logs-clear">Clear</button> <button class="chipbtn" data-action="logs-copy">Copy log</button> <button class="chipbtn" data-action="logs-export">Export log</button> <button class="chipbtn o" data-action="logs-refresh">Refresh</button></div></div>
  </div>
  <div class="fieldbox" id="logs-view" style="white-space:pre-wrap;overflow:auto;flex:1;min-height:0;margin-top:14px;text-align:left;font-size:11.5px;line-height:1.5"></div>
</div>`);
}
/* BUILD 2102 privacy: live access lines name destinations — the
 * Logs view shows that traffic was accepted, never where to. */
function scrubAccessLines2102(text) {
  return String(text || '').split('\n').map(line =>
    /accepted\s+(tcp|udp):/i.test(line)
      ? line.replace(/accepted\s+(tcp|udp):\S+/i, 'accepted $1:[destination hidden]')
      : line).join('\n');
}
function fillLogs() {
  const scrub2102 = (text) => String(text || '').split('\n').map(line =>
        /accepted\s+(tcp|udp):/i.test(line)
          ? line.replace(/accepted\s+(tcp|udp):\S+/i, 'accepted $1:[destination hidden]')
          : line).join('\n');
  const view = document.getElementById('logs-view');
  if (!view) return;
  /* REPAIR 2092 (Low 6): Clear scope is honest per source.
   * The Lantern view is the daemon's own lantern.log file —
   * Ember does not clear it, so Clear is disabled there with
   * the reason on the button, instead of silently wiping the
   * in-memory buffers + service.log on disk. */
  const clearBtn = document.querySelector('[data-action="logs-clear"]');
  if (clearBtn) {
    const lantern = logsSource === 'lantern';
    clearBtn.disabled = lantern;
    clearBtn.title = lantern
      ? 'The Lantern daemon owns lantern.log — Ember does not clear it'
      : 'Clear ' + (logsSource === 'all' ? 'all in-memory logs and service.log on disk'
        : logsSource === 'service.log' ? 'the in-memory logs and service.log on disk'
        : 'the in-memory ' + logsSource + ' log');
    clearBtn.textContent = lantern ? 'Clear (daemon-owned)' : 'Clear';
  }
  /* BUILD 2109 M-UI3: Export/Copy name their scope — they used
   * to always export service.log whatever source was shown. */
  const exportBtn2109 = document.querySelector('[data-action="logs-export"]');
  const copyBtn2109 = document.querySelector('[data-action="logs-copy"]');
  if (exportBtn2109) exportBtn2109.textContent = 'Export ' + logsSource;
  if (copyBtn2109) copyBtn2109.textContent = 'Copy ' + logsSource;
  const count0 = document.getElementById('logs-count');
  if (logsSource === 'service.log' || logsSource === 'lantern') {
    const c = logsFileCache[logsSource];
    if (!c) {
      if (count0) count0.textContent = 'loading…';
      view.textContent = 'Loading ' + logsSource + '…';
      fetchFileLog(logsSource);
      return;
    }
    if (count0) count0.textContent = c.lines + ' line(s) from ' + logsSource +
      (c.totalLines && c.totalLines > c.lines ? ' (newest of ' + c.totalLines + ')' : '') +
      (c.truncated && !c.totalLines ? ' (tail)' : '') +
      (logsSource === 'lantern' ? ' — scrubbed' : '');
    view.textContent = scrub2102(c.text) || ('No ' + logsSource + ' lines yet' + (c.note ? ' — ' + c.note : '') + '.');
    view.scrollTop = view.scrollHeight;
    return;
  }
  const lines = LOGS.lines(logsSource === 'all' ? null : logsSource);
  const count = document.getElementById('logs-count');
  if (count) count.textContent = lines.length + ' line(s)' + (logsSource === 'all' ? ' across all sources' : ' from ' + logsSource);
  view.textContent = lines.length
    ? scrub2102(lines.map(e => (logsSource === 'all' && e.key ? '[' + e.key + '] ' : '') +
        new Date(e.ts).toLocaleTimeString() + '  ' + e.line).join('\n'))
    : 'No log lines received yet — connect an engine and they will appear here.';
  view.scrollTop = view.scrollHeight; // auto-scrollback: newest lines in view
}
function wireLogsPage() {
  const srcs = document.getElementById('logs-srcs');
  if (!srcs) return;
  const keys = ['service.log', 'lantern', 'all', ...LOGS.keys()];
  if (!keys.includes(logsSource)) logsSource = 'service.log';
  srcs.innerHTML = keys.map(k => '<span class="pchip' + (k === logsSource ? ' sel' : '') + '">' + esc(k) + '</span>').join('');
  wireChipGroup(srcs, name => { logsSource = name; fillLogs(); });
  const refresh = document.querySelector('[data-action="logs-refresh"]');
  if (refresh) refresh.onclick = () => {
    if (logsSource === 'service.log' || logsSource === 'lantern') {
      delete logsFileCache[logsSource];
    }
    fillLogs();
  };
  /* BUILD 2069 (Worker C): Export/Copy the service log — the
   * raw file sits in %ProgramData% under an elevated-owner
   * DACL the owner could not copy from Explorer. The host
   * returns a scrubbed copy (destinations/credentials removed,
   * host-log.js); Export saves it where he picks (Downloads
   * by default), Copy puts the scrubbed tail on the clipboard. */
  const displayedLogText2109 = () => {
    const view = document.getElementById('logs-view');
    return scrubAccessLines2102(view ? view.textContent : '');
  };
  const exportBtn = document.querySelector('[data-action="logs-export"]');
  if (exportBtn) exportBtn.onclick = async () => {
    try {
      if (logsSource !== 'service.log') {
        const r = await apiPost('/api/logs/export', { source: logsSource, text: displayedLogText2109() });
        if (r && r.cancelled) return;
        if (r && r.ok) showSvcNote(logsSource + ' log exported to ' + r.path + ' (' + r.lines + ' lines, scrubbed).');
        else showSvcNote('Log export failed: ' + ((r && r.error) || 'no answer from the host'));
        return;
      }
      const r = await apiPost('/api/logs/export', { source: 'service.log' });
      if (r && r.cancelled) return;
      if (r && r.ok) showSvcNote('service.log exported to ' + r.path + ' (' + r.lines + ' lines, scrubbed).');
      else showSvcNote('Log export failed: ' + ((r && r.error) || 'no answer from the host'));
    } catch (e) { showSvcNote('Log export failed: ' + (e.message || e)); }
  };
  const copyBtn = document.querySelector('[data-action="logs-copy"]');
  if (copyBtn) copyBtn.onclick = async () => {
    try {
      if (logsSource !== 'service.log') {
        const text = displayedLogText2109();
        await navigator.clipboard.writeText(text);
        showSvcNote(logsSource + ' log copied (' + text.split('\n').length + ' lines, scrubbed as shown).');
        return;
      }
      const r = await apiPost('/api/logs/export', { mode: 'text', source: 'service.log' });
      if (!r || !r.ok) { showSvcNote('Copy log failed: ' + ((r && r.error) || 'no answer from the host')); return; }
      await navigator.clipboard.writeText(r.text);
      showSvcNote('service.log copied (' + r.lines + ' lines, scrubbed) — paste it anywhere to send it.');
    } catch (e) { showSvcNote('Copy log failed: ' + (e.message || e)); }
  };
  const clear = document.querySelector('[data-action="logs-clear"]');
  /* REPAIR 2092 (Low 6): Clear is scoped to the selected
   * source and the note names exactly what was cleared.
   * 'all'/'service.log' clear the in-memory buffers AND the
   * on-disk service.log (+ .old) (the 2171 clear-all rule);
   * an engine source clears only its in-memory buffer, no
   * disk call; 'lantern' is daemon-owned — the button is
   * disabled (fillLogs) and this guard refuses if invoked.
   * A host-side failure is reported, not hidden. */
  if (clear) clear.onclick = async () => {
    if (logsSource === 'lantern') {
      showSvcNote('The Lantern daemon owns lantern.log — Ember does not clear it. Nothing was cleared.');
      return;
    }
    if (logsSource !== 'all' && logsSource !== 'service.log') {
      LOGS.clear(logsSource);
      showSvcNote('In-memory ' + logsSource + ' log cleared. No log file on disk was touched.');
      render();
      return;
    }
    LOGS.clear(undefined);
    logsFileCache = {};
    try {
      const r = await apiPost('/api/logs/clear', {});
      if (r && r.cleared) {
        showSvcNote('All in-memory logs and service.log on disk cleared.' +
          (logsSource === 'all' ? ' The Lantern daemon log file was not touched.' : ''));
      } else if (r && r.error) showSvcNote('In-memory logs cleared; service.log on disk could not be cleared: ' + r.error);
    } catch (e) { showSvcNote('In-memory logs cleared; service.log on disk could not be cleared: ' + (e.message || e)); }
    render();
  };
  fillLogs();
}

/* ---------- Settings page ---------- */
const DNS_PRESET_URLS = {
  'Global': 'https://8.8.8.8/dns-query', // BUILD 2063 (C-2)
  'Shecan': 'https://free.shecan.ir/dns-query',
  'Electro': '78.157.42.100,78.157.42.101',
  '403.online': '10.202.10.202,10.202.10.102',
  'RadarGame': '10.202.10.10,10.202.10.11',
  'Begzar': '185.55.226.26,185.55.225.25',
};
const ROUTING_PRESETS = { 'Global': 'global', 'Bypass LAN': 'bypass-lan', 'Bypass Iran': 'bypass-iran', 'Direct all': 'direct-all' };
const DOMAIN_STRATEGIES = ['AsIs', 'IPIfNonMatch', 'IPOnDemand'];
function selectChip(container, chip) {
  container.querySelectorAll('.pchip').forEach(c => c.classList.remove('sel', 'fill'));
  chip.classList.add('sel');
}
function wireChipGroup(container, onPick) {
  if (!container) return;
  container.querySelectorAll('.pchip').forEach(chip => {
    chip.style.cursor = 'pointer';
    chip.onclick = () => { selectChip(container, chip); onPick(chip.textContent.trim()); };
  });
}
function dnsPresetGroup() {
  return [...document.querySelectorAll('#app .pchips')]
    .find(g => [...g.querySelectorAll('.pchip')].some(c => c.textContent.trim() === 'Shecan')) || null;
}
function markDnsPresetSelection() {
  const group = dnsPresetGroup();
  if (!group) return;
  const preset = settingGet('dnsPreset');
  const remote = settingGet('remoteDns');
  let matched = false;
  group.querySelectorAll('.pchip').forEach(c => {
    const name = c.textContent.trim();
    let on = false;
    if (name === 'Global') on = preset === 'google';
    else if (name !== 'Custom' && DNS_PRESET_URLS[name]) on = preset === 'custom' && remote === DNS_PRESET_URLS[name];
    if (on) matched = true;
    c.classList.toggle('sel', on); c.classList.remove('fill');
  });
  const custom = [...group.querySelectorAll('.pchip')].find(c => c.textContent.trim() === 'Custom');
  if (custom) custom.classList.toggle('sel', preset === 'custom' && !matched);
}
function markLocalDnsSelection() {
  const group = [...document.querySelectorAll('#app .pchips')]
    .find(g => { const r = g.closest('.srow'); return r && /local dns/i.test(rowLabelOf(r)); });
  if (!group) return;
  const cur = settingGet('localDns');
  group.querySelectorAll('.pchip').forEach(c => {
    const n = c.textContent.trim();
    const on = (n === 'System' && !cur) || (n === 'Google' && cur === '8.8.8.8') || (n === 'Cloudflare' && cur === '1.1.1.1');
    c.classList.toggle('sel', on); c.classList.remove('fill');
  });
}

/* BUILD 2063 (W-F lows): Advanced-card rows for the HTTP
 * inbound port + mux xudp fields (injected, win-fresh srow
 * shape) so no settings key is write-only. */
function injectAdvancedRows() {
  const card = findCard('Advanced');
  if (!card || card.querySelector('#http-port-row')) return;
  const mkRow = (id, title, desc) => {
    const row = document.createElement('div');
    row.className = 'srow'; row.id = id;
    row.innerHTML = '<div><div class="t">' + title + '</div><div class="d">' + desc + '</div></div>' +
      '<span class="val" style="cursor:pointer"></span>';
    card.appendChild(row);
    return row;
  };
  const httpRow = mkRow('http-port-row', 'HTTP inbound port', 'Port for HTTP proxy clients when the HTTP inbound is on (Engine section)');
  const paintHttp = () => { httpRow.querySelector('.val').textContent = (Number(settingGet('httpPort')) || 10811) + ' ›'; };
  paintHttp();
  httpRow.style.cursor = 'pointer';
  httpRow.onclick = async () => {
    const v = await emberPrompt('HTTP inbound port (1024-65535, not the SOCKS port):', String(Number(settingGet('httpPort')) || 10811));
    if (v == null) return;
    const port = Number(v);
    if (!Number.isInteger(port) || port < 1024 || port > 65535 || port === (Number(settingGet('socksPort')) || 10808)) {
      showSvcError(new Error('HTTP inbound port must be 1024-65535 and different from the SOCKS port.'));
      return;
    }
    await persistSetting('httpPort', port); paintHttp();
    showSvcNote('HTTP inbound port ' + port + ' — applies on the next V2Ray connect.');
  };
  const xudpRow = mkRow('mux-xudp-row', 'Mux xudp concurrency', 'UDP multiplexing concurrency when Mux is on (0 = core default)');
  const paintXudp = () => { xudpRow.querySelector('.val').textContent = (Number(settingGet('muxXudpConcurrency')) || 0) + ' ›'; };
  paintXudp();
  xudpRow.style.cursor = 'pointer';
  xudpRow.onclick = async () => {
    const opts = [0, 4, 8, 16, 32];
    const cur = Number(settingGet('muxXudpConcurrency')) || 0;
    await persistSetting('muxXudpConcurrency', opts[(opts.indexOf(cur) + 1) % opts.length] || 0);
    paintXudp();
  };
  const udp443Row = mkRow('mux-udp443-row', 'Mux UDP/443 handling', 'What mux does with UDP/443 (QUIC) when Mux is on');
  const paint443 = () => { udp443Row.querySelector('.val').textContent = (settingGet('muxXudpProxyUdp443') || 'reject') + ' ›'; };
  paint443();
  udp443Row.style.cursor = 'pointer';
  udp443Row.onclick = async () => {
    const opts = ['reject', 'allow', 'skip'];
    const cur = settingGet('muxXudpProxyUdp443') || 'reject';
    await persistSetting('muxXudpProxyUdp443', opts[(opts.indexOf(cur) + 1) % opts.length]);
    paint443();
  };
}
/* BUILD 2064 (L-1): geo data row in the Routing card (win-fresh
 * srow shape, injected like injectAdvancedRows). User-initiated
 * only: nothing fetches until Update is clicked; the status line
 * is read from the host (bundled vs updated + date) and the copy
 * states the update applies on the next connect. Reset returns
 * to the bundled pair. */
function injectGeoRows() {
  const card = findCard('Routing');
  if (!card || card.querySelector('#geo-update-row')) return;
  const row = document.createElement('div');
  row.className = 'srow'; row.id = 'geo-update-row';
  row.innerHTML = '<div><div class="t">Geo data (geoip / geosite)</div>' +
    '<div class="d" id="geo-status-line">Checking geo data status…</div></div>' +
    '<span class="val" style="cursor:pointer">Re-download pinned ›</span>';
  card.appendChild(row);
  const resetRow = document.createElement('div');
  resetRow.className = 'srow'; resetRow.id = 'geo-reset-row';
  resetRow.innerHTML = '<div><div class="t">Reset geo data to bundled</div>' +
    '<div class="d">Deletes the updated geoip/geosite pair; the pair shipped with the app is used again from the next connect.</div></div>' +
    '<span class="val" style="cursor:pointer">Reset ›</span>';
  card.appendChild(resetRow);
  const line = row.querySelector('#geo-status-line');
  const paint = (st) => {
    if (!st) { line.textContent = 'Geo data status is unavailable in this build.'; return; }
    if (st.source === 'updated') {
      const when = st.updatedAt ? new Date(st.updatedAt).toISOString().slice(0, 10) : 'unknown date';
      line.textContent = 'Updated geo data ' + (st.version || '') + ' · downloaded ' + when +
        ' · applies on the next connect.';
    } else {
      line.textContent = st.detail || 'Bundled geo data is in use.';
    }
  };
  const refresh = async () => { try { paint(await apiGet('/api/geo/status')); } catch (e) { paint(null); } };
  refresh();
  let busy = false;
  const runUpdate = async () => {
    if (busy) return;
    busy = true;
    const val = row.querySelector('.val');
    const old = val.textContent;
    val.textContent = 'Updating…';
    line.textContent = 'Downloading the pinned geo data release (same version as bundled — a repair/re-verify, not newer data) and verifying it…';
    try {
      const st = await apiPost('/api/geo/update', {});
      paint(st);
      showSvcNote('Geo data re-downloaded and verified (' + (st.version || '') + ', pinned version)' +
        (st.coreTest === 'passed' ? ', verified by the Xray core' : '') +
        ' — it applies on the next connect.');
    } catch (e) {
      showSvcError(e);
      await refresh();
    } finally { busy = false; val.textContent = old; }
  };
  row.style.cursor = 'pointer';
  row.onclick = () => { runUpdate().catch(e => showSvcError(e)); };
  const runReset = async () => {
    if (busy) return;
    busy = true;
    try {
      const st = await apiPost('/api/geo/reset', {});
      paint(st);
      showSvcNote('Geo data reset to the bundled pair — it applies on the next connect.');
    } catch (e) { showSvcError(e); }
    finally { busy = false; }
  };
  resetRow.style.cursor = 'pointer';
  resetRow.onclick = () => { runReset().catch(e => showSvcError(e)); };
}
function wireSettingsPage() {
  injectGeoRows(); // BUILD 2064 (L-1): geo data update + reset rows
  injectRoutingRulesRow(); // BUILD 2063 (F-1): custom-rules row + editor in the Routing card
  injectPoolChainRow(); // BUILD 2063 (F-5): balancer pool + proxy chain panel
  injectAdvancedRows(); // BUILD 2063 (W-F): HTTP port + mux xudp rows
  // BUILD 2047 (item 4): wireEngineSection is NOT called here any
  // more — see wireControls. Calling it here rebuilt the engine
  // section after wireToggles and killed its toggle bindings.
  /* --- fieldboxes, bound by their row labels (task 3: not just the first) --- */
  document.querySelectorAll('#app .fieldbox').forEach(fb => {
    const row = fb.closest('.srow');
    const label = row ? rowLabelOf(row) : '';
    if (/remote dns/i.test(label)) {
      bindFieldbox(fb, () => settingGet('remoteDns'), async v => {
        await persistSetting('remoteDns', v);
        if (settingGet('dnsPreset') !== 'custom') await persistSetting('dnsPreset', 'custom');
        markDnsPresetSelection();
      });
    } else if (/local dns/i.test(label)) {
      bindFieldbox(fb, () => settingGet('localDns'), async v => {
        await persistSetting('localDns', v);
        markLocalDnsSelection();
      });
    } else if (/fallback dns/i.test(label)) {
      disableWithReason(fb, 'Not consumed separately: the config builder already appends Local DNS as the additional resolver.');
    }
  });
  /* --- chip groups --- */
  document.querySelectorAll('#app .pchips').forEach(group => {
    if (group.closest('.engine-section')) return;
    const row = group.closest('.srow');
    const rowLabel = row ? rowLabelOf(row) : '';
    const names = [...group.querySelectorAll('.pchip')].map(c => c.textContent.trim()).filter(Boolean);
    if (names.includes('Shecan')) {
      wireChipGroup(group, async name => {
        if (name === 'Custom') {
          await persistSetting('dnsPreset', 'custom');
          const i = fieldboxInput(/remote dns/i);
          if (i) i.focus();
          markDnsPresetSelection();
          return;
        }
        if (name === 'Global') {
          await persistSetting('dnsPreset', 'google');
          await persistSetting('remoteDns', DNS_PRESET_URLS.Global);
        } else if (DNS_PRESET_URLS[name]) {
          // The Iranian catalogue resolves through dnsPreset:'custom'
          // + remoteDns (profiles.js bakes in only google/cloudflare).
          await persistSetting('dnsPreset', 'custom');
          await persistSetting('remoteDns', DNS_PRESET_URLS[name]);
        }
        const i = fieldboxInput(/remote dns/i);
        if (i) i.value = settingGet('remoteDns');
        markDnsPresetSelection();
      });
      markDnsPresetSelection();
    } else if (/transport/i.test(rowLabel)) {
      const cur = settingGet('dnsTransport');
      group.querySelectorAll('.pchip').forEach(chip => {
        const n = chip.textContent.trim();
        chip.classList.toggle('sel', (n === 'DoH' && cur === 'doh') || (n === 'TCP' && (cur === 'tcp' || cur === 'udp')));
        chip.classList.remove('fill');
        if (n === 'DoH' || n === 'TCP') {
          chip.style.cursor = 'pointer';
          chip.onclick = async () => { selectChip(group, chip); await persistSetting('dnsTransport', n === 'DoH' ? 'doh' : 'tcp'); };
        } else {
          disableWithReason(chip, n + ' is not a transport the DNS resolver can emit — profiles.js resolveDnsServers supports DoH, UDP and TCP only.');
        }
      });
    } else if (/local dns/i.test(rowLabel)) {
      wireChipGroup(group, async name => {
        const v = name === 'Google' ? '8.8.8.8' : name === 'Cloudflare' ? '1.1.1.1' : '';
        await persistSetting('localDns', v);
        const i = fieldboxInput(/local dns/i);
        if (i) i.value = v;
        markLocalDnsSelection();
      });
      markLocalDnsSelection();
    } else if (names.some(n => n in ROUTING_PRESETS)) {
      const cur = settingGet('routingPreset');
      group.querySelectorAll('.pchip').forEach(c => {
        c.classList.toggle('sel', ROUTING_PRESETS[c.textContent.trim()] === cur);
        c.classList.remove('fill');
      });
      wireChipGroup(group, async name => { if (ROUTING_PRESETS[name]) await persistSetting('routingPreset', ROUTING_PRESETS[name]); });
    } else if (/capture mode/i.test(rowLabel)) {
      const isTun = settingGet('tunMode') !== false;
      group.querySelectorAll('.pchip').forEach(c =>
        c.classList.toggle('sel', /tun/i.test(c.textContent) === isTun));
      wireChipGroup(group, async name => {
        const tun = /tun/i.test(name);
        await persistSetting('tunMode', tun);
        // BUILD 2062 (H-7): Proxy mode sets the Windows system
        // proxy to the live SOCKS inbound (socks=127.0.0.1:<port>)
        // when a V2Ray engine reaches Connected — sysproxyOnWord
        // in this file — and restores the previous setting on
        // disconnect and on quit (quit-settle.js, last step).
        // TUN mode raises the bridge instead and leaves the
        // system proxy alone.
      });
    } else {
      group.querySelectorAll('.pchip').forEach(c => disableWithReason(c, 'This chip group is not bound to a setting in this build.'));
    }
  });
  /* --- chevron .val rows, per card --- */
  document.querySelectorAll('#app .srow').forEach(row => {
    if (['custom-rules-row', 'pool-chain-row', 'http-port-row', 'mux-xudp-row', 'mux-udp443-row', 'geo-update-row', 'geo-reset-row'].includes(row.id)) return; // BUILD 2064 (L-1) geo rows self-wired // BUILD 2063 (F-1/F-5/W-F): self-wired injected rows
    if (row.closest('.engine-section')) return; // wired by wireEngineSection
    const card = cardTitleOf(row);
    if (card === 'DPI Lab' || card === 'Logs') return; // dedicated wiring below
    const label = rowLabelOf(row);
    const l = label.toLowerCase();
    /* BUILD 2062 FIX (MATRIX-6): the 3-card "Show connection log"
     * row carries its value in .pval, not .val — the loop skipped
     * it entirely, so the #/logs branch below was unreachable and
     * the row was a dead control. Only this row falls back to
     * .pval: the other .pval rows (Language, Theme, Version, …)
     * are inert display values by design and stay unwired. */
    const val = row.querySelector('.val') || ((l === 'show connection log' || l === 'split tunneling' || l === 'window behaviour') ? row.querySelector('.pval') : null); // BUILD 2063 (O-2/W-F): these rows carry .pval
    if (!val || val.querySelector('.tgl') || val.querySelector('.pchip') || val.querySelector('.fieldbox') || val.querySelector('input')) return;
    const dis = r => disableWithReason(val, r);
    // FIX-ROUND3: go() binds BOTH the .val control and the whole
    // row to fn — the row is the natural click target. The val's
    // click stops propagation and the row handler ignores
    // val-origin clicks, so fn runs exactly once per click.
    // dis() rows deliberately get NO row action (their .val
    // carries the reason tooltip only).
    const go = fn => {
      val.style.cursor = 'pointer'; row.style.cursor = 'pointer';
      const run = () => { Promise.resolve().then(fn).catch(e => showSvcError(e)); };
      val.onclick = e => { if (e && e.stopPropagation) e.stopPropagation(); run(); };
      row.onclick = e => {
        if (e && e.target && e.target.closest && e.target.closest('.val')) return;
        run();
      };
    };
    /* BUILD 2063 (H-4): every dis() branch below was inventoried —
     * each named a label absent from every template (unreachable
     * backstop, several with now-false reasons: fragment/mux/HTTP
     * inbound all exist) and was REMOVED. Real rows are wired;
     * statement rows (Language/Theme/Version) carry no .val and
     * stay display-only. The final chevron guard remains. */
    if (/window behaviour/.test(l)) {
      const paintWb = () => { val.textContent = (settingGet('closeToTray') === true ? 'Minimize to tray' : 'Close app') + ' ›'; };
      paintWb();
      go(async () => { await persistSetting('closeToTray', settingGet('closeToTray') !== true); paintWb(); render(); });
    }
    else if (/check for updates/.test(l)) go(checkUpdate);
    else if (/split tunneling|per-app routing/.test(l)) {
      // BUILD 2063 (W-E, O-2): live per-app panel (win-fresh
      // styled, injected under the row). Default OFF.
      const paint = () => { val.textContent = perAppSummary() + ' ›'; };
      paint();
      go(async () => { togglePerAppPanel(row, paint); });
    }
    else if (/keyboard shortcut|launcher shortcuts/.test(l)) {
      // UI-S-B2 task 9: the global shortcut toggle — main registers
      // Ctrl+Alt+E (applyShortcut runs on every settings save too).
      const t = makeToggle(val, 'globalShortcut');
      const orig = t.onclick;
      // FIX-ROUND3: makeToggle already bound the whole row to
      // t.onclick AT CLICK TIME, so this wrap (with the
      // applyShortcut follow-up) is what row clicks run too.
      t.onclick = async () => { await orig(); await apiPost('/api/shortcut', { on: settingGet('globalShortcut') === true }); };
    }
    else if (/tunnel mtu/.test(l)) {
      // BUILD 2062 (B-1): a WORKING control. Cycles Automatic (the
      // TUN service default, 1400) → 1280 → 1400 → 1500; the value is
      // persisted as settings.tunnelMtu and forwarded at connect
      // time (controllers.js tun.start opts.mtu → tun-manager →
      // bridge -mtu → tunservice sessionMTU). Applies to the next
      // connect; a live tunnel keeps its MTU until reconnect.
      const MTU_CHOICES = [0, 1280, 1400, 1500];
      const mtuLabel = v => (v === 0 ? 'Automatic (1400)' : String(v));
      val.textContent = mtuLabel(Number(settingGet('tunnelMtu')) || 0) + ' ›';
      go(async () => {
        const cur = Number(settingGet('tunnelMtu')) || 0;
        const next = MTU_CHOICES[(MTU_CHOICES.indexOf(cur) + 1) % MTU_CHOICES.length];
        await persistSetting('tunnelMtu', next);
        val.textContent = mtuLabel(next) + ' ›';
      });
    }
    else if (/logs/.test(l) && card === 'Automation & diagnostics') go(() => { location.hash = '#/logs'; });
    else if (/show connection log/.test(l)) go(() => { location.hash = '#/logs'; });
    else if (/app lock/.test(l)) { /* wired by wireAppLockRows below */ }
    else if (/settings vault/.test(l)) { /* static status text, not a control */ }
    else if (/domain strategy/.test(l)) {
      val.textContent = settingGet('domainStrategy') + ' ›';
      val.style.cursor = 'pointer';
      const cycleDomainStrategy = async () => {
        const cur = settingGet('domainStrategy');
        const next = DOMAIN_STRATEGIES[(DOMAIN_STRATEGIES.indexOf(cur) + 1) % DOMAIN_STRATEGIES.length];
        await persistSetting('domainStrategy', next);
        val.textContent = next + ' ›';
      };
      val.onclick = async e => { if (e && e.stopPropagation) e.stopPropagation(); await cycleDomainStrategy(); };
      // FIX-ROUND3: this row has its own inline handler (not go) —
      // give it the same whole-row binding.
      bindSrowValRow(row, val, () => { cycleDomainStrategy().catch(e => showSvcError(e)); });
    }
    else if (/custom rules/.test(l)) go(() => openRoutingRulesEditor()); // BUILD 2063 (F-1)
    else if (/direct domains|direct ips|blocked domains|proxied domains/.test(l)) go(() => openRoutingRulesEditor()); // BUILD 2063 (F-1): facets of the same editor
    else if (/byedpi strategy/.test(l)) go(() => gotoSettingsCard('DPI Lab'));
    else if (/reconnect delay/.test(l)) {
      // BUILD 2062 (appearance/H-4): live — cycles 5/10/30/60 s.
      const opts = [5, 10, 30, 60];
      const paint = () => { val.textContent = (Number(settingGet('reconnectDelaySec')) || 10) + ' s ›'; };
      paint();
      go(async () => {
        const cur = Number(settingGet('reconnectDelaySec')) || 10;
        const next = opts[(opts.indexOf(cur) + 1) % opts.length];
        await persistSetting('reconnectDelaySec', next);
        paint();
      });
    }
    else if (/reconnect attempts/.test(l)) {
      // BUILD 2062 (appearance/H-4): live — cycles 1/3/5/10.
      const opts = [1, 3, 5, 10];
      const paint = () => { val.textContent = String(Number(settingGet('reconnectAttempts')) || 3) + ' ›'; };
      paint();
      go(async () => {
        const cur = Number(settingGet('reconnectAttempts')) || 3;
        const next = opts[(opts.indexOf(cur) + 1) % opts.length];
        await persistSetting('reconnectAttempts', next);
        paint();
      });
    }
    else if (/custom dns hosts/.test(l)) {
      // BUILD 2062 (appearance/H-4, O-4): the editor for settings.dnsHosts.
      const paint = () => {
        const list = settingGet('dnsHosts') || [];
        val.textContent = (list.length ? list.length + ' host' + (list.length === 1 ? '' : 's') : 'None') + ' ›';
      };
      paint();
      go(async () => { await editDnsHosts(); paint(); });
    }
    else if (/^username$/.test(l)) {
      val.textContent = (settingGet('lanAuthUser') || 'Not set') + ' ›';
      go(async () => {
        const u = await emberPrompt('LAN proxy username:', settingGet('lanAuthUser') || '');
        if (u == null) return;
        await persistSetting('lanAuthUser', u.trim());
        val.textContent = (u.trim() || 'Not set') + ' ›';
        showSvcNote('LAN username saved — applies on the next V2Ray connect (with LAN sharing on).');
      });
    }
    else if (/^password$/.test(l)) {
      secretsHas('lanAuthPass').then(h => { val.textContent = h ? 'Set ›' : 'Not set ›'; }).catch(() => {});
      go(async () => {
        const p = await emberPrompt('LAN proxy password (stored only in the encrypted vault):', '', 'password');
        if (p == null) return;
        await secretsSet('lanAuthPass', p);
        val.textContent = p ? 'Set ›' : 'Not set ›';
        showSvcNote('LAN password ' + (p ? 'saved to the vault' : 'cleared') + ' — applies on the next V2Ray connect.');
      });
    }
    else if (/^subscriptions$/.test(l)) go(() => { location.hash = '#/v2ray'; });
    else if (/subscription refresh interval/.test(l)) {
      // UI-S-B2 task 5: cycle 6/12/24/48 h (settings.subRefreshHours).
      const opts = [6, 12, 24, 48];
      val.textContent = (settingGet('subRefreshHours') || 24) + ' h ›';
      val.style.cursor = 'pointer';
      const cycleSubRefresh = async () => {
        const cur = Number(settingGet('subRefreshHours') || 24);
        const next = opts[(opts.indexOf(cur) + 1) % opts.length] || 24;
        await persistSetting('subRefreshHours', next);
        val.textContent = next + ' h ›';
        showSvcNote('Subscription refresh interval: ' + next + ' h (used by the on-launch refresh).');
      };
      val.onclick = async e => { if (e && e.stopPropagation) e.stopPropagation(); await cycleSubRefresh(); };
      // FIX-ROUND3: inline val handler — same whole-row binding.
      bindSrowValRow(row, val, () => { cycleSubRefresh().catch(e => showSvcError(e)); });
    }
    else if (/regenerate device id/.test(l)) {
      // UI-S-B2 task 5: mint a fresh random UUID into settings.hwid.
      go(async () => {
        const id = (crypto.randomUUID ? crypto.randomUUID() : 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, c => {
          const r = Math.random() * 16 | 0; return (c === 'x' ? r : (r & 0x3 | 0x8)).toString(16);
        }));
        await persistSetting('hwid', id);
        showSvcNote('Device ID regenerated — new subscriptions will inherit it; existing ones keep their own.');
        render();
      });
    }
    else if (/device id/.test(l)) {
      // UI-S-B2 task 5: the global HWID (default x-hwid for new
      // subscriptions; sent only via a subscription's own hwid).
      val.textContent = (settingGet('hwid') || 'Not set') + ' ›';
      go(async () => {
        const v = await emberPrompt('Device ID (HWID) — the default for new subscriptions, sent as the x-hwid header when a subscription carries it:', settingGet('hwid') || '');
        if (v == null) return;
        await persistSetting('hwid', v.trim());
        val.textContent = (v.trim() || 'Not set') + ' ›';
      });
    }
    else if (/back up v2ray data/.test(l)) go(exportBackup);
    else if (/restore v2ray data/.test(l)) go(importBackup);
    else if (/ember backup/.test(l)) go(exportBackup);
    else if (/backup & restore/.test(l)) {
      val.style.cursor = 'pointer';
      const openBackupMenu = () => showMenu(val, [
        { label: 'Export backup…', fn: () => { exportBackup().catch(e => showSvcError(e)); } },
        { label: 'Export encrypted backup (with credentials)…', fn: () => { exportEncryptedBackup().catch(e => showSvcError(e)); } },
        { label: 'Import backup…', fn: () => { importBackup().catch(e => showSvcError(e)); } },
        { label: 'Upload encrypted backup to WebDAV…', fn: () => { webdavUploadBackup().catch(e => showSvcError(e)); } },
        { label: 'Download backup from WebDAV…', fn: () => { webdavDownloadBackup().catch(e => showSvcError(e)); } },
        { label: 'WebDAV settings…', fn: () => { webdavSettingsFlow().catch(e => showSvcError(e)); } },
      ]);
      val.onclick = e => { if (e && e.stopPropagation) e.stopPropagation(); openBackupMenu(); };
      // FIX-ROUND3: inline val handler — the whole row opens the
      // same menu (still anchored to .val).
      bindSrowValRow(row, val, openBackupMenu);
    }
    else if (/quarantine/.test(l)) {
      // BUILD 2047 (item 4): this row was mis-bound as the
      // sweepAutoCut TOGGLE (UI-S-B2 task 4) — a row labelled
      // "Quarantine list" flipped an invisible setting instead
      // of opening the list. The list itself is real: quarantined
      // configs are badged on the V2Ray page and restorable
      // from each config's ⋮ menu, so the row goes there.
      // BUILD 2060: the ping sweep that set quarantines is
      // removed (owner order — global ping is gone).
      // Stored quarantined configs stay restorable from this row.
      go(() => { location.hash = '#/v2ray'; showSvcNote('Quarantined configs are badged on the V2Ray page — restore one from its ⋮ menu.'); });
    }
    else if (/run sni scan/.test(l)) {
      /* BUILD 2109 L-UI2: the row says Run — it runs. Opens the
       * DPI Lab card and starts its strategy scan; if the Lab
       * is off it says so instead of silently just navigating. */
      go(() => {
        gotoSettingsCard('DPI Lab');
        setTimeout(() => {
          const scanBtn2109 = document.querySelector('[data-action="dpi-scan"]');
          if (settingGet('dpiLabEnabled') !== true) {
            showSvcError(new Error('The DPI Lab is off — turn it on in the DPI Lab card, then tap Run SNI scan again. Nothing was scanned.'));
            return;
          }
          if (scanBtn2109) scanBtn2109.click();
        }, 350);
      });
    }
    else if (/ralysnd ember for windows/.test(l)) { if (meta.version) val.textContent = meta.version; }
    else if (val.querySelector('.chev') || /›/.test(val.textContent)) dis('Nothing to open here in this build.');
  });
  /* --- dedicated cards --- */
  const logsCard = findCard('Logs');
  if (logsCard) logsCard.querySelectorAll('.val').forEach(v => {
    v.style.cursor = 'pointer';
    v.onclick = e => { if (e && e.stopPropagation) e.stopPropagation(); location.hash = '#/logs'; };
    // FIX-ROUND3: the whole Logs-card row navigates, not just .val.
    bindSrowValRow(v.closest('.srow'), v, () => { location.hash = '#/logs'; });
  });
  const dpiCard = findCard('DPI Lab');
  if (dpiCard) wireDpiLabCard(dpiCard);
  wireAppLockRows().catch(() => {});
  // "Send problem report" (UI-S-B2 task 6) — builds the secret-free
  // report and saves it via the main-process save dialog.
  document.querySelectorAll('#app .sendbtn').forEach(b => {
    b.style.cursor = 'pointer';
    b.onclick = () => { saveProblemReport().catch(e => showSvcError(e)); };
  });
  /* BUILD 2062 (appearance/H-4): the App card's Window behaviour
   * value is derived from closeToTray — Tray when the window hides
   * to the tray, "Close app" when closing quits. */
  const wb = document.getElementById('settings-window-behaviour');
  if (wb) wb.textContent = settingGet('closeToTray') ? 'Tray' : 'Close app';
}

/* ---------- problem report (UI-S-B2 task 6) ----------
 * Secret exclusion is structural: the report carries the app
 * version, a host snapshot (this app process, plus the live
 * engine words the renderer itself holds), per-engine state words, the
 * selected profile's NAME + PROTOCOL ONLY (never its link,
 * address credentials, params or keys), settings keys with values
 * EXCLUDING anything secret (vault contents are never read here;
 * lanAuthUser is a username, the password is vault-only and never
 * included), and the logs.
 * BUILD 2056 (WS-C): the logs are COMPLETE problem capture —
 * PER-SOURCE sections (C1), the shell/service log FIRST via the
 * read-only shell.logTail verb (C2), each section printing its
 * retained problem-class lines before its access-capped general
 * tail (C3). The 2055 shape — every source merged into one pool
 * and sliced to the last 200 — let xray access spam evict every
 * decisive line from the owner's own report; it is gone. */
const REPORT_SECRET_KEY_RE = /pass|secret|token|key|hwid|session|bearer|cookie|signature|auth|credential|private|psk|uuid/i; // L-R1 widened
/* BUILD 2056 (WS-C, C3): one report log section — a "Problems"
 * block first (the source's problem-class lines, retained
 * separately so access spam cannot evict them), then a "Recent
 * lines" block (the general tail, access class capped). Entries
 * are renderer {ts, line} objects or plain host strings (the
 * service.log tail's lines bear their own ISO prefix). */
/* BUILD 2063 (M-5): log sections are NOT verbatim any more —
 * destination hosts/IPs and credential-shaped tokens are
 * scrubbed before a line enters the report, so the Settings
 * copy can honestly say names/types only. Engine error words,
 * timestamps and ports survive; who the user connected to
 * does not. BUILD 2070 (S-1 variant): this was the same
 * fail-open TLD-allowlist class as the host export scrub,
 * only weaker — now the identical fail-closed rules as
 * host-log.js scrubLogLineForExport (deny-by-default dotted
 * tokens, auth schemes, profile paths, SID/UNC, all IPv6),
 * self-contained inside the function for the report harness
 * that extracts it. Keep the two copies in lockstep; the
 * build2070 suite pins both against one corpus. BUILD 2071
 * (T-2): assignment rules before userinfo, auth/passphrase/
 * credential/key stems + compound keys, same as host. */
function scrubReportLogLine(text) {
  /* BUILD 2084 (freeze): compile the scrub machinery ONCE
   * and reuse it — rebuilding ~50 huge regexes per call
   * froze the window on every report/export line. The
   * machinery is stateless across calls (every /g regex
   * runs through String.replace, which resets lastIndex;
   * the pending scan resets its own). */
  if (scrubReportLogLine._run2084) return scrubReportLogLine._run2084(text);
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
    /* BUILD 2084 (freeze): monolithic rePending GONE (compile
     * + match both froze the window); pendingMatch2084 below
     * implements the same PENDING_TAIL grammar procedurally. */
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
    let sliceStart2092 = Date.now();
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
    /* REPAIR 2092 (lane C, M2): time-budget yield (4 ms), not
     * every 10 lines (~186 ms cold slices). Mirror of host-log. */
    if (Date.now() - sliceStart2092 >= 4) { yield; sliceStart2092 = Date.now(); }
      const own = pendingLabelOf(line);
      if (own) pending = own;
      else if (!line.trim() || keptDiagnostic) { /* retain pending */ }
      else pending = null;
    }
    return outLines.join('\n');
  }
  scrubReportLogLine._run2084 = (t) => {
    const gen = scrubGen2084(t);
    let step = gen.next();
    while (!step.done) step = gen.next();
    return step.value;
  };
  scrubReportLogLine._runAsync2084 = async (t) => {
    const gen = scrubGen2084(t);
    let step = gen.next();
    while (!step.done) {
      await new Promise((r) => setTimeout(r, 0));
      step = gen.next();
    }
    return step.value;
  };
  return scrubReportLogLine._run2084(text);
}
function reportLogLineText(e) {
  if (typeof e === 'string') return scrubReportLogLine(e);
  return new Date(e.ts).toISOString() + '  ' + scrubReportLogLine(e.line);
}
/* BUILD 2084 (freeze): report building yields every 25
 * scrubbed lines — the sync loop froze the renderer for
 * seconds (daily report at boot included). */
async function pushReportLogSection(lines, title, problems, recent) {
  lines.push('--- ' + title + ' ---');
  lines.push('Problems:');
  if (problems.length) {
    let n = 0;
    let sliceStart = Date.now();
    for (const e of problems) {
      lines.push('  ' + reportLogLineText(e));
      if (++n % 5 === 0 && Date.now() - sliceStart >= 4) {
        await new Promise((r) => setTimeout(r, 0)); sliceStart = Date.now();
      }
    }
  } else lines.push('  (none)');
  lines.push('Recent lines:');
  if (recent.length) {
    let n = 0;
    let sliceStart = Date.now();
    for (const e of recent) {
      lines.push('  ' + reportLogLineText(e));
      if (++n % 5 === 0 && Date.now() - sliceStart >= 4) {
        await new Promise((r) => setTimeout(r, 0)); sliceStart = Date.now();
      }
    }
  } else lines.push('  (none)');
  lines.push('');
}
/* BUILD 2083 (D1): diagnostic summary mirror of host-log.js
 * diagnosticSummaryLines — allowlisted fields only (counts,
 * engine/stage vocabulary, status codes, numeric values,
 * timestamps); no destinations/credentials/free text. */
function diagnosticSummaryLines(rawLines) {
  const lines = Array.isArray(rawLines) ? rawLines : [];
  const out = ['--- diagnostic summary (allowlisted fields only) ---'];
  const stamps = [];
  for (const l of lines) {
    const m = /^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})/.exec(String(l));
    if (m) stamps.push(m[1]);
  }
  out.push('log lines: ' + lines.length +
    (stamps.length ? ' \u00b7 time range: ' + stamps[0] + ' .. ' +
      stamps[stamps.length - 1] : ''));
  for (const engine of ['v2ray', 'mozilla', 'lantern']) {
    out.push(engine + ' FAILED count: ' + lines.filter((l) =>
      String(l).includes('FAILED engine=' + engine)).length);
  }
  const stages = ['tun-service-start', 'tun-settings', 'core-tun-on',
    'wait-core-tun', 'traffic-proof'].filter((s) =>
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
  out.push('tun-residue values: ' + (nums(/tun-residue=(\d+)/g).join(', ') || 'none'));
  out.push('adapter indices: ' + (nums(/\bindex=(\d+)\b/g).join(', ') || 'none'));
  out.push('socks ports: ' + (nums(/socksPort=(\d+)/g).join(', ') || 'none'));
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
async function buildProblemReport() {
  const lines = [];
  lines.push('Ralysnd Ember — problem report');
  lines.push('Generated: ' + new Date().toISOString());
  lines.push('App version: ' + (meta.version || 'unknown') + ' · platform: ' + (meta.platform || 'unknown'));
  /* BUILD 2086: name the build in every report — the app
   * version alone did not identify which build produced it. */
  lines.push('Build: 2109');
  lines.push('');
  /* BUILD 2050 SCAN R2-02: there is no service whose state this
   * could report — in 2049 a service.state event fed the
   * renderer's last-service-state global; the 2050 host emits no such event, so
   * the old line painted 'Service: unknown' forever. The host
   * truth, derived from the state surface the renderer actually
   * holds: the host IS this app process (this report is built
   * inside it), and the engines not currently idle are named
   * from engineState's own words (full words listed below). */
  const notIdle = ENGINES.filter(e => engineState.get(e) !== 'Idle');
  lines.push('Ember host: this app process; engines not idle: ' +
    (notIdle.length ? notIdle.join(', ') : 'none'));
  lines.push('');
  lines.push('Engines:');
  for (const e of ENGINES) lines.push('  ' + e + ': ' + engineState.get(e));
  lines.push('');
  const p = selectedProfile();
  lines.push('Selected profile: ' + (p ? (p.name + ' (' + (p.protocol || '?') + ')') : 'none'));
  lines.push('');
  lines.push('Settings:');
  const s = store.settings || {};
  for (const k of Object.keys(s).sort()) {
    if (REPORT_SECRET_KEY_RE.test(k)) { lines.push('  ' + k + ': [excluded]'); continue; }
    lines.push('  ' + k + ': ' + JSON.stringify(s[k]));
  }
  lines.push('');
  lines.push('Logs (per source):');
  lines.push('');
  /* BUILD 2056 (WS-C, C2): the shell / service log FIRST — the
   * shell's own decisive lines (shell.log writes, host records)
   * live only in service.log and never entered the 2055 report
   * at all. A failed tail read degrades to a named line in this
   * section, never a failed report. */
  let shellTail = null, shellTailError = null;
  try { shellTail = await svc('shell.logTail', {}); }
  catch (e) { shellTailError = e; }
  if (shellTail && !shellTail.error) {
    const rawTail = [...(shellTail.problems || []), ...(shellTail.recent || [])]
      .map((e) => (typeof e === 'string' ? e : String((e && e.line) || '')));
    if (typeof diagnosticSummaryLines === 'function') {
      for (const s of diagnosticSummaryLines(rawTail)) lines.push(s);
    }
    lines.push('');
    await pushReportLogSection(lines, 'Shell / service log', shellTail.problems || [], shellTail.recent || []);
  } else {
    lines.push('--- Shell / service log ---');
    lines.push('  (the service log could not be read: ' +
      ((shellTail && shellTail.error) ||
        (shellTailError && shellTailError.message) || 'no answer from the host') + ')');
    lines.push('');
  }
  /* C1: one section per engine log source present — built from
   * LogsController's per-source buffers, never merged-then-sliced. */
  const logKeys = LOGS.keys();
  if (!logKeys.length) lines.push('  (no engine log lines received this session)');
  for (const k of logKeys) {
    await pushReportLogSection(lines, k, LOGS.problemLines(k), LOGS.recentLines(k));
  }
  return lines.join('\n');
}
/* BUILD 2062 (appearance-C, M-1): "Export diagnostics" is a real
 * button now — it saves the same secret-free report the problem
 * report builds (buildProblemReport: engine states, redacted
 * settings, log tails; no credentials, no configs) through the
 * existing save-dialog path, as ember-diagnostics.txt. User
 * initiated, minimal, nothing recorded anywhere. */
async function exportDiagnostics() {
  const r = await apiPost('/api/reports/save-text', { suggestedName: 'ember-diagnostics.txt', text: await buildProblemReport() });
  if (!r || r.cancelled) return;
  if (!r.ok) throw new Error(r.error || 'Saving the diagnostics export failed.');
  showSvcNote('Diagnostics saved to ' + r.path + '.');
}
async function saveProblemReport() {
  const r = await apiPost('/api/reports/save-text', { suggestedName: 'ember-problem-report.txt', text: await buildProblemReport() });
  if (!r || r.cancelled) return;
  if (!r.ok) throw new Error(r.error || 'Saving the problem report failed.');
  showSvcNote('Problem report saved to ' + r.path + '.');
}
/* Daily report (task 6): when dailyProblemReport is on, at boot
 * write today's report via ember:saveDailyReport once per date
 * (store.lastDailyReportDate is the bookkeeping). */
async function maybeDailyReport() {
  if (settingGet('dailyProblemReport') !== true) return;
  const today = new Date().toISOString().slice(0, 10);
  if (store.lastDailyReportDate === today) return;
  const r = await apiPost('/api/reports/daily', { date: today, text: await buildProblemReport() }).catch(() => null);
  if (r && r.ok) {
    store.lastDailyReportDate = today;
    await storeSet('lastDailyReportDate', today);
  }
}

function fmtBytes(n) {
  n = Number(n) || 0;
  /* BUILD 2062 (appearance, L-1): the win-fresh samples render session
   * traffic in MB ("Session 0 MB up / 0 MB down") — zero bytes reads
   * "0 MB", not "0 B". Small nonzero values keep their B/KB form. */
  if (n === 0) return '0 MB';
  if (n < 1024) return n + ' B';
  if (n < 1024 * 1024) return (n / 1024).toFixed(1) + ' KB';
  if (n < 1024 * 1024 * 1024) return (n / 1024 / 1024).toFixed(1) + ' MB';
  return (n / 1024 / 1024 / 1024).toFixed(2) + ' GB';
}
/* ---------- speed test (UI-S-B2 task 3a) ----------
 * For the CONNECTED v2ray config: measure through its live SOCKS
 * port directly. For any other v2ray profile: a start–stop cycle —
 * build its config on the dedicated scratch SOCKS port, start xray
 * under the scratch proc name 'xray-speedtest' via the service,
 * wait for the port, measure, and ALWAYS stop in a finally. The
 * download runs in main (net:speedTest) through the session proxy. */
const SPEED_TEST_URL = 'https://speed.cloudflare.com/__down?bytes=2000000';
/* BUILD 2047 (item 6): the scratch port is 10809, dedicated to
 * the speed test: every other port in the shell is taken by 10808
 * (V2Ray), 10810 (Mozilla), 20862 (sing-box), 20864 (ciadpi),
 * 10820 (Mozilla dashboard) and the per-session Xray metrics port —
 * 10809 is none of them. */
const SPEED_TEST_PORT = 10809;
async function speedTestProfile(p) {
  const live = liveProfileSession(p);
  if (live) {
    /* ADV9-1 audit: cfg-missing fallback is face-aware too
     * (a sing-box live ctrl never falls back to 10808). */
    const port = v2rayFaceSocksPort(live.ctrl === CTRLS.singbox ? 'singbox' : 'v2ray', live.ctrl);
    return apiPost('/api/net/speed-test', { socksPort: port, url: SPEED_TEST_URL });
  }
  if (!['vless', 'vmess', 'trojan', 'ss', 'socks',
    EP.CUSTOM_PROTOCOL, EP.CUSTOM_OUTBOUND_PROTOCOL].includes(p.protocol)) {
    throw new Error('Speed test runs on the Xray engine — "' + p.name + '" (' + p.protocol + ') cannot be speed-tested.');
  }
  const { exePath } = window.EmberControllers;
  /* BUILD 2064 (M-1): a full custom config speed-tests
   * verbatim (+ proof SOCKS on the scratch port). */
  const cfg = p.protocol === EP.CUSTOM_PROTOCOL
    ? EP.buildCustomXrayConfig(p, { socksPort: SPEED_TEST_PORT }).config
    : EP.buildXrayConfig(p, {
      dnsHosts: settingGet('dnsHosts') || [],
      socksPort: SPEED_TEST_PORT,
      remoteDns: settingGet('remoteDns'), domainStrategy: settingGet('domainStrategy'),
      routingPreset: settingGet('routingPreset'), sniffing: settingGet('sniffing'),
      fakeDns: settingGet('fakeDns'), dnsPreset: settingGet('dnsPreset'),
      dnsTransport: settingGet('dnsTransport'), localDns: settingGet('localDns'),
      listenAddress: settingGet('listenAddress'), trafficAccounting: false,
    });
  const name = 'xray-speedtest';
  try {
    await svc('proc.start', { name, exe: exePath('xray', 'xray.exe'),
      args: ['run', '-config', 'stdin:'], stdin: true });
    await window.EmberControllers.feedConfig(name, JSON.stringify(cfg, null, 1));
    await window.EmberControllers.waitSocksAnswer(SPEED_TEST_PORT, 15000);
    return await apiPost('/api/net/speed-test', { socksPort: SPEED_TEST_PORT, url: SPEED_TEST_URL });
  } finally {
    try { await svc('proc.stop', { name }); } catch {}
  }
}
/* ---------- DNS ping (per-config, Android 2149 discipline) ----------
 * Reference logic (src2 xray_controller.testDnsPings, the proven
 * host): a config's DNS servers are probed THROUGH that config —
 * when the config IS the live one, the probes ride the live
 * tunnel's own SOCKS; otherwise they ride a THROWAWAY instance
 * of the config (the testSpeed discipline above — the active
 * connection is never disturbed), and the scratch core is always
 * stopped in a finally. The pre-2048 Windows shape instead
 * DISABLED the button for every non-connected config; the
 * enumeration's "connect first" reason was therefore only half
 * the proven behaviour. Non-Xray profiles have no scratch
 * instance to ride, so for them (when not live) the inspector
 * keeps the button disabled with the true reason. */
async function dnsPingProfile(p, dnsChain) {
  /* BUILD 2102: no invented plain-DNS fallback — probe the chain's
   * own plain server or the configured local DNS, else refuse. */
  const dnsServer = (dnsChain || []).find(s => /^\d{1,3}(\.\d{1,3}){3}$/.test(s)) ||
    (/^\d{1,3}(\.\d{1,3}){3}$/.test(String(settingGet('localDns') || '')) ? String(settingGet('localDns')) : null);
  if (!dnsServer) throw new Error('DNS ping needs a plain DNS server in the chain — this config is DoH-only, so there is no plain server to probe.');
  const live = liveProfileSession(p);
  if (live) {
    /* ADV9-1 audit: cfg-missing fallback is face-aware too
     * (a sing-box live ctrl never falls back to 10808). */
    const port = v2rayFaceSocksPort(live.ctrl === CTRLS.singbox ? 'singbox' : 'v2ray', live.ctrl);
    const r = await apiPost('/api/net/dns-probe', { socksHost: '127.0.0.1', socksPort: port, dnsServer })
      .catch(e => ({ ok: false, error: String(e.message || e) }));
    return { r, dnsServer };
  }
  if (!['vless', 'vmess', 'trojan', 'ss', 'socks',
    EP.CUSTOM_PROTOCOL, EP.CUSTOM_OUTBOUND_PROTOCOL].includes(p.protocol)) {
    throw new Error('"' + p.name + '" (' + p.protocol + ') has no Xray scratch instance to probe through — connect it first.');
  }
  const { exePath } = window.EmberControllers;
  /* BUILD 2064 (M-1): DNS probe rides the verbatim config's
   * own routing (the probe enters via the proof SOCKS). */
  const cfg = p.protocol === EP.CUSTOM_PROTOCOL
    ? EP.buildCustomXrayConfig(p, { socksPort: SPEED_TEST_PORT }).config
    : EP.buildXrayConfig(p, {
      dnsHosts: settingGet('dnsHosts') || [],
      socksPort: SPEED_TEST_PORT,
      remoteDns: settingGet('remoteDns'), domainStrategy: settingGet('domainStrategy'),
      routingPreset: settingGet('routingPreset'), sniffing: settingGet('sniffing'),
      fakeDns: settingGet('fakeDns'), dnsPreset: settingGet('dnsPreset'),
      dnsTransport: settingGet('dnsTransport'), localDns: settingGet('localDns'),
      listenAddress: settingGet('listenAddress'), trafficAccounting: false,
    });
  const name = 'xray-speedtest';
  try {
    await svc('proc.start', { name, exe: exePath('xray', 'xray.exe'),
      args: ['run', '-config', 'stdin:'], stdin: true });
    await window.EmberControllers.feedConfig(name, JSON.stringify(cfg, null, 1));
    await window.EmberControllers.waitSocksAnswer(SPEED_TEST_PORT, 15000);
    const r = await apiPost('/api/net/dns-probe', { socksHost: '127.0.0.1', socksPort: SPEED_TEST_PORT, dnsServer })
      .catch(e => ({ ok: false, error: String(e.message || e) }));
    return { r, dnsServer };
  } finally {
    try { await svc('proc.stop', { name }); } catch {}
  }
}
function speedResultText(r) {
  if (!r) return 'Speed test failed.';
  if (!r.ok) return 'Speed test failed: ' + (r.error || 'unknown error');
  return 'Speed: ' + r.mbps.toFixed(2) + ' Mbps · ' + fmtBytes(r.bytes) + ' in ' + (r.ms / 1000).toFixed(1) + ' s';
}

/* ---------- V2Ray one-page list (B-3/H-5; merged 2069) ---------- */
const PROTO_LABEL = { vless: 'VLESS', vmess: 'VMess', trojan: 'Trojan', ss: 'Shadowsocks', hysteria: 'Hysteria', hysteria2: 'Hysteria2',
  /* BUILD 2064 (M-1) */ custom: 'Custom config', 'custom-outbound': 'Custom outbound' };
function protoGlyph(p) { return (PROTO_LABEL[p.protocol] || p.protocol || '??').slice(0, 2).toUpperCase(); }
/* BUILD 2060 win-fresh (P20): security display label for the subs rows
 * (sample: TLS, Reality — never the raw lowercase value). */
function secLabel(s) { const l = String(s || '').toLowerCase(); if (l === 'tls') return 'TLS'; return l ? l.charAt(0).toUpperCase() + l.slice(1) : ''; }
/* BUILD 2060 win-fresh (P21): country display from the host's 2-letter
 * prefix (de1 -> DE). The flag chip falls back to the protocol glyph,
 * the display name falls back to the bare name, and the city form is
 * "Frankfurt, DE" as the approved samples render exits.
 * BUILD 2062 (L-1): the prefix alone is not a country — a host like
 * ab1.example.com used to stamp "AB" as if it were a country code.
 * The code is returned ONLY when the prefix is a real ISO 3166-1
 * alpha-2 code; anything else falls back to the protocol glyph (the
 * honest "no country known" marker), never a fabricated flag. */
const ISO_ALPHA2 = new Set(('AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ BL BM BN BO BQ BR BS BT BV BW BY BZ CA CC CD CF CG CH CI CK CL CM CN CO CR CU CV CW CX CY CZ DE DJ DK DM DO DZ EC EE EG EH ER ES ET FI FJ FK FM FO FR GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY HK HM HN HR HT HU ID IE IL IM IN IO IQ IR IS IT JE JM JO JP KE KG KH KI KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MQ MR MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA RE RO RS RU RW SA SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ TC TD TF TG TH TJ TK TL TM TN TO TR TT TV TW TZ UA UG UM US UY UZ VA VC VE VG VI VN VU WF WS YE YT ZA ZM ZW').split(' '));
function countryCodeOf(p) { const m = /^([a-z]{2})\d/i.exec(((p && p.address) || '').split('.')[0] || ''); const c = m ? m[1].toUpperCase() : ''; return ISO_ALPHA2.has(c) ? c : ''; }
function profileFlag(p) { return countryCodeOf(p) || protoGlyph(p || {}); }
function displayNameOf(p) { const c = countryCodeOf(p); return c ? c + ' · ' + (p.name || '') : (p.name || ''); }
function cityCountryOf(p) { const c = countryCodeOf(p); const city = String((p && p.name) || '').split(' — ')[0]; return c ? city + ', ' + c : city; }
/* BUILD 2060 win-fresh (P22): resolve the live subscription member for
 * a selected store profile — see the P22 header above. */
/* BUILD 2070 perf (owner: app lags): liveProfileOf scanned every
 * group/profile per call, and serverRowMs calls it per row — with
 * 1,247 configs one paint was ~1.5M comparisons plus a fresh
 * subscriptionGroups() rebuild per row. One index, rebuilt at
 * most every 500 ms, O(1) lookups. */
let liveProfileIndex = null;
let liveProfileIndexAt = 0;
function liveIndex() {
  const now = Date.now();
  if (liveProfileIndex && now - liveProfileIndexAt < 500) return liveProfileIndex;
  const byId = new Map(), byNameAddr = new Map();
  try {
    const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
    const gs = S ? (S.subscriptionGroups() || []) : [];
    for (const g of gs) {
      for (const r of (g.profiles || [])) {
        const rec = { ms: (typeof r.ms === 'number') ? r.ms : null,
          error: r.error || null, group: g.name, builtin: !!g.builtin };
        if (r.id && !byId.has(r.id)) byId.set(r.id, rec);
        const k = r.name + '|' + r.address;
        if (!byNameAddr.has(k)) byNameAddr.set(k, rec);
      }
    }
  } catch (e) { /* subs unavailable */ }
  liveProfileIndex = { byId, byNameAddr };
  liveProfileIndexAt = now;
  return liveProfileIndex;
}
function liveProfileOf(p) {
  if (!p) return null;
  const idx = liveIndex();
  return (p.id && idx.byId.get(p.id)) ||
    idx.byNameAddr.get(p.name + '|' + p.address) || null;
}
let serversGroup = 'all'; // BUILD 2062 (B-5) chip filter; BUILD 2069: all | v2ray | fast (Mozilla/Lantern chips retired with the Servers page)
const serversExpanded = new Set(); // group ids showing all their rows (not just the first 12)
const SERVERS_GROUP_ROWS = 12; // rows shown per group before "+N more" (the sample shows 12)
/* BUILD 2069 (one V2Ray page): grouping for the single list
 * lives in paintV2raySubs (subscription groups + Imported);
 * the old serverGroups() panel builder retired with the
 * Servers page. Rows stay capped (B-4: 200 rendered rows max;
 * 12 per group before "+N more"). */
function serverRowMs(p) {
  const live = liveProfileOf(p);
  if (live && live.ms != null) return live.ms;
  if (typeof p.lastPingMs === 'number') return p.lastPingMs;
  return (p.ping != null) ? p.ping : null;
}
/* BUILD 2070: ONE ping-chip shape + thresholds for every page
 * (owner: green/yellow/red same on V2Ray, Mozilla, Lantern):
 * <=120 ms green, 121-399 amber, >=400 red, untested grey. */
function pingChipHtml(ms) {
  if (ms == null || ms === '' || typeof ms === 'boolean' ||
      Array.isArray(ms) || !Number.isFinite(Number(ms)) ||
      Number(ms) <= 0) {
    return '<span class="pingplain ping-none">\u2014 <small>ms</small></span>';
  }
  const v = Math.round(Number(ms));
  const cls = v <= 120 ? 'ping-good' : v < 400 ? 'ping-mid' : 'ping-bad';
  return '<span class="pingplain ' + cls + '">' + v + ' <small>ms</small></span>';
}
function buildServerRow(p) {
  const row = document.createElement('div');
  row.className = 'krow srvrow' + (p.id === store.selectedProfileId ? ' sel' : '');
  const rowMs = serverRowMs(p);
  const pingTxt = rowMs != null ? `${rowMs} ms<small>${pingHealth(rowMs).label}</small>` : '— ms<small>untested</small>';
  const pingColor = rowMs == null ? 'var(--faint)' : rowMs <= 120 ? 'var(--green)' : rowMs < 400 ? 'var(--amber)' : 'var(--red)';
  /* BUILD 2064 (M-1): custom rows state what runs; the
   * unencrypted badge never guesses from a derived security. */
  const isCustom = EP.isCustomProfile(p);
  const insecure = !isCustom && (p.protocol === 'ss' || p.security === 'none');
  const trafficTxt = ((p.upBytes || 0) + (p.downBytes || 0)) > 0
    ? ' · ↓ ' + fmtBytes(p.downBytes || 0) + ' ↑ ' + fmtBytes(p.upBytes || 0) : '';
  const metaTxt = p.protocol === EP.CUSTOM_PROTOCOL
    ? 'Custom config · runs verbatim' + (p.address ? ' · ' + p.address + ':' + p.port : '')
    : p.protocol === EP.CUSTOM_OUTBOUND_PROTOCOL
      ? 'Custom outbound · ' + ((p.params && p.params.outboundProtocol) || 'raw') +
        (p.address ? ' · ' + p.address + ':' + p.port : '')
      : (PROTO_LABEL[p.protocol] || p.protocol) + ' · ' + secLabel(p.security) +
        ' · ' + p.address + ':' + p.port;
  row.innerHTML = `<span class="flag">${esc(profileFlag(p))}</span>
    <div class="t"><div class="nm">${esc(p.name)}${p.id === store.selectedProfileId ? ' \u25cf' : ''}</div>
    <div class="ds">${esc(metaTxt)}${trafficTxt}</div>
    ${p.protocol === EP.CUSTOM_PROTOCOL ? '<span class="badge-custom">Verbatim JSON</span>' : ''}
    ${p.protocol === EP.CUSTOM_OUTBOUND_PROTOCOL ? '<span class="badge-custom">Raw outbound</span>' : ''}
    ${insecure ? '<span class="badge-ns">Not secure — unencrypted</span>' : ''}
    ${p.quarantined ? '<span class="badge-ns">QUARANTINED — restore via ⋮</span>' : ''}</div>
    ${pingChipHtml(rowMs)}
    <span class="pingone" title="Ping this config">Ping</span>
    <span class="kebab" title="Connect / ping / edit / share / delete">⋮</span>`;
  row.style.cursor = 'pointer';
  row.onclick = async () => {
    store.selectedProfileId = p.id;
    await storeSet('selectedProfileId', p.id);
    renderV2rayList();
  };
  const pingOne = row.querySelector('.pingone');
  if (pingOne) pingOne.onclick = async ev => {
    ev.stopPropagation();
    pingOne.textContent = 'Pinging\u2026';
    try { await pingProfileInto(p, { textContent: '' }); } catch (e) { showSvcError(e); }
    renderV2rayList();
  };
  const kebab = row.querySelector('.kebab');
  kebab.onclick = ev => {
    ev.stopPropagation();
    /* BUILD 2062 FIX (FIX2, renderInspector removal): the dead
     * inspector's CONNECT button flipped to DISCONNECT while its
     * engine was connected — the row kebab's Connect item keeps
     * that behaviour (the label is computed at menu-open time,
     * and toggleConnect toggles either way). */
    /* ADV10-1: map the profile's face to its word for BOTH
     * the persisted selection and the toggle — 'singbox'
     * is not an engine. Disconnect then rides the funnel
     * (trafficSession/hop/kill-switch cleanup included). */
    const word = profileWord(p);
    const liveConnected = isConnectedWord(engineState.get(word));
    showMenu(kebab, [
      { label: liveConnected ? 'Disconnect' : 'Connect', fn: async () => {
          store.selectedProfileId = p.id;
          await storeSet('selectedProfileId', p.id);
          await storeSet('selectedEngine', word); store.selectedEngine = word;
          toggleConnect(word);
        } },
      { label: 'Ping (TCP)', fn: async () => {
          await pingProfileInto(p, { textContent: '' });
          showSvcNote(p.name + ': ' + (p.ping != null ? p.ping + ' ms (TCP, not through the tunnel)' : 'ping failed'));
          renderV2rayList();
        } },
      ...(p.quarantined ? [{ label: 'Restore from quarantine', fn: async () => {
          p.quarantined = false; p.failStreak = 0;
          await persistProfiles(); renderV2rayList();
          showSvcNote('"' + p.name + '" restored from quarantine.');
        } }] : []),
      { label: 'Reset traffic', fn: async () => {
          p.upBytes = 0; p.downBytes = 0;
          await persistProfiles(); renderV2rayList();
        } },
      { label: 'Edit…', fn: () => openProfileEditor(p) }, // BUILD 2063 (F-2)
      { label: EP.isCustomProfile(p) ? 'Copy config JSON' : 'Copy share link', fn: () => copyShareLink(p) }, // BUILD 2063 (F-3) + 2064 (M-1)
      { label: 'Show QR code', fn: () => showProfileQr(p) }, // BUILD 2063 (F-3)
      { label: 'Rename', fn: async () => {
          const name = await emberPrompt('Rename profile', p.name);
          if (!name || !name.trim()) return;
          p.name = name.trim();
          await persistProfiles(); renderV2rayList();
        } },
      { label: 'Delete', fn: async () => {
          if (!(await emberConfirm('Delete "' + p.name + '"?'))) return;
          await removeOneProfile(p); // ADV16-1: one occurrence only
          renderV2rayList();
        } },
    ]);
  };
  return row;
}
/* BUILD 2062 (O-3): the per-subscription menu — certificate pin,
 * fallback URL, remove. The pin is a SHA-256 fingerprint (public,
 * stored in the state record); the fallback URL may carry a token
 * and is vaulted (suburlfb:<id>). Built-ins cannot be removed. */
function subscriptionMenuItems(g) {
  const subId = g.subId;
  const builtin = !!g.builtin;
  const getSub = () => {
    let sub = (store.subscriptions || []).find(x => x.id === subId);
    if (!sub) {
      sub = { id: subId, name: g.name.replace(/^Built-in · /, ''), updatedAt: 0, pin: '',
        hwid: settingGet('hwid') || '', autoUpdate: false, lastFetchedAt: 0 };
      store.subscriptions = [...(store.subscriptions || []), sub];
    }
    return normalizeSubscription(sub);
  };
  const autoRec = (store.subscriptions || []).find(x => x.id === subId);
  const autoOn = !!(autoRec && autoRec.autoUpdate === true);
  const autoHours = Number(autoRec && autoRec.autoIntervalHours) || 24;
  return [
    { label: 'Auto-update: ' + (autoOn ? 'on (every ' + autoHours + ' h) — tap to turn off' : 'off — tap to turn on'),
      fn: async () => {
        const sub = getSub();
        sub.autoUpdate = !(sub.autoUpdate === true);
        const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
        if (sub.autoUpdate && S && S.subAutoNextAfter) {
          sub.autoFailures = 0; sub.lastAutoError = '';
          sub.nextAutoAt = S.subAutoNextAfter(sub, Date.now(), true);
        } else {
          sub.nextAutoAt = 0;
        }
        await persistSubscriptions();
        showSvcNote('Auto-update ' + (sub.autoUpdate
          ? 'on for ' + sub.name + ' — every ' + (Number(sub.autoIntervalHours) || 24) + ' h while Ember runs.'
          : 'off for ' + sub.name + '.'));
        renderV2rayList();
      } },
    { label: 'Auto-update interval: ' + autoHours + ' h — tap to change',
      fn: async () => {
        const sub = getSub();
        const opts = [1, 3, 6, 12, 24, 48];
        const cur = Number(sub.autoIntervalHours) || 24;
        sub.autoIntervalHours = opts[(opts.indexOf(cur) + 1) % opts.length] || 24;
        const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
        if (sub.autoUpdate === true && S && S.subAutoNextAfter) {
          sub.nextAutoAt = S.subAutoNextAfter(sub, Date.now(), true);
        }
        await persistSubscriptions();
        showSvcNote('Auto-update interval for ' + sub.name + ': ' + sub.autoIntervalHours + ' h.');
        renderV2rayList();
      } },
    { label: 'Certificate pin…', fn: async () => {
        const sub = getSub();
        const cur = sub.pin || '';
        const v = await emberPrompt('Certificate pin (SHA-256 fingerprint, 64 hex chars; empty clears it):', cur);
        if (v == null) return;
        const pin = String(v).replace(/[^0-9a-fA-F]/g, '').toLowerCase();
        if (pin && !/^[0-9a-f]{64}$/.test(pin)) { showSvcError(new Error('Not a SHA-256 fingerprint — 64 hex characters are needed.')); return; }
        sub.pin = pin;
        await persistSubscriptions();
        showSvcNote(pin ? 'Certificate pin saved for ' + sub.name + '.' : 'Certificate pin cleared for ' + sub.name + '.');
      } },
    { label: 'Fallback URL…', fn: async () => {
        const sub = getSub();
        const cur = await subscriptionFallbackUrl(sub);
        const v = await emberPrompt('Fallback subscription URL (tried when the primary fails; empty clears it):', cur);
        if (v == null) return;
        const u = String(v).trim();
        if (u && !/^https?:\/\//i.test(u)) { showSvcError(new Error('Fallback URL must start with http(s)://')); return; }
        if (u && !(await confirmPlainHttpSubscription(u))) return;
        sub.fallbackUrl = u;
        await persistSubscriptions();
        showSvcNote(u ? 'Fallback URL saved for ' + sub.name + '.' : 'Fallback URL cleared for ' + sub.name + '.');
      } },
    { label: 'Fallback pin…', fn: async () => {
        /* BUILD 2062 FIX (review W-3): the fallback URL is a
         * different host, so it needs its OWN certificate pin —
         * the primary's pin can never match it. */
        const sub = getSub();
        const cur = sub.fallbackPin || '';
        const v = await emberPrompt('Fallback certificate pin (SHA-256 fingerprint, 64 hex chars; empty clears it):', cur);
        if (v == null) return;
        const pin = String(v).replace(/[^0-9a-fA-F]/g, '').toLowerCase();
        if (pin && !/^[0-9a-f]{64}$/.test(pin)) { showSvcError(new Error('Not a SHA-256 fingerprint — 64 hex characters are needed.')); return; }
        sub.fallbackPin = pin;
        await persistSubscriptions();
        showSvcNote(pin ? 'Fallback certificate pin saved for ' + sub.name + '.' : 'Fallback certificate pin cleared for ' + sub.name + '.');
      } },
    ...(builtin ? [] : [{ label: 'Remove subscription', fn: async () => {
        if (!(await emberConfirm('Remove subscription "' + g.name + '" and its ' + g.profiles.length + ' config(s)?'))) return;
        const removed = (store.profiles || []).filter(p => p.subId === subId);
        /* ADV14-1: membership goes FIRST, synchronously,
         * before any await. This handler used to remove the
         * record LAST — after the per-profile credential
         * loop — so a delete IN PROGRESS still passed every
         * identity-membership recheck (importSubscription
         * post-fetch / post-loop, the registry auto-update
         * branch): a refresh released during the loop
         * re-imported orphan profiles + credentials under
         * the dead subId and the delete then removed only
         * the record. The window grew with profile count.
         * ADV14-2: the registry record goes in the same
         * synchronous step — Remove never called
         * removeSubscription, so a legacy registry entry
         * survived and manual Update-all synced it back.
         * Guarded: removeSubscription throws for a built-in
         * (no Remove item is offered for one) and for a
         * store-only subscription with no registry entry. */
        store.subscriptions = (store.subscriptions || []).filter(x => x.id !== subId);
        store.profiles = (store.profiles || []).filter(p => p.subId !== subId);
        const regS = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
        const regSub = regS && typeof regS.findSubscription === 'function'
          ? regS.findSubscription(subId) : null;
        if (regSub && !regSub.builtin &&
            typeof regS.removeSubscription === 'function') {
          try { regS.removeSubscription(subId); } catch {}
        }
        /* ADV16-1 sibling: same-id copy outside this
         * subscription keeps its credential. */
        for (const pr of removed) {
          if (pr.id && (store.profiles || []).some(x => x && x.id === pr.id)) continue;
          await deleteProfileCredentials(pr.id);
        }
        /* BUILD 2062 FIX (review R2-W4): the raw secretsDelete
         * calls below used to leave stale suburl:/suburlfb:
         * entries in the vaultedValues change cache — a later
         * persist would skip re-writing a same-id URL and strip
         * the inline copy. Route through vaultDeleteMany, which
         * invalidates the cache entries. */
        await vaultDeleteMany(['suburl:' + subId, 'suburlfb:' + subId]).catch(() => {});
        await persistProfiles();
        await persistSubscriptions();
        renderV2rayList();
      } }]),
  ];
}
/* BUILD 2069 (one V2Ray page): the old Servers-page renderer
 * is retired — paintV2raySubs paints the single grouped list
 * (picker + per-subscription Ping + full row actions) and
 * paintEnginePage paints the selected/session/routing cards
 * above it. This entry point stays for the many mutation
 * callers (row kebab, import, editor, sync): on the V2Ray page
 * it repaints cards + list together; elsewhere the list mount
 * is absent and paintV2raySubs returns at once. */
function renderV2rayList() {
  if (currentScreen === 'v2ray') paintEnginePage();
  else paintV2raySubs().catch(() => {});
}
/* BUILD 2048 (scan F-17 remainder): the ACTUAL live session for a
 * profile, or null. The Servers inspector's DNS-ping gating (and
 * the speed test's already-connected shortcut) used to key off
 * trafficSession ONLY — but trafficSession exists solely for
 * sessions THIS shell started. A boot-ADOPTED session
 * (controllers.reconcile proves it, stamps the engine word
 * Connected and sets its controller running — no trafficSession)
 * was misread as "not connected": DNS ping stayed disabled for
 * the very config carrying the tunnel, and sing-box sessions
 * (whose word lives on the 'v2ray' face while the session is
 * owned by CTRLS.singbox) misfired the same way. The gating now
 * follows the live session itself: a trafficSession for this
 * profile, OR a proven/adopted session — this profile is the
 * selected one for its engine face, the face's word is a
 * connected word, and the session's controller reports running.
 * Returns { ctrl } — the session's controller, whose cfg carries
 * the live SOCKS port (sing-box: 20862, Xray faces: 10808). */
function liveProfileSession(p) {
  if (!p) return null;
  if (trafficSession && trafficSession.profileId === p.id) {
    return { ctrl: p.engine === 'singbox' ? CTRLS.singbox : (CTRLS[p.engine] || CTRLS.v2ray) };
  }
  const face = p.engine === 'singbox' ? 'v2ray' : (p.engine || 'v2ray');
  if (!isConnectedWord(engineState.get(face))) return null;
  const ctrl = p.engine === 'singbox' ? CTRLS.singbox : CTRLS[face];
  if (!ctrl || !ctrl.running) return null;
  /* ADV11-1: adopted/stamp identity is the SESSION
   * profile — reselecting B while A carries the tunnel
   * must not make B the live session (DNS-ping/speed-test
   * shortcut) nor strip A of it. */
  const sess = connectedProfileFor(face);
  if (!sess || sess.id !== p.id) return null;
  return { ctrl };
}
/* BUILD 2067 fix ADV9-1 + ADV9-2 (adversarial round-9
 * Medium + Low): the live V2Ray SOCKS port derivation was
 * face-blind at its two word-level consumers. The old
 * v2rayLiveSocksPort keyed on selectedProfileFor('v2ray')
 * (the selected profile only when it is an Xray profile,
 * else the FIRST Xray profile), so a sing-box session
 * never matched liveProfileSession and the derivation fell
 * back to settings socksPort 10808: in proxy capture mode
 * the Windows system proxy pointed at the dead Xray port
 * under a Connected word (ADV9-1), and the blocked
 * watcher's DNS probe hit the same dead port and painted
 * a false "Connected but blocked" alert over a healthy
 * idle sing-box tunnel (ADV9-2, its adopted-session
 * downlink fallback likewise read an Xray profile's
 * counters). The port now derives from the ACTIVE FACE:
 * a running face beats a connecting one (a flight has
 * intent, not yet a proven listener — while Xray serves
 * and sing-box connects, consumers keep the serving
 * port); within a tier the trafficSession's profile face
 * wins, then the selected profile's face (both-running
 * zombie / both-connecting tiebreaks); with no face
 * running or connecting (Connected word ahead of the
 * running flag) the session/selected profile's face port
 * is the answer, never the Xray settings default for a
 * sing-box profile. A sing-box face NEVER falls back to
 * settings socksPort (that is the Xray face's legacy
 * default): its port is cfg.socksPort or 20862. Audit of
 * the other live-port consumers: speedTestProfile /
 * dnsPingProfile ride liveProfileSession(p).ctrl (already
 * face-aware; their cfg-missing fallback now goes through
 * v2rayFaceSocksPort too), donorSocksAddress
 * (controllers.js) is face-aware since ADV8-1, the
 * donor/toggle spawn ports are Xray-face by construction
 * (the sing-box branches pass 20862 explicitly), the
 * traffic poller keys on sbLive, and the proof opts are
 * passed per face at every connect site. */
function v2rayFaceSocksPort(key, face) {
  const cfgPort = face && face.cfg && Number(face.cfg.socksPort);
  if (cfgPort) return cfgPort;
  if (key === 'singbox') return 20862;
  return Number(settingGet('socksPort')) || 10808;
}
function v2raySessionProfile() {
  /* ADV11-1: one session derivation (connectedProfileFor)
   * for paint, sysproxy port pref and watcher downlink —
   * a deleted session profile or a reselect must not move
   * any of them to the selected profile. */
  try { return connectedProfileFor('v2ray'); } catch {}
  return null;
}
function v2rayLiveSocksPort() {
  try {
    const faces = [
      { key: 'v2ray', face: CTRLS.v2ray },
      { key: 'singbox', face: CTRLS.singbox },
    ].filter(x => x.face);
    const pref = v2raySessionProfile();
    const prefKey = pref ? (pref.engine === 'singbox' ? 'singbox' : 'v2ray') : null;
    const pick = (tier) => tier.find(x => x.key === prefKey) || tier[0] || null;
    const running = faces.filter(x => x.face.running);
    const connecting = faces.filter(x => !x.face.running &&
      (x.face._connectFlight ||
        (x.face._unsettledOps && [...x.face._unsettledOps]
          .some(op => op.kind === 'connect'))));
    const live = pick(running) || pick(connecting);
    if (live) return v2rayFaceSocksPort(live.key, live.face);
    if (prefKey) {
      const entry = faces.find(x => x.key === prefKey);
      return v2rayFaceSocksPort(prefKey, entry && entry.face);
    }
  } catch {}
  return Number(settingGet('socksPort')) || 10808;
}
function wireV2rayList() {
  /* BUILD 2069: the list itself is painted by paintEnginePage ->
   * paintV2raySubs (wireControls order); this wires the search
   * box, header Add subscription / Import, and Filter. The
   * query survives re-renders (serversQuery), so restore it
   * into the fresh input instead of showing an empty box over
   * a filtered list. */
  const search = document.querySelector('.search');
  if (search) {
    search.innerHTML = '<input id="srv-q" placeholder="Search servers, countries, protocols..." style="flex:1;background:none;border:none">';
    const inp = document.getElementById('srv-q');
    inp.value = serversQuery || '';
    let searchDebounce = null;
    inp.oninput = e => {
      const q = e.target.value.toLowerCase();
      if (q === serversQuery) return;
      serversQuery = q;
      /* BUILD 2070 perf: debounce — repainting 1,247-config list
       * per keystroke was a visible stall. */
      clearTimeout(searchDebounce);
      searchDebounce = setTimeout(() => paintV2raySubs().catch(() => {}), 140);
    };
  }
  /* BUILD 2062 (B-5): the header buttons — ADD SUBSCRIPTION (the
   * sample's button) prompts for a URL and imports it; FILTER opens
   * the protocol filter menu (the old protocol chips' job); Import
   * keeps the paste-link / QR / add-subscription menu. */
  document.querySelectorAll('[data-act="addsub"]').forEach(b => {
    enableBound(b); // BUILD 2071 (T-1): rebind clears any dead affordance
    b.onclick = async () => {
      const url = await emberPrompt('Subscription URL:');
      if (!url) return;
      if (!(await confirmPlainHttpSubscription(url.trim()))) return;
      try { showSvcNote(await importSubscription(url.trim())); } catch (e) { showSvcError(e); }
    };
  });
  document.querySelectorAll('[data-act="filter"]').forEach(b => {
    enableBound(b); // BUILD 2071 (T-1)
    b.onclick = () => {
      const items = [
        { label: 'Sort: subscription order' + (settingGet('serversSort') !== 'fastest' ? ' ✓' : ''),
          fn: async () => { await persistSetting('serversSort', 'group'); renderV2rayList(); } },
        { label: 'Sort: fastest first' + (settingGet('serversSort') === 'fastest' ? ' ✓' : ''),
          fn: async () => { await persistSetting('serversSort', 'fastest'); renderV2rayList(); } },
        { label: 'All protocols', fn: () => { serversFilter = 'all'; renderV2rayList(); } }];
      for (const [label, key] of [['VLESS', 'vless'], ['VMess', 'vmess'], ['Trojan', 'trojan'], ['Shadowsocks', 'ss'], ['Hysteria', 'hysteria'], ['Hysteria2', 'hysteria2'], ['Custom config', 'custom'], ['Custom outbound', 'custom-outbound']]) {
        items.push({ label, fn: () => { serversFilter = key; renderV2rayList(); } });
      }
      showMenu(b, items);
    };
  });
  document.querySelectorAll('.tbtn').forEach(b => {
    const label = b.textContent.trim();
    /* BUILD 2071 (T-1): bound .tbtn chips clear .dis/title on
     * rebind; the unbound branch below re-disables with reason. */
    enableBound(b);
    if (/^import file$/i.test(label)) {
      /* BUILD 2072 (U-2): the chip does what it says. */
      b.onclick = () => pickConfigFile();
    } else if (/add config|import/i.test(label)) { // BUILD 2069: header button reads Add config (PattNG add flow)
      b.onclick = () => showMenu(b, [
        { label: 'Import file\u2026', fn: () => pickConfigFile() },
        { label: 'Paste link or JSON…', fn: async () => {
            const text = await emberPrompt('Paste config links (vless://, vmess://, trojan://, ss://), a full Xray JSON config, or a single outbound JSON:');
            if (!text) return;
            try { showSvcNote(await importLinksText(text)); } catch (e) { showSvcError(e); }
          } },
        { label: 'Add manually…', fn: () => openProfileEditor(null) }, // BUILD 2063 (F-2)
        /* BUILD 2064 (M-1): raw-JSON editor entry points. */
        { label: 'Add custom config…', fn: () => openProfileEditor(EP.blankProfile(EP.CUSTOM_PROTOCOL)) },
        { label: 'Add custom outbound…', fn: () => openProfileEditor(EP.blankProfile(EP.CUSTOM_OUTBOUND_PROTOCOL)) },
        { label: 'QR image…', fn: () => pickQrImageFile() },
        { label: 'Add subscription…', fn: async () => {
            const url = await emberPrompt('Subscription URL:');
            if (!url) return;
            if (!(await confirmPlainHttpSubscription(url.trim()))) return;
      try { showSvcNote(await importSubscription(url.trim())); } catch (e) { showSvcError(e); }
          } },
      ]);
    } else if (/speed test/i.test(label)) {
      b.onclick = async () => {
        const p = selectedProfile();
        if (!p) { showSvcError(new Error('No config selected to speed-test.')); return; }
        const old = b.textContent; b.textContent = 'Testing…';
        try { showSvcNote(speedResultText(await speedTestProfile(p))); }
        catch (e) { showSvcError(e); }
        b.textContent = old;
      };
    } else if (/edit dns/i.test(label)) {
      b.onclick = () => gotoSettingsCard('DNS');
    } else disableWithReason(b, 'No action is bound to this button in this build.');
  });
  /* The filter chips are rendered by renderV2rayList into
   * #srv-chips (B-5) — no static .fchip wiring remains. */
}



/* ---------- BUILD 2060 win-fresh helpers ---------- */
/* paintHome: the Home page's live values, from real state only —
 * the selected config, its ping/subscription, the three fastest
 * measured configs, the session counters, and (while connected)
 * the proof rows. Nothing here invents a value: a slot with no
 * real source paints '—'. */
/* BUILD 2062 FIX (scan L-1): the "Verified … ago" line's source.
 * V2Ray carries the exact proof timestamp (__emberV2rayProof.at,
 * stamped when the through-tunnel proof succeeded). Mozilla and
 * Lantern never run a through-tunnel proof (no extraProof), so
 * their fallback is the session start — and that is NOT a
 * verification. BUILD 2062 FIX (review R2-W2): the line reads
 * "Connected … ago" for every engine except V2Ray, so no engine
 * displays a through-tunnel-proof claim for a session that had
 * no through-tunnel proof. */
function proofVerifiedAt(eng) {
  try {
    if (eng === 'v2ray' && window.__emberV2rayProof && window.__emberV2rayProof.at) return window.__emberV2rayProof.at;
  } catch {}
  /* BUILD 2062 FIX (scan L-NEW-4): a V2Ray session adopted at boot
   * never ran the through-tunnel proof (adoption checks proc + TUN
   * + SOCKS only), so falling back to the session start made the
   * line read "Verified … ago" for a proof that never happened
   * this session. V2Ray without a proof timestamp returns null
   * (→ "—"); the session age still shows in the SESSION clock.
   * Mozilla/Lantern never claim verification — their fallback
   * stays the session start with the "Connected" verb. */
  if (eng === 'v2ray') return null;
  return sessionStartByEngine[eng] || null;
}
function verifiedAgoText(at, eng) {
  if (!at) return '—';
  const verb = eng === 'v2ray' ? 'Verified' : 'Connected';
  const s = Math.max(0, Math.floor((Date.now() - at) / 1000));
  if (s < 5) return verb + ' just now';
  if (s < 60) return verb + ' ' + s + ' s ago';
  return verb + ' ' + Math.floor(s / 60) + ' min ago';
}
/* REPAIR 2094 lane B (audit M2/L5/M10): honest Home proof
 * rows. The template used to hardcode a green "In-tunnel DNS"
 * and paint the kill row from the setting alone — false
 * assurance in exactly the leaking configurations (Proxy
 * mode, custom config, split/direct routing, per-app
 * bypass, Lantern black box, failed arm). Derive both rows
 * from session facts; anything not proven paints amber/red
 * with the limit named. */
function homeDnsProof(eng, sessP) {
  const GREEN = '#3ED598', AMBER = '#FFB347', RED = '#FF6B6B';
  const proxyMode = settingGet('tunMode') === false;
  if (eng === 'lantern') {
    return { text: 'Daemon-managed DNS — not verified by Ember', color: AMBER };
  }
  /* REPAIR 2094 final6 L-4: disclosures COMBINE instead of
   * first-branch-wins. The proxy-mode branch used to return
   * before the sing-box empty-DNS red and the bootstrap
   * disclosure, and the bootstrap branch masked the per-app
   * bypass disclosure — the named limit was incomplete
   * exactly when several applied. Collect every applicable
   * disclosure, paint the worst severity, name them all.
   * TUN-only limits (per-app/hijack) do not apply in proxy
   * mode; the empty-DNS, bootstrap, split and direct-all
   * facts apply in both capture modes — final7 L-5: the
   * generated Xray config carries the domestic-dns→direct
   * rule and the direct-all DNS egress in Proxy mode too
   * (the options cross capture mode unconditioned), so
   * split/direct-all were hidden behind the proxy note. */
  const notes = []; // {text, rank} rank 2=red 1=amber
  const note = (text, rank) => notes.push({ text, rank });
  if (sessP && sessP.protocol === 'custom') {
    note('Custom config DNS (audited, runs verbatim) — not Ember DNS', 1);
  }
  /* REPAIR 2094 final5 L-2: a custom OUTBOUND runs inside
   * Ember's generated config, but the outbound itself is
   * verbatim — it can be a freedom (direct) outbound, so
   * green "In-tunnel DNS" was unproven. Same amber as the
   * full custom config. */
  if (sessP && sessP.protocol === 'custom-outbound') {
    note('Custom outbound (verbatim) — DNS path not Ember-proven', 1);
  }
  if (proxyMode) {
    if (eng === 'v2ray' && !activeSysproxyServer) {
      note('System proxy NOT set — apps go direct unless configured by hand', 2);
    } else if (eng === 'mozilla' && mozillaSysproxyBad) {
      /* H-1: Mozilla Proxy gets the same red not-applied
       * state V2Ray has — taken/failed is never amber. */
      note('System proxy NOT applied — apps go direct', 2);
    } else {
      note('System-proxy apps only — apps ignoring it / own DoH go direct', 1);
    }
  }
  /* L-2: an explicitly empty custom resolver on sing-box
   * emits NO dns block and NO port-53 hijack — green was
   * unproven. (Xray keeps its generated DNS shape.) */
  if (eng === 'v2ray' && sessP && sessP.engine === 'singbox' &&
      settingGet('dnsPreset') === 'custom' &&
      !String(settingGet('remoteDns') || '').trim() &&
      !String(settingGet('localDns') || '').trim()) {
    note('No DNS resolver configured — sing-box has no DNS block or hijack', 2);
  }
  /* M-3 disclosure: a hostname sing-box profile resolves
   * its server name through the pinned-IP DoH bootstrap
   * outside the tunnel (encrypted, but the bootstrap
   * resolver sees the name). */
  if (eng === 'v2ray' && sessP && sessP.engine === 'singbox' &&
      sessP.address && !/^[0-9.]+$/.test(String(sessP.address)) &&
      !String(sessP.address).includes(':')) {
    note('server name via pinned DoH bootstrap', 1);
  }
  /* final7 L-5: split + direct-all disclose in BOTH capture
   * modes (see above); per-app + hijack stay TUN-only. */
  if (eng === 'v2ray' && settingGet('dnsSplit') === true) {
    note('Split DNS — domestic domains use the local resolver by design', 1);
  }
  if (eng === 'v2ray' && settingGet('routingPreset') === 'direct-all' &&
      settingGet('inTunnelDnsOnly') !== true) {
    note('Direct-all routing — DNS follows the direct rules', 2);
  }
  if (!proxyMode) {
    if (settingGet('perAppEnabled') === true) {
      note(settingGet('perAppMode') === 'include'
        ? 'Listed apps in-tunnel — other apps\u2019 UDP/DNS may go direct'
        : 'In-tunnel except bypassed apps (their DNS may use the system resolver)', 1);
    }
    if (eng === 'v2ray' && !(sessP && sessP.engine === 'singbox') &&
        settingGet('dnsHijack53') === false &&
        settingGet('inTunnelDnsOnly') !== true) {
      note('Port-53 hijack off — resolver choice not enforced', 1);
    }
  }
  if (!notes.length) return { text: 'In-tunnel DNS', color: GREEN };
  const worst = Math.max(...notes.map(n => n.rank));
  /* A lone bootstrap note keeps its full sentence; combined
   * notes read as one list after the in-tunnel claim only
   * when nothing redder contradicts it. */
  const texts = notes.map(n => n.text);
  if (texts.length === 1 && texts[0] === 'server name via pinned DoH bootstrap') {
    return { text: 'In-tunnel DNS \u00b7 server name via pinned DoH bootstrap', color: AMBER };
  }
  return {
    text: texts.join('; '),
    color: worst === 2 ? RED : AMBER,
  };
}
function homeKillProof(eng) {
  const GREEN = '#3ED598', AMBER = '#FFB347', RED = '#FF6B6B';
  if (settingGet('killSwitch') !== true) {
    return { text: 'Off · reboot clears any block', color: '' };
  }
  if (killSwitchArmFailed[eng] || killSwitchPhase[eng] === 'failed') {
    return { text: 'On in Settings but NOT armed — session not protected', color: RED };
  }
  if (killSwitchPhase[eng] === 'armed') {
    return { text: 'On · armed · reboot clears any block', color: GREEN };
  }
  if (killSwitchPhase[eng] === 'pending') {
    return { text: 'On · connect-window guard only (full arm pending)', color: AMBER };
  }
  return { text: 'On · arming…', color: AMBER };
}
function paintHome() {
  /* ADV12-1: eng is the LIVE/in-flight engine when one
   * exists (engineOf('home') = homeWordEngine), so the
   * Session panel, Proof card, fastest/selected-card
   * hiding and Switch-server follow the session even
   * after another engine is picked. The Selected-config
   * card is selected-labelled: its pill + profile keep
   * naming the SELECTED engine/config (ADV11-1), never
   * the live session's. */
  const eng = engineOf('home');
  const selEng = selectedWordEngine();
  const p = selectedProfileFor(selEng);
  const homeConnected = isConnectedWord(engineState.get(eng));
  /* ADV13-3: in-flight Session counters follow the
   * ATTEMPT (connectedProfileFor's stamp), not the
   * selected profile — reselecting A during B's connect
   * painted A's counters under the Session panel. The
   * selection derives counters only truly pre-connect;
   * the Selected-config card above keeps p either way. */
  /* ADV14-3: the Prepare-now/ping-gate donor window is
   * the same identity tier — Session counters dash,
   * never the donor/selected profile's counters. */
  const homeInFlight = isInFlightWord(engineState.get(eng)) ||
    (eng === 'mozilla' && !homeConnected && mozillaBootstrapAttempt());
  const sessP = (homeConnected || homeInFlight)
    ? connectedProfileFor(eng) : p;
  const profiles = store.profiles || [];
  const set = (id, txt) => { const el = document.getElementById(id); if (el) el.textContent = txt; };
  const engPill = document.getElementById('home-sel-engine');
  if (engPill) engPill.textContent = ENGINE_LABEL[selEng] || selEng;
  if (p) {
    const live = liveProfileOf(p);
    const pingMs = (live && live.ms != null) ? live.ms : p.ping;
    set('home-sel-name', displayNameOf(p));
    set('home-sel-meta', (PROTO_LABEL[p.protocol] || p.protocol) + (p.security ? ' · ' + secLabel(p.security) : '') + (p.address ? ' · ' + p.address + ':' + p.port : ' · verbatim JSON') + ((p.params && p.params.fp) ? ' · fingerprint ' + p.params.fp : ''));
    const pingEl = document.getElementById('home-sel-ping');
    /* BUILD 2103 (scan L-2): plain coloured number+ms via the
     * shared chip (green <=120, amber 121-399, red >=400) —
     * no '123 ms · Fast' health word on Home either. */
    if (pingEl) pingEl.innerHTML = pingChipHtml(pingMs);
    /* BUILD 2062 FIX (matrix MATRIX2-2): the Subscription row used
     * to read only the LIVE subscription groups, so it showed "—"
     * until a refresh populated them in-session — even though the
     * profile's own group is statically known. Fall back to the
     * profile's own group (same "Built-in · " rule as the V2Ray
     * page's selected-config card). */
    const subGrp = (live && live.group) || p.group;
    set('home-sel-sub', subGrp ? (((live && live.builtin) || String(p.subId || '').indexOf('builtin-') === 0 ? 'Built-in · ' : '') + subGrp) : '—');
  } else {
    set('home-sel-name', 'No config selected');
    set('home-sel-meta', 'Import a config on the V2Ray page.');
    set('home-sel-ping', '—');
    set('home-sel-sub', '—');
  }
  /* ADV11-1 + ADV13-3: Session counters/latency follow
   * sessP (the session while connected, the attempt
   * in-flight, the selection pre-connect); a connected
   * or in-flight session with no profile (Mozilla/
   * Lantern, deleted attempt profile) paints honest
   * dashes, never the selection's counters or a
   * measured-looking 0 MB. */
  set('home-up', sessP ? fmtBytes(sessP.upBytes || 0) : ((homeConnected || homeInFlight) ? '—' : '0 MB'));
  set('home-down', sessP ? fmtBytes(sessP.downBytes || 0) : ((homeConnected || homeInFlight) ? '—' : '0 MB'));
  const sessLive = sessP ? liveProfileOf(sessP) : null;
  const sessPing = sessP ? ((sessLive && sessLive.ms != null) ? sessLive.ms : sessP.ping) : null;
  set('home-lat', (homeConnected && sessPing != null) ? sessPing + ' ms' : '—');
  /* BUILD 2104 (scan H-1): the secondary Session panel's detail
   * ids paint from the same counters (they were baked static);
   * the dead second Connect/detail panel is removed from the
   * templates — the Poster bottom bar is the one Connect. */
  set('home-up-detail', sessP ? fmtBytes(sessP.upBytes || 0) : ((homeConnected || homeInFlight) ? '—' : '0 MB'));
  set('home-down-detail', sessP ? fmtBytes(sessP.downBytes || 0) : ((homeConnected || homeInFlight) ? '—' : '0 MB'));
  set('home-lat-detail', (homeConnected && sessPing != null) ? sessPing + ' ms' : '—');
  const host = document.getElementById('home-fastest');
  if (host) {
    /* BUILD 2060 win-fresh (P21): the approved sample's Fastest list is
     * the three fastest MEASURED configs — store profiles by .ping plus
     * subscription members by .lastPingMs (the subs ping writes the
     * members, not the store copies), deduped by id, with the sample's
     * country chip + protocol · security · Built-in · group line. */
    /* AUDIT 2094 M3: groupOf scanned every group's members
     * per pinged store profile AND re-ran subscriptionGroups()
     * (which rebuilds every member object) on each call —
     * O(profiles x members) plus thousands of rebuilds per
     * Home paint. One groups fetch, one id→group map (first
     * group wins, the old find() semantics), members folded
     * in the same pass, stable top-3 without sorting all. */
    const byId = new Map();
    let subGroups = [];
    try {
      const S = (typeof window !== 'undefined' && window.EmberV2raySubs) || null;
      subGroups = S ? (S.subscriptionGroups() || []) : [];
    } catch (e) { subGroups = []; /* subs unavailable: store profiles only */ }
    const groupByProfileId = new Map();
    for (const g of subGroups) {
      for (const r of (g.profiles || [])) {
        if (r.id && !groupByProfileId.has(r.id)) groupByProfileId.set(r.id, g);
      }
    }
    for (const x of profiles) {
      if (typeof x.ping === 'number' && x.ping > 0) {
        const g0 = groupByProfileId.get(x.id) || null;
        byId.set(x.id, { id: x.id, name: x.name, protocol: x.protocol, security: x.security, address: x.address, ms: x.ping, group: g0 ? g0.name : null, builtin: g0 ? !!g0.builtin : false });
      }
    }
    for (const g of subGroups) {
      for (const r of (g.profiles || [])) {
        if (typeof r.ms === 'number' && r.ms > 0) byId.set(r.id, { id: r.id, name: r.name, protocol: r.protocol, security: r.security, address: r.address, ms: r.ms, group: g.name, builtin: !!g.builtin });
      }
    }
    const ranked = [];
    for (const r of byId.values()) {
      let pos = ranked.length;
      while (pos > 0 && r.ms < ranked[pos - 1].ms) pos--;
      if (pos < 3) { ranked.splice(pos, 0, r); if (ranked.length > 3) ranked.length = 3; }
    }
    const fastestSig = JSON.stringify(ranked.map(r => [r.id, r.ms, r.name, r.protocol, r.security, r.address, r.group, r.builtin ? 1 : 0]));
    if (host.dataset && host.dataset.fastestSig === fastestSig) {
      /* rows unchanged — skip innerHTML rebuild */
    } else {
    if (host.dataset) host.dataset.fastestSig = fastestSig;
    host.innerHTML = ranked.length ? ranked.map(r => {
      const ph = pingHealth(r.ms); // BUILD 2071 (T-4): shared thresholds on Home too
      const sub = r.group ? ' · ' + (r.builtin ? 'Built-in · ' : '') + r.group : '';
      return '<div class="srow"><span class="flag">' + esc(profileFlag(r)) + '</span><div><div class="nm">' + esc(r.name) + '</div><div class="mt">' + esc((PROTO_LABEL[r.protocol] || r.protocol) + (r.security ? ' · ' + secLabel(r.security) : '') + sub) + '</div></div><div class="ping"><div class="p ' + ph.cls + '">' + r.ms + ' ms</div><div class="h ' + ph.cls + '">' + ph.label + '</div></div></div>';
    }).join('') : '<div class="note" style="margin-top:6px">No measured configs yet — ping a subscription on the V2Ray page.</div>';
    }
  }
  const connected = homeConnected;
  const proof = document.getElementById('home-proof');
  if (proof) proof.style.display = connected ? '' : 'none';
  /* BUILD 2060 win-fresh (P21): the approved connected sample shows
   * the standalone Proof card, not the Selected-config card. */
  const selCard = document.getElementById('home-selected');
  if (selCard) selCard.style.display = connected ? 'none' : '';
  const fastestWrap = document.getElementById('home-fastest-wrap');
  if (fastestWrap) fastestWrap.style.display = connected ? 'none' : '';
  /* BUILD 2062 FIX (scan L-1): the sample's "Verified … ago" line
   * over Proof of connection, from the real proof time — the
   * V2Ray through-tunnel proof's own timestamp when present.
   * A V2Ray session with no proof timestamp (e.g. adopted at
   * boot — adoption never runs the through-tunnel proof) reads
   * "—", never "Verified": Connected is NOT the verify moment
   * for an adopted session (scan L-NEW-4). The 1 s clock tick
   * below keeps it fresh. */
  const proofAt = connected ? proofVerifiedAt(eng) : null;
  set('home-proof-verified', connected ? verifiedAgoText(proofAt, eng) : '—');
  const swBtn = document.getElementById('home-switch-server');
  if (swBtn) swBtn.style.display = connected ? '' : 'none';
  if (connected) {
    /* ADV11-1: proof rows name the session profile; with
     * none (Mozilla/Lantern/deleted) they name the engine
     * and dash the rest instead of leaving template copy. */
    set('home-proof-exit', sessP ? cityCountryOf(sessP) + (sessPing != null ? ' · ' + sessPing + ' ms' : '') : '—');
    set('home-proof-engine', (ENGINE_LABEL[eng] || eng) + (sessP ? ' · ' + (countryCodeOf(sessP) ? countryCodeOf(sessP) + ' ' : '') + sessP.name : ''));
    set('home-proof-traffic', sessP ? fmtBytes(sessP.upBytes || 0) + ' up · ' + fmtBytes(sessP.downBytes || 0) + ' down' : '—');
    const t = document.querySelector('#app .cs-sess-time');
    set('home-proof-time', t ? t.textContent : '00:00:00');
    set('home-proof-route', 'Tehran → ' + (sessP ? cityCountryOf(sessP) : (ENGINE_LABEL[eng] || eng)));
    /* REPAIR 2094 lane B (audit M2): the DNS and kill-switch
     * proof rows derive from the actual session, never a
     * static template claim or the setting alone. */
    const dnsProof = typeof homeDnsProof === 'function'
      ? homeDnsProof(eng, sessP) : { text: '—', color: '' };
    const dnsEl = document.getElementById('home-proof-dns');
    if (dnsEl) { dnsEl.textContent = dnsProof.text; dnsEl.style.color = dnsProof.color; }
    const killProof = typeof homeKillProof === 'function'
      ? homeKillProof(eng)
      : { text: settingGet('killSwitch') ? 'On · reboot clears any block' : 'Off · reboot clears any block', color: '' };
    const killEl = document.getElementById('home-proof-kill');
    if (killEl) { killEl.textContent = killProof.text; killEl.style.color = killProof.color; }
  }
}
/* paintGuardianPanel: the Guardian relay panel's live values from
 * the core's guardianStatus — pass expiry, reachability, the 451
 * relay identity. Route/hops are the relay's own properties, never
 * invented per-server measurements. BUILD 2062 (M-2): the route
 * and hops are shown ONLY when a test has actually run — the
 * measured result (the fresh `test` arg, or the core's stored
 * `st.last_test`) — never stamped from a bare status() call. Before
 * any test the panel reads "Not tested yet" / "—", and the Test
 * button below runs the real test (CTRLS.mozilla.runTest: a real
 * HTTPS request through the tunnel, total_ms + exit country/city)
 * instead of merely refreshing status. */
function paintGuardianPanel(st, test) {
  const set = (id, txt) => { const el = document.getElementById(id); if (el) el.textContent = txt; };
  const measured = test || (st && st.last_test) || null;
  if (st) {
    set('guardian-last-test', measured ? (new Date(measured.at).toLocaleTimeString() + ' · ' + measured.total_ms + ' ms') : (st.pass_expires_at ? 'Pass expires ' + new Date(st.pass_expires_at * 1000).toLocaleString() : 'Not tested yet'));
    set('guardian-status', measured ? (measured.ok ? 'Reachable' : 'Failed: ' + (measured.error || measured.error_code || 'unknown error')) : 'Not tested');
    set('guardian-route', measured && measured.ok ? ('Guardian relay' + (measured.exit_country ? ' · ' + measured.exit_country : '') + (measured.exit_city ? ' / ' + measured.exit_city : '')) : '—');
    set('guardian-hops', measured && measured.ok ? 'Multi-hop' : '—');
  } else {
    set('guardian-last-test', 'Not tested yet');
    set('guardian-status', '—');
    set('guardian-route', '—');
    set('guardian-hops', '—');
  }
}
async function guardianTest() {
  const btn = document.querySelector('[data-action="guardian-test"]');
  if (btn) btn.textContent = 'Testing…';
  try {
    /* BUILD 2062 (M-2): the Test button runs the REAL test — a
     * real HTTPS request through the tunnel via the core — not a
     * status refresh. The measured result (total_ms, exit
     * country/city, ok/error) is what the panel paints. */
    const t = await CTRLS.mozilla.runTest();
    const st = await CTRLS.mozilla.guardianStatus();
    paintGuardianPanel(st, t);
    showSvcNote(t && t.ok ? 'Guardian relay test: ' + t.total_ms + ' ms' + (t.exit_country ? ' via ' + t.exit_country : '') + '.' : 'Guardian relay test failed: ' + ((t && (t.error || t.error_code)) || 'unknown error'));
  } catch (e) {
    paintGuardianPanel(null);
    throw e;
  } finally {
    if (btn) btn.textContent = 'Test';
  }
}
/* resetSettings: restore every setting to its shipped default
 * (SETTING_DEFAULTS — including the connected-but-blocked alert's
 * default ON). Profiles, subscriptions and configs are untouched.
 * A live kill switch is disarmed first: the reset turns its key
 * off, and a stale armed block must not survive the reset. */
async function resetSettings() {
  if (!(await emberConfirm('Reset all settings to their defaults? Profiles, subscriptions and configs are kept.'))) return;
  const hadKill = !!settingGet('killSwitch');
  store.settings = Object.assign({}, SETTING_DEFAULTS);
  window.__emberSettings = store.settings;
  await storeSet('settings', store.settings);
  if (hadKill) await killSwitchDisarm('settings reset').catch(() => {});
  showSvcNote('Settings reset to defaults.');
  render();
}
/* wireAccountPage: the Account page's actions. Sign out removes
 * the local session + the stored Mozilla sign-in (mozillaSignOut);
 * Clear stats zeroes the persisted per-config counters. The
 * actions with no backend are disabled with the true reason. */
function wireAccountPage() {
  const bind = (action, fn) => {
    const el = document.querySelector('[data-action="' + action + '"]');
    if (el) { el.style.cursor = 'pointer'; el.onclick = () => { Promise.resolve().then(fn).catch(e => showSvcError(e)); }; }
  };
  const dis = (action, reason) => {
    const el = document.querySelector('[data-action="' + action + '"]');
    if (el) disableWithReason(el, reason);
  };
  bind('account-signout', async () => { await mozillaSignOut(); render(); });
  bind('account-open-mozilla', () => { location.hash = '#/mozilla'; });
  /* BUILD 2062 FIX (scan L-3): the sample's "Edit profile" header
   * button — it opens the Firefox account settings in the browser,
   * where the Mozilla account profile is actually edited (the
   * sign-in flow already lives on accounts.firefox.com). */
  bind('account-edit-profile', () => { openExternalUrl('https://accounts.firefox.com/settings'); });
  bind('account-clear-stats', async () => {
    (store.profiles || []).forEach(pr => { pr.upBytes = 0; pr.downBytes = 0; });
    await persistProfiles();
    showSvcNote('Session stats cleared.');
  });
  /* BUILD 2063 (H-4): account-change-password disabled branch removed — no such control exists in any template. */
  /* BUILD 2062 (appearance-C, M-1): "Sign out everywhere" REMOVED —
   * no FxA token-revocation surface exists anywhere in the shell or
   * the core API (sign-in tokens live in the core; the only sign-out
   * surface is DELETE /api/accounts/{id}, local-only), so the button
   * could never do what it says. The Session card already states
   * sign-out is local-only. "Export diagnostics" is now a real
   * implementation (exportDiagnostics, below) — same secret-free
   * report + save-dialog path as the problem report. */
  bind('account-export-diag', async () => { await exportDiagnostics(); });
  /* BUILD 2102 Poster Account rows: real dialogs, real text. */
  bind('account-about', async () => { await emberDialog('Ralysnd Ember — Windows build ' + (meta.build || 2109) + '. Engines: V2Ray (Xray by patterniha), Mozilla, Lantern. Full orange means traffic is proven; amber means unproven.', false); });
  bind('account-credits', async () => { await emberDialog('Source: patterniha. Ember shell and service are original work.', false); });
  bind('account-privacy', async () => { await emberDialog('Privacy: no telemetry, no analytics, no activity logging. Logs stay on this device unless you export a problem report yourself. Secrets live in the Windows DPAPI vault. After quit: no live tunnel, no resident service, no persistent firewall rule, no auto-connect.', false); });
  bind('account-licences', async () => { await emberDialog('Licences: Xray-core (MPL-2.0, patterniha fork), sing-box (GPL-3.0), Lantern Radiance (Apache-2.0), Mozilla Firefox VPN client components by armanlife, Electron (MIT), Chromium (BSD). Full notices ship in the licences folder beside the app; components whose upstream licence could not be verified are named there as unverified, never guessed.', false); });
  paintAccountMozilla().catch(() => {});
}

/* BUILD 2060 (coordinator fix): the Account page's Mozilla card was
 * baked static copy ("Signed in / Firefox Account · Verified") while
 * the Mozilla page in the same session painted "Account state
 * unknown" — a false state whenever no account is signed in.
 * The card is now painted live from the core's own guardianStatus,
 * exactly like paintMozillaAccount: signed in only when the core
 * reports an active account, honest unknown on any failure. */
async function paintAccountMozilla() {
  /* BUILD 2067 (A2-L1 sibling): same epoch + refusal as
   * paintMozillaAccount — this painter sets the same
   * mozillaAccountState, so a held pre-sign-out read must not
   * land after sign-out either. One screen is visible at a
   * time (poll paints only on the Mozilla screen, this only
   * on Account), so the shared epoch starves no live region:
   * the winner is always the visible page's paint. */
  if (mozillaSigningOut) return;
  const pill = document.getElementById('acct-moz-pill');
  const pillTxt = document.getElementById('acct-moz-pill-txt');
  const title = document.getElementById('acct-moz-title');
  const note = document.getElementById('acct-moz-note');
  const sub = document.getElementById('acct-moz-sub');
  const relay = document.getElementById('acct-moz-relay');
  if (!pill || !title) return;
  const paintGen = ++mozillaAccountPaintGen;
  const paintCurrent = () => paintGen === mozillaAccountPaintGen;
  /* BUILD 2067 FB (ADV-4): screen captured at paint start
   * like paintMozillaAccount. This painter writes no hero
   * suffix — card/state only, unchanged wherever it lands
   * — so there is no per-screen write to gate here; the
   * capture keeps the pair symmetric if one is ever added. */
  const paintScreen = currentScreen;
  void paintScreen;
  const set = (el, txt) => { if (el) el.textContent = txt; };
  try {
    await CTRLS.mozilla.ensureCoreRunning();
    const st = await CTRLS.mozilla.guardianStatus();
    if (!paintCurrent()) return; // A2-L1: superseded snapshot paints/sets nothing
    const acct = st && st.active_account && (st.active_account.email || st.active_account.name);
    mozillaAccountState = acct ? 'signed-in' : 'not-signed-in';
    if (acct) {
      pill.className = 'pill ok';
      set(pillTxt, 'Signed in');
      set(title, acct);
      const exp = st && st.pass_expires_at ? Number(st.pass_expires_at) : 0;
      const fresh = window.EmberControllers.mozillaPassFreshEnough(exp, Date.now());
      set(note, 'Signed in via the Mozilla core — Guardian pass ' + (exp ? (fresh ? 'fresh.' : 'not fresh yet.') : 'state not reported by the core.'));
      set(sub, 'Mozilla VPN');
      set(relay, 'Guardian relay'); // BUILD 2063 (M-2): no baked relay count — the core does not report one here
    } else {
      pill.className = 'pill';
      set(pillTxt, 'Not signed in');
      set(title, 'Not signed in');
      set(note, 'The core reports no active account. Sign in on the Mozilla page.');
      set(sub, '—');
      set(relay, '—');
    }
  } catch (e) {
    if (!paintCurrent()) return; // A2-L1: superseded failure paints/sets nothing
    mozillaAccountState = 'unknown';
    pill.className = 'pill';
    set(pillTxt, 'Unknown');
    set(title, 'Account state unknown');
    set(note, 'The Mozilla core did not answer: ' + String((e && e.message) || e).slice(0, 120));
    set(sub, '—');
    set(relay, '—');
  }
}

/* BUILD 2109 M-UI2: async click handlers that persist without
 * their own catch used to die as silent unhandled rejections —
 * the toggle looked flipped, nothing saved, no word. Surface
 * them as an error toast (specific handlers repaint first). */
if (typeof window !== 'undefined' && window.addEventListener) {
  window.addEventListener('unhandledrejection', ev => {
    const reason = ev && ev.reason;
    if (reason) { try { showSvcError(reason instanceof Error ? reason : new Error(String(reason))); } catch {} }
  });
}
function wireControls() {
  // The engine section must be rebuilt BEFORE wireToggles so its
  // toggles get their per-engine bindings.
  if (currentScreen === 'settings') buildEngineSection();
  // Round-1 F5: paint every dynamic slot from real state BEFORE
  // the wiring passes below bind the (possibly repainted) DOM.
  paintEnginePage();
  wireToggles();
  /* BUILD 2060 win-fresh: the rectangular Connect button is THE
   * connect control — the only one on every page (the engine-page
   * ring/pill and its binding are removed; DEV-BR-2 is owner-rejected).
   * It binds the same toggleConnect path, resolving the
   * engine exactly as the card paints it (the screen's
   * engine; Home/tab chrome the live/in-flight engine,
   * else the selected engine — ADV12-1). */
  const routeBtn = document.getElementById('route-connect');
  if (routeBtn) {
    routeBtn.style.cursor = 'pointer';
    /* ADV12-1: the click toggles the engine the button
     * PAINTS — Home/tab chrome paint the live/in-flight
     * engine (Disconnect/cancel), engine pages their own,
     * pre-connect the selected engine. */
    routeBtn.onclick = () => { Promise.resolve()
      .then(() => toggleConnect(engineOf(currentScreen) || homeWordEngine()))
      .catch(e => showSvcError(e)); };
  }
  /* BUILD 2089: the V2Ray chip binds by ID, not by label —
   * its label is state-driven (Connect / Cancel connect /
   * Stopping… / Disconnect) and a label-matched binding died
   * in every non-Connect state. Same toggleConnect funnel. */
  const chipBtn = document.getElementById('v2ray-connect-chip');
  if (chipBtn) {
    chipBtn.dataset.emberWired = '1';
    chipBtn.onclick = () => { Promise.resolve().then(() => toggleConnect('v2ray')).catch(e => showSvcError(e)); };
    paintV2rayConnectChip();
  }
  /* BUILD 2060 win-fresh: the sample header actions. Each one is
   * bound to a real effect here — nothing in the new header is a
   * dead button (contract T23). */
  document.querySelectorAll('[data-action="refresh-status"]').forEach(b => { b.style.cursor = 'pointer'; b.onclick = () => render(); });
  document.querySelectorAll('[data-action="choose-server"]').forEach(b => { b.style.cursor = 'pointer'; b.onclick = () => { location.hash = '#/v2ray'; }; });
  document.querySelectorAll('[data-action="mozilla-refresh-pings"]').forEach(b => { b.style.cursor = 'pointer'; b.onclick = () => { paintMozillaLocations({ freshTest: true }).catch(e => showSvcError(e)); }; });
  document.querySelectorAll('[data-action="guardian-test"]').forEach(b => { b.style.cursor = 'pointer'; b.onclick = () => { guardianTest().catch(e => showSvcError(e)); }; });
  document.querySelectorAll('[data-action="reset-defaults"]').forEach(b => { b.style.cursor = 'pointer'; b.onclick = () => { resetSettings().catch(e => showSvcError(e)); }; });
  if (currentScreen === 'account') wireAccountPage();
  document.querySelectorAll('[data-action="update"]').forEach(b => b.onclick = checkUpdate);
  wireChipbtns();
  wireKrows();
  // BUILD 2047 (item 4): the engine section's .val rows bind
  // HERE, after wireToggles bound its .tgl knobs — and
  // wireSettingsPage must NOT re-run wireEngineSection (it used
  // to: buildEngineSection rebuilt the section's innerHTML
  // AFTER wireToggles, discarding every toggle binding and
  // leaving the section's toggles live-looking but inert).
  if (currentScreen === 'settings') wireEngineSection();
  if (currentScreen === 'settings') wireSettingsPage();
  try { const sm = smart2105(); if (sm) { if (currentScreen === 'settings') sm.paintSettings(); sm.paintBanner(); } } catch {}
  /* BUILD 2102 XRAY FEATURES rows (V2Ray page, third column). */
  document.querySelectorAll('[data-action="open-dpi-lab"]').forEach(b => { b.style.cursor = 'pointer'; b.onclick = () => gotoSettingsCard('DPI Lab'); });
  document.querySelectorAll('[data-action="xray-logs"]').forEach(b => { b.style.cursor = 'pointer'; b.onclick = () => { location.hash = '#/logs'; }; });
  document.querySelectorAll('[data-action="xray-settings"]').forEach(b => { b.style.cursor = 'pointer'; b.onclick = () => { location.hash = '#/settings'; }; });
  document.querySelectorAll('[data-action="xray-speed-test"]').forEach(b => { b.style.cursor = 'pointer'; b.onclick = async () => {
    const p2102 = selectedProfileFor('v2ray');
    if (!p2102) { showSvcError(new Error('Select a V2Ray config first — speed test measures the selected config.')); return; }
    try { const r2102 = await speedTestProfile(p2102); showSvcNote('Speed test: ' + JSON.stringify(r2102).slice(0, 160)); }
    catch (e) { showSvcError(e); }
  }; });
  if (currentScreen === 'v2ray') wireV2rayList();
  if (currentScreen === 'logs') wireLogsPage();
}

/* ---------- traffic accounting session (UI-S-B2 task 2) ----------
 * controllers.js polls the connected core's /debug/vars and hands
 * DELTAS to EmberControllers.onTraffic. Here they accumulate into
 * the connected profile's upBytes/downBytes (persisted throttled:
 * at most every 10 s, plus a flush on disconnect) and into the
 * session total the data budget (settings.sessionBudgetMb) is
 * checked against. */
let trafficSession = null; // {engine, profileId, bytes, lastPersist}
/* ADV11-1: paint-only attempt stamp {profileId, token} —
 * see connectedProfileFor. Cleared only by its owner
 * (token match) or by the boot word listener when the
 * v2ray word leaves Connected+in-flight, so a stale
 * attempt can never clear a newer attempt's stamp. */
let v2rayAttemptProfile = null;
function clearV2rayAttemptProfile(token) {
  if (v2rayAttemptProfile && v2rayAttemptProfile.token === token) {
    v2rayAttemptProfile = null;
  }
}
let v2rayHopActive = false;
async function onTrafficDelta(d) {
  if (!trafficSession || !d) return;
  /* BUILD 2105 optimization: the traffic poller fires every few
   * seconds and this find was O(profiles) per delta (~22 us at
   * 5,215, worst-case last row). Cache the resolved profile,
   * validated by array identity + length + id. */
  const arr2105 = store.profiles || [];
  const c2105 = onTrafficDelta._c2105;
  const p = (c2105 && c2105.arr === arr2105 && c2105.len === arr2105.length &&
      c2105.id === trafficSession.profileId && c2105.p && c2105.p.id === c2105.id)
    ? c2105.p
    : arr2105.find(x => x.id === trafficSession.profileId);
  if (p) onTrafficDelta._c2105 = { arr: arr2105, len: arr2105.length, id: p.id, p };
  if (!p) return;
  p.upBytes = (p.upBytes || 0) + (d.up || 0);
  p.downBytes = (p.downBytes || 0) + (d.down || 0);
  trafficSession.bytes += (d.up || 0) + (d.down || 0);
  trafficSession.down = (trafficSession.down || 0) + (d.down || 0);
  const now = Date.now();
  /* REPAIR 2092 (lane C, M3): 30 s persist cadence (was 10 s)
   * and NO full V2Ray list repaint per persist — the repaint
   * rebuilt the whole subscription paint (filters/sorts/200
   * rows) just to move two counters; counters refresh on the
   * next natural paint/navigation and session totals ride
   * the telemetry tick. A crash loses at most 30 s of
   * traffic counters (disconnect still flushes). */
  if (now - trafficSession.lastPersist >= 30000) {
    trafficSession.lastPersist = now;
    await persistProfiles().catch(() => {});
  }
  const budgetMb = Number(settingGet('sessionBudgetMb') || 0);
  if (budgetMb > 0 && trafficSession.bytes > budgetMb * 1024 * 1024) {
    const eng = trafficSession.engine;
    showSvcNote('Session data budget passed (' + budgetMb + ' MB) — disconnecting.');
    await toggleConnect(eng).catch(() => {});
  }
}
if (window.EmberControllers) window.EmberControllers.onTraffic = d => { onTrafficDelta(d).catch(() => {}); };
/* BUILD 2062 (M-8): the traffic poller's dead-metrics note — the
 * counters freeze while the tunnel stays live, so the user is
 * told instead of watching a stuck "0 MB". Raised after 2
 * consecutive failed probes (same threshold as the blocked-
 * watcher's fallback), cleared when a good sample lands or the
 * session ends. The clear only touches OUR note (the text
 * guard) — another sticky note (budget, blocked alert) is never
 * cleared by a metrics recovery. */
/* BUILD 2062 FIX (review W-8): the exit-IP trace runs in the
 * background after the proof (it no longer blocks the connect),
 * so when it lands the strip is repainted from the globals it
 * just filled — otherwise the IP would sit at '—' until the
 * next render. */
if (window.EmberControllers) window.EmberControllers.onExitIp = () => { refreshConnectBar(); };
if (window.EmberControllers) window.EmberControllers.onMetricsDead = (dead, reason) => {
  if (dead) {
    showSvcNote(reason === 'adopted'
      ? 'Traffic counters are not updating — this session was adopted at boot, so its per-session metrics key is unknown. Reconnect to restore the counters.'
      : 'Traffic counters are not updating — the local metrics endpoint is not answering. The tunnel is still up; reconnect if the counters stay frozen.');
  } else if (svcStickyNote && /Traffic counters are not updating/.test(svcStickyNote)) {
    svcStickyNote = null; refreshServiceBar();
  }
};
/* BUILD 2067 fix ADV3-4 (adversarial round-3 Low): with an
 * expected session, this is a compare-and-clear — it ends
 * ONLY that session object, never a newer session that
 * replaced it while the caller's cleanup was awaited (the
 * funnel disconnect/cancel paths pass the session they
 * captured; a stale cleanup then cannot null the reconnect's
 * bookkeeping, and if the reconnect failed without replacing
 * it, the old session is still ended — no leak either way).
 * No argument keeps the unconditional end (donor stop). */
async function endTrafficSession(expectedSession) {
  if (!trafficSession) return;
  if (expectedSession !== undefined && trafficSession !== expectedSession) return;
  trafficSession = null;
  await persistProfiles().catch(() => {});
}

/* ---------- connected-but-blocked watcher (FIX-ROUND2 item 2) ----------
 * The owner's standing exception (Android 2151): this alert ships
 * DEFAULT ON (settings.connectedButBlocked). While the v2ray
 * engine reports Connected, evaluate every 15 s using ONLY
 * signals that already exist:
 *   (a) session downlink: the controllers' traffic poller hands
 *       deltas to onTrafficDelta above, which accumulates them
 *       into trafficSession.down (a boot-adopted session has no
 *       trafficSession, so it falls back to the connected
 *       profile's persisted downBytes growth);
 *   (b) POST /api/net/dns-probe through the live SOCKS
 *       (127.0.0.1:<socksPort>) to the current remote DNS server
 *       — the same bridge and server pick as the Servers
 *       inspector's DNS ping.
 * Verdict 'blocked' only when ALL hold: toggle on, connected for
 * >= 60 s, downlink growth over the last 60 s is ~0 (<= the
 * epsilon below), and the DNS probe fails. The alert is the
 * sticky service bar; it clears when traffic resumes (or the
 * probe recovers) and on disconnect, and the user can dismiss
 * it — a dismissal holds until the verdict clears and re-fires.
 * The watcher exists ONLY while Connected: its interval is
 * created on the engineState transition into Connected and
 * cleared on the way out — no polling outside a connected
 * session. */
const BLOCKED_ALERT_TEXT = 'Connected but blocked — the tunnel is up but no traffic is passing.';
const BLOCKED_MIN_CONNECTED_MS = 60000;
const BLOCKED_WINDOW_MS = 60000;
const BLOCKED_TICK_MS = 15000;
const BLOCKED_DOWNLINK_EPSILON = 1024; // "~0 bytes" of downlink growth over the window
let blockedAlertOn = false;

/* Pure verdict (stub-tested): inputs -> alert bool. */
function blockedVerdict(v) {
  return !!(v && v.toggleOn
    && v.connectedMs >= BLOCKED_MIN_CONNECTED_MS
    && v.downlinkGrowth <= BLOCKED_DOWNLINK_EPSILON
    && !v.probeOk);
}

/* Pure alert gate (stub-tested, FIX-ADV M3): a raw verdict is
 * not always an alert. With a LIVE trafficSession the downlink
 * evidence is real, so one failed probe suffices; with the
 * persisted-counter fallback (a boot-adopted session, whose
 * downBytes can only grow via a trafficSession it does not
 * have) the evidence is weak, so TWO consecutive failed probes
 * (two watcher cycles) are required before alerting. */
function blockedAlertDue(v) {
  if (!v || !v.verdict) return false;
  if (v.liveSession) return true;
  return (v.consecutiveFails || 0) >= 2;
}

function showBlockedAlert() {
  try { const sm = smart2105(); if (sm && sm.onProofFailure) sm.onProofFailure(); } catch {}
  blockedAlertOn = true;
  const bar = document.getElementById('svcbar');
  const word = document.getElementById('svcword');
  if (word) word.textContent = BLOCKED_ALERT_TEXT;
  if (bar) bar.classList.add('show');
}
function clearBlockedAlert() {
  if (!blockedAlertOn) return;
  blockedAlertOn = false;
  refreshServiceBar();
}

const blockedWatcher = {
  timer: null, engine: null, since: 0, samples: [], dismissed: false, failedProbes: 0,
  /* ADV10-3: generation bumps on every watcher start/stop
   * (a session boundary); tickSeq orders overlapping ticks.
   * A tick applies its verdict only while both still match
   * what it captured before the probe await. */
  generation: 0, tickSeq: 0,
  downlink(engine) {
    if (trafficSession && trafficSession.engine === engine) return trafficSession.down || 0;
    /* ADV9-2: the adopted-session fallback reads the
     * SESSION profile's counters — selectedProfileFor
     * ('v2ray') is face-blind (first Xray profile), so a
     * sing-box adopted session's growth was read off an
     * unrelated Xray profile. v2raySessionProfile follows
     * the selected profile's own face. */
    const p = engine === 'v2ray' ? v2raySessionProfile() : selectedProfileFor(engine);
    return p ? (p.downBytes || 0) : 0;
  },
  sync() {
    const eng = isConnectedWord(engineState.get('v2ray')) ? 'v2ray' : null;
    if (eng && this.timer && this.engine !== eng) this.stop();
    if (eng && !this.timer) {
      this.generation++; // ADV10-3: a new session's watcher
      this.engine = eng;
      this.since = Date.now();
      this.samples = [{ t: this.since, down: this.downlink(eng) }];
      this.dismissed = false;
      this.failedProbes = 0;
      this.timer = setInterval(() => { this.tick().catch(() => {}); }, BLOCKED_TICK_MS);
    } else if (!eng && this.timer) this.stop();
  },
  stop() {
    this.generation++; // ADV10-3: invalidate any held tick
    if (this.timer) clearInterval(this.timer);
    this.timer = null; this.engine = null; this.samples = []; this.failedProbes = 0;
    clearBlockedAlert();
  },
  dismiss() { this.dismissed = true; },
  async tick() {
    const eng = this.engine;
    if (!eng || !isConnectedWord(engineState.get(eng))) { this.sync(); return; }
    /* REPAIR 2092 (lane C, low 1): the alert is UI-only — while
     * hidden, skip the tick (and its DNS probe through the
     * tunnel) entirely. Samples resume on return; the window
     * math tolerates the gap. */
    if (typeof document !== 'undefined' && document.hidden) return;
    /* ADV10-3: capture the session this tick judges BEFORE
     * the probe await (up to the host's 10 s timeout). A
     * disconnect during the probe stops the watcher and
     * clears the alert — the held tick then re-showed
     * 'Connected but blocked' over Idle; a disconnect +
     * reconnect landed the stale alert over the new healthy
     * session and polluted its failedProbes. Generation
     * (watcher start/stop), tick order, engine, word and
     * trafficSession identity are all rechecked after the
     * await; a moved session drops the verdict entirely. */
    const generation = this.generation;
    const tickSeq = ++this.tickSeq;
    const sessionAtTick = trafficSession;
    const now = Date.now();
    const down = this.downlink(eng);
    this.samples.push({ t: now, down });
    while (this.samples.length > 2 && this.samples[1].t <= now - BLOCKED_WINDOW_MS) this.samples.shift();
    const base = [...this.samples].reverse().find(s => s.t <= now - BLOCKED_WINDOW_MS) || this.samples[0];
    const growth = down - base.down;
    const connectedMs = now - this.since;
    const toggleOn = settingGet('connectedButBlocked') !== false;
    // Cheap gates first: the DNS probe runs only when every other
    // condition already points at 'blocked' (the probe itself
    // would otherwise add tunnel traffic to the growth signal).
    // If the bridge is unavailable the probe counts as OK — no
    // alert without a proven-failed probe.
    // FIX-ADV M3(a): the probe target is a PLAIN (non-DoH) DNS
    // server from the resolved chain. When the chain contains
    // none (a DoH-only setup), a raw-TCP probe has no valid
    // target — the probe is INAPPLICABLE and counts as OK, never
    // as a failure (the old hard-coded 8.8.8.8 fallback could
    // false-alarm a healthy DoH tunnel).
    let probeOk = true;
    let probedDnsServer = null;
    if (toggleOn && connectedMs >= BLOCKED_MIN_CONNECTED_MS && growth <= BLOCKED_DOWNLINK_EPSILON) {
      const chain = EP.resolveDnsServers({
        dnsPreset: settingGet('dnsPreset'), dnsTransport: settingGet('dnsTransport'),
        remoteDns: settingGet('remoteDns'), localDns: settingGet('localDns'),
      });
      const dnsServer = chain.find(s => /^\d{1,3}(\.\d{1,3}){3}$/.test(s));
      if (dnsServer) {
        probedDnsServer = dnsServer;
        /* ADV9-2: probe the ACTIVE FACE's SOCKS (sing-box
         * 20862), never CTRLS[eng] — eng is the word
         * 'v2ray', whose controller is the Xray face, so a
         * sing-box session was probed on the dead 10808
         * and false-alerted. Same derivation as the
         * system proxy (ADV9-1). */
        const r = await apiPost('/api/net/dns-probe', { socksHost: '127.0.0.1',
          socksPort: v2rayLiveSocksPort(),
          dnsServer }).catch(() => ({ ok: false }));
        probeOk = !!(r && r.ok);
      }
    }
    /* ADV10-3: recheck after the probe await, before ANY
     * mutation or paint — failedProbes, dismissed and the
     * alert all belong to the session captured above. A
     * tick with no probe ran synchronously and cannot be
     * stale; the recheck is a no-op for it. */
    if (generation !== this.generation || tickSeq !== this.tickSeq ||
        this.engine !== eng || trafficSession !== sessionAtTick ||
        !isConnectedWord(engineState.get(eng))) return;
    /* ADV11-2: the toggle was captured before the probe
     * await (up to 10 s) — turning connectedButBlocked off
     * during the probe still applied the blocked verdict
     * and showed the alert until the next tick. Re-read it
     * here: the verdict judges the CURRENT toggle, so an
     * off-flip drops the verdict and the cleared-verdict
     * path below resets the count and clears any alert
     * already up. Audit siblings captured pre-await: the
     * DNS settings that picked the probe target — if the
     * current chain's plain server is no longer the one
     * probed, the probe evidence is about an abandoned
     * target, so the verdict drops untouched (next tick
     * re-probes the new target; a same-server settings
     * change keeps the verdict). The live SOCKS port is
     * face-derived, and a face switch moves the word/
     * session the recheck above already guards. */
    const toggleOnNow = settingGet('connectedButBlocked') !== false;
    if (toggleOnNow && probedDnsServer) {
      const chainNow = EP.resolveDnsServers({
        dnsPreset: settingGet('dnsPreset'), dnsTransport: settingGet('dnsTransport'),
        remoteDns: settingGet('remoteDns'), localDns: settingGet('localDns'),
      });
      const dnsServerNow = chainNow.find(s => /^\d{1,3}(\.\d{1,3}){3}$/.test(s));
      if (dnsServerNow !== probedDnsServer) return;
    }
    /* ADV12-5: growth/connectedMs were captured before
     * the probe await (up to 10 s) — downlink resuming
     * during the probe was invisible, so a failed probe
     * still counted and alerted "no traffic is passing"
     * over a tunnel demonstrably passing traffic. Re-read
     * the counters now and judge the verdict on current
     * inputs: window growth recomputed against the same
     * base sample (max() so a counter that merely held
     * still never shrinks the evidence; the probe's own
     * bytes stay inside the epsilon). Resumed traffic
     * makes the verdict false, so the cleared-verdict
     * path below resets failedProbes, re-arms dismissal
     * and clears any standing alert immediately. A
     * counter reset in the window (downNow below the
     * pre-probe read or below the base sample) invalidates
     * the growth evidence — drop the verdict untouched;
     * once the base sample rolls past the reset the
     * window is coherent again and ticks re-judge. */
    const downNow = this.downlink(eng);
    if (toggleOnNow && probedDnsServer &&
        (downNow < down || downNow < base.down)) return;
    const growthNow = Math.max(growth, downNow - base.down);
    const connectedMsNow = Date.now() - this.since;
    const verdict = blockedVerdict({ toggleOn: toggleOnNow, connectedMs: connectedMsNow, downlinkGrowth: growthNow, probeOk });
    // FIX-ADV M3(b): downlink evidence from the persisted-counter
    // fallback (no live trafficSession — a boot-adopted session)
    // needs TWO consecutive failed probes before the alert; a
    // live trafficSession's evidence alerts on the first.
    const liveSession = !!(trafficSession && trafficSession.engine === eng);
    this.failedProbes = verdict ? (this.failedProbes || 0) + 1 : 0;
    const due = blockedAlertDue({ verdict, liveSession, consecutiveFails: this.failedProbes });
    if (due) {
      if (!this.dismissed) showBlockedAlert();
    } else if (!verdict) {
      this.dismissed = false; // a cleared verdict re-arms the alert
      clearBlockedAlert();
    }
  },
};

/* ---------- emergency-connect walk (UI-S-B2 task 7, Android 2095) ----------
 * After a connect failure's sticky error, offer the alternatives
 * panel: every button performs a REAL action, dismiss is always
 * available. No dead buttons. */
/* BUILD 2053 (A2): THE transport stripper — the one shared
 * helper every user surface uses. IPC wrappers ("Error
 * invoking remote method 'svc:call': Error: …"), 'svc:call'
 * strings and internal verb plumbing are peeled off ANY
 * error text before it is shown; the RAW text still goes to
 * service.log (the toggleConnect FAILED line logs e.message
 * untouched — logs keep raw, user surfaces never). The
 * owner's 2052 session showed the unpeeled shape verbatim in
 * the UI: "Error invoking remote method 'svc:call': Error:
 * xray-register is already running". */
function stripTransportText(raw) {
  let text = String(raw == null ? '' : raw).trim();
  // Unwrap the IPC wrapper wherever it sits (Electron's own
  // shape leads with it; a re-thrown host error can carry it
  // mid-string).
  text = text.replace(/Error invoking remote method '[^']*':\s*(?:Error:\s*)?/gi, '');
  // Peel a leading "Error:" the wrapper or the Error object
  // itself contributed, repeatedly — wrappers nest when a
  // host error is re-thrown across the bridge.
  let prev = null;
  while (prev !== text) {
    prev = text;
    text = text
      .replace(/^Error invoking remote method '[^']*':\s*/i, '')
      .replace(/^Error:\s*/i, '')
      .trim();
  }
  // Any 'svc:call' plumbing that survived mid-string.
  text = text.replace(/\bsvc:call\b\s*:?\s*/g, '').trim();
  return text;
}
/* BUILD 2049 (Item 4, D-10): transport plumbing never reaches
 * the user — strings carrying IPC wrapping or internal verb
 * names are replaced by the engine's own plain sentence; the
 * raw text still goes to service.log via shellLog.
 * BUILD 2053 (A2): the non-transport fallthrough now also
 * passes through stripTransportText, so a message that
 * merely CONTAINS plumbing (without matching the timeout
 * shape above) is still shown peeled. */
function userFacingFailureText(engine, err, realState) {
  const raw = String((err && err.message) || err || '');
  if (/svc:call|invoking remote method|service call timed out/i.test(raw)) {
    return (ENGINE_LABEL[engine] || 'Engine') + ' did not answer in time' +
      (realState && realState.detail ? ' — ' + realState.detail : '') + '.';
  }
  return stripTransportText(raw);
}
function showEmergencyAlternatives(engine, err) {
  // BUILD 2044 (F4): never stack a second alternatives dialog —
  // one failure, one dialog.
  // FIX ROUND 1 (H3): the alternatives dialog carries its OWN
  // marker (#ember-alt-dialog). The old guard matched ANY
  // .ember-dialog-wrap — a class shared by emberDialog
  // (confirm/prompt) and the app-lock gate — so a connect failure
  // landing while an unrelated dialog was open got ZERO notices:
  // the sticky bar is suppressed when the walk is routed to
  // (F4), and the walk declined silently. Invariant now: exactly
  // one notice in every path — this dialog XOR the sticky bar,
  // never zero, never two. An alternatives dialog already open
  // IS this failure class's notice, so a repeat failure adds
  // nothing; an UNRELATED dialog blocking the walk falls back
  // to the sticky bar.
  if (document.querySelector('#ember-alt-dialog')) return;
  if (document.querySelector('.ember-dialog-wrap')) {
    showSvcError(err instanceof Error ? err : new Error(String((err && err.message) || err || 'Connect failed.')));
    return;
  }
  const wrap = document.createElement('div');
  wrap.className = 'ember-dialog-wrap';
  wrap.id = 'ember-alt-dialog';
  const panel = document.createElement('div');
  panel.className = 'ember-dialog';
  const msg = document.createElement('div');
  msg.className = 'ember-dialog-msg';
  msg.textContent = (ENGINE_LABEL[engine] || 'Engine') + ' did not connect' +
    (err ? ': ' + (err.message || String(err)) : '') + ' Try one of these instead:';
  panel.appendChild(msg);
  const close = () => wrap.remove();
  const addBtn = (label, fn) => {
    const b = document.createElement('button');
    b.className = 'ember-dialog-btn'; b.textContent = label;
    b.onclick = async () => { close(); try { await fn(); } catch (e) { showSvcError(e); } };
    panel.appendChild(b);
  };
  addBtn('Try next best config', async () => {
    /* ADV10-2: the v2ray word's candidates span both faces
     * — a sing-box config is a real alternative, not
     * invisible to the emergency walk. */
    const faces = engine === 'v2ray' ? ['v2ray', 'singbox'] : [engine];
    let candidates = (store.profiles || []).filter(p => faces.includes(p.engine) && !p.quarantined && p.id !== store.selectedProfileId);
    if (!candidates.length) candidates = (store.profiles || []).filter(p => faces.includes(p.engine) && !p.quarantined);
    if (!candidates.length) { showSvcNote('No other non-quarantined config to try.'); return; }
    // BUILD 2060: no auto ping-all here (owner order). Unmeasured
    // candidates keep list order — null sorts last.
    candidates.sort((a, b) => ((a.lastPingMs != null ? a.lastPingMs : a.ping) == null ? 1e9 : (a.lastPingMs != null ? a.lastPingMs : a.ping)) - ((b.lastPingMs != null ? b.lastPingMs : b.ping) == null ? 1e9 : (b.lastPingMs != null ? b.lastPingMs : b.ping))); // ADV10-2: Ping-chip ms (p.ping) counts too
    const best = candidates.find(p => !p.quarantined);
    if (!best) { showSvcNote('Every candidate is quarantined — restore one on the V2Ray page.'); return; }
    store.selectedProfileId = best.id;
    await storeSet('selectedProfileId', best.id);
    showSvcNote('Trying next best config: ' + best.name);
    await toggleConnect(engine);
  });
  addBtn('Switch capture mode and retry', async () => {
    const tun = settingGet('tunMode') !== false;
    await persistSetting('tunMode', !tun);
    // BUILD 2062 (H-7): switching to Proxy mode drops the TUN
    // bridge AND, once the V2Ray engine reaches Connected,
    // sets the Windows system proxy to the live SOCKS inbound
    // (sysproxyOnWord); switching back to TUN leaves the system
    // proxy alone and restores it on disconnect.
    showSvcNote('Capture mode switched to ' + (!tun ? 'TUN' : 'Proxy') + ' — retrying.');
    await toggleConnect(engine);
  });
  if (engine === 'v2ray') {
    addBtn('Enable ByeDPI hop and retry', async () => {
      await persistSetting('byedpiHop', true);
      showSvcNote('ByeDPI hop on — retrying through ciadpi.');
      await toggleConnect(engine);
    });
  }
  addBtn('Open logs', () => { location.hash = '#/logs'; });
  addBtn('Save problem report', () => saveProblemReport());
  const dismiss = document.createElement('button');
  dismiss.className = 'ember-dialog-btn ok'; dismiss.textContent = 'Dismiss';
  dismiss.onclick = close;
  panel.appendChild(dismiss);
  wrap.appendChild(panel);
  wrap.addEventListener('mousedown', ev => { if (ev.target === wrap) close(); });
  document.body.appendChild(wrap);
}

/* BUILD 2047 (item 9): shell connect instrumentation — the
 * service accepts a `shell.log` verb that writes the line into
 * service.log. Fire-and-forget: a logging failure must never
 * disturb a connect. Purpose: the next PC log distinguishes
 * "never attempted" from "attempted and died in the shell"
 * (the 2046 log's silence was undiagnosable). */
/* BUILD 2050 (spec §2.4, D2): telemetry timers run through
 * mvEvery (renderer/mv-every.js — visibility-paused, with a
 * catch-up tick on return). The fallback keeps the plain
 * cadence when the helper was not loaded (stub harnesses load
 * this file standalone). Proof loops never use this. */
function telemetryEvery(fn, ms) {
  if (typeof window !== 'undefined' && typeof window.mvEvery === 'function') return window.mvEvery(fn, ms);
  const id = setInterval(fn, ms);
  return { stop() { clearInterval(id); } };
}

function shellLog(line) {
  try {
    const p = svc('shell.log', { line: String(line) });
    if (p && typeof p.catch === 'function') p.catch(() => {});
  } catch { /* instrumentation only */ }
}

/* ---------- connect orchestration ---------- */
/* BUILD 2067 fix ADV2-1 (adversarial round-2 High): funnel
 * attempt ownership. The controllers settle a superseded
 * attempt as cancelled and paint nothing (Lantern/ProcEngine
 * gen guards), but the funnel's cancelled catch painted Idle
 * UNCONDITIONALLY: attempt A held at a stats/status read,
 * user cancel settled Idle, reconnect B reached Connected,
 * then A settled cancelled and the funnel painted Idle over
 * the live tunnel (no periodic repaint corrects it; word
 * observers fire on the false Idle). Every toggle attempt
 * that PROCEEDS (the main connect/disconnect body, and the
 * deliberate-cancel path) claims a per-engine token; refused
 * taps (Stopping, Mozilla sign-out) claim nothing and so
 * cannot invalidate a live attempt's paint. A settling
 * attempt paints only while its token is still the engine's
 * current one — a newer attempt (or the cancel that
 * superseded it, which paints Idle itself) owns the word.
 * Belt: the cancelled Idle paint additionally refuses over
 * any settled word (Connected/Failed/…), so a non-funnel
 * owner that painted Connected meanwhile is never
 * flattened either;
 * Idle/in-flight words still resolve to Idle, so a genuine
 * cancel never sticks on Connecting. */
let toggleAttemptSeq = {};
function claimToggleAttempt(engine) {
  const token = (toggleAttemptSeq[engine] || 0) + 1;
  toggleAttemptSeq[engine] = token;
  return token;
}
function toggleAttemptCurrent(engine, token) {
  return toggleAttemptSeq[engine] === token;
}
function paintCancelledIdle(engine, token) {
  if (!toggleAttemptCurrent(engine, token)) return false;
  const word = engineState.get(engine);
  const w = String(word || '').trim().toLowerCase();
  if (w && w !== 'idle' && !isInFlightWord(word)) return false;
  engineState.set(engine, 'Idle');
  return true;
}
/* BUILD 2049 (Item 4, D-2): a timeout is NOT a verdict — after
 * any connect/disconnect rejection, the engine's REAL state is
 * re-read through the controllers' readRealState (the same
 * proof-grade surfaces reconcile() uses at boot) and THAT is
 * painted: Connected only on the engine's own proof-grade
 * reading; Failed only on a confirmed dead/failed reading (or
 * an unreachable re-read, and then the reason says the state
 * could not be confirmed — never the raw call error dressed as
 * a connect verdict). Returns the reading (or null). */
async function resolveFromRealState(engine, phase, stillCurrent) {
  const read = window.EmberControllers.readRealState;
  if (typeof read !== 'function') return null;
  let rs = null;
  try { rs = await read(engine, { sessionEngine: engine }); } catch { rs = null; }
  /* ADV2-1: the re-read is an await boundary too — a newer
   * attempt may own the word by the time it answers, and
   * painting this attempt's reading (or the unconfirmed
   * Failed) over it is the same stale-paint class. */
  if (typeof stillCurrent === 'function' && !stillCurrent()) {
    return { word: engineState.get(engine), running: isConnectedWord(engineState.get(engine)),
      staleAttempt: true };
  }
  if (!rs) {
    engineState.set(engine, 'Failed');
    return { word: 'Failed', running: false, detail: 'state could not be confirmed', unconfirmed: true };
  }
  const c = CTRLS[engine];
  if (engine === 'lantern') {
    // The Lantern controller's running accessor already tracks
    // the daemon word the re-read just refreshed.
  } else if (engine === 'v2ray' && rs.faces) {
    /* ADV8-1: the merged two-face reading carries each
     * face's proved-running truth — write it on the face it
     * belongs to (the old write stamped the Xray face for a
     * sing-box session and left sb.running stale). A face
     * with a connect flight/op owns its flag until its
     * attempt settles, so it is never written mid-connect. */
    for (const key of Object.keys(rs.faces)) {
      const face = CTRLS[key];
      if (face && !face._connectFlight &&
          !(face._unsettledOps && [...face._unsettledOps]
            .some(op => op.kind === 'connect'))) {
        face.running = !!rs.faces[key];
      }
    }
  } else if (c) {
    c.running = !!rs.running;
  }
  engineState.set(engine, rs.word);
  shellLog('shell resolveFromRealState engine=' + engine + ' phase=' + (phase || '') +
    ' word=' + rs.word + (rs.detail ? ' detail=' + rs.detail : ''));
  return rs;
}
/* BUILD 2067 fix ADV4-2 (round 4 High): the V2Ray engine
 * has two faces — Xray (CTRLS.v2ray) and sing-box
 * (CTRLS.singbox, word 'v2ray'). Cancel/disconnect used to
 * stop CTRLS[engine] (Xray) or key on sb.running, so a
 * sing-box connect (running=false until Connected) was
 * never stopped by a cancel and resurrected Connected
 * after the cancel's Idle paint. A face is ACTIVE when it
 * is running, has a connect flight, or has an unsettled
 * connect/stop operation (sing-box config-write phase has
 * the op but no flight yet). stopV2rayFaces stops every
 * active face — both when both are active, and both when
 * neither is (a stale Connected word / pre-controller
 * attempt cleanup: each idle stop is a gen bump + its own
 * proc-name stop, sing-box also deletes its credential
 * config). All stop() calls are INVOKED synchronously
 * before any await, so every face's generation bumps in
 * the same tick and no face can paint Connected while
 * the other face's stop is awaited. Errors: every face
 * is stopped even if one refuses; the first refusal
 * rethrows to the caller's real-state resolution. */
function v2rayFaceActive(face) {
  return !!(face && (face.running || face._connectFlight ||
    (face._unsettledOps && [...face._unsettledOps]
      .some(op => op.kind === 'connect' || op.kind === 'stop'))));
}
async function stopV2rayFaces() {
  const faces = [CTRLS.v2ray, CTRLS.singbox].filter(Boolean);
  const active = faces.filter(v2rayFaceActive);
  const targets = active.length ? active : faces;
  const pending = targets.map(face => {
    try { return Promise.resolve(face.stop()); }
    catch (e) { return Promise.reject(e); }
  });
  const results = await Promise.allSettled(pending);
  const bad = results.find(r => r.status === 'rejected');
  if (bad) throw bad.reason;
}
/* BUILD 2049 (Item 4, D-3): the deliberate cancel — a second
 * tap during Connecting. The engine's own stop path runs (its
 * generation bump invalidates the in-flight connect, which
 * settles as cancelled), the word resolves to Idle, and NO
 * dialog opens: a user cancel is not a failure. */
async function cancelInFlightConnect(engine, c) {
  /* ADV2-1: the cancel is the newest attempt — claiming the
   * token invalidates the in-flight connect's funnel paint,
   * and this path owns the Idle paint below. */
  const attemptToken = claimToggleAttempt(engine);
  userStoppedEngine[engine] = true; // BUILD 2062 (appearance/H-4): a deliberate cancel is a user stop
  shellLog('shell toggleConnect engine=' + engine + ' second tap during Connecting = deliberate cancel');
  try {
    if (engine === 'lantern') await c.disconnect();
    /* ADV4-2: cancel stops the ACTIVE V2Ray face(s) —
     * sing-box included — never only CTRLS[engine]. */
    else if (engine === 'v2ray') await stopV2rayFaces();
    else if (typeof c.stop === 'function') await c.stop();
  } catch (e) {
    // The cancel's teardown was refused — resolve from the
    // engine's real state instead of painting the refusal.
    await resolveFromRealState(engine, 'cancel',
      () => toggleAttemptCurrent(engine, attemptToken));
    refreshRailStates(); refreshConnectBar();
    return;
  }
  /* ADV2-1: a reconnect that started while the teardown (or
   * the V2Ray session cleanup) was awaited owns the word,
   * the hop and the traffic session now — this cancel must
   * not paint Idle over it, end its session, or note a
   * cancellation the user already superseded. */
  if (!toggleAttemptCurrent(engine, attemptToken)) {
    refreshRailStates(); refreshConnectBar();
    return;
  }
  if (engine === 'v2ray') {
    /* ADV3-4: the hop-stop await below is itself a boundary
     * the check above cannot cover — a reconnect during it
     * owns the traffic session by the time this cancel
     * resumes, and ending the session unconditionally nulled
     * the NEW session's bookkeeping under its Connected word.
     * Capture the session this cancel may end, recheck the
     * token after the hop await, and end by identity: stale
     * after a reconnect ends nothing of B's; stale after a
     * failed reconnect still ends the unreplaced old session.
     * (paintCancelledIdle rechecks the token for the paint.) */
    const sessionAtCancel = trafficSession;
    if (v2rayHopActive) { v2rayHopActive = false; await BYEDPI.stopForHop().catch(() => {}); }
    if (!toggleAttemptCurrent(engine, attemptToken)) {
      await endTrafficSession(sessionAtCancel).catch(() => {});
      refreshRailStates(); refreshConnectBar();
      return;
    }
    await endTrafficSession(sessionAtCancel).catch(() => {});
  }
  /* ADV11-1: the cancelled attempt's stamp dies here —
   * only while this cancel is still current (a reconnect
   * during teardown owns its own stamp and the token). */
  if (engine === 'v2ray' && toggleAttemptCurrent(engine, attemptToken)) {
    v2rayAttemptProfile = null;
  }
  if (paintCancelledIdle(engine, attemptToken)) {
    showSvcNote((ENGINE_LABEL[engine] || 'Engine') + ' connect cancelled.');
  }
  refreshRailStates(); refreshConnectBar();
}
/* BUILD 2062 (appearance/H-4): auto-reconnect policy + notifications.
 * autoReconnectState tracks the one in-flight retry (single-engine
 * design — only one engine is live at a time, so one timer is
 * enough); autoReconnectWasLive marks engines that reached
 * Connected in this session; userStoppedEngine records a
 * user-initiated stop per engine (set by toggleConnect's disconnect
 * path and by cancelInFlightConnect, cleared when a connect starts)
 * so a deliberate disconnect is never re-dialled. */
let autoReconnectState = { timer: null, attempts: 0, engine: null };
let autoReconnectWasLive = {};
let userStoppedEngine = {};
function notifyIfEnabled(title, body) {
  if (!settingGet('notifications')) return;
  try {
    if (typeof Notification === 'undefined') return;
    new Notification(title, { body: String(body || '') });
  } catch {}
}
function autoReconnectOnWord(eng, word) {
  if (!eng) return;
  if (isConnectedWord(word)) {
    autoReconnectWasLive[eng] = true;
    if (autoReconnectState.timer) { clearTimeout(autoReconnectState.timer); autoReconnectState.timer = null; }
    if (autoReconnectState.engine === eng) { autoReconnectState.attempts = 0; autoReconnectState.engine = null; }
    notifyIfEnabled('Connected', (ENGINE_LABEL[eng] || eng) + ' is connected.');
    return;
  }
  if (String(word) !== 'Failed') return;
  notifyIfEnabled('Connection failed', (ENGINE_LABEL[eng] || eng) + ' failed.');
  if (!settingGet('autoReconnect')) return;
  if (!autoReconnectWasLive[eng]) return; // never connected here — nothing to re-dial
  if (userStoppedEngine[eng]) return;     // the user stopped it on purpose
  /* BUILD 2066 GA (M-1R): never schedule a Mozilla re-dial
   * into a sign-out delete — the account it would reconnect
   * against is being removed. */
  if (eng === 'mozilla' && mozillaSigningOut) return;
  if (autoReconnectState.timer) return;    // a retry is already scheduled
  const maxAttempts = Number(settingGet('reconnectAttempts')) || 3;
  if (autoReconnectState.attempts >= maxAttempts) {
    showSvcNote((ENGINE_LABEL[eng] || eng) + ' reconnect gave up after ' + maxAttempts + ' attempts — tap Connect to retry.');
    autoReconnectState.attempts = 0;
    return;
  }
  const delayMs = (Number(settingGet('reconnectDelaySec')) || 10) * 1000;
  autoReconnectState.engine = eng;
  autoReconnectState.timer = setTimeout(() => {
    autoReconnectState.timer = null;
    /* Fire only from a settled Failed/Idle word: a manual
     * attempt in flight (or Connected) must never be
     * cancelled by the retry toggle. */
    const fireWord = String(engineState.get(eng) || '');
    if (fireWord !== 'Failed' && fireWord !== 'Idle') return;
    if (userStoppedEngine[eng]) return;
    /* ADV11-2 audit sibling: the autoReconnect toggle was
     * read at schedule time — turning it off during the
     * delay still re-dialled. Re-read it at fire time and
     * drop the re-dial without consuming an attempt
     * (reconnectAttempts/reconnectDelaySec stay schedule-
     * time rate parameters). */
    if (!settingGet('autoReconnect')) return;
    /* BUILD 2066 GA (M-1R): sign-out began after this retry
     * was scheduled — the re-dial must not fire into the
     * delete. Dropped without consuming an attempt and
     * without calling toggleConnect (whose own guard is the
     * second line); after a completed sign-out there is no
     * account to reconnect, and after a failed one the user
     * connects manually with the honest state in front of
     * them. */
    if (eng === 'mozilla' && mozillaSigningOut) return;
    autoReconnectState.attempts++;
    toggleConnect(eng).catch(() => {});
  }, delayMs);
  showSvcNote((ENGINE_LABEL[eng] || eng) + ' failed — reconnecting in ' + Math.round(delayMs / 1000) + ' s (attempt ' + (autoReconnectState.attempts + 1) + ' of ' + maxAttempts + ').');
}
/* BUILD 2062 (H-6): Lantern session recording. The Lantern
 * daemon exposes NO byte counters (no trafficSession exists for
 * it, unlike V2Ray's /debug/vars poller), so a recorded session
 * carries start/end times, exit and latency — bytes stay null
 * (never fabricated). The record is what the Lantern page paints:
 * Recent sessions (last 3), the 7-day week chart (connected
 * minutes per day) and the time totals. A session left open by a
 * previous run (app closed mid-session) is marked interrupted at
 * boot, never given a fabricated end time. */
const LANTERN_SESSION_CAP = 30;
let currentLanternSession = null; // open session, or null
/* BUILD 2062 FIX (MATRIX-4): the interrupted-marking + last-exit
 * restore used to live ONLY in importBackup() — boot() never ran
 * it, so an open session from a crashed run stayed invisible in
 * Recent until a backup import, and the rail footer never showed
 * the last exit after a restart. One function, called from BOTH
 * boot() and importBackup(). Sessions left open are marked
 * interrupted (never given a fabricated end time); the last exit
 * is restored from the newest recorded session that has one. */
function markInterruptedLanternSessions() {
  try {
    const openSessions = (store.lanternSessions || []).filter(s => s && !s.endedAt);
    if (openSessions.length) {
      openSessions.forEach(s => { s.interrupted = true; });
      storeSet('lanternSessions', store.lanternSessions).catch(() => {});
    }
    const lastExitSession = (store.lanternSessions || []).find(s => s && s.exit);
    if (lastExitSession) window.__emberLanternLastExit = lastExitSession.exit;
  } catch {}
}
function lanternSessions() { return Array.isArray(store.lanternSessions) ? store.lanternSessions : []; }
async function persistLanternSessions() { await storeSet('lanternSessions', lanternSessions()).catch(() => {}); }
function lanternSessionMinutes(s) {
  if (!s || !s.startedAt || !s.endedAt) return null;
  /* Whole minutes (display grade — the totals and the chart are
   * minute-granular; sub-minute precision would be false precision). */
  return Math.max(0, Math.round((new Date(s.endedAt) - new Date(s.startedAt)) / 60000));
}
function fmtDurationMin(min) {
  const m = Math.max(0, Math.round(min || 0));
  if (m < 60) return m + ' min';
  return Math.floor(m / 60) + ' h ' + (m % 60) + ' min';
}
function startLanternSession() {
  if (currentLanternSession) return;
  lanternLiveLatencyMs = null; // BUILD 2073 (V-4): reconnect resets
  currentLanternSession = { startedAt: new Date().toISOString(), endedAt: null, exit: null, latencyMs: null, downBytes: null, upBytes: null };
  store.lanternSessions = [currentLanternSession, ...lanternSessions()].slice(0, LANTERN_SESSION_CAP);
  persistLanternSessions();
  /* The exit/latency arrive async from the daemon's selected()
   * (the same source the page paint uses); a failure leaves them
   * null — the session is still recorded. */
  CTRLS.lantern.selected().then(sel => {
    if (!currentLanternSession || !sel) return;
    currentLanternSession.exit = sel.name || sel.id || sel.serverId || null;
    currentLanternSession.latencyMs = (sel.ping != null ? sel.ping : (sel.latency != null ? sel.latency : null));
    if (currentLanternSession.exit) window.__emberLanternLastExit = currentLanternSession.exit;
  }).catch(() => {});
}
async function closeLanternSession() {
  lanternLiveLatencyMs = null; // BUILD 2073 (V-4): disconnect resets
  if (!currentLanternSession) return;
  const s = currentLanternSession; currentLanternSession = null;
  s.endedAt = new Date().toISOString();
  /* BUILD 2063 (H-6): real adapter-counter bytes captured by
   * the controller at disconnect; null stays null (honest). */
  try {
    const b = CTRLS.lantern && CTRLS.lantern.lastSessionBytes;
    if (b) { s.upBytes = b.upBytes; s.downBytes = b.downBytes; }
  } catch {}
  try {
    const sel = await CTRLS.lantern.selected();
    if (sel) {
      if (!s.exit) s.exit = sel.name || sel.id || sel.serverId || null;
      if (s.latencyMs == null) s.latencyMs = (sel.ping != null ? sel.ping : (sel.latency != null ? sel.latency : null));
    }
  } catch {}
  if (s.exit) window.__emberLanternLastExit = s.exit;
  await persistLanternSessions();
  paintLanternSessions();
}
/* BUILD 2063 (W-E, H-3): Lantern IS kill-switch covered now
 * (KILLSWITCH_ENGINES + host baseline-diff identification).
 * The old warnLanternKillSwitchGap is gone: protection either
 * arms, or killSwitchArm surfaces the named refusal — never a
 * silent unprotected session, never a guessed interface. */
/* BUILD 2062 (H-7): Proxy capture mode sets the Windows
 * system proxy — V2Ray only. On the transition INTO Connected
 * with tunMode off, the system proxy points at the live
 * SOCKS inbound (socks=127.0.0.1:<port> — the socks= form,
 * because Xray's inbound is SOCKS-only; a bare host:port
 * would be read by WinINET as an HTTP proxy for every
 * protocol and fail against it). On the first transition OUT
 * of Connected the backed-up setting is restored — a setting
 * another program replaced is left alone (the helper's
 * restore only undoes this program's). A failed set warns
 * (the tunnel itself is still up) and leaves the proxy
 * untouched — apps must then be configured by hand. Mozilla
 * is NOT driven here: its core manages its own system proxy
 * via its settings (setSystemProxy), and Lantern has no
 * local inbound to point at. Boot adoption included:
 * reconcile stamps Connected through engineState. */
let activeSysproxyServer = null;
/* BUILD 2067 fix ADV7-1 (adversarial round-7 Medium): this
 * observer was unserialized. A held set landed after the
 * disconnect (activeSysproxyServer was assigned only in
 * .then(), so leaving Connected issued no restore) and left
 * the Windows system proxy pointing at the dead local SOCKS;
 * a held restore could land after a reconnect's fresh set
 * and remove the live session's proxy (same server string).
 * The kill-switch driver solved this exact class with one
 * serialized call chain (killSwitchCall) — sysproxy now uses
 * the same shape: EVERY set/restore (the restore retry
 * included, as one link) runs on sysproxyChain in issue
 * order, so a restore can never overtake the set it undoes
 * and a reconnect set can never be overtaken by the prior
 * restore. Ownership is assigned at ISSUE, not at settle
 * (activeSysproxyServer + an id, because the server string
 * alone cannot tell session A's set from session B's), so
 * leaving Connected always queues the restore behind a
 * still-held set. A set link also rechecks the live word at
 * EXECUTION: superseded before it ran (disconnect/reconnect
 * while queued behind a restore), it issues nothing — the
 * restore queued behind it still runs and is a harmless
 * ours:false no-op. A restore link deliberately does NOT
 * skip on a Connected word: chain order already puts the
 * reconnect's set after it, and a TUN-mode reconnect queues
 * no set at all, so skipping would leave the proxy behind.
 * Leaves behind: no system proxy after disconnect (the
 * restore is queued at the first word out of Connected and
 * lands after any held set); quit is covered host-side
 * (main.js serializes the helper verbs and tracks the
 * server from set issue, so the quit settle's restore
 * queues behind a held set). */
let activeSysproxyId = 0;
let sysproxySeq = 0;
let sysproxyChain = Promise.resolve();
function sysproxyCall(op) {
  const run = sysproxyChain.then(op);
  sysproxyChain = run.then(() => {}, () => {});
  return run;
}
/* ADV9-1: the port derives from the active face
 * (v2rayLiveSocksPort beside liveProfileSession) — a
 * sing-box session sets socks=127.0.0.1:20862, never the
 * dead Xray 10808. */
function sysproxyOnWord(eng, word) {
  if (eng !== 'v2ray') return;
  /* REPAIR 2094 lane B (audit M1): set the system proxy at
   * connect START, not after Connected. During
   * Starting/Connecting/proof, WinINET apps previously stayed
   * on direct settings — a connect-window DNS/traffic leak.
   * Pointing them at the (not yet answering) local SOCKS
   * fails closed instead: connection refused beats direct.
   * Restore only on Stopping/Idle/Failed. Apps ignoring
   * WinINET or using their own DNS/DoH are never captured in
   * Proxy mode — the Settings copy and Home proof row state
   * that limit. */
  const captureActive = (w) => {
    const s = String(w || '').trim().toLowerCase();
    return ['connected', 'unproven', 'starting', 'connecting',
      'registering', 'reconnecting'].includes(s);
  };
  if (captureActive(word)) {
    if (settingGet('tunMode') === false && !activeSysproxyServer) {
      const server = 'socks=127.0.0.1:' + v2rayLiveSocksPort();
      /* ADV7-1: ownership at issue (see the chain comment). */
      const id = ++sysproxySeq;
      activeSysproxyServer = server;
      activeSysproxyId = id;
      sysproxyCall(async () => {
        /* ADV7-1 word recheck at execution: a set superseded
         * while queued (ownership moved to a newer session,
         * or the word already left Connected) issues nothing;
         * the restore queued behind it still runs. */
        if (activeSysproxyId !== id ||
            !captureActive(engineState.get('v2ray'))) return;
        try {
          const r = await svc('sysproxy.set', { server });
          if (r && r.taken && activeSysproxyId === id &&
              captureActive(engineState.get('v2ray'))) {
            showSvcNote('Proxy mode: another program (' + (r.takenBy || 'unknown') + ') replaced the system proxy — your apps may not be using Ember.');
          }
        } catch (e) {
          /* A superseded set's failure is not this session's
           * news, and must not clear a newer session's
           * ownership (same server string). */
          if (activeSysproxyId !== id) return;
          activeSysproxyServer = null;
          activeSysproxyId = 0;
          if (captureActive(engineState.get('v2ray'))) {
            showSvcNote('Proxy mode: the Windows system proxy could not be set (' + String((e && e.message) || e) + ') — configure apps to use 127.0.0.1:' + v2rayLiveSocksPort() + ' by hand.');
            try { if (typeof paintHome === 'function') paintHome(); } catch {}
          }
        }
      });
    }
    return;
  }
  if (activeSysproxyServer) {
    const server = activeSysproxyServer;
    activeSysproxyServer = null;
    activeSysproxyId = 0;
    /* BUILD 2062 FIX (review W-7): the restore failure was
     * swallowed (.catch(() => {})) — the system proxy then
     * stayed pointed at the dead local SOCKS port with no
     * indication, and apps could not reach the internet. The
     * helper answers {ours} (L-4): ours === false means our
     * setting is gone; ours === true means it is STILL in
     * place — that is a failure too, not a success. One retry,
     * then a loud note naming the server + a shell.log line so
     * the next PC log shows the attempt. (Quit is covered by
     * the quit settle's own restore; this is the live
     * disconnect, where the app stays open.) */
    const restoreOnce = () => svc('sysproxy.restore', { server }).then(r => {
      if (r && r.ours === false) return true;
      throw new Error('the system proxy still points at ' + server);
    });
    /* ADV7-1: the restore + its one retry are ONE chain
     * link, queued behind any held set and ahead of any
     * reconnect set — neither can interleave with it. */
    sysproxyCall(() => restoreOnce().catch(() => restoreOnce()).catch(e => {
      showSvcNote('Proxy mode: the Windows system proxy could not be restored (' + String((e && e.message) || e) + ') — it may still point at ' + server + '. Turn the proxy off in Windows Settings, or reconnect and disconnect again.');
      shellLog('shell sysproxy restore FAILED server=' + server + ' error=' + String((e && e.message) || e));
    }));
  }
}
function lanternSessionOnWord(eng, word) {
  if (eng !== 'lantern') return;
  if (isConnectedWord(word)) { startLanternSession(); return; }
  if (currentLanternSession) closeLanternSession().catch(() => {});
}
function lanternServerMs(srv) {
  if (!srv) return null;
  for (const k of ['ping', 'latency', 'delay', 'latencyMs', 'pingMs', 'rtt']) {
    if (typeof srv[k] === 'number' && Number.isFinite(srv[k]) && srv[k] > 0) return srv[k]; // BUILD 2072 (U-6): 0 = no result
  }
  return null;
}
function lanternServerLabel(srv) {
  if (!srv) return 'Automatic';
  return srv.name || srv.city || srv.country || srv.id || srv.serverId || 'Server';
}
/* BUILD 2070 (owner: «سرور گفتم لود بشه انتخاب کنم راحت» +
 * page was decoration while Connected): Lantern servers load
 * into a tappable list (Mozilla-page style, ping chips), and
 * the session/speed fields paint LIVE from the adapter
 * counters while the page is open — no decorative dashes. */
let lanternLiveTimer = null;
let lanternLivePrev = null;
/* lanternLiveLatencyMs declared with the cycle state above (2073). */
async function paintLanternServers() {
  const mount = document.getElementById('lantern-servers');
  if (!mount) return;
  const guard = CTRLS.lantern.cycleGuard ? CTRLS.lantern.cycleGuard() : null;
  let list = [];
  let sel = null;
  try {
    const servers = await CTRLS.lantern.servers();
    list = Array.isArray(servers) ? servers
      : (servers && (servers.servers || servers.data)) || [];
    sel = await CTRLS.lantern.selected().catch(() => null);
  } catch (e) {
    mount.innerHTML = '<div class="note">Servers could not load: ' +
      esc(String((e && e.message) || e)) + '</div>';
    return;
  }
  const selId = sel && (sel.id || sel.serverId);
  if (!list.length) {
    mount.innerHTML = '<div class="note">The Lantern daemon returned no servers yet — connect once and reopen this page.</div>';
    return;
  }
  mount.innerHTML = list.map((srv) => {
    const id = srv.id || srv.serverId || '';
    const isSel = id && id === selId;
    const sub = [srv.country, srv.city].filter(Boolean).join(' \u00b7 ') ||
      (srv.protocol || 'Lantern exit');
    return '<div class="kv lantern-srv" data-lantern-server="' + esc(id) +
      '" style="cursor:pointer;' + (isSel ? 'background:rgba(255,122,41,.08);border-radius:8px' : '') +
      '"><span class="k">' + esc(lanternServerLabel(srv)) +
      (isSel ? ' \u25cf' : '') + '<br><small>' + esc(sub) + '</small></span>' +
      '<span class="v">' + pingChipHtml(lanternServerMs(srv)) + '</span></div>';
  }).join('') +
    '<div class="note" style="margin-top:6px">Ping: <span style="color:var(--green)">\u25cf \u2264120 ms fast</span> ' +
    '<span style="color:var(--amber)">\u25cf 121-399 ms slow</span> ' +
    '<span style="color:var(--red)">\u25cf \u2265400 ms very slow</span></div>';
  mount.querySelectorAll('[data-lantern-server]').forEach((row) => {
    row.onclick = async () => {
      const id = row.getAttribute('data-lantern-server');
      if (!id) return;
      /* ADV7-3 shape: a list painted before a connect/disconnect
       * must not switch the server under the newer session. */
      if (guard && CTRLS.lantern.cycleGuardStale(guard)) {
        showSvcNote('Lantern state changed — server list refreshed, tap again.');
        paintLanternServers().catch(() => {});
        return;
      }
      try {
        await CTRLS.lantern.selectServer(id);
        lanternLiveLatencyMs = null; // BUILD 2073 (V-4): switch resets
        paintLanternLatency(null); // BUILD 2074 (W-4): repaint/clear DOM
        showSvcNote('Lantern server selected.');
        paintLanternServers().catch(() => {});
        paintEnginePage();
      } catch (e) { showSvcError(e); }
    };
  });
  /* Exit/latency fields from the SELECTED server record. */
  const selSrv = list.find((x) => (x.id || x.serverId) === selId) || sel;
  const set = (id, txt) => { const el = document.getElementById(id); if (el) el.textContent = txt; };
  if (selSrv) {
    set('lantern-exit', lanternServerLabel(selSrv));
    const ms = lanternServerMs(selSrv);
    /* BUILD 2073 (V-4): a selected server with no measured
     * latency clears the previous server's live value.
     * BUILD 2074 (W-4): and repaints/clears the DOM nodes
     * (lantern-latency + speed statnum stayed stale). */
    if (ms == null) {
      lanternLiveLatencyMs = null;
      paintLanternLatency(null);
    } else {
      lanternLiveLatencyMs = Math.round(ms);
      paintLanternLatency(ms);
    }
  }
}
async function paintLanternLive() {
  if (currentScreen !== 'lantern') return;
  const set = (id, txt) => { const el = document.getElementById(id);
    if (el && el.textContent !== txt) el.textContent = txt; };
  paintLanternSessions();
  const connected = isConnectedWord(engineState.get('lantern'));
  if (connected && lanternLiveLatencyMs != null) {
    set('lantern-last-latency', lanternLiveLatencyMs + ' ms');
  }
  /* BUILD 2083 (L1): adapterStats identification PINS the
   * adapter host-side. Polling it while disconnected/connecting
   * (2070) could pin a foreign/stale TUN (another engine's, a
   * residue adapter) as Lantern's, after which the proof counter
   * lane read the wrong counters and disconnected a working
   * tunnel. Live stats only while Connected. */
  let live = null;
  if (connected) {
    try { live = await CTRLS.lantern.liveStats(); } catch { live = null; }
  }
  if (currentScreen !== 'lantern') return;
  if (connected && live && live.ok) {
    const speedCard = cardByHead(document, /speed/i);
    setStat(speedCard, 'upload', live.sessionUpBytes);
    setStat(speedCard, 'download', live.sessionDownBytes);
    if (live.sessionDownBytes != null) set('lantern-last-down', fmtBytes(live.sessionDownBytes));
    if (live.sessionUpBytes != null) set('lantern-last-up', fmtBytes(live.sessionUpBytes));
    const now = Date.now();
    if (lanternLivePrev && lanternLivePrev.at < now) {
      const dt = (now - lanternLivePrev.at) / 1000;
      const downRate = Math.max(0, (live.downBytes - lanternLivePrev.down) / dt);
      const upRate = Math.max(0, (live.upBytes - lanternLivePrev.up) / dt);
      set('lantern-speed', fmtBytes(downRate) + '/s down \u00b7 ' + fmtBytes(upRate) + '/s up');
    }
    lanternLivePrev = { at: now, up: live.upBytes, down: live.downBytes };
  } else if (connected) {
    set('lantern-speed', 'adapter counters unavailable');
  }
}
function startLanternLivePolling() {
  if (lanternLiveTimer) return;
  let ticking = false;
  const tick = () => {
    if (currentScreen !== 'lantern') {
      if (lanternLiveTimer) lanternLiveTimer.stop();
      lanternLiveTimer = null; lanternLivePrev = null;
      return;
    }
    if (ticking) return; // never overlap paints
    ticking = true;
    paintLanternLive().catch(() => {}).finally(() => { ticking = false; });
  };
  /* REPAIR 2090 perf: visibility-paused like every telemetry
   * poll (was a plain interval painting into a hidden window). */
  lanternLiveTimer = telemetryEvery(tick, 2000);
  tick();
}
function paintLanternSessions() {
  const set = (id, txt) => { const el = document.getElementById(id); if (el) el.textContent = txt; };
  const list = lanternSessions();
  /* AUDIT 2094 L1: one pass over the sessions for everything
   * this paint needs (was filter+filter+filter/reduce+loop
   * over all closed sessions every 2 s tick, plus an
   * unconditional week-chart innerHTML rebuild below).
   * Interrupted sessions (endedAt null, interrupted true — the
   * app closed mid-session) are shown in Recent too; only
   * closed sessions feed the time totals. */
  const displayable = [];
  let last = null;
  let todayMin = 0;
  const weekMin = [0, 0, 0, 0, 0, 0, 0]; // index 0 = 6 days ago, 6 = today
  const todayStart = new Date(); todayStart.setHours(0, 0, 0, 0);
  for (const s of list) {
    if (!s) continue;
    if ((s.endedAt || s.interrupted) && displayable.length < 3) displayable.push(s);
    if (!s.endedAt) continue;
    if (!last) last = s;
    const dStart = new Date(s.startedAt); dStart.setHours(0, 0, 0, 0);
    const d = Math.floor((todayStart - dStart) / 86400000);
    if (d >= 0 && d < 7) {
      const mins = lanternSessionMinutes(s) || 0;
      weekMin[6 - d] += mins;
      if (d === 0) todayMin += mins;
    }
  }
  const box = document.getElementById('lantern-sessions');
  /* BUILD 2084 (freeze): the 2 s live poll rebuilt the
   * sessions + week-chart innerHTML every tick even when
   * nothing changed. Signature-skip the rebuilds (live
   * duration is minute-granular, so the minute bucket is
   * part of the signature); text stats below still update. */
  const sessSig2084 = JSON.stringify([
    currentLanternSession ? [currentLanternSession.startedAt,
      currentLanternSession.exit, Math.floor(Date.now() / 60000)] : null,
    displayable.slice(0, 3).map(x => [x.startedAt, x.endedAt,
      x.exit, x.latencyMs, x.interrupted ? 1 : 0]),
  ]);
  if (box && box.dataset && box.dataset.sig2084 === sessSig2084) {
    /* rows unchanged — skip innerHTML rebuild */
  } else if (box) {
    if (box.dataset) box.dataset.sig2084 = sessSig2084;
    const rows = [];
    if (currentLanternSession) rows.push(Object.assign({}, currentLanternSession, { live: true }));
    rows.push(...displayable.slice(0, Math.max(0, 3 - rows.length)));
    if (!rows.length) {
      box.innerHTML = '<div class="note" style="margin-top:6px">No sessions recorded yet &mdash; connect and they appear here.</div>';
    } else {
      box.innerHTML = rows.map(s => {
        const when = new Date(s.startedAt);
        const whenTxt = when.toLocaleDateString() + ' ' + when.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
        const dur = s.live ? fmtDurationMin((Date.now() - new Date(s.startedAt)) / 60000) + ' &middot; live'
          : (s.interrupted ? 'interrupted' : fmtDurationMin(lanternSessionMinutes(s)));
        return '<div class="kv"><span class="k">' + esc(s.exit || 'Lantern') + ' &middot; ' + esc(whenTxt) + '</span><span class="v">' + dur + (s.latencyMs != null ? ' &middot; ' + s.latencyMs + ' ms' : '') + '</span></div>';
      }).join('');
    }
  }
  /* BUILD 2063 (H-6): Download/Upload are the last session's
   * adapter-counter bytes when recorded; "—" only when the
   * adapter could not be identified (never fabricated). */
  set('lantern-last-down', last && last.downBytes != null ? fmtBytes(last.downBytes) : '—');
  set('lantern-last-up', last && last.upBytes != null ? fmtBytes(last.upBytes) : '—');
  /* BUILD 2072 (U-7): while connected the stat is the LIVE
   * selected-server latency — the 2 s poll must not revert
   * it to the last closed session. */
  set('lantern-last-latency',
    (currentLanternSession && lanternLiveLatencyMs != null)
      ? lanternLiveLatencyMs + ' ms'
      : (last && last.latencyMs != null && last.latencyMs > 0
        ? last.latencyMs + ' ms' : '—'));
  set('lantern-data-today', fmtDurationMin(todayMin));
  /* BUILD 2062 FIX (MATRIX-3): set() assigns textContent, so the
   * literal middle dot (U+00B7) is used here — '&middot;' rendered
   * as visible text. The innerHTML rows above keep '&middot;'. */
  if (currentLanternSession) set('lantern-data-session', fmtDurationMin((Date.now() - new Date(currentLanternSession.startedAt)) / 60000) + ' · connected');
  else set('lantern-data-session', last ? fmtDurationMin(lanternSessionMinutes(last)) + ' · last session' : '0 min · not connected');
  set('lantern-data-week', fmtDurationMin(weekMin.reduce((a, b) => a + b, 0)));
  const weekBox = document.getElementById('lantern-week-chart');
  /* AUDIT 2094 L1: signature-skip the week chart like the
   * sessions list above — it rebuilt innerHTML (DOM/layout
   * churn) on every 2 s tick even when nothing changed. */
  const weekSig = weekMin.join(',') + '|' + new Date().getDay();
  if (weekBox && !(weekBox.dataset && weekBox.dataset.weekSig === weekSig)) {
    if (weekBox.dataset) weekBox.dataset.weekSig = weekSig;
    const max = Math.max.apply(null, weekMin.concat([1]));
    const days = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
    const todayDow = new Date().getDay();
    weekBox.innerHTML = weekMin.map((m, i) => {
      const dow = days[(todayDow - 6 + i + 7) % 7];
      const h = Math.max(2, Math.round((m / max) * 34));
      return '<div style="flex:1;display:flex;flex-direction:column;align-items:center;gap:4px"><div style="width:100%;max-width:22px;height:' + h + 'px;background:' + (m > 0 ? '#FF7A29' : 'var(--line2)') + ';border-radius:4px 4px 0 0"></div><div style="font-size:10px;color:var(--dim)">' + dow + '</div></div>';
    }).join('');
  }
}
async function toggleConnect(engine) {
  if (appLocked) { shellLog('shell toggleConnect ignored: app is locked'); return; }
  if (typeof window !== 'undefined' && window.__emberRehydratePromise) {
    await window.__emberRehydratePromise; // BUILD 2102: never connect on half-decrypted profiles
  }
  /* ADV10-1 choke point: a face is never an engine — any
   * caller still passing 'singbox' lands on the v2ray word
   * and the full funnel (connect AND disconnect cleanup),
   * never the dead else-branch c.toggle. */
  engine = wordOfFace(engine);
  if (!engine || !CTRLS[engine]) return;
  const c = CTRLS[engine];
  // BUILD 2047 (item 9): entry instrumentation — engine, the
  // state word at entry, and whether a profile is selected.
  /* ADV11-1: the entry log names the session while
   * connected/in-flight, the selection pre-connect — never
   * another engine's selected profile. */
  const entryProfile = (isConnectedWord(engineState.get(engine)) ||
      isInFlightWord(engineState.get(engine)))
    ? connectedProfileFor(engine) : selectedProfileFor(engine);
  shellLog('shell toggleConnect engine=' + engine + ' state=' + engineState.get(engine) +
    ' running=' + !!c.running + ' profile=' + (entryProfile ? entryProfile.name : 'none'));
  // BUILD 2049 (Item 4, D-3): a second tap during Connecting
  // is a DELIBERATE CANCEL — it routes to the engine's stop
  // path and resolves to Idle (no dialog). This supersedes the
  // 2047 H3 refusal note for the Connecting family; a tap
  // during Stopping remains the only refused tap. (The 2046
  // anti-shape is locked the other way: a SETTLED Connected
  // engine's second tap is its normal disconnect, below —
  // cancel applies only while Connecting.)
  const entryWord = String(engineState.get(engine) || '').trim().toLowerCase();
  if (entryWord === 'stopping') {
    /* BUILD 2059 Phase 2 scan-to-zero F2: engineLabel() never
     * existed (not even in 2058) — the file's own idiom is
     * (ENGINE_LABEL[engine] || engine). */
    showSvcNote((ENGINE_LABEL[engine] || engine) + ' is already stopping — wait for it to finish.');
    shellLog('shell toggleConnect engine=' + engine + ' ignored: already stopping');
    return;
  }
  /* A manual connect supersedes any pending auto-reconnect. */
  if (autoReconnectState.timer && autoReconnectState.engine === engine &&
      !isConnectedWord(engineState.get(engine)) && !isInFlightWord(engineState.get(engine))) {
    clearTimeout(autoReconnectState.timer);
    autoReconnectState.timer = null;
    autoReconnectState.attempts = 0;
    autoReconnectState.engine = null;
  }
  if (isInFlightWord(engineState.get(engine)) && !isConnectedWord(engineState.get(engine))) {
    await cancelInFlightConnect(engine, c);
    return;
  }
  // Capture mode (FIX-ROUND4): the canonical setting, read fresh at
  // every connect — Proxy mode is tunMode === false. Passed into
  // every ProcEngine-family start below (controllers resolve the
  // same value from window.__emberSettings when no opts arrive).
  // The emergency walk's retries and auto-connect call this same
  // function, so they inherit the live setting — including a mode
  // the walk itself just switched.
  const proxyMode = settingGet('tunMode') === false;
  // BUILD 2047 (item 2): paint the in-flight word SYNCHRONOUSLY
  // at tap time, before the first awaited service call — the
  // controllers refine it (Starting / Registering / …) as the
  // connect proceeds, and the catch below resolves it to Failed.
  // Without this, a connect whose first step is a slow await
  // (sing-box config write)
  // showed a dead, idle-looking ring until it finished.
  // BUILD 2048 (scan F-8): capture wasConnected BEFORE the
  // pre-paint below overwrites the word. LanternEngine has no
  // `running` property, so a Connected Lantern was repainted
  // 'Stopping' first and the lantern branch's === 'Connected'
  // test could NEVER be true — tapping DISCONNECT re-connected.
  // The branch now tests this captured value.
  const wasConnected = isConnectedWord(engineState.get(engine));
  /* BUILD 2066 GA (M-1R): a Mozilla CONNECT must not start
   * during the sign-out delete — every funnel lands here
   * (hero Connect, shortcut, emergency walk, auto-reconnect
   * timer), so the guard lives in the funnel, not at call
   * sites. Refused honestly with a note and NO state paint
   * (a Connecting word or a Failed/emergency dialog would
   * both lie); the auto-reconnect bookkeeping below is not
   * touched either. A deliberate DISCONNECT (wasConnected)
   * and the in-flight cancel above stay allowed during
   * sign-out — stopping is always safe. */
  if (engine === 'mozilla' && !wasConnected && mozillaSigningOut) {
    showSvcNote('Mozilla sign-out is still in progress — wait for it to finish, then connect.');
    shellLog('shell toggleConnect engine=mozilla ignored: sign-out in progress');
    return;
  }
  /* BUILD 2062 (appearance/H-4): the auto-reconnect flag — a
   * deliberate disconnect suppresses re-dial; starting a connect
   * clears it (and any pending retry timer for this engine). */
  if (wasConnected) userStoppedEngine[engine] = true;
  else {
    delete userStoppedEngine[engine];
    if (autoReconnectState.timer && autoReconnectState.engine === engine) {
      clearTimeout(autoReconnectState.timer); autoReconnectState.timer = null;
      autoReconnectState.attempts = 0; autoReconnectState.engine = null;
    }
  }
  const togglePhase = wasConnected ? 'disconnect' : 'connect';
  /* ADV2-1: claim funnel ownership for this attempt (after
   * every refusal above, so a refused tap never invalidates
   * the live attempt). The catch and the early Mozilla
   * Idle paints below settle only while this token is
   * still current. */
  const attemptToken = claimToggleAttempt(engine);
  /* ADV8-1 audit sibling: the Stopping/Connecting pre-paint
   * keyed on CTRLS[engine].running (the Xray face) — a
   * sing-box session with a non-Connected word pre-painted
   * Connecting for what is a disconnect. Either V2Ray face
   * active means this tap stops something. */
  const faceLive = c.running || isConnectedWord(engineState.get(engine)) ||
    (engine === 'v2ray' && (v2rayFaceActive(CTRLS.v2ray) || v2rayFaceActive(CTRLS.singbox)));
  engineState.set(engine, faceLive ? 'Stopping' : 'Connecting');
  try {
    /* REPAIR 2094 lane B (audit H2): kill-switch connect gate
     * — a connect (never a disconnect) waits for the pending
     * ruleset to land before ANY engine branch below starts
     * TUN/core/daemon work, and refuses on arm failure. Every
     * funnel lands here (hero, shortcut, emergency walk,
     * auto-reconnect, switch-by-reconnect), so the gate lives
     * here, not at call sites. faceLive is exactly the
     * disconnect intent the branches below re-derive.
     * REPAIR 2094 final4 L2: Mozilla gates HERE too, before
     * its bootstrap-donor prepare — the pending ruleset now
     * permits the donor programs (host integration.js
     * resolveKillSwitchPendingPrograms), so arming first no
     * longer blocks the donor, and the prepare window no
     * longer leaves other apps' traffic/DNS direct under a
     * kill switch that reads On. */
    if (!faceLive &&
        typeof killSwitchGateConnect === 'function') await killSwitchGateConnect(engine);
    if (engine === 'lantern') {
      if (wasConnected) {
        await c.disconnect();
        // BUILD 2063 (H-3): Lantern is kill-switch covered —
        // a deliberate disconnect releases it (last covered
        // session only, killSwitchUserDisconnected decides).
        await killSwitchUserDisconnected(engine);
      } else await c.connect(store.lantern && store.lantern.selectedServer);
    } else if (engine === 'v2ray') {
      const sb = CTRLS.singbox; // sing-box second core (hy2/tuic/naive/snell/anytls profiles)
      /* ADV4-2 audit: disconnect when the word was
       * Connected (a stale Connected with neither face
       * running must clean up, not fall into the connect
       * branch and spawn a duplicate), a face is running,
       * or a face is active (sing-box connecting under an
       * Xray session, or vice versa). */
      if (wasConnected || c.running || (sb && sb.running) ||
          v2rayFaceActive(c) || v2rayFaceActive(sb)) {
        /* ADV3-4: capture what THIS disconnect may clean up
         * before the first await. The stop and hop-stop awaits
         * are boundaries: a reconnect during either claims the
         * token and owns the hop flag and the traffic session,
         * and this disconnect resuming must not clear B's hop
         * flag, stop B's hop, or null B's session (pre-fix it
         * did the last under B's Connected word). The hop has
         * no identity, so it is token-gated (and only a hop
         * that was active at entry is this disconnect's to
         * stop); the session ends by identity, so a stale
         * disconnect still ends its own unreplaced session if
         * the reconnect failed. The kill-switch call is NOT
         * token-skipped: killSwitchUserDisconnected re-reads
         * the live covered words and disarms only when none
         * is Connected, so a stale call holds under B and
         * still releases after a failed reconnect. */
        const sessionAtDisconnect = trafficSession;
        const hopAtDisconnect = v2rayHopActive;
        await stopV2rayFaces(); // ADV4-2: active face(s), both if both/neither
        if (toggleAttemptCurrent(engine, attemptToken) &&
            hopAtDisconnect && v2rayHopActive) {
          v2rayHopActive = false; await BYEDPI.stopForHop().catch(() => {});
        }
        if (!toggleAttemptCurrent(engine, attemptToken)) {
          await endTrafficSession(sessionAtDisconnect);
          await killSwitchUserDisconnected(engine);
          refreshRailStates(); refreshConnectBar();
          return;
        }
        await endTrafficSession(sessionAtDisconnect);
        // BUILD 2055 (WS3): user intent — a deliberate disconnect
        // of the last covered session releases the kill switch
        // (a still-Connected Mozilla session holds it).
        await killSwitchUserDisconnected(engine);
      }
      else {
        // The selected profile may be a sing-box profile;
        // selectedProfileFor is face-aware since ADV10-2, and
        // the spawn below branches on p.engine itself.
        const sel = selectedProfileFromPicker() || selectedProfile();
        const p = (sel && (sel.engine === 'v2ray' || sel.engine === 'singbox')) ? sel : selectedProfileFor(engine);
        if (!p) throw new Error('No ' + ENGINE_LABEL[engine] + ' config selected — import one on the V2Ray page first.');
        if (p.quarantined) throw new Error('Profile "' + p.name + '" is quarantined — restore it on the V2Ray page first.');
        /* BUILD 2104 (scan H-2): LAN auth fetched before either
         * face branch and shared — the sing-box branch used to
         * build a 0.0.0.0 inbound with no users. Token recheck
         * after the await: a cancel during it must not let this
         * attempt spawn after the cancel's Idle paint. No await
         * at all while LAN sharing is off. */
        const lanPass = settingGet('lanSharing')
          ? await secretsGet('lanAuthPass').catch(() => null) : null;
        if (settingGet('lanSharing') && (!settingGet('lanAuthUser') || !lanPass)) {
          throw new Error('Allow LAN connections is on but no LAN username/password is set — refusing to expose an unauthenticated proxy. Set LAN auth in Settings or turn LAN sharing off.');
        }
        if (lanPass && !toggleAttemptCurrent(engine, attemptToken)) {
          const e = new Error('V2Ray connect cancelled (a newer start or a stop superseded it).');
          e.cancelled = true;
          throw e;
        }
        /* ADV11-1: stamp the attempt profile (picker-best
         * included) before either face starts; cleared
         * token-guarded on trafficSession assignment and in
         * the funnel catch. */
        v2rayAttemptProfile = { profileId: p.id, token: attemptToken };
        if (p.engine === 'singbox') {
          // sing-box path: Xray cannot speak these protocols. The
          // config is built by profiles.js buildSingboxConfig and
          // delivered as a FILE via main (sing-box has no stdin
          // mode). No ByeDPI hop (the sing-box builder emits no
          // chaining). BUILD 2062 (M-3): traffic counters now come
          // from the per-session clash API (secret below) — the
          // session no longer honestly shows none.
          const clashSecret = newClashSecret();
          const sbCfg = EP.buildSingboxConfig(p, singboxConnectOpts({ clashSecret,
            lanAuth: lanPass ? { user: settingGet('lanAuthUser'), pass: lanPass } : null })); // BUILD 2104 H-2
          CTRLS.singbox.clashSecret = clashSecret;
          await sb.startWithConfig(JSON.stringify(sbCfg, null, 1), { proxyMode, mtu: Number(settingGet('tunnelMtu')) || 0, perApp: perAppOpts(), ...v2rayProofOpts(20862) });
          trafficSession = { engine, profileId: p.id, bytes: 0, down: 0, lastPersist: Date.now() };
          clearV2rayAttemptProfile(attemptToken); // ADV11-1
          refreshRailStates(); refreshConnectBar();
          return;
        }
        if (!['vless', 'vmess', 'trojan', 'ss', 'socks', 'http', 'wireguard', 'masque',
          EP.CUSTOM_PROTOCOL, EP.CUSTOM_OUTBOUND_PROTOCOL].includes(p.protocol)) { // BUILD 2063 (F-1): donor-site parity + 2064 (M-1)
          throw new Error('Profile "' + p.name + '" (' + p.protocol + ') cannot run on the Xray engine.');
        }
        /* BUILD 2104 H-2: lanPass fetched pre-branch above,
         * shared with the sing-box path. */
        /* ADV4-2 audit (hop/pre-controller variant): a
         * cancel during this await stopped the faces, but
         * this attempt had not issued its face start yet —
         * without a token recheck it would start the core
         * after the cancel's Idle paint and resurrect
         * Connected. Superseded attempts settle cancelled. */
        if (!toggleAttemptCurrent(engine, attemptToken)) {
          const e = new Error('V2Ray connect cancelled (a newer start or a stop superseded it).');
          e.cancelled = true;
          throw e;
        }
        const toggleSocksPort = (c.cfg && c.cfg.socksPort) || settingGet('socksPort');
        /* BUILD 2064 (M-1): custom profiles build verbatim
         * through the shared plan — named refusals land
         * before the ByeDPI hop or the core ever starts; the
         * proof path is the same one regular profiles use. */
        const customBuilt = EP.isCustomProfile(p)
          ? customConnectPlan(p, toggleSocksPort, proxyMode,
              lanPass ? { user: settingGet('lanAuthUser'), pass: lanPass } : null)
          : null;
        // ByeDPI hop (task 8): start ciadpi for the hop BEFORE
        // building the config that chains through it; torn down
        // on disconnect and on any connect failure below.
        let hop = null;
        if (!customBuilt && settingGet('byedpiHop') === true) {
          await BYEDPI.startForHop();
          v2rayHopActive = true;
          hop = { host: '127.0.0.1', port: BYEDPI.socksPort };
          /* ADV4-2 audit (hop variant): a cancel during the
           * hop start could not stop the hop (the flag was
           * not set yet) and stopped the faces before this
           * attempt issued its start — recheck the token,
           * tear the hop this attempt raised back down, and
           * settle cancelled instead of resurrecting. */
          if (!toggleAttemptCurrent(engine, attemptToken)) {
            v2rayHopActive = false;
            await BYEDPI.stopForHop().catch(() => {});
            const e = new Error('V2Ray connect cancelled (a newer start or a stop superseded it).');
            e.cancelled = true;
            throw e;
          }
        }
        try {
          /* BUILD 2083 (V1/V2): pre-flight the EXACT connect
           * config with the real core (`xray run -test`) BEFORE
           * raising TUN. Owner PC: TUN up -> xray spawn -> TUN
           * down, xray silent (lastError="") — an invalid config
           * disturbed routes then failed unnamed. Now the core's
           * own rejection is the named connect error and no TUN
           * is raised for a config that cannot run. */
          const preflightText = customBuilt
            ? JSON.stringify(customBuilt.config, null, 1) : null;
          if (preflightText) {
            await svc('v2ray.validateConfig', { configText: preflightText, engine: 'xray' });
          }
          if (customBuilt) {
            await c.start([], JSON.stringify(customBuilt.config, null, 1), { proxyMode, mtu: Number(settingGet('tunnelMtu')) || 0, perApp: perAppOpts(), ...v2rayProofOpts(toggleSocksPort) });
            noteCustomConnected(p, customBuilt);
          } else {
            const connectOpts = xrayConnectOpts({
              socksPort: toggleSocksPort,
              lanAuth: lanPass ? { user: settingGet('lanAuthUser'), pass: lanPass } : null,
              hop,
            }, p); // BUILD 2063 (F-1/F-5)
            const cfg = EP.buildXrayConfig(p, connectOpts);
            await svc('v2ray.validateConfig', { configText: JSON.stringify(cfg, null, 1), engine: 'xray' });
            await c.start([], JSON.stringify(cfg, null, 1), { proxyMode, mtu: Number(settingGet('tunnelMtu')) || 0, perApp: perAppOpts(), ...v2rayProofOpts(toggleSocksPort) });
            noteMetricsPortConnected(connectOpts.trafficAccounting === false ? 0 : connectOpts.metricsPort); // M-R8; 0 = counters off by setting
          }
        } catch (e) {
          /* ADV3-4 adjacent: a superseded attempt's failure
           * must not stop the newer session's hop — the flag
           * it would clear is B's by then. A current attempt's
           * failure still stops the hop (including one a stale
           * disconnect left running), and the cancel path
           * already stopped it for a cancelled attempt. */
          if (v2rayHopActive && toggleAttemptCurrent(engine, attemptToken)) {
            v2rayHopActive = false; await BYEDPI.stopForHop().catch(() => {});
          }
          throw e;
        }
        trafficSession = { engine, profileId: p.id, bytes: 0, down: 0, lastPersist: Date.now() };
        clearV2rayAttemptProfile(attemptToken); // ADV11-1
      }
    } else if (engine === 'mozilla' && !wasConnected) {
      /* BUILD 2066 GA (M-1R): the whole connect branch is a
       * tracked flight sign-out refuses to delete under. The
       * token is registered BEFORE the branch body is invoked
       * (its synchronous prefix must never observe no flight),
       * and it spans prepare AND the core toggle, so sign-out
       * cannot pass while either is mid-flight. */
      /* ADV14-3: the flight token is sign-out identity
       * only. Donor scaffolding is NOT inferred from
       * the V2Ray word here (identity-by-absence
       * mislabelled manual/auto V2Ray connects during
       * this flight and missed the Prepare-now/ping
       * windows): startV2rayDonorFace marks
       * v2rayDonorScaffolding at owned spawn, and
       * mozillaBootstrapAttempt + the boot adoption
       * listener key on that token. */
      const connectToken = {};
      mozillaConnectFlight = connectToken;
      try {
        /* BUILD 2049 (Item 1, D1): the connect-time bootstrap
         * handoff — prepareIfNeeded runs BEFORE the core is told
         * to connect; a failed verdict aborts the connect with
         * the verdict's plain sentence, a cancelled verdict
         * aborts quietly (mirrors ember_shell.dart _toggleMozilla).
         * BUILD 2066 GA (M-1R): through the tracked wrapper, so
         * sign-out sees the prepare flight too. */
        const verdict = await mozillaPrepareTracked();
        if (verdict && verdict.verdict === 'failed') {
          /* REPAIR 2094 final4 L2: the gate armed pending
           * before prepare; if a cancel already settled this
           * attempt Idle while the donor was busy, the word
           * listener held the guard and the funnel catch will
           * settle stale painting nothing — release here now
           * that prepare (and its donor stop) has settled.
           * Still-Connecting attempts are busy and keep the
           * guard for the catch's Failed paint to release. */
          killSwitchReleasePendingIfIdle(engine,
            'mozilla prepare failed before connecting');
          throw new Error(verdict.message || 'Bootstrap via the chosen donor failed.');
        }
        if (verdict && verdict.verdict === 'cancelled') {
          /* ADV2-1 sibling: a prepare verdict settling after
           * a cancel + reconnect must not paint Idle over
           * the newer session either. */
          paintCancelledIdle(engine, attemptToken);
          killSwitchReleasePendingIfIdle(engine,
            'mozilla prepare cancelled before connecting');
          refreshRailStates(); refreshConnectBar();
          return;
        }
        /* BUILD 2066 GA (M-1R) defense in depth: sign-out
         * refuses during this flight, so this cannot trigger
         * through the funnel — but the core is never told to
         * connect against an account being deleted, whatever
         * path set the flag. */
        if (mozillaSigningOut) {
          if (paintCancelledIdle(engine, attemptToken)) {
            showSvcNote('Mozilla sign-out is in progress — the connect was not started.');
          }
          killSwitchReleasePendingIfIdle(engine,
            'mozilla connect not started (sign-out)');
          refreshRailStates(); refreshConnectBar();
          return;
        }
        /* BUILD 2067 fix ADV5-1 (round-5 High): the prepare
         * await is a pre-controller boundary like the V2Ray
         * LAN-pass/hop awaits — a cancel tap during it claims
         * the token and settles Idle, and a proceed verdict
         * landing afterwards must not start the connect
         * anyway (Connected after the user's cancel). Recheck
         * the attempt token immediately before the toggle:
         * superseded settles cancelled painting nothing
         * (paintCancelledIdle refuses a stale token; the
         * cancel or the reconnect owns the word), a genuine
         * current proceed still connects. */
        if (!toggleAttemptCurrent(engine, attemptToken)) {
          paintCancelledIdle(engine, attemptToken);
          /* REPAIR 2094 final4 L2: release the gate's pending
           * guard if this superseded attempt left nothing
           * busy (a newer attempt is busy by word and keeps
           * its own guard). No second gate here: the funnel
           * gate already landed before prepare. */
          killSwitchReleasePendingIfIdle(engine,
            'mozilla connect superseded before connecting');
          refreshRailStates(); refreshConnectBar();
          return;
        }
        /* BUILD 2062 FIX (review W-2): the Tunnel MTU choice reaches
         * Mozilla too — toggle forwards opts to ProcEngine.start,
         * which forwards opts.mtu to tun.start. Without this the
         * Settings row was dead for Mozilla (and for sing-box). */
        await c.toggle(undefined, undefined, { proxyMode, mtu: Number(settingGet('tunnelMtu')) || 0, perApp: perAppOpts() });
      } finally {
        if (mozillaConnectFlight === connectToken) mozillaConnectFlight = null;
      }
    } else {
      // mozilla disconnect (ProcEngine family)
      const ksWasConnected = wasConnected;
      await c.toggle(undefined, undefined, { proxyMode });
      // BUILD 2055 (WS3): user intent — a deliberate disconnect
      // releases the kill switch when it was the last covered
      // session (a connect — wasConnected false — never reaches
      // the disarm).
      if (ksWasConnected) await killSwitchUserDisconnected(engine);
    }
  } catch (e) {
    /* ADV11-1: this attempt's stamp dies with it —
     * token-guarded, so a stale attempt settling after a
     * reconnect cannot clear the newer stamp. A disconnect
     * attempt never stamped; its token matches nothing. */
    if (engine === 'v2ray') clearV2rayAttemptProfile(attemptToken);
    // BUILD 2047 (item 9): the failure, with its message, goes to
    // service.log too — "attempted and died in the shell" must be
    // provable from the log alone.
    shellLog('shell toggleConnect FAILED engine=' + engine + ' error=' + (e && e.message ? e.message : String(e)));
    /* ADV2-1: a superseded attempt settles silently — the
     * newer attempt (or the cancel) owns the word, the
     * dialog and the notes. Painting Idle here is what put
     * a false Idle over a reconnected live tunnel; the same
     * guard covers a stale non-cancelled error, whose
     * resolve/dialog would land over the newer session. */
    if (!toggleAttemptCurrent(engine, attemptToken)) {
      shellLog('shell toggleConnect engine=' + engine +
        ' stale attempt settled — paints nothing, newer attempt owns the word');
      refreshRailStates(); refreshConnectBar();
      return;
    }
    if (e && e.cancelled) {
      // BUILD 2049 (D-3/D-7): a superseded connect is a cancel,
      // not a failure — Idle, no dialog, no sticky error.
      // ADV2-1: Idle only from an Idle/in-flight word, never
      // over Connected/Failed (paintCancelledIdle).
      paintCancelledIdle(engine, attemptToken);
      refreshRailStates(); refreshConnectBar();
      return;
    }
    /* BUILD 2049 (Item 4, D-2): a timeout is not a verdict —
     * resolve from the engine's REAL state before painting
     * anything. The dialog opens only on a confirmed
     * not-connected reading, its text is built from the
     * re-read state (D-10), and a failed DISCONNECT never
     * produces a "did not connect" dialog. This supersedes the
     * F-17 local-flag rule, whose Lantern case was always-false
     * (no running property) and whose ProcEngine case painted
     * from a memory of the call instead of a reading of the
     * state. */
    let rs = await resolveFromRealState(engine, togglePhase,
      () => toggleAttemptCurrent(engine, attemptToken));
    if (rs && rs.staleAttempt) { refreshRailStates(); refreshConnectBar(); return; }
    /* BUILD 2049 WS-C (review M-4): a re-read of 'Connecting'
     * is NOT a verdict either — the engine is still resolving,
     * so the "did not connect" dialog must not open over it.
     * Keep re-reading on a bounded poll (1 s × up to ~30 s)
     * until the engine resolves: Connected paints Connected;
     * a confirmed failed/idle reading falls through to the
     * dialog with the true reason; a still-Connecting engine
     * at the bound keeps its Connecting word and gets a note,
     * never the dialog. */
    if (rs && rs.word === 'Connecting' && togglePhase === 'connect') {
      const rereadDeadline = Date.now() + 30000;
      while (rs && rs.word === 'Connecting' && Date.now() < rereadDeadline) {
        await new Promise(r => setTimeout(r, 1000));
        rs = await resolveFromRealState(engine, togglePhase,
          () => toggleAttemptCurrent(engine, attemptToken));
        if (rs && rs.staleAttempt) { refreshRailStates(); refreshConnectBar(); return; }
      }
      if (rs && rs.word === 'Connecting') {
        showSvcNote((ENGINE_LABEL[engine] || 'Engine') + ' is still connecting — its state has not resolved yet.');
        refreshRailStates(); refreshConnectBar();
        return;
      }
    }
    const live = !!(rs && rs.running) || isConnectedWord(engineState.get(engine));
    if (live) {
      showSvcNote((ENGINE_LABEL[engine] || 'Engine') + ' is connected' +
        (togglePhase === 'disconnect' ? ' — the disconnect did not take effect.' : '.'));
    } else if (togglePhase === 'disconnect') {
      showSvcError(new Error((ENGINE_LABEL[engine] || 'Engine') + ' disconnect failed' +
        (rs && rs.detail ? ' — ' + rs.detail : '') + '.'));
    } else if (rs && rs.unconfirmed) {
      showSvcError(new Error((ENGINE_LABEL[engine] || 'Engine') +
        ' did not connect — its state could not be confirmed after the failure.'));
    } else {
      showEmergencyAlternatives(engine, new Error(userFacingFailureText(engine, e, rs)));
    }
  }
  refreshRailStates(); refreshConnectBar();
}

/* ---------- note/error bar (BUILD 2050, R-04) ----------
 * The tri-state service bar is RETIRED: the host IS the app,
 * so there is no second process whose health needs painting
 * and no Install flow (svc:status / svc:install are gone with
 * the pipe). What remains of the bar is its note/error role —
 * sticky engine errors and notes (showSvcError / showSvcNote)
 * and the blocked alert — plus the Account page's host row,
 * which states the one host fact a painted page proves: this
 * app process (the host) is running. */
let svcStickyError = null, svcStickyNote = null;
function refreshServiceBar() {
  const bar = document.getElementById('svcbar');
  const word = document.getElementById('svcword');
  const acctSvc = document.getElementById('acct-svc');
  const acctSvcVal = document.getElementById('acct-svc-val');
  if (acctSvc) acctSvc.textContent = 'Running (the host is this app process).';
  if (acctSvcVal) acctSvcVal.style.display = 'none';
  if (!bar || !word) return;
  if (blockedAlertOn) { word.textContent = BLOCKED_ALERT_TEXT; bar.classList.add('show'); return; }
  if (svcStickyError) { word.textContent = svcStickyError; bar.classList.add('show'); return; }
  if (svcStickyNote) { word.textContent = svcStickyNote; bar.classList.add('show'); return; }
  bar.classList.remove('show');
}
function showSvcError(e) {
  /* BUILD 2053 (A2): EVERY error shown here is normalised
   * centrally through stripTransportText — no caller needs
   * an individual edit for IPC wrappers / 'svc:call' /
   * verb plumbing to stay off the user surface. */
  const text = 'Ember: ' + stripTransportText(e && e.message ? e.message : String(e == null ? '' : e));
  // BUILD 2044 (F4 dedupe): the SAME error text is one notice,
  // however many paths re-report it (connect catch, per-poll
  // re-reporting, service events) — re-presenting it changes
  // nothing visible and reads as spam. A different text, or the
  // same text after the state changed (bar was cleared), shows
  // normally.
  if (svcStickyError === text) return;
  svcStickyError = text;
  /* BUILD 2104 (owner constant-errors verdict): errors expire
   * instead of sticking forever; the log keeps the record. */
  clearTimeout(showSvcError._t2104);
  showSvcError._t2104 = setTimeout(() => {
    if (svcStickyError === text) { svcStickyError = null; refreshServiceBar(); }
  }, 12000);
  const bar = document.getElementById('svcbar');
  const word = document.getElementById('svcword');
  if (word) word.textContent = svcStickyError;
  if (bar) bar.classList.add('show');
}
function showSvcNote(text) {
  svcStickyNote = String(text);
  clearTimeout(showSvcNote._t2104);
  const note2104 = svcStickyNote;
  showSvcNote._t2104 = setTimeout(() => {
    if (svcStickyNote === note2104) { svcStickyNote = null; refreshServiceBar(); }
  }, 8000);
  const bar = document.getElementById('svcbar');
  const word = document.getElementById('svcword');
  if (word && !svcStickyError) word.textContent = svcStickyNote;
  if (bar) bar.classList.add('show');
}
async function checkUpdate() {
  const word = document.getElementById('update-word');
  /* BUILD 2098: a tap while a download runs cancels it. */
  if (window.__emberUpdateDownloading2098) {
    await apiPost('/api/updater/download-cancel', {}).catch(() => {});
    if (word) word.textContent = 'Cancelling download…';
    return;
  }
  // BUILD 2048 (scan F-17): the bridge call used to be awaited
  // bare — a rejection (bridge down, IPC failure) became an
  // unhandled rejection with ZERO user feedback. It is wrapped
  // now, and a failure is shown in the update word AND the
  // service note bar.
  let r;
  try {
    r = await apiPost('/api/updater/check', {});
    if (!r) throw new Error('the updater returned no answer');
  } catch (e) {
    const msg = 'Update check failed: ' + (e && e.message ? e.message : String(e));
    if (word) word.textContent = msg;
    showSvcNote(msg);
    return;
  }
  if (r.available) {
    notifyIfEnabled('Update available', 'Ralysnd Ember ' + r.version + ' is available.');
    if (word) word.textContent = `Version ${r.version} is available (${r.name}).`;
    /* REPAIR 2092 (Low 8): full SHA-256, never truncated —
     * a 16-hex prefix cannot be verified against the release. */
    /* BUILD 2095 (scan M-1): download in-app and verify the
     * SHA-256 in main; the browser page is only the fallback
     * when the release publishes no digest. */
    if (r.digest) {
      if (await emberConfirm(`Ralysnd Ember ${r.version} is available.` +
        ' SHA-256: ' + String(r.digest) +
        ' Download the installer in Ember and verify its hash?')) {
        try {
          if (word) word.textContent = 'Downloading and verifying SHA-256… (tap Check for updates again to cancel)';
          window.__emberUpdateDownloading2098 = true;
          const d = await apiPost('/api/updater/download',
            { url: r.url, digest: r.digest, name: r.name })
            .finally(() => { window.__emberUpdateDownloading2098 = false; });
          const msg = 'Installer downloaded and SHA-256 verified: ' + (d.path || r.name) +
            ' — run it to update.';
          if (word) word.textContent = msg;
          showSvcNote(msg);
        } catch (e) {
          const msg = 'Update download refused: ' + (e && e.message ? e.message : String(e));
          if (word) word.textContent = msg;
          showSvcError(new Error(msg));
        }
      }
    } else if (await emberConfirm(`Ralysnd Ember ${r.version} is available.` +
      ' No published SHA-256 digest — open the download page?')) openExternalUrl(r.url);
  } else if (word) word.textContent = r.reason || 'You are up to date.';
  // The Settings "Check for updates" row shows the outcome too.
  document.querySelectorAll('#app .srow').forEach(row => {
    const label = ((row.querySelector('.t') || {}).textContent || '');
    const val = row.querySelector('.val');
    if (val && /check for updates/i.test(label)) val.textContent = r.available ? (r.version + ' available ›') : 'Up to date ›';
  });
}

async function boot() {
  templates = await (await fetch('templates.json')).json();
  meta = await apiGet('/api/meta');
  /* REPAIR 2092 (A-M2): the app-lock gate runs BEFORE any
   * store/secrets load — main refuses those API routes with
   * 423 while locked, so nothing sensitive is fetched (or
   * rehydrated) behind the lock screen. */
  await appLockGate();
  store = await storeGet();
  /* ADV10-1: heal a persisted selectedEngine poisoned by
   * the old Servers kebab ('singbox' face) — re-persist the
   * word so Home/shortcut/auto-connect never see the face.
   * selectedWordEngine also maps on every read, so even a
   * failed heal write cannot resurrect the dead toggle. */
  if (store.selectedEngine && store.selectedEngine !== selectedWordEngine()) {
    store.selectedEngine = selectedWordEngine();
    await storeSet('selectedEngine', store.selectedEngine).catch(() => {});
  }
  /* BUILD 2062 FIX (MATRIX-4): mark sessions left open by a previous
   * run interrupted + restore the last exit — this runs at BOOT, not
   * only on backup import (see markInterruptedLanternSessions). */
  markInterruptedLanternSessions();
  /* BUILD 2062 (B-3): rehydrate profile credentials from the DPAPI
   * vault into memory (disk keeps only the public form); legacy
   * inline credentials / subscription URLs are migrated to the vault
   * and the store rewritten clean (see rehydrateProfileCredentials). */
  /* BUILD 2104 (scan M-7): paint the shell FIRST, rehydrate
   * lazily behind it — boot used to await the whole vault
   * decrypt before first paint (the backup-import path already
   * painted first). toggleConnect waits on
   * __emberRehydratePromise, so no connect runs on
   * half-decrypted profiles; the render/await/render below
   * repaints once credentials land. */
  window.__emberRehydratePromise = rehydrateProfileCredentials().catch(() => {});
  window.__emberSettings = store.settings || {};
  window.__appRoot = meta.appRoot || null;
  /* REPAIR 2094 final5 L-1: a user-data DACL pin failure is
   * named in the UI, not only in the service log. */
  if (meta.userDataAclWarning) showSvcNote(String(meta.userDataAclWarning));
  if (meta.shoot && !(store.profiles || []).length) {
    // BUILD 2045 (scan F-5): the shoot-mode demo seeding is
    // IN-MEMORY ONLY. It used to persist the demo profiles and
    // the demo selection into the real store, so a diagnostic
    // --shoot launch on a fresh profile injected fake servers
    // into the owner's store. Nothing here is written back;
    // the main process additionally refuses 'profiles' /
    // 'selectedProfileId' writes in shoot mode as a backstop.
    store.profiles = DEMO_PROFILES; store.selectedProfileId = 'demo-1'; store.selectedEngine = 'mozilla';
  }
  if (meta.shoot) {
    // The connected demo state lives only on its own screen,
    // in the rail as in the page (set per render below).
    window.__shootConnected = true;
  }
  try { const sm = smart2105(); if (sm && sm.init) sm.init(smartHooks2105()); } catch {}
  render();
  await window.__emberRehydratePromise;
  render();
  wireServiceEvents();
  // Boot reconciliation (audit W3): adopt whatever engines the
  // host already holds — with the same proofs as a fresh connect
  // (controllers.reconcile). In 2049 this ran when the service
  // first reported running via a service.state event; the 2050
  // host emits no such event (SCAN R2-02: the __onServiceState
  // chain is retired), so boot calls maybeReconcile directly at
  // its end — the host IS the app, already running by then.
  let reconciled = false;
  /* BUILD 2055 (B2): the adoption promise — maybeReconcile's
   * inner chain (reconcile + the autoConnect follow-on), captured
   * so boot's tail can await its FULL settlement before the
   * kill-switch reconcile makes its disarm decision. Adoption
   * stamps Connected asynchronously inside that chain; deciding
   * stale-vs-live before it lands could disarm the switch under
   * a live adopted session (fail-open, silently). */
  let adoptionPromise = Promise.resolve();
  const maybeReconcile = data => {
    if (reconciled || !data || data.state !== 'running') return;
    reconciled = true;
    adoptionPromise = reconcile({ proxyMode: settingGet('tunMode') === false,
      /* ADV10-1: word, never the singbox face */
      sessionEngine: selectedWordEngine() }).then(async () => {
      // settings.autoConnect consumer: connect the selected engine
      // once at boot, only when nothing was adopted live.
      if (settingGet('autoConnect') && !engineState.anyLive()) {
        await toggleConnect(selectedWordEngine()).catch(() => {});
      }
    }).catch(() => {});
  };
  engineState.on((eng, word) => {
    // FIX-ROUND5 adoption: a connect can start from its engine page,
    // hash navigation, a menu, the emergency walk, auto-connect or
    // boot adoption — none of which touch store.selectedEngine (only
    // rail rows and profile selection did). When an engine reaches
    // Connected and the selection names another engine, adopt the
    // connected one (in memory + persisted) so Home, the Settings
    // engine section, the tray shortcut and auto-connect follow the
    // engine that is actually live. EngineState.set only fires on a
    // word change, so this is a transition INTO Connected; the
    // differs-guard keeps it loop-free and disconnect changes nothing.
    /* ADV13-2 + ADV14-3: a donor-scaffolding Connected
     * (identity token marked at donor spawn, covering
     * the connect flight and the Prepare-now/ping-gate
     * windows) is not a user engine choice — adopting
     * it stole selectedEngine from Mozilla. The
     * Mozilla Connected that ends the bootstrap adopts
     * normally; a genuine manual/auto V2Ray connect
     * (no token, even during a Mozilla flight) adopts
     * exactly as before. */
    if (eng && isConnectedWord(word) && store.selectedEngine !== eng &&
        !(eng === 'v2ray' && mozillaBootstrapAttempt())) {
      store.selectedEngine = eng;
      storeSet('selectedEngine', eng);
    }
    // BUILD 2044 (F5 fidelity): the Home corner SESSION clock —
    // start on the transition into Connected, clear on the way
    // out. (A boot-adopted session starts counting at adoption.)
    if (eng) {
      if (isConnectedWord(word)) { if (!sessionStartByEngine[eng]) sessionStartByEngine[eng] = Date.now(); }
      else {
        delete sessionStartByEngine[eng];
        /* BUILD 2062 FIX (scan L-NEW-2): the proof globals are
         * session-scoped — clear them when the engine leaves
         * Connected, so a stale __emberV2rayProof.at / __emberExitIp
         * can never be painted for a later session that reaches
         * Connected without running a proof.
         * BUILD 2062 FIX (review R3-W2 / scan L-NEW-3): expire the
         * trace generation here too — otherwise a trace landing
         * AFTER this disconnect passes the stale check (nothing
         * bumped it) and resurrects __emberExitIp with the dead
         * session's IP. */
        try { delete window.__emberV2rayProof; } catch {}
        try { delete window.__emberExitIp; } catch {}
        try { if (window.EmberControllers && typeof window.EmberControllers.bumpSocksProofGeneration === 'function') window.EmberControllers.bumpSocksProofGeneration(); } catch {}
      }
    }
    /* ADV11-1: stamp an adopted session's identity at the
     * Connected transition (no attempt stamp, no
     * trafficSession — boot adoption is the only such path;
     * toggle/donor stamp before start), so a later reselect
     * cannot rename it; clear the stamp when the v2ray
     * word leaves Connected+in-flight (Idle/Failed), so a
     * failed attempt's stamp never names a later session.
     * Stopping keeps it: the route sub still names the
     * session being stopped. ADV12-3: no stampable
     * identity (no/dangling selection, legacy no-engine
     * or non-face selected profile) stamps the explicit
     * unknown marker — engine-only paint, and a later
     * select cannot rename the adopted session or become
     * its liveProfileSession shortcut. */
    if (eng === 'v2ray') {
      if (isConnectedWord(word)) {
        if (!v2rayAttemptProfile &&
            !(trafficSession && trafficSession.engine === 'v2ray')) {
          const sel = selectedProfile();
          v2rayAttemptProfile = (sel &&
              (sel.engine === 'v2ray' || sel.engine === 'singbox'))
            ? { profileId: sel.id, token: {} }
            : { profileId: null, token: {}, unknown: true };
        }
      } else if (!isInFlightWord(word)) {
        v2rayAttemptProfile = null;
        /* ADV14-3: the scaffolding session ended
         * (Idle/Failed — manual disconnect/cancel/core
         * death bypass the donor stop hook): retire the
         * identity token so a later genuine V2Ray
         * session is never mislabelled donor. Word
         * transitions are change-only and synchronous,
         * so no stale Idle can clear a newer spawn. */
        clearV2rayDonorScaffolding();
      }
    }
    refreshRailStates(); refreshConnectBar();
    // FIX-ROUND5 hero coherence: on an engine page, re-compose ONLY
    // the hero status sentence from the cached suffix (no full
    // paintEnginePage — that would disturb page-local UI such as
    // the UR country chips). Home is deliberately NOT re-composed
    // here: its hero is .heroword/.herosub, already repainted live
    // by refreshConnectBar above, and it has no .hero .sub element.
    if (ENGINES.includes(currentScreen)) setHeroSub();
  });
  engineState.on(() => blockedWatcher.sync());
  blockedWatcher.sync();
  /* BUILD 2055 (WS3): the kill-switch arm hook — a covered
   * engine stamping Connected arms the switch when the setting
   * is on (boot adoption included: the listener is registered
   * before maybeReconcile runs below). Nothing anywhere in the
   * shell disarms on a state transition: an unexpected drop
   * keeps the protection, and only toggleConnect's user-intent
   * disconnect paths and the Settings toggle release it (the
   * driver at the top of this file). */
  engineState.on((eng, word) => {
    if (!eng || !killSwitchCovered(eng)) return;
    /* M-1: donor scaffolding words are not a user V2Ray
     * session — the mozilla pending guard (connect gate /
     * prepare gate) already permits the donor programs, and
     * a donor Connected full-arming v2ray would replace that
     * guard and strand an 'armed' phase after Prepare/ping
     * (machine blocked, no session to disconnect). */
    if (eng === 'v2ray' && v2rayDonorScaffolding) return;
    const w = String(word || '').trim().toLowerCase();
    /* Arm when a connect STARTS, not only once Connected —
     * the connect window itself must be protected. The Go
     * helper's arm-pending ruleset blocks everything but the
     * engine programs and loopback until the full arm at
     * Connected permits the tunnel interface. 'stopping' is a
     * disconnect, never an arm. */
    if (isConnectedWord(word)) { killSwitchArm(eng).catch(() => {}); return; }
    if (w === 'starting' || w === 'connecting' || w === 'registering' || w === 'reconnecting') {
      killSwitchArm(eng, true).catch(() => {});
      return;
    }
    if (w === 'idle' || w === 'failed') {
      /* The attempt ended without ever connecting (failure or
       * cancel): release the connect-window guard — there is
       * no session whose death it would protect, and holding
       * it would block the machine until toggle-off/reboot.
       * A phase of 'armed' (a session that did connect) is
       * never released here: unexpected death holds. */
      killSwitchReleasePendingIfIdle(eng,
        'connect attempt ended before connecting (' + eng + ')');
    }
  });
  /* BUILD 2062 (appearance/H-4): auto-reconnect + notifications ride
   * the same word transitions. */
  engineState.on((eng, word) => autoReconnectOnWord(eng, word));
  /* BUILD 2062 (H-6): Lantern session recording rides the same
   * transitions (boot adoption included — reconcile stamps
   * Connected through engineState). */
  engineState.on((eng, word) => lanternSessionOnWord(eng, word));
  /* BUILD 2062 (H-3): Lantern kill-switch gap warning, same transitions. */
  /* BUILD 2062 (H-7): Proxy capture mode sets the Windows
   * system proxy for V2Ray, same transitions (boot adoption
   * included). */
  engineState.on((eng, word) => sysproxyOnWord(eng, word));
  subscribePush('update.downloadProgress', d => {
    const word = document.getElementById('update-word');
    if (word && d) word.textContent = 'Downloading installer… ' +
      (d.percent != null ? d.percent + '%'
        : Math.round((d.bytes || 0) / 1048576) + ' MB') +
      ' (tap Check for updates again to cancel)';
  });
  subscribePush('update.available', async d => {
    notifyIfEnabled('Update available', 'Ralysnd Ember ' + (d.version || '') + ' is available.');
    if (d && d.url && await emberConfirm('Ralysnd Ember ' + (d.version || '') +
      (d.build ? ' build ' + d.build : '') + ' is available.' +
      (d.digest ? ' SHA-256: ' + String(d.digest) : '') +
      ' Open the download page?')) openExternalUrl(d.url);
  });
  // Home corner SESSION clock tick (1 s): repaints only the time
  // span when Home is on screen with a live session.
  telemetryEvery(() => {
    if (typeof document !== 'undefined' && document.hidden) return; // BUILD 2102: no idle tick work hidden
    const eng = engineOf(currentScreen);
    const posterSess = document.getElementById('poster-home-session');
    if (posterSess) {
      const st2102 = eng ? sessionStartByEngine[eng] : null;
      const txt2102 = st2102 ? fmtElapsed(Date.now() - st2102) : '00:00:00';
      if (posterSess.textContent !== txt2102) posterSess.textContent = txt2102;
    }
    const t = document.querySelector('.cs-sess-time');
    if (t) {
      const start = eng ? sessionStartByEngine[eng] : null;
      const clockTxt = start ? fmtElapsed(Date.now() - start) : '00:00:00';
      if (t.textContent !== clockTxt) t.textContent = clockTxt;
    }
    /* BUILD 2062 FIX (scan L-1): the "Verified … ago" line ages
     * with the same tick, or it would freeze at the paint time.
     * It must NOT sit behind the clock element's early return:
     * the clock span is absent on some screens, and the line
     * would never refresh there (caught by the L-1 browser
     * probe: the line froze at "12 s ago" while seconds passed). */
    const v = document.getElementById('home-proof-verified');
    if (v && currentScreen === 'home' && eng && isConnectedWord(engineState.get(eng))) v.textContent = verifiedAgoText(proofVerifiedAt(eng), eng);
  }, 1000);
  window.addEventListener('hashchange', render);
  const dismiss = document.getElementById('svcdismiss');
  if (dismiss) dismiss.onclick = () => {
    svcStickyError = null; svcStickyNote = null;
    if (blockedAlertOn) { blockedAlertOn = false; blockedWatcher.dismiss(); }
    refreshServiceBar();
  };
  // Maximize glyph follows main-process window state pushes.
  subscribePush('win.maximized', d => setMaxGlyph(!!((d && typeof d === 'object') ? d.maximized : d)));
  // Global shortcut (UI-S-B2 task 9): main sends app:shortcutToggle
  // when Ctrl+Alt+E is registered (settings.globalShortcut) — it
  // toggle-connects the currently selected engine, same path as
  // the pill.
  subscribePush('app.shortcutToggle', () => { toggleConnect(selectedWordEngine()); });
  // App-lock gate already ran at boot top (before store load).
  render();
  // Boot-only background duties (no timers): the daily problem
  // report (task 6) and the on-launch subscription refresh (task 5).
  maybeDailyReport().catch(() => {});
  refreshSubscriptionsOnBoot().catch(() => {});
  startSubAutoUpdateScheduler(); // BUILD 2063 (F-4): per-sub periodic auto-update (default OFF per sub)
  // BUILD 2050 (R-04): there is no service to wait for — the
  // host IS the app, so boot reconciliation runs at once.
  maybeReconcile({ state: 'running' });
  /* BUILD 2055 (B2): the kill-switch stale-release decision is
   * made ONLY after adoption has fully settled (await
   * adoptionPromise) — an adopted covered session must already
   * carry its Connected stamp when killSwitchReconcileOnBoot
   * looks, or the reconcile would release the switch under a
   * live session. killSwitchReconcileOnBoot keeps its own
   * semantics: a state error is logged, never a disarm on
   * uncertainty. Nothing follows this in boot, so awaiting
   * inline delays nothing else. */
  await adoptionPromise;
  await killSwitchReconcileOnBoot().catch(() => {});
}
/* BUILD 2095 (scan Low 7): boot failure is not a dead end —
 * Retry re-runs boot, and the log button opens the Logs page
 * route if the shell painted, else copies the error. */
boot().catch(e => {
  const appEl = document.getElementById('app');
  appEl.innerHTML = '<div style="padding:48px;font-family:Segoe UI,sans-serif;color:#F4F4F2">' +
    '<h1 style="font-size:24px">Ember failed to start</h1>' +
    '<p style="color:#C6C6C9;margin:12px 0 24px;max-width:640px;line-height:1.6"></p>' +
    '<button id="boot-retry" style="padding:10px 18px;margin-right:10px;border-radius:9px;' +
    'border:1px solid #FF7A29;background:#FF7A29;color:#17110B;font-weight:700;cursor:pointer">Retry</button>' +
    '<button id="boot-copy" style="padding:10px 18px;border-radius:9px;border:1px solid #333338;' +
    'background:#1B1B1E;color:#F4F4F2;font-weight:700;cursor:pointer">Copy error for a problem report</button></div>';
  appEl.querySelector('p').textContent = String(e && e.message ? e.message : e);
  document.getElementById('boot-retry').onclick = () => location.reload();
  document.getElementById('boot-copy').onclick = async (ev) => {
    try { await navigator.clipboard.writeText('Ember boot failure: ' + String(e && e.stack || e)); ev.target.textContent = 'Copied'; }
    catch { ev.target.textContent = 'Copy failed'; }
  };
});
