'use strict';
/* BUILD 2100 — both-apps check fix locks (Windows Mediums):
 * M-1 CSP on the elevated renderer; M-2 quit hides the window
 * before the settle (no visible frozen Not Responding window);
 * Lows: avatar a11y, dismiss aria-label, permission-guard
 * failure logging, Mozilla sign-in min size. */
const fs = require('fs');
const path = require('path');
const ROOT = path.join(__dirname, '..');
const src = (rel) => fs.readFileSync(path.join(ROOT, rel), 'utf8');
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) { pass++; console.log('ok   ' + name); } else { fail++; console.log('FAIL ' + name); } };

const main = src('main.js');
const app = src('renderer/app.js');
const html = src('renderer/index.html');
const pkg = JSON.parse(src('package.json'));

ok(pkg.emberBuild === 2100, 'version: emberBuild 2100');
ok(html.includes('Content-Security-Policy') &&
   html.includes("script-src 'self'") &&
   html.includes("object-src 'none'"),
  'M-1: CSP meta present, scripts self-only');
ok(main.includes('BUILD 2100 (audit M-2)') &&
   main.includes('win.hide()'),
  'M-2: before-quit hides window before settle');
ok(app.includes('.avatar'), 'L-1: avatar in a11y decorate selector');
ok(html.includes('aria-label="Dismiss"'), 'L-2: dismiss aria-label');
ok((main.match(/permission guard FAILED/g) || []).length >= 3,
  'L-3: permission guard failures logged');
ok(main.includes('minWidth: Math.min(360') &&
   main.includes('minHeight: Math.min(480'),
  'L-5: Mozilla sign-in min size');

console.log(`repair2100: ${pass} pass, ${fail} fail`);
process.exit(fail ? 1 : 0);
