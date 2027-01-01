'use strict';
/* BUILD 2073 — strict-2072 fix locks (3M/1L).
 * V-1 scrub space-forms, V-2 finalMask schemas + quicParams
 * grammar (shipped patterniha v26.12.8, binary-proven),
 * V-3 Teredo adapter refusal, V-4 Lantern latency reset. */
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

/* ---- V-1 scrub space-forms, both copies parity ---- */
{
  const { scrubLogLineForExport } = require(path.join(electronDir, 'host', 'host-log'));
  const scrubReportLogLine = new Function(
    extractFn(appSrc, 'function scrubReportLogLine') + '\n;return scrubReportLogLine;')();
  const LEAKS = [
    ['pwd hunter2secret', 'hunter2secret'], ['otp 123456', '123456'],
    ['session abc123secret', 'abc123secret'],
    ['cookie abc123secret', 'abc123secret'],
    ['psk abc123secret', 'abc123secret'], ['login alice', 'alice'],
    ['account alice', 'alice'], ['phone +989123456789', '989123456789'],
    ['mobile=09123456789', '09123456789'],
    ['mobile 09123456789', '09123456789'],
    ['publickey = abc123secret=', 'abc123secret'],
    ['publickey abc123secret', 'abc123secret'],
    ['password is hunter2secret', 'hunter2secret'],
    ['pwd is hunter2secret', 'hunter2secret'],
    ['ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl user@host', 'AAAAC3'],
    ['sni myserver', 'myserver'], ['gateway myserver', 'myserver'],
    ['dns myserver', 'myserver'], ['dest myserver', 'myserver'],
    ['connect myserver', 'myserver'], ['resolved myserver', 'myserver'],
    ['via myserver', 'myserver'], ['sni=myserver', 'myserver'],
    ['via=myserver', 'myserver'],
  ];
  for (const [line, needle] of LEAKS) {
    const h = scrubLogLineForExport(line), r = scrubReportLogLine(line);
    ok(!h.includes(needle) && !r.includes(needle) && h === r,
      'V-1: ' + line + ' redacted both copies', h + ' | ' + r);
  }
  for (const keep of ['login failed', 'session started', 'dns failed',
      'via tcp', 'connect timeout', 'connected successfully',
      'version 2073 build 2073 ms 120', 'exit code -1', 'service.log',
      'proc.exit', '12:34:56', 'tcp:localhost:1080', 'monkey=banana',
      'auth failed', 'resolved in 12ms', 'plain line 2073']) {
    ok(scrubLogLineForExport(keep) === keep &&
       scrubReportLogLine(keep) === keep, 'V-1 survivor: ' + keep,
       scrubLogLineForExport(keep));
  }
}

/* ---- V-2 finalMask schemas + quicParams grammar ---- */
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
  const J = (v) => encodeURIComponent(JSON.stringify(v));
  const fmOf = (q) => {
    const prof = P.parseLink('vless://' + UUID +
      '@gw.example.net:443?security=tls&type=tcp&' + q + '#x');
    return P.buildXrayConfig(prof, {}).outbounds
      .find((o) => o.tag === 'proxy').streamSettings.finalmask || null;
  };
  const drops = [
    ['sudoku password:123', { tcp: [{ type: 'sudoku', settings: { password: 123 } }] }],
    ['xmc hostname:123', { tcp: [{ type: 'xmc', settings: { hostname: 123 } }] }],
    ['xmc hostname-only (core rejects)', { tcp: [{ type: 'xmc', settings: { hostname: 'h' } }] }],
    ['realm id:123', { udp: [{ type: 'realm', settings: { id: 123 } }] }],
    ['realm empty (core rejects)', { udp: [{ type: 'realm', settings: {} }] }],
    ['udphop ports bogus, no mode', { udp: [{ type: 'udphop', settings: { ports: 'bogus' } }] }],
    ['udphop empty (core rejects)', { udp: [{ type: 'udphop', settings: {} }] }],
    ['noise bogus type/packet', { udp: [{ type: 'noise', settings: { noise: [{ type: 'bogus-type', packet: { x: 1 }, rand: '5' }] } }] }],
    ['noise script garbage (local file)', { udp: [{ type: 'noise', settings: { script: 'garbage!!' } }] }],
    ['header-custom clients garbage', { tcp: [{ type: 'header-custom', settings: { clients: { bogus: 123 } } }] }],
    ['filter garbage ip', { tcp: [{ type: 'filter', settings: { blockedSourceIPs: ['bogus!!'] } }] }],
    ['xdns domains garbage', { udp: [{ type: 'xdns', settings: { domains: 'bogus' } }] }],
    ['xicmp bad ip', { udp: [{ type: 'xicmp', settings: { ips: ['bogus'] } }] }],
    ['quicParams all-invalid emits nothing', { quicParams: { congestion: 'bogus', brutalUp: 123 } }],
    ['quicParams force-brutal no up (case)', { quicParams: { congestion: 'FORCE-BRUTAL' } }],
  ];
  for (const [name, fm] of drops) {
    ok(fmOf('fm=' + J(fm)) === null, 'V-2 drop: ' + name,
      JSON.stringify(fmOf('fm=' + J(fm))));
  }
  const keeps = [
    ['sudoku valid', { tcp: [{ type: 'sudoku', settings: { password: 'x', paddingMin: 1 } }] }, 'tcp', 'sudoku'],
    ['xmc valid', { tcp: [{ type: 'xmc', settings: { hostname: 'h', password: 'pw', profiles: [{ username: 'Steve_1', uuid: UUID, texturesValue: 'v', texturesSignature: 's' }] } }] }, 'tcp', 'xmc'],
    ['realm valid', { udp: [{ type: 'realm', settings: { url: 'realm://token@example.com/myid', stunServers: ['stun.example.com:3478'] } }] }, 'udp', 'realm'],
    ['udphop valid', { udp: [{ type: 'udphop', settings: { mode: 'intervalLocal', remotePorts: '1000-2000' } }] }, 'udp', 'udphop'],
    ['noise rand valid', { udp: [{ type: 'noise', settings: { noise: [{ rand: '5' }] } }] }, 'udp', 'noise'],
    ['noise exp valid', { udp: [{ type: 'noise', settings: { noise: [{ type: 'exp', packet: '<r 10>' }] } }] }, 'udp', 'noise'],
    ['header-custom tcp valid', { tcp: [{ type: 'header-custom', settings: { clients: [[{ packet: [1, 2] }]] } }] }, 'tcp', 'header-custom'],
    ['header-custom udp valid', { udp: [{ type: 'header-custom', settings: { client: [{ packet: [1] }] } }] }, 'udp', 'header-custom'],
    ['filter valid', { tcp: [{ type: 'filter', settings: { blockedSourceIPs: ['10.0.0.0/8', 'geoip:cn'] } }] }, 'tcp', 'filter'],
    ['xdns valid', { udp: [{ type: 'xdns', settings: { domains: [{ names: ['example.com'] }], resolvers: [{ addrs: ['8.8.8.8'] }] } }] }, 'udp', 'xdns'],
    ['fragment valid', { tcp: [{ type: 'fragment', settings: { packets: 'tlshello', lengths: ['100'] } }] }, 'tcp', 'fragment'],
  ];
  for (const [name, fm, fam, type] of keeps) {
    const got = fmOf('fm=' + J(fm));
    ok(got && got[fam] && got[fam][0].type === type,
      'V-2 keep: ' + name, JSON.stringify(got));
  }
  const qpBad = fmOf('fm=' + J({ quicParams: { congestion: 'brutal', brutalUp: 'bogus!!' } }));
  ok(qpBad && qpBad.quicParams.congestion === 'brutal' &&
     !('brutalUp' in qpBad.quicParams),
    'V-2: brutalUp bogus!! stripped, congestion stands', JSON.stringify(qpBad));
  const qpOk = fmOf('fm=' + J({ quicParams: { congestion: 'BRUTAL', brutalUp: '100 mbps' } }));
  ok(qpOk && qpOk.quicParams.brutalUp === '100 mbps',
    'V-2: brutalUp 100 mbps preserved', JSON.stringify(qpOk));
  const qpFloor = fmOf('fm=' + J({ quicParams: { congestion: 'brutal', brutalUp: '100' } }));
  ok(qpFloor && !('brutalUp' in qpFloor.quicParams),
    'V-2: brutalUp below core floor stripped', JSON.stringify(qpFloor));
}

/* ---- V-3 adapter Teredo refusal ---- */
{
  const { identifyLanternAdapter } =
    require(path.join(electronDir, 'host', 'integration.js'));
  const base = new Map([[1, 'Wi-Fi\u0000']]);
  const wifi = { index: 1, alias: 'Wi-Fi' };
  const or = (t) => { try { return identifyLanternAdapter(t, base); } catch { return -1; } };
  const teredo = { index: 9, alias: 'Teredo',
    description: 'Teredo Tunneling Pseudo-Interface' };
  ok(or([wifi, teredo,
    { index: 10, alias: 'tun0-WireSock VPN Client Filter Driver-0000' }]) === -1,
    'V-3: Teredo + foreign tun0 variant, base absent -> refusal');
  ok(or([wifi, teredo]) === -1,
    'V-3: sole fresh Teredo -> refusal');
  ok(or([wifi, teredo,
    { index: 10, alias: 'Teredo-WireSock Filter-0000' }]) === -1,
    'V-3: Teredo + own variant -> refusal');
  ok(or([wifi, { index: 9, alias: 'Ethernet 2', description: 'Some Tunnel Adapter' },
    { index: 10, alias: 'tun0-WireSock Filter-0000' }]) === -1,
    'V-3: generic tunnel description + foreign variant -> refusal');
  ok(or([wifi, { index: 9, alias: 'Lantern', description: 'Wintun Userspace Tunnel' },
    { index: 10, alias: 'Ethernet-WireSock VPN Client Filter Driver-0000' }]) === 9,
    'V-3: Lantern/Wintun sole + foreign filter -> sole (suite H stands)');
  ok(or([wifi, { index: 9, alias: 'tun0' },
    { index: 10, alias: 'tun0-WireSock VPN Client Filter Driver-0000' }]) === 9,
    'V-3: tun0 + own filter variant -> tun0');
}

/* ---- V-4 latency reset pins + stamps + parity ---- */
{
  const resets = (appSrc.match(/lanternLiveLatencyMs = null; \/\/ BUILD 2073 \(V-4\)/g) || []).length;
  ok(resets >= 4, 'V-4: latency reset on switch x2/reconnect/disconnect', String(resets));
  ok(/if \(ms == null\) \{\s*lanternLiveLatencyMs = null;/.test(appSrc),
    'V-4: selected server with no ms clears stale latency');
  ok(appSrc.includes('BUILD 2086') && appSrc.includes('BUILD 2108'),
    'stamps: rail/footer 2099 (2088 re-pin)');
  const tpl = fs.readFileSync(path.join(electronDir, 'renderer', 'templates.json'), 'utf8');
  ok(!tpl.includes('v2093') && tpl.includes('BUILD 2108') && tpl.includes('BUILD 2108'),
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
  ok(ps1List.includes('build2073-stub-test.cjs'),
    'parity: build2073 suite registered');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
