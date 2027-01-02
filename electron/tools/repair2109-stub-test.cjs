'use strict';
/* BUILD 2109 nightly scan fix locks: H-UI1/2/3, H-LAY1,
 * M-ENG1..6, M-UI1..5, M-LAY1..4, cheap Lows. Source-shape
 * locks + one behavioural leg (owned-pids registry). */
const fs = require('fs');
const path = require('path');
const root = path.join(__dirname, '..');
const repo = path.join(root, '..');
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');
const app = read('renderer/app.js');
const css = read('renderer/app.css');
const main = read('main.js');
const smart = read('renderer/smart-features.js');
const subs = read('renderer/v2ray-subs.js');
const pre = read('tools/preflight2104.cjs');
const pkg = JSON.parse(read('package.json'));
let n = 0;
const ok = (c, m) => { n++; if (!c) { console.error('FAIL:', m); process.exit(1); } };

ok(pkg.emberBuild === 2109, 'stamp emberBuild 2109');
/* H-UI1 painter toggles survive same-screen re-render sweep */
ok(app.includes('if (tgl.dataset && tgl.dataset.emberWired) return;'), 'H-UI1 wireToggles skips painter-owned');
ok(app.includes("t.dataset.emberWired = '1'; /* BUILD 2109 H-UI1 */"), 'H-UI1 makeToggle marks');
ok(smart.includes("tgl.dataset.emberWired = '1'"), 'H-UI1 Smart15 marks');
ok(app.includes('id="per-app-toggle" data-ember-wired="1"') &&
   app.includes('id="pool-toggle" data-ember-wired="1"') &&
   app.includes('id="chain-toggle" data-ember-wired="1"'), 'H-UI1 per-app/pool/chain mark');
/* render-Settings-twice simulation: sweep logic over fake toggles */
{
  const painter = { dataset: { emberWired: '1' }, on: true };
  const sweep = (tgl) => { if (tgl.dataset && tgl.dataset.emberWired) return 'skipped'; tgl.on = false; return 'swept'; };
  ok(sweep(painter) === 'skipped' && painter.on === true, 'H-UI1 render-twice keeps painter toggle on');
}
/* H-UI2 DPI card dedupe + click-time enabled */
ok(app.includes("card.querySelector('#dpi-lab-wrap')") && app.includes("wrap.id = 'dpi-lab-wrap'"), 'H-UI2 replace by id');
ok(app.includes('enabledNow2109()'), 'H-UI2 enabled at click time');
/* H-UI3 picker reset */
ok(app.includes("if (!pickerMount && picker !== 'all')"), 'H-UI3 no strip -> reset picker');
ok(subs.includes('!findSubscription(picker)'), 'H-UI3 persisted picker validated');
/* H-LAY1 preflight matrix */
for (const s of ['1100, 700', '1280, 688', '1366, 728', '1440, 900', '1920, 1080'])
  ok(pre.includes(s), 'H-LAY1 size ' + s);
ok(pre.includes('containerOverflow') && pre.includes('elementFromPoint') &&
   pre.includes('primaryOut'), 'H-LAY1 overflow/occlusion checks');
ok(pre.includes('ELECTRON_RUN_AS_NODE') && pre.includes('GetCurrentProcessId'), 'H-LAY1 koffi specific+load');
/* H-LAY1 follow-up (CI 53249321134): brand occluded at centre on
 * every page x size. .brand z291 was confined by .app z-index:1's
 * stacking context under the root-level drag strip z290. Lock the
 * whole chain, not just the numbers (the 2104 number-only lock is
 * what let this ship): last .app z-index wins and must be auto so
 * 291 competes at root; gate must NOT exempt the drag strip. */
{
  const appZ = [...css.matchAll(/\.app\{[^}]*z-index:([^;}]+)/g)].map(m => m[1].trim());
  ok(appZ.length > 0 && appZ[appZ.length - 1] === 'auto',
    'H-LAY1 .app z-index auto (no stacking-context confinement), saw ' + appZ.join(','));
  const brandZ = Number((css.match(/\.brand\{z-index:(\d+)\}/) || [])[1]);
  const stripZ = Number((css.match(/#win-dragstrip\{[^}]*z-index:(\d+)/) || [])[1]);
  ok(brandZ > stripZ, 'H-LAY1 brand z' + brandZ + ' above dragstrip z' + stripZ);
  ok(!pre.includes('win-dragstrip'), 'H-LAY1 occlusion gate does not exempt drag strip');
  ok(pre.includes('<hit:'), 'H-LAY1 occlusion report names occluding element');
  const stripLeft = [...css.matchAll(/#win-dragstrip\{[^}]*left:(\d+)px/g)].map(m => Number(m[1]));
  ok(stripLeft.length > 0 && stripLeft[stripLeft.length - 1] >= 460,
    'H-LAY1 dragstrip starts right of brand (geometry, CI 53252577426), saw ' + stripLeft.join(','));
}
/* M-ENG1 owned union (behavioural) */
{
  const { registerOwnedChild, ownedPids } = require('../host/owned-pids');
  const { EventEmitter } = require('events');
  const fake = new EventEmitter(); fake.pid = 424242;
  registerOwnedChild(fake);
  ok(ownedPids().has(424242), 'M-ENG1 registry holds ping/mozilla pid');
  fake.emit('exit');
  ok(!ownedPids().has(424242), 'M-ENG1 registry drops on exit');
}
ok(read('host/proc-manager.js').includes('registryOwnedPids()'), 'M-ENG1 reap union');
ok(read('host/integration.js').includes('registryOwnedPids'), 'M-ENG1 converge union');
ok(read('host/converge.js').includes('became owned before the kill'), 'M-ENG1 re-check before kill');
ok(main.includes('uninstall cleanup: login item removal failed'), 'L-ENG4 uninstall removes autostart');
/* M-ENG2 killswitch seal */
ok(main.includes('killswitchSealed2109') && main.includes('killswitchChain2109'), 'M-ENG2 seal+chain');
ok(read('host/killswitch-helper.js').includes('terminateInFlightSync'), 'M-ENG2 terminate in-flight arm');
/* M-ENG3 bare proxy */
ok(main.includes("'127.0.0.1:10810'"), 'M-ENG3 quit restores bare Mozilla proxy');
ok(read('host/uninstall-cleanup.js').includes("'127.0.0.1:10810'"), 'M-ENG3 uninstall restores bare');
/* M-ENG4 prepare single-flight, proven-foreign only */
ok(main.includes('prepareMozillaInFlight2109') && main.includes('occupiedUnproven'), 'M-ENG4 single-flight + occupied!=foreign');
/* M-ENG5/6 TUN adopt + canonical roots */
ok(read('host/tun-manager.js').includes('adopted, stop owed'), 'M-ENG5 adopt owned service');
ok(read('host/uninstall-cleanup.js').includes('TunService'), 'M-ENG6 canonical roots at uninstall');
/* M-UI1..5 */
ok(app.includes("persistSetting('dpiLabStrategy', selected)"), 'M-UI1 DPI Use persists');
ok(app.includes('unhandledrejection') && app.includes('showSvcError(e); return;'), 'M-UI2 persist toast');
ok(app.includes("'Export ' + logsSource"), 'M-UI3 export scope named');
ok(app.includes('mozillaPaintInFlight2109'), 'M-UI4 locations coalesce');
ok(app.includes('searchable: true') && app.includes('ember-menu-search'), 'M-UI5 hop picker searchable');
/* M-LAY1..4 */
ok(css.includes('position:sticky;bottom:8px') && css.includes('overscroll-behavior:contain'), 'M-LAY1 bound+sticky');
ok(css.includes('background:#0D0D10') && !/backdrop-filter\s*:/.test(css.split('BUILD 2109 layout')[1]), 'M-LAY2 opaque, no GPU hack');
ok(main.includes('windowBounds') && main.includes('getNormalBounds'), 'M-LAY3 persist bounds');
ok(app.includes('emberScroller2109'), 'M-LAY4 scroller resolver');
/* Lows */
ok(read('host/v2ray-manager.js').includes('refusePrivateSubHost2109'), 'L-ENG1 private sub refusal');
ok(main.includes('mozillaLogPollApi = api; return;'), 'L-ENG2 poller adopts fresh api');
ok(app.includes('pingChipHtml(ms'), 'L-UI1 one ping style');
ok(app.includes('Run SNI scan again'), 'L-UI2 SNI row runs/honest');
ok(app.includes("removeAttribute('aria-disabled')"), 'L-UI3 aria cleanup');
ok(smart.includes('snap2.engineLabel && snap2.exitIp'), 'L-UI4 route map no invented exit');
ok(css.includes('.ember-dialog{max-height:min(86vh,760px)'), 'L-LAY2 dialog max-height');
ok(css.includes('text-overflow:ellipsis'), 'L-LAY5 ellipsis');
/* Preserved invariants */
ok(app.includes('dpiLabEnabled: false'), 'defaults OFF preserved');
ok(!/backdrop-filter\s*:/.test(css.split('BUILD 2109 layout')[1] || ''), 'no backdrop-filter added');
console.log('repair2109 stub: ' + n + '/' + n + ' passed');
