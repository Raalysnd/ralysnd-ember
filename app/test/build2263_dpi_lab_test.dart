/// Build 2263 — owner device report 2027-01-01: DPI
/// Strategy Lab Run discovery dead-ended with "The run
/// did not start — the Lab may be off, or another Lab run
/// may still be finishing" while the Lab toggle was ON,
/// a VLESS config selected and 30 of 31 strategies ticked.
///
/// Root cause: Concord is default ON and serves ordinary
/// Xray profiles; runDpiLab's 2198 blanket sidecar refusal
/// returned [] before the first probe for exactly those
/// configs. Fix: Concord-only service suppresses Concord
/// for the profile for the run's duration (Xray dial
/// graded, real-check included), another sidecar still
/// refuses by name, a remembered non-Stock win dials Xray
/// where the strategy applies, every refusal names itself
/// in dpiLabLastRefusal for the toast, a stale run flag
/// self-heals, and a connect in flight is waited out
/// briefly instead of refusing on the first busy sample.
/// Defaults unchanged: Lab OFF by default, Concord ON.
library;

import 'dart:io';

import 'package:firefox_vpn/xray/dpi_lab.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

void main() {
  test('version pin 2263 + defaults unchanged', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2263'));
    expect(src('lib/app_info.dart'), contains("defaultValue: '2263'"));
    final s = XraySettings();
    expect(s.dpiLabEnabled, isFalse);
    expect(s.concordEnabled, isTrue);
  });

  test('Concord-only service does not block a Lab run', () {
    // The screenshot state: Concord serves the VLESS
    // config, no other sidecar — the run must start.
    expect(
      dpiLabSidecarBlocksRun(concordOnly: true, otherSidecar: false),
      isFalse,
    );
    expect(
      dpiLabSidecarBlocksRun(concordOnly: false, otherSidecar: false),
      isFalse,
    );
    // Another sidecar dials it: still refused.
    expect(
      dpiLabSidecarBlocksRun(concordOnly: false, otherSidecar: true),
      isTrue,
    );
    expect(
      dpiLabSidecarBlocksRun(concordOnly: true, otherSidecar: true),
      isTrue,
    );
  });

  test('stale run flag self-heals, live run still refuses', () {
    const hour = 60 * 60 * 1000;
    expect(
      dpiLabRunFlagStale(running: true, startedAtMs: 1000, nowMs: 1000 + hour + 1),
      isTrue,
    );
    expect(
      dpiLabRunFlagStale(running: true, startedAtMs: 1000, nowMs: 1000 + hour),
      isFalse,
    );
    expect(
      dpiLabRunFlagStale(running: false, startedAtMs: 1000, nowMs: 1 << 40),
      isFalse,
    );
    expect(
      dpiLabRunFlagStale(running: true, startedAtMs: 0, nowMs: 1 << 40),
      isFalse,
    );
  });

  test('run suppresses Concord run-scoped, refusal named', () {
    final c = src('lib/xray/xray_controller.dart');
    // The blanket refusal is gone; the judged refusal
    // reads the pure helper.
    expect(c, contains('dpiLabSidecarBlocksRun('));
    expect(c, contains('_labConcordSuppressedProfileId = p.id;'));
    expect(
      c,
      contains('if (p.id == _labConcordSuppressedProfileId) return false;'),
    );
    // Cleared in the run finally beside the running flag.
    expect(
      c,
      contains(
        '_dpiLabRunning = false;\n'
        '      _dpiLabRunStartedAtMs = 0;\n'
        "      _labConcordSuppressedProfileId = '';",
      ),
    );
    // Every refusal path names itself for the toast.
    expect('dpiLabLastRefusal ='.allMatches(c).length, greaterThanOrEqualTo(7));
    expect(c, contains('a connection attempt is '));
    expect(c, contains('another Lab run is still '));
    // Connect-in-flight is waited out, not refused at once.
    expect(c, contains('settleDeadline'));
    // Start-phase abort names the failed leg.
    expect(c, contains('Mozilla status read'));
    expect(c, contains('engine snapshots'));
  });

  test('remembered non-Stock win dials Xray, not Concord', () {
    final c = src('lib/xray/xray_controller.dart');
    expect(c, contains('win.candidateId != shapeStock'));
    expect(c, contains('dpiLabWinAppliesTo(win, p)'));
  });

  test('pages show the real refusal, not the guess', () {
    final page = src('lib/ui/ember/dpi_lab_page.dart');
    expect(page, contains('xray.dpiLabLastRefusal.isNotEmpty'));
    final agent = src('lib/ui/ember/features_2247_pages.dart');
    expect(agent, contains('xray.dpiLabLastRefusal'));
    expect(agent, isNot(contains('Concord serves this config')));
  });
}
