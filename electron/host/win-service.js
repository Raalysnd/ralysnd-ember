'use strict';
/* BUILD 2059 Phase 4 (D-02 / D-29) — the Windows service seam:
 * the host's ONLY way to talk to the Service Control Manager
 * for the two Phase 4 jobs that need it:
 *
 *   - D-02: FirefoxVPNTun demand-start — tun-manager starts
 *     the service on demand before a Mozilla TUN session and
 *     stops it again when the session ends (sc.exe start/stop
 *     + poll until the STATE proves it, never the exit code
 *     alone — the wireguard-windows per-tunnel lifecycle
 *     shape: services exist but start on demand).
 *   - D-29: converge steps 4/5 — the read-only enumerator
 *     (list every AmneziaWGTunnel$* service with its STATE)
 *     and the stop-proved delete of a RUNNING vendor tunnel
 *     whose owning app is not running, plus the FirefoxVPNTun
 *     session observer (query the TUN service state).
 *
 * Every machine touch goes through injectable deps
 * ({ run, scExe, log, pollMs, timeouts }) so the stub suite
 * drives faked sc.exe outputs on any platform. run(file, args)
 * resolves { code, stdout, stderr } and never rejects for a
 * non-zero exit (sc query of an absent service exits 1060 —
 * that is data, not an exception) — the uninstall-cleanup
 * module's exact contract, reused here. The service-name
 * parsers are imported from uninstall-cleanup (the one place
 * they already live); the (name, state) entry parser below is
 * new — `sc query state= all` carries the STATE per service
 * and step 5 needs it without a second SCM round-trip per
 * tunnel.
 *
 * Ownership (step 5): a vendor tunnel is Ember's only when
 * its BINARY_PATH_NAME (`sc.exe qc`) sits under the Ember
 * install root — the 2058 wg-manager installed tunnels from
 * the amneziawg.exe staged in the Ember tree, so an Ember
 * tunnel's binary path starts with the install root and a
 * separately-installed AmneziaWG client's does not. An
 * unparseable/absent binary path is FOREIGN (fail closed —
 * left alone, logged). For Ember-owned tunnels the "owning
 * app is not running" condition holds by construction in
 * this build: the only driver that ever created them
 * (wg-manager.js) was deleted in the Phase 1 cut, so no
 * live Ember code can own one.
 *
 * No new service is ever CREATED here and no start type is
 * ever changed here — this module only starts/stops/deletes
 * services that already exist. */

const path = require('path');
const { execFile, spawnSync } = require('child_process');
const { parseServiceState, isAWGTunnelService, SC_ABSENT } = require('./uninstall-cleanup');

const TUN_SERVICE_NAME = 'FirefoxVPNTun';
const SERVICE_STATE = { STOPPED: 1, START_PENDING: 2, STOP_PENDING: 3, RUNNING: 4 };
const POLL_MS = 500;                // 2049 StopServiceAndWait shape
const START_TIMEOUT_MS = 15 * 1000; // tunservice waitForService budget
const STOP_TIMEOUT_MS = 30 * 1000;  // uninstall-cleanup stopProve budget
const GONE_TIMEOUT_MS = 15 * 1000;  // Go waitNamedServiceGone budget

function defaultScExe(env) {
  const root = env && /^[A-Za-z]:\\Windows$/i.test(env.SystemRoot || '')
    ? env.SystemRoot : 'C:\\Windows';
  return path.join(root, 'System32', 'sc.exe');
}

function defaultRun(file, args) {
  return new Promise((resolve) => {
    execFile(file, args, { windowsHide: true, maxBuffer: 4 << 20, timeout: 30000 },
      (err, stdout, stderr) => {
        if (err && typeof err.code !== 'number') {
          // Spawn failure (binary missing/unlaunchable): surface
          // as a non-zero code with the message in stderr.
          resolve({ code: -1, stdout: String(stdout || ''), stderr: String(stderr || '') + String(err.message || err) });
          return;
        }
        resolve({ code: err ? err.code : 0, stdout: String(stdout || ''), stderr: String(stderr || '') });
      });
  });
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/* parseServiceEntries(queryAllStdout) → [{ name, state }] —
 * one entry per SERVICE_NAME block, state from the STATE line
 * that follows it (numeric, or null when the block carries
 * none). Pure, pinned by the stub suite. */
function parseServiceEntries(queryAllStdout) {
  const entries = [];
  let cur = null;
  for (const line of String(queryAllStdout || '').split(/\r?\n/)) {
    const nameM = /^\s*SERVICE_NAME:\s*(.+?)\s*$/.exec(line);
    if (nameM) {
      cur = { name: nameM[1], state: null };
      entries.push(cur);
      continue;
    }
    if (cur) {
      const stateM = /^\s*STATE\s*:\s*(\d+)\s/.exec(line);
      if (stateM) cur.state = parseInt(stateM[1], 10);
    }
  }
  return entries;
}

/* parseServiceBinaryPath(queryConfigStdout) → the
 * BINARY_PATH_NAME value, or null when no such line is
 * present. Pure, pinned by the stub suite. */
function parseServiceBinaryPath(queryConfigStdout) {
  const m = /^\s*BINARY_PATH_NAME\s*:\s*(.+?)\s*$/m.exec(String(queryConfigStdout || ''));
  return m ? m[1] : null;
}

/* stripBinaryPathQuotes(p) → the executable path without
 * surrounding quotes, for the prefix comparison. */
function stripBinaryPathQuotes(p) {
  let s = String(p || '').trim();
  if (s.length >= 2 && s.startsWith('"')) {
    const close = s.indexOf('"', 1);
    if (close > 0) s = s.slice(1, close);
  }
  return s;
}

/* REPAIR 2092 (A-M1): canonical form for the ownership prefix
 * test — quotes/args stripped (an unquoted BinaryPathName ends
 * at its first .exe), separators folded, '.'/'..' resolved
 * lexically (a '..' never pops above the drive anchor), case
 * folded. Without the dot-segment resolution a foreign binary
 * at <installRoot>\..\Firefox VPN\… prefix-matched as Ember's. */
function normalizeServiceBinaryPath(p) {
  let s = stripBinaryPathQuotes(p);
  if (!String(p || '').trim().startsWith('"')) {
    const i = s.toLowerCase().indexOf('.exe');
    if (i >= 0) s = s.slice(0, i + 4);
    else s = s.split(/\s+/)[0] || '';
  }
  const out = [];
  for (const seg of s.replace(/\//g, '\\').split('\\')) {
    if (seg === '' || seg === '.') continue;
    if (seg === '..') {
      if (out.length && !out[out.length - 1].endsWith(':')) out.pop();
      continue;
    }
    out.push(seg);
  }
  return out.join('\\').toLowerCase();
}

/* REPAIR 2092 (A-M1): the roots an Ember-owned FirefoxVPNTun
 * binary may sit under — the install root (custom {app} incl.
 * its TunService subfolder) AND the canonical service folder
 * %ProgramFiles%\Ralysnd Ember\TunService, which the Go
 * installer uses even for a custom install dir
 * (tunservice/service_windows.go). A binary anywhere else —
 * real Firefox VPN's folder included — is foreign. */
function tunServiceOwnedRoots(installRoot, env) {
  const e = env || process.env;
  const pfRaw = e.ProgramW6432 || e.ProgramFiles || '';
  const pf = /^[A-Za-z]:\\/.test(pfRaw) ? pfRaw.replace(/\\+$/, '') : 'C:\\Program Files';
  const roots = [];
  for (const r of [installRoot, pf + '\\Ralysnd Ember', pf + '\\Ralysnd Ember\\TunService']) {
    if (r && !roots.includes(r)) roots.push(r);
  }
  return roots;
}

/* REPAIR 2092 (lane B, B-M1): parse the Go TUN helper's
 * `firefox-vpn-tun ownership` JSON verdict —
 * {ownership: absent|ember|legacy-ember|foreign, binary}.
 * The Go classifier is the authority (it also proves the
 * legacy folder via marker/registry/ClientDir, which a JS
 * path-prefix test cannot). Anything unparseable or outside
 * the enum is null — callers fail closed (foreign). Pure. */
function parseOwnershipOutput(stdout) {
  const lines = String(stdout || '').split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
  for (let i = lines.length - 1; i >= 0; i--) {
    try {
      const v = JSON.parse(lines[i]);
      if (v && ['absent', 'ember', 'legacy-ember', 'foreign'].includes(v.ownership)) {
        return { ownership: v.ownership, binary: String(v.binary || '') };
      }
    } catch { /* keep scanning for the JSON line */ }
  }
  return null;
}

/* Roots are directories, not command lines: normalize
 * without the .exe/space truncation (C:\Program Files has a
 * space and no .exe — the binary normalizer would cut it to
 * c:\program and every canonical-root binary read foreign). */
function normalizeOwnedRoot(r) {
  const s = stripBinaryPathQuotes(r);
  const out = [];
  for (const seg of s.replace(/\//g, '\\').split('\\')) {
    if (seg === '' || seg === '.') continue;
    if (seg === '..') {
      if (out.length && !out[out.length - 1].endsWith(':')) out.pop();
      continue;
    }
    out.push(seg);
  }
  return out.join('\\').toLowerCase();
}

function binaryUnderOwnedRoots(binaryPath, roots) {
  const bin = normalizeServiceBinaryPath(binaryPath);
  if (!bin) return false;
  for (const r of (Array.isArray(roots) ? roots : [roots])) {
    if (!r) continue;
    const root = normalizeOwnedRoot(r);
    if (root && (bin === root || bin.startsWith(root + '\\'))) return true;
  }
  return false;
}

/* REPAIR 2091 (M18): the one sync spawn in this module —
 * dispositioned sync-settle helper (fix2050 audit #25 shape,
 * like killswitchDisarmSync/sysproxyRestoreSync). */
function stopServiceSyncRun(file, args, ms) {
  const r = spawnSync(file, args, { windowsHide: true, timeout: ms || 1500, encoding: 'utf8' });
  return { code: typeof r.status === 'number' ? r.status : -1, stdout: String(r.stdout || '') };
}

function createWinService(deps) {
  deps = deps || {};
  const run = deps.run || defaultRun;
  const logger = deps.log || null;
  const logLine = (line) => {
    if (!logger) return;
    try { if (typeof logger === 'function') logger(line); else logger.log(line); } catch {}
  };
  const scExe = deps.scExe || defaultScExe(process.env);
  const pollMs = deps.pollMs != null ? deps.pollMs : POLL_MS;
  const startTimeoutMs = deps.startTimeoutMs != null ? deps.startTimeoutMs : START_TIMEOUT_MS;
  const stopTimeoutMs = deps.stopTimeoutMs != null ? deps.stopTimeoutMs : STOP_TIMEOUT_MS;
  const goneTimeoutMs = deps.goneTimeoutMs != null ? deps.goneTimeoutMs : GONE_TIMEOUT_MS;
  const sleepFn = deps.sleep || sleep;
  /* REPAIR 2092 (lane B): the Go ownership CLI exe
   * (core\firefox-vpn-tun.exe beside the core), wired by
   * main. When present it is the ownership authority for
   * FirefoxVPNTun; absent (stub suites) the JS root-prefix
   * test below stands. */
  const tunOwnershipExe = deps.tunOwnershipExe || null;

  /* query(name) → { absent, state, error? } — the STATE
   * number (1 STOPPED, 4 RUNNING, …) or null when the query
   * answered but carried no STATE line. 1060 = absent. */
  async function query(name) {
    const r = await run(scExe, ['query', name]);
    if (r.code === SC_ABSENT) return { absent: true, state: null };
    if (r.code !== 0) return { absent: false, state: null, error: 'sc query exited ' + r.code };
    return { absent: false, state: parseServiceState(r.stdout) };
  }

  /* listServiceEntries() → [{ name, state }] for EVERY
   * service — the read-only enumerator. Throws on an sc
   * failure: a caller that cannot list must fail loudly,
   * never silently report "no tunnels". */
  async function listServiceEntries() {
    const r = await run(scExe, ['query', 'state=', 'all']);
    if (r.code !== 0) throw new Error('list services: sc query exited ' + r.code);
    return parseServiceEntries(r.stdout);
  }

  /* listAmneziaWGTunnels() → [{ name, state }] — the
   * read-only vendor-tunnel enumerator (D-29 step 5). */
  async function listAmneziaWGTunnels() {
    const all = await listServiceEntries();
    return all.filter((e) => isAWGTunnelService(e.name));
  }

  /* serviceBinaryPath(name) → { absent, path, error? } —
   * the BINARY_PATH_NAME from `sc.exe qc`. */
  async function serviceBinaryPath(name) {
    const r = await run(scExe, ['qc', name]);
    if (r.code === SC_ABSENT) return { absent: true, path: null };
    if (r.code !== 0) return { absent: false, path: null, error: 'sc qc exited ' + r.code };
    return { absent: false, path: parseServiceBinaryPath(r.stdout) };
  }

  /* serviceOwnership() → { ownership, binary, error? } —
   * the Go CLI verdict for FirefoxVPNTun. Fail closed:
   * no exe wired, non-zero exit, or unparseable output all
   * read as 'foreign' (touch nothing), logged. */
  async function serviceOwnership() {
    if (!tunOwnershipExe) {
      return { ownership: 'foreign', binary: '', error: 'ownership CLI not wired' };
    }
    let r;
    try { r = await run(tunOwnershipExe, ['ownership']); }
    catch (e) {
      logLine('service ownership: CLI failed (' + String((e && e.message) || e) + ') — treating FirefoxVPNTun as foreign');
      return { ownership: 'foreign', binary: '', error: String((e && e.message) || e) };
    }
    const parsed = r && r.code === 0 ? parseOwnershipOutput(r.stdout) : null;
    if (!parsed) {
      logLine('service ownership: CLI verdict unusable (exit ' + (r && r.code) +
        ') — treating FirefoxVPNTun as foreign, left alone');
      return { ownership: 'foreign', binary: '', error: 'ownership CLI exit ' + (r && r.code) };
    }
    return parsed;
  }

  /* isEmberOwnedService(name, roots) → bool. For
   * FirefoxVPNTun with the Go CLI wired, the CLI verdict
   * decides (ember/legacy-ember = ours; absent/foreign/
   * unparseable = not ours). Otherwise true only when the
   * binary path sits under one of the Ember roots. False on
   * every doubt — fail closed. */
  async function isEmberOwnedService(name, roots) {
    if (name === TUN_SERVICE_NAME && tunOwnershipExe) {
      const v = await serviceOwnership();
      const owned = v.ownership === 'ember' || v.ownership === 'legacy-ember';
      if (!owned) {
        logLine('service ownership: FirefoxVPNTun is ' + v.ownership + ' per the Go classifier — left alone');
      }
      return owned;
    }
    if (!roots || (Array.isArray(roots) && !roots.length)) return false;
    const qc = await serviceBinaryPath(name);
    if (qc.absent || qc.error || !qc.path) {
      logLine('service ownership: ' + name + ' is NOT treated as Ember-owned (' +
        (qc.absent ? 'absent' : qc.error || 'no binary path in sc qc output') + ') — left alone');
      return false;
    }
    const owned = binaryUnderOwnedRoots(qc.path, roots);
    if (!owned) {
      logLine('service ownership: ' + name + ' binary is not under an Ember root — foreign, left alone');
    }
    return owned;
  }

  /* startService(name, ownedRoots?) → { started,
   * alreadyRunning, absent, foreign?, state, error? } — sc
   * start + poll until RUNNING. The exit code is NOT proof
   * (start returns once the start is accepted); the poll is.
   * REPAIR 2092 (A-M1): with ownedRoots given, a PRESENT
   * service whose binary is not under an Ember root is
   * FOREIGN — never started (and never reported as ours);
   * the refusal is named so the caller surfaces it instead
   * of start/stop-cycling another product's SYSTEM service. */
  async function startService(name, ownedRoots) {
    let q = await query(name);
    if (q.absent) return { started: false, alreadyRunning: false, absent: true, state: null };
    if (q.error) return { started: false, alreadyRunning: false, absent: false, state: null, error: q.error };
    if (ownedRoots && !(await isEmberOwnedService(name, ownedRoots))) {
      logLine('service start REFUSED: ' + name + ' is foreign (binary not under an Ember root) — left untouched');
      return { started: false, alreadyRunning: false, absent: false, foreign: true, state: q.state,
        error: name + ' is registered by another app (its binary is not in the Ember install) — Ember will not start or stop it' };
    }
    if (q.state === SERVICE_STATE.RUNNING) return { started: false, alreadyRunning: true, absent: false, state: q.state };
    await run(scExe, ['start', name]); // exit code is not proof; the poll is
    const deadline = Date.now() + startTimeoutMs;
    for (;;) {
      q = await query(name);
      if (q.absent) return { started: false, alreadyRunning: false, absent: true, state: null };
      if (q.error) return { started: false, alreadyRunning: false, absent: false, state: null, error: q.error };
      if (q.state === SERVICE_STATE.RUNNING) return { started: true, alreadyRunning: false, absent: false, state: q.state };
      if (Date.now() >= deadline) {
        return { started: false, alreadyRunning: false, absent: false, state: q.state,
          error: 'did not reach RUNNING within ' + Math.round(startTimeoutMs / 1000) + 's (state ' + q.state + ')' };
      }
      await sleepFn(pollMs);
    }
  }

  /* stopService(name, ownedRoots?) → { stopped,
   * alreadyStopped, absent, foreign?, error? } — the
   * stop-prove: already STOPPED/absent is proven (no touch
   * needed, ownership irrelevant); otherwise, with
   * ownedRoots given, ownership is re-proven at stop time
   * (REPAIR 2092 A-M1 — a foreign service that registered
   * after our absent-check is never stopped), then sc stop
   * + poll until STOPPED. */
  async function stopService(name, ownedRoots) {
    let q = await query(name);
    if (q.absent) return { stopped: true, alreadyStopped: false, absent: true };
    if (q.error) return { stopped: false, alreadyStopped: false, absent: false, error: q.error };
    if (q.state === SERVICE_STATE.STOPPED) return { stopped: true, alreadyStopped: true, absent: false };
    if (ownedRoots && !(await isEmberOwnedService(name, ownedRoots))) {
      logLine('service stop REFUSED: ' + name + ' is foreign (binary not under an Ember root) — left running');
      return { stopped: false, alreadyStopped: false, absent: false, foreign: true,
        error: name + ' is not Ember-owned — left running' };
    }
    await run(scExe, ['stop', name]); // exit code is not proof; the poll is
    const deadline = Date.now() + stopTimeoutMs;
    for (;;) {
      q = await query(name);
      if (q.absent) return { stopped: true, alreadyStopped: false, absent: true };
      if (q.error) return { stopped: false, alreadyStopped: false, absent: false, error: q.error };
      if (q.state === SERVICE_STATE.STOPPED) return { stopped: true, alreadyStopped: false, absent: false };
      if (Date.now() >= deadline) {
        return { stopped: false, alreadyStopped: false, absent: false,
          error: 'did not stop within ' + Math.round(stopTimeoutMs / 1000) + 's (state ' + q.state + ')' };
      }
      await sleepFn(pollMs);
    }
  }

  /* REPAIR 2091 (Medium 18): synchronous bounded stop for the
   * quit sync settle (session-end/deadline), where the async
   * stop-prove cannot run. One sc.exe stop with a hard timeout;
   * no poll — the SCM accepts the stop and finishes it after
   * we exit, and converge observes any residue next launch.
   * deps.runSync is the test seam. */
  function stopServiceSync(name, timeoutMs, ownedRoots) {
    const runSync = deps.runSync || stopServiceSyncRun;
    try {
      /* REPAIR 2092 (A-M1): with ownedRoots, ownership is
       * re-proven synchronously (sc qc) before the stop — a
       * foreign service that registered after our absent-check
       * is never stopped, even on the quit sync path. Absent
       * (1060) is a proven no-op; an unreadable qc fails
       * closed (no stop). */
      if (ownedRoots && name === TUN_SERVICE_NAME && tunOwnershipExe) {
        /* Lane B CLI verdict, synchronously; absent = proven
         * no-op, foreign/unparseable = fail closed. */
        const v = runSync(tunOwnershipExe, ['ownership'], Math.min(700, timeoutMs || 1500));
        const parsed = v && v.code === 0 ? parseOwnershipOutput(v.stdout) : null;
        if (parsed && parsed.ownership === 'absent') return { stopped: true, absent: true, code: 0 };
        if (!parsed || (parsed.ownership !== 'ember' && parsed.ownership !== 'legacy-ember')) {
          logLine('service sync-stop REFUSED: FirefoxVPNTun ownership is ' +
            (parsed ? parsed.ownership : 'unparseable') + ' per the Go classifier — left running');
          return { stopped: false, foreign: true, code: v ? v.code : -1 };
        }
      } else if (ownedRoots) {
        const qc = runSync(scExe, ['qc', name], Math.min(700, timeoutMs || 1500));
        if (qc && qc.code === SC_ABSENT) return { stopped: true, absent: true, code: qc.code };
        const bin = qc && qc.code === 0 ? parseServiceBinaryPath(qc.stdout) : null;
        if (!bin || !binaryUnderOwnedRoots(bin, ownedRoots)) {
          logLine('service sync-stop REFUSED: ' + name + ' is not Ember-owned — left running');
          return { stopped: false, foreign: true, code: qc ? qc.code : -1 };
        }
      }
      const r = runSync(scExe, ['stop', name], timeoutMs || 1500);
      /* sc stop exits 1062 when the service is not started —
       * that is already-stopped, a proven stop. 1060 = absent. */
      const stopped = !!r && (r.code === 0 || r.code === 1062 || r.code === SC_ABSENT);
      return { stopped, code: r ? r.code : -1 };
    } catch (e) {
      return { stopped: false, error: String((e && e.message) || e) };
    }
  }

  async function waitGone(name) {
    const deadline = Date.now() + goneTimeoutMs;
    for (;;) {
      const q = await query(name);
      if (q.absent) return true;
      if (Date.now() >= deadline) return false;
      await sleepFn(pollMs);
    }
  }

  /* removeService(name, ownedRoots?) → { removed, error? } —
   * stop-prove (ownership-gated when roots are given), then
   * sc delete, then wait until the SCM agrees it is gone. */
  async function removeService(name, ownedRoots) {
    if (ownedRoots) {
      const q = await query(name);
      if (q.absent) return { removed: true, absent: true };
      if (q.error) return { removed: false, error: q.error };
      if (!(await isEmberOwnedService(name, ownedRoots))) {
        return { removed: false, foreign: true, error: name + ' is not Ember-owned — left alone' };
      }
    }
    const stop = await stopService(name, ownedRoots);
    if (!stop.stopped) return { removed: false, error: 'stop ' + name + ': ' + (stop.error || 'unknown') };
    const del = await run(scExe, ['delete', name]);
    // 1060 on delete = raced away between listing and deleting:
    // the wait-gone poll below is the real verdict either way.
    if (del.code !== 0 && del.code !== SC_ABSENT) {
      return { removed: false, error: 'delete ' + name + ': sc delete exited ' + del.code };
    }
    if (!(await waitGone(name))) return { removed: false, error: name + ' is still pending deletion' };
    return { removed: true };
  }

  return { query, listServiceEntries, listAmneziaWGTunnels, serviceBinaryPath,
    isEmberOwnedService, serviceOwnership, startService, stopService, stopServiceSync, removeService,
    scExe };
}

module.exports = { createWinService, parseServiceEntries, parseServiceBinaryPath,
  stripBinaryPathQuotes, normalizeServiceBinaryPath, tunServiceOwnedRoots,
  binaryUnderOwnedRoots, parseOwnershipOutput, TUN_SERVICE_NAME, SERVICE_STATE,
  POLL_MS, START_TIMEOUT_MS, STOP_TIMEOUT_MS, GONE_TIMEOUT_MS };
