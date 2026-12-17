// Build 2208 round 3 lane A regression locks:
// rescan 2208r2 lane A G1 (Bridge byte counters frozen
// zero — native 'up'/'down' vs Dart 'upBytes'/
// 'downBytes', and the Bridge poll never folded
// counters/rates into state) and lane D G1 (a
// persistently failing helper state read journaled +
// appended to diagnostics.log on every supervision
// check forever). Behavioural drives + key pins.
// Device behaviour remains the owner's verdict.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/bridge_platform.dart';
import 'package:firefox_vpn/xray/sidecar_platform.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _read(String rel) => File(rel).readAsStringSync();

Profile _wg(String id) => Profile(
  id: id,
  name: id,
  protocol: Protocol.wireguard,
  address: '203.0.113.7',
  port: 51820,
);

Profile _vless(String id) => Profile(
  id: id,
  name: id,
  protocol: Protocol.vless,
  address: '203.0.113.8',
  port: 443,
  uuidOrPassword: '6a4f3bc1-2c44-4a43-a5a3-3f1a2b0e6a11',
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

  Map<String, dynamic> bridgeStateMap = {};
  setUp(() {
    bridgeStateMap = {
      'available': true,
      'running': true,
      'ready': true,
      'stage': 'connected',
      'trafficProven': true,
      'name': 'wg1',
      'kind': 'wireguard',
      'killSwitchHeld': false,
      // The native keys, as BridgeVpnService publishes
      // them (Long counters).
      'up': 123456,
      'down': 654321,
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), (
          call,
        ) async {
          switch (call.method) {
            case 'xrayState':
              return <String, dynamic>{'running': false, 'name': ''};
            case 'bridgeState':
              return bridgeStateMap;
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
    c.profiles = [_wg('wg1'), _vless('v1')];
    c.selectedProfileId = 'wg1';
    c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: true);
    addTearDown(c.dispose);
    return c;
  }

  group('G1: Bridge counters reach Dart and fold into state', () {
    test('state() reads the native up/down keys', () async {
      final st = await BridgePlatform.state();
      expect(st.upBytes, 123456);
      expect(st.downBytes, 654321);
      final strict = await BridgePlatform.stateStrict();
      expect(strict.upBytes, 123456);
      expect(strict.downBytes, 654321);
    });

    test('native and Dart keys agree (pin)', () {
      final kt = _read(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'BridgeVpnService.kt',
      );
      expect(kt, contains('.put("up", upBytes)'));
      expect(kt, contains('.put("down", downBytes)'));
      expect(kt, contains('"up" to json.optLong("up", 0L)'));
      expect(kt, contains('"down" to json.optLong("down", 0L)'));
      final dart = _read('lib/xray/bridge_platform.dart');
      expect(dart, contains("(m['up'] as num?)?.toInt()"));
      expect(dart, contains("(m['down'] as num?)?.toInt()"));
    });

    test('poll folds counters + rates; death accrues the tail', () async {
      final c = adoptedNamed();
      final wg = c.profiles.first;
      // First poll: counters land in state (transfer row
      // / data cap read them), rates baseline at zero,
      // totals baseline only — pre-adoption bytes are
      // not accrued a second time.
      await c.testBridgePollTick(() async => _live(1000, 2000));
      expect(c.state.upBytes, 1000);
      expect(c.state.downBytes, 2000);
      expect(c.upRate, 0);
      expect(c.downRate, 0);
      await Future<void>.delayed(Duration.zero);
      expect(wg.totalUpBytes, 0);
      expect(wg.totalDownBytes, 0);
      // Second poll: counters move, rates measure.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await c.testBridgePollTick(() async => _live(3000, 6000));
      expect(c.state.upBytes, 3000);
      expect(c.state.downBytes, 6000);
      expect(c.upRate, greaterThan(0));
      expect(c.downRate, greaterThan(0));
      // Death: the final snapshot's counters accrue into
      // the profile totals (delta from the first-poll
      // baseline), rates end, claim ends.
      await c.testBridgePollTick(
        () async => const BridgeState(
          available: true,
          stage: '',
          upBytes: 5000,
          downBytes: 9000,
        ),
      );
      expect(c.bridgeSessionActive, isFalse);
      expect(c.upRate, 0);
      expect(c.downRate, 0);
      expect(wg.totalUpBytes, 4000);
      expect(wg.totalDownBytes, 7000);
    });

    test(
      'identity-unrestored: counters fold, totals never misattribute',
      () async {
        final c = XrayController();
        c.profiles = [_wg('wg1'), _vless('v1')];
        c.selectedProfileId = 'v1'; // selection drifted off the session
        c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: true);
        addTearDown(c.dispose);
        expect(c.connectedProfileId, '');
        await c.testBridgePollTick(() async => _live(1000, 2000));
        expect(c.state.upBytes, 1000);
        await c.testBridgePollTick(
          () async => const BridgeState(
            available: true,
            stage: '',
            upBytes: 9000,
            downBytes: 9000,
          ),
        );
        // Neither the live profile nor the selection takes
        // bytes no identity can honestly name.
        expect(c.profiles[0].totalUpBytes, 0);
        expect(c.profiles[1].totalUpBytes, 0);
        expect(c.profiles[1].totalDownBytes, 0);
      },
    );

    test('kill-switch hold zeroes rates, session stands', () async {
      final c = adoptedNamed();
      await c.testBridgePollTick(() async => _live(1000, 2000));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await c.testBridgePollTick(() async => _live(3000, 6000));
      expect(c.upRate, greaterThan(0));
      await c.testBridgePollTick(
        () async => const BridgeState(available: true, killSwitchHeld: true),
      );
      expect(c.bridgeSessionActive, isTrue);
      expect(c.bridgeSessionProven, isFalse);
      expect(c.upRate, 0);
      expect(c.downRate, 0);
      // Counters stand at the last live fold (the cap
      // verdict keeps the session's real usage).
      expect(c.state.upBytes, 3000);
    });
  });

  group('G1D: failing helper read journals bounded', () {
    test('exhausted budget: repeated read failures stop journaling', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      var now = DateTime(2026, 12, 17, 20);
      c.nowForHelperSupervision = () => now;
      var restarts = 0;
      Future<SidecarState> wedged() async => throw StateError('channel wedged');
      // Three restart cycles, each a failing read: one
      // journaled read failure per cycle (the second
      // unready check), budget then exhausted.
      for (var i = 0; i < helperRestartMaxInWindow; i++) {
        await c.testSuperviseHelper(
          read: wedged,
          ticks: 1,
          restart: () async => restarts++,
        );
        await Future<void>.delayed(Duration.zero);
        now = now.add(const Duration(seconds: 30));
      }
      expect(restarts, helperRestartMaxInWindow);
      int readFailedLines() => c.diagnostics.entries
          .where((e) => e.text.contains('state read failed'))
          .length;
      expect(readFailedLines(), helperRestartMaxInWindow);
      // The wedged read keeps failing at the held
      // threshold: no more journal lines, no more
      // restarts, one give-up line for the window.
      for (var i = 0; i < 20; i++) {
        await c.testSuperviseHelper(
          read: wedged,
          ticks: 2,
          restart: () async => restarts++,
        );
        now = now.add(const Duration(seconds: 10));
      }
      expect(restarts, helperRestartMaxInWindow);
      expect(readFailedLines(), helperRestartMaxInWindow);
      expect(
        c.diagnostics.entries
            .where((e) => e.text.contains('supervision stands down'))
            .length,
        1,
      );
    });

    test('first two unready checks still journal', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      Future<SidecarState> wedged() async => throw StateError('channel wedged');
      final first = await c.testSuperviseHelper(
        read: wedged,
        ticks: 0,
        restart: () async {},
      );
      expect(first, 1);
      expect(
        c.diagnostics.entries
            .where((e) => e.text.contains('unready check 1 of 2'))
            .length,
        1,
      );
    });
  });
}
