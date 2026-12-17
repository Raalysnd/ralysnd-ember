/// Build 2205 lane B (security/privacy): scan findings
/// 17-23, 43-54, 81-88 — the pure/Dart halves. Native
/// halves are pinned by source assertions where the
/// behaviour cannot run on the host.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/openvpn/openvpn_models.dart';
import 'package:firefox_vpn/ui/ember/app_lock.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/sub_fetcher.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

Profile _p() => Profile(
  id: 'p1',
  name: 'p1',
  protocol: Protocol.vless,
  address: 'srv.example.com',
  port: 443,
  uuidOrPassword: '11111111-2222-3333-4444-555555555555',
  security: 'tls',
  sni: 'srv.example.com',
);

Map<String, dynamic> _decode(String s) =>
    jsonDecode(s) as Map<String, dynamic>;

void main() {
  group('17 IPv6 blackhole in generated config', () {
    test('ipv6Route off: ::/0 from proxy inbounds is blocked', () {
      final s = XraySettings()..ipv6Route = false;
      final cfg = _decode(buildTunnelConfig(_p(), s));
      final rules = (cfg['routing']['rules'] as List).cast<Map>();
      expect(
        rules.any(
          (r) =>
              r['outboundTag'] == 'block' &&
              (r['ip'] as List).contains('::/0'),
        ),
        isTrue,
      );
    });
    test('ipv6Route on: no ::/0 block rule', () {
      final s = XraySettings()..ipv6Route = true;
      final cfg = _decode(buildTunnelConfig(_p(), s));
      final rules = (cfg['routing']['rules'] as List).cast<Map>();
      expect(
        rules.any((r) => (r['ip'] as List? ?? []).contains('::/0')),
        isFalse,
      );
    });
    test('note says captured-and-dropped, never direct', () {
      final note = ipv6UncoveredSessionNote(XraySettings())!;
      expect(note, contains('never sent'));
      expect(note, isNot(contains('Android blocks')));
    });
  });

  group('19 OpenVPN inline secrets', () {
    const config = '''
client
remote vpn.example.com 1194 udp
<ca>
CA-PUBLIC
</ca>
<key>
PRIVATE-KEY-MATERIAL
</key>
<tls-crypt>
STATIC-KEY
</tls-crypt>
auth-user-pass
''';
    test('scrub removes key material, keeps ca + shape', () {
      final scrubbed = scrubOvpnConfig(config);
      expect(scrubbed, isNot(contains('PRIVATE-KEY-MATERIAL')));
      expect(scrubbed, isNot(contains('STATIC-KEY')));
      expect(scrubbed, contains('CA-PUBLIC'));
      expect(scrubbed, contains('<key>'));
    });
    test('extract + restore round-trips', () {
      final secrets = ovpnSecretBlocksOf(config);
      expect(secrets['key'], 'PRIVATE-KEY-MATERIAL');
      expect(secrets['tls-crypt'], 'STATIC-KEY');
      final restored = restoreOvpnConfig(scrubOvpnConfig(config), secrets);
      expect(restored, contains('PRIVATE-KEY-MATERIAL'));
      expect(restored, contains('STATIC-KEY'));
    });
    test('backup json is scrubbed', () {
      final p = OvpnProfile.parse(id: 'x', name: 'x', text: config);
      expect(p.toBackupJson()['config'], isNot(contains('PRIVATE')));
    });
  });

  group('21 diagnostic scrub + log level', () {
    test('scrub removes destinations, links, tokens', () {
      final out = scrubDiagnosticText(
        'dial tcp 203.0.113.7:443 host srv.example.com '
        'vless://uuid@srv.example.com:443?x=1 '
        'token=abcdef0123456789abcdef01 user a@b.example.com',
      );
      expect(out, isNot(contains('203.0.113.7')));
      expect(out, isNot(contains('srv.example.com')));
      expect(out, isNot(contains('vless://')));
      expect(out, isNot(contains('abcdef0123456789')));
      expect(out, isNot(contains('a@b.example.com')));
    });
    test('info/debug only inside detailed window; access none', () {
      final s = XraySettings()..logLevel = 'debug';
      expect(s.effectiveLogLevelAt(1000), 'warning');
      s.detailedLogUntilMs = 2000;
      expect(s.effectiveLogLevelAt(1000), 'debug');
      final cfg = _decode(buildTunnelConfig(_p(), XraySettings()));
      expect(cfg['log']['access'], 'none');
    });
  });

  group('43/44 secret fields + fail-closed vault policy', () {
    test('profile/warp/settings lists carry the scan fields', () {
      for (final f in [
        'sshUser',
        'xhttpExtra',
        'finalMask',
        'spiderX',
        'exitIp',
      ]) {
        expect(profileSecretFields, contains(f), reason: f);
      }
      expect(warpProfileSecretFields, contains('finalMask'));
      expect(settingsSecretFields, contains('configMixins'));
      expect(settingsSecretFields, contains('olcrtcRoom'));
    });
    test('scrub blanks the new fields', () {
      final scrubbed = scrubProfileJson({
        'sshUser': 'root',
        'exitIp': '203.0.113.9',
        'name': 'n',
      });
      expect(scrubbed['sshUser'], '');
      expect(scrubbed['exitIp'], '');
      expect(scrubbed['name'], 'n');
    });
    test('vault failure refuses persistence', () {
      expect(storeDocumentMayPersist(vaultWriteOk: false), isFalse);
      expect(storeDocumentMayPersist(vaultWriteOk: true), isTrue);
    });
  });

  group('47 LAN share fail-closed', () {
    test('sharing without credentials stays loopback', () {
      final s = XraySettings()
        ..lanShareEnabled = true
        ..lanShareAuth = false;
      final cfg = _decode(buildTunnelConfig(_p(), s));
      final socks = (cfg['inbounds'] as List).cast<Map>().firstWhere(
        (i) => i['tag'] == 'socks',
      );
      expect(socks['listen'], '127.0.0.1');
    });
    test('sharing with credentials listens LAN + auth', () {
      final s = XraySettings()
        ..lanShareEnabled = true
        ..lanShareAuth = true
        ..lanShareUser = 'u'
        ..lanSharePass = 'p';
      final cfg = _decode(buildTunnelConfig(_p(), s));
      final socks = (cfg['inbounds'] as List).cast<Map>().firstWhere(
        (i) => i['tag'] == 'socks',
      );
      expect(socks['listen'], '0.0.0.0');
      expect(socks['settings']['auth'], 'password');
    });
  });

  group('51 direct DNS is DoH', () {
    test('defaultDirectDns is encrypted', () {
      expect(defaultDirectDns, startsWith('https://'));
      final s = XraySettings()..customDirectDomains = ['example.ir'];
      final cfg = _decode(buildTunnelConfig(_p(), s));
      final servers = cfg['dns']['servers'].toString();
      expect(servers, contains('https://dns.alidns.com/dns-query'));
      expect(servers, isNot(contains("'223.5.5.5'")));
    });
  });

  group('53 PIN PBKDF2 v3', () {
    test('210k rounds, length-gated verify, upgrade path', () {
      expect(pinHashIterations, 210000);
      final settings = AppSettings();
      settings.appLockPinHash = pinHashOf('1234');
      expect(settings.appLockPinHash, startsWith('v3:210000:'));
      expect(pinMatches(settings, '123'), isFalse);
      expect(pinMatches(settings, '12345'), isFalse);
      expect(pinMatches(settings, '1234'), isTrue);
      expect(pinMatches(settings, '9999'), isFalse);
      expect(storedPinHashIsLegacy(settings), isFalse);
    });
  });

  group('82 allowInsecure import warning', () {
    test('counted + warned, never silent', () {
      final r = parseLinksDetailed(
        'vless://11111111-2222-3333-4444-555555555555@'
        'srv.example.com:443?security=tls&allowInsecure=1#x',
      );
      expect(r.insecureCount, 1);
      expect(allowInsecureImportWarning(r.insecureCount), contains('TLS'));
      expect(allowInsecureImportWarning(0), isNull);
    });
  });

  group('85 cleartext subscription refused', () {
    test('http non-loopback throws before any socket', () async {
      await expectLater(
        fetchSubscription('http://subs.example.com/token'),
        throwsA(isA<SubFetchException>()),
      );
    });
  });

  group('native source pins (18/20/22/23/54/81/87)', () {
    String read(String path) => File(path).readAsStringSync();
    const kt = 'android/app/src/main/kotlin/com/ralysnd/ember';
    test('OpenVPN blackholes IPv6', () {
      final src = read('$kt/OpenVpnService.kt');
      expect(src, contains('IPV6_BLACKHOLE'));
      expect(src, contains('::/0 (blackhole)'));
    });
    test('vault heal never wipes key with other entries', () {
      final src = read('$kt/OpenVpnVault.kt');
      expect(src, contains('otherEntriesRemain'));
      expect(src, contains('saveSecretVerified'));
    });
    test('panels vault their records', () {
      for (final f in [
        'GozargahPanel',
        'NovaPanel',
        'SpiderPanel',
        'NetraPanel',
        'EdgeGateway',
      ]) {
        expect(read('$kt/arena/$f.kt'), contains('saveSecretVerified'),
            reason: f);
      }
    });
    test('manifest backup off + excludes present', () {
      expect(read('android/app/src/main/AndroidManifest.xml'),
          contains('android:allowBackup="false"'));
      final rules = read('android/app/src/main/res/xml/backup_rules.xml');
      for (final x in ['vpn.xml', 'masque_sni.xml', 'ember_widget.xml',
          'wg_endpoint_memory.json']) {
        expect(rules, contains(x), reason: x);
      }
    });
    test('signin clears cookies; scanner checks cert name; crash scrubbed',
        () {
      expect(read('lib/ui/browser_signin_page.dart'),
          contains('clearCookies'));
      final scanner = read('$kt/arena/ArenaQuickScanner.kt');
      expect(scanner, contains('NameCheckingTrust'));
      expect(scanner, isNot(contains('TrustEverything')));
      expect(read('$kt/CrashLog.kt'), contains('fun scrub('));
    });
  });
}
