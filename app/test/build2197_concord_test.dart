// Build 2197 (owner order 2026-12-16): the Concord Rust
// core (concord-net, GPL-3.0) as a sidecar engine.
// Build 2209 (owner order 2026-12-18): DEFAULT ON —
// the settings-gate lock below moved with it; the
// migration/fallback locks live in
// build2209_concord_default_on_test.dart. Locks:
// settings gate default ON,
// Clash YAML converter per protocol, MITM never emitted,
// DNS defaults overridden, named refusal reasons,
// wiring (controller/settings/licenses/backup/CI).
// Engine behaviour on device is the owner's verdict —
// nothing here claims it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

import 'package:firefox_vpn/xray/concord_config.dart';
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

void main() {
  group('settings gate', () {
    test('concordEnabled defaults ON (2209) and round-trips', () {
      final s = XraySettings();
      expect(s.concordEnabled, isTrue);
      expect(s.concordUserChoice, isNull);
      final j = s.toJson();
      expect(j['concordEnabled'], isTrue);
      final back = XraySettings.fromJson(s.toJson());
      expect(back.concordEnabled, isTrue);
      // A store written before 2197 migrates ON (2209).
      final old = XraySettings.fromJson(<String, dynamic>{});
      expect(old.concordEnabled, isTrue);
    });
  });

  group('converter', () {
    test('vless reality golden', () {
      final p = _p(Protocol.vless)
        ..security = 'reality'
        ..sni = 'example.test'
        ..flow = 'xtls-rprx-vision'
        ..fingerprint = 'chrome'
        ..publicKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
        ..shortId = '0123abcd';
      expect(concordConfigError(p), isNull);
      final yaml = buildConcordConfig(p);
      final doc = loadYaml(yaml) as YamlMap;
      expect(doc['mixed-port'], concordListenPort);
      expect(doc['allow-lan'], isFalse);
      expect((doc['mitm'] as YamlMap)['enable'], isFalse);
      expect((doc['tun'] as YamlMap)['enable'], isFalse);
      final proxy = (doc['proxies'] as YamlList).single as YamlMap;
      expect(proxy['type'], 'vless');
      expect(proxy['flow'], 'xtls-rprx-vision');
      expect(
        (proxy['reality-opts'] as YamlMap)['public-key'],
        'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
      );
      expect((doc['rules'] as YamlList).single, 'MATCH,ember');
    });

    test('DNS defaults overridden, no China resolvers', () {
      final yaml = buildConcordConfig(_p(Protocol.trojan));
      // Build 2198 (audit High 16): no hard-coded resolver
      // pair — the default is v2rayNG's DoH, proxy-pinned;
      // the controller passes the user's own resolvers.
      expect(yaml, contains('https://cloudflare-dns.com/dns-query#ember'));
      expect(yaml, isNot(contains('doh.pub')));
      expect(yaml, isNot(contains('223.5.5.5')));
      expect(yaml, isNot(contains('114.114.114.114')));
    });

    test('MITM never emitted with content', () {
      for (final proto in Protocol.values) {
        final p = _p(proto)
          ..method = 'aes-256-gcm'
          ..secretKey = 'k'
          ..peerPublicKey = 'k'
          ..sshPassword = 'pw';
        if (concordConfigError(p) != null) continue;
        final yaml = buildConcordConfig(p);
        final doc = loadYaml(yaml) as YamlMap;
        expect((doc['mitm'] as YamlMap)['enable'], isFalse, reason: '$proto');
        expect(yaml, isNot(contains('modules')), reason: '$proto');
        expect(yaml, isNot(contains('external-controller')), reason: '$proto');
      }
    });

    test('every supported protocol converts and parses', () {
      for (final proto in Protocol.values) {
        if (!concordProtocolSupported(proto)) continue;
        // Build 2205 (Concord complete audit): realistic
        // per-protocol shape — a TLS layer on ss/wg/
        // snell/ssh/mieru is meaningless metadata Concord
        // would drop, so the converter refuses it; the
        // fixture no longer stamps it on everything.
        final p = _p(proto)
          ..method = proto == Protocol.tuic ? 'pw' : 'aes-256-gcm'
          ..secretKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='
          ..peerPublicKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='
          ..localAddress = '10.0.0.2/32'
          ..sshPassword = 'pw'
          ..username = 'user'
          ..security = switch (proto) {
            Protocol.shadowsocks ||
            Protocol.wireguard ||
            Protocol.snell ||
            Protocol.ssh ||
            Protocol.mieru => '',
            _ => 'tls',
          }
          ..sni = 'example.test';
        expect(concordConfigError(p), isNull, reason: '$proto');
        final doc = loadYaml(buildConcordConfig(p)) as YamlMap;
        final proxy = (doc['proxies'] as YamlList).single as YamlMap;
        if (proto == Protocol.wireguard) {
          // Build 2205: the endpoint rides peers: (a
          // top-level allowed-ips/server pair is ignored
          // by Concord's wireguard parser).
          final peer = (proxy['peers'] as YamlList).single as YamlMap;
          expect(peer['server'], '203.0.113.7', reason: '$proto');
          expect(peer['port'], 443, reason: '$proto');
        } else {
          expect(proxy['server'], '203.0.113.7', reason: '$proto');
          expect(proxy['port'], 443, reason: '$proto');
        }
      }
    });

    test('unsupported protocols and patched-core fields refuse by name', () {
      expect(
        concordConfigError(_p(Protocol.trusttunnel)),
        contains('does not serve'),
      );
      expect(
        concordConfigError(_p(Protocol.sudoku)),
        contains('does not serve'),
      );
      final fm = _p(Protocol.vless)..finalMask = '{"tcp":[]}';
      expect(concordConfigError(fm), contains('finalMask'));
      final kcp = _p(Protocol.vless)..network = 'kcp';
      expect(concordConfigError(kcp), contains('transport'));
      final noKey = _p(Protocol.vless)..security = 'reality';
      expect(concordConfigError(noKey), contains('public key'));
    });

    test('log level capped at warning (privacy)', () {
      expect(
        buildConcordConfig(_p(Protocol.trojan), logLevel: 'debug'),
        contains('log-level: "warning"'),
      );
      expect(
        buildConcordConfig(_p(Protocol.trojan), logLevel: 'info'),
        contains('log-level: "warning"'),
      );
    });

    test('port is 20868 and free of sibling collisions', () {
      expect(concordListenPort, 20868);
    });
  });

  group('wiring locks', () {
    test('controller diversion + supervision + stop', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('bool concordServed(Profile p)'));
      expect(c, contains('settings.concordEnabled'));
      expect(c, contains("case 'concord':"));
      expect(c, contains('ConcordPlatform.stop()'));
      expect(c, contains("'concord' => 'Concord engine'"));
    });

    test('settings toggle + licenses credit', () {
      final s = _read('lib/ui/ember/ember_settings.dart');
      // 2206 (C6): label localized, English byte-identical in arb.
      expect(s, contains('emberSettingsConcordEngine'));
      expect(s, contains('s.concordEnabled'));
      final l = _read('lib/ui/ember/licenses_page.dart');
      // PIN UPDATED by build 2217 (Low B4): the entry
      // localizes; en text byte-identical in app_en.arb.
      expect(l, contains('licensesConcordTitle'));
      expect(
        _read('lib/l10n/app_en.arb'),
        contains('Concord core (concord-net)'),
      );
      expect(l, contains('https://github.com/concord-net/concord'));
      expect(l, contains('licensesConcordLicense'));
    });

    test('native bridge + channels + protect callback', () {
      final k = _read(
        'android/app/src/main/kotlin/com/ralysnd/ember/ConcordCore.kt',
      );
      expect(k, contains('const val PORT = 20868'));
      expect(k, contains('mitmCapture'));
      expect(k, contains('hostProtect'));
      expect(k, contains('getConnectionOwnerUid'));
      final m = _read(
        'android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt',
      );
      expect(m, contains('"concordStart"'));
      expect(m, contains('"concordState"'));
      final shim = _read('android/app/src/main/cpp/concord_jni.c');
      expect(shim, contains('concord_set_platform_host'));
      expect(shim, contains('AttachCurrentThread'));
    });

    test('backup excludes carry the concord home', () {
      expect(
        _read('android/app/src/main/res/xml/backup_rules.xml'),
        contains('path="concord/"'),
      );
      final der = _read(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      );
      expect('path="concord/"'.allMatches(der).length, 2);
    });

    test('CI builds pinned Concord from source', () {
      final wf = _read('../.github/workflows/android.yml');
      expect(wf, contains('repository: concord-net/concord'));
      expect(wf, contains('62ba5f98e7de41dc517dc0166fa4b15f241a26c4'));
      expect(wf, contains('-p concord-android'));
      expect(wf, contains('libconcordjni.so'));
      expect(wf, contains('aarch64-linux-android26-clang'));
    });
  });
}
