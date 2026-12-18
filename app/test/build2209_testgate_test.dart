/// Build 2209 test-gate fix — regression lock.
///
/// The CI test jobs (android.yml's new gate, build.yml's
/// long-standing one) ran a bare `flutter test`, which
/// includes test/batch5_regionhop_test.dart: QUARANTINED
/// since build 2183 because the harness stalls after the
/// test body and the runner never observes completion
/// (see that file's header). A bare run therefore hangs
/// the job (observed: 2h36) instead of gating anything.
/// Every local suite round since 2183 excluded exactly
/// that one file and ran it alone under an external
/// timeout; the workflows now do the same, explicitly,
/// and carry a job timeout so any future hang fails the
/// gate instead of eating the runner.
///
/// This lock pins: the exclusion names exactly the
/// quarantined file, the glob still covers every other
/// *_test.dart (nothing else silently dropped), the
/// per-test timeout stays, and both jobs are time-boxed.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _wf(String name) =>
    File('../.github/workflows/$name').readAsStringSync();

void main() {
  for (final name in ['android.yml', 'build.yml']) {
    group('$name test gate', () {
      test('excludes exactly the quarantined batch5_regionhop', () {
        final yml = _wf(name);
        expect(
          yml,
          contains(
            "flutter test --timeout 90s --reporter expanded "
            r"$(ls test/*_test.dart | grep -vx "
            "'test/batch5_regionhop_test.dart')",
          ),
        );
        // No second, quieter exclusion rides along.
        expect('grep -vx'.allMatches(yml).length, 1);
        expect(yml, isNot(contains('--exclude-tags')));
        expect(yml, isNot(contains('--plain-name')));
      });

      test('the test job is time-boxed', () {
        final yml = _wf(name);
        final testJob = yml.substring(yml.indexOf('\n  test:'));
        final first = RegExp(
          r'timeout-minutes: (\d+)',
        ).firstMatch(testJob);
        expect(first?.group(1), '60');
      });
    });
  }

  test('the quarantine itself is still documented in the file', () {
    final src = File('test/batch5_regionhop_test.dart').readAsStringSync();
    expect(src, contains('QUARANTINED'));
  });
}
