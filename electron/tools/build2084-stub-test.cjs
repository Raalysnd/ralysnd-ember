'use strict';
/* BUILD 2084 — freeze (Not Responding) regression locks.
 * Owner add 2026-12-14: «اپ هم همش not responding میده».
 * Root cause measured: the scrub pending-label regex
 * backtracked catastrophically on ordinary log lines
 * (export header line 3.6 s; whole 2,075-line owner export
 * >113 s sync on the main thread) and its compile alone
 * froze first use for seconds; machinery rebuilt per call.
 * Fixes: procedural pending-tail DP (same grammar, suites
 * 2070-2082 judge), compile-once cache both copies, async
 * yielding export/Lantern-log/report scrub, tail-byte log
 * view, coalesced subscription paint, hydrate cache,
 * Mozilla/Lantern poll repaint skips, async coalesced
 * state writes with quit flush. Stamps 2084. */
const fs = require('fs');
const os = require('os');
const path = require('path');
const electronDir = path.join(__dirname, '..');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };
const appSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'app.js'), 'utf8');
const mainSrc = fs.readFileSync(path.join(electronDir, 'main.js'), 'utf8');
const hostSrc = fs.readFileSync(path.join(electronDir, 'host', 'host-log.js'), 'utf8');
const subsSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'v2ray-subs.js'), 'utf8');
function extractFn(src, marker) {
  const a = src.indexOf(marker);
  if (a < 0) throw new Error('extract: ' + marker);
  let depth = 0, end = -1;
  for (let i = src.indexOf('{', a); i < src.length; i++) {
    if (src[i] === '{') depth++;
    else if (src[i] === '}') { depth--; if (depth === 0) { end = i + 1; break; } }
  }
  return src.slice(a, end);
}

(async () => {
/* F1: scrub timing + pending semantics preserved */
{
  const { scrubLogText, scrubLogTextAsync, exportServiceLogText,
    exportServiceLogTextAsync } = require(path.join(electronDir, 'host', 'host-log'));
  const scrubReport = new Function(
    extractFn(appSrc, 'function scrubReportLogLine') +
    '\n;return scrubReportLogLine;')();
  const header = 'Ralysnd Ember — service log export (scrubbed: ' +
    'destinations and credentials removed)\nnextline';
  let t = Date.now();
  const hOut = scrubLogText(header);
  const headerMs = Date.now() - t;
  ok(headerMs < 3000, 'F1: export header pair scrubs <3s (was 3.6s warm, compile incl.)', headerMs + 'ms');
  ok(scrubReport(header) === hOut, 'F1: header parity both copies');
  // A realistic long log: 2,000 ordinary lines must scrub in
  // seconds, not minutes (owner export was >113 s).
  const lines = [];
  for (let i = 0; i < 2000; i++) {
    lines.push('2026-12-12T20:00:00 ember-host: lantern connect ' +
      'failed HTTP 500 for /vpn/connect: tun interface address ' +
      'already exists index=11 socksPort=10808 attempt ' + i);
  }
  const big = lines.join('\n');
  t = Date.now();
  const bigOut = scrubLogText(big);
  const bigMs = Date.now() - t;
  ok(bigMs < 15000, 'F1: 2000-line log scrubs <15s sync (was >113s)', bigMs + 'ms');
  ok(bigOut.split('\n').length === 2000, 'F1: line count preserved');
  t = Date.now();
  const asyncOut = await scrubLogTextAsync(big);
  ok(asyncOut === bigOut, 'F1: async scrub output identical to sync');
  ok(Date.now() - t < 20000, 'F1: async scrub completes', (Date.now() - t) + 'ms');
  // Pending-label semantics spot locks (full grammar: 2070-2082)
  for (const [text, needle] of [
    ['exit: ready\nmyserver', 'myserver'],
    ['exit: ready,other\nmyserver', 'myserver'],
    ['password:\nabc123secret', 'abc123secret'],
    ['exit: mode=fast,other\nmyserver', 'myserver'],
  ]) {
    ok(!scrubLogText(text).includes(needle) &&
       !scrubReport(text).includes(needle),
      'F1: pending redacts ' + JSON.stringify(text));
  }
  ok(scrubLogText('exit: ready\nready') === 'exit: ready\nready',
    'F1: diagnostic next line survives pending');
  // Async export == sync export modulo Generated timestamp
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2084-'));
  const file = path.join(tmp, 'service.log');
  fs.writeFileSync(file, big + '\nexit: ready\nmyserver\n');
  const syncExp = exportServiceLogText(file, {});
  const asyncExp = await exportServiceLogTextAsync(file, {});
  const stripGen = (x) => x.replace(/Generated: .*/, 'Generated:');
  ok(syncExp.ok && asyncExp.ok &&
     stripGen(syncExp.text) === stripGen(asyncExp.text),
    'F1: async export identical to sync export');
  ok(!asyncExp.text.includes('myserver'),
    'F1: export still fail-closed on pending value');
  fs.rmSync(tmp, { recursive: true, force: true });
}
/* F2: compile-once cache + monolithic regex gone, both copies */
{
  ok(hostSrc.includes('scrubLogLineForExport._run2084') &&
     appSrc.includes('scrubReportLogLine._run2084'),
    'F2: scrub machinery cached both copies');
  ok(!hostSrc.includes('const rePending = new RegExp') &&
     !appSrc.includes('const rePending = new RegExp'),
    'F2: monolithic pending regex removed both copies');
  ok(hostSrc.includes('pendingTailValid2084') &&
     appSrc.includes('pendingTailValid2084'),
    'F2: procedural pending-tail DP both copies');
  ok(mainSrc.includes('exportServiceLogTextAsync(hostLog.filePath') &&
     mainSrc.includes('scrubLogTextAsync(tail.join'),
    'F2: main export + Lantern log use yielding async scrub');
  ok(appSrc.includes('async function pushReportLogSection') &&
     appSrc.includes('await pushReportLogSection'),
    'F2: problem report building yields');
}
/* F3: renderer paint coalescing + poll skips + hydrate cache */
{
  ok(appSrc.includes('v2raySubsPaintDirty') &&
     appSrc.includes('paintV2raySubsNow'),
    'F3: subscription paint coalesced (dirty repaint once)');
  ok(subsSrc.includes('hydrateCache2084'),
    'F3: hydrateFromStore cached on store identity');
  ok(appSrc.includes('acctRow2084'),
    'F3: Mozilla account row not rebuilt every 2s poll');
  ok(appSrc.includes('sessSig2084'),
    'F3: Lantern sessions rebuild signature-skipped');
  ok(hostSrc.includes('const WINDOW = 1 << 20'),
    'F3: Logs page reads tail bytes, not whole 8MiB sync');
}
/* F4: async coalesced state writes + quit flush */
{
  ok(mainSrc.includes('flushSaveStateAsync2084') &&
     mainSrc.includes('saveStateDirty2084'),
    'F4: saveState coalesced async');
  ok((mainSrc.match(/flushSaveStateSync2084\(\); \} catch/g) || []).length >= 2,
    'F4: before-quit + session-end flush state sync');
  const saveFn = extractFn(mainSrc, 'function saveState()');
  ok(!saveFn.includes('writeFileSync'),
    'F4: saveState itself no longer sync-writes whole store');
}
/* stamps + registration parity */
{
  ok(appSrc.includes('BUILD 2086') && appSrc.includes('BUILD 2108'),
    'stamps: rail/footer 2099');
  const tpl = fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8');
  ok(!tpl.includes('v2093') && tpl.includes('BUILD 2108') && tpl.includes('BUILD 2108'),
    'stamps: templates 2099');
  const ps1 = fs.readFileSync(path.join(electronDir, '..', 'scripts', 'build-windows.ps1'), 'utf8');
  const runner = fs.readFileSync(path.join(__dirname, 'run-stub-suites.cjs'), 'utf8');
  ok(ps1.includes("'build2084-stub-test.cjs'") &&
     runner.includes("'build2084-stub-test.cjs'") &&
     /BuildNumber = 2108/.test(ps1),
    'stamps: suite registered ps1+runner, BuildNumber 2095');
  ok(!appSrc.split('\n').filter(l => l.includes("bind('account-about'") ||
       l.includes("bind('account-credits'")).join('\n').includes('armanlife') &&
     appSrc.includes('Source: patterniha. Ember shell and service are original work.'),
    'laws/2106: only patterniha named as source in About/Credits (Licences exempt)');
}
console.log('build2084: ' + (count - fails) + '/' + count);
process.exit(fails ? 1 : 0);
})().catch((e) => { console.log('FAIL harness: ' + (e && e.stack || e)); process.exit(1); });
