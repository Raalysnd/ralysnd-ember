'use strict';
/* BUILD 2085 — owner-PC 2084 verdict locks:
 * M-scroll: Mozilla server list is a real scroll container
 *   (panel flex column min-height:0, #mozilla-servers-live
 *   overflow-y:auto) — was clipped at 5-6 rows, no scroll.
 * L-shape: Lantern servers/selected/select use radiance's real
 *   wire shape ({tag,type,location{country,city}}, {server,
 *   exists}, POST {tag}) — was {id,name} + POST {id}: every row
 *   'Server', empty id, dead click. List mount scrolls.
 * V-stdout: xray errors are STDOUT-only ("Failed to start:");
 *   validateConfig/spawnThrowaway/proc-manager capture them —
 *   was stderr-only: rejection "no detail", exit lastError="".
 * Stamps 2085 + suite registration parity. */
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const electronDir = path.join(__dirname, '..');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };
const appSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'app.js'), 'utf8');
const ctrlSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'controllers.js'), 'utf8');
const tpl = JSON.parse(fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8'));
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

/* M-scroll */
{
  const moz = tpl.mozilla;
  ok(moz.includes('id="mozilla-servers-live" class="scroll"') &&
     /mozilla-servers-live[^>]*overflow-y:auto/.test(moz) &&
     /mozilla-servers-live[^>]*min-height:0/.test(moz),
    'M-scroll: mozilla-servers-live is overflow-y:auto + min-height:0');
  ok(/class="panel" style="flex:1;display:flex;flex-direction:column;min-height:0">\s*<div class="phead"/.test(moz),
    'M-scroll: Servers panel is flex column min-height:0 (list can shrink+scroll)');
  const v2 = tpl.v2ray;
  ok(/overflow-y:auto/.test(v2), 'M-scroll: v2ray list scroll shape unchanged (reference)');
}

/* L-shape: real radiance fixture through the normalizers */
{
  const fns = ['function lanternServerNormalize', 'function lanternServersNormalize',
    'function lanternSelectedNormalize'].map(m => extractFn(ctrlSrc, m)).join('\n');
  const api = new Function(fns +
    '\n;return { lanternServerNormalize, lanternServersNormalize, lanternSelectedNormalize };')();
  const wire = [
    { tag: 'lantern-de-1', type: 'samizdat', isLantern: true,
      outbound: { type: 'samizdat', tag: 'lantern-de-1' },
      location: { country: 'Germany', city: 'Frankfurt', country_code: 'DE' } },
    { tag: 'lantern-nl-1', type: 'wireguard', isLantern: true,
      endpoint: { type: 'wireguard', tag: 'lantern-nl-1' },
      location: { country: 'Netherlands', city: 'Amsterdam', country_code: 'NL' } },
    { tag: '', type: 'samizdat', isLantern: true, location: {} },
  ];
  const list = api.lanternServersNormalize(wire);
  ok(list.length === 2 && list[0].id === 'lantern-de-1' &&
     list[0].name === 'Frankfurt · Germany' && list[0].city === 'Frankfurt' &&
     list[0].country === 'Germany' && list[0].protocol === 'samizdat',
    'L-shape: /servers tag+location normalize to id/name/city/country', JSON.stringify(list));
  const sel = api.lanternSelectedNormalize({ server: wire[1], exists: true });
  ok(sel && sel.id === 'lantern-nl-1' && sel.name === 'Amsterdam · Netherlands',
    'L-shape: /server/selected {server,exists} unwraps');
  ok(api.lanternSelectedNormalize({ server: null, exists: false }) === null,
    'L-shape: exists=false -> null (Automatic)');
  ok(ctrlSrc.includes("'/server/selected', { tag: String(id || '') }"),
    'L-shape: selectServer POSTs TagRequest {tag}, not {id}');
  ok(ctrlSrc.includes('lanternServersNormalize(await this.call') &&
     ctrlSrc.includes('lanternSelectedNormalize(await this.call'),
    'L-shape: servers()/selected() normalize at the controller door');
  ok(/id="lantern-servers" class="scroll" style="max-height:300px;overflow-y:auto/.test(appSrc),
    'L-shape: lantern-servers mount scrolls (max-height + overflow-y:auto)');
}

/* V-stdout */
{
  const { coreErrorDetail } = require(path.join(electronDir, 'host', 'v2ray-manager'));
  const xrayOut = 'Xray 26.12.8 (Xray, Penetrates Everything.)\n' +
    '2026/12/14 [Info] infra/conf/serial: Reading config\n' +
    'Failed to start: main: failed to load config files: [x.json] > infra/conf: bad port\n';
  ok(coreErrorDetail(xrayOut, '') ===
     'Failed to start: main: failed to load config files: [x.json] > infra/conf: bad port',
    'V-stdout: coreErrorDetail picks Failed-to-start from stdout (stderr empty)');
  ok(coreErrorDetail('', 'FATAL sing-box bad config').includes('FATAL'),
    'V-stdout: sing-box FATAL from stderr still picked');
  const mgrSrc = fs.readFileSync(path.join(electronDir, 'host', 'v2ray-manager.js'), 'utf8');
  ok((mgrSrc.match(/child\.stdout\.on\('data'/g) || []).length >= 2,
    'V-stdout: validateConfig + spawnThrowaway both capture stdout');
  const procSrc = fs.readFileSync(path.join(electronDir, 'host', 'proc-manager.js'), 'utf8');
  ok(procSrc.includes('stdoutError') && procSrc.includes('Failed to start:'),
    'V-stdout: proc-manager lastErrorLine captures stdout error lines');
  const { ProcManager } = require(path.join(electronDir, 'host', 'proc-manager'));
  const logs = [];
  const pm = new ProcManager({ log: { log: (l) => logs.push(l) } });
  const rec = { state: { name: 'xray', lastErrorLine: '' } };
  pm.handleLine(rec, 'stdout', 'Failed to start: main: bad config');
  ok(rec.state.lastErrorLine === 'Failed to start: main: bad config' &&
     logs.some(l => l.includes('xray stdout: Failed to start')),
    'V-stdout: handleLine records + logs xray stdout failure (no silent exit)');
  const rec2 = { state: { name: 'xray', lastErrorLine: '' } };
  pm.handleLine(rec2, 'stdout', '2026/12/14 [Warning] common/errors: deprecated');
  ok(rec2.state.lastErrorLine === '',
    'V-stdout: ordinary stdout warning does not become lastErrorLine');
}

/* stamps + registration parity */
{
  ok(appSrc.includes('BUILD 2086') && appSrc.includes('BUILD 2108'),
    'stamps: rail/footer 2099');
  const tplRaw = fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8');
  ok(!tplRaw.includes('v2093') && tplRaw.includes('BUILD 2108') && tplRaw.includes('BUILD 2108'),
    'stamps: templates 2099');
  const ps1 = fs.readFileSync(path.join(electronDir, '..', 'scripts', 'build-windows.ps1'), 'utf8');
  const runner = fs.readFileSync(path.join(__dirname, 'run-stub-suites.cjs'), 'utf8');
  ok(ps1.includes("'build2086-stub-test.cjs'") &&
     runner.includes("'build2086-stub-test.cjs'") &&
     /BuildNumber = 2108/.test(ps1),
    'stamps: suite registered ps1+runner, BuildNumber 2095');
}
console.log('build2085: ' + (count - fails) + '/' + count);
process.exit(fails ? 1 : 0);
