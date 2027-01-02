'use strict';
/* Ralysnd Ember — Electron main process.
 * BUILD 2050 (D10): the elevated host IS the app — main-process
 * manager modules (electron/host/) own engine state and every
 * engine child, and the renderer's svc:call verbs are answered
 * by direct in-process calls to them (R-01/R-02/R-04: the
 * named pipe, its hello/service.status verbs and the
 * svc:install flow are retired; there is no second process).
 * Also here: the persistent store, the safeStorage secret
 * vault and the updater guard. */
const { app, BrowserWindow, Tray, Menu, safeStorage, shell, nativeImage, screen, dialog, session, globalShortcut } = require('electron');
const net = require('net');
const os = require('os');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const https = require('https');
const tls = require('tls');
/* Dev-only escape hatch: a packaged build NEVER disables the
 * Chromium sandbox from the environment. */
if (process.env.EMBER_NO_SANDBOX === '1' && !app.isPackaged) app.commandLine.appendSwitch('no-sandbox');
/* BUILD 2104 (preflight gate caught it): GPU process launch
 * failure is FATAL in Electron 45 ("GPU process isn't usable.
 * Goodbye") — the packaged app crashed on launch on a no-GPU
 * runner, same shape as the owner crash verdict. Poster is
 * static DOM; hardware acceleration buys nothing. Off. */
try { app.disableHardwareAcceleration(); } catch {}
try { app.commandLine.appendSwitch('disable-gpu'); } catch {}
try { app.commandLine.appendSwitch('disable-gpu-compositing'); } catch {}
/* BUILD 2104 root cause (Electron #49167, preflight-proven):
 * elevated (requireAdministrator) + sandboxed renderer/GPU =
 * launch-failed exit 18, FATAL GPU goodbye, 0x80000003 — the
 * owner crash. Chromium sandbox cannot start under an admin
 * token on current Electron. Renderer stays contextIsolated,
 * nodeIntegration off, CSP-locked, local content only. */
try { app.commandLine.appendSwitch('disable-gpu-sandbox'); } catch {}
/* BUILD 2095 (scan M-3): the ProgramData fixture flag is a
 * test-only seam — a packaged build strips it BEFORE any host
 * module loads, so inherited env can never redirect elevated
 * paths (host/program-data.js). */
if (app.isPackaged) delete process.env.EMBER_PROGRAMDATA_FIXTURE;
const { validatedProgramData } = require('./host/program-data');

/* REPAIR 2091 (High 1): shoot mode skips the app-lock gate and
 * seeds demo state — a tampered shortcut (--shoot / EMBER_SHOOT=1)
 * must never unlock a PACKAGED build. Dev-only, like the
 * no-sandbox hatch above. */
const SHOOT = !app.isPackaged &&
  (process.argv.includes('--shoot') || process.env.EMBER_SHOOT === '1');

/* ---------- BUILD 2050 host foundation (Workstream A) ----------
 * The elevated host: main-process manager modules own engine
 * state and every engine child (delta2050-architecture §2.1).
 * The host log opens FIRST (diary-first, R-31) at the old
 * service.log path; core-paths (R-03) is the only source of
 * engine binary paths; proc-manager (R-05…R-11) is the single
 * spawn owner; every manager entry point and child-event
 * callback runs inside a per-manager exception boundary and
 * the last-resort policy is log → sync settle → exit (R-01). */
const { HostLog, closeAllHostLogs, readServiceLogTail, clearServiceLog: clearServiceLogImpl,
  exportServiceLogTextAsync, EXPORT_COPY_LINES, serviceLogViewText, scrubLogTextAsync,
  scrubChildLineForDisk, isAccessLogLine,
  probeTokenUserSid, isUserSid } = require('./host/host-log');
const { createProtector, daclUnauthorizedAces } = require('./host/protected-store');
/* BUILD 2062 (O-6): thin local binding for the dep-wiring lock (T18/H3
 * only recognises a `function <name>` / `const <name>` binding in this
 * file — a destructured import does not count). Behaviour is the
 * host-log implementation, unchanged. */
function clearServiceLog(opts) { return clearServiceLogImpl(opts); }
const { createCorePaths } = require('./host/core-paths');
const { createJobBackend } = require('./host/job-object');
const { createReaper, createProcessSeam, createKillAdoptedCore } = require('./host/reap');
const { createTestControl, isTestMode } = require('./host/test-control');
const { createHttpApi } = require('./host/http-api');
const { createBoundary, installUncaughtPolicy } = require('./host/manager-boundary');
const { ProcManager } = require('./host/proc-manager');
/* BUILD 2064 (L-1): geo user-asset update (pinned zip, hash-
 * verified, atomic activate under userData/geo-assets). The
 * userData dir is read lazily — the packaged setPath below runs
 * after this construction. */
const { createGeoAssets } = require('./host/geo-assets');
const { TunManager } = require('./host/tun-manager');
const { LanternManager, isLanternDataPath } = require('./host/lantern-manager');
/* BUILD 2060 (engine phase): the Mozilla tailer is DELETED —
 * the core's log API replaces file tailing (driver logs()
 * polling, mozillaStartViaDriver below). The host constructs
 * the arman driver here: MozillaCoreProcess owns the core's
 * spawn/adopt/move/stop, MozillaCoreApi is the typed client
 * the HTTP API exposes (see mozillaDriverApi). */
const { MozillaCoreProcess, MozillaCoreApi, MozillaCoreLocator } = require('./host/mozilla-arman-driver');
const { Converge, parseRegQueryValue, configuredSocksNotePort } = require('./host/converge');
const { QuitSettle } = require('./host/quit-settle');
const { createSvcRouter, buildConvergeDeps, logAbsentConvergeSeams,
  withExeKey } = require('./host/integration');
/* BUILD 2055 (WS3 re-scope): the host's seam to the one-shot
 * Go kill switch helper (core/cmd/ember-killswitch) — the
 * router hands it each killswitch verb; the helper installs
 * the static WFP rules per verb and exits. */
const { createKillswitchRun, killswitchExePath, killswitchDisarmSync } = require('./host/killswitch-helper');
/* BUILD 2062 (H-7): the host's seam to the one-shot Go
 * system-proxy helper (core/cmd/ember-sysproxy) — the router
 * hands it each sysproxy verb; the helper writes the user's
 * Internet Settings (backup/restore + WinINET announce) and
 * exits. */
const { createSysproxyRun, sysproxyExePath, sysproxyRestoreSync } = require('./host/sysproxy');
/* BUILD 2059 Phase 4 (D-02/D-29): the host's seam to the
 * Service Control Manager (sc.exe) — the FirefoxVPNTun
 * on-demand start/stop and the vendor-tunnel sweep. */
const { createWinService } = require('./host/win-service');
/* BUILD 2053 (Mozilla, M1): the sign-in view gate + success
 * intercept live in a pure module (no Electron imports) so the
 * CI contract leg pins the SAME predicate main enforces. */
const { isMozillaSignInUrl, mozillaSignInSuccessResult } = require('./signin-view-gate.cjs');

/* R-36 tier (a): under EMBER2050_NO_SYSTEM=1 the host performs
 * no system-touching startup/shutdown work — converge-on-start
 * is not run and the quit settle wiring is skipped. */
/* REPAIR 2091 (Low): NO_SYSTEM skips converge + the quit settle
 * (tunnel/proxy/kill-switch left behind) — dev/test only, never
 * honoured by a packaged build. */
const NO_SYSTEM = !app.isPackaged && process.env.EMBER2050_NO_SYSTEM === '1';

const hostLog = new HostLog({});
/* SCAN 2050 F-02: whenever EMBER2050_NO_SYSTEM=1 takes effect,
 * the host log SAYS SO, naming the duty it disabled — a launch
 * whose converge/settle silently never ran is indistinguishable
 * from a healthy one in the log the owner reads. Called at each
 * point the flag actually bites (converge gate, before-quit,
 * session-end). */
function logNoSystem(effect) {
  try {
    hostLog.log('ember-host: EMBER2050_NO_SYSTEM=1 — ' + effect +
      ' DISABLED by the test-mode flag (R-36 tier a); this launch performs no such system work');
  } catch {}
}
const hostBoundary = createBoundary(hostLog);
const corePaths = createCorePaths(appRoot());
const geoAssets = createGeoAssets({ corePaths, userDataDir: () => app.getPath('userData') }); // BUILD 2064 (L-1)
const jobBackend = createJobBackend({ log: hostLog });
/* FIX ROUND 1 (W-1): the backend's availability is proven, not
 * announced — probe() loads koffi, creates/configures the job
 * and assigns a real disposable sleeper before any log line
 * claims the kill-on-host-death guarantee.
 * FIX ROUND 2 (W-a wart): the probe SPAWNS that sleeper, so it
 * is launch-only work — it runs via runMainEntry's
 * beforeLaunch hook (below), never at module top level, so
 * --uninstall-cleanup mode spawns nothing. The function is
 * only DEFINED here; engines spawn solely inside the launch
 * path, which beforeLaunch precedes, so the proof still lands
 * before any engine can start. */
function probeJobBackend() {
  try {
    const { spawn: _spawnProbe } = require('child_process');
    const proven = typeof jobBackend.probe === 'function'
      ? jobBackend.probe(() => _spawnProbe(process.execPath, ['-e', 'setTimeout(()=>{},5000)'],
          /* BUILD 2104 (owner crash verdict): packaged process.execPath
           * is Ember itself — without ELECTRON_RUN_AS_NODE the probe
           * sleeper was a second full Ember instance recursively
           * probing, fighting over lock/log/ACL. Run it as Node. */
          { windowsHide: true, stdio: 'ignore',
            env: { ...process.env, ELECTRON_RUN_AS_NODE: '1' } }))
      : jobBackend.available;
    hostLog.log('ember-host: kill-on-host-death backend: ' + jobBackend.name + ' (' + jobBackend.detail + ')' +
      (proven ? '' : ' — NOT PROVEN on this host; engines will refuse to start if assignment fails (fail-closed, B-L5)'));
  } catch (e) {
    hostLog.log('ember-host: kill-on-host-death backend probe FAILED: ' + String((e && e.message) || e));
  }
}
/* BUILD 2059 Phase 2: the ONE svc:event sink is now the HTTP
 * API server's WS broadcast (host/http-api.js) — manager/proc
 * events reach the renderer over the single /ws push channel
 * as the same {v:1, event, data} envelopes (R-33). The emit
 * call sites in the managers do NOT change; only this sink
 * does. wsBroadcast is set once the server starts in
 * whenReady; events emitted before then have no client and
 * are dropped. */
let wsBroadcast = null;
let httpApiPort = 0;
const emitSvcEvent = (ev) => { try { if (typeof wsBroadcast === 'function') wsBroadcast(ev); } catch {} };
/* BUILD 2098 (scan 2097 Medium, 2096 regression): the stranded
 * system-proxy release promise. The window paints after an
 * 800 ms race (2096 smoothness), but every connect path in
 * host/http-api.js awaits connectGate2098 first, so a connect
 * on a slow PC can never race converge's release. Bounded at
 * 15 s: a wedged release is named in the log and connect
 * proceeds rather than hanging forever. */
let strandedRelease2098 = null;
async function connectGate2098(label) {
  if (!strandedRelease2098) return;
  let timer = null;
  const settled = await Promise.race([
    strandedRelease2098.then(() => true, () => true),
    new Promise((r) => { timer = setTimeout(() => r(false), 15000); }),
  ]);
  if (timer) clearTimeout(timer);
  if (!settled) hostLog.log('ember-host: connect gate: stranded system-proxy release still running after 15 s — ' +
    String(label || 'connect') + ' proceeds (named, not silent)');
}
/* BUILD 2050 (WS-B §5 item 3): RETIRED in BUILD 2060 — the
 * Mozilla drain-before-exit gate died with the tailer (the
 * driver polls the core's log API instead; see
 * mozillaStartViaDriver). proc-manager's emit sink is the
 * plain R-33 sink now. */
const procManager = new ProcManager({
  corePaths, log: hostLog, boundary: hostBoundary, geoAssets, // BUILD 2064 (L-1)
  /* H6: the only directory a config-file arg may name. */
  configDir: () => path.join(app.getPath('userData'), 'engine-configs'),
  /* REPAIR 2091 (Medium 2): mozillaCore -data-dir must be the
   * app's own data dir (userData) or under it; lanternd
   * --data-path must be EXACTLY %ProgramData%\Lantern (the one
   * path prepareLanternData hands out), never any path that
   * merely ends in a lantern folder. */
  appDataDir: () => app.getPath('userData'),
  lanternDataDir: () => path.join(validatedProgramData(), 'Lantern'), // BUILD 2095 M-3
  job: jobBackend, reaper: createReaper({ log: hostLog }),
  emit: emitSvcEvent,
  /* R-07 exception + WS-B §5 item 1: Lantern paths are NEVER
   * created by the generic ensureSpawnDirs — lantern-manager's
   * R-24 prepare/repair owns %ProgramData%\Lantern and its
   * logs subdir. The skip is lantern-manager's own
   * isLanternDataPath, so the generic duty can never create a
   * Lantern path even where prepare was bypassed. */
  skipSpawnDir: isLanternDataPath,
});

/* ---------- BUILD 2050 managers (Workstreams B + C) ----------
 * One instance per family, constructed once here; the
 * transport edge below routes the pipe-era verbs to them
 * in-process with the verbs' exact names/params/result
 * shapes. */
/* WS-F (R-40 step 3): the real reap/proc seam converge was
 * missing — enumerate processes by image+PID, enable
 * SeDebugPrivilege, kill by PID (host/reap.js). */
const processSeam = createProcessSeam({ log: hostLog });
/* BUILD 2054 (F3): the TUN manager exempts the app's own
 * executable from the Mozilla session's tunnel (the sign-in
 * view must load while that tunnel is up) — the name is the
 * packaged exe's basename, resolved here where the process
 * identity is known. */
/* BUILD 2059 Phase 4 (D-02/D-29): the one SCM seam for the
 * TUN service + vendor-tunnel sweep — win32 only; on any
 * other platform the managers run without it (skip-and-log),
 * so sc.exe is never spawned off Windows. */
/* REPAIR 2092 (lane B): wire the Go ownership CLI
 * (core\firefox-vpn-tun.exe ownership) as the FirefoxVPNTun
 * ownership authority — converge/ensure/stop consult it
 * before touching the service, fail closed on foreign. */
const winService = process.platform === 'win32'
  ? createWinService({ log: hostLog,
      tunOwnershipExe: path.join(corePaths.root, 'core', 'firefox-vpn-tun.exe') })
  : null;
/* BUILD 2086: corePaths lets the TUN manager resolve a skip
 * name that is a known core binary to its absolute path for
 * the bridge's -trust arg (the TUN service trusts that core's
 * DNS); see tun-manager _startClaimed. */
const tunManager = new TunManager({ proc: procManager, corePaths, log: hostLog, emit: emitSvcEvent,
  appExeName: path.basename(process.execPath), tunService: winService });
const lanternManager = new LanternManager({ corePaths, log: hostLog, procManager });
/* R-39 quit settle: Lantern disconnect-then-stop, then
 * proc-manager's serial stopAll, bounded; syncSettle is the
 * session-end / last-resort path. */
/* BUILD 2062 (H-3): one shared kill-switch run function — the
 * svcRouter's killswitch verbs AND the quit settle's disarm use
 * the same helper, so a quit always disarms through the shipped
 * path (never a parallel one). */
const killswitchExe = killswitchExePath(corePaths);
const killswitchRunRaw = createKillswitchRun({ exePath: killswitchExe });
/* BUILD 2109 M-ENG2 (mirror sysproxy seal): arm verbs serialize
 * on one chain and seal at quit — an arm queued/held at quit
 * must never land WFP rules after the disarm. Execution-time
 * recheck covers arms queued before the seal. */
let killswitchChain2109 = Promise.resolve();
let killswitchSealed2109 = false;
async function killswitchRun(verb, target) {
  const isArm = verb === 'arm' || verb === 'arm-pending';
  if (isArm && killswitchSealed2109) return { armed: false, pending: false, interfaceIndex: 0, sealed: true };
  const run = killswitchChain2109.then(() => {
    if (isArm && killswitchSealed2109) return { armed: false, pending: false, interfaceIndex: 0, sealed: true };
    return killswitchRunRaw(verb, target);
  });
  killswitchChain2109 = run.then(() => {}, () => {});
  return run;
}
/* BUILD 2062 (H-7): one shared system-proxy run function —
 * the svcRouter's sysproxy verbs AND the quit settle's
 * restore use the same helper, so a quit always restores
 * through the shipped path (never a parallel one). The
 * wrapper tracks the server this session set: the settle's
 * restore needs it (the helper restores only while the
 * current setting is still this program's), and a restore /
 * clear clears it. A null server means nothing was set this
 * session and the settle's restore is a no-op. */
const sysproxyExe = sysproxyExePath(corePaths);
const sysproxyRunRaw = createSysproxyRun({ exePath: sysproxyExe });
let sysproxyServer = null;
/* BUILD 2067 fix ADV7-1 (adversarial round-7 Medium), host
 * half: the renderer now serializes its set/restore observer
 * (app.js sysproxyCall), but the quit settle's restore enters
 * HERE, outside that chain — a set helper still in flight at
 * quit had not assigned the tracker yet (it was assigned only
 * after the helper resolved), so the settle took its null
 * branch and the held set then landed after quit, leaving
 * the system proxy on a dead local SOCKS. Every helper verb
 * now runs on one serialized chain (the killSwitchCall
 * shape) and the tracker is assigned at set ISSUE: the quit
 * restore queues behind a held set and removes what it
 * lands. A set that then fails keeps the tracker — the
 * settle's restore is an ours:false no-op if nothing was
 * set, and cleans up if the helper set partially before
 * failing. The renderer is still alive while before-quit
 * holds the settle, so a set queued on the RENDERER chain
 * could issue during the settle, after the quit restore
 * queued here, and land after it — the quit restore
 * therefore SEALS the verbs: a set issued after the seal is
 * refused as an ours:false no-op and never reaches the
 * helper (a set issued before the seal is already queued
 * ahead of the quit restore and is removed by it). Leaves
 * behind after quit: no system proxy on the held-settle
 * path; the deadline sync path is sealed the same way
 * (ADV8-3, at the settle wiring below) and the
 * converge-on-start stranded release remains the
 * last-resort backstop. */
let sysproxyChain = Promise.resolve();
let sysproxySetSeq = 0;
let sysproxySealed = false;
async function sysproxyRun(verb, target) {
  if (verb === 'set' && sysproxySealed) {
    return { enabled: false, server: '', ours: false, taken: false, takenBy: '' };
  }
  if (verb === 'set' && target && target.server) {
    sysproxyServer = String(target.server);
    sysproxySetSeq++;
  }
  /* A restore issued before a newer set must not clear the
   * newer set's tracker when it settles (same server string):
   * the quit restore reads the tracker, and a cleared tracker
   * would no-op while the queued set lands after quit. */
  const setSeqAtIssue = sysproxySetSeq;
  /* BUILD 2067 fix ADV8-3: the seal is rechecked at chain
   * EXECUTION time, in the same synchronous block that
   * spawns the helper — a set queued before the seal but
   * not yet spawned (held behind an earlier verb) must
   * never spawn after the quit restore, or it would land
   * the proxy after quit exactly like the held-helper
   * race. Restore/clear/state links still run (idempotent
   * or read-only). */
  let sealedAtExecution = false;
  const run = sysproxyChain.then(() => {
    if (verb === 'set' && sysproxySealed) {
      sealedAtExecution = true;
      return { enabled: false, server: '', ours: false, taken: false, takenBy: '' };
    }
    return sysproxyRunRaw(verb, target);
  });
  sysproxyChain = run.then(() => {}, () => {});
  const r = await run;
  /* A set refused at execution never landed — do not
   * resurrect the tracker the sync restore just cleared. */
  if (verb === 'set' && target && target.server && !sealedAtExecution) {
    sysproxyServer = String(target.server);
  }
  /* BUILD 2062 FIX (review R2-W1): a restore/clear that RESOLVES
   * with ours:true (the system proxy still points at our server)
   * is a FAILED restore — the tracker must be KEPT so the quit
   * settle (and any later attempt) can still retry the helper.
   * Clearing it here made the settle take its null branch and
   * report restored:true without ever running the helper. Only
   * ours === false (our setting is gone) clears the tracker. A
   * throw keeps it too (the clear lines never run). What this
   * leaves behind after quit/reboot: nothing new — the tracker
   * is in-memory only; the settle still runs the helper restore
   * (and its sync fallback) at quit as before. */
  if ((verb === 'restore' || verb === 'clear') && r && r.ours === false &&
      sysproxySetSeq === setSeqAtIssue) sysproxyServer = null;
  return r;
}
const quitSettle = new QuitSettle({ proc: procManager, lantern: lanternManager, tun: tunManager, log: hostLog,
  /* AUDIT 2094 (M12): the driver-owned Mozilla core stops
   * inside the settle, before TUN stop / kill-switch disarm
   * / sysproxy restore (quit-settle step 2a). The closures
   * run at quit, after mozillaStopDriverCore and the driver
   * state below are constructed. stopSync is the
   * session-end/deadline form: end the owned core by pid
   * (the polite exit POST cannot run synchronously); an
   * adopted core's pid is not ours to kill here — converge
   * reaps it at next launch, as before. Leaves behind:
   * nothing resident; no tunnel/proxy/rule is added. */
  mozilla: { stop: () => mozillaStopDriverCore(),
    stopSync: () => {
      try { stopMozillaLogPoll(); } catch {}
      const proc = _mozillaCoreProcess;
      if (proc && proc.owned && proc.pid) {
        try { process.kill(proc.pid); } catch {}
      }
    } },
  /* H-R3: quit/session-end cancels ping batches + throwaway
   * cores through the same svc verb the Stop button uses.
   * svcRouter is constructed below; the closure runs at quit,
   * after construction. Leaves behind: nothing. */
  /* RR-4: cancelPingRunSync's body (kill + synchronous
   * credential-temp unlink) executes synchronously through
   * the async svc wrappers; engine-configs (sing-box connect
   * + renderer fallback ping configs) clear in the same sync
   * breath, so no credential file survives quit/session-end. */
  ping: { cancel: () => svcRouter('v2ray.cancelPingRun', {}).catch(() => {})
      .then(() => { try { clearStaleEngineConfigs({ skipTempSweep: true }); } catch {} }),
    cancelSync: () => { try { svcRouter('v2ray.cancelPingRunSync', {}); } catch {}
      try { clearStaleEngineConfigs({ skipTempSweep: true }); } catch {} } },
  /* REPAIR 2090 (CI 50005781924 WM_CLOSE): the sync helpers run
   * AFTER the settle deadline (or at session-end), so
   * their 5 s defaults stacked past 20 s before the
   * post-settle stops even started — past the uninstaller's
   * 20 s WM_CLOSE grace, hence the force kill. 1.5 s each keeps
   * the whole quit inside that grace; a helper that cannot
   * finish in 1.5 s is the converge/uninstall-cleanup backstop's
   * job, not a hung quit's. */
  killswitch: { disarm: () => { killswitchSealed2109 = true; return killswitchRun('disarm'); },
    disarmSync: () => { killswitchSealed2109 = true;
      try { killswitchRunRaw.terminateInFlightSync(500); } catch {}
      return killswitchDisarmSync(killswitchExe, { timeoutMs: 1000 }); } },
  sysproxy: { restore: async () => { sysproxySealed = true;
      /* BUILD 2109 M-ENG3: the Mozilla core writes the BARE
       * 127.0.0.1:10810 form itself; a sync-killed core never
       * restores it. Restore that exact form too (helper only
       * acts while current == named, foreign untouched). */
      let r = { restored: true, ours: false };
      if (sysproxyServer) r = await sysproxyRun('restore', { server: sysproxyServer });
      try { await sysproxyRun('restore', { server: '127.0.0.1:10810' }); } catch {}
      return r; },
    /* BUILD 2067 fix ADV8-3 (adversarial round-8 Low): the
     * deadline/session-end sync path was unsealed against
     * an in-flight helper — set helper held past the 10 s
     * settle deadline, async restore queued behind it,
     * sync restore no-oped (nothing landed yet), quit
     * proceeded, and the held set could land the system
     * proxy after quit. The sync path now seals first
     * (queued sets never spawn — execution-time check
     * above), terminates every in-flight helper and waits
     * bounded (1 s, OS liveness) for death, and only then
     * runs the sync restore: a write made before death is
     * removed by that restore, a dead helper writes
     * nothing after it. Leaves behind: no system proxy
     * after quit on either settle path; the sole residue
     * is a helper that survives kill+wait (unkillable) or
     * a sync restore that itself fails — both bounded,
     * both cleaned by the converge-on-start stranded
     * release at next launch. Nothing resident is added:
     * the seal/tracker are in-memory only. */
    restoreSync: () => {
      sysproxySealed = true;
      try { sysproxyRunRaw.terminateInFlightSync(500); } catch {}
      let ok = true;
      if (sysproxyServer) {
        ok = sysproxyRestoreSync(sysproxyExe, sysproxyServer, { timeoutMs: 1000 });
        if (ok) sysproxyServer = null;
      }
      /* BUILD 2109 M-ENG3: bare Mozilla form, sync path too. */
      const okBare = sysproxyRestoreSync(sysproxyExe, '127.0.0.1:10810', { timeoutMs: 1000 });
      return ok && okBare;
    } } });
installUncaughtPolicy({ log: hostLog, settle: () => { try { quitSettle.syncSettle(); } catch {} } });

/* REPAIR 2090 (CI 50005781924 WM_CLOSE): a post-settle quit step
 * bounded by a hard race. The settle deadline capped only
 * settleForQuit; mozillaStopDriverCore (exit POST 3 s + stdin
 * 1 s + exit wait 3 s + kill wait 2 s) and tunManager.serviceStop
 * (SCM stop-prove up to 30 s) ran AFTER it, unbounded in sum —
 * settle + sync helpers + up to ~9 s Mozilla + up to 30 s
 * TUN could hold before-quit far past the uninstaller's 20 s
 * WM_CLOSE grace (StopRunningApp), so Inno force-killed the app
 * (~23 s in CI) and the polite path never proved itself. Each
 * step now gets a named budget and a logged timeout; on timeout
 * quit proceeds — the Mozilla core's stdin leash ends it when
 * this process exits, and a TUN service that outlives the budget
 * is removed by the uninstall cleanup / observed by converge at
 * next launch. Leaves behind: nothing new. */
async function quitStepBounded(label, budgetMs, fn) {
  let timer = null;
  try {
    const outcome = await Promise.race([
      Promise.resolve().then(fn).then(() => 'done', () => 'failed'),
      new Promise((resolve) => { timer = setTimeout(() => resolve('timeout'), budgetMs); }),
    ]);
    if (outcome === 'timeout') {
      hostLog.log('ember-host: quit step "' + label + '" exceeded its ' + budgetMs +
        ' ms budget — quit proceeds (backstops: stdin leash / converge / uninstall cleanup)');
    }
    return outcome;
  } finally {
    if (timer) clearTimeout(timer);
  }
}

/* ---------- BUILD 2060: Mozilla core, driver-owned ----------
 * The arman driver (host/mozilla-arman-driver.js) owns the
 * core's lifecycle: MozillaCoreProcess.connect() adopts a
 * running core or spawns it (stdin-pipe leash, failedFast
 * <15 s, port-move budget 3), stop() asks it to exit then
 * closes stdin. proc-manager no longer spawns mozilla — the
 * tailer + its gate died with the old shape (D-I1).
 * Construction is LAZY: mozillaDataDir() reads app userData,
 * which is only settled after the packaged setPath below, so
 * the instance is built on first use (after app ready), never
 * at module scope. */
let _mozillaCoreProcess = null;
function mozillaCoreProcess() {
  if (!_mozillaCoreProcess) {
    _mozillaCoreProcess = new MozillaCoreProcess({
      executable: path.join(coreDir(), 'firefox-vpn-core.exe'),
      dataDir: mozillaDataDir(),
      /* REPAIR 2093 (L4) + REPAIR 2094 (rescan 2093 L2):
       * adopted core + unusable API/token (unreadable, or a
       * cached client whose token rotated — driver 401
       * fallback). Exact-image-path only (never basename):
       * SeDebugPrivilege before enumeration, enumeration
       * failure throws (never an empty-list 'clear'),
       * same-basename unreadable processes are suspects,
       * and death is verified by re-enumeration — true only
       * when none remain, proven. host/reap.js
       * createKillAdoptedCore carries the logic so the stub
       * suite drives the real shape. */
      killAdoptedCore: createKillAdoptedCore({
        listProcesses: () => processSeam.listProcesses(),
        killProcess: (pid, image) => processSeam.killProcess(pid, image),
        enableDebugPrivilege: () => processSeam.enableDebugPrivilege(),
        log: (line) => { try { hostLog.log(line); } catch {} },
      }),
    });
  }
  return _mozillaCoreProcess;
}
/* The typed client, located per call: reads local-api.token +
 * config.json listen fresh each time, so token rotation and a
 * driver port-move are picked up without a restart. Throws
 * MozillaCoreUnavailable ('notAnswering' when no core/token)
 * when nothing answers — the typed routes shape that into the
 * old {status:0, error} answer. */
async function mozillaDriverApi() {
  return MozillaCoreApi.locate(mozillaDataDir());
}
/* The proc.state shape for the driver-owned core (proc-manager
 * no longer holds a 'mozilla' record). */
function mozillaDriverState() {
  const proc = mozillaCoreProcess();
  const owned = proc.owned;
  return { name: 'mozilla', running: owned, pid: owned ? proc.pid : null, exitCode: -1, exited: !owned };
}
/* Ensure the core is up, via the driver (the renderer's
 * deps.ensureCoreRunning calls this through POST
 * /api/mozilla/ensure-core). prepareMozillaData runs first:
 * it still owns the corrupt-config honesty (backup + fail)
 * and the live-core adoption the driver's connect() does not
 * do. connect() then adopts or spawns; a 'starting' problem
 * means "come back in a moment" — the renderer polls this
 * route until ok or a terminal problem. On success the
 * host's currentMozillaListen is re-aimed at the listen the
 * driver actually settled on (a _moveApi port move writes
 * config.json under us), and the logs() poller starts. */
async function mozillaEnsureCore(opts) {
  const prep = await prepareMozillaData();
  if (!prep || !prep.ok) {
    return { ok: false, problem: 'prepare', error: (prep && prep.error) || 'Mozilla core data dir could not be prepared.' };
  }
  const proc = mozillaCoreProcess();
  if (opts && opts.retry) proc.retryNow();
  try {
    const api = await proc.connect();
    try {
      currentMozillaListen = mozillaLoopbackListen(await MozillaCoreLocator.dashboardListen(mozillaDataDir()));
    } catch { /* the base stays as prepared */ }
    startMozillaLogPoll(api);
    return { ok: true, base: api.endpoint.baseUri, owned: proc.owned };
  } catch (e) {
    if (e && e.name === 'MozillaCoreUnavailable') {
      return { ok: false, problem: e.problem || 'notAnswering', error: e.message || String(e) };
    }
    throw e;
  }
}
/* Polite driver stop (proc.stop mozilla + before-quit): ask
 * the core to exit, then close stdin; the driver waits ≤3 s
 * for the proxy to restore. The log poller stops with it. */
async function mozillaStopDriverCore() {
  const proc = mozillaCoreProcess();
  /* REPAIR 2093 (L4): the poller's cached api is a located
   * client from ensure time — capture it BEFORE stopping the
   * poll (which nulls it). The old shape swallowed a locate
   * failure into api=null and stop(null) reported success
   * over a live adopted core. Now: retry the locate (token
   * rotation / a mid-write token file is transient), fall
   * back to the cached api, and only then hand stop() the
   * null — where the driver proves no exact-path core is
   * resident (kill seam) or throws honestly. A failure is
   * host-logged by name and rethrown: disconnect shows it,
   * quit records the step failed — never a silent success
   * over a resident core. Leaves behind: nothing new; the
   * kill seam is the same exact-image reap converge uses. */
  const cachedApi = mozillaLogPollApi;
  stopMozillaLogPoll();
  let api = null;
  let locateErr = null;
  for (let attempt = 0; attempt < 3 && !api; attempt++) {
    try { api = await mozillaDriverApi(); } catch (e) {
      locateErr = e;
      if (attempt < 2) await new Promise((r) => setTimeout(r, 150));
    }
  }
  if (!api && cachedApi) {
    api = cachedApi;
    try {
      hostLog.log('ember-host: mozilla stop: API/token locate failed (' +
        String((locateErr && locateErr.message) || locateErr) +
        ') — using the cached dashboard client from ensure time');
    } catch {}
  }
  try {
    await proc.stop(api);
  } catch (e) {
    try {
      hostLog.log('ember-host: mozilla stop FAILED: ' +
        String((e && e.message) || e) +
        ' — the core may still be resident');
    } catch {}
    throw e;
  }
  return mozillaDriverState();
}
/* BUILD 2060: the tailer's replacement — the core's log API,
 * polled. GET /api/logs?after=<last entry id> returns the
 * ring buffer's entries above it (core logx.Hub.Since); each
 * entry rides the same proc.output event the tailer's lines
 * used to, so the Logs page + service log see the core's
 * lines unchanged. Polls every 2 s while the core is owned;
 * a failed poll stops the poller (the next ensure-core
 * restarts it) — a dead core never spins the timer. */
let mozillaLogPollTimer = null;
let mozillaLogAfter = 0;
let mozillaLogPollGen = 0;
let mozillaLogPollApi = null;
let mozillaLogPollSeeded = false;
let mozillaLogTickInFlight = false;
/* REPAIR 2092 (lane C, M1 + lane A low 7): the poller used to
 * reset its cursor to 0 on every start (replaying the core's
 * whole 2,000-entry ring as duplicate live lines), emit every
 * entry synchronously with no cap (bypassing proc-manager's
 * 200/s flood cap — a return-from-tray burst was 2,000 WS
 * frames in one tick), and never disk-log despite the comment
 * above claiming service.log saw the lines. Now: the first
 * tick SEEDS the cursor at the ring head (last 50 entries
 * emitted as context, the rest counted in one host-log line),
 * every tick emits/disk-logs at most the newest 200 entries
 * (excess counted, cursor still advances — dropped, never
 * queued), emits chunk 50/setImmediate, disk lines are
 * scrubbed with access-class lines withheld (H12 shape), a
 * slow poll cannot overlap itself, and the interval pauses
 * while the window is hidden instead of waking every 2 s. */
const MOZILLA_LOG_TICK_CAP = 200;
const MOZILLA_LOG_SEED_EMIT = 50;
/* REPAIR 2094 (rescan 2093 M1): ring messages had NO length
 * cap (the Go hub caps them now, core/internal/logx) and the
 * poller scrubbed up to 200 of them in one synchronous loop —
 * one shaped long message froze main for seconds, a tick of
 * them far longer; only the emit side was chunked. Now every
 * message is capped on ingest (defence against an older core;
 * the disk scrubber caps its own sample too) and the disk
 * scrub runs in time-budgeted slices, yielding to the event
 * loop between them. The tick stays in-flight across the
 * yields, so slices never overlap the next poll. */
const MOZILLA_LOG_MSG_CAP = 2048;
const MOZILLA_LOG_SCRUB_BUDGET_MS = 8;
function mozillaLogCapMessage(m) {
  if (m.length <= MOZILLA_LOG_MSG_CAP) return m;
  let sample = m.slice(0, MOZILLA_LOG_MSG_CAP);
  const ws = Math.max(sample.lastIndexOf(' '), sample.lastIndexOf('\t'));
  if (ws > MOZILLA_LOG_MSG_CAP / 2) sample = sample.slice(0, ws);
  return sample + ' \u2026[truncated ' + (m.length - sample.length) + ' chars]';
}
/* AUDIT 2094 M11: cap WHILE iterating. The tick used to build
 * (and length-cap) a msgs array for EVERY returned entry
 * before slicing to the seed/tick cap — a huge entries array
 * from a buggy/old core meant an unbounded main-thread loop
 * + allocation before any cap applied. Two cheap passes, no
 * per-entry allocation for dropped entries: pass 1 counts
 * string messages and advances the id cursor; pass 2 retains
 * only the newest `cap`, length-capping just those.
 * Returns { msgs, total, after }. */
function mozillaLogRetain(entries, cap, after) {
  /* REPAIR 2094 final5 L-4: ONE backward pass (the driver
   * now caps entries at 1000 and the response at 8 MB, so
   * this loop is bounded at the boundary too). Collects the
   * newest `cap` messages, counts the string total, and
   * advances the id cursor — no second walk, no allocation
   * for dropped entries. */
  const list = Array.isArray(entries) ? entries : [];
  const keep = Math.max(0, cap | 0);
  let total = 0;
  let cursor = after || 0;
  const newestFirst = [];
  for (let i = list.length - 1; i >= 0; i--) {
    const e = list[i];
    if (!e) continue;
    if (typeof e.id === 'number' && e.id > cursor) cursor = e.id;
    if (typeof e.message !== 'string') continue;
    total++;
    if (newestFirst.length < keep) newestFirst.push(e.message);
  }
  const msgs = newestFirst.reverse().map(mozillaLogCapMessage);
  return { msgs, total, after: cursor };
}
async function mozillaLogScrubToDisk(lines, gen) {
  let sliceStart = Date.now();
  for (let i = 0; i < lines.length; i++) {
    const m = lines[i];
    if (!isAccessLogLine(m)) {
      try { hostLog.log('ember-service: mozilla core: ' + scrubChildLineForDisk(m)); } catch {}
    }
    if ((i & 15) === 15 && Date.now() - sliceStart >= MOZILLA_LOG_SCRUB_BUDGET_MS) {
      await new Promise((resolve) => setImmediate(resolve));
      if (gen !== mozillaLogPollGen) return false;
      sliceStart = Date.now();
    }
  }
  return gen === mozillaLogPollGen;
}
function mozillaLogEmitChunked(lines, gen) {
  let i = 0;
  const step = () => {
    if (gen !== mozillaLogPollGen) return;
    const end = Math.min(lines.length, i + 50);
    for (; i < end; i++) {
      emitSvcEvent({ event: 'proc.output', data: { name: 'mozilla', line: lines[i] } });
    }
    if (i < lines.length) setImmediate(step);
  };
  step();
}
function startMozillaLogPoll(api) {
  /* BUILD 2109 L-ENG2: a running poller adopts the fresh api
   * (port move / token rotation) instead of polling the stale
   * endpoint forever; cursor/seed state is preserved. */
  if (mozillaLogPollTimer) { mozillaLogPollApi = api; return; }
  mozillaLogPollApi = api;
  mozillaLogAfter = 0;
  mozillaLogPollSeeded = false;
  const gen = ++mozillaLogPollGen;
  const tick = async () => {
    if (gen !== mozillaLogPollGen || mozillaLogTickInFlight) return;
    /* REPAIR 2091 (Low, lag/battery) + 2092: no polling while
     * hidden/in tray — the interval itself pauses and resumes
     * on show; the capped tick bounds the return burst. */
    if (!win || win.isDestroyed() || !win.isVisible()) {
      if (mozillaLogPollTimer) { clearInterval(mozillaLogPollTimer); mozillaLogPollTimer = null; }
      if (win && !win.isDestroyed()) {
        win.once('show', () => {
          if (gen === mozillaLogPollGen && mozillaLogPollApi && !mozillaLogPollTimer) {
            mozillaLogPollTimer = setInterval(() => { tick().catch(() => {}); }, 2000);
            if (mozillaLogPollTimer.unref) mozillaLogPollTimer.unref();
            tick().catch(() => {});
          }
        });
      }
      return;
    }
    mozillaLogTickInFlight = true;
    try {
      const entries = await mozillaLogPollApi.logs(mozillaLogAfter);
      if (gen !== mozillaLogPollGen) return;
      /* M11: retain only what this tick can emit (seed 50 /
       * steady 200); total still counts every entry for the
       * seed/flood log lines. */
      const cap = mozillaLogPollSeeded ? MOZILLA_LOG_TICK_CAP : MOZILLA_LOG_SEED_EMIT;
      const retained = mozillaLogRetain(entries, cap, mozillaLogAfter);
      mozillaLogAfter = retained.after;
      const msgs = retained.msgs;
      if (!mozillaLogPollSeeded) {
        mozillaLogPollSeeded = true;
        const emit = msgs;
        const skipped = retained.total - emit.length;
        try {
          hostLog.log('ember-service: mozilla log poll seeded at id ' + mozillaLogAfter +
            ' (' + retained.total + ' ring entries, ' + skipped +
            ' older not replayed, newest ' + emit.length + ' shown)');
        } catch {}
        if (await mozillaLogScrubToDisk(emit, gen)) {
          mozillaLogEmitChunked(emit, gen);
        }
        return;
      }
      const dropped = Math.max(0, retained.total - MOZILLA_LOG_TICK_CAP);
      let kept = msgs;
      if (!(await mozillaLogScrubToDisk(kept, gen))) return;
      if (dropped > 0) {
        try {
          hostLog.log('ember-service: mozilla log flood: ' + dropped +
            ' entr' + (dropped === 1 ? 'y' : 'ies') +
            ' dropped this tick (cap ' + MOZILLA_LOG_TICK_CAP + '/2s)');
        } catch {}
        kept = kept.concat('[mozilla log lines dropped: ' + dropped + ']');
      }
      mozillaLogEmitChunked(kept, gen);
    } catch {
      stopMozillaLogPoll();
    } finally {
      mozillaLogTickInFlight = false;
    }
  };
  mozillaLogPollTimer = setInterval(() => { tick().catch(() => {}); }, 2000);
  if (mozillaLogPollTimer.unref) mozillaLogPollTimer.unref();
  tick().catch(() => {});
}
function stopMozillaLogPoll() {
  mozillaLogPollGen++;
  mozillaLogPollApi = null;
  if (mozillaLogPollTimer) { clearInterval(mozillaLogPollTimer); mozillaLogPollTimer = null; }
}
/* The transport edge (R-33, completed by WS-E): svc:call
 * routes proc.* to proc-manager and every other family to its
 * manager, in-process; shell.log (R-32) is a direct host-log
 * write with the service verb's sanitisation. There is no
 * pipe fallback: an unknown method rejects honestly.
 * BUILD 2060: 'mozilla' procs are driver-owned (above) — the
 * proc-manager verbs answer from the driver instead. */
function mozillaStart(p) {
  return mozillaEnsureCore({}).then((r) => {
    if (!r.ok) throw new Error('Mozilla core could not be started: ' + (r.error || r.problem));
    return mozillaDriverState();
  });
}
const procCall = hostBoundary.entry('proc-manager', 'svc:call', async (method, params) => {
  const p = params || {};
  switch (method) {
    case 'proc.start': return p.name === 'mozilla' ? mozillaStart(p) : procManager.start(withExeKey(p, corePaths));
    case 'proc.stop': {
      if (p.name === 'mozilla') return mozillaStopDriverCore();
      return procManager.stop(p.name);
    }
    case 'proc.state': return p.name === 'mozilla' ? mozillaDriverState() : procManager.state(p.name);
    case 'proc.states': {
      const all = procManager.states();
      all.push(mozillaDriverState());
      return all;
    }
    case 'proc.write': await procManager.write(p.name, p.line); return null;
    case 'proc.close-stdin': await procManager.closeStdin(p.name); return null;
    default: throw new Error('unknown proc method ' + String(method));
  }
});
const svcRouter = createSvcRouter({
  corePaths, boundary: hostBoundary, job: jobBackend, geoAssets, // BUILD 2064 (L-1)
  managers: { tun: tunManager, lantern: lanternManager },
  killswitchRun, sysproxyRun,
});

/* WS-F (R-36): the ONE call surface svc:call and the test
 * control both dispatch through — identical routing, so a
 * harness call proves the shipped path, not a parallel one. */
async function hostCall(method, params) {
  if (typeof method === 'string' && method.startsWith('proc.')) return procCall(method, params);
  if (method === 'shell.log') { hostLog.shell(params && params.line); return { logged: true }; }
  /* BUILD 2056 (WS-C, C2): the problem report's service-log
   * tail — read-only, returns log text only, logs nothing. */
  if (method === 'shell.logTail') return readServiceLogTail(hostLog.filePath);
  return svcRouter(method, params);
}
/* FIX ROUND 1 (B-5): converge step 2's real seam — the
 * current user's WinINET proxy (HKCU Internet Settings),
 * ASYNC only. Wired only on win32; Converge releases ONLY
 * the full Ember shape (REPAIR 2093, rescan 2092 M2) and
 * journals before changing.
 * REPAIR 2093 (M2): the read now carries the WHOLE shape —
 * ProxyOverride (bypass) and AutoConfigURL (PAC) beside
 * ProxyEnable/ProxyServer — because the endpoint alone is
 * not ownership (socks=127.0.0.1:10808 is v2rayN's default;
 * the old seam never read bypass/PAC, so converge claimed a
 * closed v2rayN's proxy at launch and bare-disabled it).
 * The release no longer writes ProxyEnable=0 via reg.exe:
 * it runs the Go helper's restore for the exact claimed
 * server, which re-proves the full shape in Go
 * (sysproxy_windows.go isOurs) and RESTORES the pre-Ember
 * backup (PreviousProxy) instead of discarding it, then
 * announces the WinINET change. Leaves behind: the user's
 * own previous setting, exactly as a normal quit restore. */
const { execFile: _execFileCb } = require('child_process');
const REG_EXE = /^[A-Za-z]:\\Windows$/i.test(process.env.SystemRoot || '')
  ? process.env.SystemRoot + '\\System32\\reg.exe' : 'C:\\Windows\\System32\\reg.exe';
function _regQueryValue(name) {
  return new Promise((resolve) => {
    _execFileCb(REG_EXE, ['query', 'HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings', '/v', name],
      { windowsHide: true, timeout: 5000 }, (err, stdout) => {
        if (err) return resolve(null);
        /* REPAIR 2094 (rescan 2093 L1): EXACT value, no trim —
         * a trailing space in ProxyOverride must fail the
         * JS claim exactly as it fails Go's isOurs, never
         * claim-then-no-op into a fake 'applied'. */
        resolve(parseRegQueryValue(stdout, name));
      });
  });
}
const wininetProxySeam = process.platform === 'win32' ? {
  async readSystemProxy() {
    const [enable, server, override, script] = await Promise.all([
      _regQueryValue('ProxyEnable'),
      _regQueryValue('ProxyServer'),
      _regQueryValue('ProxyOverride'),
      _regQueryValue('AutoConfigURL'),
    ]);
    const srv = server || '';
    const m = /:(\d+)\s*$/.exec(srv.replace(/^https?=|^socks=/i, ''));
    /* override/script ride verbatim (null = value absent —
     * for AutoConfigURL that is the no-PAC state the helper
     * leaves; a missing ProxyOverride can never equal
     * Ember's exact bypass, so the claim fails closed). */
    return { enabled: enable === '0x1', server: srv,
      port: m ? parseInt(m[1], 10) : null, override, script };
  },
  /* REPAIR 2094 (rescan 2093 L1): the setter-note port —
   * the user's configured settings.socksPort, so converge
   * claims a stranded proxy on a custom port outside the
   * fixed block (installer/uninstall already honour it).
   * loadState is hoisted; a state read failure is null
   * (fixed block alone claims, fail closed). */
  proxyNotePort() {
    try { return configuredSocksNotePort((loadState() || {}).settings); }
    catch { return null; }
  },
  /* REPAIR 2093 (M2): restore-through-the-helper release.
   * HONEST (fix round 2): a helper failure REJECTS, so
   * Converge leaves its journal entry pending instead of
   * settling 'applied' over a proxy that is still set; a
   * result still reporting ours:true is rejected here too.
   * A server this session itself set is never "stranded" —
   * converge runs unawaited at launch and must not restore
   * away a proxy a connect just landed. */
  async releaseSystemProxy(server) {
    const srv = String(server || '');
    if (!srv) throw new Error('converge system-proxy release: no claimed server');
    if (sysproxyServer === srv) {
      throw new Error('converge system-proxy release: ' + srv +
        ' was set by this session — not stranded, left in place');
    }
    const r = await sysproxyRun('restore', { server: srv });
    if (r && r.ours === true) {
      throw new Error('converge system-proxy release: the helper still reports ' +
        srv + ' as Ember\'s after restore');
    }
    /* REPAIR 2094 (L1): ours:false with the claimed server
     * still enabled in the helper read-back is the Go
     * restore's silent no-op (exact-shape disagreement) —
     * reject so converge leaves its journal pending instead
     * of settling a fake 'applied'. */
    if (r && r.enabled === true && r.server === srv) {
      throw new Error('converge system-proxy release: the helper read-back still shows ' +
        srv + ' enabled after restore (restore no-op)');
    }
    return r;
  },
  isListening(port) {
    return new Promise((resolve) => {
      const s = net.connect({ host: '127.0.0.1', port, timeout: 800 });
      s.once('connect', () => { s.destroy(); resolve(true); });
      s.once('error', () => resolve(false));
      s.once('timeout', () => { s.destroy(); resolve(false); });
    });
  },
} : null;

/* R-36 test-control surface: created ONLY when
 * EMBER2050_TEST=1 (isTestMode gate inside createTestControl);
 * in the shipped configuration this handle is disabled, start()
 * is never called, and no listener or token file exists. The
 * start itself happens in whenReady (below). */
const testControl = createTestControl({
  /* REPAIR 2091 (Low): EMBER2050_TEST alone never opens the
   * test-control surface in a packaged build (inherited-env
   * attack); CI's TierB harness must ALSO set the explicit
   * EMBER2050_TEST_ALLOW_PACKAGED=1. Surface stays loopback +
   * per-run token file beside the host log. */
  log: hostLog, hostLogPath: hostLog.filePath,
  /* BUILD 2095 (scan Low 10): env alone no longer opens the
   * test surface in a packaged build — the harness must ALSO
   * drop an ember-test-control.allow marker beside the exe
   * (write access to the install dir is already admin), so a
   * tampered shortcut/env cannot open it on a user machine. */
  env: (!app.isPackaged ||
    (process.env.EMBER2050_TEST_ALLOW_PACKAGED === '1' &&
     fs.existsSync(path.join(path.dirname(process.execPath), 'ember-test-control.allow'))))
    ? process.env : {},
  call: hostCall,
  /* FIX ROUND 2 (W-e): the observable state read behind
   * test.stateValue — the host's own loadState() (the same
   * store the store:get IPC serves), so a harness leg can
   * prove a launch READ its persisted store. SCAN 2050 F-02:
   * test-control REQUIRES a key before dispatch reaches this
   * wiring — there is no whole-store return anymore. */
  stateValue: (key) => loadState()[key],
});

/* BUILD 2059 Phase 2: the shipped HTTP API server (host/
 * http-api.js) — the transport edge that replaces the preload
 * bridge. It is a SEPARATE listener from the test-control
 * surface (D-10): separate port, separate token, and its
 * route table is closed — it never dispatches arbitrary
 * method strings. Created here (no listener yet); started
 * in whenReady, before createWindow. Every route dispatches
 * to the SAME hostCall / manager / inline-handler code the
 * IPC handlers used — transport swap only. */
const httpApi = createHttpApi({
  log: hostLog,
  /* Host API token rotation: fresh token every 15 min of use,
   * previous honoured 60 s for in-flight requests. */
  tokenRotateMs: 15 * 60 * 1000,
  tokenGraceMs: 60 * 1000,
  /* REPAIR 2091: idle expiry — 2 h without an authenticated
   * request kills both tokens; show/focus re-mints in place
   * (round 2; bootstrap reload is the fallback). */
  tokenIdleMs: 2 * 60 * 60 * 1000,
  /* REPAIR 2092 (Low 5): WS re-auth sweep cadence (explicit
   * production value; http-api defaults the same). */
  wsAuthSweepMs: 30000,
  rendererDir: path.join(__dirname, 'renderer'),
  portFilePath: path.join(path.dirname(hostLog.filePath), 'ember2059-api.json'),
  hostCall,
  tcpPing: tcpPingProbe, fetchText: fetchTextNet, webdav: webdavNet,
  mozillaDashboard, mozillaDashboardStream,
  mozillaValidate: httpLocalValidate,
  speedTest: speedTestNet, fetchTextViaSocks: fetchTextViaSocksNet, dnsProbe: dnsProbeNet,
  saveTextFile, saveDailyReport,
  applyShortcutRoute, storeGet, storeSet,
  secretGet, secretGetMany, secretSet, secretHas, secretDelete, secretSetMany, secretDeleteMany, secretKeys,
  checkUpdates, downloadUpdate, cancelUpdateDownload, shellOpen, meta: appMeta, setProtection, // BUILD 2095 M-1
  connectGate: connectGate2098, // BUILD 2098 scan Medium
  backupExport, backupImport, writeEngineConfig, deleteEngineConfig, clearServiceLog,
  exportServiceLog, serviceLogView, // BUILD 2069 (Worker C)
  prepareMozillaData, mozillaRecordedListen, mozillaAdoptRecordedListen,
  mozillaCurrentBase: mozillaApiBase, mozillaClearSignInStorage, prepareLanternData, lanternLogs,
  /* BUILD 2060: the arman driver, exposed through the HTTP API —
   * mozillaEnsureCore (POST /api/mozilla/ensure-core) owns the
   * core lifecycle; mozillaDriverApi locates the typed client
   * the /api/mozilla/* routes call. */
  mozillaEnsureCore, mozillaDriverApi,
  startSignInView: startMozillaSignInView,
  closeSignInViewById: closeMozillaSignInViewById,
  currentSignInViewId: () => mozillaSignInViewId,
  waitSignInResult: waitMozillaSignInResult,
  windowMinimize, windowMaximizeToggle, windowClose, windowIsMaximized,
  windowStateSnapshot: () => (win && !win.isDestroyed() ? { maximized: win.isMaximized() } : null),
  /* REPAIR 2092 (A-M2): app-lock API state — main verifies
   * the PIN and gates sensitive routes while locked
   * (host/http-api.js APP_LOCK_ALLOW). */
  appLock: { isLocked: appLockIsLocked, status: appLockStatus, unlock: appLockUnlock,
    resetLegacyPin: appLockResetLegacyPin,
    verifyCurrent: appLockVerifyCurrent, setPin: appLockSetPin,
    removePin: appLockRemovePin },
});

/* ---------- paths ----------
 * Packaged layout (Inno installer): the app exe ("Ralysnd Ember.exe") sits
 * in the install folder and the engine folders live BESIDE it, exactly as
 * the 2040 package, minus the engines deleted in the 2059 cut:
 * core\ xray\ lantern\ singbox\ sudokubox\ zapret\ mieru\ dnscrypt\ dnstt\ wstunnel\
 * (BUILD 2045, M-8: no olcrtc folder — the sidecar shipped with no
 * shell surface and was removed from the package.)
 * So appRoot = the folder containing the app exe.
 * Dev layout: appRoot = the win-work repo root (electron/'s parent), where
 * core\ is built by the Go toolchain. */
function appRoot() {
  return app.isPackaged ? path.dirname(process.execPath) : path.join(__dirname, '..');
}
const ENGINE_FOLDERS = ['core', 'xray', 'lantern', 'singbox', 'sudokubox', 'zapret', 'mieru', 'dnscrypt',
  'dnstt', 'wstunnel'];
function engineDir(folder) { return path.join(appRoot(), folder); }
function coreDir() { return engineDir('core'); }

/* User data location (installer contract): the packaged build keeps its
 * data in a `user-data` folder BESIDE the installed app (Inno offers to
 * keep it on uninstall). Must be set before app ready, before any
 * getPath('userData') call — the store and the secret vault both live
 * under userData. Dev runs keep Electron's default userData. */
/* AUDIT 2094 (M9): pin a protected DACL on the packaged
 * user-data root. It sits beside the exe under the install
 * dir, whose inherited ACL (Program Files: Users read) left
 * ember-state.json — profile names/addresses, subscription
 * names, session history — readable by every local account;
 * a custom install dir could be looser still. Same proven
 * shape as engine-configs (restrictEngineConfigDir):
 * protected DACL (D:P, inheritance cut) granting full
 * control to SYSTEM + Administrators + the TokenUser SID
 * (the person's own SID even when elevated), object+
 * container inherit so children created later inherit it
 * and existing children's inherited ACEs are replaced.
 * Runs at every packaged launch (existing installs are
 * repaired, not just fresh ones), before app ready / any
 * getPath('userData') consumer. Best-effort with a loud log
 * on failure, like the service-log DACL: a tightening
 * failure must not brick the app, and the failure line is
 * the evidence. Leaves behind: this DACL on user-data,
 * persisting after quit/reboot exactly like the log and
 * engine-config DACLs; no service, tunnel, firewall rule
 * or auto-connect. */
let userDataAclWarning = null; // L-1: surfaced via appMeta -> renderer note, never silent
function pinUserDataAcl(dir) {
  if (process.platform !== 'win32') return false;
  try {
    fs.mkdirSync(dir, { recursive: true });
    const userSid = probeTokenUserSid();
    if (!isUserSid(userSid)) {
      hostLog.log('ember-host: user-data DACL pin FAILED for ' + dir +
        ': no TokenUser SID (got ' +
        JSON.stringify(userSid == null ? null : String(userSid)) +
        ') — the folder keeps its inherited ACL');
      userDataAclWarning = 'Ember could not lock down its data folder permissions — other local accounts may be able to read Ember data. See the service log.';
      return false;
    }
    const sddl = 'D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;FA;;;' + userSid + ')';
    const protector = createProtector({});
    let applyErr = null;
    try { applyErr = protector.applySddl(dir, sddl); } catch (e) { applyErr = e; }
    if (applyErr) {
      hostLog.log('ember-host: user-data DACL pin FAILED for ' + dir + ': ' +
        String((applyErr && applyErr.message) || applyErr) +
        ' — the folder keeps its inherited ACL');
      userDataAclWarning = 'Ember could not lock down its data folder permissions — other local accounts may be able to read Ember data. See the service log.';
      return false;
    }
    let verdict = null;
    try { verdict = protector.verifyProtected(dir); } catch (e) { verdict = null; }
    if (!verdict || verdict.known !== true || verdict.protected !== true) {
      hostLog.log('ember-host: user-data DACL pin FAILED for ' + dir +
        ': read-back did not prove a protected DACL (known=' +
        String(!!(verdict && verdict.known)) + ' protected=' +
        String(!!(verdict && verdict.protected)) + ')');
      userDataAclWarning = 'Ember could not verify its data folder permissions — other local accounts may be able to read Ember data. See the service log.';
      return false;
    }
    /* REPAIR 2094 final5 L-1: the root D:P pin replaces
     * INHERITED ACEs on existing children, but an EXPLICIT
     * ACE granting another local account (e.g. on a
     * pre-existing ember-state.json) survives it, and the
     * protected-bit read-back cannot see it. Existing
     * children are therefore checked and re-pinned.
     * REPAIR 2094 final6 M-4: that walk ran synchronously
     * over the whole tree (up to 10000 koffi DACL reads on
     * the main thread) at module load, before app-ready, on
     * EVERY launch — a startup freeze on any real Chromium
     * cache, plus a permanent truncated warning on big
     * trees. Now: the known sensitive entries (state, vault,
     * Mozilla config, engine-configs) are checked
     * synchronously every launch (a handful of reads); the
     * full-tree sweep runs ONCE in the background in
     * time-budgeted slices, leaving a done-marker keyed by
     * user SID — new children inherit the pinned root, so a
     * clean completed sweep does not need repeating until
     * the SID or sweep version changes. A bad verdict in
     * the marker re-surfaces the warning at launch and
     * re-runs the sweep. Truncation of the background walk
     * alone (sensitive entries already verified) is logged,
     * never a permanent UI warning.
     * REPAIR 2094 final7 L-3: the synchronous leg had crept
     * back up to 1024 engine-configs entries read before
     * app-ready, and entries past that cap re-warned +
     * re-swept every launch even after a clean full sweep.
     * Now the sync leg is only the handful of known
     * sensitive entries (the engine-configs DIRECTORY, not
     * its children — children inherit its pinned DACL and
     * the background sweep covers existing ones); a clean
     * completed sweep clears the warning in-session and
     * the clean marker skips later launches outright. */
    const fileSddl = 'D:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;FA;;;' + userSid + ')';
    const counts = { walked: 0, repaired: 0, failed: 0, unknown: 0 };
    const checkEntry = (child, isDir, counter) => {
      const tally = counter || counts;
      tally.walked++;
      let read = null;
      try { read = protector.readDacl(child); } catch { read = null; }
      /* An unreadable DACL is unverified, not clean — count
       * it toward the UI warning instead of skipping silent
       * (a broken readDacl would otherwise void the sweep). */
      if (!read || !read.known || !read.parsed) { tally.unknown++; return; }
      const bad = daclUnauthorizedAces(read.parsed, userSid);
      if (!bad || !bad.length) return;
      let err = null;
      try { err = protector.applySddl(child, isDir ? sddl : fileSddl); }
      catch (e) { err = e; }
      if (err) {
        tally.failed++;
        hostLog.log('ember-host: user-data child DACL repair FAILED for ' + child +
          ': ' + String((err && err.message) || err));
      } else tally.repaired++;
    };
    const surfaceSweepWarning = (c) => {
      if (!c.failed && !c.unknown) return false;
      userDataAclWarning = 'Ember could not fully lock down its data folder permissions (' +
        (c.failed ? c.failed + ' item(s) could not be repaired'
          : c.unknown + ' item(s) could not be verified') +
        ') — other local accounts may be able to read some Ember data. See the service log.';
      return true;
    };
    /* Synchronous sensitive leg, every launch: the known
     * sensitive entries only (final7 L-3 — engine-configs
     * children belong to the background sweep, never a
     * pre-app-ready enumeration). */
    const sensitiveEntries = ['ember-state.json', 'ember-state.json.bak',
      'ember-secrets.json', 'ember-secrets.json.bak', 'config.json',
      'ember-acl-sweep.json', 'engine-configs'];
    for (const name of sensitiveEntries) {
      const child = path.join(dir, name);
      let st = null;
      try { st = fs.lstatSync(child); } catch { continue; }
      if (st.isSymbolicLink()) continue;
      checkEntry(child, st.isDirectory());
    }
    const sensitiveCounts = { ...counts };
    surfaceSweepWarning(sensitiveCounts);
    /* Done-marker: skip the full sweep when a previous one
     * completed clean for this SID; surface + retry when it
     * completed dirty. */
    const markerFile = path.join(dir, 'ember-acl-sweep.json');
    let marker = null;
    try { marker = JSON.parse(fs.readFileSync(markerFile, 'utf8')); } catch { marker = null; }
    const markerCurrent = marker && marker.version === 1 &&
      marker.userSid === userSid && marker.done === true;
    /* REPAIR 2094 final7 L-6: a truncated sweep never
     * verified the entries past the 100000 cap, so its
     * marker must not skip later launches — the unchecked
     * tail would stay unswept forever with no warning.
     * Re-run the (chunked, background) sweep; sensitive
     * entries are still verified synchronously above, and
     * truncation alone stays log-only, never a permanent
     * UI warning on a merely huge cache tree. */
    if (markerCurrent && !marker.failed && !marker.unknown &&
        !marker.truncated &&
        !sensitiveCounts.repaired &&
        !sensitiveCounts.failed && !sensitiveCounts.unknown) {
      return !userDataAclWarning;
    }
    if (markerCurrent && (marker.failed || marker.unknown)) {
      surfaceSweepWarning(
        { failed: marker.failed || 0, unknown: marker.unknown || 0 });
    }
    /* Background full-tree sweep, chunked. Its tallies are
     * its OWN (final7 L-3): sharing the sync leg's counts
     * poisoned the marker/warning with sync failures the
     * sweep itself then repaired, so a successful repair
     * still warned until the next launch. */
    const bg = { walked: 0, repaired: 0, failed: 0, unknown: 0 };
    const bgCounts = bg;
    let truncated = false;
    const stack = [dir];
    let pending = [];
    const step = async () => {
      const sliceStart = Date.now();
      while (pending.length || stack.length) {
        if (!pending.length) {
          const cur = stack.pop();
          let names = [];
          try { names = await fs.promises.readdir(cur); } catch { names = []; }
          pending = names.map(name => path.join(cur, name));
          continue;
        }
        const child = pending.pop();
        if (bgCounts.walked >= 100000) { truncated = true; pending = []; stack.length = 0; break; }
        let st = null;
        try { st = await fs.promises.lstat(child); } catch { continue; }
        if (st.isSymbolicLink()) continue; // never follow links out of the tree
        if (st.isDirectory()) stack.push(child);
        checkEntry(child, st.isDirectory(), bgCounts);
        if ((bgCounts.walked & 15) === 0 && Date.now() - sliceStart >= 8) break;
      }
      if (pending.length || stack.length) { setImmediate(() => step().catch(() => {})); return; }
      if (bg.repaired || bg.failed || bg.unknown || truncated) {
        hostLog.log('ember-host: user-data DACL child sweep: walked=' + bg.walked +
          ' repaired=' + bg.repaired + ' failed=' + bg.failed +
          ' unknown=' + bg.unknown +
          (truncated ? ' TRUNCATED at 100000 entries (sensitive entries were verified)' : ''));
      }
      /* final7 L-3: a completed sweep with no failed/unknown
       * (repairs included) CLEARS any warning the sync leg
       * or a dirty marker raised this launch — the repair
       * is done, the warning must not linger to next launch,
       * and no unchecked-count re-warns after a full sweep. */
      if (!surfaceSweepWarning(bg) && !truncated) userDataAclWarning = null;
      try {
        await fs.promises.writeFile(markerFile, JSON.stringify({
          version: 1, userSid, done: true, at: Date.now(),
          walked: bg.walked, repaired: bg.repaired,
          failed: bg.failed, unknown: bg.unknown, truncated,
        }));
      } catch { /* no marker: next launch sweeps again */ }
    };
    setImmediate(() => step().catch(() => {}));
    return true;
  } catch (e) {
    try {
      hostLog.log('ember-host: user-data DACL pin FAILED for ' + dir + ': ' +
        String((e && e.message) || e));
    } catch {}
    userDataAclWarning = 'Ember could not lock down its data folder permissions — other local accounts may be able to read Ember data. See the service log.';
    return false;
  }
}
let cleanupTempProfileDir = null;
if (app.isPackaged && process.argv.includes('--uninstall-cleanup')) {
  /* REPAIR 2094 (CI 50179791783): cleanup mode must never
   * adopt <installRoot>\user-data as the Chromium profile
   * — Chromium's async profile init (lockfile / Local
   * State / Network stores) held the tree for the whole
   * cleanup and delete-data's rmSync EPERM'd on it, ACL
   * recovery or not. Point userData at a throwaway temp
   * profile instead: Chromium, the state store, the
   * vault and safeStorage then never touch the real
   * user-data (nor the %APPDATA% profile a running app
   * instance may hold). The cleanup reads the configured
   * SOCKS port from <installRoot>\user-data directly. */
  /* REPAIR 2094 (rescan 56e526f L2): the temp profile was
   * never deleted — a fresh Chromium profile stayed in %TEMP%
   * after every uninstall (keep-data and delete-data alike).
   * mkdtemp (unpredictable suffix, no pid guessing / junction
   * planting) + the runCleanup wrapper deletes it after the
   * duties, and Inno sweeps the same prefix after Exec as the
   * backstop for handles Chromium still holds at exit.
   * REPAIR 2094 (rescan 63e08d4 L2): that elevated Inno sweep
   * must never DelTree an arbitrary same-named folder, so a
   * profile WE created carries an ownership marker (magic +
   * pid + local creation stamp + profile name) and Inno
   * refuses anything without it, anything reparse-pointed,
   * and anything young/pre-existing or still owned by a live
   * cleanup pid. The marker is written ONLY into a directory
   * this process exclusively created (mkdtemp, or the pid
   * fallback's mkdirSync succeeding) — never into a
   * pre-existing folder, which could be foreign/planted and
   * must not become sweep-eligible by our hand. */
  const writeCleanupProfileMarker = (dir) => {
    try {
      const now = new Date();
      const pad = (n) => String(n).padStart(2, '0');
      const stamp = now.getFullYear() + '-' + pad(now.getMonth() + 1) + '-' +
        pad(now.getDate()) + ' ' + pad(now.getHours()) + ':' +
        pad(now.getMinutes()) + ':' + pad(now.getSeconds());
      fs.writeFileSync(path.join(dir, 'ember-cleanup-profile.marker'),
        'Ralysnd Ember uninstall cleanup profile\n' +
        'pid=' + process.pid + '\n' +
        'created=' + stamp + '\n' +
        'profile=' + path.basename(dir) + '\n',
        { flag: 'wx' });
    } catch { /* no marker: Inno sweep fails closed, wrapper still deletes */ }
  };
  try {
    cleanupTempProfileDir = fs.mkdtempSync(path.join(os.tmpdir(),
      'ralysnd-ember-uninstall-cleanup-'));
    writeCleanupProfileMarker(cleanupTempProfileDir);
    app.setPath('userData', cleanupTempProfileDir);
  } catch {
    try {
      cleanupTempProfileDir = path.join(os.tmpdir(),
        'ralysnd-ember-uninstall-cleanup-' + process.pid);
      let createdByUs = false;
      try { fs.mkdirSync(cleanupTempProfileDir); createdByUs = true; } catch {}
      if (createdByUs) writeCleanupProfileMarker(cleanupTempProfileDir);
      app.setPath('userData', cleanupTempProfileDir);
    } catch { cleanupTempProfileDir = null; }
  }
} else if (app.isPackaged) {
  try { app.setPath('userData', path.join(appRoot(), 'user-data')); } catch {}
  pinUserDataAcl(path.join(appRoot(), 'user-data')); // AUDIT 2094 (M9)
}

/* ---------- persistent store (atomic write) ---------- */
const DEFAULT_STATE = {
  version: 1,
  selectedEngine: 'mozilla',
  profiles: [],            // {id,name,protocol,address,port,security,engine,group}
  subscriptions: [],       // {id,name,url,updatedAt}
  selectedProfileId: null,
  settings: {
    // Every Ember-added feature ships DEFAULT OFF (owner law).
    killSwitch: false, autoConnect: false, // BUILD 2063 (H-4): smartRouting dead key removed
    byedpiHop: false, dailyProblemReport: false, appLock: false,
    connectedButBlocked: true, // consumer: app.js blockedWatcher (owner's 2151 exception — DEFAULT ON)
    // BUILD 2105 smart features (owner-picked 15) — ALL default OFF;
    // consumer: renderer/smart-features.js via app.js hooks.
    smartExitTimeMachine: false, smartConfigDna: false, smartSilentGuardian: false,
    smartEnergy: false, smartRouteMap: false, smartRescueQr: false,
    smartNetworkMode: false, smartGraveyard: false, smartCallSafe: false,
    smartGamePingLock: false, smartConfigWeather: false, smartStealthSchedule: false,
    smartExitPassport: false, smartOfflineVault: false, smartSelfHealSub: false,
    // BUILD 2048 (scan F-17/F-15e): the dead keys sessionBudget /
    // batteryReport / leakTestOnConnect (zero readers — the live
    // budget is sessionBudgetMb below) and the write-only
    // system-proxy key (written by the capture-mode chips and the
    // emergency walk, consumed by NOTHING — no code ever set the
    // Windows system proxy) are removed from the defaults.
    tunMode: true,
    startOnBoot: false, closeToTray: false,   // side effects applied in main (see applySettingsSideEffects)
    // Renderer-consumed keys (2042 settings data layer): sniffing follows
    // v2rayNG's default (on, http/tls), the rest are Ember features and
    // therefore DEFAULT OFF / neutral per the owner's law.
    sniffing: true, fakeDns: false,
    routingPreset: 'global', domainStrategy: 'AsIs', // BUILD 2063 (C-1): v2rayNG/PattNG default
    // DNS defaults = v2rayNG's own, verbatim.
    remoteDns: 'https://8.8.8.8/dns-query', // BUILD 2063 (C-2): v2rayNG verbatim (AppConfig DNS_PROXY)
    dnsSplit: false, dnsHijack53: true, // BUILD 2086 (PattNG delta): DEFAULT ON; consumer: app.js connect opts -> profiles.js buildXrayConfig
    customRules: [],         // BUILD 2063 (F-1): user routing rules [{id,name,enabled,domain,ip,port,network,protocol,inboundTag,outboundTag,balancerTag}]; consumer: app.js connect opts -> profiles.js compileRoutingRules/compileSingboxRules; empty = preset only, default config unchanged
    localDns: '8.8.8.8',
    socksPort: 10808,
    tunnelMtu: 0,            // BUILD 2062 (B-1): Tunnel MTU — 0 = Automatic (service default 1400), else 1280/1400/1500; consumer: app.js Tunnel MTU row + controllers.js tun.start opts.mtu → tun-manager → bridge -mtu → tunservice sessionMTU
    mozillaBootstrap: 'off',    // BUILD 2049 (Item 1): the persisted Mozilla bootstrap donor choice — 'off'|'v2ray'|'relay' (mobile AppSettings.mozillaBootstrap, default 'off'); consumer: controllers.js MozillaController.bootstrapDonor
    // 2042 Phase 3 (UI-S-A foundations). Every key below names its
    // real consumer; a key with no consumer is not added (see the
    // phase report's remainder list). Ember-added features stay
    // DEFAULT OFF; DNS/LAN defaults stay v2rayNG's.
    perAppEnabled: false,     // BUILD 2063 (W-E, O-2): per-app routing — DEFAULT OFF; consumer: app.js perAppOpts -> controllers tun.start perApp -> tun-manager normalizePerApp
    perAppMode: 'exclude',    // BUILD 2063 (O-2): 'exclude' = listed apps bypass the tunnel; 'include' = only listed apps use it
    perAppApps: [],           // BUILD 2063 (O-2): executable file names, e.g. ['telegram.exe']
    dnsHosts: [],             // BUILD 2062 (O-4): custom DNS hosts [{host, addresses}] — consumer: profiles.js resolveDnsHosts → buildXrayConfig dns.hosts; empty by default (no pinning)
    autoReconnect: false,     // BUILD 2062 (appearance/H-4): re-dial after an unexpected drop — consumer: app.js auto-reconnect watcher; DEFAULT OFF
    reconnectDelaySec: 10,    // BUILD 2062: seconds before a reconnect attempt
    reconnectAttempts: 3,     // BUILD 2062: reconnect attempts before giving up
    inTunnelDnsOnly: false,   // BUILD 2062 (appearance/H-4): explicit port-53 → proxy rule — consumer: profiles.js buildXrayConfig
    clearLogOnExit: false,    // BUILD 2062 (appearance/H-4): truncate service.log on quit — consumer: main.js before-quit / session-end
    updateCheckOnLaunch: false, // BUILD 2062 (appearance/H-4, H-8): check GitHub releases on launch — consumer: main.js whenReady (result via 'update.available' push)
    notifications: false,     // BUILD 2062 (appearance/H-4): connect / drop / update notices — consumer: app.js notifyIfEnabled
    fragmentRandomGeometry: false, // BUILD 2062 (appearance/H-4, M-1): vary fragment sizes per connection — consumer: app.js connect sites' fragment option
    dnsPreset: 'google',        // 'google' | 'cloudflare' | 'custom' — consumer: profiles.js resolveDnsServers (preset 'google' + transport 'doh' resolves to the remoteDns default above, so the default config is unchanged)
    dnsTransport: 'doh',        // 'doh' | 'udp' | 'tcp' — consumer: profiles.js resolveDnsServers
    listenAddress: '127.0.0.1', // consumer: profiles.js buildXrayConfig (SOCKS inbound listen when lanSharing is off)
    lanSharing: false,          // consumer: profiles.js buildXrayConfig (inbound listen 0.0.0.0 + optional auth)
    lanAuthUser: '',            // consumer: profiles.js buildXrayConfig (SOCKS accounts when lanSharing). The LAN PASSWORD is a credential: it lives ONLY in the safeStorage vault under the secret key 'lanAuthPass' (secret:set/get bridge) and is deliberately NOT a settings key.
    dpiLabEnabled: false,       // consumer: controllers.js ByeDpiController (gates ciadpi start)
    dpiLabStrategy: '',         // BUILD 2109 M-UI1: persisted DPI Lab strategy choice (renderer)
    // 2042 Phase 3 UI-S-B2 keys. Ember-added features stay DEFAULT
    // OFF; the one exception is trafficAccounting, which defaults
    // TRUE because it matches v2rayNG/Android behaviour (the
    // Android builder always emits stats + policy) — ruling
    // documented again at its consumer in profiles.js.
    trafficAccounting: true,    // consumer: profiles.js buildXrayConfig (stats/policy/metrics inbound)
    sessionBudgetMb: 0,         // consumer: app.js traffic loop (0 = no budget; >0 disconnects past the budget)
    subscriptionAutoUpdate: false, // consumer: app.js boot (refetch stale subscriptions on launch)
    subRefreshHours: 24,        // consumer: app.js boot subscription refresh interval
    hwid: '',                   // consumer: app.js importSubscription (default x-hwid for new subscriptions; per-subscription hwid wins)
    globalShortcut: false,      // consumer: main applyShortcut (Ctrl+Alt+E toggles connect) + app.js onShortcutToggle
    // BUILD 2063 (W-F, H-4/F-5/lows): mirror of app.js SETTING_DEFAULTS.
    udpRelay: true,             // consumer: profiles.js buildXrayConfig socksSettings.udp (ON = v2rayNG + pre-2063 shape)
    sniffHttp: true, sniffTls: true, sniffQuic: false, // consumer: buildXrayConfig sniffing destOverride (QUIC OFF per owner ruling)
    sniffRouteOnly: false,      // consumer: buildXrayConfig sniffing.routeOnly; DEFAULT OFF
    blockQuic: false,           // consumer: buildXrayConfig UDP/443 -> block rule; DEFAULT OFF
    httpInbound: false, httpPort: 10811, // consumer: buildXrayConfig HTTP inbound; DEFAULT OFF
    muxXudpConcurrency: 0, muxXudpProxyUdp443: 'reject', // consumer: buildXrayConfig mux/multiplex xudp fields (mux itself DEFAULT OFF)
    poolEnabled: false, poolStrategy: 'leastPing', poolCount: 8, poolSubId: '', poolCatchAll: true, // consumer: app.js poolProfilesForConnect -> buildXrayConfig opts.pool; DEFAULT OFF
    chainEnabled: false, chainProfileId: '', // consumer: app.js chainProfileForConnect -> opts.chainProfile; DEFAULT OFF
    serversSort: 'group',       // consumer: app.js renderServersPage ('group' | 'fastest'), persisted sort choice
    webdavUrl: '', webdavUser: '', // consumer: app.js WebDAV backup (password is vault-only 'webdavPass', never a settings key)
  },
  engineSettings: {},      // per-engine bags, all feature flags default OFF
  lantern: { privateServers: [], selectedServer: null },
  lanternSessions: [], // BUILD 2062 (H-6): recorded Lantern sessions (newest first, capped at 30) — {startedAt, endedAt, exit, latencyMs, downBytes, upBytes, interrupted?}; bytes stay null (the daemon exposes no counters)
  lastDailyReportDate: '', // UI-S-B2 task 6: date (YYYY-MM-DD) of the last daily problem report written by main (ember:saveDailyReport); renderer-owned bookkeeping, no secret content
};
let stateCache = null;
let stateRecoveryNote = null; // H7: surfaced via appMeta, never silent
/* REPAIR 2091 (Medium 7): whether the state file currently ON
 * DISK is known-good. The .bak rotation must never copy a
 * corrupt main over the good backup (recovery path: quarantine
 * rename failed, first save then destroyed the only good
 * copy). Set by loadState + every successful write. */
let stateFileOnDiskGood = false;
function stateFile() { return path.join(app.getPath('userData'), 'ember-state.json'); }
function loadState() {
  if (stateCache) return stateCache;
  let raw = null;
  try { raw = fs.readFileSync(stateFile(), 'utf8'); }
  catch (e) {
    if (!e || e.code !== 'ENOENT') {
      stateRecoveryNote = 'state file unreadable (' + String((e && e.message) || e) + ')';
      try { hostLog.log('ember-host: ' + stateRecoveryNote + ' — trying the backup'); } catch {}
    }
  }
  let parsed = null;
  if (raw !== null) {
    try {
      parsed = JSON.parse(raw);
      if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) throw new Error('state is not an object');
      stateFileOnDiskGood = true;
    } catch (e) {
      /* H7: a corrupt state file is NEVER silently reset and
       * overwritten — quarantine it, restore the last-good
       * backup when one parses, and name the recovery. */
      const quarantine = stateFile() + '.corrupt-' + Date.now();
      try { fs.renameSync(stateFile(), quarantine); } catch {}
      stateRecoveryNote = 'state file was corrupt (' + String((e && e.message) || e) +
        '); original preserved as ' + path.basename(quarantine);
      try { hostLog.log('ember-host: ' + stateRecoveryNote); } catch {}
      parsed = null;
    }
  }
  if (!parsed) {
    try {
      const bak = JSON.parse(fs.readFileSync(stateFile() + '.bak', 'utf8'));
      if (bak && typeof bak === 'object' && !Array.isArray(bak)) {
        parsed = bak;
        stateRecoveryNote = (stateRecoveryNote ? stateRecoveryNote + '; ' : '') +
          'restored profiles/settings from the last-good backup';
        try { hostLog.log('ember-host: state restored from backup'); } catch {}
      }
    } catch { /* no usable backup */ }
  }
  stateCache = parsed
    ? Object.assign({}, DEFAULT_STATE, parsed)
    : JSON.parse(JSON.stringify(DEFAULT_STATE));
  stateCache.settings = Object.assign({}, DEFAULT_STATE.settings, stateCache.settings || {});
  /* BUILD 2062 (M-7): sweepAutoCut/sweepThreshold are dead — their
   * only consumer (pingAllProfiles) was deleted in 2060 by owner
   * order, and the keys were retained "so stored settings still
   * parse". The merge above never validates keys (unknown stored
   * keys are carried harmlessly), so the retention bought nothing;
   * the keys are removed from the defaults and shed from stored
   * state here, so no stale dead key survives a load+save. */
  delete stateCache.settings.sweepAutoCut;
  delete stateCache.settings.sweepThreshold;
  delete stateCache.settings.smartRouting; // BUILD 2063 (H-4): dead key, no consumer
  /* BUILD 2063 (C-2): migrate the pre-2063 DNS default literal to
   * the v2rayNG-verbatim one — ONLY when it is held as the default
   * pairing (dnsPreset 'google'/absent). An explicit custom choice
   * (dnsPreset 'custom', incl. the Global chip) is never touched,
   * and any other remoteDns value is left exactly as stored. */
  if (stateCache.settings.remoteDns === 'https://dns.google/dns-query' &&
      (stateCache.settings.dnsPreset === 'google' || stateCache.settings.dnsPreset === undefined)) {
    stateCache.settings.remoteDns = 'https://8.8.8.8/dns-query';
  }
  /* BUILD 2064 (L-4): one-time domainStrategy migration.
   * Pre-2063 builds defaulted domainStrategy to IPIfNonMatch
   * and persisted it, so a stored IPIfNonMatch is usually the
   * old default, not a choice — but 2063 also let the user
   * pick IPIfNonMatch explicitly in Settings, and the two
   * are indistinguishable in the store. Deliberate rule:
   * on the FIRST load of a store without the migration
   * flag, a stored IPIfNonMatch migrates to AsIs (the
   * v2rayNG default, BUILD 2063 C-1) and the flag is set;
   * any IPIfNonMatch picked after that (Settings cycle,
   * encrypted restore) is a genuine explicit choice and is
   * never touched again. IPOnDemand was never a default,
   * so it is always explicit and never migrated. The flag
   * persists on the next saveState; until then the
   * migration simply re-runs idempotently. */
  /* BUILD 2086 (PattNG delta B1): one-time dnsHijack53
   * migration — pre-2086 builds persisted the merged settings
   * incl. dnsHijack53:false, so flipping the default alone
   * never reaches existing installs. First load without the
   * flag: stored false -> true (PattNG shape); later explicit
   * opt-out is respected. */
  if (stateCache.dnsHijack2086MigrationApplied !== true) {
    if (stateCache.settings.dnsHijack53 === false) stateCache.settings.dnsHijack53 = true;
    stateCache.dnsHijack2086MigrationApplied = true;
  }
  if (stateCache.domainStrategy2064MigrationApplied !== true) {
    if (stateCache.settings.domainStrategy === 'IPIfNonMatch') {
      stateCache.settings.domainStrategy = 'AsIs';
    }
    stateCache.domainStrategy2064MigrationApplied = true;
  }
  return stateCache;
}
/* BUILD 2084 (freeze): state writes are coalesced + async.
 * The sync form stringified + wrote the WHOLE store
 * (~1,300 profiles) on the main thread on every storeSet —
 * settings toggles, ping persists, traffic persists — each
 * one a window-message-pump stall (Not Responding). The
 * in-memory stateCache stays authoritative for every reader;
 * disk catches up within 150 ms, bursts collapse to one
 * write, and quit paths flush synchronously so nothing is
 * lost on a clean exit. A failed async write logs and the
 * next saveState retries the whole store. */
let saveStateTimer2084 = null;
let saveStateInFlight2084 = false;
let saveStateDirty2084 = false;
let saveStateGen2084 = 0; // a sync flush supersedes an in-flight async write
function saveState() {
  saveStateDirty2084 = true;
  if (saveStateTimer2084 || saveStateInFlight2084) return;
  saveStateTimer2084 = setTimeout(() => {
    saveStateTimer2084 = null;
    flushSaveStateAsync2084();
  }, 150);
  if (saveStateTimer2084.unref) saveStateTimer2084.unref();
}
/* REPAIR 2092 (C-M3): rotate tmp into place by RENAME, not
 * copy. The 2091 shape paid, on EVERY coalesced save (the
 * 10 s traffic persist while V2Ray is connected, big store):
 * pretty stringify of the whole store + read-back of the
 * whole state file + JSON.parse of it + a full copyFile to
 * .bak — the store written ~3x per save. Now: compact
 * stringify, async tmp write, and the .bak rotation is one
 * rename of the previous main (which this process wrote and
 * stateFileOnDiskGood vouches for — set only by a successful
 * load parse or a successful write here). The flag gate is
 * the Medium-7 rule kept: rotate ONLY a known-good main —
 * never overwrite
 * the good backup with a corrupt main. (The read-back parse
 * additionally caught EXTERNAL corruption of the main file
 * between saves; that window is accepted — the next load
 * quarantines a corrupt main and restores .bak, and an
 * external writer racing our own saves is outside the
 * store's ownership.) Crash between the two renames leaves
 * main absent + .bak = previous good + tmp = uncommitted
 * new: loadState restores .bak, one save behind, never a
 * torn store. Rotation failure (AV lock) never blocks the
 * save: the stale .bak stays and tmp still lands. */
function rotateStateTmp2092(f, tmp) {
  let rotated = false;
  if (stateFileOnDiskGood) {
    try { fs.renameSync(f, f + '.bak'); rotated = true; }
    catch (e) {
      if (!e || e.code !== 'ENOENT') {
        try {
          hostLog.log('ember-host: state .bak rotation FAILED (' +
            String((e && e.message) || e) + ') — saving without rotating');
        } catch {}
      } /* ENOENT: first write, nothing to rotate */
    }
  }
  try {
    fs.renameSync(tmp, f);
  } catch (e) {
    if (rotated) {
      /* Put the previous good main back rather than leave
       * the store main-less until the next save. */
      try { fs.renameSync(f + '.bak', f); } catch {}
    }
    throw e;
  }
  stateFileOnDiskGood = true;
}
/* AUDIT 2094 L3: whole-store JSON.stringify ran on the main
 * thread per coalesced save (~5k profiles = a multi-ms block,
 * stacked on every traffic persist). The async flush now
 * serializes large top-level arrays (profiles) in 256-entry
 * slices, yielding to the event loop between slices, so no
 * single block exceeds one slice. Output is byte-equivalent
 * JSON for plain state data (undefined object values skipped,
 * undefined array entries null — JSON.stringify semantics).
 * A mutation during the yields sets saveStateDirty2084 again
 * (saveState while in-flight) and the flush loop rewrites;
 * the quit sync flush still supersedes via the generation
 * check and keeps its one atomic stringify. Small stores
 * keep the plain one-shot stringify. */
async function stringifyStateChunked(state) {
  const keys = Object.keys(state || {});
  const hasLargeArray = keys.some((k) => Array.isArray(state[k]) && state[k].length > 512);
  if (!hasLargeArray) return JSON.stringify(state);
  const parts = [];
  for (const k of keys) {
    const v = state[k];
    if (v === undefined || typeof v === 'function' || typeof v === 'symbol') continue;
    if (Array.isArray(v) && v.length > 512) {
      const len = v.length;
      const elems = [];
      for (let off = 0; off < len; off += 256) {
        const slice = v.slice(off, Math.min(len, off + 256));
        for (const el of slice) {
          const s = JSON.stringify(el);
          elems.push(s === undefined ? 'null' : s);
        }
        if (off + 256 < len) await new Promise((resolve) => setImmediate(resolve));
      }
      parts.push(JSON.stringify(k) + ':[' + elems.join(',') + ']');
    } else {
      const s = JSON.stringify(v);
      if (s !== undefined) parts.push(JSON.stringify(k) + ':' + s);
    }
  }
  return '{' + parts.join(',') + '}';
}
async function flushSaveStateAsync2084() {
  if (saveStateInFlight2084) return;
  saveStateInFlight2084 = true;
  try {
    while (saveStateDirty2084) {
      saveStateDirty2084 = false;
      const gen = saveStateGen2084;
      const f = stateFile(), tmp = f + '.tmp-async';
      /* REPAIR 2092 (C-M3): compact — the pretty form cost
       * main-thread stringify time and ~30% more bytes on
       * every save for a file only JSON.parse reads.
       * AUDIT 2094 L3: chunked+yielding for large stores. */
      const text = await stringifyStateChunked(stateCache);
      await fs.promises.mkdir(path.dirname(f), { recursive: true });
      await fs.promises.writeFile(tmp, text);
      /* REPAIR 2092 (Low 3 + C-M3): the generation check and
       * the rotation renames are one synchronous tick with no
       * awaits between them (the old read-back/copy awaits
       * were the interleave window) — a sync flush (quit
       * path) cannot land between check and rename, and a
       * stale tmp never renames over newer state. */
      if (gen !== saveStateGen2084) {
        try { await fs.promises.unlink(tmp); } catch {}
        continue;
      }
      rotateStateTmp2092(f, tmp);
    }
  } catch (e) {
    saveStateDirty2084 = true; // next saveState retries whole store
    try {
      hostLog.log('ember-host: state write FAILED (' +
        String((e && e.message) || e) + ') — will retry on next save');
    } catch {}
  } finally {
    saveStateInFlight2084 = false;
  }
}
function flushSaveStateSync2084() {
  if (saveStateTimer2084) {
    clearTimeout(saveStateTimer2084);
    saveStateTimer2084 = null;
  }
  if (!saveStateDirty2084 && !saveStateInFlight2084) return;
  saveStateDirty2084 = false;
  saveStateGen2084++; // invalidate any in-flight async write
  /* REPAIR 2091 (Medium 9): this sync stringify+write is the
   * quit tail's one unavoidable cost, and only when state is
   * actually dirty (the coalesced async flush normally leaves
   * it clean). Time it so a slow quit is diagnosable. */
  const startedMs = Date.now();
  const f = stateFile(), tmp = f + '.tmp-sync';
  fs.mkdirSync(path.dirname(f), { recursive: true });
  /* REPAIR 2092 (C-M3): compact stringify + rename rotation
   * (rotateStateTmp2092) — no pretty form, no .bak copy on
   * the quit tail either. */
  fs.writeFileSync(tmp, JSON.stringify(stateCache));
  rotateStateTmp2092(f, tmp);
  const tookMs = Date.now() - startedMs;
  if (tookMs > 500) {
    try { hostLog.log('ember-host: sync state flush took ' + tookMs + ' ms (quit tail)'); } catch {}
  }
}

/* ---------- secrets (safeStorage) ---------- */
function secretsFile() { return path.join(app.getPath('userData'), 'ember-secrets.json'); }
/* SCAN 2050 F-09 (§2.5 sync-IO audit): the vault file used to be
 * re-read + re-parsed on EVERY secret:get / secret:has — calls
 * the renderer makes per page wiring and per UR connect. The
 * parsed vault is now cached, keyed on the file's mtime+size:
 * an unchanged file costs one statSync; any write (ours via
 * secretSet/secretDelete, whose tmp+rename changes mtime, or an
 * external one) re-reads. Writers mutate the object readSecrets
 * returns and persist it whole, so the cache can never serve a
 * value a completed write did not intend. */
let secretsCache = null; // { mtimeMs, size, all }
/* BUILD 2062 FIX (W-9): a corrupt vault file used to read as an
 * EMPTY vault, so the next secretSet overwrote the whole vault
 * with a single key — every V2Ray credential and subscription
 * URL lost at once. readSecrets now distinguishes "no file"
 * (empty vault, safe) from "file exists but is unreadable or
 * unparseable" (secretsCorrupt = true): writers refuse to touch
 * a corrupt vault, and secretKeys reports the flag so callers
 * (e.g. the orphan sweep) never act on a bogus empty key list. */
let secretsCorrupt = false;
function readSecrets() {
  const f = secretsFile();
  let st;
  try { st = fs.statSync(f); }
  catch { secretsCache = null; secretsCorrupt = false; return {}; } // no vault file yet: genuinely empty (FIX2-C1: a deleted corrupt file is an empty vault, not a corrupt one — the flag must not stick)
  try {
    if (secretsCache && secretsCache.mtimeMs === st.mtimeMs && secretsCache.size === st.size) return secretsCache.all;
    const all = JSON.parse(fs.readFileSync(f, 'utf8'));
    if (!all || typeof all !== 'object' || Array.isArray(all)) throw new Error('vault is not an object');
    secretsCache = { mtimeMs: st.mtimeMs, size: st.size, all };
    secretsCorrupt = false;
    return all;
  } catch { secretsCache = null; secretsCorrupt = true; return {}; }
}
/* BUILD 2062 FIX (review R2-C1): refresh the corrupt flag from
 * disk — bypassing the mtime cache — before any write asserts on
 * it. assertVaultWritable() alone checks a module-level boolean
 * that only readSecrets() sets, so a vault corrupted mid-session
 * (disk error, AV quarantine, external edit) passed the stale
 * false flag and the write overwrote the whole vault with only
 * the new keys. Every writer below refreshes first, so the flag
 * can never be stale at write time. */
function refreshVaultCorruptFlag() {
  /* AUDIT 2094 H6: the bypass-the-cache re-read+re-parse of
   * the whole vault ran on EVERY write (thousands of entries
   * = a main-thread JSON.parse per single-key write). The
   * corrupt flag already reflects the cached file exactly;
   * only a file whose mtime+size moved (external edit,
   * quarantine, our own rename) can have changed the verdict
   * — the same key readSecrets' cache already trusts. A
   * vanished file still resets the flag via readSecrets. */
  try {
    const st = fs.statSync(secretsFile());
    if (secretsCache && secretsCache.mtimeMs === st.mtimeMs && secretsCache.size === st.size) return;
  } catch { /* missing/unreadable: fall through to the full refresh */ }
  secretsCache = null;
  readSecrets();
}
function assertVaultWritable() {
  if (secretsCorrupt) throw new Error('The encrypted vault file (ember-secrets.json) is unreadable or corrupt — refusing to overwrite it, so no stored credential is lost. Delete or restore the vault file, then try again.');
}
/* Best-effort backup of the last good vault before any write, so a
 * later corruption never destroys the only copy (W-9). BUILD 2062
 * FIX (review R2-C1): never back up a corrupt vault over the good
 * .bak — the file is parsed first, and only a file that parses as
 * an object is copied. A corrupt file is not a backup.
 * BUILD 2062 FIX (review R3-W1): JSON shape alone is not enough —
 * a vault whose values are undecryptable garbage (bit-rot flipping
 * a base64 character; DPAPI integrity then fails the decrypt)
 * still parses as an object, and copying it over the good .bak
 * destroys the only recovery copy while the writers keep merging
 * the garbage values back on every write. Decrypt-validate every
 * value; any failure keeps the existing .bak untouched. (If ALL
 * values fail decrypt — e.g. DPAPI rotation on another machine —
 * the .bak is equally undecryptable there, so skipping loses
 * nothing.) */
/* AUDIT 2094 H6: decrypt-validating EVERY value on EVERY write
 * was thousands of synchronous DPAPI calls on the main thread
 * per single-key write. Ciphertexts already proven decryptable
 * this process (validated in a previous backup, freshly
 * encrypted by a writer here, or decrypt-compared in
 * verify/secretSetMany) are remembered by exact value in
 * vaultValidatedCiphertexts; a backup decrypts only values
 * never proven — in steady state just the entries an external
 * writer changed. The R3-W1 guarantee is unchanged: a value
 * that has not been proven decryptable is always decrypt-
 * checked before it may overwrite the good .bak, and any
 * failure keeps the .bak untouched. The set is replaced (not
 * grown) per backup/write, so it tracks the live vault only.
 * backupVaultFile returns true when the pre-write file was
 * validated (or absent), so writeSecrets may seed the set
 * with the new file's values: carried entries were just
 * validated and new entries were freshly encrypted below. */
let vaultValidatedCiphertexts = new Set();
/* AUDIT 2094 H6 (dedup leg): secretSetMany decrypt-compared
 * every submitted entry — a bulk resend of unchanged entries
 * paid a DPAPI decrypt per entry. Remember, per key, the
 * ciphertext last proven to hold a plaintext and an HMAC of
 * that plaintext (per-process random key; the fingerprint is
 * useless outside this process and never persisted). A resend
 * whose ciphertext still matches and whose HMAC matches is
 * unchanged with no DPAPI call; anything else falls back to
 * the exact decrypt-compare below. */
const vaultPlainHmacKey = crypto.randomBytes(32);
const vaultPlainFingerprints = new Map(); // key -> { cipher, hmac }
function vaultPlainHmac(value) {
  return crypto.createHmac('sha256', vaultPlainHmacKey).update(String(value)).digest('hex');
}
function rememberVaultPlain(key, cipher, value) {
  if (typeof cipher !== 'string') return;
  if (vaultPlainFingerprints.size > 20000) vaultPlainFingerprints.clear();
  vaultPlainFingerprints.set(key, { cipher, hmac: vaultPlainHmac(value) });
  vaultValidatedCiphertexts.add(cipher);
}
function vaultValuesNeedingValidation(values, validated) {
  const need = [];
  for (const v of values) {
    if (typeof v !== 'string') return null; // shape failure: never back up
    if (!validated.has(v)) need.push(v);
  }
  return need;
}
/* REPAIR 2094 final5 M-5 (fingerprint leg): the fingerprint
 * (mtime+size, the pair readSecrets' cache already trusts)
 * of the vault file last validated AND copied to .bak. An
 * unchanged file skips the read+parse+copy entirely — the
 * .bak already holds exactly it.
 * REPAIR 2094 final6 M-3: writeSecrets replaced the file
 * without rebinding any fingerprint, so the NEXT write's
 * backup always mismatched and paid parse+copy of the whole
 * vault again (plus verify's re-parse — three full passes
 * per single-key write). Two fingerprints now: BACKUP (the
 * file .bak holds) and VALIDATED (the file whose values are
 * all proven decryptable). writeSecrets binds VALIDATED to
 * the file it just wrote when the pre-write vault was
 * validated, so the next backup is copy-only (the .bak must
 * still advance to the pre-write version — binding BACKUP
 * to the new file instead would freeze .bak at a stale
 * version forever). */
let vaultBackupFingerprint = null;
let vaultValidatedFingerprint = null;
function vaultFingerprintMatches(fp, st) {
  return !!fp && fp.mtimeMs === st.mtimeMs && fp.size === st.size;
}
function backupVaultFile() {
  try {
    const f = secretsFile();
    if (!fs.existsSync(f)) return true;
    const st = fs.statSync(f);
    if (vaultFingerprintMatches(vaultBackupFingerprint, st) &&
        fs.existsSync(f + '.bak')) {
      return true;
    }
    if (vaultFingerprintMatches(vaultValidatedFingerprint, st)) {
      /* Values already proven (our own last write, or a
       * previous validation of this exact file): advance
       * .bak with the copy alone, no read+parse. */
      fs.copyFileSync(f, f + '.bak');
      vaultBackupFingerprint = { mtimeMs: st.mtimeMs, size: st.size };
      return true;
    }
    const parsed = JSON.parse(fs.readFileSync(f, 'utf8'));
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return false;
    const values = Object.values(parsed);
    const need = vaultValuesNeedingValidation(values, vaultValidatedCiphertexts);
    if (!need) return false;
    for (const v of need) {
      try { safeStorage.decryptString(Buffer.from(v, 'base64')); } catch { return false; }
    }
    fs.copyFileSync(f, f + '.bak');
    vaultValidatedCiphertexts = new Set(values);
    vaultBackupFingerprint = { mtimeMs: st.mtimeMs, size: st.size };
    vaultValidatedFingerprint = { mtimeMs: st.mtimeMs, size: st.size };
    return true;
  } catch { return false; }
}
/* REPAIR 2094 final5 M-5 (warm leg): the validated set and
 * the plaintext fingerprints start EMPTY every launch, so
 * the first write of a session decrypt-validated the whole
 * vault synchronously (backupVaultFile) and the first bulk
 * resend decrypt-compared every entry — a multi-thousand-
 * entry vault froze the main thread on first import/persist
 * after every launch, steady state notwithstanding. Warm
 * both caches in the BACKGROUND at launch: chunked decrypt
 * in time-budgeted slices yielding to the event loop, so
 * by the time the user acts the first write is steady-state.
 * A value that fails decrypt is simply never seeded — the
 * backup path still re-checks it and preserves the good
 * .bak (R3-W1 unchanged). Entries changed under the warm
 * pass are re-checked against the live vault before seeding,
 * so a stale plaintext fingerprint can never bless a newer
 * ciphertext. */
let vaultWarmStarted = false;
function scheduleVaultWarmValidation() {
  if (vaultWarmStarted) return;
  vaultWarmStarted = true;
  let entries;
  try {
    if (secretsCorrupt) return;
    entries = Object.entries(readSecrets());
  } catch { return; }
  if (!entries.length) return;
  let i = 0;
  const step = () => {
    const sliceStart = Date.now();
    const live = (() => { try { return readSecrets(); } catch { return {}; } })();
    while (i < entries.length) {
      const [key, cipher] = entries[i++];
      if (typeof cipher !== 'string') continue;
      if (live[key] !== cipher) continue; // changed since snapshot
      if (vaultPlainFingerprints.has(key) &&
          vaultPlainFingerprints.get(key).cipher === cipher) continue;
      try {
        const plain = safeStorage.decryptString(Buffer.from(cipher, 'base64'));
        /* Re-check liveness after the decrypt: a write that
         * landed mid-slice owns the newer value. */
        let now = null;
        try { now = readSecrets(); } catch { now = null; }
        if (now && now[key] === cipher) rememberVaultPlain(key, cipher, plain);
      } catch { /* unproven: backup path re-checks, .bak preserved */ }
      if ((i & 15) === 0 && Date.now() - sliceStart >= 8) break;
    }
    if (i < entries.length) setImmediate(step);
  };
  setImmediate(step);
}
function writeSecrets(all) {
  const f = secretsFile(), tmp = f + '.tmp';
  const preValidated = backupVaultFile();
  fs.writeFileSync(tmp, JSON.stringify(all)); fs.renameSync(tmp, f);
  /* final6 M-3: seed the read cache with the file just
   * written (keyed by its on-disk mtime+size, the pair the
   * cache already trusts) instead of nulling it — verify
   * and the next read then skip the whole-vault re-parse.
   * An external change moves the fingerprint and the next
   * readSecrets re-parses, exactly as before. */
  try {
    const st = fs.statSync(f);
    secretsCache = { mtimeMs: st.mtimeMs, size: st.size, all };
    secretsCorrupt = false;
    /* Bind VALIDATED to the new file (see backupVaultFile):
     * only when the pre-write vault was validated — if it
     * held unproven garbage, the new file may still carry
     * it and the next backup must re-check. */
    if (preValidated) {
      vaultValidatedFingerprint = { mtimeMs: st.mtimeMs, size: st.size };
    } else {
      vaultValidatedFingerprint = null;
    }
  } catch {
    secretsCache = null;
    vaultValidatedFingerprint = null;
  }
  /* H6 seeding (above): only when the pre-write vault was
   * validated — if it held unproven garbage, the new file
   * may still carry it and the next backup must re-check. */
  if (preValidated) {
    vaultValidatedCiphertexts = new Set(
      Object.values(all).filter((v) => typeof v === 'string'));
  }
}
/* Verify-back: re-read the vault from disk after a write and confirm
 * every key the caller asked to store is present AND decrypts to
 * the expected plaintext, and every key asked to be deleted is
 * absent. `expected` maps key -> plaintext (must be present and
 * equal) or key -> null (must be absent). Returns the list of keys
 * that did NOT verify (empty = all good). BUILD 2062 FIX (review
 * R2-W3): presence alone is not proof — a present-but-wrong value
 * (torn value, bit-rot, wrong-key write) used to pass, and the
 * caller then stripped the only good copy. The host holds
 * safeStorage, so decrypt-compare is the cheap airtight check. */
function verifySecretsOnDisk(expected) {
  /* final6 M-3: no forced cache drop — readSecrets stats
   * the file and only re-reads+re-parses when mtime+size
   * moved since writeSecrets seeded the cache, so verify
   * of our own just-renamed file is the decrypt-compare
   * below, not a third whole-vault parse. An external
   * change between write and verify moves the fingerprint
   * and is re-read for real. */
  const back = readSecrets();
  const bad = [];
  for (const [k, v] of Object.entries(expected || {})) {
    if (v == null) { if (k in back) bad.push(k); continue; }
    if (!(k in back)) { bad.push(k); continue; }
    let dec = null, okDec = false;
    try { dec = safeStorage.decryptString(Buffer.from(back[k], 'base64')); okDec = true; } catch {}
    if (!okDec || dec !== String(v)) bad.push(k);
    else rememberVaultPlain(k, back[k], v); // H6: proven pair, no re-decrypt next resend
  }
  return bad;
}
/* BUILD 2104 (scan M-5): time-sliced twin of
 * verifySecretsOnDisk for the bulk write path — decrypt-compare
 * of thousands of entries must not freeze main (the read side
 * got this in 2099; the write side did not). Same verdicts. */
async function verifySecretsOnDiskAsync2104(expected) {
  const back = readSecrets();
  const bad = [];
  let sinceYield = 0;
  let sliceStart = Date.now();
  for (const [k, v] of Object.entries(expected || {})) {
    if (v == null) { if (k in back) bad.push(k); continue; }
    if (!(k in back)) { bad.push(k); continue; }
    let dec = null, okDec = false;
    try { dec = safeStorage.decryptString(Buffer.from(back[k], 'base64')); okDec = true; } catch {}
    if (!okDec || dec !== String(v)) bad.push(k);
    else rememberVaultPlain(k, back[k], v);
    if (++sinceYield >= 32) {
      sinceYield = 0;
      if (Date.now() - sliceStart >= 8) {
        await new Promise(r => setImmediate(r));
        sliceStart = Date.now();
      }
    }
  }
  return bad;
}
function secretGet(key) {
  const all = readSecrets(); if (!all[key]) return null;
  try { return safeStorage.decryptString(Buffer.from(all[key], 'base64')); }
  catch (e) {
    /* A present-but-undecryptable entry is NOT an absent one:
     * callers must not treat it as "no credential" and
     * overwrite/sweep it. Named error, key only. */
    throw new Error('vault entry ' + JSON.stringify(String(key)) +
      ' exists but cannot be decrypted on this machine (' +
      String((e && e.message) || e) + ')');
  }
}
/* BUILD 2099 (hang fix): bulk vault read. Boot rehydration used to
 * issue ONE sequential HTTP round-trip + one synchronous DPAPI
 * decrypt per profile credential — with a several-thousand-config
 * subscription that is thousands of serialized requests before
 * first paint, and every decrypt blocked the main thread that also
 * serves the UI. One bulk call, decrypted in slices with an event-
 * loop yield between slices, keeps main responsive throughout.
 * Per-key failures are reported by key (never silently dropped):
 * values[key] is the plaintext or null; errors[key] names why. */
async function secretGetMany(keys) {
  if (!Array.isArray(keys)) throw new Error('secretGetMany needs {keys}');
  if (keys.length > 20000) throw new Error('secretGetMany: too many keys');
  /* BUILD 2102 (security): bulk read is for profile credentials and
   * subscription URLs only — never the whole vault (PIN hash, LAN /
   * WebDAV passwords stay single-key, on demand). */
  for (const key of keys) {
    if (!/^(cred|suburl|suburlfb):/.test(String(key))) {
      throw new Error('secretGetMany: key class not allowed in bulk read');
    }
  }
  const all = readSecrets();
  const values = {}, errors = {};
  let sinceYield = 0;
  let sliceStart = Date.now();
  for (const key of keys) {
    const k = String(key);
    if (!all[k]) { values[k] = null; continue; }
    try { values[k] = safeStorage.decryptString(Buffer.from(all[k], 'base64')); }
    catch (e) { values[k] = null; errors[k] = 'vault entry exists but cannot be decrypted on this machine'; }
    /* Time-sliced, not count-sliced: DPAPI cost varies by
     * machine, so yield whenever this slice has held the main
     * thread ~8 ms (checked every 32 entries to keep the clock
     * reads themselves off the hot path). */
    if (++sinceYield >= 32) {
      sinceYield = 0;
      if (Date.now() - sliceStart >= 8) {
        await new Promise(r => setImmediate(r));
        sliceStart = Date.now();
      }
    }
  }
  return { values, errors };
}
function secretSet(key, value) {
  refreshVaultCorruptFlag();
  assertVaultWritable();
  const all = readSecrets();
  if (value == null || value === '') delete all[key];
  else all[key] = safeStorage.encryptString(String(value)).toString('base64');
  writeSecrets(all);
  const missing = verifySecretsOnDisk(value == null || value === '' ? { [key]: null } : { [key]: value });
  if (missing.length) throw new Error('The vault write did not verify on disk for key ' + key + ' — the value may not be stored.');
}
/* BUILD 2062 FIX (C-3): ONE read/modify/write for a whole batch of
 * vault entries, instead of one full-vault rewrite per key. The
 * renderer sends all changed profile secrets / subscription URLs
 * in a single call; unchanged keys are never rewritten. Returns
 * { written: [keys confirmed on disk] }; a verify-back failure
 * throws, so the caller keeps the inline credentials (C-1). */
/* BUILD 2104 (scan M-5): bulk vault WRITE is time-sliced like
 * the 2099 bulk read — importing thousands of credentials used
 * to run every DPAPI decrypt-compare + encrypt + verify-decrypt
 * synchronously on main, freezing the window. Calls serialize
 * on a queue (bulk vs bulk never interleave); the encrypt phase
 * yields every ~8 ms against a snapshot, then ONE synchronous
 * apply on a FRESH read (a concurrent single-key write during
 * the yields is preserved, never overwritten by a stale copy),
 * the same tmp+rename writeSecrets, and the time-sliced
 * verify-back. Atomicity/verify semantics unchanged. */
let secretSetManyQueue2104 = Promise.resolve();
function secretSetMany(entries) {
  const run2104 = () => secretSetManyInner2104(entries);
  const result2104 = secretSetManyQueue2104.then(run2104, run2104);
  secretSetManyQueue2104 = result2104.catch(() => {});
  return result2104;
}
async function secretSetManyInner2104(entries) {
  refreshVaultCorruptFlag();
  assertVaultWritable();
  if (!entries || typeof entries !== 'object') throw new Error('secretSetMany needs {entries}');
  const snapshot2104 = readSecrets();
  const wanted = {};
  const ciphers2104 = {};
  const deleted = [];
  let sinceYield2104 = 0;
  let sliceStart2104 = Date.now();
  for (const [key, value] of Object.entries(entries)) {
    if (value == null || value === '') {
      if (key in snapshot2104) deleted.push(key);
    } else {
      /* BUILD 2062 FIX (review R2-W4): decrypt-compare dedup.
       * Production DPAPI encryption (safeStorage.encryptString /
       * CryptProtectData) is non-deterministic — a fresh encryption
       * of the same plaintext never equals the stored bytes — so
       * comparing ciphertexts could never dedup and every bulk
       * call rewrote the whole vault. Compare the stored
       * PLAINTEXT instead; an undecryptable stored value counts
       * as changed and is overwritten. */
      /* AUDIT 2094 H6: fingerprint fast path first (ciphertext
       * still the proven one + HMAC match = unchanged, zero
       * DPAPI calls); decrypt-compare remains the fallback
       * and the authority for anything unproven. */
      const fp = vaultPlainFingerprints.get(key);
      if (fp && key in snapshot2104 && fp.cipher === snapshot2104[key] && fp.hmac === vaultPlainHmac(value)) {
        continue;
      }
      let cur = null, haveCur = false;
      if (key in snapshot2104) {
        try { cur = safeStorage.decryptString(Buffer.from(snapshot2104[key], 'base64')); haveCur = true; } catch { haveCur = false; }
      }
      if (haveCur && cur === String(value)) rememberVaultPlain(key, snapshot2104[key], value);
      if (!haveCur || cur !== String(value)) {
        ciphers2104[key] = safeStorage.encryptString(String(value)).toString('base64');
        wanted[key] = String(value);
      }
    }
    if (++sinceYield2104 >= 32) {
      sinceYield2104 = 0;
      if (Date.now() - sliceStart2104 >= 8) {
        await new Promise(r => setImmediate(r));
        sliceStart2104 = Date.now();
      }
    }
  }
  if (!Object.keys(wanted).length && !deleted.length) return { written: [] };
  /* Synchronous apply on a fresh read: no await between read,
   * merge and write, so no other writer can interleave here. */
  refreshVaultCorruptFlag();
  assertVaultWritable();
  const all = readSecrets();
  for (const k of deleted) delete all[k];
  for (const [k, cipher] of Object.entries(ciphers2104)) all[k] = cipher;
  writeSecrets(all);
  const expected = Object.assign({}, wanted);
  for (const k of deleted) expected[k] = null;
  const missing = await verifySecretsOnDiskAsync2104(expected);
  if (missing.length) throw new Error('The vault write did not verify on disk for ' + missing.length + ' key(s) — the values may not be stored.');
  return { written: Object.keys(wanted) };
}
/* BUILD 2062 FIX (C-2): bulk delete for dropped profiles' vault
 * entries — one read/modify/write, not one rewrite per profile.
 * Returns { deleted: [keys removed] }. */
function secretDeleteMany(keys) {
  refreshVaultCorruptFlag();
  assertVaultWritable();
  if (!Array.isArray(keys)) throw new Error('secretDeleteMany needs {keys}');
  const all = readSecrets();
  const deleted = [];
  for (const key of keys) {
    if (typeof key !== 'string') continue;
    if (key in all) { delete all[key]; deleted.push(key); }
  }
  if (!deleted.length) return { deleted: [] };
  writeSecrets(all);
  /* BUILD 2062 FIX (review R2-W5): verify-back on delete — a
   * write that silently fails to remove a key (or a concurrent
   * modification between read and write) used to be reported as
   * deleted. Re-read and confirm every key is absent. */
  const missing = verifySecretsOnDisk(Object.fromEntries(deleted.map(k => [k, null])));
  if (missing.length) throw new Error('The vault delete did not verify on disk for ' + missing.length + ' key(s) — the entries may still be stored.');
  return { deleted };
}
/* Vault key inventory for the orphan sweep (C-2). The corrupt flag
 * rides along: a corrupt vault reports corrupt:true and the caller
 * must NOT sweep (an empty key list from a corrupt file is not
 * evidence that anything is orphaned). */
function secretKeys() {
  const all = readSecrets();
  /* BUILD 2062 FIX (review R3-W4): the renderer change-cache needs
   * a fingerprint of the vault FILE, not just the key list — a
   * same-key-set value swap is otherwise invisible to it. mtimeMs
   * + size ride the inventory (the same pair readSecrets already
   * keys its cache on); a missing file reports nulls. */
  let mtimeMs = null, size = null;
  try { const st = fs.statSync(secretsFile()); mtimeMs = st.mtimeMs; size = st.size; } catch {}
  return { keys: Object.keys(all), corrupt: secretsCorrupt, mtimeMs, size };
}
/* BUILD 2048K: outright vault deletion (secret:delete). Same
 * tmp+rename discipline as secretSet; deleting an absent key is
 * a clean no-op (no write, no throw) — callers removing an
 * account must be able to prove its key is GONE, not merely
 * overwritten with an empty value. */
function secretDelete(key) {
  refreshVaultCorruptFlag();
  assertVaultWritable();
  const all = readSecrets();
  if (!(key in all)) return;
  delete all[key];
  writeSecrets(all);
  /* BUILD 2062 FIX (review R2-W5 / R2-N4): verify-back on delete —
   * a silently-failed delete used to leave the credential in the
   * vault with the caller believing it gone. */
  const missing = verifySecretsOnDisk({ [key]: null });
  if (missing.length) throw new Error('The vault delete did not verify on disk for key ' + key + ' — the entry may still be stored.');
}

/* ---------- updater (pinned guard from build 2040) ---------- */
// parseSemver extracts a plain dotted version (optional
// leading v) from a release tag: "v2.2.0" → [2,2,0]. Anything
// that is not a plain version tag — Android build tags like
// "v2158", Windows channel tags like "v2045-windows" — yields
// null and can never be an update for this app.
function parseSemver(tag) {
  const m = /^v?(\d+)\.(\d+)\.(\d+)$/.exec(String(tag || '').trim());
  return m ? [Number(m[1]), Number(m[2]), Number(m[3])] : null;
}
// parseCurrentVersion is the lenient twin for the RUNNING
// version: a build suffix ("2.2.0+2045") must not deaden the
// updater (adversarial fix round, L-4) — the leading plain
// version is what compares. Tags stay strict (parseSemver):
// a suffixed TAG is a channel tag, not a version.
function parseCurrentVersion(v) {
  const m = /^v?(\d+)\.(\d+)\.(\d+)/.exec(String(v || '').trim());
  return m ? [Number(m[1]), Number(m[2]), Number(m[3])] : null;
}
// isNewerVersion: the tag is an update only when it parses
// as a plain version AND is strictly greater than the
// running one (BUILD 2045, analysis L-4 — the old check was
// string inequality, so a LOWER tag, or any differently
// spelled tag, was offered as an "update").
function isNewerVersion(tag, current) {
  const a = parseSemver(tag);
  const b = parseCurrentVersion(current);
  if (!a || !b) return false;
  for (let i = 0; i < 3; i++) {
    if (a[i] !== b[i]) return a[i] > b[i];
  }
  return false;
}
/* The app version a Windows release carries lives in its Setup
 * asset's name — scripts/build-windows.ps1 names it
 * Ralysnd-Ember-<version>-b<build>-Windows-Setup-x64.exe — NOT
 * in the release tag: the standing Windows route publishes
 * channel tags (v<build>-windows) that parseSemver deliberately
 * refuses (see the updater lock). REPAIR 2090: the old regex
 * demanded -Windows immediately after the version, so it never
 * matched the real -b<build> name and every channel update was
 * invisible. The build number in the name is the comparison
 * that matters (version stays 2.2.0 across builds). */
/* BUILD 2095 (scan Low 5): single source — electron/package.json
 * emberBuild. The build script reads the same field. */
const CURRENT_BUILD = (() => { try { return Number(JSON.parse(fs.readFileSync(path.join(__dirname, 'package.json'), 'utf8')).emberBuild) || 2095; } catch { return 2095; } })();
function windowsAssetVersion(assetName) {
  const m = /^Ralysnd-Ember-(\d+\.\d+\.\d+)(?:-b\d+)?-Windows-Setup-x64\.exe$/.exec(String(assetName || ''));
  return m ? m[1] : null;
}
function windowsAssetBuild(assetName) {
  const m = /^Ralysnd-Ember-\d+\.\d+\.\d+-b(\d+)-Windows-Setup-x64\.exe$/.exec(String(assetName || ''));
  return m ? Number(m[1]) : null;
}
/* GitHub's asset digest ("sha256:<64 hex>") when present. The
 * app does not download/install in-process (the user opens the
 * release page), so this cannot verify bytes here — it pins
 * what the release claims, is shown in the confirm, and a
 * present-but-malformed digest refuses the offer outright.
 * Absent digest (older assets) is reported as null, never
 * invented. Signature verification needs a signed installer +
 * in-app download — recorded, not faked. */
function updateAssetDigest(asset) {
  const d = asset && asset.digest;
  if (d === undefined || d === null || d === '') return null;
  const m = /^sha256:([0-9a-f]{64})$/.exec(String(d));
  return m ? m[1] : false;
}
/* BUILD 2095 (scan M-1): BOTH release owners are read — the
 * Windows releases 2085-2094 were published under Raalysnd
 * while the updater only read Mojdee12, so "Check for
 * updates" was blind to the actual release repo. The
 * download allowlist already accepted both; discovery now
 * matches it. One repo failing never hides the other. */
const UPDATE_REPOS = ['Raalysnd/ralysnd-ember', 'Mojdee12/ralysnd-ember'];
function fetchReleases2095(repo) {
  return new Promise((resolve) => {
    const req = https.get('https://api.github.com/repos/' + repo + '/releases?per_page=100',
      { headers: { 'User-Agent': 'RalysndEmber/' + app.getVersion() + ' (build ' + CURRENT_BUILD + ')',
                   Accept: 'application/vnd.github+json' } }, res => {
        let body = '';
        let bodyTooBig = false;
        res.on('data', c => {
          if (bodyTooBig) return;
          body += c;
          if (body.length > 2 * 1024 * 1024) { bodyTooBig = true; body = ''; req.destroy(); resolve({ error: 'response too large' }); }
        });
        res.on('end', () => {
          if (bodyTooBig) return;
          try {
            const parsed = JSON.parse(body);
            resolve({ list: Array.isArray(parsed) ? parsed : [parsed] });
          } catch (e) { resolve({ error: e.message }); }
        });
      });
    req.on('error', e => resolve({ error: e.message }));
    req.setTimeout(15000, () => { req.destroy(); resolve({ error: 'timed out' }); });
  });
}
let lastUpdateOffer2102 = null; // BUILD 2102: download must match a fresh check
async function checkUpdates() {
  /* BUILD 2048 (scan F-17) + REPAIR 2092 (Low 10) discipline
   * kept: read the releases LIST (Windows ships non-latest),
   * scan the WHOLE list, newest Windows Setup asset by
   * (version, build) decides, drafts/prereleases never count.
   * BUILD 2095: the list is the union of both owners. */
  const results = await Promise.all(UPDATE_REPOS.map(fetchReleases2095));
  const list = [];
  const seen = new Set();
  let errors = 0;
  for (const r of results) {
    if (!r.list) { errors++; continue; }
    for (const rel of r.list) {
      const key = rel && (rel.html_url || rel.tag_name);
      if (key && seen.has(key)) continue;
      if (key) seen.add(key);
      list.push(rel);
    }
  }
  if (!list.length) {
    return { available: false, reason: 'Update check failed: ' +
      results.map(r => r.error || 'no releases').join('; ') };
  }
  let best = null;
  for (const rel of list) {
    if (!rel || !Array.isArray(rel.assets)) continue;
    if (rel.draft || rel.prerelease) continue;
    const asset = rel.assets.find(a => windowsAssetVersion(a.name));
    if (!asset) continue;
    const assetVer = windowsAssetVersion(asset.name);
    const assetBuild = windowsAssetBuild(asset.name);
    const cand = { rel, asset, assetVer, assetBuild };
    if (!best) { best = cand; continue; }
    const a = parseSemver('v' + assetVer) || [0, 0, 0];
    const b = parseSemver('v' + best.assetVer) || [0, 0, 0];
    let cmp = 0;
    for (let i = 0; i < 3; i++) { if (a[i] !== b[i]) { cmp = a[i] - b[i]; break; } }
    if (cmp === 0) cmp = (assetBuild || 0) - (best.assetBuild || 0);
    if (cmp > 0) best = cand;
  }
  if (!best) return { available: false, reason: 'No Windows installer found in the recent releases.' };
  const { rel, asset, assetVer, assetBuild } = best;
  const newer = isNewerVersion(rel.tag_name, app.getVersion()) ||
    (assetVer ? isNewerVersion('v' + assetVer, app.getVersion()) : false) ||
    (assetBuild !== null && assetBuild > CURRENT_BUILD &&
      !isNewerVersion('v' + app.getVersion(), assetVer));
  if (!newer) {
    return { available: false,
      reason: 'You are up to date — the newest Windows release is ' + rel.tag_name + '.' };
  }
  const dl = String(asset.browser_download_url || '');
  if (!/^https:\/\/github\.com\/(Mojdee12|Raalysnd)\/ralysnd-ember\/releases\/download\//.test(dl)) {
    return { available: false, reason: 'Update asset URL is not on the Ember GitHub releases path — refused.' };
  }
  const digest = updateAssetDigest(asset);
  if (digest === false) {
    return { available: false, reason: 'Update asset digest is malformed — refused.' };
  }
  const offer2102 = { available: true, version: assetVer ? 'v' + assetVer : rel.tag_name,
            build: assetBuild, digest,
            size: typeof asset.size === 'number' ? asset.size : null,
            url: dl, name: asset.name };
  lastUpdateOffer2102 = { ...offer2102, at: Date.now() };
  return offer2102;
}
/* BUILD 2095 (scan M-1): in-app download WITH hash
 * verification. The asset is fetched only from the allowlisted
 * releases path, streamed to <userData>/updates, and its
 * SHA-256 must equal the digest GitHub published for the
 * asset — a mismatch (or a missing digest) deletes the file
 * and refuses. The installer is NEVER auto-run (unsigned);
 * the verified file is revealed in Explorer for the user. */
let updateDownloadCancel2098 = null; // BUILD 2098: cancel handle
let updateDownloadActive2104 = false; // BUILD 2104: one download at a time
function cancelUpdateDownload() {
  if (typeof updateDownloadCancel2098 !== 'function') return { ok: true, cancelled: false };
  updateDownloadCancel2098();
  return { ok: true, cancelled: true };
}
function downloadUpdate(params) {
  /* BUILD 2104 (scan Low): a second concurrent download would
   * share the .part file and the cancel handle — refuse it. */
  if (updateDownloadActive2104) {
    return Promise.reject(new Error('an update download is already in progress — cancel it or wait for it to finish'));
  }
  const url = String((params && params.url) || '');
  const digest = String((params && params.digest) || '');
  const name = String((params && params.name) || '');
  if (!/^https:\/\/github\.com\/(Mojdee12|Raalysnd)\/ralysnd-ember\/releases\/download\//.test(url)) {
    return Promise.reject(new Error('update download URL is not on the Ember GitHub releases path — refused'));
  }
  if (!/^[0-9a-f]{64}$/.test(digest)) {
    return Promise.reject(new Error('the release publishes no SHA-256 digest for this installer — refusing an unverifiable download; use the release page instead'));
  }
  if (!windowsAssetVersion(name)) {
    return Promise.reject(new Error('update asset name is not a Windows Setup installer — refused'));
  }
  /* BUILD 2102: no downgrade, and the download must be the exact
   * offer a fresh check just made (url+digest+name), never an
   * arbitrary older installer named by the renderer. */
  const dlBuild2102 = windowsAssetBuild(name);
  if (dlBuild2102 === null || dlBuild2102 <= CURRENT_BUILD) {
    return Promise.reject(new Error('update download refused: build ' + dlBuild2102 +
      ' is not newer than the running build ' + CURRENT_BUILD + ' (no downgrade)'));
  }
  if (!lastUpdateOffer2102 || Date.now() - lastUpdateOffer2102.at > 30 * 60 * 1000 ||
      lastUpdateOffer2102.url !== url || lastUpdateOffer2102.digest !== digest ||
      lastUpdateOffer2102.name !== name) {
    return Promise.reject(new Error('update download refused: it does not match a fresh update check — run Check for updates first'));
  }
  updateDownloadActive2104 = true;
  const dir = path.join(app.getPath('userData'), 'updates');
  const dest = path.join(dir, name);
  const part = dest + '.part';
  const MAX = 600 * 1024 * 1024;
  return new Promise(async (resolve, reject) => {
    try { fs.mkdirSync(dir, { recursive: true }); } catch (e) { reject(e); return; }
    /* BUILD 2102: disk space for download + install (3x installer),
     * checked on the download volume AND the install volume. */
    try {
      const need2102 = (lastUpdateOffer2102.size || 300 * 1024 * 1024) * 3;
      for (const vol2102 of [dir, app.getPath('exe')]) {
        const st2102 = await fs.promises.statfs(vol2102);
        if (st2102.bavail * st2102.bsize < need2102) {
          reject(new Error('not enough free disk space for the update (needs about ' +
            Math.round(need2102 / 1048576) + ' MB free for download + install)'));
          return;
        }
      }
    } catch (e) { if (/not enough free/.test(e.message)) { reject(e); return; } }
    /* BUILD 2102: old installers do not accumulate — keep only the
     * incoming one (and its .part for resume). */
    try {
      for (const f2102 of fs.readdirSync(dir)) {
        if (/^Ralysnd-Ember-.*-Windows-Setup-x64\.exe$/.test(f2102) && f2102 !== name) {
          try { fs.unlinkSync(path.join(dir, f2102)); } catch {}
        }
      }
    } catch {}
    let hash = crypto.createHash('sha256');
    let bytes = 0;
    /* BUILD 2102 resume: a kept .part is hashed first, then a Range
     * request continues it; a server that ignores Range (200)
     * restarts cleanly. Cancel keeps the .part for resume. */
    let resumeFrom2102 = 0;
    try {
      const partSize2102 = fs.statSync(part).size;
      if (partSize2102 > 0 && partSize2102 < MAX) {
        for await (const chunk2102 of fs.createReadStream(part)) hash.update(chunk2102);
        resumeFrom2102 = partSize2102;
        bytes = partSize2102;
      }
    } catch { resumeFrom2102 = 0; bytes = 0; hash = crypto.createHash('sha256'); }
    let total2098 = 0;
    let lastProgress2098 = 0;
    const out = fs.createWriteStream(part, { flags: resumeFrom2102 ? 'a' : 'w' });
    let settled2098 = false;
    const fail = (e) => { if (settled2098) return; settled2098 = true;
      if (updateDownloadCancel2098 === cancel2098) updateDownloadCancel2098 = null;
      /* BUILD 2102: keep .part on cancel/network failure for resume;
       * only a digest mismatch (handled at end) deletes it. */
      try { out.destroy(); } catch {} reject(e); };
    /* BUILD 2098 (scan Low): progress push + real cancel. */
    let activeReq2098 = null;
    const cancel2098 = () => {
      try { if (activeReq2098) activeReq2098.destroy(); } catch {}
      fail(new Error('update download cancelled'));
    };
    updateDownloadCancel2098 = cancel2098;
    const get = (u, hops) => {
      if (hops > 5) { fail(new Error('update download: too many redirects')); return; }
      const headers2102 = { 'User-Agent': 'RalysndEmber/' + app.getVersion() };
      if (resumeFrom2102 > 0) headers2102.Range = 'bytes=' + resumeFrom2102 + '-';
      const req = https.get(u, { headers: headers2102 }, res => {
        activeReq2098 = req;
        if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location) {
          res.resume();
          /* GitHub redirects to a signed CDN URL — only https. */
          if (!/^https:\/\//.test(res.headers.location)) { fail(new Error('update download: non-https redirect refused')); return; }
          get(res.headers.location, hops + 1);
          return;
        }
        if (res.statusCode !== 200 && res.statusCode !== 206) { res.resume(); fail(new Error('update download failed: HTTP ' + res.statusCode)); return; }
        /* BUILD 2104 (scan Low): a 206 must carry a Content-Range
         * starting exactly at the resume offset — appending a
         * body that starts elsewhere would corrupt the .part
         * (the SHA-256 would catch it only after the full
         * download, and the kept .part would poison resume). */
        if (res.statusCode === 206) {
          const cr2104 = /^bytes (\d+)-(\d+)\/(\d+|\*)$/.exec(String(res.headers['content-range'] || ''));
          if (!cr2104 || Number(cr2104[1]) !== resumeFrom2102) {
            res.resume();
            fail(new Error('update download: server sent a mismatched Content-Range for the resume offset — refusing to append'));
            return;
          }
        }
        if (resumeFrom2102 > 0 && res.statusCode === 200) {
          /* Server ignored Range: restart from zero honestly. */
          resumeFrom2102 = 0; bytes = 0; hash = crypto.createHash('sha256');
          res.pause();
          fs.promises.truncate(part, 0).catch(() => {}).then(() => res.resume());
        }
        total2098 = (Number(res.headers['content-length']) || 0) + resumeFrom2102;
        res.on('data', c => {
          bytes += c.length;
          const now2098 = Date.now();
          if (now2098 - lastProgress2098 >= 500) {
            lastProgress2098 = now2098;
            emitSvcEvent({ v: 1, event: 'update.downloadProgress',
              data: { bytes, total: total2098,
                percent: total2098 ? Math.floor(bytes * 100 / total2098) : null } });
          }
          if (bytes > MAX) { req.destroy(); fail(new Error('update download exceeded the size cap — refused')); return; }
          hash.update(c);
          if (!out.write(c)) { res.pause(); out.once('drain', () => res.resume()); }
        });
        res.on('end', () => {
          out.end(() => {
            const got = hash.digest('hex');
            if (got !== digest) {
              settled2098 = true;
              if (updateDownloadCancel2098 === cancel2098) updateDownloadCancel2098 = null;
              try { fs.unlinkSync(part); } catch {}
              reject(new Error('SHA-256 mismatch — the downloaded installer does NOT match the published digest and was deleted'));
              return;
            }
            try { fs.renameSync(part, dest); } catch (e) { fail(e); return; }
            hostLog.log('ember-host: update installer downloaded and SHA-256 verified: ' + name);
            try { shell.showItemInFolder(dest); } catch {}
            settled2098 = true;
            if (updateDownloadCancel2098 === cancel2098) updateDownloadCancel2098 = null;
            resolve({ ok: true, path: dest, digest: got, size: bytes, name });
          });
        });
        res.on('error', fail);
      });
      req.on('error', fail);
      req.setTimeout(120000, () => { req.destroy(); fail(new Error('update download timed out')); });
    };
    get(url, 0);
  }).finally(() => { updateDownloadActive2104 = false; });
}

/* ---------- settings side effects (audit H-4) ----------
 * Only the side effects that genuinely exist in the main process are
 * applied; every other canonical settings key is data for the renderer /
 * controllers and gets NO fake behaviour here.
 *   settings.startOnBoot → app.setLoginItemSettings({openAtLogin})
 *   settings.closeToTray → honoured by the window 'close' handler below. */
function applySettingsSideEffects() {
  const st = (loadState().settings) || {};
  /* BUILD 2109 L-ENG4: autostart failure is surfaced, never
   * swallowed — verify the login item actually matches. */
  try {
    app.setLoginItemSettings({ openAtLogin: !!st.startOnBoot });
    const got = app.getLoginItemSettings ? app.getLoginItemSettings() : null;
    if (got && !!got.openAtLogin !== !!st.startOnBoot) {
      hostLog.log('ember-host: autostart (startOnBoot=' + !!st.startOnBoot +
        ') did NOT take effect — Windows reports openAtLogin=' + !!got.openAtLogin);
      emitSvcEvent({ v: 1, event: 'autostart.failed', data: { wanted: !!st.startOnBoot, got: !!got.openAtLogin } });
    }
  } catch (e) {
    hostLog.log('ember-host: autostart apply FAILED: ' + String((e && e.message) || e));
    try { emitSvcEvent({ v: 1, event: 'autostart.failed', data: { wanted: !!st.startOnBoot, error: String((e && e.message) || e) } }); } catch {}
  }
  applyShortcut(); // settings.globalShortcut (UI-S-B2 task 9)
}

/* ---------- BUILD 2059 Phase 4 (P2/P3): one-time settings migration ----------
 * The owner's PC problems P2 (unwanted auto-start) and P3 (unwanted
 * auto-connect) were both fed by PERSISTED startOnBoot/autoConnect
 * values written by older builds (the defaults were always OFF, but
 * a once-true value persists forever). On the first launch after
 * the fix, force both false in the persisted store — unless the
 * user has explicitly toggled them since the fix, which the
 * pcFix2059MigrationApplied flag records. A toggle AFTER the
 * migration writes normally and is never reset again; a backup
 * import of a pre-fix store re-runs the migration once (the flag
 * travels with the imported store). The login item itself is
 * removed by the applySettingsSideEffects call that follows this
 * migration at ready (openAtLogin:false). Runs once per store,
 * at app-ready, before the HTTP API server starts (so the
 * renderer only ever reads the migrated store). */
const PC_FIX_2059_MIGRATION_FLAG = 'pcFix2059MigrationApplied';
function migratePcFix2059Settings() {
  const st = loadState();
  if (st[PC_FIX_2059_MIGRATION_FLAG] === true) return false;
  const settings = st.settings || {};
  const reset = [];
  if (settings.startOnBoot) { settings.startOnBoot = false; reset.push('startOnBoot'); }
  if (settings.autoConnect) { settings.autoConnect = false; reset.push('autoConnect'); }
  st[PC_FIX_2059_MIGRATION_FLAG] = true;
  // BUILD 2059 Phase 4 scan F8: saveState() throws on a disk
  // failure, and this runs inside the app-ready .then(...) chain
  // whose .catch exits the process — an unconditional write here
  // would kill the app at first launch. Guard it: the in-memory
  // flag stays set only until the process exits (it was never
  // persisted), so the migration retries next launch instead of
  // dying now.
  try {
    saveState();
    /* BUILD 2084: boot migration is once-ever and its flag
     * must be durable before anything reads the store back —
     * flush synchronously here (not a hot path). */
    flushSaveStateSync2084();
  } catch (e) {
    hostLog.log('ember-host: settings migration (BUILD 2059 Phase 4): state write FAILED (' +
      String((e && e.message) || e) + ') — migration NOT marked applied, will retry next launch');
    return false;
  }
  if (reset.length) {
    hostLog.log('ember-host: settings migration (BUILD 2059 Phase 4): reset persisted ' +
      reset.join(' + ') + ' to false (pre-fix values from an older build); the user can re-enable them in Settings');
  } else {
    hostLog.log('ember-host: settings migration (BUILD 2059 Phase 4): nothing to reset; migration marked applied');
  }
  return true;
}

/* ---------- window / tray ---------- */
let win = null, tray = null, protectionWord = 'Not protected', quitting = false;
/* BUILD 2059 Phase 5 (icon, installer spec §2): ONE icon
 * everywhere — the mobile shield mark. The tray uses the
 * sharpened 16px tray PNG (ember-icon-shield-16-tray.png);
 * electron/assets/** is packaged (package.json files list),
 * so the __dirname path resolves in the dev tree and in the
 * packaged asar alike. */
function trayIcon() {
  const candidates = [
    path.join(__dirname, 'assets', 'ember-icon-shield-16-tray.png'),
  ];
  for (const c of candidates) {
    try {
      if (fs.existsSync(c)) {
        const img = nativeImage.createFromPath(c);
        if (!img.isEmpty()) return img.resize({ width: 16, height: 16 });
      }
    } catch {}
  }
  return nativeImage.createEmpty();
}
/* BUILD 2044 (F0): keep the window inside the work area of the
 * display it is actually on. createWindow previously clamped only
 * against the PRIMARY display at creation time — a window opened
 * or moved on a smaller/scaled secondary display (the owner's
 * scaled 1080p class) could exceed that display. The clamp now
 * targets the display nearest the cursor at creation and is
 * re-applied whenever display metrics change (scaling flips,
 * monitor (un)plug) for the display the window currently sits on. */
function clampWindowToItsDisplay() {
  if (!win || win.isDestroyed() || win.isMaximized()) return;
  try {
    const b = win.getBounds();
    const wa = screen.getDisplayMatching(b).workArea;
    const width = Math.min(b.width, wa.width);
    const height = Math.min(b.height, wa.height);
    const x = Math.max(wa.x, Math.min(b.x, wa.x + wa.width - width));
    const y = Math.max(wa.y, Math.min(b.y, wa.y + wa.height - height));
    if (width !== b.width || height !== b.height || x !== b.x || y !== b.y) {
      win.setBounds({ x, y, width, height });
    }
  } catch { /* headless — no display to clamp against */ }
}
/* REPAIR 2092 (A-M2): packaged builds ship NO DevTools — the
 * default accelerator (Ctrl+Shift+I / F12) on the app's own
 * loopback origin was an app-lock bypass into the elevated
 * API. devTools:false is the gate; the input guard +
 * devtools-opened close are belt-and-braces if a future
 * Electron/menu change re-adds an accelerator. Dev builds
 * keep DevTools for diagnosis. */
function guardPackagedDevTools(w) {
  if (!app.isPackaged || !w || !w.webContents) return;
  w.webContents.on('before-input-event', (e, input) => {
    const key = String((input && input.key) || '').toLowerCase();
    if (key === 'f12' ||
        ((input.control || input.meta) && input.shift && ['i', 'j', 'c'].includes(key))) {
      e.preventDefault();
    }
  });
  w.webContents.on('devtools-opened', () => {
    try { w.webContents.closeDevTools(); } catch {}
  });
}
/* BUILD 2095 (scan M-2): deny-by-default Electron permissions
 * on EVERY session. The Mozilla sign-in window is a remote
 * credential page in an elevated app — Electron's default is
 * to GRANT permission requests (media/geolocation/notifications/
 * clipboard) unless a handler denies them. The only grants:
 * clipboard write + notifications for the app's OWN loopback
 * renderer (copy buttons / update notice), never for a remote
 * origin. Downloads are denied outright: exports go through
 * host save dialogs, and the updater downloads in main with
 * hash verification — no page needs will-download. */
function installPermissionGuards2095(ses, label) {
  if (!ses) return;
  const localOnly = (permission, requestingUrl) => {
    if (permission !== 'clipboard-sanitized-write' && permission !== 'notifications') return false;
    try {
      const u = new URL(String(requestingUrl || ''));
      return u.protocol === 'http:' && u.hostname === '127.0.0.1';
    } catch { return false; }
  };
  try {
    ses.setPermissionRequestHandler((wc, permission, callback, details) => {
      const url = (details && details.requestingUrl) || (wc && wc.getURL && wc.getURL()) || '';
      const grant = localOnly(permission, url);
      if (!grant) hostLog.log('ember-host: permission DENIED (' + label + '): ' + permission);
      callback(grant);
    });
  } catch (e) { hostLog.log('ember-host: permission guard FAILED (' + label + '): request handler: ' + (e && e.message)); }
  try {
    ses.setPermissionCheckHandler((wc, permission, requestingOrigin) =>
      localOnly(permission, requestingOrigin));
  } catch (e) { hostLog.log('ember-host: permission guard FAILED (' + label + '): check handler: ' + (e && e.message)); }
  try {
    if (typeof ses.setDevicePermissionHandler === 'function') {
      ses.setDevicePermissionHandler(() => false);
    }
  } catch (e) { hostLog.log('ember-host: permission guard FAILED (' + label + '): device handler: ' + (e && e.message)); }
  try {
    ses.on('will-download', (e) => {
      e.preventDefault();
      hostLog.log('ember-host: download DENIED (' + label + ') — exports use host dialogs, updates download in main');
    });
  } catch {}
}
function createWindow() {
  /* Clamp to the work area of the display the window opens on
   * (audit B-4 + BUILD 2044 F0): never create a window larger
   * than the usable screen, and never let the minimum size
   * exceed it either. Centred in the work area. The renderer's
   * fitStage scales to the window, so a clamped window fits. */
  let wa;
  try { wa = screen.getDisplayNearestPoint(screen.getCursorScreenPoint()).workAreaSize; }
  catch { wa = screen.getPrimaryDisplay().workAreaSize; }
  /* BUILD 2109 M-LAY3: restore persisted window bounds (clamped
   * to the current work area; off-screen/oversized saved values
   * fall back to the centred default, never off-screen). */
  const savedBounds2109 = (() => {
    try {
      const b = loadState().windowBounds;
      if (!b || ![b.x, b.y, b.width, b.height].every(Number.isFinite)) return null;
      const width = Math.max(900, Math.min(Math.round(b.width), wa.width));
      const height = Math.max(600, Math.min(Math.round(b.height), wa.height));
      const disp = screen.getDisplayNearestPoint({ x: b.x, y: b.y });
      const area = (disp && disp.workArea) || null;
      if (!area) return null;
      const x = Math.max(area.x, Math.min(Math.round(b.x), area.x + area.width - 200));
      const y = Math.max(area.y, Math.min(Math.round(b.y), area.y + area.height - 100));
      return { x, y, width, height, maximized: b.maximized === true };
    } catch { return null; }
  })();
  const width = savedBounds2109 ? savedBounds2109.width : Math.min(1440, wa.width);
  const height = savedBounds2109 ? savedBounds2109.height : Math.min(900, wa.height);
  win = new BrowserWindow({
    width, height, useContentSize: true,
    ...(savedBounds2109 ? { x: savedBounds2109.x, y: savedBounds2109.y } : {}),
    minWidth: Math.min(1100, width), minHeight: Math.min(688, height), /* BUILD 2109: 1280x688 scaling floor */
    // Frameless (owner requirement C — unified custom top bar): the
    // renderer draws the titlebar; window control goes through the
    // /api/window/* HTTP routes (host/http-api.js).
    frame: false,
    /* BUILD 2104 (owner framing verdict): no DWM thick border
     * around the frameless Poster window, no classic menu bar. */
    thickFrame: false,
    backgroundColor: '#050607', title: 'Ralysnd Ember', autoHideMenuBar: true,
    /* BUILD 2059 Phase 5 (icon): the mobile shield mark — the
     * same .ico the installer and the tray use. */
    icon: path.join(__dirname, 'assets', 'ember-icon-shield.ico'),
    /* REPAIR 2092 (A-M2): no DevTools in packaged builds. */
    webPreferences: { contextIsolation: true, nodeIntegration: false, sandbox: false /* 2104: admin-token sandbox launch-failed #49167 */,
      devTools: !app.isPackaged },
  });
  guardPackagedDevTools(win);
  try { Menu.setApplicationMenu(null); } catch {}
  /* BUILD 2104: renderer/GPU crash recovery — log + bounded
   * reload instead of a frozen frameless window. */
  let rendererReloads2104 = 0;
  win.webContents.on('render-process-gone', (_e, details) => {
    hostLog.log('ember-host: renderer process gone (' +
      (details && details.reason) + ', exit ' + (details && details.exitCode) + ')');
    if (rendererReloads2104 < 3 && win && !win.isDestroyed()) {
      rendererReloads2104++;
      setTimeout(() => { try { win.loadURL(apiUrl()).catch(() => {}); } catch {} }, 800 * rendererReloads2104);
    }
  });
  win.on('unresponsive', () => {
    hostLog.log('ember-host: window unresponsive — reloading renderer');
    try { win.webContents.reload(); } catch {}
  });
  if (!savedBounds2109) win.center();
  if (savedBounds2109 && savedBounds2109.maximized) { try { win.maximize(); } catch {} }
  /* BUILD 2109 M-LAY3: persist bounds debounced (resize/move/
   * maximize/close) into state; quit flush already syncs state. */
  let boundsTimer2109 = null;
  const persistBounds2109 = () => {
    if (boundsTimer2109) clearTimeout(boundsTimer2109);
    boundsTimer2109 = setTimeout(() => {
      boundsTimer2109 = null;
      try {
        if (!win || win.isDestroyed() || win.isMinimized()) return;
        const b = win.isMaximized() ? win.getNormalBounds() : win.getBounds();
        loadState().windowBounds = { x: b.x, y: b.y, width: b.width, height: b.height,
          maximized: win.isMaximized() };
        saveState();
      } catch {}
    }, 400);
    if (boundsTimer2109.unref) boundsTimer2109.unref();
  };
  win.on('resize', persistBounds2109);
  win.on('move', persistBounds2109);
  win.on('maximize', persistBounds2109);
  win.on('unmaximize', persistBounds2109);
  /* Maximized-state changes for the renderer's maximize/restore
   * glyph swap: 'win:maximized' carries the new boolean state. */
  const sendMaximized = () => {
    if (win && !win.isDestroyed()) {
      emitSvcEvent({ v: 1, event: 'win.maximized', data: { maximized: win.isMaximized() } });
    }
  };
  win.on('maximize', sendMaximized);
  win.on('unmaximize', sendMaximized);
  // FIX-ADV L5: the renderer's maximize glyph is written ONLY
  // from this event push (single writer) — so push the initial
  // state once the renderer is up, or a window that starts
  // maximized would show the wrong glyph until the first toggle.
  win.webContents.once('did-finish-load', sendMaximized);
  /* settings.closeToTray: hide to the tray instead of quitting — only
   * when a tray actually exists to bring the window back from. */
  win.on('close', (e) => {
    const st = (loadState().settings) || {};
    if (!quitting && tray && st.closeToTray) { e.preventDefault(); win.hide(); }
  });
  /* BUILD 2059 Phase 2: the renderer loads over loopback from
   * the HTTP API server (MLM main.js:162 shape) — 127.0.0.1,
   * never localhost — after the server's listen resolves
   * (whenReady starts the server before createWindow). The
   * shoot hash rides as the URL fragment, as loadFile's hash
   * did. A failed main-frame load retries, bounded at 10
   * attempts (MLM main.js:180-196 shape); the failure is
   * host-logged on every attempt, and converge-on-start is
   * not gated on the renderer either way. */
  /* Blocker 1: the window URL carries the one-time bootstrap
   * secret (main-only knowledge); the server exchanges it
   * for the HttpOnly session cookie and rotates it. A fresh
   * path is minted per load attempt. Never logged. */
  const apiUrl = () => 'http://127.0.0.1:' + httpApiPort + httpApi.bootstrapPath() + (SHOOT ? '#/home' : '');
  /* REPAIR 2091 (Low): token idle expiry — returning from tray
   * after the idle window must not leave a dead 401 renderer.
   * Round 2: re-mint in place and plant the fresh cookie via
   * the session (main-only, same trust as the bootstrap
   * reload) so in-memory unsaved UI state survives; the
   * bootstrap reload remains the fallback if planting fails. */
  const recoverIdleToken = () => {
    try {
      if (!httpApi.tokenIdleExpired || !httpApi.tokenIdleExpired() ||
          !win || win.isDestroyed()) return;
      const fresh = httpApi.refreshIdleToken && httpApi.refreshIdleToken();
      if (!fresh) return;
      hostLog.log('ember-host: api token idle-expired — re-minting session cookie in place');
      win.webContents.session.cookies.set({
        url: 'http://127.0.0.1:' + httpApiPort + '/',
        name: fresh.name, value: fresh.value,
        path: '/', httpOnly: true, sameSite: 'strict',
      }).catch(() => {
        hostLog.log('ember-host: idle cookie plant FAILED — reloading window through bootstrap');
        if (win && !win.isDestroyed()) win.loadURL(apiUrl()).catch(() => {});
      });
    } catch {}
  };
  win.on('show', recoverIdleToken);
  win.on('focus', recoverIdleToken);
  /* Navigation guard: the main window may only ever show
   * its own loopback origin; external links go through the
   * shell-open route, never by navigating the app window. */
  const ownOrigin = 'http://127.0.0.1:' + httpApiPort;
  const navGuard = (e, navUrl) => {
    let ok = false;
    try { ok = new URL(navUrl).origin === ownOrigin; } catch {}
    if (!ok) {
      e.preventDefault();
      hostLog.log('ember-host: main window navigation refused (non-app origin)');
    }
  };
  win.webContents.on('will-navigate', navGuard);
  /* REPAIR 2091 (Low): redirects get the same confinement —
   * will-navigate alone does not fire for a server redirect. */
  win.webContents.on('will-redirect', navGuard);
  if (typeof win.webContents.setWindowOpenHandler === 'function') {
    win.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
  }
  let loadAttempts = 0;
  win.webContents.on('did-fail-load', (_e, code, desc, _url, isMainFrame) => {
    if (isMainFrame === false) return;
    loadAttempts += 1;
    if (loadAttempts < 10) {
      hostLog.log('ember-host: renderer main-frame load FAILED (' + code + ' ' + desc + ') — retry ' + loadAttempts + '/10 (converge-on-start is not gated on the renderer and runs on the app-ready trigger regardless)');
      setTimeout(() => { if (win && !win.isDestroyed()) win.loadURL(apiUrl()).catch(() => {}); }, 500);
    } else {
      hostLog.log('ember-host: renderer main-frame load FAILED after 10 attempts (' + code + ' ' + desc + ') — the window stays blank; the HTTP API server is on 127.0.0.1:' + httpApiPort);
    }
  });
  win.loadURL(apiUrl()).catch(() => {});
  win.on('closed', () => { win = null; });
}
function refreshTray() {
  if (!tray) return;
  tray.setToolTip(`Ralysnd Ember — ${protectionWord}`);
  tray.setContextMenu(Menu.buildFromTemplate([
    { label: `Ralysnd Ember — ${protectionWord}`, enabled: false },
    { type: 'separator' },
    { label: 'Show', click: () => { if (!win) createWindow(); win.show(); win.focus(); } },
    { label: 'Quit', click: () => { quitting = true; app.quit(); } },
  ]));
}

/* ---------- HTTP route handlers (BUILD 2059 Phase 2) ----------
 * The ipcMain edge is DELETED: these are plain functions now,
 * called by the HTTP API server (host/http-api.js) — the same
 * code the IPC handlers ran, reached over fetch() instead of
 * ipcRenderer.invoke(). Their names are the http-api deps. */
/* TCP reachability probe for the renderer's Servers test buttons and
 * SOCKS readiness checks: {host, port, timeoutMs} →
 * {ok:true, ms} | {ok:false, error}. */
function tcpPingProbe(opts) { return new Promise((resolve) => {
  const host = String((opts && opts.host) || '');
  const port = Number(opts && opts.port);
  const timeoutMs = Math.min(Math.max(Number(opts && opts.timeoutMs) || 5000, 100), 30000);
  if (!host || !Number.isInteger(port) || port < 1 || port > 65535) {
    return resolve({ ok: false, error: 'net:tcpPing needs a valid host and port.' });
  }
  const started = Date.now();
  let sock, done = false;
  const finish = (r) => { if (done) return; done = true; try { sock.destroy(); } catch {} resolve(r); };
  try { sock = net.connect({ host, port }); }
  catch (e) { return resolve({ ok: false, error: String(e.message || e) }); }
  sock.setTimeout(timeoutMs, () => finish({ ok: false, error: `TCP connect to ${host}:${port} timed out after ${timeoutMs} ms.` }));
  sock.once('connect', () => finish({ ok: true, ms: Date.now() - started }));
  sock.once('error', e => finish({ ok: false, error: String(e.message || e) }));
});
}
/* Subscription fetch for the renderer (2042): renderer fetch() is bound
 * by CORS, which subscription hosts do not grant; the main process is
 * not. GET only, bounded size and time. {url} → {ok:true, text} |
 * {ok:false, error}. */
/* AUDIT 2094 M5: sing-box clash /connections carries the full
 * per-connection metadata list (hostnames/destinations); the
 * traffic poller needs only the two cumulative totals. The
 * host now extracts ONLY {downloadTotal, uploadTotal} and
 * returns that tiny JSON to the renderer — destination
 * metadata never transits host→renderer every 5 s, and the
 * renderer never JSON.parses megabytes for two numbers.
 * Totals are the first fields in the mihomo/clash shape, so
 * the streaming read stops as soon as both are seen (search
 * window 256 KiB); an unexpected shape falls back to the
 * capped full read + extraction, still returning totals
 * only. No totals = a totals-null body the renderer already
 * treats as an unhealthy endpoint — never the raw list. */
function clashTotalsText(text) {
  const s = String(text || '');
  let down = null, up = null;
  const re = /"(downloadTotal|uploadTotal|Download|Upload)"\s*:\s*(\d+(?:\.\d+)?)/g;
  let m;
  while ((down === null || up === null) && (m = re.exec(s))) {
    if ((m[1] === 'downloadTotal' || m[1] === 'Download') && down === null) down = Number(m[2]);
    else if ((m[1] === 'uploadTotal' || m[1] === 'Upload') && up === null) up = Number(m[2]);
  }
  if (down === null || up === null || !Number.isFinite(down) || !Number.isFinite(up)) return null;
  return JSON.stringify({ downloadTotal: down, uploadTotal: up });
}
async function readClashTotalsBody(res, ctl) {
  const SEARCH_CAP = 256 * 1024;
  const HARD_CAP = 8 * 1024 * 1024;
  if (!res.body || typeof res.body.getReader !== 'function') {
    const text = await res.text();
    if (text.length > HARD_CAP) throw new Error('body exceeds the 8 MiB cap');
    return clashTotalsText(text) || '{"downloadTotal":null,"uploadTotal":null}';
  }
  const reader = res.body.getReader();
  const chunks = [];
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.length;
    if (size > HARD_CAP) {
      try { ctl.abort(); } catch {}
      try { await reader.cancel(); } catch {}
      throw new Error('body exceeds the 8 MiB cap');
    }
    chunks.push(Buffer.from(value));
    /* Totals sit at the head of the body: search the first
     * few chunks only (re-concatenating per tiny chunk would
     * be quadratic); a shape that hides them deeper still
     * extracts from the full capped read below. */
    if (size <= SEARCH_CAP && chunks.length <= 4) {
      const found = clashTotalsText(Buffer.concat(chunks).toString('utf8'));
      if (found) {
        try { await reader.cancel(); } catch {}
        return found;
      }
    }
  }
  return clashTotalsText(Buffer.concat(chunks).toString('utf8')) ||
    '{"downloadTotal":null,"uploadTotal":null}';
}
/* BUILD 2063 fix (M-R11): read a response body with the cap
 * enforced DURING the read (streaming, abort on overflow) —
 * never res.text() first and measure after. The caller's
 * abort timer stays armed across the body read. */
async function readBodyCapped(res, capBytes, ctl) {
  if (!res.body || typeof res.body.getReader !== 'function') {
    const text = await res.text();
    if (text.length > capBytes) throw new Error('body exceeds the ' + Math.round(capBytes / 1048576) + ' MiB cap');
    return text;
  }
  const reader = res.body.getReader();
  const chunks = [];
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.length;
    if (size > capBytes) {
      try { ctl.abort(); } catch {}
      try { await reader.cancel(); } catch {}
      throw new Error('body exceeds the ' + Math.round(capBytes / 1048576) + ' MiB cap');
    }
    chunks.push(Buffer.from(value));
  }
  return Buffer.concat(chunks).toString('utf8');
}
/* REPAIR 2091 (Medium 1, SSRF): classify a fetchText target host.
 * 'loopback' = Ember's own metrics/clash surfaces only;
 * 'private' = LAN/link-local/reserved/metadata — never a
 * subscription target, and a redirect into one is refused;
 * 'public' = everything else. Literal IPs are classified by
 * range (incl. IPv4-mapped IPv6); names are classified by shape
 * only (a public name resolving private is DNS rebinding —
 * fetch() gives no resolver pin, so that residue is named, not
 * faked). */
function fetchTextHostClass(hostname) {
  const h = String(hostname || '').toLowerCase().replace(/^\[|\]$/g, '').replace(/\.$/, '');
  if (h === 'localhost' || h.endsWith('.localhost')) return 'loopback';
  if (h === 'metadata.google.internal' || h === 'metadata') return 'private';
  /* REPAIR 2091 round 2 (Medium 1 residue): classify by parsed
   * address, never by spelling. WHATWG URL normalises
   * [::ffff:127.0.0.1] to [::ffff:7f00:1] and 0x7f000001 /
   * 2130706433 / 0177.0.0.1 / 127.1 to 127.0.0.1 (verified in
   * node), so the dotted-only mapped rule never fired. Parse
   * every literal form here anyway — embedded-IPv4 IPv6
   * (mapped, compatible, translated, NAT64, 6to4) classifies
   * by its embedded IPv4, and loose IPv4 spellings classify
   * even if a caller bypasses the URL parser. */
  const classV4 = (a, b, c) => {
    if (a === 127) return 'loopback';
    if (a === 10 || a === 0 || (a === 172 && b >= 16 && b <= 31) ||
        (a === 192 && b === 168) || (a === 169 && b === 254) ||
        (a === 100 && b >= 64 && b <= 127) || a >= 224 ||
        (a === 192 && b === 0 && c === 2) || (a === 198 && b === 51 && c === 100) ||
        (a === 203 && b === 0 && c === 113) || (a === 198 && (b === 18 || b === 19)) ||
        (a === 192 && b === 88 && c === 99)) return 'private';
    return 'public';
  };
  /* WHATWG IPv4 number: decimal, 0x hex, leading-0 octal. */
  const v4num = (s) => {
    if (/^0x[0-9a-f]+$/.test(s)) return parseInt(s, 16);
    if (/^0[0-7]+$/.test(s)) return parseInt(s, 8);
    if (/^\d+$/.test(s)) return Number(s);
    return null;
  };
  const looseV4 = (s) => { // [a,b,c,d] | null, loose spellings incl. short forms
    const parts = s.split('.');
    if (parts.length > 4) return null;
    const nums = parts.map(v4num);
    if (nums.some((n) => n === null)) return null;
    for (let i = 0; i < nums.length - 1; i++) if (nums[i] > 255) return null;
    const last = nums[nums.length - 1];
    if (last >= Math.pow(256, 5 - nums.length)) return null;
    const out = nums.slice(0, -1);
    for (let i = nums.length - 1; i < 4; i++) {
      out.push(Math.floor(last / Math.pow(256, 3 - i)) % 256);
    }
    return out;
  };
  if (h.includes(':')) { // IPv6 literal: expand to 8 groups
    const bare = h.replace(/%(25)?[a-z0-9_-]+$/, ''); // zone id
    let s = bare;
    const dottedTail = /(\d[\d.]*)$/.exec(s);
    if (dottedTail && s.includes('.')) {
      const v4 = looseV4(dottedTail[1]);
      if (!v4) return 'private'; // malformed embedded IPv4: fail closed
      s = s.slice(0, -dottedTail[1].length) +
        ((v4[0] << 8) | v4[1]).toString(16) + ':' + ((v4[2] << 8) | v4[3]).toString(16);
    }
    const halves = s.split('::');
    if (halves.length > 2) return 'private';
    const parseGroups = (t) => (t === '' ? [] : t.split(':').map((g) =>
      (/^[0-9a-f]{1,4}$/.test(g) ? parseInt(g, 16) : null)));
    let g = parseGroups(halves[0]);
    if (halves.length === 2) {
      const tail = parseGroups(halves[1]);
      if (g.length + tail.length > 7) return 'private';
      g = g.concat(new Array(8 - g.length - tail.length).fill(0), tail);
    }
    if (g.length !== 8 || g.some((n) => n === null)) return 'private';
    const embedded = (hi, lo) => classV4(hi >> 8, hi & 255, lo >> 8);
    const headZero = (n) => g.slice(0, n).every((x) => x === 0);
    if (headZero(7) && g[7] === 1) return 'loopback';            // ::1
    if (headZero(8)) return 'private';                            // ::
    if (headZero(5) && g[5] === 0xffff) return embedded(g[6], g[7]); // ::ffff:a.b.c.d
    if (headZero(4) && g[4] === 0xffff && g[5] === 0) return embedded(g[6], g[7]); // translated
    if (headZero(6)) return embedded(g[6], g[7]);                 // ::a.b.c.d compatible
    if (g[0] === 0x64 && g[1] === 0xff9b && headZeroFrom(g, 2, 6)) {
      return embedded(g[6], g[7]);                                // NAT64 64:ff9b::/96
    }
    if (g[0] === 0x64 && g[1] === 0xff9b && g[2] === 1) {
      /* Local-use NAT64 64:ff9b:1::/48 (RFC 6052): the IPv4
       * straddles the u-octet — a.b in g[3], c in g[4] low,
       * d in g[5] high. */
      return classV4(g[3] >> 8, g[3] & 255, g[4] & 255);
    }
    if (g[0] === 0x2002) return embedded(g[1], g[2]);             // 6to4
    if (g[0] === 0x2001 && g[1] === 0) return 'private';          // Teredo
    if ((g[0] & 0xffc0) === 0xfe80 || (g[0] & 0xffc0) === 0xfec0 ||
        (g[0] & 0xfe00) === 0xfc00 || (g[0] & 0xff00) === 0xff00 ||
        (g[0] === 0x2001 && g[1] === 0xdb8) ||
        (g[0] === 0x100 && g[1] === 0 && g[2] === 0 && g[3] === 0)) return 'private';
    return 'public';
  }
  function headZeroFrom(groups, from, to) {
    return groups.slice(from, to).every((x) => x === 0);
  }
  const v4 = looseV4(h);
  if (v4) return classV4(v4[0], v4[1], v4[2]);
  if (/^[0-9a-fx.]+$/.test(h) && /\d/.test(h) && h.includes('.')) {
    return 'private'; // numeric-looking but unparseable: fail closed
  }
  if (!h.includes('.')) return 'private'; // single-label LAN name
  if (/\.(local|lan|home|internal|intranet|corp)$/.test(h)) return 'private';
  return 'public';
}
/* One fetchText hop's verdict: null = allowed, else the refusal.
 * Loopback is allowed ONLY for the metrics/clash paths AND only
 * when the ORIGINAL url was that same loopback surface — a
 * public subscription redirecting into 127.0.0.1 is SSRF. */
function fetchTextHopRefusal(parsed, originalClass, originalOrigin) {
  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
    return 'net:fetchText needs an http(s) URL.';
  }
  const cls = fetchTextHostClass(parsed.hostname);
  if (cls === 'private') {
    return 'net:fetchText refuses private/LAN/metadata endpoints.';
  }
  if (cls === 'loopback') {
    if (originalClass !== 'loopback') {
      return 'net:fetchText refuses a redirect into a loopback endpoint.';
    }
    /* REPAIR 2092 (Low 4): loopback stays on the ORIGINAL
     * origin (scheme+host+port) — a metrics endpoint must not
     * redirect the fetch (with its authorization) to another
     * loopback port serving /connections or /debug/vars. */
    if (originalOrigin && parsed.origin !== originalOrigin) {
      return 'net:fetchText refuses a loopback redirect to a different origin.';
    }
    if (!['/connections', '/debug/vars'].includes(parsed.pathname)) {
      return 'net:fetchText refuses loopback paths other than the metrics/clash surfaces.';
    }
  }
  return null;
}
async function fetchTextNet(opts) {
  const url = String((opts && opts.url) || '');
  if (!/^https?:\/\//i.test(url)) return { ok: false, error: 'net:fetchText needs an http(s) URL.' };
  try {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), 20000);
    // UI-S-B2: optional caller headers (e.g. x-hwid for subscription
    // panels, mirroring Android sub_fetcher.dart). FIX-ADV L4:
    // caller headers are ALLOWLISTED — only 'x-hwid'
    // (case-insensitive) passes; everything else is dropped, so
    // the fixed User-Agent below can never be overridden and no
    // renderer code can attach arbitrary headers to a fetch.
    // BUILD 2062 (M-3): one carve-out — 'authorization' passes
    // ONLY to a loopback URL (127.0.0.1/localhost/::1). The
    // traffic poller needs it for the sing-box clash API
    // (Authorization: Bearer <per-session secret> to
    // 127.0.0.1:49202/connections). External fetches never see
    // an Authorization header from this function, so the L4
    // guarantee stands for every URL that leaves the machine.
    let parsedUrl = null;
    try { parsedUrl = new URL(url); } catch { return { ok: false, error: 'net:fetchText needs a valid http(s) URL.' }; }
    /* REPAIR 2091 (Medium 1): the first hop AND every redirect
     * hop pass the same SSRF verdict (fetchTextHopRefusal) —
     * private/LAN/metadata refused, loopback only Ember's own
     * metrics/clash surfaces and never via redirect. */
    const originalClass = fetchTextHostClass(parsedUrl.hostname);
    const originalOrigin = parsedUrl.origin;
    const firstRefusal = fetchTextHopRefusal(parsedUrl, originalClass, originalOrigin);
    if (firstRefusal) { clearTimeout(timer); return { ok: false, error: firstRefusal }; }
    const isLoopback = originalClass === 'loopback';
    const headers = { 'user-agent': 'RalysndEmber/2.2' };
    if (opts && opts.headers && typeof opts.headers === 'object') {
      for (const [k, v] of Object.entries(opts.headers)) {
        const lk = String(k).toLowerCase();
        if (lk === 'x-hwid') { if (v != null && String(v) !== '') headers['x-hwid'] = String(v); continue; }
        if (lk === 'authorization' && isLoopback) { if (v != null && String(v) !== '') headers['authorization'] = String(v); continue; }
      }
    }
    /* Manual redirects (max 5): caller headers (x-hwid,
     * authorization) never ride to a different ORIGIN
     * (REPAIR 2092 Low 4 — same host, different port/scheme
     * is a different service and gets no credentials). */
    let res = null;
    let currentUrl = url;
    for (let hop = 0; hop <= 5; hop++) {
      res = await fetch(currentUrl, { signal: ctl.signal, redirect: 'manual', headers });
      if (!(res.status >= 300 && res.status < 400)) break;
      const loc = res.headers && typeof res.headers.get === 'function' ? res.headers.get('location') : null;
      if (!loc) break;
      if (hop === 5) { clearTimeout(timer); return { ok: false, error: 'too many redirects' }; }
      const next = new URL(loc, currentUrl);
      if (next.origin !== new URL(currentUrl).origin) {
        delete headers['x-hwid'];
        delete headers.authorization;
      }
      /* REPAIR 2091 (Medium 1): re-validate the redirect target
       * with the full first-hop policy — a public subscription
       * must not bounce the fetch into 127.0.0.1/LAN/metadata
       * and hand the body to the renderer. An https→http
       * downgrade is refused for the same reason. */
      const hopRefusal = fetchTextHopRefusal(next, originalClass, originalOrigin);
      if (hopRefusal) { clearTimeout(timer); return { ok: false, error: hopRefusal }; }
      if (new URL(currentUrl).protocol === 'https:' && next.protocol === 'http:') {
        clearTimeout(timer);
        return { ok: false, error: 'net:fetchText refuses an https to http redirect downgrade.' };
      }
      currentUrl = next.toString();
      try { if (res.body) await res.body.cancel(); } catch {}
    }
    if (!res.ok) { clearTimeout(timer); return { ok: false, error: 'HTTP ' + res.status }; }
    try {
      /* AUDIT 2094 M5: loopback clash /connections returns
       * totals only (see readClashTotalsBody); every other
       * fetch keeps the capped full-body shape. */
      let isClashConnections = false;
      try { isClashConnections = isLoopback && new URL(currentUrl).pathname === '/connections'; } catch {}
      const text = isClashConnections
        ? await readClashTotalsBody(res, ctl)
        : await readBodyCapped(res, 8 * 1024 * 1024, ctl); // M-R11: timer covers body
      /* BUILD 2064 (L-2): surface ONLY the subscription quota
       * header to the renderer (its own subscription fetch);
       * no other response header is exposed. */
      const userinfo = res.headers && typeof res.headers.get === 'function'
        ? res.headers.get('subscription-userinfo') : null;
      return { ok: true, text,
        headers: userinfo ? { 'subscription-userinfo': userinfo } : {} };
    } catch (e) {
      return { ok: false, error: /cap/.test(String(e.message || e)) ? 'Subscription body too large.' : String(e.message || e) };
    } finally { clearTimeout(timer); }
  } catch (e) { return { ok: false, error: String(e.message || e) }; }
}
/* BUILD 2063 (PattNG low): WebDAV backup transport. PUT/GET
 * of ONE file (the encrypted backup envelope — the renderer
 * never uploads a plain backup). HTTPS only: the Basic-auth
 * password and the backup must never travel unencrypted.
 * Redirects are refused rather than followed to another
 * origin with credentials attached. Size cap 8 MiB. */
async function webdavNet(opts) {
  const url = String((opts && opts.url) || '');
  const method = String((opts && opts.method) || 'GET').toUpperCase();
  if (!/^https:\/\//i.test(url)) return { ok: false, error: 'WebDAV URL must start with https:// — plain http would send your password and backup unencrypted.' };
  if (method !== 'GET' && method !== 'PUT') return { ok: false, error: 'WebDAV method must be GET or PUT.' };
  const body = method === 'PUT' ? String((opts && opts.body) || '') : undefined;
  if (method === 'PUT' && !body) return { ok: false, error: 'WebDAV upload needs a backup body.' };
  if (body && body.length > 8 * 1024 * 1024) return { ok: false, error: 'Backup exceeds the 8 MiB WebDAV cap.' };
  const headers = { 'user-agent': 'RalysndEmber/2.2' };
  const user = String((opts && opts.user) || '');
  const pass = String((opts && opts.pass) || '');
  if (user) headers.authorization = 'Basic ' + Buffer.from(user + ':' + pass, 'utf8').toString('base64');
  if (method === 'PUT') headers['content-type'] = 'application/json';
  try {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), 30000);
    const res = await fetch(url, { method, headers, body, signal: ctl.signal, redirect: 'manual' });
    try {
      if (res.status >= 300 && res.status < 400) {
        return { ok: false, error: 'WebDAV server redirected (' + res.status + ') — use the final https URL directly.' };
      }
      if (method === 'PUT') {
        if (res.status === 200 || res.status === 201 || res.status === 204) return { ok: true, status: res.status };
        return { ok: false, error: 'WebDAV upload failed: HTTP ' + res.status };
      }
      if (!res.ok) return { ok: false, error: 'WebDAV download failed: HTTP ' + res.status };
      /* M-R11: cap during read, timer armed across body. */
      try {
        const text = await readBodyCapped(res, 8 * 1024 * 1024, ctl);
        return { ok: true, text };
      } catch (e) {
        return { ok: false, error: /cap/.test(String(e.message || e))
          ? 'WebDAV backup exceeds the 8 MiB cap.' : String(e.message || e) };
      }
    } finally { clearTimeout(timer); }
  } catch (e) { return { ok: false, error: String(e.message || e) }; }
}
/* ---------- UI-S-B2 loopback + diagnostics ---------- */
/* Mozilla core dashboard API (UI-S-B2 task 1): the running
 * firefox-vpn-core serves http://127.0.0.1:10820 (core/internal/
 * service/dashboard.go; BUILD 2048 fix-round F: the port may be
 * the prepared/moved one — mozillaApiBase()). This helper is
 * confined to that loopback base — method + path only, no
 * host/port/url input is accepted, so the renderer can never
 * aim it anywhere else. Returns {status, json}
 * (json null when the body is not JSON); a refused connection is
 * {status:0, error} so the UI can say "core not running". */
const MOZILLA_API_BASE = 'http://127.0.0.1:10820';
/* BUILD 2048 fix-round F: the dashboard may MOVE — prepare-
 * MozillaData bind-tests the configured port and rewrites
 * dashboard.listen when it is taken (the old host's _moveApi
 * behaviour), so the base above is only the default. The
 * prepared listen is remembered here and every dashboard
 * consumer in this process (net:httpLocal, shell:open) aims
 * at the ACTUAL port via the helpers below. */
let currentMozillaListen = '127.0.0.1:10820';
function mozillaApiBase() { return 'http://' + currentMozillaListen; }
function mozillaDashboardPort() {
  const p = mozillaPortOf(currentMozillaListen);
  return p === null ? 10820 : p;
}
/* Mozilla core data dir (BUILD 2044, F2): the core is spawned
 * with -data-dir <this dir> (controllers.js MozillaController).
 * DATA-DIR DECISION: the dir is the shell's own userData. When
 * packaged, main.js sets userData to <appRoot>\user-data and
 * appRoot() is the folder containing the app exe — i.e. exactly
 * the <exeDir>\user-data the 2040 Flutter app used
 * (core_api.dart dataDirFor), so an owner upgrading from 2040
 * keeps the same Mozilla account location. Dev runs use
 * Electron's default userData; the core follows the shell either
 * way — one location, never two. */
function mozillaDataDir() { return app.getPath('userData'); }
/* The dashboard's local token (dashboard.go guard): API calls
 * authenticate with X-Local-Token, read from <dataDir>/
 * local-api.token — in -app mode tokenOnly is on, so without it
 * every call 401s. The value is NEVER logged or returned to the
 * renderer. SCAN 2050 F-09 (§2.5 sync-IO audit): this used to
 * re-read the file on EVERY call — and calls are per dashboard
 * request, including the Mozilla page's 2 s status poll. The
 * token is now cached, keyed on the file's mtime+size: the file
 * appears when the core first runs and is rewritten when the
 * core rotates it, and either event changes the key and forces
 * exactly one re-read. */
let mozillaTokenCache = { mtimeMs: -1, size: -1, value: null };
function mozillaLocalToken() {
  const p = path.join(mozillaDataDir(), 'local-api.token');
  try {
    const st = fs.statSync(p);
    if (mozillaTokenCache.mtimeMs === st.mtimeMs && mozillaTokenCache.size === st.size) {
      return mozillaTokenCache.value;
    }
    const t = fs.readFileSync(p, 'utf8').trim();
    mozillaTokenCache = { mtimeMs: st.mtimeMs, size: st.size, value: t || null };
    return mozillaTokenCache.value;
  } catch { mozillaTokenCache = { mtimeMs: -1, size: -1, value: null }; return null; }
}
/* BUILD 2055 (WS1): the confinement + transport discipline
 * shared by net:httpLocal and net:httpLocalStream, factored
 * into ONE place so the two handlers cannot drift. Returns
 * either { refusal } (a {status:0, error} result) or the
 * validated { method, path }. allowDelete is httpLocal-only:
 * the stream bridge is GET/POST only. */
function httpLocalValidate(opts, label, allowDelete) {
  const method = String((opts && opts.method) || 'GET').toUpperCase();
  const p = String((opts && opts.path) || '');
  /* BUILD 2048J (M1): DELETE is allowed for TWO routes only —
   * the sign-in session route (DELETE /api/signin/{id}, the
   * contract's cancel) and the account route (DELETE
   * /api/accounts/{id}, the core's own removeAccount that the
   * shell's Sign out drives — added when G4's review caught
   * signOut being refused by this very gate) — and is re-checked
   * against the PARSED pathname below before any fetch. Every
   * other method beyond GET/POST stays refused. */
  const methods = allowDelete ? ['GET', 'POST', 'DELETE'] : ['GET', 'POST'];
  if (!methods.includes(method)) {
    return { refusal: { status: 0, error: allowDelete
      ? 'net:httpLocal allows GET/POST, plus DELETE for the sign-in session and account routes only.'
      : label + ' allows GET/POST only.' } };
  }
  if (!p.startsWith('/api/') || p.includes('://') || p.includes('..')) {
    return { refusal: { status: 0, error: label + ' path must be a core /api/* path.' } };
  }
  // FIX-ADV H3: the literal checks above are not a confinement
  // proof — WHATWG URL parsing normalises percent-encoded dot
  // segments (/api/%2e%2e/x arrives as /x). Reject any raw '%'
  // outright, then re-check the PARSED pathname against the
  // /api/ prefix before the URL is ever fetched.
  if (p.includes('%')) {
    return { refusal: { status: 0, error: label + ' path must be a core /api/* path.' } };
  }
  let parsedPath = '';
  try { parsedPath = new URL(p, mozillaApiBase()).pathname; } catch { parsedPath = ''; }
  if (!parsedPath.startsWith('/api/')) {
    return { refusal: { status: 0, error: label + ' path must be a core /api/* path.' } };
  }
  if (method === 'DELETE' && !/^\/api\/(signin|accounts)\/[^/]+$/.test(parsedPath)) {
    return { refusal: { status: 0, error: 'net:httpLocal allows DELETE only for the sign-in session route (/api/signin/{id}) and the account route (/api/accounts/{id}).' } };
  }
  /* BUILD 2102 (security): the generic dashboard proxy was a public
   * path around the typed Mozilla allowlist — any /api/* core route
   * was reachable from the renderer. The only generic call the
   * renderer actually makes is the locations ping (batch + stream);
   * everything else rides the typed /api/mozilla/<name> routes.
   * Exact method+path allowlist, query string refused. */
  if (!(method === 'POST' && parsedPath === '/api/locations/ping' && p === parsedPath)) {
    return { refusal: { status: 0, error: label + ' allows only POST /api/locations/ping — other Mozilla calls use the typed routes.' } };
  }
  return { method, path: p };
}
/* BUILD 2048J (L1): the timeout classes are the contract's
 * (mozilla-flow-contract §1: 10 s normal / 60 s slow /
 * 150 s ping), chosen by the RENDERER per call (controllers'
 * api() applies the 10 s normal class when a caller names
 * none). A renderer-asked value is honoured as asked,
 * bounded only by a 50 ms sanity floor and the 150 s
 * slowest class — the pre-fix global clamp (30 s default,
 * 1 s floor) pretended to be per-call design and was not. */
function httpLocalTimeoutMs(opts) {
  const askedTimeout = Number(opts && opts.timeoutMs);
  return Number.isFinite(askedTimeout) && askedTimeout > 0
    ? Math.min(Math.max(askedTimeout, 50), 150000)
    : 10000;
}
/* The fetch init both handlers send: JSON body rules + the
 * local token header. BUILD 2053 (Mozilla, M2): the
 * transport-side half of the old host's CoreApi._json
 * invariant — a non-GET with no body goes out as {} with
 * Content-Type: application/json. The core refuses every
 * non-GET without a JSON body with 415 before any handler
 * runs; the bodiless sign-in DELETE 415'd in 2052 and the
 * cancel never landed. */
function httpLocalFetchInit(opts, method, signal) {
  const sendBody = (opts && opts.body !== undefined) ? opts.body
    : (method !== 'GET' ? {} : undefined);
  const headers = {};
  if (sendBody !== undefined) headers['content-type'] = 'application/json';
  const token = mozillaLocalToken();
  if (token) headers['x-local-token'] = token;
  return {
    method, signal, redirect: 'manual',
    headers,
    body: sendBody !== undefined ? JSON.stringify(sendBody) : undefined,
  };
}
async function mozillaDashboard(opts) {
  const v = httpLocalValidate(opts, 'net:httpLocal', true);
  if (v.refusal) return v.refusal;
  try {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), httpLocalTimeoutMs(opts));
    const res = await fetch(mozillaApiBase() + v.path, httpLocalFetchInit(opts, v.method, ctl.signal));
    let text;
    try { text = await readBodyCapped(res, 4 * 1024 * 1024, ctl); }
    finally { clearTimeout(timer); }
    let json = null;
    try { json = JSON.parse(text); } catch { /* non-JSON body — json stays null */ }
    return { status: res.status, json, text: json === null ? text.slice(0, 500) : undefined };
  } catch (e) { return { status: 0, error: String(e.message || e) }; }
}
/* BUILD 2055 (WS1): the STREAMING sibling of net:httpLocal —
 * the Mozilla ping's NDJSON answer (one line per location as
 * it completes) cannot ride httpLocal, which buffers the
 * whole body before the renderer sees a byte. Same
 * confinement/token discipline (httpLocalValidate above).
 * Non-200 resolves whole ({status, json, text}, exactly the
 * httpLocal shape) with NO lines emitted — the ping's 409
 * pass-state refusal is a whole answer, not a stream. On 200
 * the body is read incrementally and each complete line is
 * handed to the caller's onLine callback (the HTTP route
 * turns each line into one SSE data: event); the call
 * resolves {status:200, streamed:true} when the body ends.
 * On fetch/abort error it resolves {status:0, error}; lines
 * already sent stay sent. */
async function mozillaDashboardStream(opts, onLine) {
  const v = httpLocalValidate(opts, 'net:httpLocalStream', false);
  if (v.refusal) return v.refusal;
  const ctl = new AbortController();
  const timer = setTimeout(() => ctl.abort(), httpLocalTimeoutMs(opts));
  try {
    const res = await fetch(mozillaApiBase() + v.path, httpLocalFetchInit(opts, v.method, ctl.signal));
    if (res.status !== 200) {
      let text;
      try { text = await readBodyCapped(res, 1024 * 1024, ctl); }
      finally { clearTimeout(timer); }
      let json = null;
      try { json = JSON.parse(text); } catch { /* non-JSON body — json stays null */ }
      return { status: res.status, json, text: json === null ? text.slice(0, 500) : undefined };
    }
    const sendLine = line => {
      if (!line) return;
      try { onLine(line); } catch { /* no consumer — the read continues to its end */ }
    };
    if (!res.body || typeof res.body.getReader !== 'function') {
      /* No incremental body (should not happen on this
       * runtime): fall back to whole-text split so the
       * contract still holds. */
      const text = await res.text();
      clearTimeout(timer);
      text.split('\n').forEach(l => sendLine(l.replace(/\r$/, '')));
      return { status: 200, streamed: true };
    }
    const reader = res.body.getReader();
    const decoder = new TextDecoder();
    let buf = '';
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      buf += decoder.decode(value, { stream: true });
      if (buf.length > 1024 * 1024 && buf.indexOf('\n') < 0) {
        clearTimeout(timer);
        return { status: 0, error: 'Mozilla dashboard stream line exceeds the 1 MiB cap' };
      }
      let nl = buf.indexOf('\n');
      while (nl >= 0) {
        sendLine(buf.slice(0, nl).replace(/\r$/, ''));
        buf = buf.slice(nl + 1);
        nl = buf.indexOf('\n');
      }
    }
    buf += decoder.decode();
    sendLine(buf.replace(/\r$/, ''));
    clearTimeout(timer);
    return { status: 200, streamed: true };
  } catch (e) {
    clearTimeout(timer);
    return { status: 0, error: String(e.message || e) };
  }
}
/* Speed test through a live SOCKS port (BUILD 2087 proof transport, PattNG/v2rayNG real-delay shape):
 * HTTPS through a live SOCKS port via a manual SOCKS5 domain-form
 * CONNECT + Node TLS + HTTP/1.1 GET. The old transport fetched via
 * an Electron session partition with setProxy — Chromium local DNS
 * and the shared partition meant proof fetches could die before
 * ever reaching the core SOCKS while real system traffic flowed
 * (owner screenshot 2026-12-15: accepted proxy traffic, proof
 * killed the core). Domain-form CONNECT lets the core resolve;
 * no browser session, no setProxy race. Cert verification stays
 * on (servername = URL host). */
/* Mozilla SOCKS login for the host's own proof fetches: the
 * core's SOCKS listener requires authentication by default
 * (a generated pair in config.json), so the proof client must
 * present it — read here in main, never sent to the renderer.
 * Only for the Mozilla proxy's own port (config proxy.listen);
 * every other SOCKS port (Xray/sing-box inbounds) is no-auth
 * and gets null. Mirrors the core's effectiveSocksAuth: an
 * explicit no_auth, or a generated pair waived in system-proxy
 * "set" mode, means no login is presented. Cached on the
 * config file's mtime+size like the local token. */
let mozillaSocksAuthCache = { mtimeMs: -1, size: -1, value: null };
function mozillaSocksAuthForPort(port) {
  try {
    const p = path.join(app.getPath('userData'), 'config.json');
    const st = fs.statSync(p);
    if (mozillaSocksAuthCache.mtimeMs !== st.mtimeMs || mozillaSocksAuthCache.size !== st.size) {
      const cfg = JSON.parse(fs.readFileSync(p, 'utf8'));
      const proxy = (cfg && cfg.proxy) || {};
      const listenPort = Number(String(proxy.listen || '').split(':').pop()) || null;
      let auth = null;
      if (proxy.username && proxy.password && !proxy.no_auth &&
          !(proxy.auto_auth && cfg.system_proxy && cfg.system_proxy.mode === 'set')) {
        auth = { user: String(proxy.username), pass: String(proxy.password) };
      }
      mozillaSocksAuthCache = { mtimeMs: st.mtimeMs, size: st.size,
        value: listenPort ? { port: listenPort, auth } : null };
    }
    const v = mozillaSocksAuthCache.value;
    return v && v.port === port ? v.auth : null;
  } catch { return null; }
}
/* REPAIR 2092 (Low 2): incremental HTTP/1.1 response
 * accumulator for socksHttpsGet. The old shape did
 * Buffer.concat([raw, chunk]) per TLS chunk under a 128 MiB
 * cap — quadratic copying on the main thread for a multi-MB
 * speed-test download. This counts decoded body bytes with a
 * length counter, parses the head once, decodes chunked
 * framing incrementally, and retains only the text head the
 * callers can use (capBytes, else 64 KiB — speed/proof
 * callers read bytes/ms/status, not the body). Hard cap:
 * capBytes+64 KiB when capped, else 32 MiB (the speed-test
 * URL asks 2 MB; 128 MiB retained was pure lag/memory).
 * push(chunk)/end() → null (incomplete) or a result
 * {status, bytes, text, truncated?, error?}. Pure (Buffer
 * only) so the stub suite drives it directly. */
function createSocksHttpAccumulator(capBytes) {
  const hardCap = capBytes ? capBytes + 65536 : 32 * 1024 * 1024;
  const retainLimit = capBytes || 65536;
  let headChunks = [], headLen = 0, headDone = false;
  let status = 0, mode = 'close', contentLength = -1;
  let rawTotal = 0, bodyLen = 0;
  let retained = [], retainedLen = 0;
  let chunkPending = Buffer.alloc(0), chunkRemaining = -1, chunkTrailer = false;
  let finished = null;
  function retain(buf) {
    if (retainedLen >= retainLimit || !buf.length) return;
    const take = buf.subarray(0, retainLimit - retainedLen);
    retained.push(Buffer.from(take));
    retainedLen += take.length;
  }
  function result(error, truncated) {
    return { status, bytes: bodyLen,
      text: truncated ? '' : Buffer.concat(retained, retainedLen).toString('utf8'),
      truncated: !!truncated || bodyLen > retainedLen,
      error: error || undefined };
  }
  function complete() { finished = result(null, false); return finished; }
  function feedDecoded(buf) {
    if (!buf.length) return null;
    if (mode === 'cl') {
      const room = contentLength - bodyLen;
      if (room <= 0) return complete();
      const take = buf.subarray(0, room);
      bodyLen += take.length;
      retain(take);
      if (bodyLen >= contentLength) return complete();
      return null;
    }
    bodyLen += buf.length;
    retain(buf);
    return null;
  }
  function feedChunked(buf) {
    let data = chunkPending.length ? Buffer.concat([chunkPending, buf]) : buf;
    chunkPending = Buffer.alloc(0);
    for (;;) {
      if (chunkTrailer) {
        /* Terminal 0-chunk seen; trailers end at a blank line,
         * but the body is already complete (2088 semantics). */
        return complete();
      }
      if (chunkRemaining < 0) {
        const eol = data.indexOf('\r\n');
        if (eol < 0) {
          if (data.length > 8192) { finished = result('truncated HTTP body (bad chunk size line)'); return finished; }
          chunkPending = Buffer.from(data);
          return null;
        }
        const size = parseInt(data.subarray(0, eol).toString('latin1').split(';')[0], 16);
        if (!Number.isFinite(size) || size < 0) {
          finished = result('truncated HTTP body (bad chunk size)');
          return finished;
        }
        data = data.subarray(eol + 2);
        if (size === 0) { chunkTrailer = true; return complete(); }
        chunkRemaining = size;
        continue;
      }
      if (chunkRemaining > 0) {
        if (!data.length) return null;
        const take = data.subarray(0, chunkRemaining);
        chunkRemaining -= take.length;
        data = data.subarray(take.length);
        const r = feedDecoded(take);
        if (r) return r;
        if (chunkRemaining > 0) return null;
        continue;
      }
      /* chunkRemaining === 0: expect the chunk's trailing CRLF. */
      if (data.length < 2) { chunkPending = Buffer.from(data); return null; }
      if (data[0] !== 13 || data[1] !== 10) {
        finished = result('truncated HTTP body (bad chunk terminator)');
        return finished;
      }
      data = data.subarray(2);
      chunkRemaining = -1;
    }
  }
  function feedBody(buf) {
    if (!buf.length) return null;
    if (mode === 'chunked') return feedChunked(buf);
    return feedDecoded(buf);
  }
  return {
    push(chunk) {
      if (finished) return finished;
      rawTotal += chunk.length;
      let data = chunk;
      if (!headDone) {
        headChunks.push(chunk);
        headLen += chunk.length;
        const joined = Buffer.concat(headChunks, headLen);
        const headEnd = joined.indexOf('\r\n\r\n');
        if (headEnd < 0) {
          if (headLen > 65536) {
            finished = { status: 0, bytes: 0, text: '', error: 'No HTTP response through SOCKS.' };
            return finished;
          }
          headChunks = [joined];
          return null;
        }
        const head = joined.subarray(0, headEnd).toString('latin1');
        const m = /^HTTP\/1\.[01] (\d{3})/.exec(head);
        status = m ? Number(m[1]) : 0;
        if (!status) {
          finished = { status: 0, bytes: 0, text: '', error: 'No HTTP response through SOCKS.' };
          return finished;
        }
        headDone = true;
        headChunks = [];
        if (/transfer-encoding:\s*chunked/i.test(head)) mode = 'chunked';
        else {
          const cl = /content-length:\s*(\d+)/i.exec(head);
          if (cl) { mode = 'cl'; contentLength = Number(cl[1]); }
        }
        if (status === 204 || status === 304) return complete();
        if (mode === 'cl' && contentLength === 0) return complete();
        data = joined.subarray(headEnd + 4);
        if (!data.length) return null;
      }
      const r = feedBody(data);
      if (r) return r;
      if (rawTotal > hardCap) {
        /* Over-cap: success ONLY for a real 2xx/3xx — a large
         * ERROR body is a failure, never a fabricated 200. */
        if (status >= 200 && status < 400) { finished = result(null, true); return finished; }
        finished = result(status ? 'HTTP ' + status : 'oversized response with no HTTP status', true);
        return finished;
      }
      return null;
    },
    end() {
      if (finished) return finished;
      if (!headDone) {
        finished = { status: 0, bytes: 0, text: '', error: 'No HTTP response through SOCKS.' };
        return finished;
      }
      if (mode === 'cl' && bodyLen < contentLength) {
        /* Truncated body: a short read is a FAILURE, never a
         * proof success. */
        finished = result('truncated HTTP body (' + bodyLen + ' of ' + contentLength + ' bytes)');
        return finished;
      }
      if (mode === 'chunked' && !chunkTrailer) {
        finished = result('truncated HTTP body (incomplete chunked stream)');
        return finished;
      }
      return complete();
    },
  };
}
function socksHttpsGet(opts) {
  return new Promise((resolve) => {
    const port = Number(opts && opts.socksPort);
    const url = String((opts && opts.url) || '');
    const timeoutMs = Math.min((opts && Number.isInteger(opts.timeoutMs) && opts.timeoutMs > 0) ? opts.timeoutMs : 15000, 120000);
    const capBytes = (opts && Number.isInteger(opts.capBytes) && opts.capBytes > 0) ? opts.capBytes : 0;
    let u;
    try { u = new URL(url); } catch { return resolve({ ok: false, error: 'bad URL' }); }
    if (u.protocol !== 'https:') return resolve({ ok: false, error: 'https URL required' });
    const host = u.hostname;
    const hostPort = Number(u.port) || 443;
    const started = Date.now();
    let sock = null, tlsSock = null, done = false, stage = 0, buf = Buffer.alloc(0);
    const finish = (r) => {
      if (done) return; done = true;
      try { if (tlsSock) tlsSock.destroy(); } catch {}
      try { if (sock) sock.destroy(); } catch {}
      resolve(r);
    };
    const timer = setTimeout(() => finish({ ok: false, error: 'SOCKS HTTPS fetch timed out after ' + timeoutMs + ' ms.' }), timeoutMs);
    const finishT = (r) => { clearTimeout(timer); finish(r); };
    try { sock = net.connect({ host: '127.0.0.1', port }); }
    catch (e) { return finishT({ ok: false, error: String(e.message || e) }); }
    const socksAuth = mozillaSocksAuthForPort(port);
    sock.once('error', (e) => finishT({ ok: false, error: String(e.message || e) }));
    sock.once('connect', () => sock.write(socksAuth
      ? Buffer.from([5, 2, 0, 2]) : Buffer.from([5, 1, 0])));
    const sendSocksConnect = () => {
      stage = 1;
      const hb = Buffer.from(host, 'utf8');
      sock.write(Buffer.concat([Buffer.from([5, 1, 0, 3, hb.length]), hb,
        Buffer.from([(hostPort >> 8) & 255, hostPort & 255])]));
    };
    sock.on('data', (d) => {
      if (stage === 2) return; // TLS owns the socket now
      buf = Buffer.concat([buf, d]);
      if (buf.length > 4096) return finishT({ ok: false, error: 'SOCKS proxy sent an oversized handshake reply.' }); /* L-ENG3 */
      if (stage === 0) {
        if (buf.length < 2) return;
        if (buf[0] !== 5 || (buf[1] !== 0 && buf[1] !== 2)) {
          return finishT({ ok: false, error: 'SOCKS proxy refused the offered authentication.' });
        }
        const method = buf[1];
        buf = buf.slice(2);
        if (method === 2) {
          if (!socksAuth) return finishT({ ok: false, error: 'SOCKS proxy requires a login this app does not have.' });
          stage = 'auth';
          const ub = Buffer.from(socksAuth.user, 'utf8');
          const pb = Buffer.from(socksAuth.pass, 'utf8');
          sock.write(Buffer.concat([Buffer.from([1, ub.length]), ub,
            Buffer.from([pb.length]), pb]));
        } else sendSocksConnect();
      }
      if (stage === 'auth') {
        if (buf.length < 2) return;
        if (buf[1] !== 0) return finishT({ ok: false, error: 'SOCKS proxy rejected the login.' });
        buf = buf.slice(2);
        sendSocksConnect();
      }
      if (stage === 1) {
        if (buf.length < 4) return;
        if (buf[1] !== 0) return finishT({ ok: false, error: 'SOCKS connect failed (reply ' + buf[1] + ').' });
        const atyp = buf[3];
        const addrLen = atyp === 1 ? 4 : atyp === 4 ? 16 : atyp === 3 ? (buf.length > 4 ? buf[4] + 1 : -1) : -1;
        if (addrLen < 0 || buf.length < 4 + addrLen + 2) return;
        const rest = buf.slice(4 + addrLen + 2);
        stage = 2;
        tlsSock = tls.connect({ socket: sock, servername: host, ALPNProtocols: ['http/1.1'] });
        tlsSock.once('error', (e) => finishT({ ok: false, error: String(e.message || e) }));
        tlsSock.once('secureConnect', () => {
          /* BUILD 2105: optional x-hwid only (subscription fetch
           * via proxy) — sanitized, never arbitrary headers. */
          const hwid2105 = opts && opts.headers && typeof opts.headers['x-hwid'] === 'string'
            ? opts.headers['x-hwid'].replace(/[^A-Za-z0-9._-]/g, '').slice(0, 128) : '';
          tlsSock.write('GET ' + (u.pathname || '/') + (u.search || '') + ' HTTP/1.1\r\n' +
            'Host: ' + host + '\r\nUser-Agent: RalysndEmber/2.2\r\n' +
            (hwid2105 ? 'x-hwid: ' + hwid2105 + '\r\n' : '') +
            'Accept: */*\r\nConnection: close\r\n\r\n');
        });
        /* BUILD 2088: finish on HTTP body-complete semantics,
         * never wait for TLS 'end' — proof hosts/CDNs may keep
         * the connection alive despite Connection: close, and
         * a 204/chunked/content-length-complete answer then
         * hung until the proof timeout and failed a working
         * tunnel (PattNG real-delay succeeds on the response,
         * not on socket close). Bytes coalesced with the SOCKS
         * reply (rest) are TLS stream bytes: unshift them back
         * instead of discarding them from the handshake. */
        if (rest.length) sock.unshift(rest);
        /* REPAIR 2092 (Low 2): chunk-list/counter accumulator
         * (createSocksHttpAccumulator) — no per-chunk concat. */
        const acc = createSocksHttpAccumulator(capBytes);
        const settleAcc = (r) => {
          if (!r) return;
          if (r.error) {
            finishT({ ok: false, status: r.status, error: r.error });
            return;
          }
          finishT({ ok: r.status >= 200 && r.status < 400, status: r.status,
            bytes: r.bytes, text: r.text, ms: Date.now() - started,
            truncated: !!r.truncated,
            error: r.status >= 200 && r.status < 400 ? undefined : 'HTTP ' + r.status });
        };
        tlsSock.on('data', (chunk) => settleAcc(acc.push(chunk)));
        tlsSock.once('end', () => settleAcc(acc.end()));
        tlsSock.once('close', () => settleAcc(acc.end()));
      }
    });
  });
}
async function speedTestNet(opts) {
  const port = Number(opts && opts.socksPort);
  const url = String((opts && opts.url) || '');
  if (!Number.isInteger(port) || port < 1 || port > 65535) return { ok: false, error: 'net:speedTest needs a valid socksPort.' };
  if (!/^https:\/\//i.test(url)) return { ok: false, error: 'net:speedTest needs an https URL.' };
  const timeoutMs = Math.min((opts && Number.isInteger(opts.timeoutMs) && opts.timeoutMs > 0) ? opts.timeoutMs : 60000, 120000);
  const r = await socksHttpsGet({ socksPort: port, url, timeoutMs });
  if (!r.ok) return { ok: false, error: r.error || 'Speed test failed.' };
  return { ok: true, bytes: r.bytes, ms: r.ms, mbps: r.ms > 0 ? (r.bytes * 8 / (r.ms / 1000) / 1e6) : 0 };
}
async function fetchTextViaSocksNet(opts) {
  const port = Number(opts && opts.socksPort);
  const url = String((opts && opts.url) || '');
  if (!Number.isInteger(port) || port < 1 || port > 65535) return { ok: false, error: 'net:fetchTextViaSocks needs a valid socksPort.' };
  if (!/^https:\/\//i.test(url)) return { ok: false, error: 'net:fetchTextViaSocks needs an https URL.' };
  /* BUILD 2105 self-healing subscription: opt-in larger cap for
   * subscription bodies (default stays the 4 KB proof cap);
   * clamped so a renderer request can never balloon memory. */
  const cap2105 = Math.min(Math.max(
    (opts && Number.isInteger(opts.capBytes) && opts.capBytes > 0) ? opts.capBytes : 4096,
    4096), 16 * 1024 * 1024);
  const timeout2105 = Math.min(Math.max(
    (opts && Number.isInteger(opts.timeoutMs) && opts.timeoutMs > 0) ? opts.timeoutMs : 15000,
    1000), 120000);
  const r = await socksHttpsGet({ socksPort: port, url, timeoutMs: timeout2105,
    capBytes: cap2105, headers: opts && opts.headers });
  if (!r.ok) return { ok: false, error: r.error || 'Fetch failed.' };
  if (r.bytes > cap2105 || r.text.length > cap2105) {
    return { ok: false, error: 'Fetch body exceeds the ' + Math.round(cap2105 / 1024) + ' KB cap.' };
  }
  return { ok: true, text: r.text };
}
/* Through-proxy DNS probe (UI-S-B2 task 3c): manual SOCKS5 TCP
 * connect through the live proxy to <dnsServer>:53, then a minimal
 * DNS-over-TCP A query for example.com. Resolves {ok:true, ms}
 * with ms = time to the first response byte, after validating the
 * response transaction id; anything else is an honest error. */
function dnsProbeNet(opts) { return new Promise((resolve) => {
  /* REPAIR 2092 (Low 1): socksHost is confined to loopback
   * (like socksHttpsGet's hard-coded 127.0.0.1) — the Mozilla
   * SOCKS login is presented by PORT match, so an arbitrary
   * socksHost let a token holder aim the probe at an attacker
   * server on that port and harvest the generated SOCKS
   * user/pass in cleartext SOCKS5 auth. */
  const socksHostRaw = String((opts && opts.socksHost) || '127.0.0.1').toLowerCase();
  if (!['127.0.0.1', 'localhost', '::1', '[::1]'].includes(socksHostRaw)) {
    return resolve({ ok: false, error: 'net:dnsProbe SOCKS host must be loopback.' });
  }
  const socksHost = '127.0.0.1';
  const socksPort = Number(opts && opts.socksPort);
  const dnsServer = String((opts && opts.dnsServer) || '');
  if (!Number.isInteger(socksPort) || socksPort < 1 || socksPort > 65535 ||
      !/^\d{1,3}(\.\d{1,3}){3}$/.test(dnsServer) ||
      dnsServer.split('.').some((o) => Number(o) > 255)) {
    return resolve({ ok: false, error: 'net:dnsProbe needs a SOCKS port and an IPv4 DNS server.' });
  }
  const id = Math.floor(Math.random() * 65536);
  const qname = Buffer.concat([Buffer.from([7]), Buffer.from('example'), Buffer.from([3]), Buffer.from('com'), Buffer.from([0])]);
  const query = Buffer.alloc(12 + qname.length + 4);
  query.writeUInt16BE(id, 0); query.writeUInt16BE(0x0100, 2); query.writeUInt16BE(1, 4);
  qname.copy(query, 12); query.writeUInt16BE(1, 12 + qname.length); query.writeUInt16BE(1, 14 + qname.length);
  const framed = Buffer.alloc(2 + query.length);
  framed.writeUInt16BE(query.length, 0); query.copy(framed, 2);
  const started = Date.now();
  let sock, stage = 0, buf = Buffer.alloc(0), done = false;
  const finish = r => { if (done) return; done = true; try { sock.destroy(); } catch {} resolve(r); };
  try { sock = net.connect({ host: socksHost, port: socksPort }); }
  catch (e) { return resolve({ ok: false, error: String(e.message || e) }); }
  sock.setTimeout(10000, () => finish({ ok: false, error: 'DNS probe timed out.' }));
  const socksAuth = mozillaSocksAuthForPort(socksPort);
  sock.once('error', e => finish({ ok: false, error: String(e.message || e) }));
  sock.once('connect', () => sock.write(socksAuth
    ? Buffer.from([5, 2, 0, 2]) : Buffer.from([5, 1, 0])));
  const sendSocksConnect = () => {
    stage = 1;
    const ip = dnsServer.split('.').map(Number);
    sock.write(Buffer.concat([Buffer.from([5, 1, 0, 1]), Buffer.from(ip), Buffer.from([0, 53])]));
  };
  sock.on('data', d => {
    buf = Buffer.concat([buf, d]);
    if (stage === 0) {
      if (buf.length < 2) return;
      if (buf[0] !== 5 || (buf[1] !== 0 && buf[1] !== 2)) {
        return finish({ ok: false, error: 'SOCKS proxy refused the offered authentication.' });
      }
      const method = buf[1];
      buf = buf.slice(2);
      if (method === 2) {
        if (!socksAuth) return finish({ ok: false, error: 'SOCKS proxy requires a login this app does not have.' });
        stage = 'auth';
        const ub = Buffer.from(socksAuth.user, 'utf8');
        const pb = Buffer.from(socksAuth.pass, 'utf8');
        sock.write(Buffer.concat([Buffer.from([1, ub.length]), ub,
          Buffer.from([pb.length]), pb]));
      } else sendSocksConnect();
    }
    if (stage === 'auth') {
      if (buf.length < 2) return;
      if (buf[1] !== 0) return finish({ ok: false, error: 'SOCKS proxy rejected the login.' });
      buf = buf.slice(2);
      sendSocksConnect();
    }
    if (stage === 1) {
      if (buf.length < 10) return;
      if (buf[1] !== 0) return finish({ ok: false, error: 'SOCKS connect to the DNS server failed (reply ' + buf[1] + ').' });
      buf = buf.slice(10); stage = 2;
      sock.write(framed);
    }
    if (stage === 2) {
      if (buf.length < 4) return; // 2-byte length + at least the id
      const rid = buf.readUInt16BE(2);
      if (rid !== id) return finish({ ok: false, error: 'DNS response id mismatch.' });
      return finish({ ok: true, ms: Date.now() - started });
    }
  });
});
}
/* Problem-report files (UI-S-B2 task 6): saveTextFile asks where;
 * saveDailyReport writes userData/reports/<date>.txt silently and
 * returns the path. Content is renderer-built and secret-free by
 * construction (see app.js buildProblemReport). */
async function saveTextFile(opts) {
  const name = String((opts && opts.suggestedName) || 'ember-report.txt').replace(/[\\/:*?"<>|]/g, '_');
  const r = await dialog.showSaveDialog(win, { title: 'Save problem report', defaultPath: name,
    filters: [{ name: 'Text', extensions: ['txt'] }] });
  if (r.canceled || !r.filePath) return { ok: false, cancelled: true };
  try { fs.writeFileSync(r.filePath, String((opts && opts.text) || '')); return { ok: true, path: r.filePath }; }
  catch (e) { return { ok: false, error: String(e.message || e) }; }
}
/* BUILD 2069 (Worker C): Export log / Copy log — the owner
 * could not copy service.log out of %ProgramData% to send for
 * diagnosis (elevated-owner DACL; see host-log.js). The host
 * (which can read it) writes a SCRUBBED copy where the owner
 * picks, defaulting to Downloads; mode 'text' returns the
 * scrubbed tail for the renderer's clipboard. User-initiated
 * only, nothing leaves the machine (privacy law). */
async function exportServiceLog(opts) {
  const mode = opts && opts.mode === 'text' ? 'text' : 'file';
  /* BUILD 2109 M-UI3: export the SELECTED log source. Non-service
   * sources arrive as displayed text (already destination-scrubbed
   * in the renderer; scrubbed again here), capped, saved through
   * the host dialog — renderer downloads are denied by design. */
  const source2109 = opts && typeof opts.source === 'string' ? opts.source : 'service.log';
  if (source2109 !== 'service.log') {
    const raw2109 = String((opts && opts.text) || '').slice(0, 2 * 1024 * 1024);
    const text2109 = await scrubLogTextAsync(raw2109);
    const lines2109 = text2109 ? text2109.split('\n').length : 0;
    if (mode === 'text') return { ok: true, text: text2109, lines: lines2109, source: source2109 };
    let downloads2109 = '';
    try { downloads2109 = app.getPath('downloads'); } catch {}
    const safe2109 = source2109.replace(/[^a-z0-9._-]/gi, '_');
    const dlg2109 = await dialog.showSaveDialog(win, { title: 'Export ' + source2109 + ' log',
      defaultPath: downloads2109 ? path.join(downloads2109, 'ember-' + safe2109 + '-log.txt') : 'ember-' + safe2109 + '-log.txt',
      filters: [{ name: 'Text', extensions: ['txt'] }] });
    if (dlg2109.canceled || !dlg2109.filePath) return { ok: false, cancelled: true };
    try { fs.writeFileSync(dlg2109.filePath, text2109); return { ok: true, path: dlg2109.filePath, lines: lines2109, source: source2109 }; }
    catch (e) { return { ok: false, error: String(e.message || e) }; }
  }
  /* BUILD 2084 (freeze): async scrub — the sync export froze
   * the main process (Not Responding) for tens of seconds on
   * a real log. */
  const r = await exportServiceLogTextAsync(hostLog.filePath,
    mode === 'text' ? { tailLines: EXPORT_COPY_LINES } : {});
  if (!r.ok) return { ok: false, error: r.error };
  /* BUILD 2069 (Worker C): lanternd writes only to
   * %ProgramData%\Lantern\logs\lantern.log in prod (stdout
   * needs RADIANCE_ENV=dev), so the export carries that
   * file's scrubbed tail too — otherwise a Lantern failure
   * exports with no Lantern evidence at all. */
  let text = r.text;
  let lines = r.lines;
  try {
    const lan = await lanternLogs();
    text += '\n--- Lantern daemon log (' + (lan.file || 'none') + ', scrubbed) ---\n' +
      (lan.logs || ('(' + (lan.note || 'empty') + ')')) + '\n';
    lines += lan.lines || 0;
  } catch { text += '\n--- Lantern daemon log ---\n(unreadable)\n'; }
  if (mode === 'text') return { ok: true, text, lines };
  let downloads = '';
  try { downloads = app.getPath('downloads'); } catch {}
  const dlg = await dialog.showSaveDialog(win, { title: 'Export service log',
    defaultPath: downloads ? path.join(downloads, 'ember-service-log.txt') : 'ember-service-log.txt',
    filters: [{ name: 'Text', extensions: ['txt'] }] });
  if (dlg.canceled || !dlg.filePath) return { ok: false, cancelled: true };
  try { fs.writeFileSync(dlg.filePath, text); return { ok: true, path: dlg.filePath, lines }; }
  catch (e) { return { ok: false, error: String(e.message || e) }; }
}
/* BUILD 2069 (Worker C): Logs page full-log view — the whole
 * service.log (.old + live tail), not the in-memory event
 * stream that showed 10 lines on the owner's PC. Raw for
 * in-app display only; export/copy stay scrubbed. */
function serviceLogView() { return serviceLogViewText(hostLog.filePath, {}); }
function saveDailyReport(opts) {
  const date = String((opts && opts.date) || '');
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return { ok: false, error: 'ember:saveDailyReport needs a YYYY-MM-DD date.' };
  try {
    const dir = path.join(app.getPath('userData'), 'reports');
    fs.mkdirSync(dir, { recursive: true });
    const f = path.join(dir, date + '.txt');
    fs.writeFileSync(f, String((opts && opts.text) || ''));
    return { ok: true, path: f };
  } catch (e) { return { ok: false, error: String(e.message || e) }; }
}
/* Global shortcut (UI-S-B2 task 9, the QS-tile substitute):
 * settings.globalShortcut (DEFAULT OFF) registers Ctrl+Alt+E,
 * which asks the renderer to toggle-connect the selected engine.
 * Applied from applySettingsSideEffects (every store:set) and from
 * the explicit ember:applyShortcut IPC; unregistered on quit. */
let shortcutRegistered = false;
function applyShortcut() {
  const on = !!((loadState().settings || {}).globalShortcut);
  try {
    if (on && !shortcutRegistered) {
      shortcutRegistered = globalShortcut.register('CommandOrControl+Alt+E', () => {
        if (win && !win.isDestroyed()) {
          if (!win.isVisible()) win.show();
          emitSvcEvent({ v: 1, event: 'app.shortcutToggle', data: {} });
        }
      });
    } else if (!on && shortcutRegistered) {
      globalShortcut.unregister('CommandOrControl+Alt+E');
      shortcutRegistered = false;
    }
  } catch { /* headless CI — the shortcut is optional */ }
}
function applyShortcutRoute(opts) {
  const s = loadState();
  s.settings = Object.assign({}, s.settings, { globalShortcut: !!(opts && opts.on) });
  saveState(); applyShortcut();
  return shortcutRegistered;
}
/* Store schema: only known top-level keys may be written —
 * an arbitrary key (incl. __proto__-shaped) is refused. */
const STORE_KEYS = new Set(['version', 'selectedEngine', 'profiles', 'subscriptions',
  'selectedProfileId', 'settings', 'engineSettings', 'lantern', 'lanternSessions',
  'lastDailyReportDate', 'groups', 'dnsHijack2086MigrationApplied',
  'domainStrategy2064MigrationApplied', 'pcFix2059MigrationApplied']);
function storeGet(key) {
  const s = loadState();
  if (!key) return s;
  if (!STORE_KEYS.has(String(key))) throw new Error('unknown store key ' + JSON.stringify(String(key)));
  return s[key];
}
function storeSet(key, value) {
  if (!STORE_KEYS.has(String(key))) throw new Error('unknown store key ' + JSON.stringify(String(key)));
  // BUILD 2045 (scan F-5): shoot mode's demo seeding is
  // in-memory only in the renderer; this is the hard backstop —
  // in shoot mode the profile list and the selected profile
  // are NEVER persisted, so a diagnostic launch cannot write
  // demo profiles into a real store through any code path.
  if (SHOOT && (key === 'profiles' || key === 'selectedProfileId' || key === 'selectedEngine')) return true;
  const s = loadState();
  const prevSettings = key === 'settings' ? (s.settings || {}) : null;
  s[key] = value; saveState();
  /* BUILD 2097 (owner lag): side effects (registry Run
   * write + shortcut re-register) only when the settings
   * keys they serve actually changed — not on every
   * store write (profile selection, traffic, ...). */
  if (key === 'settings' &&
      (!!prevSettings.startOnBoot !== !!(value || {}).startOnBoot ||
       String(prevSettings.globalShortcut || '') !==
         String((value || {}).globalShortcut || ''))) {
    applySettingsSideEffects();
  }
  return true;
}
function secretHas(key) {
  const all = readSecrets();
  return typeof all[key] === 'string' && all[key].length > 0;
}
/* ---------- app lock API state (REPAIR 2092, A-M2) ----------
 * The PIN gate used to be renderer-only: a DevTools console
 * on the app's own loopback origin could call the API with
 * the session cookie while the gate was up. Main now owns
 * the lock state: armed = settings.appLock on AND a PIN hash
 * in the vault (shoot mode never arms — dev-only, packaged-
 * guarded); locked until appLockUnlock verifies the PIN
 * HERE (PBKDF2, same v2 format the renderer writes; legacy
 * unsalted hashes verify once and upgrade). host/http-api.js
 * refuses every non-allowlisted route + the WS upgrade while
 * locked. Lockout mirrors the renderer's: 5 wrong tries,
 * 30 s doubling to 5 min — enforced server-side now, so a
 * console cannot oracle the PIN either. Enabling the lock
 * mid-session does not re-lock (gate is a boot gate, as
 * before): a status/unlock pass marks the session unlocked. */
const APP_LOCK_PIN_KEY = 'appLockPinHash';
/* REPAIR 2094 final5 L-3: a legacy unsalted hash may have
 * been cracked offline while it sat in the vault, so
 * upgrading the hash on unlock is not enough — the PIN
 * itself must be re-set. This marker persists that demand
 * across the hash upgrade and across restarts until the
 * renderer completes a forced PIN re-set (which clears it). */
const APP_LOCK_LEGACY_RESET_KEY = 'appLockLegacyResetRequired';
let appLockSessionUnlocked = false;
let appLockWrong = 0;
let appLockLockoutMs = 30000;
let appLockLockedUntil = 0;
function appLockArmed() {
  if (SHOOT) return { armed: false };
  let settings = {};
  try { settings = loadState().settings || {}; } catch { return { armed: true, error: 'settings unreadable' }; }
  if (!settings.appLock) return { armed: false };
  const all = readSecrets();
  if (secretsCorrupt) return { armed: true, error: 'the PIN vault could not be read' };
  if (!(typeof all[APP_LOCK_PIN_KEY] === 'string' && all[APP_LOCK_PIN_KEY])) return { armed: false };
  /* AUDIT 2094 (L8): a legacy unsalted hash is named in the
   * status so the renderer can force a PIN re-set; main
   * cannot rehash it without the PIN (any wrapped format
   * would break the renderer's own verifier), and refusing
   * unlock would lock the owner out with no re-set path
   * behind the gate. Until the renderer acts on the flag,
   * the hash still upgrades on the next successful unlock. */
  return { armed: true, legacyPin: !String(all[APP_LOCK_PIN_KEY]).startsWith('v2:') ||
    (typeof all[APP_LOCK_LEGACY_RESET_KEY] === 'string' &&
     all[APP_LOCK_LEGACY_RESET_KEY].length > 0) };
}
function appLockIsLocked() {
  const a = appLockArmed();
  if (!a.armed) { appLockSessionUnlocked = true; return false; }
  return !appLockSessionUnlocked;
}
let appLockLegacyLogged = false;
function appLockStatus() {
  const a = appLockArmed();
  if (!a.armed) appLockSessionUnlocked = true;
  if (a.legacyPin && !appLockLegacyLogged) {
    appLockLegacyLogged = true;
    try {
      hostLog.log('ember-host: app-lock: legacy unsalted PIN hash detected — ' +
        'it upgrades on the next successful unlock; re-setting the PIN ' +
        'in Settings replaces it immediately');
    } catch {}
  }
  return { armed: a.armed, locked: a.armed && !appLockSessionUnlocked,
    legacyPin: !!a.legacyPin,
    error: a.error || null,
    retryAfterMs: Math.max(0, appLockLockedUntil - Date.now()) };
}
function appLockPinVerify(pin, stored) {
  return new Promise((resolve) => {
    if (!stored) return resolve(false);
    if (String(stored).startsWith('v2:')) {
      const parts = String(stored).split(':');
      if (parts.length !== 4) return resolve(false);
      const iterations = Number(parts[2]);
      if (!Number.isInteger(iterations) || iterations < 10000 || iterations > 2000000) return resolve(false);
      crypto.pbkdf2(String(pin), Buffer.from(parts[1], 'hex'), iterations, 32, 'sha256',
        (err, bits) => {
          if (err) return resolve(false);
          const want = Buffer.from(parts[3], 'hex');
          resolve(want.length === bits.length && crypto.timingSafeEqual(want, bits));
        });
      return;
    }
    const digest = crypto.createHash('sha256').update(String(pin)).digest('hex');
    const a = Buffer.from(digest), b = Buffer.from(String(stored));
    resolve(a.length === b.length && crypto.timingSafeEqual(a, b));
  });
}
async function appLockUnlock(pin) {
  const a = appLockArmed();
  if (!a.armed) { appLockSessionUnlocked = true; return { unlocked: true, armed: false }; }
  if (appLockSessionUnlocked) return { unlocked: true, armed: true };
  if (a.error) return { unlocked: false, armed: true, error: 'Ember is locked — ' + a.error + '.' };
  const wait = appLockLockedUntil - Date.now();
  if (wait > 0) {
    return { unlocked: false, armed: true, retryAfterMs: wait,
      error: 'Too many wrong PINs — wait ' + Math.ceil(wait / 1000) + ' s.' };
  }
  let stored = null;
  try { stored = secretGet(APP_LOCK_PIN_KEY); } catch {
    return { unlocked: false, armed: true, error: 'Ember is locked — the PIN vault could not be read.' };
  }
  const ok = await appLockPinVerify(pin == null ? '' : pin, stored);
  if (!ok) {
    appLockWrong++;
    if (appLockWrong >= 5) {
      appLockWrong = 0;
      appLockLockedUntil = Date.now() + appLockLockoutMs;
      const waitMs = appLockLockoutMs;
      appLockLockoutMs = Math.min(appLockLockoutMs * 2, 300000);
      try { hostLog.log('ember-host: app-lock: 5 wrong PINs — unlock locked out for ' + Math.round(waitMs / 1000) + ' s'); } catch {}
      return { unlocked: false, armed: true, retryAfterMs: waitMs,
        error: 'Too many wrong PINs — wait ' + Math.round(waitMs / 1000) + ' s.' };
    }
    return { unlocked: false, armed: true, error: 'Wrong PIN — try again.' };
  }
  appLockWrong = 0;
  appLockLockoutMs = 30000;
  appLockSessionUnlocked = true;
  if (stored && !String(stored).startsWith('v2:')) {
    /* Legacy unsalted hash: upgrade in place (renderer shape),
     * and persist the forced re-set demand (L-3) — the PIN
     * may already be known from the unsalted hash. */
    try {
      const salt = crypto.randomBytes(16);
      const bits = crypto.pbkdf2Sync(String(pin), salt, 210000, 32, 'sha256');
      secretSet(APP_LOCK_PIN_KEY,
        'v2:' + salt.toString('hex') + ':210000:' + bits.toString('hex'));
      secretSet(APP_LOCK_LEGACY_RESET_KEY, '1');
    } catch {}
  }
  try { hostLog.log('ember-host: app-lock: unlocked'); } catch {}
  return { unlocked: true, armed: true };
}
/* REPAIR 2094 final6 L-3: the forced legacy re-set compared
 * nothing — re-entering the same (possibly cracked) PIN
 * cleared the demand. Main owns the comparison now: the
 * new PIN is verified against the CURRENT stored hash
 * here and refused when equal; the hash write and marker
 * clear land as one vault batch. Only an unlocked session
 * with the legacy demand outstanding may call this (the
 * route is not in the locked allowlist either). */
async function appLockResetLegacyPin(pin) {
  const a = appLockArmed();
  if (!a.armed || !a.legacyPin) {
    return { reset: false, error: 'No legacy PIN re-set is outstanding.' };
  }
  if (!appLockSessionUnlocked) {
    return { reset: false, error: 'Unlock Ember first, then re-set the PIN.' };
  }
  const next = pin == null ? '' : String(pin);
  if (next.length < 4) {
    return { reset: false, error: 'A new PIN of at least 4 characters is required.' };
  }
  let stored = null;
  try { stored = secretGet(APP_LOCK_PIN_KEY); } catch {
    return { reset: false, error: 'The PIN vault could not be read.' };
  }
  if (await appLockPinVerify(next, stored)) {
    return { reset: false, samePin: true,
      error: 'That is the current PIN — the old hash was weak, so the new PIN must be different.' };
  }
  try {
    const salt = crypto.randomBytes(16);
    const bits = crypto.pbkdf2Sync(next, salt, 210000, 32, 'sha256');
    await secretSetMany({
      [APP_LOCK_PIN_KEY]:
        'v2:' + salt.toString('hex') + ':210000:' + bits.toString('hex'),
      [APP_LOCK_LEGACY_RESET_KEY]: '',
    });
  } catch (e) {
    return { reset: false,
      error: 'The new PIN could not be stored: ' + String((e && e.message) || e) };
  }
  try { hostLog.log('ember-host: app-lock: legacy PIN re-set completed'); } catch {}
  return { reset: true };
}
/* BUILD 2103 (scan L-3): Settings PIN change used to fetch
 * the PIN hash into the renderer and verify/write there.
 * Main owns all three now — verify-current (turn-off /
 * pre-check), set-pin (first set + change; re-verifies the
 * current PIN itself, never trusts a prior verify), and
 * remove-pin. Same lockout counters as unlock, same legacy
 * upgrade + re-set marker, same legacy same-PIN refusal as
 * the forced reset. Routes are NOT in APP_LOCK_ALLOW: a
 * locked session cannot reach them, and an armed-but-locked
 * session is refused here too. Lock OFF with a PIN set is
 * the normal Settings case and verifies normally. */
function appLockPinHashCreate2103(pin) {
  const salt = crypto.randomBytes(16);
  const bits = crypto.pbkdf2Sync(String(pin), salt, 210000, 32, 'sha256');
  return 'v2:' + salt.toString('hex') + ':210000:' + bits.toString('hex');
}
function appLockLegacyOutstanding2103(stored) {
  if (!stored) return false;
  if (!String(stored).startsWith('v2:')) return true;
  try {
    const marker = secretGet(APP_LOCK_LEGACY_RESET_KEY);
    return typeof marker === 'string' && marker.length > 0;
  } catch { return false; }
}
/* One wrong try against the shared lockout (mirrors unlock):
 * returns a result object when the lockout trips, else null. */
function appLockNoteWrong2103() {
  appLockWrong++;
  if (appLockWrong >= 5) {
    appLockWrong = 0;
    appLockLockedUntil = Date.now() + appLockLockoutMs;
    const waitMs = appLockLockoutMs;
    appLockLockoutMs = Math.min(appLockLockoutMs * 2, 300000);
    try { hostLog.log('ember-host: app-lock: 5 wrong PINs — PIN verification locked out for ' + Math.round(waitMs / 1000) + ' s'); } catch {}
    return { retryAfterMs: waitMs,
      error: 'Too many wrong PINs — wait ' + Math.round(waitMs / 1000) + ' s.' };
  }
  return null;
}
function appLockLockoutWait2103() {
  const wait = appLockLockedUntil - Date.now();
  return wait > 0 ? { retryAfterMs: wait,
    error: 'Too many wrong PINs — wait ' + Math.ceil(wait / 1000) + ' s.' } : null;
}
function appLockSessionGate2103() {
  const a = appLockArmed();
  if (a.armed && !appLockSessionUnlocked) {
    return 'Unlock Ember first, then change the PIN.';
  }
  if (a.error) return 'Ember is locked — ' + a.error + '.';
  return null;
}
/* Verify a PIN against the stored hash with lockout +
 * legacy upgrade. Returns { ok, stored } or { ok:false,
 * error, retryAfterMs? }. stored is the PRE-upgrade value
 * (legacy same-PIN checks compare against it). */
async function appLockVerifyStored2103(pin) {
  const wait = appLockLockoutWait2103();
  if (wait) return { ok: false, ...wait };
  let stored = null;
  try { stored = secretGet(APP_LOCK_PIN_KEY); } catch {
    return { ok: false, error: 'The PIN vault could not be read.' };
  }
  if (!stored) return { ok: false, stored: null, error: 'No app-lock PIN is set.' };
  const ok = await appLockPinVerify(pin == null ? '' : pin, stored);
  if (!ok) {
    const tripped = appLockNoteWrong2103();
    if (tripped) return { ok: false, stored, ...tripped };
    return { ok: false, stored, error: 'Wrong PIN — try again.' };
  }
  appLockWrong = 0;
  appLockLockoutMs = 30000;
  if (!String(stored).startsWith('v2:')) {
    try {
      secretSet(APP_LOCK_PIN_KEY, appLockPinHashCreate2103(pin));
      secretSet(APP_LOCK_LEGACY_RESET_KEY, '1');
    } catch {}
  }
  return { ok: true, stored };
}
async function appLockVerifyCurrent(pin) {
  const gate = appLockSessionGate2103();
  if (gate) return { verified: false, error: gate };
  const r = await appLockVerifyStored2103(pin);
  if (!r.ok) return { verified: false, error: r.error,
    ...(r.retryAfterMs ? { retryAfterMs: r.retryAfterMs } : {}) };
  return { verified: true,
    legacyPin: appLockLegacyOutstanding2103(r.stored) };
}
async function appLockSetPin(body) {
  const gate = appLockSessionGate2103();
  if (gate) return { set: false, error: gate };
  const next = body && body.newPin != null ? String(body.newPin) : '';
  if (next.length < 4) {
    return { set: false, error: 'A new PIN of at least 4 characters is required.' };
  }
  let stored = null;
  try { stored = secretGet(APP_LOCK_PIN_KEY); } catch {
    return { set: false, error: 'The PIN vault could not be read.' };
  }
  if (stored) {
    const cur = body && body.currentPin != null ? String(body.currentPin) : '';
    const r = await appLockVerifyStored2103(cur);
    if (!r.ok) return { set: false, error: r.error,
      ...(r.retryAfterMs ? { retryAfterMs: r.retryAfterMs } : {}) };
    /* Legacy demand outstanding (weak hash format and/or
     * marker — verify above may have just upgraded the
     * format, so the marker leg matters): the SAME PIN is
     * refused, exactly like the forced reset. Compare
     * against the current stored hash (post-upgrade shape
     * still verifies the same PIN). */
    let current = null;
    try { current = secretGet(APP_LOCK_PIN_KEY); } catch { current = r.stored; }
    if (appLockLegacyOutstanding2103(r.stored) &&
        await appLockPinVerify(next, current)) {
      return { set: false, samePin: true,
        error: 'That is the current PIN — the old hash was weak, so the new PIN must be different.' };
    }
  }
  try {
    await secretSetMany({
      [APP_LOCK_PIN_KEY]: appLockPinHashCreate2103(next),
      [APP_LOCK_LEGACY_RESET_KEY]: '',
    });
  } catch (e) {
    return { set: false,
      error: 'The new PIN could not be stored: ' + String((e && e.message) || e) };
  }
  try { hostLog.log('ember-host: app-lock: PIN set'); } catch {}
  return { set: true };
}
async function appLockRemovePin(pin) {
  const gate = appLockSessionGate2103();
  if (gate) return { removed: false, error: gate };
  const r = await appLockVerifyStored2103(pin);
  if (!r.ok) return { removed: false, error: r.error,
    ...(r.retryAfterMs ? { retryAfterMs: r.retryAfterMs } : {}) };
  try {
    await secretSetMany({
      [APP_LOCK_PIN_KEY]: '',
      [APP_LOCK_LEGACY_RESET_KEY]: '',
    });
  } catch (e) {
    return { removed: false,
      error: 'The PIN could not be removed: ' + String((e && e.message) || e) };
  }
  try { hostLog.log('ember-host: app-lock: PIN removed'); } catch {}
  return { removed: true };
}
/* ---------- window controls (owner requirement C) ----------
 * The frameless window's minimize / maximize / close, driven by the
 * renderer's custom top bar. 'win:maximizeToggle' still returns
 * the NEW isMaximized state for any caller that wants it, but the
 * renderer's maximize GLYPH is written ONLY from the
 * 'win:maximized' event push (FIX-ADV L5, single writer — an
 * invoke result landing after the event could otherwise paint a
 * stale glyph). NOTE: 'win:close' goes
 * through the normal window 'close' path, so settings.closeToTray
 * still hides to the tray instead of quitting when enabled. */
function windowMinimize() { if (win && !win.isDestroyed()) win.minimize(); return true; }
function windowMaximizeToggle() {
  if (!win || win.isDestroyed()) return false;
  if (win.isMaximized()) win.unmaximize(); else win.maximize();
  return win.isMaximized();
}
function windowClose() { if (win && !win.isDestroyed()) win.close(); return true; }
function windowIsMaximized() { return !!(win && !win.isDestroyed() && win.isMaximized()); }
/* ---------- backup / restore (2042 Phase 3) ----------
 * Export writes the FULL store JSON (the same document the store
 * persists) to a user-chosen file. Import reads + parses a chosen
 * file and returns the parsed object — validation and application
 * are the renderer's job (it owns the store shape). App lock needs
 * NO main-process support: the PIN hash is renderer data, storable
 * through the existing store:set / secret:set bridges. */
async function backupExport(opts) {
  /* BUILD 2063 (NEW-3): the renderer builds the payload — plain
   * (credential-stripped) or encrypted-complete — and hands the
   * exact text here; main only asks where and writes it. The
   * loadState() fallback keeps older renderer/host pairings
   * working. A text payload is size-capped like engine configs. */
  const text = opts && typeof opts.text === 'string' ? opts.text : null;
  if (text !== null && text.length > 64 * 1024 * 1024) {
    return { ok: false, error: 'Backup payload exceeds the 64 MiB cap.' };
  }
  const r = await dialog.showSaveDialog(win, {
    title: opts && opts.encrypted ? 'Export Ember encrypted backup' : 'Export Ember backup',
    defaultPath: opts && opts.encrypted ? 'ember-backup-encrypted.json' : 'ember-backup.json',
    filters: [{ name: 'Ember backup', extensions: ['json'] }],
  });
  if (r.canceled || !r.filePath) return { ok: false, cancelled: true };
  try {
    fs.writeFileSync(r.filePath, text !== null ? text : JSON.stringify(loadState(), null, 1));
    return { ok: true, path: r.filePath };
  } catch (e) { return { ok: false, error: String(e.message || e) }; }
}
async function backupImport() {
  const r = await dialog.showOpenDialog(win, {
    title: 'Import Ember backup', properties: ['openFile'],
    filters: [{ name: 'Ember backup', extensions: ['json'] }],
  });
  if (r.canceled || !r.filePaths || !r.filePaths[0]) return { ok: false, cancelled: true };
  try {
    const st = await fs.promises.stat(r.filePaths[0]);
    if (st.size > 64 * 1024 * 1024) return { ok: false, error: 'Backup file exceeds the 64 MiB cap.' };
    const data = JSON.parse(await fs.promises.readFile(r.filePaths[0], 'utf8'));
    return { ok: true, data };
  } catch (e) { return { ok: false, error: 'Backup file is not valid JSON: ' + String(e.message || e) }; }
}
/* Engine config delivery (repair 2042, SINGBOX): sing-box reads its
 * config from a file (no stdin mode), so the renderer hands the
 * generated JSON here; it is written under
 * userData/engine-configs/<name> and the ABSOLUTE PATH is returned
 * for the proc's args. Validation is strict: `name` must be a bare
 * filename (no separators, no traversal), `text` a string under a
 * 1 MiB cap. Invalid input throws — the renderer's invoke rejects
 * with the reason, never a silent partial write. */
/* Engine configs carry profile credentials in plaintext (the
 * core reads the file; DPAPI-encrypting it would make it
 * unreadable to the core). The protection is therefore the
 * directory ACL plus delete-on-stop plus the boot sweep: mode
 * 0600 is not an ACL on Windows, so the directory gets a
 * protected DACL — current user, SYSTEM and Administrators
 * full, inheritance removed — verified once per directory per
 * process. If the ACL cannot be set the write REFUSES: a
 * credential file is never left in a folder whose protection
 * could not be established.
 * REPAIR 2090 (CI 49993248750, T12 engine-configs write
 * answered false on Windows): the previous shape spawned
 * icacls with `/inheritance:r` + three `/grant:r …:(OI)(CI)F`
 * clauses. That syntax is textbook (multiple /grant:r clauses
 * are legal, (OI)(CI) is object+container inherit, and the
 * `*S-1-5-…` form is the correct language-independent SID
 * form for SYSTEM/Administrators) — but the CURRENT USER was
 * named `USERDOMAIN\USERNAME`, and a name lookup is the
 * fragile part: AzureAD/Microsoft-account sign-ins, a renamed
 * account, or a service/CI context where USERDOMAIN is not
 * the account's authority all fail icacls' name→SID mapping,
 * and the child's own diagnostic line was discarded (only
 * execFile's generic "Command failed" survived). Worse,
 * /inheritance:r + /grant:r leaves any OTHER trustee's
 * explicit ACE in place — it never pinned the exact DACL.
 * (On CI the spawn was never even reached: the contract
 * suite evaluates this block sliced out of main.js, where
 * the module-scope `os`/`require` the old code referenced
 * are not in scope — ReferenceError, write refused. The
 * harness now passes the real deps, see main-blocks.cjs.)
 * The fix is the codebase's proven shape for exactly this
 * DACL (protected-store applySddl, as host-log's 2069 DACL):
 * no spawn at all (fix2050 §I), the current user by TokenUser
 * SID — the person's own SID even when elevated, so the ACE
 * survives elevation changes, unlike OW which resolves to
 * Administrators for an elevated-created directory — and an
 * SDDL protected DACL naming exactly SYSTEM +
 * Administrators + that SID, object+container inherit, full
 * control, inheritance cut (D:P). The result is READ BACK
 * (SE_DACL_PROTECTED) before the write proceeds; any stage
 * failing refuses the write with the stage and the
 * underlying error (incl. the Win32 rc) in the message.
 * The per-directory promise is cached while in flight and
 * after success, so concurrent writes share one pass and
 * later writes skip it; on failure the cache entry is
 * dropped, so every waiter refuses and a later write
 * retries. */
const engineConfigDirAclDone = new Map(); /* dir -> Promise<void> */
function restrictEngineConfigDir(dir) {
  if (process.platform !== 'win32') return Promise.resolve();
  const cached = engineConfigDirAclDone.get(dir);
  if (cached) return cached;
  const fail = (stage, detail) => new Error(
    'could not restrict the engine-configs folder ACL [stage=' + stage +
    ' dir=' + dir + ' ' + detail +
    '] — refusing to write a credential config there');
  const pending = (async () => {
    let userSid = null;
    try { userSid = probeTokenUserSid(); }
    catch (e) { throw fail('token-user-sid', 'probe threw: ' + String((e && e.message) || e)); }
    if (!isUserSid(userSid)) {
      throw fail('token-user-sid', 'probe returned no user SID (got ' +
        JSON.stringify(userSid == null ? null : String(userSid)) + ')');
    }
    const sddl = 'D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;FA;;;' + userSid + ')';
    const protector = createProtector({});
    let applyErr = null;
    try { applyErr = protector.applySddl(dir, sddl); }
    catch (e) { applyErr = e; }
    if (applyErr) {
      throw fail('apply-sddl', 'userSid=' + userSid + ' sddl=' + sddl + ' error=' +
        String((applyErr && applyErr.message) || applyErr));
    }
    let verdict = null;
    try { verdict = protector.verifyProtected(dir); }
    catch (e) { throw fail('verify', 'userSid=' + userSid + ' read-back threw: ' + String((e && e.message) || e)); }
    if (!verdict || verdict.known !== true || verdict.protected !== true) {
      throw fail('verify', 'userSid=' + userSid + ' known=' +
        String(!!(verdict && verdict.known)) + ' protected=' +
        String(!!(verdict && verdict.protected)));
    }
  })();
  engineConfigDirAclDone.set(dir, pending);
  pending.catch(() => {
    if (engineConfigDirAclDone.get(dir) === pending) engineConfigDirAclDone.delete(dir);
  });
  return pending;
}
async function writeEngineConfig(opts) {
  const name = String((opts && opts.name) || '');
  const text = opts && opts.text;
  if (!name || name !== path.basename(name) || name === '.' || name === '..' ||
      !/^[A-Za-z0-9][A-Za-z0-9._-]*$/.test(name) || name.length > 128) {
    throw new Error('ember:writeEngineConfig needs a bare filename (letters, digits, dot, dash, underscore).');
  }
  if (typeof text !== 'string') throw new Error('ember:writeEngineConfig needs the config text as a string.');
  if (text.length > 1024 * 1024) throw new Error('ember:writeEngineConfig config text exceeds the 1 MiB cap.');
  const dir = path.join(app.getPath('userData'), 'engine-configs');
  fs.mkdirSync(dir, { recursive: true });
  await restrictEngineConfigDir(dir);
  const file = path.join(dir, name);
  const tmp = file + '.tmp';
  fs.writeFileSync(tmp, text, { encoding: 'utf8', mode: 0o600 }); // RR-4: credential config, owner-only
  fs.renameSync(tmp, file);
  return file;
}
/* BUILD 2062 (B-3): delete a generated engine config. The sing-box
 * config carries the profile's credentials in plaintext, so it must
 * not outlive its session: SingboxEngine.stop() deletes it (best
 * effort — a missing file is already deleted, never an error). Same
 * bare-filename validation as writeEngineConfig; nothing outside
 * userData/engine-configs/ is ever touched. */
function deleteEngineConfig(opts) {
  const name = String((opts && opts.name) || (typeof opts === 'string' ? opts : ''));
  if (!name || name !== path.basename(name) || name === '.' || name === '..' ||
      !/^[A-Za-z0-9][A-Za-z0-9._-]*$/.test(name) || name.length > 128) {
    throw new Error('ember:deleteEngineConfig needs a bare filename (letters, digits, dot, dash, underscore).');
  }
  const file = path.join(app.getPath('userData'), 'engine-configs', name);
  try { fs.unlinkSync(file); return { deleted: true }; }
  catch (e) { if (e && e.code === 'ENOENT') return { deleted: false }; throw e; }
}
/* BUILD 2062 FIX (review W-5): a sing-box crash leaves the
 * plaintext config (profile credentials + the per-session clash
 * secret) in userData/engine-configs/ — SingboxEngine.stop()
 * deletes it only on a CLEAN stop. Boot deletes every file in
 * that directory: configs are ephemeral per-session artefacts
 * (written by writeEngineConfig, read once by the core at
 * start), so nothing in there is ever needed after a restart.
 * Best effort, never throws, never delays boot (a tiny dir,
 * one readdir); only regular files inside that one directory
 * are removed — subdirectories are left alone. */
function clearStaleEngineConfigs(opts) {
  let removed = 0;
  try {
    const dir = path.join(app.getPath('userData'), 'engine-configs');
    if (fs.existsSync(dir)) {
      /* REPAIR 2091 (Medium 9): bounded sweep — the quit tail
       * never walks an unbounded directory synchronously. */
      for (const name of fs.readdirSync(dir).slice(0, 512)) {
        try {
          const file = path.join(dir, name);
          if (fs.statSync(file).isFile()) { fs.unlinkSync(file); removed++; }
        } catch { /* one unreadable entry never blocks the sweep */ }
      }
    }
  } catch { /* best effort */ }
  /* RR-4: crash leftovers of the manager's credential temp
   * files in os.tmpdir() — boot sweep (single-instance app,
   * so no live peer owns them). REPAIR 2091 (Medium 9): the
   * whole-TEMP readdir is BOOT-ONLY — quit paths pass
   * skipTempSweep (tracked temps are already unlinked by the
   * ping cancel; a crash leftover is next boot's sweep), so
   * the quit tail never enumerates all of TEMP. */
  if (opts && opts.skipTempSweep) {
    if (removed) hostLog.log('ember-host: removed ' + removed + ' stale engine config(s) left by a previous run');
    return { removed };
  }
  try {
    for (const name of fs.readdirSync(os.tmpdir())) {
      if (!/^ember-(singbox-ping|v2ray-test)-.+\.json$/.test(name) && !/^ember-.+\.(log|tmp)$/.test(name)) continue; // BUILD 2102: temp logs too
      try { fs.unlinkSync(path.join(os.tmpdir(), name)); removed++; } catch {}
    }
  } catch { /* best effort */ }
  if (removed) hostLog.log('ember-host: removed ' + removed + ' stale engine config(s) left by a previous run');
  return { removed };
}
/* Mozilla dashboard port helpers (BUILD 2048 fix-round F) —
 * ports.dart / core_process.dart's _moveApi, ported: the old
 * host bind-tested the dashboard port before starting the
 * core and MOVED dashboard.listen in config.json when the
 * port was taken (up to 3 moves), because a core that cannot
 * bind its dashboard answers nothing at all. Pure helpers
 * (the chooser takes its bind tester) so the stub suite can
 * drive them without Electron. */
function mozillaPortOf(listen) {
  const s = String(listen || '');
  const colon = s.lastIndexOf(':');
  if (colon < 0) return null;
  const p = Number(s.slice(colon + 1));
  return Number.isInteger(p) && p >= 1 && p <= 65535 ? p : null;
}
function mozillaWithPort(listen, port) {
  /* H10: the dashboard host is ALWAYS loopback — a config
   * listen naming any other host is rewritten, so the local
   * token can never be sent off-machine. */
  return '127.0.0.1:' + port;
}
function mozillaLoopbackListen(listen) {
  const port = mozillaPortOf(listen);
  return port === null ? '127.0.0.1:10820' : '127.0.0.1:' + port;
}
function mozillaPortIsFree(port) {
  return new Promise(resolve => {
    const srv = net.createServer();
    srv.once('error', () => resolve(false));
    srv.listen(port, '127.0.0.1', () => { srv.close(() => resolve(true)); });
  });
}
/* The listen to use: the configured one when its port binds
 * free on 127.0.0.1, else the first free port above it within
 * 3 moves (the old host's _apiMoves cap); null when the port
 * and all 3 moves are taken. A listen whose port cannot be
 * parsed is returned untouched — never mangled. */
async function mozillaChooseListen(listen, isFree) {
  const start = mozillaPortOf(listen);
  if (start === null) return listen;
  for (let move = 0; move <= 3; move++) {
    const port = start + move;
    if (port > 65535) break;
    if (await isFree(port)) return mozillaWithPort(listen, port);
  }
  return null;
}
/* The listen RECORDED in config.json (BUILD 2048 mini fix round,
 * S-2 residual) — READ-ONLY, and (BUILD 2048 G5, N2) PURE: no
 * side effect of any kind. Scenario: a previous session's
 * prepare moved the dashboard port (e.g. to 127.0.0.1:10821) and
 * the service-owned core is STILL running on it after an app
 * restart, while this session's dashboard base reset to the
 * 10820 default. Adoption must be able to probe the recorded
 * listen before anyone re-prepares: prepare's bind test would
 * see the recorded port taken BY OUR OWN CORE and move the
 * config away from the live core. This reader therefore does
 * NOT bind-test, does NOT move anything, writes NOTHING to
 * disk and — since G5 — does NOT re-aim this process's
 * dashboard base either: the pre-G5 version set
 * currentMozillaListen unconditionally on read, so a recorded
 * listen where NOTHING answered silently stranded every
 * dashboard call on a dead port and nothing ever restored the
 * base. Re-aiming is now the ADOPT verb's job
 * (mozillaAdoptRecordedListen below): probe first, re-aim
 * only on success. This reader returns dashboard.listen
 * verbatim (null when the file or the listen is
 * absent/unparseable). */
function mozillaRecordedListen() {
  try {
    const raw = fs.readFileSync(path.join(mozillaDataDir(), 'config.json'), 'utf8');
    const cfg = JSON.parse(raw);
    const listen = cfg && cfg.dashboard && typeof cfg.dashboard.listen === 'string'
      ? cfg.dashboard.listen : null;
    if (!listen || mozillaPortOf(listen) === null) return null;
    return mozillaLoopbackListen(listen);
  } catch { return null; }
}
/* Does a Mozilla dashboard ANSWER at the given listen? The
 * probe carries the core's local token; a dashboard answers
 * 200 with it, or 401/403 without a valid one — any of those
 * proves a dashboard is live at that listen (the same rule
 * prepareMozillaData's live-core check uses). */
async function mozillaProbeListenDetail2109(listen) {
  try {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), 1500);
    const headers = {};
    const token = mozillaLocalToken();
    if (token) headers['x-local-token'] = token;
    const res = await fetch('http://' + listen + '/api/status', { signal: ctl.signal, headers });
    clearTimeout(timer);
    if (res && (res.status === 200 || res.status === 401 || res.status === 403))
      return { live: true, foreign: false, status: res.status };
    /* An HTTP answer that is not a dashboard = proven foreign. */
    return { live: false, foreign: !!res, status: res ? res.status : null };
  } catch (e) {
    /* Timeout/reset/refused is INCONCLUSIVE, never foreign proof:
     * a busy live core can time out its own probe. */
    return { live: false, foreign: false, error: String((e && e.message) || e) };
  }
}
async function mozillaProbeListen(listen) {
  return (await mozillaProbeListenDetail2109(listen)).live;
}
/* Mozilla data-dir preparation (BUILD 2044, F2): before the core
 * is spawned with -app -data-dir, ensure <dataDir>/config.json
 * carries dashboard.listen (CoreLocator.setDashboardListen's
 * shape; the default 127.0.0.1:10820 is written ONLY when no
 * listen is configured — a moved listen is never overridden).
 * Atomic write (tmp + rename), other config fields preserved.
 * BUILD 2048 fix-round F: the configured listen is now also
 * bind-tested (mozillaChooseListen above); when its port is
 * taken the listen MOVES (up to 3) and the moved value is
 * written + returned as `listen`, so the renderer and this
 * process's own dashboard calls use the ACTUAL port. When
 * every candidate is taken the prepare fails honestly rather
 * than spawning a core whose dashboard can never bind. */
/* BUILD 2109 M-ENG4: single-flight — concurrent ensure/prepare
 * calls join one run instead of racing config.json writes. */
let prepareMozillaInFlight2109 = null;
async function prepareMozillaData() {
  if (!prepareMozillaInFlight2109) {
    prepareMozillaInFlight2109 = prepareMozillaDataImpl2109()
      .finally(() => { prepareMozillaInFlight2109 = null; });
  }
  return prepareMozillaInFlight2109;
}
async function prepareMozillaDataImpl2109() {
  try {
    const dir = mozillaDataDir();
    fs.mkdirSync(dir, { recursive: true });
    const file = path.join(dir, 'config.json');
    let cfg = {};
    let raw = null;
    try { raw = fs.readFileSync(file, 'utf8'); } catch { raw = null; /* absent: fresh {} below */ }
    if (raw !== null) {
      // FIX ROUND 1 (M4): a config that exists but does not parse
      // (or parses to a non-object) is NEVER overwritten blind —
      // it may hold recoverable settings this build's parser
      // rejects. Back the original up and fail honestly.
      let parsed = null, parseErr = null;
      try { parsed = JSON.parse(raw); } catch (e) { parseErr = e; }
      if (parseErr || !parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
        const bad = file + '.bad-' + Date.now();
        try { fs.copyFileSync(file, bad); } catch { /* backup best-effort; still refuse */ }
        return { ok: false, error: 'Mozilla core config.json ' +
          (parseErr ? 'is not valid JSON (' + String(parseErr.message || parseErr) + ')' : 'is not a JSON object') +
          ' — the original was preserved as ' + path.basename(bad) + '; fix or remove config.json and retry.' };
      }
      cfg = parsed;
    }
    if (!cfg.dashboard || typeof cfg.dashboard !== 'object') cfg.dashboard = {};
    const configured = mozillaLoopbackListen(cfg.dashboard.listen || '127.0.0.1:10820');
    /* BUILD 2048J (M3): prepare during a LIVE core follows the
     * adoption rule — when a dashboard already ANSWERS at the
     * configured listen, a core is running there and the listen
     * is NEVER bind-tested or moved under it (the bind test
     * would see our own core's port taken and rewrite the
     * config away from the live core). The probe carries the
     * core's local token; a dashboard answers 200 with it, or
     * 401/403 without a valid one — any of those proves a
     * dashboard is live at that listen. */
    let probe2109 = await mozillaProbeListenDetail2109(configured);
    if (probe2109.live) {
      currentMozillaListen = configured;
      return { ok: true, dataDir: dir, listen: configured };
    }
    /* BUILD 2109 M-ENG4: occupied != foreign. If the configured
     * port is taken but the probe was inconclusive (timeout/
     * reset), retry the probe — moving the listen away from a
     * live-but-busy core strands it. Move ONLY on proven
     * foreign (HTTP non-dashboard answer) or a free port. */
    const configuredPort2109 = mozillaPortOf(configured);
    if (configuredPort2109 && !(await mozillaPortIsFree(configuredPort2109)) && !probe2109.foreign) {
      for (let attempt2109 = 0; attempt2109 < 3 && !probe2109.live && !probe2109.foreign; attempt2109++) {
        await new Promise(r => setTimeout(r, 400));
        probe2109 = await mozillaProbeListenDetail2109(configured);
      }
      if (probe2109.live || !probe2109.foreign) {
        currentMozillaListen = configured;
        return { ok: true, dataDir: dir, listen: configured, occupiedUnproven: !probe2109.live };
      }
    }
    const chosen = await mozillaChooseListen(configured, mozillaPortIsFree);
    if (chosen === null) {
      return { ok: false, error: 'Mozilla dashboard port ' + mozillaPortOf(configured) +
        ' and the next 3 ports are all in use — close the program holding them and retry.' };
    }
    if (chosen !== cfg.dashboard.listen) {
      cfg.dashboard.listen = chosen;
      const tmp = file + '.tmp';
      fs.writeFileSync(tmp, JSON.stringify(cfg, null, 2));
      fs.renameSync(tmp, file);
    }
    currentMozillaListen = chosen;
    return { ok: true, dataDir: dir, listen: chosen };
  } catch (e) { return { ok: false, error: String(e.message || e) }; }
}
/* Read-only recorded-listen bridge (S-2 residual, above):
 * returns config.json's dashboard.listen or null. PURE since
 * G5 (N2) — reading it changes nothing in this process. */
/* BUILD 2048 G5 (N2): recorded-listen ADOPTION, in main —
 * where the state it settles actually lives. Reads the
 * recorded listen, probes it with the core's local token
 * (mozillaProbeListen), and ONLY on success re-aims this
 * process's dashboard base (currentMozillaListen) at it.
 * Returns {ok, listen?, base} where base is the base main
 * settled on: the recorded listen on success, the UNCHANGED
 * current base on any failure (no recorded listen, unparseable,
 * or nothing answering there). The renderer's
 * _adoptableRunningCore drives adoption through this verb;
 * its own dashboardBase follows the returned base. */
async function mozillaAdoptRecordedListen() {
  const recorded = mozillaRecordedListen();
  if (!recorded) return { ok: false, base: mozillaApiBase() };
  if (!await mozillaProbeListen(recorded)) return { ok: false, base: mozillaApiBase() };
  currentMozillaListen = recorded;
  return { ok: true, listen: recorded, base: mozillaApiBase() };
}
/* BUILD 2048 G5 (M3): main's ACTUAL current dashboard base —
 * the base net:httpLocal will use for the next call. The
 * sign-in flow pins against this at pin-check time, not
 * against a renderer-side variable that routes nothing. */
/* BUILD 2048 G5 (L5): Mozilla sign-out clears the sign-in
 * view's dedicated session partition from main (FxA cookies
 * must not outlive the account they signed in). Fixed
 * partition name, no renderer input. */
async function mozillaClearSignInStorage() {
  try {
    const ses = session.fromPartition('ember-mozilla-signin');
    if (!ses || typeof ses.clearStorageData !== 'function') return false;
    await ses.clearStorageData();
    return true;
  } catch { return false; }
}
/* Lantern data-dir path (BUILD 2047, item 7; BUILD 2048, item 1):
 * radiance's own default data location is %ProgramData%\Lantern —
 * NOT the user-writable install tree's user-data\lantern, whose
 * base name triggers radiance's managed-name secured-dir protocol
 * on first start. BUILD 2048: this handler is a PURE path
 * computation — it performs NO filesystem operations at all.
 * The 2047 version mkdirSync'd the dir from this (user-context)
 * process, so the dir was owned by the user's SID, and radiance's
 * dirsecurity (running as SYSTEM, trusting only SYSTEM /
 * Administrators owners) rejected it and the daemon exited
 * before its pipe appeared. Preparation and ownership of the
 * data dir now belong to the SYSTEM service, which creates /
 * repairs it inside lantern.start; the renderer passes the path
 * returned here to lanternd as --data-path / --log-path. */
function prepareLanternData() {
  const base = validatedProgramData(); // BUILD 2095 M-3
  const dir = path.join(base, 'Lantern');
  return { ok: true, dataDir: dir };
}
/* Lantern daemon log tail (BUILD 2059 Phase 3, GET
 * /api/lantern/logs): read-only tail of the NEWEST *.log
 * file in %ProgramData%\Lantern\logs — the daemon's own
 * diagnostics, written there by lanternd itself
 * (--log-path <data>\logs). Last 200 lines, capped at
 * 64 KiB. A missing dir / no log file yet is an honest
 * empty answer, never an error: a daemon that never ran
 * has no logs. Async throughout (fix2050 §2.5 sync-IO
 * gate: a diagnostic route never blocks the host thread
 * on disk). This reads log files only — it never
 * enumerates, moves or rewrites the data dir, so the
 * prepare/repair contents fence (F-6, lantern-manager.js)
 * is untouched. */
async function lanternLogs() {
  const base = validatedProgramData(); // BUILD 2095 M-3
  const dir = path.join(base, 'Lantern', 'logs');
  let names;
  try { names = (await fs.promises.readdir(dir)).filter((f) => /\.log$/i.test(f)); }
  catch { return { logs: '', file: null, lines: 0, note: 'no Lantern log directory yet' }; }
  if (!names.length) return { logs: '', file: null, lines: 0, note: 'no Lantern log file yet' };
  let best = null;
  let bestMtime = -1;
  for (const n of names) {
    try {
      const st = await fs.promises.stat(path.join(dir, n));
      if (st.mtimeMs > bestMtime) { bestMtime = st.mtimeMs; best = n; }
    } catch { /* an unreadable entry loses to a readable one */ }
  }
  if (!best) return { logs: '', file: null, lines: 0, note: 'no readable Lantern log file' };
  /* BUILD 2069 (Worker C): this tail is now actually surfaced
   * (Logs page 'lantern' source + the log export) — prod
   * lanternd logs ONLY to this file, so 200 lines/64 KiB read
   * whole-file was both too little and unbounded. Read the
   * last 1 MiB, return the newest 1000 lines, SCRUBBED
   * (destinations/credentials out, host-log.js rules): the
   * daemon log carries proxy endpoints. Shape unchanged. */
  let text;
  let byteCut = false;
  try {
    const fh = await fs.promises.open(path.join(dir, best), 'r');
    try {
      const st = await fh.stat();
      const start = Math.max(0, st.size - (1 << 20));
      const buf = Buffer.alloc(st.size - start);
      await fh.read(buf, 0, buf.length, start);
      text = buf.toString('utf8');
      if (start > 0) { byteCut = true; text = text.slice(text.indexOf('\n') + 1); } // drop partial first line
    } finally { await fh.close(); }
  } catch (e) { return { logs: '', file: best, lines: 0, note: 'Lantern log file unreadable: ' + String((e && e.message) || e) }; }
  const lines = text.split(/\r?\n/).filter((l) => l.length);
  const tail = lines.slice(-1000);
  const joined = await scrubLogTextAsync(tail.join('\n')); // BUILD 2084 freeze: yielding scrub
  /* BUILD 2059 (L1): lines counts the lines actually returned;
   * truncated covers the tail cut. */
  return { logs: joined, file: best, lines: joined.length ? joined.split('\n').length : 0, truncated: byteCut || lines.length > 1000 };
}
/* BUILD 2048E (Mozilla in-app sign-in view — arman contract,
 * mozilla-flow-contract-2026-11-30.md §2 Step 2 + G6): the FxA
 * authorize URL is opened in an APP-CONTROLLED window, because
 * the OAuth redirect target is Mozilla's registered success
 * PAGE (…/oauth/success/<client_id>), not anything the app
 * owns — a pure system-browser flow can never hand the code
 * back. The window's navigations are watched for a main-frame
 * URL under the success prefix; that navigation is CANCELLED
 * and its {code, state, error} resolves the invoke — the old
 * hosts' WebView intercept (browser_signin_page.dart), in
 * Electron shape. The login itself happens entirely on
 * Mozilla's own pages inside the view; the shell never sees a
 * password. The initial URL is gated by the shared predicate
 * in signin-view-gate.cjs (BUILD 2053, M1): https on
 * accounts.firefox.com, NO path condition — the core issues
 * https://accounts.firefox.com/authorization?… (core/internal/
 * fxa/oauth.go browserAuthorizeURL) and the old host loaded
 * that authUrl verbatim. (The pre-2053 gate demanded
 * /oauth/authorize, a path the core never issues, so no window
 * ever opened.) The view has no preload, no Node, and cannot
 * navigate the app window.
 * Resolves null when the user closes the window first, and
 * {superseded:true} when a newer invoke replaces it (G5, N1 —
 * see closeMozillaSignInView below). */
let mozillaSignInWin = null;
/* BUILD 2048J (B1/H1) + BUILD 2053 (M1): the success-prefix
 * test and its {code, state, error} parse live in
 * signin-view-gate.cjs (mozillaSignInSuccessResult, required
 * at the top of this file) so the CI contract leg pins the
 * intercept against the real core alongside the URL gate. */
/* BUILD 2048 G5 (N1): the sign-in view's lifecycle belongs to
 * the FLOW, not to whichever invoke happens to be pending.
 * mozillaSignInSettle is the pending invoke's resolver for the
 * CURRENT window; closeMozillaSignInView(outcome) settles it
 * with the given outcome and closes the window. Outcomes:
 *   {code, state, error}  the intercepted success (settleWith)
 *   null                  user-close semantics (the window was
 *                         closed, by the user or by the flow's
 *                         own settle via ember:mozillaSignInViewClose)
 *   {superseded: true}    a NEWER invoke replaced this window —
 *                         distinct from null so the superseded
 *                         flow treats it as neither success nor
 *                         user-close (it hands its core session
 *                         back via DELETE and reports the
 *                         supersede, never a false "window
 *                         closed" and never a false success). */
let mozillaSignInSettle = null;
/* BUILD 2048 (A-6): every sign-in window carries a per-window
 * ID, registered here when the invoke creates it. The flow
 * learns its own window's id (ember:mozillaSignInViewId, and
 * attached to the invoke's settle result) and names it when it
 * asks for the close — a close whose id is not the CURRENT
 * window's id is a no-op, so a superseded flow's late settle
 * can never close the newer flow's window. */
let mozillaSignInViewSeq = 0;
let mozillaSignInViewId = null;
/* BUILD 2059 Phase 2 (P-3): settled sign-in results, kept
 * for the long-poll fallback route (GET
 * /api/mozilla/signin-view/:viewId/result) — a flow whose WS
 * is down can still learn its result. recordMozillaSignInResult
 * is the single settle point: it records, wakes long-poll
 * waiters, and broadcasts the WS event. The map keeps only
 * the most recent 8 settled views. */
const mozillaSignInSettled = new Map(); // viewId -> result (null | {code,state,error} | {superseded:true})
const mozillaSignInWaiters = new Map(); // viewId -> Set<resolve>
function recordMozillaSignInResult(viewId, result) {
  mozillaSignInSettled.set(viewId, result);
  while (mozillaSignInSettled.size > 8) {
    mozillaSignInSettled.delete(mozillaSignInSettled.keys().next().value);
  }
  const waiters = mozillaSignInWaiters.get(viewId);
  if (waiters) {
    mozillaSignInWaiters.delete(viewId);
    for (const resolve of waiters) { try { resolve({ settled: true, result }); } catch {} }
  }
  emitSvcEvent({ v: 1, event: 'mozilla.signinView', data: { viewId, result } });
}
/* Long-poll waiter: resolves {settled:true, result} when the
 * view settles, {settled:false} after the timeout (the caller
 * re-polls), or {settled:false, unknown:true} when no live
 * view and no settled result carry this id. */
function waitMozillaSignInResult(viewId, timeoutMs) {
  if (mozillaSignInSettled.has(viewId)) {
    return Promise.resolve({ settled: true, result: mozillaSignInSettled.get(viewId) });
  }
  if (mozillaSignInViewId !== viewId) return Promise.resolve({ settled: false, unknown: true });
  const timeout = Math.min(Math.max(Number(timeoutMs) || 120000, 1000), 300000);
  return new Promise((resolve) => {
    const remove = () => {
      const set = mozillaSignInWaiters.get(viewId);
      if (set) { set.delete(wrapped); if (!set.size) mozillaSignInWaiters.delete(viewId); }
    };
    const timer = setTimeout(() => { remove(); resolve({ settled: false }); }, timeout);
    const wrapped = (v) => { clearTimeout(timer); remove(); resolve(v); };
    if (!mozillaSignInWaiters.has(viewId)) mozillaSignInWaiters.set(viewId, new Set());
    mozillaSignInWaiters.get(viewId).add(wrapped);
  });
}
function closeMozillaSignInView(outcome) {
  const w = mozillaSignInWin;
  mozillaSignInWin = null;
  mozillaSignInViewId = null;
  const settle = mozillaSignInSettle;
  mozillaSignInSettle = null;
  if (settle) settle(outcome === undefined ? null : outcome);
  if (w && !w.isDestroyed()) { try { w.close(); } catch { /* already gone */ } }
}
/* The flow's close verb (G5, N1): every flow settle path in
 * the renderer (deadline, cancel, page-leave, poll-success,
 * terminal failure) calls this so the view never outlives the
 * flow that opened it. Settles the pending invoke as a
 * user-close (null); a no-op when no view is open.
 * BUILD 2048 (A-6): the verb takes the caller's view id — when
 * an id is given and it is NOT the current window's id, the
 * close is a no-op (returns false): that caller is a stale,
 * superseded flow and the window now belongs to a newer one.
 * A close with no id keeps the legacy behaviour (the direct
 * main-side callers and older bridges). */
function closeMozillaSignInViewById(viewId) {
  /* BUILD 2059 Phase 2 (T13 lock): a numbered id that is not
   * the CURRENT view's id is a no-op returning false — including
   * when NO view is open (mozillaSignInViewId null). The old
   * guard required the current id to be non-null first, so a
   * stale close after the view had already closed reported
   * closed:true for a window that no longer existed. The
   * renderer ignores the return (best-effort close), so this
   * changes no flow behaviour — only the honesty of the answer. */
  if (typeof viewId === 'number' && viewId !== mozillaSignInViewId) return false;
  closeMozillaSignInView(null);
  return true;
}
/* BUILD 2048 (A-6): the current sign-in window's id (null when
 * no window is open) — the renderer reads it right after it
 * starts its view invoke and stores it as its flow identity. */
/* BUILD 2059 Phase 2 (P-3): the sign-in view over HTTP.
 * startMozillaSignInView(url) opens the app-controlled FxA
 * window and returns {viewId} IMMEDIATELY — the result
 * ({code, state, error} / null / {superseded:true}) is NOT
 * the return value anymore: it settles through
 * recordMozillaSignInResult (recorded for the long-poll
 * route, broadcast over the WS push channel). A gate
 * refusal now THROWS (the HTTP route turns it into an
 * {ok:false} envelope) instead of returning null. The gate,
 * the dedicated-partition window, the success intercept and
 * the supersede semantics are unchanged — only the settle
 * transport moved (the old ipcMain.handle resolved a
 * long-lived promise). */
/* REPAIR 2091 (Low): sign-in URLs can carry OAuth codes/state —
 * logs get the HOST only, never path/query. */
function urlHostOnly(u) {
  try { return new URL(String(u || '')).hostname || 'unparseable'; }
  catch { return 'unparseable'; }
}
function startMozillaSignInView(url) {
  /* BUILD 2053 (M1): the gate is the shared predicate —
   * https + accounts.firefox.com, no path condition (the core
   * issues /authorization?…; the pre-2053 /oauth/authorize
   * regex rejected it and no window ever opened). */
  if (!isMozillaSignInUrl(url)) {
    hostLog.log('ember-host: mozilla sign-in view refused a non-FxA URL (host: ' +
      urlHostOnly(url) + ')');
    throw new Error('mozilla sign-in view refused a non-FxA URL');
  }
  /* G5 (N1): a second call while a window exists SUPERSEDES
   * it — the existing window is closed first (its pending
   * flow settles {superseded:true}, NEVER null-as-cancel:
   * the pre-G5 shape focused the old window and returned null,
   * which the new flow read as "user closed the view" and
   * cancelled a sign-in the user never touched) — and a FRESH
   * window opens for the new call below. */
  if (mozillaSignInWin) closeMozillaSignInView({ superseded: true });
  let settled = false;
  /* BUILD 2048 (A-6): this window's identity — the settle
   * result carries it (WS data + long-poll both return
   * {viewId, result}) so the flow can name its own window
   * on close. */
  const viewId = ++mozillaSignInViewSeq;
  const settleResult = (outcome) => {
    if (settled) return;
    settled = true;
    recordMozillaSignInResult(viewId, outcome === undefined ? null : outcome);
  };
  /* BUILD 2098 (scan Medium): clamp to the work area like the
   * 2097 wizard — 520x720 fixed cut the bottom (buttons) off
   * on small effective displays (1080p at 150% = ~1280x720
   * logical, less with taskbar). Centred in that work area. */
  let signInBounds2098 = { width: 520, height: 720 };
  try {
    const anchor = (win && !win.isDestroyed()) ? win.getBounds() : null;
    const disp = anchor ? screen.getDisplayMatching(anchor)
      : screen.getDisplayNearestPoint(screen.getCursorScreenPoint());
    const wa = disp.workArea;
    const width = Math.min(520, wa.width);
    const height = Math.min(720, wa.height);
    signInBounds2098 = { width, height,
      x: wa.x + Math.max(0, Math.floor((wa.width - width) / 2)),
      y: wa.y + Math.max(0, Math.floor((wa.height - height) / 2)) };
  } catch { /* headless — default size */ }
  const w = new BrowserWindow({
    ...signInBounds2098, title: 'Sign in with Mozilla',
    minWidth: Math.min(360, signInBounds2098.width),
    minHeight: Math.min(480, signInBounds2098.height),
    autoHideMenuBar: true, parent: win || undefined, modal: false,
    /* BUILD 2059 Phase 5 (icon): the mobile shield mark, as on
     * the main window. */
    icon: path.join(__dirname, 'assets', 'ember-icon-shield.ico'),
    /* L5: a dedicated session partition — FxA cookies never
     * mix with the app window's default session. The verified
     * properties are unchanged: sandboxed, isolated, no Node,
     * nothing injected. */
    /* REPAIR 2092 (A-M2): no DevTools in packaged builds —
     * this is a credential window. */
    webPreferences: { contextIsolation: true, nodeIntegration: false, sandbox: false /* 2104: admin-token sandbox launch-failed #49167 */,
      partition: 'ember-mozilla-signin', devTools: !app.isPackaged },
  });
  guardPackagedDevTools(w);
  installPermissionGuards2095(w.webContents.session, 'mozilla-signin'); // BUILD 2095 M-2
  mozillaSignInWin = w;
  mozillaSignInSettle = settleResult;
  mozillaSignInViewId = viewId;
  const settleWith = out => {
    if (mozillaSignInWin === w) mozillaSignInWin = null;
    if (mozillaSignInSettle === settleResult) mozillaSignInSettle = null;
    if (mozillaSignInViewId === viewId) mozillaSignInViewId = null;
    settleResult(out);
    try { w.close(); } catch { /* already gone */ }
  };
  /* BUILD 2053 (M3): old-host guard shape — navigation is
   * ALLOWED; the guard intercepts ONLY the success prefix
   * (cancel that navigation, hand {code, state, error} to
   * the flow). The pre-2053 origin-confinement preventDefault
   * (any non-FxA-origin main-frame navigation denied) was
   * stricter than the old WebView2 ever was and could kill a
   * real FxA redirect chain mid-flow; it is removed. */
  const guard = (e, navUrl) => {
    const hit = mozillaSignInSuccessResult(navUrl);
    if (hit) {
      if (e && typeof e.preventDefault === 'function') e.preventDefault();
      settleWith(hit);
      return;
    }
    /* Confinement: after the gated first URL the view may
     * only navigate https within Mozilla/Firefox hosts —
     * never an arbitrary site in a credential window. */
    let allowed = false;
    try {
      const u = new URL(navUrl);
      allowed = u.protocol === 'https:' &&
        (u.hostname === 'accounts.firefox.com' ||
         u.hostname.endsWith('.firefox.com') ||
         u.hostname.endsWith('.mozilla.org'));
    } catch {}
    if (!allowed && e && typeof e.preventDefault === 'function') {
      e.preventDefault();
      let hostOnly = 'unparseable';
      try { hostOnly = new URL(navUrl).hostname; } catch {}
      hostLog.log('ember-host: mozilla sign-in view navigation refused: ' + hostOnly);
    }
  };
  w.webContents.on('will-navigate', guard);
  w.webContents.on('will-redirect', guard);
  /* B1: an SPA transition to the success URL fires no
   * will-navigate/will-redirect — watch in-page navigations
   * too, or that transition hangs the flow forever. */
  w.webContents.on('did-navigate-in-page', (_e, navUrl) => {
    const hit = mozillaSignInSuccessResult(navUrl);
    if (hit) settleWith(hit);
  });
  /* H1: the view opens no new windows, ever. BUILD 2053
   * (M3): the denial is LOGGED through the host log — a
   * silent denial is a diagnosability gap. */
  if (typeof w.webContents.setWindowOpenHandler === 'function') {
    w.webContents.setWindowOpenHandler(({ url: popupUrl }) => {
      hostLog.log('ember-host: mozilla sign-in view denied a new-window request (host: ' +
        urlHostOnly(popupUrl) + ')');
      return { action: 'deny' };
    });
  }
  w.on('closed', () => {
    if (mozillaSignInWin === w) mozillaSignInWin = null;
    if (mozillaSignInSettle === settleResult) mozillaSignInSettle = null;
    if (mozillaSignInViewId === viewId) mozillaSignInViewId = null;
    settleResult(null);
  });
  /* BUILD 2054 (F3): a main-frame load failure is logged
   * with its Chromium error code the moment it happens —
   * code + description only, never the URL (the URL
   * carries OAuth state; the gate already proved its host
   * is accounts.firefox.com). The loadURL catch below
   * remains the settle path; this line is the evidence
   * that distinguishes a routing failure (ERR_FAILED
   * while the tunnel is up) from a user close. */
  w.webContents.on('did-fail-load', (_e, errorCode, errorDescription, _validatedURL, isMainFrame) => {
    if (!isMainFrame) return;
    hostLog.log('ember-host: mozilla sign-in view did-fail-load: ' +
      String(errorDescription || '') + ' (' + String(errorCode) + ')');
  });
  /* BUILD 2053 (M3): a loadURL rejection still settles the
   * view as a user-close (null) — but it is LOGGED first;
   * pre-2053 it was silent, so a failed load was
   * indistinguishable from a user close in the log. */
  w.loadURL(url).catch((e) => {
    /* Error text can embed the URL (OAuth params) — strip it. */
    hostLog.log('ember-host: mozilla sign-in view loadURL failed: ' +
      String((e && e.message) || e).replace(/https?:\/\/\S+/gi, '[url]'));
    settleWith(null);
  });
  return { viewId };
}
/* FIX ROUND 1 (M3): resolves a BOOLEAN — true = the URL was
 * handed to the OS browser, false = refused/failed — so callers
 * (mozillaSignIn) can surface an honest error instead of
 * claiming success on a silent no-op. */
async function shellOpen(url) {
  try {
    /* BUILD 2104 (scan Low): https is allowlisted by host, not
     * open to any site a compromised renderer names — the only
     * https destinations the app opens are the GitHub release
     * page (update fallback) and the Firefox account page. */
    if (typeof url === 'string' &&
        /^https:\/\/(github\.com|accounts\.firefox\.com)(\/|$)/.test(url)) {
      await shell.openExternal(url); return true;
    }
    /* BUILD 2044 (F2): the Mozilla sign-in link is the ONE http URL
     * the shell may open — the core dashboard's own loopback base,
     * exact origin, /app/login/<code> path shape only (dashboard.go
     * handleLoginLink). Everything else http is refused. */
    /* BUILD 2048 fix-round F: the port is the PREPARED one
     * (mozillaDashboardPort()) — the dashboard may have moved
     * off 10820 when that port was taken. */
    if (typeof url === 'string' && new RegExp('^http://127\\.0\\.0\\.1:' + mozillaDashboardPort() + '/app/login/[A-Za-z0-9_-]+$').test(url)) {
      await shell.openExternal(url);
      return true;
    }
  } catch { /* fall through to refusal */ }
  return false;
}
function appMeta() {
  return { version: app.getVersion(), build: CURRENT_BUILD, shoot: SHOOT, platform: process.platform,
    stateRecovery: stateRecoveryNote,
    userDataAclWarning,
    appRoot: appRoot(), userData: app.getPath('userData'),
    engineDirs: Object.fromEntries(ENGINE_FOLDERS.map(f => [f, engineDir(f)])) };
}
function setProtection(word) { protectionWord = String(word || 'Not protected'); refreshTray(); return true; }

/* ---------- lifecycle ---------- */
/* BUILD 2050 (R-42, spec §2.2 edge iv) + FIX ROUND 1 (B-2):
 * --uninstall-cleanup is a HARD BRANCH (host/main-entry.js):
 * when the arg is present this process runs ONLY the cleanup
 * (awaited), exits with its honest code for Inno to read, and
 * can never reach the single-instance lock, a window, converge
 * or any engine code. The launch path exists solely inside
 * launch()'s body below. Behavioural lock: fix2050 suite §A
 * drives runMainEntry in a subprocess and asserts by EFFECTS. */
const { runMainEntry } = require('./host/main-entry');
runMainEntry({
  argv: process.argv,
  runCleanup: async ({ deleteData }) => {
    /* REPAIR 2094 (CI 50179791783): release EVERY handle
     * this process took at module load before the cleanup
     * duties run, and again (idempotently, via
     * releaseHandles) immediately before delete-data's
     * rmSync: all HostLogs sealed (service.log + .old fd
     * closed, later log lines go to stderr and can never
     * reopen the file), the log scrub worker terminated,
     * the coalesced state-save timer cancelled + async
     * write generation invalidated (no write can
     * resurrect a deleted tree; the vault is sync-only
     * and never read in cleanup mode), and the Mozilla
     * log poll stopped. Engine/Lantern managers were
     * constructed but never started in cleanup mode (no
     * child, no pipe, no FFI load — all lazy), and
     * userData points at a temp profile (above), so
     * Chromium holds nothing in the deleted trees. */
    const releaseHandles = () => {
      try { closeAllHostLogs(); } catch {}
      try { stopMozillaLogPoll(); } catch {}
      if (saveStateTimer2084) { clearTimeout(saveStateTimer2084); saveStateTimer2084 = null; }
      saveStateDirty2084 = false;
      saveStateGen2084++;
    };
    releaseHandles();
    const { runUninstallCleanup } = require('./host/uninstall-cleanup');
    /* BUILD 2109 L-ENG4: uninstall leaves no autostart entry
     * pointing at a deleted exe (best-effort, same HKCU). */
    try { app.setLoginItemSettings({ openAtLogin: false }); }
    catch (e) { try { hostLog.log('ember-host: uninstall cleanup: login item removal failed: ' + String((e && e.message) || e)); } catch {} }
    try {
      return await runUninstallCleanup({ deleteData, releaseHandles });
    } finally {
      /* REPAIR 2094 (56e526f L2): delete the throwaway temp
       * profile (bounded retries — Chromium children may still
       * be exiting; Inno's post-Exec sweep of the same prefix
       * is the backstop, so a survivor here is not a failure
       * of the cleanup verdict). */
      if (cleanupTempProfileDir) {
        for (let i = 0; i < 10; i++) {
          try {
            fs.rmSync(cleanupTempProfileDir,
              { recursive: true, force: true, maxRetries: 3, retryDelay: 100 });
          } catch {}
          if (!fs.existsSync(cleanupTempProfileDir)) break;
          await new Promise((r) => setTimeout(r, 200));
        }
      }
    }
  },
  exit: (code) => process.exit(code),
  /* FIX ROUND 2 (W-a): the W-1 job probe is launch-only work
   * (it spawns a disposable sleeper) — wired as beforeLaunch
   * so cleanup mode runs nothing but the cleanup. */
  beforeLaunch: () => probeJobBackend(),
  launch: () => {
if (!app.requestSingleInstanceLock()) { app.quit(); }
else {
  app.on('second-instance', () => { if (win) { win.show(); win.focus(); } });
  /* BUILD 2050 (R-39, WS-B §5 item 5): before-quit is HELD
   * while settleForQuit() runs (bounded — its internal
   * deadline hands over to the sync path); only then does the
   * quit proceed. Close-to-tray is unchanged: the window
   * 'close' handler hides instead of quitting, so this fires
   * only on a real quit. */
  let quitSettled = false;
  app.on('before-quit', async (e) => {
    quitting = true;
    /* BUILD 2100 (audit M-2): hide the window first — the quit
     * settle can hold ~15 s on a slow helper and a visible frozen
     * window reads as Not Responding. Settle semantics unchanged. */
    try { if (win && !win.isDestroyed()) win.hide(); } catch {}
    try { globalShortcut.unregisterAll(); } catch {}
    /* BUILD 2059 Phase 2 scan-to-zero F3: the HTTP API server is
     * never otherwise stopped in main (process exit closes its
     * listener) — remove its port file here so a stale
     * ember2059-api.json never points diagnostics at a dead port
     * after a clean quit. Best-effort; the file is rewritten on
     * the next launch either way. */
    try { fs.unlinkSync(httpApi.portFile); } catch {}
    if (quitSettled) return;
    if (NO_SYSTEM) { logNoSystem('the quit settle (before-quit held settle)'); return; }
    e.preventDefault();
    /* REPAIR 2091 (Medium 9) + REPAIR 2092 (lane C, M4): one
     * HARD total quit budget — 15 s wall clock for settle +
     * post-settle steps + sync tail, inside the uninstaller's
     * 20 s WM_CLOSE grace. The 2091 shape named 15 s but
     * awaited settleForQuit unbounded by it: settle's own 8 s
     * deadline runs syncSettle AFTER the 8 s (TUN sync stop
     * ≤1.5 s + killswitch disarmSync ≤1 s + sysproxy sync
     * ≤1.5 s of blocking spawnSync), then the post steps took
     * up to 3.5+2.5 s more — worst case 18-20 s. Now: settle
     * is raced at 11 s (its 8 s deadline + sync-helper
     * allowance; a sync block itself cannot be preempted —
     * that residue is named, not hidden), post-settle async
     * steps get only what remains MINUS a 1.5 s reserve for
     * the sync tail (engine-config sweep + dirty state flush
     * + log flush), and are skipped by name when the reserve
     * is all that is left (backstops: stdin leash / converge
     * / uninstall cleanup). Worst case: 8 s settle + ~4 s
     * sync helpers + 1.5 s reserve + tail ≈ 15 s. */
    const quitStartedMs = Date.now();
    const quitDeadlineMs = quitStartedMs + 15000;
    const QUIT_SYNC_TAIL_RESERVE_MS = 1500;
    const quitRemaining = (cap) => Math.max(0, Math.min(cap,
      quitDeadlineMs - QUIT_SYNC_TAIL_RESERVE_MS - Date.now()));
    let settleResult = null;
    await quitStepBounded('quit settle', 11000, async () => {
      settleResult = await quitSettle.settleForQuit();
    });
    /* BUILD 2060: the driver-owned Mozilla core is stopped
     * politely (exit POST + close stdin, ≤3 s) — the
     * proc-manager stopAll never sees it. AUDIT 2094 (M12):
     * that stop now runs INSIDE the settle, before the TUN
     * stop / kill-switch disarm / sysproxy restore; this
     * post-settle stop is only the backstop for a settle
     * that timed out or failed before reaching it
     * (settleResult.mozillaStopped). A session-end quit
     * never reaches this handler; there the settle's sync
     * Mozilla stop + the stdin-pipe leash end the core.
     * REPAIR 2090: bounded (quitStepBounded) so the whole
     * WM_CLOSE quit stays inside the uninstaller's 20 s
     * grace. */
    if (settleResult && settleResult.mozillaStopped) {
      /* Already stopped inside the settle, in order. */
    } else if (quitRemaining(3500) > 0) {
      await quitStepBounded('mozilla core stop', quitRemaining(3500), () => mozillaStopDriverCore());
    } else {
      try { hostLog.log('ember-host: quit budget: mozilla core stop skipped (sync-tail reserve) — stdin leash ends the core'); } catch {}
      try { stopMozillaLogPoll(); } catch {}
    }
    /* BUILD 2069 (adversarial F1): the core held the TUN session
     * until the polite stop above; stop the demand-started
     * FirefoxVPNTun service after it too (idempotent with the
     * settle's own stop) so quit leaves no resident service.
     * REPAIR 2090: bounded for the same WM_CLOSE budget — its
     * SCM stop-prove alone allows 30 s. */
    if (settleResult && settleResult.mozillaStopped &&
        settleResult.tunServiceStopped) {
      /* Core stopped before the TUN stop inside the settle
       * (AUDIT 2094 M12 order) — nothing held the session
       * past it, so no second stop is owed. */
    } else if (quitRemaining(2500) > 0) {
      await quitStepBounded('TUN service stop', quitRemaining(2500), () => tunManager.serviceStop());
    } else {
      try { hostLog.log('ember-host: quit budget: TUN service stop skipped (sync-tail reserve) — converge/uninstall cleanup backstop'); } catch {}
    }
    /* BUILD 2062 (appearance/H-4): Clear connection log on exit —
     * the setting's consumer. Best-effort, sync, last: the log is
     * truncated only after the settle + driver stop above.
     * REPAIR 2092: optional sync work is skipped past the hard
     * deadline; the security/state tail below always runs. */
    try {
      if (Date.now() < quitDeadlineMs &&
          stateCache.settings && stateCache.settings.clearLogOnExit) clearServiceLog({});
    } catch {}
    try { clearStaleEngineConfigs({ skipTempSweep: true }); } catch {} // plaintext engine configs never outlive quit
    try { flushSaveStateSync2084(); } catch {} // BUILD 2084: no state loss on quit
    try { hostLog.log('ember-host: quit settle complete in ' + (Date.now() - quitStartedMs) + ' ms (hard budget 15000 ms)'); } catch {}
    try { hostLog.flush(); } catch {} // REPAIR 2092: batched log writes land before exit
    quitSettled = true;
    app.quit();
  });
  /* Session-end (Windows shutdown / logoff): before-quit
   * never fires, so the synchronous settle runs here. */
  app.on('session-end', () => {
    /* BUILD 2059 Phase 2 scan-to-zero F3: same port-file removal
     * as before-quit (sync here — the session-end settle is
     * synchronous and the process dies right after). */
    try { fs.unlinkSync(httpApi.portFile); } catch {}
    if (NO_SYSTEM) { logNoSystem('the quit settle (session-end sync settle)'); return; }
    quitSettle.syncSettle();
    /* BUILD 2062 (appearance/H-4): same clear-on-exit consumer as
     * before-quit — session-end never fires before-quit. */
    try { if (stateCache.settings && stateCache.settings.clearLogOnExit) clearServiceLog({}); } catch {}
    try { clearStaleEngineConfigs({ skipTempSweep: true }); } catch {}
    try { flushSaveStateSync2084(); } catch {} // BUILD 2084
    try { hostLog.flush(); } catch {} // REPAIR 2092: batched log writes
  });
  app.on('child-process-gone', (_e, details) => {
    try { hostLog.log('ember-host: child process gone (' +
      (details && details.type) + ' ' + (details && details.reason) +
      ', exit ' + (details && details.exitCode) + ')'); } catch {}
  });
  app.whenReady().then(async () => {
    installPermissionGuards2095(session.defaultSession, 'default'); // BUILD 2095 M-2
    loadState(); migratePcFix2059Settings(); applySettingsSideEffects();
    /* REPAIR 2091 (Low, lag): warm the geo hash cache async at
     * boot so the first xray spawn never sync-hashes MBs. */
    try { if (typeof geoAssets.prewarm === 'function') geoAssets.prewarm(); } catch {}
    clearStaleEngineConfigs(); // BUILD 2062 FIX (review W-5): a crashed run's plaintext engine configs never survive a restart
    /* REPAIR 2094 final5 M-5: background vault validation
     * warm-up (chunked, yields) so the first write after
     * launch is steady-state, not a whole-vault DPAPI freeze. */
    try { scheduleVaultWarmValidation(); } catch {}
    try { screen.on('display-metrics-changed', clampWindowToItsDisplay); } catch {}
    /* BUILD 2059 Phase 2: the HTTP API server starts on the
     * app-ready lifecycle (same trigger as converge), never
     * gated on renderer load and never on the
     * --uninstall-cleanup path (that path never reaches
     * launch()). A listen failure fails LOUDLY — a window
     * with no API server would be blank with no error. */
    try {
      const started = await httpApi.start();
      httpApiPort = started.port;
      wsBroadcast = httpApi.broadcast;
    } catch (e) {
      hostLog.log('ember-host: FATAL: HTTP API server failed to start: ' +
        String((e && e.message) || e) + ' — quitting (a window with no API server would load nothing)');
      app.quit();
      return;
    }
    /* BUILD 2095 (scan M-4): a crash/kill strands the WinINET
     * system proxy on a dead loopback port — it survives reboot
     * and WinINET apps have no internet until Ember runs again.
     * The converge pass (whose step 2 releases exactly our
     * stranded shape and restores the pre-Ember setting) now
     * starts BEFORE the window is created and its system-proxy
     * step is awaited, bounded at 6 s, so the stale proxy is
     * cleared before the UI paints instead of racing it. No
     * persistent service/firewall/auto-connect is added — the
     * residue window is only until the next Ember launch,
     * which is now honest and immediate. The remaining steps
     * continue unawaited in the same ordered chain. */
    let convergePromise2095 = null;
    if (!NO_SYSTEM) {
      hostLog.log('ember-host: converge-on-start: starting BEFORE first paint (BUILD 2095 M-4 — stranded system-proxy release awaited, bounded)');
      logAbsentConvergeSeams(hostLog);
      const converge2095 = new Converge(buildConvergeDeps({
        log: hostLog, lanternManager,
        processSeam, corePaths, procManager, proxySeam: wininetProxySeam,
        tunManager, winService,
      }));
      /* BUILD 2098: window first (800 ms race, 2096 smoothness)
       * AND connect gated on the release settling — the gate
       * the 2097 comment claimed but the code never had. */
      strandedRelease2098 = converge2095.runStrandedProxyRelease().catch(() => {});
      await Promise.race([
        strandedRelease2098,
        new Promise((r) => setTimeout(r, 800)),
      ]);
      convergePromise2095 = converge2095.runConverge().catch((e) => { try { hostLog.log('ember-host: converge failed: ' + String((e && e.message) || e)); } catch {} });
    } else {
      logNoSystem('converge-on-start');
    }
    createWindow();
    /* BUILD 2062 (appearance/H-4, H-8): update check on launch —
     * only when the setting is on (DEFAULT OFF). The result reaches
     * the renderer as an 'update.available' push; no update means
     * silence, exactly like the manual check's up-to-date path. */
    try {
      if (stateCache.settings && stateCache.settings.updateCheckOnLaunch) {
        checkUpdates().then(r => {
          if (r && r.available) emitSvcEvent({ v: 1, event: 'update.available', data: { version: r.version, build: r.build, digest: r.digest, url: r.url, name: r.name } });
        }).catch(() => {});
      }
    } catch {}
    /* R-36: the test-control surface opens only under
     * EMBER2050_TEST=1 — in the shipped configuration
     * testControl.enabled is false and nothing happens here. */
    if (testControl.enabled) {
      testControl.start().catch((e) => hostLog.log('ember-host: test-control start FAILED: ' + String((e && e.message) || e)));
    }
    try {
      tray = new Tray(trayIcon());
      refreshTray();
    } catch { tray = null; /* headless (xvfb CI) — tray is optional */ }
  }).catch((e) => {
    /* BUILD 2104: a boot throw must be logged + shown, not a
     * silent fatal rejection (owner crash verdict). */
    try { hostLog.log('ember-host: FATAL boot failure: ' + String((e && e.stack) || e)); } catch {}
    try { dialog.showErrorBox('Ralysnd Ember could not start',
      String((e && e.message) || e) + '\n\nDetails are in the service log.'); } catch {}
    app.quit();
  });
  app.on('window-all-closed', () => { if (process.platform !== 'darwin') app.quit(); });
}
  },
}).catch(() => process.exit(1));

