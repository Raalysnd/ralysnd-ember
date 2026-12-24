/// Build 2219 regression lock: independent rescan 2218 —
/// HIGH A TUIC method (= password) case-fold corruption,
/// Low A1 hyCongestion link case, A2 naive blob fields
/// migration, A3 vault-overlay migration, A4 editor
/// gecko, B1 balancer-reserve mounted guard, B2
/// EmberSegmented cell 48, B3 dead formatDateTime,
/// C1 UR in-flight orphan gap, C2 indexed/quoted/spaced
/// scrub, C3 relay residual shapes, C4 in-place
/// retention (wg scan + editSubscription), C5 damaged
/// entry re-emit across saves.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/profile_validation.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

Profile _p(Protocol protocol) => Profile(
  id: 'p2219',
  name: 'n2219',
  protocol: protocol,
  address: '188.114.99.0',
  port: 443,
  uuidOrPassword: 'cred2219',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HIGH A TUIC method is the password', () {
    test('link parse keeps mixed case and spaces', () {
      final p = parseLink(
        'tuic://uuid-2219:PassWordABC%20xY@tuic2219.example:443#T',
      )!;
      expect(p.protocol, Protocol.tuic);
      expect(p.method, 'PassWordABC xY');
    });

    test('clash import keeps mixed case', () {
      final profiles = parseSubscription(
        'proxies:\n'
        '  - {name: t2219, type: tuic, server: example.com, '
        'port: 443, uuid: uuid-2219, password: PassWordABC}\n',
      );
      expect(profiles, hasLength(1));
      expect(profiles.single.method, 'PassWordABC');
    });

    test('sanitize + fromJson/toJson roundtrip verbatim', () {
      final p = _p(Protocol.tuic)..method = ' Pass Word ABC ';
      sanitizeImportedProfile(p);
      expect(p.method, ' Pass Word ABC ');
      final back = Profile.fromJson(p.toJson());
      expect(back.method, ' Pass Word ABC ');
      final stored = Profile.fromJson({
        'id': 'tuic2219',
        'name': 'n',
        'protocol': 'tuic',
        'address': '188.114.99.0',
        'port': 443,
        'method': 'PassWordABC',
      });
      expect(stored.method, 'PassWordABC');
    });

    test('Shadowsocks method still folds', () {
      final p = _p(Protocol.shadowsocks)..method = ' AES-256-GCM ';
      sanitizeImportedProfile(p);
      expect(p.method, 'aes-256-gcm');
      final stored = Profile.fromJson({
        'id': 'ss2219',
        'name': 'n',
        'protocol': 'shadowsocks',
        'address': '188.114.99.0',
        'port': 443,
        'method': 'CHACHA20-IETF-POLY1305',
      });
      expect(stored.method, 'chacha20-ietf-poly1305');
    });
  });

  group('Low A1 hyCongestion link case', () {
    test('congestion=BBR-Standard survives the link route', () {
      final p = parseLink(
        'hysteria2://pw2219@hy2219.example:443'
        '?congestion=BBR-Standard#H',
      )!;
      expect(p.hyCongestion, 'bbr-standard');
      final q = parseLink(
        'hysteria2://pw2219@hy2219.example:443?congestion=RENO#H',
      )!;
      expect(q.hyCongestion, 'reno');
      final bad = parseLink(
        'hysteria2://pw2219@hy2219.example:443?congestion=banana#H',
      )!;
      expect(bad.hyCongestion, isEmpty);
    });
  });

  group('Low A2/A3 naive blob migration', () {
    test('blob fields migrate, field wins, clearing sticks', () {
      final p = _p(Protocol.naive)
        ..naiveExtraParams = jsonEncode({
          'fm': '{"tcp":[]}',
          'dialMode': 'oob.2219',
          'alpn': 'h2',
          'sni': 'blob2219.example',
          'fp': 'chrome',
          'ech': 'ech2219',
          'insecure': '1',
          'padding': 'keep2219',
        });
      sanitizeImportedProfile(p);
      expect(p.finalMask, '{"tcp":[]}');
      expect(p.dialMode, 'oob.2219');
      expect(p.alpn, 'h2');
      expect(p.sni, 'blob2219.example');
      expect(p.fingerprint, 'chrome');
      expect(p.echConfigList, 'ech2219');
      expect(p.allowInsecure, isTrue);
      // Genuine extras stay; consumed keys are gone.
      expect(p.naiveExtras, {'padding': 'keep2219'});
      // Clearing a field cannot resurrect the blob copy.
      p.alpn = '';
      p.dialMode = '';
      sanitizeImportedProfile(p);
      expect(p.alpn, isEmpty);
      expect(p.dialMode, isEmpty);
      final link = profileToLink(p);
      expect(link, isNot(contains('alpn=')));
      expect(link, isNot(contains('dialMode=')));
      expect(link, contains('padding=keep2219'));
    });

    test('a field value wins over a stale blob entry', () {
      final p = _p(Protocol.naive)
        ..alpn = 'h3'
        ..sni = 'field2219.example'
        ..naiveExtraParams = jsonEncode({
          'alpn': 'h2',
          'peer': 'blob2219.example',
          'fingerprint': 'firefox',
        });
      sanitizeImportedProfile(p);
      expect(p.alpn, 'h3');
      expect(p.sni, 'field2219.example');
      expect(p.fingerprint, 'firefox');
      expect(p.naiveExtraParams, isEmpty);
      final link = profileToLink(p);
      expect(link, contains('alpn=h3'));
      expect(link, isNot(contains('blob2219')));
    });

    test('export never lets a stale blob shadow the field', () {
      // A copy that never passed a boundary.
      final p = _p(Protocol.naive)
        ..alpn = 'h3'
        ..naiveExtraParams = jsonEncode({'alpn': 'h2', 'dialMode': 'x'});
      final link = profileToLink(p);
      expect(link, contains('alpn=h3'));
      expect(link, isNot(contains('alpn=h2')));
      expect(link, isNot(contains('dialMode=')));
    });

    test('vault overlay re-runs the migration (source lock)', () {
      final c = _src('xray/xray_controller.dart');
      final at = c.indexOf('_fillProfileSecrets(p, blob);');
      expect(at, greaterThan(0));
      expect(c.substring(at, at + 600), contains('migrateNaiveBlobFields(p);'));
      // The editor mirrors the same shared migration.
      expect(
        _src('ui/ember/profile_editor.dart'),
        contains('migrateNaiveBlobFields(_p);'),
      );
    });
  });

  group('Low A4 editor gecko', () {
    test('gecko survives the editor clamp and dropdown', () {
      final editor = _src('ui/ember/profile_editor.dart');
      expect(editor, contains("_p.obfs != 'gecko'"));
      expect(editor, contains("('gecko', 'gecko')"));
      // The sanitizer keeps it too.
      final p = _p(Protocol.hysteria2)..obfs = 'Gecko';
      sanitizeImportedProfile(p);
      expect(p.obfs, 'gecko');
    });
  });

  group('Low B1-B3 UI', () {
    test('balancer-reserve checkbox guards setSheetState', () {
      final accounts = _src('ui/ember/ember_accounts.dart');
      final at = accounts.indexOf('Low B1): the sheet is');
      expect(at, greaterThan(0));
      expect(
        accounts.substring(at, at + 500),
        contains('sheetContext.mounted'),
      );
    });

    testWidgets('EmberSegmented tappable cell is 48dp', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: EmberSegmented<String>(
              value: 'a',
              options: const [('a', 'A', null), ('b', 'B', null)],
              onChanged: (_) {},
            ),
          ),
        ),
      );
      final cells = find.descendant(
        of: find.byType(EmberSegmented<String>),
        matching: find.byType(GestureDetector),
      );
      expect(cells, findsWidgets);
      for (final e in cells.evaluate()) {
        expect(
          tester.getSize(find.byWidget(e.widget)).height,
          greaterThanOrEqualTo(48),
        );
      }
    });

    test('dead formatDateTime removed', () {
      expect(_src('ui/format.dart'), isNot(contains('formatDateTime')));
    });
  });

  group('Low C2/C3 scrub', () {
    test('indexed keyword-then shapes redact', () {
      for (final line in [
        'token[0] hunter2219',
        'password[0] hunter2219',
        "'token[0]' hunter2219",
        '"token[0]" hunter2219',
        'token . value hunter2219',
        'token. value hunter2219',
        'token .value hunter2219',
        'password . value = hunter2219',
        'token[0] "hunter 2219"',
        'token[0]: "hunter 2219"',
        '{"token[0]":"hunter2219"}',
      ]) {
        expect(
          scrubDiagnosticText(line),
          isNot(contains('hunter')),
          reason: line,
        );
      }
      // Prose survives.
      expect(
        scrubDiagnosticText('password reset requested'),
        contains('reset'),
      );
      expect(scrubDiagnosticText('tokenize hunter2219'), contains('hunter'));
      expect(scrubDiagnosticText('passwords hunter2219'), contains('hunter'));
      expect(scrubDiagnosticText('token expired'), contains('expired'));
    });

    test('relay residual shapes redact; prose survives', () {
      for (final line in [
        'relay=>myrelay2219',
        'relay => myrelay2219',
        'relay ( myrelay2219)',
        'relay [ myrelay2219]',
        'relay#2 myrelay2219',
        'relay #2 myrelay2219',
      ]) {
        expect(
          scrubDiagnosticText(line),
          isNot(contains('myrelay2219')),
          reason: line,
        );
      }
      expect(scrubDiagnosticText('relay (failed)'), contains('failed'));
      expect(scrubDiagnosticText('relay ( failed)'), contains('failed'));
      expect(scrubDiagnosticText('relay => failed'), contains('failed'));
    });

    test('Kotlin mirror: C2/C3 shapes', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      for (final needle in [
        r'|\\s*\\.{1,2}\\s*(?:value|id|hash|code|material|text|string|data|info|content|raw|blob|field|entry|item|list|array)',
        'secretKeywordIndexed|bearer|basic)(?![A-Za-z0-9])',
        r'relays?(?:[-_#]?\\d+|',
        r'=+\\s*>\\s*',
        r'\\s+#\\s*\\d+',
      ]) {
        expect(kt, contains(needle), reason: needle);
      }
      // No word boundary after an indexed keyword remains.
      expect(kt, isNot(contains(r'secretKeywordIndexed)\\b')));
      expect(kt, isNot(contains(r'secretKeywordIndexed|bearer|basic)\\b')));
    });
  });

  group('Low C1/C4/C5 controller', () {
    test('UR in-flight registration precedes the vault write', () {
      final c = _src('xray/xray_controller.dart');
      final addAt = c.indexOf('Future<UrAccount> addUrNetworkAccount');
      final body = c.substring(addAt, addAt + 2500);
      final registerAt = body.indexOf('_inFlightUrAccountIds.add');
      final storeAt = body.indexOf('SecretStore.store(urNetworkVaultKey');
      expect(registerAt, greaterThan(0));
      expect(storeAt, greaterThan(registerAt));
      // The sweep treats in-flight accounts as live.
      expect(c, contains('..._inFlightUrAccountIds'));
    });

    test('wg scan applies to a copy; editSubscription retains', () {
      final wg = _src('ui/ember/wg_scan_page.dart');
      expect(wg, contains('profile.copy()'));
      expect(wg, isNot(contains('profile.address = r.address')));
      final c = _src('xray/xray_controller.dart');
      final editAt = c.indexOf('Future<void> editSubscription');
      final body = c.substring(editAt, editAt + 4000);
      expect(body, contains('if (oldName != sub.name) oldName'));
      expect(body, contains('if (oldCertPin != sub.certPin) oldCertPin'));
    });

    test('damaged entries re-emit across saves and launches', () async {
      final tempDir = await Directory.systemTemp.createTemp('ember2219-');
      final vault = <String, String>{};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            switch (call.method) {
              case 'dataDir':
                return '${tempDir.path}/core';
              case 'secretStore':
                final args = call.arguments as Map;
                vault[args['key'] as String] = args['value'] as String;
                return true;
              case 'secretLoad':
                final args = call.arguments as Map;
                return vault[args['key'] as String];
              case 'secretDelete':
                final args = call.arguments as Map;
                vault.remove(args['key'] as String);
                return null;
              case 'secretList':
                return vault.keys.toList();
              default:
                return null;
            }
          });
      try {
        final stateDir = Directory('${tempDir.path}/xray');
        await stateDir.create(recursive: true);
        final stateFile = File('${stateDir.path}/state.json');
        // A damaged profile entry (non-string id throws in
        // fromJson) beside a damaged subscription entry.
        await stateFile.writeAsString(
          jsonEncode({
            'schemaVersion': 1,
            'profiles': [
              {
                'id': 2219,
                'name': 'damaged2219',
                'protocol': 'vless',
                'address': 'damaged2219.example',
                'port': 443,
                'uuidOrPassword': 'secret2219',
              },
            ],
            'subscriptions': [
              {'id': 2219, 'name': 'damagedsub2219', 'url': 'https://x/2219'},
            ],
            'settings': <String, dynamic>{},
          }),
        );
        for (var launch = 0; launch < 2; launch++) {
          final c = XrayController();
          await c.load();
          expect(
            c.profiles.where((p) => p.name == 'damaged2219'),
            isEmpty,
            reason: 'launch $launch',
          );
          // A save (the first one used to erase the entry).
          await c.addProfile(_p(Protocol.vless)..id = 'live2219-$launch');
          await Future<void>.delayed(const Duration(milliseconds: 100));
          final doc = jsonDecode(
            await stateFile.readAsString(),
          ) as Map<String, dynamic>;
          final profiles = doc['profiles'] as List;
          expect(
            profiles.where((e) => e is Map && e['name'] == 'damaged2219'),
            hasLength(1),
            reason: 'damaged profile re-emitted, launch $launch',
          );
          final subs = doc['subscriptions'] as List;
          expect(
            subs.where((e) => e is Map && e['name'] == 'damagedsub2219'),
            hasLength(1),
            reason: 'damaged subscription re-emitted, launch $launch',
          );
          // The damaged entry's secret is scrubbed in the
          // document like every other entry's.
          expect(await stateFile.readAsString(), isNot(contains('secret2219')));
          c.dispose();
        }
      } finally {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('app/android'), null);
        for (var i = 0; i < 10; i++) {
          try {
            await tempDir.delete(recursive: true);
            break;
          } on FileSystemException {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
        }
      }
    });
  });

  test('pubspec is 2.2.0+2233', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: 2.2.0+2233'),
    );
    expect(_src('app_info.dart'), contains("defaultValue: '2233'"));
  });
}
