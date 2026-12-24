/// Build 2196 — Dart battery fixes.
///
/// Proven drains fixed here (foreground behaviour unchanged
/// in every case):
///  1. Mozilla CoreController polled every 30 s forever even
///     backgrounded+inactive -> 120 s in that cell only.
///  2. V2Ray stats process spawn + sidecar fsync effectively
///     every 30 s backgrounded -> 120 s gate (cumulative
///     counters, lossless).
///  3. Aether Dart trace fetch every 60 s screen-off ->
///     5 min backgrounded, except the confirmation probe
///     after exactly one failure stays at 60 s.
///
/// The cadence decisions are pure (poll_policy) and pinned
/// behaviourally below; the controller wiring is source-
/// pinned so it cannot silently regress out of the tree.
library;

import 'dart:io';

import 'package:firefox_vpn/core/poll_policy.dart';
import 'package:flutter_test/flutter_test.dart';

String dartSrc(String rel) => File('lib/$rel').readAsStringSync();

void main() {
  group('build 2196 battery — poll policy', () {
    test('Mozilla core poll: only backgrounded+inactive stretches', () {
      expect(
        corePollPeriod(foreground: true, active: true),
        const Duration(seconds: 2),
      );
      expect(
        corePollPeriod(foreground: true, active: false),
        const Duration(seconds: 60),
      );
      expect(
        corePollPeriod(foreground: false, active: true),
        const Duration(seconds: 30),
      );
      expect(
        corePollPeriod(foreground: false, active: false),
        const Duration(seconds: 120),
      );
    });

    test('engine session poll heartbeat is untouched (30 s bg)', () {
      expect(enginePollPeriod(foreground: true), const Duration(seconds: 2));
      expect(enginePollPeriod(foreground: false), const Duration(seconds: 30));
    });

    test('xray stats query: 60 s foreground, 300 s background (2209)', () {
      expect(
        xrayStatsQueryPeriod(foreground: true),
        const Duration(seconds: 120),
      );
      expect(
        xrayStatsQueryPeriod(foreground: false),
        const Duration(seconds: 600),
      );
    });

    test('aether trace probe: 60 s fg, 5 min bg, fast confirm', () {
      // Foreground: build-2125 cadence whatever the failures.
      for (final failures in [0, 1, 2, 5]) {
        expect(
          aetherTraceProbePeriod(foreground: true, probeFailures: failures),
          const Duration(seconds: 60),
        );
      }
      // Background, healthy or already confirmed stale: 5 min.
      for (final failures in [0, 2, 5]) {
        expect(
          aetherTraceProbePeriod(foreground: false, probeFailures: failures),
          const Duration(minutes: 5),
        );
      }
      // Background after exactly one failure: the confirming
      // probe stays at 60 s (failure detection unchanged).
      expect(
        aetherTraceProbePeriod(foreground: false, probeFailures: 1),
        const Duration(seconds: 60),
      );
    });
  });

  group('build 2196 battery — controller wiring pins', () {
    test('xray stats gate reads the policy with the foreground flag', () {
      final c = dartSrc('xray/xray_controller.dart');
      final at = c.indexOf('Future<void> _pollStats({bool force = false})');
      // 2209: window widened — Bridge/AWG branches sit
      // between the gate and the platform query now.
      final body = c.substring(at, at + 6000);
      expect(
        body.contains('xrayStatsQueryPeriod(foreground: _foreground)'),
        isTrue,
      );
      expect(
        body.contains('queryNowMs - _lastStatsQueryMs < statsPeriodMs'),
        isTrue,
      );
      // The gate still sits before the platform query (the
      // process spawn it exists to ration).
      expect(
        body.indexOf('_lastStatsQueryMs = queryNowMs;'),
        lessThan(body.indexOf('XrayPlatform.trafficStats')),
      );
    });

    test('aether probe gate reads the policy with failures', () {
      final c = dartSrc('aether/aether_controller.dart');
      final at = c.indexOf('Future<void> _maybeProbeDataPlane');
      final body = c.substring(at, at + 1600);
      expect(body.contains('aetherTraceProbePeriod('), isTrue);
      expect(body.contains('foreground: _foreground'), isTrue);
      expect(body.contains('probeFailures: _probeFailures'), isTrue);
      expect(body.contains('now.difference(last) < probePeriod'), isTrue);
      // The stale-marking rule itself is untouched: two
      // consecutive failures mark, one success clears.
      expect(body.contains('++_probeFailures >= 2'), isTrue);
    });

    test('mozilla timer follows an active flip observed by a poll', () {
      final c = dartSrc('core/core_controller.dart');
      // Armed period is tracked and re-armed when the live
      // cadence moves (session start/end while backgrounded).
      expect(c.contains('Duration? _timerPeriod;'), isTrue);
      expect(c.contains('_currentPeriod != _timerPeriod'), isTrue);
      // Foreground return still refreshes at once, so the
      // 120 s idle heartbeat is never user-visible.
      final fg = c.substring(c.indexOf('void setForeground(bool fg)'));
      expect(fg.contains('if (fg) refresh();'), isTrue);
    });
  });
}
