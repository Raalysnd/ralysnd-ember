/// Build 2228 — Lantern delta + battery lane.
///
/// Owner orders 2026-12-20: Lantern «یکم مشکل خورده»
/// (symptom unknown), battery V2Ray ~23.6%/h and Lantern
/// ~24.7%/h whole-device (screen/radio included, not a
/// controlled A/B), battery-page text clipped at the
/// right edge at his font scale.
///
/// Lantern 2211 -> 2227 delta verdict (full study in
/// build2228-lantern-battery.md): no genuine connect /
/// stay-connected regression found — the Lantern core,
/// Kotlin service and Dart controller/platform were
/// untouched; the one behavioural change on a Lantern
/// path is MainActivity cancelling a parked consent
/// start when a stop lands (2212/2213), which is the
/// intended arbitration shape. These tests lock that
/// shape and the connect path so a later build cannot
/// silently change them.
///
/// Battery change: settled (connected + proven) V2Ray /
/// Lantern foreground sessions whose counters stay flat
/// for 3 ticks stretch poll EXECUTIONS 2 s -> 5 s
/// (~1,800 -> ~720 sample reads/hour foreground-idle).
/// Connecting, unproven, switching, Lab, traffic-moving
/// and backgrounded sessions keep their exact previous
/// cadences. Tradeoff, stated: an idle foreground drop
/// is noticed up to ~3 s later; tick-counted supervision
/// stretches in wall time only while nothing moves.
/// No whole-device %/h claim is made or locked here.
library;

import 'dart:io';

import 'package:firefox_vpn/core/poll_policy.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/battery_report.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

void main() {
  group('build 2228 battery — settled-session poll policy', () {
    test('background heartbeat 30 s, deep-settled 60 s (2247)', () {
      // Build 2247 (battery): settled + deep idle stretches
      // the background heartbeat to 60 s; every other cell
      // keeps 30 s exactly.
      for (final settled in [true, false]) {
        for (final idle in [0, 3, 100]) {
          expect(
            settledSessionPollPeriod(
              foreground: false,
              settled: settled,
              idleTicks: idle,
            ),
            Duration(
              seconds: settled && idle >= settledIdleTicksToStretchDeep
                  ? 60
                  : 30,
            ),
          );
        }
      }
    });

    test('not settled foreground stays at the live 2 s', () {
      for (final idle in [0, 3, 100]) {
        expect(
          settledSessionPollPeriod(
            foreground: true,
            settled: false,
            idleTicks: idle,
          ),
          const Duration(seconds: 2),
        );
      }
    });

    test('settled with traffic / briefly flat stays 2 s', () {
      for (var idle = 0; idle < settledIdleTicksToStretch; idle++) {
        expect(
          settledSessionPollPeriod(
            foreground: true,
            settled: true,
            idleTicks: idle,
          ),
          const Duration(seconds: 2),
        );
      }
    });

    test('settled idle stretches to 5 s at the threshold', () {
      expect(settledIdleTicksToStretch, 3);
      // 2230: idle >= 15 is the deep 10 s tier (build2230_test).
      for (final idle in [3, 4, 14]) {
        expect(
          settledSessionPollPeriod(
            foreground: true,
            settled: true,
            idleTicks: idle,
          ),
          const Duration(seconds: 5),
        );
      }
    });

    test('base cadences other engines ride are untouched', () {
      // WARP/Psiphon/OpenVPN/UR/Qeli/Mozilla keep theirs:
      // this build stretches V2Ray + Lantern executions
      // only, via the new policy above.
      expect(enginePollPeriod(foreground: true), const Duration(seconds: 2));
      expect(enginePollPeriod(foreground: false), const Duration(seconds: 30));
      expect(
        corePollPeriod(foreground: true, active: true),
        const Duration(seconds: 2),
      );
      expect(
        xrayStatsQueryPeriod(foreground: true),
        const Duration(seconds: 120),
      );
      expect(
        xrayStatsQueryPeriod(foreground: false),
        const Duration(seconds: 600),
      );
      expect(xrayReproofPeriod(foreground: true), const Duration(minutes: 10));
      expect(xrayReproofPeriod(foreground: false), const Duration(minutes: 30));
    });
  });

  group('build 2228 battery — wiring locks', () {
    test('Lantern gate requires connected AND proven, not busy', () {
      final lantern = src('lib/lantern/lantern_controller.dart');
      expect(lantern, contains('settledSessionPollPeriod('));
      expect(lantern, contains('_state.connected &&'));
      expect(lantern, contains('_state.proven &&'));
      expect(lantern, contains('!_busy &&'));
      expect(lantern, contains('!_state.killSwitchHeld'));
      // Connect/proof loops refresh directly, never gated.
      expect(lantern, contains('await refresh();'));
      // Idle accounting resets on any counter movement.
      expect(lantern, contains('_state.upBytes == before.upBytes'));
    });

    test('Xray gate excludes connect/switch/Lab, bridge untouched', () {
      final xray = src('lib/xray/xray_controller.dart');
      expect(xray, contains('settledSessionPollPeriod('));
      expect(xray, contains('state.running &&'));
      expect(xray, contains('!connecting &&'));
      expect(xray, contains('!_switchBusy &&'));
      expect(xray, contains('!_dpiLabRunning &&'));
      expect(xray, contains('!_labRealCheckActive'));
      // Bridge (WARP-carrier) supervision poll keeps the
      // plain engine cadence — not stretched.
      expect(
        xray,
        contains(
          '_bridgePoll ??= Timer.periodic(\n'
          '      enginePollPeriod(foreground: _foreground),',
        ),
      );
      // Helper-owned background 10 s shape stands.
      expect(xray, contains('const Duration(seconds: 10)'));
    });

    test('Lantern connect path shape locked (2211 behaviour)', () {
      final lantern = src('lib/lantern/lantern_controller.dart');
      expect(
        lantern,
        contains('const lanternConnectBudget = Duration(seconds: 240);'),
      );
      expect(lantern, contains('await LanternPlatform.setOn('));
      expect(lantern, contains('stopOtherEngine'));
      expect(lantern, contains('await LanternPlatform.stop();'));
      final platform = src('lib/lantern/lantern_platform.dart');
      expect(platform, contains("'lanternSetOn'"));
      expect(platform, contains("'lanternStop'"));
      expect(platform, contains("'lanternState'"));
    });

    test('parked-consent cancel: stop paths only, exactly two', () {
      // 2212/2213: cancelParkedLantern is defined once
      // and called from lanternSetOn(off) + lanternStop
      // only — never from the start branch. If a later
      // build adds a call on a start/arbitration path
      // this count moves and the change must be argued.
      final main = src(
        'android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt',
      );
      expect('cancelParkedLantern'.allMatches(main).length, 3);
      expect(main, contains('private fun cancelParkedLantern()'));
    });
  });

  group('build 2228 battery page — no clip at large font scale', () {
    for (final locale in [const Locale('en'), const Locale('fa')]) {
      testWidgets('explanatory text inside padded width, $locale', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2),
                // A side inset (cutout / floating panel
                // area) the page must honour, not paint
                // text under.
                viewPadding: EdgeInsets.only(right: 24, bottom: 20),
                padding: EdgeInsets.only(top: 24),
              ),
              child: BatteryReportPage(),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final texts = find.byType(Text);
        expect(texts, findsWidgets);
        for (var i = 0; i < texts.evaluate().length; i++) {
          final rect = tester.getRect(texts.at(i));
          // The app-bar title lives in the toolbar (RTL
          // puts it at the physical right); the clip
          // under test is the body list below it.
          if (rect.top < 80) continue;
          expect(
            rect.right,
            lessThanOrEqualTo(320 - 40 - 24 + 0.5),
            reason: 'text $i (${texts.at(i)}) clips the right inset',
          );
          expect(rect.left, greaterThanOrEqualTo(16 - 0.5));
        }
      });
    }

    test('page honours all four device insets + softWrap', () {
      final page = src('lib/ui/ember/battery_report.dart');
      expect(page, contains('viewPadding.left'));
      expect(page, contains('viewPadding.right'));
      expect(page, contains('viewPadding.bottom'));
      expect('softWrap: true'.allMatches(page).length, greaterThanOrEqualTo(6));
    });
  });
}
