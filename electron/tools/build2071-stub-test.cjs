'use strict';
/* BUILD 2071 — strict-2070 fix locks (T-1..T-4).
 * T-1 Medium: V2Ray Add-configs chips presented dead (.dis +
 * title) though clickable. T-2 Low privacy: scrub leaked
 * auth=/passphrase=/credential=/key= and the quoted tail of
 * {"secret":"p@ss w0rd"}. T-3 Low: finalMask structural
 * garbage reached xray and hard-failed at core start. T-4
 * Low: Home ping colours binary vs shared thresholds. */
const fs = require('fs');
const os = require('os');
const path = require('path');
const electronDir = path.join(__dirname, '..');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };

const appSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'app.js'), 'utf8');
function extractFn(src, marker) {
  const a = src.indexOf(marker);
  if (a < 0) throw new Error('extract: marker not found: ' + marker);
  let depth = 0, end = -1;
  for (let i = src.indexOf('{', a); i < src.length; i++) {
    if (src[i] === '{') depth++;
    else if (src[i] === '}') { depth--; if (depth === 0) { end = i + 1; break; } }
  }
  if (end < 0) throw new Error('extract: no end for ' + marker);
  return src.slice(a, end);
}

/* ---- T-1: DOM affordance, real sweep->rebind sequence ---- */
{
  class El {
    constructor(cls, label, act) {
      this._cls = new Set(cls.split(' '));
      this.textContent = label;
      this.dataset = act ? { act } : {};
      this.style = {};
      this.onclick = null;
      this._attrs = {};
      const self = this;
      this.classList = {
        add: (c) => self._cls.add(c),
        remove: (c) => self._cls.delete(c),
        contains: (c) => self._cls.has(c),
      };
    }
    get title() { return this._attrs.title || ''; }
    set title(v) { this._attrs.title = v; }
    removeAttribute(n) { delete this._attrs[n]; }
    hasAttribute(n) { return n in this._attrs; }
  }
  const chips = [
    new El('chipbtn o', 'Add subscription', 'addsub'),
    new El('chipbtn tbtn', 'Add config'),
    new El('chipbtn tbtn', 'Import file'),
    new El('chipbtn', 'Mystery'),
  ];
  const documentStub = {
    querySelectorAll(sel) {
      if (sel === '#app .chipbtn') return chips;
      if (sel === '[data-act="addsub"]') return chips.filter((c) => c.dataset.act === 'addsub');
      if (sel === '[data-act="filter"]') return [];
      if (sel === '.tbtn') return chips.filter((c) => c.classList.contains('tbtn'));
      return [];
    },
    querySelector() { return null; },
    getElementById() { return null; },
  };
  const harness = new Function('document', 'currentScreen', 'showSvcError',
    extractFn(appSrc, 'function disableWithReason') + '\n' +
    extractFn(appSrc, 'function enableBound') + '\n' +
    extractFn(appSrc, 'function wireChipbtns') + '\n' +
    extractFn(appSrc, 'function wireV2rayList') + '\n' +
    'return { disableWithReason, enableBound, wireChipbtns, wireV2rayList };')(
    documentStub, 'v2ray', () => {});
  /* The shipped order: generic sweep first, painter rebind after. */
  harness.wireChipbtns();
  harness.wireV2rayList();
  for (const chip of chips.slice(0, 3)) {
    ok(!chip.classList.contains('dis') && !chip.hasAttribute('title') &&
      chip.style.cursor === 'pointer' && typeof chip.onclick === 'function',
      'T-1: "' + chip.textContent + '" chip live affordance (no .dis/title, pointer, bound)',
      'cls=' + [...chip._cls].join(' ') + ' title=' + chip.title +
      ' cursor=' + chip.style.cursor + ' onclick=' + typeof chip.onclick);
  }
  const dead = chips[3];
  ok(dead.classList.contains('dis') && dead.hasAttribute('title') &&
    dead.onclick === null,
    'T-1: truly unbound chip still presents dead with reason');
  /* Rebind must clear a dead stamp even if a sweep claimed the
   * chip first (the exact 2070 sequence). */
  harness.disableWithReason(chips[0], 'No action is bound to this button in this build.');
  harness.disableWithReason(chips[1], 'No action is bound to this button in this build.');
  harness.wireV2rayList();
  ok(!chips[0].classList.contains('dis') && !chips[0].hasAttribute('title') &&
    !chips[1].classList.contains('dis') && !chips[1].hasAttribute('title'),
    'T-1: rebind clears pre-stamped .dis/title');
  /* A later sweep must not re-disable painter-bound chips. */
  harness.wireChipbtns();
  ok(chips.slice(0, 3).every((c) => !c.classList.contains('dis') &&
    typeof c.onclick === 'function'),
    'T-1: later sweep never re-disables bound chips');
  ok(chips.every((c) => !c.onclick ||
    (!c.classList.contains('dis') && !c.hasAttribute('title'))),
    'T-1 invariant: bound => not dimmed, no dead title');
}

/* ---- T-2: scrub residual, both copies, one corpus ---- */
{
  const { scrubLogLineForExport, exportServiceLogText } =
    require(path.join(electronDir, 'host', 'host-log'));
  const scrubReportLogLine = new Function(
    extractFn(appSrc, 'function scrubReportLogLine') +
    '\n;return scrubReportLogLine;')();
  const LEAKS = [
    ['auth=abc123secret', ['abc123secret']],
    ['passphrase=hunter2secret', ['hunter2secret']],
    ['credential=xyzsecret', ['xyzsecret']],
    ['credentials: xyzsecret', ['xyzsecret']],
    ['key=abc123secret', ['abc123secret']],
    ['{"secret":"p@ss w0rd"}', ['p@ss', 'w0rd']],
    ['client_secret=abc123secret', ['abc123secret']],
    ['session_id=abc123secret', ['abc123secret']],
    ['x-api-key=abc123secret', ['abc123secret']],
    ['privateKey=abc123secret', ['abc123secret']],
    ['apikey=abc123secret', ['abc123secret']],
    ['X-Amz-Signature=deadbeefsecret', ['deadbeefsecret']],
    ['sig=abc123secret', ['abc123secret']],
    ['<password>hunter2secret</password>', ['hunter2secret']],
    ['--password hunter2secret', ['hunter2secret']],
    ['{"auth":"p@ss w0rd","key":"k e y"}', ['p@ss', 'w0rd', 'k e y']],
  ];
  for (const [line, needles] of LEAKS) {
    for (const [name, fn] of [['host', scrubLogLineForExport],
      ['report', scrubReportLogLine]]) {
      const out = fn(line);
      for (const needle of needles) {
        ok(!out.includes(needle), 'T-2/' + name + ': scrubbed ' + needle,
          line + ' => ' + out);
      }
    }
  }
  for (const [name, fn] of [['host', scrubLogLineForExport],
    ['report', scrubReportLogLine]]) {
    const line = fn('time 12:34:56 file service.log proc.exit xray.exe ' +
      'accepted tcp:localhost:1080 level=info pid=42 status=ok ' +
      'monkey=banana keyboard=us signal=strong auth failed plain line 2071');
    for (const keep of ['12:34:56', 'service.log', 'proc.exit', 'xray.exe',
      'localhost', 'level=info', 'pid=42', 'status=ok', 'monkey=banana',
      'keyboard=us', 'signal=strong', 'auth failed', 'plain line 2071']) {
      ok(line.includes(keep), 'T-2/' + name + ': survives ' + keep, line);
    }
    ok(fn(fn('auth=abc123secret host example.cloud')) ===
      fn('auth=abc123secret host example.cloud'),
      'T-2/' + name + ': scrub idempotent');
  }
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ember2071-'));
  const file = path.join(tmp, 'service.log');
  fs.writeFileSync(file, LEAKS.map(([l]) => l).join('\n') + '\n');
  const r = exportServiceLogText(file, {});
  ok(r.ok && r.text.includes('destinations and credentials removed'),
    'T-2: export header claim present');
  for (const [, needles] of LEAKS) {
    for (const needle of needles) {
      ok(!r.text.includes(needle), 'T-2: export has no ' + needle);
    }
  }
  try { fs.rmSync(tmp, { recursive: true, force: true }); } catch {}
}

/* ---- T-3: finalMask structural garbage dropped, valid kept ---- */
{
  const vm = require('vm');
  const src = fs.readFileSync(path.join(electronDir, 'renderer', 'profiles.js'), 'utf8');
  const sandbox = { console, URL, URLSearchParams, TextDecoder, TextEncoder,
    atob: (x) => Buffer.from(x, 'base64').toString('binary'),
    btoa: (x) => Buffer.from(x, 'binary').toString('base64') };
  sandbox.window = sandbox;
  vm.createContext(sandbox);
  vm.runInContext(src, sandbox, { filename: 'profiles.js' });
  const P = sandbox.EmberProfiles;
  const UUID = '11111111-2222-3333-4444-555555555555';
  const enc = encodeURIComponent;
  const fmOf = (v) => {
    const prof = P.parseLink('vless://' + UUID +
      '@gw.example.net:443?security=tls&type=tcp&fm=' +
      enc(JSON.stringify(v)) + '#x');
    const out = P.buildXrayConfig(prof, {}).outbounds
      .find((o) => o.tag === 'proxy');
    return out.streamSettings.finalmask || null;
  };
  /* BUILD 2072 re-pin: fragment needs length(s) — binary-proven core rejection without. */
  const frag = { type: 'fragment', settings: { packets: 'tlshello', lengths: ['100'] } };
  for (const [name, v] of [
    ['tcp string', { tcp: 'fragment' }],
    ['tcp [null]', { tcp: [null] }],
    ['tcp [42]', { tcp: [42] }],
    ['bare string array', ['fragment']],
    ['udp string', { udp: 'x' }],
    ['unknown bare type', { type: 'bogus-mask' }],
    ['unknown tcp type', { tcp: [{ type: 'bogus-mask' }] }],
    ['settings not object', { tcp: [{ type: 'fragment', settings: 'x' }] }],
    ['empty tcp', { tcp: [] }],
    ['empty object', {}],
    ['case variant type', { tcp: [{ type: 'Fragment' }] }],
  ]) {
    let got; let err = null;
    try { got = fmOf(v); } catch (e) { err = e; }
    ok(!err && got === null, 'T-3: ' + name + ' dropped, never hard-fails',
      err ? err.message : JSON.stringify(got));
  }
  ok(JSON.stringify(fmOf({ tcp: [frag] })) === JSON.stringify({ tcp: [frag] }),
    'T-3: valid fragment mask kept verbatim');
  ok(JSON.stringify(fmOf({ tcp: [frag, null, { type: 'bogus' }],
    udp: [{ type: 'noise' }], bogus: 1 })) ===
    JSON.stringify({ tcp: [frag], udp: [{ type: 'noise' }] }),
    'T-3: mixed garbage entries/keys dropped, valid kept');
  ok(JSON.stringify(fmOf(frag)) === JSON.stringify({ tcp: [frag] }),
    'T-3: bare valid mask wraps tcp');
  ok(JSON.stringify(fmOf([{ type: 'mkcp-legacy', settings: { value: 's' } }])) ===
    JSON.stringify({ udp: [{ type: 'mkcp-legacy', settings: { value: 's' } }] }),
    'T-3: bare udp array wraps udp');
  ok(/if \(fm\) ss\.finalmask = fm;/.test(src),
    'T-3: null mask leaves generated finalmask standing (caller pin)');
}

/* ---- T-4: Home ping thresholds = shared thresholds ---- */
{
  const pingHealth = new Function(
    extractFn(appSrc, 'function pingHealth') + '\n;return pingHealth;')();
  const pingChipHtml = new Function(
    extractFn(appSrc, 'function pingChipHtml') + '\n;return pingChipHtml;')();
  const cases = [[119, 'h-ok', 'ping-good'], [120, 'h-ok', 'ping-good'], [121, 'h-slow', 'ping-mid'],
    [399, 'h-slow', 'ping-mid'], [400, 'h-bad', 'ping-bad'], [401, 'h-bad', 'ping-bad'],
    [500, 'h-bad', 'ping-bad']];
  for (const [ms, cls, chip] of cases) {
    ok(pingHealth(ms).cls === cls && pingChipHtml(ms).includes('pingplain ' + chip),
      'T-4: ' + ms + ' ms -> ' + cls + ' (chip ' + chip + ')');
  }
  ok(pingHealth(null).cls === 'h-no' && pingHealth(NaN).cls === 'h-no' &&
    pingHealth(undefined).cls === 'h-no' && pingHealth('').cls === 'h-no' &&
    pingChipHtml('').includes('pingplain ping-none'),
    'T-4: unmeasured is unknown, never green');
  ok(pingHealth(120.4).cls === 'h-ok' && pingChipHtml(120.4).includes('pingplain ping-good'),
    'T-4: rounding agrees with chip (120.4 green)');
  /* BUILD 2103 (scan L-2): Home selected ping is the plain
   * chip now; fastest rows keep the health word. */
  ok(/pingChipHtml\(pingMs\)/.test(appSrc) && !/pingHealth\(pingMs\)/.test(appSrc) &&
     /pingHealth\(r\.ms\)/.test(appSrc),
    'T-4: Home selected ping = plain chip (2103), fastest rows route through pingHealth');
  ok(!/pingMs <= 120 \? 'h-ok'/.test(appSrc) &&
    !/fast \? 'h-ok' : 'h-slow'/.test(appSrc),
    'T-4: no binary Home colour ternary remains');
  const css = fs.readFileSync(path.join(electronDir, 'renderer', 'app.css'), 'utf8');
  ok(/\.h-bad\{color:var\(--red\)\}/.test(css), 'T-4: .h-bad red class exists');
}

/* ---- Stamps + suite parity ---- */
{
  ok(appSrc.includes('BUILD 2086') && appSrc.includes('BUILD 2109'),
    'stamps: rail/footer 2099 (2086 re-pin)');
  const tpl = fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8');
  ok(!tpl.includes('v2093') && tpl.includes('BUILD 2109') && tpl.includes('BUILD 2109'),
    'stamps: templates v2072, no 2071 stamp remains (2072 re-pin)');
  const ps1 = fs.readFileSync(path.join(electronDir, '..', 'scripts',
    'build-windows.ps1'), 'utf8');
  ok(ps1.includes('$BuildNumber = 2109'), 'stamps: ps1 default 2099 (2086 re-pin)');
  const wf = fs.readFileSync(path.join(electronDir, '..', '.github',
    'workflows', 'windows.yml'), 'utf8');
  ok((wf.match(/-BuildNumber 2109/g) || []).length === 3 &&
    !wf.includes('-BuildNumber 2087'), 'stamps: workflow 2099 x3 (2086 re-pin)');
  const ps1List = [...ps1.match(/\$stubSuites = @\(([\s\S]*?)\n\)/)[1]
    .matchAll(/'([\w.-]+\.cjs)'/g)].map((m) => m[1]);
  const runner = fs.readFileSync(path.join(__dirname, 'run-stub-suites.cjs'), 'utf8');
  const runnerList = [...runner.match(/const SUITES = \[([\s\S]*?)\];/)[1]
    .matchAll(/'([\w.-]+\.cjs)'/g)].map((m) => m[1]);
  const contract = ['http-api-contract-suite.cjs', 'contract-suite.cjs'];
  ok(JSON.stringify(runnerList) === JSON.stringify([...ps1List, ...contract]),
    'parity: runner == ps1 (' + ps1List.length + ') + 2 contract, same order');
  ok(ps1List.includes('build2071-stub-test.cjs'),
    'parity: build2071 suite registered in CI ps1 list');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
