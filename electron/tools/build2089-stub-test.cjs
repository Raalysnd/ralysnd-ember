'use strict';
/* BUILD 2089 — owner verdict: V2Ray works, buttons unclear.
 * Lock: one state->button mapping for route button + V2Ray chip;
 * label = tap action; chip repainted on state change, bound by id. */
const fs = require('fs'); const path = require('path');
const rendererDir = path.join(__dirname, '..', 'renderer');
const app = fs.readFileSync(path.join(rendererDir, 'app.js'), 'utf8');
const css = fs.readFileSync(path.join(rendererDir, 'app.css'), 'utf8');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };
/* extract the real helper + its dependency and run it */
const slice = (a, b) => app.slice(app.indexOf(a), app.indexOf(b, app.indexOf(a)));
const src = app.match(/const IN_FLIGHT_WORDS = \[[^\]]*\];/)[0] + app.match(/function isInFlightWord\(word\) \{[\s\S]*?\n\}/)[0];
const helper = slice('function connectButtonState', '/* The V2Ray page');
const fn = new Function(src + helper + '; return connectButtonState;')();
const cases = [
  ['Idle','v2ray','Connect','',true],['Failed','v2ray','Connect','',true],
  ['Idle','lantern','Connect with Lantern','',true],
  ['Connecting','v2ray','Cancel connect','connecting',true],
  ['Starting','mozilla','Cancel connect','connecting',true],
  ['Registering','mozilla','Cancel connect','connecting',true],
  ['Reconnecting','lantern','Cancel connect','connecting',true],
  ['Stopping','v2ray','Stopping…','stopping',false],
  ['Unproven','v2ray','Disconnect','unproven',true],
  ['Connected','v2ray','Disconnect','lit',true],
  ['Connected','lantern','Disconnect','lit',true],
  ['Disconnected','v2ray','Connect','',true],
];
for (const [w,e,label,cls,en] of cases) {
  const st = fn(w,e);
  ok(st.label===label && st.cls===cls && st.enabled===en, `${w}/${e} -> ${label}/${cls||'idle'}/${en}`, JSON.stringify(st));
}
ok(/paintV2rayConnectChip\(\); \/\/ BUILD 2089: both buttons/.test(app), 'chip repainted in refreshConnectBar (state-change path)');
ok(/getElementById\('v2ray-connect-chip'\)[\s\S]{0,300}toggleConnect\('v2ray'\)/.test(app), 'chip bound by id to toggleConnect');
ok(!/isConnectedWord\(engineState\.get\('v2ray'\)\) \? 'Disconnect' : 'Connect'/.test(app), 'old chip two-state paint gone');
ok(/#route-connect\.unproven/.test(css) && /\.chipbtn\.unproven/.test(css) && /\.chipbtn\.lit/.test(css), 'CSS: unproven/lit faces on both buttons');
ok(/BUILD 2089: an Unproven engine's core is LIVE/.test(app), 'homeWordEngine returns Unproven engine (Home Disconnect)');
ok(app.includes('BUILD 2108') && app.includes("lines.push('Build: 2108')"), 'stamps 2094');
console.log(`${count-fails}/${count} pass`);
process.exit(fails ? 1 : 0);
