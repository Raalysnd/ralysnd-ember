// Build 2205 lane A (engines/lifecycle) regression locks
// for scan-android-2026-12-17 findings 1-16, 31-42, 79,
// 80. Pure-function tests where the logic is extractable;
// source locks for the native generation/lane contracts
// (the established style for Kotlin in this suite).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/aether/aether_platform.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';

String _read(String rel) => File(rel).readAsStringSync();
const _kt = 'android/app/src/main/kotlin/com/ralysnd/ember';

void main() {
  group('finding 10: Lantern verdicts are tag-scoped', () {
    test('ok only for the same tag', () {
      expect(lanternVerdictOkFor('ok|priv|123', 'priv'), isTrue);
      expect(lanternVerdictOkFor('ok|other|123', 'priv'), isFalse);
      expect(lanternVerdictOkFor('ok|priv', 'priv'), isTrue);
      expect(lanternVerdictOkFor('', 'priv'), isFalse);
    });
    test('error only for the same tag, words preserved', () {
      expect(
        lanternVerdictErrorFor('error|priv|bad | key', 'priv'),
        'bad | key',
      );
      expect(lanternVerdictErrorFor('error|other|bad', 'priv'), isNull);
    });
  });

  group('finding 31: MASQUE Dart backstop outlasts native', () {
    test('covers ladder + one proof allowance + slack', () {
      for (final scan in ['fast', 'balanced', 'deep', '']) {
        final nativeTotalMs =
            masqueLadderRungCount *
            (masqueScanDeadlineMs(scan) +
                masqueRungHeadroomMs +
                masqueProofAllowanceMs);
        expect(
          masqueAutoConnectTimeout(scan).inMilliseconds,
          greaterThan(nativeTotalMs + masqueProofAllowanceMs),
        );
      }
    });
  });

  group('finding 1: engine lanes', () {
    test('long/control executors exist and are shut down', () {
      final k = _read('$_kt/MainActivity.kt');
      expect(k, contains('longWorker'));
      expect(k, contains('controlPool'));
      expect(k, contains('longWorker.shutdown()'));
      expect(k, contains('controlPool.shutdown()'));
      // 2205r2 (1/N4/N5): per-slot ladder workers, a start
      // pool, a proof pool; control carries stop/state
      // only, so proofs never queue a disconnect.
      expect(k, contains('slotWorkers'));
      expect(k, contains('startPool'));
      expect(k, contains('proofPool'));
      expect(k, contains('proofPool.shutdown()'));
      expect(k, contains('startPool.shutdown()'));
      expect(k, contains('slot.connectMasque(this, options, gen)'));
      expect(k, contains('inProof(result) { slot.dataProbe() }'));
      expect(k, isNot(contains('inLong(result)')));
    });
    test('aether stop aborts the ladder and bumps generation', () {
      final k = _read('$_kt/AetherCore.kt');
      expect(k, contains('fun claimConnect()'));
      expect(k, contains('ladderAbort = true'));
    });
  });

  group('finding 2/3: queued starts cannot resurrect/kill', () {
    test('xray stop bumps startGen, starts capture it', () {
      final k = _read('$_kt/XrayVpnService.kt');
      expect(k, contains('startGen.incrementAndGet()'));
      expect(k, contains('xray:start-stale-after-stop'));
    });
    test('concord second start refused without gen bump', () {
      final k = _read('$_kt/ConcordCore.kt');
      expect(k, contains('claimedPending'));
      expect(k, contains('is already starting'));
      expect(k, contains('listener-still-open'));
      expect(k, contains('listenerIdentityUp()'));
    });
    test('subprocess stale claim refused, identity probed', () {
      final k = _read('$_kt/SubprocessCore.kt');
      expect(k, contains('fun claimStart()'));
      expect(k, contains('probeIdentity()'));
      expect(k, contains('processIsOurs(p)'));
    });
  });

  group('finding 32/33: MASQUE SNI', () {
    test('filtered name not a candidate; manual sole-walked', () {
      final k = _read('$_kt/AetherCore.kt');
      final candidates = k.substring(
        k.indexOf('val CANDIDATES'),
        k.indexOf('data class Probe'),
      );
      expect(candidates, isNot(contains('"www.cloudflare.com"')));
      expect(k, contains('return listOf(probe(extra.lowercase()))'));
      expect(k, contains('is not a usable'));
    });
  });

  group('finding 11: Lantern tag moves only after connect', () {
    test('switch connects before assigning sessionTag', () {
      final k = _read('$_kt/LanternVpnService.kt');
      final connectAt = k.indexOf('bridge.connect(newTag)');
      expect(connectAt, greaterThan(0));
      expect(
        k.indexOf('sessionTag = newTag', connectAt),
        greaterThan(connectAt),
      );
      // 2205r2 (N18): the verdict tag is URL-encoded so a
      // '|' inside a private tag cannot break parsing.
      expect(k, contains('verdictTag(tag)'));
    });
  });

  group('finding 35: birth sweep of plaintext configs', () {
    test('sweep runs at birth and covers olcrtc', () {
      final k = _read('$_kt/EmberApplication.kt');
      // 2205r2 (35): config deletion is gated on the reap
      // verdict per owner.
      expect(k, contains('sweepStaleSidecarConfigs(this, reapOk)'));
      expect(k, contains('dnscrypt/dnscrypt-proxy.toml'));
      expect(k, contains('olcrtc/config.yaml'));
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains("'olcrtc/config.yaml'"));
    });
  });

  group('Dart lifecycle locks', () {
    test('xray stop is confirmed, teardown steps isolated', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('Future<bool> _stopTunnel({bool sessionWasRunning = false})'));
      expect(c, contains('Stop unconfirmed after 25 s'));
      expect(c, contains('_teardownStep('));
      // Deferred success learning (12), captured underlay
      // cleanup (13), parallel sidecar stops (34).
      expect(c, contains('_flushPendingLearning'));
      expect(c, contains('underlayToReap'));
      expect(c, contains('Future.wait(['));
    });
    test('mozilla setOn succeeds only on target phase', () {
      final c = _read('lib/core/core_controller.dart');
      expect(c, contains('phase == Phase.running'));
      expect(c, contains('phase == Phase.error'));
      expect(c, isNot(contains('(next.state.phase == Phase.off) != on')));
    });
    test('psiphon stops on failure and proves via SOCKS', () {
      final c = _read('lib/psiphon/psiphon_controller.dart');
      expect(c, contains('startIssued'));
      expect(c, contains('proofCheck'));
      expect(c, contains('Psiphon did not stop'));
    });
    test('platform stops/proofs are bounded (79/38/41)', () {
      final x = _read('lib/xray/xray_platform.dart');
      expect(x, contains(".timeout(const Duration(seconds: 15))"));
      final a = _read('lib/aether/aether_platform.dart');
      expect(a, contains('aetherStop'));
      expect(a, contains('scan 41'));
    });
  });
}
