/// Build 2208 lane 2 (security/battery) — rescan 2207
/// findings LB7-1, LB7-2, E1. Behavioural where the
/// surface allows (live loopback redirect servers for
/// the subscription fetcher + the shared redirect
/// helper both ruleset fetchers ride, controller vault
/// flow through a mocked Keystore channel, pure
/// backoff policy); source locks for the shell/ruleset
/// wiring that cannot run on the host. Device/CI proof
/// NOT claimed.
library;

import 'dart:convert';
import 'dart:io';

import 'package:firefox_vpn/core/poll_policy.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/sub_fetcher.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

const _vlessLink =
    'vless://11111111-2222-3333-4444-555555555555@node.example.com:443'
    '?security=tls&type=tcp#Node';

/// The self-signed fixture's DER SHA-256 (same fixture
/// build2050 pins).
const _fixtureCertSha256 =
    'e28007a7486566f9ef1e409e7d1cdc73a279cebb22b0928aeb068289955f41f5';

Future<HttpServer> _serve(
  void Function(HttpRequest) handler, {
  bool secure = false,
  String host = '127.0.0.1',
}) async {
  final HttpServer server;
  if (secure) {
    final ctx = SecurityContext()
      ..useCertificateChain('test/fixtures/sub_tls_cert.pem')
      ..usePrivateKey('test/fixtures/sub_tls_key.pem');
    server = await HttpServer.bindSecure(host, 0, ctx);
  } else {
    server = await HttpServer.bind(host, 0);
  }
  server.listen((req) async {
    handler(req);
    await req.response.close();
  });
  return server;
}

void _redirect(HttpRequest req, String location) {
  req.response.statusCode = 302;
  req.response.headers.set(HttpHeaders.locationHeader, location);
  req.response.contentLength = 0;
}

void main() {
  // No TestWidgetsFlutterBinding for the fetcher group:
  // it mocks HttpClient and these tests run real
  // loopback servers, like build2050/build2207_lane2.
  // The LB7-2 group installs its own channel mock via
  // TestDefaultBinaryMessengerBinding, which needs the
  // binding — ensured inside that group only, after
  // the fetcher tests have run (groups run in order).

  group('LB7-1 redirect hops re-validated, headers never cleartext', () {
    setUp(() => subFetchProxyDirective = 'DIRECT');
    tearDown(() => subFetchProxyDirective = '');

    test('pure hop policy: downgrade and unconfirmed cleartext refused', () {
      bool allowed(
        String original,
        String current,
        String next, {
        bool allowCleartext = false,
      }) => redirectHopAllowed(
        original: Uri.parse(original),
        current: Uri.parse(current),
        next: Uri.parse(next),
        allowCleartext: allowCleartext,
      );
      // https -> http is a downgrade: refused even to
      // loopback, even if a cleartext flag is set (the
      // confirm never covered the redirect target).
      expect(
        allowed(
          'https://a.example.com/sub',
          'https://a.example.com/sub',
          'http://a.example.com/sub',
        ),
        isFalse,
      );
      expect(
        allowed(
          'https://a.example.com/sub',
          'https://a.example.com/sub',
          'http://127.0.0.1/sub',
          allowCleartext: true,
        ),
        isFalse,
      );
      // http -> https -> http: the second hop downgrades.
      expect(
        allowed(
          'http://a.example.com/sub',
          'https://a.example.com/sub',
          'http://a.example.com/sub',
          allowCleartext: true,
        ),
        isFalse,
      );
      // Confirmed http original: same-origin http hop ok,
      // another http host/port is unconfirmed cleartext.
      expect(
        allowed(
          'http://a.example.com/sub',
          'http://a.example.com/sub',
          'http://a.example.com/other',
          allowCleartext: true,
        ),
        isTrue,
      );
      expect(
        allowed(
          'http://a.example.com/sub',
          'http://a.example.com/sub',
          'http://b.example.com/sub',
          allowCleartext: true,
        ),
        isFalse,
      );
      expect(
        allowed(
          'http://a.example.com:8080/sub',
          'http://a.example.com:8080/sub',
          'http://a.example.com:9090/sub',
          allowCleartext: true,
        ),
        isFalse,
      );
      // Unconfirmed http original (loopback exempt only
      // on its own origin).
      expect(
        allowed(
          'http://127.0.0.1:8080/sub',
          'http://127.0.0.1:8080/sub',
          'http://127.0.0.1:8080/other',
        ),
        isTrue,
      );
      expect(
        allowed(
          'http://127.0.0.1:8080/sub',
          'http://127.0.0.1:8080/sub',
          'http://127.0.0.2:8080/sub',
        ),
        isFalse,
      );
      // https hops and http -> https upgrades pass;
      // non-http(s) targets never do.
      expect(
        allowed(
          'https://a.example.com/sub',
          'https://a.example.com/sub',
          'https://cdn.example.com/sub',
        ),
        isTrue,
      );
      expect(
        allowed(
          'http://a.example.com/sub',
          'http://a.example.com/sub',
          'https://a.example.com/sub',
          allowCleartext: true,
        ),
        isTrue,
      );
      expect(
        allowed(
          'https://a.example.com/sub',
          'https://a.example.com/sub',
          'file:///etc/passwd',
        ),
        isFalse,
      );
    });

    test('pure header policy: sensitive headers stay on the original host', () {
      bool ride(String o, String n) =>
          redirectHeadersMayRide(original: Uri.parse(o), next: Uri.parse(n));
      expect(
        ride('https://a.example.com/sub', 'https://a.example.com/x'),
        isTrue,
      );
      expect(
        ride('http://a.example.com/sub', 'https://a.example.com/sub'),
        isTrue,
      );
      expect(
        ride('https://a.example.com/sub', 'https://cdn.example.com/sub'),
        isFalse,
      );
    });

    test('live: https subscription 302 to http is refused, '
        'target never hit, headers never sent cleartext', () async {
      var cleartextHits = 0;
      String? cleartextHwid;
      final plain = await _serve((req) {
        cleartextHits++;
        cleartextHwid = req.headers.value('x-hwid');
        req.response.write(_vlessLink);
      });
      addTearDown(() => plain.close(force: true));
      final secure = await _serve(
        (req) => _redirect(req, 'http://127.0.0.1:${plain.port}/sub'),
        secure: true,
      );
      addTearDown(() => secure.close(force: true));

      await expectLater(
        fetchSubscription(
          'https://127.0.0.1:${secure.port}/sub',
          certPin: _fixtureCertSha256,
          hwid: 'HWID-SENTINEL-2208',
          headers: const {'Authorization': 'Bearer <redacted>'},
        ),
        throwsA(
          isA<SubFetchException>()
              .having((e) => e.kind, 'kind', SubFetchErrorKind.invalidUrl)
              .having((e) => e.message, 'message', contains('plain http')),
        ),
      );
      expect(cleartextHits, 0);
      expect(cleartextHwid, isNull);
    });

    test('live: https -> https same-host redirect still serves, '
        'headers ride', () async {
      String? seenHwid;
      late HttpServer secure;
      secure = await _serve((req) {
        if (req.uri.path == '/sub') {
          _redirect(req, 'https://127.0.0.1:${secure.port}/real');
        } else {
          seenHwid = req.headers.value('x-hwid');
          req.response.write(_vlessLink);
        }
      }, secure: true);
      addTearDown(() => secure.close(force: true));

      final r = await fetchSubscription(
        'https://127.0.0.1:${secure.port}/sub',
        certPin: _fixtureCertSha256,
        hwid: 'HWID-SENTINEL-2208',
      );
      expect(r.profiles, hasLength(1));
      expect(seenHwid, 'HWID-SENTINEL-2208');
    });

    test('live: confirmed http same-origin redirect serves; '
        'cross-origin http redirect refused before the socket', () async {
      var otherHits = 0;
      final other = await _serve((req) {
        otherHits++;
        req.response.write(_vlessLink);
      }, host: '127.0.0.2');
      addTearDown(() => other.close(force: true));
      late HttpServer plain;
      plain = await _serve((req) {
        switch (req.uri.path) {
          case '/same':
            _redirect(req, 'http://127.0.0.1:${plain.port}/real');
          case '/cross':
            _redirect(req, 'http://127.0.0.2:${other.port}/sub');
          default:
            req.response.write(_vlessLink);
        }
      });
      addTearDown(() => plain.close(force: true));

      final ok = await fetchSubscription(
        'http://127.0.0.1:${plain.port}/same',
        allowCleartext: true,
      );
      expect(ok.profiles, hasLength(1));

      await expectLater(
        fetchSubscription(
          'http://127.0.0.1:${plain.port}/cross',
          allowCleartext: true,
          hwid: 'HWID-SENTINEL-2208',
        ),
        throwsA(isA<SubFetchException>()),
      );
      expect(otherHits, 0);
    });

    test('live: shared helper strips sensitive headers on a '
        'cross-host https hop (both ruleset fetchers ride it)', () async {
      String? secondHwid;
      var secondHit = false;
      final second = await _serve(
        (req) {
          secondHit = true;
          secondHwid = req.headers.value('x-hwid');
          req.response.write('{}');
        },
        secure: true,
        host: '127.0.0.2',
      );
      addTearDown(() => second.close(force: true));
      final first = await _serve(
        (req) => _redirect(req, 'https://127.0.0.2:${second.port}/rules'),
        secure: true,
      );
      addTearDown(() => first.close(force: true));

      final client = HttpClient();
      client.findProxy = (_) => 'DIRECT';
      client.badCertificateCallback = (cert, host, port) => true;
      addTearDown(() => client.close(force: true));
      final resp = await openRedirectCheckedGet(
        client,
        Uri.parse('https://127.0.0.1:${first.port}/rules'),
        allowCleartext: false,
        responseTimeout: const Duration(seconds: 10),
        decorate: (request, headersMayRide) {
          if (headersMayRide) {
            request.headers.set('x-hwid', 'HWID-SENTINEL-2208');
          }
        },
      );
      await resp.drain<void>();
      expect(resp.statusCode, 200);
      expect(secondHit, isTrue);
      expect(secondHwid, isNull);
    });

    test('live: redirect loop is bounded, missing Location refused', () async {
      late HttpServer plain;
      plain = await _serve((req) {
        if (req.uri.path == '/loop') {
          _redirect(req, 'http://127.0.0.1:${plain.port}/loop');
        } else {
          req.response.statusCode = 302;
          req.response.contentLength = 0;
        }
      });
      addTearDown(() => plain.close(force: true));

      await expectLater(
        fetchSubscription(
          'http://127.0.0.1:${plain.port}/loop',
          allowCleartext: true,
        ),
        throwsA(
          isA<SubFetchException>().having(
            (e) => e.message,
            'message',
            contains('too many times'),
          ),
        ),
      );
      await expectLater(
        fetchSubscription(
          'http://127.0.0.1:${plain.port}/nowhere',
          allowCleartext: true,
        ),
        throwsA(
          isA<SubFetchException>().having(
            (e) => e.message,
            'message',
            contains('no destination'),
          ),
        ),
      );
    });

    test('ruleset fetchers ride the checked helper (source lock)', () {
      final settings = read('lib/ui/ember/ember_settings.dart');
      expect(settings, contains('openRedirectCheckedGet('));
      // The confirm for the exact ruleset address threads
      // into the fetcher; it never covers a downgrade hop.
      expect(settings, contains('allowCleartext: allowCleartext'));
      final ctrl = read('lib/xray/xray_controller.dart');
      expect(ctrl, contains('openRedirectCheckedGet('));
      // Paste path has no cleartext confirm: fail closed.
      expect(ctrl, contains('allowCleartext: false'));
      final fetcher = read('lib/xray/sub_fetcher.dart');
      expect(fetcher, contains('request.followRedirects = false'));
      // Fallback hops validate against the fallback's own
      // confirm, like the fallback address itself (LB-1).
      expect(fetcher, contains('allowCleartext: allowCleartextFallback'));
    });
  });

  group('LB7-2 direct-exit baseline IP vaulted, out of state.json/backup', () {
    const baselineIp = '203.0.113.99';
    late Directory tempDir;
    late Map<String, String> vault;
    var vaultOk = true;

    File stateFile() => File('${tempDir.path}/xray/state.json');

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      tempDir = await Directory.systemTemp.createTemp('ember2208-');
      vault = {};
      vaultOk = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            switch (call.method) {
              case 'dataDir':
                return '${tempDir.path}/core';
              case 'secretStore':
                if (!vaultOk) return false;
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
              default:
                return null;
            }
          });
    });

    tearDown(() async {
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
    });

    Future<void> seedLegacyStore() async {
      await stateFile().parent.create(recursive: true);
      await stateFile().writeAsString(
        jsonEncode({
          'schemaVersion': 1,
          'profiles': <Object?>[],
          'subscriptions': <Object?>[],
          'settings': XraySettings().toJson(),
          'warpProfile': WarpProfile().toJson(),
          'selectedProfileId': '',
          // Pre-2208 plaintext shape.
          'directExitBaselineIp': baselineIp,
          'directExitBaselineAtMs': 123456789,
        }),
      );
    }

    Future<void> settleDispose(XrayController c) async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      c.dispose();
    }

    test('legacy plaintext migrates to the vault on load; '
        'disk + backup scrubbed; next load rehydrates', () async {
      await seedLegacyStore();
      final c = XrayController();
      await c.load();
      // In-memory complete from the document...
      expect(c.directExitBaselineIpForTest, baselineIp);
      // ...and the load-triggered migration save vaulted
      // + scrubbed it in the same session.
      expect(vault[directExitBaselineVaultKey], baselineIp);
      final disk = await stateFile().readAsString();
      expect(disk.contains(baselineIp), isFalse);
      expect((jsonDecode(disk) as Map)['directExitBaselineIp'], '');
      final backup = await c.exportBackup();
      expect(backup, isNotNull);
      expect(backup!.contains(baselineIp), isFalse);
      await settleDispose(c);

      // Scrubbed store + vault: rehydrated on next load.
      final c2 = XrayController();
      await c2.load();
      expect(c2.directExitBaselineIpForTest, baselineIp);
      await settleDispose(c2);
    });

    test('a legacy backup baseline is never adopted '
        '(device-local on restore)', () async {
      await seedLegacyStore();
      final c = XrayController();
      await c.load();
      expect(c.directExitBaselineIpForTest, baselineIp);
      final legacyBackup = jsonEncode({
        'schemaVersion': 1,
        'profiles': <Object?>[],
        'subscriptions': <Object?>[],
        'settings': XraySettings().toJson(),
        'warpProfile': WarpProfile().toJson(),
        'selectedProfileId': '',
        'directExitBaselineIp': '198.51.100.7',
        'directExitBaselineAtMs': 999,
      });
      final result = await c.importBackup(legacyBackup);
      expect(result, isNotNull);
      // This device's baseline stands; the backup's
      // address neither replaces it nor reaches disk.
      expect(c.directExitBaselineIpForTest, baselineIp);
      final disk = await stateFile().readAsString();
      expect(disk.contains('198.51.100.7'), isFalse);
      expect(disk.contains(baselineIp), isFalse);
      expect(vault[directExitBaselineVaultKey], baselineIp);
      await settleDispose(c);
    });

    test('vault failure is fail-closed: no scrubbed write, '
        'previous document stays, failure surfaced', () async {
      await seedLegacyStore();
      vaultOk = false;
      final c = XrayController();
      await c.load();
      expect(c.directExitBaselineIpForTest, baselineIp);
      expect(c.vaultWriteFailed, isTrue);
      // The migration save wrote NOTHING (scan 44): the
      // legacy document is untouched rather than a
      // scrubbed copy that would lose the baseline.
      final disk = await stateFile().readAsString();
      expect(disk.contains(baselineIp), isTrue);
      expect(vault.containsKey(directExitBaselineVaultKey), isFalse);
      await settleDispose(c);
    });

    test('diagnostics known-secrets include the baseline (source lock)', () {
      final ctrl = read('lib/xray/xray_controller.dart');
      // PIN UPDATED 2212 (M4): the list lives in the
      // diagnosticKnownSecrets getter now.
      expect(ctrl, contains('diagnosticKnownSecrets'));
      expect(ctrl, contains('_directExitBaselineIp,'));
      expect(
        ctrl,
        contains(
          "'directExitBaselineIp': scrubSecrets ? '' : _directExitBaselineIp",
        ),
      );
    });
  });

  group('E1 battery-log load retry bounded, no OFF loop', () {
    test('backoff schedule is bounded and capped', () {
      expect(batteryLogRetryDelay(1), const Duration(seconds: 30));
      expect(batteryLogRetryDelay(2), const Duration(seconds: 60));
      expect(batteryLogRetryDelay(3), const Duration(seconds: 120));
      expect(batteryLogRetryDelay(4), const Duration(minutes: 5));
      expect(batteryLogRetryDelay(100), const Duration(minutes: 5));
    });

    test('OFF arm gives up after bounded attempts; ON keeps capped retry', () {
      for (var f = 1; f < batteryLogOffMaxAttempts; f++) {
        expect(
          batteryLogRetryAllowed(reportEnabled: false, failures: f),
          isTrue,
          reason: 'failure $f',
        );
      }
      expect(
        batteryLogRetryAllowed(
          reportEnabled: false,
          failures: batteryLogOffMaxAttempts,
        ),
        isFalse,
      );
      expect(
        batteryLogRetryAllowed(reportEnabled: false, failures: 100),
        isFalse,
      );
      expect(
        batteryLogRetryAllowed(reportEnabled: true, failures: 100),
        isTrue,
      );
    });

    test('shell wiring: backoff gate on both arms + sync, '
        'one-shot timer, dispose cancels (source lock)', () {
      final shell = read('lib/ui/ember/ember_shell.dart');
      expect(shell, contains('batteryLogRetryDelay('));
      expect(shell, contains('batteryLogRetryAllowed('));
      expect(shell, contains('_batteryLogRetryTimer?.cancel();'));
      // Both tick arms refuse to re-attempt while a
      // retry is pending, and both sync branches refuse
      // to fire the tick that would loop via tick-end
      // re-sync.
      expect(
        'if (_batteryLog == null && !_batteryLogLoadDue) return;'
            .allMatches(shell)
            .length,
        2,
      );
      expect(shell, contains('_batteryLogLoadDue) {'));
      expect(shell, contains('(_batteryLog != null || _batteryLogLoadDue)'));
      // OFF exhaustion latches resolved instead of looping.
      expect(shell, contains('_batteryOffResolved = !retryArmed;'));
      // Still exactly the three gated periodic timers
      // (D1); the retry is one-shot.
      expect('Timer.periodic'.allMatches(shell).length, 3);
    });
  });
}
