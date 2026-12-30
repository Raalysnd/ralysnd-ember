// Build 2198 lane D (2197 audit High 13-20, 25, 28 +
// Concord/sidecar mediums): Concord converter refusal
// completeness + settings DNS, DPI Lab / ByeDPI /
// watchdog sidecar gates, plain-WG fallback parsing,
// config-builder loopback chaining lock, native
// lifecycle source locks.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

import 'package:firefox_vpn/xray/concord_config.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/dpi_lab.dart';
import 'package:firefox_vpn/xray/iran_features_2147.dart';
import 'package:firefox_vpn/xray/shapes.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _read(String rel) => File(rel).readAsStringSync();

Profile _p(Protocol proto) => Profile(
  id: 't1',
  name: 'test',
  protocol: proto,
  address: '203.0.113.7',
  port: 443,
  uuidOrPassword: '6a4f3bc1-2c44-4a43-a5a3-3f1a2b0e6a11',
);

Map<dynamic, dynamic> _proxy(String yaml) =>
    ((loadYaml(yaml) as YamlMap)['proxies'] as YamlList).single as YamlMap;

void main() {
  group('High 17 converter refusals', () {
    test('dropped fields refuse by name', () {
      expect(
        concordConfigError(_p(Protocol.vless)..xhttpExtra = '{"a":1}'),
        contains('XHTTP extra'),
      );
      expect(
        concordConfigError(_p(Protocol.vless)..transportHeaders = '{"X":"y"}'),
        contains('transport headers'),
      );
      // Build 2205 Concord-complete: valid ECH rides;
      // an invalid list still refuses by name.
      expect(
        concordConfigError(_p(Protocol.vless)..echConfigList = '!!!'),
        contains('ECH'),
      );
      expect(
        concordConfigError(_p(Protocol.socks)..addressMode = 'gateway'),
        contains('gateway'),
      );
      expect(
        concordConfigError(
          _p(Protocol.wireguard)
            ..secretKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='
            ..peerPublicKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='
            ..wgFallbackEndpoints = '198.51.100.2:51820',
        ),
        contains('fallback endpoints'),
      );
      // Gecko rides in 2205; an unknown obfs refuses.
      expect(
        concordConfigError(
          _p(Protocol.hysteria2)
            ..obfs = 'unknown-obfs'
            ..obfsPassword = 'x',
        ),
        contains('unknown-obfs'),
      );
      expect(
        concordConfigError(
          _p(Protocol.shadowsocks)
            ..method = 'aes-256-gcm'
            ..plugin = 'obfs-local;obfs=http;obfs-host=x;weird=1',
        ),
        contains('plugin option'),
      );
    });

    test('obfs-local spelling normalizes to obfs', () {
      final p = _p(Protocol.shadowsocks)
        ..method = 'aes-256-gcm'
        ..plugin = 'obfs-local;obfs=http;obfs-host=example.test';
      expect(concordConfigError(p), isNull);
      expect(_proxy(buildConcordConfig(p))['plugin'], 'obfs');
    });

    test('WG peer allowed-ips/keepalive emitted; dns not', () {
      final p = _p(Protocol.wireguard)
        ..secretKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='
        ..peerPublicKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='
        ..localAddress = '10.0.0.2/32'
        ..wgAllowedIPs = '10.0.0.0/8, 192.168.0.0/16'
        ..wgDns = '10.0.0.1'
        ..keepAlive = 25;
      final proxy = _proxy(buildConcordConfig(p));
      // Build 2205: allowed-ips rides the peer (top-level
      // is ignored by Concord); .conf DNS is not emitted
      // (Settings DNS governs every engine).
      final peer = (proxy['peers'] as YamlList).single as YamlMap;
      expect(peer['allowed-ips'], ['10.0.0.0/8', '192.168.0.0/16']);
      expect(proxy.containsKey('dns'), isFalse);
      expect(proxy['persistent-keepalive'], 25);
    });

    test('udp only where the protocol relays it', () {
      expect(
        _proxy(buildConcordConfig(_p(Protocol.ssh)..sshPassword = 'x'))
            .containsKey('udp'),
        isFalse,
      );
      expect(_proxy(buildConcordConfig(_p(Protocol.trojan)))['udp'], isTrue);
      expect(
        _proxy(buildConcordConfig(_p(Protocol.trojan), udpEnabled: false))
            .containsKey('udp'),
        isFalse,
      );
    });
  });

  group('High 16 Concord DNS from settings', () {
    test('user resolvers proxy-pinned, local only bootstrap', () {
      final yaml = buildConcordConfig(
        _p(Protocol.trojan),
        dnsServers: const ['https://dns.example/dns-query', 'tcp://9.9.9.9'],
        localDns: '192.168.1.1',
      );
      final dns = (loadYaml(yaml) as YamlMap)['dns'] as YamlMap;
      expect(dns['nameserver'], [
        'https://dns.example/dns-query#ember',
        'tcp://9.9.9.9#ember',
      ]);
      expect(dns['default-nameserver'], ['192.168.1.1']);
      expect(dns['proxy-server-nameserver'], ['192.168.1.1']);
      expect(yaml, isNot(contains('8.8.8.8')));
    });

    test('default is v2rayNG DoH proxy-pinned, not hard-coded pair', () {
      final yaml = buildConcordConfig(_p(Protocol.trojan));
      expect(yaml, contains('https://cloudflare-dns.com/dns-query#ember'));
      expect(yaml, isNot(contains('https://8.8.8.8/dns-query')));
    });

    test('controller passes settings resolvers', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('dnsServers: primaryResolvers(settings)'));
      expect(c, contains('localDns: settings.localDns'));
    });
  });

  group('High 13 plain-WG fallback endpoints', () {
    test('bracketed IPv6, dedupe, primary-equal skipped', () {
      final eps = parseWgFallbackEndpoints(
        '[2001:db8::1]:51820, 198.51.100.2:51820, '
        '198.51.100.2:51820, 2001:db8::2:51820, bad, h:0',
      );
      expect(eps, [
        (host: '2001:db8::1', port: 51820),
        (host: '198.51.100.2', port: 51820),
      ]);
      final p = _p(Protocol.wireguard)
        ..address = '198.51.100.2'
        ..port = 51820
        ..wgFallbackEndpoints = '198.51.100.2:51820, 203.0.113.9:51820';
      final cands = wgConnectCandidates(p);
      expect(cands.length, 2);
      expect(cands[1].address, '203.0.113.9');
    });

    test('walk dials the candidate copy, not selected-by-id', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(
        c,
        contains('_connectWithFallbackGroup(firstOverride: candidate)'),
      );
      expect(c, contains('_connectSelected(profileOverride: firstOverride)'));
    });
  });

  group('High 14/15/19 desync + shape gates', () {
    test('tcpDesyncApplies by protocol/transport/SNI anchor', () {
      expect(tcpDesyncApplies(_p(Protocol.wireguard), 'zap-fake'), isFalse);
      expect(tcpDesyncApplies(_p(Protocol.hysteria2), 'zap-fake'), isFalse);
      expect(
        tcpDesyncApplies(_p(Protocol.vless)..network = 'kcp', 'zap-fake'),
        isFalse,
      );
      // SNI-anchored strategy on a plain dial: no anchor.
      expect(tcpDesyncApplies(_p(Protocol.trojan), 'zap-split'), isFalse);
      expect(
        tcpDesyncApplies(
          _p(Protocol.trojan)
            ..security = 'tls'
            ..sni = 'example.test',
          'zap-split',
        ),
        isTrue,
      );
      // PIN UPDATED by build 2259 (scan H1): SS ignores
      // dialerProxy, so the desync hop never shapes it.
      expect(tcpDesyncApplies(_p(Protocol.shadowsocks), 'zap-fake'), isFalse);
      expect(tcpDesyncApplies(_p(Protocol.socks), 'zap-fake'), isTrue);
    });

    test('shapes exclude UDP transports', () {
      expect(
        shapesFor(_p(Protocol.vless)..security = 'tls'),
        contains(shapeFragment),
      );
      expect(
        shapesFor(
          _p(Protocol.vless)
            ..security = 'tls'
            ..network = 'kcp',
        ),
        [shapeStock],
      );
    });

    test('Lab eligibility excludes shadow-tls and gateway', () {
      final st = _p(Protocol.shadowsocks)
        ..method = 'aes-256-gcm'
        ..plugin = 'shadow-tls;host=example.test;password=x;version=3';
      expect(dpiLabEligible(st), isFalse);
      expect(
        dpiLabEligible(_p(Protocol.socks)..addressMode = 'gateway'),
        isFalse,
      );
    });

    test('controller sidecar stand-downs wired', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('if (servedViaSidecar(p)) return null;'));
      expect(c, contains('DPI Lab did not run'));
      expect(c, contains('_sessionSidecarPort != 0 || servedViaSidecar(p)'));
      // PIN UPDATED by build 2233 (#3 Disorder): the
      // effective hop replaces the raw hand pick.
      expect(c, contains('tcpDesyncApplies(p, effectiveHop)'));
      expect(c, contains('tcpDesyncApplies(next, switchHop)'));
    });

    test('config builder never chains onto the sidecar hop', () {
      final p = _p(Protocol.vless)
        ..security = 'tls'
        ..zapretStrategy = 'zap-fake';
      final cfg = jsonDecode(
        buildTunnelConfig(
          p,
          XraySettings(),
          psiphonUnderlay: true,
          warpUnderlay: true,
          sidecarSocksPort: 20868,
        ),
      ) as Map<String, dynamic>;
      final tags = [
        for (final o in cfg['outbounds'] as List) (o as Map)['tag'],
      ];
      expect(tags, isNot(contains('zapret-underlay')));
      expect(tags, isNot(contains('psiphon-underlay')));
      expect(tags, isNot(contains('warp-underlay')));
      final proxy = (cfg['outbounds'] as List).first as Map;
      expect(proxy['protocol'], 'socks');
      expect(proxy.containsKey('streamSettings'), isFalse);
    });
  });

  group('High 18 Concord pre-emption gates', () {
    test('controller gates wired', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(
        c,
        contains('p.shadowTlsPlugin != null && !settings.shadowTlsFronting'),
      );
      expect(
        c,
        contains('p.protocol == Protocol.ssh && !settings.sidecarSshEnabled'),
      );
      expect(c, contains('settings.wgWstunnel'));
      expect(c, contains('_wgPeersFor(p).length > 1'));
    });
  });

  group('High 20/25/28 lifecycle', () {
    test('Concord start is off the single worker, stop truthful', () {
      final k = _read(
        'android/app/src/main/kotlin/com/ralysnd/ember/ConcordCore.kt',
      );
      expect(k, contains('Thread({'));
      expect(k, contains('generation.incrementAndGet()'));
      expect(k, contains('listener is still open after stop'));
      expect(k, isNot(contains('"2197"')));
      expect(k, contains('libconcordjni.so'));
    });

    test('SubprocessCore stop verifies death', () {
      final k = _read(
        'android/app/src/main/kotlin/com/ralysnd/ember/SubprocessCore.kt',
      );
      expect(k, contains('fun stop(stopGen: Long = -1): Boolean'));
      expect(k, contains('did not stop'));
      expect(k, contains('bytesWritten'));
    });

    test('sidecar configs deleted at teardown and failed start', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('_deleteSidecarConfigs'));
      expect(c, contains("'concord/ember.yaml'"));
      expect(c, contains("'mieru/client-config.json'"));
    });

    test('JNI null guards', () {
      final c = _read('android/app/src/main/cpp/concord_jni.c');
      expect(c, contains('source == NULL || target == NULL'));
      expect(c, contains('session == 0 || data == NULL'));
    });
  });
}
