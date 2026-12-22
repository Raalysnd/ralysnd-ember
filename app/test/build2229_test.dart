/// Build 2229 — Lantern connect regression fix.
///
/// Owner verdict 2026-12-22: Lantern does not connect at
/// all on 2228 (slow on 2227). Root cause: 2228's Dart
/// sustained-error cut stopped the connect after 12 s of
/// published error while unconnected. The published
/// error can be stale/transient — a failed server-list
/// fetch (ACTION_INFO) or live switch (ACTION_SWITCH)
/// sets serviceError while the session runs, and the
/// native ACTION_START reapply path never cleared it —
/// so a slow core redial under filtering was torn down
/// instead of landing inside the old 240 s budget.
///
/// Fix locked here: (1) no sustained-error stop in the
/// connect loop, full budget restored; (2) the immediate
/// throw is stage-gated — only native fail() (stage
/// 'error', running false) fails fast, a stale
/// info/switch error cannot; (3) native clears
/// serviceError at ACTION_START receipt (fresh + reapply
/// paths) and on reapply success.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';

String _src(String rel) => File(rel).readAsStringSync();

void main() {
  group('build 2229 Lantern connect regression fix', () {
    test('no sustained-error stop; full 240 s budget restored', () {
      expect(lanternConnectBudget, const Duration(seconds: 240));
      final src = _src('lib/lantern/lantern_controller.dart');
      expect(src, isNot(contains('lanternSustainedErrorGiveUp')));
      expect(src, isNot(contains('errorSince')));
      // The budget give-up is the loop's only timed exit.
      expect(
        src,
        contains(
          'DateTime.now().difference(started) >= lanternConnectBudget',
        ),
      );
    });

    test('immediate throw is stage-gated to a truly dead session', () {
      final src = _src('lib/lantern/lantern_controller.dart');
      expect(src, contains("_state.stage == 'error'"));
      // The ungated pre-2229 shape must not come back: a
      // stale error alone (stage idle/starting/up) never
      // throws out of the connect loop.
      expect(
        src,
        isNot(contains('if (_state.error != null && !_state.running) {')),
      );
    });

    test('native fail() is the stage-error path Dart gates on', () {
      final kt = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'LanternVpnService.kt',
      );
      final failAt = kt.indexOf('private fun fail()');
      expect(failAt, greaterThanOrEqualTo(0));
      final failBody = kt.substring(failAt, failAt + 400);
      expect(failBody, contains('LanternStateStore.running = false'));
      expect(failBody, contains('LanternStateStore.stage = "error"'));
      // Info/switch failures publish an error but never
      // set stage 'error' — exactly one assignment exists.
      expect('stage = "error"'.allMatches(kt).length, 1);
    });

    test('native clears serviceError at ACTION_START receipt', () {
      final kt = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'LanternVpnService.kt',
      );
      final startAt = kt.indexOf('ACTION_START -> {');
      expect(startAt, greaterThanOrEqualTo(0));
      final clearAt = kt.indexOf(
        'LanternStateStore.serviceError = null',
        startAt,
      );
      // Cleared before the fresh/reapply split, so both
      // paths inherit the clean state.
      final splitAt = kt.indexOf(
        'if (LanternStateStore.running) {',
        startAt,
      );
      expect(clearAt, greaterThan(startAt));
      expect(clearAt, lessThan(splitAt));
    });

    test('native clears serviceError on reapply success', () {
      final kt = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'LanternVpnService.kt',
      );
      final reapplyAt = kt.indexOf('"LanternVpnService.reapply"');
      expect(reapplyAt, greaterThanOrEqualTo(0));
      // The clear sits inside the reapply try, before its
      // catch appends the failure.
      final clearAt = kt.lastIndexOf(
        'LanternStateStore.serviceError = null',
        reapplyAt,
      );
      final tryAt = kt.lastIndexOf('try {', reapplyAt);
      expect(clearAt, greaterThan(tryAt));
      expect(clearAt, lessThan(reapplyAt));
    });

    test('version pin 2229', () {
      expect(_src('pubspec.yaml'), contains('version: 2.2.0+2229'));
    });
  });
}
