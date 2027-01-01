'use strict';
/* BUILD 2080 — strict-2079 AC-1/AC-2 scrub residual locks.
 * Structural: multi-line pending label survives blank and
 * diagnostic lines until a value is judged (exit:\n\nmyserver,
 * exit:\nready\nmyserver, exit:\n(status ok)\nmyserver) and a
 * diagnostic head at EOL is pending (exit: ready, exit ready,
 * exit: (status ok), exit: status=ok, exit: <!--x-->);
 * diagnostic lines survive byte-identical. Hyphen-compound
 * destination synonyms (network-interface, tun-interface,
 * network-adapter, wan-path) and glued dotted label+value
 * (exit..myserver, exit...myserver, password...abc123secret).
 * Survivors byte-identical, header claim true, parity +
 * idempotence both copies. */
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
  const leak = (text, needle) => {
    const h = scrubLogText(text), r = scrubReportLogLine(text);
    ok(!h.includes(needle) && !r.includes(needle) && h === r &&
       scrubLogText(h) === h,
      'AC: ' + JSON.stringify(text) + ' redacted both copies, idempotent',
      JSON.stringify(h) + ' | ' + JSON.stringify(r));
  };
  /* AC-1 blank/diagnostic lines do not clear pending */
  for (const mid of ['', ' ', 'ready', 'retry', '(status ok)',
      '[status ok]', '{status ok}', '<status ok>', 'status=ok',
      'status: ok', '<!--x-->', '<!-- status ok -->', '[redacted]',
      '[host]', 'ok', 'failed', 'heartbeat ok', 'node ready',
      '"status ok"', "'status ok'", 'ready.', 'status ok', '(ok)'])
    leak('exit:\n' + mid + '\nmyserver', 'myserver');
  for (const mid of ['', 'ready', 'required', 'retry', '(retry)',
      '<!--x-->', '[redacted]'])
    leak('password:\n' + mid + '\nabc123secret', 'abc123secret');
  leak('exit:\n\n\nmyserver', 'myserver');
  leak('exit:\nready\nretry\n(status ok)\n\nmyserver', 'myserver');
  leak('seed:\n\nalpha bravo', 'bravo');
  leak('interface:\n\nmyserver', 'myserver');
  leak('<password/>\n\nabc123secret', 'abc123secret');
  leak('exit\r\n\r\nmyserver', 'myserver');
  /* AC-1 diagnostic head at EOL is pending */
  for (const head of ['exit: ready', 'exit ready',
      'exit: (status ok)', 'exit (status ok)', 'exit: [status ok]',
      'exit: {status ok}', 'exit: <status ok>', 'exit: "status ok"',
      "exit: 'status ok'", 'exit: status=ok', 'exit status=ok',
      'exit: <!--x-->', 'exit <!--x-->', 'exit: ready:',
      'exit ready:', 'exit: ready (status ok)',
      'exit (status ok) ready', 'exit: [redacted]', 'exit [redacted]',
      'interface: up', 'network-interface: up', 'wan-path: ready'])
    leak(head + '\nmyserver', 'myserver');
  leak('password: required\nabc123secret', 'abc123secret');
  /* adversarial round: quoted/punctuated diagnostic lines,
   * punctuation separator lines, double-hyphen compounds */
  leak('password:\n"required"\nabc123secret', 'abc123secret');
  leak('exit:\nready!\nmyserver', 'myserver');
  leak('exit: ready!\nmyserver', 'myserver');
  leak('exit:\n---\nmyserver', 'myserver');
  leak('network--interface myserver', 'myserver');
  leak('wan--path myserver', 'myserver');
  leak('password required\nabc123secret', 'abc123secret');
  /* diagnostic lines survive byte-identical under pending */
  ok(scrubLogText('exit:\nready\n(status ok)\n<!--x-->\nmyserver') ===
     'exit:\nready\n(status ok)\n<!--x-->\n[host]',
    'AC: diagnostic lines survive, value judged after them',
    JSON.stringify(scrubLogText('exit:\nready\n(status ok)\n<!--x-->\nmyserver')));
  ok(scrubLogText('exit:\nready\npassword:\nrequired') ===
     'exit:\nready\npassword:\nrequired',
    'AC: multi-line diagnostic lines survive');
  /* AC-2 hyphen-compound synonyms */
  for (const l of ['network-interface', 'tun-interface',
      'network-adapter', 'wan-path', 'lan-interface', 'vpn-interface',
      'ethernet-adapter', 'wireless-interface', 'virtual-adapter',
      'physical-path', 'network_interface', 'my-network-interface',
      'network-interfaces'])
    for (const sep of [' ', ': ', '=', '…', '<!--x-->', ' (status ok) '])
      leak(l + sep + 'myserver', 'myserver');
  leak('network-interface-myserver', 'myserver');
  leak('network_interface_myserver', 'myserver');
  leak('wan-path-myserver', 'myserver');
  leak('<network-interface>myserver</network-interface>', 'myserver');
  leak('network-interface:\nmyserver', 'myserver');
  leak('wan-path:\n\nmyserver', 'myserver');
  /* AC-2 glued dotted */
  leak('exit..myserver', 'myserver');
  leak('exit...myserver', 'myserver');
  leak('exit....myserver', 'myserver');
  leak('password...abc123secret', 'abc123secret');
  leak('password..abc123secret', 'abc123secret');
  leak('exit..myserver ready', 'myserver');
  leak('exit..myserver correct horse', 'horse');
  leak('password...abc123secret extra', 'abc123secret');
  leak('exit.myserver correct horse', 'horse');
  leak('config.exit..myserver', 'myserver');
  leak('network-interface..myserver', 'myserver');
  leak('exit.."myserver"', 'myserver');
  leak('example..com', 'example');
  leak('interface..eth0', 'eth0');
  /* prior rounds still redact */
  leak('exit myserver', 'myserver');
  leak('exit ready (status ok) myserver', 'myserver');
  leak('exit:\nmyserver', 'myserver');
  leak('interface myserver', 'myserver');
  leak('seed alpha bravo', 'bravo');
  const KEEP = ['interface up', 'adapter ready', 'circuit breaker',
    'path MTU', 'outlet ready', 'exit ready (status ok)',
    'password required', 'token missing', 'seed count',
    'exit code -1', 'proc.exit', 'service.log', 'xray.exe',
    'network-interface ready', 'tun-interface up',
    'network-adapter driver', 'wan-path mtu',
    'ember-host: heartbeat ok', 'exit..node', 'exit..ready',
    'password..required', 'exit.node', 'exit: <!--x-->',
    'exit <!--x-->', 'node ready\nheartbeat ok',
    'exit ready\nnode ready', 'proc.exit tun-xray code -1',
    'virtual machine ready', 'physical address', 'network ready',
    'build 2080', 'locale C.UTF-8', 'cipher suite TLS_AES_256',
    'keyboard=us', 'monkey=banana', '[email] extra',
    '[host] extra', '[redacted] extra', 'link up', 'switch mode',
    'realm name', 'channel count', 'tunnel established'];
  for (const keep of KEEP) {
    ok(scrubLogText(keep) === keep && scrubReportLogLine(keep) === keep,
      'AC survivor: ' + JSON.stringify(keep),
      JSON.stringify(scrubLogText(keep)));
  }
  /* parity corpus: label x head x mid x value, both copies */
  const labels = ['exit', 'password', 'interface',
    'network-interface', 'wan-path', 'seed', 'node'];
  const heads = ['', ':', ': ready', ' ready', ': (status ok)',
    ': status=ok', ': <!--x-->'];
  const mids = ['', 'ready', '(status ok)', '<!--x-->', 'status=ok'];
  const vals = ['myserver', 'abc123secret', 'ready', 'correct horse'];
  let parityDiffs = 0, combos = 0;
  for (const l of labels) for (const hd of heads)
    for (const mid of mids) for (const v of vals) {
      const text = l + hd + '\n' + mid + '\n' + v; combos++;
      const once = scrubLogText(text);
      if (once !== scrubReportLogLine(text)) parityDiffs++;
      if (scrubLogText(once) !== once) parityDiffs++;
      if ((v === 'myserver' || v === 'abc123secret') &&
          once.includes(v)) parityDiffs++;
    }
  ok(parityDiffs === 0, 'AC parity+idempotence+leak corpus ' + combos +
    ' combos, 0 diffs', parityDiffs + ' diffs');
  /* header claim true of exported text (AC shapes included) */
  const os = require('os');
  const tmp = path.join(os.tmpdir(), 'ember2080-export-test.log');
  fs.writeFileSync(tmp, 'exit:\n\nmyserver\npassword:\nready\n' +
    'abc123secret\nexit: (status ok)\nmyserver\n' +
    'network-interface myserver\nexit..myserver\n' +
    'password...abc123secret\n');
  const exp = exportServiceLogText(tmp, {});
  fs.unlinkSync(tmp);
  ok(exp.ok && /destinations and credentials removed/.test(exp.text) &&
     !/myserver|abc123secret/.test(exp.text),
    'AC: export header true, no needle in exported text',
    exp.ok ? exp.text.slice(0, 200) : exp.error);
  /* mutation locks: AC structural families present in BOTH copies */
  for (const [name, src] of [['host', hostSrc], ['report', appSrc]]) {
    ok(/PENDING_TAIL/.test(src) && /keptDiagnostic/.test(src) &&
       /DEST_COMPOUND_PREFIX/.test(src) && /reGluedDotted/.test(src) &&
       /gluedDottedScrub/.test(src) && /stripTailComments/.test(src) &&
       /scrubShieldPart/.test(src) && /pendingLabelOf/.test(src),
      'AC mutation lock: structural families in ' + name + ' copy');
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
  ok(ps1List.includes('build2080-stub-test.cjs'),
    'parity: build2080 suite registered');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
