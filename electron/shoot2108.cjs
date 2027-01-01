'use strict';
/* BUILD 2108 appearance harness: screenshots + geometry + timings
 * at 1920x1080 / 1366x768 / 1280x720 (150% scaling sim), all 6
 * Poster pages. Usage: xvfb-run -a npx electron --no-sandbox
 * shoot2108.cjs <label>   (label = before|after) */
const { app, BrowserWindow } = require('electron');
app.commandLine.appendSwitch('no-sandbox');
app.disableHardwareAcceleration();
const fs = require('fs');
const path = require('path');
const { startShootHttpApi } = require('./shoot-http.cjs');
process.env.EMBER_SHOOT = '1';
const LABEL = process.argv.find(a => a === 'before' || a === 'after') || 'after';
const OUT = path.join(__dirname, '..', '..', 'windows-parity', 'fidelity2108', LABEL);
const SCREENS = ['home', 'v2ray', 'mozilla', 'lantern', 'settings', 'account'];
const RES = [[1920, 1080], [1366, 768], [1280, 720], [1024, 576]];
const sleep = ms => new Promise(r => setTimeout(r, ms));
app.whenReady().then(async () => {
  const tBoot0 = Date.now();
  const { api, port, setWin } = await startShootHttpApi({});
  fs.mkdirSync(OUT, { recursive: true });
  const win = new BrowserWindow({ width: 1920, height: 1080, useContentSize: true,
    backgroundColor: '#050607',
    webPreferences: { contextIsolation: true, nodeIntegration: false, sandbox: true } });
  setWin(win);
  const errors = [];
  win.webContents.on('console-message', (_e, level, msg) => { if (level >= 3) errors.push(msg); });
  await win.loadURL('http://127.0.0.1:' + port + api.bootstrapPath() + '#/home');
  let bootMs = null;
  for (let i = 0; i < 100; i++) {
    const ready = await win.webContents.executeJavaScript(
      `!document.getElementById('boot-splash') && !!document.querySelector('.rail')`).catch(() => false);
    if (ready) { bootMs = Date.now() - tBoot0; break; }
    await sleep(100);
  }
  await sleep(900);
  const report = { label: LABEL, bootMs, errors, res: {} };
  for (const [w, h] of RES) {
    win.setContentSize(w, h);
    await sleep(450);
    report.res[w + 'x' + h] = {};
    for (const s of SCREENS) {
      const t0 = Date.now();
      await win.webContents.executeJavaScript(
        `location.hash = '#/${s}'; new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)))`);
      const switchMs = Date.now() - t0;
      await sleep(650);
      const img = await win.capturePage();
      fs.writeFileSync(path.join(OUT, `${s}-${w}x${h}.png`), img.toPNG());
      const geo = await win.webContents.executeJavaScript(`(() => {
        const q = sel => Array.from(document.querySelectorAll(sel));
        const rect = el => el ? (() => { const r = el.getBoundingClientRect();
          return {x:Math.round(r.x),y:Math.round(r.y),w:Math.round(r.width),h:Math.round(r.height)}; })() : null;
        const stage = document.querySelector('.stage');
        const ps = document.querySelector('.poster-scroll');
        return {
          inner: [innerWidth, innerHeight],
          stage: rect(stage),
          stageTransform: stage ? stage.style.transform : null,
          navX: q('.nitem').map(el => Math.round(el.getBoundingClientRect().x)),
          navRight: (() => { const n = q('.nitem'); const last = n[n.length-1];
            return last ? Math.round(last.getBoundingClientRect().right) : null; })(),
          brand: (document.querySelector('.brand .sub')||{}).textContent || null,
          hOverflow: document.documentElement.scrollWidth > innerWidth + 2,
          posterScroll: ps ? {scrollH: ps.scrollHeight, clientH: ps.clientHeight,
            scrollW: ps.scrollWidth, clientW: ps.clientWidth} : null,
          bottomBtns: q('.poster-bottombar .btn').filter(el =>
            el.getBoundingClientRect().width > 0 && getComputedStyle(el).display !== 'none')
            .map(el => el.textContent.trim()),
          controls: q('button,[data-action],[data-screen],[role=button]').filter(el => {
            const r = el.getBoundingClientRect();
            return r.width > 0 && r.height > 0 && getComputedStyle(el).display !== 'none';
          }).length,
          dpiVisible: document.body.innerText.includes('DPI Strategy Lab'),
          title: (document.querySelector('h1,.poster-city')||{}).textContent || null,
        }; })()`);
      report.res[w + 'x' + h][s] = { switchMs, ...geo };
      console.log('shot', LABEL, s, w + 'x' + h, 'switchMs', switchMs,
        'stage', JSON.stringify(geo.stage), 'navX', geo.navX.join(','));
    }
  }
  report.metrics = app.getAppMetrics().map(m => ({
    type: m.type, cpu: m.cpu.percentCPUUsage,
    memMB: Math.round(m.memory.workingSetSize / 1024) }));
  fs.writeFileSync(path.join(OUT, 'report.json'), JSON.stringify(report, null, 1));
  console.log('BOOT_MS', bootMs, 'ERRORS', errors.length, errors.join(' | '));
  console.log('METRICS', JSON.stringify(report.metrics));
  await api.stop();
  app.quit();
});
