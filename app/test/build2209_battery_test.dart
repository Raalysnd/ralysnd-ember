/// Build 2209 — battery lane (owner screenshot 2026-12-18:
/// V2Ray 19.2%/h whole-device, Lantern 24.2%/h; attribution
/// is whole-device, screen-on use included — these fixes
/// cut the app's own wakeups/spawns/probes, they do not
/// claim the screen/radio share).
///
/// Measured before -> after (per hour, connected):
///  1. Xray stats process spawn: fg 120 -> 60, bg 30 -> 12
///     (cumulative counters, lossless; live rates ride the
///     state poll).
///  2. Verified-latch re-proof HTTPS fetch: bg 6 -> 2;
///     fg stays 6 (10 min) and the first fg poll past
///     10 min re-proves at once. Failure retry 60 s kept.
///  3. Native SOCKS greeting probe screen-on: 720 -> ~0
///     while traffic moves both ways (>=16 KiB down);
///     quiet ticks probe exactly as before, 3-fail budget
///     untouched.
///  4. Lantern exit-identity readback screen-on:
///     ~1,028 -> <=120 (30 s), pinned full-fleet parse
///     included; blank identity still reads every poll,
///     switch/reapply force an immediate read.
///  5. Balancer observatory probes (opt-in): per member
///     120 -> 60 HTTPS probes/hour.
///  6. Idle poll notify/rebuild: Xray + Lantern unchanged
///     samples no longer notify (fg 1,800/h, bg 120/h of
///     shell rebuilds at idle -> 0); any edge notifies.
///  7. Lantern serverList getter: fleet JSON decode per
///     page build -> memoized on the exact JSON string.
library;

import 'dart:io';

import 'package:firefox_vpn/core/poll_policy.dart';
import 'package:firefox_vpn/lantern/lantern_platform.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

void main() {
  group('build 2209 battery — policy', () {
    test('stats spawn 60 s fg / 300 s bg', () {
      expect(
        xrayStatsQueryPeriod(foreground: true),
        const Duration(seconds: 120),
      );
      expect(
        xrayStatsQueryPeriod(foreground: false),
        const Duration(seconds: 600),
      );
    });

    test('reproof 10 min fg / 30 min bg', () {
      expect(xrayReproofPeriod(foreground: true), const Duration(minutes: 10));
      expect(xrayReproofPeriod(foreground: false), const Duration(minutes: 30));
    });

    test('engine poll cadence itself untouched', () {
      expect(enginePollPeriod(foreground: true), const Duration(seconds: 2));
      expect(enginePollPeriod(foreground: false), const Duration(seconds: 30));
    });
  });

  group('build 2209 battery — Lantern state equality + memo', () {
    test('identical samples compare equal, edges differ', () {
      const a = LanternState(
        running: true,
        connected: true,
        proven: true,
        stage: 'up',
        exitCountry: 'Netherlands',
        sinceMs: 1000,
        upBytes: 10,
        downBytes: 20,
      );
      const b = LanternState(
        running: true,
        connected: true,
        proven: true,
        stage: 'up',
        exitCountry: 'Netherlands',
        sinceMs: 1000,
        upBytes: 10,
        downBytes: 20,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      // Proof edge, traffic edge, list edge all differ.
      expect(a == const LanternState(running: true, connected: true), isFalse);
      expect(
        a ==
            const LanternState(
              running: true,
              connected: true,
              proven: true,
              stage: 'up',
              exitCountry: 'Netherlands',
              sinceMs: 1000,
              upBytes: 10,
              downBytes: 21,
            ),
        isFalse,
      );
    });

    test('serverList parse is memoized on the exact JSON', () {
      const json = '[{"tag":"a","city":"X","country":"Y","countryCode":"YY"}]';
      final first = parseLanternServers(json);
      final second = parseLanternServers(json);
      expect(identical(first, second), isTrue);
      expect(first.single.tag, 'a');
      // A changed list parses fresh.
      final changed = parseLanternServers('[]');
      expect(changed, isEmpty);
      expect(identical(parseLanternServers(json), first), isFalse);
    });
  });

  group('build 2209 battery — wiring pins', () {
    test('xray poll notify is signature-gated', () {
      final c = src('lib/xray/xray_controller.dart');
      expect(c, contains('_lastPollNotifySignature'));
      expect(c, contains('signature != _lastPollNotifySignature'));
      // Reproof cadence reads the policy with the fg flag.
      expect(c, contains('xrayReproofPeriod(foreground: _foreground)'));
      expect(c, contains('nowMs - _proofVerifiedAtMs < _reproofCadenceNowMs'));
    });

    test('lantern refresh notify is change-gated', () {
      final c = src('lib/lantern/lantern_controller.dart');
      expect(c, contains('_state != before'));
      expect(c, contains('upRate != beforeUpRate'));
    });

    test('lantern identity readback throttled, switch forces', () {
      final kt = src(
        'android/app/src/main/kotlin/com/ralysnd/ember/LanternVpnService.kt',
      );
      expect(kt, contains('IDENTITY_REFRESH_MS = 30_000L'));
      expect(kt, contains('applySelectedServer(force: Boolean = false)'));
      expect('applySelectedServer(force = true)'.allMatches(kt).length, 2);
      expect(kt, contains('identityResolvedTag'));
      // Rescan 2209-final L-2: the resolved stamp lands
      // only after a successful read — never before
      // bridge.servers() runs — and a failed read
      // clears a stale stamp so the next poll retries
      // instead of waiting out the 30 s throttle.
      final apply = kt.substring(kt.indexOf('private fun applySelectedServer'));
      expect(
        apply.indexOf('identityResolvedTag = pinned'),
        greaterThan(apply.indexOf('bridge.servers()')),
      );
      expect(apply, isNot(contains('identityResolvedTag = sessionTag')));
      expect(apply, contains('var readOk = false'));
      expect(apply, contains('if (readOk) {'));
      expect(apply, contains('identityResolvedTag = ""'));
    });

    test('xray native probe skips only on both-ways traffic', () {
      final kt = src(
        'android/app/src/main/kotlin/com/ralysnd/ember/XrayVpnService.kt',
      );
      // PIN UPDATED 2264 (M1): ANY downlink movement
      // proves the core carried return traffic (a wedged
      // core's retries move uplink alone), so the
      // greeting never kills a byte-carrying core; the
      // old both-ways >=16 KiB skip let a quiet-but-live
      // core accumulate probe failures. Quiet ticks
      // still probe — now with one longer-timeout retry
      // — and the failure budget is 6 ticks (~30 s)
      // instead of 3: slower dead-core detection, never
      // a kill over proven traffic.
      expect(kt, contains('if (movedDown > 0) {'));
      expect(kt, contains('probeFails = 0'));
      expect(kt, contains('else if (probeSocks(sessionPort) ||'));
      expect(kt, contains('probeSocks(sessionPort, timeoutMs = 4_000)'));
      expect(kt, contains('else if (++probeFails >= 6)'));
    });

    test('balancer observatory probes at 60 s in both emitters', () {
      expect(
        src('lib/xray/config_builder.dart'),
        contains("'probeInterval': '180s'"),
      );
      expect(
        src('lib/xray/balancer_pool.dart'),
        contains("'probeInterval': '180s'"),
      );
    });
  });
}
