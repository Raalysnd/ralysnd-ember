import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';

void main() {
  group('build 2228 Lantern connect (2229 re-point)', () {
    // Build 2229 re-point: the 2228 sustained-error cut
    // (12 s of published error -> stop + throw) tore down
    // slow-but-live redials on a stale info/switch error —
    // owner verdict 2026-12-22: Lantern does not connect
    // at all on 2228. The cut is removed; the connect
    // loop waits out the full budget again, as pre-2228.
    // The 2228 proof wait (20 s -> 8 s) was reverted in
    // 2232 (earliest native proof ~10.5 s > 8 s).
    test('connect budget is the full 240 s, no 12 s cut', () {
      expect(lanternConnectBudget, const Duration(seconds: 240));
      final src =
          File('lib/lantern/lantern_controller.dart').readAsStringSync();
      expect(src, isNot(contains('lanternSustainedErrorGiveUp')));
      expect(src, isNot(contains('errorSince')));
    });

    test('proof wait is 20 s (2232), session surfaces Unproven', () {
      expect(lanternProofWait, const Duration(seconds: 20));
    });

    test('connect loop honours proof wait (source lock)', () {
      final src =
          File('lib/lantern/lantern_controller.dart').readAsStringSync();
      expect(src, contains('DateTime.now().add(lanternProofWait)'));
      // The wait rides the named constant, never a literal.
      expect(src, contains('const lanternProofWait = Duration(seconds: 20);'));
    });
  });
}
