'use strict';
/* REPAIR 2094 lane B (audit H1-H4, M1, M2, M10, L4, L5, L7):
 * DNS/security fixes. Loads the REAL profiles.js; drives the
 * REAL kill-switch / sysproxy / Home-proof functions sliced
 * from app.js under stubs; source-locks the Mozilla Proxy
 * system-proxy shape in controllers.js; checks template
 * disclosure copy. Exit code is the gate. */
const fs = require('fs');
const path = require('path');
const rendererDir = path.join(__dirname, '..', 'renderer');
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
const tpl = JSON.parse(fs.readFileSync(path.join(rendererDir, 'templates.json'), 'utf8'));

/* ================= H3: sing-box DNS hijack + detour ================= */
const hy = EP.parseLink('hy2://pw@hy.example.net:8443?sni=cdn.example.net#Hy');
const SETTINGS = { dnsPreset: 'google', dnsTransport: 'doh', localDns: '8.8.8.8' };
{
  const cfg = EP.buildSingboxConfig(hy, SETTINGS);
  const rules = cfg.route.rules || [];
  ok(rules.length && rules[0].action === 'hijack-dns' && rules[0].port === 53 &&
     JSON.stringify(rules[0].inbound) === '["in"]',
     'H3 sing-box port-53 hijack-dns rule on the SOCKS inbound', JSON.stringify(rules));
  const primaries = cfg.dns.servers.filter(s => s.tag !== 'dns-bootstrap');
  ok(primaries.length > 0 && primaries.every(s => s.detour === 'proxy'),
     'H3 every chosen sing-box resolver detours through proxy', JSON.stringify(cfg.dns));
  const boot = cfg.dns.servers.find(s => s.tag === 'dns-bootstrap');
  ok(!!boot && !boot.detour && boot.server === '8.8.8.8' &&
     cfg.dns.final === primaries[0].tag &&
     cfg.route.default_domain_resolver === 'dns-bootstrap' &&
     primaries.filter(s => s.type === 'https').every(s => s.domain_resolver === 'dns-bootstrap'),
     'H3 bootstrap is direct-only, never dns.final; DoH hostname resolves via bootstrap',
     JSON.stringify(cfg.dns));
  const cfgCustom = EP.buildSingboxConfig(hy, SETTINGS,
    { customRules: [{ port: '53', outboundTag: 'direct', enabled: true }] });
  ok(cfgCustom.route.rules[0].action === 'hijack-dns',
     'H3 hijack sits before custom rules (custom direct cannot exempt port 53)',
     JSON.stringify(cfgCustom.route.rules));
  const cfgNoDns = EP.buildSingboxConfig(hy, { dnsPreset: 'custom', remoteDns: '', localDns: '' });
  ok(!cfgNoDns.dns && !(cfgNoDns.route.rules || []).some(r => r.action === 'hijack-dns'),
     'H3 explicitly empty custom resolver keeps no-DNS shape (no hijack to nothing)');
}

/* ================= L4: Xray http-in hijack ================= */
{
  const p = EP.parseLink('vless://11111111-2222-3333-4444-555555555555@vl.example.net:443?security=tls&sni=vl.example.net#VL');
  const def = EP.buildXrayConfig(p, {});
  const hijackDef = def.routing.rules.find(r => r.port === '53' && r.outboundTag === 'dns-out');
  ok(hijackDef && JSON.stringify(hijackDef.inboundTag) === '["socks-in"]',
     'L4 default hijack shape unchanged (socks-in only)', JSON.stringify(hijackDef));
  const http = EP.buildXrayConfig(p, { httpInbound: true, httpPort: 10811 });
  const hijackHttp = http.routing.rules.find(r => r.port === '53' && r.outboundTag === 'dns-out');
  ok(hijackHttp && JSON.stringify(hijackHttp.inboundTag) === '["socks-in","http-in"]',
     'L4 HTTP inbound port-53 CONNECT hijacked to dns-out when enabled',
     JSON.stringify(hijackHttp));
}

/* ================= H4: custom config DNS audit ================= */
{
  const base = (dns, routing) => ({
    outbounds: [
      { protocol: 'vless', tag: 'proxy', settings: { vnext: [{ address: 'vl.example.net', port: 443, users: [{ id: '11111111-2222-3333-4444-555555555555' }] }] } },
      { protocol: 'freedom', tag: 'direct' },
    ],
    ...(dns === undefined ? {} : { dns }),
    ...(routing ? { routing } : {}),
  });
  throws('H4 missing dns section refused', () => EP.assertCustomDnsSafe(base(undefined)), /no "dns" section/);
  throws('H4 empty dns servers refused', () => EP.assertCustomDnsSafe(base({ servers: [] })), /no "dns" section/);
  throws('H4 localhost resolver refused', () => EP.assertCustomDnsSafe(base({ servers: ['localhost'] })), /localhost\/LAN\/system/);
  throws('H4 LAN/router resolver refused', () => EP.assertCustomDnsSafe(base({ servers: ['192.168.1.1'] })), /localhost\/LAN\/system/);
  throws('H4 domestic-split localhost object refused',
    () => EP.assertCustomDnsSafe(base({ servers: [{ address: 'localhost', domains: ['domain:ir'], tag: 'domestic-dns' }, '8.8.8.8'] })),
    /localhost\/LAN\/system/);
  throws('H4 bare hostname resolver refused', () => EP.assertCustomDnsSafe(base({ servers: ['dns.example.net'] })), /bare hostname/);
  throws('H4 plaintext http DNS refused', () => EP.assertCustomDnsSafe(base({ servers: ['http://8.8.8.8/dns-query'] })), /plaintext HTTP/);
  throws('H4 fakedns-only refused', () => EP.assertCustomDnsSafe(base({ servers: ['fakedns'] })), /only DNS server is "fakedns"/);
  throws('H4 port-53 direct rule refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'] },
      { rules: [{ type: 'field', port: '53', outboundTag: 'direct' }] })), /direct outbound/);
  throws('H4 port-range covering 53 direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'] },
      { rules: [{ type: 'field', port: '1-1000', outboundTag: 'direct' }] })), /direct outbound/);
  throws('H4 DNS-module direct rule refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'], tag: 'dns' },
      { rules: [{ type: 'field', inboundTag: ['dns'], outboundTag: 'direct' }] })), /direct outbound/);
  throws('H4 DNS balancer rule refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'] },
      { rules: [{ type: 'field', port: '53', balancerTag: 'pool' }] })), /balancer/);
  /* final7 L-1: the accept case used port 443 direct — the
   * final6 M-1 audit rightly refuses that shape (it captures
   * DoH egress), so this suite stayed red. The legal
   * port-narrowed direct rule is a non-DNS port (3478);
   * 443 direct is locked refused in the same suite. */
  let accepted = true;
  try {
    EP.assertCustomDnsSafe(base({ servers: ['https://8.8.8.8/dns-query', 'fakedns'], tag: 'dns' },
      { rules: [{ type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' },
                { type: 'field', port: '3478', outboundTag: 'direct' }] }));
  } catch (e) { accepted = false; console.log('   accept-case threw: ' + e.message); }
  ok(accepted, 'H4 public DoH + fakedns + DNS-via-proxy + non-DNS-port direct accepted');
  throws('final7 L-1 port-443 direct rule refused (captures DoH egress)',
    () => EP.assertCustomDnsSafe(base({ servers: ['https://8.8.8.8/dns-query', 'fakedns'], tag: 'dns' },
      { rules: [{ type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' },
                { type: 'field', port: '443', outboundTag: 'direct' }] })),
    /no destination/);

  /* final4 M1: indirect forms — a direct rule covering a
   * declared resolver destination, and a dns-type outbound
   * forwarding outside the audited dns section. */
  const directRule = (patch) => ({ rules: [
    { type: 'field', ...patch, outboundTag: 'direct' },
    { type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' }] });
  throws('M1 ip rule covering declared resolver direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'], tag: 'dns' },
      directRule({ ip: ['8.8.8.8'] }))), /declared DNS resolver 8\.8\.8\.8/);
  throws('M1 CIDR covering declared resolver direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'], tag: 'dns' },
      directRule({ ip: ['8.8.8.0/24'] }))), /declared DNS resolver/);
  throws('M1 reverse-CIDR covering declared resolver direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'], tag: 'dns' },
      directRule({ ip: ['!1.1.1.1/32'] }))), /declared DNS resolver/);
  throws('M1 inverse geoip covering declared resolver direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'], tag: 'dns' },
      directRule({ ip: ['geoip:!cn'] }))), /declared DNS resolver/);
  throws('M1 IPv6 CIDR covering declared resolver direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['2606:4700:4700::1111'], tag: 'dns' },
      directRule({ ip: ['2606:4700:4700::/48'] }))), /declared DNS resolver/);
  throws('M1 port-narrowed ip rule covering resolver direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'], tag: 'dns' },
      directRule({ ip: ['8.8.8.8'], port: '443' }))), /declared DNS resolver/);
  throws('M1 inbound-narrowed ip rule covering resolver direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'], tag: 'dns' },
      directRule({ ip: ['8.8.8.8'], inboundTag: ['socks-in'] }))), /declared DNS resolver/);
  throws('M1 domain rule covering declared DoH host direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['https://dns.google/dns-query'], tag: 'dns' },
      directRule({ domain: ['domain:dns.google'] }))), /declared DNS resolver "dns\.google"/);
  throws('M1 domain suffix covering declared DoH host direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['https://dns.google/dns-query'], tag: 'dns' },
      directRule({ domain: ['domain:google'] }))), /declared DNS resolver/);
  throws('M1 bare keyword covering declared DoH host direct refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['https://dns.google/dns-query'], tag: 'dns' },
      directRule({ domain: ['dns.google'] }))), /declared DNS resolver/);
  throws('M1 hosts pin IP covered by direct ip rule refused',
    () => EP.assertCustomDnsSafe(base(
      { servers: ['https://dns.google/dns-query'], tag: 'dns',
        hosts: { 'dns.google': ['8.8.8.8'] } },
      directRule({ ip: ['8.8.8.8'] }))), /declared DNS resolver 8\.8\.8\.8/);
  throws('M1 hosts pin of resolver host to LAN refused',
    () => EP.assertCustomDnsSafe(base(
      { servers: ['https://dns.google/dns-query'], tag: 'dns',
        hosts: { 'dns.google': '192.168.1.1' } },
      { rules: [{ type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' }] })),
    /dns\.hosts maps declared DNS resolver/);
  const withOutbounds = (dns, routing, extra) => {
    const c = base(dns, routing);
    c.outbounds = c.outbounds.concat(extra || []);
    return c;
  };
  throws('M1 dns outbound LAN address refused',
    () => EP.assertCustomDnsSafe(withOutbounds({ servers: ['8.8.8.8'], tag: 'dns' },
      { rules: [{ type: 'field', port: '53', outboundTag: 'dns-out' },
                { type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' }] },
      [{ protocol: 'dns', tag: 'dns-out', settings: { address: '192.168.1.1' } }])),
    /dns outbound "dns-out" settings\.address .*localhost\/LAN/);
  throws('M1 dns outbound localhost address refused',
    () => EP.assertCustomDnsSafe(withOutbounds({ servers: ['8.8.8.8'], tag: 'dns' },
      { rules: [{ type: 'field', port: '53', outboundTag: 'dns-out' }] },
      [{ protocol: 'dns', tag: 'dns-out', settings: { address: 'localhost' } }])),
    /dns outbound .*settings\.address/);
  throws('M1 dns outbound bare-hostname address refused',
    () => EP.assertCustomDnsSafe(withOutbounds({ servers: ['8.8.8.8'], tag: 'dns' },
      { rules: [{ type: 'field', port: '53', outboundTag: 'dns-out' }] },
      [{ protocol: 'DNS', tag: 'dns-out', settings: { address: 'dns.example.net' } }])),
    /bare hostname/);
  throws('M1 balancer selecting direct covering resolver refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'], tag: 'dns' },
      { balancers: [{ tag: 'pool', selector: ['proxy', 'direct'] }],
        rules: [{ type: 'field', ip: ['8.8.8.8'], balancerTag: 'pool' }] })),
    /declared DNS resolver .*balancer "pool", which can select a direct/);
  throws('M1 unknown balancer covering resolver refused',
    () => EP.assertCustomDnsSafe(base({ servers: ['8.8.8.8'], tag: 'dns' },
      { rules: [{ type: 'field', ip: ['8.8.8.8'], balancerTag: 'nope' }] })),
    /declared DNS resolver .*cannot prove are non-direct/);

  /* Accepted neighbours: the audit is a floor on the
   * declared resolver destination, not a ban on split
   * routing or on the dns-out shape itself. */
  const accepts = (name, cfg) => {
    let err = null;
    try { EP.assertCustomDnsSafe(cfg); } catch (e) { err = e; }
    ok(!err, name, err && err.message);
  };
  accepts('M1 direct ip rule for a non-resolver IP accepted',
    base({ servers: ['8.8.8.8'], tag: 'dns' }, directRule({ ip: ['1.1.1.1'] })));
  accepts('M1 geoip/geosite split direct accepted',
    base({ servers: ['https://dns.google/dns-query'], tag: 'dns' },
      { rules: [{ type: 'field', ip: ['geoip:ir'], outboundTag: 'direct' },
                { type: 'field', domain: ['domain:ir', 'geosite:category-ir'], outboundTag: 'direct' },
                { type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' }] }));
  accepts('M1 direct domain rule for a non-resolver host accepted',
    base({ servers: ['https://dns.google/dns-query'], tag: 'dns' },
      directRule({ domain: ['domain:example.com'] })));
  accepts('M1 resolver destination routed via proxy accepted',
    base({ servers: ['8.8.8.8'], tag: 'dns' },
      { rules: [{ type: 'field', ip: ['8.8.8.8'], outboundTag: 'proxy' }] }));
  accepts('M1 domain+ip rule not covering both declared dests accepted',
    base({ servers: ['8.8.8.8'], tag: 'dns' },
      directRule({ domain: ['domain:example.com'], ip: ['8.8.8.8'] })));
  accepts('M1 balancer selecting only proxy covering resolver accepted',
    base({ servers: ['8.8.8.8'], tag: 'dns' },
      { balancers: [{ tag: 'pool', selector: ['proxy'] }],
        rules: [{ type: 'field', ip: ['8.8.8.8'], balancerTag: 'pool' }] }));
  accepts('M1 dns outbound without address accepted (built-in DNS client)',
    withOutbounds({ servers: ['8.8.8.8'], tag: 'dns' },
      { rules: [{ type: 'field', port: '53', outboundTag: 'dns-out' },
                { type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' }] },
      [{ protocol: 'dns', tag: 'dns-out', settings: { userLevel: 12 } }]));
  accepts('M1 dns outbound public address accepted',
    withOutbounds({ servers: ['8.8.8.8'], tag: 'dns' },
      { rules: [{ type: 'field', port: '53', outboundTag: 'dns-out' },
                { type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' }] },
      [{ protocol: 'dns', tag: 'dns-out', settings: { address: '1.1.1.1' } }]));
  accepts('M1 freedom chained via dialerProxy to proxy is not direct',
    (() => {
      const c = base({ servers: ['8.8.8.8'], tag: 'dns' },
        directRule({ ip: ['8.8.8.8'] }));
      c.outbounds[1].streamSettings = { sockopt: { dialerProxy: 'proxy' } };
      return c;
    })());

  /* End-to-end on the rescan probe shapes: the refusal
   * fires in buildCustomXrayConfig, not only in the audit. */
  const buildThrows = (name, cfg, re) => throws(name,
    () => EP.buildCustomXrayConfig(EP.parseCustomJson(JSON.stringify(cfg)), {}), re);
  buildThrows('M1 build refuses ip-direct-to-resolver config',
    base({ servers: ['8.8.8.8'], tag: 'dns' }, directRule({ ip: ['8.8.8.8'] })),
    /declared DNS resolver 8\.8\.8\.8/);
  buildThrows('M1 build refuses domain-direct-to-DoH-host config',
    base({ servers: ['https://dns.google/dns-query'], tag: 'dns' },
      directRule({ domain: ['domain:dns.google'] })),
    /declared DNS resolver "dns\.google"/);
  buildThrows('M1 build refuses dns-out LAN address config',
    withOutbounds({ servers: ['8.8.8.8'], tag: 'dns' },
      { rules: [{ type: 'field', port: '53', outboundTag: 'dns-out' },
                { type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' }] },
      [{ protocol: 'dns', tag: 'dns-out', settings: { address: '192.168.1.1' } }]),
    /dns outbound "dns-out" settings\.address/);
}

/* ================= H1: Mozilla Proxy system-proxy (source lock) ================= */
{
  const proxyBlock = slice(ctrlSrc, 'if (this._connectProxyMode) {', "shellLogSvc('shell mozilla connect stage: traffic-proof')");
  ok(proxyBlock.includes("setSystemProxy('set')") && !proxyBlock.includes("setSystemProxy('clear')"),
     'H1 Mozilla Proxy drives core system-proxy mode "set" (no longer clear-only)');
  ok(/refusing to show Connected/.test(proxyBlock),
     'H1 Mozilla Proxy fails closed when system proxy cannot be set');
  ok(ctrlSrc.includes('async _coreSysproxyDown()') &&
     (ctrlSrc.match(/await this\._coreSysproxyDown\(\);/g) || []).length >= 3,
     'H1 sysproxy mode cleared after disconnect/failure/stop');
}

/* ================= templates: M2 id + disclosures ================= */
{
  ok(tpl.home.includes('id="home-proof-dns"') && tpl['home-connected'].includes('id="home-proof-dns"') &&
     !tpl.home.includes('>In-tunnel DNS</span>'),
     'M2 template DNS proof row is painted, not a static green claim');
  ok(/Proxy only sets the Windows system proxy/.test(tpl.settings) &&
     /apps ignoring it, and their DNS\/DoH, go direct/.test(tpl.settings),
     'H1/M1 capture-mode copy discloses Proxy-mode limit');
  ok(/Bypassed apps go direct and their DNS may resolve via the system\/ISP resolver/.test(tpl.settings) &&
     /include mode unlisted apps/.test(tpl.settings),
     'M10 per-app DNS semantics stated in Settings copy');
  ok(/unknown app DoH cannot be enumerated/.test(tpl.settings),
     'L5 unknown-DoH residual disclosed (no complete-prevention claim)');
  ok(/in Proxy mode they go direct, revealing your real IP/.test(tpl.settings),
     'L7 subscription fetch direct-in-Proxy-mode disclosed');
}

(async () => {
  /* ================= H2: kill-switch arm/gate/teardown ================= */
  {
    const S = { setting: true, armMode: 'ok', calls: [], toggles: [], word: 'Connecting',
      busy: false, disarms: [] };
    const ctx = {
      settingGet: () => S.setting,
      svc: async (m, p) => {
        S.calls.push(m + ':' + JSON.stringify(p));
        if (S.armMode === 'fail') throw new Error('helper missing (fixture)');
        return {};
      },
      shellLog: () => {}, showSvcError: () => {}, paintMozillaError: () => {},
      paintHome: () => {},
      ENGINE_LABEL: { v2ray: 'V2Ray', mozilla: 'Mozilla', lantern: 'Lantern' },
      killSwitchCovered: (e) => ['v2ray', 'mozilla', 'lantern'].includes(e),
      KILLSWITCH_ENGINES: ['v2ray', 'mozilla', 'lantern'],
      killSwitchPhase: {}, killSwitchArmFailed: {}, killSwitchTeardownInFlight: {},
      isConnectedWord: (w) => String(w || '').toLowerCase() === 'connected',
      engineState: { get: () => S.word },
      toggleConnect: async (e) => { S.toggles.push(e); S.word = 'Idle'; },
      killSwitchAnyCoveredBusy: () => S.busy,
      killSwitchDisarm: async (reason) => { S.disarms.push(reason); },
    };
    let chain = Promise.resolve();
    ctx.killSwitchCall = (m, p) => {
      const run = chain.then(() => ctx.svc(m, p));
      chain = run.then(() => {}, () => {});
      return run;
    };
    const code = slice(appSrc, 'async function killSwitchArm', 'async function killSwitchDisarm');
    const F = new Function(...Object.keys(ctx),
      code + '\nreturn { killSwitchArm, killSwitchGateConnect, killSwitchReleasePendingIfIdle };')
      (...Object.values(ctx));

    S.armMode = 'fail';
    let gateThrew = false;
    try { await F.killSwitchGateConnect('v2ray'); } catch (e) { gateThrew = /connect refused/.test(e.message); }
    ok(gateThrew, 'H2 gate refuses connect when pending arm fails');
    ok(ctx.killSwitchPhase.v2ray === 'failed' && ctx.killSwitchArmFailed.v2ray === true,
       'H2 failed arm stamps phase failed (never armed/pending)', JSON.stringify(ctx.killSwitchPhase));

    S.armMode = 'ok'; S.calls = [];
    await F.killSwitchGateConnect('v2ray');
    ok(ctx.killSwitchPhase.v2ray === 'pending' &&
       S.calls.some(c => c.includes('"pending":true')),
       'H2 gate lands pending ruleset before connect work', S.calls.join(','));

    S.setting = false; S.calls = [];
    await F.killSwitchGateConnect('v2ray');
    ok(S.calls.length === 0, 'H2 gate is a no-op when kill switch setting is off');
    S.setting = true;

    /* Full-arm failure on a live session tears down (fail closed),
     * even with a pending guard holding. */
    S.word = 'Connected'; S.armMode = 'fail'; S.toggles = [];
    const okArm = await F.killSwitchArm('v2ray');
    await new Promise(r => setTimeout(r, 20));
    ok(okArm === false && S.toggles.join() === 'v2ray',
       'H2 full-arm failure on live session disconnects (fail closed)');
    ok(ctx.killSwitchPhase.v2ray === 'pending',
       'H2 pending guard phase retained after full-arm failure (blocked, not claimed armed)');

    /* REPAIR 2094 final4 L2: Mozilla gates BEFORE prepare.
     * Source order in the funnel: the single gate call site
     * precedes mozillaPrepareTracked, with no Mozilla
     * exclusion and no deferred second gate in the branch. */
    const gateAt = appSrc.indexOf('await killSwitchGateConnect(engine)');
    const prepareAt = appSrc.indexOf('await mozillaPrepareTracked()', gateAt);
    ok(gateAt >= 0 && prepareAt > gateAt &&
       (appSrc.match(/await killSwitchGateConnect\(engine\)/g) || []).length === 1 &&
       !appSrc.includes("engine !== 'mozilla' &&\n        typeof killSwitchGateConnect"),
       'L2 Mozilla kill-switch gate lands before donor prepare (single funnel gate, no deferral)');
    ok((appSrc.match(/killSwitchReleasePendingIfIdle\(engine,/g) || []).length >= 4,
       'L2 Mozilla non-proceed returns release the pending guard (no stranded block)');

    /* The pending ruleset permits the donor programs, so
     * gating first does not block prepare. Drive the REAL
     * host resolver sliced from integration.js. */
    const intSrc = fs.readFileSync(path.join(__dirname, '..', 'host', 'integration.js'), 'utf8');
    const intCode = slice(intSrc, 'function killSwitchPrograms', 'function resolveKillSwitchTarget');
    const resolvePending = new Function(intCode +
      '\nreturn resolveKillSwitchPendingPrograms;')();
    const fakePaths = { root: 'C:\\ember', path: (k) => 'C:\\ember\\' + k + '.exe' };
    ok(JSON.stringify(resolvePending('mozilla', fakePaths)) ===
       JSON.stringify(['C:\\ember\\mozillaCore.exe', 'C:\\ember\\xray.exe',
         'C:\\ember\\singbox.exe', 'C:\\ember\\ciadpi.exe']),
       'L2 Mozilla pending ruleset permits core + donor faces + ByeDPI hop',
       JSON.stringify(resolvePending('mozilla', fakePaths)));
    ok(JSON.stringify(resolvePending('v2ray', fakePaths)) ===
       JSON.stringify(['C:\\ember\\xray.exe', 'C:\\ember\\singbox.exe', 'C:\\ember\\ciadpi.exe']) &&
       JSON.stringify(resolvePending('lantern', fakePaths)) ===
       JSON.stringify(['C:\\ember\\lanternd.exe']),
       'L2 V2Ray pending permits its hop; Lantern pending unchanged');

    /* Release helper semantics: pending+idle releases,
     * pending+busy holds (newer attempt/donor), armed never
     * releases (unexpected death holds). */
    ctx.killSwitchPhase.mozilla = 'pending'; S.busy = true; S.disarms = [];
    ok(F.killSwitchReleasePendingIfIdle('mozilla', 'test busy') === false &&
       S.disarms.length === 0 && ctx.killSwitchPhase.mozilla === 'pending',
       'L2 pending guard held while a covered session is busy');
    S.busy = false;
    ok(F.killSwitchReleasePendingIfIdle('mozilla', 'test idle') === true &&
       S.disarms.join() === 'test idle' && !('mozilla' in ctx.killSwitchPhase),
       'L2 pending guard released when nothing is busy (cancel-during-prepare cannot strand)');
    ctx.killSwitchPhase.mozilla = 'armed'; S.disarms = [];
    ok(F.killSwitchReleasePendingIfIdle('mozilla', 'test armed') === false &&
       S.disarms.length === 0 && ctx.killSwitchPhase.mozilla === 'armed',
       'L2 armed guard never released by the pending-release path');
  }

  /* ================= M1: sysproxy early set ================= */
  {
    const S = { tunMode: false, calls: [], word: 'Connecting' };
    const ctx = {
      settingGet: () => S.tunMode,
      svc: async (m, p) => { S.calls.push(m + ':' + (p && p.server)); return m === 'sysproxy.restore' ? { ours: false } : {}; },
      showSvcNote: () => {}, shellLog: () => {}, paintHome: () => {},
      v2rayLiveSocksPort: () => 10808,
      isConnectedWord: (w) => String(w || '').toLowerCase() === 'connected',
      isInFlightWord: (w) => ['starting', 'connecting', 'registering', 'reconnecting', 'stopping']
        .includes(String(w || '').toLowerCase()),
      engineState: { get: () => S.word },
    };
    const code = 'let activeSysproxyServer = null;\n' +
      slice(appSrc, 'let activeSysproxyId', 'function lanternSessionOnWord');
    const F = new Function(...Object.keys(ctx),
      code + '\nreturn { sysproxyOnWord, getServer: () => activeSysproxyServer };')
      (...Object.values(ctx));
    const settle = () => new Promise(r => setTimeout(r, 20));

    S.word = 'Connecting';
    F.sysproxyOnWord('v2ray', 'Connecting');
    await settle();
    ok(S.calls.some(c => c.startsWith('sysproxy.set:')),
       'M1 system proxy set at Connecting (before Connected)', S.calls.join(','));
    S.word = 'Starting';
    F.sysproxyOnWord('v2ray', 'Starting');
    await settle();
    ok(!S.calls.some(c => c.startsWith('sysproxy.restore:')),
       'M1 in-flight word transitions do not restore the proxy');
    S.word = 'Idle';
    F.sysproxyOnWord('v2ray', 'Idle');
    await settle();
    ok(S.calls.some(c => c.startsWith('sysproxy.restore:')),
       'M1 restore queued on Idle');
    S.calls = []; S.tunMode = true; S.word = 'Connecting';
    F.sysproxyOnWord('v2ray', 'Connecting');
    await settle();
    ok(S.calls.length === 0, 'M1 TUN mode never sets the system proxy');
  }

  /* ================= M2: honest proof rows ================= */
  {
    const S = { settings: {} };
    const ctx = {
      settingGet: (k) => S.settings[k],
      activeSysproxyServer: 'socks=127.0.0.1:10808',
      mozillaSysproxyBad: false,
      killSwitchPhase: {}, killSwitchArmFailed: {}, killSwitchTeardownInFlight: {},
    };
    const code = slice(appSrc, 'function homeDnsProof', 'function paintHome()');
    const F = new Function(...Object.keys(ctx),
      code + '\nreturn { homeDnsProof, homeKillProof };')(...Object.values(ctx));
    const set = (o) => { S.settings = Object.assign({ tunMode: true }, o); };

    set({}); ok(/In-tunnel DNS/.test(F.homeDnsProof('mozilla', null).text),
      'M2 Mozilla TUN paints in-tunnel DNS');
    set({ tunMode: false });
    ok(/System-proxy apps only/.test(F.homeDnsProof('mozilla', null).text),
      'M2 Mozilla Proxy paints system-proxy-only limit (not in-tunnel)');
    ok(/System-proxy apps only/.test(F.homeDnsProof('v2ray', { protocol: 'vless' }).text),
      'M2 V2Ray Proxy paints system-proxy-only limit');
    set({}); ok(/Daemon-managed/.test(F.homeDnsProof('lantern', null).text),
      'M2 Lantern paints daemon-managed unverified');
    ok(/Custom config DNS/.test(F.homeDnsProof('v2ray', { protocol: 'custom' }).text),
      'M2 custom config paints verbatim-DNS limit');
    set({ perAppEnabled: true, perAppMode: 'exclude' });
    ok(/bypassed apps/.test(F.homeDnsProof('v2ray', { protocol: 'vless' }).text),
      'M2 per-app exclude paints bypass DNS limit');
    set({ dnsSplit: true });
    ok(/Split DNS/.test(F.homeDnsProof('v2ray', { protocol: 'vless' }).text),
      'M2 dnsSplit paints split-DNS limit');
    set({ routingPreset: 'direct-all' });
    ok(/Direct-all/.test(F.homeDnsProof('v2ray', { protocol: 'vless' }).text),
      'M2 direct-all paints direct DNS limit');

    set({ killSwitch: false });
    ok(/^Off/.test(F.homeKillProof('v2ray').text), 'M2 kill row Off when setting off');
    set({ killSwitch: true });
    ctx.killSwitchPhase.v2ray = 'armed';
    ok(/armed/.test(F.homeKillProof('v2ray').text), 'M2 kill row armed only when phase armed');
    ctx.killSwitchArmFailed.v2ray = true;
    ok(/NOT armed/.test(F.homeKillProof('v2ray').text),
      'M2 kill row NOT armed after arm failure (setting alone never claims On)');
  }

  console.log('\n' + (count - fails) + '/' + count + ' passed');
  process.exit(fails ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
