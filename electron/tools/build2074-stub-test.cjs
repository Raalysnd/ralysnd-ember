'use strict';
/* BUILD 2074 — strict-2073 fix locks (3M/1L).
 * W-1 scrub underscore/space forms + ssh cert + phones +
 * destination synonyms, W-2 finalMask core-rejected edges
 * (shipped patterniha v26.12.8, binary-proven), W-3 sole-
 * fresh/WireGuard adapter refusal, W-4 Lantern latency DOM
 * repaint/clear. */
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

/* ---- W-1 scrub, both copies parity ---- */
{
  const { scrubLogLineForExport } = require(path.join(electronDir, 'host', 'host-log'));
  const scrubReportLogLine = new Function(
    extractFn(appSrc, 'function scrubReportLogLine') + '\n;return scrubReportLogLine;')();
  const LEAKS = [
    ['session_id abc123secret', 'abc123secret'],
    ['session-id abc123secret', 'abc123secret'],
    ['api_key abc123secret', 'abc123secret'],
    ['private_key abc123secret', 'abc123secret'],
    ['public_key abc123secret', 'abc123secret'],
    ['authorization abc123secret', 'abc123secret'],
    ['signature abc123secret', 'abc123secret'],
    ['nonce abc123secret', 'abc123secret'],
    ['csrf abc123secret', 'abc123secret'],
    ['ssh-ed25519-cert-v01@openssh.com AAAACERTBODY comment', 'AAAACERTBODY'],
    ['ecdsa-sha2-nistp256-cert-v01@openssh.com AAAACERTBODY comment', 'AAAACERTBODY'],
    ['phone +98 912 345 6789', '912'],
    ['mobile 0912 345 6789', '0912'],
    ['call +989123456789', '989123456789'],
    ['target myserver', 'myserver'], ['address myserver', 'myserver'],
    ['remote myserver', 'myserver'], ['domain myserver', 'myserver'],
    ['servername myserver', 'myserver'], ['through myserver', 'myserver'],
    ['proxy myserver', 'myserver'], ['from myserver', 'myserver'],
    ['via the myserver', 'myserver'],
    ['connected via myserver', 'myserver'],
    ['pwd [hunter2secret]', 'hunter2secret'],
    ['pwd - hunter2secret', 'hunter2secret'],
    ['"pwd" "hunter2secret"', 'hunter2secret'],
    /* 2073 named shapes still redact */
    ['pwd hunter2secret', 'hunter2secret'],
    ['session abc123secret', 'abc123secret'],
    ['via myserver', 'myserver'], ['sni myserver', 'myserver'],
  ];
  for (const [line, needle] of LEAKS) {
    const h = scrubLogLineForExport(line), r = scrubReportLogLine(line);
    ok(!h.includes(needle) && !r.includes(needle) && h === r,
      'W-1: ' + line + ' redacted both copies', h + ' | ' + r);
  }
  for (const keep of ['login failed', 'session established',
      'session started', 'dns failed', 'via tcp', 'connect timeout',
      'connected successfully', 'version 2074 build 2074 ms 120',
      'exit code -1', 'tcp:localhost:1080', 'auth failed',
      'token expired', 'address in use', 'remote port 22',
      'through tcp', 'proxy mode enabled', 'monkey=banana',
      'service.log', 'proc.exit', 'resolved in 12ms',
      'plain line 2074']) {
    ok(scrubLogLineForExport(keep) === keep &&
       scrubReportLogLine(keep) === keep, 'W-1 survivor: ' + keep,
       scrubLogLineForExport(keep));
  }
}

/* ---- W-2 finalMask core-rejected edges ---- */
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
  const fmOf = (fm) => {
    const prof = P.parseLink('vless://' + UUID +
      '@gw.example.net:443?security=tls&type=tcp&fm=' + J(fm) + '#x');
    return P.buildXrayConfig(prof, {}).outbounds
      .find((o) => o.tag === 'proxy').streamSettings.finalmask || null;
  };
  const realm = (tls) => ({ udp: [{ type: 'realm', settings: {
    url: 'realm://token@example.com/myid',
    stunServers: ['stun.example.com:3478'], tlsConfig: tls } }] });
  const rBadFp = fmOf(realm({ fingerprint: 'bogus!!' }));
  ok(rBadFp && !('fingerprint' in rBadFp.udp[0].settings.tlsConfig),
    'W-2: realm tlsConfig bogus fingerprint stripped', JSON.stringify(rBadFp));
  const rBadPcs = fmOf(realm({ pinnedPeerCertSha256: 'bogus' }));
  ok(rBadPcs && !('pinnedPeerCertSha256' in rBadPcs.udp[0].settings.tlsConfig),
    'W-2: realm tlsConfig bogus pcs stripped', JSON.stringify(rBadPcs));
  const rOk = fmOf(realm({ fingerprint: 'chrome',
    pinnedPeerCertSha256: 'a'.repeat(64) }));
  ok(rOk && rOk.udp[0].settings.tlsConfig.fingerprint === 'chrome' &&
     rOk.udp[0].settings.tlsConfig.pinnedPeerCertSha256 === 'a'.repeat(64),
    'W-2: realm valid fingerprint/pcs preserved', JSON.stringify(rOk));
  const drops = [
    ['udphop interval 0-3', { udp: [{ type: 'udphop', settings: { mode: 'intervalLocal', interval: '0-3' } }] }],
    ['udphop interval 0-5', { udp: [{ type: 'udphop', settings: { mode: 'intervalLocal', interval: '0-5' } }] }],
    ['filter invalid IPv6 9 groups', { tcp: [{ type: 'filter', settings: { blockedSourceIPs: ['1:2:3:4:5:6:7:8:9'] } }] }],
    ['filter invalid IPv6 :::', { tcp: [{ type: 'filter', settings: { blockedSourceIPs: [':::'] } }] }],
    ['filter invalid IPv6 :::/64', { tcp: [{ type: 'filter', settings: { blockedSourceIPs: [':::/64'] } }] }],
    ['filter invalid IPv6 12345::', { tcp: [{ type: 'filter', settings: { blockedSourceIPs: ['12345::'] } }] }],
    ['filter invalid IPv6 1::2::3', { tcp: [{ type: 'filter', settings: { blockedSourceIPs: ['1::2::3'] } }] }],
    ['udphop invalid IPv6', { udp: [{ type: 'udphop', settings: { mode: 'intervalLocal', remoteIPs: ['1::2::3'] } }] }],
    ['xicmp invalid IPv6', { udp: [{ type: 'xicmp', settings: { ips: [':::'] } }] }],
    ['filter geoip:zzqq', { tcp: [{ type: 'filter', settings: { blockedSourceIPs: ['geoip:zzqq'] } }] }],
    ['filter geoip:us (not in shipped dat)', { tcp: [{ type: 'filter', settings: { blockedSourceIPs: ['geoip:us'] } }] }],
    ['xdns lenLimit -5', { udp: [{ type: 'xdns', settings: { domains: [{ names: ['example.com'], lenLimit: -5 }] } }] }],
    ['xdns lenLimit 999999', { udp: [{ type: 'xdns', settings: { domains: [{ names: ['example.com'], lenLimit: 999999 }] } }] }],
    ['xdns labelLimit -1', { udp: [{ type: 'xdns', settings: { domains: [{ names: ['example.com'], labelLimit: -1 }] } }] }],
    ['xdns labelLimit 99999', { udp: [{ type: 'xdns', settings: { domains: [{ names: ['example.com'], labelLimit: 99999 }] } }] }],
    ['xdns edns0 -1', { udp: [{ type: 'xdns', settings: { domains: [{ names: ['example.com'], edns0: -1 }] } }] }],
    ['xdns edns0 99999', { udp: [{ type: 'xdns', settings: { domains: [{ names: ['example.com'], edns0: 99999 }] } }] }],
  ];
  for (const [name, fm] of drops) {
    ok(fmOf(fm) === null, 'W-2 drop: ' + name, JSON.stringify(fmOf(fm)));
  }
  const qpWin = fmOf({ quicParams: { initStreamReceiveWindow: 1e20 } });
  ok(qpWin === null, 'W-2: qp window 1e20 stripped (no empty qp)',
    JSON.stringify(qpWin));
  const qpStreams = fmOf({ quicParams: { maxIncomingStreams: 1e20,
    congestion: 'brutal', brutalUp: '100 mbps' } });
  ok(qpStreams && !('maxIncomingStreams' in qpStreams.quicParams) &&
     qpStreams.quicParams.brutalUp === '100 mbps',
    'W-2: qp maxIncomingStreams 1e20 stripped, valid stands',
    JSON.stringify(qpStreams));
  const xdnsQp = fmOf({ udp: [{ type: 'xdns', settings: {
    resolvers: [{ addrs: ['8.8.8.8'],
      quicConfig: { initStreamReceiveWindow: 1e20 } }] } }] });
  ok(xdnsQp && !('quicConfig' in xdnsQp.udp[0].settings.resolvers[0]),
    'W-2: xdns resolver quicConfig 1e20 stripped', JSON.stringify(xdnsQp));
  const keeps = [
    ['udphop interval 0-0', { udp: [{ type: 'udphop', settings: { mode: 'intervalLocal', interval: '0-0' } }] }, 'udp'],
    ['udphop interval 5-10', { udp: [{ type: 'udphop', settings: { mode: 'intervalLocal', interval: '5-10' } }] }, 'udp'],
    ['filter valid IPv6 + geoip:cn', { tcp: [{ type: 'filter', settings: { blockedSourceIPs: ['::1', '2001:db8::/32', 'geoip:cn', 'geoip:private'] } }] }, 'tcp'],
    ['xdns limits at bounds', { udp: [{ type: 'xdns', settings: { domains: [{ names: ['example.com'], lenLimit: 255, labelLimit: 63, edns0: 4096 }] } }] }, 'udp'],
    ['xicmp valid IPv6', { udp: [{ type: 'xicmp', settings: { ips: ['::1'] } }] }, 'udp'],
  ];
  for (const [name, fm, fam] of keeps) {
    const got = fmOf(fm);
    ok(got && got[fam] && got[fam].length === 1,
      'W-2 keep: ' + name, JSON.stringify(got));
  }
}

/* ---- W-3 adapter strict corroboration ---- */
{
  const { identifyLanternAdapter } =
    require(path.join(electronDir, 'host', 'integration.js'));
  const base = new Map([[1, 'Wi-Fi ']]);
  const wifi = { index: 1, alias: 'Wi-Fi' };
  const or = (t) => { try { return identifyLanternAdapter(t, base); } catch { return -1; } };
  ok(or([wifi, { index: 9, alias: 'Ethernet 2' }]) === -1,
    'W-3: sole fresh Ethernet 2 (no desc) -> refusal');
  ok(or([wifi, { index: 9, alias: 'Ethernet 2',
    description: 'Realtek PCIe GbE Family Controller' }]) === -1,
    'W-3: sole fresh Ethernet 2 (hardware desc) -> refusal');
  ok(or([wifi, { index: 9, alias: 'Ethernet 2',
    description: 'WireGuard Tunnel' },
    { index: 10, alias: 'tun0-WireSock Filter-0000' }]) === -1,
    'W-3: WireGuard-desc sole + foreign tun0 filter -> refusal');
  ok(or([wifi, { index: 9, alias: 'Ethernet 2' },
    { index: 10, alias: 'Ethernet 2-WireSock Filter-0000' }]) === -1,
    'W-3: Ethernet 2 + own filter variant -> refusal');
  ok(or([wifi, { index: 9, alias: 'Lantern',
    description: 'Wintun Userspace Tunnel' },
    { index: 10, alias: 'Ethernet-WireSock VPN Client Filter Driver-0000' }]) === 9,
    'W-3: Lantern/Wintun sole + foreign filter -> sole (suite H)');
  ok(or([wifi, { index: 9, alias: 'tun0' },
    { index: 10, alias: 'tun0-WireSock VPN Client Filter Driver-0000' },
    { index: 11, alias: 'tun0-WinpkFilter NDIS LightWeight Filter-0000' }]) === 9,
    'W-3: owner tun0 + own filter variants -> tun0');
  ok(or([wifi, { index: 9, alias: 'tun0' }]) === 9,
    'W-3: sole fresh tun0 -> tun0');
  ok(or([wifi, { index: 9, alias: 'Lantern' }]) === 9,
    'W-3: sole fresh Lantern -> Lantern');
}

/* ---- W-4 latency repaint + stamps + parity ---- */
{
  ok(/function paintLanternLatency\(ms\)/.test(appSrc) &&
     /paintLanternLatency\(null\); \/\/ BUILD 2074 \(W-4\)/.test(appSrc),
    'W-4: paintLanternLatency repaint/clear wired at switch points');
  const clears = (appSrc.match(/paintLanternLatency\(null\)/g) || []).length;
  ok(clears >= 3, 'W-4: cycle + row-tap + no-ms clears', String(clears));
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
  ok(ps1List.includes('build2074-stub-test.cjs'),
    'parity: build2074 suite registered');
}

console.log(fails ? ('\n' + fails + '/' + count + ' FAILED')
  : ('\nall ' + count + ' checks passed'));
process.exit(fails ? 1 : 0);
