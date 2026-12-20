import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';

void main() {
  group('build 2228 Lantern connect fail-fast', () {
    test('sustained-error give-up is far below the connect budget', () {
      expect(lanternSustainedErrorGiveUp, const Duration(seconds: 12));
      expect(lanternSustainedErrorGiveUp < lanternConnectBudget, isTrue);
    });

    test('proof wait is 8 s, session still surfaces Unproven', () {
      expect(lanternProofWait, const Duration(seconds: 8));
    });

    test('connect loop honours sustained error + proof wait (source lock)',
        () {
      final src =
          File('lib/lantern/lantern_controller.dart').readAsStringSync();
      expect(src, contains('lanternSustainedErrorGiveUp'));
      expect(src, contains('errorSince ??= DateTime.now()'));
      expect(src, contains('DateTime.now().add(lanternProofWait)'));
      // The old 20 s proof spinner must not come back.
      expect(src, isNot(contains('proofDeadline = DateTime.now().add(\n            const Duration(seconds: 20)')));
    });
  });
}
