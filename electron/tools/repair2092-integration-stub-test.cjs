'use strict';
/* REPAIR 2092 integration lane regression locks — the
 * residuals lanes A-D left open:
 *   (1) B-L5 job-object assignment failure fail-closed
 *       (proc-manager kills + refuses; no unguaranteed
 *       lanternd for converge to miss) + its residual:
 *       v2ray-manager throwaway ping/validate cores
 *       (assignToJob discarded the returned Error);
 *   (2) C low8 Go per-packet lookup cache + tray/tunSync
 *       steady-state work (behavioural locks are the Go
 *       tests; source pins here);
 *   (3) C-M3 main-side store save (compact + rename
 *       rotation, no read-back parse / .bak copy);
 *   (4) C low1 Mozilla status poll hidden pause;
 *   (5) version stamps 2094.
 * Behavioural where a stub can reach; source pins for
 * main.js/Go shapes that need a window or the core. */
const fs = require('fs');
const path = require('path');
const { EventEmitter } = require('events');

let pass = 0, fail = 0;
function check(name, cond, extra) {
  if (cond) { pass++; console.log('  ok   ' + name); }
  else { fail++; console.log('  FAIL ' + name + (extra ? ' :: ' + extra : '')); }
}
const electronDir = path.join(__dirname, '..');
const rootDir = path.join(electronDir, '..');
const read = (p) => fs.readFileSync(path.join(electronDir, p), 'utf8').replace(/\r\n/g, '\n');
const readRoot = (p) => fs.readFileSync(path.join(rootDir, p), 'utf8').replace(/\r\n/g, '\n');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function main() {
  /* ---- (1) B-L5 fail-closed ---- */
  const { ProcManager } = require('../host/proc-manager');
  function fakeChild(pid) {
    const child = new EventEmitter();
    child.pid = pid;
    child.kills = [];
    const stream = () => {
      const s = new EventEmitter();
      s.destroy = () => {};
      s.end = () => {};
      s.write = () => {};
      return s;
    };
    child.stdin = stream();
    child.stdout = stream();
    child.stderr = stream();
    child.kill = (sig) => {
      child.kills.push(sig || 'SIGTERM');
      setImmediate(() => child.emit('close', null, sig || 'SIGTERM'));
      return true;
    };
    return child;
  }
  const corePaths = {
    keys: () => ['xray', 'lanternd'],
    path: (k) => '/fake/' + k + '.exe',
    keyForExePath: () => null,
    exeName: (k) => k + '.exe',
  };
  {
    const logged = [];
    const children = [];
    let assignFails = true;
    const pm = new ProcManager({
      corePaths,
      log: { log: (l) => logged.push(l) },
      emit: () => {},
      job: {
        wrapSpawn: (exe, args) => ({ exe, args }),
        assign: () => (assignFails ? new Error('nested job restrictions') : null),
      },
      spawnImpl: () => { const c = fakeChild(4100 + children.length); children.push(c); return c; },
    });
    let err = '';
    try {
      await pm.start({ name: 'xray', exe: 'xray', args: ['run', '-config', 'stdin:'], stdin: true });
    } catch (e) { err = String(e.message || e); }
    check('B-L5 assign failure refuses the start', /job assignment failed/.test(err), err);
    check('B-L5 unassigned child is killed (SIGKILL), not left running',
      children.length === 1 && children[0].kills.includes('SIGKILL'),
      JSON.stringify(children[0] && children[0].kills));
    check('B-L5 refused proc is not recorded running',
      pm.state('xray').running === false);
    check('B-L5 failure logged as fail-closed',
      logged.some((l) => /job assignment for xray .* FAILED/.test(l) && /fail-closed/.test(l)),
      logged.join(' | '));
    /* lanternd: the converge-excluded daemon must never run
     * unguaranteed either. */
    err = '';
    try {
      await pm.start({
        name: 'lanternd', exe: 'lanternd', stdin: true,
        args: ['run', '--data-path', '/fake/Lantern', '--log-path', '/fake/Lantern/logs'],
        env: { _LANTERND_CHILD: '1' },
      });
    } catch (e) { err = String(e.message || e); }
    check('B-L5 lanternd assign failure refuses + kills (no orphan for converge to miss)',
      /job assignment failed/.test(err) && children.length === 2 &&
      children[1].kills.includes('SIGKILL') && pm.state('lanternd').running === false,
      err);
    /* Assign success path unchanged. */
    assignFails = false;
    const st = await pm.start({ name: 'xray', exe: 'xray', args: ['run', '-config', 'stdin:'], stdin: true });
    check('B-L5 assign success still starts normally', st.running === true && st.pid > 0);
    await pm.stop('xray');
    check('B-L5 started proc stops normally', pm.state('xray').running === false);
  }

  /* ---- (1b) B-L5 residual: v2ray throwaway cores ---- */
  {
    const { createV2rayManager } = require('../host/v2ray-manager');
    /* mode: 'return' = assign returns an Error (the real
     * job-object shape), 'throw' = assign throws,
     * 'ok' = assign succeeds. */
    function throwawayMgr(mode, children, unlinked) {
      return createV2rayManager({
        corePaths: { path: (k) => '/fake/' + k + '.exe' },
        job: {
          assign: () => {
            if (mode === 'return') return new Error('nested job restrictions');
            if (mode === 'throw') throw new Error('koffi exploded');
            return null;
          },
        },
        spawnImpl: () => {
          const child = new EventEmitter();
          child.pid = 5200 + children.length;
          child.exitCode = null;
          child.signalCode = null;
          child.kills = [];
          child.stdinWrites = 0;
          const stream = () => {
            const s = new EventEmitter();
            s.destroy = () => {};
            s.end = () => {};
            s.write = () => { child.stdinWrites++; };
            return s;
          };
          child.stdin = stream();
          child.stdout = stream();
          child.stderr = stream();
          child.kill = (sig) => {
            child.kills.push(sig || 'SIGTERM');
            child.signalCode = sig || 'SIGTERM';
            setImmediate(() => { child.emit('exit', null, child.signalCode); child.emit('close', null, child.signalCode); });
            return true;
          };
          children.push(child);
          if (mode === 'ok') {
            setImmediate(() => { child.exitCode = 0; child.emit('exit', 0, null); child.emit('close', 0, null); });
          }
          return child;
        },
        /* assertPortFree: localhost connect refuses at once. */
        netImpl: {
          connect: () => {
            const s = new EventEmitter();
            s.destroy = () => {};
            s.setTimeout = () => {};
            setImmediate(() => s.emit('error', new Error('ECONNREFUSED')));
            return s;
          },
        },
        fsImpl: {
          writeFileSync: () => {},
          unlinkSync: (p) => { unlinked.push(p); },
          readdirSync: () => [],
        },
        osImpl: { tmpdir: () => '/tmp' },
        pathImpl: path,
      });
    }
    const cfg = JSON.stringify({ outbounds: [{ protocol: 'freedom' }] });
    for (const mode of ['return', 'throw']) {
      const children = [], unlinked = [];
      const mgr = throwawayMgr(mode, children, unlinked);
      let err = '';
      try { await mgr.validateConfig({ configText: cfg }); } catch (e) { err = String(e.message || e); }
      check('B-L5 residual validate assign-' + mode + ' refuses (not "valid" unguaranteed)',
        /job assignment failed/.test(err) && /fail-closed/.test(err), err);
      check('B-L5 residual validate assign-' + mode + ' child SIGKILLed + temp config unlinked',
        children.length === 1 && children[0].kills.includes('SIGKILL') && unlinked.length === 1,
        JSON.stringify(children[0] && children[0].kills) + ' unlinked=' + unlinked.length);
    }
    {
      /* ping (xray/stdin shape): refused before the config
       * is fed or any measurement is taken. */
      const children = [], unlinked = [];
      const mgr = throwawayMgr('return', children, unlinked);
      let err = '';
      try {
        await mgr.pingProfile({ configText: cfg, socksPort: 10999 });
      } catch (e) { err = String(e.message || e); }
      check('B-L5 residual ping assign failure refuses the measurement',
        /job assignment failed/.test(err), err);
      check('B-L5 residual ping child SIGKILLed, config never fed',
        children.length === 1 && children[0].kills.includes('SIGKILL') &&
        children[0].stdinWrites === 0,
        JSON.stringify(children[0] && children[0].kills) +
        ' writes=' + (children[0] && children[0].stdinWrites));
    }
    {
      /* ping (sing-box/temp-file shape): the credential
       * temp config is cleaned up on the refusal path. */
      const children = [], unlinked = [];
      const mgr = throwawayMgr('return', children, unlinked);
      let err = '';
      try {
        await mgr.pingProfile({ configText: cfg, socksPort: 10998, engine: 'singbox' });
      } catch (e) { err = String(e.message || e); }
      check('B-L5 residual sing-box ping assign failure refuses + kills + unlinks temp config',
        /job assignment failed/.test(err) && children.length === 1 &&
        children[0].kills.includes('SIGKILL') && unlinked.length === 1,
        err + ' unlinked=' + unlinked.length);
    }
    {
      /* Assign success unchanged: validate still validates. */
      const children = [], unlinked = [];
      const mgr = throwawayMgr('ok', children, unlinked);
      const v = await mgr.validateConfig({ configText: cfg });
      check('B-L5 residual assign success validate still valid, no kill',
        v.valid === true && children.length === 1 && children[0].kills.length === 0);
    }
  }

  /* ---- (4) C low1 Mozilla hidden pause ---- */
  {
    const { MozillaArmanController } = require('../renderer/mozilla-arman-controller');
    const listeners = {};
    const doc = {
      hidden: true,
      addEventListener: (n, f) => { listeners[n] = f; },
      removeEventListener: (n, f) => { if (listeners[n] === f) delete listeners[n]; },
    };
    global.document = doc;
    try {
      let statusCalls = 0;
      const api = {
        status: async () => { statusCalls++; return { state: { phase: 'off' } }; },
        accounts: async () => ({}),
      };
      const ctrl = new MozillaArmanController({ api });
      ctrl.startStatusPolling();
      await sleep(30);
      check('C low1 start while hidden arms no timer and does no poll',
        ctrl._statusTimer === null && statusCalls === 0,
        'timer=' + !!ctrl._statusTimer + ' calls=' + statusCalls);
      doc.hidden = false;
      listeners.visibilitychange();
      await sleep(30);
      check('C low1 show arms the timer and refreshes at once',
        ctrl._statusTimer !== null && statusCalls >= 1,
        'timer=' + !!ctrl._statusTimer + ' calls=' + statusCalls);
      const callsVisible = statusCalls;
      doc.hidden = true;
      listeners.visibilitychange();
      check('C low1 hide pauses the timer (no 2 s wakeups in tray)',
        ctrl._statusTimer === null && ctrl._quickTimer === null);
      await sleep(30);
      check('C low1 no polls while hidden', statusCalls === callsVisible);
      doc.hidden = false;
      listeners.visibilitychange();
      await sleep(30);
      check('C low1 re-show resumes + catch-up refresh',
        ctrl._statusTimer !== null && statusCalls > callsVisible);
      ctrl.stopStatusPolling();
      check('C low1 stop clears timer + visibility listener',
        ctrl._statusTimer === null && !listeners.visibilitychange);
      ctrl.dispose();
    } finally {
      delete global.document;
    }
  }

  /* ---- (3) C-M3 store save shape ---- */
  {
    const mainSrc = read('main.js');
    /* AUDIT 2094 L3: async path is chunked+yielding
     * (stringifyStateChunked), quit sync path keeps the one
     * atomic compact stringify — still no pretty form. */
    check('C-M3 compact stringify on both save paths, no pretty form',
      (mainSrc.match(/JSON\.stringify\(stateCache\)/g) || []).length === 1 &&
      mainSrc.includes('await stringifyStateChunked(stateCache)') &&
      !/JSON\.stringify\(stateCache, null/.test(mainSrc));
    check('C-M3 rename rotation helper, flag-gated',
      /function rotateStateTmp2092\(f, tmp\)/.test(mainSrc) &&
      /fs\.renameSync\(f, f \+ '\.bak'\)/.test(mainSrc) &&
      /if \(stateFileOnDiskGood\)/.test(mainSrc));
    const saveSlice = mainSrc.slice(mainSrc.indexOf('function rotateStateTmp2092'),
      mainSrc.indexOf('/* ---------- secrets'));
    check('C-M3 no read-back parse / .bak copy in the save path',
      !/JSON\.parse\(await fs\.promises\.readFile\(f/.test(saveSlice) &&
      !/copyFile/.test(saveSlice));
    check('C-M3 recovery preserved: loadState still restores .bak',
      /restored profiles\/settings from the last-good backup/.test(mainSrc));
  }

  /* ---- (2) C low8 Go shapes (behaviour: Go tests) ---- */
  {
    const udp = readRoot('core/internal/tunservice/udp.go');
    const programs = readRoot('core/internal/tunservice/programs.go');
    const tray = readRoot('core/internal/desktop/tray.go');
    const tun = readRoot('core/internal/desktop/tun.go');
    check('C low8 relay lookup cache keyed on owner + set instance',
      /lookupSet\s+\*programSet/.test(udp) &&
      /r\.lookupSet != setPtr \|\| r\.lookupOwner != r\.owner/.test(udp) &&
      (udp.match(/set\.lookupPath\(/g) || []).length === 2);
    check('C low8 pins are RWMutex + lookupPath skips normalize without path entries',
      /mu\s+sync\.RWMutex/.test(programs) &&
      /if len\(s\.paths\) > 0/.test(programs));
    check('C low8 tray pushes only changed icon/tooltip/menu state',
      /func \(a \*trayApp\) setIcon2092/.test(tray) &&
      /full == a\.lastTooltip/.test(tray));
    check('C low8 tunSync compares in place + off reported on transition',
      /tunProgramsEqual2092/.test(tun) && /tunPortsEqual2092/.test(tun) &&
      /offReported/.test(tun));
  }

  /* ---- (5) stamps 2094 ---- */
  {
    const mainSrc = read('main.js');
    const appSrc = read('renderer/app.js');
    const tpl = read('renderer/templates.json');
    check('stamps: CURRENT_BUILD + rail/footer/report 2094',
      /const CURRENT_BUILD = 2094;/.test(mainSrc) &&
      appSrc.includes('WINDOWS &middot; v2094') &&
      appSrc.includes('BUILD 2094</div>') &&
      appSrc.includes("lines.push('Build: 2094')"));
    check('stamps: templates 2094, no 2093 left',
      tpl.includes('v2094') && tpl.includes('BUILD 2094') && !tpl.includes('2093'));
    check('stamps: ps1 default + workflow x3 are 2094',
      readRoot('scripts/build-windows.ps1').includes('$BuildNumber = 2094') &&
      (readRoot('.github/workflows/windows.yml').match(/-BuildNumber 2094/g) || []).length === 3);
    check('stamps: host-log export + subscription UA 2094',
      read('host/host-log.js').includes("'Build: 2094\\n'") &&
      read('host/v2ray-manager.js').includes('Ralysnd-Ember/2094'));
    check('suite registered in ps1 + runner (with lane A/C 2092 suites)',
      readRoot('scripts/build-windows.ps1').includes("'repair2092-integration-stub-test.cjs'") &&
      readRoot('scripts/build-windows.ps1').includes("'repair2092-laneA-stub-test.cjs'") &&
      readRoot('scripts/build-windows.ps1').includes("'repair2092-laneC-stub-test.cjs'") &&
      read('tools/run-stub-suites.cjs').includes("'repair2092-integration-stub-test.cjs'") &&
      read('tools/run-stub-suites.cjs').includes("'repair2092-laneA-stub-test.cjs'") &&
      read('tools/run-stub-suites.cjs').includes("'repair2092-laneC-stub-test.cjs'"));
  }

  console.log('\nrepair2092-integration: ' + pass + ' pass, ' + fail + ' fail');
  process.exit(fail ? 1 : 0);
}

main().catch((e) => {
  console.error('repair2092-integration CRASH: ' + ((e && e.stack) || e));
  process.exit(1);
});
