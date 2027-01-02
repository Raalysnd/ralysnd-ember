'use strict';
/* BUILD 2072 — strict-2071 fix locks (6M/7L).
 * U-1 scrub widened, U-2/A3 import file, U-3/A4 editor,
 * U-4/N2/A5 finalMask settings+precedence, N1 mask registry
 * + quicParams (shipped patterniha v26.12.8 = latest;
 * registry from that tag's transport_finalmask.go, binary-
 * proven shapes), adapter corroboration, N3, U-5..U-10. */
const fs = require('fs');
const path = require('path');
const electronDir = path.join(__dirname, '..');
let fails = 0, count = 0;
const ok = (c, n, x) => { count++; console.log((c ? 'ok   ' : 'FAIL ') + n + (c ? '' : (x ? ' :: ' + x : ''))); if (!c) fails++; };
const appSrc = fs.readFileSync(path.join(electronDir, 'renderer', 'app.js'), 'utf8');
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

/* ---- U-1 scrub widened, both copies parity ---- */
{
  const { scrubLogLineForExport } = require(path.join(electronDir, 'host', 'host-log'));
  const scrubReportLogLine = new Function(
    extractFn(appSrc, 'function scrubReportLogLine') + '\n;return scrubReportLogLine;')();
  const LEAKS = [
    ['pass=pw123secret', 'pw123secret'], ['--pass hunter2', 'hunter2'],
    ['accepted tcp:secret.log:443', 'secret.log'],
    ['accepted tcp:evil.exe:443', 'evil.exe'],
    ['tcp:cdn.json:443', 'cdn.json'], ['udp:host.json:53', 'host.json'],
    ['dial myserver:443', 'myserver'],
    ['connecting to myserver:443', 'myserver'],
    ['server myserver failed', 'myserver'],
    ['user alice logged in', 'alice'], ['alice@myserver', 'alice'],
    ['alice@[203.0.113.7]', 'alice'],
    ['MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQ', 'MIIEvQ'],
    ['-----BEGIN PRIVATE KEY-----', 'PRIVATE'],
    ['pass_word=hunter2', 'hunter2'], ['pass-word=hunter2', 'hunter2'],
    ['presharedkey=abc123', 'abc123'], ['mykey=abc123', 'abc123'],
    ['keys=abc123', 'abc123'], ['keystore=abc123', 'abc123'],
    ['passcode=123456', '123456'], ['pin=1234', '1234'],
    ['mfa=123456', '123456'], ['verification_code=123456', '123456'],
    ['login=alice', 'alice'], ['uid=alice', 'alice'],
    ['account=alice', 'alice'], ['phone=+989123456789', '989123456789'],
    ['glpat-abc123secret', 'abc123secret'],
    ['Endpoint = myserver:51820', 'myserver'],
    ['hostname: myserver', 'myserver'], ['server: myserver', 'myserver'],
    ['key abc123', 'abc123'], ['sig abc123', 'abc123'],
    ['auth abc123', 'abc123'], ['credential abc123', 'abc123'],
    ['password|hunter2', 'hunter2'], ['pass = hunter2', 'hunter2'],
  ];
  for (const [line, needle] of LEAKS) {
    const h = scrubLogLineForExport(line), r = scrubReportLogLine(line);
    ok(!h.includes(needle) && !r.includes(needle) && h === r,
      'U-1: ' + line + ' redacted both copies', h + ' | ' + r);
  }
  for (const keep of ['service.log', 'xray.exe', 'proc.exit', '12:34:56',
      'tcp:localhost:1080', 'monkey=banana', 'keyboard=us',
      'signal=strong', 'auth failed']) {
    ok(scrubLogLineForExport(keep) === keep &&
       scrubReportLogLine(keep) === keep, 'U-1 survivor: ' + keep);
  }
}

/* ---- profiles: N1 registry, U-4/N2 settings, A5, U-3 editor ---- */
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
  const enc = encodeURIComponent, J = (v) => enc(JSON.stringify(v));
  const fmOf = (q) => {
    const prof = P.parseLink('vless://' + UUID +
      '@gw.example.net:443?security=tls&type=tcp&' + q + '#x');
    return P.buildXrayConfig(prof, {}).outbounds
      .find((o) => o.tag === 'proxy').streamSettings.finalmask || null;
  };
  const frag = { type: 'fragment',
    settings: { packets: 'tlshello', lengths: ['100'] } };
  /* N1: documented registry preserved (BUILD 2073 V-2
   * re-pin: xmc hostname-only / realm{} / udphop{} are
   * core-REJECTED shapes — registry preservation now uses
   * core-valid settings, binary-proven). */
  for (const [fam, type, settings] of [
      ['tcp', 'sudoku', { password: 'x' }],
      ['tcp', 'xmc', { hostname: 'h', password: 'pw', profiles: [{ username: 'Steve_1', uuid: UUID, texturesValue: 'v', texturesSignature: 's' }] }],
      ['tcp', 'proxy-protocol', { version: 2 }], ['tcp', 'filter', {}],
      ['tcp', 'borrow', { borrowBytesHex: 'aabb' }], ['tcp', 'merge', { times: 2 }],
      ['udp', 'sudoku', { password: 'x' }], ['udp', 'xdns', {}],
      ['udp', 'xicmp', {}],
      ['udp', 'realm', { url: 'realm://token@example.com/myid', stunServers: ['stun.example.com:3478'] }],
      ['udp', 'udphop', { mode: 'intervalLocal' }],
      ['udp', 'filter', {}]]) {
    const got = fmOf('fm=' + J({ [fam]: [{ type, settings }] }));
    ok(got && got[fam] && got[fam][0].type === type,
      'N1: ' + fam + ' ' + type + ' preserved', JSON.stringify(got));
  }
  ok(JSON.stringify(fmOf('fm=' + J({ quicParams: { congestion: 'brutal', brutalUp: '100 mbps' } }))) ===
     JSON.stringify({ quicParams: { congestion: 'brutal', brutalUp: '100 mbps' } }),
    'N1: quicParams alone preserved');
  const beside = fmOf('fm=' + J({ tcp: [frag], quicParams: { debug: true } }));
  ok(beside && beside.tcp && beside.quicParams.debug === true,
    'N1: quicParams beside fragment preserved');
  const qpBad = fmOf('fm=' + J({ quicParams: { congestion: 'brutal', brutalUp: 1000000 } }));
  ok(qpBad && qpBad.quicParams.congestion === 'brutal' &&
     !('brutalUp' in qpBad.quicParams),
    'N1: numeric brutalUp stripped (core rejects whole config)');
  const fam4 = fmOf('fm=' + J({ tcp4: [frag], udp6: [{ type: 'noise', settings: {} }] }));
  ok(fam4 && fam4.tcp4 && fam4.udp6, 'N1: tcp4/udp6 families preserved');
  /* U-4/N2 settings garbage drops, valid normalizes */
  ok(fmOf('fm=' + J({ tcp: [{ type: 'fragment',
      settings: { packets: 123, lengths: [1], delay: {} } }] })) === null,
    'U-4: fragment numeric packets/lengths dropped');
  ok(fmOf('fm=' + J({ tcp: [{ type: 'fragment',
      settings: { packets: 'bogus!!', lengths: 'abc' } }] })) === null,
    'U-4: fragment bogus packets/lengths dropped');
  ok(JSON.stringify(fmOf('fm=' + J({ tcp: [{ type: 'fragment',
      settings: { packets: 'tlshello', lengths: '100', delays: '10' } }] }))) ===
     JSON.stringify({ tcp: [{ type: 'fragment',
      settings: { packets: 'tlshello', lengths: ['100'], delays: ['10'] } }] }),
    'U-4: Spider string lengths/delays normalize to arrays (binary-proven)');
  ok(fmOf('fm=' + J({ tcp: [{ type: 'fragment',
      settings: { packets: 'tlshello' } }] })) === null,
    'U-4: fragment without length(s) dropped (core rejects)');
  ok(fmOf('fm=' + J({ udp: [{ type: 'salamander',
      settings: { password: 123 } }] })) === null,
    'N2: salamander numeric password dropped');
  const noiseBad = fmOf('fm=' + J({ udp: [{ type: 'noise',
    settings: { rand: {}, delay: 'x' } }] }));
  ok(noiseBad && JSON.stringify(noiseBad.udp[0].settings) === '{}',
    'N2: noise unknown garbage keys stripped, not forwarded');
  ok(fmOf('fm=' + J({ udp: [{ type: 'mkcp-legacy',
      settings: { header: 'bogus', value: 123 } }] })) === null,
    'N2: mkcp-legacy bogus header/value dropped');
  const hc = fmOf('fm=' + J({ tcp: [{ type: 'header-custom',
    settings: { header: 'x' } }] }));
  ok(hc && JSON.stringify(hc.tcp[0].settings) === '{}',
    'N2: header-custom unknown key stripped');
  ok(JSON.stringify(fmOf('fm=' + J({ tcp: frag }))) ===
     JSON.stringify({ tcp: [frag] }),
    'U-4: {tcp:{single}} wraps, not silently dropped');
  ok(JSON.stringify(fmOf('fm=garbage&finalMask=' + J({ tcp: [frag] }))) ===
     JSON.stringify({ tcp: [frag] }),
    'A5: fm=garbage does not shadow valid finalMask');
  /* U-3 editor round-trip */
  const maskObj = { tcp: [frag] };
  for (const [name, stored] of [
      ['base64', Buffer.from(JSON.stringify(maskObj)).toString('base64')],
      ['array', [frag]],
      ['double-encoded', JSON.stringify(JSON.stringify(maskObj))],
      ['object', maskObj], ['garbage-unchanged', 'garbage!!']]) {
    const prof = P.parseLink('vless://' + UUID +
      '@gw.example.net:443?security=tls&type=tcp#x');
    prof.params.finalMask = stored;
    const vals = P.profileEditorValues(prof);
    vals.name = 'Renamed';
    let edited = null, err = null;
    try { edited = P.applyProfileEdits(prof, vals); } catch (e) { err = e; }
    ok(!err && edited && edited.name === 'Renamed' &&
       (name === 'garbage-unchanged'
         ? edited.params.finalMask === 'garbage!!'
         : JSON.stringify(edited.params.finalMask) === JSON.stringify(maskObj)),
      'U-3: editor rename-only with stored ' + name + ' finalMask',
      err ? err.message : JSON.stringify(edited && edited.params.finalMask));
  }
  const prof2 = P.parseLink('vless://' + UUID +
    '@gw.example.net:443?security=tls&type=tcp#x');
  const vals2 = P.profileEditorValues(prof2);
  vals2.finalMask = 'not json!!';
  let threw = false;
  try { P.applyProfileEdits(prof2, vals2); } catch { threw = true; }
  ok(threw, 'U-3: hand-typed invalid finalMask still throws by name');
}

/* ---- adapter corroboration ---- */
{
  const { identifyLanternAdapter } =
    require(path.join(electronDir, 'host', 'integration.js'));
  const base = new Map([[1, 'Wi-Fi\u0000']]);
  const wifi = { index: 1, alias: 'Wi-Fi' };
  const or = (t) => { try { return identifyLanternAdapter(t, base); } catch { return -1; } };
  ok(or([wifi, { index: 9, alias: 'tun0' },
    { index: 10, alias: 'tun0-WireSock VPN Client Filter Driver-0000' }]) === 9,
    'adapter: tun0 + own filter variant -> tun0');
  ok(or([wifi, { index: 9, alias: 'Lantern', description: 'Wintun Userspace Tunnel' },
    { index: 10, alias: 'Ethernet-WireSock VPN Client Filter Driver-0000' }]) === 9,
    'adapter: tunnel-shaped sole + foreign filter -> sole (suite H)');
  ok(or([wifi, { index: 9, alias: 'Ethernet 2' },
    { index: 10, alias: 'tun0-WireSock VPN Client Filter Driver-0000' }]) === -1,
    'adapter: Ethernet 2 + tun0 variant, base absent -> refusal');
}

/* ---- U-2 import picker, N3, U-5, U-6, U-7, U-8, U-9, U-10 pins ---- */
{
  ok(/function pickConfigFile\(\)/.test(appSrc) &&
     /ember-config-import/.test(appSrc) &&
     /accept = '\.json,\.txt,\.yaml,\.yml,\.conf/.test(appSrc) &&
     /importLinksText\(text\)/.test(appSrc),
    'U-2: real config-file picker feeding importLinksText');
  ok(/\^import file\$/.test(appSrc) && /pickConfigFile\(\)/.test(appSrc),
    'U-2: Import file chip opens picker, not menu');
  ok(/btn\.dataset\.act === 'addsub'/.test(appSrc),
    'N3: sweep skips only known painter-bound data-act');
  ok(/mount\.querySelectorAll\('\[data-pingone\]'\)/.test(appSrc),
    'U-5: live-only row Ping bound');
  const pingHealth = new Function(
    extractFn(appSrc, 'function pingHealth') + '\n;return pingHealth;')();
  const pingChipHtml = new Function(
    extractFn(appSrc, 'function pingChipHtml') + '\n;return pingChipHtml;')();
  ok(pingHealth(0).cls === 'h-no' && pingHealth(-5).cls === 'h-no' &&
     pingHealth([]).cls === 'h-no' && pingChipHtml(0).includes('pingplain ping-none') &&
     pingChipHtml(-5).includes('pingplain ping-none') &&
     pingHealth(80).cls === 'h-ok',
    'U-6: ping 0/negative/[] unknown, never green Fast');
  ok(/lanternLiveLatencyMs/.test(appSrc) &&
     /currentLanternSession && lanternLiveLatencyMs/.test(appSrc),
    'U-7: live latency survives the 2 s poll');
  const ctl = fs.readFileSync(path.join(electronDir, 'renderer', 'controllers.js'), 'utf8');
  ok(/stale-TUN cleanup used the whole connect budget/.test(ctl),
    'U-8: stale-TUN retry deadline recheck before POST');
  const css = fs.readFileSync(path.join(electronDir, 'renderer', 'app.css'), 'utf8');
  ok(/\.kv:has\(>\.krow\)/.test(css) && /\.kv>\.krow b\{white-space:nowrap/.test(css),
    'U-9: Settings APP rows stack, values one line');
  ok(!/g\.best \? ' \\u00b7 Best:/.test(appSrc) &&
     /Imported options/.test(appSrc) &&
     /TCP ping/.test(appSrc),
    'U-10: no duplicate Best, Imported ⋮, truthful ping note');
  ok(appSrc.includes('BUILD 2086') && appSrc.includes('BUILD 2109'),
    'stamps: rail/footer 2099 (2088 re-pin)');
  const tpl = fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8');
  ok(!tpl.includes('v2093') && tpl.includes('BUILD 2109') && tpl.includes('BUILD 2109'),
    'stamps: templates 2099 (2088 re-pin)');
  const ps1 = fs.readFileSync(path.join(electronDir, '..', 'scripts', 'build-windows.ps1'), 'utf8');
  const ps1List = [...ps1.match(/\$stubSuites = @\(([\s\S]*?)\n\)/)[1]
    .matchAll(/'([\w.-]+\.cjs)'/g)].map((m) => m[1]);
  const runner = fs.readFileSync(path.join(__dirname, 'run-stub-suites.cjs'), 'utf8');
  const runnerList = [...runner.match(/const SUITES = \[([\s\S]*?)\];/)[1]
    .matchAll(/'([\w.-]+\.cjs)'/g)].map((m) => m[1]);
  ok(JSON.stringify(runnerList) ===
     JSON.stringify([...ps1List, 'http-api-contract-suite.cjs', 'contract-suite.cjs']),
    'parity: runner == ps1 + 2 contract');
  ok(ps1List.includes('build2072-stub-test.cjs'),
    'parity: build2072 suite registered');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
