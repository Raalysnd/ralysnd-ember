'use strict';
/* BUILD 2083 — owner-PC regression locks (2082 verdict: Lantern/
 * Mozilla/V2Ray all broken; 2069 Mozilla+Lantern worked).
 * L1 Lantern live poll must not pin adapter while not Connected;
 * pin clears on disconnect. L3 stale-TUN retry class broadened +
 * settle. M2 Mozilla clear stale TUN mode + one TUN-stage retry.
 * V2 V2Ray pre-flight validate exact config before TUN raise.
 * D1 diagnostic summary allowlisted fields only, both copies,
 * scrub body unchanged. Stamps 2083 + suite registration parity. */
const fs = require('fs');
const path = require('path');
const electronDir = path.join(__dirname, '..');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };
const appSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'app.js'), 'utf8');
const ctrlSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'controllers.js'), 'utf8');
const intSrc = fs.readFileSync(path.join(electronDir, 'host', 'integration.js'), 'utf8');
const hostSrc = fs.readFileSync(path.join(electronDir, 'host', 'host-log.js'), 'utf8');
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

/* L1: poll gate + pin clear */
{
  const live = extractFn(appSrc, 'async function paintLanternLive');
  ok(live.includes('if (connected)') &&
     live.indexOf('if (connected)') < live.indexOf('liveStats()'),
    'L1: liveStats polled only while Connected (no disconnected pin)');
  ok(intSrc.includes("if (path === '/vpn/disconnect') { lanternPinnedIdentity = null; lanternPinLost = false; lanternSweepReset(); }"),
    'L1: pin cleared on lantern disconnect [re-pinned final5 M-4 backoff reset]');
}
/* L3: stale-TUN class + settle */
{
  ok(ctrlSrc.includes('tun interface|configure tun'),
    'L3: stale-TUN retry matches owner HTTP500 tun-interface shape');
  ok(/already exists\|tun interface/.test(ctrlSrc) &&
     ctrlSrc.includes('adapter teardown is async'),
    'L3: settle wait before stale-TUN retry');
  const re = /set ipv4 address|object already exists|already exists|tun interface|configure tun|address.*(exists|in use)|interface.*address/i;
  ok(re.test('Lantern HTTP 500 for /vpn/connect: connecting tunnel: tun interface: tun0 address: 10.0.0.2'),
    'L3: gj.txt Lantern shape matches retry class');
  ok(!re.test('daemon reported error: authentication failed'),
    'L3: unrelated daemon error does not retry');
}
/* M2: Mozilla clear + retry, stage order preserved */
{
  const moz = extractFn(ctrlSrc, 'async _trafficProofConnect');
  ok(moz.includes("setSystemProxy('clear')") &&
     moz.indexOf("setSystemProxy('clear')") < moz.indexOf('tun-service-start'),
    'M2: stale TUN mode cleared before TUN stages');
  ok(moz.includes('tunAttempt >= 2') && moz.includes('tun retry after clear'),
    'M2: exactly one TUN-stage retry after clear');
  const order = ['tun-service-start', 'tun-settings', 'core-tun-on',
    'wait-core-tun'].map((s) => moz.indexOf("stage('" + s + "'"));
  order.push(moz.indexOf('traffic-proof'));
  ok(order.every((v, i) => v >= 0 && (i === 0 || v > order[i - 1])),
    'M2: named stage order preserved', JSON.stringify(order));
}
/* V2: pre-flight validate before start, both config shapes */
{
  const main = appSrc.slice(appSrc.indexOf('BUILD 2083 (V1/V2)'));
  ok(main.indexOf('v2ray.validateConfig') >= 0 &&
     main.indexOf('v2ray.validateConfig') < main.indexOf('await c.start'),
    'V2: validateConfig before c.start (TUN raise)');
  ok((appSrc.match(/v2ray\.validateConfig/g) || []).length >= 2,
    'V2: custom + regular config both pre-flighted');
}
/* D1: summary allowlist, parity, no leak, export header */
{
  const { diagnosticSummaryLines, exportServiceLogText, scrubLogText } =
    require(path.join(electronDir, 'host', 'host-log'));
  const rendererSummary = new Function(
    extractFn(appSrc, 'function diagnosticSummaryLines') +
    '\n;return diagnosticSummaryLines;')();
  const raw = [
    '2026-12-13T02:44:31 ember-service: FAILED engine=lantern error=secret-host.example.com password=hunter2',
    '2026-12-13T02:45:00 ember-service: lantern connect HTTP 500 tun interface: tun0 address: 10.1.2.3',
    '2026-12-13T02:46:00 ember-host: done (tun-residue=1) index=11 socksPort=10808',
    '2026-12-13T02:47:00 shell mozilla connect stage: wait-core-tun',
    '2026-12-13T02:48:00 shell lantern proof FAILED: exit unchanged user@evil.example',
  ];
  const h = diagnosticSummaryLines(raw), r = rendererSummary(raw);
  ok(JSON.stringify(h) === JSON.stringify(r), 'D1: summary parity both copies',
    JSON.stringify(h) + ' | ' + JSON.stringify(r));
  const joined = h.join('\n');
  ok(joined.includes('lantern FAILED count: 1') &&
     joined.includes('500x1') && joined.includes('tun-residue values: 1') &&
     joined.includes('adapter indices: 11') &&
     joined.includes('wait-core-tun') &&
     joined.includes('2026-12-13T02:44:31'),
    'D1: summary carries diagnosable fields', joined);
  for (const needle of ['secret-host', 'hunter2', '10.1.2.3', 'evil.example', 'password']) {
    ok(!joined.includes(needle), 'D1: summary leaks no ' + needle);
  }
  ok(hostSrc.includes('diagnosticSummaryLines(all)') &&
     appSrc.includes('diagnosticSummaryLines(rawTail)'),
    'D1: export + problem report carry summary');
  ok(!scrubLogText(raw.join('\n')).includes('hunter2'),
    'D1: scrub body still fail-closed');
}
/* stamps + registration parity */
{
  ok(appSrc.includes('BUILD 2086') && appSrc.includes('BUILD 2109'),
    'stamps: rail/footer 2099');
  const tpl = fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8');
  ok(!tpl.includes('v2093') && tpl.includes('BUILD 2109') && tpl.includes('BUILD 2109'),
    'stamps: templates 2099');
  const ps1 = fs.readFileSync(path.join(electronDir, '..', 'scripts', 'build-windows.ps1'), 'utf8');
  const runner = fs.readFileSync(path.join(__dirname, 'run-stub-suites.cjs'), 'utf8');
  ok(ps1.includes("'build2083-stub-test.cjs'") &&
     runner.includes("'build2083-stub-test.cjs'") &&
     /BuildNumber = 2109/.test(ps1),
    'stamps: suite registered ps1+runner, BuildNumber 2109');
  ok(!appSrc.split('\n').filter(l => l.includes("bind('account-about'") ||
       l.includes("bind('account-credits'")).join('\n').includes('armanlife') &&
     appSrc.includes('Source: patterniha. Ember shell and service are original work.'),
    'laws/2106: only patterniha named as source in About/Credits (Licences exempt)');
}
console.log('build2083: ' + (count - fails) + '/' + count);
process.exit(fails ? 1 : 0);
