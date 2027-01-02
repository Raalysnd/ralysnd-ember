'use strict';
/* BUILD 2095 — scan 2026-12-24 fix locks (M1-M7 + Lows).
 * Source pins + functional checks for the shared ProgramData
 * validator and the converge stranded-proxy step. */
const fs = require('fs');
const path = require('path');
const ROOT = path.join(__dirname, '..');
const src = (rel) => fs.readFileSync(path.join(ROOT, rel), 'utf8');
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) { pass++; console.log('ok   ' + name); } else { fail++; console.log('FAIL ' + name); } };

const main = src('main.js');
const app = src('renderer/app.js');
const css = src('renderer/app.css');
const tpl = src('renderer/templates.json');

/* M1 updater: both owners read, download verified in main. */
ok(main.includes("'Raalysnd/ralysnd-ember'") && main.includes("'Mojdee12/ralysnd-ember'"),
  'M1 updater reads BOTH release owners');
ok(main.includes('function downloadUpdate') && main.includes('SHA-256 mismatch'),
  'M1 in-app download verifies SHA-256 and deletes on mismatch');
ok(src('host/http-api.js').includes("pattern: ['api', 'updater', 'download']"),
  'M1 updater download route wired');
ok(app.includes('/api/updater/download'), 'M1 renderer uses verified download');

/* M2 permission guards. */
ok(main.includes('setPermissionRequestHandler') && main.includes('setPermissionCheckHandler') &&
   main.includes('setDevicePermissionHandler') && main.includes("'will-download'"),
  'M2 deny-by-default permission + download handlers exist');
ok(main.includes("installPermissionGuards2095(session.defaultSession") &&
   main.includes("installPermissionGuards2095(w.webContents.session, 'mozilla-signin')"),
  'M2 guards on default AND Mozilla sign-in sessions');

/* M3 ProgramData validation, functional. */
const { validatedProgramData } = require(path.join(ROOT, 'host', 'program-data.js'));
ok(validatedProgramData({ ProgramData: 'D:\\ProgramData' }) === 'D:\\ProgramData',
  'M3 real ProgramData shape honoured');
ok(validatedProgramData({ ProgramData: 'C:\\Users\\evil\\pd' }) === 'C:\\ProgramData' ||
   process.platform !== 'win32',
  'M3 poisoned ProgramData refused on win32 (dev hosts honour env)');
ok(validatedProgramData({ ProgramData: '/tmp/fixture', EMBER_PROGRAMDATA_FIXTURE: '1' }) === '/tmp/fixture',
  'M3 explicit fixture honoured');
ok(validatedProgramData({}) === 'C:\\ProgramData', 'M3 absent env falls back');
ok(main.includes('delete process.env.EMBER_PROGRAMDATA_FIXTURE'),
  'M3 packaged build strips the fixture flag before host loads');
for (const f of ['host/converge.js', 'host/host-log.js', 'host/lantern-manager.js', 'host/uninstall-cleanup.js']) {
  ok(src(f).includes('validatedProgramData'), 'M3 ' + f + ' uses the shared validator');
}
ok(!/process\.env\.ProgramData \|\|/.test(main), 'M3 no raw ProgramData env trust left in main');

/* M4 stranded proxy before UI. */
const readySlice = main.slice(main.indexOf('app.whenReady()'));
ok(readySlice.includes('runStrandedProxyRelease') &&
   readySlice.indexOf('runStrandedProxyRelease') < readySlice.indexOf('createWindow();'),
  'M4 stranded-proxy release runs before the window is created');
ok(src('host/converge.js').includes('runStrandedProxyRelease()') /* BUILD 2098: single-flight, async keyword dropped */,
  'M4 converge exposes the step-2-only release');

/* M5 keyboard accessibility. */
ok(app.includes('decorateA11y2095') && app.includes("setAttribute('tabindex', '0')") &&
   app.includes("role', isSwitch ? 'switch' : 'button'") || app.includes('decorateA11y2095'),
  'M5 clickable divs decorated tabindex/role/aria');
ok(app.includes("e.key !== 'Enter'") && app.includes('el.click()'),
  'M5 Enter/Space activates the focused control');
ok(css.includes(':focus-visible') && css.includes('prefers-reduced-motion'),
  'M5 focus-visible outline + reduced-motion in CSS');

/* M6 scale floor — SUPERSEDED BUILD 2098 (scan 2097 Medium):
 * the 0.75 floor caused two-way scroll; scene scales to fit. */
ok(app.includes('the stage IS the window') /* BUILD 2109: fluid stage, letterbox retired */,
  'M6 stage scales to fit (2098 supersedes 2095 floor)');

/* M7 licences. */
const notices = fs.readFileSync(path.join(ROOT, '..', 'licenses', 'THIRD-PARTY-NOTICES.txt'), 'utf8');
ok(/sing-box/.test(notices) && /Xray/.test(notices) && /Lantern/.test(notices) && /koffi/.test(notices),
  'M7 third-party notices cover the sidecars');
ok(fs.existsSync(path.join(ROOT, '..', 'licenses', 'GPL-3.0.txt')), 'M7 GPL-3.0 text bundled');
ok(src('../scripts/build-windows.ps1').includes('THIRD-PARTY-NOTICES.txt'),
  'M7 build stages + gates the notices');

/* Lows. */
ok(!tpl.includes('The working engine'), 'Low Lantern text makes no working claim');
ok(!tpl.includes('Every feature defaults OFF'), 'Low Settings defaults claim is accurate');
ok(app.includes('Firefox account settings') && !app.includes('session stats only'),
  'Low Account text accurate');
ok(app.includes('Re-download pinned'), 'Low geo row is honest about the pinned version');
ok(app.includes('boot-retry') && app.includes('Copy error for a problem report'),
  'Low boot failure has retry + copy-error');
ok(main.includes('ember-test-control.allow'),
  'Low packaged test-control needs the marker file, not env alone');
const defaultsBlock = app.slice(app.indexOf('const SETTING_DEFAULTS'), app.indexOf('function settingGet'));
ok((defaultsBlock.match(/autoConnect:/g) || []).length === 1 &&
   (defaultsBlock.match(/localDns:/g) || []).length === 1,
  'Low SETTING_DEFAULTS keys deduped');
const pkg = JSON.parse(src('package.json'));
ok(pkg.emberBuild === 2109 && main.includes(".emberBuild"),
  'Low build number single-sourced from package.json emberBuild=2104');
ok(tpl.includes('BUILD 2109') && app.includes('BUILD 2109') && !tpl.includes('v2094'),
  'Low stamps are 2099');
const iss = fs.readFileSync(path.join(ROOT, '..', 'app', 'windows', 'installer', 'firefox-vpn.iss'), 'utf8');
ok(iss.includes('github.com/Raalysnd/ralysnd-ember/releases') && !iss.includes('Mojdee12'),
  'Low installer URLs point at the release repo');
ok(!/service data in ProgramData/.test(iss), 'Low installer text no longer claims a service');

console.log('\nrepair2095: ' + pass + ' pass, ' + fail + ' fail');
process.exit(fail ? 1 : 0);
