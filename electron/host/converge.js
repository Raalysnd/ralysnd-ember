'use strict';
/* BUILD 2050 (R-40, study §2.6) — converge-on-start: the
 * ordered, journal-backed startup pass that succeeds the
 * dropped boot orphan reap (R-12) and SCM residency (R-39).
 * MLM P5 discipline, verbatim:
 *   - every machine change writes its PRE-CHANGE state to a
 *     journal file BEFORE the change is made (a killed host
 *     cannot run code; the next launch observes and repairs);
 *   - every launch OBSERVES the machine and repairs what a
 *     journal says we changed — it never trusts a "clean exit"
 *     flag;
 *   - the chain is ONE ordered chain (no two steps change the
 *     same thing at once), run NOT awaited before first paint:
 *     the integrator calls runConverge() after first paint and
 *     does not await it.
 *
 * The 5 steps (the single enumeration, identical in study
 * §2.6 and migration R-40, minus the steps deleted with the
 * 2059 engine cut: 1 aether-guard, 6 OpenVPN sweep, 7 warp/wg
 * stores — the original step numbers are kept):
 *   2. stranded system-proxy release — released ONLY if it is
 *      ours in the FULL shape the Go helper writes (REPAIR
 *      2093, rescan 2092 M2): enabled, server exactly
 *      [socks=]127.0.0.1:<setter-note or known SOCKS port>,
 *      ProxyOverride exactly Ember's bypass list, and no PAC
 *      (AutoConfigURL) — and the port serves nobody. The
 *      endpoint alone proves nothing (socks=127.0.0.1:10808 is
 *      v2rayN's default too); a foreign proxy is left exactly
 *      as found, and release RESTORES the pre-Ember backup
 *      through the helper, never a bare ProxyEnable=0;
 *   3. surviving engine children of a previous run, NAMED by
 *      image + PID in the host log — attempt-with-
 *      SeDebugPrivilege first (the normative orphan behaviour,
 *      study §2.6/§2.8 + R-40), then the kill; a child that
 *      still cannot be killed is occupied evidence, never an
 *      adoptable session;
 *   4. stranded TUN sessions / orphan capture-adapter state;
 *   5. AWG/OpenVPN residue (leftover tunnel state whose conf
 *      is gone, adapter leftovers — a RUNNING vendor tunnel
 *      with its conf intact is DEV-10 survival, not residue);
 *   8. Lantern residue — lanternd proc state re-read; a live
 *      daemon is adopted per the ensure-spawn discipline
 *      (named, left running for lantern-manager to reuse), a
 *      dead one leaves its data dir untouched (R-24
 *      never-delete) and the divergence is logged, never
 *      silently "cleaned".
 *
 * Every machine-touching operation is an injected seam
 * (deps.*) so the stub suite drives fixtures; the integrator
 * wires the real seams (registry/PowerShell reads, the
 * process snapshot, the managers' hooks). A step whose seam
 * is absent is skipped and logged — never faked. A step that
 * throws is logged and the chain continues: one bad step must
 * not strand the repairs behind it.
 *
 * Journal: <stateDir>/converge-journal.json —
 * { version:1, entries:[{ id, ts, step, kind, preState,
 * status:'pending'|'applied'|'restored' }] }. A clean run
 * (nothing to change) does not create or modify the file, so
 * a second run over a clean journal is a no-op. */
const fs = require('fs');
const path = require('path');

const JOURNAL_FILE = 'converge-journal.json';

function defaultStateDir(env) {
  const e = env || process.env;
  if (e.ProgramData) return path.join(e.ProgramData, 'Ralysnd Ember');
  if (process.platform === 'win32') return 'C:\\ProgramData\\Ralysnd Ember';
  return path.join(require('os').tmpdir(), 'Ralysnd Ember');
}

/* Journal — the on-disk pre-change record. All writes are
 * synchronous on purpose: the write must be durable BEFORE
 * the change it describes, and converge runs off the paint
 * path (the §2.5 nothing-sync rule governs connect paths and
 * the render loop, not this not-awaited startup pass; MLM's
 * journal writes are likewise direct). */
class Journal {
  constructor(filePath, now, log) {
    this.path = filePath;
    this.now = now || Date.now;
    this.log = log || null;   // M-10 (2057): the host log seam — every journal degradation is named there
    this.data = null;      // loaded lazily
    this.dirty = false;
    this.seq = 0;
  }
  _log(line) {
    try {
      if (this.log && typeof this.log.log === 'function') this.log.log(line);
      else if (typeof this.log === 'function') this.log(line);
    } catch {}
  }
  load() {
    if (this.data) return this.data;
    let raw = null;
    try {
      raw = fs.readFileSync(this.path, 'utf8');
    } catch (e) {
      /* M-10 (2057): a MISSING journal is the normal first-run
       * state and stays silent; an UNREADABLE one (permissions,
       * I/O) is a degradation — the pre-change states it held
       * are lost, and that loss is named in the host log, never
       * folded silently into "empty". */
      if (!e || e.code !== 'ENOENT') {
        this._log('ember-host: converge journal: journal at ' + this.path +
          ' is UNREADABLE (' + String((e && e.message) || e) +
          ') — treated as empty; any pre-change state it held is LOST');
      }
      this.data = { version: 1, entries: [] };
      return this.data;
    }
    let parsed = null;
    try { parsed = JSON.parse(raw); } catch (e) {
      this._log('ember-host: converge journal: journal at ' + this.path +
        ' is CORRUPT (' + String((e && e.message) || e) +
        ') — treated as empty; any pre-change state it held is LOST');
      this.data = { version: 1, entries: [] };
      return this.data;
    }
    if (parsed && Array.isArray(parsed.entries)) {
      /* BUILD 2058 (M-1): validate entries at load — a
       * null/non-object entry (or one without string step /
       * status) would throw later in pending() and silently
       * skip recovery. Drop invalid entries with a log line. */
      const valid = [];
      let dropped = 0;
      for (const e of parsed.entries) {
        if (e && typeof e === 'object' && !Array.isArray(e) &&
            typeof e.step === 'string' && typeof e.status === 'string') valid.push(e);
        else dropped++;
      }
      if (dropped) this._log('ember-host: converge journal: dropped ' + dropped +
        ' invalid entr' + (dropped === 1 ? 'y' : 'ies') + ' from journal at ' + this.path + ' at load');
      parsed.entries = valid;
      this.data = parsed; return this.data;
    }
    this._log('ember-host: converge journal: journal at ' + this.path +
      ' has an unexpected shape (no entries array) — treated as empty; ' +
      'any pre-change state it held is LOST');
    this.data = { version: 1, entries: [] };
    return this.data;
  }
  /* pending(step) → the unrestored entries for a step. */
  pending(step) {
    return this.load().entries.filter((e) => e.step === step && e.status === 'pending');
  }
  /* record(step, kind, preState) → entry | null — THE journal-
   * before-change write: the entry is persisted (status
   * 'pending') BEFORE the caller makes the change it
   * describes. M-10 (2057): a failed save returns null — the
   * caller MUST NOT make the change, because the journal-
   * before-change guarantee does not hold for it. On failure
   * the in-memory entry is rolled back so memory never claims
   * a record the disk does not hold. */
  _prune(data) {
    /* Bounded journal: pending entries are never pruned;
     * settled history keeps only the newest 200. */
    const settled = data.entries.filter((e) => e.status !== 'pending');
    if (settled.length <= 200) return;
    const drop = new Set(settled.slice(0, settled.length - 200));
    data.entries = data.entries.filter((e) => !drop.has(e));
  }
  record(step, kind, preState) {
    const data = this.load();
    this._prune(data);
    const entry = { id: (++this.seq) + '-' + this.now(), ts: this.now(),
      step, kind, preState: preState === undefined ? null : preState, status: 'pending' };
    data.entries.push(entry);
    if (!this._save()) {
      const i = data.entries.indexOf(entry);
      if (i >= 0) data.entries.splice(i, 1);
      return null;
    }
    return entry;
  }
  settle(entry, status) {
    if (!entry) return false;
    /* BUILD 2058 (M-2): mirror record()'s rollback — if the
     * save fails, restore the in-memory status so memory
     * never claims settled while disk still says pending. */
    const prev = entry.status;
    entry.status = status;
    if (!this._save()) { entry.status = prev; return false; }
    return true;
  }
  /* _save() → bool. M-10 (2057): a failed write is LOGGED and
   * reported to the caller — it still never throws (a journal
   * that cannot be written must not crash startup), but it is
   * never silent either. */
  _save() {
    try {
      fs.mkdirSync(path.dirname(this.path), { recursive: true });
      const tmp = this.path + '.tmp';
      fs.writeFileSync(tmp, JSON.stringify(this.data, null, 1));
      fs.renameSync(tmp, this.path);
      this.dirty = true;
      return true;
    } catch (e) {
      this._log('ember-host: converge journal: journal SAVE FAILED at ' + this.path +
        ' (' + String((e && e.message) || e) +
        ') — the journal-before-change guarantee does NOT hold for this entry');
      return false;
    }
  }
}

class Converge {
  /* deps (all seams injectable; absent seam = step skipped):
   * { log, journalPath, stateDir, now,
   *   // step 2
   *   readSystemProxy() → {enabled, server, port, override,
   *     script} | null   (override = ProxyOverride bypass,
   *     script = AutoConfigURL PAC, ''/null when unset),
   *   proxyNotePort() → int | null   (our setter's note),
   *   isListening(port) → Promise<bool>|bool,
   *   releaseSystemProxy(server) → Promise|any  (the exact
   *     ProxyServer value claimed; the seam restores the
   *     pre-Ember backup for that server),
   *   // step 3
   *   listProcesses() → [{pid, image}] | Map<pid, image>,
   *   engineImages: [basename, ...]  (default: core-paths exe names),
   *   ownedPids() → Set<int>         (this host's live children),
   *   enableDebugPrivilege() → Promise<bool>|bool,
   *   killProcess(pid) → Promise<bool>|bool,
   *   // step 4
   *   tunResidue() → [{id, detail}], clearTunResidue(item),
   *   // step 5
   *   awgResidue() → [{id, detail}], clearAwgResidue(item),
   *   ovpnAdapterResidue() → [{id, detail}], clearOvpnAdapterResidue(item),
   *   // step 8
   *   lanternState() → procState {running, pid},
   * } */
  constructor(deps) {
    deps = deps || {};
    this.deps = deps;
    this.log = deps.log || { log: () => {} };
    this.now = deps.now || Date.now;
    const jp = deps.journalPath || path.join(deps.stateDir || defaultStateDir(), JOURNAL_FILE);
    this.journal = new Journal(jp, this.now, deps.log);
    this._ran = false;
  }
  _log(line) { try { this.log.log(line); } catch {} }

  /* SCAN 2050 F-06: a skip is a host-log EVENT, not only a
   * summary token — every step that skips writes its OWN line
   * at the moment it skips, naming the step and the cause, so
   * "nothing to do" and "no seam exists" are distinguishable
   * in the log the owner reads. */
  _skip(rec, why) {
    rec.skipped = true;
    this._log('ember-host: converge ' + rec.step + ': SKIPPED — ' + why);
  }

  /* runConverge() → summary. Ordered, sequential, never
   * throws. The integrator calls it after first paint and
   * does not await it. */
  async runConverge() {
    const summary = { steps: [], occupied: [], adoptedLantern: false };
    const steps = [
      ['system-proxy', (rec) => this._stepSystemProxy(rec)],
      ['orphans', (rec) => this._stepOrphans(rec, summary)],
      ['tun-residue', (rec) => this._stepTunResidue(rec)],
      ['engine-residue', (rec) => this._stepEngineResidue(rec)],
      ['lantern', (rec) => this._stepLantern(rec, summary)],
    ];
    this._log('ember-host: converge-on-start: beginning the 5-step pass');
    for (const [name, fn] of steps) {
      const rec = { step: name, changed: 0, skipped: false };
      summary.steps.push(rec);
      try { await fn(rec); }
      catch (e) {
        this._log('ember-host: converge step ' + name + ' FAILED: ' + String((e && e.message) || e) +
          ' — continuing the chain');
        rec.error = String((e && e.message) || e);
      }
    }
    this._ran = true;
    this._log('ember-host: converge-on-start: done (' +
      summary.steps.map((s) => s.step + (s.skipped ? '=skipped' : '=' + s.changed)).join(' ') + ')' +
      (summary.occupied.length
        ? ' occupied: ' + summary.occupied.map((o) => o.image + '/' + o.pid).join(', ') : ''));
    return summary;
  }

  /* Step 2 — stranded system proxy: release only if ours
   * AND the port serves nobody now. Journal-before-change:
   * the proxy's current state is recorded before release.
   * REPAIR 2093 (rescan 2092 M2): "ours" is the FULL shape
   * the Go helper writes (core/internal/desktop/
   * sysproxy_windows.go isOurs/isOurFamily + the installer
   * claim), never the endpoint alone — socks=127.0.0.1:10808
   * is v2rayN's default, and the old endpoint-only claim
   * (loopback host + block/note port, per-entry) switched a
   * closed v2rayN's system proxy off at every Ember launch,
   * without restoring any backup. The claim now requires
   * ALL of: enabled; server exactly [socks=]127.0.0.1:<port>
   * with the port the setter note or in Ember's SOCKS block
   * (the two forms Ember writes: socks=… for V2Ray, bare for
   * the Mozilla core — localhost/::1/per-protocol values are
   * shapes Ember never writes and fail closed); ProxyOverride
   * byte-identical to Ember's bypass list; no PAC script
   * (AutoConfigURL empty/absent — the helper removes it while
   * its setting is in place). A seam that does not report
   * override/script proves nothing and claims nothing. The
   * release hands the exact server to the seam, which
   * restores the pre-Ember backup through the Go helper
   * (which re-proves the same full shape before writing). */
  async _stepSystemProxy(rec) {
    const d = this.deps;
    if (!d.readSystemProxy || !d.releaseSystemProxy) { this._skip(rec, 'no system-proxy seam is wired in this build (skip-and-log)'); return; }
    const proxy = await d.readSystemProxy();
    if (!proxy || !proxy.enabled) return;
    let notePort = null;
    if (typeof d.proxyNotePort === 'function') notePort = await d.proxyNotePort();
    /* M4: the ownership block is the SOCKS list WITHOUT the
     * HTTP API port. 35281 stays in EMBER_KNOWN_SOCKS_PORTS
     * (the fixed-port inventory, above) but it is NOT a
     * SOCKS endpoint — it is MLM's proven preferred port,
     * shared with MLM's own loopback HTTP server, so a
     * system proxy aimed at 127.0.0.1:35281 proves nothing
     * about Ember ownership. Step 2 leaves a 35281 proxy
     * exactly as found; the HTTP API port is never released
     * by this step. */
    const block = (Array.isArray(d.knownSocksPorts) ? d.knownSocksPorts.map(Number) : [])
      .filter((p) => p !== EMBER_HTTP_API_PORT);
    const claim = emberSystemProxyClaim(proxy, block, notePort);
    if (!claim.ours) {
      this._log('ember-host: converge system-proxy: a system proxy is enabled (' +
        String(proxy.server || '(no server)') + ') but it is not ours in the full ' +
        'Ember shape (' + claim.why + ') — left exactly as found');
      return;
    }
    const port = claim.port;
    if (d.isListening) {
      if (await d.isListening(port)) return;   // still served: not stranded
    } else {
      /* L-18 (2057): the liveness test this step's contract
       * wants cannot run — the release proceeds as before, but
       * NEVER silently: the absent seam is named in the log. */
      this._log('ember-host: converge system-proxy: isListening seam ABSENT — ' +
        'releasing our stranded proxy (' + proxy.server +
        ') WITHOUT the liveness test (no seam exists to prove the port serves nobody)');
    }
    const entry = this.journal.record('system-proxy', 'release-stranded-proxy',
      { enabled: proxy.enabled, server: proxy.server, port,
        override: proxy.override, script: proxy.script || '' });
    if (!entry) {
      /* M-10 (2057): no durable journal record — the change
       * must NOT be made (journal-before-change). */
      rec.error = 'journal record failed — stranded proxy NOT released';
      this._log('ember-host: converge system-proxy: journal record FAILED — ' +
        'our stranded proxy (' + proxy.server +
        ') was NOT released (journal-before-change does not hold)');
      return;
    }
    /* FIX ROUND 2 (B-5): the release seam is HONEST — a
     * rejected release (or one returned as an Error) leaves
     * the journal entry PENDING (the step-7 pattern) and the
     * step reports the failure; it never settles 'applied'
     * over a proxy that is still set. REPAIR 2093: a helper
     * result still reporting ours:true is likewise a failed
     * restore, never an applied release. */
    let relErr = null;
    try {
      const r = await d.releaseSystemProxy(proxy.server);
      if (r instanceof Error) relErr = r;
      else if (r && typeof r === 'object' && r.ours === true) {
        relErr = new Error('the system proxy still reports as Ember\'s after restore');
      }
    } catch (e) { relErr = e; }
    if (relErr) {
      this.journal.settle(entry, 'pending');
      rec.error = String((relErr && relErr.message) || relErr);
      this._log('ember-host: converge system-proxy: release of our stranded proxy (' +
        proxy.server + ') FAILED: ' + rec.error +
        ' — journal entry left pending, proxy unchanged');
      return;
    }
    this.journal.settle(entry, 'applied');
    rec.changed++;
    this._log('ember-host: converge system-proxy: released our stranded proxy (' +
      proxy.server + ') and restored the pre-Ember setting — nothing serves that port');
  }

  /* Step 3 — surviving engine children. NORMATIVE orphan
   * behaviour: enable SeDebugPrivilege on our own token
   * FIRST, only then attempt the kill; name every survivor by
   * image + PID whether or not the kill succeeds; a child
   * that still cannot be killed is occupied evidence — its
   * ports/state are never treated as free or adoptable. */
  async _stepOrphans(rec, summary) {
    const d = this.deps;
    if (!d.listProcesses || !d.killProcess) { this._skip(rec, 'no process seam (listProcesses/killProcess) is wired in this build (skip-and-log)'); return; }
    const images = await d.listProcesses();
    const list = images instanceof Map
      ? [...images.entries()].map(([pid, image]) => ({ pid, image }))
      : (images || []);
    /* H8: kill ONLY exact engine image paths under the
     * install root — never by basename (a foreign xray.exe
     * is not ours), and never lanternd (the adopted daemon
     * is step 8's, left running). No paths wired = kill
     * nothing (fail closed). */
    const { canonical } = require('./core-paths');
    const wantedPaths = new Set((d.enginePaths || []).map((s) => canonical(String(s))));
    const owned = d.ownedPids ? await d.ownedPids() : new Set();
    const survivors = list.filter((p) => {
      if (!p || p.pid === process.pid || (owned && owned.has(p.pid))) return false;
      return wantedPaths.has(canonical(String(p.image || '')));
    });
    if (!survivors.length) return;
    for (const s of survivors) {
      this._log('ember-host: converge orphans: surviving engine child ' + s.image +
        ' pid ' + s.pid + ' from a previous run');
    }
    let priv = false;
    if (d.enableDebugPrivilege) {
      try { priv = !!(await d.enableDebugPrivilege()); } catch { priv = false; }
    }
    this._log('ember-host: converge orphans: SeDebugPrivilege ' + (priv ? 'enabled' : 'NOT enabled') +
      ' on this token before the kill attempts');
    for (const s of survivors) {
      let killed = false;
      try { killed = !!(await d.killProcess(s.pid, s.image)); } catch { killed = false; }
      if (killed) {
        rec.changed++;
        this._log('ember-host: converge orphans: killed ' + s.image + ' pid ' + s.pid);
      } else {
        rec.occupied = true;
        summary.occupied.push({ image: s.image, pid: s.pid });
        this._log('ember-host: converge orphans: ' + s.image + ' pid ' + s.pid +
          ' could NOT be killed — treated as occupied evidence, never adopted');
      }
    }
  }

  /* Step 4 — stranded TUN sessions / orphan capture state. */
  async _stepTunResidue(rec) {
    const d = this.deps;
    if (!d.tunResidue || !d.clearTunResidue) { this._skip(rec, 'no stranded-TUN observation seam exists in this build (skip-and-log)'); return; }
    for (const item of (await d.tunResidue()) || []) {
      const entry = this.journal.record('tun-residue', 'clear-stranded-tun', item);
      if (!entry) {
        /* M-10 (2057): no durable journal record — skip the change. */
        this._log('ember-host: converge tun-residue: journal record FAILED — stranded TUN session ' +
          (item.id || item.detail || '') + ' was NOT cleared (journal-before-change does not hold)');
        continue;
      }
      await d.clearTunResidue(item);
      this.journal.settle(entry, 'applied');
      rec.changed++;
      this._log('ember-host: converge tun-residue: cleared stranded TUN session ' +
        (item.id || item.detail || ''));
    }
  }

  /* Step 5 — AWG/OpenVPN residue (never a live vendor tunnel
   * with its conf intact — that is DEV-10 survival). */
  async _stepEngineResidue(rec) {
    const d = this.deps;
    let any = false;
    if (d.awgResidue && d.clearAwgResidue) {
      any = true;
      for (const item of (await d.awgResidue()) || []) {
        const entry = this.journal.record('engine-residue', 'clear-awg-residue', item);
        if (!entry) {
          /* M-10 (2057): no durable journal record — skip the change. */
          this._log('ember-host: converge engine-residue: journal record FAILED — AWG residue ' +
            (item.id || item.detail || '') + ' was NOT cleared (journal-before-change does not hold)');
          continue;
        }
        await d.clearAwgResidue(item);
        this.journal.settle(entry, 'applied');
        rec.changed++;
        this._log('ember-host: converge engine-residue: cleared AWG residue ' + (item.id || item.detail || ''));
      }
    }
    if (d.ovpnAdapterResidue && d.clearOvpnAdapterResidue) {
      any = true;
      for (const item of (await d.ovpnAdapterResidue()) || []) {
        const entry = this.journal.record('engine-residue', 'clear-ovpn-adapter-residue', item);
        if (!entry) {
          /* M-10 (2057): no durable journal record — skip the change. */
          this._log('ember-host: converge engine-residue: journal record FAILED — OpenVPN adapter residue ' +
            (item.id || item.detail || '') + ' was NOT cleared (journal-before-change does not hold)');
          continue;
        }
        await d.clearOvpnAdapterResidue(item);
        this.journal.settle(entry, 'applied');
        rec.changed++;
        this._log('ember-host: converge engine-residue: cleared OpenVPN adapter residue ' +
          (item.id || item.detail || ''));
      }
    }
    if (!any) this._skip(rec, 'no AWG/OpenVPN residue enumeration seam exists in this build (skip-and-log)');
  }

  /* Step 8 — Lantern residue: naming only. A live daemon is
   * adopted per the ensure-spawn discipline (left running;
   * lantern-manager's start reuses it); a dead one leaves the
   * data dir exactly as found (R-24 never-delete) and the
   * divergence is logged. This step NEVER touches the Lantern
   * data dir. */
  async _stepLantern(rec, summary) {
    const d = this.deps;
    if (!d.lanternState) { this._skip(rec, 'no Lantern state seam is wired in this build (skip-and-log)'); return; }
    const st = await d.lanternState();
    if (st && st.running) {
      summary.adoptedLantern = true;
      this._log('ember-host: converge lantern: lanternd is already running (pid ' + st.pid +
        ') — adopted per the ensure-spawn discipline, left running for lantern-manager');
    } else {
      this._log('ember-host: converge lantern: no live lanternd — its data dir is left untouched ' +
        '(R-24 never-delete); any routes/DNS divergence inside the daemon is its own black box (U-4)');
    }
  }
}

/* Ember's known local SOCKS endpoints — the fixed port block
 * (study §2.7): fronts + second block + UR CLI. A WinINET proxy
 * pointing at 127.0.0.1:<one of these> is Ember's own stranded
 * shape; anything else is foreign.
 * BUILD 2059 Phase 2: 35281 joins the block as the HTTP API
 * server's preferred port (main-process loopback, 127.0.0.1
 * only; MLM's proven preferred port; EADDRINUSE → port-0
 * fallback; actual port in the port file) — it is NOT a SOCKS
 * endpoint, but it lives in this one fixed-port inventory so
 * the block stays the single place a port's ownership is
 * recorded. M4: it stays in THIS inventory (the port-block
 * entry is untouched), but converge step 2's SOCKS-ownership
 * test filters it out below — 35281 is MLM's proven port
 * too, shared with MLM's own loopback server, so a system
 * proxy aimed at it is never released as "ours" on the
 * SOCKS evidence alone (see _stepSystemProxy). No other
 * allocation moves. */
const EMBER_HTTP_API_PORT = 35281;
const EMBER_KNOWN_SOCKS_PORTS = [10808, 10809, 10810, 10811, 11811, 10812,
  20810, 20862, 20864, 20890, 20891, EMBER_HTTP_API_PORT];

/* The loopback hosts of the Ember shape (fix round 2, B-5
 * residue): a block port on any other host — a corporate
 * hostname, a LAN IP — is a FOREIGN proxy. */
const LOOPBACK_HOSTS = new Set(['127.0.0.1', 'localhost', '::1']);

/* Ember's exact ProxyOverride bypass list — byte-identical
 * to systemProxyBypass in core/internal/desktop/
 * sysproxy_windows.go (the Go helper writes it on every set
 * and its isOurs claim requires it; the installer claim
 * requires the same). The stub suite pins this string
 * against the Go source so the two cannot drift. */
const EMBER_SYSTEM_PROXY_BYPASS = 'localhost;127.*;10.*;172.16.*;172.17.*;172.18.*;172.19.*;172.20.*;172.21.*;172.22.*;172.23.*;172.24.*;172.25.*;172.26.*;172.27.*;172.28.*;172.29.*;172.30.*;172.31.*;192.168.*;<local>';

/* emberSystemProxyClaim(proxy, block, notePort) →
 * { ours:true, port } | { ours:false, why }. The full-shape
 * claim of step 2 (see _stepSystemProxy): the JS mirror of
 * the Go helper's isOurs, narrowed to Ember's known ports.
 * `why` names the failed leg for the log; it never carries
 * the PAC/bypass values themselves. */
function emberSystemProxyClaim(proxy, block, notePort) {
  if (!proxy || !proxy.enabled) return { ours: false, why: 'not enabled' };
  const m = /^(?:socks=)?127\.0\.0\.1:(\d{1,5})$/.exec(String(proxy.server || ''));
  if (!m) return { ours: false, why: 'server is not the [socks=]127.0.0.1:<port> form Ember writes' };
  const port = Number(m[1]);
  if (!Number.isInteger(port) || port <= 0 || port > 65535 ||
      !((notePort != null && Number(notePort) === port) || (block || []).includes(port))) {
    return { ours: false, why: 'port ' + port + ' is not an Ember SOCKS port' };
  }
  if (proxy.override !== EMBER_SYSTEM_PROXY_BYPASS) {
    return { ours: false, why: 'ProxyOverride is not Ember\'s exact bypass list' };
  }
  if (proxy.script != null && String(proxy.script) !== '') {
    return { ours: false, why: 'a PAC setup script (AutoConfigURL) is set, which Ember removes while its setting is in place' };
  }
  if (!('script' in proxy)) {
    return { ours: false, why: 'the seam did not report AutoConfigURL — ownership unprovable' };
  }
  return { ours: true, port };
}

/* parseProxyEndpoints(server) → [{host, port}] | null.
 * Parses a WinINET ProxyServer value PER ENTRY: a plain
 * "host:port", a scheme-prefixed "http://host:port" /
 * "socks=host:port", or a per-protocol list
 * "http=h:1;https=h:2". IPv6 hosts may be bracketed
 * ("[::1]:10811") or bare. Returns null when ANY entry does
 * not parse — the caller fails closed. */
function parseProxyEndpoints(server) {
  if (typeof server !== 'string' || !server.trim()) return null;
  const out = [];
  for (const rawEntry of server.split(';')) {
    let entry = rawEntry.trim();
    if (!entry) continue;
    const eq = entry.indexOf('=');
    if (eq > 0 && !entry.slice(0, eq).includes(':')) entry = entry.slice(eq + 1).trim();
    entry = entry.replace(/^[a-z][a-z0-9+.-]*:\/\//i, '');
    let host = null, port = null;
    if (entry.startsWith('[')) {
      const close = entry.indexOf(']');
      if (close < 0 || entry[close + 1] !== ':') return null;
      host = entry.slice(1, close);
      port = Number(entry.slice(close + 2));
    } else {
      const first = entry.indexOf(':');
      const last = entry.lastIndexOf(':');
      if (last < 0) return null;
      /* bare IPv6: more than one colon — the port follows the LAST one */
      host = entry.slice(0, last);
      port = Number(entry.slice(last + 1));
      if (first !== last && !/^[0-9a-f:]+$/i.test(host)) return null;
    }
    host = String(host || '').trim().toLowerCase();
    if (!host || !Number.isInteger(port) || port <= 0 || port > 65535) return null;
    out.push({ host, port });
  }
  return out.length ? out : null;
}

module.exports = { Converge, Journal, JOURNAL_FILE, defaultStateDir,
  EMBER_KNOWN_SOCKS_PORTS, EMBER_HTTP_API_PORT, LOOPBACK_HOSTS, parseProxyEndpoints,
  EMBER_SYSTEM_PROXY_BYPASS, emberSystemProxyClaim };
