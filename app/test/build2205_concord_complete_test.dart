// Build 2205 (Concord complete audit, owner order:
// implement completely/correctly, no partial). The
// converter was audited field by field against the
// pinned Concord source (62ba5f98: config parse.rs +
// parse/{tls,transport,ss,wireguard,naive}.rs, proxy
// builders, merge.rs, compatibility.md). These tests
// lock every protocol/transport conversion and every
// named refusal: a shape Concord cannot express
// faithfully refuses by name and keeps its normal
// engine — never a silent drop, never a quarantine at
// start. Device behaviour is the owner's verdict.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

import 'package:firefox_vpn/xray/concord_config.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

const _uuid = '6a4f3bc1-2c44-4a43-a5a3-3f1a2b0e6a11';
const _wgKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';
const _realityKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const _pin =
    '0123456789abcdef0123456789abcdef'
    '0123456789abcdef0123456789abcdef';

Profile _p(Protocol proto) => Profile(
  id: 't1',
  name: 'test',
  protocol: proto,
  address: '203.0.113.7',
  port: 443,
  uuidOrPassword: _uuid,
);

YamlMap _proxy(Profile p) {
  expect(concordConfigError(p), isNull, reason: '${p.protocol}');
  final doc = loadYaml(buildConcordConfig(p)) as YamlMap;
  return (doc['proxies'] as YamlList).single as YamlMap;
}

void main() {
  group('protocols', () {
    test('mieru tcp/udp converts; bad shape refuses', () {
      final tcp = _p(Protocol.mieru)
        ..username = 'user'
        ..uuidOrPassword = 'pw';
      expect(_proxy(tcp)['type'], 'mieru');
      expect(_proxy(tcp)['transport'], 'TCP');
      expect(_proxy(tcp)['udp'], isTrue);
      final udp = _p(Protocol.mieru)
        ..username = 'user'
        ..uuidOrPassword = 'pw'
        ..network = 'udp';
      expect(_proxy(udp)['transport'], 'UDP');
      final noUser = _p(Protocol.mieru)..uuidOrPassword = 'pw';
      expect(concordConfigError(noUser), contains('username'));
      final ws = _p(Protocol.mieru)
        ..username = 'user'
        ..network = 'ws';
      expect(concordConfigError(ws), contains('transport'));
    });

    test('unsupported Ember protocols refuse by name', () {
      for (final proto in [
        Protocol.sudoku,
        Protocol.trusttunnel,
        Protocol.tailscale,
        Protocol.openconnect,
      ]) {
        expect(concordProtocolSupported(proto), isFalse, reason: '$proto');
        expect(concordConfigError(_p(proto)), contains('does not serve'));
      }
    });

    test('vless encryption converts; invalid refuses', () {
      // mlkem768x25519plus.native.0rtt.<32-byte b64url>
      final enc = _p(Protocol.vless)
        ..vlessEncryption = 'mlkem768x25519plus.native.0rtt.$_realityKey';
      expect(_proxy(enc)['encryption'], contains('mlkem768x25519plus'));
      final bad = _p(Protocol.vless)..vlessEncryption = 'bogus';
      expect(concordConfigError(bad), contains('encryption'));
    });

    test('vision flow: tcp+tls ok, ws refuses, encryption+ws ok', () {
      final ok = _p(Protocol.vless)
        ..security = 'tls'
        ..flow = 'xtls-rprx-vision';
      expect(_proxy(ok)['flow'], 'xtls-rprx-vision');
      final ws = _p(Protocol.vless)
        ..security = 'tls'
        ..network = 'ws'
        ..flow = 'xtls-rprx-vision';
      expect(concordConfigError(ws), contains('vision'));
      final encWs = _p(Protocol.vless)
        ..network = 'ws'
        ..flow = 'xtls-rprx-vision'
        ..vlessEncryption = 'mlkem768x25519plus.native.0rtt.$_realityKey';
      expect(concordConfigError(encWs), isNull);
      final noTls = _p(Protocol.vless)..flow = 'xtls-rprx-vision';
      expect(concordConfigError(noTls), contains('vision'));
      final other = _p(Protocol.vless)
        ..security = 'tls'
        ..flow = 'xtls-rprx-direct';
      expect(concordConfigError(other), contains('flow'));
      final vmessFlow = _p(Protocol.vmess)..flow = 'xtls-rprx-vision';
      expect(concordConfigError(vmessFlow), contains('flow'));
    });

    test('vmess cipher whitelist', () {
      final ok = _p(Protocol.vmess)..scy = 'aes-128-gcm';
      expect(_proxy(ok)['cipher'], 'aes-128-gcm');
      final bad = _p(Protocol.vmess)..scy = 'aes-256-gcm';
      expect(concordConfigError(bad), contains('cipher'));
    });

    test('trojan h2/http refuse (Concord collapses to tcp)', () {
      for (final net in ['h2', 'http']) {
        final p = _p(Protocol.trojan)
          ..security = 'tls'
          ..network = net;
        expect(concordConfigError(p), contains('transport'), reason: net);
      }
      final ws = _p(Protocol.trojan)
        ..security = 'tls'
        ..network = 'ws';
      expect(_proxy(ws)['network'], 'ws');
    });

    test('shadowsocks cipher whitelist + plugins', () {
      final ok = _p(Protocol.shadowsocks)..method = '2022-blake3-aes-256-gcm';
      expect(_proxy(ok)['cipher'], '2022-blake3-aes-256-gcm');
      final bad = _p(Protocol.shadowsocks)..method = 'aes-192-gcm';
      expect(concordConfigError(bad), contains('cipher'));
      final obfs = _p(Protocol.shadowsocks)
        ..method = 'aes-256-gcm'
        ..plugin = 'obfs-local;obfs=tls;obfs-host=cdn.example';
      final obfsProxy = _proxy(obfs);
      expect(obfsProxy['plugin'], 'obfs');
      expect((obfsProxy['plugin-opts'] as YamlMap)['mode'], 'tls');
      expect((obfsProxy['plugin-opts'] as YamlMap)['host'], 'cdn.example');
      final v2ray = _p(Protocol.shadowsocks)
        ..method = 'aes-256-gcm'
        ..plugin = 'v2ray-plugin;tls;host=cdn.example;path=/ws;mux=1';
      final v2rayOpts = _proxy(v2ray)['plugin-opts'] as YamlMap;
      expect(v2rayOpts['mode'], 'websocket');
      expect(v2rayOpts['tls'], isTrue);
      expect(v2rayOpts['mux'], isTrue);
      final kcptun = _p(Protocol.shadowsocks)
        ..method = 'aes-256-gcm'
        ..plugin = 'kcptun';
      expect(concordConfigError(kcptun), contains('plugin'));
      final shadow = _p(Protocol.shadowsocks)
        ..method = 'aes-256-gcm'
        ..plugin = 'shadow-tls;host=cdn.example;password=pw;version=3';
      final shadowProxy = _proxy(shadow);
      expect(shadowProxy['plugin'], 'shadow-tls');
      expect((shadowProxy['plugin-opts'] as YamlMap)['version'], 3);
    });

    test('hysteria2 gecko/sizes/bbr/mport convert; reno refuses', () {
      final p = _p(Protocol.hysteria2)
        ..security = 'tls'
        ..obfs = 'gecko'
        ..obfsPassword = 'pw'
        ..geckoMinPacketSize = 512
        ..geckoMaxPacketSize = 1200
        ..hyCongestion = 'bbr-aggressive'
        ..hyMport = '443,8443,10000-20000'
        ..alpn = 'h3';
      final proxy = _proxy(p);
      expect(proxy['obfs'], 'gecko');
      expect(proxy['obfs-min-packet-size'], 512);
      expect(proxy['obfs-max-packet-size'], 1200);
      expect(proxy['bbr-profile'], 'aggressive');
      expect(proxy['ports'], '443,8443,10000-20000');
      expect((proxy['alpn'] as YamlList).single, 'h3');
      final reno = _p(Protocol.hysteria2)..hyCongestion = 'reno';
      expect(concordConfigError(reno), contains('congestion'));
      final badObfs = _p(Protocol.hysteria2)
        ..obfs = 'bogus'
        ..obfsPassword = 'pw';
      expect(concordConfigError(badObfs), contains('obfs'));
    });

    test('tuic password/udp-over-stream/heartbeat/congestion', () {
      final p = _p(Protocol.tuic)
        ..method = 'pw'
        ..udpOverStream = true
        ..tuicHeartbeat = '10s'
        ..congestionControl = 'bbr'
        ..udpRelayMode = 'quic';
      final proxy = _proxy(p);
      expect(proxy['password'], 'pw');
      expect(proxy['udp-over-stream'], isTrue);
      expect(proxy['heartbeat-interval'], 10);
      expect(proxy['congestion-controller'], 'bbr');
      final noPw = _p(Protocol.tuic);
      expect(concordConfigError(noPw), contains('password'));
      final badCc = _p(Protocol.tuic)
        ..method = 'pw'
        ..congestionControl = 'westwood';
      expect(concordConfigError(badCc), contains('congestion'));
    });

    test('anytls tcp only, alpn/ech/udp ride', () {
      final p = _p(Protocol.anytls)
        ..security = 'tls'
        ..alpn = 'h2,http/1.1';
      final proxy = _proxy(p);
      expect(proxy['udp'], isTrue);
      expect((proxy['alpn'] as YamlList).length, 2);
      final ws = _p(Protocol.anytls)
        ..security = 'tls'
        ..network = 'ws';
      expect(concordConfigError(ws), contains('transport'));
      final reality = _p(Protocol.anytls)
        ..security = 'reality'
        ..publicKey = _realityKey;
      expect(concordConfigError(reality), contains('REALITY'));
    });

    test('snell version/obfs/fingerprint/udp gate', () {
      final v4 = _p(Protocol.snell)
        ..snellVersion = 4
        ..obfs = 'tls'
        ..obfsPassword = 'cdn.example'
        ..fingerprint = 'chrome';
      final proxy = _proxy(v4);
      expect(proxy['version'], 4);
      expect(proxy['udp'], isTrue);
      expect(proxy['client-fingerprint'], 'chrome');
      expect((proxy['obfs-opts'] as YamlMap)['mode'], 'tls');
      final v2 = _p(Protocol.snell)..snellVersion = 2;
      expect(_proxy(v2)['udp'], isNull);
      final badObfs = _p(Protocol.snell)..obfs = 'shadow-tls';
      expect(concordConfigError(badObfs), contains('obfs'));
    });

    test('naive extras map; padding/alpn/fingerprint refuse', () {
      final p = _p(Protocol.naive)
        ..username = 'user'
        ..naiveExtraParams =
            '{"quic":"true","insecure_concurrency":"4",'
            '"udp_over_tcp":"true"}';
      final proxy = _proxy(p);
      expect(proxy['quic'], isTrue);
      expect(proxy['insecure-concurrency'], 4);
      expect(proxy['udp-over-tcp'], isTrue);
      // Build 2262 (scan 20): Naive now refuses empty
      // credentials first, so the extras fixtures carry
      // valid credentials to isolate the extras refusal.
      final padding = _p(Protocol.naive)
        ..username = 'user'
        ..uuidOrPassword = 'pass'
        ..naiveExtraParams = '{"padding":"x"}';
      expect(concordConfigError(padding), contains('padding'));
      final alpn = _p(Protocol.naive)
        ..username = 'user'
        ..uuidOrPassword = 'pass'
        ..alpn = 'h2';
      expect(concordConfigError(alpn), contains('ALPN'));
      final fp = _p(Protocol.naive)
        ..username = 'user'
        ..uuidOrPassword = 'pass'
        ..fingerprint = 'chrome';
      expect(concordConfigError(fp), contains('fingerprint'));
    });

    test('wireguard peers/allowed-ips/amnezia; dns not emitted', () {
      final p = _p(Protocol.wireguard)
        ..secretKey = _wgKey
        ..peerPublicKey = _wgKey
        ..localAddress = '10.0.0.2/32,fd00::2/128'
        ..wgAllowedIPs = '10.0.0.0/8'
        ..wgDns = '10.0.0.1'
        ..reserved = '1,2,3'
        ..mtu = 9000
        ..awgJc = '5'
        ..awgJmin = '10'
        ..awgJmax = '50'
        ..awgS1 = '20'
        ..awgH1 = '123456789';
      final yaml = buildConcordConfig(p);
      final proxy = _proxy(p);
      expect(proxy['server'], isNull);
      final peer = (proxy['peers'] as YamlList).single as YamlMap;
      expect(peer['server'], '203.0.113.7');
      expect((peer['allowed-ips'] as YamlList).single, '10.0.0.0/8');
      expect((peer['reserved'] as YamlList).length, 3);
      expect(proxy['ip'], '10.0.0.2/32');
      expect(proxy['ipv6'], 'fd00::2/128');
      expect(proxy['mtu'], 1500);
      final awg = proxy['amnezia-wg-option'] as YamlMap;
      expect(awg['jc'], 5);
      expect(awg['h1'], '123456789');
      expect(yaml, isNot(contains('10.0.0.1')));
      final range = _p(Protocol.wireguard)
        ..secretKey = _wgKey
        ..peerPublicKey = _wgKey
        ..awgJc = '5-10';
      expect(concordConfigError(range), contains('AmneziaWG'));
      final dupAddr = _p(Protocol.wireguard)
        ..secretKey = _wgKey
        ..peerPublicKey = _wgKey
        ..localAddress = '10.0.0.2/32,10.0.0.3/32';
      expect(concordConfigError(dupAddr), contains('local addresses'));
      final badReserved = _p(Protocol.wireguard)
        ..secretKey = _wgKey
        ..peerPublicKey = _wgKey
        ..reserved = '1,2';
      expect(concordConfigError(badReserved), contains('reserved'));
      final badKey = _p(Protocol.wireguard)
        ..secretKey = 'k'
        ..peerPublicKey = _wgKey;
      expect(concordConfigError(badKey), contains('keys'));
    });

    test('socks/http tls+pin+headers; alpn/ech refuse', () {
      final socks = _p(Protocol.socks)
        ..username = 'user'
        ..security = 'tls'
        ..sni = 'example.test'
        ..tlsCertPin = _pin;
      final socksProxy = _proxy(socks);
      expect(socksProxy['type'], 'socks5');
      expect(socksProxy['fingerprint'], _pin);
      final http = _p(Protocol.http)..transportHeaders = '{"X-Test":"1"}';
      final httpProxy = _proxy(http);
      expect((httpProxy['headers'] as YamlMap)['X-Test'], '1');
      final alpn = _p(Protocol.http)
        ..security = 'tls'
        ..alpn = 'h2';
      expect(concordConfigError(alpn), contains('ALPN'));
      final ech = _p(Protocol.socks)..echConfigList = 'QUJD';
      expect(concordConfigError(ech), contains('ECH'));
    });

    test('ssh password/key/host-key', () {
      final p = _p(Protocol.ssh)
        ..sshUser = 'user'
        ..sshPassword = 'pw'
        ..sshHostKeyPin = 'SHA256:abc';
      final proxy = _proxy(p);
      expect(proxy['username'], 'user');
      expect((proxy['host-key'] as YamlList).single, 'SHA256:abc');
      final none = _p(Protocol.ssh);
      expect(concordConfigError(none), contains('SSH'));
    });
  });

  group('transports', () {
    test('ws headers + early data; httpupgrade shape', () {
      final p = _p(Protocol.vless)
        ..security = 'tls'
        ..network = 'ws'
        ..path = '/ws'
        ..host = 'cdn.example'
        ..transportHeaders = '{"X-Test":"1"}'
        ..wsEarlyData = 2048;
      final opts = _proxy(p)['ws-opts'] as YamlMap;
      expect(opts['path'], '/ws');
      expect((opts['headers'] as YamlMap)['Host'], 'cdn.example');
      expect((opts['headers'] as YamlMap)['X-Test'], '1');
      expect(opts['max-early-data'], 2048);
      expect(opts['early-data-header-name'], 'Sec-WebSocket-Protocol');
      final up = _p(Protocol.vless)
        ..security = 'tls'
        ..network = 'httpupgrade'
        ..path = '/up';
      final upProxy = _proxy(up);
      expect(upProxy['network'], 'ws');
      expect((upProxy['ws-opts'] as YamlMap)['v2ray-http-upgrade'], isTrue);
    });

    test('grpc service name; authority/multi refuse', () {
      final p = _p(Protocol.vless)
        ..security = 'tls'
        ..network = 'grpc'
        ..serviceName = 'svc';
      expect((_proxy(p)['grpc-opts'] as YamlMap)['grpc-service-name'], 'svc');
      final auth = _p(Protocol.vless)
        ..network = 'grpc'
        ..grpcAuthority = 'example.test';
      expect(concordConfigError(auth), contains('authority'));
      final multi = _p(Protocol.vless)
        ..network = 'grpc'
        ..mode = 'multi';
      expect(concordConfigError(multi), contains('gRPC mode'));
    });

    test('h2 needs tls; host list splits', () {
      final noTls = _p(Protocol.vless)..network = 'h2';
      expect(concordConfigError(noTls), contains('h2'));
      final p = _p(Protocol.vless)
        ..security = 'tls'
        ..network = 'h2'
        ..path = '/h2'
        ..host = 'a.example,b.example';
      final opts = _proxy(p)['h2-opts'] as YamlMap;
      expect((opts['host'] as YamlList).length, 2);
    });

    test('http transport uses http-opts, not h2-opts', () {
      final p = _p(Protocol.vless)
        ..security = 'tls'
        ..network = 'http'
        ..path = '/obfs'
        ..host = 'cdn.example';
      final proxy = _proxy(p);
      expect(proxy['network'], 'http');
      expect(proxy['h2-opts'], isNull);
      final opts = proxy['http-opts'] as YamlMap;
      expect(opts['method'], 'GET');
      expect((opts['path'] as YamlList).single, '/obfs');
      expect(
        ((opts['headers'] as YamlMap)['Host'] as YamlList).single,
        'cdn.example',
      );
      // TCP HTTP header camouflage rides the same shape.
      final camo = _p(Protocol.vless)
        ..security = 'tls'
        ..headerType = 'http'
        ..host = 'cdn.example';
      expect(_proxy(camo)['network'], 'http');
      final srtp = _p(Protocol.vless)..headerType = 'srtp';
      expect(concordConfigError(srtp), contains('camouflage'));
    });

    test('xhttp extra maps; unknown key refuses; splithttp alias', () {
      final p = _p(Protocol.vless)
        ..security = 'tls'
        ..network = 'splithttp'
        ..path = '/xh'
        ..mode = 'stream-one'
        ..xhttpExtra =
            '{"xPaddingBytes":"100-1000","noGRPCHeader":true,'
            '"xmux":{"maxConcurrency":"16"},'
            '"headers":{"X-Test":"1"}}';
      final proxy = _proxy(p);
      expect(proxy['network'], 'xhttp');
      final opts = proxy['xhttp-opts'] as YamlMap;
      expect(opts['x-padding-bytes'], '100-1000');
      expect(opts['no-grpc-header'], isTrue);
      expect((opts['reuse-settings'] as YamlMap)['max-concurrency'], '16');
      expect((opts['headers'] as YamlMap)['X-Test'], '1');
      final bad = _p(Protocol.vless)
        ..network = 'xhttp'
        ..xhttpExtra = '{"bogusKey":1}';
      expect(concordConfigError(bad), contains('bogusKey'));
    });

    test('kcp/quic/raw network handling', () {
      for (final net in ['kcp', 'quic']) {
        final p = _p(Protocol.vless)..network = net;
        expect(concordConfigError(p), contains('transport'), reason: net);
      }
      final raw = _p(Protocol.vless)
        ..security = 'tls'
        ..network = 'raw';
      expect(_proxy(raw)['network'], isNull);
    });

    test('reality over ws/httpupgrade refuses; grpc ok', () {
      for (final net in ['ws', 'httpupgrade']) {
        final p = _p(Protocol.vless)
          ..security = 'reality'
          ..publicKey = _realityKey
          ..network = net;
        expect(concordConfigError(p), contains('REALITY'), reason: net);
      }
      final grpc = _p(Protocol.vless)
        ..security = 'reality'
        ..publicKey = _realityKey
        ..network = 'grpc';
      expect(concordConfigError(grpc), isNull);
      // REALITY fingerprint defaults chrome (Concord
      // requires one; the Xray builder defaults it too).
      expect(_proxy(grpc)['client-fingerprint'], 'chrome');
      final badKey = _p(Protocol.vless)
        ..security = 'reality'
        ..publicKey = 'short';
      expect(concordConfigError(badKey), contains('public key'));
      final badSid = _p(Protocol.vless)
        ..security = 'reality'
        ..publicKey = _realityKey
        ..shortId = 'abc';
      expect(concordConfigError(badSid), contains('short ID'));
    });
  });

  group('tls semantics', () {
    test('sni never falls back to transport host', () {
      final p = _p(Protocol.vless)
        ..security = 'tls'
        ..network = 'ws'
        ..host = 'cdn.example';
      final proxy = _proxy(p);
      expect(proxy['servername'], isNull);
      expect(
        ((proxy['ws-opts'] as YamlMap)['headers'] as YamlMap)['Host'],
        'cdn.example',
      );
    });

    test('pin rides fingerprint; multi-pin refuses', () {
      final p = _p(Protocol.trojan)
        ..security = 'tls'
        ..tlsCertPin = _pin;
      expect(_proxy(p)['fingerprint'], _pin);
      final legacy = _p(Protocol.trojan)
        ..security = 'tls'
        ..fingerprint = _pin;
      final legacyProxy = _proxy(legacy);
      expect(legacyProxy['fingerprint'], _pin);
      expect(legacyProxy['client-fingerprint'], isNull);
      final multi = _p(Protocol.trojan)
        ..security = 'tls'
        ..tlsCertPin = '$_pin,$_pin';
      expect(concordConfigError(multi), contains('pins'));
    });

    test('ech base64 and query forms; invalid refuses', () {
      final b64 = _p(Protocol.vless)
        ..security = 'tls'
        ..echConfigList = 'QUJD';
      final b64Opts = _proxy(b64)['ech-opts'] as YamlMap;
      expect(b64Opts['enable'], isTrue);
      expect(b64Opts['config'], 'QUJD');
      final query = _p(Protocol.vless)
        ..security = 'tls'
        ..echConfigList = 'example.test+udp://1.1.1.1';
      expect(
        (_proxy(query)['ech-opts'] as YamlMap)['query-server-name'],
        'example.test',
      );
      final bad = _p(Protocol.vless)
        ..security = 'tls'
        ..echConfigList = '!!!';
      expect(concordConfigError(bad), contains('ECH'));
    });

    test('unknown fingerprint refuses; deprecated maps through', () {
      final bad = _p(Protocol.vless)
        ..security = 'tls'
        ..fingerprint = 'netscape';
      expect(concordConfigError(bad), contains('fingerprint'));
      final ok = _p(Protocol.vless)
        ..security = 'tls'
        ..fingerprint = 'randomized';
      expect(_proxy(ok)['client-fingerprint'], 'randomized');
    });

    test('bracketed IPv6 server emits bare, ipv6 forced on', () {
      final p = _p(Protocol.vless)
        ..address = '[2001:db8::10]'
        ..security = 'tls';
      final doc = loadYaml(buildConcordConfig(p)) as YamlMap;
      final proxy = (doc['proxies'] as YamlList).single as YamlMap;
      expect(proxy['server'], '2001:db8::10');
      expect(doc['ipv6'], isTrue);
      final overlay = buildConcordOverlay(endpointAddress: p.address);
      expect(overlay['ipv6'], isTrue);
    });

    test('overlay keeps no persisted selection/fake-ip state', () {
      final overlay = buildConcordOverlay();
      final profile = overlay['profile'] as Map;
      expect(profile['store-selected'], isFalse);
      expect(profile['store-fake-ip'], isFalse);
      expect((overlay['mitm'] as Map)['enable'], isFalse);
      expect(overlay.containsKey('rules'), isFalse);
    });
  });

  group('wiring locks', () {
    String read(String rel) => File(rel).readAsStringSync();

    test('controller guards, journals, proof, orphans', () {
      final c = read('lib/xray/xray_controller.dart');
      // Global shaping Concord cannot apply keeps the
      // normal engine.
      expect(c, contains('settings.muxEnabled'));
      expect(c, contains('settings.fragmentEnabled'));
      expect(c, contains('settings.hy2NoiseDecoy'));
      expect(c, contains('settings.rotateTlsFingerprint'));
      // Gecko sizes: toggle OFF keeps Concord from
      // applying stored sizes.
      expect(c, contains('!settings.geckoPacketSizes'));
      // Journal honesty.
      expect(c, contains('a setting keeps it there'));
      expect(c, contains("concordServed(p) ? 'Concord' : 'sing-box'"));
      // 2205r2 (12): WireGuard proves by data like every
      // protocol; no adoption exemption remains.
      expect(c, contains('no protocol learns at adoption'));
      expect(c, contains("_sessionSidecarKind == 'concord'"));
      // Merged-profile orphan cleanup.
      expect(c, contains("'concord/config.yaml'"));
      expect(c, contains("'concord/selected.bin'"));
    });

    test('shell names CONCORD and gates the proven word', () {
      final s = read('lib/ui/ember/ember_shell.dart');
      expect(s, contains("' • CONCORD'"));
      // 2205r6 (F-1): the proven word gates on the shared
      // predicate; the Concord-WG exclusion lives there.
      expect(s, contains('xraySessionProven(_xray)'));
      final wg = read('lib/ui/ember/wireguard_pages.dart');
      expect(wg, contains("sessionSidecarKind == 'concord'"));
    });

    test('native stop waits out an in-flight start; sweep', () {
      final k = read(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'ConcordCore.kt',
      );
      // 2205r2 (79): stop join bounded so the whole native
      // stop fits the Dart timeout.
      expect(k, contains('starting.join(6_000)'));
      final app = read(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'EmberApplication.kt',
      );
      expect(app, contains('"concord/config.yaml"'));
      expect(app, contains('"concord/fake-ip.cache"'));
    });
  });
}
