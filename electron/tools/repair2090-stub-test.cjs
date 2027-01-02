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
check('updater: CURRENT_BUILD single-sourced from package.json emberBuild [2095]',
  /const CURRENT_BUILD =/.test(mainSrc) && mainSrc.includes('.emberBuild'));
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
  isNewerVersion('v2.1.9', '2.2.0') === false && isNewerVersion('v2095-windows', '2.2.0') === false);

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

/* Stamps 2094 everywhere pinned [re-pinned REPAIR 2094]. */
check('stamps: app rail/footer/report 2099',
  appSrc.includes('BUILD 2109') && appSrc.includes('BUILD 2109</div>') &&
  appSrc.includes("lines.push('Build: 2109')"));
const tpl = read('electron/renderer/templates.json');
check('stamps: templates 2099, no 2093 stamp left',
  tpl.includes('BUILD 2109') && tpl.includes('BUILD 2109') && !tpl.includes('2093'));
check('stamps: ps1 default + workflow x3 are 2099',
  read('scripts/build-windows.ps1').includes('$BuildNumber = 2109') &&
  (read('.github/workflows/windows.yml').match(/-BuildNumber 2109/g) || []).length === 3);
check('stamps: host-log export + subscription UA 2099',
  (read('electron/host/host-log.js').match(/Build: 2109/g) || []).length >= 1 &&
  read('electron/host/v2ray-manager.js').includes('Ralysnd-Ember/2099'));
check('suite registered in ps1 + runner',
  read('scripts/build-windows.ps1').includes("'repair2090-stub-test.cjs'") &&
  read('electron/tools/run-stub-suites.cjs').includes("'repair2090-stub-test.cjs'"));

/* Residuals (rescan 2090): kill-switch pending arm at connect
 * start, token rotation, engine-config ACL, SOCKS auth proof. */
const integrationSrc = read('electron/host/integration.js');
const helperSrc = read('electron/host/killswitch-helper.js');
const httpApiSrc = read('electron/host/http-api.js');
check('killswitch: pending programs resolver exported (v2ray xray+singbox+ciadpi hop; mozilla core+donor faces+hop, REPAIR 2094 final4 L2)',
  /resolveKillSwitchPendingPrograms/.test(integrationSrc) &&
  /case 'v2ray': return killSwitchPrograms\(corePaths, \['xray', 'singbox', 'ciadpi'\]\);/.test(integrationSrc) &&
  /case 'mozilla': return killSwitchPrograms\(corePaths, \['mozillaCore', 'xray', 'singbox', 'ciadpi'\]\);/.test(integrationSrc));
check('killswitch: pending arm sends no ifindex (helper + integration)',
  /verb === 'arm-pending'/.test(helperSrc) &&
  /pending === true/.test(integrationSrc));
check('killswitch: renderer arms pending on in-flight words, full on Connected',
  appSrc.includes('killSwitchArm(eng, true)') &&
  appSrc.includes('isConnectedWord(word)) { killSwitchArm(eng)'));
check('killswitch: failed pending session releases, armed holds (phase tracked)',
  appSrc.includes("killSwitchPhase[eng] === 'pending'"));
check('token: host API token rotates with grace cookie re-issue',
  /15 \* 60 \* 1000/.test(httpApiSrc) &&
  /60 \* 1000/.test(httpApiSrc) &&
  /previousToken/.test(httpApiSrc));
/* CI 49993248750 (T12 engine-configs write false on Windows):
 * the icacls shape is GONE. Its grant syntax was legal, but
 * the current user was named USERDOMAIN\USERNAME (name→SID
 * lookup fails for AzureAD/Microsoft accounts and CI/service
 * contexts), /inheritance:r+/grant:r left other explicit
 * ACEs standing, the child's diagnostic was discarded — and
 * in the contract harness the sliced block referenced
 * module-scope os/require that were never passed, so icacls
 * never even ran. Pin the replacement: TokenUser SID +
 * protected-store SDDL exact DACL (SY+BA+user, OICI, FA,
 * D:P) + read-back verify + staged diagnostic refusal, and
 * main-blocks passing the REAL deps into the slice. */
const mainBlocksSrc = read('electron/tools/main-blocks.cjs');
check('engine config: ACL restricted before write, refuse on failure',
  /restrictEngineConfigDir/.test(mainSrc) &&
  /could not restrict the engine-configs folder ACL \[stage=/.test(mainSrc) &&
  /refusing to write a credential config there/.test(mainSrc));
check('engine config: no icacls spawn, no USERDOMAIN name lookup',
  !/'icacls\.exe'/.test(mainSrc) &&
  !/process\.env\.USERDOMAIN/.test(mainSrc) &&
  !/process\.env\.USERNAME/.test(mainSrc) &&
  !/os\.userInfo\(\)/.test(mainSrc));
check('engine config: TokenUser SID + exact SDDL DACL + read-back verify',
  /probeTokenUserSid\(\)/.test(mainSrc) &&
  /isUserSid\(userSid\)/.test(mainSrc) &&
  mainSrc.includes("'D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;FA;;;' + userSid + ')'") &&
  /protector\.applySddl\(dir, sddl\)/.test(mainSrc) &&
  /protector\.verifyProtected\(dir\)/.test(mainSrc) &&
  mainSrc.includes("fail('token-user-sid'") &&
  mainSrc.includes("fail('apply-sddl'") &&
  mainSrc.includes("fail('verify'"));
check('engine config: contract harness passes the real ACL deps into the slice',
  mainBlocksSrc.includes("require('../host/host-log')") &&
  mainBlocksSrc.includes("require('../host/protected-store')") &&
  /'probeTokenUserSid', 'isUserSid', 'createProtector'/.test(mainBlocksSrc));
/* CI 49976689079: no sync spawn (fix2050 §I sync-spawn audit)
 * — writeEngineConfig is async, awaits the ACL promise before
 * writing, and main.js carries no sync spawn. */
check('engine config: ACL awaited before write, no sync spawn in main.js',
  /async function writeEngineConfig\(opts\)/.test(mainSrc) &&
  /await restrictEngineConfigDir\(dir\);/.test(mainSrc) &&
  !/\b(?:spawnSync|execSync|execFileSync)\s*\(/.test(mainSrc));
check('socks auth: proof clients offer RFC1929 with Mozilla login from config',
  /mozillaSocksAuthForPort/.test(mainSrc) &&
  (mainSrc.match(/Buffer\.from\(\[5, 2, 0, 2\]\)/g) || []).length === 2);
check('owner-held: Account Poster rows present as real dialogs (decision named in report)',
  appSrc.includes('poster-acctrow') && appSrc.includes('Licences') &&
  appSrc.includes('No telemetry'));

console.log(`\nrepair2090: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
