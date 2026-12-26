/// Build 2246 — owner pick 2026-12-25 batch 2: #7
/// exit-vs-server country + hosting badge, #10 silent
/// dead WG/AWG peer, #14 auto-ping second pass, #3
/// poisoned-connection retirement. All DEFAULT OFF.
library;

import 'dart:io';

import 'package:firefox_vpn/xray/features_2246.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

Profile prof(String id) => Profile(
  id: id,
  name: id,
  protocol: Protocol.trojan,
  address: '203.0.113.7',
  port: 443,
  uuidOrPassword: 'secret',
);

void main() {
  test('version pin 2246', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2249'));
    expect(src('lib/app_info.dart'), contains("defaultValue: '2249'"));
  });

  test('all four gates default OFF + round-trip', () {
    final s = XraySettings();
    expect(s.exitServerBadge, isFalse);
    expect(s.quietDeadWgPeer, isFalse);
    expect(s.autoPingSecondPass, isFalse);
    expect(s.poisonedConnectionRetirement, isFalse);
    final back = XraySettings.fromJson(
      (XraySettings()
            ..exitServerBadge = true
            ..quietDeadWgPeer = true
            ..autoPingSecondPass = true
            ..poisonedConnectionRetirement = true)
          .toJson(),
    );
    expect(back.exitServerBadge, isTrue);
    expect(back.quietDeadWgPeer, isTrue);
    expect(back.autoPingSecondPass, isTrue);
    expect(back.poisonedConnectionRetirement, isTrue);
    // A pre-2246 store (keys absent) stays OFF.
    final old = XraySettings.fromJson(const {});
    expect(old.exitServerBadge, isFalse);
    expect(old.quietDeadWgPeer, isFalse);
    expect(old.autoPingSecondPass, isFalse);
    expect(old.poisonedConnectionRetirement, isFalse);
  });

  group('#7 exit vs server + hosting badge', () {
    test('proven exit big, different claimed server splits', () {
      final m = exitServerBadge2246(
        exitCountryCode: 'nl',
        serverClaimCode: 'DE',
        exitOrg: 'Hetzner Online GmbH',
      );
      expect(m.exitCode, 'NL');
      expect(m.exitConfidence, CountryConfidence.proven);
      expect(m.serverCode, 'DE');
      expect(m.hasSplit, isTrue);
      expect(m.hostingBadge, 'Hetzner');
    });

    test('same country: no split; no claim: no split', () {
      expect(
        exitServerBadge2246(
          exitCountryCode: 'DE',
          serverClaimCode: 'DE',
          exitOrg: '',
        ).hasSplit,
        isFalse,
      );
      expect(
        exitServerBadge2246(
          exitCountryCode: 'DE',
          serverClaimCode: null,
          exitOrg: '',
        ).serverCode,
        '',
      );
    });

    test('unmeasured exit: unknown, claim never poses as exit', () {
      final m = exitServerBadge2246(
        exitCountryCode: '',
        serverClaimCode: 'DE',
        exitOrg: 'Cloudflare, Inc.',
      );
      expect(m.exitCode, '');
      expect(m.exitConfidence, CountryConfidence.unknown);
      expect(m.hasSplit, isFalse);
      expect(m.serverCode, '');
    });

    test('hosting badge: known orgs only, unknown shows nothing', () {
      expect(hostingCompanyBadge('Cloudflare, Inc.'), 'Cloudflare');
      expect(hostingCompanyBadge('Amazon.com, Inc.'), 'AWS');
      expect(hostingCompanyBadge('AS16509 Amazon'), 'AWS');
      expect(hostingCompanyBadge('DigitalOcean, LLC'), 'DigitalOcean');
      expect(hostingCompanyBadge('OVH SAS'), 'OVH');
      expect(hostingCompanyBadge(''), isNull);
      expect(hostingCompanyBadge('Some Local ISP'), isNull);
      // Token matching: a needle inside another word is no badge.
      expect(hostingCompanyBadge('Lawson Broadband'), isNull);
    });

    test('home row starts no lookup of its own (no new leak)', () {
      final home = src('lib/ui/ember/ember_home.dart');
      final row = home.substring(home.indexOf('class _ExitServerBadgeRow'));
      expect(row, contains('exitQualityCache.lookup'));
      expect(row, isNot(contains('fetchExitQuality')));
      expect(row, contains('FlagCircle(code: model.exitCode, size: 34)'));
      expect(row, contains('FlagCircle(code: model.serverCode, size: 18)'));
      expect(home, contains('xray.settings.exitServerBadge'));
    });
  });

  group('#10 silent dead WG/AWG peer', () {
    test('quiet only gate-on + silent + alive session', () {
      bool q({
        bool gate = true,
        bool answered = false,
        bool died = false,
        bool running = true,
      }) => quietDeadPeer2246(
        gateOn: gate,
        answered: answered,
        sessionDied: died,
        sessionRunning: running,
      );
      expect(q(), isTrue);
      expect(q(gate: false), isFalse);
      expect(q(answered: true), isFalse);
      expect(q(died: true), isFalse);
      expect(q(running: false), isFalse);
    });

    test('walk adopts quiet; watchers + reconnect stand down', () {
      final c = src('lib/xray/xray_controller.dart');
      expect(c, contains('_adoptQuietDeadPeer(candidate, awg: true)'));
      expect(c, contains('_adoptQuietDeadPeer(candidate, awg: false)'));
      expect(c, contains('wgQuietNotice'));
      expect(c, contains('Unproven'));
      // Watchers/reproof/adaptive/stall stand down while quiet.
      expect(
        '_wgQuietActive || _poisonedBusy) return'.allMatches(c).length,
        greaterThanOrEqualTo(4),
      );
      expect(c, contains('if (_wgQuietActive) return;'));
      // Notice is visible on both surfaces.
      expect(src('lib/ui/ember/ember_home.dart'), contains('wgQuietNotice'));
      expect(
        src('lib/ui/ember/wireguard_pages.dart'),
        contains('wgQuietNotice'),
      );
    });
  });

  group('#14 auto-ping second pass', () {
    test('targets: measured-and-failed only, indeterminate excluded', () {
      final failed = prof('a')
        ..delayMs = -1
        ..delayFailed = true
        ..delayStage = 'core';
      final answered = prof('b')..delayMs = 120;
      final noNet = prof('c')
        ..delayMs = -1
        ..delayFailed = true
        ..delayStage = 'no-network';
      final wgLive = prof('d')
        ..delayMs = -1
        ..delayFailed = true
        ..delayStage = 'wg-live';
      final pending = prof('e')..delayMs = -1;
      final targets = autoPingSecondPassTargets([
        failed,
        answered,
        noNet,
        wgLive,
        pending,
      ]);
      expect(targets.map((p) => p.id), ['a']);
    });

    test('due check never cancels a manual ping', () {
      bool due({
        bool gate = true,
        bool scan = false,
        bool up = false,
        bool connecting = false,
        bool lab = false,
        int targets = 3,
      }) => autoPingSecondPassDue(
        gateOn: gate,
        scanRunning: scan,
        sessionUp: up,
        connecting: connecting,
        labRunning: lab,
        targetCount: targets,
      );
      expect(due(), isTrue);
      expect(due(scan: true), isFalse); // manual ping owns the funnel
      expect(due(gate: false), isFalse);
      expect(due(up: true), isFalse);
      expect(due(connecting: true), isFalse);
      expect(due(lab: true), isFalse);
      expect(due(targets: 0), isFalse);
      expect(autoPingSecondPassDelay, const Duration(seconds: 10));
    });

    test('scheduled from the automatic ping only', () {
      final c = src('lib/xray/xray_controller.dart');
      expect(c, contains('_scheduleAutoPingSecondPass(members, subId)'));
      expect(c, contains('Timer(autoPingSecondPassDelay'));
      // The second pass itself never stops a scan.
      final body = c.substring(
        c.indexOf('void _scheduleAutoPingSecondPass'),
        c.indexOf('Future<void> _poisonedTick'),
      );
      expect(body, isNot(contains('stopTestAll')));
    });
  });

  group('#3 poisoned-connection retirement', () {
    PoisonedVerdict? run({
      required int downPerStepAfter,
      required int upPerStep,
      int healthySteps = 15,
      int collapseSteps = 20,
      int startAgeMs = 0,
    }) {
      final d = PoisonedConnectionDetector();
      const since = 1000000;
      var now = since + startAgeMs;
      var up = 0;
      var down = 0;
      PoisonedVerdict? v;
      for (var i = 0; i < healthySteps + collapseSteps; i++) {
        now += 2000;
        up += upPerStep;
        down += i < healthySteps ? 200 * 1024 : downPerStepAfter;
        v ??= d.feed(sinceMs: since, nowMs: now, upBytes: up, downBytes: down);
      }
      return v;
    }

    test('early collapse to <=20% of baseline fires once', () {
      final v = run(downPerStepAfter: 5 * 1024, upPerStep: 10 * 1024);
      expect(v, isNotNull);
      expect(v!.percentOfBaseline, lessThanOrEqualTo(20));
      expect(v.baselineDownBytes, greaterThanOrEqualTo(512 * 1024));
    });

    test('healthy session never fires', () {
      expect(run(downPerStepAfter: 200 * 1024, upPerStep: 10 * 1024), isNull);
    });

    test('idle tunnel (uplink flat) never fires', () {
      expect(run(downPerStepAfter: 0, upPerStep: 0), isNull);
    });

    test('no measurable baseline: never fires', () {
      final d = PoisonedConnectionDetector();
      const since = 1000000;
      var down = 0;
      PoisonedVerdict? v;
      for (var i = 1; i <= 30; i++) {
        down += i < 15 ? 10 * 1024 : 0;
        v ??= d.feed(
          sinceMs: since,
          nowMs: since + i * 2000,
          upBytes: i * 10 * 1024,
          downBytes: down,
        );
      }
      expect(v, isNull);
    });

    test('late collapse (past the early window) never fires', () {
      expect(
        run(
          downPerStepAfter: 0,
          upPerStep: 10 * 1024,
          startAgeMs: poisonedEarlyWindowMs,
        ),
        isNull,
      );
    });

    test('retirement needs a failing proof probe, rotates fresh', () {
      final c = src('lib/xray/xray_controller.dart');
      final body = c.substring(
        c.indexOf('Future<void> _poisonedTick'),
        c.indexOf('Build 2234 (#6, NymVPN)'),
      );
      expect(body, contains('settings.poisonedConnectionRetirement'));
      expect(body, contains('XrayPlatform.tunnelCheck'));
      expect(body, contains('quiet, not'));
      expect(body, contains('XrayPlatform.rotateConfig'));
      expect(body, contains('_poisonedRetiredSinceMs'));
    });
  });

  test('settings panel wires all four toggles', () {
    final s = src('lib/ui/ember/v2ray_feature_panels.dart');
    expect(s, contains('_Features2246Panel'));
    expect(s, contains('s.exitServerBadge'));
    expect(s, contains('s.quietDeadWgPeer'));
    expect(s, contains('s.autoPingSecondPass'));
    expect(s, contains('s.poisonedConnectionRetirement'));
  });
}
