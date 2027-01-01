'use strict';
/* BUILD 2082 — strict-2081 AE-1/AE-2 scrub residual locks.
 * Structural: a diagnostic head/mid the scrubber keeps always
 * pends/retains (punctuated/quoted/angle/bullet heads at EOL,
 * ZWSP/ANSI-tailed diagnostic lines, markdown/comment/bullet
 * diagnostic mids under any pending label, diagnostic-structure
 * mids mode=fast / ready ===); compound destination/credential
 * labels take ANY word-chain prefix (wifi-interface, wi-fi-
 * interface, usb-adapter, cellular-path, wifi-host,
 * wifi-interface-name, wifi-password); a weak diagnostic
 * segment in glued dotted value position redacts (seed..alpha,
 * exit..config) while strong state/label segments stay glued
 * (exit..node, exit..ready, password..required); ANSI/control
 * separators normalize to the sentinel (password<ESC>[0m=abc,
 * password<BEL>: abc). Survivors byte-identical, header claim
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
  const { scrubLogLineForExport, scrubLogText, exportServiceLogText } =
    require(path.join(electronDir, 'host', 'host-log'));
  const scrubReportLogLine = new Function(
    extractFn(appSrc, 'function scrubReportLogLine') + '\n;return scrubReportLogLine;')();
  const leak = (text, needle) => {
    const h = scrubLogText(text), r = scrubReportLogLine(text);
    ok(!h.includes(needle) && !r.includes(needle) && h === r &&
       scrubLogText(h) === h,
      'AE: ' + JSON.stringify(text) + ' redacted both copies, idempotent',
      JSON.stringify(h) + ' | ' + JSON.stringify(r));
  };
  /* AD-1 diagnostic head at EOL pends (named shapes) */
  for (const head of ['exit: ready...', 'exit: ready..', 'exit: ...',
      'exit: `ready`', 'exit: > ready', 'exit: (ready)...',
      'exit: [ready]...', 'interface: up...', 'exit: **ready**',
      'exit: * ready', 'exit: | ready', 'exit: # ready', 'exit: - ready',
      'exit: __ready__', 'exit: "ready..."', 'exit: -> ready',
      'exit: ready ->', 'exit: <!--x--> ready', 'exit: ready!!!',
      'exit: ready\u200b', 'exit: \x1b[32mready\x1b[0m'])
    leak(head + '\nmyserver', 'myserver');
  leak('password: > required\nabc123secret', 'abc123secret');
  leak('password: ...\nabc123secret', 'abc123secret');
  leak('password: `required`\nabc123secret', 'abc123secret');
  leak('password: **required**\nabc123secret', 'abc123secret');
  /* AD-1 diagnostic mid retains pending (named shapes) */
  leak('exit: ready\u200b\nmyserver', 'myserver');
  leak('exit:\nready\u200b\nmyserver', 'myserver');
  leak('password:\nready\u200b\nabc123secret', 'abc123secret');
  leak('password:\n**ready**\nabc123secret', 'abc123secret');
  leak('password:\n<!--x--> ready\nabc123secret', 'abc123secret');
  leak('password:\n* ready\nabc123secret', 'abc123secret');
  leak('password:\n| ready\nabc123secret', 'abc123secret');
  for (const mid of ['**ready**', '* ready', '| ready', '> ready',
      '# ready', '- ready', '`ready`', 'ready...', '(ready)...',
      '__ready__', '"ready..."', '{ready}', 'ready:', 'mode=fast',
      'ready ===', '\x1b[32mready\x1b[0m', 'health: ok', 'attempt 2'])
    leak('exit:\n' + mid + '\nmyserver', 'myserver');
  /* diagnostic mids survive byte-identical under pending */
  ok(scrubLogText('password:\n**ready**\n<!--x--> ready\n* ready\n' +
       '| ready\nabc123secret') ===
     'password:\n**ready**\n<!--x--> ready\n* ready\n| ready\n[redacted]',
    'AD: diagnostic mids survive, value judged after them',
    JSON.stringify(scrubLogText('password:\n**ready**\nabc123secret')));
  /* AD-2 compound prefix family is any word chain (named) */
  for (const l of ['wifi-interface', 'wi-fi-interface', 'usb-adapter',
      'bluetooth-adapter', 'loopback-interface', 'wlan-interface',
      'tap-interface', 'vlan-interface', 'bond-interface',
      'eth-interface', 'dsl-interface', 'pppoe-interface',
      'mgmt-interface', 'management-interface', 'cellular-path',
      'fiber-path', 'broadband-adapter', 'satellite-path',
      'default-path', 'local-interface', 'external-adapter',
      'internal-adapter', 'guest-interface', 'wifi-host', 'wifi-server',
      'wifi-interface-name', 'usb-adapter-id', 'my-wifi-interface',
      'WIFI-INTERFACE', 'wifi_interface', 'wifi--interface'])
    for (const sep of [' ', ': ', '=', ':\n', '-', '_', ' ready\n'])
      leak(l + sep + 'myserver', 'myserver');
  leak('wifi-password abc123secret', 'abc123secret');
  leak('wifi-password\nabc123secret', 'abc123secret');
  leak('<wifi-interface>myserver</wifi-interface>', 'myserver');
  leak('wifi-interface..myserver', 'myserver');
  /* AD-2 glued dotted weak diagnostic segment (named) */
  leak('seed..alpha', 'alpha');
  leak('seed...alpha', 'alpha');
  leak('seed.alpha', 'alpha');
  leak('password..alpha', 'alpha');
  leak('exit..alpha', 'alpha');
  leak('seed..beta', 'beta');
  leak('seed..stable', 'stable');
  leak('exit..config', 'config');
  leak('exit..default', 'default');
  leak('password..policy', 'policy');
  leak('seed.. alpha', 'alpha');
  leak('seed..alpha bravo', 'bravo');
  leak('exit..alpha bravo', 'bravo');
  leak('seed..alpha..beta', 'alpha');
  /* AD-2 ANSI/control separator (named) */
  leak('password\x1b[0m=abc123secret', 'abc123secret');
  leak('password\x1b[31m: abc123secret', 'abc123secret');
  leak('password\x07: abc123secret', 'abc123secret');
  leak('password\x1b[0m\nabc123secret', 'abc123secret');
  leak('password\x00: abc123secret', 'abc123secret');
  leak('password\r: abc123secret', 'abc123secret');
  leak('exit\x1b(B\nmyserver', 'myserver');
  leak('wifi-interface\x1b[0m: myserver', 'myserver');
  /* stem-digit / colon pending labels */
  leak('password123:\nabc123secret', 'abc123secret');
  leak('exit123:\nmyserver', 'myserver');
  leak('myexit:\nmyserver', 'myserver');
  /* own log prefix is not a label; destination inside it redacts */
  leak('ember-host: connecting to myserver', 'myserver');
  leak('ember-host-myserver', 'myserver');
  /* AE-1 diagnostic-structure head pends (named shapes) */
  for (const head of ['exit: mode=fast', 'exit: status=fast',
      'exit: health=fast', 'exit: status: fast', 'exit: foo=bar',
      'exit: x=1', 'exit: ready status=fast', 'exit: (ready',
      'exit: ready)', 'exit: [ready', 'exit: ready]', 'exit: {ready',
      'exit: ready}', 'exit: <ready', 'exit: ✅ ready',
      'exit: ready ✅', 'exit: • ready', 'exit: · ready',
      'exit: ready。', 'exit: ready、', 'wifi-interface-foo ready',
      'wifi-interface-foo'])
    leak(head + '\nmyserver', 'myserver');
  leak('password: mode=fast\nabc123secret', 'abc123secret');
  /* AE-2 wrapper/field mid retains; spaced dotted; ZWSP compound */
  for (const mid of ['==ready==', '++ready++', 'ready。', 'foo=bar',
      'x=1', 'status=fast'])
    leak('exit:\n' + mid + '\nmyserver', 'myserver');
  leak('seed .. alpha', 'alpha');
  leak('seed .. ready bravo', 'bravo');
  leak('seed..\nalpha', 'alpha');
  leak('wifi\u200b-interface myserver', 'myserver');
  leak('wifi\u200b-password abc123secret', 'abc123secret');
  /* AE-1 regression: any-value field head must not split the
   * label (password: abc -> passwor + d: abc) — a same-line
   * value does not pend, the next diagnostic line survives. */
  for (const keep of ['password: abc123secret\nheartbeat ok',
      'seed-phrase: abc123secret\nheartbeat ok',
      'exit: myserver\nheartbeat ok'])
    ok(scrubLogText(keep) === keep.replace(/abc123secret|myserver/,
         (m) => m === 'myserver' ? '[host]' : '[redacted]') &&
       scrubReportLogLine(keep) === scrubLogText(keep),
      'AE no label-split pend: ' + JSON.stringify(keep),
      JSON.stringify(scrubLogText(keep)));
  /* bare phone/card under a pending label is a value, never a
   * numeric diagnostic mid (export-header chain). */
  leak('password:\n09123456789', '09123456789');
  leak('exit:\n4111 1111 1111 1111', '4111');
  leak('password:\n+98 912 345 6789\nabc123secret', '912');
  /* diagnostic-start tail + dotted compound pend (lane shapes) */
  for (const head of ['exit: mode=fast,other', 'exit: foo=bar;baz',
      'exit: mode=fast other', 'exit: ready other', 'exit: ready,other',
      'wifi..interface', 'wifi.interface', 'wifi-interface..foo',
      'wifi.interface ready', 'exit: (ready) other',
      'exit: <!--x--> other', 'exit: **ready** other',
      'exit: [ready] other'])
    leak(head + '\nmyserver', 'myserver');
  leak('password: mode=fast,other\nabc123secret', 'abc123secret');
  leak("exit:\n'exit'%3Dmyserver", 'myserver');
  ok(scrubLogText('exit%253Dmyserver\nheartbeat ok') ===
     'exit%[host]\nheartbeat ok',
    'AE no numeric-prefix head pend', scrubLogText('exit%253Dmyserver\nheartbeat ok'));
  /* prior rounds still redact */
  leak('exit:\n\nmyserver', 'myserver');
  leak('exit: ready\nmyserver', 'myserver');
  leak('network-interface myserver', 'myserver');
  leak('exit..myserver', 'myserver');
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
    'build 2082', 'locale C.UTF-8', 'cipher suite TLS_AES_256',
    'keyboard=us', 'monkey=banana', '[email] extra',
    '[host] extra', '[redacted] extra', 'link up', 'switch mode',
    'realm name', 'channel count', 'tunnel established',
    'wifi-interface ready', 'usb-adapter driver', 'cellular-path mtu',
    'exit: ready...', 'exit: `ready`', 'exit: > ready',
    'password: ...', 'host.log', 'exit.log', 'token..missing',
    'interface..up', 'exit..localhost', 'user-interface ready',
    'exit-code 0', 'ip-address ready', 'check: ok\ncheck: up',
    'wifi: up', 'service: up', 'ready\nrequired\nok\nup',
    'ember-host: routine filler 3', 'ember-host: logging to service.log'];
  for (const keep of KEEP) {
    ok(scrubLogText(keep) === keep && scrubReportLogLine(keep) === keep,
      'AE survivor: ' + JSON.stringify(keep),
      JSON.stringify(scrubLogText(keep)));
  }
  /* parity corpus: label x head x mid x value, both copies */
  const labels = ['exit', 'password', 'interface', 'wifi-interface',
    'seed', 'node'];
  const heads = ['', ':', ': ready', ' ready...', ': `ready`',
    ': > ready', ': **ready**'];
  const mids = ['', 'ready', '**ready**', '<!--x--> ready',
    'mode=fast', 'ready\u200b'];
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
  ok(parityDiffs === 0, 'AE parity+idempotence+leak corpus ' + combos +
    ' combos, 0 diffs', parityDiffs + ' diffs');
  /* header claim true of exported text (AD shapes included) */
  const os = require('os');
  const tmp = path.join(os.tmpdir(), 'ember2082-export-test.log');
  fs.writeFileSync(tmp, 'exit: ready...\nmyserver\npassword:\n' +
    '**ready**\nabc123secret\nwifi-interface myserver\n' +
    'seed..alpha\npassword\x1b[0m=abc123secret\n');
  const exp = exportServiceLogText(tmp, {});
  fs.unlinkSync(tmp);
  ok(exp.ok && /destinations and credentials removed/.test(exp.text) &&
     !/myserver|abc123secret|alpha/.test(exp.text),
    'AE: export header true, no needle in exported text',
    exp.ok ? exp.text.slice(0, 200) : exp.error);
  /* mutation locks: AD structural families present in BOTH copies */
  for (const [name, src] of [['host', hostSrc], ['report', appSrc]]) {
    ok(/isDiagnosticLine/.test(src) && /hasDiagnosticStructure/.test(src) &&
       /weakDiagTail/.test(src) && /PENDING_FIELD/.test(src) &&
       /reStrongSeg/.test(src) && /weakDiagTail/.test(src) &&
       /reCompoundLabel/.test(src) && /PENDING_TAIL/.test(src) &&
       /keptDiagnostic/.test(src) && /reGluedDotted/.test(src) &&
       /label-split/.test(src) && /const alone = scrubOnce/.test(src) &&
       /diagnostic-start tail/.test(src) && /judged verbatim/.test(src),
      'AE mutation lock: structural families in ' + name + ' copy');
  }
}

/* stamps + suite registration parity */
{
  ok(appSrc.includes('BUILD 2086') && appSrc.includes('BUILD 2108'),
    'stamps: rail/footer 2099 [re-pinned BUILD 2086]');
  const tpl = fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8');
  ok(!tpl.includes('v2093') && tpl.includes('BUILD 2108') && tpl.includes('BUILD 2108'),
    'stamps: templates 2099 [re-pinned BUILD 2086]');
  const ps1 = fs.readFileSync(path.join(electronDir, '..', 'scripts', 'build-windows.ps1'), 'utf8');
  const ps1List = [...ps1.match(/\$stubSuites = @\(([\s\S]*?)\n\)/)[1]
    .matchAll(/'([\w.-]+\.cjs)'/g)].map((m) => m[1]);
  const runner = fs.readFileSync(path.join(__dirname, 'run-stub-suites.cjs'), 'utf8');
  const runnerList = [...runner.match(/const SUITES = \[([\s\S]*?)\];/)[1]
    .matchAll(/'([\w.-]+\.cjs)'/g)].map((m) => m[1]);
  ok(JSON.stringify(runnerList) ===
     JSON.stringify([...ps1List, 'http-api-contract-suite.cjs', 'contract-suite.cjs']),
    'parity: runner == ps1 + 2 contract');
  ok(ps1List.includes('build2082-stub-test.cjs'),
    'parity: build2082 suite registered');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
