'use strict';
/* BUILD 2087 — proof gate removed (owner order 2026-12-15):
 * replay of the screenshot: core up, SOCKS accepting, proof
 * fails -> core+TUN stay up, word Unproven (never Connected),
 * no proc.stop/tun.stop; background re-proof success stamps
 * Connected; stop still tears down. Plus proof transport:
 * manual SOCKS5 domain-form + TLS (no Electron session). */
const fs = require('fs');
const path = require('path');
const net = require('net');
const tls = require('tls');
const { execFileSync } = require('child_process');
const { startStubHost } = require('./http-stub-host.cjs');
const { loadMainHandlers } = require('./main-blocks.cjs');
const electronDir = path.join(__dirname, '..');
const rendererDir = path.join(electronDir, 'renderer');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };
const read = (...p) => fs.readFileSync(path.join(...p), 'utf8');
const mainSrc = read(electronDir, 'main.js');
const appSrc = read(rendererDir, 'app.js');
const ctrlSrc = read(rendererDir, 'controllers.js');

(async () => {
  /* --- functional replay: accept-then-proof-fail --- */
  const calls = [];
  global.window = { __appRoot: 'C:\\fixture', __emberSettings: {} };
  const host = await startStubHost({
    hostCall: async (method, params) => {
      calls.push({ method, params });
      if (method === 'proc.state') return { running: true };
      if (method === 'tun.state') return { state: 'up', message: 'stub up' };
      return {};
    },
    meta: async () => ({ version: 'stub', userData: 'C:\\fixture\\ud' }),
  });
  eval(fs.readFileSync(path.join(rendererDir, 'controllers.js'), 'utf8').replace(/\r\n/g, '\n'));
  const EC = global.window.EmberControllers;
  const eng = EC.controllers.v2ray;
  eng._reproofDelayMs = 50;
  let proofCalls = 0;
  const extraProof = async () => {
    proofCalls++;
    if (proofCalls < 3) throw new Error('proof fetch failed on both proof hosts');
    return { ok: true };
  };
  await eng.start([], '{"cfg":1}', { proxyMode: false, extraProof,
    tunProof: async () => ({ ok: true }) });
  const methods = () => calls.map(c => c.method);
  ok(EC.engineState.get('v2ray') === 'Unproven', 'replay: word Unproven after proof fail', EC.engineState.get('v2ray'));
  ok(eng.running === true && eng.tunRaised === true, 'replay: core+TUN kept up');
  ok(!methods().includes('proc.stop') && !methods().includes('tun.stop'),
    'replay: NO proc.stop/tun.stop teardown on proof fail');
  ok(!!eng.proofError, 'replay: proofError named');
  /* background re-proof: round1 fail (call2), round2 ok (call3) */
  await new Promise(r => setTimeout(r, 400));
  ok(EC.engineState.get('v2ray') === 'Connected', 'reproof: late proof stamps Connected', EC.engineState.get('v2ray'));
  ok(!methods().includes('proc.stop'), 'reproof: core never stopped');
  calls.length = 0;
  await eng.stop();
  ok(methods().includes('proc.stop') && methods().includes('tun.stop'),
    'stop: deliberate disconnect still tears down');
  await host.stop();

  /* --- proof transport: manual SOCKS5 domain-form + TLS --- */
  ok(mainSrc.includes('function socksHttpsGet'), 'transport: socksHttpsGet exists');
  ok(!mainSrc.includes('ember-speedtest'), 'transport: Electron speedtest session gone');
  ok(/Buffer\.from\(\[5, 1, 0, 3, hb\.length\]\)/.test(mainSrc),
    'transport: SOCKS5 domain-form CONNECT (core resolves)');
  /* functional: fake SOCKS -> local TLS server (self-signed;
   * client must REFUSE the cert — proves TLS verify is on —
   * and the SOCKS leg must carry domain form). */
  const tmp = fs.mkdtempSync(path.join(require('os').tmpdir(), 'ember2087-'));
  execFileSync('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes',
    '-keyout', path.join(tmp, 'k.pem'), '-out', path.join(tmp, 'c.pem'),
    '-days', '1', '-subj', '/CN=proof.example'], { stdio: 'ignore' });
  const tlsServer = tls.createServer({
    key: fs.readFileSync(path.join(tmp, 'k.pem')),
    cert: fs.readFileSync(path.join(tmp, 'c.pem')),
  }, (s) => { s.end('HTTP/1.1 204 No Content\r\nContent-Length: 0\r\n\r\n'); });
  await new Promise(r => tlsServer.listen(0, '127.0.0.1', r));
  const tlsPort = tlsServer.address().port;
  let seenDomain = null;
  const socksServer = net.createServer((c) => {
    let stage = 0, buf = Buffer.alloc(0);
    c.on('data', (d) => {
      if (stage === 2) return;
      buf = Buffer.concat([buf, d]);
      if (stage === 0) {
        if (buf.length < 3) return;
        c.write(Buffer.from([5, 0])); buf = buf.slice(3); stage = 1;
      }
      if (stage === 1) {
        if (buf.length < 5) return;
        const len = buf[4];
        if (buf.length < 5 + len + 2) return;
        seenDomain = buf.slice(5, 5 + len).toString();
        stage = 2;
        const up = net.connect(tlsPort, '127.0.0.1', () => {
          c.write(Buffer.from([5, 0, 0, 1, 127, 0, 0, 1, 0, 0]));
          up.pipe(c); c.pipe(up);
        });
        up.on('error', () => c.destroy());
      }
    });
  });
  await new Promise(r => socksServer.listen(0, '127.0.0.1', r));
  const H = loadMainHandlers(mainSrc, { net, tls, fs, path,
    app: { getPath: () => tmp }, session: {}, dialog: {}, safeStorage: {},
    shell: {}, globalShortcut: {}, fetch: async () => { throw new Error('no'); },
    https: require('https'), emitSvcEvent: () => {}, refreshTray: () => {},
    win: null, SHOOT: false, mozillaDashboardPort: () => 10820 });
  const r = await H.socksHttpsGet({ socksPort: socksServer.address().port,
    url: 'https://proof.example/generate_204', timeoutMs: 5000 });
  ok(seenDomain === 'proof.example', 'transport: domain-form CONNECT seen by SOCKS', String(seenDomain));
  ok(r.ok === false && /cert|self.signed|unable/i.test(r.error || ''),
    'transport: TLS cert verification ON (self-signed refused)', r.error);
  socksServer.close(); tlsServer.close();
  fs.rmSync(tmp, { recursive: true, force: true });

  /* --- paint + stamps --- */
  ok(appSrc.includes("'Traffic unproven'"), 'paint: pill Traffic unproven');
  ok(appSrc.includes("if (w === 'unproven') return { label: 'Disconnect', cls: 'unproven'"), 'paint: Unproven button Disconnect, not lit (BUILD 2089 mapping re-pin)');
  ok(appSrc.includes('BUILD 2109') && appSrc.includes('BUILD 2102'), 'stamps: app 2094');
  ok(ctrlSrc.includes('proof gate removed'), 'controllers: 2087 gate comment');

  console.log(fails ? ('\n' + fails + ' FAILURES') : '\nALL BUILD2087 STUB TESTS PASS (' + count + ')');
  process.exit(fails ? 1 : 0);
})().catch(e => { console.error('stub harness error:', e); process.exit(1); });
