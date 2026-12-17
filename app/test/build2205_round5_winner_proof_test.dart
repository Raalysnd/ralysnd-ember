/// Build 2205 round-5 — winner-learning proof bar.
/// _recordXrayWinnerDelayed learned the per-network winner
/// on up+down > 0 after 10 s; learning now takes the same
/// bar as Lantern/URnetwork (R2-8) and plain WireGuard
/// (R3-3): the controller's data-plane proof, or settle +
/// 128 KiB down + 8 KiB up. Behavioural on the pure helper,
/// plus a source pin on the shell wiring. Device proof NOT
/// claimed.
library;

import 'dart:io';

import 'package:firefox_vpn/ui/ember/ember_shell.dart';
import 'package:firefox_vpn/ui/ember/wireguard_pages.dart';
import 'package:firefox_vpn/xray/xray_platform.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('2205r5 winner proof bar', () {
    XrayState state({
      bool running = true,
      int sinceMs = 1000000,
      int up = 0,
      int down = 0,
      bool verified = false,
    }) => XrayState(
      running: running,
      name: 'xray',
      sinceMs: sinceMs,
      upBytes: up,
      downBytes: down,
      verified: verified,
    );

    const settled = 1000000 + wgProofSettleMs;

    test('one byte / small traffic does not learn', () {
      expect(
        xrayWinnerProofMet(state(down: 1), nowMs: settled),
        isFalse,
      );
      expect(
        xrayWinnerProofMet(state(up: 1200, down: 1200), nowMs: settled),
        isFalse,
      );
    });

    test('both directions at the bar, after settle, learn', () {
      final st = state(up: wgProofUpBytes, down: wgProofDownBytes);
      expect(xrayWinnerProofMet(st, nowMs: settled), isTrue);
      // Before the settle window closes: not yet.
      expect(xrayWinnerProofMet(st, nowMs: settled - 1), isFalse);
    });

    test('one direction alone / just under either bar: no', () {
      expect(
        xrayWinnerProofMet(
          state(down: wgProofDownBytes * 4),
          nowMs: settled,
        ),
        isFalse,
      );
      expect(
        xrayWinnerProofMet(state(up: wgProofUpBytes * 4), nowMs: settled),
        isFalse,
      );
      expect(
        xrayWinnerProofMet(
          state(up: wgProofUpBytes, down: wgProofDownBytes - 1),
          nowMs: settled,
        ),
        isFalse,
      );
      expect(
        xrayWinnerProofMet(
          state(up: wgProofUpBytes - 1, down: wgProofDownBytes),
          nowMs: settled,
        ),
        isFalse,
      );
    });

    test('unknown session start cannot counter-prove', () {
      final st = state(
        sinceMs: 0,
        up: wgProofUpBytes,
        down: wgProofDownBytes,
      );
      expect(xrayWinnerProofMet(st, nowMs: settled), isFalse);
    });

    test('data proof learns at once, counters aside', () {
      // verified is stamped by the controller only for the
      // session it proved (matched by sinceMs).
      expect(
        xrayWinnerProofMet(state(verified: true), nowMs: 1000000),
        isTrue,
      );
    });

    test('a stopped session never learns', () {
      expect(
        xrayWinnerProofMet(
          state(
            running: false,
            up: wgProofUpBytes,
            down: wgProofDownBytes,
            verified: true,
          ),
          nowMs: settled,
        ),
        isFalse,
      );
    });

    test('bar is the shared WG/Lantern/UR bar (pin)', () {
      expect(wgProofDownBytes, 131072);
      expect(wgProofUpBytes, 8192);
      expect(wgProofSettleMs, 5000);
    });

    test('shell learns only through the bar (pin)', () {
      final shell = File(
        'lib/ui/ember/ember_shell.dart',
      ).readAsStringSync();
      final start = shell.indexOf(
        'Future<void> _recordXrayWinnerDelayed()',
      );
      expect(start, greaterThan(0));
      final end = shell.indexOf('\n  }', start);
      expect(end, greaterThan(start));
      final body = shell.substring(start, end);
      expect(body, contains('xrayWinnerProofMet('));
      expect(body, contains('rememberWinnerForNetwork'));
      // The old any-byte rule is gone from the shell.
      expect(shell, isNot(contains('st.upBytes + st.downBytes > 0')));
    });
  });
}
