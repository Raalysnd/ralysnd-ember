'use strict';
/* BUILD 2105: Smart features (owner-picked 15) — one isolated
 * renderer module so the crash-fix lane and this lane merge with
 * a tiny surface in app.js (hooks + a few read-only record calls).
 * Every feature defaults OFF (settings keys below, mirrored in
 * app.js SETTING_DEFAULTS + main.js DEFAULT_STATE). All history is
 * LOCAL ONLY (store key `smartFeatures`, capped, clearable per
 * feature): no telemetry, no destination logging — events carry
 * profile id / country code / ping / outcome, never visited hosts.
 * Nothing here installs a service, firewall rule, tunnel or
 * auto-connect; switches only select among existing profiles and
 * ride the existing toggleConnect funnel when the user taps. */
(function (root) {
  var FEATURES = [
    { key: 'smartExitTimeMachine', id: 'timeMachine', name: 'Exit time machine',
      desc: 'Best exit country by hour, from your real ping/connect history.' },
    { key: 'smartConfigDna', id: 'dna', name: 'Config DNA',
      desc: 'Survival score per config from its connect and ping history.' },
    { key: 'smartSilentGuardian', id: 'guardian', name: 'Silent guardian',
      desc: 'On proof failure, prepares the best fallback and offers a one-tap switch.' },
    { key: 'smartEnergy', id: 'energy', name: 'Energy per GB',
      desc: 'Session GB/hour and renderer CPU estimate — honest counters, no fake battery.' },
    { key: 'smartRouteMap', id: 'routeMap', name: 'Route map',
      desc: 'Current exit and intermediate chain from the live session state.' },
    { key: 'smartRescueQr', id: 'rescueQr', name: 'Rescue QR',
      desc: 'QR of the selected config link for another device. It carries credentials.' },
    { key: 'smartNetworkMode', id: 'networkMode', name: 'ISP / network mode',
      desc: 'Remembers the best engine/config per network (identifier hashed locally) and suggests it on change.' },
    { key: 'smartGraveyard', id: 'graveyard', name: 'Dead-server graveyard',
      desc: 'Quarantines repeatedly failing configs from auto-select, rechecks and revives them.' },
    { key: 'smartCallSafe', id: 'callSafe', name: 'Call-safe mode',
      desc: 'Prefers the lowest-jitter measured exit for calls (profile selection scope).' },
    { key: 'smartGamePingLock', id: 'gameLock', name: 'Game ping lock',
      desc: 'Locks the lowest stable-ping exit; re-evaluates when it degrades past the threshold.' },
    { key: 'smartConfigWeather', id: 'weather', name: 'Config weather',
      desc: 'Risk forecast per config from its DNA trend.' },
    { key: 'smartStealthSchedule', id: 'stealth', name: 'Stealth schedule',
      desc: 'Your hours rotate the preferred protocol/config automatically (selection only).' },
    { key: 'smartExitPassport', id: 'passport', name: 'Exit passport',
      desc: 'Local log of exit country/IP changes with a sudden-change alert. Clearable.' },
    { key: 'smartOfflineVault', id: 'vault', name: 'Offline vault',
      desc: 'Password-encrypted export/import of configs + settings to a file. Fully offline.' },
    { key: 'smartSelfHealSub', id: 'selfHeal', name: 'Self-healing subscription',
      desc: 'Subscription fetch retries direct, then via the active proxy, then the mirror — and reports the path used.' },
  ];
  var MAX_EVENTS = 2000, MAX_PASSPORT = 200, MAX_SAMPLES = 60;

  function emptyState() {
    return { v: 1, events: [], passport: [], networks: {}, graveyard: {},
      stealthRules: [], gameLock: null, lastSubHeal: null, guardian: null,
      networkSuggest: null, passportAlert: null, energyBase: null };
  }
  function clampState(s) {
    if (!s || typeof s !== 'object') return emptyState();
    var e = emptyState();
    for (var k in e) if (s[k] !== undefined) e[k] = s[k];
    /* Copy containers: transitions must never mutate the caller's
     * state object (a revive once deleted the quarantine from the
     * input state through the shared graveyard object). */
    e.events = Array.isArray(e.events) ? e.events.slice(-MAX_EVENTS) : [];
    e.passport = Array.isArray(e.passport) ? e.passport.slice(-MAX_PASSPORT) : [];
    e.networks = (e.networks && typeof e.networks === 'object')
      ? Object.assign({}, e.networks) : {};
    if (e.graveyard && typeof e.graveyard === 'object') {
      var gy = {};
      Object.keys(e.graveyard).forEach(function (k) {
        gy[k] = Object.assign({}, e.graveyard[k]);
      });
      e.graveyard = gy;
    } else e.graveyard = {};
    e.stealthRules = Array.isArray(e.stealthRules) ? e.stealthRules.slice() : [];
    return e;
  }
  /* Record one local history event. kind: ping|connect|proofFail.
   * Only id/country/ms/ok/at — no destinations, ever. */
  function record(state, ev) {
    var s = clampState(state);
    if (!ev || !ev.profileId) return s;
    s.events.push({ k: String(ev.kind || 'ping'), id: String(ev.profileId),
      c: String(ev.country || ''), ms: (typeof ev.ms === 'number' && ev.ms > 0) ? Math.round(ev.ms) : null,
      ok: !!ev.ok, at: Number(ev.at) || Date.now() });
    if (s.events.length > MAX_EVENTS) s.events = s.events.slice(-MAX_EVENTS);
    return s;
  }
  function eventsFor(state, id) {
    return clampState(state).events.filter(function (e) { return e.id === id; });
  }
  /* DNA: 0..100 survival score. Recent events weigh more (7-day
   * half-life); success rate dominates, ping quality refines.
   * No history -> null (unknown, never a fake score). */
  function dnaScore(state, id, now) {
    var evs = eventsFor(state, id);
    if (!evs.length) return null;
    now = now || Date.now();
    var wOk = 0, wAll = 0, pingW = 0, pingSum = 0, fails = 0;
    evs.forEach(function (e) {
      var ageDays = Math.max(0, (now - e.at) / 86400000);
      var w = Math.pow(0.5, ageDays / 7);
      wAll += w; if (e.ok) wOk += w; else fails++;
      if (e.ok && e.ms) { pingSum += w * e.ms; pingW += w; }
    });
    var rate = wAll ? wOk / wAll : 0;
    var avgMs = pingW ? pingSum / pingW : null;
    var pingPart = avgMs == null ? 0.5 : Math.max(0, Math.min(1, 1 - (avgMs - 60) / 540));
    return { score: Math.round(100 * (0.75 * rate + 0.25 * pingPart)),
      samples: evs.length, fails: fails, avgMs: avgMs == null ? null : Math.round(avgMs) };
  }
  /* Weather: DNA trend — last 3 days vs the 3..10 days before.
   * risk: low|watch|storm|unknown with the numbers behind it. */
  function weather(state, id, now) {
    now = now || Date.now();
    var evs = eventsFor(state, id);
    var recent = evs.filter(function (e) { return now - e.at <= 3 * 86400000; });
    var older = evs.filter(function (e) { var a = now - e.at; return a > 3 * 86400000 && a <= 10 * 86400000; });
    var rate = function (l) { return l.length ? l.filter(function (e) { return e.ok; }).length / l.length : null; };
    var rR = rate(recent), rO = rate(older);
    if (rR == null) return { risk: 'unknown', recentRate: null, olderRate: rO, samples: 0 };
    var drop = rO == null ? 0 : rO - rR;
    var risk = (rR < 0.5 || drop > 0.35) ? 'storm' : (rR < 0.8 || drop > 0.15) ? 'watch' : 'low';
    return { risk: risk, recentRate: rR, olderRate: rO, samples: recent.length };
  }
  /* Time machine: per country x hour-bucket (local hour) success
   * + median-ish mean ping; best country for a given hour. */
  function timeMachine(state) {
    var by = {};
    clampState(state).events.forEach(function (e) {
      if (!e.c) return;
      var h = new Date(e.at).getHours();
      var key = e.c + '@' + h;
      var b = by[key] || (by[key] = { country: e.c, hour: h, n: 0, ok: 0, msSum: 0, msN: 0 });
      b.n++; if (e.ok) b.ok++;
      if (e.ok && e.ms) { b.msSum += e.ms; b.msN++; }
    });
    return Object.keys(by).map(function (k) {
      var b = by[k];
      return { country: b.country, hour: b.hour, n: b.n,
        success: b.n ? b.ok / b.n : 0, avgMs: b.msN ? Math.round(b.msSum / b.msN) : null };
    }).sort(function (a, b) { return a.hour - b.hour || b.success - a.success; });
  }
  function bestCountryAtHour(state, hour) {
    var rows = timeMachine(state).filter(function (r) { return r.hour === hour && r.n >= 2; });
    if (!rows.length) return null;
    rows.sort(function (a, b) {
      return (b.success - a.success) || ((a.avgMs || 1e9) - (b.avgMs || 1e9));
    });
    return rows[0];
  }
  function jitterOf(state, id) {
    var ms = eventsFor(state, id).filter(function (e) { return e.ok && e.ms; })
      .slice(-MAX_SAMPLES).map(function (e) { return e.ms; });
    if (ms.length < 3) return null;
    var mean = ms.reduce(function (a, b) { return a + b; }, 0) / ms.length;
    var sd = Math.sqrt(ms.reduce(function (a, b) { return a + (b - mean) * (b - mean); }, 0) / ms.length);
    return { jitterMs: Math.round(sd), avgMs: Math.round(mean), samples: ms.length };
  }
  /* Rank candidates for a purpose. profiles: [{id,ping,quarantined}]
   * mode: guardian|call|game. Quarantined/graveyard always excluded. */
  /* BUILD 2105 optimization: one pass over history builds DNA +
   * jitter aggregates for every profile. The naive per-candidate
   * scan was O(profiles x events) — measured 95-156 ms per pick
   * at 5,215 profiles / 2,000 events; this is O(profiles+events). */
  function aggregates(state, now) {
    now = now || Date.now();
    var byId = {};
    clampState(state).events.forEach(function (e) {
      var a = byId[e.id] || (byId[e.id] = { n: 0, fails: 0, wOk: 0, wAll: 0,
        pingW: 0, pingSum: 0, ms: [] });
      var w = Math.pow(0.5, Math.max(0, (now - e.at) / 86400000) / 7);
      a.n++; a.wAll += w;
      if (e.ok) a.wOk += w; else a.fails++;
      if (e.ok && e.ms) { a.pingSum += w * e.ms; a.pingW += w; a.ms.push(e.ms); }
    });
    Object.keys(byId).forEach(function (id) {
      var a = byId[id];
      var avgMs = a.pingW ? a.pingSum / a.pingW : null;
      var pingPart = avgMs == null ? 0.5 : Math.max(0, Math.min(1, 1 - (avgMs - 60) / 540));
      a.dna = { score: Math.round(100 * (0.75 * (a.wAll ? a.wOk / a.wAll : 0) + 0.25 * pingPart)),
        samples: a.n, fails: a.fails, avgMs: avgMs == null ? null : Math.round(avgMs) };
      var ms = a.ms.slice(-MAX_SAMPLES);
      if (ms.length >= 3) {
        var mean = ms.reduce(function (x, y) { return x + y; }, 0) / ms.length;
        var sd = Math.sqrt(ms.reduce(function (x, y) { return x + (y - mean) * (y - mean); }, 0) / ms.length);
        a.jitter = { jitterMs: Math.round(sd), avgMs: Math.round(mean), samples: ms.length };
      } else a.jitter = null;
      delete a.ms;
    });
    return byId;
  }
  function pickBest(state, profiles, mode, excludeId, now) {
    var s = clampState(state);
    var agg = aggregates(s, now);
    var best = null;
    (profiles || []).forEach(function (p) {
      if (!p || !p.id || p.id === excludeId || p.quarantined || s.graveyard[p.id]) return;
      var a = agg[p.id];
      var dna = a ? a.dna : null, jit = a ? a.jitter : null;
      var ping = (typeof p.ping === 'number' && p.ping > 0) ? p.ping : (dna && dna.avgMs) || null;
      var score;
      if (mode === 'call') {
        if (!jit) return;
        score = jit.jitterMs * 2 + jit.avgMs * 0.25;
      } else if (mode === 'game') {
        if (ping == null) return;
        score = ping + (jit ? jit.jitterMs : 60);
      } else {
        score = -(dna ? dna.score : 40) + (ping == null ? 200 : ping * 0.2);
      }
      if (!best || score < best.score) {
        best = { profile: p, score: score, dna: dna, jitter: jit, ping: ping };
      }
    });
    return best;
  }
  /* Graveyard: 3 consecutive failures quarantine; recheck due
   * after 6h; a success revives. Pure transition on state. */
  function graveyardApply(state, profileId, ok, now) {
    var s = clampState(state); now = now || Date.now();
    var g = s.graveyard[profileId] || { streak: 0, since: 0, recheckAt: 0 };
    if (ok) { delete s.graveyard[profileId]; return { state: s, action: g.since ? 'revived' : 'alive' }; }
    g.streak = (g.streak || 0) + 1;
    if (g.streak >= 3 && !g.since) { g.since = now; g.recheckAt = now + 6 * 3600000; }
    s.graveyard[profileId] = g;
    return { state: s, action: g.since ? 'quarantined' : 'streak' };
  }
  function graveyardDue(state, now) {
    var s = clampState(state); now = now || Date.now();
    return Object.keys(s.graveyard).filter(function (id) {
      return s.graveyard[id].since && s.graveyard[id].recheckAt <= now;
    });
  }
  /* Game lock: keep locked exit until ping degrades beyond
   * max(thresholdMs, lockedPing*1.8) or it fails/quarantines. */
  function gameLockVerdict(lock, currentPing, ok, thresholdMs) {
    if (!lock || !lock.profileId) return { keep: false, reason: 'no lock' };
    if (!ok) return { keep: false, reason: 'locked exit failed' };
    if (typeof currentPing !== 'number' || currentPing <= 0) return { keep: true, reason: 'no new measurement' };
    var limit = Math.max(Number(thresholdMs) || 250, (lock.ping || 0) * 1.8);
    return currentPing > limit
      ? { keep: false, reason: 'ping ' + Math.round(currentPing) + ' ms past lock limit ' + Math.round(limit) + ' ms' }
      : { keep: true, reason: 'ping ' + Math.round(currentPing) + ' ms within lock limit ' + Math.round(limit) + ' ms' };
  }
  /* Stealth schedule rules: [{fromHour,toHour,protocol}] local
   * hours, wraps midnight. Returns the rule active at hour. */
  function stealthRuleAt(rules, hour) {
    var list = Array.isArray(rules) ? rules : [];
    for (var i = 0; i < list.length; i++) {
      var r = list[i];
      if (!r || typeof r.fromHour !== 'number' || typeof r.toHour !== 'number') continue;
      var inside = r.fromHour <= r.toHour
        ? (hour >= r.fromHour && hour < r.toHour)
        : (hour >= r.fromHour || hour < r.toHour);
      if (inside) return r;
    }
    return null;
  }
  function parseStealthRules(text) {
    var out = [];
    String(text || '').split(/[;\n]/).forEach(function (part) {
      var m = /^\s*(\d{1,2})\s*-\s*(\d{1,2})\s*[: ]\s*([a-z0-9_-]+)\s*$/i.exec(part);
      if (!m) return;
      var from = Number(m[1]) % 24, to = Number(m[2]) % 24;
      out.push({ fromHour: from, toHour: to, protocol: m[3].toLowerCase() });
    });
    return out;
  }
  /* Network identity: FNV-1a hash of the raw identifier — the raw
   * SSID/gateway/label never persists. */
  function networkHash(raw) {
    var str = String(raw || '').trim().toLowerCase();
    if (!str) return '';
    var h = 0x811c9dc5;
    for (var i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 0x01000193) >>> 0; }
    return 'net-' + h.toString(16);
  }
  /* Passport: append exit change; sudden = country changed within
   * 10 min of the previous entry (or first entry after a clear is
   * never sudden). */
  function passportApply(state, entry, now) {
    var s = clampState(state); now = now || Date.now();
    if (!entry || (!entry.country && !entry.ip)) return { state: s, added: false, sudden: false };
    var last = s.passport[s.passport.length - 1];
    if (last && last.country === entry.country && last.ip === entry.ip) {
      return { state: s, added: false, sudden: false };
    }
    var sudden = !!(last && last.country && entry.country && last.country !== entry.country &&
      now - last.at <= 10 * 60000);
    s.passport.push({ country: String(entry.country || ''), ip: String(entry.ip || ''),
      engine: String(entry.engine || ''), at: now });
    if (s.passport.length > MAX_PASSPORT) s.passport = s.passport.slice(-MAX_PASSPORT);
    s.passportAlert = sudden ? { from: last.country, to: entry.country, at: now } : s.passportAlert;
    return { state: s, added: true, sudden: sudden };
  }
  /* Route chain from real session state (no invented hops). */
  function routeChain(snap) {
    var hops = [{ label: 'This PC', kind: 'local' }];
    if (snap && snap.chainName) hops.push({ label: 'Chain hop · ' + snap.chainName, kind: 'hop' });
    if (snap && snap.pool) hops.push({ label: 'Balancer pool', kind: 'pool' });
    if (snap && snap.engine) hops.push({ label: snap.engine + (snap.profileName ? ' · ' + snap.profileName : ''), kind: 'engine' });
    hops.push({ label: snap && snap.exitCountry
      ? 'Exit · ' + snap.exitCountry + (snap.exitIp ? ' · ' + snap.exitIp : '')
      : 'Exit · not proven yet', kind: 'exit' });
    return hops;
  }
  /* Energy: GB/hour from real bytes+elapsed; CPU% is the
   * renderer's own long-task-free estimate supplied by caller
   * (null when unmeasurable — labelled, never invented). */
  function energyStats(bytes, elapsedMs, cpuPct) {
    if (!(bytes >= 0) || !(elapsedMs > 0)) return null;
    var hours = elapsedMs / 3600000;
    return { gb: bytes / 1073741824, gbPerHour: (bytes / 1073741824) / hours,
      cpuPct: (typeof cpuPct === 'number' && cpuPct >= 0) ? Math.round(cpuPct * 10) / 10 : null };
  }
  /* Self-healing subscription: ordered attempts, first success
   * wins, path reported. fetchers: [{path, run:()=>Promise<res>}] */
  function healFetch(fetchers) {
    var list = (fetchers || []).filter(function (f) { return f && typeof f.run === 'function'; });
    var tried = [];
    var step = function (i) {
      if (i >= list.length) {
        var e = new Error('Subscription fetch failed on every path (' + tried.join(', ') + ')');
        e.triedPaths = tried; throw e;
      }
      tried.push(list[i].path);
      return Promise.resolve().then(list[i].run).then(function (res) {
        return { result: res, path: list[i].path, tried: tried.slice() };
      }, function () { return step(i + 1); });
    };
    return step(0);
  }
  /* Offline vault: PBKDF2-SHA256 -> AES-GCM. WebCrypto in the
   * renderer and in Node tests; password never persists. */
  function b64(buf) {
    var bytes = new Uint8Array(buf), s = '';
    for (var i = 0; i < bytes.length; i += 0x8000) {
      s += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    }
    return btoa(s);
  }
  function unb64(str) {
    var bin = atob(String(str || '')), out = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  }
  function subtle() {
    var c = (typeof crypto !== 'undefined' && crypto.subtle) ? crypto : null;
    if (!c) throw new Error('WebCrypto is unavailable in this build — vault export refused.');
    return c;
  }
  function vaultKey(password, salt) {
    var c = subtle();
    return c.subtle.importKey('raw', new TextEncoder().encode(String(password)), 'PBKDF2', false, ['deriveKey'])
      .then(function (km) {
        return c.subtle.deriveKey({ name: 'PBKDF2', salt: salt, iterations: 210000, hash: 'SHA-256' },
          km, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
      });
  }
  function vaultExport(payload, password) {
    if (!password || String(password).length < 8) {
      return Promise.reject(new Error('Vault password must be at least 8 characters.'));
    }
    var c = subtle();
    var salt = c.getRandomValues(new Uint8Array(16));
    var iv = c.getRandomValues(new Uint8Array(12));
    return vaultKey(password, salt).then(function (key) {
      return c.subtle.encrypt({ name: 'AES-GCM', iv: iv }, key,
        new TextEncoder().encode(JSON.stringify(payload)));
    }).then(function (ct) {
      return JSON.stringify({ emberVault: 1, kdf: 'PBKDF2-SHA256-210k', cipher: 'AES-256-GCM',
        salt: b64(salt), iv: b64(iv), data: b64(ct) });
    });
  }
  function vaultImport(text, password) {
    var doc;
    try { doc = JSON.parse(String(text || '')); } catch (e) {
      return Promise.reject(new Error('That file is not an Ember vault.'));
    }
    if (!doc || doc.emberVault !== 1 || !doc.salt || !doc.iv || !doc.data) {
      return Promise.reject(new Error('That file is not an Ember vault.'));
    }
    return vaultKey(password, unb64(doc.salt)).then(function (key) {
      return subtle().subtle.decrypt({ name: 'AES-GCM', iv: unb64(doc.iv) }, key, unb64(doc.data));
    }).then(function (pt) {
      return JSON.parse(new TextDecoder().decode(pt));
    }, function () { throw new Error('Vault password is wrong or the file is damaged.'); });
  }
  function pingHtml(ms) {
    if (typeof ms !== 'number' || !(ms > 0)) return '<span style="color:var(--faint)">—</span>';
    var v = Math.round(ms);
    var color = v <= 120 ? 'var(--green)' : v < 400 ? 'var(--amber)' : 'var(--red)';
    return '<span style="color:' + color + ';font-weight:700">' + v + ' ms</span>';
  }

  var api = { FEATURES: FEATURES, emptyState: emptyState, clampState: clampState,
    record: record, dnaScore: dnaScore, weather: weather, timeMachine: timeMachine,
    bestCountryAtHour: bestCountryAtHour, jitterOf: jitterOf, pickBest: pickBest,
    graveyardApply: graveyardApply, graveyardDue: graveyardDue,
    gameLockVerdict: gameLockVerdict, stealthRuleAt: stealthRuleAt,
    parseStealthRules: parseStealthRules, networkHash: networkHash,
    passportApply: passportApply, routeChain: routeChain, energyStats: energyStats,
    healFetch: healFetch, vaultExport: vaultExport, vaultImport: vaultImport,
    pingHtml: pingHtml };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (!root || typeof document === 'undefined') { if (root) root.EmberSmart = api; return; }
  root.EmberSmart = api;

  /* ---------------- renderer wiring (hooks from app.js) -------- */
  var H = null, saveTimer = null, cpuMark = null, lastClamped = null;
  function state() {
    var store = H.getStore();
    /* Optimization: identity cache — paintSection/detailFor call
     * state() 15+ times per paint; clamping copies nothing when
     * the object is already ours. */
    if (store.smartFeatures && store.smartFeatures === lastClamped) return lastClamped;
    store.smartFeatures = clampState(store.smartFeatures);
    lastClamped = store.smartFeatures;
    return lastClamped;
  }
  function anyEnabled() {
    return FEATURES.some(function (f) { return H && H.settingGet(f.key) === true; });
  }
  /* BUILD 2106 (L2): the 60 s stealth/graveyard/game-lock timer
   * exists ONLY while at least one smart feature is ON — with
   * all 15 OFF (the default) no interval is armed at all.
   * syncSmartTimer2106() is idempotent and called at init, on
   * every toggle persist (success or failure) and on every
   * Settings paint, so first-enable starts it and last-disable
   * stops it; behaviour while any feature is ON is identical
   * to the old unconditional timer (same 60 s cadence, same
   * hidden pause, same three checks). */
  var smartTimer2106 = null;
  function syncSmartTimer2106() {
    var want = anyEnabled();
    if (want && !smartTimer2106) {
      smartTimer2106 = setInterval(function () {
        if (document.hidden || !H) return;
        try {
          if (enabled('stealth')) applyStealth(false);
          if (enabled('graveyard')) recheckGraveyard();
          if (enabled('gameLock')) checkGameLock(false);
        } catch (e) {}
      }, 60000);
    } else if (!want && smartTimer2106) {
      clearInterval(smartTimer2106);
      smartTimer2106 = null;
    }
  }
  function saveSoon() {
    /* Optimization: coalesce history writes — a ping sweep records
     * many events; one store write per 800 ms burst, not per event. */
    if (saveTimer) return;
    saveTimer = setTimeout(function () {
      saveTimer = null;
      H.storeSet('smartFeatures', state()).catch(function () {});
    }, 800);
  }
  var persistTimer = null;
  function persistProfilesSoon() {
    /* BUILD 2107 (M1): coalesce quarantine-flag writes for 1 s,
     * then persist ONCE via the app.js hook. The old body called
     * itself recursively, so the flag never reached
     * disk and a 1 Hz timer re-armed forever. */
    if (persistTimer) return;
    persistTimer = setTimeout(function () {
      persistTimer = null;
      if (H && H.persistProfiles) H.persistProfiles().catch(function () {});
    }, 1000);
  }
  function enabled(id) {
    var f = FEATURES.filter(function (x) { return x.id === id; })[0];
    return !!(f && H && H.settingGet(f.key) === true);
  }
  function profiles() { return (H.getStore().profiles || []).filter(Boolean); }
  function nameOf(id) {
    var p = profiles().filter(function (x) { return x.id === id; })[0];
    return p ? p.name : id;
  }
  api.init = function (hooks) {
    if (H) return; H = hooks;
    /* Read-only observation of engine words: connect success /
     * failure + exit passport. Never drives a connect itself. */
    if (H.engineState && H.engineState.on) {
      H.engineState.on(function (eng, word) {
        try {
          var w = String(word || '').toLowerCase();
          var sel = H.selectedProfile();
          if (w === 'connected' && sel && (enabled('dna') || enabled('timeMachine') || enabled('graveyard'))) {
            var s = record(state(), { kind: 'connect', profileId: sel.id,
              country: H.countryCodeOf(sel), ms: sel.ping, ok: true });
            H.getStore().smartFeatures = s;
            if (enabled('graveyard')) {
              var g = graveyardApply(s, sel.id, true);
              H.getStore().smartFeatures = g.state;
              if (sel.quarantined) { sel.quarantined = false; sel.failStreak = 0; persistProfilesSoon(); }
            }
            saveSoon();
          }
          if ((w === 'failed' || w === 'error') && sel) {
            if (enabled('dna') || enabled('timeMachine')) {
              H.getStore().smartFeatures = record(state(), { kind: 'connect',
                profileId: sel.id, country: H.countryCodeOf(sel), ok: false });
            }
            if (enabled('graveyard')) {
              var g2 = graveyardApply(state(), sel.id, false);
              H.getStore().smartFeatures = g2.state;
              if (g2.action === 'quarantined' && !sel.quarantined) {
                sel.quarantined = true; persistProfilesSoon();
                H.showSvcNote('Graveyard: "' + sel.name + '" quarantined after repeated failures — recheck in 6 h, restore any time on the V2Ray page.');
              }
            }
            if (enabled('guardian')) prepareGuardian(sel);
            saveSoon();
          }
          if (w === 'connected' && enabled('passport')) {
            setTimeout(function () {
              var snap = H.sessionSnapshot();
              var p2 = H.selectedProfile();
              var r = passportApply(state(), { country: p2 ? H.countryCodeOf(p2) : '',
                ip: snap.exitIp || '', engine: eng });
              H.getStore().smartFeatures = r.state;
              if (r.sudden) H.showSvcNote('Exit passport: exit country changed suddenly to ' +
                (p2 ? H.countryCodeOf(p2) : '?') + ' — check the Route / passport log in Settings.');
              if (r.added) saveSoon();
            }, 4000);
          }
          if (w === 'connected' && enabled('networkMode')) rememberNetwork(eng);
        } catch (e) { /* observation must never break connect */ }
      });
    }
    /* Stealth schedule + graveyard recheck + game-lock watch:
     * one slow 60 s timer, armed only while a smart feature is
     * ON (BUILD 2106 L2), paused while hidden. Leaves nothing
     * behind after quit. */
    syncSmartTimer2106();
  };
  api.recordPing = function (p, ms, ok) {
    if (!H || !p || !p.id) return;
    if (!(enabled('dna') || enabled('timeMachine') || enabled('callSafe') ||
          enabled('gameLock') || enabled('weather') || enabled('graveyard'))) return;
    H.getStore().smartFeatures = record(state(), { kind: 'ping', profileId: p.id,
      country: H.countryCodeOf(p), ms: ms, ok: ok });
    if (enabled('graveyard')) {
      var g = graveyardApply(state(), p.id, !!ok);
      H.getStore().smartFeatures = g.state;
      var live = profiles().filter(function (x) { return x.id === p.id; })[0];
      if (live && g.action === 'quarantined' && !live.quarantined) {
        live.quarantined = true; persistProfilesSoon();
      }
      if (live && g.action === 'revived' && live.quarantined) {
        live.quarantined = false; live.failStreak = 0; persistProfilesSoon();
        H.showSvcNote('Graveyard: "' + live.name + '" answered again — revived.');
      }
    }
    saveSoon();
  };
  api.onProofFailure = function () {
    if (!H || !enabled('guardian')) return;
    var sel = H.selectedProfile();
    if (sel) {
      H.getStore().smartFeatures = record(state(), { kind: 'proofFail',
        profileId: sel.id, country: H.countryCodeOf(sel), ok: false });
      saveSoon();
    }
    prepareGuardian(sel);
  };
  function prepareGuardian(current) {
    var prev = state().guardian;
    if (prev && prev.profileId && Date.now() - (prev.at || 0) < 5 * 60000) return;
    var best = pickBest(state(), profiles(), 'guardian', current && current.id);
    var s = state();
    s.guardian = best ? { profileId: best.profile.id, at: Date.now(),
      dna: best.dna ? best.dna.score : null, ping: best.ping } : null;
    saveSoon();
    if (best) {
      H.showSvcNote('Silent guardian: fallback ready — "' + best.profile.name + '"' +
        (best.ping ? ' (' + Math.round(best.ping) + ' ms)' : '') +
        '. Switch in Settings → Smart features, or keep this session.');
      paintBanner();
    }
  }
  function rememberNetwork(eng) {
    var s = state();
    if (!s.currentNetworkHash) return;
    var sel = H.selectedProfile();
    s.networks[s.currentNetworkHash] = { engine: eng, profileId: sel ? sel.id : null, at: Date.now() };
    saveSoon();
  }
  function applyStealth(manual) {
    var rule = stealthRuleAt(state().stealthRules, new Date().getHours());
    if (!rule) { if (manual) H.showSvcNote('Stealth schedule: no rule covers this hour.'); return null; }
    var cands = profiles().filter(function (p) {
      return String(p.protocol || '').toLowerCase() === rule.protocol && !p.quarantined;
    });
    var best = pickBest(state(), cands, 'guardian', null);
    if (!best) { if (manual) H.showSvcNote('Stealth schedule: no ' + rule.protocol + ' config available this hour.'); return null; }
    var sel = H.selectedProfile();
    if (!sel || sel.id !== best.profile.id) {
      H.selectProfile(best.profile).then(function () {
        H.showSvcNote('Stealth schedule: ' + rule.protocol + ' hour — selected "' + best.profile.name + '" (selection only; connect when ready).');
      }).catch(function () {});
    } else if (manual) H.showSvcNote('Stealth schedule: already on "' + best.profile.name + '".');
    return best;
  }
  function recheckGraveyard() {
    var due = graveyardDue(state());
    due.forEach(function (id) {
      var p = profiles().filter(function (x) { return x.id === id; })[0];
      var s = state();
      if (s.graveyard[id]) s.graveyard[id].recheckAt = Date.now() + 6 * 3600000;
      if (p) H.pingProfileInto(p, { textContent: '' }).catch(function () {});
    });
    if (due.length) saveSoon();
  }
  function checkGameLock(manual) {
    var s = state(), lock = s.gameLock;
    if (!lock) { if (manual) H.showSvcNote('Game ping lock: no lock set — tap Lock best exit.'); return; }
    var p = profiles().filter(function (x) { return x.id === lock.profileId; })[0];
    if (!p) { s.gameLock = null; saveSoon(); return; }
    var v = gameLockVerdict(lock, p.ping, !p.quarantined, 250);
    if (!v.keep) {
      var best = pickBest(s, profiles(), 'game', p.id);
      s.gameLock = best ? { profileId: best.profile.id, ping: best.ping, at: Date.now() } : null;
      saveSoon();
      if (best) {
        H.selectProfile(best.profile).catch(function () {});
        H.showSvcNote('Game ping lock: ' + v.reason + ' — re-locked on "' + best.profile.name + '".');
      } else H.showSvcNote('Game ping lock released: ' + v.reason + '.');
    } else if (manual) H.showSvcNote('Game ping lock holds on "' + p.name + '" — ' + v.reason + '.');
  }
  /* Banner (guardian / network suggestion / passport) — inside
   * .main top, Poster style, dismissible; never a new toolbar. */
  function paintBanner() {
    if (!H || !anyEnabled()) return; /* zero cost while all OFF */
    var main = document.querySelector('#app .main');
    if (!main) return;
    var old = document.getElementById('smart-banner');
    if (old) old.remove();
    var s = state(), html = '', action = null;
    if (enabled('guardian') && s.guardian && s.guardian.profileId) {
      html = 'Silent guardian fallback ready: <b>' + H.esc(nameOf(s.guardian.profileId)) + '</b>' +
        (s.guardian.ping ? ' · ' + pingHtml(s.guardian.ping) : '');
      action = { label: 'Switch now', fn: function () {
        var p = profiles().filter(function (x) { return x.id === s.guardian.profileId; })[0];
        s.guardian = null; saveSoon();
        if (!p) return;
        /* toggleConnect toggles: a live failing session must be
         * disconnected first, then the fallback connected. */
        var wasLive = H.sessionSnapshot().engineWord === 'v2ray';
        H.selectProfile(p).then(function () {
          return wasLive
            ? H.toggleConnect('v2ray').then(function () { return H.toggleConnect('v2ray'); })
            : H.toggleConnect('v2ray');
        }).catch(function (e) { H.showSvcError(e); });
      } };
    } else if (enabled('networkMode') && s.networkSuggest) {
      html = 'Network mode: on this network <b>' + H.esc(nameOf(s.networkSuggest.profileId || '')) +
        '</b> worked best (' + H.esc(s.networkSuggest.engine || '') + ').';
      action = { label: 'Use it', fn: function () {
        var p = profiles().filter(function (x) { return x.id === s.networkSuggest.profileId; })[0];
        s.networkSuggest = null; saveSoon();
        if (p) H.selectProfile(p).catch(function () {});
        paintBanner();
      } };
    } else if (enabled('passport') && s.passportAlert) {
      html = 'Exit passport: sudden exit change ' + H.esc(s.passportAlert.from) +
        ' → ' + H.esc(s.passportAlert.to) + '.';
      action = { label: 'Dismiss', fn: function () { s.passportAlert = null; saveSoon(); paintBanner(); } };
    }
    if (!html) return;
    var bar = document.createElement('div');
    bar.id = 'smart-banner';
    bar.style.cssText = 'margin:10px 0;padding:10px 14px;border:1px solid var(--line2);' +
      'border-radius:12px;display:flex;gap:12px;align-items:center;justify-content:space-between';
    bar.innerHTML = '<div style="font-size:13px">' + html + '</div>';
    var btns = document.createElement('div');
    btns.style.cssText = 'display:flex;gap:8px';
    var go = document.createElement('span');
    go.className = 'btn btn-o'; go.textContent = action.label; go.style.cursor = 'pointer';
    go.onclick = function () { action.fn(); };
    var no = document.createElement('span');
    no.className = 'btn btn-ghost'; no.textContent = 'Not now'; no.style.cursor = 'pointer';
    no.onclick = function () {
      var st = state(); st.guardian = null; st.networkSuggest = null; st.passportAlert = null;
      saveSoon(); paintBanner();
    };
    btns.appendChild(go); btns.appendChild(no); bar.appendChild(btns);
    main.insertBefore(bar, main.firstChild);
  }
  api.paintBanner = paintBanner;

  function detailFor(id) {
    var s = state(), sel = H.selectedProfile(), now = Date.now();
    try {
      if (id === 'timeMachine') {
        var best = bestCountryAtHour(s, new Date().getHours());
        return best ? 'This hour: ' + best.country + ' best (' + Math.round(best.success * 100) +
          '% success, ' + (best.avgMs ? best.avgMs + ' ms' : 'no ping') + ', n=' + best.n + ')'
          : 'No history for this hour yet — pings/connects you run will fill it.';
      }
      if (id === 'dna') {
        if (!sel) return 'Select a config to see its DNA.';
        var d = dnaScore(s, sel.id, now);
        return d ? '"' + sel.name + '" DNA ' + d.score + '/100 · ' + d.samples +
          ' samples · ' + d.fails + ' fails' + (d.avgMs ? ' · avg ' + d.avgMs + ' ms' : '')
          : '"' + sel.name + '" has no history yet.';
      }
      if (id === 'guardian') return s.guardian
        ? 'Fallback prepared: ' + nameOf(s.guardian.profileId)
        : 'Watching proof/connect failures; fallback is prepared automatically.';
      if (id === 'energy') {
        var snap = H.sessionSnapshot();
        if (!snap.trafficSession || !snap.startedAt) return 'Connect (V2Ray) to measure GB/hour from real session bytes.';
        var delay = (cpuMark && performance && performance.now)
          ? Math.max(0, Math.round(performance.now() - cpuMark.t - 50)) : null;
        var e = energyStats(snap.trafficSession.bytes || 0, now - snap.startedAt, null);
        return e ? e.gb.toFixed(3) + ' GB this session · ' + e.gbPerHour.toFixed(2) +
          ' GB/hour · renderer CPU% not measurable in this shell' +
          (delay == null ? '' : ' · event-loop delay ~' + delay + ' ms')
          : 'No session bytes yet.';
      }
      if (id === 'routeMap') {
        var snap2 = H.sessionSnapshot();
        return routeChain({ chainName: snap2.chainName, pool: snap2.pool,
          engine: snap2.engineLabel, profileName: sel ? sel.name : '',
          exitCountry: (snap2.engineLabel && snap2.exitIp && sel) ? H.countryCodeOf(sel) : '', exitIp: snap2.engineLabel ? snap2.exitIp : null })
          .map(function (h) { return h.label; }).join(' → ');
      }
      if (id === 'rescueQr') return sel ? 'Selected: "' + sel.name + '" — QR carries its credentials; show it only to your own device.'
        : 'Select a config first.';
      if (id === 'networkMode') {
        var n = Object.keys(s.networks).length;
        return n + ' network(s) remembered (hashed). Set the current network to get suggestions.';
      }
      if (id === 'graveyard') {
        var ids = Object.keys(s.graveyard).filter(function (k) { return s.graveyard[k].since; });
        return ids.length ? 'Quarantined: ' + ids.map(nameOf).join(', ') + ' — recheck every 6 h.'
          : 'No dead servers quarantined.';
      }
      if (id === 'callSafe') {
        var b = pickBest(s, profiles(), 'call', null, now);
        return b ? 'Lowest jitter: "' + b.profile.name + '" · jitter ' + b.jitter.jitterMs +
          ' ms · avg ' + b.jitter.avgMs + ' ms (' + b.jitter.samples + ' samples)'
          : 'Needs 3+ ping samples per config — ping a subscription first.';
      }
      if (id === 'gameLock') return s.gameLock
        ? 'Locked: ' + nameOf(s.gameLock.profileId) + (s.gameLock.ping ? ' · ' + Math.round(s.gameLock.ping) + ' ms' : '')
        : 'Not locked.';
      if (id === 'weather') {
        if (!sel) return 'Select a config.';
        var w = weather(s, sel.id, now);
        return '"' + sel.name + '": ' + w.risk +
          (w.recentRate != null ? ' · recent success ' + Math.round(w.recentRate * 100) + '%' : ' · no recent history');
      }
      if (id === 'stealth') {
        var r = stealthRuleAt(s.stealthRules, new Date().getHours());
        return s.stealthRules.length
          ? s.stealthRules.map(function (x) { return x.fromHour + '-' + x.toHour + ' ' + x.protocol; }).join('; ') +
            (r ? ' · now: ' + r.protocol : ' · no rule this hour')
          : 'No rules yet — set hours like "0-8 vless; 8-24 trojan".';
      }
      if (id === 'passport') {
        var last = s.passport[s.passport.length - 1];
        return s.passport.length + ' exit change(s) logged locally' +
          (last ? ' · last: ' + (last.country || '?') + (last.ip ? ' ' + last.ip : '') : '') + '.';
      }
      if (id === 'vault') return 'Export configs + settings to a password-encrypted file; import restores them offline.';
      if (id === 'selfHeal') return s.lastSubHeal
        ? 'Last fetch path: ' + s.lastSubHeal.path + ' (tried: ' + s.lastSubHeal.tried.join(' → ') + ')'
        : 'Next subscription fetch will retry direct → via proxy → mirror and report the path.';
    } catch (err) { return 'Unavailable: ' + String(err.message || err); }
    return '';
  }
  function actionFor(id) {
    var s = state(), sel = H.selectedProfile();
    var done = function () { paintSection(true); };
    if (id === 'timeMachine') return { label: 'Show best hours', fn: function () {
      var rows = timeMachine(s);
      H.showSvcNote(rows.length ? rows.slice(0, 8).map(function (r) {
        return r.hour + ':00 ' + r.country + ' ' + Math.round(r.success * 100) + '%' +
          (r.avgMs ? ' ' + r.avgMs + ' ms' : '');
      }).join(' · ') : 'No history yet.');
    } };
    if (id === 'dna' || id === 'weather') return { label: 'Rank configs', fn: function () {
      var ranked = profiles().map(function (p) { return { p: p, d: dnaScore(s, p.id) }; })
        .filter(function (x) { return x.d; })
        .sort(function (a, b) { return b.d.score - a.d.score; }).slice(0, 5);
      H.showSvcNote(ranked.length ? ranked.map(function (x) {
        return x.p.name + ' ' + x.d.score + '/100 (' + weather(s, x.p.id).risk + ')';
      }).join(' · ') : 'No config history yet — ping or connect first.');
    } };
    if (id === 'guardian') return { label: 'Prepare fallback now', fn: function () { prepareGuardian(sel); done(); } };
    if (id === 'energy') return { label: 'Measure now', fn: function () {
      cpuMark = { t: performance.now() };
      setTimeout(function () { done(); }, 50);
    } };
    if (id === 'routeMap') return { label: 'Refresh route', fn: done };
    if (id === 'rescueQr') return { label: 'Show rescue QR', fn: function () {
      if (!sel) { H.showSvcError(new Error('Select a config first — the rescue QR shows the selected config.')); return; }
      H.emberConfirm('This QR carries the credentials of "' + sel.name + '". Show it only to your own device. Continue?')
        .then(function (ok) { if (ok) H.showProfileQr(sel); });
    } };
    if (id === 'networkMode') return { label: 'Set current network', fn: function () {
      H.emberPrompt('Network name (SSID or gateway — stored only as a hash):', '').then(function (v) {
        if (!v || !v.trim()) return;
        var hash = networkHash(v), st = state();
        st.currentNetworkHash = hash;
        var remembered = st.networks[hash];
        if (remembered && remembered.profileId &&
            (!sel || sel.id !== remembered.profileId)) {
          st.networkSuggest = remembered;
          H.showSvcNote('Network mode: suggestion ready in the banner.');
        } else {
          var eng = H.sessionSnapshot().engineWord;
          if (eng && sel) st.networks[hash] = { engine: eng, profileId: sel.id, at: Date.now() };
          H.showSvcNote('Network mode: this network is remembered (hash only).');
        }
        saveSoon(); paintBanner(); done();
      });
    } };
    if (id === 'graveyard') return { label: 'Recheck now', fn: function () {
      var ids = Object.keys(s.graveyard).filter(function (k) { return s.graveyard[k].since; });
      if (!ids.length) { H.showSvcNote('Graveyard is empty.'); return; }
      ids.forEach(function (gid) {
        var p = profiles().filter(function (x) { return x.id === gid; })[0];
        if (p) H.pingProfileInto(p, { textContent: '' }).catch(function () {});
      });
      H.showSvcNote('Rechecking ' + ids.length + ' quarantined config(s)…');
      setTimeout(done, 3500);
    } };
    if (id === 'callSafe') return { label: 'Select call-safe exit', fn: function () {
      var b = pickBest(s, profiles(), 'call', null);
      if (!b) { H.showSvcError(new Error('No config has 3+ ping samples yet — ping a subscription first.')); return; }
      H.selectProfile(b.profile).then(function () {
        H.showSvcNote('Call-safe: selected "' + b.profile.name + '" (jitter ' + b.jitter.jitterMs + ' ms). Selection only — connect when ready.');
        done();
      }).catch(function (e) { H.showSvcError(e); });
    } };
    if (id === 'gameLock') return { label: s.gameLock ? 'Re-evaluate lock' : 'Lock best exit', fn: function () {
      if (s.gameLock) { checkGameLock(true); done(); return; }
      var b = pickBest(s, profiles(), 'game', null);
      if (!b) { H.showSvcError(new Error('No measured config to lock — ping a subscription first.')); return; }
      s.gameLock = { profileId: b.profile.id, ping: b.ping, at: Date.now() };
      saveSoon();
      H.selectProfile(b.profile).then(function () {
        H.showSvcNote('Game ping lock: locked on "' + b.profile.name + '" (' + Math.round(b.ping) + ' ms).');
        done();
      }).catch(function (e) { H.showSvcError(e); });
    } };
    if (id === 'stealth') return { label: 'Set hours', fn: function () {
      H.emberPrompt('Stealth hours, e.g. 0-8 vless; 8-18 trojan; 18-0 vless (empty clears):',
        s.stealthRules.map(function (r) { return r.fromHour + '-' + r.toHour + ' ' + r.protocol; }).join('; '))
        .then(function (v) {
          if (v == null) return;
          var st = state(); st.stealthRules = parseStealthRules(v); saveSoon();
          if (st.stealthRules.length) applyStealth(true);
          done();
        });
    } };
    if (id === 'passport') return { label: 'Clear passport', fn: function () {
      var st = state(); st.passport = []; st.passportAlert = null; saveSoon();
      H.showSvcNote('Exit passport cleared.'); done();
    } };
    if (id === 'vault') return { label: 'Export / import', fn: function () { vaultFlow(); } };
    if (id === 'selfHeal') return { label: 'Last path', fn: function () {
      H.showSvcNote(detailFor('selfHeal'));
    } };
    return null;
  }
  function vaultFlow() {
    H.emberConfirm('Export an encrypted vault file? Cancel = import a vault file instead.')
      .then(function (isExport) {
        if (isExport) {
          return H.emberPrompt('Vault password (8+ characters — there is no recovery):', '', 'password')
            .then(function (pw) {
              if (!pw) return;
              var store = H.getStore();
              return vaultExport({ v: 1, exportedAt: Date.now(),
                profiles: store.profiles || [], subscriptions: store.subscriptions || [],
                settings: store.settings || {}, selectedProfileId: store.selectedProfileId || null }, pw)
                .then(function (text) {
                  var blob = new Blob([text], { type: 'application/json' });
                  var a = document.createElement('a');
                  a.href = URL.createObjectURL(blob);
                  a.download = 'ember-vault.json';
                  a.click();
                  setTimeout(function () { URL.revokeObjectURL(a.href); }, 4000);
                  H.showSvcNote('Vault exported — it contains config credentials; keep the file and password apart.');
                });
            });
        }
        var inp = document.createElement('input');
        inp.type = 'file'; inp.accept = '.json,application/json';
        inp.onchange = function () {
          var f = inp.files && inp.files[0];
          if (!f) return;
          f.text().then(function (text) {
            return H.emberPrompt('Vault password:', '', 'password').then(function (pw) {
              if (!pw) return;
              return vaultImport(text, pw).then(function (payload) {
                return H.importVaultPayload(payload);
              }).then(function (msg) { H.showSvcNote(msg || 'Vault imported.'); paintSection(true); });
            });
          }).catch(function (e) { H.showSvcError(e); });
        };
        inp.click();
      }).catch(function (e) { H.showSvcError(e); });
  }
  var sectionSig = '';
  function paintSection(force) {
    if (!H) return;
    syncSmartTimer2106(); /* BUILD 2106 L2: repaint re-syncs the timer */
    var host = document.getElementById('smart-features-section');
    if (!host) return;
    var sel0 = H.selectedProfile();
    var sig = FEATURES.map(function (f) { return enabled(f.id) ? '1' : '0'; }).join('') +
      '|' + (sel0 ? sel0.id : '') + '|' + (state().guardian || {}).profileId +
      '|' + (state().gameLock || {}).profileId + '|' + state().events.length;
    if (!force && sig === sectionSig && host.children.length) return;
    sectionSig = sig;
    host.innerHTML = '';
    var head = document.createElement('div');
    head.className = 'phead';
    head.innerHTML = '<span class="ptitle">Smart features</span>';
    host.appendChild(head);
    var hint = document.createElement('div');
    hint.className = 'd note';
    hint.textContent = 'All default OFF. History stays on this PC only — no telemetry, no destination logging.';
    host.appendChild(hint);
    FEATURES.forEach(function (f) {
      var on = enabled(f.id);
      var row = document.createElement('div');
      row.className = 'srow';
      row.style.cssText = 'justify-content:space-between;align-items:flex-start;gap:12px';
      var left = document.createElement('div');
      left.innerHTML = '<div class="t" style="font-size:13.5px;font-weight:600">' + H.esc(f.name) + '</div>' +
        '<div class="d note" style="font-size:11.5px;margin-top:2px">' + H.esc(f.desc) + '</div>' +
        (on ? '<div class="d note" style="font-size:11.5px;margin-top:4px;color:var(--amber)">' +
          H.esc(detailFor(f.id)) + '</div>' : '');
      var right = document.createElement('div');
      right.style.cssText = 'display:flex;gap:8px;align-items:center;flex-shrink:0';
      if (on) {
        var act = actionFor(f.id);
        if (act) {
          var btn = document.createElement('span');
          btn.className = 'btn btn-ghost'; btn.textContent = act.label; btn.style.cursor = 'pointer'; btn.dataset.emberWired = '1';
          btn.onclick = function () { try { act.fn(); } catch (e) { H.showSvcError(e); } };
          right.appendChild(btn);
        }
      }
      var tgl = document.createElement('span');
      tgl.className = 'tgl' + (on ? ' on' : '');
      tgl.dataset.emberWired = '1'; /* BUILD 2109 H-UI1 painter-owned */
      tgl.style.cursor = 'pointer';
      tgl.setAttribute('role', 'switch');
      tgl.setAttribute('aria-checked', on ? 'true' : 'false');
      tgl.setAttribute('aria-label', f.name);
      tgl.onclick = function () {
        var next = !enabled(f.id);
        tgl.classList.toggle('on', next); /* same-frame paint */
        H.persistSetting(f.key, next).then(function () {
          syncSmartTimer2106();
          if (next && f.id === 'stealth') applyStealth(true);
          if (next && f.id === 'guardian') prepareGuardian(H.selectedProfile());
          paintSection(true); paintBanner();
        }).catch(function (e) { syncSmartTimer2106(); tgl.classList.toggle('on', !next); H.showSvcError(e); });
      };
      right.appendChild(tgl);
      row.appendChild(left); row.appendChild(right);
      host.appendChild(row);
    });
  }
  api.paintSettings = function () {
    if (!H) return;
    var more = document.querySelector('.poster-settings-more');
    if (!more || document.getElementById('smart-features-section')) { paintSection(); return; }
    var section = document.createElement('section');
    section.className = 'panel';
    section.id = 'smart-features-section';
    section.style.cssText = 'margin-top:16px;display:flex;flex-direction:column;gap:2px';
    more.appendChild(section);
    paintSection();
  };
  api.noteSubHeal = function (path, tried) {
    if (!H) return;
    var s = state();
    s.lastSubHeal = { path: path, tried: tried, at: Date.now() };
    saveSoon();
    if (path !== 'direct') {
      H.showSvcNote('Subscription fetched via ' + path + ' (tried: ' + tried.join(' → ') + ').');
    }
  };
})(typeof window !== 'undefined' ? window : null);
