'use strict';
/* REPAIR 2090 — regression locks for the scan-2026-12-17 repair
 * (Electron lanes ed2c9da..3dfbbb5 + lane-3 finish): updater
 * asset-name/build/digest handling, perf poll census fixes, and
 * the 2090 stamps. Updater helpers are extracted VERBATIM from
 * main.js and driven; the rest are source pins for shapes the
 * stub suites cannot reach without a window. */
const fs = require('fs');
const path = require('path');

let pass = 0, fail = 0;
function check(name, cond, extra) {
  if (cond) { pass++; console.log('  ok   ' + name); }
  else { fail++; console.log('  FAIL ' + name + (extra ? ' :: ' + extra : '')); }
}
const electronDir = path.join(__dirname, '..');
const root = path.join(electronDir, '..');
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8').replace(/\r\n/g, '\n');
const mainSrc = read('electron/main.js');
const appSrc = read('electron/renderer/app.js');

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
const sandbox = {};
new Function('exports',
  extractFn(mainSrc, 'parseSemver') + '\n' +
  extractFn(mainSrc, 'parseCurrentVersion') + '\n' +
  extractFn(mainSrc, 'isNewerVersion') + '\n' +
  extractFn(mainSrc, 'windowsAssetVersion') + '\n' +
  extractFn(mainSrc, 'windowsAssetBuild') + '\n' +
  extractFn(mainSrc, 'updateAssetDigest') + '\n' +
  'exports.windowsAssetVersion = windowsAssetVersion;' +
  'exports.windowsAssetBuild = windowsAssetBuild;' +
  'exports.updateAssetDigest = updateAssetDigest;' +
  'exports.isNewerVersion = isNewerVersion;')(sandbox);
const { windowsAssetVersion, windowsAssetBuild, updateAssetDigest, isNewerVersion } = sandbox;

/* Updater: the real asset name carries -b<build> (the old regex
 * never matched it, so channel updates were invisible). */
check('updater: real -b2090 asset name parses version',
  windowsAssetVersion('Ralysnd-Ember-2.2.0-b2090-Windows-Setup-x64.exe') === '2.2.0');
check('updater: real -b2090 asset name parses build',
  windowsAssetBuild('Ralysnd-Ember-2.2.0-b2090-Windows-Setup-x64.exe') === 2090);
check('updater: legacy no-build asset name still parses',
  windowsAssetVersion('Ralysnd-Ember-2.2.0-Windows-Setup-x64.exe') === '2.2.0' &&
  windowsAssetBuild('Ralysnd-Ember-2.2.0-Windows-Setup-x64.exe') === null);
check('updater: inner installer is not the offered asset',
  windowsAssetVersion('Ralysnd-Ember-2.2.0-b2090-Windows-Setup-x64-inner.exe') === null);
check('updater: foreign/Android assets never parse',
  windowsAssetVersion('Ralysnd-Ember-2.2.0-b2090-Android.apk') === null &&
  windowsAssetVersion('Setup.exe') === null);
check('updater: CURRENT_BUILD pinned 2090 in main.js',
  /const CURRENT_BUILD = 2090;/.test(mainSrc));
check('updater: newer build at same version is an update (source shape)',
  /assetBuild > CURRENT_BUILD/.test(mainSrc) &&
  /windowsAssetVersion\(a\.name\)/.test(mainSrc));
check('updater: digest well-formed passes through',
  updateAssetDigest({ digest: 'sha256:' + 'a'.repeat(64) }) === 'a'.repeat(64));
check('updater: absent digest is null, never invented',
  updateAssetDigest({}) === null && updateAssetDigest({ digest: '' }) === null);
check('updater: malformed digest refuses (false)',
  updateAssetDigest({ digest: 'sha256:xyz' }) === false &&
  updateAssetDigest({ digest: 'md5:' + 'a'.repeat(32) }) === false);
check('updater: malformed digest refuses the offer in checkUpdates',
  /digest === false/.test(mainSrc) && /digest is malformed/.test(mainSrc));
check('updater: version guard unchanged (downgrade never offered)',
  isNewerVersion('v2.1.9', '2.2.0') === false && isNewerVersion('v2091-windows', '2.2.0') === false);

/* Perf census fixes (lane 3): hidden-window polls. */
check('perf: Lantern live poll is visibility-paused (telemetryEvery)',
  /lanternLiveTimer = telemetryEvery\(tick, 2000\)/.test(appSrc) &&
  !/lanternLiveTimer = setInterval/.test(appSrc));
const mozSrc = read('electron/renderer/mozilla-arman-controller.js');
check('perf: Mozilla status poll skips hidden window (explicit refresh untouched)',
  /document\.hidden\) return;/.test(mozSrc) &&
  /async refresh\(\{ accountsToo/.test(mozSrc));
check('perf: 1 s clock writes textContent only on change',
  /if \(t\.textContent !== clockTxt\) t\.textContent = clockTxt;/.test(appSrc));

/* Stamps 2090 everywhere pinned. */
check('stamps: app rail/footer/report 2090',
  appSrc.includes('v2090') && appSrc.includes('BUILD 2090</div>') &&
  appSrc.includes("lines.push('Build: 2090')"));
const tpl = read('electron/renderer/templates.json');
check('stamps: templates 2090, no 2089 stamp left',
  tpl.includes('v2090') && tpl.includes('BUILD 2090') && !tpl.includes('2089'));
check('stamps: ps1 default + workflow x3 are 2090',
  read('scripts/build-windows.ps1').includes('$BuildNumber = 2090') &&
  (read('.github/workflows/windows.yml').match(/-BuildNumber 2090/g) || []).length === 3);
check('stamps: host-log export + subscription UA 2090',
  (read('electron/host/host-log.js').match(/Build: 2090/g) || []).length >= 2 &&
  read('electron/host/v2ray-manager.js').includes('Ralysnd-Ember/2090'));
check('suite registered in ps1 + runner',
  read('scripts/build-windows.ps1').includes("'repair2090-stub-test.cjs'") &&
  read('electron/tools/run-stub-suites.cjs').includes("'repair2090-stub-test.cjs'"));

console.log(`\nrepair2090: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
