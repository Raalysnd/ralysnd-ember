'use strict';
/* BUILD 2050 (R-05…R-11) — proc-manager: the host's single spawn
 * owner, a faithful port of the Go service's process manager
 * (core/cmd/ember-service/manager.go + exec_launcher.go). It
 * owns every child process the host starts on an engine's
 * behalf, with line-streamed output, exit records and plain
 * state. It knows nothing about any engine's semantics; a child
 * is a name, an executable from core-paths (R-03), and arguments
 * the manager's caller chose.
 *
 * Semantics carried verbatim (the constants are contractual):
 *   - spawn: env = host env MERGED OVER with spec env (spec
 *     wins), windowsHide, optional stdin pipe (R-05);
 *   - output scanned line by line, 8 KiB line cap, overlong
 *     lines truncated with '…' (exec_launcher.go maxLine);
 *   - name-claim: a duplicate start for a proc name is refused,
 *     never a second orphan — the claim is taken before the
 *     launch and held across it (R-06);
 *   - ensureSpawnDirs before every launch: workDir + every
 *     --data-path/--log-path value, BOTH the `--flag v` and the
 *     `--flag=v` forms (R-07; Lantern paths excepted — R-24's
 *     prepare/repair owns them and runs instead);
 *   - same-image reap before launch, sparing owned PIDs (R-08);
 *   - every child assigned to the kill-on-host-death job (R-09,
 *     job-object.js); assignment failure logged loudly, not fatal;
 *   - supervision: lifecycle log discipline — TUN procs log
 *     every line, other procs log stderr only, mozilla logs
 *     both streams (the 2044 rule) — LastErrorLine recorded
 *     (stderr lines and lines beginning with ERROR), line hooks
 *     panic-guarded, proc.output / proc.exit events (R-10);
 *   - stop: close stdin → 1.5 s grace → kill → 2 s wait;
 *     PID-guarded stopPID; serial stopAll (R-11).
 * BUILD 2056 (WS-E2, E2a): the exit record also carries WHY
 * the child ended — cause 'exit' | 'host-stop' | 'signal' —
 * because exitCode -1 alone collapsed a clean host stop and a
 * signal death into one bare number (see the close handler). */
const fs = require('fs');
const path = require('path'); // BUILD 2069: engine-folder cwd
const { spawn } = require('child_process');
const { spawnGuard } = require('./manager-boundary');
const { canonical } = require('./core-paths');
const { scrubChildLineForDisk, isAccessLogLine } = require('./host-log');

const MAX_LINE = 8192;            // exec_launcher.go maxLine
const SCAN_MAX = MAX_LINE + 1024; // the Go scanner's buffer cap
const STOP_GRACE_MS = 1500;       // manager.go stopRec grace
const STOP_KILL_WAIT_MS = 2000;   // manager.go stopRec kill wait
const NAME_RE = /^[a-z0-9][a-z0-9-]{0,39}$/;   // manager.go nameRe

/* ensureSpawnDirs(spec, opts) — the dir set a spawn depends on:
 * the child's working directory plus every --data-path /
 * --log-path argument value, in both flag forms. Returns the
 * list of directories (created when opts.create !== false).
 * opts.skipDir(dir) → true removes a dir from the set (the
 * Lantern R-07 exception is wired through it by the host). */
function spawnDirs(spec, opts) {
  opts = opts || {};
  const dirs = [];
  const push = (d) => { if (d && !dirs.includes(d)) dirs.push(d); };
  if (spec.workDir) push(spec.workDir);
  const args = spec.args || [];
  for (let i = 0; i < args.length; i++) {
    const a = String(args[i]);
    if ((a === '--data-path' || a === '--log-path') && i + 1 < args.length && args[i + 1]) {
      push(String(args[i + 1]));
    }
    if (a.startsWith('--data-path=') || a.startsWith('--log-path=')) {
      const v = a.slice(a.indexOf('=') + 1);
      if (v) push(v);
    }
  }
  return opts.skipDir ? dirs.filter((d) => !opts.skipDir(d)) : dirs;
}
function ensureSpawnDirs(spec, opts) {
  for (const d of spawnDirs(spec, opts)) {
    try { fs.mkdirSync(d, { recursive: true }); }
    catch (e) { throw new Error('create spawn directory ' + d + ': ' + String((e && e.message) || e)); }
  }
}

/* Line scanner with the Go bufio.Scanner shape: lines split on
 * \n (a trailing \r is dropped, as ScanLines does), a line
 * longer than MAX_LINE is truncated to MAX_LINE + '…'; a single
 * line beyond SCAN_MAX ends that stream's scanning (the Go
 * scanner's ErrTooLong behaviour). */
function scanStream(stream, onLine) {
  if (!stream) return;
  let buf = Buffer.alloc(0);
  let dead = false;
  stream.on('data', (chunk) => {
    if (dead) return;
    buf = Buffer.concat([buf, chunk]);
    for (;;) {
      const i = buf.indexOf(0x0a);
      if (i < 0) {
        if (buf.length > SCAN_MAX) { dead = true; buf = Buffer.alloc(0); }
        return;
      }
      let line = buf.subarray(0, i);
      buf = buf.subarray(i + 1);
      if (line.length && line[line.length - 1] === 0x0d) line = line.subarray(0, line.length - 1);
      emitLine(line, onLine);
    }
  });
  stream.on('end', () => {
    if (dead || !buf.length) return;
    let line = buf;
    buf = Buffer.alloc(0);
    if (line.length && line[line.length - 1] === 0x0d) line = line.subarray(0, line.length - 1);
    emitLine(line, onLine);
  });
}
function emitLine(lineBuf, onLine) {
  // Go: line[:maxLine] + "…" — a BYTE truncation.
  if (lineBuf.length > MAX_LINE) {
    onLine(lineBuf.subarray(0, MAX_LINE).toString('utf8') + '…');
  } else {
    onLine(lineBuf.toString('utf8'));
  }
}

function isTunProc(name) { return String(name).startsWith('tun-'); }

class ProcManager {
  /* deps: { corePaths, log, emit, job, reaper, boundary,
   *         spawnImpl, now, skipSpawnDir } — all injectable;
   * log: {log(line)}; emit(ev): the R-33 event sink with
   * payloads {v:1, event, data} (the pipe framing minus the pipe). */
  constructor(deps) {
    deps = deps || {};
    this.corePaths = deps.corePaths || null;
    this.log = deps.log || { log: () => {} };
    this.emit = deps.emit || (() => {});
    this.job = deps.job || null;
    this.reaper = deps.reaper || null;
    this.boundary = deps.boundary || null;
    this.spawnImpl = deps.spawnImpl || spawn;
    this.now = deps.now || Date.now;
    this.skipSpawnDir = deps.skipSpawnDir || null;
    /* BUILD 2064 (L-1): geo user-asset env for xray spawns
     * (host/geo-assets.js xrayEnv — the one place
     * XRAY_LOCATION_ASSET is set/stripped). */
    this.geoAssets = deps.geoAssets || null;
    this.configDir = deps.configDir || null; // H6: config-file arg confinement
    /* REPAIR 2091 (Medium 2): exact data-dir confinement for
     * mozillaCore/lanternd argv (wired by main.js; see
     * _validateSpec). */
    this.appDataDir = deps.appDataDir || null;
    this.lanternDataDir = deps.lanternDataDir || null;
    this._lineWindows = new Map(); // REPAIR 2091: per-proc log-flood windows
    this.procs = new Map();      // name → record
    this.starting = new Set();   // names with a start in flight (R-06)
    this.hooks = [];
  }
  _log(line) { try { this.log.log(line); } catch {} }
  addLineHook(h) { this.hooks.push(h); }

  /* Resolve a spec's exe to a core-paths key + absolute path.
   * Accepts a table KEY ('xray') or — at the 2049 transport
   * edge — the exact resolved path of a table entry. Anything
   * else is refused with the Go checkExe messages. */
  _resolveExe(spec) {
    if (!this.corePaths) throw new Error('proc-manager: no core-paths configured');
    const raw = String(spec.exe || '');
    if (this.corePaths.keys().includes(raw)) {   // key form: a bare key names a table entry
      return { key: raw, exePath: this.corePaths.path(raw) };
    }
    const key = this.corePaths.keyForExePath(raw);
    if (key) return { key, exePath: this.corePaths.path(key) };
    const base = raw.replace(/\\/g, '/').split('/').pop().toLowerCase();
    const known = this.corePaths.keys().some((k) => this.corePaths.exeName(k).toLowerCase() === base);
    if (!known) throw new Error(base + ' is not an Ember engine executable');
    throw new Error('executable is outside every registered app folder');
  }

  /* H6: per-engine argument/env/workDir allowlist. The host is
   * elevated; a renderer-supplied argv must never become an
   * arbitrary elevated engine invocation. Only the exact
   * shapes the app itself builds are accepted; config files
   * must live in the host-written engine-configs dir; env is
   * empty except lanternd's own marker; workDir must be the
   * engine's own folder. */
  _validateSpec(spec, args, resolved) {
    const key = resolved.key;
    const bad = (why) => { throw new Error('proc.start refused for ' + key + ': ' + why); };
    if (spec.env && typeof spec.env === 'object') {
      for (const [k, v] of Object.entries(spec.env)) {
        if (!(key === 'lanternd' && k === '_LANTERND_CHILD' && String(v) === '1')) {
          bad('env key ' + JSON.stringify(k) + ' is not allowed');
        }
      }
    } else if (spec.env !== undefined) bad('env must be an object');
    if (spec.workDir !== undefined && spec.workDir !== null && spec.workDir !== '') {
      const want = canonical(path.dirname(resolved.exePath));
      if (canonical(String(spec.workDir)) !== want) bad('workDir must be the engine folder');
    }
    const eq = (arr) => args.length === arr.length && arr.every((v, i) => args[i] === v);
    const configFileOk = (f) => {
      if (typeof f !== 'string' || !f) return false;
      const dir = typeof this.configDir === 'function' ? this.configDir() : this.configDir;
      if (!dir) return false;
      const cf = canonical(f);
      const cd = canonical(String(dir));
      return cf.startsWith(cd + '/') && !cf.slice(cd.length + 1).includes('/');
    };
    switch (key) {
      case 'xray':
        if (eq(['run', '-config', 'stdin:']) || eq(['run', '-test', '-config', 'stdin:']) ||
            eq(['version']) || eq([])) return;
        if (args.length === 3 && args[0] === 'run' && (args[1] === '-c' || args[1] === '-config') &&
            configFileOk(args[2])) return;
        return bad('arguments are not an allowed xray shape');
      case 'singbox':
        if (args.length === 3 && args[0] === 'run' && args[1] === '-c' && configFileOk(args[2])) return;
        return bad('arguments are not an allowed sing-box shape');
      case 'ciadpi': {
        if (!(args.length >= 4 && args[0] === '-i' && args[1] === '127.0.0.1' &&
              args[2] === '-p' && /^\d{1,5}$/.test(args[3]))) {
          return bad('arguments are not an allowed ciadpi shape');
        }
        const flags = new Set(['--split', '--tlsrec', '--fake', '--fake-sni', '--ttl',
          '--disorder', '--oob', '--disoob']);
        for (let i = 4; i < args.length; i++) {
          if (args[i].startsWith('-') && !/^\d+$/.test(args[i].slice(1)) && !flags.has(args[i])) {
            return bad('ciadpi flag ' + JSON.stringify(args[i]) + ' is not allowed');
          }
          if (!/^[A-Za-z0-9.+\-]{1,64}$/.test(args[i])) return bad('ciadpi argument shape refused');
        }
        return;
      }
      case 'lanternd': {
        if (!(args.length === 5 && args[0] === 'run' && args[1] === '--data-path' &&
              args[3] === '--log-path')) return bad('arguments are not an allowed lanternd shape');
        const data = canonical(args[2]);
        /* REPAIR 2091 (Medium 2): the data path must be EXACTLY
         * the bundled Lantern data dir main wires
         * (%ProgramData%\Lantern) — the old endsWith('/lantern')
         * accepted any attacker-planted <dir>/lantern through a
         * direct POST /api/proc/start. The legacy shape survives
         * only when no exact dir is wired (stub harnesses that
         * construct ProcManager directly); the shipped host
         * always wires it. */
        const exact = typeof this.lanternDataDir === 'function'
          ? this.lanternDataDir() : this.lanternDataDir;
        if (exact) {
          if (data !== canonical(String(exact))) {
            return bad('lanternd data path must be exactly the bundled Lantern data dir');
          }
        } else if (!data.endsWith('/lantern')) {
          return bad('lanternd data path must be the Lantern data dir');
        }
        if (canonical(args[4]) !== data + '/logs') return bad('lanternd log path must be <data>/logs');
        return;
      }
      case 'tunBridge': {
        if (!(args.length >= 2 && args[0] === '-proxy' && /^127\.0\.0\.1:\d{1,5}$/.test(args[1]))) {
          return bad('arguments are not an allowed tun-bridge shape');
        }
        for (let i = 2; i < args.length; i++) {
          const a = args[i];
          if (a === '-only') continue;
          if (a === '-mtu' && /^\d{3,4}$/.test(args[i + 1] || '')) { i++; continue; }
          if (a === '-skip' && /^[A-Za-z0-9 ._+\-()]+\.exe$/i.test(args[i + 1] || '')) { i++; continue; }
          if (a === '-trust' && this.corePaths &&
              this.corePaths.keyForExePath(args[i + 1] || '')) { i++; continue; }
          return bad('tun-bridge argument ' + JSON.stringify(a) + ' is not allowed');
        }
        return;
      }
      case 'mozillaCore': {
        if (!(args.length === 3 && args[0] === '-app' && args[1] === '-data-dir' &&
            typeof args[2] === 'string' && args[2].length > 0)) {
          return bad('arguments are not an allowed Mozilla core shape');
        }
        /* REPAIR 2091 (Medium 2): -data-dir must be the app's
         * own data dir or under it — any other directory would
         * let a direct proc/start aim the elevated core at an
         * attacker-chosen config/token store. Fail closed when
         * no app data dir is wired. */
        const root = typeof this.appDataDir === 'function'
          ? this.appDataDir() : this.appDataDir;
        if (!root) return bad('mozillaCore data dir confinement is not wired');
        const data = canonical(args[2]);
        const base = canonical(String(root));
        if (data !== base && !data.startsWith(base + '/')) {
          return bad('mozillaCore -data-dir must be under the app data dir');
        }
        return;
      }
      default:
        return bad('no argument allowlist for this engine');
    }
  }

  /* start(spec) → procState. Every start — accepted or refused —
   * leaves a lifecycle record (the 2044 rule). The name claim
   * is taken synchronously, before the first await, and held
   * across the launch (review W4's race, R-06). */
  async start(spec) {
    spec = spec || {};
    const args = Array.isArray(spec.args) ? spec.args.map(String) : [];
    /* BUILD 2055 (WS4, P-2/W-H2): argument VALUES never enter
     * the log — engine args can carry tokens, and service.log
     * outlives the session. The record keeps name/exe/stdin and
     * the argument COUNT (argc) for diagnosability. */
    this._log('ember-service: proc.start name=' + spec.name + ' exe=' + spec.exe +
      ' argc=' + args.length + ' stdin=' + !!spec.stdin);
    if (!NAME_RE.test(String(spec.name || ''))) {
      this._log('ember-service: proc.start name=' + spec.name + ' REFUSED: bad process name');
      throw new Error('bad process name ' + JSON.stringify(String(spec.name || '')));
    }
    /* BUILD 2059 Phase 2 (T18 lock A1): stdin is a BOOLEAN —
     * the 2041 defect was a string stdin (config text sent as
     * the stdin value). A non-boolean stdin is refused here,
     * at the manager, so every transport (HTTP, test-control)
     * gets the same refusal instead of a truthy string
     * silently becoming a stdin pipe. */
    if (spec.stdin !== undefined && typeof spec.stdin !== 'boolean') {
      this._log('ember-service: proc.start name=' + spec.name + ' REFUSED: stdin must be a boolean');
      throw new Error('stdin must be a boolean, got ' + typeof spec.stdin);
    }
    let resolved;
    try {
      resolved = this._resolveExe(spec);
      this._validateSpec(spec, args, resolved);
    } catch (e) {
      this._log('ember-service: proc.start name=' + spec.name + ' REFUSED: ' + String((e && e.message) || e));
      throw e;
    }
    const name = String(spec.name);
    const existing = this.procs.get(name);
    if (existing && existing.state.running) {
      this._log('ember-service: proc.start name=' + name + ' REFUSED: already running (pid ' + existing.state.pid + ')');
      throw new Error(name + ' is already running');
    }
    if (this.starting.has(name)) {
      this._log('ember-service: proc.start name=' + name + ' REFUSED: start already in progress');
      throw new Error('start already in progress for ' + name);
    }
    this.starting.add(name);
    try {
      return await this._startClaimed(spec, name, args, resolved);
    } finally {
      this.starting.delete(name);
    }
  }

  async _startClaimed(spec, name, args, resolved) {
    // Same-image reap (R-08): strangers of this image that this
    // host does not own must not hold the engine's ports or
    // identity. Owned children are never touched.
    if (this.reaper) {
      const owned = new Set();
      for (const rec of this.procs.values()) {
        if (rec.state.running && rec.state.pid > 0) owned.add(rec.state.pid);
      }
      try { this.reaper.reapExePath(resolved.exePath, owned); } catch (e) {
        /* BUILD 2058 (L-5): log like the other start-path failures — a swallowed reap failure hid stale-engine evidence. */
        this._log('ember-service: proc.start name=' + name + ' reap FAILED: ' + String((e && e.message) || e));
      }
    }
    // ensureSpawnDirs (R-07) — a directory that cannot be
    // created fails the start honestly, here.
    try {
      ensureSpawnDirs({ workDir: spec.workDir, args },
        this.skipSpawnDir ? { skipDir: this.skipSpawnDir } : undefined);
    } catch (e) {
      this._log('ember-service: proc.start name=' + name + ' FAILED: ' + String((e && e.message) || e));
      throw new Error('start ' + name + ': ' + String((e && e.message) || e));
    }
    // Launch (R-05): env merged OVER the host env; stdin pipe
    // only when asked; the job backend may wrap the spawn
    // (Linux pdeathsig) — on Windows the wrap is identity and
    // assignment happens after spawn.
    let env = Object.assign({}, process.env, spec.env || {});
    /* BUILD 2064 (L-1): EVERY xray spawn through proc-manager
     * (connect ProcEngine, app speed/DNS scratch, renderer
     * throwaway ping/validate) reads the same validated geo
     * asset dir; bundled = the variable stripped, so neither a
     * renderer-supplied nor an inherited value can redirect
     * the core. Other engines' env is untouched. */
    if (resolved.key === 'xray' && this.geoAssets && typeof this.geoAssets.xrayEnv === 'function') {
      env = this.geoAssets.xrayEnv(env);
    }
    const wrapped = this.job ? this.job.wrapSpawn(resolved.exePath, args)
      : { exe: resolved.exePath, args };
    let child;
    try {
      child = this.spawnImpl(wrapped.exe, wrapped.args, {
        /* BUILD 2069 packaged-layout: cwd is the engine folder,
         * never the inherited Electron cwd (shortcut/autostart/
         * System32 on the owner's PC vs the spaceless CI root).
         * xray finds geoip/geosite beside itself/in cwd; sing-box
         * and lanternd resolve bundled DLLs the same way. */
        cwd: spec.workDir || path.dirname(resolved.exePath),
        env,
        windowsHide: true,
        stdio: [spec.stdin ? 'pipe' : 'ignore', 'pipe', 'pipe'],
      });
    } catch (e) {
      this._log('ember-service: proc.start name=' + name + ' FAILED: ' + String((e && e.message) || e));
      throw new Error('start ' + name + ': ' + String((e && e.message) || e));
    }
    spawnGuard(child, this.log, name);   // R-01 layer 1
    if (child.stdin && typeof child.stdin.on === 'function') {
      child.stdin.on('error', (e) => {
        this._log('ember-service: ' + name + ' stdin error: ' + String((e && e.message) || e));
      });
    }
    if (!child || typeof child.pid !== 'number') {
      // spawn() reports a missing binary asynchronously via the
      // 'error' event (guarded above); with no PID there is no
      // child to supervise — fail the start honestly.
      const err = new Error('spawn produced no process');
      this._log('ember-service: proc.start name=' + name + ' FAILED: ' + err.message);
      throw new Error('start ' + name + ': ' + err.message);
    }
    if (this.job) {
      const jerr = this.job.assign(child);
      if (jerr) {
        this._log('ember-service: job assignment for ' + name + ' (pid ' + child.pid + ') FAILED: ' +
          String((jerr && jerr.message) || jerr));
      }
    }
    const rec = {
      state: { name, running: true, pid: child.pid, exitCode: -1, exited: false, startedAtMs: this.now(),
        /* BUILD 2056 (WS-E2, E2a): WHY the child ended, set by
         * the close handler — 'exit' | 'host-stop' | 'signal';
         * null while it runs. */
        cause: null },
      child, stdin: !!spec.stdin, exe: resolved.exePath, args,
      /* BUILD 2056 (WS-E2, E2a): set by the stop paths BEFORE
       * they touch the child, so the close handler can tell a
       * deliberate host stop from a death. */
      hostStopped: false,
      done: null, _resolveDone: null,
    };
    rec.done = new Promise((r) => { rec._resolveDone = r; });
    this.procs.set(name, rec);
    this._log('ember-service: proc.started name=' + name + ' pid=' + child.pid + ' exe=' + resolved.exePath);
    this._pump(rec);
    return Object.assign({}, rec.state);
  }

  /* The supervision pump: lines in via handleLine; the exit is
   * recorded when the child closes (stdio drained), exactly as
   * the Go pump records it after the line channel closes and
   * Wait returns. */
  _pump(rec) {
    const onLine = (stream) => (line) => {
      if (this.boundary) this.boundary.run('proc-manager', 'handleLine', () => this.handleLine(rec, stream, line));
      else this.handleLine(rec, stream, line);
    };
    scanStream(rec.child.stdout, onLine('stdout'));
    scanStream(rec.child.stderr, onLine('stderr'));
    let spawnError = null;
    rec.child.on('error', (e) => { spawnError = e; });
    rec.child.on('close', (code, signal) => {
      const st = rec.state;
      st.running = false;
      st.exited = true;
      st.exitCode = (typeof code === 'number') ? code : -1;
      /* BUILD 2056 (WS-E2, E2a): the exit CAUSE, recorded apart
       * from the code. exitCode -1 is only the sentinel for "no
       * numeric status", and on Windows the host's own stop
       * (stdin close → grace → child.kill/TerminateProcess via
       * libuv) closes with code=null + a term signal — so before
       * this build a polite numeric exit, a host stop, a host
       * kill after grace and an external signal death ALL logged
       * the same bare "-1", and the renderer painted clean stops
       * 'Failed'. The cause separates them: 'host-stop' whenever
       * a stop path marked this record (whatever code the close
       * then reports), else 'exit' for a numeric code, else
       * 'signal'. exitCode keeps its numeric-or-(-1) meaning for
       * every existing consumer — this field is additive. */
      st.cause = rec.hostStopped ? 'host-stop'
        : (typeof code === 'number' ? 'exit' : 'signal');
      if (spawnError && !st.lastError) st.lastError = String((spawnError && spawnError.message) || spawnError);
      this._log('ember-service: proc.exit name=' + st.name + ' exe=' + rec.exe + ' code=' + st.exitCode +
        ' cause=' + st.cause + (signal ? ' signal=' + signal : '') +
        ' lastError=' + JSON.stringify(st.lastError || '') + ' lastLine=' + JSON.stringify(st.lastErrorLine || ''));
      rec._resolveDone();
      this._emit({ v: 1, event: 'proc.exit', data: { name: st.name, code: st.exitCode, cause: st.cause, signal: signal || null } });
    });
  }
  _emit(ev) {
    if (this.boundary) this.boundary.run('proc-manager', 'emit', () => this.emit(ev));
    else { try { this.emit(ev); } catch {} }
  }

  /* handleLine is the ONE emit path for a line of child output:
   * the lifecycle log, the LastErrorLine record, the line hooks
   * (panic-guarded) and the proc.output event. */
  handleLine(rec, stream, line) {
    const name = rec.state.name;
    /* H12 (privacy law): child output never lands raw on disk.
     * Access-class lines (destinations) are dropped from the
     * file log entirely; every other child line is scrubbed
     * with the fast disk scrubber before logging. The renderer
     * still receives the live line in memory (Logs page). */
    const diskLine = isAccessLogLine(line) ? null : scrubChildLineForDisk(line);
    /* REPAIR 2091 (Low, lag): non-access lines were disk-logged
     * and WS-emitted without any rate cap — a flooding child
     * could saturate the main thread/disk. Cap log+emit at
     * 200 lines/s per proc with a suppressed-count summary;
     * hooks (TUN line protocol) and lastErrorLine still see
     * every line, so no state input is ever dropped. */
    let floodSuppressed = false;
    if (diskLine !== null) {
      const nowMs = Date.now();
      let w = this._lineWindows.get(name);
      if (!w || nowMs - w.start >= 1000) {
        if (w && w.suppressed > 0) {
          this._log('ember-service: ' + name + ' log flood: ' + w.suppressed +
            ' line(s) suppressed in the last second (rate cap)');
        }
        w = { start: nowMs, sent: 0, suppressed: 0 };
        this._lineWindows.set(name, w);
      }
      if (w.sent >= 200) { w.suppressed++; floodSuppressed = true; }
      else w.sent++;
    }
    if (diskLine !== null && !floodSuppressed) {
      if (isTunProc(name)) {
        this._log('ember-service: ' + name + ' ' + stream + ': ' + diskLine);
      } else if (stream === 'stderr') {
        this._log('ember-service: ' + name + ' stderr: ' + diskLine);
      } else if (name === 'mozilla') {
        this._log('ember-service: ' + name + ' stdout: ' + diskLine);
      }
    }
    /* BUILD 2085 (owner PC: xray died silent, lastError=""):
     * xray writes ALL output incl. "Failed to start: ..." and
     * "[Error] ..." to STDOUT (proven firsthand on v26.12.8,
     * stderr empty on a rejected config). Capture those stdout
     * error lines as lastErrorLine and log them, or every core
     * rejection is undiagnosable again. */
    const stdoutError = stream === 'stdout' &&
      (/^(Failed to start:|panic:|\[Error\])/.test(line) ||
       / \[Error\] /.test(line));
    if (stdoutError && !isTunProc(name) && name !== 'mozilla' && diskLine !== null && !floodSuppressed) {
      this._log('ember-service: ' + name + ' stdout: ' + diskLine);
    }
    if (stream === 'stderr' || line.startsWith('ERROR') || stdoutError) {
      rec.state.lastErrorLine = diskLine === null ? '[access line withheld]' : diskLine;
    }
    for (const h of this.hooks.slice()) {
      if (this.boundary) this.boundary.run('proc-manager', 'lineHook', () => h(name, stream, line));
      else { try { h(name, stream, line); } catch {} }
    }
    /* PERF: access-class lines flood at browsing rates; the
     * renderer keeps a capped sample (20/s) plus a suppressed
     * count — never a WS/DOM storm. Other lines pass whole. */
    if (diskLine === null) {
      const now = Date.now();
      if (!this._accessWindow || now - this._accessWindow.start >= 1000) {
        if (this._accessWindow && this._accessWindow.suppressed > 0) {
          this._emit({ v: 1, event: 'proc.output', data: { name, stream,
            line: '[access lines suppressed: ' + this._accessWindow.suppressed + ']' } });
        }
        this._accessWindow = { start: now, sent: 0, suppressed: 0 };
      }
      if (this._accessWindow.sent >= 20) { this._accessWindow.suppressed++; return; }
      this._accessWindow.sent++;
    }
    if (floodSuppressed) return; // rate cap above: no WS storm either
    this._emit({ v: 1, event: 'proc.output', data: { name, stream, line } });
  }

  state(name) {
    const rec = this.procs.get(String(name));
    return rec ? Object.assign({}, rec.state) : { name: String(name), running: false, exitCode: -1, exited: false };
  }
  states() { return [...this.procs.values()].map((r) => Object.assign({}, r.state)); }

  async write(name, line) {
    /* BUILD 2059 Phase 2 (T18 lock): a proc.write without a
     * string line is refused — the old shape wrote
     * String(undefined) + '\n', i.e. the literal text
     * "undefined" into the engine's stdin. An empty string
     * is a valid (blank) line; anything non-string is not. */
    if (typeof line !== 'string') throw new Error('proc.write needs a string line, got ' + typeof line);
    const rec = this.procs.get(String(name));
    if (!rec || !rec.state.running) throw new Error(String(name) + ' is not running');
    await new Promise((resolve, reject) => {
      if (!rec.child.stdin) return reject(new Error(String(name) + ' was started without stdin'));
      rec.child.stdin.write(String(line) + '\n', (e) => (e ? reject(e) : resolve()));
    });
  }
  async closeStdin(name) {
    const rec = this.procs.get(String(name));
    if (!rec || !rec.state.running) throw new Error(String(name) + ' is not running');
    if (!rec.stdin) throw new Error(String(name) + ' was started without stdin');
    if (rec.child.stdin) rec.child.stdin.end();
  }

  /* stopPID stops the named process ONLY when its record still
   * carries the given pid (H-3): stopped=false means the record
   * was absent or superseded — nothing was stopped, and that is
   * not an error. */
  async stopPID(name, pid) {
    name = String(name);
    const rec = this.procs.get(name);
    if (!rec) return { state: { name, running: false, exitCode: -1, exited: false }, stopped: false };
    if (rec.state.pid !== pid) {
      this._log('ember-service: proc.stopPID name=' + name + ': pid ' + pid +
        ' is not the recorded pid ' + rec.state.pid + ' — not stopping a superseded process');
      return { state: Object.assign({}, rec.state), stopped: false };
    }
    const st = await this._stopRec(name, rec);
    return { state: st, stopped: true };
  }
  async stop(name) {
    name = String(name);
    this._log('ember-service: proc.stop name=' + name);
    const rec = this.procs.get(name);
    if (!rec) {
      this._log('ember-service: proc.stop name=' + name + ': no such process');
      throw new Error(name + ' is not running');
    }
    return this._stopRec(name, rec);
  }
  /* The stop sequence: close stdin first (children like the TUN
   * bridge and lanternd end politely on stdin close), wait the
   * grace, then kill, then a bounded wait. */
  async _stopRec(name, rec) {
    /* BUILD 2056 (WS-E2, E2a): the host is stopping this record
     * (stop and stopPID both land here) — mark it BEFORE stdin
     * closes or any kill runs, so the close handler records the
     * exit as a host stop, not a death. */
    rec.hostStopped = true;
    if (!rec.state.running) {
      this._log('ember-service: proc.stop name=' + name + ': already exited (code ' + rec.state.exitCode + ')');
      return Object.assign({}, rec.state);
    }
    try { if (rec.child.stdin) rec.child.stdin.end(); } catch {}
    const exited = await _waitOrTimeout(rec.done, STOP_GRACE_MS);
    if (!exited) {
      this._log('ember-service: proc.stop name=' + name + ': grace period elapsed, killing');
      try { rec.child.kill(); } catch {}
      await _waitOrTimeout(rec.done, STOP_KILL_WAIT_MS);
    }
    const st = this.state(name);
    this._log('ember-service: proc.stopped name=' + name + ' code=' + st.exitCode);
    return st;
  }
  /* killAllSync — the synchronous settle for the R-01 layer-3
   * last-resort policy (and session-end): no awaits, every
   * running child gets stdin-close + kill immediately. The Job
   * Object remains the hard guarantee behind it. */
  killAllSync() {
    for (const rec of this.procs.values()) {
      if (!rec.state.running) continue;
      /* BUILD 2056 (WS-E2, E2a): a killAllSync kill is a host
       * stop too — mark before the kill, as _stopRec does. */
      rec.hostStopped = true;
      try { if (rec.child.stdin) rec.child.stdin.end(); } catch {}
      try { rec.child.kill(); } catch {}
    }
  }
  /* stopAll ends every running child, SERIALLY (manager.go). */
  async stopAll() {
    const names = [];
    for (const [name, rec] of this.procs) if (rec.state.running) names.push(name);
    for (const name of names) { try { await this.stop(name); } catch {} }
  }
}

function _waitOrTimeout(promise, ms) {
  return new Promise((resolve) => {
    const t = setTimeout(() => resolve(false), ms);
    promise.then(() => { clearTimeout(t); resolve(true); });
  });
}

module.exports = { ProcManager, ensureSpawnDirs, spawnDirs, scanStream,
  MAX_LINE, SCAN_MAX, STOP_GRACE_MS, STOP_KILL_WAIT_MS, NAME_RE };
