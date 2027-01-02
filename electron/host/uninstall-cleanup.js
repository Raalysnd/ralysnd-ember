'use strict';
/* BUILD 2050 (R-42/R-43) — the headless uninstall cleanup body.
 *
 * This module is the successor of the Go service's
 * `ember-service uninstall` verb (core/cmd/ember-service/
 * install_windows.go: uninstallElevated + removeAWGTunnelServices
 * + removeOvpnAdapter + uninstall_plan.go). In 2050 there is no
 * service binary: Inno runs the installed app exe as
 *   "Ralysnd Ember.exe" --uninstall-cleanup [--delete-data]
 * before any file is deleted, and a non-zero exit aborts the
 * uninstall (R-41 — the RemoveBundledServices discipline).
 *
 * Duties, in order (R-42):
 *   0. (BUILD 2055, WS3/B1) Disarm the kill switch via the
 *      staged helper <installRoot>\core\ember-killswitch.exe
 *      with argv ['disarm']. The kill switch's WFP rules are
 *      STATIC since BUILD 2059 Phase 4 (D-01) — a reboot
 *      clears them, but they survive uninstall (BFE keeps
 *      running while the uninstaller deletes files) — and
 *      their only permitted egress programs are the engine
 *      exes the uninstaller is about to delete, so leaving
 *      them armed would brick the machine's networking with
 *      no Ember left to disarm them. This step runs FIRST,
 *      while the install tree (and the helper) still exists,
 *      and BEFORE any file-deletion duty below. A FAILED
 *      disarm is aggregated into failures exactly like duty 1
 *      (cleanup reports not-ok and the uninstall aborts); a
 *      MISSING helper is NOT a failure — pre-2055 installs
 *      never staged it and have no kill-switch rules — and is
 *      logged as skipped.
 *   1. Enumerate every `AmneziaWGTunnel$*` service, stop-prove
 *      each (sc stop + poll until STOPPED), delete it, and wait
 *      until the SCM agrees it is gone. Failures are AGGREGATED
 *      and returned — an orphaned auto-start tunnel pointing at
 *      a deleted conf is the hazard this exists to prevent
 *      (2048 F-16a), so one bad tunnel never hides another.
 *   2. Remove the `Ralysnd Ember OpenVPN` adapter via the
 *      bundled tapctl.exe — log-but-continue, as in 2049 (F-12):
 *      a missing tapctl or a failed delete never fails cleanup.
 *   3. Data: with deleteData, remove %ProgramData%\Ralysnd Ember
 *      wholesale. %ProgramData%\Lantern is SHARED with a real
 *      Lantern install and has no Ember-owned subpath split, so
 *      it is kept either way (REPAIR 2091, installer text
 *      promises exactly that).
 *      On keep, remove NOTHING outside the install dir — and
 *      this module never touches the install dir at all (Inno
 *      owns it): warp.json, the wireguard confs, the host log
 *      and the Lantern data all survive a keep-uninstall (L-6).
 *   BUILD 2061 (W-UNINSTALL, b): when the run fails, the
 *   aggregated failure list is ALSO written to
 *   <installRoot>\uninstall-cleanup-failures.txt (one failure
 *   per line; a stale copy from an earlier run is removed at
 *   the start, and a clean run writes no file) so Inno can
 *   show the list in its abort message instead of only an
 *   exit code. The write is best-effort and never changes
 *   the verdict.
 *
 * There is deliberately NO RalysndEmberService handling here:
 * on a 2050 uninstall that registration is already gone (the
 * 2050 installer's §2.8 sequence deleted it at upgrade; a fresh
 * 2050 install never created it).
 *
 * INTEGRATOR WIRING (one line in main.js's early-arg gate,
 * which the foundation built before the single-instance lock):
 *   if (process.argv.includes('--uninstall-cleanup')) {
 *     const { runUninstallCleanup } = require('./host/uninstall-cleanup');
 *     runUninstallCleanup({ deleteData: process.argv.includes('--delete-data') })
 *       .then((r) => process.exit(r.ok ? 0 : 1))
 *       .catch(() => process.exit(1));
 *   }
 * (replacing the foundation's loud exit-1 placeholder body;
 * the gate's position — before the lock, windowless — is
 * already correct and must not move.)
 *
 * Testability: every machine touch goes through injectable
 * deps ({ run, fsx, log, programData, installRoot, pollMs,
 * stopTimeoutMs, goneTimeoutMs }) so the stub suite can drive
 * faked sc.exe/tapctl.exe outputs on any platform. `run(file,
 * args)` resolves { code, stdout, stderr } and never rejects
 * for a non-zero exit (sc query of an absent service exits
 * 1060 — that is data, not an exception). */
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFile } = require('child_process');

const AWG_TUNNEL_PREFIX = 'AmneziaWGTunnel$';
const OVPN_ADAPTER_NAME = 'Ralysnd Ember OpenVPN';
const FAILURE_REPORT_NAME = 'uninstall-cleanup-failures.txt';
const EVIDENCE_LOG_NAME = 'uninstall-cleanup.log';
// BUILD 2061 (GATE, M4): helper output folded into a failure
// line (or the log) is truncated to 500 chars — a chatty
// helper must not make the failure report megabytes or the
// Inno abort message box enormous. The exit code and the
// head of the output (the diagnosis) are what survive.
const FAILURE_OUTPUT_MAX = 500;
function truncHelperOutput(s) {
  const t = String(s == null ? '' : s).trim();
  return t.length > FAILURE_OUTPUT_MAX ? t.slice(0, FAILURE_OUTPUT_MAX) + '…' : t;
}
const SC_ABSENT = 1060;               // ERROR_SERVICE_DOES_NOT_EXIST
const STOP_POLL_MS = 500;             // 2049 StopServiceAndWait shape
const STOP_TIMEOUT_MS = 30 * 1000;
const GONE_POLL_MS = 500;
const GONE_TIMEOUT_MS = 15 * 1000;    // Go waitNamedServiceGone budget
/* BUILD 2061 (SMOKE-TIMEOUT): CI run 48670392879 hung 14m36s
 * inside unins000.exe's unbounded Exec wait on this module's
 * --uninstall-cleanup child — one of the timeout-less execFile
 * calls below never returned, and nothing in the chain had a
 * ceiling. Every child spawn now carries a 30 s timeout and
 * the whole cleanup a 120 s deadline (R-41: a timeout converts
 * the hang into a LOUD ABORT — exit 1, Inno deletes nothing —
 * never into a skipped gate). */
const DEFAULT_RUN_TIMEOUT_MS = 30 * 1000;
const CLEANUP_DEADLINE_MS = 120 * 1000;

function defaultScExe(env) {
  const root = env && /^[A-Za-z]:\\Windows$/i.test(env.SystemRoot || '')
    ? env.SystemRoot : 'C:\\Windows';
  return path.join(root, 'System32', 'sc.exe');
}

/* sc qc BINARY_PATH_NAME parse (same shape win-service pins). */
function parseBinaryPathName(qcStdout) {
  const m = /^\s*BINARY_PATH_NAME\s*:\s*(.+?)\s*$/m.exec(String(qcStdout || ''));
  return m ? m[1] : null;
}

/* BUILD 2061 (SMOKE-TIMEOUT): the execFile options carry
 * timeout (default 30 s, overridable via opts.timeoutMs for
 * the stub suite). A timeout kills the child; Node reports it
 * as an error with a null/non-numeric code and killed=true
 * (verified firsthand on Node v24.22.1: {code: null,
 * killed: true, signal: 'SIGTERM'} — NOT the string
 * 'ETIMEDOUT' a second opinion claimed), so the existing
 * non-number branch already resolves it as code -1 — and the
 * explicit 'timed out after Ns' note below makes the failure
 * line name the timeout instead of only 'Command failed'. A
 * timeout therefore aggregates as a failure exactly like a
 * non-zero exit: the uninstall aborts loudly (R-41). */
function defaultRun(file, args, opts) {
  const timeoutMs = (opts && opts.timeoutMs != null) ? opts.timeoutMs : DEFAULT_RUN_TIMEOUT_MS;
  return new Promise((resolve) => {
    execFile(file, args, { windowsHide: true, maxBuffer: 4 << 20, timeout: timeoutMs },
      (err, stdout, stderr) => {
        if (err && typeof err.code !== 'number') {
          // Spawn failure (binary missing/unlaunchable): surface
          // as a non-zero code with the message in stderr.
          const timedOut = err.killed === true || err.code === 'ETIMEDOUT';
          const note = timedOut ? ' (timed out after ' + Math.round(timeoutMs / 1000) + 's)' : '';
          resolve({ code: -1, stdout: String(stdout || ''), stderr: String(stderr || '') + String(err.message || err) + note });
          return;
        }
        resolve({ code: err ? err.code : 0, stdout: String(stdout || ''), stderr: String(stderr || '') });
      });
  });
}

function defaultLog(deleteData, evidencePath) {
  // Install-time logging (R-37): the helper's lines land in the
  // host log at the old service.log path, so an uninstall's
  // evidence survives even though no app start follows it.
  // REPAIR 2094 (rescan 56e526f L3): delete-data was
  // stderr-only from the start and Inno Execs SW_HIDE, so the
  // duty / 'running ...' lines (the hang evidence) reached no
  // file at all, and a 120 s timeout returned reportPath=null
  // with no report — a delete-data hang was exit 1 with zero
  // diagnosis. With the HostLogs sealed before the rm (M1),
  // stderr-only was never needed: every line now ALSO lands
  // in <installRoot>\uninstall-cleanup.log (appendFileSync per
  // line, no open handle, outside both deleted trees, beside
  // the failure report Inno reads; a successful uninstall
  // deletes it with {app}, an abort leaves it as evidence).
  // The file is truncated at creation so a shown log is this
  // run's; Inno also deletes a stale copy before Exec in case
  // the child dies on launch. close() seals only the HostLog
  // half — evidence lines after the delete-data logger close
  // (release/sweep/delete verdicts) must still land.
  let evidenceOk = false;
  if (evidencePath) {
    try { fs.writeFileSync(evidencePath, '', 'utf8'); evidenceOk = true; } catch {}
  }
  let hl = null;
  if (!deleteData) {
    try {
      const { HostLog } = require('./host-log');
      hl = new HostLog({});
    } catch { hl = null; }
  }
  return {
    log: (line) => {
      const text = 'uninstall-cleanup: ' + line;
      if (evidenceOk) {
        try { fs.appendFileSync(evidencePath, new Date().toISOString() + ' ' + text + '\r\n', 'utf8'); }
        catch { evidenceOk = false; }
      }
      if (hl) { try { hl.log('ember-host: ' + text); } catch {} }
      try { process.stderr.write(text + '\n'); } catch {}
    },
    close: () => { if (hl) { try { hl.close(); } catch {} hl = null; } },
  };
}

/* sc.exe output parsing — pure, pinned by the stub suite. */
function parseServiceNames(queryAllStdout) {
  const names = [];
  for (const line of String(queryAllStdout || '').split(/\r?\n/)) {
    const m = /^\s*SERVICE_NAME:\s*(.+?)\s*$/.exec(line);
    if (m) names.push(m[1]);
  }
  return names;
}

/* Returns the numeric STATE from `sc query` output
 * (1 STOPPED, 2 START_PENDING, 3 STOP_PENDING, 4 RUNNING, …)
 * or null when no STATE line is present. */
function parseServiceState(queryStdout) {
  const m = /STATE\s*:\s*(\d+)\s/.exec(String(queryStdout || ''));
  return m ? parseInt(m[1], 10) : null;
}

function isAWGTunnelService(name) {
  return String(name).startsWith(AWG_TUNNEL_PREFIX);
}

/* REPAIR 2092 (rescan 2091 lane D Low 6 + Low 9):
 * defaultProgramData validates the env value the way
 * defaultScExe validates SystemRoot — the delete-data duty
 * rmSync's <ProgramData>\Ralysnd Ember elevated, and a
 * poisoned per-user ProgramData env redirected that delete.
 * Only the real shape (<drive>:\ProgramData) is honoured;
 * anything else falls back to C:\ProgramData. An explicit
 * deps.programData (the stub suite) is the caller's word
 * and is not second-guessed. */
function defaultProgramData(env) {
  // BUILD 2095 M-3: the shared validator (program-data.js) —
  // same shape rule this function pioneered, now everywhere.
  return require('./program-data').validatedProgramData(env || process.env);
}

/* isPathUnderDir(child, root) — lexical ownership prefix
 * test with '.'/'..' collapsed (win32 normalize): a binary
 * spelled <installRoot>\..\Firefox VPN\… must not read as
 * Ember-owned. Both sides must be absolute Windows paths;
 * anything else is foreign (fail closed). */
function isPathUnderDir(child, root) {
  const norm = (p) => {
    const s = String(p || '').trim().replace(/\//g, '\\');
    if (!path.win32.isAbsolute(s)) return null;
    return path.win32.normalize(s).replace(/\\+$/, '').toLowerCase();
  };
  const c = norm(child);
  const r = norm(root);
  if (!c || !r) return false;
  return c === r || c.startsWith(r + '\\');
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/* REPAIR 2094 (CI 50179791783): delete-data still EPERM'd
 * on <installRoot>\user-data after the cleanup logger and
 * the module hostLog were closed. The full open-handle
 * audit of this path, and where each holder is released:
 *   - Chromium profile: main.js setPath('userData',
 *     <installRoot>\user-data) adopted the tree as the
 *     browser profile; Chromium's async profile init
 *     (lockfile / Local State / Network stores) then held
 *     it for the whole cleanup. main.js now points
 *     cleanup mode at a temp profile instead.
 *   - HostLog writer (service.log / .old generation):
 *     close() did not seal — a later log line reopened
 *     the file. host-log.js seals on close;
 *     closeAllHostLogs() + scrub-worker terminate run via
 *     deps.releaseHandles before the rm below.
 *   - State store / vault: sync reads/writes only, never
 *     called in cleanup mode; main.js cancels the
 *     coalesced save timer in releaseHandles so no async
 *     write can resurrect a deleted tree.
 *   - Lantern / engine / app processes: Inno stops the
 *     app + Mozilla core, but an orphaned engine (xray
 *     geo-assets under user-data, lanternd, a detached
 *     core) holds files in the trees. The owned-process
 *     sweep below kills Ember-owned processes only
 *     (executable under the install root or the
 *     ProgramData Ember tree; foreign same-named
 *     processes, the Inno uninstaller, the TUN service
 *     and this process's own children/parent survive).
 *   - cwd: a process whose cwd sits inside a tree blocks
 *     its deletion on Windows. releaseCwd chdirs out
 *     before the rm; Inno also Execs the cleanup with
 *     WorkingDir {tmp}.
 * selectOwnedProcesses is pure so the stub suite pins the
 * ownership/exclusion shape without a machine. */
function selectOwnedProcesses(procs, opts) {
  const o = opts || {};
  const roots = [o.installRoot, o.programDataEmber].filter(Boolean);
  const tunDir = o.installRoot ? path.win32.join(o.installRoot, 'TunService') : null;
  const out = [];
  for (const p of Array.isArray(procs) ? procs : []) {
    const pid = Number(p && p.pid);
    const exe = String((p && p.exe) || '');
    if (!Number.isInteger(pid) || pid <= 0 || !exe) continue;
    if (pid === o.selfPid || pid === o.parentPid) continue;
    if (Number(p.ppid) === o.selfPid) continue; // own Chromium/helper children
    const base = path.win32.basename(exe.replace(/\//g, '\\')).toLowerCase();
    if (/^unins\d*\.exe$/.test(base)) continue;  // the Inno uninstaller (our parent chain)
    if (base === 'firefox-vpn-tun.exe') continue; // TUN service: Inno's stop-prove duty
    if (tunDir && isPathUnderDir(exe, tunDir)) continue;
    if (!roots.some((r) => isPathUnderDir(exe, r))) continue; // foreign: never touched
    out.push({ pid, exe });
  }
  return out;
}

/* createCleanup(deps) — the testable core. runUninstallCleanup
 * below is the production entry the integrator wires. */
function createCleanup(deps) {
  deps = deps || {};
  const run = deps.run || defaultRun;
  const fsx = deps.fsx || fs;
  const logger = deps.log || null; // {log(line)} or fn(line)
  const logLine = (line) => {
    if (!logger) return;
    try { if (typeof logger === 'function') logger(line); else logger.log(line); } catch {}
  };
  const scExe = deps.scExe || defaultScExe(process.env);
  const programData = deps.programData || defaultProgramData(process.env);
  /* BUILD 2057 (L-14): a stat probe distinguishes "missing"
   * from "could not stat". Only a NOT_FOUND-class error
   * (ENOENT / ENOTDIR — the code on a real fs error, or the
   * bare message shape the stub suites throw) means the file
   * is absent. Every other error (EPERM above all) is
   * returned to the caller, which logs it and ACTS — the old
   * shape folded every stat error into "missing", so an
   * EPERM on the kill-switch helper silently skipped the
   * disarm while cleanup reported success, and static
   * WFP rules could survive the uninstall. */
  function statProbe(p) {
    try { fsx.statSync(p); return { exists: true, missing: false, error: null }; }
    catch (e) {
      const msg = String((e && e.message) || e);
      const missing = !!e && (e.code === 'ENOENT' || e.code === 'ENOTDIR' ||
        /(^|\b)ENOENT\b/.test(msg) || /(^|\b)ENOTDIR\b/.test(msg));
      return { exists: false, missing, error: e };
    }
  }
  /* REPAIR 2091 (cross-lane): a helper that vanishes between
   * the stat probe and the spawn (AV quarantine, partial
   * install) is a MISSING helper, not a failed duty — it must
   * not trap the uninstall (exit 1 abort) after the kill
   * switch was already disarmed. Spawn-failure shape from
   * defaultRun: code -1 with ENOENT in the output. */
  function isMissingHelperRun(r) {
    return !!r && r.code === -1 &&
      /ENOENT|no such file|not found|cannot find/i.test(String(r.stdout || '') + ' ' + String(r.stderr || ''));
  }
  const pollMs = deps.pollMs != null ? deps.pollMs : STOP_POLL_MS;
  const stopTimeoutMs = deps.stopTimeoutMs != null ? deps.stopTimeoutMs : STOP_TIMEOUT_MS;
  const goneTimeoutMs = deps.goneTimeoutMs != null ? deps.goneTimeoutMs : GONE_TIMEOUT_MS;

  /* BUILD 2061 (W-UNINSTALL, b): the aggregated failure list is
   * written to <installRoot>\uninstall-cleanup-failures.txt so
   * Inno can show it in the abort message instead of only an
   * exit code. The path is deps.failureReportPath when given,
   * else the install root's file; null when neither is known
   * (no report then — the exit code is still the verdict).
   * The file is best-effort and NEVER affects ok/failures: a
   * report write that cannot happen (read-only tree, a stub
   * fsx without writeFileSync) must not turn a good cleanup
   * bad, and a failed cleanup is still reported by exit 1
   * even if the report itself could not be written. */
  const failureReportPath = deps.failureReportPath ||
    (deps.installRoot ? path.join(deps.installRoot, FAILURE_REPORT_NAME) : null);
  function writeFailureReport(failures) {
    if (!failureReportPath || typeof fsx.writeFileSync !== 'function') return false;
    try {
      fsx.writeFileSync(failureReportPath, failures.join('\r\n') + '\r\n', 'utf8');
      return true;
    } catch (e) {
      logLine('WARNING: could not write the failure report at ' + failureReportPath +
        ' (' + String((e && e.message) || e) + ') — the exit code still reports the failure');
      return false;
    }
  }
  function removeStaleFailureReport() {
    if (!failureReportPath || typeof fsx.unlinkSync !== 'function') return;
    try { fsx.unlinkSync(failureReportPath); } catch {}
  }

  async function queryState(name) {
    const r = await run(scExe, ['query', name]);
    if (r.code === SC_ABSENT) return { absent: true, state: null };
    if (r.code !== 0) return { absent: false, state: null, error: 'sc query exited ' + r.code };
    return { absent: false, state: parseServiceState(r.stdout) };
  }

  /* Stop-prove one service: already STOPPED/absent is proven;
   * otherwise sc stop, then poll until STOPPED or absent.
   * Returns null on proof, an error string otherwise. */
  async function stopProve(name) {
    let q = await queryState(name);
    if (q.absent || q.state === 1) return null;
    if (q.error) return q.error;
    await run(scExe, ['stop', name]); // exit code is not proof; the poll is
    const deadline = Date.now() + stopTimeoutMs;
    for (;;) {
      q = await queryState(name);
      if (q.absent || q.state === 1) return null;
      if (q.error) return q.error;
      if (Date.now() >= deadline) {
        return 'did not stop within ' + Math.round(stopTimeoutMs / 1000) + 's (state ' + q.state + ')';
      }
      await sleep(pollMs);
    }
  }

  async function waitGone(name) {
    const deadline = Date.now() + goneTimeoutMs;
    for (;;) {
      const q = await queryState(name);
      if (q.absent) return true;
      if (Date.now() >= deadline) return false;
      await sleep(pollMs);
    }
  }

  /* H13 ownership: a service is Ember's only when its binary
   * sits under the install root (sc qc). Foreign AmneziaWG
   * tunnels / another app's FirefoxVPNTun are NEVER touched. */
  async function isEmberOwned(name) {
    if (!deps.installRoot) return false;
    const qc = await run(scExe, ['qc', name]);
    if (qc.code !== 0) return false;
    const raw = parseBinaryPathName(qc.stdout);
    if (!raw) return false;
    /* Quoted path: the exe is the quoted segment (args
     * follow). Unquoted: the path ends at its first .exe.
     * Then the '..'-collapsing prefix test (Low 9). */
    let bin = raw.trim();
    if (bin.startsWith('"')) {
      const close = bin.indexOf('"', 1);
      if (close > 0) bin = bin.slice(1, close);
    } else {
      const i = bin.toLowerCase().indexOf('.exe');
      if (i >= 0) bin = bin.slice(0, i + 4);
    }
    /* BUILD 2109 M-ENG6: canonical TUN roots, same set as
     * win-service.tunServiceOwnedRoots (install root +
     * Program Files\Ralysnd Ember[\TunService]) — a service
     * installed in the canonical TunService folder was judged
     * foreign here and left behind at uninstall. Local copy:
     * win-service requires this module (circular). */
    const pfRaw = process.env.ProgramW6432 || process.env.ProgramFiles || '';
    const pf = /^[A-Za-z]:\\/.test(pfRaw) ? pfRaw.replace(/\\+$/, '') : 'C:\\Program Files';
    const roots = [deps.installRoot, pf + '\\Ralysnd Ember', pf + '\\Ralysnd Ember\\TunService']
      .filter(Boolean);
    return roots.some((r) => isPathUnderDir(bin, r));
  }

  async function removeAWGTunnels(failures) {
    const all = await run(scExe, ['query', 'state=', 'all']);
    if (all.code !== 0) {
      failures.push('list services to find AmneziaWG tunnels: sc query exited ' + all.code);
      return;
    }
    const names = parseServiceNames(all.stdout).filter(isAWGTunnelService);
    logLine('found ' + names.length + ' AmneziaWG tunnel service(s) to remove');
    for (const name of names) {
      if (!(await isEmberOwned(name))) {
        logLine('leaving foreign AmneziaWG tunnel service ' + name + ' (binary not under the Ember install root)');
        continue;
      }
      const stopErr = await stopProve(name);
      if (stopErr) { failures.push('stop ' + name + ': ' + stopErr); continue; }
      const del = await run(scExe, ['delete', name]);
      // 1060 on delete = raced away between listing and deleting:
      // the wait-gone poll below is the real verdict either way.
      if (del.code !== 0 && del.code !== SC_ABSENT) {
        failures.push('delete ' + name + ': sc delete exited ' + del.code);
        continue;
      }
      if (!(await waitGone(name))) {
        failures.push(name + ' is still pending deletion');
        continue;
      }
      logLine('removed tunnel service ' + name);
    }
  }

  /* H13: restore the system proxy if Ember set it. The staged
   * helper restores ONLY when the current proxy is exactly
   * the named Ember server (a foreign proxy is untouched);
   * both known Ember SOCKS ports are tried, plus the user's
   * configured socksPort from the state store when it differs
   * (a custom port is still Ember's own SOCKS). REPAIR 2090
   * (CI 50005781924): the argv MUST be the helper's documented
   * shape ['restore', '--server', server] — the positional
   * ['restore', server] this shipped with is rejected by
   * ember-sysproxy's parseArgs ("takes no positional
   * arguments", exit 1) for BOTH servers, so every silent
   * uninstall aborted on this duty. The failure line now
   * carries the helper's own output (killswitch shape) so a
   * future refusal names itself instead of only an exit code. */
  /* REPAIR 2090 (CI 50011300795): async read — the sync read
   * this shipped with was an undispositioned sync-IO site
   * (fix2050 §I audit) and restoreSystemProxy is already
   * async, so there is no reason to block on it. A stub fsx
   * without promises.readFile degrades exactly as the old
   * missing-readFileSync guard did: null, known ports run. */
  async function configuredSocksServer() {
    if (!deps.installRoot || !fsx.promises ||
        typeof fsx.promises.readFile !== 'function') return null;
    try {
      const raw = await fsx.promises.readFile(
        path.join(deps.installRoot, 'user-data', 'ember-state.json'), 'utf8');
      const port = Number(JSON.parse(raw)?.settings?.socksPort);
      if (Number.isInteger(port) && port >= 1024 && port <= 65535) {
        return 'socks=127.0.0.1:' + port;
      }
    } catch { /* no/unreadable state: the known ports still run */ }
    return null;
  }
  async function restoreSystemProxy(failures) {
    let helper = deps.sysproxyPath || null;
    if (!helper && deps.installRoot) helper = path.join(deps.installRoot, 'core', 'ember-sysproxy.exe');
    if (!helper) { logLine('no install root known — system proxy restore skipped'); return; }
    const probe = statProbe(helper);
    if (!probe.exists && probe.missing) {
      logLine('no staged ember-sysproxy.exe — system proxy restore skipped (nothing staged to restore with)');
      return;
    }
    if (!probe.exists) {
      // L-14 (killswitch shape): a non-absence stat error is
      // logged, never folded into "missing" — attempt anyway.
      logLine('WARNING: could not stat the staged ember-sysproxy.exe at ' + helper + ' (' +
        String((probe.error && probe.error.message) || probe.error) +
        ') — attempting the system proxy restore anyway');
    }
    const servers = ['socks=127.0.0.1:10808', 'socks=127.0.0.1:20862', '127.0.0.1:10810']; /* BUILD 2109 M-ENG3 bare Mozilla form */
    const configured = await configuredSocksServer();
    if (configured && !servers.includes(configured)) servers.push(configured);
    for (const server of servers) {
      const r = await run(helper, ['restore', '--server', server]);
      if (isMissingHelperRun(r)) {
        logLine('ember-sysproxy.exe vanished before it could run — system proxy restore skipped (missing helper never traps the uninstall)');
        return;
      }
      if (r.code !== 0) {
        failures.push('restore the system proxy (' + server + '): ember-sysproxy exited ' + r.code +
          ' (output: ' + truncHelperOutput(r.stdout + ' ' + r.stderr) + ')');
      }
    }
    logLine('system proxy restore attempted for the known Ember SOCKS servers');
  }

  /* H13: remove the FirefoxVPNTun service ONLY when Ember-owned. */
  async function removeTunService(failures) {
    const q = await queryState('FirefoxVPNTun');
    if (q.absent) return;
    if (!(await isEmberOwned('FirefoxVPNTun'))) {
      logLine('leaving foreign FirefoxVPNTun service (binary not under the Ember install root)');
      return;
    }
    const stopErr = await stopProve('FirefoxVPNTun');
    if (stopErr) { failures.push('stop FirefoxVPNTun: ' + stopErr); return; }
    const del = await run(scExe, ['delete', 'FirefoxVPNTun']);
    if (del.code !== 0 && del.code !== SC_ABSENT) {
      failures.push('delete FirefoxVPNTun: sc delete exited ' + del.code);
      return;
    }
    if (!(await waitGone('FirefoxVPNTun'))) failures.push('FirefoxVPNTun is still pending deletion');
    else logLine('removed Ember-owned FirefoxVPNTun service');
  }

  /* BUILD 2055 (WS3/B1): disarm the kill switch. The helper
   * path resolves the way this module resolves its other
   * install-tree paths (the tapctl step below): an explicit
   * deps.killswitchPath wins, otherwise <installRoot>\core\
   * ember-killswitch.exe — the staged path killswitch-helper.js
   * resolves for the live host — probed with fsx.statSync. A
   * missing helper (or no install root to resolve it from) is
   * a logged skip, never a failure: installs predating 2055
   * have no helper and no kill-switch rules. A helper that
   * runs and exits non-zero DOES aggregate a failure, exactly
   * as removeAWGTunnels does — the rules it failed to remove
   * are static (they survive the uninstall — BFE keeps running)
   * and would outlive the uninstall. */
  async function disarmKillSwitch(failures) {
    let helper = deps.killswitchPath || null;
    if (!helper && deps.installRoot) {
      helper = path.join(deps.installRoot, 'core', 'ember-killswitch.exe');
    }
    if (!helper) {
      logLine('no install root known — kill switch disarm skipped (no helper path to run)');
      return;
    }
    const probe = statProbe(helper);
    if (!probe.exists && probe.missing) {
      logLine('no staged ember-killswitch.exe at ' + helper + ' — kill switch disarm skipped (nothing to disarm)');
      return;
    }
    if (!probe.exists) {
      // L-14: stat failed for a reason OTHER than absence —
      // never a silent skip. Log it loudly and attempt the
      // disarm anyway: the run's own exit code is the real
      // verdict, and a failed run aggregates a failure below.
      logLine('WARNING: could not stat the staged ember-killswitch.exe at ' + helper + ' (' +
        String((probe.error && probe.error.message) || probe.error) +
        ') — attempting the kill switch disarm anyway (a silent skip could leave static WFP rules armed)');
    }
    const r = await run(helper, ['disarm']);
    if (isMissingHelperRun(r)) {
      logLine('ember-killswitch.exe vanished before it could run — kill switch disarm skipped (missing helper never traps the uninstall)');
      return;
    }
    if (r.code !== 0) {
      failures.push('disarm the kill switch: ember-killswitch disarm exited ' + r.code +
        ' (output: ' + truncHelperOutput(r.stdout + ' ' + r.stderr) + ')');
      return;
    }
    logLine('disarmed the kill switch via ' + helper);
  }

  /* R-43: log-but-continue — never pushes into failures. */
  async function removeOvpnAdapter() {
    /* BUILD 2059: tapctl is resolved directly, not through
     * core-paths — the tapctl table entry died with OpenVPN
     * in the 2059 cut, but this duty (D-18 residue removal,
     * one upgrade cycle) still needs the staged path. */
    let tapctl = deps.tapctlPath || null;
    if (!tapctl && deps.installRoot) {
      tapctl = path.join(deps.installRoot, 'openvpn', 'tapctl.exe');
    }
    if (!tapctl) {
      logLine('no install root known — the "' + OVPN_ADAPTER_NAME + '" adapter, if present, was left in place');
      return;
    }
    const probe = statProbe(tapctl);
    if (!probe.exists && probe.missing) {
      logLine('no staged tapctl.exe at ' + tapctl + ' — the "' + OVPN_ADAPTER_NAME + '" adapter, if present, was left in place');
      return;
    }
    if (!probe.exists) {
      // L-14 (same pattern as the disarm above): a non-absence
      // stat error is logged, never folded into "missing" —
      // attempt the delete; its outcome is logged either way
      // (this duty stays log-but-continue, R-43).
      logLine('WARNING: could not stat the staged tapctl.exe at ' + tapctl + ' (' +
        String((probe.error && probe.error.message) || probe.error) +
        ') — attempting the "' + OVPN_ADAPTER_NAME + '" adapter delete anyway');
    }
    const r = await run(tapctl, ['delete', '--name', OVPN_ADAPTER_NAME]);
    if (r.code !== 0) {
      logLine('tapctl delete of the "' + OVPN_ADAPTER_NAME + '" adapter failed (continuing): exit ' + r.code +
        ' (output: ' + truncHelperOutput(r.stdout + ' ' + r.stderr) + ')');
    } else {
      logLine('removed the "' + OVPN_ADAPTER_NAME + '" OpenVPN adapter via ' + tapctl);
    }
  }

  /* BUILD 2061 (SMOKE-TIMEOUT): the overall deadline. The
   * duties below are each bounded on paper (30 s stop-prove,
   * 15 s wait-gone, 30 s per child spawn) but the 48670392879
   * hang proves a bound on paper is not a bound in fact — a
   * duty that never returns must still end the run. The
   * deadline (default 120 s, deps.cleanupDeadlineMs for the
   * stub suite) races the body and returns {ok:false} with a
   * named timeout failure, so process.exit always fires and
   * the wiring's exit 1 aborts the uninstall loudly (R-41).
   * The race winner is the verdict: if the body is still
   * running when the deadline fires, the process exits on the
   * timeout verdict — no duty's late completion can flip it
   * back to success, and Inno deletes nothing on exit 1. */
  const cleanupDeadlineMs = deps.cleanupDeadlineMs != null ? deps.cleanupDeadlineMs : CLEANUP_DEADLINE_MS;

  async function runCleanup(opts) {
    let timer = null;
    const deadline = new Promise((resolve) => {
      timer = setTimeout(() => {
        const msg = 'uninstall cleanup timed out after ' + Math.round(cleanupDeadlineMs / 1000) +
          's — a duty never returned; the uninstall aborts (nothing was deleted)';
        logLine(msg);
        // REPAIR 2094 (56e526f L3): a timeout is a failure like
        // any other — it writes the failure report Inno reads
        // into the abort message and returns its path, instead
        // of reportPath=null with no diagnosis anywhere. The
        // evidence log's last 'running ...' line names the
        // stalled duty.
        if (writeFailureReport([msg])) logLine('failure report written to ' + failureReportPath);
        resolve({ ok: false, failures: [msg], reportPath: failureReportPath, timedOut: true });
      }, cleanupDeadlineMs);
    });
    try {
      return await Promise.race([doRunCleanup(opts), deadline]);
    } finally {
      if (timer) clearTimeout(timer);
    }
  }

  /* REPAIR 2094 (CI 50154564430): delete-data rmSync died
   * ENOTEMPTY on %ProgramData%\Ralysnd Ember and EPERM on
   * <installRoot>\user-data — both trees hold ACL-locked
   * entries (protected stores / SecureDir shapes) that a
   * plain recursive delete cannot remove even elevated:
   * a DACL without delete rights beats the admin token
   * until ownership is taken. Bounded recovery, in order:
   * rmSync with retries; then (win32 only) takeown + icacls
   * grant Administrators/SYSTEM full on THIS tree only
   * (/T /C, argv form, System32 binaries, run()'s 30 s
   * ceiling) and rmSync again. A final failure names the
   * surviving top-level entries so the next diagnosis is
   * evidence, not a bare ENOTEMPTY. */
  /* REPAIR 2094: default process enumeration — the same
   * CIM shape Inno's OwnedProcessPids uses (tasklist
   * cannot report executable paths). JSON out, argv form,
   * System32 powershell, bounded by run()'s timeout. */
  async function defaultListProcesses() {
    const sys32 = path.win32.dirname(scExe);
    const ps = path.win32.join(sys32, 'WindowsPowerShell', 'v1.0', 'powershell.exe');
    const script = 'Get-CimInstance Win32_Process | Select-Object ProcessId,ParentProcessId,ExecutablePath | ConvertTo-Json -Compress';
    const r = await run(ps, ['-NoProfile', '-NonInteractive', '-Command', script], { timeoutMs: 15000 });
    if (r.code !== 0) throw new Error('process enumeration exited ' + r.code);
    const parsed = JSON.parse(String(r.stdout || '[]'));
    return (Array.isArray(parsed) ? parsed : [parsed]).map((p) => ({
      pid: p && p.ProcessId, ppid: p && p.ParentProcessId, exe: p && p.ExecutablePath,
    }));
  }
  async function defaultKillProcess(pid) {
    const sys32 = path.win32.dirname(scExe);
    await run(path.win32.join(sys32, 'taskkill.exe'), ['/PID', String(pid), '/F', '/T'], { timeoutMs: 10000 });
  }
  /* Kill Ember-owned processes still holding the data
   * trees, then poll until they are gone (bounded).
   * Best-effort with named warnings: the rm below (with
   * survivor naming) remains the verdict, so an
   * enumeration failure never traps the uninstall by
   * itself — but it is logged, never silent. */
  async function sweepOwnedProcesses() {
    if (process.platform !== 'win32' && !deps.listProcesses) return;
    const list = deps.listProcesses || defaultListProcesses;
    const kill = deps.killProcess || defaultKillProcess;
    const ownedOpts = {
      installRoot: deps.installRoot,
      programDataEmber: path.join(programData, 'Ralysnd Ember'),
      selfPid: deps.selfPid != null ? deps.selfPid : process.pid,
      parentPid: deps.parentPid != null ? deps.parentPid : process.ppid,
    };
    let owned;
    try { owned = selectOwnedProcesses(await list(), ownedOpts); }
    catch (e) {
      logLine('WARNING: could not enumerate processes before data-folder deletion (' +
        String((e && e.message) || e) + ') — continuing; the delete itself is the verdict');
      return;
    }
    if (!owned.length) { logLine('no Ember-owned process holds the data folders'); return; }
    for (const p of owned) {
      logLine('stopping Ember-owned process ' + p.exe + ' (PID ' + p.pid + ') before data-folder deletion');
    }
    await Promise.all(owned.map(async (p) => {
      try { await kill(p.pid); } catch (e) {
        logLine('WARNING: could not stop PID ' + p.pid + ' (' + String((e && e.message) || e) + ')');
      }
    }));
    const timeoutMs = deps.sweepTimeoutMs != null ? deps.sweepTimeoutMs : 5000;
    const poll = deps.sweepPollMs != null ? deps.sweepPollMs : 250;
    const deadline = Date.now() + timeoutMs;
    for (;;) {
      let left = [];
      try {
        const alive = new Set((await list()).map((p) => Number(p && p.pid)));
        left = owned.filter((p) => alive.has(p.pid));
      } catch { return; }
      if (!left.length) { logLine('Ember-owned processes are gone'); return; }
      if (Date.now() >= deadline) {
        logLine('WARNING: Ember-owned process(es) still alive after ' + Math.round(timeoutMs / 1000) +
          's: ' + left.map((p) => p.exe + ' (PID ' + p.pid + ')').join(', ') +
          ' — the delete below will name what they hold');
        return;
      }
      await sleep(poll);
    }
  }
  /* A cwd inside a tree blocks its deletion on Windows
   * (EPERM on the folder itself). Chdir to a safe dir
   * when the inherited cwd sits in a data tree or the
   * install root; a cwd that no longer exists (cwd()
   * throws) is released the same way. */
  function releaseCwd(dataDirs) {
    const cwdFn = deps.cwd || (() => process.cwd());
    const chdirFn = deps.chdir || ((d) => process.chdir(d));
    const safe = deps.safeCwd || os.tmpdir();
    let cwd = null;
    try { cwd = cwdFn(); } catch { cwd = null; }
    const roots = [...dataDirs, deps.installRoot].filter(Boolean);
    const inside = cwd && roots.some((r) => isPathUnderDir(cwd, r) ||
      (() => { const c = path.resolve(String(cwd)); const rr = path.resolve(String(r));
        return c === rr || c.startsWith(rr + path.sep); })());
    if (cwd && !inside) return;
    try {
      chdirFn(safe);
      logLine('released working directory ' + (cwd || '(deleted)') + ' -> ' + safe +
        ' before data-folder deletion');
    } catch (e) {
      logLine('WARNING: could not release the working directory (' +
        String((e && e.message) || e) + ') — continuing; the delete itself is the verdict');
    }
  }
  /* Bounded recursive survivor naming: the locked file
   * (lockfile, Network\Cookies, geo-assets\current\…)
   * is the diagnosis, not the top-level folder. Cap 24
   * paths, depth 4; unreadable dirs name themselves. */
  function collectSurvivors(dir) {
    const sep = String(dir).includes('\\') ? '\\' : '/';
    const out = [];
    const walk = (cur, rel, depth) => {
      if (out.length >= 24 || depth > 4) return;
      let entries;
      try { entries = fsx.readdirSync(cur); }
      catch { if (rel) out.push(rel); return; }
      for (const entry of entries) {
        if (out.length >= 24) return;
        const name = typeof entry === 'string' ? entry : String((entry && entry.name) || '');
        if (!name) continue;
        const childRel = rel ? rel + sep + name : name;
        const child = String(cur).replace(/[\\/]+$/, '') + sep + name;
        const isDir = entry && typeof entry.isDirectory === 'function'
          ? entry.isDirectory() : null;
        if (isDir === false) { out.push(childRel); continue; }
        const before = out.length;
        walk(child, childRel, depth + 1);
        if (out.length === before) out.push(childRel); // empty dir / leaf file
      }
    };
    walk(dir, '', 0);
    return out;
  }

  async function deleteDataTree(dir) {
    try {
      fsx.rmSync(dir, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
      return;
    } catch (firstErr) {
      if (process.platform !== 'win32' && !deps.forceWin32DeleteRecovery) throw firstErr;
      logLine('data-folder delete hit ' + ((firstErr && firstErr.code) || 'an error') +
        ' on ' + dir + ' — taking ownership and re-granting delete rights on this tree only');
      const sys32 = path.win32.dirname(scExe);
      await run(path.win32.join(sys32, 'takeown.exe'), ['/F', dir, '/R', '/D', 'Y']);
      await run(path.win32.join(sys32, 'icacls.exe'),
        [dir, '/grant', '*S-1-5-32-544:F', '*S-1-5-18:F', '/T', '/C', '/Q']);
      /* REPAIR 2094: an ACL reset cannot delete an OPEN
       * file — re-run the handle release + owned-process
       * sweep once here (a holder that appeared or
       * respawned during the duties), then retry. */
      if (typeof deps.releaseHandles === 'function') {
        try { await deps.releaseHandles(); } catch {}
      }
      await sweepOwnedProcesses();
      let lastErr = null;
      for (let i = 0; i < 10; i++) {
        try {
          fsx.rmSync(dir, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
          return;
        } catch (e) { lastErr = e; await sleep(deps.deleteRetryMs != null ? deps.deleteRetryMs : 500); }
      }
      {
        const e = lastErr;
        let survivors = '';
        try {
          const names = collectSurvivors(dir);
          if (names.length) survivors = ' (surviving entries: ' + names.join(', ') + ')';
        } catch {}
        throw new Error(((e && e.message) || String(e)) + survivors);
      }
    }
  }

  async function doRunCleanup(opts) {
    const deleteData = !!(opts && opts.deleteData);
    const failures = [];
    // BUILD 2061 (b): a stale report from an earlier failed
    // uninstall is removed FIRST, so a list Inno shows for
    // this run is always this run's.
    removeStaleFailureReport();
    logLine('starting (deleteData=' + deleteData + ')');
    // BUILD 2061 (SMOKE-TIMEOUT): a 'running …' line before
    // each duty, so the host log names the stalled duty the
    // next time a run hangs instead of ending in silence.
    logLine('running kill-switch disarm …');
    await disarmKillSwitch(failures);
    logLine('running system proxy restore …');
    await restoreSystemProxy(failures);
    logLine('running AmneziaWG tunnel removal …');
    await removeAWGTunnels(failures);
    logLine('running FirefoxVPNTun removal …');
    await removeTunService(failures);
    logLine('running OpenVPN adapter removal …');
    await removeOvpnAdapter();
    if (deleteData) {
      logLine('running data-folder deletion …');
      /* REPAIR 2091 (cross-lane): %ProgramData%\Lantern is
       * shared with real Lantern — kept wholesale either way,
       * never rmSync'd. Only Ember's own folders go. */
      logLine('keeping the shared Lantern folder ' + path.join(programData, 'Lantern') +
        ' (shared with Lantern itself; kept either way)');
      /* REPAIR 2094 CI 50161756867: survivor was service.log
       * alone — this process's own HostLog holds it open, and
       * Windows refuses to delete an open file (EPERM) no
       * matter the ACL. Close the logger before deleting the
       * trees it writes into; the failure report file (not
       * the log) carries any verdict after this point. */
      if (logger && typeof logger.close === 'function') {
        try { logger.close(); } catch {}
        /* REPAIR 2094: do NOT silence logLine here — a
         * sealed HostLog falls back to stderr, and the
         * release/sweep/delete lines below are the
         * evidence the next diagnosis needs. */
      }
      const dataDirs = [path.join(programData, 'Ralysnd Ember')];
      if (deps.installRoot) dataDirs.push(path.join(deps.installRoot, 'user-data'));
      /* REPAIR 2094 (CI 50179791783) handle release, in
       * order, before any rm: (1) the host's own handles
       * (all HostLogs sealed + scrub worker terminated +
       * state-save timer cancelled — main.js wires
       * deps.releaseHandles); (2) cwd out of the trees;
       * (3) Ember-owned app/engine processes stopped and
       * proved gone. Only then delete. */
      if (typeof deps.releaseHandles === 'function') {
        try { await deps.releaseHandles(); }
        catch (e) {
          logLine('WARNING: handle release failed (' + String((e && e.message) || e) +
            ') — continuing; the delete itself is the verdict');
        }
      }
      releaseCwd(dataDirs);
      await sweepOwnedProcesses();
      for (const dir of dataDirs) {
        try {
          await deleteDataTree(dir);
          logLine('deleted data folder ' + dir);
        } catch (e) {
          failures.push('delete the data folder ' + dir + ': ' + (e && e.message ? e.message : String(e)));
        }
      }
    } else {
      logLine('keep-data: nothing outside the install dir was removed');
    }
    if (failures.length) {
      logLine('INCOMPLETE: ' + failures.join('; '));
      // BUILD 2061 (b): the aggregated list lands in the
      // report file for Inno's abort message.
      if (writeFailureReport(failures)) logLine('failure report written to ' + failureReportPath);
    } else logLine('complete');
    return { ok: failures.length === 0, failures, reportPath: failures.length ? failureReportPath : null };
  }

  return { runCleanup, stopProve, waitGone, queryState };
}

/* The single production entry (see the wiring note above).
 * opts: { deleteData, ...deps } — deps exist for the suite. */
async function runUninstallCleanup(opts) {
  opts = opts || {};
  const ownLog = !opts.log;
  const installRoot = opts.installRoot || path.dirname(process.execPath);
  const logger = opts.log || defaultLog(!!opts.deleteData,
    opts.evidenceLogPath || path.join(installRoot, EVIDENCE_LOG_NAME));
  const cleanup = createCleanup({
    ...opts,
    log: logger,
    installRoot,
  });
  try {
    return await cleanup.runCleanup({ deleteData: !!opts.deleteData });
  } finally {
    if (ownLog && logger && typeof logger.close === 'function') {
      try { logger.close(); } catch {}
    }
  }
}

module.exports = {
  runUninstallCleanup, createCleanup, defaultRun, defaultLog,
  parseServiceNames, parseServiceState, isAWGTunnelService,
  defaultProgramData, isPathUnderDir, selectOwnedProcesses,
  AWG_TUNNEL_PREFIX, OVPN_ADAPTER_NAME, FAILURE_REPORT_NAME, EVIDENCE_LOG_NAME, SC_ABSENT,
  STOP_POLL_MS, STOP_TIMEOUT_MS, GONE_TIMEOUT_MS,
  DEFAULT_RUN_TIMEOUT_MS, CLEANUP_DEADLINE_MS,
};
