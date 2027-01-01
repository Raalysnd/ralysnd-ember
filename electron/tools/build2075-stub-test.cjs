'use strict';
/* BUILD 2076 — strict-2074 X-1 scrub residual locks.
 * Keyword-family generalization (single CRED_STEMS/DEST_WORDS
 * definitions driving space/[:=|]/quoted/JSON/XML sites in
 * both copies): exit/node/relay destinations, mnemonic/seed/
 * recovery/backup credentials, bare local phones. Survivors
 * byte-identical, header claim true, parity both copies. */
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
  /* X-1 named shapes, every case/punct/JSON form */
  const LEAKS = [
    ['exit myserver', 'myserver'], ['node myserver', 'myserver'],
    ['relay myserver', 'myserver'], ['Exit myserver', 'myserver'],
    ['EXIT: myserver', 'myserver'], ['exit: myserver', 'myserver'],
    ['exit=myserver', 'myserver'], ['node=myserver', 'myserver'],
    ['relay: myserver', 'myserver'], ['"exit" "myserver"', 'myserver'],
    ['{"exit":"myserver"}', 'myserver'], ['{"node":"myserver"}', 'myserver'],
    ['{"relay":"myserver"}', 'myserver'], ['{"host":"myserver"}', 'myserver'],
    ['mnemonic abc123secret', 'abc123secret'],
    ['seed abc123secret', 'abc123secret'],
    ['seed_phrase abc123secret', 'abc123secret'],
    ['recovery abc123secret', 'abc123secret'],
    ['backup_code abc123secret', 'abc123secret'],
    ['call 09123456789', '09123456789'],
    ['whatsapp 09123456789', '09123456789'],
    ['sms 09123456789', '09123456789'],
    /* family generalization beyond named shapes */
    ['egress myserver', 'myserver'], ['ingress myserver', 'myserver'],
    ['hop myserver', 'myserver'], ['next_hop myserver', 'myserver'],
    ['backend myserver', 'myserver'], ['outbound myserver', 'myserver'],
    ['inbound myserver', 'myserver'], ['entry myserver', 'myserver'],
    ['origin myserver', 'myserver'], ['route myserver', 'myserver'],
    ['tunnel myserver', 'myserver'], ['bridge myserver', 'myserver'],
    ['exit node myserver', 'myserver'], ['relay server myserver', 'myserver'],
    ['exit is myserver', 'myserver'], ['exit - myserver', 'myserver'],
    ['exit_node=myserver', 'myserver'],
    ['relay (myserver)', 'myserver'], ['node: [myserver]', 'myserver'], ['EXIT|myserver', 'myserver'],
    ['seed phrase abc123secret', 'abc123secret'],
    ['backup phrase abc123secret', 'abc123secret'],
    ['recovery code abc123secret', 'abc123secret'],
    ['mnemonic phrase abc123secret', 'abc123secret'],
    ['seed-phrase: abc123secret', 'abc123secret'],
    ['{"seed":"abc123secret"}', 'abc123secret'],
    ['wallet abc123secret', 'abc123secret'],
    ['seed words abandon ability able', 'ability'],
    ['mnemonic abandon ability able', 'ability'],
    ['4111 1111 1111 1111', '4111'],
    ['call (415) 555-2671', '555-2671'],
    ['09123456789', '09123456789'],
    ['telegram 09123456789', '09123456789'],
    ['call 02112345678', '02112345678'],
    /* prior rounds still redact */
    ['session_id abc123secret', 'abc123secret'],
    ['api_key abc123secret', 'abc123secret'],
    ['authorization abc123secret', 'abc123secret'],
    ['via myserver', 'myserver'], ['target myserver', 'myserver'],
    ['phone +98 912 345 6789', '912'],
    ['pwd [hunter2secret]', 'hunter2secret'],
  ];
  for (const [line, needle] of LEAKS) {
    const h = scrubLogLineForExport(line), r = scrubReportLogLine(line);
    ok(!h.includes(needle) && !r.includes(needle) && h === r,
      'X-1: ' + line + ' redacted both copies', h + ' | ' + r);
  }
  for (const keep of ['exit code -1', 'exit -1', 'node ready',
      'relay failed', 'login failed', 'session established',
      'session started', 'dns failed', 'via tcp', 'connect timeout',
      'connected successfully', 'auth failed', 'token expired',
      'address in use', 'remote port 22', 'through tcp',
      'proxy mode enabled', 'monkey=banana', 'keyboard=us',
      'signal=strong', 'service.log', 'proc.exit', 'tcp:localhost:1080',
      'version 2075 build 2075 ms 120', 'recovery mode', 'backup failed', 'backup completed',
      'seed count', 'wallet balance', 'entry point', 'origin header',
      'route table', 'tunnel mode', 'bridge mode', 'hop count',
      'exit:443', 'pid=42', 'level=info', 'status=ok',
      'resolved in 12ms', 'cookie policy', 'node server ready',
      '12:34:56', 'xray.exe', 'node version 20', 'plain line 2075',
      'ember-host: heartbeat ok', 'proc.exit tun-xray code -1',
      '[exit code -1]']) {
    ok(scrubLogLineForExport(keep) === keep &&
       scrubReportLogLine(keep) === keep, 'X-1 survivor: ' + keep,
       scrubLogLineForExport(keep));
  }
  /* header claim true of exported text */
  const os = require('os');
  const tmp = path.join(os.tmpdir(), 'ember2075-export-test.log');
  fs.writeFileSync(tmp, LEAKS.map(([l]) => l).join('\n') + '\n');
  const exp = exportServiceLogText(tmp, {});
  fs.unlinkSync(tmp);
  ok(exp.ok && /destinations and credentials removed/.test(exp.text) &&
     !/myserver|abc123secret|09123456789/.test(exp.text),
    'X-1: export header true, no needle in exported text',
    exp.ok ? exp.text.slice(0, 200) : exp.error);
  /* mutation locks: family definitions present in BOTH copies —
   * removing a stem from either copy fails here even before the
   * behavioural corpus above bites. */
  for (const [name, src] of [['host', hostSrc], ['report', appSrc]]) {
    ok(/CRED_STEMS = (?:zwPat\()?'mnemonic\|seed\|recovery\|backup/.test(src) &&
       /'from\|exit\|node\|relay\|egress/.test(src) &&
       /reCredWhole/.test(src) && /reDestWhole/.test(src) &&
       /credTailKeep/.test(src),
      'X-1 mutation lock: keyword families in ' + name + ' copy');
  }
}

/* stamps + suite registration parity */
{
  ok(appSrc.includes('BUILD 2086') && appSrc.includes('BUILD 2108'),
    'stamps: rail/footer 2099');
  const tpl = fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8');
  ok(!tpl.includes('v2093') && tpl.includes('BUILD 2108') && tpl.includes('BUILD 2108'),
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
  ok(ps1List.includes('build2076-stub-test.cjs'),
    'parity: build2076 suite registered');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
