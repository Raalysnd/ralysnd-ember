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
  let accepted = true;
  try {
    EP.assertCustomDnsSafe(base({ servers: ['https://8.8.8.8/dns-query', 'fakedns'], tag: 'dns' },
      { rules: [{ type: 'field', inboundTag: ['dns'], outboundTag: 'proxy' },
                { type: 'field', port: '443', outboundTag: 'direct' }] }));
  } catch (e) { accepted = false; console.log('   accept-case threw: ' + e.message); }
  ok(accepted, 'H4 public DoH + fakedns + DNS-via-proxy accepted');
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
    const S = { setting: true, armMode: 'ok', calls: [], toggles: [], word: 'Connecting' };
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
      killSwitchPhase: {}, killSwitchArmFailed: {}, killSwitchTeardownInFlight: {},
      isConnectedWord: (w) => String(w || '').toLowerCase() === 'connected',
      engineState: { get: () => S.word },
      toggleConnect: async (e) => { S.toggles.push(e); S.word = 'Idle'; },
    };
    let chain = Promise.resolve();
    ctx.killSwitchCall = (m, p) => {
      const run = chain.then(() => ctx.svc(m, p));
      chain = run.then(() => {}, () => {});
      return run;
    };
    const code = slice(appSrc, 'async function killSwitchArm', 'async function killSwitchDisarm');
    const F = new Function(...Object.keys(ctx),
      code + '\nreturn { killSwitchArm, killSwitchGateConnect };')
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
