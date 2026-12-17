// Build 2208 round 4 lane A regression locks:
// rescan 2208r3 lane A H1 (Bridge totals tail lost on
// disconnect / resume re-adoption / regressing death
// snapshot), H2 (native Bridge counters not reset at
// start), H3 (alternating fail/ready helper read
// journals indefinitely — fixed by lane D's window
// budget in the same round; locked here too).
// Behavioural drives + native pin. Device behaviour
// remains the owner's verdict.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/bridge_platform.dart';
import 'package:firefox_vpn/xray/sidecar_platform.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

Profile _wg(String id) => Profile(
  id: id,
  name: id,
  protocol: Protocol.wireguard,
  address: '203.0.113.7',
  port: 51820,
);

BridgeState _live(int up, int down) => BridgeState(
  available: true,
  running: true,
  ready: true,
  trafficProven: true,
  kind: 'wireguard',
  upBytes: up,
  downBytes: down,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), (
          call,
        ) async {
          switch (call.method) {
            case 'xrayState':
              return <String, dynamic>{'running': false, 'name': ''};
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), null);
  });

  XrayController adoptedNamed() {
    final c = XrayController();
    c.profiles = [_wg('wg1')];
    c.selectedProfileId = 'wg1';
    c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: true);
    addTearDown(c.dispose);
    return c;
  }

  group('H1: Bridge totals tail survives teardown shapes', () {
    test('normal disconnect accrues the unaccrued tail', () async {
      final c = adoptedNamed();
      final wg = c.profiles.first;
      // First poll baselines; second folds counters but
      // its accrual is cadence-gated, leaving the delta
      // unaccrued — the tail teardown must count.
      await c.testBridgePollTick(() async => _live(1000, 2000));
      await Future<void>.delayed(Duration.zero);
      await c.testBridgePollTick(() async => _live(3000, 6000));
      await Future<void>.delayed(Duration.zero);
      expect(wg.totalUpBytes, 0);
      expect(wg.totalDownBytes, 0);
      final stopped = await c.disconnect();
      expect(stopped, isTrue);
      expect(c.bridgeSessionActive, isFalse);
      expect(wg.totalUpBytes, 2000);
      expect(wg.totalDownBytes, 4000);
    });

    test('resume re-adoption keeps baselines and rates', () async {
      final c = adoptedNamed();
      final wg = c.profiles.first;
      await c.testBridgePollTick(() async => _live(1000, 2000));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await c.testBridgePollTick(() async => _live(3000, 6000));
      await Future<void>.delayed(Duration.zero);
      expect(c.upRate, greaterThan(0));
      // Foreground claim re-arbitration re-adopts the
      // same live session: no reset, no rate zeroing.
      c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: true);
      expect(c.upRate, greaterThan(0));
      // Death then accrues the full delta from the
      // first-poll baseline, re-adoption notwithstanding.
      await c.testBridgePollTick(
        () async => const BridgeState(
          available: true,
          stage: '',
          upBytes: 5000,
          downBytes: 9000,
        ),
      );
      expect(wg.totalUpBytes, 4000);
      expect(wg.totalDownBytes, 7000);
    });

    test('regressing death snapshot never overwrites folded tail', () async {
      final c = adoptedNamed();
      final wg = c.profiles.first;
      await c.testBridgePollTick(() async => _live(1000, 2000));
      await Future<void>.delayed(Duration.zero);
      await c.testBridgePollTick(() async => _live(3000, 6000));
      await Future<void>.delayed(Duration.zero);
      // Missing/corrupt snapshot: positively dead, 0/0.
      await c.testBridgePollTick(
        () async => const BridgeState(available: true, stage: ''),
      );
      expect(c.bridgeSessionActive, isFalse);
      expect(wg.totalUpBytes, 2000);
      expect(wg.totalDownBytes, 4000);
    });
  });

  group('H2: native Bridge counters reset at start', () {
    test('startBridge zeroes counters before first publish (pin)', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'BridgeVpnService.kt',
      ).readAsStringSync();
      final start = kt.indexOf('private fun startBridge(');
      expect(start, greaterThanOrEqualTo(0));
      final region = kt.substring(start, kt.indexOf('Thread {', start));
      expect(region, contains('upBytes = 0'));
      expect(region, contains('downBytes = 0'));
      expect(
        region.indexOf('upBytes = 0'),
        lessThan(region.indexOf('publishState()')),
      );
      expect(
        region.indexOf('downBytes = 0'),
        lessThan(region.indexOf('publishState()')),
      );
    });
  });

  group('H3: alternating helper read journals bounded', () {
    test('fail/ready alternating journals once per window', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      var now = DateTime(2026, 12, 17, 20);
      c.nowForHelperSupervision = () => now;
      var restarts = 0;
      Future<SidecarState> wedged() async => throw StateError('channel wedged');
      // 60 alternating pairs at 10 s cadence (20 min):
      // pre-fix this journaled 60 lines.
      for (var i = 0; i < 60; i++) {
        await c.testSuperviseHelper(
          read: wedged,
          ticks: 0,
          restart: () async => restarts++,
        );
        now = now.add(const Duration(seconds: 10));
        await c.testSuperviseHelper(
          read: () async =>
              const SidecarState(available: true, running: true, ready: true),
          ticks: 0,
          restart: () async => restarts++,
        );
        now = now.add(const Duration(seconds: 10));
      }
      expect(restarts, 0);
      final lines = c.diagnostics.entries
          .where((e) => e.text.contains('state read failed'))
          .length;
      expect(lines, lessThanOrEqualTo(2));
    });
  });
}
