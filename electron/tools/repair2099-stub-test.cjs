'use strict';
/* BUILD 2099 — hang / UI smoothness / install speed locks.
 * Behavioural: the REAL secretGetMany sliced out of main.js runs
 * over 5,000 vault entries; event-loop lag is measured while it
 * decrypts (the old shape: 5,000 sequential HTTP round-trips +
 * synchronous decrypts before first paint). */
const fs = require('fs');
const path = require('path');
const ROOT = path.join(__dirname, '..');
const REPO = path.join(ROOT, '..');
const src = (rel) => fs.readFileSync(path.join(ROOT, rel), 'utf8');
const rsrc = (rel) => fs.readFileSync(path.join(REPO, rel), 'utf8');
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) { pass++; console.log('ok   ' + name); } else { fail++; console.log('FAIL ' + name); } };

const main = src('main.js');
const app = src('renderer/app.js');
const css = src('renderer/app.css');
const http = src('host/http-api.js');
const iss = rsrc('app/windows/installer/firefox-vpn.iss');
const wiz = rsrc('app/windows/installer/wizard/main_windows.go');

/* Hang root cause 1: sequential per-profile vault reads at boot. */
ok(app.includes("secretsGetMany(credRefs)") && app.includes("'/api/secrets/bulk-get'"),
  'hang: boot rehydration is ONE bulk vault read');
ok(http.includes("'bulk-get'") && http.includes("needFn('secretGetMany')"),
  'hang: bulk-get route wired');
ok(main.includes('async function secretGetMany') && main.includes('setImmediate'),
  'hang: main decrypts in yielding slices');
ok(app.includes('merged2099 % 512'),
  'hang: renderer merge loop yields');

/* UI smoothness. */
ok(app.includes('roots2099') && app.includes('a11yRoots2099'),
  'ui: async paints decorate only added subtrees');
ok(css.includes('content-visibility:auto'),
  'ui: off-screen list rows skip layout/paint');

/* Install speed. */
ok(iss.includes('Compression=lzma2/fast') && iss.includes('SolidCompression=no') && !iss.includes('Compression=lzma2/ultra64'),
  'install: lzma2/fast + non-solid (2101 install speed), ultra64 gone');
ok(wiz.includes('payloadReady') && wiz.includes('go func()') &&
   wiz.includes('extraction runs in the'),
  'install: payload extraction in background, window first');
ok(wiz.includes('wz.mapURI = "map.png"') && wiz.includes('mapWritten'),
  'install: wizard map is a sibling file, not per-page base64');
ok(wiz.includes('finalPayloadDir') && wiz.includes('payloadDone'),
  'install: cleanup waits for extraction (no leaves-behind)');

(async () => {
  /* Behavioural: slice the real secretGetMany out of main.js. */
  const start = main.indexOf('async function secretGetMany');
  const end = main.indexOf('\nfunction secretSet(', start);
  ok(start > 0 && end > start, 'hang: secretGetMany slice found');
  const body = main.slice(start, end);
  const N = 5000;
  const vault = {};
  for (let i = 0; i < N; i++) vault['cred:p' + i] = Buffer.from('secret-' + i).toString('base64');
  vault['cred:bad'] = '!!!not-base64-plaintext!!!';
  const readSecrets = () => vault;
  const safeStorage = {
    decryptString(buf) {
      /* Simulate DPAPI cost: ~0.05 ms busy work per entry. */
      const t = Date.now(); while (Date.now() - t < 0.05) {}
      const s = buf.toString('utf8');
      if (!s.startsWith('secret-')) throw new Error('decrypt failed');
      return s;
    },
  };
  const secretGetMany = eval('(function(readSecrets, safeStorage){ return ' +
    body.replace('async function secretGetMany', 'async function') + '; })(readSecrets, safeStorage)');
  const keys = [];
  for (let i = 0; i < N; i++) keys.push('cred:p' + i);
  keys.push('cred:bad', 'cred:missing');
  /* Measure worst event-loop lag during the bulk read. */
  let maxLag = 0, last = Date.now();
  const probe = setInterval(() => {
    const now = Date.now();
    maxLag = Math.max(maxLag, now - last - 5);
    last = now;
  }, 5);
  const t0 = Date.now();
  const r = await secretGetMany(keys);
  const elapsed = Date.now() - t0;
  clearInterval(probe);
  ok(r.values['cred:p0'] === 'secret-0' && r.values['cred:p4999'] === 'secret-4999',
    'hang: bulk values correct at both ends');
  ok(r.values['cred:missing'] === null && !r.errors['cred:missing'],
    'hang: missing key is null, not an error');
  ok(r.values['cred:bad'] === null && !!r.errors['cred:bad'],
    'hang: undecryptable key named in errors, others still returned');
  console.log('     bulk 5002 keys: ' + elapsed + ' ms total, max event-loop lag ' + maxLag + ' ms');
  ok(maxLag < 50, 'hang: main thread never blocked >= 50 ms during bulk decrypt');
  let threw = false;
  try { await secretGetMany('nope'); } catch { threw = true; }
  ok(threw, 'hang: non-array keys rejected');

  console.log('\nrepair2099: ' + pass + ' pass, ' + fail + ' fail');
  process.exit(fail ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
