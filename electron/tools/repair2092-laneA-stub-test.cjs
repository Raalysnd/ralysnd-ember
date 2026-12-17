'use strict';
/* REPAIR 2092 lane A (Electron/security/UI) regression locks:
 * A-M1 foreign FirefoxVPNTun ownership (JS roots + Go CLI),
 * A-M2 DevTools packaged-off + app-lock API gate, Lows 1-6,8,
 * lane B adopted-Mozilla exit + dashboard password text. */
const fs = require('fs');
const os = require('os');
const path = require('path');
const http = require('http');
const net = require('net');

let pass = 0, fail = 0;
function check(name, cond, extra) {
  if (cond) { pass++; console.log('  ok   ' + name); }
  else { fail++; console.log('  FAIL ' + name + (extra ? ' :: ' + extra : '')); }
}
const electronDir = path.join(__dirname, '..');
const hostDir = path.join(electronDir, 'host');
const read = (p) => fs.readFileSync(path.join(electronDir, p), 'utf8').replace(/\r\n/g, '\n');
const mainSrc = read('main.js');
const appSrc = read('renderer/app.js');
const cssSrc = read('renderer/app.css');

function extractFn(src, name) {
  const start = src.indexOf('function ' + name + '(');
  if (start < 0) throw new Error(name + ' not found');
  let depth = 0, i = src.indexOf('{', start);
  for (; i < src.length; i++) {
    if (src[i] === '{') depth++;
    else if (src[i] === '}' && --depth === 0) return src.slice(start, i + 1);
  }
  throw new Error('unbalanced ' + name);
}

async function main() {
  /* ---- A-M1: ownership roots / normalization ---- */
  const ws = require(path.join(hostDir, 'win-service'));
  const roots = ws.tunServiceOwnedRoots('D:\\Apps\\Ember', { ProgramFiles: 'C:\\Program Files' });
  check('A-M1 canonical TunService binary owned',
    ws.binaryUnderOwnedRoots('"C:\\Program Files\\Ralysnd Ember\\TunService\\firefox-vpn-tun.exe"', roots));
  check('A-M1 install-root binary owned',
    ws.binaryUnderOwnedRoots('D:\\Apps\\Ember\\core\\firefox-vpn-tun.exe /svc', roots));
  check('A-M1 foreign Firefox VPN binary NOT owned',
    !ws.binaryUnderOwnedRoots('"C:\\Program Files\\Firefox VPN\\firefox-vpn-tun.exe"', roots));
  check('A-M1 .. escape NOT owned',
    !ws.binaryUnderOwnedRoots('"C:\\Program Files\\Ralysnd Ember\\..\\Firefox VPN\\firefox-vpn-tun.exe"', roots));
  check('A-M1 prefix-sibling NOT owned',
    !ws.binaryUnderOwnedRoots('"C:\\Program Files\\Ralysnd EmberEvil\\firefox-vpn-tun.exe"', roots));

  /* Fake SCM run seam. */
  function fakeSvc({ state = 4, binary = '"C:\\Program Files\\Firefox VPN\\firefox-vpn-tun.exe"',
    ownership = null } = {}) {
    const calls = [];
    const run = async (file, args) => {
      calls.push(file + ' ' + args.join(' '));
      if (args[0] === 'ownership') {
        return ownership === 'garbage'
          ? { code: 0, stdout: 'not json' }
          : { code: ownership && ownership.code != null ? ownership.code : 0,
              stdout: JSON.stringify({ ownership: (ownership && ownership.v) || 'foreign', binary }) };
      }
      if (args[0] === 'query') return { code: 0, stdout: '        STATE              : ' + state + '  X' };
      if (args[0] === 'qc') return { code: 0, stdout: '        BINARY_PATH_NAME   : ' + binary };
      return { code: 0, stdout: '' };
    };
    const runSync = (file, args) => {
      calls.push('sync ' + file + ' ' + args.join(' '));
      if (args[0] === 'ownership') {
        return { code: 0, stdout: JSON.stringify({ ownership: (ownership && ownership.v) || 'foreign', binary }) };
      }
      if (args[0] === 'qc') return { code: 0, stdout: '        BINARY_PATH_NAME   : ' + binary };
      return { code: 0, stdout: '' };
    };
    const deps = { run, runSync, log: () => {}, pollMs: 1, startTimeoutMs: 50, stopTimeoutMs: 50 };
    if (ownership) deps.tunOwnershipExe = 'C:\\Ember\\core\\firefox-vpn-tun.exe';
    return { svc: ws.createWinService(deps), calls };
  }
  {
    const { svc, calls } = fakeSvc({ state: 1 });
    const r = await svc.startService('FirefoxVPNTun', roots);
    check('A-M1 foreign stopped service never started',
      r.foreign === true && !calls.some((c) => c.includes(' start ')), JSON.stringify(r));
  }
  {
    const { svc, calls } = fakeSvc({ state: 4 });
    const r = await svc.stopService('FirefoxVPNTun', roots);
    check('A-M1 foreign running service never stopped',
      r.foreign === true && !calls.some((c) => c.includes(' stop ')), JSON.stringify(r));
    const rs = svc.stopServiceSync('FirefoxVPNTun', 1500, roots);
    check('A-M1 foreign sync-stop refused',
      rs.foreign === true && !calls.some((c) => c.includes('sync') && c.includes(' stop ')));
  }
  {
    const { svc, calls } = fakeSvc({ state: 1, binary: '"C:\\Program Files\\Ralysnd Ember\\TunService\\firefox-vpn-tun.exe"' });
    const r = await svc.startService('FirefoxVPNTun', roots);
    check('A-M1 Ember-owned service still starts (poll timeout named, start issued)',
      calls.some((c) => c.includes(' start ')), JSON.stringify(r));
  }
  /* Lane B CLI verdicts. */
  check('B parseOwnershipOutput reads JSON line',
    ws.parseOwnershipOutput('noise\n{"ownership":"legacy-ember","binary":"C:\\\\x.exe"}').ownership === 'legacy-ember');
  check('B parseOwnershipOutput garbage is null', ws.parseOwnershipOutput('nope') === null);
  {
    const { svc, calls } = fakeSvc({ state: 4, ownership: { v: 'foreign' } });
    const r = await svc.stopService('FirefoxVPNTun', roots);
    check('B CLI foreign: stop refused, no sc stop',
      r.foreign === true && !calls.some((c) => c.includes(' stop ')));
    check('B CLI consulted before stop', calls.some((c) => c.endsWith('ownership')));
  }
  {
    const { svc } = fakeSvc({ state: 4, ownership: { v: 'legacy-ember' },
      binary: '"C:\\Program Files\\Mozilla\\Firefox VPN\\firefox-vpn-tun.exe"' });
    check('B CLI legacy-ember is ours even outside JS roots',
      await svc.isEmberOwnedService('FirefoxVPNTun', roots) === true);
  }
  {
    const { svc, calls } = fakeSvc({ state: 4, ownership: 'garbage' });
    const r = await svc.stopService('FirefoxVPNTun', roots);
    check('B CLI unparseable fails closed (foreign)',
      r.foreign === true && !calls.some((c) => c.includes(' stop ')));
  }
  check('B main wires ownership CLI exe',
    /tunOwnershipExe: path\.join\(corePaths\.root, 'core', 'firefox-vpn-tun\.exe'\)/.test(mainSrc));
  check('A-M1 converge consults ownership (integration)',
    /isEmberOwnedService/.test(read('host/integration.js')) &&
    /foreign/.test(read('host/integration.js')));

  /* ---- A-M2: DevTools + app-lock source pins ---- */
  check('A-M2 both windows devTools:!app.isPackaged',
    (mainSrc.match(/devTools: !app\.isPackaged/g) || []).length >= 2);
  check('A-M2 packaged DevTools guard present',
    /function guardPackagedDevTools/.test(mainSrc) && /devtools-opened/.test(mainSrc));
  check('A-M2 gate runs before store load in boot',
    mainSrc.length > 0 &&
    appSrc.indexOf('await appLockGate();') < appSrc.indexOf('store = await storeGet();', appSrc.indexOf('async function boot()')));
  check('A-M2 renderer gate posts PIN to main, never reads hash',
    appSrc.includes("apiPost('/api/app-lock/unlock'") &&
    !/secretsGet\(APP_LOCK_PIN_KEY\)/.test(appSrc.slice(appSrc.indexOf('async function appLockGate'),
      appSrc.indexOf('/* ---------- backup / restore'))));

  /* ---- Low 1/3/4 source pins + Low 4 behaviour ---- */
  check('Low1 dnsProbe loopback-confined',
    /dnsProbe SOCKS host must be loopback/.test(mainSrc));
  check('Low3 flush generation re-check + sync rename',
    /renameSync/.test(mainSrc) && /flushSaveStateAsync2084/.test(mainSrc));
  const hop = eval('(function(){' + extractFn(mainSrc, 'fetchTextHostClass') +
    extractFn(mainSrc, 'fetchTextHopRefusal') + 'return fetchTextHopRefusal;})()');
  check('Low4 loopback same-origin allowed',
    hop(new URL('http://127.0.0.1:9090/connections'), 'loopback', 'http://127.0.0.1:9090') === null);
  check('Low4 loopback different port refused',
    hop(new URL('http://127.0.0.1:9999/connections'), 'loopback', 'http://127.0.0.1:9090') !== null);
  check('Low4 credential strip is origin-based',
    /parsed\.origin !== originalOrigin/.test(mainSrc));

  /* ---- Low 2: accumulator behaviour ---- */
  const acc = eval('(' + extractFn(mainSrc, 'createSocksHttpAccumulator').replace(/^function createSocksHttpAccumulator/, 'function') + ')');
  {
    const a = acc(0);
    a.push(Buffer.from('HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nhel'));
    const r = a.push(Buffer.from('lo'));
    const done = !!r;
    check('Low2 CL split across chunks', done && r.status === 200 && r.bytes === 5 && r.text === 'hello');
  }
  {
    const a = acc(0);
    a.push(Buffer.from('HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhel'));
    a.push(Buffer.from('lo\r'));
    const r = a.push(Buffer.from('\n0\r\n\r\n'));
    check('Low2 chunked split incl CRLF', r.status === 200 && r.bytes === 5 && r.text === 'hello', JSON.stringify(r));
  }
  {
    const a = acc(1024);
    a.push(Buffer.from('HTTP/1.1 200 OK\r\nContent-Length: 100000\r\n\r\n'));
    const r = a.push(Buffer.alloc(100000, 0x61));
    check('Low2 large body counted, text capped',
      r.bytes === 100000 && r.text.length <= 1024 && r.truncated === true, JSON.stringify({ b: r.bytes, t: r.text.length }));
  }
  {
    const a = acc(0);
    const r = a.push(Buffer.from('HTTP/1.1 204 No Content\r\n\r\n'));
    check('Low2 204 settles empty', r.status === 204 && r.bytes === 0);
  }
  {
    const a = acc(0);
    a.push(Buffer.from('HTTP/1.1 200 OK\r\nContent-Length: 10\r\n\r\nshort'));
    const r = a.end();
    check('Low2 truncated CL is an error', !!r.error, JSON.stringify(r));
  }
  check('Low2 no 128MiB cap / no per-chunk concat in socks path',
    !/128 \* 1024 \* 1024/.test(mainSrc.slice(mainSrc.indexOf('function socksHttpsGet'),
      mainSrc.indexOf('function socksHttpsGet') + 6000)));

  /* ---- Low 6/8 renderer pins ---- */
  check('Low6 lantern clear disabled + daemon-owned note',
    appSrc.includes('Clear (daemon-owned)') &&
    appSrc.includes('Ember does not clear it. Nothing was cleared.'));
  check('Low6 engine clear is in-memory only, no disk call',
    appSrc.includes('No log file on disk was touched.'));
  check('Low8 no truncated digest anywhere',
    !/digest\)\.slice\(0, 16\)/.test(appSrc) &&
    (appSrc.match(/SHA-256: ' \+ String\(/g) || []).length >= 2);
  check('Low8 dialog wraps long digest', /\.ember-dialog-msg\{[^}]*word-break:break-all/.test(cssSrc));

  /* ---- Lane B adopted Mozilla + dashboard text ---- */
  const driverSrc = read('host/mozilla-arman-driver.js');
  check('B adopted core exitCore + 409 powered_off as stopped',
    /ADOPTED core/.test(driverSrc) && /powered_off/.test(driverSrc) && /statusCode === 409/.test(driverSrc));
  {
    const { MozillaCoreProcess } = require(path.join(hostDir, 'mozilla-arman-driver'));
    const proc = new MozillaCoreProcess({ log: () => {} });
    let exited = 0;
    await proc.stop({ exitCore: async () => { exited++; return { exiting: true }; } });
    check('B adopted stop calls exitCore with no child', exited === 1);
    /* REPAIR 2093 (M3): REAL Go payload — dashboard_api.go
     * handleAppExit's exact 409 body over a real HTTP server
     * through the driver's real _json. The old invented
     * `new Error('powered_off')` fixture is what let the
     * message-regex contract ship broken. */
    const http2093 = require('http');
    const { MozillaCoreApi } = require(path.join(hostDir, 'mozilla-arman-driver'));
    const srv2093 = http2093.createServer((req, res) => {
      res.writeHead(409, { 'content-type': 'application/json' });
      res.end(JSON.stringify({ exiting: false, powered_off: true,
        error: 'the proxy is off, but this copy is not hosted by the tray or ' +
          'the desktop app; stop it where it runs (its terminal, or systemd)' }));
    });
    await new Promise((r) => srv2093.listen(0, '127.0.0.1', r));
    try {
      const api2093 = new MozillaCoreApi(
        { baseUri: 'http://127.0.0.1:' + srv2093.address().port, token: 't' });
      await proc.stop(api2093);
      check('B adopted stop treats real Go 409 powered_off body as stopped', true);
    } finally { await new Promise((r) => srv2093.close(r)); }
    let threw = false;
    try { await proc.stop({ exitCore: async () => { const e = new Error('no'); e.statusCode = 500; throw e; } }); }
    catch { threw = true; }
    check('B adopted stop throws other refusals', threw);
  }
  check('B dashboard password text is 12',
    fs.readFileSync(path.join(electronDir, '..', 'core/internal/service/web/index.html'), 'utf8')
      .includes('at least 12 characters'));

  /* ---- A-M2/Low5: real http-api server ---- */
  const { createHttpApi } = require(path.join(hostDir, 'http-api'));
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2092-'));
  fs.writeFileSync(path.join(tmp, 'index.html'), '<html>ember</html>');
  let locked = true;
  const deps = { log: { log: () => {} }, rendererDir: tmp,
    portFilePath: path.join(tmp, 'api.json'),
    appLock: { isLocked: () => locked,
      status: () => ({ armed: true, locked, error: null, retryAfterMs: 0 }),
      unlock: (pin) => pin === '1234' ? (locked = false, { unlocked: true })
        : { unlocked: false, error: 'Wrong PIN — try again.' } } };
  const needNames = [...read('host/http-api.js').matchAll(/needFn\('([A-Za-z]+)'\)/g)].map((m) => m[1]);
  for (const n of new Set(needNames)) deps[n] = async () => ({});
  deps.meta = async () => ({ version: 'test' });
  deps.storeGet = async () => ({ settings: {} });
  deps.secretGet = async () => 'SECRET-VALUE';
  const api = createHttpApi(deps);
  const { port } = await api.start();
  const req = (method, p, { cookie, body, raw } = {}) => new Promise((resolve, reject) => {
    const data = raw != null ? raw : body != null ? JSON.stringify(body) : null;
    const r = http.request({ host: '127.0.0.1', port, path: p, method,
      headers: { host: '127.0.0.1:' + port, origin: 'http://127.0.0.1:' + port,
        ...(cookie ? { cookie } : {}),
        ...(data != null ? { 'content-type': 'application/json',
          'content-length': Buffer.byteLength(data) } : {}) } }, (res) => {
      const chunks = [];
      res.on('data', (c) => chunks.push(c));
      res.on('end', () => resolve({ status: res.statusCode, headers: res.headers,
        text: Buffer.concat(chunks).toString('utf8') }));
    });
    r.on('error', reject);
    if (data != null) r.write(data);
    r.end();
  });
  try {
    const boot = await req('GET', api.bootstrapPath());
    const cookie = String((boot.headers['set-cookie'] || [''])[0]).split(';')[0];
    check('A-M2 bootstrap cookie issued', cookie.includes('='));
    const st = await req('GET', '/api/app-lock/status', { cookie });
    check('A-M2 status allowed while locked', st.status === 200 && /"locked":true/.test(st.text), st.text);
    const meta = await req('GET', '/api/meta', { cookie });
    check('A-M2 meta allowed while locked', meta.status === 200);
    const sec = await req('GET', '/api/secrets/appLockPinHash', { cookie });
    check('A-M2 secrets refused 423 while locked',
      sec.status === 423 && !sec.text.includes('SECRET-VALUE'), sec.status + ' ' + sec.text);
    const store = await req('GET', '/api/store', { cookie });
    check('A-M2 store refused 423 while locked', store.status === 423);
    const wrong = await req('POST', '/api/app-lock/unlock', { cookie, body: { pin: '0000' } });
    check('A-M2 wrong PIN stays locked', /Wrong PIN/.test(wrong.text) && locked === true);
    /* Low 5: multi-byte UTF-8 PIN body survives; >8MiB refused. */
    const big = await req('POST', '/api/app-lock/unlock',
      { cookie, raw: '{"pin":"' + 'é'.repeat(5 * 1024 * 1024) + '"}' }).catch((e) => ({ status: 0, text: String(e) }));
    check('Low5 body over 8MiB byte cap refused',
      big.status === 400 || big.status === 0, String(big.status));
    const okPin = await req('POST', '/api/app-lock/unlock', { cookie, body: { pin: '1234' } });
    check('A-M2 correct PIN unlocks', /"unlocked":true/.test(okPin.text) && locked === false);
    const sec2 = await req('GET', '/api/secrets/whatever', { cookie });
    check('A-M2 secrets answer after unlock', sec2.status === 200, String(sec2.status));
    /* WS upgrade refused while locked. */
    locked = true;
    const wsStatus = await new Promise((resolve) => {
      const sock = net.connect(port, '127.0.0.1', () => {
        sock.write('GET /api/events HTTP/1.1\r\nHost: 127.0.0.1:' + port +
          '\r\nOrigin: http://127.0.0.1:' + port +
          '\r\nUpgrade: websocket\r\nConnection: Upgrade' +
          '\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' +
          '\r\nSec-WebSocket-Version: 13\r\nCookie: ' + cookie + '\r\n\r\n');
      });
      let buf = '';
      sock.on('data', (d) => { buf += d; if (buf.includes('\r\n')) { sock.destroy(); resolve(buf.split('\r\n')[0]); } });
      sock.on('error', () => resolve(buf.split('\r\n')[0] || 'error'));
      setTimeout(() => { sock.destroy(); resolve(buf.split('\r\n')[0] || 'timeout'); }, 3000);
    });
    check('A-M2 WS upgrade refused while locked', !/101/.test(wsStatus), wsStatus);
    locked = false;
  } finally {
    await api.stop();
    fs.rmSync(tmp, { recursive: true, force: true });
  }
  check('Low5 WS sweep + revalidation present',
    /sweepWsClients/.test(read('host/http-api.js')) && /wsClientAuthValid/.test(read('host/http-api.js')));

  console.log('\nrepair2092-laneA: ' + pass + ' pass, ' + fail + ' fail');
  process.exit(fail ? 1 : 0);
}
main().catch((e) => { console.error(e); process.exit(1); });
