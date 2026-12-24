/// Build 2236 — battery + UI smoothness (owner order
/// 2026-12-24 «نرم افزاری مشکل باتری رابط کاربری روون تر»).
///
/// Audit verdict: timers/polling were no longer the main
/// battery suspect — the V2Ray data path is (Concord shares
/// TUN/tunlink/UI and polls faster in background, yet uses
/// ~2-3%/h vs V2Ray ~11.8%/h whole-phone, uncontrolled).
/// This build therefore ships only safe, reversible items:
/// longer stats/screen-off cadences, a default-OFF
/// routeOnly-sniff A/B toggle (OFF = v2rayNG shape), and
/// rebuild-scope UI fixes with no visual change. No %/h or
/// frame-time claim is locked here; both are device-only.
library;

import 'dart:io';

import 'package:firefox_vpn/core/poll_policy.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();
const kotlin = 'android/app/src/main/kotlin/com/ralysnd/ember';

void main() {
  group('build 2236 battery', () {
    test('stats query cadence 120 s / 600 s, lossless counters', () {
      expect(
        xrayStatsQueryPeriod(foreground: true),
        const Duration(seconds: 120),
      );
      expect(
        xrayStatsQueryPeriod(foreground: false),
        const Duration(seconds: 600),
      );
    });

    test('sniffRouteOnly defaults OFF and round-trips', () {
      final s = XraySettings();
      expect(s.sniffRouteOnly, isFalse);
      s.sniffRouteOnly = true;
      final back = XraySettings.fromJson(s.toJson());
      expect(back.sniffRouteOnly, isTrue);
    });

    test('builder emits routeOnly only when toggled, never fakeDns', () {
      final b = src('lib/xray/config_builder.dart');
      expect(
        "'routeOnly': s.sniffRouteOnly && !s.fakeDns,".allMatches(b).length,
        2,
      );
      expect(b.contains("'routeOnly': false,"), isFalse);
    });

    test('native screen-off cadences stretched, screen-on intact', () {
      expect(
        src('$kotlin/LanternVpnService.kt')
            .contains('STATUS_POLL_SCREEN_OFF_MS = 60_000L'),
        isTrue,
      );
      expect(
        src('$kotlin/UrVpnService.kt')
            .contains('STATUS_POLL_SCREEN_OFF_MS = 60_000L'),
        isTrue,
      );
      expect(
        src('$kotlin/XrayVpnService.kt')
            .contains('Thread.sleep(if (screenOn) 5000 else 120_000)'),
        isTrue,
      );
      expect(
        src('$kotlin/ZurvanVpnService.kt')
            .contains('Thread.sleep(if (screenOn) 2_000 else 10_000)'),
        isTrue,
      );
      final qeli = src('$kotlin/QeliVpnService.kt');
      expect(qeli.contains('if (screenOn) 250 else 1_000'), isTrue);
      expect(qeli.contains('2_000 else 10_000'), isTrue);
    });
  });

  group('build 2236 UI smoothness (no visual change)', () {
    test('backdrop has its own repaint layer', () {
      final t = src('lib/ui/ember/ember_theme.dart');
      expect(
        t.contains('RepaintBoundary(\n        child: MapBackdropVisual'),
        isTrue,
      );
    });

    test('map badge cache survives painter recreation', () {
      expect(
        src('lib/ui/ember/world_map.dart')
            .contains('static final Map<String, TextPainter> _badgeCache'),
        isTrue,
      );
    });

    test('servers lists: keys, no keep-alives, debounced search', () {
      final s = src('lib/ui/ember/ember_servers.dart');
      expect(s.contains("ValueKey('loc-"), isTrue);
      expect(s.contains("ValueKey('srv-item-"), isTrue);
      expect('addAutomaticKeepAlives: false,'.allMatches(s).length, 2);
      expect('onChanged: _onSearch,'.allMatches(s).length, 2);
      expect(s.contains('Duration(milliseconds: 120)'), isTrue);
    });
  });
}
