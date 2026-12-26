// Build 2243 (owner-approved 2026-12-24): the WG
// live-test hole 2242 left open. 2242 closed only the
// Concord-on path; with Concord off (or a WG profile
// Concord does not serve) _testConfigFor built a
// throwaway core for the LIVE WireGuard profile — its
// handshake steals the peer's roaming endpoint and
// kills the live tunnel (2238 mechanism). Endurance
// ranked (!servedViaSidecar) did the same with Concord
// off. Fix: wg-live guard before any test path,
// indeterminate verdict, endurance exclusion.
// Non-live WG ping stays allowed.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/xray_controller.dart';

bool _refused({
  bool wg = true,
  bool up = true,
  String id = 'live',
  String connected = 'live',
}) => wgLiveTestRefused(
  protocolIsWireguard: wg,
  sessionUp: up,
  profileId: id,
  connectedProfileId: connected,
);

void main() {
  test('2243: guard truth table (live/non-live x session)', () {
    // Live WG profile, session up: refuse — regardless
    // of Concord (the guard takes no Concord input; it
    // sits before every path in _testConfigFor).
    expect(_refused(), isTrue);
    // Non-live WG profile while another session is up:
    // allowed (only the live peer is dangerous).
    expect(_refused(id: 'other'), isFalse);
    // Same profile, no session up: allowed.
    expect(_refused(up: false), isFalse);
    // Non-WG live profile: allowed (no roaming steal).
    expect(_refused(wg: false), isFalse);
    // No connected id recorded: never refuse on ''.
    expect(_refused(id: '', connected: ''), isFalse);
    expect(_refused(connected: ''), isFalse);
  });

  test('2243: Concord on/off both refuse live WG', () {
    // Concord on: 2242 already kept WG off the
    // throwaway core (concordOnlyCoreTest false) and
    // the sidecar path refused busy; the wg-live guard
    // now refuses first, same safe outcome.
    expect(
      concordOnlyCoreTest(
        concordServedProfile: true,
        supportedByCore: true,
        servedBySidecar: false,
        shadowTlsServedProfile: false,
        protocolIsWireguard: true,
      ),
      isFalse,
    );
    expect(_refused(), isTrue);
    // Concord off: concordOnlyCoreTest is false and
    // servedViaSidecar is false, so pre-2243 the test
    // fell straight into buildTestConfig — the hole.
    // The guard is Concord-independent and refuses.
    expect(
      concordOnlyCoreTest(
        concordServedProfile: false,
        supportedByCore: true,
        servedBySidecar: false,
        shadowTlsServedProfile: false,
        protocolIsWireguard: true,
      ),
      isFalse,
    );
    expect(_refused(), isTrue);
    // Non-live WG, Concord off: still testable.
    expect(_refused(id: 'other'), isFalse);
  });

  test('2243: ping/sandbox/endurance never temp-core live WG', () {
    final src = File('lib/xray/xray_controller.dart').readAsStringSync();
    // Guard is the first statement of _testConfigFor,
    // before sudoku/ssh/trusttunnel gates and before
    // any buildTestConfig return.
    final start = src.indexOf('Future<(String, bool)> _testConfigFor');
    expect(start, greaterThanOrEqualTo(0));
    final body = src.substring(start, start + 1600);
    expect(body, contains("throw StateError('wg-live')"));
    expect(
      body.indexOf('wgLiveTestRefused('),
      lessThan(body.indexOf("StateError('sudoku-off')")),
    );
    // Every temp-core consumer funnels through
    // _testConfigFor: delay (single/sub/bulk), sandbox,
    // service, speed, DNS.
    expect('_testConfigFor(p)'.allMatches(src).length, greaterThanOrEqualTo(5));
    // Indeterminate, not failed, no quarantine evidence:
    // _testDelayOnce stamps the stage with
    // delayFailed=false and the outcome recorder skips.
    expect(
      src,
      contains("e.message == 'sidecar-busy' || e.message == 'wg-live'"),
    );
    expect(src, contains("p.delayStage == 'wg-live'"));
    // Endurance ranked excludes the live WG profile.
    final rankedAt = src.indexOf('Stage 4 — endurance');
    final ranked = src.substring(rankedAt, rankedAt + 2200);
    expect(ranked, contains('!wgLiveTestRefused('));
    // Sandbox refusal never stamps failure.
    final sandboxAt = src.indexOf('Future<SandboxTestResult> sandboxTest');
    final sandbox = src.substring(sandboxAt, sandboxAt + 2600);
    expect(sandbox, contains("e.message == 'wg-live'"));
    expect(sandbox, contains('live session'));
  });

  test('2243: row reads live, not a fake number', () {
    final row = File('lib/ui/ember/profile_row.dart').readAsStringSync();
    expect(row, contains("profile.delayStage == 'wg-live'"));
    expect(row, contains('emberProfileRowActive'));
  });

  test('2243: version pin', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: 2.2.0+2249'),
    );
    expect(
      File('lib/app_info.dart').readAsStringSync(),
      contains("defaultValue: '2249'"),
    );
  });
}
