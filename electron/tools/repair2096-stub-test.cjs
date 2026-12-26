'use strict';
/* BUILD 2096 — smoothness locks (owner: not smooth, lag,
 * dead-feeling buttons). Source pins. */
const fs = require('fs');
const path = require('path');
const ROOT = path.join(__dirname, '..');
const src = (rel) => fs.readFileSync(path.join(ROOT, rel), 'utf8');
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) { pass++; console.log('ok   ' + name); } else { fail++; console.log('FAIL ' + name); } };

const main = src('main.js');
const app = src('renderer/app.js');
const css = src('renderer/app.css');
const ctrl = src('renderer/controllers.js');

ok(app.indexOf('syncTogglesForKey(b.key, on);') <
   app.indexOf('await persistSetting(b.key, on);'),
  'toggle paints in click frame before persist');
ok(main.includes("if (key === 'settings' &&") &&
   main.includes('prevSettings.startOnBoot'),
  'storeSet side effects only on real settings change');
ok(app.includes("r.classList.toggle('sel', r === el)"),
  'profile selection paints locally');
ok(main.includes('setTimeout(r, 800)'),
  'window not held 6s by converge');
ok(css.includes('.ember-menu{position:fixed;z-index:310;') &&
   css.includes('z-index:320'),
  'menu/dialog above dragstrip');
ok(ctrl.includes('timeoutMs: 15000'),
  'apiPut/apiDelete time out');
ok(app.includes('acct && (acct.email || acct.name'),
  'Mozilla paint signature narrowed to shown fields');

console.log(pass + ' passed, ' + fail + ' failed');
process.exit(fail ? 1 : 0);
