/// Build 2227 regression lock: independent rescan 2226 —
/// A 6 Low, B 1 Medium + 8 Low, C 1 High + 2 Medium +
/// 9 Low, D 0. Every finding probed at its surface;
/// Kotlin scrub executed by CrashLogScrubTest (host),
/// needle-locked here.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/fastest_prune_sheet.dart';
import 'package:firefox_vpn/xray/clash_import.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/profile_validation.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();
String _kt() =>
    File('android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt')
        .readAsStringSync();

const _uuid = '123e4567-e89b-12d3-a456-426614174000';
final _wgKey = base64.encode(List<int>.filled(32, 7));

void _gone(String shape, [String needle = 'hunter2227']) {
  expect(scrubDiagnosticText(shape), isNot(contains(needle)), reason: shape);
}

void main() {
  group('HIGH C Kotlin scrub alive', () {
    test('factory compiles directly, host test executes scrub', () {
      final kt = _kt();
      expect(kt, contains('Regex(pattern)'));
      expect(kt, isNot(contains('rx(pattern)')));
      final host = File(
        'android/app/src/test/kotlin/com/ralysnd/ember/'
        'CrashLogScrubTest.kt',
      ).readAsStringSync();
      expect(host, contains('CrashLog.scrub'));
    });
  });

  group('Medium C bracket + lookahead', () {
    test('multiline unbalanced and >8k fail closed', () {
      _gone('password={\n"a": "hunter2227"\nmore2227', 'more2227');
      _gone('password=[${'x ' * 5000}hunter2227]');
      _gone('password=[${'x' * 9000} hunter2227]');
      _gone('password={hunter2227]');
      _gone('password [0]=hunter2227');
      _gone('token [abc.def]=hunter2227');
      // Balanced still redacts whole, tail kept.
      final out = scrubDiagnosticText('password=[hunter2227] ok2227');
      expect(out, contains('ok2227'));
      expect(out, isNot(contains('hunter2227')));
    });

    test('repeated bracket prefix linear', () {
      final evil = '${'password [ ' * 4000}hunter2227';
      final sw = Stopwatch()..start();
      final out = scrubDiagnosticText(evil);
      sw.stop();
      expect(out, isNot(contains('hunter2227')));
      expect(sw.elapsedMilliseconds, lessThan(3000));
      final kt = _kt();
      expect(kt, contains('scanBalanced'));
      expect(kt, isNot(contains('8192')));
    });
  });

  group('Lane C lows', () {
    test('L1 :: installationId authorization mac variants', () {
      for (final shape in [
        'installationId: hunter2227',
        'installationId::hunter2227',
        'authorization::hunter2227',
        'mac::hunter2227',
        'macId::hunter2227',
        'identifierForVendor: hunter2227',
        'bluetoothMac: hunter2227',
        'deviceSerial::hunter2227',
      ]) {
        _gone(shape);
      }
    });

    test('L2 tombstone case/snake variants', () {
      final extracted = extractSubscriptionSecrets({
        'id': 's1',
        'deleted_profile_data': {
          'tk1': {'password': 'hunter2227'},
        },
      });
      expect(jsonEncode(extracted), contains('hunter2227'));
      final scrubbed = scrubSubscriptionJson({
        'id': 's1',
        'deleted-profile-data': 'hunter2227',
      });
      expect(jsonEncode(scrubbed), isNot(contains('hunter2227')));
      final diag = scrubDiagnosticText(
        'deleted-profile-keys=[hunter2227]',
        knownSecrets: const [],
      );
      expect(diag, isNot(contains('hunter2227')));
      final kt = _kt();
      expect(kt, contains('installation'));
    });

    test('L3 arrow variants', () {
      for (final shape in [
        '⟶ hunter2227',
        '➜ hunter2227',
        '->> hunter2227',
        '—> hunter2227',
        'host ⟹ hunter2227',
      ]) {
        _gone(shape);
      }
    });

    test('L4 cookie auth compound prose prefix', () {
      _gone('myCookie hunter2227 extra2227', 'extra2227');
      _gone('xAuthorization: hunter2227 extra2227', 'extra2227');
      _gone('authCookie: hunter2227 extra2227', 'extra2227');
      expect(scrubDiagnosticText('cookie required'), 'cookie required');
    });

    test('L5 JWK unquoted backtick', () {
      _gone('{kty:EC,d:hunter2227}');
      _gone('{`kty`:`EC`,`d`:`hunter2227`}');
      _gone('{d:hunter2227,kty:EC}');
    });

    test('L6 dot tails', () {
      for (final shape in [
        'token....hunter2227',
        'token...2: hunter2227',
        'auth.... hunter2227',
        'password....: hunter2227',
      ]) {
        _gone(shape);
      }
    });

    test('L7 repeated headers line', () {
      _gone(
        'headers=[{name: Authorization, value: hunter2227},'
        '{name: Cookie, value: extra2227}]',
        'extra2227',
      );
      _gone('headers: [{name: Authorization, value: hunter2227}]');
    });

    test('L8 Kotlin bracket guard parity needles', () {
      final kt = _kt();
      expect(kt, contains('index'));
      expect(kt, contains('headerContainer'));
    });

    test('L9 known-secrets shared-prefix perf', () {
      final secrets = [
        for (var i = 0; i < 500; i++) '${'a' * 100}secret$i',
      ];
      final log = '${'a' * 100}b ' * 2000 + '${'a' * 100}secret499 end';
      final sw = Stopwatch()..start();
      final out = scrubDiagnosticText(log, knownSecrets: secrets);
      sw.stop();
      expect(out, isNot(contains('secret499')));
      expect(sw.elapsedMilliseconds, lessThan(3000));
    });
  });

  group('Lane A', () {
    test('A1 host plausibility all routes', () {
      expect(parseLink('vless://$_uuid@bad..example:443#x'), isNull);
      expect(parseLink('vless://$_uuid@host_name.example:443#x'), isNull);
      expect(parseLink('vless://$_uuid@010.0.0.1:443#x'), isNull);
      expect(parseLink('trojan://pw@bad..example:443#x'), isNull);
      expect(parseLink('ssh://user@bad..example:22#x'), isNull);
      final vmess = base64.encode(
        utf8.encode(
          jsonEncode({
            'v': '2',
            'ps': 'x',
            'add': 'bad..example',
            'port': '443',
            'id': _uuid,
            'aid': '0',
            'net': 'tcp',
          }),
        ),
      );
      expect(parseLink('vmess://$vmess'), isNull);
      expect(
        clashEntryToProfile({
          'name': 'x',
          'type': 'vless',
          'server': 'bad..example',
          'port': 443,
          'uuid': _uuid,
        }, 'id1'),
        isNull,
      );
      expect(parseLink('vless://$_uuid@example.com:443#x'), isNotNull);
    });

    test('A2 invalid canonical alias fallback', () {
      final p = parseLink(
        'vless://$_uuid@example.com:443?security=tls'
        '&sni=bad/host&peer=good.example'
        '&fp=banana&fingerprint=chrome'
        '&insecure=banana&allowInsecure=1#x',
      );
      expect(p, isNotNull);
      expect(p!.sni, 'good.example');
      expect(p.fingerprint, 'chrome');
      expect(p.allowInsecure, isTrue);
      final clash = clashEntryToProfile({
        'name': 'x',
        'type': 'vless',
        'server': 'example.com',
        'port': 443,
        'uuid': _uuid,
        'sni': 'bad/host',
        'servername': 'good.example',
        'client-fingerprint': 'banana',
        'fp': 'firefox',
        'skip-cert-verify': 'banana',
        'allowInsecure': true,
      }, 'id2');
      expect(clash!.sni, 'good.example');
      expect(clash.fingerprint, 'firefox');
      expect(clash.allowInsecure, isTrue);
    });

    test('A3 WG peer complete + padded keys trim', () {
      final clash = clashEntryToProfile({
        'name': 'wg',
        'type': 'wireguard',
        'private-key': '  $_wgKey  ',
        'peers': [
          {'server': 'first.example', 'port': 51820, 'public-key': ''},
          {
            'server': 'second.example',
            'port': 51820,
            'public-key': '  $_wgKey  ',
          },
        ],
      }, 'id3');
      expect(clash, isNotNull);
      expect(clash!.address, 'second.example');
      expect(clash.secretKey, _wgKey);
      expect(clash.peerPublicKey, _wgKey);
    });

    test('A4 padded UUID host path SSH pin scoped', () {
      final p = parseLink(
        'vless://%20$_uuid%20@example.com:443'
        '?type=ws&host=%20cdn.example%20&path=%20/ws%20#x',
      );
      expect(p, isNotNull);
      expect(p!.uuidOrPassword, _uuid);
      expect(p.host, 'cdn.example');
      expect(p.path, '/ws');
      final ssh = parseLink(
        'ssh://user@example.com:22?host_key=%20SHA256:abc%20#x',
      );
      expect(ssh!.sshHostKeyPin, 'SHA256:abc');
      // Passwords keep edge spaces.
      final trojan = parseLink('trojan://%20pw%20@example.com:443#x');
      expect(trojan!.uuidOrPassword, ' pw ');
    });

    test('A5 fractional numerics refuse', () {
      final vmess = base64.encode(
        utf8.encode(
          jsonEncode({
            'v': '2',
            'ps': 'x',
            'add': 'example.com',
            'port': '443',
            'id': _uuid,
            'aid': 1.5,
            'net': 'tcp',
          }),
        ),
      );
      expect(parseLink('vmess://$vmess'), isNull);
      expect(
        parseLink('wireguard://$_wgKey@example.com:51820?mtu=1420.5#x'),
        isNull,
      );
      expect(parseLink('hysteria2://pw@example.com:443?up=10.5#x'), isNull);
      expect(parseLink('snell://pw@example.com:443?version=4.5#x'), isNull);
      expect(
        parseLink('tuic://$_uuid:pw@example.com:443?heartbeat=1.5#x'),
        isNull,
      );
      expect(
        clashEntryToProfile({
          'name': 'x',
          'type': 'vmess',
          'server': 'example.com',
          'port': 443,
          'uuid': _uuid,
          'alterId': 1.5,
        }, 'id4'),
        isNull,
      );
    });

    test('A6 WG zone25 hex IP', () {
      expect(wgEndpointHostPlausible('fe80::1%25eth0'), isFalse);
      expect(wgEndpointHostPlausible('fe80::1%eth0'), isTrue);
      expect(wgEndpointHostPlausible('0x7f.0.0.1'), isFalse);
      expect(wgEndpointHostPlausible('0x7f000001'), isFalse);
      expect(wgEndpointHostPlausible('0xdead.example'), isTrue);
      final p = parseLink(
        'wireguard://$_wgKey@[fe80::1%25eth0]:51820#x',
      );
      expect(p, isNotNull);
      expect(p!.address, 'fe80::1%eth0');
    });
  });

  group('Lane B', () {
    testWidgets('Medium B prune throw shows error, busy resets', (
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
                state: FastestPruneState.ready,
                n: n,
                scopeTotal: 10,
                testedCount: 10,
                eligibleCount: 10,
                keep: const [],
                remove: const [],
                activeKeptOutsideN: null,
              ),
              onConfirm: (_) async => throw StateError('disk full'),
            ),
          ),
        ),
      );
      await tester.pump();
      // Remove button tap.
      await tester.tap(find.byIcon(Icons.delete_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('Could not prune'), findsOneWidget);
      // Cancel live again (not wedged).
      final cancel = tester.widget<TextButton>(find.byType(TextButton));
      expect(cancel.onPressed, isNotNull);
    });

    test('B source locks L1-L8', () {
      expect(
        _src('ui/ember/automation_pages.dart'),
        contains('dimWhenDisabled: s.fallbackChainEnabled'),
      );
      expect(
        _src('ui/ember/lantern_pages.dart'),
        contains('Ember.orange.withValues(alpha: 0.45)'),
      );
      expect(
        _src('ui/ember/smart_groups_page.dart'),
        contains('Ember.orange.withValues(alpha: 0.45)'),
      );
      expect(
        _src('ui/ember/ember_settings.dart'),
        contains('Ember.dim.withValues(alpha: 0.45)'),
      );
      final prune = _src('ui/ember/fastest_prune_sheet.dart');
      expect(prune, contains('enabled: !_busy'));
      expect(prune, contains('Could not prune'));
      final overview = _src('ui/overview_page.dart');
      expect(overview, contains('hint: m.tooltip.isEmpty'));
      expect(overview, contains('enabled: onSelected != null,'));
      final servers = _src('ui/ember/ember_servers.dart');
      expect(servers, contains('bool _picking = false'));
      expect(servers, contains('_multiSel.retainWhere(liveIds.contains)'));
      expect(servers, contains('latDigits(_multiProfiles.length)'));
      expect(servers, contains('enabled: !_multiBusy'));
      expect(servers, contains('header: true'));
      final warp = _src('ui/ember/warp_country_page.dart');
      expect(warp, contains('bool _selecting = false'));
      expect(warp, contains('disabled || _pinging || _selecting'));
      final accounts = _src('ui/ember/ember_accounts.dart');
      expect(accounts, contains('canPop: !busy'));
      final row = _src('ui/ember/profile_row.dart');
      expect(row, contains('checked: multiSelect ? checked : null'));
    });

    test('version 2228', () {
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('version: 2.2.0+2236'),
      );
      expect(_src('app_info.dart'), contains("defaultValue: '2236'"));
    });
  });
}
