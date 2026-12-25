/// Build 2226 regression lock: independent rescan 2225 —
/// A 9 Low, B 8 Low, C 3 Medium + 8 Low, D 1 Low.
/// Every finding probed at its surface; B lane partly
/// source/widget-locked, Kotlin needle-locked.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/fastest_prune_sheet.dart';
import 'package:firefox_vpn/xray/clash_import.dart';
import 'package:firefox_vpn/xray/concord_config.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/profile_validation.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();
String _kt() =>
    File('android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt')
        .readAsStringSync();

const _validPbk = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
final _validPin = 'A' * 64;

void main() {
  group('Medium C1/C2 linear scans', () {
    test('C1 quoted brace nest redacts fast, tail gone', () {
      final evil = 'password=${'{ {"a": x' * 40} hunter2226';
      final sw = Stopwatch()..start();
      final out = scrubDiagnosticText(evil);
      sw.stop();
      expect(out, isNot(contains('hunter2226')));
      expect(sw.elapsedMilliseconds, lessThan(3000));
      // Balanced shapes still redact whole.
      for (final shape in [
        'password={ {"a": "hunter2226"} }',
        'password=[["hunter2226"]]',
        'token={"v":{"x":"hunter2226"}}',
        '{"password":["hunter2226","b"]}',
        'headers[X-Api-Key]={"k":"hunter2226"}',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('hunter2226')),
          reason: shape,
        );
      }
      final kt = _kt();
      expect(kt, contains('redactBracketValues'));
      expect(kt, isNot(contains('bracketValue')));
    });

    test('C2 repeated BEGIN invalid END linear, PuTTY too', () {
      final evil =
          '${'-----BEGIN PRIVATE KEY-----\n' * 2000}'
          'hunter2226\n-----END PUBLIC KEY-----\n';
      final sw = Stopwatch()..start();
      final out = scrubDiagnosticText(evil);
      sw.stop();
      expect(out, isNot(contains('hunter2226')));
      expect(sw.elapsedMilliseconds, lessThan(3000));
      final putty = '${'PuTTY-User-Key-File-2: ssh-rsa\n' * 2000}hunter2226';
      final sw2 = Stopwatch()..start();
      expect(scrubDiagnosticText(putty), isNot(contains('hunter2226')));
      sw2.stop();
      expect(sw2.elapsedMilliseconds, lessThan(3000));
      // A terminated block still ends at its END.
      const block =
          '-----BEGIN PRIVATE KEY-----\nhunter2226\n'
          '-----END PRIVATE KEY-----\ndone ok';
      final cleaned = scrubDiagnosticText(block);
      expect(cleaned, isNot(contains('hunter2226')));
      expect(cleaned, contains('<redacted-key>'));
      expect(_kt(), contains('redactKeyBlocks'));
    });

    test('C3 tombstone bare leaves blank, extract/diag keep', () {
      for (final tomb in <Object?>[
        'hunter2226',
        [
          'hunter2226',
          ['nested2226'],
        ],
        {'k1': 'hunter2226'},
        {
          'k1': ['hunter2226'],
        },
        {
          'k1': {
            'name': 'n2226',
            'extra': {'deep': 'hunter2226'},
            'list': ['bare2226'],
          },
        },
        [
          {'name': 'n2226', 'extra': 'hunter2226'},
        ],
      ]) {
        final entry = <String, dynamic>{'id': 'e', 'deletedProfileData': tomb};
        final scrubbed = jsonEncode(scrubDamagedProfileJson(entry));
        expect(scrubbed, isNot(contains('hunter2226')), reason: '$tomb');
        expect(scrubbed, isNot(contains('nested2226')), reason: '$tomb');
        expect(scrubbed, isNot(contains('bare2226')), reason: '$tomb');
        expect(
          jsonEncode(extractDamagedProfileSecrets(entry)),
          contains('hunter2226'),
          reason: 'extract $tomb',
        );
        expect(
          diagnosticDamagedSecrets(entry),
          contains('hunter2226'),
          reason: 'diag $tomb',
        );
      }
      // Subscription route vaults + restores the bare leaf.
      final sub = <String, dynamic>{
        'id': 's',
        'deletedProfileData': 'hunter2226',
      };
      final blob = extractSubscriptionSecrets(sub);
      expect(jsonEncode(blob), contains('hunter2226'));
      final scrubbedSub = scrubSubscriptionJson(sub);
      expect(jsonEncode(scrubbedSub), isNot(contains('hunter2226')));
      final restored = applySubscriptionSecrets(scrubbedSub, blob);
      expect(restored['deletedProfileData'], 'hunter2226');
    });
  });

  group('Lane A parser', () {
    String vmess(Map<String, Object?> j) =>
        'vmess://${base64.encode(utf8.encode(jsonEncode(j)))}';

    test('A1 VMess port invalid refuses, slash address refuses', () {
      for (final port in ['abc', 0, 99999, 443.5, -1]) {
        expect(
          parseLink(vmess({'add': 'h.example', 'port': port, 'id': 'u'})),
          isNull,
          reason: '$port',
        );
      }
      expect(
        parseLink(vmess({'add': 'h.example/extra', 'port': 443, 'id': 'u'})),
        isNull,
      );
      expect(parseLink(vmess({'add': 'h.example', 'id': 'u'}))?.port, 443);
    });

    test('A2 VMess alias whitespace pinSHA256 trim', () {
      final p = parseLink(
        vmess({
          'add': ' h.example ',
          'port': ' 443 ',
          'id': 'u',
          'sni': ' ',
          'peer': ' peer.example ',
          'fp': '',
          'fingerprint': ' firefox ',
          'pbk': '',
          'publicKey': _validPbk,
          'sid': '',
          'shortId': 'abcd',
          'pinSHA256': ' $_validPin ',
        }),
      );
      expect(p?.address, 'h.example');
      expect(p?.sni, 'peer.example');
      expect(p?.fingerprint, 'firefox');
      expect(p?.publicKey, _validPbk);
      expect(p?.shortId, 'abcd');
      expect(p?.tlsCertPin, _validPin);
    });

    test('A3 Clash fractional port, WG top invalid not rescued', () {
      var n = 0;
      final clash = parseClashYaml(
        'proxies:\n'
        '  - {name: a, type: vless, server: a.example, port: 443.5, uuid: u}\n'
        '  - {name: b, type: wireguard, server: b.example, port: 99999, '
        'private-key: sk, peers: [{server: c.example, port: 51820, '
        'public-key: pk}]}\n',
        () => 'id${n++}',
      );
      expect(clash.profiles, isEmpty);
      expect(clash.skipped, 2);
    });

    test('A4 SSH IPv6 absent port 22', () {
      expect(parseLink('ssh://user@[2001:db8::1]#x')?.port, 22);
      expect(parseLink('ssh://[2001:db8::1]#x')?.port, 22);
      expect(parseLink('ssh://user@[2001:db8::1]:2222#x')?.port, 2222);
      expect(parseLink('ssh://user@host.example#x')?.port, 22);
      expect(parseLink('ssh://user@[2001:db8::1]:99999#x'), isNull);
    });

    test('A5 WG IPv6 dead shapes, label >63', () {
      for (final host in [
        ':::',
        '1:::2',
        ':1:2:3:4:5:6:7',
        '1:2:3:4:5:6:7:',
        '::',
        '2001:db8::1%eth0',
        '${'a' * 64}.example',
        '010.0.0.1',
        'host_name.example',
        '1::2:3:4:5:6:7:8',
      ]) {
        expect(wgEndpointHostPlausible(host), isFalse, reason: host);
      }
      for (final host in [
        '::ffff:1.2.3.4',
        'fe80::1%eth0',
        '2001:db8::1',
        'host.example',
        '1.2.3.4',
      ]) {
        expect(wgEndpointHostPlausible(host), isTrue, reason: host);
      }
    });

    test('A6 invalid canonical alias fallback pin/pbk/sid', () {
      final vless = parseLink(
        'vless://u@h.example:443?security=reality&pbk=invalid'
        '&publicKey=$_validPbk&sid=xyz&shortId=abcd#x',
      );
      expect(vless?.publicKey, _validPbk);
      expect(vless?.shortId, 'abcd');
      final hy2 = parseLink(
        'hy2://p@h.example:443?pinSHA256=invalid'
        '&pinnedPeerCertSha256=$_validPin#x',
      );
      expect(hy2?.tlsCertPin, _validPin);
    });

    test('A7 Clash/JSON alias pin reality serverName spellings', () {
      var n = 0;
      final clash = parseClashYaml(
        'proxies:\n'
        '  - name: a\n'
        '    type: vless\n'
        '    server: a.example\n'
        '    port: 443\n'
        '    uuid: u\n'
        '    server-name: sni.example\n'
        '    pinSHA256: $_validPin\n'
        '    reality-opts: {publicKey: $_validPbk, shortId: abcd, fp: firefox}\n',
        () => 'id${n++}',
      );
      final cp = clash.profiles.single;
      expect(cp.sni, 'sni.example');
      expect(cp.tlsCertPin, _validPin);
      expect(cp.publicKey, _validPbk);
      expect(cp.shortId, 'abcd');

      final json = parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'vless',
              'settings': {'address': ' h.example ', 'port': 443, 'id': 'u'},
              'streamSettings': {
                'network': 'tcp',
                'security': 'reality',
                'realitySettings': {
                  'server-name': ' sni.example ',
                  'fp': ' firefox ',
                  'pbk': ' $_validPbk ',
                  'sid': ' abcd ',
                },
              },
            },
          ],
        }),
      );
      expect(json.single.address, 'h.example');
      expect(json.single.sni, 'sni.example');
      expect(json.single.fingerprint, 'firefox');
      expect(json.single.publicKey, _validPbk);
      expect(json.single.shortId, 'abcd');
    });

    test('A8 padded JSON trim + Concord trim', () {
      final p = Profile(
        id: 'x',
        protocol: Protocol.vless,
        address: 'h.example',
        port: 443,
        uuidOrPassword: 'u',
        security: 'reality',
        sni: ' sni.example ',
        fingerprint: 'chrome',
        publicKey: ' $_validPbk ',
        shortId: ' abcd ',
      );
      final config = buildConcordConfig(p);
      expect(config, contains('sni.example'));
      expect(config, isNot(contains(' sni.example ')));
      expect(config, contains(_validPbk));
      expect(config, isNot(contains(' $_validPbk ')));
      final sanitized = sanitizeImportedProfile(
        Profile(
          id: 'y',
          protocol: Protocol.vless,
          address: ' h.example ',
          sni: ' s.example ',
          fingerprint: ' firefox ',
          publicKey: ' $_validPbk ',
          shortId: ' abcd ',
        ),
      );
      expect(sanitized.address, 'h.example');
      expect(sanitized.sni, 's.example');
      expect(sanitized.fingerprint, 'firefox');
      expect(sanitized.publicKey, _validPbk);
      expect(sanitized.shortId, 'abcd');
    });

    test('A9 fallback masking Mieru/transport/WG peers', () {
      final mieru = parseSubscription(
        jsonEncode({
          'profiles': [
            {
              'profileName': 'm',
              'user': {'name': 'u', 'password': 'p'},
              'servers': [
                {
                  'domainName': 'bad/example',
                  'ipAddress': '1.2.3.4',
                  'portBindings': [
                    {'port': 443, 'protocol': 'SCTP', 'transport': 'TCP'},
                  ],
                },
              ],
            },
          ],
        }),
      );
      expect(mieru.single.address, '1.2.3.4');
      expect(mieru.single.network, 'tcp');
      expect(
        parseLink('mieru://u:p@h.example:443?transport=sctp&protocol=tcp#x')
            ?.network,
        'tcp',
      );
      expect(parseLink('mieru://u:p@h.example:443?transport=sctp#x'), isNull);
      final wg = parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'wireguard',
              'settings': {
                'secretKey': 'sk',
                'peers': [
                  {'endpoint': 'bad..example:51820', 'publicKey': 'pk1'},
                  {'endpoint': 'good.example:51821', 'publicKey': 'pk2'},
                ],
              },
            },
          ],
        }),
      );
      expect(wg.single.address, 'good.example');
      expect(wg.single.port, 51821);
      expect(wg.single.peerPublicKey, 'pk2');
      var n = 0;
      final clashWg = parseClashYaml(
        'proxies:\n'
        '  - name: c\n'
        '    type: wireguard\n'
        '    server: ""\n'
        '    private-key: sk\n'
        '    peers:\n'
        '      - {server: "bad..example", port: 51820}\n'
        '      - {server: d.example, port: 51821, public-key: pk3}\n',
        () => 'id${n++}',
      );
      expect(clashWg.profiles.single.address, 'd.example');
      expect(clashWg.profiles.single.port, 51821);
    });
  });

  group('Lane B UI', () {
    test('B1 double-dim wrappers opt out', () {
      expect(_src('ui/ember/ember_theme.dart'), contains('dimWhenDisabled'));
      expect(_src('ui/ember/map_widgets.dart'), contains('dimWhenDisabled'));
      expect(
        _src('ui/ember/ember_accounts.dart'),
        isNot(contains('opacity: _enabled == null ? 0.5')),
      );
      expect(
        _src('ui/ember/automation_pages.dart'),
        contains('dimWhenDisabled: false'),
      );
      expect(_src('ui/settings_page.dart'), contains('dimWhenDisabled: false'));
    });

    testWidgets('B2 empty prune Run Test All disabled not hidden', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FastestPruneSheet(
              scopeName: 'scope',
              planFor: (n) => FastestPrunePlan(
                state: FastestPruneState.noResults,
                n: n,
                scopeTotal: 0,
                testedCount: 0,
                eligibleCount: 0,
                keep: const [],
                remove: const [],
                activeKeptOutsideN: null,
              ),
              onConfirm: (_) async => 0,
              onRunTestAll: () async {},
            ),
          ),
        ),
      );
      await tester.pump();
      final button = tester.widget<EmberButton>(find.byType(EmberButton));
      expect(button.onTap, isNull);
    });

    test('B3/B4/B5 servers source locks', () {
      final servers = _src('ui/ember/ember_servers.dart');
      expect(servers, contains('members.isEmpty && _pingGroupKey != keyName'));
      expect(servers, contains('latDigits(members.length)'));
      // Busy set before the locations load.
      final pingAt = servers.indexOf('Future<void> _pingMozilla()');
      final busyAt = servers.indexOf('setState(() => _pinging = true)', pingAt);
      final loadAt = servers.indexOf('await _load()', pingAt);
      expect(busyAt, greaterThan(pingAt));
      expect(busyAt, lessThan(loadAt));
      expect(servers, contains('bool _multiBusy = false'));
      expect(servers, contains('if (_multiBusy) return;'));
    });

    test('B6 ModeSwitch no FittedBox, dim, semantics', () {
      final overview = _src('ui/overview_page.dart');
      final start = overview.indexOf('class _ModeSwitch');
      final end = overview.indexOf('class _PlaceCard', start);
      final segment = overview.substring(start, end);
      expect(segment, isNot(contains('FittedBox')));
      expect(segment, contains('opacity: onSelected == null ? 0.45 : 1'));
      expect(segment, contains('excludeSemantics: true'));
      expect(segment, contains('TextOverflow.ellipsis'));
    });

    test('B7 WARP cancel generation, B8 sub sheet fields', () {
      final warp = _src('ui/ember/warp_country_page.dart');
      expect(warp, contains('_pingGeneration'));
      expect(warp, contains('generation == _pingGeneration'));
      final accounts = _src('ui/ember/ember_accounts.dart');
      final sheet = accounts.substring(
        accounts.indexOf('Future<void> showAddSubscriptionSheet('),
      );
      expect(
        'enabled: !busy'.allMatches(sheet).length,
        greaterThanOrEqualTo(7),
      );
    });
  });

  group('Lane C Low', () {
    test('L1 :: separator new stems', () {
      for (final stem in [
        'authenticatorCode',
        'jwt',
        'deviceId',
        'macAddr',
        'gaid',
        'passkey',
        'oneTimeCode',
      ]) {
        expect(
          scrubDiagnosticText('$stem::hunter2226'),
          isNot(contains('hunter2226')),
          reason: stem,
        );
      }
      expect(_kt(), contains('hardware'));
    });

    test('L2 prefilter pre_shared two factor', () {
      for (final shape in [
        'pre_shared hunter2226',
        'pre_shared: hunter2226',
        'pre shared hunter2226',
        'two factor hunter2226',
        'two factor: hunter2226',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('hunter2226')),
          reason: shape,
        );
      }
    });

    test('L3 device tails, prose survives', () {
      for (final stem in [
        'macAddr',
        'hardwareId',
        'advertisingId',
        'gaid',
        'idfa',
        'idfv',
        'deviceName',
        'serialNumber',
        'imsi',
        'iccid',
      ]) {
        expect(
          scrubDiagnosticText('$stem: hunter2226'),
          isNot(contains('hunter2226')),
          reason: stem,
        );
        expect(
          diagnosticDamagedSecrets({'id': 'e', 'note': '$stem: hunter2226'}),
          contains('hunter2226'),
          reason: 'tails $stem',
        );
      }
      expect(scrubDiagnosticText('deviceName field'), 'deviceName field');
      expect(
        scrubDiagnosticText('serialNumber required'),
        'serialNumber required',
      );
    });

    test('L4 dot tails auth cookie token', () {
      for (final shape in [
        'token.. hunter2226',
        'auth.. hunter2226',
        'cookie.. hunter2226',
        'cookie..2: hunter2226',
        'authorization..2: hunter2226',
        'foo.token: hunter2226',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('hunter2226')),
          reason: shape,
        );
        expect(
          diagnosticDamagedSecrets({'id': 'e', 'note': shape}),
          contains('hunter2226'),
          reason: 'tails $shape',
        );
      }
    });

    test('L5 arrow destination, prose survives', () {
      for (final shape in [
        '=> myhost2226',
        '->myhost2226',
        '-> myhost2226',
        '→myhost2226',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('myhost2226')),
          reason: shape,
        );
        expect(
          diagnosticDamagedSecrets({'id': 'e', 'note': shape}),
          contains('myhost2226'),
          reason: 'tails $shape',
        );
      }
      expect(scrubDiagnosticText('-> failed'), '-> failed');
      expect(scrubDiagnosticText('=> error'), '=> error');
    });

    test('L6 JWK single quote', () {
      for (final shape in [
        "{'kty':'EC','d':'hunter2226'}",
        "{'d':'hunter2226','kty':'EC'}",
        '{"kty":"EC","d":"hunter2226"}',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('hunter2226')),
          reason: shape,
        );
      }
      // Build 2227 (Low C-L5): unquoted/backtick
      // JWK too — the needle widened with it.
      expect(_kt(), contains("['\\\"`]?kty"));
    });

    test('L7 cookie/auth keyword rest of line', () {
      for (final shape in [
        'cookie hunter2226 extra2226 words2226',
        'authorization Token hunter2226 extra2226',
        'set-cookie hunter2226 extra2226',
        'proxyAuthorization hunter2226 extra2226',
      ]) {
        final out = scrubDiagnosticText(shape);
        expect(out, isNot(contains('hunter2226')), reason: shape);
        expect(out, isNot(contains('extra2226')), reason: shape);
        expect(
          diagnosticDamagedSecrets({'id': 'e', 'note': shape}),
          contains('extra2226'),
          reason: 'tails $shape',
        );
      }
      expect(scrubDiagnosticText('cookie required'), 'cookie required');
      expect(
        scrubDiagnosticText('authorization failed'),
        'authorization failed',
      );
    });

    test('L8 perf known secrets, Kotlin regex cache all', () {
      final secrets = [for (var i = 0; i < 2000; i++) 'secretvalue${i}xyz'];
      final log =
          '${'ordinary log line with some words and numbers 12345\n' * 2500}'
          'secretvalue1999xyz end';
      final sw = Stopwatch()..start();
      final out = scrubDiagnosticText(log, knownSecrets: secrets);
      sw.stop();
      expect(out, isNot(contains('secretvalue1999')));
      expect(sw.elapsedMilliseconds, lessThan(3000));
      final kt = _kt();
      // Build 2227 (HIGH C): the 'Regex(' count
      // lock is DROPPED — it locked in the
      // recursive rx(pattern) factory that made
      // scrub dead. The factory compiles directly
      // now and CrashLogScrubTest executes scrub.
      expect(kt, contains('Regex(pattern)'));
      expect(kt, isNot(contains('rx(pattern)')));
      expect(kt, contains('redactKeyBlocks'));
      expect(kt, contains('redactBracketValues'));
    });
  });

  group('Lane D', () {
    test('D1 workflow provenance script, no stray, drift guard', () {
      final workflow = File('../.github/workflows/android.yml')
          .readAsStringSync();
      expect(workflow, contains('check-native-provenance.py'));
      expect(workflow, contains('check-sync-drift.py'));
      expect(
        File('../scripts/check-native-provenance.py').existsSync(),
        isTrue,
      );
      expect(File('../scripts/check-sync-drift.py').existsSync(), isTrue);
      // A geo-download test may recreate app/xray at
      // runtime; the drift guard owns the stray check
      // on the synced tree (CI runs it before tests).
      expect(
        File('../scripts/check-sync-drift.py').readAsStringSync(),
        contains('app" / "xray'),
      );
    });

    test('pubspec is 2.2.0+2246', () {
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('version: 2.2.0+2246'),
      );
    });
  });
}
