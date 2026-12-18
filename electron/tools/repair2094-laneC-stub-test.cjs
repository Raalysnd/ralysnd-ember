'use strict';
/* REPAIR 2094 lane C — delete-data ACL recovery lock
 * (CI 50154564430: rmSync ENOTEMPTY on ProgramData tree,
 * EPERM on user-data). Real error shapes from that run. */
const path = require('path');
const hostDir = path.join(__dirname, '..', 'host');
let fails = 0, count = 0;
const ok = (cond, name, extra) => {
  count++;
  console.log((cond ? 'ok   ' : 'FAIL ') + name + (cond ? '' : (extra ? ' :: ' + extra : '')));
  if (!cond) fails++;
};
async function main() {
  const UC = require(path.join(hostDir, 'uninstall-cleanup'));
  const calls = [];
  let rmAttempts = 0;
  const fsx = {
    statSync() { const e = new Error('ENOENT'); e.code = 'ENOENT'; throw e; },
    rmSync(dir) {
      rmAttempts++;
      if (String(dir).includes('user-data')) return;
      if (rmAttempts === 1) {
        const e = new Error("ENOTEMPTY, Directory not empty: '" + dir + "'");
        e.code = 'ENOTEMPTY'; throw e;
      }
    },
    readdirSync() { return ['service.log']; },
    writeFileSync() {},
  };
  const run = async (file, args) => {
    calls.push([file, args]);
    if (String(file).endsWith('sc.exe')) {
      if (args[0] === 'query' && args.length > 1 && String(args[1]).startsWith('state=')) {
        return { code: 0, stdout: 'SERVICE_NAME: SomeOtherService\r\n', stderr: '' };
      }
      return { code: 1060, stdout: '', stderr: '' };
    }
    return { code: 0, stdout: '', stderr: '' };
  };
  const c = UC.createCleanup({
    run, fsx, log: { log: () => {}, close: () => { calls.push(['logger-close', []]); } }, programData: 'C:\\ProgramData',
    installRoot: 'C:\\Temp\\ember2092-custom-app',
    scExe: 'C:\\Windows\\System32\\sc.exe',
    forceWin32DeleteRecovery: true, pollMs: 1,
  });
  const r = await c.runCleanup({ deleteData: true });
  ok(r.ok === true, 'delete-data recovers from ENOTEMPTY via ownership reset', JSON.stringify(r.failures));
  ok(calls.some(([f, a]) => f.endsWith('takeown.exe') && a[1].includes('ProgramData')),
    'takeown runs on the data tree only');
  ok(calls.some(([f, a]) => f.endsWith('icacls.exe') && a.includes('/T')),
    'icacls re-grants the tree recursively');
  ok(calls.some(([f]) => f === 'logger-close'), 'logger closed before data deletion (service.log handle released)');

  /* REPAIR 2094 (CI 50179791783): full handle audit —
   * owned-process ownership/exclusion shape. */
  const owned = UC.selectOwnedProcesses([
    { pid: 10, ppid: 1, exe: 'C:\\Temp\\ember2092-custom-app\\Ralysnd Ember.exe' }, // self
    { pid: 11, ppid: 1, exe: 'C:\\Temp\\ember2092-custom-app\\unins000.exe' }, // parent/uninstaller
    { pid: 12, ppid: 10, exe: 'C:\\Temp\\ember2092-custom-app\\Ralysnd Ember.exe' }, // own Chromium child
    { pid: 13, ppid: 1, exe: 'C:\\Temp\\ember2092-custom-app\\TunService\\firefox-vpn-tun.exe' },
    { pid: 14, ppid: 1, exe: 'C:\\Temp\\ember2092-custom-app\\core\\firefox-vpn-tun.exe' },
    { pid: 15, ppid: 1, exe: 'C:\\Elsewhere\\Ralysnd Ember.exe' }, // foreign same-name
    { pid: 16, ppid: 1, exe: 'C:\\Temp\\ember2092-custom-app\\xray\\xray.exe' }, // orphan engine
    { pid: 17, ppid: 1, exe: 'C:\\Temp\\ember2092-custom-app\\lantern\\lanternd.exe' },
    { pid: 18, ppid: 1, exe: 'C:\\ProgramData\\Ralysnd Ember\\helper.exe' },
    { pid: 19, ppid: 1, exe: 'C:\\ProgramData\\Lantern\\lanternd.exe' }, // shared Lantern: foreign
    { pid: 20, ppid: 1, exe: null },
  ], {
    installRoot: 'C:\\Temp\\ember2092-custom-app',
    programDataEmber: 'C:\\ProgramData\\Ralysnd Ember',
    selfPid: 10, parentPid: 11,
  });
  ok(JSON.stringify(owned.map((p) => p.pid)) === '[16,17,18]',
    'owned sweep: only Ember-owned engines (self/parent/child/unins/TUN/foreign/shared-Lantern survive)',
    JSON.stringify(owned));

  /* Release order before rm: releaseHandles -> cwd ->
   * owned sweep kill -> rm; foreign process untouched. */
  {
    const order = [];
    let alive = [
      { pid: 16, ppid: 1, exe: 'C:\\Temp\\ember2092-custom-app\\xray\\xray.exe' },
      { pid: 15, ppid: 1, exe: 'C:\\Elsewhere\\Ralysnd Ember.exe' },
    ];
    const fsx2 = {
      statSync() { const e = new Error('ENOENT'); e.code = 'ENOENT'; throw e; },
      rmSync(dir) { order.push('rm:' + dir); },
      readdirSync() { return []; },
      writeFileSync() {},
      unlinkSync() {},
    };
    const c2 = UC.createCleanup({
      run, fsx: fsx2,
      log: { log: () => {}, close: () => order.push('logger-close') },
      programData: 'C:\\ProgramData',
      installRoot: 'C:\\Temp\\ember2092-custom-app',
      scExe: 'C:\\Windows\\System32\\sc.exe',
      forceWin32DeleteRecovery: true, pollMs: 1, sweepPollMs: 1, sweepTimeoutMs: 100,
      selfPid: 10, parentPid: 11,
      releaseHandles: async () => { order.push('releaseHandles'); },
      cwd: () => 'C:\\Temp\\ember2092-custom-app\\user-data\\Network',
      chdir: (d) => order.push('chdir:' + d),
      safeCwd: 'C:\\Windows\\Temp',
      listProcesses: async () => alive.slice(),
      killProcess: async (pid) => { order.push('kill:' + pid); alive = alive.filter((p) => p.pid !== pid); },
    });
    const r2 = await c2.runCleanup({ deleteData: true });
    const iRel = order.indexOf('releaseHandles');
    const iChdir = order.findIndex((s) => s.startsWith('chdir:'));
    const iKill = order.indexOf('kill:16');
    const iRm = order.findIndex((s) => s.startsWith('rm:'));
    ok(r2.ok === true, 'release-order run completes', JSON.stringify(r2.failures));
    ok(iRel >= 0 && iChdir > iRel && iKill > iChdir && iRm > iKill,
      'handles released, cwd released, owned engine stopped — all before rm', order.join(' | '));
    ok(!order.includes('kill:15'), 'foreign same-named process never killed');
    ok(order[iChdir] === 'chdir:C:\\Windows\\Temp', 'cwd inside user-data released to the safe dir');
  }

  /* Survivor naming is recursive: the locked file is
   * named, not just the top-level folder. */
  {
    const ud = path.join('C:\\Temp\\ember2092-custom-app', 'user-data');
    const tree = {
      [ud]: ['Network', 'lockfile'],
      [ud + '\\Network']: ['Cookies'],
      [ud + '\\Network\\Cookies']: null,
      [ud + '\\lockfile']: null,
    };
    const fsx3 = {
      statSync() { const e = new Error('ENOENT'); e.code = 'ENOENT'; throw e; },
      rmSync(dir) {
        if (String(dir).includes('ProgramData')) return;
        const e = new Error("EPERM, Operation not permitted: '" + dir + "'");
        e.code = 'EPERM'; throw e;
      },
      readdirSync(dir) {
        const v = tree[String(dir)];
        if (!v) { const e = new Error('ENOTDIR'); e.code = 'ENOTDIR'; throw e; }
        return v;
      },
      writeFileSync() {},
      unlinkSync() {},
    };
    const c3 = UC.createCleanup({
      run, fsx: fsx3, log: { log: () => {}, close: () => {} },
      programData: 'C:\\ProgramData',
      installRoot: 'C:\\Temp\\ember2092-custom-app',
      scExe: 'C:\\Windows\\System32\\sc.exe',
      forceWin32DeleteRecovery: true, pollMs: 1, deleteRetryMs: 1,
      cwd: () => 'C:\\Windows\\Temp', chdir: () => {},
      listProcesses: async () => [], killProcess: async () => {},
    });
    const r3 = await c3.runCleanup({ deleteData: true });
    ok(r3.ok === false && r3.failures.some((f) =>
      f.includes('Network\\Cookies') && f.includes('lockfile')),
      'final EPERM names the surviving files recursively', JSON.stringify(r3.failures));
  }

  /* HostLog close seals: a log line after close goes to
   * stderr and never reopens service.log/.old;
   * closeAllHostLogs closes every live instance. */
  {
    const fs = require('fs');
    const os = require('os');
    const { HostLog, RotatingLogWriter, closeAllHostLogs } =
      require(path.join(hostDir, 'host-log'));
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2094-log-'));
    const file = path.join(tmp, 'service.log');
    const errLines = [];
    const hl = new HostLog({ filePath: file, stderr: { write: (s) => errLines.push(s) } });
    hl.log('before close');
    hl.close();
    fs.unlinkSync(file);
    hl.log('after close must not reopen');
    ok(!fs.existsSync(file), 'sealed HostLog: log after close does not reopen service.log');
    ok(errLines.join('').includes('after close'), 'sealed HostLog: post-close lines still reach stderr');
    const wFile = path.join(tmp, 'writer.log');
    const w = new RotatingLogWriter(wFile, 1024 * 1024);
    w.write('x\n'); w.close();
    fs.unlinkSync(wFile);
    w.write('y\n');
    ok(!fs.existsSync(wFile), 'sealed RotatingLogWriter: write after close does not reopen');
    const f1 = path.join(tmp, 'a.log');
    const f2 = path.join(tmp, 'b.log');
    const h1 = new HostLog({ filePath: f1, stderr: { write: () => {} } });
    const h2 = new HostLog({ filePath: f2, stderr: { write: () => {} } });
    closeAllHostLogs();
    fs.unlinkSync(f1); fs.unlinkSync(f2);
    h1.log('post closeAll'); h2.log('post closeAll');
    ok(!fs.existsSync(f1) && !fs.existsSync(f2),
      'closeAllHostLogs seals every live HostLog instance');
    fs.rmSync(tmp, { recursive: true, force: true });
  }

  /* Wiring pins: cleanup mode temp profile + handle
   * release in main.js; Inno Exec WorkingDir {tmp}. */
  {
    const fs = require('fs');
    const mainSrc = fs.readFileSync(path.join(__dirname, '..', 'main.js'), 'utf8');
    ok(mainSrc.includes("fs.mkdtempSync(path.join(os.tmpdir(),") &&
       mainSrc.includes("'ralysnd-ember-uninstall-cleanup-'))"),
      'main.js: cleanup mode userData is a temp profile, never user-data');
    ok(mainSrc.includes('closeAllHostLogs()') &&
       mainSrc.includes('runUninstallCleanup({ deleteData, releaseHandles })'),
      'main.js: runCleanup releases handles and wires releaseHandles into the cleanup');
    const iss = fs.readFileSync(path.join(__dirname, '..', '..',
      'app', 'windows', 'installer', 'firefox-vpn.iss'), 'utf8');
    ok(iss.includes("Exec(FileName, Params, ExpandConstant('{tmp}')"),
      'Inno: cleanup Exec WorkingDir is {tmp}, not the inherited cwd');
  }

  /* REPAIR 2094 (rescan 56e526f L2+L3): temp profile
   * leaves-behind + delete-data evidence logger + timeout
   * report. */
  {
    const fs = require('fs');
    const os = require('os');
    // L3: defaultLog(deleteData) writes an evidence file
    // (not stderr-only), truncated per run, and close() does
    // not silence it (post-close delete verdicts still land).
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2094-evidence-'));
    const evidence = path.join(dir, UC.EVIDENCE_LOG_NAME);
    fs.writeFileSync(evidence, 'stale line from an earlier run\n');
    const logger = UC.defaultLog(true, evidence);
    logger.log('starting (deleteData=true)');
    logger.log('running data-folder deletion …');
    logger.close();
    logger.log('deleted data folder C:\\ProgramData\\Ralysnd Ember');
    const text = fs.readFileSync(evidence, 'utf8');
    ok(!text.includes('stale line') &&
       text.includes('running data-folder deletion') &&
       text.includes('deleted data folder'),
      'L3 delete-data evidence log: truncated, duty lines land, close does not silence',
      text);
    // L3 integration: runUninstallCleanup(deleteData) with no
    // injected logger leaves the evidence log in installRoot
    // and deletes both data trees.
    const installRoot = path.join(dir, 'app');
    const programData = path.join(dir, 'pd');
    fs.mkdirSync(path.join(installRoot, 'user-data'), { recursive: true });
    fs.writeFileSync(path.join(installRoot, 'user-data', 'ember-state.json'), '{}');
    fs.mkdirSync(path.join(programData, 'Ralysnd Ember'), { recursive: true });
    fs.writeFileSync(path.join(programData, 'Ralysnd Ember', 'service.log'), 'x');
    const r = await UC.runUninstallCleanup({
      deleteData: true, installRoot, programData,
      run: async (file, args) => (args[0] === 'query' && args.length > 1
        ? { code: 0, stdout: '', stderr: '' }
        : { code: 1060, stdout: '', stderr: '' }),
      scExe: 'sc.exe', pollMs: 1,
    });
    const evText = fs.readFileSync(path.join(installRoot, UC.EVIDENCE_LOG_NAME), 'utf8');
    ok(r.ok === true &&
       !fs.existsSync(path.join(installRoot, 'user-data')) &&
       !fs.existsSync(path.join(programData, 'Ralysnd Ember')) &&
       evText.includes('running data-folder deletion') &&
       evText.includes('complete'),
      'L3 delete-data run: trees deleted, evidence log in installRoot names the duties',
      JSON.stringify(r.failures) + ' | ' + evText);
    // L3 timeout: a hung duty writes the failure report and
    // returns its path (was reportPath=null, no report).
    const hungRoot = path.join(dir, 'hung-app');
    fs.mkdirSync(hungRoot, { recursive: true });
    const c = UC.createCleanup({
      run: () => new Promise(() => {}),
      log: () => {}, scExe: 'sc.exe', installRoot: hungRoot,
      programData, cleanupDeadlineMs: 50, pollMs: 1,
    });
    const rt = await c.runCleanup({ deleteData: true });
    const report = path.join(hungRoot, UC.FAILURE_REPORT_NAME);
    ok(rt.ok === false && rt.timedOut === true &&
       rt.reportPath === report &&
       fs.existsSync(report) &&
       fs.readFileSync(report, 'utf8').includes('timed out'),
      'L3 timeout writes the failure report and returns reportPath',
      JSON.stringify(rt));
    fs.rmSync(dir, { recursive: true, force: true });
  }

  /* L2 wiring pins: main deletes the temp profile after the
   * duties; Inno sweeps the prefix after Exec (success or
   * failure) and deletes stale evidence before Exec. */
  {
    const fs = require('fs');
    const mainSrc = fs.readFileSync(path.join(__dirname, '..', 'main.js'), 'utf8');
    ok(mainSrc.includes('cleanupTempProfileDir') &&
       mainSrc.includes('fs.rmSync(cleanupTempProfileDir'),
      'L2 main.js: temp profile deleted after cleanup duties');
    const iss = fs.readFileSync(path.join(__dirname, '..', '..',
      'app', 'windows', 'installer', 'firefox-vpn.iss'), 'utf8');
    ok(iss.includes('procedure SweepCleanupTempProfiles;') &&
       iss.includes("'ralysnd-ember-uninstall-cleanup-*'") &&
       iss.includes('SweepCleanupTempProfiles;'),
      'L2 Inno: temp-profile prefix swept after cleanup Exec');
    ok(iss.includes("DeleteFile(ExpandConstant('{app}\\uninstall-cleanup.log'));"),
      'L3 Inno: stale evidence log deleted before cleanup Exec');
    ok(iss.includes('[UninstallDelete]') &&
       iss.includes('Name: "{app}\\uninstall-cleanup.log"'),
      'L3 Inno: evidence log deleted with a successful uninstall (no leaves-behind)');
  }

  /* L2 (rescan 63e08d4): the elevated Inno sweep must not
   * DelTree an arbitrary same-named %TEMP% folder. Pins:
   * main.js writes the ownership marker only into a dir it
   * exclusively created; Inno requires marker proof (magic
   * + pid + created + exact profile name), refuses reparse
   * points at the root and anywhere inside, keeps a folder
   * whose marker pid is alive, age-gates pre-existing
   * folders (snapshot before Exec), and re-proves
   * immediately before DelTree. */
  {
    const fs = require('fs');
    const mainSrc = fs.readFileSync(path.join(__dirname, '..', 'main.js'), 'utf8');
    ok(mainSrc.includes("'ember-cleanup-profile.marker'") &&
       mainSrc.includes("'Ralysnd Ember uninstall cleanup profile\\n'") &&
       mainSrc.includes("'pid=' + process.pid") &&
       mainSrc.includes("'created=' + stamp") &&
       mainSrc.includes("'profile=' + path.basename(dir)") &&
       mainSrc.includes("{ flag: 'wx' }"),
      'L2 main.js: cleanup profile carries ownership marker (magic+pid+created+profile, exclusive create)');
    ok(mainSrc.includes('writeCleanupProfileMarker(cleanupTempProfileDir)') &&
       mainSrc.includes('fs.mkdirSync(cleanupTempProfileDir); createdByUs = true') &&
       mainSrc.includes('if (createdByUs) writeCleanupProfileMarker(cleanupTempProfileDir)'),
      'L2 main.js: marker only in a self-created dir (mkdtemp / exclusive mkdir), never a pre-existing folder');
    const iss = fs.readFileSync(path.join(__dirname, '..', '..',
      'app', 'windows', 'installer', 'firefox-vpn.iss'), 'utf8');
    ok(iss.includes('function CleanupProfileMarkerProof(') &&
       iss.includes("'ember-cleanup-profile.marker'") &&
       iss.includes("Lines[0] <> 'Ralysnd Ember uninstall cleanup profile'") &&
       iss.includes("Copy(Lines[I], 9, MaxInt) <> Name"),
      'L2 Inno: sweep requires the ownership marker naming this exact folder');
    ok(iss.includes('(Attributes and $400) <> 0') &&
       iss.includes('function CleanupProfileTreeHasReparse(') &&
       iss.includes('(FindRec.Attributes and $400) <> 0'),
      'L2 Inno: reparse point/junction refused at the root and anywhere inside the tree');
    ok(iss.includes('function CleanupProfileProcessAlive(') &&
       iss.includes("external 'OpenProcess@kernel32.dll stdcall'") &&
       iss.includes('CleanupProfileProcessAlive(Pid) and (AgeSec < 86400)'),
      'L2 Inno: live marker pid (concurrent cleanup) keeps the folder');
    ok(iss.includes('procedure SnapshotCleanupTempProfiles;') &&
       iss.includes('CleanupTempProfilesBefore') &&
       iss.includes('(not IsNew) and (AgeSec < 3600)'),
      'L2 Inno: pre-existing folders are age-gated (3600s), snapshot distinguishes this run\'s own');
    const snapAt = iss.indexOf('SnapshotCleanupTempProfiles;', iss.indexOf('procedure RunUninstallCleanup;'));
    const execAt = iss.indexOf("RunServiceUninstall(ExpandConstant('{app}\\{#AppExe}')", iss.indexOf('procedure RunUninstallCleanup;'));
    const sweepAt = iss.indexOf('SweepCleanupTempProfiles;', iss.indexOf('procedure RunUninstallCleanup;'));
    ok(snapAt > 0 && execAt > snapAt && sweepAt > execAt,
      'L2 Inno: snapshot before cleanup Exec, sweep after it (finally)');
    const sweepBody = iss.slice(iss.indexOf('procedure SweepCleanupTempProfiles;'),
      iss.indexOf('procedure RunUninstallCleanup;'));
    ok(sweepBody.includes('CleanupProfileSweepEligible(Dir, FindRec.Name,') &&
       sweepBody.includes('NOT swept on re-check') &&
       sweepBody.indexOf('CleanupProfileSweepEligible(Dir, Stale[I],') >= 0 &&
       sweepBody.indexOf('CleanupProfileSweepEligible(Dir, Stale[I],') <
         sweepBody.indexOf('DelTree(Dir, True, True, True)'),
      'L2 Inno: eligibility re-proved immediately before the elevated DelTree');
    ok(!/DelTree\(Stale\[I\]/.test(iss),
      'L2 Inno: no unguarded DelTree of a name-matched stale folder remains');
  }
  console.log(count + ' checks, ' + fails + ' fails');
  process.exit(fails ? 1 : 0);
}
main().catch((e) => { console.error(e); process.exit(1); });
