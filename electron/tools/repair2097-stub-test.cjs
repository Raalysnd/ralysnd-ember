'use strict';
/* BUILD 2097 — installer wizard fit locks (owner screenshot
 * 2026-12-27: wizard taller than his screen, bottom text/buttons
 * cut off). Source pins. */
const fs = require('fs');
const path = require('path');
const ROOT = path.join(__dirname, '..', '..');
const src = (rel) => fs.readFileSync(path.join(ROOT, rel), 'utf8');
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) { pass++; console.log('ok   ' + name); } else { fail++; console.log('FAIL ' + name); } };

const fit = src('app/windows/installer/wizard/fit.go');
const host = src('app/windows/installer/wizard/host_windows.go');
ok(fit.includes('func fitWindowSize(workW, workH int) (int, int)') &&
   fit.includes('0.94'), 'fitWindowSize caps window at 94% of work area');
ok(host.includes('spiGetWorkArea') && host.includes('fitWindowSizeDPI(workW, workH, dpi)') /* BUILD 2098: DPI-aware fit supersedes the 2097 call */,
  'makeFrameless sizes/centres inside the work area');
for (const page of ['welcome', 'folder', 'installing', 'finished']) {
  const html = src('app/windows/installer/wizard/web/' + page + '.html');
  ok(html.includes("scale(var(--fit,1))") &&
     html.includes('Math.min(window.innerWidth/800,window.innerHeight/560)'),
     page + ' page scales 800x560 stage to viewport');
}
console.log(pass + ' passed, ' + fail + ' failed');
process.exit(fail ? 1 : 0);
