/// Build 2207 lane 2 (security/battery) — rescan 2206
/// findings LB-1, N3/D3, D1, D2. Behavioural where the
/// surface allows (fetcher fallback confirm over a live
/// loopback server, controller guards, pure label/timer
/// policy); source locks for the shell/native wiring
/// that cannot run on the host. Device/CI proof NOT
/// claimed.
library;

import 'dart:io';

import 'package:firefox_vpn/core/poll_policy.dart';
import 'package:firefox_vpn/ui/ember/battery_report.dart';
import 'package:firefox_vpn/ui/ember/ember_accounts.dart';
import 'package:firefox_vpn/xray/sub_fetcher.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();
const _kt = 'android/app/src/main/kotlin/com/ralysnd/ember';

const _vlessLink =
    'vless://11111111-2222-3333-4444-555555555555@node.example.com:443'
    '?security=tls&type=tcp#Node';

void main() {
  // No TestWidgetsFlutterBinding: it mocks HttpClient
  // (400 for every request) and the LB-1 fetcher test
  // runs a real loopback server, like build2050.

  group('LB-1 cleartext confirm bound per exact address', () {
    test('fallback on another http host needs its own confirm', () {
      expect(
        cleartextUrlsNeedingConfirm(
          ['http://a.example.com/sub', 'http://b.example.com/sub'],
          {'http://a.example.com/sub'},
        ),
        ['http://b.example.com/sub'],
      );
      // Both confirmed: nothing left to ask.
      expect(
        cleartextUrlsNeedingConfirm(
          ['http://a.example.com/sub', 'http://b.example.com/sub'],
          {'http://a.example.com/sub', 'http://b.example.com/sub'},
        ),
        isEmpty,
      );
      // https fallback needs no confirm; empty neither.
      expect(
        cleartextUrlsNeedingConfirm(
          ['http://a.example.com/sub', 'https://b.example.com/sub', ''],
          {'http://a.example.com/sub'},
        ),
        isEmpty,
      );
      // Same address twice asks once.
      expect(
        cleartextUrlsNeedingConfirm([
          'http://a.example.com/sub',
          ' http://a.example.com/sub ',
        ], {}),
        ['http://a.example.com/sub'],
      );
    });

    test('scheme casing cannot slip the confirm guard', () {
      expect(isCleartextHttpUrl('HTTP://a.example.com/sub'), isTrue);
      expect(isCleartextHttpUrl('https://a.example.com/sub'), isFalse);
      expect(isCleartextHttpUrl(''), isFalse);
      expect(cleartextUrlsNeedingConfirm(['HTTP://a.example.com/sub'], {}), [
        'HTTP://a.example.com/sub',
      ]);
      expect(
        cleartextConfirmCovers('HTTP://b.example.com/sub', 'http://a/sub'),
        isFalse,
      );
    });

    test('fetcher: primary confirm never covers the http fallback', () async {
      // The host test environment exports a proxy for
      // non-loopback hosts; pin DIRECT so 127.0.0.2
      // reaches the test server, not the proxy.
      subFetchProxyDirective = 'DIRECT';
      addTearDown(() => subFetchProxyDirective = '');
      // Primary answers 503 (fallback-worthy); fallback
      // is plain http on a non-exempt loopback-range
      // host (only 127.0.0.1/localhost/::1 are exempt).
      final primary = await HttpServer.bind('127.0.0.1', 0);
      addTearDown(() => primary.close(force: true));
      primary.listen((req) async {
        req.response.statusCode = 503;
        req.response.contentLength = 0;
        await req.response.close();
      });
      final fallback = await HttpServer.bind('127.0.0.2', 0);
      addTearDown(() => fallback.close(force: true));
      fallback.listen((req) async {
        req.response.contentLength = _vlessLink.length;
        req.response.write(_vlessLink);
        await req.response.close();
      });
      final primaryUrl = 'http://127.0.0.1:${primary.port}/sub';
      final fallbackUrl = 'http://127.0.0.2:${fallback.port}/sub';

      // Primary confirmed, fallback NOT: refused before
      // the fallback socket opens, with the named words.
      await expectLater(
        fetchSubscription(
          primaryUrl,
          allowCleartext: true,
          fallbackUrl: fallbackUrl,
        ),
        throwsA(
          isA<SubFetchException>().having(
            (e) => e.message,
            'message',
            contains('plain http'),
          ),
        ),
      );

      // Fallback confirmed for its own address: served.
      final r = await fetchSubscription(
        primaryUrl,
        allowCleartext: true,
        allowCleartextFallback: true,
        fallbackUrl: fallbackUrl,
      );
      expect(r.usedFallback, isTrue);
      expect(r.profiles, hasLength(1));
    });

    test('controller add refuses an unconfirmed http fallback', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      await expectLater(
        c.addSubscription(
          'https://a.example.com/sub',
          fallbackUrl: 'http://b.example.com/sub',
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'cleartext-subscription',
          ),
        ),
      );
      expect(c.subscriptions, isEmpty);
      // The primary's confirm does not cover it either.
      await expectLater(
        c.addSubscription(
          'http://a.example.com/sub',
          fallbackUrl: 'http://b.example.com/sub',
          allowCleartext: true,
        ),
        throwsA(isA<StateError>()),
      );
      expect(c.subscriptions, isEmpty);
    });

    test('fallback confirm persists; pre-2207 record loads false', () {
      final sub = Subscription(id: 's1', url: 'https://a.example.com/sub')
        ..allowCleartextConfirmed = true
        ..allowCleartextFallbackConfirmed = true;
      final back = Subscription.fromJson(sub.toJson());
      expect(back.allowCleartextConfirmed, isTrue);
      expect(back.allowCleartextFallbackConfirmed, isTrue);

      final legacy = sub.toJson()..remove('allowCleartextFallbackConfirmed');
      expect(
        Subscription.fromJson(legacy).allowCleartextFallbackConfirmed,
        isFalse,
      );
    });

    test('sheet + controller threading (source lock)', () {
      final sheet = read('lib/ui/ember/ember_accounts.dart');
      // Submit and pin-retry both confirm primary+fallback.
      expect('confirmCleartextFor(['.allMatches(sheet).length, 2);
      expect(sheet, contains('allowCleartextFallback:'));
      final ctrl = read('lib/xray/xray_controller.dart');
      expect(
        ctrl,
        contains('allowCleartextFallback: sub.allowCleartextFallbackConfirmed'),
      );
      final fetcher = read('lib/xray/sub_fetcher.dart');
      expect(
        fetcher,
        contains('_validateSubUrl(fb, allowCleartext: allowCleartextFallback)'),
      );
    });
  });

  group('N3/D3 battery labels name every helper leg', () {
    test('chain underlay names itself over the base row', () {
      expect(
        xrayBatteryLabel(base: 'V2Ray', underlay: 'psiphon'),
        'V2Ray over Psiphon',
      );
      expect(
        xrayBatteryLabel(base: 'V2Ray', underlay: 'warp'),
        'V2Ray over WARP',
      );
      expect(
        xrayBatteryLabel(base: 'V2Ray', underlay: 'dnstt'),
        'V2Ray over DNSTT',
      );
      expect(
        xrayBatteryLabel(base: 'V2Ray', underlay: 'olcrtc'),
        'V2Ray over OLCRTC',
      );
      expect(xrayBatteryLabel(base: 'V2Ray'), 'V2Ray');
      // Unknown underlay junk never splits rows.
      expect(xrayBatteryLabel(base: 'V2Ray', underlay: 'bogus'), 'V2Ray');
    });

    test('DNSCrypt and WG-wstunnel rows; legs compose', () {
      expect(
        xrayBatteryLabel(base: 'V2Ray', dnsCrypt: true),
        'V2Ray + DNSCrypt',
      );
      expect(
        xrayBatteryLabel(base: 'WireGuard', wgWstunnel: true),
        'WireGuard + wstunnel',
      );
      expect(
        xrayBatteryLabel(
          base: 'V2Ray',
          underlay: 'psiphon',
          zapret: true,
          warpOverlay: true,
          dnsCrypt: true,
        ),
        'V2Ray over Psiphon + Zapret + WARP overlay + DNSCrypt',
      );
    });

    test('markers persist for adopted sessions (source lock)', () {
      final ctrl = read('lib/xray/xray_controller.dart');
      for (final key in [
        'sessionZapretMarker',
        'sessionDnsCryptMarker',
        'sessionWgWstunnelMarker',
      ]) {
        // Saved, restored, re-stamped at adoption.
        expect(ctrl, contains("'$key':"), reason: key);
        expect(ctrl, contains("doc['$key'] == true"), reason: key);
      }
      expect(ctrl, contains('_sessionZapretMarker = _sessionZapretStrategy'));
      expect(ctrl, contains('bool get sessionDnsCryptActive'));
      expect(ctrl, contains('bool get sessionWgWstunnelActive'));
      final shell = read('lib/ui/ember/ember_shell.dart');
      expect(shell, contains('underlay: _xray.sessionUnderlay'));
      expect(shell, contains('dnsCrypt: _xray.sessionDnsCryptActive'));
      expect(shell, contains('wgWstunnel: _xray.sessionWgWstunnelActive'));
    });
  });

  group('D1 opt-in timers gated on session/foreground', () {
    test('budget timer exists only with cap + live session', () {
      expect(
        budgetTimerPeriod(
          capEnabled: false,
          sessionLive: true,
          foreground: true,
        ),
        isNull,
      );
      expect(
        budgetTimerPeriod(
          capEnabled: true,
          sessionLive: false,
          foreground: true,
        ),
        isNull,
      );
      expect(
        budgetTimerPeriod(
          capEnabled: true,
          sessionLive: false,
          foreground: false,
        ),
        isNull,
      );
      expect(
        budgetTimerPeriod(
          capEnabled: true,
          sessionLive: true,
          foreground: true,
        ),
        const Duration(seconds: 5),
      );
      // Backgrounded: the counters' own 30 s freshness.
      expect(
        budgetTimerPeriod(
          capEnabled: true,
          sessionLive: true,
          foreground: false,
        ),
        const Duration(seconds: 30),
      );
    });

    test('battery checkpoint timer needs an open/live/pending session', () {
      bool needed({
        bool report = true,
        bool live = false,
        bool open = false,
        bool pending = false,
      }) => batteryCheckpointTimerNeeded(
        reportEnabled: report,
        sessionLive: live,
        sessionOpen: open,
        checkpointPending: pending,
      );
      expect(needed(report: false, live: true, open: true), isFalse);
      expect(needed(), isFalse);
      expect(needed(live: true), isTrue);
      expect(needed(open: true), isTrue);
      expect(needed(pending: true), isTrue);
    });

    test('pause countdown ticker is foreground-only', () {
      expect(
        pauseCountdownTickerNeeded(pauseScheduled: true, foreground: true),
        isTrue,
      );
      expect(
        pauseCountdownTickerNeeded(pauseScheduled: true, foreground: false),
        isFalse,
      );
      expect(
        pauseCountdownTickerNeeded(pauseScheduled: false, foreground: true),
        isFalse,
      );
    });

    test('shell wiring (source lock)', () {
      final shell = read('lib/ui/ember/ember_shell.dart');
      // Lifecycle + engine-notify edges re-sync the gates.
      expect(shell, contains('_syncPauseTicker();'));
      expect(shell, contains('budgetTimerPeriod('));
      expect(shell, contains('batteryCheckpointTimerNeeded('));
      expect(shell, contains('pauseCountdownTickerNeeded('));
      // The only periodic timers left are the three gated
      // helpers (budget, battery checkpoint, pause ticker).
      expect('Timer.periodic'.allMatches(shell).length, 3);
    });
  });

  group('D2 Bridge screen-on republish at sibling cadence', () {
    test('30 s screen-on, 60 s screen-off, 120 s stale bound', () {
      final kt = read('$_kt/BridgeVpnService.kt');
      expect(kt, contains('REPUBLISH_MS = 30_000L'));
      expect(kt, contains('REPUBLISH_SCREEN_OFF_MS = 60_000L'));
      expect(kt, contains('STALE_SNAPSHOT_MS = 120_000L'));
      expect(kt, isNot(contains('REPUBLISH_MS = 10_000L')));
      for (final sibling in [
        'LanternVpnService.kt',
        'PsiphonVpnService.kt',
        'UrVpnService.kt',
      ]) {
        expect(
          read('$_kt/$sibling'),
          contains('REPUBLISH_MS = 30_000L'),
          reason: sibling,
        );
      }
    });
  });
}
