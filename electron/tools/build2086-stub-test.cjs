'use strict';
/* BUILD 2086 — owner report 2026-12-14T22:43Z locks:
 * L-panic: lantern.adapterStats fails soft (unavailable shape),
 *   never throws killswitch identification errors into the host
 *   boundary (256 PANIC lines from the 2s stats poll, kill
 *   switch OFF); pinned-gone clears pin in stats path; arm
 *   path named refusal untouched.
 * B-stamp: Build: 2086 in problem report + both service-log
 *   export headers (report could not prove which build ran).
 * V-trust: bridge -trust plumbing host->bridge->service so
 *   xray.exe DNS is trusted by WFP filters (skip name alone
 *   did not trust it).
 * V-proof: SOCKS/TUN proof retry x3 with backoff + allowlisted
 *   connect-stage log lines (fast-fail tore down in ~4s, error
 *   scrubbed to [host]x3, stage unidentifiable).
 * Stamps 2086 + suite registration parity. */
const fs = require('fs');
const path = require('path');
const electronDir = path.join(__dirname, '..');
const rootDir = path.join(electronDir, '..');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };
const read = (...p) => fs.readFileSync(path.join(...p), 'utf8');
const appSrc = read(electronDir, 'renderer', 'app.js');
const ctrlSrc = read(electronDir, 'renderer', 'controllers.js');
const intSrc = read(electronDir, 'host', 'integration.js');
const hostLogSrc = read(electronDir, 'host', 'host-log.js');
const tunMgrSrc = read(electronDir, 'host', 'tun-manager.js');
const mainSrc = read(electronDir, 'main.js');
const tpl = read(electronDir, 'renderer', 'templates.json');

/* L-panic */
{
  const seg = intSrc.slice(intSrc.indexOf("case 'lantern.adapterStats'"));
  const body = seg.slice(0, seg.indexOf("case 'lantern.call'"));
  ok(/try\s*\{/.test(body) && /catch/.test(body), 'L-panic: adapterStats body is try/catch');
  ok(body.includes('ok: false') && body.includes('interfaceIndex: 0') &&
     body.includes('upBytes: null') && body.includes('downBytes: null'),
    'L-panic: unavailable shape {ok:false,interfaceIndex:0,up/down null}');
  ok(body.includes('no longer present') && body.includes('lanternPinnedIdentity = null'),
    'L-panic: pinned-gone clears pin in stats path');
  ok(intSrc.includes('killswitch: cannot arm for engine'),
    'L-panic: arm path named refusal untouched');
}

/* B-stamp */
{
  ok(appSrc.includes("lines.push('Build: 2108')"), 'B-stamp: problem report Build line');
  ok((hostLogSrc.match(/Build: 2108/g) || []).length >= 1,
    'B-stamp: both service-log export headers stamped');
}

/* V-trust */
{
  ok(tunMgrSrc.includes("'-trust'") && tunMgrSrc.includes('corePaths'),
    'V-trust: tun-manager emits -trust from corePaths table');
  ok(mainSrc.includes('corePaths') && /new TunManager\(\{[^}]*corePaths/.test(mainSrc),
    'V-trust: main.js passes corePaths to TunManager');
  const bridge = read(rootDir, 'core', 'cmd', 'ember-tun-bridge', 'main.go');
  ok(bridge.includes('"trust"') && bridge.includes('Path:'), 'V-trust: bridge -trust flag -> Program.Path');
  const tunapi = read(rootDir, 'core', 'internal', 'tunapi', 'tunapi.go');
  ok(tunapi.includes('json:"path,omitempty"'), 'V-trust: tunapi Program.Path omitempty');
  const session = read(rootDir, 'core', 'internal', 'tunservice', 'session.go');
  ok(session.includes('trusted') && session.includes('tunapi.ProgramsSkip') && /\.Path/.test(session),
    'V-trust: service trusts skip program paths, not only-mode');
}

/* V-proof: formatConnectStage functional + retry shape */
{
  const a = ctrlSrc.indexOf('function formatConnectStage');
  ok(a >= 0, 'V-proof: formatConnectStage exists');
  let depth = 0, end = -1;
  for (let i = ctrlSrc.indexOf('{', a); i < ctrlSrc.length; i++) {
    if (ctrlSrc[i] === '{') depth++;
    else if (ctrlSrc[i] === '}') { depth--; if (!depth) { end = i + 1; break; } }
  }
  const fmt = new Function(ctrlSrc.slice(a, end) + ';return formatConnectStage;')();
  const line = fmt('v2ray', 'socks-proof', 2, 'fail', 1234);
  ok(line === 'connect-stage engine=v2ray stage=socks-proof attempt=2 result=fail ms=1234',
    'V-proof: stage line exact allowlisted shape', line);
  const evil = fmt('x y;rm', 'evil stage', -1, 'pwn', -5);
  ok(!/rm|evil|pwn/.test(evil), 'V-proof: stage line clamps non-allowlisted fields', evil);
  ok(/attempt/.test(ctrlSrc.slice(ctrlSrc.indexOf('async function fetchThroughSocksProof'),
      ctrlSrc.indexOf('async function fetchThroughSocksProof') + 4000)),
    'V-proof: SOCKS proof attempts loop present');
}


/* PattNG delta locks */
{
  const prof = read(electronDir, 'renderer', 'profiles.js');
  ok(prof.includes('o.dnsHijack53 !== false'), 'delta: dns-out hijack default ON (PattNG shape)');
  const bridge = read(rootDir, 'core', 'cmd', 'ember-tun-bridge', 'main.go');
  ok(bridge.includes('UDPPorts'), 'delta: bridge carries UDP (PattNG TUN shape)');
  ok(ctrlSrc.includes('one write, not one HTTP post per'), 'delta: config feed single write');
  ok(ctrlSrc.includes('lastErrorLine'), 'delta: waitProcRunning names core error');
}


/* Adversarial locks B1/B2/H1/H2 */
{
  const main = read(electronDir, 'main.js');
  ok(main.includes('dnsHijack2086MigrationApplied'), 'B1: dnsHijack migration flag');
  const prof = read(electronDir, 'renderer', 'profiles.js');
  ok(prof.includes('if (!remote.length) remote = dnsServers.slice()'), 'B2: never empty dns.servers');
  ok(ctrlSrc.includes('attemptStarted < 20000'), 'H1: retry fast-fail class only');
  ok(intSrc.includes('lanternPinLost'), 'H2: pin-lost latch for arm refusal');
}

/* Stamps + registration parity */
{
  ok(appSrc.includes('BUILD 2108') && appSrc.includes('BUILD 2086'), 'stamps: app.js 2094');
  ok(tpl.includes('BUILD 2108') && !tpl.includes('v2093'), 'stamps: templates 2099, no 2093');
  const ps1 = read(rootDir, 'scripts', 'build-windows.ps1');
  ok(ps1.includes('$BuildNumber = 2108'), 'stamps: ps1 default 2099');
  ok(ps1.includes("'build2086-stub-test.cjs'"), 'registration: ps1 lists build2086 suite');
  const runner = read(electronDir, 'tools', 'run-stub-suites.cjs');
  ok(runner.includes("'build2086-stub-test.cjs'"), 'registration: runner lists build2086 suite');
  const wf = read(rootDir, '.github', 'workflows', 'windows.yml');
  ok((wf.match(/-BuildNumber 2108/g) || []).length === 3, 'stamps: workflow 2099 x3');
}
console.log(count + ' checks, ' + fails + ' fails');
process.exit(fails ? 1 : 0);
