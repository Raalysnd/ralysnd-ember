'use strict';
/* REPAIR 2092 lane C (performance/lag) regression locks:
 * rescan2091-laneC H1, M1-M4, lows 1-9 (JS side) + lane A low 7.
 * Behavioural where a stub can reach; source pins for
 * main.js/renderer shapes that need a window. */
const fs = require('fs');
const os = require('os');
const path = require('path');
const http = require('http');
const { EventEmitter } = require('events');

let pass = 0, fail = 0;
function check(name, cond, extra) {
  if (cond) { pass++; console.log('  ok   ' + name); }
  else { fail++; console.log('  FAIL ' + name + (extra ? ' :: ' + extra : '')); }
}
const electronDir = path.join(__dirname, '..');
const read = (p) => fs.readFileSync(path.join(electronDir, p), 'utf8').replace(/\r\n/g, '\n');
const mainSrc = read('main.js');
const appSrc = read('renderer/app.js');
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2092c-'));

async function main() {
  /* ---- H1: cap before scrub/hooks ---- */
  const { ProcManager, scanStream } = require('../host/proc-manager');
  {
    let emitted = 0, hooks = 0, logged = [];
    const pm = new ProcManager({ log: { log: (l) => logged.push(l) }, emit: () => emitted++ });
    pm.addLineHook(() => hooks++);
    const rec = { state: { name: 'xray' } };
    const line = '2026/12/17 [Warning] core: failed example.com:443 token=abc123';
    const t0 = Date.now();
    for (let i = 0; i < 50000; i++) pm.handleLine(rec, 'stdout', line);
    const ms = Date.now() - t0;
    check('H1 flood 50k lines capped before scrub/hooks (emitted=200)',
      emitted === 200 && hooks === 200, `emitted=${emitted} hooks=${hooks}`);
    check('H1 flood 50k main-thread cost < 300 ms (was ~1259 ms)', ms < 300, ms + ' ms');
    // access flood
    emitted = 0; hooks = 0;
    const acc = '2026/12/17 [Info] proxy: accepted tcp:example.com:443 [a -> b]';
    for (let i = 0; i < 50000; i++) pm.handleLine(rec, 'stdout', acc);
    check('H1 access flood capped at 20 before hooks', emitted === 20 && hooks === 20,
      `emitted=${emitted} hooks=${hooks}`);
    // TUN protocol never capped
    emitted = 0; hooks = 0;
    const tunRec = { state: { name: 'tun-bridge' } };
    for (let i = 0; i < 1000; i++) pm.handleLine(tunRec, 'stdout', 'UP adapter index=3');
    check('H1 TUN protocol lines exempt from cap', emitted === 1000 && hooks === 1000,
      `emitted=${emitted} hooks=${hooks}`);
    // stderr error within cap still recorded scrubbed
    const rec2 = { state: { name: 'singbox' } };
    pm.handleLine(rec2, 'stderr', 'dial example.com:443 failed');
    check('H1 lastErrorLine scrubbed within cap',
      /\[host\]/.test(rec2.state.lastErrorLine || ''), rec2.state.lastErrorLine);
  }
  /* scanStream fast-skip: chunk drain keeps last line sample */
  {
    const stream = new EventEmitter();
    const seen = [];
    let suppressed = 0;
    scanStream(stream, (l) => { seen.push(l); return seen.length >= 2 ? 'flood' : undefined; },
      (n) => { suppressed += n; });
    const chunk = Array.from({ length: 100 }, (_, i) => 'line' + i).join('\n') + '\npartial';
    stream.emit('data', Buffer.from(chunk));
    check('H1 scanStream drains chunk raw after flood signal',
      seen.length === 3 && seen[2] === 'line99' && suppressed === 97,
      `seen=${seen.join(',')} suppressed=${suppressed}`);
    stream.emit('data', Buffer.from('-tail\n'));
    check('H1 scanStream partial line survives fast-skip',
      seen[seen.length - 1] === 'partial-tail', seen.join(','));
  }

  /* ---- M2/low5: host-log worker scrub, export cap, tail, batching ---- */
  const hl = require('../host/host-log');
  {
    const line = '2026/12/17 [Warning] failed example.com:443 token=SECRET2092';
    const text = Array(200).fill(line).join('\n');
    let maxGap = 0, last = Date.now();
    const iv = setInterval(() => { const n = Date.now(); maxGap = Math.max(maxGap, n - last); last = n; }, 1);
    const out = await hl.scrubLogTextAsync(text);
    clearInterval(iv);
    check('M2 async scrub (worker) redacts', !out.includes('example.com') && !out.includes('SECRET2092'));
    check('M2 async scrub does not stall main timers > 250 ms', maxGap < 250, 'maxGap=' + maxGap);
    const out2 = await hl.scrubLogTextAsync(text); // worker reuse
    check('M2 worker reuse second scrub identical', out2 === out);

    const file = path.join(tmp, 'service.log');
    const lines = Array.from({ length: 25000 }, (_, i) => 'line ' + i + ' example.com');
    fs.writeFileSync(file, lines.join('\n') + '\n');
    const exp = await hl.exportServiceLogTextAsync(file, {});
    check('M2 export capped at EXPORT_MAX_LINES with truncation named',
      exp.ok && exp.lines === hl.EXPORT_MAX_LINES && exp.truncatedFrom === 25000 &&
      /Truncated: newest 20000 of 25000/.test(exp.text),
      `lines=${exp.lines} from=${exp.truncatedFrom}`);
    check('M2 export newest lines kept', exp.text.includes('line 24999') && !exp.text.includes('line 4999 '));

    // tail window: 8 MiB file, newest problem line found, fast
    const big = path.join(tmp, 'big.log');
    fs.writeFileSync(big, ('x'.repeat(100) + '\n').repeat(80000) +
      'final ERROR marker2092\n');
    const t0 = Date.now();
    const tail = hl.readServiceLogTail(big);
    const ms = Date.now() - t0;
    check('M2 readServiceLogTail windowed + finds newest problem',
      tail.problems.some((l) => l.includes('marker2092')) && ms < 100, ms + ' ms');

    // HostLog batching: export right after log() sees the line
    const logFile = path.join(tmp, 'batch', 'service.log');
    const log = new hl.HostLog({ filePath: logFile, stderr: { write() {} },
      protector: { applySddl: () => null }, userSidProbe: () => null });
    for (let i = 0; i < 100; i++) log.log('batch line ' + i);
    const view = hl.serviceLogViewText(logFile, {});
    check('low5 batched writes flushed before read',
      view.ok && view.text.includes('batch line 99'));
    log.close();
    const after = fs.readFileSync(logFile, 'utf8');
    check('low5 close flushes all records', after.includes('batch line 0') && after.includes('batch line 99'));
  }

  /* ---- low2/low7 + M1 flush: http-api ---- */
  {
    const { createHttpApi } = require('../host/http-api');
    const rendererDir = path.join(tmp, 'renderer');
    fs.mkdirSync(rendererDir, { recursive: true });
    fs.writeFileSync(path.join(rendererDir, 'index.html'), '<html>ok</html>');
    fs.writeFileSync(path.join(rendererDir, 'app.js'), 'x'.repeat(1000));
    const api = createHttpApi({ log: { log() {} }, rendererDir,
      portFilePath: path.join(tmp, 'api.json') });
    const { port } = await api.start();
    const get = (p, headers) => new Promise((resolve, reject) => {
      http.get({ host: '127.0.0.1', port, path: p, headers: headers || {} }, (res) => {
        let body = '';
        res.on('data', (d) => { body += d; });
        res.on('end', () => resolve({ status: res.statusCode, headers: res.headers, body }));
      }).on('error', reject);
    });
    // bootstrap exchange for cookie
    const boot = api.bootstrapPath ? api.bootstrapPath() : null;
    check('http bootstrapPath available', typeof boot === 'string' && boot.includes('b='));
    const idx = await get(boot);
    const cookie = ([].concat(idx.headers['set-cookie'] || [])[0] || '').split(';')[0];
    check('http index via bootstrap sets cookie', idx.status === 200 && cookie.length > 5);
    const a1 = await get('/app.js', { cookie });
    check('low7 static serves with etag', a1.status === 200 && !!a1.headers.etag);
    const a2 = await get('/app.js', { cookie, 'if-none-match': a1.headers.etag });
    check('low7 static revalidate 304 bodyless', a2.status === 304 && a2.body === '');
    fs.writeFileSync(path.join(rendererDir, 'app.js'), 'y'.repeat(2000));
    const a3 = await get('/app.js', { cookie, 'if-none-match': a1.headers.etag });
    check('low7 changed file not served stale', a3.status === 200 && a3.body.length === 2000);
    // WS queue flood: broadcast 50k proc.output, must be O(1) push
    const t0 = Date.now();
    for (let i = 0; i < 50000; i++) {
      api.broadcast({ v: 1, event: 'proc.output', data: { name: 'xray', line: 'l' + i } });
    }
    const ms = Date.now() - t0;
    check('low2 WS queue push at cap O(1) (50k < 300 ms)', ms < 300, ms + ' ms');
    await api.stop();
  }

  /* ---- low4/low9: geo assetDir cache ---- */
  {
    const { createGeoAssets } = require('../host/geo-assets');
    const dir = path.join(tmp, 'geo');
    const cur = path.join(dir, 'geo-assets', 'current');
    fs.mkdirSync(cur, { recursive: true });
    const crypto = require('crypto');
    const files = {};
    for (const f of ['geoip.dat', 'geosite.dat']) {
      const buf = Buffer.alloc(200000, 7);
      fs.writeFileSync(path.join(cur, f), buf);
      files[f] = { bytes: buf.length, sha256: crypto.createHash('sha256').update(buf).digest('hex') };
    }
    fs.writeFileSync(path.join(cur, 'meta.json'),
      JSON.stringify({ version: 'v-test', files }));
    let reads = 0;
    const fsImpl = Object.assign({}, fs, {
      readFileSync: (...a) => { reads++; return fs.readFileSync(...a); },
    });
    const geo = createGeoAssets({ dir: path.join(dir, 'geo-assets'), fsImpl, minBytes: 1000 });
    const d1 = geo.assetDir();
    const readsAfterFirst = reads;
    for (let i = 0; i < 16; i++) geo.xrayEnv({});
    check('low4 geo assetDir validates updated pair', d1 === cur);
    check('low4 geo spawn burst does no further sync reads (TTL cache)',
      reads === readsAfterFirst, `reads ${readsAfterFirst} -> ${reads}`);
  }

  /* ---- source pins: main.js M1/M4/low1, app.js M3/low6 ---- */
  check('M1 mozilla poll seeds cursor, caps tick, disk-logs scrubbed',
    /mozillaLogPollSeeded/.test(mainSrc) && /MOZILLA_LOG_TICK_CAP = 200/.test(mainSrc) &&
    /scrubChildLineForDisk\(m\)/.test(mainSrc) && !/mozillaLogAfter = 0;\n  const tick/.test(mainSrc));
  check('M1 mozilla poll chunked emit + in-flight guard + hidden pause',
    /mozillaLogEmitChunked/.test(mainSrc) && /mozillaLogTickInFlight/.test(mainSrc) &&
    /win\.once\('show'/.test(mainSrc));
  check('M4 quit hard budget: settle raced, sync-tail reserve, skips named',
    /quitStepBounded\('quit settle', 11000/.test(mainSrc) &&
    /QUIT_SYNC_TAIL_RESERVE_MS = 1500/.test(mainSrc) &&
    /quit budget: mozilla core stop skipped/.test(mainSrc) &&
    /hostLog\.flush\(\)/.test(mainSrc));
  check('M3 persist split cache + Set membership + throttled sweep/revalidate',
    /splitCached2092/.test(appSrc) && /liveSet\.has\(p\)/.test(appSrc) &&
    /lastOrphanSweep2092/.test(appSrc) && !/skipRevalidate/.test(appSrc)); /* integration: R2-W4/R3-W4 healing lock restored */
  check('M3 traffic persist 30 s, no full repaint',
    /trafficSession\.lastPersist >= 30000/.test(appSrc));
  check('low6 fitStage rAF-coalesced resize',
    /fitStageOnResize2092/.test(appSrc) && /requestAnimationFrame/.test(appSrc));
  check('low1 blocked watcher hidden skip',
    /document\.hidden\) return;/.test(appSrc));
  check('M2 renderer scrub time-budget yields',
    /sliceStart2092/.test(appSrc) && !/outLines\.length % 10 === 0/.test(appSrc));

  console.log(`\nrepair2092-laneC: ${pass} pass, ${fail} fail`);
  process.exit(fail ? 1 : 0);
}
main().catch((e) => { console.error(e); process.exit(1); });
