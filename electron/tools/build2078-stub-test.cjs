'use strict';
/* BUILD 2078 — strict-2077 AA-1/AA-2 scrub residual locks.
 * Structural: label-form generalization (dotted exit.node /
 * config.exit, possessive-hyphen my-exit/my-hub, quoted
 * 'exit'/"password", XML with attributes), tail-boundary
 * generalization (delimiter shield seed alpha; bravo /
 * exit ready; myserver / password abc;123secret, field-
 * boundary shield exit ready status=ok myserver), encoded/
 * unicode separators (%3D &#61; small/ratio colon ~+&%\),
 * realm/uplink/channel/link/switch + keyfile/keychain/
 * accesscode/productkey/cdkey synonyms, phone variants
 * (44 20 7946 0018, 202-555-0123, bare 02122334455 /
 * 9123456789). Survivors byte-identical, header claim true,
 * parity + idempotence both copies. */
const fs = require('fs');
const path = require('path');
const electronDir = path.join(__dirname, '..');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };
const appSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'app.js'), 'utf8');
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

{
  const { scrubLogLineForExport, exportServiceLogText } =
    require(path.join(electronDir, 'host', 'host-log'));
  const scrubReportLogLine = new Function(
    extractFn(appSrc, 'function scrubReportLogLine') + '\n;return scrubReportLogLine;')();
  const LEAKS = [
    /* AA-1 dotted labels (+ idempotence shape) */
    ['exit.node myserver', 'myserver'],
    ['config.exit myserver', 'myserver'],
    ['net.exit: myserver', 'myserver'],
    ['my.exit=myserver', 'myserver'],
    ['exit.node: myserver', 'myserver'],
    ['a.b.exit myserver', 'myserver'],
    ['config.password abc123secret', 'abc123secret'],
    ['my.token abc123secret', 'abc123secret'],
    ['net.hub myserver', 'myserver'],
    ['exit.myserver', 'myserver'],
    ['password.abc123secret', 'abc123secret'],
    /* AA-1 hyphen-prefixed labels */
    ['my-exit myserver', 'myserver'], ['my-hub myserver', 'myserver'],
    ['our-exit myserver', 'myserver'],
    ['your-hub myserver', 'myserver'],
    ['my-server myserver', 'myserver'],
    ['my-node myserver', 'myserver'],
    /* AA-1 quoted labels */
    ["'exit' myserver", 'myserver'], ['"exit" myserver', 'myserver'],
    ["'password' abc123secret", 'abc123secret'],
    ['"password" abc123secret', 'abc123secret'],
    ['`exit` myserver', 'myserver'],
    ["'exit': myserver", 'myserver'],
    ['"hub" myserver', 'myserver'],
    ["'seed' alpha bravo", 'bravo'],
    /* AA-1 XML with attributes / unpaired / self-closing */
    ['<exit name="x">myserver</exit>', 'myserver'],
    ['<password type="text">abc123secret</password>', 'abc123secret'],
    ['<hub id="1">myserver</hub>', 'myserver'],
    ['<exit name="myserver"/>', 'myserver'],
    ['<password value="abc123secret"/>', 'abc123secret'],
    ['<password type="text">abc123secret', 'abc123secret'],
    ['<config.exit>myserver</config.exit>', 'myserver'],
    /* AA-1 delimiter shield */
    ['seed alpha; bravo charlie', 'bravo'],
    ['exit ready; myserver', 'myserver'],
    ['token expired; abc123secret', 'abc123secret'],
    ['password required; correct horse', 'horse'],
    ['exit ready ) myserver', 'myserver'],
    ['seed alpha ] bravo', 'bravo'],
    ['password abc;123secret', '123secret'],
    ['exit ready; status=ok; myserver', 'myserver'],
    ['exit myserver; otherhost', 'otherhost'],
    ['token expired } abc123secret', 'abc123secret'],
    ['exit ) myserver', 'myserver'], ['exit ] myserver', 'myserver'],
    ['exit ; myserver', 'myserver'],
    ['exit ready; 1.2.3.4', '1.2.3.4'],
    /* AA-1 field-boundary shield */
    ['exit ready status=ok myserver', 'myserver'],
    ['seed alpha status=ok bravo', 'bravo'],
    ['exit ready status=myserver', 'myserver'],
    ['exit status=ok myserver', 'myserver'],
    ['exit status=myserver', 'myserver'],
    ['exit ready "status":"ok" myserver', 'myserver'],
    ['exit ready status: ok myserver', 'myserver'],
    ['seed alpha mode=fast bravo', 'bravo'],
    ['password required attempt=2 correct horse', 'horse'],
    ['password status=ok abc123secret', 'abc123secret'],
    /* AA-2 encoded/unicode/punct separators */
    ['exit~myserver', 'myserver'], ['exit+myserver', 'myserver'],
    ['exit&myserver', 'myserver'], ['exit%myserver', 'myserver'],
    ['exit\\myserver', 'myserver'],
    ['password~abc123secret', 'abc123secret'],
    ['password%3Dabc123secret', 'abc123secret'],
    ['exit%3Amyserver', 'myserver'],
    ['password%20abc123secret', 'abc123secret'],
    ['password&#61;abc123secret', 'abc123secret'],
    ['password&nbsp;abc123secret', 'abc123secret'],
    ['exit﹕myserver', 'myserver'], ['exit∶myserver', 'myserver'],
    ['password%3dabc123secret', 'abc123secret'],
    ['password&#x3d;abc123secret', 'abc123secret'],
    ['exit&#58;myserver', 'myserver'],
    ['password&equals;abc123secret', 'abc123secret'],
    ['exit&colon;myserver', 'myserver'],
    ['exit﹦myserver', 'myserver'],
    ['hub\\myserver', 'myserver'],
    ['realm~myserver', 'myserver'],
    ['keychain%3Dabc123secret', 'abc123secret'],
    /* AA-2 synonyms */
    ['realm myserver', 'myserver'], ['uplink myserver', 'myserver'],
    ['downlink myserver', 'myserver'],
    ['channel myserver', 'myserver'], ['link myserver', 'myserver'],
    ['switch myserver', 'myserver'],
    ['realm=myserver', 'myserver'], ['channel=myserver', 'myserver'],
    ['combination abc123secret', 'abc123secret'],
    ['cipher abc123secret', 'abc123secret'],
    ['keyfile abc123secret', 'abc123secret'],
    ['keytab abc123secret', 'abc123secret'],
    ['keychain abc123secret', 'abc123secret'],
    ['keyring abc123secret', 'abc123secret'],
    ['accesscode abc123secret', 'abc123secret'],
    ['securitycode abc123secret', 'abc123secret'],
    ['unlockcode abc123secret', 'abc123secret'],
    ['resetcode abc123secret', 'abc123secret'],
    ['verifycode abc123secret', 'abc123secret'],
    ['productkey abc123secret', 'abc123secret'],
    ['cdkey abc123secret', 'abc123secret'],
    ['key file abc123secret', 'abc123secret'],
    ['key chain abc123secret', 'abc123secret'],
    ['access code abc123secret', 'abc123secret'],
    ['product key abc123secret', 'abc123secret'],
    ['cd key abc123secret', 'abc123secret'],
    ['key-file abc123secret', 'abc123secret'],
    ['access-code abc123secret', 'abc123secret'],
    ['keyfile_abc123secret', 'abc123secret'],
    ['realm_myserver', 'myserver'],
    /* AA-2 phones */
    ['44 20 7946 0018', '7946'], ['202-555-0123', '555'],
    ['12025550123', '12025550123'], ['02122334455', '02122334455'],
    ['9123456789', '9123456789'], ['202 555 0123', '555'],
    ['912 345 6789', '912'], ['44-20-7946-0018', '7946'],
    ['021 2233 4455', '2233'],
    /* prior rounds still redact */
    ['exit myserver', 'myserver'], ['seed alpha bravo', 'bravo'],
    ['pass phrase abc123secret', 'abc123secret'],
    ['hub myserver', 'myserver'], ['passkey abc123secret', 'abc123secret'],
    ['00989123456789', '00989123456789'],
    ['exit,myserver', 'myserver'], ['exit→myserver', 'myserver'],
    /* qwen adversarial candidates, verified + locked */
    ['pass.word=abc123secret', 'abc123secret'],
    ['%70assword=hunter2secret', 'hunter2secret'],
    ['202–555–0123', '555'],
    ['password = hunter2secret', 'hunter2secret'],
    ['exit_node=abc123secret', 'abc123secret'],
    /* glm adversarial candidates, verified + locked */
    ['exit・myserver', 'myserver'], ['442079460018', '442079460018'],
    ['exit%253Dmyserver', 'myserver'],
    ["'exit'%3Dmyserver", 'myserver'],
    ['dial [2001:db8::1]:443 fe80::1ff:fe23:4567 user a.b@example.com host x.example.gov:443 time 12:34:56 file service.log', 'fe80']];
  for (const [line, needle] of LEAKS) {
    const h = scrubLogLineForExport(line), r = scrubReportLogLine(line);
    ok(!h.includes(needle) && !r.includes(needle) && h === r &&
       scrubLogLineForExport(h) === h,
      'AA: ' + line + ' redacted both copies, idempotent', h + ' | ' + r);
  }
  const KEEP = ['password required', 'token missing', 'seed count',
    'vault sealed', 'jwt expired', '2fa enabled', 'private mode',
    'login failed', 'session established', 'recovery mode',
    'cookie policy', 'exit code -1', '[exit code -1]', 'code 200',
    'ping 12ms', 'locale en-US', 'locale=fr-FR', 'entry point',
    'group policy', 'selected config', 'current version',
    'edge case', 'branch: main', 'monkey=banana', 'keyboard=us',
    'service.log', 'proc.exit', 'proc.exit tun-xray code -1',
    'node ready', 'relay failed', 'dns failed', 'using tcp',
    'primary dns', 'selected server', 'location services',
    'country code', 'area code 212', 'hub count', 'pool size 3',
    'cache hit', 'front end', 'point of sale', 'place holder',
    'two factor enabled', 'basic auth failed', 'passkey registered',
    'biometric enabled', 'ember-host: heartbeat ok',
    'exit ready status=ok', 'exit status=ok',
    'exit code -1; node ready', 'password required; token missing',
    'token missing; retry later', 'seed count 3; node ready',
    'link ready', 'link up', 'link down', 'switch mode',
    'switch on', 'channel ready', 'realm ready', 'cipher suite',
    'key file loaded', 'access code required',
    'product key required', 'exit ready. node ready',
    'build 2078', 'epoch 1735689600', 'date 2024-05-12',
    'time 12:34:56', 'queue: 12 items', 'lag -12ms', 'nodes[3]',
    'front-end ready', 'host name resolution failed',
    'accepted tcp:localhost:1080', 'auth failed',
    'plain line 2078', 'xray.exe', 'tcp:localhost:1080',
    'seed alpha beta main', '12 34 56',
    'time 12:34:56 file service.log proc.exit xray.exe tcp:localhost plain line 2078',
    'client 2024-01-15T10:23:45Z',
    'tcp:localhost level=info pid=42 status=ok monkey=banana keyboard=us auth failed',
    'cipher TLS_AES_256', 'locale C.UTF-8', 'locale en_US',
    'turkey=stuffing', 'monkey wrench', 'my-host: heartbeat ok',
    'host: localhost', 'EXIT READY STATUS=OK', 'channel 6',
    'switch port 22'];
  for (const keep of KEEP) {
    ok(scrubLogLineForExport(keep) === keep &&
       scrubReportLogLine(keep) === keep, 'AA survivor: ' + keep,
       scrubLogLineForExport(keep));
  }
  /* structured remainder preserved */
  ok(scrubLogLineForExport('{"secret":"correct horse","status":"ok"}') ===
     '{"secret":[redacted],"status":"ok"}',
    'AA: JSON field boundary preserved',
    scrubLogLineForExport('{"secret":"correct horse","status":"ok"}'));
  ok(scrubLogLineForExport('exit myserver status=ok') ===
     'exit [host] status=ok', 'AA: field boundary preserved',
    scrubLogLineForExport('exit myserver status=ok'));
  ok(scrubLogLineForExport('exit ready status=ok myserver') ===
     'exit ready status=ok [host]', 'AA: shield remainder redacted',
    scrubLogLineForExport('exit ready status=ok myserver'));
  /* parity corpus: label x separator x value, both copies */
  const labels = ['exit', 'exit.node', 'config.exit', 'my-exit',
    'my-hub', "'exit'", 'hub', 'realm', 'channel', 'link',
    'switch', 'password', 'config.password', 'seed', 'token',
    'keyfile', 'keychain', 'accesscode', 'productkey', 'cdkey',
    'cipher', 'place', 'pool', 'locale', 'pass phrase'];
  const seps = [' ', ': ', '=', '~', '+', '&', '%', '\\', '%3D',
    '%3A', '%20', '&#61;', '&nbsp;', '﹕', '∶', ',', ' -- ',
    '→', '(', '{', '<', '"', ' is ', ' equals ', '->', '/',
    '; ', ' status=ok ', '; status=ok ', ' ) ', ' ] ', ' } '];
  const vals = ['myserver', 'ready', 'failed', 'alpha bravo',
    'correct horse', 'abc123secret', '443', 'en-US',
    'ready; myserver', 'ready status=ok myserver'];
  let parityDiffs = 0, combos = 0;
  for (const l of labels) for (const s of seps) for (const v of vals) {
    const line = l + s + v; combos++;
    if (scrubLogLineForExport(line) !== scrubReportLogLine(line)) parityDiffs++;
    const once = scrubLogLineForExport(line);
    if (scrubLogLineForExport(once) !== once) parityDiffs++;
    if (/myserver|abc123secret|bravo|horse/.test(once)) parityDiffs++;
  }
  ok(parityDiffs === 0, 'AA parity+idempotence+leak corpus ' + combos +
    ' combos, 0 diffs', parityDiffs + ' diffs');
  /* header claim true of exported text */
  const os = require('os');
  const tmp = path.join(os.tmpdir(), 'ember2078-export-test.log');
  fs.writeFileSync(tmp, LEAKS.map(([l]) => l).join('\n') + '\n');
  const exp = exportServiceLogText(tmp, {});
  fs.unlinkSync(tmp);
  ok(exp.ok && /destinations and credentials removed/.test(exp.text) &&
     !/myserver|abc123secret|bravo|horse|7946|02122334455/.test(exp.text),
    'AA: export header true, no needle in exported text',
    exp.ok ? exp.text.slice(0, 200) : exp.error);
  /* mutation locks: AA structural families present in BOTH copies */
  for (const [name, src] of [['host', hostSrc], ['report', appSrc]]) {
    ok(/reCredShield/.test(src) && /reDestShield/.test(src) &&
       /scrubShieldRest/.test(src) && /tailFieldStart/.test(src) &&
       /SEP_ENCODED/.test(src) && /SEP_PUNCT/.test(src) &&
       /SEP_CLOSE/.test(src) && /scrubDotted/.test(src) &&
       /realm\|uplink\|downlink\|channel\|link\|switch/.test(src) &&
       /combination\|cipher/.test(src) &&
       /access\[_-\]\?code/.test(src) &&
       src.includes(String.raw`(?:my|our|your|the|this|that)-`),
      'AA mutation lock: structural families in ' + name + ' copy');
  }
}

/* stamps + suite registration parity */
{
  ok(appSrc.includes('BUILD 2086') && appSrc.includes('BUILD 2109'),
    'stamps: rail/footer 2099');
  const tpl = fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8');
  ok(!tpl.includes('v2093') && tpl.includes('BUILD 2109') && tpl.includes('BUILD 2109'),
    'stamps: templates 2099');
  const ps1 = fs.readFileSync(path.join(electronDir, '..', 'scripts', 'build-windows.ps1'), 'utf8');
  const ps1List = [...ps1.match(/\$stubSuites = @\(([\s\S]*?)\n\)/)[1]
    .matchAll(/'([\w.-]+\.cjs)'/g)].map((m) => m[1]);
  const runner = fs.readFileSync(path.join(__dirname, 'run-stub-suites.cjs'), 'utf8');
  const runnerList = [...runner.match(/const SUITES = \[([\s\S]*?)\];/)[1]
    .matchAll(/'([\w.-]+\.cjs)'/g)].map((m) => m[1]);
  ok(JSON.stringify(runnerList) ===
     JSON.stringify([...ps1List, 'http-api-contract-suite.cjs', 'contract-suite.cjs']),
    'parity: runner == ps1 + 2 contract');
  ok(ps1List.includes('build2078-stub-test.cjs'),
    'parity: build2078 suite registered');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
