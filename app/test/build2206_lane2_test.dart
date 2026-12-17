/// Build 2206 lane 2 (security/native) — rescan 2205
/// findings A2, A4, A7, B1–B5, C4. Behavioural where
/// the surface allows (platform stop propagation over a
/// mocked channel, vault scrub shapes, cleartext
/// confirm binding); source locks for the native
/// halves that cannot run on the host. Device/CI proof
/// NOT claimed.
library;

import 'dart:io';

import 'package:firefox_vpn/psiphon/psiphon_controller.dart';
import 'package:firefox_vpn/ui/ember/ember_accounts.dart';
import 'package:firefox_vpn/ui/ember/ember_sync.dart';
import 'package:firefox_vpn/xray/bridge_platform.dart';
import 'package:firefox_vpn/xray/dnstt_platform.dart';
import 'package:firefox_vpn/xray/olcrtc_platform.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/warp_platform.dart';
import 'package:firefox_vpn/xray/wstunnel_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();
const _kt = 'android/app/src/main/kotlin/com/ralysnd/ember';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('A2 helper stop() propagates (sidecar-family shape)', () {
    var stopFails = true;
    var stateRunning = true;

    setUp(() {
      stopFails = true;
      stateRunning = true;
      BridgePlatform.lastStartError = '';
      BridgePlatform.lastStopError = '';
      WarpPlatform.lastStartError = '';
      WarpPlatform.lastStopError = '';
      DnsttPlatform.lastStartError = '';
      DnsttPlatform.lastStopError = '';
      WstunnelPlatform.lastStartError = '';
      WstunnelPlatform.lastStopError = '';
      OlcrtcPlatform.lastStartError = '';
      OlcrtcPlatform.lastStopError = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            if (call.method.endsWith('Stop')) {
              if (stopFails) {
                throw PlatformException(
                  code: 'stop-failed',
                  message: 'native stop refused',
                );
              }
              return null;
            }
            if (call.method.endsWith('State')) {
              return <String, Object?>{
                'available': true,
                'running': stateRunning,
                'ready': stateRunning,
                'stage': stateRunning ? 'ready' : 'idle',
                'error': '',
                'logTail': '',
              };
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), null);
    });

    test('all five stops rethrow and record lastStopError', () async {
      await expectLater(
        BridgePlatform.stop(),
        throwsA(isA<PlatformException>()),
      );
      await expectLater(WarpPlatform.stop(), throwsA(isA<PlatformException>()));
      await expectLater(
        DnsttPlatform.stop(),
        throwsA(isA<PlatformException>()),
      );
      await expectLater(
        WstunnelPlatform.stop(),
        throwsA(isA<PlatformException>()),
      );
      await expectLater(
        OlcrtcPlatform.stop(),
        throwsA(isA<PlatformException>()),
      );
      expect(BridgePlatform.lastStopError, contains('stop-failed'));
      expect(WarpPlatform.lastStopError, contains('stop-failed'));
      expect(DnsttPlatform.lastStopError, contains('stop-failed'));
      expect(WstunnelPlatform.lastStopError, contains('stop-failed'));
      expect(OlcrtcPlatform.lastStopError, contains('stop-failed'));
    });

    test('state() surfaces the stop failure while still running', () async {
      await expectLater(WarpPlatform.stop(), throwsA(anything));
      final s = await WarpPlatform.state();
      expect(s.running, isTrue);
      expect(s.stage, 'error');
      expect(s.error, startsWith('stop failed:'));
      await expectLater(BridgePlatform.stop(), throwsA(anything));
      final b = await BridgePlatform.state();
      expect(b.error, startsWith('stop failed:'));
    });

    test('a landed stop clears lastStopError', () async {
      await expectLater(DnsttPlatform.stop(), throwsA(anything));
      expect(DnsttPlatform.lastStopError, isNotEmpty);
      stopFails = false;
      await DnsttPlatform.stop();
      expect(DnsttPlatform.lastStopError, isEmpty);
    });

    test('stateStrict throws on an unavailable state read', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('app/android'),
            (call) async => null,
          );
      await expectLater(BridgePlatform.stateStrict(), throwsStateError);
      await expectLater(WarpPlatform.stateStrict(), throwsStateError);
      await expectLater(DnsttPlatform.stateStrict(), throwsStateError);
      await expectLater(WstunnelPlatform.stateStrict(), throwsStateError);
      await expectLater(OlcrtcPlatform.stateStrict(), throwsStateError);
    });
  });

  group('A4 MASQUE SNI uppercase legacy bypass (source lock)', () {
    test('validSni legacy check is case-insensitive', () {
      final kt = read('$_kt/AetherCore.kt');
      expect(
        kt,
        contains('!sni.equals("www.cloudflare.com", ignoreCase = true)'),
      );
      expect(kt, isNot(contains('sni != "www.cloudflare.com"')));
    });
  });

  group('A7 OpenVPN ipv6Captured earned, failure journaled (source lock)', () {
    test('stamp only after builder success + establish', () {
      final kt = read('$_kt/OpenVpnService.kt');
      // No pre-claim before the builder calls.
      expect(kt, isNot(contains('OpenVpnService.ipv6Captured = true')));
      expect(kt, contains('OpenVpnService.ipv6Captured = ipv6CaptureOk'));
      expect(
        kt.indexOf('OpenVpnService.ipv6Captured = ipv6CaptureOk'),
        greaterThan(kt.indexOf('if (tun != null && fd >= 0)')),
      );
      expect(kt, contains('IPv6 capture FAILED'));
      expect(kt, contains('IPv6 blackhole capture FAILED'));
      expect(kt, contains('IPv6 is NOT captured this session'));
    });
  });

  group('B1 Psiphon upstream vault/scrub', () {
    test('scrub blanks upstream, keeps the rest, input untouched', () {
      final s = PsiphonSettings()
        ..upstream = 'http://user:pass@proxy.example.com:8080'
        ..region = 'DE';
      final json = s.toJson();
      final scrubbed = scrubPsiphonSettingsJson(json);
      expect(scrubbed['upstream'], '');
      expect(scrubbed['region'], 'DE');
      expect(json['upstream'], contains('user:pass'));
      // In-memory round-trip stays whole (settings edits
      // build through toJson; scrubbing there would
      // forget the upstream on any unrelated edit).
      expect(PsiphonSettings.fromJson(s.toJson()).upstream, s.upstream);
    });

    test('backup engine section carries no upstream credential', () {
      final psiphon = PsiphonController()
        ..settings.upstream = 'socks5://user:pass@proxy.example.com:1080';
      addTearDown(psiphon.dispose);
      final sections = buildEngineSections(psiphon: psiphon);
      final psi = sections['psiphonSettings']! as Map<String, dynamic>;
      expect(psi['upstream'], '');
    });

    test('scrubbed restore keeps this device upstream; legacy wins', () async {
      final psiphon = PsiphonController()
        ..settings.upstream = 'http://mine.example.com:8080';
      addTearDown(psiphon.dispose);
      final scrubbed = scrubPsiphonSettingsJson(PsiphonSettings().toJson());
      final failed = await applyEngineSections({
        'psiphonSettings': scrubbed,
      }, psiphon: psiphon);
      expect(failed, isEmpty);
      expect(psiphon.settings.upstream, 'http://mine.example.com:8080');
      final legacy = PsiphonSettings()
        ..upstream = 'http://restored.example.com:8080';
      await applyEngineSections({
        'psiphonSettings': legacy.toJson(),
      }, psiphon: psiphon);
      expect(psiphon.settings.upstream, 'http://restored.example.com:8080');
    });

    test('controller vaults first, fail-closed, migrates legacy (pin)', () {
      final dart = read('lib/psiphon/psiphon_controller.dart');
      expect(
        dart,
        contains("const psiphonUpstreamVaultKey = 'psiphon_upstream'"),
      );
      expect(dart, contains('SecretStore.store('));
      expect(
        dart,
        contains("'settings': scrubPsiphonSettingsJson(settings.toJson())"),
      );
      expect(dart, contains('legacyUpstreamPlaintext'));
      expect(dart, isNot(contains("'settings': settings.toJson()")));
    });
  });

  group('B2 hwid + wgWstunnelUrl in the vault lists', () {
    test('subscription hwid extract/scrub/apply round-trips', () {
      final sub = <String, dynamic>{
        'url': 'https://example.com/sub',
        'fallbackUrl': '',
        'hwid': 'device-id-123',
        'customHeaders': <String, String>{},
      };
      final blob = extractSubscriptionSecrets(sub);
      expect(blob['hwid'], 'device-id-123');
      final scrubbed = scrubSubscriptionJson(sub);
      expect(scrubbed['hwid'], '');
      expect(scrubbed['url'], '');
      final restored = applySubscriptionSecrets(scrubbed, blob);
      expect(restored['hwid'], 'device-id-123');
      expect(subscriptionSecretFields, contains('hwid'));
      expect(subscriptionSecretStringFields, contains('hwid'));
    });

    test('wgWstunnelUrl is a settings secret field', () {
      expect(settingsSecretFields, contains('wgWstunnelUrl'));
    });
  });

  group('B3 Mozilla LAN proxy without login fail-closed (pins)', () {
    test('core Validate + Load clamp + settings UI guard', () {
      final go = read('../core/internal/config/config.go');
      expect(go, contains('proxyListenIsLoopback'));
      expect(go, contains('no proxy login is set'));
      expect(go, contains('clamped to'));
      final page = read('lib/ui/settings_page.dart');
      expect(page, contains('emberSettingsEnterAUsernameAnd2'));
      // Both directions guarded: picking LAN without a
      // login, and clearing the login while shared.
      expect(
        'sharedWithLan(proxyListen)'.allMatches(page).length,
        greaterThanOrEqualTo(2),
      );
    });
  });

  group('B4 logcat identifier lines removed (source lock)', () {
    test('no network key / edge IPs / host / SNI / raw core in logcat', () {
      final cfEdge = read('$_kt/CfEdge.kt');
      expect(cfEdge, isNot(contains('working edges (\${it.joinToString()})')));
      expect(cfEdge, isNot(contains('Log.i(TAG, "on \$n:')));
      for (final f in ['CfFamily.kt', 'arena/CfFamily.kt']) {
        expect(read('$_kt/$f'), isNot(contains('verdict on \${v.net}')));
      }
      final worker = read('$_kt/WorkerRoute.kt');
      expect(worker, isNot(contains('\$host via \${addr.hostAddress}')));
      expect(worker, isNot(contains('Log.i(TAG, text)')));
      expect(
        read('$_kt/arena/WorkerRoute.kt'),
        isNot(contains('Log.i(TAG, text)')),
      );
      final aether = read('$_kt/AetherCore.kt');
      expect(aether, isNot(contains('Log.i(TAG, "[\$id] \$line")')));
      // The in-app ring stays (user device, scrubbed on share).
      expect(aether, contains('logRing.addLast(line)'));
    });
  });

  group('B5 cert-pin retry cleartext confirm bound to the address', () {
    test('confirm covers only the exact confirmed http address', () {
      expect(
        cleartextConfirmCovers(
          'http://a.example.com/sub',
          'http://a.example.com/sub',
        ),
        isTrue,
      );
      expect(
        cleartextConfirmCovers(
          'http://b.example.com/sub',
          'http://a.example.com/sub',
        ),
        isFalse,
      );
      expect(cleartextConfirmCovers('http://a.example.com/sub', null), isFalse);
      expect(cleartextConfirmCovers('https://a.example.com/sub', null), isTrue);
    });

    test('sheet re-confirms an edited URL before the pin retry (pin)', () {
      final dart = read('lib/ui/ember/ember_accounts.dart');
      // Build 2207 (LB-1) superseded the single-address
      // binding with an exact-address SET covering the
      // fallback too; the pin retry re-confirms both.
      expect(dart, contains('cleartextConfirmedUrls'));
      expect(dart, contains('confirmCleartextFor(['));
      expect(
        dart,
        isNot(
          contains(
            "allowCleartext: url.text.trim().startsWith(\n"
            "                                    'http://',",
          ),
        ),
      );
    });
  });

  group('C4 Bridge republish screen-off stretch (source lock)', () {
    test('60 s screen-off, stale bound 120 s like the siblings', () {
      final kt = read('$_kt/BridgeVpnService.kt');
      expect(kt, contains('REPUBLISH_SCREEN_OFF_MS = 60_000L'));
      expect(kt, contains('STALE_SNAPSHOT_MS = 120_000L'));
      expect(kt, contains('fun republishDelayMs()'));
      expect(kt, contains('isInteractive'));
      // Build 2207 (rescan D2): screen-on cadence is the
      // siblings' 30 s now, inside the 120 s stale bound.
      expect(kt, contains('REPUBLISH_MS = 30_000L'));
    });
  });
}
