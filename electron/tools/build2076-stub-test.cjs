'use strict';
/* BUILD 2076 — strict-2075 Y-1 scrub residual locks.
 * Location/selected-class destinations (all label forms),
 * second-label tails, quoted multiword destinations,
 * separator shapes ([node], node->, exit/, exit>, exit#,
 * exit;), unicode destination values, private/masterkey-class
 * credential labels, seed separator shapes, password/
 * passphrase multiword tails to EOL, phone slash + Persian-
 * digit variants. Survivors byte-identical, header claim
 * true, parity + idempotence both copies. */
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
  const DEST = ['location', 'site', 'region', 'city', 'country',
    'selected', 'current', 'primary', 'fallback', 'using', 'pop',
    'edge', 'cluster', 'downstream', 'resolver', 'forwarder'];
  const LEAKS = [];
  for (const d of DEST) {
    LEAKS.push([d + ' myserver', 'myserver'], [d + ': myserver', 'myserver'],
      [d + '=myserver', 'myserver'], ['{"' + d + '":"myserver"}', 'myserver'],
      ['"' + d + '" "myserver"', 'myserver'],
      ['<' + d + '>myserver</' + d + '>', 'myserver'],
      [d + ' "my server"', 'my server']);
  }
  LEAKS.push(
    ['server location myserver', 'myserver'],
    ['exit location myserver', 'myserver'],
    ['selected primary server location myserver', 'myserver'],
    ['selected config myserver', 'myserver'],
    ['server name myserver', 'myserver'],
    ['exit "my server"', 'my server'],
    ["node 'my server'", 'my server'],
    ['[node] myserver', 'myserver'], ['node->myserver', 'myserver'],
    ['exit/myserver', 'myserver'], ['exit>myserver', 'myserver'],
    ['exit#myserver', 'myserver'], ['exit;myserver', 'myserver'],
    ['exit：myserver', 'myserver'],
    ['exit сервер', 'сервер'], ['node münchen', 'münchen'],
    ['private abc123secret', 'abc123secret'],
    ['masterkey abc123secret', 'abc123secret'],
    ['encryptionkey abc123secret', 'abc123secret'],
    ['signingkey abc123secret', 'abc123secret'],
    ['accessKey abc123secret', 'abc123secret'],
    ['2fa abc123secret', 'abc123secret'],
    ['jwt abc123secret', 'abc123secret'],
    ['psw abc123secret', 'abc123secret'],
    ['passw abc123secret', 'abc123secret'],
    ['keypair abc123secret', 'abc123secret'],
    ['vault abc123secret', 'abc123secret'],
    ['private=abc123secret', 'abc123secret'],
    ['masterkey=abc123secret', 'abc123secret'],
    ['2fa=abc123secret', 'abc123secret'],
    ['{"private":"abc123secret"}', 'abc123secret'],
    ['<private>abc123secret</private>', 'abc123secret'],
    ['private key abc123secret', 'abc123secret'],
    ['access key abc123secret', 'abc123secret'],
    ['master key abc123secret', 'abc123secret'],
    ['auth token abc123secret', 'abc123secret'],
    ['vault token abc123secret', 'abc123secret'],
    ['user name bobsecret', 'bobsecret'],
    ['seed->abc123secret', 'abc123secret'],
    ['[seed] abc123secret', 'abc123secret'],
    ['seed/abc123secret', 'abc123secret'],
    ['password[abc123secret]', 'abc123secret'],
    ['exit[myserver]', 'myserver'],
    ['zone myserver', 'myserver'], ['client myserver', 'myserver'],
    ['refresh abc123secret', 'abc123secret'],
    ['1-555-123-4567', '555-123'],
    ['[seed] abc def ghi', 'def'],
    ['seed->abc def ghi', 'def'],
    ['passphrase: correct horse battery staple', 'horse'],
    ['password correct horse battery', 'horse'],
    ['passphrase correct horse', 'horse'],
    ['password->correct horse', 'horse'],
    ['0912/345/6789', '0912'],
    ['۰۹۱۲۳۴۵۶۷۸۹', '۰۹۱۲'],
    ['call ۰۹۱۲۳۴۵۶۷۸۹', '۰۹۱۲'],
    ['whatsapp ۰۹۱۲ ۳۴۵ ۶۷۸۹', '۰۹۱۲'],
    ['+۹۸ ۹۱۲ ۳۴۵ ۶۷۸۹', '۹۱۲'],
    /* prior rounds still redact */
    ['exit myserver', 'myserver'], ['node myserver', 'myserver'],
    ['mnemonic abc123secret', 'abc123secret'],
    ['seed phrase abc123secret', 'abc123secret'],
    ['call 09123456789', '09123456789'],
    ['session_id abc123secret', 'abc123secret'],
    ['{"exit":"myserver"}', 'myserver']);
  for (const [line, needle] of LEAKS) {
    const h = scrubLogLineForExport(line), r = scrubReportLogLine(line);
    ok(!h.includes(needle) && !r.includes(needle) && h === r,
      'Y-1: ' + line + ' redacted both copies', h + ' | ' + r);
  }
  const KEEP = ['exit code -1', '[exit code -1]', 'exit -1', 'exit:443',
    'node ready', 'node version 20', 'relay failed', 'login failed',
    'session established', 'dns failed', 'via tcp', 'connect timeout',
    'connected successfully', 'auth failed', 'token expired',
    'address in use', 'remote port 22', 'through tcp',
    'proxy mode enabled', 'monkey=banana', 'keyboard=us',
    'signal=strong', 'service.log', 'proc.exit', 'tcp:localhost:1080',
    'ember-host: heartbeat ok', 'recovery mode', 'backup failed',
    'seed count', 'wallet balance', 'entry point', 'origin header',
    'route table', 'tunnel mode', 'bridge mode', 'hop count',
    'cookie policy', 'pid=42', 'level=info', 'status=ok',
    'selected config', 'current version', 'active connections',
    'password required', 'password expired', 'password changed',
    'password strength', 'token missing', 'using tcp', 'using proxy',
    'edge case', 'vault sealed', 'vault ready', 'jwt expired',
    '2fa enabled', 'private mode', 'cluster size 3',
    'location services', 'country code', 'city name', 'pop count',
    'primary dns', 'selected server', 'current status',
    'fallback mode', 'resolver timeout', 'current ping',
    'version 2076 build 2076 ms 120', '12:34:56', '2024/05/12',
    'node server ready', 'host name resolution failed',
    '{"2fa":false}', 'resolved in 12ms', 'xray.exe',
    'plain line 2076', 'proc.exit tun-xray code -1', 'nodes[3]',
    'client connected', 'leader election', 'machine learning',
    '<password>[redacted]</password>', 'branch: main',
    'client 2024-01-15T10:23:45Z', 'agent: ready', 'worker: 4'];
  for (const keep of KEEP) {
    ok(scrubLogLineForExport(keep) === keep &&
       scrubReportLogLine(keep) === keep, 'Y-1 survivor: ' + keep,
       scrubLogLineForExport(keep));
  }
  /* parity corpus: label x separator x value, both copies */
  const labels = [...DEST, 'exit', 'node', 'relay', 'host', 'server',
    'seed', 'private', 'vault', 'jwt', 'password', 'passphrase'];
  const seps = [' ', ': ', '=', '->', '/', '>', '#', ';', ' is ', ' - '];
  const vals = ['myserver', 'ready', 'failed', 'config', 'сервер',
    '"my server"', 'abc123secret', '443'];
  let parityDiffs = 0, combos = 0;
  for (const l of labels) for (const s of seps) for (const v of vals) {
    const line = l + s + v; combos++;
    if (scrubLogLineForExport(line) !== scrubReportLogLine(line)) parityDiffs++;
    const once = scrubLogLineForExport(line);
    if (scrubLogLineForExport(once) !== once) parityDiffs++;
  }
  ok(parityDiffs === 0, 'Y-1 parity+idempotence corpus ' + combos +
    ' combos, 0 diffs', parityDiffs + ' diffs');
  /* header claim true of exported text */
  const os = require('os');
  const tmp = path.join(os.tmpdir(), 'ember2076-export-test.log');
  fs.writeFileSync(tmp, LEAKS.map(([l]) => l).join('\n') + '\n');
  const exp = exportServiceLogText(tmp, {});
  fs.unlinkSync(tmp);
  ok(exp.ok && /destinations and credentials removed/.test(exp.text) &&
     !/myserver|abc123secret|0912|۰۹۱۲|horse|сервер/.test(exp.text),
    'Y-1: export header true, no needle in exported text',
    exp.ok ? exp.text.slice(0, 200) : exp.error);
  /* mutation locks: Y-1 families present in BOTH copies */
  for (const [name, src] of [['host', hostSrc], ['report', appSrc]]) {
    ok(/location\|site\|region\|city\|country\|selected/.test(src) &&
       /master\[_-\]\?key/.test(src) && /keypair\|vault\|jwt\|2fa/.test(src) &&
       /SEP_ARROW/.test(src) && /reDestWhole/.test(src) &&
       /DIGITS = '0-9/.test(src) &&
       /passkey\|pass\[_-\]\?key\|onetimecode/.test(src) && /reCredWhole/.test(src) && /SEP_ANY/.test(src),
      'Y-1 mutation lock: keyword families in ' + name + ' copy');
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
  ok(ps1List.includes('build2077-stub-test.cjs'),
    'parity: build2077 suite registered');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
