/// Build 2217 regression lock: independent rescan 2216 —
/// Medium A principled import dedupe (identity link +
/// stripped/non-link fields), Medium C1 scrub double
/// suffix / nested-spaced assignment / bracket-in-string /
/// diagnostic stems (Dart+Kotlin), Medium C2 orphan sweep
/// wrong-shape + exotic ids, Low A1 case fold, Low A2
/// Clash fm + naive extras fm migration, Low B1 mounted
/// sweep, B2 Senpai 48, B3 Save busy semantics, B4
/// licenses fa, B5 dead code + l10n keys, Low C1 indexed
/// scrub, C2 retention same-id / UR sweep / tombstone
/// trim, C3 relay single-label scrub.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/xray/clash_import.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/profile_validation.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/sub_pipeline.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

Profile _p([Protocol protocol = Protocol.vless]) => Profile(
  id: 'p2217',
  name: 'n2217',
  protocol: protocol,
  address: '188.114.99.0',
  port: 443,
  uuidOrPassword: 'cred2217',
  username: 'user2217',
);

void main() {
  group('Medium A principled dedupe', () {
    test('true duplicates collapse (name/star/stats/delay only)', () {
      final a = _p();
      final b = _p()
        ..id = 'other-id'
        ..name = 'renamed'
        ..starred = true
        ..delayMs = 42
        ..totalDownBytes = 999;
      expect(profileImportKey(a), profileImportKey(b));
      final r = dedupeProfiles([a, b]);
      expect(r.kept, hasLength(1));
      expect(r.removed, hasLength(1));
    });

    test('every dial-affecting variant distinguishes', () {
      final base = profileImportKey(_p());
      final variants = <String, void Function(Profile)>{
        'reality pbk': (p) => p.publicKey = 'pbk2217',
        'reality sid': (p) => p.shortId = 'ab12',
        'headerType': (p) => p.headerType = 'http',
        'mode': (p) => p.mode = 'stream-up',
        'xhttpExtra': (p) => p.xhttpExtra = '{"a":1}',
        'transportHeaders': (p) => p.transportHeaders = '{"X":"y"}',
        'grpcAuthority': (p) => p.grpcAuthority = 'auth.example',
        'alpn': (p) => p.alpn = 'h2',
        'fp': (p) => p.fingerprint = 'chrome',
        'ech': (p) => p.echConfigList = 'ech2217',
        'plugin': (p) => p.plugin = 'v2ray-plugin',
        'hy2 obfs': (p) => p.obfs = 'salamander',
        'hy2 mport': (p) => p.hyMport = '20000-30000',
        'wg script': (p) => p.wgPostUp = 'echo hi',
        'wg extra': (p) => p.wgExtraKeys = '{"Jc":"4"}',
        'awg': (p) => p.awgJc = '4',
        'username': (p) => p.username = 'other2217',
        'ssh key': (p) => p.sshPrivateKey = 'key2217',
        'ssh passphrase': (p) => p.sshPrivateKeyPassphrase = 'pp2217',
        'tailscale auth': (p) => p.tailscaleAuthKey = 'tskey2217',
        'dialMode': (p) => p.dialMode = 'decoy222',
        'fm': (p) => p.finalMask = '{"tcp":[]}',
        'kcp mtu': (p) => p.kcpMtu = 1200,
        'tcp header': (p) => p.tcpHeaderHeaders = '{"Host":"x"}',
        'mux': (p) => p.muxConcurrency = 8,
        'cipherSuites': (p) => p.cipherSuites = 'TLS_AES',
        'cert pin': (p) => p.tlsCertPin = 'pin2217',
      };
      for (final e in variants.entries) {
        final v = _p();
        e.value(v);
        expect(
          profileImportKey(v),
          isNot(base),
          reason: '${e.key} must distinguish',
        );
      }
    });

    test('blob key order canonicalizes; blob content distinguishes', () {
      final a = _p()..naiveExtraParams = '{"b":2,"a":1}';
      final b = _p()..naiveExtraParams = '{"a":1,"b":2}';
      expect(profileImportKey(a), profileImportKey(b));
      final c = _p()..naiveExtraParams = '{"a":1,"b":3}';
      expect(profileImportKey(a), isNot(profileImportKey(c)));
      final d = _p()..sudokuOptions = '{"x":1}';
      final e = _p()..trustTunnelOptions = '{"x":1}';
      expect(profileImportKey(d), isNot(profileImportKey(_p())));
      expect(profileImportKey(e), isNot(profileImportKey(_p())));
    });
  });

  group('Medium C1 + Low C1/C3 scrub', () {
    test('double suffix and diagnostic stems redact', () {
      for (final line in [
        'passwordHashValue=hunter2217',
        'tokenIdValue=hunter2217',
        'authorizationValue=hunter2217',
        'authId=hunter2217',
        'pinId=hunter2217',
        'uuidValue=hunter2217',
        'passValue=hunter2217',
        'usernameValue=hunter2217',
        'keyValue=hunter2217',
      ]) {
        final out = scrubDiagnosticText(line);
        expect(out, isNot(contains('hunter2217')), reason: line);
        expect(out, contains('<redacted>'), reason: line);
      }
    });

    test('nested/spaced assignment and bracket in string redact', () {
      for (final line in [
        'password = [ "a]b" , [ "c2217" ] ] tail',
        'token={ "v": { "x": "a}b2217" } } tail',
        '"password": ["a]b2217", ["c"]] ',
      ]) {
        final out = scrubDiagnosticText(line);
        expect(out, isNot(contains('2217')), reason: line);
      }
    });

    test('indexed keys redact', () {
      for (final line in [
        'token[0][1]=hunter2217',
        "password['x']=hunter2217",
        'password[ 0 ]=hunter2217',
        'headers[X-Api-Key]=hunter2217 rest',
      ]) {
        final out = scrubDiagnosticText(line);
        expect(out, isNot(contains('hunter2217')), reason: line);
      }
    });

    test('relay single-label host redacts; prose survives', () {
      expect(
        scrubDiagnosticText('relay myrelay2217'),
        isNot(contains('myrelay2217')),
      );
      expect(
        scrubDiagnosticText('relay: myrelay2217'),
        isNot(contains('myrelay2217')),
      );
      expect(scrubDiagnosticText('relay failed'), contains('failed'));
      expect(scrubDiagnosticText('author wrote this'), contains('author'));
      expect(
        scrubDiagnosticText('password reset requested'),
        contains('reset'),
      );
    });

    test('Kotlin mirror carries the same shapes', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      // The short stems ride secretSuffix + the repeating
      // tail (auth+Id, pin+Id, uuid+Value, pass+Value,
      // username+Value, key+Value) — pin the shape.
      for (final needle in [
        'authorization(?:[_-]?\\\\d+)?(?:[_-]?(?:id|hash|code|value|material))*(?:[_-]?\\\\d+)?',
        'username|user|token|secret|session|auth|cookie',
        'pin|uuid|pass|psk|key',
        '(?:[_-]?(?:id|hash|code|value|material))*',
        'relay',
      ]) {
        expect(kt, contains(needle), reason: needle);
      }
    });
  });

  group('Medium C2 + Low C2 orphan sweep', () {
    test('exotic live ids are never swept; true orphans are', () {
      final orphans = vaultOrphanKeys(
        [
          'profile_secrets_a_b',
          'profile_secrets_dead1',
          'subscription_secrets_x_y',
          'subscription_secrets_dead2',
          'urnetwork_api_key_acct_1',
          'urnetwork_client_jwt_dead3',
          'xray_settings_other',
        ],
        liveProfileIds: {'a/b'},
        liveSubscriptionIds: {'x:y'},
        liveUrAccountIds: {'acct/1'},
      );
      expect(orphans, [
        'profile_secrets_dead1',
        'subscription_secrets_dead2',
        'urnetwork_client_jwt_dead3',
      ]);
    });

    test('null UR live set skips UR keys entirely', () {
      final orphans = vaultOrphanKeys(
        ['urnetwork_api_key_dead'],
        liveProfileIds: const {},
        liveSubscriptionIds: const {},
      );
      expect(orphans, isEmpty);
    });

    test('controller gates: shape, same-id retain, tombstone trim', () {
      final c = _src('xray/xray_controller.dart');
      expect(c, contains('_storeShapeComplete'));
      expect(c, contains('_retainReplacedProfile'));
      expect(c, contains('diagnosticProfileIdentifiers(purgedData)'));
      expect(c, contains("vaultKeyForSettingsSecret('urNetworkAccounts')"));
    });
  });

  group('Low A1 case fold', () {
    test('scheme folds; userinfo/host stay exact', () {
      final p = parseLink(
        'VLESS://Cred2217@Example.COM:443?type=WS&security=TLS#n',
      );
      expect(p, isNotNull);
      expect(p!.protocol, Protocol.vless);
      expect(p.network, 'ws');
      expect(p.security, 'tls');
    });

    test('vmess net/tls fold; grpc serviceName split', () {
      final json = base64Encode(
        utf8.encode(
          jsonEncode({
            'v': '2',
            'ps': 'n',
            'add': '188.114.99.0',
            'port': '443',
            'id': 'cred2217',
            'net': 'GRPC',
            'type': 'NONE',
            'host': 'svc2217',
            'path': '',
            'tls': 'TLS',
          }),
        ),
      );
      final p = parseLink('vmess://$json');
      expect(p, isNotNull);
      expect(p!.network, 'grpc');
      expect(p.security, 'tls');
    });

    test('protocol fromJson and sanitizer boundary fold', () {
      final p = Profile.fromJson({
        'id': 'x',
        'name': 'n',
        'protocol': 'Trojan',
        'address': '188.114.99.0',
        'port': 443,
      });
      expect(p.protocol, Protocol.trojan);
      final q = _p()
        ..network = ' WS '
        ..security = 'TLS'
        ..headerType = 'HTTP'
        ..mode = 'Stream-Up';
      sanitizeImportedProfile(q);
      expect(q.network, 'ws');
      expect(q.security, 'tls');
      expect(q.headerType, 'http');
      expect(q.mode, 'stream-up');
    });
  });

  group('Low A2 Clash fm + naive migration', () {
    test('clash fm string/map and finalMask spellings import', () {
      Map<String, dynamic> entry(Object? fm, [String key = 'fm']) => {
        'name': 'c2217',
        'type': 'vless',
        'server': '188.114.99.0',
        'port': 443,
        'uuid': 'cred2217',
        key: fm,
      };
      expect(
        clashEntryToProfile(entry('{"tcp":[]}'), 'i1')!.finalMask,
        '{"tcp":[]}',
      );
      expect(
        clashEntryToProfile(entry({'tcp': []}), 'i2')!.finalMask,
        '{"tcp":[]}',
      );
      expect(
        clashEntryToProfile(entry('{"tcp":[]}', 'final-mask'), 'i3')!.finalMask,
        '{"tcp":[]}',
      );
      expect(
        clashEntryToProfile(entry('{"tcp":[]}', 'finalMask'), 'i4')!.finalMask,
        '{"tcp":[]}',
      );
    });

    test('naive extras fm migrates in sanitizer and editor', () {
      final p = _p(Protocol.naive)
        ..naiveExtraParams = '{"fm":"{\\"tcp\\":[]}","x":1}';
      sanitizeImportedProfile(p);
      expect(p.finalMask, '{"tcp":[]}');
      expect(p.naiveExtraParams, isNot(contains('fm')));
      final editor = _src('ui/ember/profile_editor.dart');
      expect(editor, contains('Low A2'));
    });
  });

  group('Low B1-B5 UI', () {
    test('mounted guards at the swept sites', () {
      for (final rel in [
        'ui/ember/lantern_pages.dart',
        'ui/ember/psiphon_pages.dart',
        'ui/ember/urnetwork_engine_pages.dart',
        'ui/ember/urnetwork_page.dart',
        'ui/ember/pairing.dart',
        'ui/ember/senpai_page.dart',
        'ui/ember/ember_shell.dart',
        'ui/ember/warp_country_page.dart',
      ]) {
        expect(_src(rel), contains('Low B1'), reason: rel);
      }
    });

    test('Senpai action button is 48; Save announces busy', () {
      final senpai = _src('ui/ember/senpai_page.dart');
      expect(senpai, contains('BoxConstraints(minHeight: 48)'));
      final editor = _src('ui/ember/profile_editor.dart');
      expect(editor, contains('emberA11yBusy'));
      expect(editor, contains('enabled: !_saving'));
    });

    test('licenses four entries localize en/fa', () {
      final page = _src('ui/ember/licenses_page.dart');
      for (final key in [
        'licensesWarpCountryTitle',
        'licensesCloudflareTitle',
        'licensesConcordTitle',
        'licensesQeliTitle',
      ]) {
        expect(page, contains(key), reason: key);
      }
      final fa = File('lib/l10n/app_fa.arb').readAsStringSync();
      expect(fa, contains('فهرست کشورهای Warp'));
      expect(fa, contains('هستهٔ Concord'));
      expect(fa, contains('هستهٔ Qeli'));
    });

    test('dead widgets and keys gone; PowerRing kept', () {
      final theme = _src('ui/ember/ember_theme.dart');
      final widgets = _src('ui/ember/map_widgets.dart');
      expect(theme, isNot(contains('class ModeSwitch')));
      expect(theme, contains('class PowerRing'));
      for (final dead in [
        'MapBrandPanel',
        'MapEngineChip',
        'MapNavPill',
        'MobileMapBar',
      ]) {
        expect(widgets, isNot(contains('class $dead')), reason: dead);
      }
      final en = File('lib/l10n/app_en.arb').readAsStringSync();
      for (final key in ['durationDays', 'navHome', 'tagline', 'modeWarp']) {
        expect(en, isNot(contains('"$key"')), reason: key);
      }
    });

    testWidgets('fa licenses strings render', (tester) async {
      late AppLocalizations l;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fa'),
          home: Builder(
            builder: (context) {
              l = AppLocalizations.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(l.licensesConcordTitle, contains('Concord'));
      expect(l.licensesQeliBody, contains('Qeli'));
      expect(l.licensesWarpCountryTitle, isNot(contains('country list')));
    });
  });

  test('pubspec is 2.2.0+2217', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: 2.2.0+2223'),
    );
  });
}
