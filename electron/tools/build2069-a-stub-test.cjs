'use strict';
/* BUILD 2069 Worker A regression locks — packaged-layout audit
 * + owner-PC 2068 failures (Mozilla session reset ~2 s after a
 * passed test, dashboard 10821 dead / CONNECTING hang, V2Ray +
 * Lantern regression). Models the installed layout
 * (C:\Program Files\Ralysnd Ember, spaces, engine folders beside
 * the exe, user-data beside the exe, cwd elsewhere) that CI's
 * spaceless staging root never exercised.
 * Run: node electron/tools/build2069-a-stub-test.cjs */
const fs = require('fs');
const path = require('path');
const ROOT = path.join(__dirname, '..');
const REPO = path.join(ROOT, '..');
let pass = 0, fail = 0;
function check(name, cond, detail) {
  if (cond) { pass++; console.log('PASS ' + name); }
  else { fail++; console.log('FAIL ' + name + (detail ? ' — ' + detail : '')); }
}
const src = (p) => fs.readFileSync(path.join(ROOT, p), 'utf8');
const ctrl = src('renderer/controllers.js');
const driver = src('host/mozilla-arman-driver.js');
const httpApi = src('host/http-api.js');
const tunMgr = src('host/tun-manager.js');
const integration = src('host/integration.js');
const procMgr = src('host/proc-manager.js');
const v2mgr = src('host/v2ray-manager.js');

/* --- packaged layout: core-paths under a spaced install root --- */
const { createCorePaths } = require(path.join(ROOT, 'host/core-paths.js'));
const install = 'C:\\Program Files\\Ralysnd Ember';
const cp = createCorePaths(install);
check('packaged xray path beside exe, spaces intact',
  cp.path('xray').endsWith(path.join('xray', 'xray.exe')) && cp.path('xray').includes('Ralysnd Ember'), cp.path('xray'));
check('packaged mozilla core path beside exe',
  cp.path('mozillaCore').endsWith(path.join('core', 'firefox-vpn-core.exe')));
check('packaged lanternd path beside exe',
  cp.path('lanternd').endsWith(path.join('lantern', 'lanternd.exe')));
check('packaged sing-box path beside exe',
  cp.path('singbox').endsWith(path.join('singbox', 'sing-box.exe')));

/* --- Mozilla core-TUN (arman shape), no bridge around proxy core --- */
const mozStart = ctrl.indexOf('async _trafficProofConnect()');
const mozEnd = ctrl.indexOf('async _waitCoreTunOn()', mozStart);
const moz = ctrl.slice(mozStart, mozEnd);
check('Mozilla TUN mode: service-start before mode tun',
  moz.indexOf("svc('tun.service-start'") >= 0 &&
  moz.indexOf("svc('tun.service-start'") < moz.indexOf("setSystemProxy('tun')"));
check('Mozilla TUN mode: tun-settings (programs+mtu) before mode tun',
  moz.indexOf('/api/mozilla/tun-settings') >= 0 &&
  moz.indexOf('/api/mozilla/tun-settings') < moz.indexOf("setSystemProxy('tun')"));
check('Mozilla TUN mode: app exe in skip programs (sign-in view)',
  moz.includes("'Ralysnd Ember.exe'"));
check('Mozilla TUN mode: waits core tun on before proof',
  moz.indexOf('_waitCoreTunOn()') > moz.indexOf("setSystemProxy('tun')"));
check('Mozilla bridge TUN only for per-app include (no core equivalent)',
  moz.includes("perApp.mode === 'include'") &&
  moz.indexOf("svc('tun.start'") < moz.indexOf("svc('tun.service-start'"));
/* REPAIR 2094 (audit H1, re-pinned final4 L1): the old pin
 * ("proxy mode clears stale mode=tun", keyed on a BUILD 2069
 * comment string) described the pre-H1 shape, where Proxy mode
 * only cleared the core mode and captured nothing. Intentional
 * behavior now: TUN mode clears a stale mode first (BUILD 2083
 * M2, inside the TUN branch, before service-start), and Proxy
 * mode drives mode "set" fail-closed instead of clearing. */
check('Mozilla TUN mode clears stale system-proxy mode before service-start',
  moz.includes('a crashed/failed TUN session') &&
  moz.indexOf("setSystemProxy('clear')") >= 0 &&
  moz.indexOf("setSystemProxy('clear')") < moz.indexOf("svc('tun.service-start'"));
check('Mozilla proxy mode sets (not clears) the core system-proxy mode, fail-closed',
  moz.includes('if (this._connectProxyMode)') &&
  moz.indexOf("setSystemProxy('set')") > moz.indexOf('if (this._connectProxyMode)') &&
  moz.includes('refusing to show Connected') &&
  !moz.slice(moz.indexOf('if (this._connectProxyMode)')).includes("setSystemProxy('clear')"));
check('Mozilla core-TUN teardown: mode clear + service-stop (leaves-behind)',
  ctrl.includes('async _coreTunDown()') &&
  ctrl.indexOf("setSystemProxy('clear')") < ctrl.indexOf("svc('tun.service-stop'"));
check('host tun service verbs wired end to end',
  tunMgr.includes('async serviceStart()') && tunMgr.includes('async serviceStop()') &&
  integration.includes("'tun.service-start'") && integration.includes("'tun.service-stop'") &&
  httpApi.includes("['api', 'tun', 'service-start']") &&
  ctrl.includes("case 'tun.service-start'"));
check('tun-settings route fences renderer to programs+mtu merge',
  httpApi.includes("['api', 'mozilla', 'tun-settings']") &&
  httpApi.includes('config.tun.programs = clean.map') &&
  httpApi.includes('bad program name') && httpApi.includes('bad MTU'));

/* --- Mozilla acceptance: no raw fetch error, no CONNECTING hang --- */
check('dashboard-dead error is named/human, raw detail kept on .detail',
  driver.includes('The Mozilla core did not answer on its local dashboard') &&
  !driver.includes('super(detail ? `${problem}: ${detail}` : problem)'));
check('proof fails fast on dead dashboard (5 misses, named)',
  ctrl.includes('dashboardMisses >= 5') &&
  ctrl.includes('The Mozilla core stopped answering during connect'));
check('_moveApi actually moves (search above current port)',
  driver.includes('cur + 1') && driver.includes('cur >= 65535')); // adversarial F4 overflow guard

/* --- V2Ray/sing-box TUN-first (v2rayNG shape) --- */
const attStart = ctrl.indexOf('BUILD 2069 (owner PC 2068; v2rayNG/PattNG shape)');
const att = ctrl.slice(attStart, attStart + 5200);
check('ProcEngine TUN rises before core spawn',
  att.indexOf("svc('tun.start'") >= 0 &&
  att.indexOf("svc('tun.start'") < att.indexOf("svc('proc.start'"));
check('ProcEngine proofs after spawn (SOCKS, extra, through-TUN)',
  att.indexOf('waitSocksAnswer') > att.indexOf("svc('proc.start'") &&
  att.indexOf('opts.tunProof()') > att.indexOf('opts.extraProof()'));

/* --- packaged cwd: engine folder, never inherited --- */
check('proc spawn cwd defaults to engine folder',
  procMgr.includes('cwd: spec.workDir || path.dirname(resolved.exePath)'));
check('config ping + validate spawn cwd is engine folder',
  (v2mgr.match(/cwd: require\('path'\)\.dirname\(exe\)/g) || []).length === 2);

/* --- Lantern pre-2064 working lane restored, direct evidence kept --- */
const vStart = ctrl.indexOf('function normalizeExitIp');
const vEnd = ctrl.indexOf('async function systemExitIps', vStart);
const { lanternProofVerdict: verdict } =
  eval(ctrl.slice(vStart, vEnd) + ';({ lanternProofVerdict })');
check('Lantern no-baseline + exit fetch ok -> pass (pre-2064 lane)',
  verdict({ fetchOk: true, baselineIps: { probed: [] }, exitIps: { 4: '198.51.100.9' } }).ok === true);
check('Lantern unchanged paired exit -> still fail (direct evidence)',
  verdict({ fetchOk: true, baselineIps: { 4: '203.0.113.7', probed: [] },
    exitIps: { 4: '203.0.113.7' } }).ok === false);
check('Lantern fetch failed -> still fail',
  verdict({ fetchOk: false, baselineIps: { probed: [] }, exitIps: { 4: '198.51.100.9' } }).ok === false);

/* --- wintun.dll beside installed TUN service --- */
const svcGo = fs.readFileSync(path.join(REPO,
  'core/internal/tunservice/service_windows.go'), 'utf8');
check('Install copies wintun.dll beside installed service',
  svcGo.includes('filepath.Join(dir, "wintun.dll")') &&
  svcGo.includes('wintun.dll must sit beside the INSTALLED service') &&
  // REPAIR 2091: the exact bytes verified are the bytes
  // installed (probe inside the ACL-locked folder), and an
  // already-installed copy is verified too.
  svcGo.includes('verifyAuthenticode(probe)') &&
  svcGo.includes('the installed wintun.dll is not properly signed'));

check('variant-analysis: geo-assets + mozilla driver spawns carry engine-folder cwd',
  src('host/geo-assets.js').includes('cwd: pathImpl.dirname(exe)') &&
  driver.includes("cwd: require('path').dirname(this.executable)"));
console.log(`\nbuild2069-a: ${pass} pass, ${fail} fail`);
process.exit(fail ? 1 : 0);
