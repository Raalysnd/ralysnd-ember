/// Build 2231 — Lantern session-death honesty (owner
/// screenshot 2026-12-22 07:49: 27 servers listed,
/// Lantern not connected, no VPN key, and the failure
/// card "The Lantern engine failed to start" carrying
/// "Lantern connected, but no traffic has moved yet —
/// the session is unproven").
///
/// Diagnosis from source: the unproven notice is stamped
/// by Dart's proof wait while the session is connected
/// and left up; the failure card renders only when
/// `!state.running`. So the session ended after the
/// notice — and every ending was indistinguishable:
/// onSessionDied (core stopped reporting connected for
/// 2 missed polls) tore the tunnel down silently, with
/// no breadcrumb and no published error, exactly like a
/// user disconnect or arbitration. The stale notice
/// then surfaced as a start failure.
///
/// The 2211→2230 Lantern delta is otherwise clean: core,
/// plugin dex, bridge dex and LanternEngine.java are
/// byte-identical to the proven set; Dart/native deltas
/// are the stale-error guards, seq fields and the
/// proven-only poll stretch. Nothing there explains zero
/// traffic, so 2231 ships only the proven defects:
/// death breadcrumbs + published reason, connected/
/// proven/unproven edge breadcrumbs, and the unproven
/// notice separated from the error channel. Feature
/// batch 1 stays paused on its branch.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src(String rel) => File(rel).readAsStringSync();

void main() {
  group('build 2231 Lantern death honesty', () {
    final service = _src(
      'android/app/src/main/kotlin/com/ralysnd/ember/'
      'LanternVpnService.kt',
    );
    final controller = _src('lib/lantern/lantern_controller.dart');
    final pages = _src('lib/ui/ember/lantern_pages.dart');

    test('session death breadcrumbs and publishes its reason', () {
      expect(service, contains('lantern:session-died'));
      expect(service, contains('The Lantern session ended:'));
      // Both paths publish: kill-switch hold and teardown.
      expect(
        'The Lantern session ended:'.allMatches(service).length,
        greaterThanOrEqualTo(2),
      );
    });

    test('connected/proven/unproven edges breadcrumb', () {
      expect(service, contains('lantern:connected (core report)'));
      expect(service, contains('lantern:proven'));
      expect(service, contains('lantern:unproven'));
    });

    test('proof thresholds unchanged, unproven stays up', () {
      expect(service, contains('movedDown >= 131_072L'));
      expect(service, contains('movedUp >= 8_192L'));
      expect(service, contains('missedPolls >= 2'));
    });

    test('unproven notice is not an error', () {
      expect(controller, contains('_unprovenNotice'));
      expect(controller, contains('String? get unprovenNotice'));
      // The notice text no longer rides _lastError.
      final stamp = controller.indexOf('session is unproven');
      expect(stamp, greaterThan(0));
      final before = controller.substring(
        stamp - 300 < 0 ? 0 : stamp - 300,
        stamp,
      );
      expect(before, contains('_unprovenNotice ='));
      expect(before, isNot(contains('_lastError =')));
      // Gated on the session actually being up-unproven.
      expect(
        controller,
        contains('(_state.connected && !_state.proven)'),
      );
    });

    test('page shows the notice apart from the failure card', () {
      expect(pages, contains('lantern.unprovenNotice'));
      final noticeAt = pages.indexOf('lantern.unprovenNotice');
      final cardAt = pages.indexOf('error != null && !state.running');
      expect(noticeAt, greaterThan(0));
      expect(cardAt, greaterThan(noticeAt));
    });

    test('core state resets on core version change', () {
      final bridge = _src(
        'android/lantern-plugin-src/com/ralysnd/ember/'
        'lanternplugin/LanternEngine.java',
      );
      // 2229's v11 core wrote this data dir; 2230's v10
      // core reading it blackholed (tunnel up, list
      // loaded, zero traffic). Stamp outside the data
      // dir, wipe on mismatch, appVersion exact.
      expect(bridge, contains('lantern-core-version'));
      expect(bridge, contains('deleteRecursively(data)'));
      expect(
        bridge,
        contains('!"10.0.5-beta.1".equals(stamped)'),
      );
      expect(bridge, contains('opts.setAppVersion("10.0.5-beta.1")'));
    });

    test('version pin 2232', () {
<<<<<<< HEAD
      expect(_src('pubspec.yaml'), contains('+2235'));
<<<<<<< HEAD
      expect(_src('lib/app_info.dart'), contains("defaultValue: '2235'"));
=======
      expect(_src('lib/app_info.dart'), contains("defaultValue: '2234'"));
=======
      expect(_src('pubspec.yaml'), contains('+2235'));
      expect(_src('lib/app_info.dart'), contains("defaultValue: '2233'"));
>>>>>>> dbe42fd (2233: re-point hop/version source-lock pins (effective hop))
>>>>>>> 53f144f (2234: version pin)
    });
  });
}
