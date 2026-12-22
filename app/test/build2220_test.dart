/// Build 2220 regression lock: independent rescan 2219 —
/// Medium C-M1 damaged-entry deep scrub + diagnostic
/// visibility, Low A1 editor Mieru UDP, A2 editor
/// credential trim, A3 Xray-JSON protocol case, A4 WG
/// IPv6 endpoint/local addresses, A5 core version
/// string, B1 mounted guards, C1 damaged non-string id
/// vaulting + supersede purge, C2 scrub residual
/// shapes (Dart+Kotlin), C3 retention gaps, C4 single
/// Bridge poller, D1 native provenance manifest.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

Profile _p(Protocol protocol) => Profile(
  id: 'p2220',
  name: 'n2220',
  protocol: protocol,
  address: '188.114.99.0',
  port: 443,
  uuidOrPassword: 'cred2220',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Low A1/A2 editor', () {
    test('Mieru UDP exempt from the Xray network clamp', () {
      final editor = _src('ui/ember/profile_editor.dart');
      expect(editor, contains('if (_p.protocol == Protocol.mieru)'));
      expect(editor, contains("_p.network != 'udp'"));
      // The mieruTransport seed reads the unclamped value.
      expect(
        editor.indexOf('Protocol.mieru'),
        lessThan(editor.indexOf("mieruTransport")),
      );
    });

    test('credential fields read back verbatim', () {
      final editor = _src('ui/ember/profile_editor.dart');
      expect(editor, contains("String _raw(String key)"));
      for (final needle in [
        "..uuidOrPassword = _raw('cred')",
        "_raw('method')",
        "..secretKey = _raw('secretKey')",
        "..sshPassword = _raw('sshPassword')",
        "..preSharedKey = _raw('preSharedKey')",
        "..obfsPassword = _raw('obfsPassword')",
        "..tailscaleAuthKey = _raw('tsAuthKey')",
      ]) {
        expect(editor, contains(needle), reason: needle);
      }
      // TUIC method is the password; SS method still trims.
      expect(editor, contains('_p.protocol == Protocol.tuic'));
    });
  });

  group('Low A3/A4/A5 import + version', () {
    test('Xray-JSON protocol case folds', () {
      final profiles = parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'VLESS',
              'tag': 'case2220',
              'settings': {
                'address': 'vless2220.example',
                'port': 443,
                'id': 'uuid-2220',
              },
            },
          ],
        }),
      );
      expect(profiles, hasLength(1));
      expect(profiles.single.protocol, Protocol.vless);
      final ss = parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'Shadowsocks',
              'settings': {
                'address': 'ss2220.example',
                'port': 8388,
                'password': 'pw2220',
                'method': 'aes-256-gcm',
              },
            },
          ],
        }),
      );
      expect(ss, hasLength(1));
      expect(ss.single.protocol, Protocol.shadowsocks);
    });

    test('WG IPv6 endpoint unbracketed, all local addresses kept', () {
      final profiles = parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'WireGuard',
              'settings': {
                'secretKey': 'sk2220',
                'address': ['10.0.0.2/32', 'fd00::2/128'],
                'peers': [
                  {
                    'publicKey': 'pk2220',
                    'endpoint': '[2001:db8::1]:51820',
                    'allowedIPs': ['0.0.0.0/0', '::/0'],
                  },
                ],
              },
            },
          ],
        }),
      );
      expect(profiles, hasLength(1));
      final p = profiles.single;
      expect(p.address, '2001:db8::1');
      expect(p.port, 51820);
      expect(p.localAddress, '10.0.0.2/32,fd00::2/128');
      expect(wgPeerMap(p)['endpoint'], '[2001:db8::1]:51820');
      // A stored bracketed host never double-brackets.
      final stored = _p(Protocol.wireguard)..address = '[2001:db8::1]';
      expect(wgPeerMap(stored)['endpoint'], '[2001:db8::1]:443');
    });

    test('core version string is the bundled v26.12.15', () {
      expect(xrayCoreVersion, contains('v26.12.15'));
      expect(_src('xray/xray_models.dart'), isNot(contains('v26.11.1')));
    });
  });

  group('Low B1 mounted guards', () {
    test('both busy=true sites guard sheetContext.mounted', () {
      final accounts = _src('ui/ember/ember_accounts.dart');
      final guards = 'if (!sheetContext.mounted) return;'
          .allMatches(accounts)
          .length;
      expect(guards, greaterThanOrEqualTo(2));
      final first = accounts.indexOf('setSheetState(() => busy = true)');
      expect(
        accounts.substring(first - 400, first),
        contains('if (!sheetContext.mounted) return;'),
      );
    });
  });

  group('Medium C-M1 damaged deep scrub', () {
    final damagedProfile = <String, dynamic>{
      'id': 2220,
      'name': 'damaged2220',
      'protocol': 'vless',
      'address': 'damaged2220.example',
      'port': 443,
      'uuidOrPassword': 'known2220',
      'authToken': 'authtok2220',
      'extra': {
        'password': 'nested2220',
        'note': 'password= noted2220',
        'plain': 'keepme2220',
      },
      'headers': {'Authorization': 'Bearer head2220', 'X-Test': 'x2220'},
      'blob': '{"token":"blob2220","mode":"tcp"}',
      'publicKey': 'pubkey2220',
      'path': '/ws?token=path2220',
    };

    test('state/backup shape: unknown+nested secrets blank', () {
      final scrubbed = scrubDamagedProfileJson(damagedProfile);
      final text = jsonEncode(scrubbed);
      for (final secret in [
        'known2220',
        'authtok2220',
        'nested2220',
        'noted2220',
        'head2220',
        'x2220',
        'blob2220',
      ]) {
        expect(text, isNot(contains(secret)), reason: secret);
      }
      // Non-secret data survives: name/address, the
      // plain nested value, the public key identifier,
      // and a known-schema path verbatim.
      expect(scrubbed['name'], 'damaged2220');
      expect(text, contains('keepme2220'));
      expect(text, contains('pubkey2220'));
      expect(text, contains('path2220'));
    });

    test('damaged subscription tombstones scrub as text/map', () {
      final scrubbed = scrubDamagedSubscriptionJson({
        'id': 2220,
        'name': 'sub2220',
        'url': 'https://sub2220.example/tok2220',
        'authToken': 'subauth2220',
        'deletedProfileData': {
          'k1': 'password= tomb2220',
          'k2': {'name': 'gone2220', 'authToken': 'tombauth2220'},
        },
      });
      final text = jsonEncode(scrubbed);
      for (final secret in [
        'tok2220',
        'subauth2220',
        'tomb2220',
        'tombauth2220',
      ]) {
        expect(text, isNot(contains(secret)), reason: secret);
      }
      expect(text, contains('gone2220'));
    });

    test('diagnostic known-secrets see damaged entries', () {
      final known = diagnosticDamagedSecrets(damagedProfile);
      for (final v in [
        'damaged2220',
        'damaged2220.example',
        '2220',
        'known2220',
        'authtok2220',
        'nested2220',
        'noted2220',
        'Bearer head2220',
      ]) {
        expect(known, contains(v), reason: v);
      }
      // Copy scrub: a log line naming them redacts.
      final line = scrubDiagnosticText(
        'dial damaged2220.example authToken authtok2220 nested2220',
        knownSecrets: known,
      );
      expect(line, isNot(contains('authtok2220')));
      expect(line, isNot(contains('nested2220')));
      expect(line, isNot(contains('damaged2220.example')));
    });

    test('deep extract vaults what the scrub blanks', () {
      final blob = extractDamagedProfileSecrets(damagedProfile);
      final text = jsonEncode(blob);
      for (final secret in ['known2220', 'authtok2220', 'nested2220']) {
        expect(text, contains(secret), reason: secret);
      }
      final subBlob = extractDamagedSubscriptionSecrets({
        'id': 2220,
        'url': 'https://sub2220.example/tok2220',
        'deletedProfileData': {'k1': 'password= tomb2220'},
      });
      expect(jsonEncode(subBlob), contains('tomb2220'));
      expect(jsonEncode(subBlob), contains('tok2220'));
    });
  });

  group('Low C2 scrub residual shapes', () {
    test('relay shapes redact; prose survives', () {
      for (final line in [
        'relay #2: myrelay2220',
        'relay #2=>myrelay2220',
        'relay # 2 myrelay2220',
        'relay[2] myrelay2220',
        'relay(2) myrelay2220',
        'relay 2 myrelay2220',
        'relay - myrelay2220',
        'relay — myrelay2220',
        'relay==>myrelay2220',
        'relay := myrelay2220',
      ]) {
        expect(
          scrubDiagnosticText(line),
          isNot(contains('myrelay2220')),
          reason: line,
        );
      }
      expect(scrubDiagnosticText('relay (failed)'), contains('failed'));
      expect(scrubDiagnosticText('relay 2 failed'), contains('failed'));
      expect(scrubDiagnosticText('relay - failed'), contains('failed'));
      expect(scrubDiagnosticText('password reset'), contains('reset'));
    });

    test('wrapped/indexed keyword shapes redact', () {
      for (final line in [
        '(token[0]) hunter2220',
        '[token] hunter2220',
        '`token[0]` hunter2220',
        'token[0], hunter2220',
        'token[0] - hunter2220',
        'token..value hunter2220',
      ]) {
        expect(
          scrubDiagnosticText(line),
          isNot(contains('hunter2220')),
          reason: line,
        );
      }
      expect(scrubDiagnosticText('token expired'), contains('expired'));
      expect(scrubDiagnosticText('password - reset'), contains('reset'));
    });

    test('Kotlin mirror: C2 shapes', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      for (final needle in [
        'keywordThenSep',
        r'\.{1,2}',
        r'#\\s*\\d+',
        r'=+\\s*>',
        '[-—–]',
        r'\\s+\\d+\\s+',
      ]) {
        expect(kt, contains(needle), reason: needle);
      }
    });
  });

  group('Low C3/C4 controller source locks', () {
    test('retention: subscription/UR/edit/replaced secrets', () {
      final c = _src('xray/xray_controller.dart');
      expect(c, contains('_retainSubscriptionScrubValues(sub);'));
      expect(c, contains('_retainSubscriptionScrubValues(old, live: live)'));
      expect(c, contains('removedAccount.label'));
      expect(c, contains('if (oldDns != sub.dns) oldDns'));
      expect(c, contains('if (url != oldUrl) url'));
      // Replaced/deleted secret values retain.
      expect(c, contains('diagnosticSecretsFromFields(\n        oldJson,'));
    });

    test('single Bridge poller: _pollTick never delegates', () {
      final c = _src('xray/xray_controller.dart');
      final tick = c.substring(c.indexOf('Future<void> _pollTick()'));
      final body = tick.substring(0, tick.indexOf('final now ='));
      expect(body, isNot(contains('_bridgePollTick()')));
      expect(body, contains('if (bridgeSessionActive) return;'));
      // The Bridge timer still owns supervision.
      expect(c, contains('_bridgePoll ??= Timer.periodic('));
    });
  });

  group('Low C1 + Medium C-M1 controller flow', () {
    test(
      'numeric-id damaged entry vaults, deep-scrubs, purges on supersede',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('ember2220-');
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
          await stateFile.writeAsString(
            jsonEncode({
              'schemaVersion': 1,
              'profiles': [
                {
                  'id': 2220,
                  'name': 'damaged2220',
                  'protocol': 'vless',
                  'address': 'damaged2220.example',
                  'port': 443,
                  'uuidOrPassword': 'known2220',
                  'authToken': 'authtok2220',
                  'extra': {'password': 'nested2220'},
                  'headers': {'Authorization': 'Bearer head2220'},
                },
              ],
              'subscriptions': [
                {
                  'id': 2221,
                  'name': 'damagedsub2220',
                  'url': 'https://sub2220.example/tok2220',
                  'deletedProfileData': {'k1': 'password= tomb2220'},
                },
              ],
              'settings': <String, dynamic>{},
            }),
          );
          final c = XrayController();
          await c.load();
          // Diagnostic scrub sees the damaged entries.
          expect(c.diagnosticKnownSecrets, contains('authtok2220'));
          expect(c.diagnosticKnownSecrets, contains('damaged2220'));
          await c.addProfile(_p(Protocol.vless)..id = 'live2220');
          await Future<void>.delayed(const Duration(milliseconds: 100));
          final docText = await stateFile.readAsString();
          for (final secret in [
            'known2220',
            'authtok2220',
            'nested2220',
            'head2220',
            'tok2220',
            'tomb2220',
          ]) {
            expect(docText, isNot(contains(secret)), reason: secret);
          }
          expect(docText, contains('damaged2220'));
          // Vaulted under the stringified numeric id,
          // deep secrets included — not destroyed.
          final blob = vault['profile_secrets_2220'] ?? '';
          expect(blob, contains('known2220'));
          expect(blob, contains('authtok2220'));
          expect(blob, contains('nested2220'));
          expect(
            vault['subscription_secrets_2221'] ?? '',
            contains('tomb2220'),
          );
          // Backup export carries no damaged secret.
          final backup = await c.exportBackup();
          expect(backup, isNotNull);
          expect(backup, isNot(contains('authtok2220')));
          expect(backup, isNot(contains('tomb2220')));
          // A live profile taking the id supersedes the
          // damaged entry permanently: deleting the live
          // one does not resurrect it.
          final live = _p(Protocol.vless)
            ..id = '2220'
            ..name = 'live2220';
          await c.addProfile(live);
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await c.deleteProfile(live);
          await Future<void>.delayed(const Duration(milliseconds: 100));
          final after = await stateFile.readAsString();
          expect(after, isNot(contains('damaged2220')));
          c.dispose();
        } finally {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(
                const MethodChannel('app/android'),
                null,
              );
          for (var i = 0; i < 10; i++) {
            try {
              await tempDir.delete(recursive: true);
              break;
            } on FileSystemException {
              await Future<void>.delayed(const Duration(milliseconds: 100));
            }
          }
        }
      },
    );
  });

  group('Low D1 native provenance', () {
    test('manifest records pins, toolchain and hashes', () {
      final manifest = jsonDecode(
        File('native-provenance.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final libs = manifest['libraries'] as List;
      // Build 2228: Zurvan adds libzurvan + libzurvanjni.
      expect(libs, hasLength(6));
      final names = [for (final l in libs) (l as Map)['name']];
      expect(
        names,
        containsAll([
          'libconcord.so',
          'libconcordjni.so',
          'libqeli.so',
          'libgojni.so',
          'libzurvan.so',
          'libzurvanjni.so',
        ]),
      );
      for (final l in libs) {
        final lib = l as Map;
        // Build 2228: the Zurvan hashes are recorded from
        // the first CI gate log (deliberate manifest
        // update); until then only those two entries may
        // carry the explicit pending marker.
        if ((lib['name'] as String).startsWith('libzurvan')) {
          expect(
            lib['sha256'],
            anyOf(
              matches(RegExp(r'^[0-9a-f]{64}$')),
              'PENDING-FIRST-CI-RUN-build2228',
            ),
          );
        } else {
          expect(lib['sha256'], matches(RegExp(r'^[0-9a-f]{64}$')));
        }
        expect(lib['source'], isNotEmpty);
        expect(lib['toolchain'], isNotEmpty);
      }
    });
  });

  test('pubspec is 2.2.0+2229', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: 2.2.0+2229'),
    );
    expect(_src('app_info.dart'), contains("defaultValue: '2228'"));
  });
}
