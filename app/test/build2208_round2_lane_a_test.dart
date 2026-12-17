// Build 2208 round 2 lane A (engines) regression locks
// for rescan 2208 lane A A1-A5 + lane D F1. Behavioural
// where reachable (Bridge supervision death/proof,
// Bridge connection check, identity-unrestored delete /
// prune guards, overlapping helper supervision, flap
// bound); source pins for the poll/caller wiring.
// Device behaviour remains the owner's verdict.
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/bridge_platform.dart';
import 'package:firefox_vpn/xray/diagnostics.dart';
import 'package:firefox_vpn/xray/sidecar_platform.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:firefox_vpn/xray/xray_platform.dart';

String _read(String rel) => File(rel).readAsStringSync();

Profile _wg(String id, {String sub = '', int delay = -1}) =>
    Profile(
        id: id,
        name: id,
        protocol: Protocol.wireguard,
        address: '203.0.113.7',
        port: 51820,
      )
      ..subscriptionId = sub
      ..delayMs = delay;

Profile _ts(String id, {String sub = '', int delay = -1}) =>
    Profile(
        id: id,
        name: id,
        protocol: Protocol.tailscale,
        address: '203.0.113.9',
        port: 41641,
      )
      ..subscriptionId = sub
      ..delayMs = delay;

Profile _vless(String id, {String sub = '', int delay = -1}) =>
    Profile(
        id: id,
        name: id,
        protocol: Protocol.vless,
        address: '203.0.113.8',
        port: 443,
        uuidOrPassword: '6a4f3bc1-2c44-4a43-a5a3-3f1a2b0e6a11',
      )
      ..subscriptionId = sub
      ..delayMs = delay;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var bridgeStopFails = false;
  Map<String, dynamic> bridgeStateMap = {
    'available': true,
    'running': true,
    'ready': true,
    'stage': 'connected',
    'trafficProven': true,
    'name': 'wg1',
    'kind': 'wireguard',
    'killSwitchHeld': false,
  };

  setUp(() {
    bridgeStopFails = false;
    bridgeStateMap = {
      'available': true,
      'running': true,
      'ready': true,
      'stage': 'connected',
      'trafficProven': true,
      'name': 'wg1',
      'kind': 'wireguard',
      'killSwitchHeld': false,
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
            case 'bridgeStop':
              if (bridgeStopFails) {
                throw PlatformException(code: 'stop-failed');
              }
              return null;
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), null);
  });

  /// Adopted Bridge whose identity WAS restored
  /// (selection still names it).
  XrayController adoptedNamed({bool proven = true}) {
    final c = XrayController();
    c.profiles = [_wg('wg1'), _vless('v1')];
    c.selectedProfileId = 'wg1';
    c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: proven);
    addTearDown(c.dispose);
    return c;
  }

  /// Adopted Bridge whose identity was NOT restored
  /// (selection drifted to the VLESS profile).
  XrayController adoptedUnrestored() {
    final c = XrayController();
    c.profiles = [_wg('wg1', sub: 's1'), _vless('v1'), _wg('wg2')];
    c.selectedProfileId = 'v1';
    c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: true);
    addTearDown(c.dispose);
    return c;
  }

  group('A1: Bridge live supervision', () {
    test('positively-dead truth table', () {
      expect(
        bridgeSnapshotPositivelyDead(
          const BridgeState(available: true, stage: ''),
        ),
        isTrue,
      );
      // Stale-demoted dead process: stage survives.
      expect(
        bridgeSnapshotPositivelyDead(
          const BridgeState(available: true, stage: 'connected'),
        ),
        isTrue,
      );
      expect(
        bridgeSnapshotPositivelyDead(
          const BridgeState(available: true, running: true, ready: true),
        ),
        isFalse,
      );
      expect(
        bridgeSnapshotPositivelyDead(
          const BridgeState(available: true, killSwitchHeld: true),
        ),
        isFalse,
      );
      // Unavailable is unknown, never death.
      expect(bridgeSnapshotPositivelyDead(const BridgeState()), isFalse);
    });

    test('dead snapshot ends the claim, proof and identity', () async {
      final c = adoptedNamed();
      expect(c.connectedProfileId, 'wg1');
      await c.testBridgePollTick(
        () async => const BridgeState(available: true, stage: ''),
      );
      expect(c.bridgeSessionActive, isFalse);
      expect(c.bridgeSessionProven, isFalse);
      expect(c.sessionUp, isFalse);
      expect(c.connectedProfileId, '');
      expect(
        c.diagnostics.entries.any(
          (e) => e.text.contains('bridge session ended on its own'),
        ),
        isTrue,
      );
    });

    test('live snapshot refreshes proof; hold drops it; error keeps', () async {
      final c = adoptedNamed(proven: false);
      await c.testBridgePollTick(
        () async => const BridgeState(
          available: true,
          running: true,
          ready: true,
          trafficProven: true,
          kind: 'wireguard',
        ),
      );
      expect(c.bridgeSessionProven, isTrue);
      await c.testBridgePollTick(
        () async => const BridgeState(available: true, killSwitchHeld: true),
      );
      expect(c.bridgeSessionActive, isTrue);
      expect(c.bridgeSessionProven, isFalse);
      // A failed read is unknown — nothing ends.
      await c.testBridgePollTick(() async => throw StateError('channel'));
      expect(c.bridgeSessionActive, isTrue);
    });

    test('leftover Xray poll tick cannot wipe the Bridge identity', () async {
      final c = adoptedNamed();
      // Own-session shape: running stamped, Xray sample
      // reads stopped (mock), Bridge snapshot live.
      c.state = const XrayState(
        running: true,
        name: 'wg1',
        sinceMs: 1,
        upBytes: 0,
        downBytes: 0,
        verified: true,
      );
      await c.testPollTick();
      expect(c.bridgeSessionActive, isTrue);
      expect(c.bridgeSessionProven, isTrue);
      expect(c.connectedProfileId, 'wg1');
      expect(c.state.running, isTrue);
    });

    test('poll armed on adopt/connect, exemption pinned', () {
      final src = _read('lib/xray/xray_controller.dart');
      expect(src, contains('_startBridgePolling();'));
      final connect = src.substring(src.indexOf("proven: traffic flowing"));
      expect(connect.substring(0, 900), contains('_startBridgePolling()'));
      expect(connect.substring(0, 900), contains('_poll?.cancel()'));
      final tick = src.substring(src.indexOf('Future<void> _pollTick()'));
      expect(tick.substring(0, 1200), contains('if (bridgeSessionActive)'));
      expect(src, contains('bridgeSnapshotPositivelyDead(st)'));
    });
  });

  group('A2: connection check sees the Bridge', () {
    test('checkBridge stages are honest both ways', () {
      final proven = ConnectionChecker().checkBridge(
        proven: true,
        kind: 'wireguard',
      );
      expect(proven.every((s) => s.ok), isTrue);
      expect(
        proven.any((s) => s.detail.contains('no local proxy port')),
        isTrue,
      );
      final unproven = ConnectionChecker().checkBridge(
        proven: false,
        kind: 'tailscale',
      );
      expect(unproven.first.ok, isTrue);
      expect(unproven.last.ok, isFalse);
      expect(unproven.last.detail, contains('not verified'));
      expect(unproven.any((s) => s.detail.contains('not running')), isFalse);
    });

    test('adopted Bridge: check is the Bridge, not the selection', () async {
      final c = adoptedUnrestored();
      final stages = await c.runConnectionCheck();
      expect(stages.first.title, 'L3 bridge session is up');
      expect(stages.any((s) => s.title.contains('proxy port')), isFalse);
    });

    test('own Bridge: no dead-SOCKS verdict over a proven tunnel', () async {
      final c = adoptedNamed();
      c.state = const XrayState(
        running: true,
        name: 'wg1',
        sinceMs: 1,
        upBytes: 0,
        downBytes: 0,
        verified: true,
      );
      final stages = await c.runConnectionCheck();
      expect(stages.first.title, 'L3 bridge session is up');
      expect(stages.every((s) => s.ok), isTrue);
      expect(
        stages.any((s) => s.detail.contains('Nothing is listening')),
        isFalse,
      );
    });

    test('diagnosis + home captions key on sessionUp', () {
      final iran = _read('lib/ui/ember/iran_pages_2147.dart');
      expect(iran, contains('if (!xray.sessionUp && selected != null)'));
      expect(
        iran,
        contains('// 2208r2 (A2): a Bridge session counts as running.'),
      );
      final ctrl = _read('lib/xray/xray_controller.dart');
      expect(
        ctrl,
        contains(
          'if (_liveProbeInFlight || !state.running || bridgeSessionActive)',
        ),
      );
      final home = _read('lib/ui/ember/ember_home.dart');
      expect(
        home,
        contains('// 2208r2 (A2): a Bridge session counts as live.'),
      );
    });
  });

  group('A3: identity-unrestored Bridge delete/prune guards', () {
    test('shape is reachable: drifted selection, empty identity', () {
      final c = adoptedUnrestored();
      expect(c.bridgeIdentityUnrestored, isTrue);
      expect(c.connectedProfileId, '');
      expect(c.isBridgeKindProfile(c.profiles.first), isTrue);
      expect(c.isBridgeKindProfile(c.profiles[1]), isFalse);
    });

    test('deleteProfile disconnects first (abort keeps profile)', () async {
      bridgeStopFails = true;
      final c = adoptedUnrestored();
      await expectLater(
        c.deleteProfile(c.profiles.first),
        throwsA(isA<StateError>()),
      );
      expect(c.profiles.map((p) => p.id), contains('wg1'));
      expect(c.bridgeSessionActive, isTrue);
    });

    test('deleteSubscription hits the Bridge kind blanket', () async {
      bridgeStopFails = true;
      final c = adoptedUnrestored();
      final sub = Subscription(id: 's1', name: 'S', url: 'https://x.example');
      c.subscriptions = [sub];
      await expectLater(c.deleteSubscription(sub), throwsA(isA<StateError>()));
      expect(c.profiles.map((p) => p.id), contains('wg1'));
      expect(c.subscriptions, hasLength(1));
    });

    test(
      'fastest prune protects the Bridge kind; stale plan re-judged',
      () async {
        final c = XrayController();
        addTearDown(c.dispose);
        c.profiles = [
          _ts('ts1', delay: 10),
          _ts('ts2', delay: 20),
          _vless('v1', delay: 30),
          _vless('v2', delay: 40),
        ];
        c.selectedProfileId = 'v2';
        c.adoptBridgeSession(kind: 'tailscale', name: 'ts1', proven: true);
        expect(c.bridgeIdentityUnrestored, isTrue);
        final plan = c.planFastestPruneFor(c.profiles, 1);
        expect(plan.remove.map((p) => p.id), ['v1']);
        // A stale plan naming ts2 removes nothing at apply.
        final stale = FastestPrunePlan(
          state: FastestPruneState.ready,
          n: 1,
          scopeTotal: 4,
          testedCount: 4,
          eligibleCount: 4,
          keep: const [],
          remove: [c.profiles[1]],
          activeKeptOutsideN: null,
        );
        expect(await c.applyFastestPrune(stale), 0);
        expect(c.profiles.map((p) => p.id), contains('ts2'));
      },
    );

    test('other-kind profile deletes without touching the Bridge', () async {
      bridgeStopFails = true;
      final c = XrayController();
      addTearDown(c.dispose);
      c.profiles = [_ts('ts1'), _wg('wg1'), _vless('v1')];
      c.selectedProfileId = 'v1';
      c.adoptBridgeSession(kind: 'tailscale', name: 'ts1', proven: true);
      // WireGuard is not the Tailscale Bridge's kind:
      // no disconnect is attempted (it would abort).
      await c.deleteProfile(c.profiles[1]);
      expect(c.profiles.map((p) => p.id), ['ts1', 'v1']);
      expect(c.bridgeSessionActive, isTrue);
    });
  });

  group('A4: superseded sidecar restart never recovery-stops', () {
    test('recovery-stop truth table', () {
      bool due(SidecarRestartOutcome o, {bool gen = true, bool lab = false}) =>
          sidecarRecoveryStopDue(
            outcome: o,
            generationCurrent: gen,
            labRunning: lab,
          );
      expect(due(SidecarRestartOutcome.failed), isTrue);
      expect(due(SidecarRestartOutcome.superseded), isFalse);
      expect(due(SidecarRestartOutcome.restarted), isFalse);
      expect(due(SidecarRestartOutcome.failed, gen: false), isFalse);
      expect(due(SidecarRestartOutcome.failed, lab: true), isFalse);
    });

    test('tri-state exits + gated callers pinned', () {
      final src = _read('lib/xray/xray_controller.dart');
      expect(src, isNot(contains('if (!await _trySidecarInPlaceRestart())')));
      expect(
        'SidecarRestartOutcome.superseded'.allMatches(src).length,
        greaterThanOrEqualTo(3),
      );
      expect(
        'sidecarRecoveryStopDue('.allMatches(src).length,
        greaterThanOrEqualTo(2),
      );
    });
  });

  group('A5: overlapping helper supervision', () {
    const stopped = SidecarState(available: true);

    test('second tick cannot enter during the first read', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      var restarts = 0;
      final gate = Completer<SidecarState>();
      final first = c.testSuperviseHelper(
        read: () => gate.future,
        ticks: 1,
        restart: () async => restarts++,
      );
      // Overlapping tick: claimed already — no second
      // read, no tick overwrite, no queued restart.
      final second = await c.testSuperviseHelper(
        read: () async => stopped,
        ticks: 1,
        restart: () async => restarts++,
      );
      expect(second, 1);
      expect(restarts, 0);
      gate.complete(stopped);
      expect(await first, 0);
      await Future<void>.delayed(Duration.zero);
      expect(restarts, 1);
    });

    test('zapret entry stop stands down when superseded', () {
      final src = _read('lib/xray/xray_controller.dart');
      final zap = src.substring(
        src.indexOf('Future<void> _startZapretForConnect('),
      );
      final window = zap.substring(0, 1400);
      expect(window, contains('_helperSuperseded(supervisionEpoch)'));
      expect(
        window.indexOf('_helperSuperseded(supervisionEpoch)'),
        lessThan(window.indexOf('await ZapretPlatform.stop()')),
      );
    });
  });

  group('F1: helper flap bound (rolling window)', () {
    const stopped = SidecarState(available: true);
    const ready = SidecarState(available: true, running: true, ready: true);

    test('window filter is pure and bounded', () {
      final now = 10000000;
      expect(
        helperRestartsInWindow([now - 1000, now - helperRestartWindowMs], now),
        [now - 1000],
      );
    });

    test('ready-then-die flap caps at 3 per window, then slides', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      var now = DateTime(2026, 12, 17, 20);
      c.nowForHelperSupervision = () => now;
      var restarts = 0;
      Future<void> flapCycle() async {
        // Dies: two unready checks (seeded at 1) restart.
        await c.testSuperviseHelper(
          read: () async => stopped,
          ticks: 1,
          restart: () async => restarts++,
        );
        await Future<void>.delayed(Duration.zero);
        // Readies briefly, then the next cycle kills it.
        now = now.add(const Duration(seconds: 30));
        await c.testSuperviseHelper(
          read: () async => ready,
          ticks: 0,
          restart: () async => restarts++,
        );
        now = now.add(const Duration(seconds: 30));
      }

      for (var i = 0; i < 6; i++) {
        await flapCycle();
      }
      expect(restarts, helperRestartMaxInWindow);
      expect(
        c.diagnostics.entries
            .where((e) => e.text.contains('supervision stands down'))
            .length,
        1,
      );
      // The window slides: supervision may restart again.
      now = now.add(const Duration(minutes: 11));
      await flapCycle();
      expect(restarts, helperRestartMaxInWindow + 1);
    });
  });
}
