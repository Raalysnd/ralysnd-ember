'use strict';
/* BUILD 2079 — strict-2078 AB-1/AB-2 scrub residual locks.
 * Structural: bracketed-diagnostic shield boundary (exit ready
 * (status ok) myserver, [status ok]/{status ok}/<status ok>,
 * seed alpha (beta) gamma, password required (retry) correct
 * horse, placeholder exit [redacted] myserver), multi-line
 * split (exit:\nmyserver, password:\nabc123secret — label at
 * EOL judges next line in export path), interface/adapter/
 * path/outlet/circuit synonyms, malformed dotted labels
 * (.exit/exit..node/exit./my..exit), smart-quoted labels,
 * self-closing XML + space, separators … $ ! ? * and HTML
 * comment, ZWSP/homoglyph/soft-hyphen label normalization,
 * [email] extra idempotence. Survivors byte-identical, header
 * claim true, parity + idempotence both copies. */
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
  const { scrubLogLineForExport, scrubLogText, exportServiceLogText } =
    require(path.join(electronDir, 'host', 'host-log'));
  const scrubReportLogLine = new Function(
    extractFn(appSrc, 'function scrubReportLogLine') + '\n;return scrubReportLogLine;')();
  const LEAKS = [
    /* AB-1 bracketed-diagnostic shield */
    ['exit ready (status ok) myserver', 'myserver'],
    ['exit ready [status ok] myserver', 'myserver'],
    ['exit ready {status ok} myserver', 'myserver'],
    ['exit ready <status ok> myserver', 'myserver'],
    ['exit ready (ok) myserver', 'myserver'],
    ['seed alpha (beta) gamma', 'gamma'],
    ['password required (retry) correct horse', 'horse'],
    ['exit [redacted] myserver', 'myserver'],
    ['exit (status ok) myserver', 'myserver'],
    ['seed (alpha) bravo', 'bravo'],
    ['password (retry) abc123secret', 'abc123secret'],
    ['exit ready ((status ok)) myserver', 'myserver'],
    ['exit ready (status (ok)) myserver', 'myserver'],
    ['exit ready (status=ok) myserver', 'myserver'],
    ['exit ready [host] myserver', 'myserver'],
    ['token expired (retry) abc123secret', 'abc123secret'],
    /* AB-2 synonyms */
    ['interface myserver', 'myserver'], ['adapter myserver', 'myserver'],
    ['path myserver', 'myserver'], ['outlet myserver', 'myserver'],
    ['circuit myserver', 'myserver'],
    ['interface: myserver', 'myserver'], ['adapter=myserver', 'myserver'],
    ['path=myserver', 'myserver'], ['outlet: myserver', 'myserver'],
    ['circuit=myserver', 'myserver'],
    ['tun interface myserver', 'myserver'],
    ['network adapter myserver', 'myserver'],
    ['interface_myserver', 'myserver'], ['adapter-myserver', 'myserver'],
    ['<interface>myserver</interface>', 'myserver'],
    ['interface name eth0', 'eth0'],
    /* AB-2 malformed dotted labels */
    ['.exit myserver', 'myserver'], ['exit..node myserver', 'myserver'],
    ['exit. myserver', 'myserver'], ['my..exit myserver', 'myserver'],
    ['.password abc123secret', 'abc123secret'],
    ['password..x abc123secret', 'abc123secret'],
    ['password. abc123secret', 'abc123secret'],
    ['my..password abc123secret', 'abc123secret'],
    ['config..exit myserver', 'myserver'],
    ['exit... myserver', 'myserver'],
    /* AB-2 smart-quoted labels */
    ['‘exit’ myserver', 'myserver'], ['“exit” myserver', 'myserver'],
    ['«exit» myserver', 'myserver'], ['‹exit› myserver', 'myserver'],
    ['‘password’ abc123secret', 'abc123secret'],
    ['“password” abc123secret', 'abc123secret'],
    ['«seed» alpha bravo', 'bravo'],
    ['**exit** myserver', 'myserver'],
    /* AB-2 self-closing XML + space */
    ['<exit/> myserver', 'myserver'],
    ['<password/> abc123secret', 'abc123secret'],
    ['<exit /> myserver', 'myserver'],
    ['<exit name="x"/> myserver', 'myserver'],
    ['<interface/> myserver', 'myserver'],
    /* AB-2 separators */
    ['exit…myserver', 'myserver'], ['exit$myserver', 'myserver'],
    ['exit!myserver', 'myserver'], ['exit?myserver', 'myserver'],
    ['exit*myserver', 'myserver'],
    ['exit<!--x-->myserver', 'myserver'],
    ['password…abc123secret', 'abc123secret'],
    ['password$abc123secret', 'abc123secret'],
    ['password<!--x-->abc123secret', 'abc123secret'],
    ['exit** myserver', 'myserver'],
    ['interface…myserver', 'myserver'],
    /* AB-2 ZWSP / homoglyph / soft-hyphen labels */
    ['exit\u200bmyserver', 'myserver'],
    ['ex\u200bit myserver', 'myserver'],
    ['pass\u00adword abc123secret', 'abc123secret'],
    ['p\u0430ssword abc123secret', 'abc123secret'],
    ['\u0435xit myserver', 'myserver'],
    ['seed\u200balpha bravo', 'bravo'],
    ['password\u200babc123secret', 'abc123secret'],
    ['ｐａｓｓｗｏｒｄ abc123secret', 'abc123secret'],
    ['éxit myserver', 'myserver'],
    /* prior rounds still redact */
    ['exit myserver', 'myserver'], ['seed alpha bravo', 'bravo'],
    ['exit.node myserver', 'myserver'], ['realm myserver', 'myserver'],
    ['exit ready; myserver', 'myserver'],
    ['exit ready status=ok myserver', 'myserver'],
    ['<exit>myserver</exit>', 'myserver'],
    ['password required correct horse', 'horse']];
  for (const [line, needle] of LEAKS) {
    const h = scrubLogLineForExport(line), r = scrubReportLogLine(line);
    ok(!h.includes(needle) && !r.includes(needle) && h === r &&
       scrubLogLineForExport(h) === h,
      'AB: ' + line + ' redacted both copies, idempotent', h + ' | ' + r);
  }
  /* AB-1 multi-line split, both copies + export path */
  const MULTI = [
    ['exit:\nmyserver', 'myserver'],
    ['password:\nabc123secret', 'abc123secret'],
    ['exit\nmyserver', 'myserver'],
    ['exit ready:\nmyserver', 'myserver'],
    ['password required:\ncorrect horse', 'horse'],
    ['selected config:\nmyserver', 'myserver'],
    ['interface:\nmyserver', 'myserver'],
    ['<exit/>\nmyserver', 'myserver'],
    ['‘exit’:\nmyserver', 'myserver'],
    ['node ready\nexit:\nmyserver\nheartbeat ok', 'myserver']];
  for (const [text, needle] of MULTI) {
    const h = scrubLogText(text), r = scrubReportLogLine(text);
    ok(!h.includes(needle) && h === r && scrubLogText(h) === h,
      'AB multi-line: ' + JSON.stringify(text), JSON.stringify(h));
  }
  ok(scrubLogText('exit:\nready\npassword:\nrequired') ===
     'exit:\nready\npassword:\nrequired',
    'AB multi-line diagnostic next lines survive',
    JSON.stringify(scrubLogText('exit:\nready\npassword:\nrequired')));
  ok(scrubLogText('node ready\nheartbeat ok') ===
     'node ready\nheartbeat ok',
    'AB multi-line no pending label, lines survive');
  /* AB-2 idempotence */
  for (const line of ['[email] extra', '[host] extra',
      '[redacted] extra', 'user@example.com extra',
      'exit@myserver', '[ip] extra']) {
    const once = scrubLogLineForExport(line);
    ok(scrubLogLineForExport(once) === once &&
       scrubReportLogLine(once) === once,
      'AB idempotent: ' + line, once + ' -> ' + scrubLogLineForExport(once));
  }
  const KEEP = ['interface up', 'adapter ready', 'circuit breaker',
    'path MTU', 'outlet ready', 'interface name', 'adapter driver',
    'circuit open', 'path service.log', 'exit ready (status ok)',
    'seed alpha (beta)', 'exit (status ok)', 'password required',
    'token missing', 'seed count', 'exit code -1', 'proc.exit',
    'service.log', 'exit ready status=ok', 'link up', 'link down',
    'selected config', 'current version', 'ember-host: heartbeat ok',
    'node ready', 'relay failed', 'build 2079', 'plain line 2079',
    'xray.exe', 'tcp:localhost:1080', 'locale en-US',
    'cipher TLS_AES_256', 'monkey=banana', 'keyboard=us',
    'exit ready. node ready', 'host: localhost', 'channel 6',
    'switch mode', 'realm ready', 'group policy', 'cache hit',
    '<exit/> ready', '<password/> required', 'exit… ready',
    'time 12:34:56', 'epoch 1735689600', 'date 2024-05-12'];
  for (const keep of KEEP) {
    ok(scrubLogLineForExport(keep) === keep &&
       scrubReportLogLine(keep) === keep, 'AB survivor: ' + keep,
       scrubLogLineForExport(keep));
  }
  /* structured remainder preserved */
  ok(scrubLogLineForExport('exit ready (status ok) myserver status=ok') ===
     'exit ready (status ok) [host] status=ok',
    'AB: shield remainder + field preserved',
    scrubLogLineForExport('exit ready (status ok) myserver status=ok'));
  ok(scrubLogLineForExport('<exit/> myserver status=ok') ===
     '<exit/> [host] status=ok', 'AB: XML tail field preserved',
    scrubLogLineForExport('<exit/> myserver status=ok'));
  /* parity corpus: label x separator x value, both copies */
  const labels = ['exit', 'interface', 'adapter', 'path', 'outlet',
    'circuit', '.exit', 'exit..node', 'exit.', '‘exit’', '“exit”',
    'password', '.password', 'seed', 'realm', 'hub'];
  const seps = [' ', ': ', '=', '…', '$', '!', '?', '*', '<!--x-->',
    ' (status ok) ', ' [status ok] ', ' {status ok} ',
    ' <status ok> ', ' [redacted] ', '; ', ' status=ok ', '~', ','];
  const vals = ['myserver', 'ready', 'failed', 'alpha bravo',
    'correct horse', 'abc123secret', '443'];
  let parityDiffs = 0, combos = 0;
  for (const l of labels) for (const s of seps) for (const v of vals) {
    const line = l + s + v; combos++;
    const once = scrubLogLineForExport(line);
    if (once !== scrubReportLogLine(line)) parityDiffs++;
    if (scrubLogLineForExport(once) !== once) parityDiffs++;
    if (/myserver|abc123secret|bravo|horse/.test(once)) parityDiffs++;
  }
  ok(parityDiffs === 0, 'AB parity+idempotence+leak corpus ' + combos +
    ' combos, 0 diffs', parityDiffs + ' diffs');
  /* header claim true of exported text (multi-line included) */
  const os = require('os');
  const tmp = path.join(os.tmpdir(), 'ember2079-export-test.log');
  fs.writeFileSync(tmp, LEAKS.map(([l]) => l).join('\n') +
    '\nexit:\nmyserver\npassword:\nabc123secret\n');
  const exp = exportServiceLogText(tmp, {});
  fs.unlinkSync(tmp);
  ok(exp.ok && /destinations and credentials removed/.test(exp.text) &&
     !/myserver|abc123secret|bravo|horse|gamma/.test(exp.text),
    'AB: export header true, no needle in exported text',
    exp.ok ? exp.text.slice(0, 200) : exp.error);
  /* mutation locks: AB structural families present in BOTH copies */
  for (const [name, src] of [['host', hostSrc], ['report', appSrc]]) {
    ok(/SHIELD_BRACKET/.test(src) && /normalizeScrubInput/.test(src) &&
       /zwPat/.test(src) && /HOMOGLYPH/.test(src) &&
       /isPlaceholderLabel/.test(src) && /pendingLabelOf/.test(src) &&
       /SEP_COMMENT/.test(src) && /SEP_SENTINEL/.test(src) &&
       /interface\|adapter\|path\|outlet\|circuit/.test(src) &&
       /LBL_OPEN/.test(src),
      'AB mutation lock: structural families in ' + name + ' copy');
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
  ok(ps1List.includes('build2079-stub-test.cjs'),
    'parity: build2079 suite registered');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
