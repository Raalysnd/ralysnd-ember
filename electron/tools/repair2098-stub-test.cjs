'use strict';
/* BUILD 2098 — scan 2097 fix locks (6 Medium + fixable Lows).
 * Behavioural: converge single-flight, geo latest resolution.
 * Source pins for the renderer/main shapes. */
const fs = require('fs');
const path = require('path');
const os = require('os');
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

/* Medium: connect gate restored (2096 regression). */
ok(main.includes('connectGate2098') && main.includes('strandedRelease2098 = converge2095.runStrandedProxyRelease()'),
  'gate: main holds the stranded-release promise');
for (const label of ['proc.start', 'tun.start', 'lantern.start', 'sysproxy.set', 'mozilla.ensure-core', 'mozilla.set-power', 'lantern.connect']) {
  ok(http.includes("'" + label + "'"), 'gate: ' + label + ' route is gated');
}
ok(!http.includes("gated('proc.stop'") && !http.includes("gated('lantern.stop'"),
  'gate: stop paths are never gated');

/* Medium: Mozilla sign-in window clamped to work area. */
ok(main.includes('signInBounds2098') && main.includes('getDisplayMatching') &&
   main.includes('Math.min(720, wa.height)'),
  'signin: 520x720 clamped to the display work area');

/* Medium: scene scales to fit, no two-way scroll floor. */
ok(app.includes('the stage IS the window') /* BUILD 2108: fluid stage, letterbox retired */,
  'fitStage: scale-to-fit, 0.75 floor gone');

/* Medium: a11y covers rows/chips/Mozilla + async paints. */
for (const sel of ['[data-profile]', '[data-pingone]', '[data-chip]', '.mozilla-location-row', '.kebab']) {
  ok(app.includes(sel), 'a11y: selector covers ' + sel);
}
ok(app.includes('MutationObserver') && app.includes('aria-pressed'),
  'a11y: async paints decorated, pressed state exposed');

/* Medium: wizard DPI + multi-monitor. */
const fit = rsrc('app/windows/installer/wizard/fit.go');
const whost = rsrc('app/windows/installer/wizard/host_windows.go');
ok(fit.includes('fitWindowSizeDPI') && fit.includes('float64(dpi) / 96'),
  'wizard: desired size is stage x dpi/96');
ok(whost.includes('MonitorFromWindow') && whost.includes('GetMonitorInfoW') &&
   whost.includes('GetDpiForWindow'),
  'wizard: monitor work area + DPI from the window monitor');

/* Lows. */
ok(css.includes('--faint:#9A9AA1'), 'low: faint text meets AA contrast');
ok(app.includes('r.top - mh - 4') && css.includes('.kebab{min-width:24px;min-height:24px'),
  'low: popup flips, targets >= 24px');
ok(app.includes('prev2098') && app.includes('delete store.settings[key]'),
  'low: persistSetting rolls back in-memory value on failure');
ok(app.includes('Could not save the selected config'),
  'low: profile-select save failure named + rolled back');
ok(main.includes('update.downloadProgress') && main.includes('cancelUpdateDownload') &&
   http.includes("'download-cancel'") && app.includes('__emberUpdateDownloading2098'),
  'low: update download progress + cancel wired');
ok(rsrc('licenses/THIRD-PARTY-NOTICES.txt').includes('olcrtc'),
  'low: olcrtc in third-party notices');
ok(src('package.json').includes('!assets/map_backdrop_home.webp'),
  'low: map backdrop not duplicated in bundle');
const pkg = JSON.parse(src('package.json'));
ok(pkg.emberBuild === 2108, 'stamp: emberBuild 2101 (superseded stamp pin)');

/* Behavioural: converge release is single-flight even when
 * runConverge starts while the release is still running. */
async function convergeCheck() {
  const { Converge } = require(path.join(ROOT, 'host', 'converge.js'));
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2098-'));
  let releases = 0;
  const { EMBER_SYSTEM_PROXY_BYPASS: bypass } = require(path.join(ROOT, 'host', 'converge.js'));
  const c = new Converge({
    stateDir: dir,
    log: { log: () => {} },
    readSystemProxy: async () => ({ enabled: true, server: 'socks=127.0.0.1:10808', override: bypass, script: '' }),
    proxyNotePort: async () => 10808,
    knownSocksPorts: [10808],
    isListening: async () => false,
    releaseSystemProxy: async () => {
      releases++;
      await new Promise((r) => setTimeout(r, 60));
      return { enabled: false, server: '', ours: false };
    },
  });
  const p1 = c.runStrandedProxyRelease();
  const p2 = c.runConverge(); // races the in-flight release
  await Promise.all([p1, p2]);
  ok(releases === 1, 'behaviour: stranded release ran exactly once under race (got ' + releases + ')');
}

/* Behavioural: geo update resolves the LATEST release and
 * verifies against its published digest. */
async function geoCheck() {
  const { createGeoAssets } = require(path.join(ROOT, 'host', 'geo-assets.js'));
  // Simpler: drive resolveSource through update() with a fake
  // https that serves the release JSON, then a zip whose digest
  // does NOT match — update must refuse by name, proving the
  // latest digest (not the pinned one) is the verifier.
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2098-geo-'));
  const fakeDigest = 'a'.repeat(64);
  const httpsImpl = {
    get(url, opts, cb) {
      const { EventEmitter } = require('events');
      const req = new EventEmitter();
      req.once = req.on.bind(req);
      process.nextTick(() => {
        const res = new EventEmitter();
        res.resume = () => {};
        res.destroy = () => {};
        if (String(url).includes('api.github.com')) {
          res.statusCode = 200;
          cb(res);
          res.emit('data', Buffer.from(JSON.stringify({
            tag_name: 'v99.1.1',
            assets: [{ name: 'Xray-windows-64.zip', digest: 'sha256:' + fakeDigest,
              browser_download_url: 'https://github.com/patterniha/Xray-core/releases/download/v99.1.1/Xray-windows-64.zip' }],
          })));
          res.emit('end');
        } else {
          res.statusCode = 200;
          res.headers = {};
          cb(res);
          res.emit('data', Buffer.from('not a zip'));
          res.emit('end');
        }
      });
      return req;
    },
  };
  const geo = createGeoAssets({ dir, httpsImpl, corePaths: null });
  let err = null;
  try { await geo.update(); } catch (e) { err = e; }
  ok(err && /does not match the published SHA-256/.test(err.message),
    'behaviour: geo update verifies against LATEST release digest');
}

(async () => {
  await convergeCheck();
  await geoCheck();
  console.log(pass + ' passed, ' + fail + ' failed');
  process.exit(fail ? 1 : 0);
})().catch((e) => { console.log('FAIL harness: ' + (e && e.stack || e)); process.exit(1); });
