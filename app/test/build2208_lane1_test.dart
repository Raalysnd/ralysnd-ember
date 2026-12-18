// Build 2208 lane 1 (engines) regression locks for
// rescan 2207 LC-1 + lane A L1-L4. Behavioural where
// reachable (false-disconnect guards, keepOnlyWorking /
// health vs adopted Bridge, supervision generation /
// in-flight / bounded / orphan reap, DNS probe route);
// source pins for the UI surfaces. Device behaviour
// remains the owner's verdict.
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/ui/ember/leak_test_page.dart';
import 'package:firefox_vpn/urnetwork/urnetwork_client.dart';
import 'package:firefox_vpn/xray/sidecar_platform.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:firefox_vpn/xray/xray_platform.dart';

String _read(String rel) => File(rel).readAsStringSync();

Profile _wg(String id, {String sub = ''}) => Profile(
  id: id,
  name: id,
  protocol: Protocol.wireguard,
  address: '203.0.113.7',
  port: 51820,
)..subscriptionId = sub;

Profile _vless(String id, {String sub = ''}) => Profile(
  id: id,
  name: id,
  protocol: Protocol.vless,
  address: '203.0.113.8',
  port: 443,
  uuidOrPassword: '6a4f3bc1-2c44-4a43-a5a3-3f1a2b0e6a11',
)..subscriptionId = sub;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <String>[];
  final dnsModes = <String>[];
  var bridgeStopFails = false;

  setUp(() {
    calls.clear();
    dnsModes.clear();
    bridgeStopFails = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), (
          call,
        ) async {
          calls.add(call.method);
          switch (call.method) {
            case 'xrayState':
              return <String, dynamic>{'running': false, 'name': ''};
            case 'bridgeStop':
              if (bridgeStopFails) {
                throw PlatformException(code: 'stop-failed');
              }
              return null;
            case 'xrayDnsPing':
              final args = (call.arguments as Map).cast<String, dynamic>();
              dnsModes.add(args['mode'] as String);
              return <String, dynamic>{
                'results': <String, dynamic>{
                  for (final s in (args['servers'] as List)) s as String: 12,
                },
              };
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), null);
  });

  XrayController adopted({bool proven = true}) {
    final c = XrayController();
    c.profiles = [_wg('wg1'), _vless('v1')];
    c.selectedProfileId = 'wg1';
    c.state = const XrayState(
      running: false,
      name: '',
      sinceMs: 0,
      upBytes: 0,
      downBytes: 0,
    );
    c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: proven);
    addTearDown(c.dispose);
    return c;
  }

  group('LC-1: home detail strip speaks the hero proof word', () {
    test('no hardcoded CONNECTED; strip reads the shared predicate', () {
      final home = _read('lib/ui/ember/ember_home.dart');
      expect(home, isNot(contains("'CONNECTED'")));
      final strip = home.substring(home.indexOf('2208 (LC-1)'));
      final window = strip.substring(0, 700);
      expect(window, contains('xraySessionProven(xray)'));
      expect(window, contains('l.emberHomeConnected'));
      expect(window, contains('l.emberShellConnectedNotAnswering'));
      expect(window, contains('l.emberShellConnecting'));
      expect(window, contains('.toUpperCase()'));
    });
  });

  group('L1: diagnostic surfaces see the adopted Bridge', () {
    test('leak page names Bridge as its own engine', () {
      final leak = _read('lib/ui/ember/leak_test_page.dart');
      expect(leak, contains('if (xray.bridgeSessionActive)'));
      expect(leak, contains('emberHomeL3BridgeTo'));
      expect(leak, contains('widget.xray.sessionUp'));
      // The rows themselves: a Bridge label is a live
      // engine, never "Nothing is connected".
      final rows = leakRows(
        const LeakFacts(engineLabel: 'L3 bridge → Tailscale'),
      );
      expect(rows.first.value, 'L3 bridge → Tailscale');
      expect(
        rows.any((r) => r.value.contains('Nothing is connected')),
        isFalse,
      );
    });

    test('DPI Lab caption + apply-winner guard see Bridge', () {
      final dpi = _read('lib/ui/ember/dpi_lab_page.dart');
      expect(dpi, contains('if (xray.sessionUp)'));
      final guard = dpi.substring(dpi.indexOf('2208 (L1): a Bridge session'));
      final window = guard.substring(0, 1600); // 2209 comments widened the guard
      expect(window, contains('xray.bridgeSessionActive'));
      expect(window, contains('xray.connectedProfileId == p.id'));
      expect(window, contains('emberDpiLabPageAlreadyConnectedToThis'));
      expect(window, contains('emberDpiLabPageAnotherEngineSessionIs'));
    });

    test('DNS presets caption + probe route see Bridge', () async {
      final page = _read('lib/ui/ember/dns_presets_page.dart');
      expect(page, contains('bridgeSessionActive'));
      expect(page, contains('emberDnsPresetsPageProbedDirectlyBridgeUp'));
      final en = _read('lib/l10n/app_en.arb');
      final fa = _read('lib/l10n/app_fa.arb');
      expect(en, contains('"emberDnsPresetsPageProbedDirectlyBridgeUp"'));
      expect(fa, contains('"emberDnsPresetsPageProbedDirectlyBridgeUp"'));
      // Behaviour: an own Bridge session stamps running
      // with no SOCKS behind the port — probe goes direct.
      final c = adopted();
      c.state = const XrayState(
        running: true,
        name: 'wg1',
        sinceMs: 1,
        upBytes: 0,
        downBytes: 0,
      );
      final r = await c.testPresetDns(['1.1.1.1']);
      expect(r['1.1.1.1'], 12);
      expect(dnsModes, ['direct']);
    });
  });

  group('L2: delete/restore/UR guards honour a false disconnect', () {
    test('deleteProfile aborts, profile and session stay', () async {
      bridgeStopFails = true;
      final c = adopted();
      await expectLater(
        c.deleteProfile(c.profiles.first),
        throwsA(isA<StateError>()),
      );
      expect(c.profiles.map((p) => p.id), ['wg1', 'v1']);
      expect(c.bridgeSessionActive, isTrue);
      expect(
        c.diagnostics.entries.any(
          (e) => e.text.contains('profile deletion was not done'),
        ),
        isTrue,
      );
    });

    test('deleteSubscription aborts', () async {
      bridgeStopFails = true;
      final c = XrayController();
      addTearDown(c.dispose);
      final sub = Subscription(id: 's1', name: 'S', url: 'https://x.example');
      c.subscriptions = [sub];
      c.profiles = [_wg('wg1', sub: 's1')];
      c.selectedProfileId = 'wg1';
      c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: true);
      await expectLater(c.deleteSubscription(sub), throwsA(isA<StateError>()));
      expect(c.profiles, hasLength(1));
      expect(c.subscriptions, hasLength(1));
      expect(c.bridgeSessionActive, isTrue);
    });

    test('UR account + proxy deletion abort before any mutation', () async {
      bridgeStopFails = true;
      final c = XrayController();
      addTearDown(c.dispose);
      c.settings.urNetworkAccounts = encodeUrAccounts([
        UrAccount(id: 'acct1', label: 'Main'),
      ]);
      final managed = _wg('urnetwork-acct1-proxy1-wg');
      c.profiles = [managed, _vless('v1')];
      c.selectedProfileId = managed.id;
      c.adoptBridgeSession(kind: 'wireguard', name: managed.name, proven: true);
      await expectLater(
        c.removeUrNetworkAccount('acct1'),
        throwsA(isA<StateError>()),
      );
      expect(c.profiles, hasLength(2));
      expect(c.urAccounts, hasLength(1));
      const proxy = UrProxy(
        clientId: 'client1',
        proxyId: 'proxy1',
        host: '203.0.113.10',
        httpPort: 80,
        httpsPort: 443,
        socksPort: 1080,
        authToken: 'fixture',
        wgConfigText: '',
        exit: null,
        proFeatures: [],
      );
      await expectLater(
        c.deleteUrNetworkProxy('acct1', proxy),
        throwsA(isA<StateError>()),
      );
      expect(c.profiles, hasLength(2));
      expect(c.bridgeSessionActive, isTrue);
    });

    test('backup restore aborts, store untouched', () async {
      final source = XrayController();
      addTearDown(source.dispose);
      source.profiles = [_vless('other')];
      source.selectedProfileId = 'other';
      final backup = await source.exportBackup();
      expect(backup, isNotNull);

      bridgeStopFails = true;
      final c = adopted();
      expect(await c.importBackup(backup!), isNull);
      expect(c.profiles.map((p) => p.id), ['wg1', 'v1']);
      expect(c.connectedProfileId, 'wg1');
      expect(c.bridgeSessionActive, isTrue);
    });

    test('confirmed disconnect still deletes (no over-block)', () async {
      final c = adopted();
      await c.deleteProfile(c.profiles.first);
      expect(c.profiles.map((p) => p.id), ['v1']);
      expect(c.bridgeSessionActive, isFalse);
    });
  });

  group('L3: keepOnlyWorking / health respect the live Bridge', () {
    test('adopted Bridge Tailscale profile is never a victim', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      final ts = Profile(
        id: 'ts1',
        name: 'ts1',
        protocol: Protocol.tailscale,
        address: '',
        port: 0,
      )..delayFailed = true;
      final dead = _vless('dead')..delayFailed = true;
      c.profiles = [_vless('v1'), ts, dead];
      c.selectedProfileId = 'v1';
      // Identity NOT restored (selection is elsewhere):
      // no id names the live profile — the protocol arm
      // is what protects it.
      c.adoptBridgeSession(kind: 'tailscale', name: 'ts1', proven: true);
      expect(c.connectedProfileId, isEmpty);
      final removed = await c.keepOnlyWorking();
      expect(removed, 1);
      expect(c.profiles.map((p) => p.id), ['v1', 'ts1']);
    });

    test('connected id protects after selection drift', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      final ts = Profile(
        id: 'ts1',
        name: 'ts1',
        protocol: Protocol.tailscale,
        address: '',
        port: 0,
      )..delayFailed = true;
      c.profiles = [ts, _vless('v1')];
      c.selectedProfileId = 'ts1';
      c.adoptBridgeSession(kind: 'tailscale', name: 'ts1', proven: true);
      expect(c.connectedProfileId, 'ts1');
      c.selectedProfileId = 'v1';
      expect(await c.keepOnlyWorking(), 0);
      expect(c.profiles, hasLength(2));
    });

    test('scheduled health refuses beside an adopted Bridge', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      final sub = Subscription(id: 's1', name: 'S', url: 'https://x.example');
      c.subscriptions = [sub];
      c.profiles = [_wg('wg1'), _vless('v1', sub: 's1')];
      c.selectedProfileId = 'v1';
      c.settings.subHealthEnabled = true;
      c.settings.lastSubHealthAtMs = 0;
      c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: true);
      expect(await c.maybeRunScheduledHealth(), isFalse);
    });

    test('sidecar test gate reads sessionUp', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(
        c,
        contains('if (_sessionSidecarPort != 0 || sessionUp || _sidecarBusy)'),
      );
    });
  });

  group('L4: helper supervision generation/in-flight/bounded', () {
    const stopped = SidecarState(available: true);
    const ready = SidecarState(available: true, running: true, ready: true);

    test('disconnect inside the read window: no restart', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      var restarts = 0;
      final readGate = Completer<SidecarState>();
      final pending = c.testSuperviseHelper(
        read: () => readGate.future,
        ticks: 1,
        restart: () async => restarts++,
      );
      c.testEndHelperSession();
      readGate.complete(stopped);
      expect(await pending, 0);
      await Future<void>.delayed(Duration.zero);
      expect(restarts, 0);
    });

    test('one restart in flight; orphan reaped on disconnect', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      var restarts = 0;
      var orphanStops = 0;
      var owned = true;
      final restartGate = Completer<void>();
      final ticks = await c.testSuperviseHelper(
        read: () async => stopped,
        ticks: 1,
        restart: () {
          restarts++;
          return restartGate.future;
        },
        stillOwned: () => owned,
        stopOrphan: () async => orphanStops++,
      );
      expect(ticks, 0);
      expect(restarts, 1);
      // A second check mid-restart neither ticks nor
      // queues another restart. 2208r2 (A5): the count
      // is supervision-owned and the fired restart
      // reset it, so the overlapping check reads 0.
      final again = await c.testSuperviseHelper(
        read: () async => stopped,
        ticks: 1,
        restart: () async => restarts++,
        stillOwned: () => owned,
        stopOrphan: () async => orphanStops++,
      );
      expect(again, 0);
      expect(restarts, 1);
      // Disconnect lands inside the restart.
      owned = false;
      c.testEndHelperSession();
      restartGate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(orphanStops, 1);
      expect(
        c.diagnostics.entries.any((e) => e.text.contains('orphan helper')),
        isTrue,
      );
    });

    test(
      'never-ready helper: bounded restarts, sustained ready resets',
      () async {
        final c = XrayController();
        addTearDown(c.dispose);
        var restarts = 0;
        var now = DateTime(2026, 12, 17, 20);
        c.nowForHelperSupervision = () => now;
        for (var i = 0; i < 6; i++) {
          await c.testSuperviseHelper(
            read: () async => stopped,
            ticks: 1,
            restart: () async => restarts++,
          );
          await Future<void>.delayed(Duration.zero);
        }
        expect(restarts, 3);
        expect(
          c.diagnostics.entries
              .where((e) => e.text.contains('supervision stands down'))
              .length,
          1,
        );
        // 2208r2 (lane D F1): ONE ready read no longer
        // resets the budget (the flap hole) — only a
        // sustained-ready streak does.
        await c.testSuperviseHelper(
          read: () async => ready,
          ticks: 0,
          restart: () async => restarts++,
        );
        await c.testSuperviseHelper(
          read: () async => stopped,
          ticks: 1,
          restart: () async => restarts++,
        );
        await Future<void>.delayed(Duration.zero);
        expect(restarts, 3);
        await c.testSuperviseHelper(
          read: () async => ready,
          ticks: 0,
          restart: () async => restarts++,
        );
        now = now.add(const Duration(minutes: 3));
        await c.testSuperviseHelper(
          read: () async => ready,
          ticks: 0,
          restart: () async => restarts++,
        );
        await c.testSuperviseHelper(
          read: () async => stopped,
          ticks: 1,
          restart: () async => restarts++,
        );
        await Future<void>.delayed(Duration.zero);
        expect(restarts, 4);
        // A new session epoch also resets the budget.
        c.testEndHelperSession();
        for (var i = 0; i < 5; i++) {
          await c.testSuperviseHelper(
            read: () async => stopped,
            ticks: 1,
            restart: () async => restarts++,
          );
          await Future<void>.delayed(Duration.zero);
        }
        expect(restarts, 7);
      },
    );

    test('epoch bumps + start checkpoints + sidecar guard pinned', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(
        '_helperSupervisionEpoch++'.allMatches(c).length,
        greaterThanOrEqualTo(2),
      );
      expect(c, contains('supervisionEpoch: epoch'));
      expect(c, contains("throw StateError('zapret-superseded')"));
      expect(c, contains('orphan sidecar'));
      expect(c, contains('stillOwned: () => _sessionDnsCrypt'));
      expect(
        c,
        contains('stillOwned: () => _sessionZapretStrategy == strategy'),
      );
    });
  });
}
