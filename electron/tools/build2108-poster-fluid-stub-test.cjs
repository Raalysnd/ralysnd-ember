'use strict';
/* BUILD 2108: Poster fluid appearance locks (owner verdict
 * 2027-01-01). Appearance only — engines untouched. */
const fs = require('fs');
const path = require('path');
const root = path.join(__dirname, '..');
const css = fs.readFileSync(path.join(root, 'renderer/app.css'), 'utf8');
const app = fs.readFileSync(path.join(root, 'renderer/app.js'), 'utf8');
const tpl = JSON.parse(fs.readFileSync(path.join(root, 'renderer/templates.json'), 'utf8'));
const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'));
let n = 0;
const assert = (c, m) => { n++; if (!c) { console.error('FAIL:', m); process.exit(1); } };
// fluid stage, no letterbox
assert(/\.stage\{position:absolute;inset:0;width:100vw;height:100vh/.test(css), 'stage is window-sized');
assert(app.includes('BUILD 2108 (owner framing verdict): the stage IS the window'), 'fitStage fluid');
assert(!/1440 \* s|scaledW/.test(app.split('function fitStage()')[1].split('function fitStageOnResize')[0]),
  'fitStage has no letterbox math');
// nav spread like Poster6
assert(css.includes('grid-template-columns:repeat(6,minmax(0,1fr))'), 'nav 6-column grid');
assert(css.includes('width:min(80.5vw,1560px)'), 'nav spread width');
// version + brand
assert(pkg.emberBuild === 2109, 'emberBuild 2109 (2108 shape, stamp bumped)');
for (const [k, v] of Object.entries(tpl)) {
  assert(!v.includes('v2104') && !v.includes('BUILD 2104'), k + ' no stale 2104 brand');
}
assert(!app.includes('Poster &middot; v2104'), 'app brand clean');
// home bottom bar: sample shape, choose/refresh preserved below
assert(!tpl.home.split('poster-bottombar')[1].split('</section>')[0].includes('Choose server'),
  'bottom bar has no Choose server');
assert(tpl.home.includes('data-action="choose-server">Choose server'), 'choose-server preserved');
assert(tpl.home.includes('data-action="refresh-status">Refresh status'), 'refresh preserved');
// DPI surfacing (navigation only, existing card/scan)
assert(tpl.settings.includes('poster-dpi-row') && tpl.settings.includes('data-action="open-dpi-lab"'),
  'settings DPI poster row');
assert(tpl.v2ray.includes('data-action="open-dpi-lab"'), 'v2ray DPI feature row');
assert(app.includes("gotoSettingsCard('DPI Lab')"), 'DPI rows open existing card');
assert(app.includes('data-dpi-use'), 'scan winner Use button');
assert(app.includes('dpiLabEnabled: false'), 'DPI Lab default OFF unchanged');
// toggles right-aligned on poster rows
assert(css.includes('.poster-feat,.poster-setrow{justify-content:space-between}'), 'poster rows space-between');
console.log('build2108-poster-fluid: ' + n + ' assertions passed');
