'use strict';
/* BUILD 2077 — strict-2076 Z-1 scrub residual locks.
 * Structural: whole-value consumption (diagnostic first word
 * no longer shields a credential/destination tail; a tail
 * survives only when every word is diagnostic), label
 * normalization (pass phrase/key pair/pass code/bearer token/
 * basic auth/two factor), uniform separator class (comma, --,
 * en/em dash, unicode arrow, parens, braces, angle, quote),
 * place/hub/pool-class destination synonyms, passkey-class
 * credential labels, phone 00/bare-country/paren/fullwidth
 * variants. Survivors byte-identical, header claim true,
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
    /* diagnostic-shielded credential tails (whole-value) */
    ['seed alpha bravo charlie', 'bravo'],
    ['seed main street secret', 'street'],
    ['password main street secret', 'street'],
    ['passphrase alpha bravo', 'bravo'],
    ['password beta gamma delta', 'gamma'],
    ['password default correct horse', 'horse'],
    ['seed count abc123secret', 'abc123secret'],
    ['token expired abc123secret', 'abc123secret'],
    ['secret alpha bravo', 'bravo'],
    ['token main abc123', 'abc123'],
    ['secret correct horse', 'horse'],
    ['token correct horse', 'horse'],
    ['private key correct horse', 'horse'],
    ['auth token correct horse', 'horse'],
    ['vault correct horse', 'horse'],
    ['jwt correct horse', 'horse'],
    ['seed alpha bravo', 'bravo'],
    ['password required abc123secret', 'abc123secret'],
    ['secret=correct horse', 'horse'],
    ['secret: correct horse', 'horse'],
    ['verification_code=123456', '123456'],
    ['otp code 123456', '123456'],
    /* label normalization compounds */
    ['pass phrase abc123secret', 'abc123secret'],
    ['key pair abc123secret', 'abc123secret'],
    ['pass code abc123secret', 'abc123secret'],
    ['bearer token abc123secret', 'abc123secret'],
    ['bearer: abc123secret', 'abc123secret'],
    ['basic auth abc123secret', 'abc123secret'],
    ['two factor abc123secret', 'abc123secret'],
    ['pass-phrase abc123secret', 'abc123secret'],
    ['key-pair abc123secret', 'abc123secret'],
    ['two-factor abc123secret', 'abc123secret'],
    ['basic-auth abc123secret', 'abc123secret'],
    ['bearer-token abc123secret', 'abc123secret'],
    ['pass_phrase abc123secret', 'abc123secret'],
    ['two_factor abc123secret', 'abc123secret'],
    ['one time code abc123secret', 'abc123secret'],
    ['multi factor abc123secret', 'abc123secret'],
    ['pass phrase correct horse', 'horse'],
    /* uniform separator class */
    ['exit,myserver', 'myserver'], ['exit, myserver', 'myserver'],
    ['exit -- myserver', 'myserver'], ['exit--myserver', 'myserver'],
    ['exit–myserver', 'myserver'], ['exit—myserver', 'myserver'],
    ['exit→myserver', 'myserver'], ['exit⇒myserver', 'myserver'],
    ['exit(myserver)', 'myserver'], ['exit{myserver}', 'myserver'],
    ['exit<myserver>', 'myserver'], ['exit"myserver"', 'myserver'],
    ["exit'myserver'", 'myserver'], ['exit`myserver`', 'myserver'],
    ['exit (myserver)', 'myserver'], ['exit {myserver}', 'myserver'],
    ['exit <myserver>', 'myserver'], ['exit `myserver`', 'myserver'],
    ['location,myserver', 'myserver'],
    ['location→myserver', 'myserver'],
    ['password,abc123secret', 'abc123secret'],
    ['password, correct horse', 'horse'],
    ['seed→abc123secret', 'abc123secret'],
    ['token -- abc123secret', 'abc123secret'],
    ['token–abc123secret', 'abc123secret'],
    ['token→abc123secret', 'abc123secret'],
    ['secret,abc123secret', 'abc123secret'],
    ['password (abc123secret)', 'abc123secret'],
    ['token {abc123secret}', 'abc123secret'],
    ['exit equals myserver', 'myserver'],
    ['password equals abc123secret', 'abc123secret'],
    ['exit::myserver', 'myserver'], ['exit=>myserver', 'myserver'],
    ['password:=abc123secret', 'abc123secret'],
    /* underscore/hyphen compound label+value */
    ['exit_myserver', 'myserver'], ['exit-myserver', 'myserver'],
    ['location_myserver', 'myserver'],
    ['password_abc123secret', 'abc123secret'],
    ['seed_abc123secret', 'abc123secret'],
    ['selected_config_myserver', 'myserver'],
    ['hub--myserver ready', 'myserver'],
    ['hub_correct horse', 'horse'],
    ['data-center myserver', 'myserver'],
    ['masterkey_abc123secret', 'abc123secret'],
    ['two factor_abc123secret', 'abc123secret'],
    /* glm adversarial candidates, verified covered */
    ['password 123456', '123456'], ['token ssl', 'ssl'],
    ['api key=sk-abc123', 'sk-abc123'], ['otp=482913', '482913'],
    ['totp 482913', '482913'], ['pin: 4829', '4829'],
    ['data center myserver', 'myserver'],
    ['+989123456789', '989123456789'],
    ['0912.345.6789', '0912'], ['0912-345-6789', '0912'],
    ['"password" : "hunter2secret"', 'hunter2secret'],
    ['hub_count_myserver', 'myserver'],
    /* destination synonyms */
    ['place myserver', 'myserver'], ['area myserver', 'myserver'],
    ['territory myserver', 'myserver'],
    ['district myserver', 'myserver'],
    ['province myserver', 'myserver'],
    ['locale myserver', 'myserver'],
    ['continent myserver', 'myserver'],
    ['hub myserver', 'myserver'], ['hub=myserver', 'myserver'],
    ['center myserver', 'myserver'], ['centre myserver', 'myserver'],
    ['facility myserver', 'myserver'],
    ['station myserver', 'myserver'],
    ['terminal myserver', 'myserver'],
    ['point myserver', 'myserver'], ['portal myserver', 'myserver'],
    ['front myserver', 'myserver'], ['cdn myserver', 'myserver'],
    ['mirror myserver', 'myserver'], ['cache myserver', 'myserver'],
    ['socks myserver', 'myserver'], ['frontend myserver', 'myserver'],
    ['pool myserver', 'myserver'], ['pool: myserver', 'myserver'],
    ['group myserver', 'myserver'], ['group admins', 'admins'],
    ['place,myserver', 'myserver'], ['hub--myserver', 'myserver'],
    ['pool→myserver', 'myserver'],
    ['{"hub":"myserver"}', 'myserver'],
    ['<pool>myserver</pool>', 'myserver'],
    ['place alpha bravo', 'bravo'], ['hub main street', 'street'],
    ['exit my server', 'server'], ['exit alpha bravo', 'bravo'],
    /* passkey-class credentials */
    ['passkey abc123secret', 'abc123secret'],
    ['passkey=abc123secret', 'abc123secret'],
    ['onetimecode abc123secret', 'abc123secret'],
    ['yubikey abc123secret', 'abc123secret'],
    ['fido abc123secret', 'abc123secret'],
    ['biometric abc123secret', 'abc123secret'],
    ['passkey,abc123secret', 'abc123secret'],
    ['{"passkey":"abc123secret"}', 'abc123secret'],
    /* phones */
    ['00989123456789', '00989123456789'],
    ['989123456789', '989123456789'],
    ['(0912) 345 6789', '0912'],
    ['０９１２３４５６７８９', '０９１２'],
    ['0098 912 345 6789', '0098'],
    ['98 912 345 6789', '912'],
    ['(0098) 9123456789', '0098'],
    ['０９１２ ３４５ ６７８９', '０９１２'],
    ['call 989123456789', '989123456789'],
    /* prior rounds still redact */
    ['exit myserver', 'myserver'], ['location myserver', 'myserver'],
    ['seed phrase abc123secret', 'abc123secret'],
    ['password correct horse battery', 'horse'],
    ['0912/345/6789', '0912'], ['۰۹۱۲۳۴۵۶۷۸۹', '۰۹۱۲']];
  for (const [line, needle] of LEAKS) {
    const h = scrubLogLineForExport(line), r = scrubReportLogLine(line);
    ok(!h.includes(needle) && !r.includes(needle) && h === r,
      'Z-1: ' + line + ' redacted both copies', h + ' | ' + r);
  }
  const KEEP = ['password required', 'password changed',
    'password strength', 'token missing', 'token expired',
    'seed count', 'vault sealed', 'jwt expired', '2fa enabled',
    'private mode', 'private key loaded', 'refresh token expired',
    'login failed', 'session established', 'recovery mode',
    'cookie policy', 'wallet balance', 'exit code -1',
    '[exit code -1]', 'exit code 0', 'code 200', 'ping 12ms',
    'locale en-US', 'locale=fr-FR', 'locale: de', 'entry point',
    'group policy', 'selected config', 'current version',
    'edge case', 'branch: main', 'worker: 4', 'agent: ready',
    '{"2fa":false}', 'monkey=banana', 'keyboard=us', 'service.log',
    'proc.exit', 'node ready', 'relay failed', 'dns failed',
    'via tcp', 'using tcp', 'primary dns', 'selected server',
    'location services', 'country code', 'area code 212',
    'center mode', 'station ready', 'terminal ready',
    'facility closed', 'hub count', 'pool size 3', 'pool workers',
    'cache hit', 'cache miss', 'mirror failed', 'socks proxy',
    'frontend ready', 'front end', 'point of sale', 'place holder',
    'group chat', 'two factor enabled', 'basic auth failed',
    'bearer token expired', 'key pair generated',
    'pass phrase required', 'pass code required',
    'passkey registered', 'biometric enabled',
    'exit, code -1', 'exit -- ready', 'exit→ready', 'exit(ready)',
    'password, required', 'token -- expired', 'seed_count',
    'exit_code', 'session_id', 'group_policy', 'cache_hit',
    'locale_en-US', 'front-end', 'point-of-sale', 'two-factor',
    'build 2077', 'epoch 1735689600',
    '12:34:56', '2024/05/12', 'nodes[3]', 'queue: 12 items',
    'lag -12ms', 'stdout > /dev/null', 'elapsed was 300ms',
    'host name resolution failed', 'node server ready',
    'accepted tcp:localhost:1080', 'auth failed',
    'plain line 2077', 'xray.exe', 'tcp:localhost:1080',
    '{"secret":"correct horse","status":"ok"}'.replace('correct horse', '[redacted]')];
  for (const keep of KEEP) {
    ok(scrubLogLineForExport(keep) === keep &&
       scrubReportLogLine(keep) === keep, 'Z-1 survivor: ' + keep,
       scrubLogLineForExport(keep));
  }
  /* structured remainder preserved */
  ok(scrubLogLineForExport('{"secret":"correct horse","status":"ok"}') ===
     '{"secret":[redacted],"status":"ok"}',
    'Z-1: JSON field boundary preserved',
    scrubLogLineForExport('{"secret":"correct horse","status":"ok"}'));
  ok(scrubLogLineForExport('exit myserver status=ok') ===
     'exit [host] status=ok', 'Z-1: field boundary preserved',
    scrubLogLineForExport('exit myserver status=ok'));
  /* parity corpus: label x separator x value, both copies */
  const labels = ['place', 'hub', 'pool', 'cdn', 'group', 'locale',
    'exit', 'location', 'seed', 'token', 'secret', 'passkey',
    'pass phrase', 'two factor', 'password'];
  const seps = [' ', ': ', '=', ',', ', ', ' -- ', '--', '–', '—',
    '→', '(', '{', '<', '"', ' is ', ' equals ', '->', '/'];
  const vals = ['myserver', 'ready', 'failed', 'alpha bravo',
    'correct horse', 'abc123secret', '443', 'en-US'];
  let parityDiffs = 0, combos = 0;
  for (const l of labels) for (const s of seps) for (const v of vals) {
    const line = l + s + v; combos++;
    if (scrubLogLineForExport(line) !== scrubReportLogLine(line)) parityDiffs++;
    const once = scrubLogLineForExport(line);
    if (scrubLogLineForExport(once) !== once) parityDiffs++;
  }
  ok(parityDiffs === 0, 'Z-1 parity+idempotence corpus ' + combos +
    ' combos, 0 diffs', parityDiffs + ' diffs');
  /* header claim true of exported text */
  const os = require('os');
  const tmp = path.join(os.tmpdir(), 'ember2077-export-test.log');
  fs.writeFileSync(tmp, LEAKS.map(([l]) => l).join('\n') + '\n');
  const exp = exportServiceLogText(tmp, {});
  fs.unlinkSync(tmp);
  ok(exp.ok && /destinations and credentials removed/.test(exp.text) &&
     !/myserver|abc123secret|bravo|horse|00989123456789|０９１２/.test(exp.text),
    'Z-1: export header true, no needle in exported text',
    exp.ok ? exp.text.slice(0, 200) : exp.error);
  /* mutation locks: Z-1 structural families present in BOTH copies */
  for (const [name, src] of [['host', hostSrc], ['report', appSrc]]) {
    ok(/reCredWhole/.test(src) && /reDestWhole/.test(src) &&
       /credTailKeep/.test(src) && /destTailKeep/.test(src) &&
       /SEP_ANY/.test(src) && /SEP_COMMA/.test(src) &&
       /SEP_DASH/.test(src) && /reCompound/.test(src) &&
       src.includes(String.raw`pass[\s_-](?:phrase|code|key)`) &&
       /place\|area\|territory\|district\|province\|locale/.test(src) &&
       /passkey\|pass\[_-\]\?key\|onetimecode/.test(src) &&
       /\\uFF10-\\uFF19/.test(src),
      'Z-1 mutation lock: structural families in ' + name + ' copy');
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
  ok(ps1List.includes('build2078-stub-test.cjs'),
    'parity: build2078 suite registered');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
