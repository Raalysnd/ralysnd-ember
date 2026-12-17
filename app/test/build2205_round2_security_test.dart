/// Build 2205 round 2, security/packaged lane: scan
/// findings 44, 47, 71, 75+86, 88 and new N1-N4. Pure
/// halves run; native/CI halves are pinned by source
/// assertions where they cannot run on the host.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/ruleset_import.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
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

Map<String, dynamic> _socks(XraySettings s) {
  final cfg = jsonDecode(buildTunnelConfig(_p(), s)) as Map<String, dynamic>;
  return (cfg['inbounds'] as List)
      .cast<Map>()
      .firstWhere((i) => i['tag'] == 'socks')
      .cast<String, dynamic>();
}

void main() {
  group('44 Lantern vault fail-closed', () {
    test('document never carries the key; write gated on vault', () {
      final doc = lanternOptionsDoc(
        privateMode: true,
        privateName: 'n',
        privateCountry: 'DE',
        privateCode: 'de',
        selectedTag: 't',
        smartRouting: false,
      );
      expect(doc.containsKey('privateKey'), isFalse);
      expect(
        lanternOptionsMayPersist(hasPrivateKey: true, vaultWriteOk: false),
        isFalse,
      );
      expect(
        lanternOptionsMayPersist(hasPrivateKey: true, vaultWriteOk: true),
        isTrue,
      );
      expect(
        lanternOptionsMayPersist(hasPrivateKey: false, vaultWriteOk: false),
        isTrue,
      );
    });
    test('no plaintext fallback write remains in source', () {
      final src = File('lib/lantern/lantern_controller.dart')
          .readAsStringSync();
      expect(src, isNot(contains("'privateKey': privateKey")));
      expect(src, contains('lanternOptionsMayPersist'));
    });
  });

  group('47 loopback auth default + migration', () {
    test('fresh settings default auth ON', () {
      expect(XraySettings().localProxyAuth, isTrue);
    });
    test('pre-2205 store migrates once: auth on, flag set', () {
      final s = XraySettings.fromJson({'localProxyAuth': false});
      expect(s.localProxyAuth, isTrue);
      expect(s.localProxyAuthMigrated, isTrue);
      expect(s.localProxyAuthJustMigrated, isTrue);
      // A deliberate off AFTER migration is kept.
      final s2 = XraySettings.fromJson({
        'localProxyAuth': false,
        'localProxyAuthMigrated': true,
      });
      expect(s2.localProxyAuth, isFalse);
      expect(s2.localProxyAuthJustMigrated, isFalse);
    });
    test('generation fills empty pair, keeps entered halves', () {
      final s = XraySettings();
      expect(ensureLocalProxyCredentials(s, random: Random(7)), isTrue);
      expect(s.localProxyUser, startsWith('ember-'));
      expect(s.localProxyPass.length, 24);
      expect(s.localProxyAuthReady, isTrue);
      final user = s.localProxyUser;
      final pass = s.localProxyPass;
      expect(ensureLocalProxyCredentials(s, random: Random(9)), isFalse);
      expect(s.localProxyUser, user);
      expect(s.localProxyPass, pass);
      // Half-entered: entered half survives (local-proxy
      // users keep their own credential).
      final half = XraySettings()..localProxyUser = 'mine';
      ensureLocalProxyCredentials(half, random: Random(3));
      expect(half.localProxyUser, 'mine');
      expect(half.localProxyPass, isNotEmpty);
      // Auth off: nothing generated.
      final off = XraySettings()..localProxyAuth = false;
      expect(ensureLocalProxyCredentials(off), isFalse);
      expect(off.localProxyUser, isEmpty);
    });
    test('loopback inbound demands the generated login', () {
      final s = XraySettings();
      ensureLocalProxyCredentials(s, random: Random(11));
      final socks = _socks(s);
      expect(socks['listen'], '127.0.0.1');
      expect(socks['settings']['auth'], 'password');
      final accounts = socks['settings']['accounts'] as List;
      expect(accounts.single['user'], s.localProxyUser);
      expect(accounts.single['pass'], s.localProxyPass);
      // The in-app selection presents the same pair.
      expect(s.inboundAuthReady, isTrue);
      expect(s.inboundAuthUser, s.localProxyUser);
      expect(s.inboundAuthPass, s.localProxyPass);
    });
    test('LAN on without LAN creds: loopback + local login', () {
      final s = XraySettings()
        ..lanShareEnabled = true
        ..lanShareAuth = true;
      ensureLocalProxyCredentials(s, random: Random(13));
      final socks = _socks(s);
      expect(socks['listen'], '127.0.0.1');
      expect(socks['settings']['auth'], 'password');
      expect(
        (socks['settings']['accounts'] as List).single['user'],
        s.localProxyUser,
      );
    });
    test('LAN login wins when ready; deliberate off is noauth', () {
      final s = XraySettings()
        ..lanShareEnabled = true
        ..lanShareAuth = true
        ..lanShareUser = 'lan'
        ..lanSharePass = 'lanpass';
      ensureLocalProxyCredentials(s, random: Random(17));
      expect(_socks(s)['listen'], '0.0.0.0');
      expect(s.inboundAuthUser, 'lan');
      final off = XraySettings()..localProxyAuth = false;
      expect(_socks(off)['settings']['auth'], 'noauth');
      expect(off.inboundAuthReady, isFalse);
    });
    test('password is a vaulted settings secret', () {
      expect(settingsSecretFields, contains('localProxyPass'));
    });
  });

  group('N1 rule-set cleartext + cap', () {
    test('cleartext detection mirrors the subscription rule', () {
      expect(rulesetUrlIsCleartext('http://rules.example.com/r.json'), isTrue);
      expect(
        rulesetUrlIsCleartext('https://rules.example.com/r.json'),
        isFalse,
      );
      expect(rulesetUrlIsCleartext('http://127.0.0.1:8080/r.json'), isFalse);
      expect(rulesetUrlIsCleartext('http://localhost/r.json'), isFalse);
    });
    test('http refused without confirmation, fetched with it', () async {
      var fetched = false;
      Future<String> fetcher(String url) async {
        fetched = true;
        return '{"rules":[]}';
      }

      await expectLater(
        importRemoteRuleset(
          'http://rules.example.com/r.json',
          fetcher: fetcher,
        ),
        throwsA(isA<FormatException>()),
      );
      expect(fetched, isFalse);
      final ok = await importRemoteRuleset(
        'http://rules.example.com/r.json',
        fetcher: fetcher,
        allowCleartext: true,
      );
      expect(ok.totalEntries, 0);
      expect(fetched, isTrue);
    });
    test('body cap enforced while streaming and after fetch', () async {
      await expectLater(
        decodeRulesetBodyCapped(
          Stream.fromIterable([List.filled(10, 97), List.filled(10, 97)]),
          maxBytes: 16,
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        await decodeRulesetBodyCapped(
          Stream.fromIterable([utf8.encode('{"rules":[]}')]),
        ),
        '{"rules":[]}',
      );
      await expectLater(
        importRemoteRuleset(
          'https://rules.example.com/r.json',
          fetcher: (_) async => 'x' * (rulesetBodyMaxBytes + 1),
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('N2/N3/88/71/75 source pins', () {
    String read(String path) => File(path).readAsStringSync();
    test('every engine log copy is scrubbed', () {
      for (final f in [
        'lib/ui/logs_page.dart',
        'lib/ui/ember/lantern_pages.dart',
        'lib/ui/ember/psiphon_pages.dart',
        'lib/ui/ember/aether_pages.dart',
        'lib/ui/ember/openvpn_pages.dart',
        'lib/ui/ember/warp_settings_page.dart',
        'lib/ui/ember/olcrtc_settings_page.dart',
        'lib/ui/ember/dnstt_settings_page.dart',
        'lib/ui/ember/leak_test_page.dart',
        'lib/ui/ember/cfdoctor_page.dart',
      ]) {
        expect(read(f), contains('scrubDiagnosticText'), reason: f);
      }
    });
    test('Arena/cloud/settings surfaces hold FLAG_SECURE', () {
      for (final f in [
        'lib/ui/ember/arena_page.dart',
        'lib/ui/ember/cloud_group_page.dart',
        'lib/ui/ember/ember_settings.dart',
      ]) {
        expect(
          read(f),
          contains('OverlayGuard(child: _buildGuarded'),
          reason: f,
        );
      }
    });
    test('Arena logcat carries no bodies or identifiers', () {
      const kt = 'android/app/src/main/kotlin/com/ralysnd/ember/arena';
      expect(read('$kt/MlmApiManager.kt'), isNot(contains('Body: \$body')));
      expect(read('$kt/StudioDeployer.kt'), isNot(contains('text.take(200)')));
      expect(read('$kt/ArenaStudio.kt'), isNot(contains('user \${user.id}')));
    });
    test('71 exceptions pinned to exactly 4096 in the gate', () {
      final gate = read('../scripts/check-concord-dex.py');
      expect(gate, contains('align == 4096'));
      expect(gate, contains('Residual proof'));
    });
    test('75/86 CI rebuilds core.aar from the pinned source', () {
      final wf = read('../.github/workflows/android.yml');
      expect(wf, contains('check-native-freshness.py --source-only'));
      expect(wf, contains('gomobile bind -trimpath'));
      expect(wf, contains('<redacted-host>'));
    });
    test('N4 no stale plaintext-fallback / filesDir claims', () {
      expect(
        read('lib/xray/store_secrets.dart'),
        isNot(contains('keeps the plaintext document')),
      );
      expect(
        read('lib/xray/sidecar_platform.dart'),
        isNot(contains('filesDir/singbox')),
      );
      expect(
        read('lib/xray/sidecar_platform.dart'),
        contains('noBackupFilesDir/singbox'),
      );
    });
  });
}
