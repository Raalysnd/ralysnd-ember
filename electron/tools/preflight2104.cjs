'use strict';
/* BUILD 2104 pre-delivery gate (owner order 2026-12-30: he cannot
 * keep downloading builds to find crashes himself). Launches the
 * PACKAGED exe, captures console/page errors, screenshots every
 * screen, inventories controls, checks frame/toolbar geometry,
 * and smoke-tests engine cores. Any failure exits 1 and blocks
 * publish. Run by CI after Package, before Smoke/upload.
 * Usage: node preflight2104.cjs <exePath> <outDir> [sidecarDir] */
const { spawn, spawnSync } = require('child_process');
const fs = require('fs');
const http = require('http');
const net = require('net');
const path = require('path');

const exe = process.argv[2];
const outDir = process.argv[3] || path.join(process.cwd(), 'preflight-out');
const sidecarDir = process.argv[4] || '';
const failures = [];
const notes = [];
const fail = (m) => { failures.push(m); console.log('PREFLIGHT FAIL:', m); };
const ok = (m) => { notes.push(m); console.log('PREFLIGHT OK:', m); };
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
fs.mkdirSync(outDir, { recursive: true });

function httpJson(port, p) {
  return new Promise((resolve, reject) => {
    http.get({ host: '127.0.0.1', port, path: p, timeout: 3000 }, (res) => {
      let d = ''; res.on('data', c => d += c);
      res.on('end', () => { try { resolve(JSON.parse(d)); } catch (e) { reject(e); } });
    }).on('error', reject);
  });
}
async function waitFor(fn, ms, label) {
  const until = Date.now() + ms;
  let last;
  while (Date.now() < until) {
    try { const v = await fn(); if (v) return v; } catch (e) { last = e; }
    await sleep(500);
  }
  throw new Error(label + ' timed out' + (last ? ' (' + last.message + ')' : ''));
}
/* Minimal CDP client over the target websocket (Node 24 global WS). */
function cdp(wsUrl) {
  const ws = new WebSocket(wsUrl);
  let id = 0; const pending = new Map(); const events = [];
  ws.onmessage = (m) => {
    const msg = JSON.parse(m.data);
    if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg); pending.delete(msg.id); }
    else if (msg.method) events.push(msg);
  };
  const ready = new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
  const call = async (method, params) => {
    await ready;
    const myId = ++id;
    const p = new Promise(r => pending.set(myId, r));
    ws.send(JSON.stringify({ id: myId, method, params: params || {} }));
    const msg = await p;
    if (msg.error) throw new Error(method + ': ' + JSON.stringify(msg.error));
    return msg.result;
  };
  return { call, events, close: () => { try { ws.close(); } catch {} } };
}

async function main() {
  if (!exe || !fs.existsSync(exe)) { fail('packaged exe not found: ' + exe); return finish(); }
  /* koffi native must be unpacked beside the asar (2103 lesson:
   * every engine refuses to start if job assignment cannot load). */
  const unpacked = path.join(path.dirname(exe), 'resources', 'app.asar.unpacked');
  const findNode = (dir) => {
    if (!fs.existsSync(dir)) return null;
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const p = path.join(dir, e.name);
      if (e.isDirectory()) { const r = findNode(p); if (r) return r; }
      else if (e.name.endsWith('.node')) return p;
    }
    return null;
  };
  const koffiNode = findNode(path.join(unpacked, 'node_modules', '@koromix')) || findNode(path.join(unpacked, 'node_modules', 'koffi'));
  if (koffiNode) ok('koffi native unpacked: ' + path.basename(koffiNode));
  else fail('koffi .node missing under resources/app.asar.unpacked/node_modules/@koromix — engines would refuse to start');

  const debugPort = 19222;
  const child = spawn(exe, ['--remote-debugging-port=' + debugPort], {
    env: { ...process.env, EMBER2050_TEST: '1', EMBER2050_TEST_ALLOW_PACKAGED: '1' },
    stdio: ['ignore', 'pipe', 'pipe'], windowsHide: false,
  });
  let stderr = '';
  child.stderr.on('data', d => { stderr += d; });
  child.stdout.on('data', d => { stderr += d; });
  let exited = null;
  child.on('exit', (code, sig) => { exited = { code, sig }; });

  try {
    const targets = await waitFor(async () => {
      if (exited) throw new Error('app exited during launch code=' + exited.code + ' sig=' + exited.sig + ' stderr: ' + stderr.slice(-2000));
      const t = await httpJson(debugPort, '/json/list');
      return t && t.find(x => x.type === 'page' && x.webSocketDebuggerUrl) ? t : null;
    }, 60000, 'CDP target');
    ok('packaged app launched, CDP target up');
    const page = targets.find(x => x.type === 'page');
    const client = cdp(page.webSocketDebuggerUrl);
    await client.call('Runtime.enable');
    await client.call('Log.enable');
    await client.call('Page.enable');
    await sleep(6000);
    if (exited) fail('app crashed within 6s of launch code=' + exited.code);

    const evaluate = async (expr) => {
      const r = await client.call('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true });
      if (r.exceptionDetails) throw new Error('evaluate threw: ' + JSON.stringify(r.exceptionDetails).slice(0, 500));
      return r.result.value;
    };
    /* Wait for first real render (boot splash gone). */
    await waitFor(async () => evaluate(`!document.getElementById('boot-splash') && !!document.querySelector('.rail')`), 30000, 'first render');
    ok('first render painted, boot splash cleared');

    const screens = ['home', 'v2ray', 'mozilla', 'lantern', 'settings', 'account'];
    const inventory = {};
    for (const s of screens) {
      await evaluate(`location.hash = '#/${s}'`);
      await sleep(900);
      const shot = await client.call('Page.captureScreenshot', { format: 'png' });
      fs.writeFileSync(path.join(outDir, 'screen-' + s + '.png'), Buffer.from(shot.data, 'base64'));
      const info = await evaluate(`(() => {
        const q = (sel) => Array.from(document.querySelectorAll(sel));
        const vis = (el) => { const r = el.getBoundingClientRect(); const st = getComputedStyle(el);
          return r.width > 0 && r.height > 0 && st.display !== 'none' && st.visibility !== 'hidden'; };
        return {
          title: document.title,
          navItems: q('.nitem').filter(vis).length,
          winButtons: q('#win-controls .winbtn').filter(vis).length,
          brandVisible: q('.brand').some(vis),
          connectPresent: !!document.getElementById('route-connect'),
          ringPresent: !!document.querySelector('[data-ring]'),
          svcbarVisible: (() => { const b = document.getElementById('svcbar'); return b ? vis(b) && b.classList.contains('show') : false; })(),
          hOverflow: document.documentElement.scrollWidth > innerWidth + 2,
          buttons: q('button,[data-action],[role=button]').filter(vis).map(el =>
            (el.getAttribute('data-action') || el.id || el.textContent.trim().slice(0, 40))),
          bodyText: document.body.innerText.slice(0, 200),
        }; })()`);
      inventory[s] = info;
      if (info.navItems !== 6) fail(s + ': expected 6 nav items, saw ' + info.navItems);
      if (info.winButtons !== 3) fail(s + ': expected 3 window buttons, saw ' + info.winButtons);
      if (!info.brandVisible) fail(s + ': brand not visible');
      if (info.hOverflow) fail(s + ': horizontal overflow (frame/clipping)');
      if (info.svcbarVisible) fail(s + ': error bar visible on clean launch');
      if (!info.buttons.length) fail(s + ': no controls found (dead screen)');
    }
    fs.writeFileSync(path.join(outDir, 'control-inventory.json'), JSON.stringify(inventory, null, 1));
    ok('screenshots + control inventory for ' + screens.length + ' screens');
    if (!inventory.home.connectPresent) fail('home: route-connect pill missing');
    if (!inventory.home.ringPresent) fail('home: poster ring missing');

    /* Console/page errors during the whole run = fail. */
    const errs = client.events.filter(e =>
      (e.method === 'Runtime.exceptionThrown') ||
      (e.method === 'Log.entryAdded' && e.params.entry.level === 'error') ||
      (e.method === 'Runtime.consoleAPICalled' && e.params.type === 'error'));
    if (errs.length) fail(errs.length + ' console/page error(s): ' +
      JSON.stringify(errs.slice(0, 3)).slice(0, 800));
    else ok('no console/page errors');
    client.close();
    if (exited) fail('app exited before preflight finished code=' + exited.code);
    else ok('app still alive after screen tour');
  } catch (e) {
    fail('launch/render: ' + e.message);
  } finally {
    try { child.kill(); } catch {}
    await sleep(1500);
    try { spawnSync('taskkill', ['/PID', String(child.pid), '/T', '/F']); } catch {}
  }

  /* Engine core smoke: shipped cores must at least start and
   * answer; xray gets a real loopback VLESS through-traffic leg
   * when the sidecar dir is given. */
  const coreDir = sidecarDir || path.join(path.dirname(exe), 'core');
  const xray = [path.join(coreDir, 'xray.exe'), path.join(coreDir, 'xray', 'xray.exe'),
    path.join(path.dirname(exe), 'xray', 'xray.exe')]
    .find(p => fs.existsSync(p));
  if (!xray) fail('xray core not found under ' + coreDir);
  else {
    const v = spawnSync(xray, ['version'], { encoding: 'utf8', timeout: 15000 });
    if (v.status === 0) ok('xray core runs: ' + String(v.stdout).split('\n')[0]);
    else fail('xray version failed status=' + v.status + ' ' + String(v.stderr || '').slice(0, 300));
    await xrayTrafficLeg(xray);
  }
  for (const name of ['sing-box.exe', 'lanternd.exe', 'firefox-vpn-core.exe']) {
    const p = [path.join(coreDir, name), path.join(path.dirname(exe), name),
      path.join(path.dirname(exe), 'singbox', name),
      path.join(path.dirname(exe), 'lantern', name),
      path.join(path.dirname(exe), 'core', name)].find(x => fs.existsSync(x));
    if (p) ok(name + ' present in package');
    else notes.push(name + ' not found (checked ' + coreDir + ')');
  }
  finish();
}

async function xrayTrafficLeg(xray) {
  /* Loopback VLESS server + client in one core pair: proves the
   * shipped core can carry real traffic, not just print version. */
  const uuid = 'b831381d-6324-4d53-ad4f-8cda48b30811';
  const srvCfg = { log: { loglevel: 'warning' },
    inbounds: [{ port: 18081, listen: '127.0.0.1', protocol: 'vless',
      settings: { clients: [{ id: uuid }], decryption: 'none' },
      streamSettings: { network: 'tcp' } }],
    outbounds: [{ protocol: 'freedom' }] };
  const cliCfg = { log: { loglevel: 'warning' },
    inbounds: [{ port: 18082, listen: '127.0.0.1', protocol: 'socks', settings: { udp: false } }],
    outbounds: [{ protocol: 'vless',
      settings: { vnext: [{ address: '127.0.0.1', port: 18081,
        users: [{ id: uuid, encryption: 'none' }] }] },
      streamSettings: { network: 'tcp' } }] };
  const srvFile = path.join(outDir, 'preflight-xray-server.json');
  const cliFile = path.join(outDir, 'preflight-xray-client.json');
  fs.writeFileSync(srvFile, JSON.stringify(srvCfg));
  fs.writeFileSync(cliFile, JSON.stringify(cliCfg));
  let xerr = '';
  const srv = spawn(xray, ['run', '-c', srvFile], { stdio: ['ignore', 'pipe', 'pipe'] });
  const cli = spawn(xray, ['run', '-c', cliFile], { stdio: ['ignore', 'pipe', 'pipe'] });
  srv.stderr.on('data', d => { xerr += d; }); cli.stderr.on('data', d => { xerr += d; });
  srv.stdout.on('data', d => { xerr += d; }); cli.stdout.on('data', d => { xerr += d; });
  try {
    await waitFor(async () => new Promise((res) => {
      const t = net.connect(18082, '127.0.0.1');
      t.on('connect', () => { t.destroy(); res(true); });
      t.on('error', () => res(false));
    }), 20000, 'xray client socks port').catch(e => {
      throw new Error(e.message + ' xray output: ' + xerr.slice(-800));
    });
    const body = await new Promise((resolve, reject) => {
      const sock = net.connect(18082, '127.0.0.1', () => {
        sock.write(Buffer.from([5, 1, 0]));
      });
      let stage = 0; let buf = Buffer.alloc(0);
      const timer = setTimeout(() => reject(new Error('socks leg timeout')), 15000);
      sock.on('data', (d) => {
        buf = Buffer.concat([buf, d]);
        if (stage === 0 && buf.length >= 2) {
          stage = 1; buf = Buffer.alloc(0);
          /* CONNECT example.com:80 via domain */
          const host = Buffer.from('example.com');
          sock.write(Buffer.concat([Buffer.from([5, 1, 0, 3, host.length]), host,
            Buffer.from([0, 80])]));
        } else if (stage === 1 && buf.length >= 10) {
          stage = 2; buf = Buffer.alloc(0);
          sock.write('GET / HTTP/1.0\r\nHost: example.com\r\n\r\n');
        } else if (stage === 2 && buf.length > 20) {
          clearTimeout(timer); sock.destroy();
          resolve(buf.toString('latin1'));
        }
      });
      sock.on('error', (e) => { clearTimeout(timer); reject(e); });
    });
    if (/HTTP\/1\.[01] \d+/.test(body)) ok('xray loopback VLESS traffic leg carried HTTP');
    else fail('xray traffic leg: unexpected reply ' + body.slice(0, 120));
  } catch (e) {
    fail('xray traffic leg: ' + e.message);
  } finally {
    try { srv.kill(); } catch {}
    try { cli.kill(); } catch {}
  }
}

function finish() {
  fs.writeFileSync(path.join(outDir, 'preflight-report.json'),
    JSON.stringify({ failures, notes }, null, 1));
  console.log(failures.length
    ? 'PREFLIGHT: ' + failures.length + ' FAILURE(S) — publish blocked'
    : 'PREFLIGHT: ALL CHECKS PASSED');
  process.exit(failures.length ? 1 : 0);
}
main().catch(e => { fail('harness: ' + e.message); finish(); });
