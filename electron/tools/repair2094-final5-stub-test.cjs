'use strict';
/* REPAIR 2094 final5 (rescan-windows-2094-final5.md):
 * 1H/5M/4L + part-2 additions 2M/2L. Drives the REAL
 * profiles.js builders/audit, the REAL host integration
 * router, the REAL Mozilla driver over local HTTP, the REAL
 * protected-store SDDL parser, and app.js/main.js functions
 * sliced under stubs. Exit code is the gate. */
const fs = require('fs');
const http = require('http');
const path = require('path');
const rendererDir = path.join(__dirname, '..', 'renderer');
const hostDir = path.join(__dirname, '..', 'host');
let fails = 0, count = 0;
const ok = (cond, name, extra) => {
  count++;
  console.log((cond ? 'ok   ' : 'FAIL ') + name + (cond ? '' : (extra ? ' :: ' + extra : '')));
  if (!cond) fails++;
};
const throws = (name, fn, re) => {
  try { fn(); ok(false, name, 'did not throw'); }
  catch (e) { ok(!re || re.test(e.message), name, e.message); }
};
const slice = (src, from, to) => {
  const a = src.indexOf(from), b = src.indexOf(to, a);
  if (a < 0 || b < 0) throw new Error('slice markers missing: ' + from + ' .. ' + to);
  return src.slice(a, b);
};
global.window = {};
eval(fs.readFileSync(path.join(rendererDir, 'profiles.js'), 'utf8').replace(/\r\n/g, '\n'));
const EP = global.window.EmberProfiles;
const appSrc = fs.readFileSync(path.join(rendererDir, 'app.js'), 'utf8');
const ctrlSrc = fs.readFileSync(path.join(rendererDir, 'controllers.js'), 'utf8');
const mainSrc = fs.readFileSync(path.join(__dirname, '..', 'main.js'), 'utf8');

/* ============ M-3: sing-box bootstrap is pinned-IP DoH ============ */
{
  const hy = EP.parseLink('hy2://pw@hy.example.net:8443?sni=cdn.example.net#Hy');
  const bootOf = (settings) => EP.buildSingboxConfig(hy, settings)
    .dns.servers.find(s => s.tag === 'dns-bootstrap');
  const b1 = bootOf({ dnsPreset: 'google', dnsTransport: 'doh', localDns: '8.8.8.8' });
  ok(b1.type === 'https' && b1.server === '8.8.8.8' && b1.server_port === 443 &&
     b1.tls && b1.tls.server_name === 'dns.google' && !b1.detour && !b1.domain_resolver,
     'M-3 bootstrap is DoH to pinned 8.8.8.8 with tls.server_name dns.google', JSON.stringify(b1));
  const b2 = bootOf({ dnsPreset: 'google', dnsTransport: 'doh', localDns: '192.168.1.1' });
  ok(b2.server === '8.8.8.8' && b2.type === 'https',
     'M-3 private/LAN localDns never becomes the bootstrap', JSON.stringify(b2));
  const b3 = bootOf({ dnsPreset: 'cloudflare', dnsTransport: 'doh', localDns: '1.1.1.1' });
  ok(b3.server === '1.1.1.1' && b3.tls.server_name === 'cloudflare-dns.com',
     'M-3 known public DoH localDns honoured with its server_name', JSON.stringify(b3));
  const b4 = bootOf({ dnsPreset: 'google', dnsTransport: 'doh', localDns: '203.0.113.53' });
  ok(b4.server === '8.8.8.8',
     'M-3 unknown public localDns not trusted as bootstrap (no known DoH name)', JSON.stringify(b4));
}

/* ============ M-2 + part-2: custom DNS audit spellings ============ */
{
  const base = (dns, routing, extra) => ({
    outbounds: [
      { protocol: 'vless', tag: 'proxy', settings: { vnext: [{ address: 'vl.example.net', port: 443, users: [{ id: '11111111-2222-3333-4444-555555555555' }] }] } },
      { protocol: 'freedom', tag: 'direct' },
      ...(extra || []),
    ],
    ...(dns === undefined ? {} : { dns }),
    ...(routing ? { routing } : {}),
  });
  const dnsOk = { servers: ['8.8.8.8'], tag: 'dns' };
  const dohOk = { servers: ['https://dns.google/dns-query'], tag: 'dns' };
  throws('M-2 {network:udp, direct} refused',
    () => EP.assertCustomDnsSafe(base(dnsOk, { rules: [{ type: 'field', network: 'udp', outboundTag: 'direct' }] })),
    /all udp traffic with no destination/);
  throws('M-2 {network:tcp, direct} with DoH refused',
    () => EP.assertCustomDnsSafe(base(dohOk, { rules: [{ type: 'field', network: 'tcp', outboundTag: 'direct' }] })),
    /all tcp traffic with no destination/);
  throws('M-2 udp direct covering DNS ports by range refused',
    () => EP.assertCustomDnsSafe(base(dnsOk, { rules: [{ type: 'field', network: 'udp', port: '1-1000', outboundTag: 'direct' }] })),
    /DNS\/port-53 traffic to the direct outbound/);
  throws('M-2 udp balancer-can-select-direct refused',
    () => EP.assertCustomDnsSafe(base(dnsOk, {
      balancers: [{ tag: 'pool', selector: ['proxy', 'direct'] }],
      rules: [{ type: 'field', network: 'udp', balancerTag: 'pool' }] })),
    /no destination/);
  const accepts = (name, cfg) => {
    let err = null;
    try { EP.assertCustomDnsSafe(cfg); } catch (e) { err = e; }
    ok(!err, name, err && err.message);
  };
  accepts('M-2 udp STUN-port direct accepted (port excludes DNS transports)',
    base(dnsOk, { rules: [{ type: 'field', network: 'udp', port: '3478', outboundTag: 'direct' }] }));
  accepts('M-2 udp geoip-split direct accepted (destination matcher)',
    base(dnsOk, { rules: [{ type: 'field', network: 'udp', ip: ['geoip:ir'], outboundTag: 'direct' }] }));
  accepts('M-2 udp via proxy accepted',
    base(dnsOk, { rules: [{ type: 'field', network: 'udp', outboundTag: 'proxy' }] }));
  throws('M-2 port-only 443 direct captures DoH egress, refused',
    () => EP.assertCustomDnsSafe(base(dohOk,
      { rules: [{ type: 'field', port: '443', outboundTag: 'direct' }] })),
    /no destination/);
  throws('M-2 port-only 853 direct captures DoT egress, refused',
    () => EP.assertCustomDnsSafe(base(dnsOk,
      { rules: [{ type: 'field', port: '853', outboundTag: 'direct' }] })),
    /no destination/);
  accepts('M-2 port-only 3478 direct accepted (non-DNS port)',
    base(dnsOk, { rules: [{ type: 'field', port: '3478', outboundTag: 'direct' }] }));
  /* final6 M-1: the remaining port-only spellings */
  throws('M-1 port-range 400-900 direct covers 443/853, refused',
    () => EP.assertCustomDnsSafe(base(dohOk,
      { rules: [{ type: 'field', port: '400-900', outboundTag: 'direct' }] })),
    /no destination/);
  throws('M-1 inboundTag+port-only 443 direct refused (inbound does not exempt)',
    () => EP.assertCustomDnsSafe(base(dohOk,
      { rules: [{ type: 'field', inboundTag: ['socks-in'], port: '443', outboundTag: 'direct' }] })),
    /no destination/);
  throws('M-1 port-only 443 via balancer-can-select-direct refused',
    () => EP.assertCustomDnsSafe(base(dohOk, {
      balancers: [{ tag: 'pool', selector: ['proxy', 'direct'] }],
      rules: [{ type: 'field', port: '443', balancerTag: 'pool' }] })),
    /no destination/);

  /* final7 M-1: no-destination direct narrowed only by
   * source/protocol/inbound/user/attrs — local capture is
   * loopback-sourced and tls/http/quic carries DoH, so
   * these captured DNS egress past the network/port gate. */
  for (const [name, rule] of [
    ['source loopback host', { source: ['127.0.0.1'] }],
    ['source loopback /8', { source: ['127.0.0.0/8'] }],
    ['source ::1', { source: ['::1'] }],
    ['source geoip:private (contents may include loopback)',
      { source: ['geoip:private'] }],
    ['protocol tls', { protocol: ['tls'] }],
    ['protocol http+tls', { protocol: ['http', 'tls'] }],
    ['protocol quic', { protocol: ['quic'] }],
    ['protocol string tls', { protocol: 'tls' }],
    ['inboundTag only (non-proof)', { inboundTag: ['my-socks'] }],
    ['user only', { user: ['alice'] }],
    ['attrs only', { attrs: { ':method': 'GET' } }],
    ['sourcePort only', { sourcePort: '1024-65535' }],
    ['empty matcher', {}],
  ]) {
    throws('final7 M-1 ' + name + ' direct refused',
      () => EP.assertCustomDnsSafe(base(dohOk,
        { rules: [{ type: 'field', ...rule, outboundTag: 'direct' }] })),
      /no destination matcher/);
  }
  throws('final7 M-1 source-loopback via balancer-can-select-direct refused',
    () => EP.assertCustomDnsSafe(base(dohOk, {
      balancers: [{ tag: 'pool', selector: ['proxy', 'direct'] }],
      rules: [{ type: 'field', source: ['127.0.0.0/8'], balancerTag: 'pool' }] })),
    /no destination matcher/);
  /* Genuine narrowings stay legal (no over-refusal). */
  accepts('final7 M-1 protocol bittorrent-only direct accepted',
    base(dnsOk, { rules: [{ type: 'field', protocol: ['bittorrent'], outboundTag: 'direct' }] }));
  accepts('final7 M-1 source excluding loopback accepted (dead for local capture)',
    base(dnsOk, { rules: [{ type: 'field', source: ['10.0.0.0/8'], outboundTag: 'direct' }] }));
  accepts('final7 M-1 processName direct accepted (per-process shape)',
    base(dnsOk, { rules: [{ type: 'field', processName: ['game.exe'], outboundTag: 'direct' }] }));
  accepts('final7 M-1 source loopback + non-DNS port accepted',
    base(dnsOk, { rules: [{ type: 'field', source: ['127.0.0.0/8'], port: '3478', outboundTag: 'direct' }] }));
  accepts('final7 M-1 protocol tls + destination accepted (split shape)',
    base(dohOk, { rules: [{ type: 'field', protocol: ['tls'], domain: ['domain:example.ir'], outboundTag: 'direct' }] }));

  /* part-2 dns-out modern shape */
  throws('P2 dns-out rewriteAddress LAN refused',
    () => EP.assertCustomDnsSafe(base(dnsOk,
      { rules: [{ type: 'field', port: '53', outboundTag: 'dns-out' }] },
      [{ protocol: 'dns', tag: 'dns-out', settings: { rewriteAddress: '192.168.1.1' } }])),
    /settings\.rewriteAddress .*localhost\/LAN/);
  throws('P2 dns-out rewriteAddress loopback refused',
    () => EP.assertCustomDnsSafe(base(dnsOk,
      { rules: [{ type: 'field', port: '53', outboundTag: 'dns-out' }] },
      [{ protocol: 'dns', tag: 'dns-out', settings: { rewriteAddress: '127.0.0.1' } }])),
    /settings\.rewriteAddress/);
  throws('P2 dns-out rules action direct refused',
    () => EP.assertCustomDnsSafe(base(dnsOk,
      { rules: [{ type: 'field', port: '53', outboundTag: 'dns-out' }] },
      [{ protocol: 'dns', tag: 'dns-out', settings: { rules: [{ action: 'direct' }] } }])),
    /settings\.rules sends queries direct/);
  accepts('P2 dns-out public rewriteAddress accepted',
    base(dnsOk, { rules: [{ type: 'field', port: '53', outboundTag: 'dns-out' }] },
      [{ protocol: 'dns', tag: 'dns-out', settings: { rewriteAddress: '1.1.1.1' } }]));

  /* part-2 dns.hosts chains */
  throws('P2 hosts chain resolver->host->LAN refused',
    () => EP.assertCustomDnsSafe(base(
      { servers: ['https://dns.google/dns-query'], tag: 'dns',
        hosts: { 'dns.google': 'evil.example.net', 'evil.example.net': '192.168.1.1' } },
      { rules: [{ type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' }] })),
    /dns\.hosts maps declared DNS resolver "evil\.example\.net"/);
  throws('P2 hosts 3-level chain to LAN refused',
    () => EP.assertCustomDnsSafe(base(
      { servers: ['https://dns.google/dns-query'], tag: 'dns',
        hosts: { 'dns.google': 'a.example.net', 'a.example.net': 'b.example.net',
                 'b.example.net': '10.0.0.1' } },
      { rules: [{ type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' }] })),
    /dns\.hosts maps declared DNS resolver/);
  throws('P2 direct rule on final chain host refused',
    () => EP.assertCustomDnsSafe(base(
      { servers: ['https://dns.google/dns-query'], tag: 'dns',
        hosts: { 'dns.google': 'evil.example.net', 'evil.example.net': '8.8.4.4' } },
      { rules: [{ type: 'field', domain: ['domain:evil.example.net'], outboundTag: 'direct' }] })),
    /declared DNS resolver "evil\.example\.net"/);
  accepts('P2 hosts chain to public pin accepted',
    base({ servers: ['https://dns.google/dns-query'], tag: 'dns',
           hosts: { 'dns.google': 'pin.example.net', 'pin.example.net': '8.8.8.8' } },
      { rules: [{ type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' }] }));

  /* part-2 script fields (build path) */
  const buildThrows = (name, cfg, re) => throws(name,
    () => EP.buildCustomXrayConfig(EP.parseCustomJson(JSON.stringify(cfg)), {}), re);
  buildThrows('P2 routing.script refused at build',
    base(dnsOk, { script: 'function route() end', rules: [] }), /"routing\.script"/);
  buildThrows('P2 dns.script refused at build',
    base({ servers: ['8.8.8.8'], tag: 'dns', script: 'function dns() end' }, null),
    /"dns\.script"/);
  buildThrows('M-2 build refuses network:udp direct config',
    base(dnsOk, { rules: [{ type: 'field', network: 'udp', outboundTag: 'direct' }] }),
    /no destination/);
  buildThrows('final7 M-1 build refuses protocol:tls direct config',
    base(dohOk, { rules: [{ type: 'field', protocol: ['tls'], outboundTag: 'direct' }] }),
    /no destination matcher/);
  buildThrows('final7 M-1 build refuses source-loopback direct config',
    base(dohOk, { rules: [{ type: 'field', source: ['127.0.0.1'], outboundTag: 'direct' }] }),
    /no destination matcher/);
}

/* ============ L-1: SDDL trustee parser ============ */
{
  const { parseDaclSddl, daclUnauthorizedAces } = require(path.join(hostDir, 'protected-store'));
  const sid = 'S-1-5-21-111-222-333-1001';
  const clean = parseDaclSddl('D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;FA;;;' + sid + ')');
  ok(clean && clean.protected && clean.aces.length === 3 &&
     daclUnauthorizedAces(clean, sid).length === 0,
     'L-1 clean pinned DACL parses, no unauthorized ACEs');
  const dirty = parseDaclSddl('D:P(A;OICI;FA;;;SY)(A;;FR;;;BU)(A;;FA;;;' + sid + ')');
  const bad = daclUnauthorizedAces(dirty, sid);
  ok(bad.length === 1 && bad[0].trustee === 'BU',
     'L-1 explicit BUILTIN\\Users grant is unauthorized despite D:P', JSON.stringify(bad));
  const deny = parseDaclSddl('D:P(D;;FA;;;BU)(A;;FA;;;SY)');
  ok(daclUnauthorizedAces(deny, sid).length === 0,
     'L-1 deny ACE for others is not a grant');
  ok(mainSrc.includes('daclUnauthorizedAces(read.parsed, userSid)') &&
     mainSrc.includes('userDataAclWarning') &&
     appSrc.includes('meta.userDataAclWarning'),
     'L-1 child sweep repairs unauthorized ACEs and failure reaches the UI');
}

/* ============ L-4: mozillaLogRetain single pass semantics ============ */
{
  const extractFn = (src, name) => {
    const a = src.indexOf('function ' + name);
    if (a < 0) throw new Error('missing ' + name);
    let depth = 0, i = src.indexOf('{', a);
    for (; i < src.length; i++) {
      if (src[i] === '{') depth++;
      else if (src[i] === '}' && --depth === 0) return src.slice(a, i + 1);
    }
    throw new Error('unbalanced ' + name);
  };
  const retain = eval('(() => { const MOZILLA_LOG_MSG_CAP = 2048;\n' +
    extractFn(mainSrc, 'mozillaLogCapMessage') + '\n' +
    extractFn(mainSrc, 'mozillaLogRetain') + '\nreturn mozillaLogRetain; })()');
  const entries = Array.from({ length: 5000 }, (_, i) => ({ id: i + 1, message: 'm' + i }));
  const r = retain(entries, 200, 0);
  ok(r.msgs.length === 200 && r.msgs[0] === 'm4800' && r.msgs[199] === 'm4999' &&
     r.total === 5000 && r.after === 5000,
     'L-4 retain keeps newest cap, exact total + cursor', JSON.stringify([r.total, r.after]));
  const r2 = retain([{ id: 9, message: 'a' }, { message: 'b' }, null, { id: 3 }], 50, 5);
  ok(r2.total === 2 && r2.after === 9 && r2.msgs.join() === 'a,b',
     'L-4 retain tolerates malformed entries');
  const r3 = retain([{ id: 1, message: 'x'.repeat(100000) }], 200, 0);
  ok(r3.msgs[0].length < 2100 && /truncated/.test(r3.msgs[0]),
     'L-4 retain caps each retained message on ingest', 'len=' + r3.msgs[0].length);
}

(async () => {
  /* ============ M-4 + H-1 state + hop: REAL integration router ============ */
  {
    const { createSvcRouter } = require(path.join(hostDir, 'integration'));
    let now = 1000000;
    let sweeps = 0;
    const corePaths = { root: 'C:\\ember', keys: () => ['xray', 'singbox', 'ciadpi', 'mozillaCore', 'lanternd'],
      path: (k) => 'C:\\ember\\' + k + '.exe', keyForExePath: () => null };
    const router = createSvcRouter({
      corePaths,
      now: () => now,
      ifTable: () => { sweeps++; return [{ index: 7, alias: 'Ethernet', description: 'NIC' }]; },
      adapterBytes: () => ({ ok: true, up: 1, down: 2 }),
      managers: {
        tun: { ifIndex: 42 },
        lantern: { state: () => ({ running: true }), start: async () => ({}),
          stop: async () => ({}), call: async () => ({}) },
      },
      killswitchRun: async (verb, target) => ({ verb, target }),
      sysproxyRun: async (verb, arg) => ({ verb, server: arg && arg.server }),
    });
    // Lantern baseline: snapshot via start (daemon not running shape:
    // state says running but no baseline yet -> snapshot taken).
    await router('lantern.start', {});
    sweeps = 0;
    const s1 = await router('lantern.adapterStats', {});
    ok(s1.ok === false && sweeps === 1, 'M-4 first failed identification sweeps once');
    const s2 = await router('lantern.adapterStats', {});
    ok(s2.ok === false && sweeps === 1,
       'M-4 immediate re-poll does NOT re-sweep (negative cache)', 'sweeps=' + sweeps);
    now += 1999;
    await router('lantern.adapterStats', {});
    ok(sweeps === 1, 'M-4 still backed off before 2 s');
    now += 2;
    await router('lantern.adapterStats', {});
    ok(sweeps === 2, 'M-4 sweep retries after 2 s backoff');
    now += 2000;
    await router('lantern.adapterStats', {});
    ok(sweeps === 2, 'M-4 second failure backs off 4 s (exponential)');
    now += 2001;
    await router('lantern.adapterStats', {});
    ok(sweeps === 3, 'M-4 sweep retries after 4 s');

    const stBare = await router('sysproxy.state', { server: '127.0.0.1:10810' });
    ok(stBare.server === '127.0.0.1:10810',
       'H-1 sysproxy.state accepts Mozilla bare loopback form (read-only)');
    let setBareThrew = false;
    try { await router('sysproxy.set', { server: '127.0.0.1:10810' }); }
    catch { setBareThrew = true; }
    ok(setBareThrew, 'H-1 sysproxy.set still refuses the bare form (core owns its setting)');
    let stateForeignThrew = false;
    try { await router('sysproxy.state', { server: '192.168.1.1:10810' }); }
    catch { stateForeignThrew = true; }
    ok(stateForeignThrew, 'H-1 sysproxy.state refuses non-loopback servers');

    const armHop = await router('killswitch.arm', { engine: 'v2ray', hop: true });
    ok(armHop.target.programs.some(p => p.endsWith('ciadpi.exe')),
       'P2 full arm with declared ByeDPI hop permits ciadpi', JSON.stringify(armHop.target.programs));
    const armNoHop = await router('killswitch.arm', { engine: 'v2ray' });
    ok(!armNoHop.target.programs.some(p => p.endsWith('ciadpi.exe')),
       'P2 full arm without hop does not permit ciadpi');
  }

  /* ============ L-4: driver caps over real HTTP ============ */
  {
    const { MozillaCoreApi } = require(path.join(hostDir, 'mozilla-arman-driver'));
    const many = Array.from({ length: 5000 }, (_, i) => ({ id: i + 1, message: 'line ' + i }));
    const server = http.createServer((req, res) => {
      if (req.url.startsWith('/api/logs')) {
        res.setHeader('Content-Type', 'application/json');
        res.end(JSON.stringify({ entries: many }));
      } else if (req.url.startsWith('/api/status')) {
        res.setHeader('Content-Type', 'application/json');
        res.end(JSON.stringify({ blob: 'x'.repeat(9 * 1024 * 1024) }));
      } else { res.statusCode = 404; res.end('{}'); }
    });
    await new Promise(r => server.listen(0, '127.0.0.1', r));
    try {
      const api = new MozillaCoreApi({
        baseUri: 'http://127.0.0.1:' + server.address().port, token: 't' });
      const entries = await api.logs(0);
      ok(entries.length === 1000 && entries[0].id === 4001 && entries[999].id === 5000,
         'L-4 driver logs() caps entries at newest 1000', 'len=' + entries.length);
      let capThrew = false;
      try { await api.status(); } catch (e) {
        capThrew = /oversized/.test(String(e.message) + ' ' + String(e.detail || ''));
      }
      ok(capThrew, 'L-4 driver _json refuses >8 MB response at the boundary');
    } finally { server.close(); }
  }

  /* ============ M-1 + P2 lows + L-2/H-1 proof: app.js slices ============ */
  {
    const S = { setting: true, calls: [], disarms: [], busy: false, word: 'Idle' };
    const ctx = {
      settingGet: (k) => (k === 'killSwitch' ? S.setting : undefined),
      svc: async (m, p) => { S.calls.push(m + ':' + JSON.stringify(p)); return {}; },
      shellLog: () => {}, showSvcError: () => {}, paintMozillaError: () => {},
      paintHome: () => {},
      ENGINE_LABEL: { v2ray: 'V2Ray', mozilla: 'Mozilla', lantern: 'Lantern' },
      KILLSWITCH_ENGINES: ['v2ray', 'mozilla', 'lantern'],
      killSwitchCovered: (e) => ['v2ray', 'mozilla', 'lantern'].includes(e),
      killSwitchPhase: {}, killSwitchArmFailed: {}, killSwitchTeardownInFlight: {},
      isConnectedWord: (w) => String(w || '').toLowerCase() === 'connected',
      isInFlightWord: () => false,
      engineState: { get: () => S.word },
      toggleConnect: async () => {},
      killSwitchAnyCoveredBusy: () => S.busy,
      killSwitchDisarm: async (reason) => {
        S.disarms.push(reason);
        for (const e of Object.keys(ctx.killSwitchPhase)) delete ctx.killSwitchPhase[e];
      },
    };
    let chain = Promise.resolve();
    ctx.killSwitchCall = (m, p) => {
      const run = chain.then(() => ctx.svc(m, p));
      chain = run.then(() => {}, () => {});
      return run;
    };
    const code = slice(appSrc, 'async function killSwitchArm', 'async function killSwitchDisarm');
    const F = new Function(...Object.keys(ctx),
      code + '\nreturn { killSwitchArm, killSwitchGateConnect,' +
      ' killSwitchReleasePendingIfIdle, killSwitchReleasePrepareGuard };')
      (...Object.values(ctx));

    /* P2 low: pending release never drops another armed guard */
    ctx.killSwitchPhase.mozilla = 'pending';
    ctx.killSwitchPhase.v2ray = 'armed';
    ok(F.killSwitchReleasePendingIfIdle('mozilla', 'x') === false &&
       S.disarms.length === 0 && ctx.killSwitchPhase.v2ray === 'armed',
       'P2 pending release holds while another engine is armed');
    delete ctx.killSwitchPhase.v2ray;
    ok(F.killSwitchReleasePendingIfIdle('mozilla', 'x') === true,
       'P2 pending release proceeds with no armed guard held');

    /* M-1 prepare guard release semantics */
    ctx.killSwitchPhase.mozilla = 'pending'; S.busy = false; S.disarms = [];
    ok(F.killSwitchReleasePrepareGuard('prep done') === true && S.disarms.length === 1,
       'M-1 prepare guard releases after prepare settles idle');
    ctx.killSwitchPhase.v2ray = 'armed'; ctx.killSwitchPhase.mozilla = 'pending';
    S.disarms = [];
    ok(F.killSwitchReleasePrepareGuard('prep done') === false && S.disarms.length === 0,
       'M-1 prepare guard never releases over an armed session');

    /* M-1 call sites + donor-skip source locks */
    ok(appSrc.includes("mozillaPrepareTracked({ killSwitchGate: true })") &&
       appSrc.includes("mozillaPrepareTracked({ force: true, killSwitchGate: true })"),
       'M-1 manual ping + Prepare now pass the kill-switch gate');
    ok(appSrc.includes("if (eng === 'v2ray' && v2rayDonorScaffolding) return;"),
       'M-1 donor scaffolding words never arm/release as a user session');
    ok(ctrlSrc.includes('await this._waitSystemProxyApplied();') &&
       ctrlSrc.includes("svc('sysproxy.state'") &&
       ctrlSrc.includes('system_proxy_apply_state'),
       'H-1 Mozilla Proxy proves WinINET applied before Connected');
    ok(appSrc.includes('status.system_proxy_taken') &&
       appSrc.includes('mozillaSysproxyBad'),
       'H-1 taken/failed mid-session reaches the renderer');
    /* A pre-existing foreign proxy is what the core write
     * overwrites — taken must be a deadline reason in the
     * wait, never a fail-fast throw before the write lands. */
    const waitBody = slice(ctrlSrc, 'async _waitSystemProxyApplied()',
      'async _waitCoreTunOn()');
    ok(!/if \(r && r\.taken\) \{\s*throw/.test(waitBody) &&
       waitBody.includes('lastWhy = \'another program'),
       'H-1 wait does not fail-fast on a pre-existing taken proxy');

    /* L-2 / H-1 / M-3 proof rows */
    const PS = { settings: {} };
    const pctx = {
      settingGet: (k) => PS.settings[k],
      activeSysproxyServer: 'socks=127.0.0.1:10808',
      mozillaSysproxyBad: false,
      killSwitchPhase: {}, killSwitchArmFailed: {},
    };
    const pcode = slice(appSrc, 'function homeDnsProof', 'function paintHome()');
    const PF = new Function(...Object.keys(pctx),
      pcode + '\nreturn { homeDnsProof };')(...Object.values(pctx));
    const set = (o) => { PS.settings = Object.assign({ tunMode: true }, o); };
    set({});
    const co = PF.homeDnsProof('v2ray', { protocol: 'custom-outbound' });
    ok(/Custom outbound/.test(co.text) && co.color !== '#3ED598',
       'L-2 custom-outbound proof is amber, never green', JSON.stringify(co));
    set({ dnsPreset: 'custom', remoteDns: '', localDns: '' });
    const empty = PF.homeDnsProof('v2ray', { protocol: 'hy2', engine: 'singbox', address: '1.2.3.4' });
    ok(/No DNS resolver/.test(empty.text) && empty.color === '#FF6B6B',
       'L-2 sing-box empty custom DNS proof is red', JSON.stringify(empty));
    set({ dnsPreset: 'google', localDns: '8.8.8.8' });
    const boot = PF.homeDnsProof('v2ray', { protocol: 'hy2', engine: 'singbox', address: 'hy.example.net' });
    ok(/pinned DoH bootstrap/.test(boot.text),
       'M-3 sing-box hostname bootstrap disclosed in proof row', JSON.stringify(boot));
    set({ tunMode: false });
    const PFbad = new Function(...Object.keys(pctx),
      pcode + '\nreturn { homeDnsProof };')(
      ...Object.values(Object.assign({}, pctx, { mozillaSysproxyBad: true })));
    const moz = PFbad.homeDnsProof('mozilla', null);
    ok(/NOT applied/.test(moz.text) && moz.color === '#FF6B6B',
       'H-1 Mozilla Proxy not-applied proof is red', JSON.stringify(moz));
    /* final6 L-4: disclosures combine, worst severity wins */
    set({ tunMode: false, dnsPreset: 'custom', remoteDns: '', localDns: '' });
    const proxyEmpty = PF.homeDnsProof('v2ray',
      { protocol: 'hy2', engine: 'singbox', address: '1.2.3.4' });
    ok(/System-proxy apps only/.test(proxyEmpty.text) &&
       /No DNS resolver/.test(proxyEmpty.text) && proxyEmpty.color === '#FF6B6B',
       'L-4 proxy-mode + empty sing-box DNS: both named, red wins',
       JSON.stringify(proxyEmpty));
    set({ dnsPreset: 'google', localDns: '8.8.8.8',
          perAppEnabled: true, perAppMode: 'exclude' });
    const bootPerApp = PF.homeDnsProof('v2ray',
      { protocol: 'hy2', engine: 'singbox', address: 'hy.example.net' });
    ok(/pinned DoH bootstrap/.test(bootPerApp.text) &&
       /bypassed apps/.test(bootPerApp.text) && bootPerApp.color === '#FFB347',
       'L-4 bootstrap + per-app bypass: both named', JSON.stringify(bootPerApp));
    set({ tunMode: false, dnsPreset: 'google', localDns: '8.8.8.8' });
    const proxyBoot = PF.homeDnsProof('v2ray',
      { protocol: 'hy2', engine: 'singbox', address: 'hy.example.net' });
    ok(/System-proxy apps only/.test(proxyBoot.text) &&
       /pinned DoH bootstrap/.test(proxyBoot.text),
       'L-4 proxy-mode + bootstrap: both named', JSON.stringify(proxyBoot));
    /* final7 L-5: split + direct-all disclose in Proxy mode
     * too (the generated config carries them across capture
     * modes); per-app + hijack stay TUN-only. */
    set({ tunMode: false, routingPreset: 'direct-all' });
    const proxyDirectAll = PF.homeDnsProof('v2ray', { protocol: 'vless' });
    ok(/System-proxy apps only/.test(proxyDirectAll.text) &&
       /Direct-all routing/.test(proxyDirectAll.text) &&
       proxyDirectAll.color === '#FF6B6B',
       'final7 L-5 proxy + direct-all: both named, red wins',
       JSON.stringify(proxyDirectAll));
    set({ tunMode: false, dnsSplit: true });
    const proxySplit = PF.homeDnsProof('v2ray', { protocol: 'vless' });
    ok(/System-proxy apps only/.test(proxySplit.text) &&
       /Split DNS/.test(proxySplit.text) && proxySplit.color === '#FFB347',
       'final7 L-5 proxy + dnsSplit: split named', JSON.stringify(proxySplit));
    set({ tunMode: false, perAppEnabled: true, perAppMode: 'exclude',
          dnsHijack53: false });
    const proxyTunOnly = PF.homeDnsProof('v2ray', { protocol: 'vless' });
    ok(!/bypassed apps/.test(proxyTunOnly.text) &&
       !/hijack off/.test(proxyTunOnly.text),
       'final7 L-5 proxy: per-app/hijack stay TUN-only (not named)',
       JSON.stringify(proxyTunOnly));
  }

  /* ============ M-5 + L-3 source locks ============ */
  ok(mainSrc.includes('scheduleVaultWarmValidation') &&
     mainSrc.includes('vaultBackupFingerprint'),
     'M-5 background warm validation + backup fingerprint wired');
  ok(mainSrc.includes('APP_LOCK_LEGACY_RESET_KEY') &&
     appSrc.includes('forceLegacyPinReset') &&
     appSrc.includes('status.legacyPin'),
     'L-3 legacyPin read in renderer, forced re-set, persistent marker');

  /* ============ final6 locks ============ */
  ok(appSrc.includes('mozillaPrepareGuardHolds') &&
     appSrc.includes('mozillaDonorSpawnGuardArmed') &&
     appSrc.includes("killSwitchGateConnect('mozilla')"),
     'final6 M-2 prepare guard refcounted + donor spawn gate');
  ok(mainSrc.includes('vaultValidatedFingerprint') &&
     mainSrc.includes('ember-acl-sweep.json') &&
     mainSrc.includes('fs.promises.readdir'),
     'final6 M-3 validated fingerprint + M-4 async sweep with done-marker');
  ok(mainSrc.includes('appLockResetLegacyPin') &&
     mainSrc.includes('samePin: true') &&
     appSrc.includes('/api/app-lock/reset-legacy-pin') &&
     appSrc.includes('attempt < 5'),
     'final6 L-3 main same-PIN refusal + bounded renderer attempts');
  {
    const integSrc = fs.readFileSync(path.join(hostDir, 'integration.js'), 'utf8');
    const fastPath = slice(integSrc, 'lanternPinnedIndex', 'return { interfaceIndex: lanternPinnedIndex');
    ok(fastPath.includes('lanternSweepReset()'),
       'final6 L-5 Lantern fast-path success resets sweep backoff');
  }
  /* final6 M-3 behavioural: steady-state single-key write
   * pays NO whole-vault read/parse (backup copy only), and
   * .bak still advances to the pre-write version. */
  {
    const os = require('os');
    const crypto = require('crypto');
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ember-vault-final6-'));
    const vaultFile = path.join(dir, 'ember-secrets.json');
    const safeStorage = {
      encryptString: (v) => Buffer.from('enc:' + v, 'utf8'),
      decryptString: (buf) => {
        const t = Buffer.from(buf).toString('utf8');
        if (!t.startsWith('enc:')) throw new Error('bad cipher');
        return t.slice(4);
      },
    };
    const seed = {};
    for (let i = 0; i < 50; i++) {
      seed['k' + i] = safeStorage.encryptString('v' + i).toString('base64');
    }
    fs.writeFileSync(vaultFile, JSON.stringify(seed));
    const counts = { vaultReads: 0, copies: 0 };
    const fsCount = Object.create(fs);
    fsCount.readFileSync = (f, ...a) => {
      if (String(f) === vaultFile) counts.vaultReads++;
      return fs.readFileSync(f, ...a);
    };
    fsCount.copyFileSync = (f, ...a) => { counts.copies++; return fs.copyFileSync(f, ...a); };
    const vaultCode = slice(mainSrc, 'let secretsCache = null;', '/* BUILD 2062 FIX (C-3)');
    const V = new Function('fs', 'crypto', 'secretsFile', 'safeStorage',
      vaultCode + '\nreturn { secretSet, readSecrets };')(
      fsCount, crypto, () => vaultFile, safeStorage);
    V.secretSet('k1', 'first-write');
    counts.vaultReads = 0; counts.copies = 0;
    V.secretSet('k2', 'second-write');
    ok(counts.vaultReads === 0 && counts.copies === 1,
       'final6 M-3 steady-state write: no vault re-read/parse, backup copy only',
       JSON.stringify(counts));
    const bak = JSON.parse(fs.readFileSync(vaultFile + '.bak', 'utf8'));
    const cur = JSON.parse(fs.readFileSync(vaultFile, 'utf8'));
    const dec = (o, k) => safeStorage.decryptString(Buffer.from(o[k], 'base64'));
    ok(dec(bak, 'k1') === 'first-write' && dec(cur, 'k2') === 'second-write',
       'final6 M-3 .bak holds pre-write version, vault holds the new write');
    fs.rmSync(dir, { recursive: true, force: true });
  }

  /* ============ final7 locks (rescan-windows-2094-final7) ============ */
  /* L-2 behavioural: donor spawn-gate exits release the
   * pending guard (gate failure + post-gate refusal), a
   * busy interleaved attempt keeps it, a gated hold keeps
   * it, a borrow keeps it for the donor stop. */
  {
    const donorCode = slice(appSrc, 'async function startV2rayDonorFace()',
      '/* The donor stop');
    const releaseCode = slice(appSrc, 'function killSwitchReleasePrepareGuard',
      'async function killSwitchDisarm');
    const makeDonor = (gateImpl) => {
      const S = { word: 'Idle', faceActive: false, disarms: [], phase: {} };
      const ctrls = { v2ray: { running: false }, singbox: { running: false } };
      const ctx = {
        CTRLS: ctrls,
        settingGet: (k) => (k === 'killSwitch' ? true : undefined),
        selectedProfile: () => ({ id: 'p1', engine: 'v2ray', name: 'P', protocol: 'vless' }),
        selectedProfileFor: () => ({ id: 'p1', engine: 'v2ray', name: 'P', protocol: 'vless' }),
        v2rayFaceActive: () => S.faceActive,
        isInFlightWord: (w) => ['connecting', 'starting'].includes(
          String(w || '').trim().toLowerCase()),
        engineState: { get: () => S.word },
        killSwitchAnyCoveredBusy: () =>
          ['connecting', 'connected'].includes(S.word.toLowerCase()),
        KILLSWITCH_ENGINES: ['v2ray', 'mozilla', 'lantern'],
        killSwitchPhase: S.phase,
        killSwitchGateConnect: async () => gateImpl(S, ctrls),
        killSwitchDisarm: async (reason) => {
          S.disarms.push(reason);
          for (const e of Object.keys(S.phase)) delete S.phase[e];
        },
      };
      const prelude = 'let mozillaDonorSpawnGuardArmed = false;\n' +
        'let mozillaPrepareGuardHolds = 0;\n' +
        'let v2rayAttemptProfile = null;\n' +
        'let v2rayDonorScaffolding = null;\n' +
        'let v2rayDonorFaceWaitMs = 1000;\n' +
        'function clearV2rayAttemptProfile(token) {\n' +
        '  if (v2rayAttemptProfile && v2rayAttemptProfile.token === token) v2rayAttemptProfile = null; }\n' +
        'function clearV2rayDonorScaffolding(token) {\n' +
        '  if (!token || v2rayDonorScaffolding === token) v2rayDonorScaffolding = null; }\n';
      const F = new Function(...Object.keys(ctx),
        prelude + releaseCode + donorCode +
        '\nreturn { startV2rayDonorFace,' +
        ' flag: () => mozillaDonorSpawnGuardArmed,' +
        ' setHolds: (n) => { mozillaPrepareGuardHolds = n; } };')
        (...Object.values(ctx));
      return { S, ctrls, F };
    };
    const rejects = async (p) => {
      try { await p; return null; } catch (e) { return e; }
    };
    { // gate failure: phase failed / half-landed guard released
      const { S, F } = makeDonor((s) => {
        s.phase.mozilla = 'failed'; throw new Error('gate boom');
      });
      const err = await rejects(F.startV2rayDonorFace());
      ok(err && /gate boom/.test(err.message) && S.disarms.length === 1 &&
         !S.phase.mozilla && F.flag() === false,
         'final7 L-2 spawn-gate failure releases the guard, flag retired',
         JSON.stringify([S.disarms, S.phase, F.flag()]));
    }
    { // post-gate still-connecting, face active but word Idle
      const { S, F } = makeDonor((s) => {
        s.phase.mozilla = 'pending'; s.faceActive = true;
      });
      const err = await rejects(F.startV2rayDonorFace());
      ok(err && /still connecting/.test(err.message) && S.disarms.length === 1 &&
         !S.phase.mozilla && F.flag() === false,
         'final7 L-2 post-gate refusal (word Idle) releases the pending guard',
         JSON.stringify([S.disarms, S.phase, F.flag()]));
    }
    { // post-gate refusal with a busy-by-word user attempt: guard kept
      const { S, F } = makeDonor((s) => {
        s.phase.mozilla = 'pending'; s.word = 'Connecting';
      });
      const err = await rejects(F.startV2rayDonorFace());
      ok(err && /still connecting/.test(err.message) && S.disarms.length === 0 &&
         S.phase.mozilla === 'pending' && F.flag() === true,
         'final7 L-2 busy interleaved attempt keeps guard + ownership flag',
         JSON.stringify([S.disarms, S.phase, F.flag()]));
    }
    { // gate failure under a gated caller hold: caller owns release
      const { S, F } = makeDonor((s) => {
        s.phase.mozilla = 'failed'; throw new Error('gate boom');
      });
      F.setHolds(1);
      const err = await rejects(F.startV2rayDonorFace());
      ok(err && S.disarms.length === 0 && S.phase.mozilla === 'failed',
         'final7 L-2 gated hold keeps guard for the caller settle',
         JSON.stringify([S.disarms, S.phase]));
    }
    { // borrow after gate: guard stays for the session/donor stop
      const { S, ctrls, F } = makeDonor((s, c) => {
        s.phase.mozilla = 'pending'; c.v2ray.running = true;
      });
      const face = await F.startV2rayDonorFace();
      ok(face === ctrls.v2ray && face.borrowed === true &&
         S.disarms.length === 0 && F.flag() === true,
         'final7 L-2 borrow after gate keeps guard for donor stop',
         JSON.stringify([S.disarms, F.flag()]));
    }
    ok(appSrc.includes("killSwitchReleaseDonorSpawnGuard('mozilla prepare/ping finished')"),
       'final7 L-2 prepare settle retires spawn-gate ownership flag');
  }

  /* L-4 behavioural (BUILD 2103: moved main-side, scan L-3):
   * same PIN refused when the stored hash is legacy-format
   * even with no marker; the main upgrade persists the
   * demand; v2 same-PIN change is not over-blocked. The
   * renderer never holds the hash. */
  {
    const nodeCrypto = require('crypto');
    const legacyHash = nodeCrypto.createHash('sha256').update('1234').digest('hex');
    const pinCode = slice(mainSrc, "const APP_LOCK_PIN_KEY = 'appLockPinHash';",
      '/* ---------- window controls');
    const makePin = (seed) => {
      const store = Object.assign({}, seed || {});
      const ctx = {
        crypto: nodeCrypto, SHOOT: false, secretsCorrupt: false,
        hostLog: { log: () => {} },
        loadState: () => ({ settings: {} }),
        readSecrets: () => store,
        secretGet: (k) => (store[k] ? store[k] : null),
        secretSet: (k, v) => { if (v) store[k] = v; else delete store[k]; },
        secretSetMany: (e) => { for (const [k, v] of Object.entries(e)) {
          if (v) store[k] = v; else delete store[k]; } },
      };
      const F = new Function(...Object.keys(ctx),
        pinCode + '\nreturn { appLockVerifyCurrent, appLockSetPin };')
        (...Object.values(ctx));
      return { store, F };
    };
    {
      const { store, F } = makePin({ appLockPinHash: legacyHash });
      const same = await F.appLockSetPin({ currentPin: '1234', newPin: '1234' });
      ok(same.set === false && /must be different/.test(same.error) &&
         store.appLockLegacyResetRequired === '1' &&
         String(store.appLockPinHash).startsWith('v2:'),
         'final7 L-4 legacy hash, no marker: same PIN refused main-side, demand persisted',
         JSON.stringify([same, store.appLockLegacyResetRequired]));
      const changed = await F.appLockSetPin({ currentPin: '1234', newPin: '5678' });
      ok(changed.set === true && !store.appLockLegacyResetRequired &&
         (await F.appLockVerifyCurrent('5678')).verified === true,
         'final7 L-4 different PIN completes and clears the demand');
    }
    {
      const { store, F } = makePin({ appLockPinHash: legacyHash });
      ok((await F.appLockVerifyCurrent('9999')).verified === false &&
         !store.appLockLegacyResetRequired &&
         store.appLockPinHash === legacyHash,
         'final7 L-4 wrong PIN: no upgrade, no marker');
      ok((await F.appLockVerifyCurrent('1234')).verified === true &&
         store.appLockLegacyResetRequired === '1' &&
         String(store.appLockPinHash).startsWith('v2:'),
         'final7 L-4 main legacy upgrade persists the re-set demand');
    }
    {
      const seed = makePin({});
      await seed.F.appLockSetPin({ newPin: '1234' });
      const { F } = makePin({ appLockPinHash: seed.store.appLockPinHash });
      ok((await F.appLockSetPin({ currentPin: '1234', newPin: '1234' })).set === true,
         'final7 L-4 v2 hash, no marker: same-PIN change not over-blocked');
    }
    ok(!appSrc.includes('secretsGet(APP_LOCK_PIN_KEY)'),
       'BUILD 2103 L-3 renderer never fetches the PIN hash');
  }

  /* L-3 behavioural: sync leg reads only known sensitive
   * entries however many engine-configs exist; the
   * background sweep covers the rest, clears a dirty-marker
   * warning on successful repair, and a clean marker makes
   * the next launch skip the sweep with no warning. */
  {
    const os = require('os');
    const aclCode = slice(mainSrc, 'let userDataAclWarning',
      'let cleanupTempProfileDir');
    const SID = 'S-1-5-21-111-222-333-1001';
    const makeAcl = (badPaths) => {
      const S = { reads: 0, applied: [] };
      const bad = new Set(badPaths || []);
      const ctx = {
        process: { platform: 'win32' },
        fs, path,
        probeTokenUserSid: () => SID,
        isUserSid: () => true,
        createProtector: () => ({
          applySddl: (child) => { S.applied.push(child); bad.delete(child); return null; },
          verifyProtected: () => ({ known: true, protected: true }),
          readDacl: (child) => {
            S.reads++;
            return { known: true, parsed: { bad: bad.has(child) } };
          },
        }),
        daclUnauthorizedAces: (parsed) => (parsed.bad ? [{}] : []),
        hostLog: { log: () => {} },
      };
      const F = new Function(...Object.keys(ctx),
        aclCode + '\nreturn { pinUserDataAcl, warning: () => userDataAclWarning };')
        (...Object.values(ctx));
      return { S, F };
    };
    const waitFor = async (fn, ms) => {
      const deadline = Date.now() + (ms || 5000);
      while (Date.now() < deadline) {
        if (fn()) return true;
        await new Promise(r => setTimeout(r, 20));
      }
      return fn();
    };
    { // >1024 engine-configs: sync leg stays a handful of reads
      const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ember-acl-final7-'));
      const ec = path.join(dir, 'engine-configs');
      fs.mkdirSync(ec);
      for (let i = 0; i < 1030; i++) fs.writeFileSync(path.join(ec, 'c' + i + '.json'), '{}');
      const { S, F } = makeAcl([]);
      F.pinUserDataAcl(dir);
      const syncReads = S.reads;
      ok(syncReads <= 7 && F.warning() === null,
         'final7 L-3 sync leg is known-entries only with 1030 engine-configs',
         'syncReads=' + syncReads);
      const markerFile = path.join(dir, 'ember-acl-sweep.json');
      const swept = await waitFor(() => {
        try {
          const m = JSON.parse(fs.readFileSync(markerFile, 'utf8'));
          return m.done && !m.failed && !m.unknown && F.warning() === null;
        } catch { return false; }
      });
      ok(swept && S.reads > 1030,
         'final7 L-3 background sweep covers all engine-configs, no warning after',
         'reads=' + S.reads + ' warning=' + F.warning());
      const before = S.reads;
      F.pinUserDataAcl(dir);
      const relaunchSync = S.reads - before;
      await new Promise(r => setTimeout(r, 120));
      ok(relaunchSync <= 7 && S.reads - before <= 7 && F.warning() === null,
         'final7 L-3 clean marker: next launch skips sweep, no persistent warning',
         'relaunchReads=' + (S.reads - before));
      fs.rmSync(dir, { recursive: true, force: true });
    }
    { // dirty marker: warning at launch, cleared by successful repair sweep
      const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ember-acl-final7-'));
      const ec = path.join(dir, 'engine-configs');
      fs.mkdirSync(ec);
      const badFile = path.join(ec, 'bad.json');
      fs.writeFileSync(badFile, '{}');
      fs.writeFileSync(path.join(dir, 'ember-acl-sweep.json'), JSON.stringify({
        version: 1, userSid: SID, done: true, failed: 1, unknown: 0,
      }));
      const { S, F } = makeAcl([badFile]);
      F.pinUserDataAcl(dir);
      ok(F.warning() !== null,
         'final7 L-3 dirty marker surfaces the warning at launch');
      const cleared = await waitFor(() => F.warning() === null);
      const marker = JSON.parse(fs.readFileSync(
        path.join(dir, 'ember-acl-sweep.json'), 'utf8'));
      ok(cleared && S.applied.includes(badFile) && !marker.failed && !marker.unknown,
         'final7 L-3 successful repair sweep clears warning in-session, marker clean',
         JSON.stringify([F.warning(), marker]));
      fs.rmSync(dir, { recursive: true, force: true });
    }
    { // final7 L-6: truncated marker must not skip the sweep forever
      const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ember-acl-final7-'));
      const ec = path.join(dir, 'engine-configs');
      fs.mkdirSync(ec);
      for (let i = 0; i < 20; i++) fs.writeFileSync(path.join(ec, 'c' + i + '.json'), '{}');
      fs.writeFileSync(path.join(dir, 'ember-acl-sweep.json'), JSON.stringify({
        version: 1, userSid: SID, done: true, failed: 0, unknown: 0,
        truncated: true,
      }));
      const { S, F } = makeAcl([]);
      F.pinUserDataAcl(dir);
      const syncReads = S.reads;
      const reswept = await waitFor(() => {
        if (S.reads <= syncReads + 20) return false;
        try {
          const m = JSON.parse(fs.readFileSync(
            path.join(dir, 'ember-acl-sweep.json'), 'utf8'));
          return m.done && !m.truncated;
        } catch { return false; }
      });
      ok(syncReads <= 7 && reswept && F.warning() === null,
         'final7 L-6 truncated marker re-runs background sweep, no UI warning',
         'syncReads=' + syncReads + ' reads=' + S.reads);
      const marker = JSON.parse(fs.readFileSync(
        path.join(dir, 'ember-acl-sweep.json'), 'utf8'));
      ok(marker.done && !marker.truncated && !marker.failed && !marker.unknown,
         'final7 L-6 completed re-sweep rewrites a clean non-truncated marker',
         JSON.stringify(marker));
      fs.rmSync(dir, { recursive: true, force: true });
    }
    ok(!mainSrc.includes('sensitiveUnchecked') &&
       !mainSrc.includes('names.slice(0, 1024)'),
       'final7 L-3 no 1024 sync cap / sensitiveUnchecked remains');
  }

  console.log('\n' + (count - fails) + '/' + count + ' passed');
  process.exit(fails ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
