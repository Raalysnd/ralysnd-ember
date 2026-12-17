'use strict';
/* REPAIR 2093 lane Go/perf (L3 ping CPU) regression locks.
 *
 * Owner order stands: per-sub ping stays 16-concurrent. The
 * CPU cut is per-core: every throwaway core this manager
 * spawns (ping/speed/validate, xray AND sing-box — both Go)
 * runs GOMAXPROCS=1 instead of the Go default (one P per
 * logical CPU: 16 cores x NumCPU scheduler/GC threads for a
 * one-request probe), and the batch pool staggers each slot's
 * first spawn by slot * PING_SPAWN_STAGGER_MS so 16 cores do
 * not initialise in the same tick. Stagger sits before spawn,
 * outside the measured round trip; Stop during it spawns
 * nothing. Integration leg: the renderer-fallback throwaway
 * cores spawn through host/proc-manager.js (proc.start,
 * 'v2ray-ping[-<slot>]' / 'xray-speedtest') and get the same
 * GOMAXPROCS=1 cap there; connect cores stay uncapped.
 *
 * Run: node electron/tools/repair2093-lane-goperf-stub-test.cjs
 */
const fs = require('fs');
const net = require('net');
const os = require('os');
const path = require('path');
const { EventEmitter } = require('events');

const ROOT = path.join(__dirname, '..');
let pass = 0, fail = 0;
function check(name, cond, detail) {
  if (cond) { pass++; console.log('PASS ' + name); }
  else { fail++; console.log('FAIL ' + name + (detail ? ' — ' + detail : '')); }
}
const M = require(path.join(ROOT, 'host', 'v2ray-manager.js'));

function fakeChild() {
  const c = new EventEmitter();
  c.stdin = { write() {}, end() {}, destroy() {} };
  c.stdout = new EventEmitter();
  c.stderr = new EventEmitter();
  c.exitCode = 1; // already exited: waitForPort refuses at once
  c.signalCode = null;
  c.killed = false;
  c.kill = () => { c.killed = true; };
  return c;
}
function gomaxKeys(env) {
  return Object.keys(env || {}).filter((k) => k.toUpperCase() === 'GOMAXPROCS');
}
async function freePort() {
  const srv = net.createServer();
  await new Promise((r) => srv.listen(0, '127.0.0.1', r));
  const port = srv.address().port;
  await new Promise((r) => srv.close(r));
  return port;
}

(async () => {
  /* Owner-ordered concurrency unchanged, both mirrors. */
  check('L3 host ping concurrency default stays 16', M.PING_CONCURRENCY_DEFAULT === 16);
  const subsSrc = fs.readFileSync(path.join(ROOT, 'renderer', 'v2ray-subs.js'), 'utf8');
  check('L3 renderer ping concurrency default stays 16',
    /PING_CONCURRENCY_DEFAULT = 16/.test(subsSrc));
  check('L3 spawn stagger is a small bounded step',
    M.PING_SPAWN_STAGGER_MS > 0 && M.PING_SPAWN_STAGGER_MS <= 25,
    String(M.PING_SPAWN_STAGGER_MS));
  console.log('  info logical CPUs here: ' + os.cpus().length +
    ' — 16 throwaway cores bound at 16 Ps total, was up to ' +
    (16 * os.cpus().length) + ' Ps at the Go default');

  const savedEnv = { ...process.env };
  process.env.GOMAXPROCS = '16';
  process.env.gomaxprocs = '16'; // case variant must not race the canonical key
  process.env.XRAY_LOCATION_ASSET = '/stray/override';
  try {
    /* validateConfig: xray + sing-box env, geo and no-geo. */
    for (const engine of ['xray', 'singbox']) {
      const spawns = [];
      const mgr = M.createV2rayManager({
        corePaths: { path: (n) => n + '.exe' },
        spawnImpl: (exe, args, opts) => {
          spawns.push({ exe, args, opts });
          const c = fakeChild();
          process.nextTick(() => c.emit('close', 0));
          return c;
        },
      });
      const cfg = JSON.stringify({ outbounds: [{ protocol: 'freedom' }] });
      await mgr.validateConfig({ configText: cfg, engine });
      const env = spawns[0] && spawns[0].opts.env;
      check('L3 validate ' + engine + ' spawns GOMAXPROCS=1, one canonical key',
        !!env && env.GOMAXPROCS === '1' && gomaxKeys(env).length === 1,
        JSON.stringify(gomaxKeys(env).map((k) => k + '=' + env[k])));
      if (engine === 'xray') {
        check('L3 validate xray still strips stray XRAY_LOCATION_ASSET',
          !Object.keys(env).some((k) => k.toUpperCase() === 'XRAY_LOCATION_ASSET'));
      }
    }
    /* Geo leg: validated asset dir survives, GOMAXPROCS still 1. */
    {
      const spawns = [];
      const mgr = M.createV2rayManager({
        corePaths: { path: (n) => n + '.exe' },
        geoAssets: { xrayEnv: (base) => ({ ...base, XRAY_LOCATION_ASSET: '/geo/current' }) },
        spawnImpl: (exe, args, opts) => {
          spawns.push({ exe, args, opts });
          const c = fakeChild();
          process.nextTick(() => c.emit('close', 0));
          return c;
        },
      });
      await mgr.validateConfig({
        configText: JSON.stringify({ outbounds: [{ protocol: 'freedom' }] }), engine: 'xray',
      });
      const env = spawns[0].opts.env;
      check('L3 geo env preserved + GOMAXPROCS=1',
        env.XRAY_LOCATION_ASSET === '/geo/current' && env.GOMAXPROCS === '1' &&
        gomaxKeys(env).length === 1);
    }

    /* Renderer-fallback leg: throwaway cores via proc-manager
     * (proc.start) are capped; the connect core is not. The
     * inherited GOMAXPROCS=16 + lowercase variant above must
     * not survive on a throwaway spawn. */
    {
      const { ProcManager } = require(path.join(ROOT, 'host', 'proc-manager.js'));
      const spawns = [];
      const pmChild = () => {
        const c = new EventEmitter();
        c.pid = 4242; c.stdout = new EventEmitter(); c.stderr = new EventEmitter();
        c.stdin = { write: (t, cb) => cb && cb(), end: () => {}, destroy: () => {} };
        c.kill = () => {};
        return c;
      };
      const pm = new ProcManager({
        corePaths: {
          keys: () => ['xray', 'singbox'],
          path: (k) => '/fake/' + k + '.exe',
          exeName: (k) => k + '.exe',
          keyForExePath: () => null,
        },
        configDir: '/fake/engine-configs',
        spawnImpl: (exe, args, opts) => { spawns.push({ exe, args, opts }); return pmChild(); },
        log: { log: () => {} }, emit: () => {},
      });
      await pm.start({ name: 'v2ray-ping-3', exe: 'xray', args: ['run', '-config', 'stdin:'], stdin: true });
      await pm.start({ name: 'v2ray-ping', exe: 'singbox', args: ['run', '-c', '/fake/engine-configs/singbox-ping-v2ray-ping.json'] });
      await pm.start({ name: 'xray-speedtest', exe: 'xray', args: ['run', '-config', 'stdin:'], stdin: true });
      await pm.start({ name: 'xray', exe: 'xray', args: ['run', '-config', 'stdin:'], stdin: true });
      for (let i = 0; i < 3; i++) {
        const env = spawns[i].opts.env;
        check('L3 renderer-fallback throwaway spawn ' + i + ' GOMAXPROCS=1, one canonical key',
          env.GOMAXPROCS === '1' && gomaxKeys(env).length === 1,
          JSON.stringify(gomaxKeys(env).map((k) => k + '=' + env[k])));
      }
      check('L3 connect core via proc-manager stays uncapped (inherited env untouched)',
        spawns[3].opts.env.GOMAXPROCS === '16');
    }

    /* pingProfile: stagger delays the spawn, env is capped. */
    for (const engine of ['xray', 'singbox']) {
      const spawns = [];
      const mgr = M.createV2rayManager({
        corePaths: { path: (n) => n + '.exe' },
        spawnImpl: (exe, args, opts) => {
          spawns.push({ exe, args, opts, at: Date.now() });
          return fakeChild();
        },
      });
      const port = await freePort();
      const t0 = Date.now();
      let err = null;
      try {
        await mgr.pingProfile({
          configText: JSON.stringify({ inbounds: [], outbounds: [] }),
          socksPort: port, engine, spawnDelayMs: 150,
        });
      } catch (e) { err = e; }
      check('L3 ping ' + engine + ' spawn staggered >=140 ms, GOMAXPROCS=1',
        spawns.length === 1 && spawns[0].at - t0 >= 140 &&
        spawns[0].opts.env.GOMAXPROCS === '1' && gomaxKeys(spawns[0].opts.env).length === 1,
        'spawns=' + spawns.length + ' dt=' + (spawns[0] ? spawns[0].at - t0 : -1) +
        ' err=' + (err && err.message));
    }

    /* Stop during the stagger: nothing spawns. */
    {
      let spawned = 0;
      const mgr = M.createV2rayManager({
        corePaths: { path: (n) => n + '.exe' },
        spawnImpl: () => { spawned++; return fakeChild(); },
      });
      const port = await freePort();
      const run = mgr.pingProfile({
        configText: '{}', socksPort: port, runId: 'stagger-cancel', spawnDelayMs: 400,
      }).then(() => 'resolved', (e) => String(e.message || e));
      await new Promise((r) => setTimeout(r, 40));
      await mgr.cancelPingRun({ runId: 'stagger-cancel' });
      const outcome = await run;
      check('L3 cancel during stagger spawns nothing, reports ping cancelled',
        spawned === 0 && /ping cancelled/.test(outcome),
        'spawned=' + spawned + ' outcome=' + outcome);
    }
  } finally {
    for (const k of Object.keys(process.env)) {
      if (!(k in savedEnv)) delete process.env[k];
    }
    Object.assign(process.env, savedEnv);
  }

  /* Batch pool: first wave staggered slot*step, later waves 0,
   * concurrency still reaches the full 16. */
  {
    const delays = [];
    let conc = 0, maxConc = 0;
    const mgr = M.createV2rayManager({
      corePaths: { path: () => 'xray.exe' },
      measureImpl: async ({ spawnDelayMs }) => {
        delays.push(spawnDelayMs);
        conc++; maxConc = Math.max(maxConc, conc);
        await new Promise((r) => setTimeout(r, 30));
        conc--;
        return { ms: 42, status: 204 };
      },
    });
    const cfg = JSON.stringify({
      inbounds: [{ protocol: 'socks', listen: '127.0.0.1', port: 10950 }],
      outbounds: [{ protocol: 'freedom' }],
    });
    const items = [];
    for (let i = 0; i < 32; i++) {
      items.push({ key: i, configText: cfg, address: '', port: 0, prefilter: false });
    }
    await mgr.pingBatch({ runId: 'stagger-1', concurrency: 16, items, final: true });
    let state;
    for (let i = 0; i < 100; i++) {
      state = await mgr.pingBatchState({ runId: 'stagger-1', since: 0 });
      if (state.finished) break;
      await new Promise((r) => setTimeout(r, 25));
    }
    const firstWave = delays.slice(0, 16).sort((a, b) => a - b);
    const want = Array.from({ length: 16 }, (_, s) => s * M.PING_SPAWN_STAGGER_MS);
    check('L3 batch first wave staggered slot*step, second wave unstaggered',
      JSON.stringify(firstWave) === JSON.stringify(want) &&
      delays.slice(16).every((d) => d === 0),
      'first=' + firstWave.join(',') + ' rest=' + delays.slice(16).join(','));
    check('L3 batch still runs full 16-wide and completes',
      maxConc === 16 && state.finished && state.done === 32 && state.measured === 32,
      'maxConc=' + maxConc + ' done=' + state.done);
  }

  console.log('\n' + pass + ' pass, ' + fail + ' fail');
  process.exit(fail ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
