// Build 2207 lane 1 (engines) regression locks for
// rescan 2206 lane A N1/N2/N4/N5. Behavioural where
// the logic is reachable (adopted-Bridge predicate /
// proof / guards / select, Psiphon fetch slot,
// supervision arm, bounded invokes); source pins for
// the shell surfaces. Device behaviour remains the
// owner's verdict — nothing here claims it.
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/openvpn/openvpn_platform.dart';
import 'package:firefox_vpn/psiphon/psiphon_controller.dart';
import 'package:firefox_vpn/psiphon/psiphon_platform.dart';
import 'package:firefox_vpn/ui/ember/wireguard_pages.dart';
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

Profile _vless(String id) => Profile(
  id: id,
  name: id,
  protocol: Protocol.vless,
  address: '203.0.113.8',
  port: 443,
  uuidOrPassword: '6a4f3bc1-2c44-4a43-a5a3-3f1a2b0e6a11',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <String>[];
  var exitInfoAnswer = <String, dynamic>{
    'ip': '203.0.113.9',
    'countryCode': 'NL',
  };
  var hangChannel = false;

  setUp(() {
    calls.clear();
    hangChannel = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), (
          call,
        ) async {
          calls.add(call.method);
          if (hangChannel) return Completer<dynamic>().future;
          switch (call.method) {
            case 'xrayState':
              return <String, dynamic>{'running': false, 'name': ''};
            case 'psiphonExitInfo':
              return exitInfoAnswer;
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
    // 2209: Concord defaults ON and its sidecar
    // refusal fires before the Bridge refusal; this
    // group grades the Bridge guard itself.
    c.settings.concordEnabled = false;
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

  group('N1: adopted Bridge is a live, proven session', () {
    test('predicate, section and proof read the adoption', () {
      final c = adopted();
      expect(c.state.running, isFalse);
      expect(c.xraySessionLive, isTrue);
      expect(c.sessionUp, isTrue);
      expect(c.adoptedBridgeSession, isTrue);
      expect(c.bridgeSessionIsWireGuard, isTrue);
      expect(c.connectedProfileId, 'wg1');
      // The header/bar/hero proof word: proven, not
      // NOT PROVEN over a live proven TUN.
      expect(xraySessionProven(c), isTrue);
      expect(wgPeerLiveness(c).proven, isTrue);
    });

    test('adoption alone never proves', () {
      final c = adopted(proven: false);
      expect(c.sessionUp, isTrue);
      expect(xraySessionProven(c), isFalse);
      expect(wgPeerLiveness(c).proven, isFalse);
    });

    test('clear ends every Bridge stamp together', () {
      final c = adopted();
      c.clearBridgeSession();
      expect(c.xraySessionLive, isFalse);
      expect(c.bridgeSessionProven, isFalse);
      expect(xraySessionProven(c), isFalse);
    });

    test('identity restore needs name + kind agreement', () {
      final c = XrayController();
      addTearDown(c.dispose);
      c.profiles = [_wg('wg1'), _vless('v1')];
      c.selectedProfileId = 'v1';
      c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: true);
      // Selection moved since the restart: never
      // mislabelled as the session.
      expect(c.connectedProfileId, isEmpty);
    });
  });

  group('N1: guards and select see the adopted Bridge', () {
    test('deleteProfile disconnects the Bridge first', () async {
      final c = adopted();
      await c.deleteProfile(c.profiles.first);
      expect(calls, contains('bridgeStop'));
      expect(c.profiles.map((p) => p.id), ['v1']);
      expect(c.bridgeSessionActive, isFalse);
    });

    test('deleting an unrelated profile leaves it up', () async {
      final c = adopted();
      await c.deleteProfile(c.profiles[1]);
      expect(calls, isNot(contains('bridgeStop')));
      expect(c.bridgeSessionActive, isTrue);
    });

    test('deleteSubscription disconnects the Bridge first', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      final sub = Subscription(id: 's1', name: 'S', url: 'https://x.example');
      c.subscriptions = [sub];
      c.profiles = [_wg('wg1', sub: 's1')];
      c.selectedProfileId = 'wg1';
      c.adoptBridgeSession(kind: 'wireguard', name: 'wg1', proven: true);
      await c.deleteSubscription(sub);
      expect(calls, contains('bridgeStop'));
      expect(c.profiles, isEmpty);
      expect(c.bridgeSessionActive, isFalse);
    });

    test('selecting another server switches off the Bridge', () async {
      final c = adopted();
      c.select(c.profiles[1]);
      // The switch refusal names the Bridge, then the
      // full-connect path stops it before dialing.
      for (var i = 0; i < 50 && !calls.contains('bridgeStop'); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(c.switchFailureReason, contains('L3 bridge'));
      expect(calls, contains('bridgeStop'));
    });

    test('selecting the Bridge profile only selects', () async {
      final c = adopted();
      c.select(c.profiles.first);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(calls, isNot(contains('bridgeStop')));
      expect(c.bridgeSessionActive, isTrue);
    });

    test('shell surfaces read sessionUp / the live predicate', () {
      final shell = _read('lib/ui/ember/ember_shell.dart');
      // Bar models (both sections) + engine chips.
      expect(
        'sessionUp && !_xray.warpSession'.allMatches(shell).length,
        greaterThanOrEqualTo(4),
      );
      // Claim correction names adopted Bridge.
      expect(shell, contains("if (_xray.bridgeSessionActive) {"));
      expect(
        shell,
        isNot(contains('bridgeSessionActive && _xray.state.running')),
      );
      // Shortcut switches through select on a live session.
      // PIN UPDATED 2264 (M12): held-or-live superset.
      expect(shell, contains('if (_xrayHeldOrLive) {\n      _xray.select'));
      // Adoption carries kind/name/proof.
      expect(shell, contains('adoptBridgeSession('));
      expect(shell, contains('bridge.running && bridge.trafficProven'));
      final home = _read('lib/ui/ember/ember_home.dart');
      expect(home, contains('final on = xray.sessionUp;'));
      final c = _read('lib/xray/xray_controller.dart');
      // Restore guard + connect funnels.
      // PIN UPDATED 2208 (L2): the restore honours a
      // false disconnect and aborts.
      expect(c, contains('if (xraySessionLive && !await disconnect())'));
      expect(
        'sessionUp && !await _stopTunnel()'.allMatches(c).length,
        greaterThanOrEqualTo(4),
      );
    });
  });

  group('N2: Psiphon exit-fetch slot always frees', () {
    test('fetch lands, proves, and frees the slot', () async {
      final c = PsiphonController();
      addTearDown(c.dispose);
      c.state = const PsiphonState(
        running: true,
        connected: true,
        vpnMode: true,
        sinceMs: 1,
        upBytes: 0,
        downBytes: 0,
        region: 'NL',
        clientAddress: '',
        regions: [],
      );
      c.testFetchExitInfo();
      expect(c.testExitFetching, isTrue);
      for (var i = 0; i < 50 && c.testExitFetching; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(c.testExitFetching, isFalse);
      expect(c.exitInfo?.ip, '203.0.113.9');
      expect(c.trafficProven, isTrue);
    });

    test('slot frees in finally; invoke is bounded', () {
      final c = _read('lib/psiphon/psiphon_controller.dart');
      expect(c, contains('} finally {\n        _exitFetching = false;'));
      final p = _read('lib/psiphon/psiphon_platform.dart');
      expect(p, contains("'psiphonExitInfo'"));
      expect(p, contains('Duration(seconds: 45)'));
    });
  });

  group('N4: DNSCrypt/Zapret supervision counts timeouts', () {
    test('unknown read ticks, journals, then restarts', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      var restarts = 0;
      Future<SidecarState> wedged() async =>
          throw TimeoutException('state read timed out');
      var ticks = await c.testSuperviseHelper(
        read: wedged,
        ticks: 0,
        restart: () async => restarts++,
      );
      expect(ticks, 1);
      expect(restarts, 0);
      expect(
        c.diagnostics.entries.any((e) => e.text.contains('state read failed')),
        isTrue,
      );
      ticks = await c.testSuperviseHelper(
        read: wedged,
        ticks: ticks,
        restart: () async => restarts++,
      );
      expect(ticks, 0);
      await Future<void>.delayed(Duration.zero);
      expect(restarts, 1);
      expect(
        c.diagnostics.entries.any((e) => e.text.contains('restarting it')),
        isTrue,
      );
    });

    test('ready helper resets; stopped helper restarts at two', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      var restarts = 0;
      final ready = await c.testSuperviseHelper(
        read: () async =>
            const SidecarState(available: true, running: true, ready: true),
        ticks: 1,
        restart: () async => restarts++,
      );
      expect(ready, 0);
      final stopped = await c.testSuperviseHelper(
        read: () async => const SidecarState(available: true),
        ticks: 1,
        restart: () async => restarts++,
      );
      expect(stopped, 0);
      await Future<void>.delayed(Duration.zero);
      expect(restarts, 1);
    });

    test('both helpers strict-read through the shared arm', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('read: DnsCryptPlatform.stateStrict'));
      expect(c, contains('read: ZapretPlatform.stateStrict'));
      // The supervision block itself never lenient-reads.
      final start = c.indexOf('2207 (N4): strict reads');
      final block = c.substring(start, start + 1200);
      expect(block, isNot(contains('await DnsCryptPlatform.state()')));
      expect(block, isNot(contains('await ZapretPlatform.state()')));
    });
  });

  group('N5: remaining invokes are bounded', () {
    test('trafficStats times out to null', () async {
      hangChannel = true;
      final r = await XrayPlatform.trafficStats(
        10085,
        bound: const Duration(milliseconds: 50),
      );
      expect(r, isNull);
    });

    test('psiphon exitInfo times out to null', () async {
      hangChannel = true;
      final r = await PsiphonPlatform.exitInfo(
        bound: const Duration(milliseconds: 50),
      );
      expect(r, isNull);
    });

    test('openvpn validate times out unavailable, never accepted', () async {
      hangChannel = true;
      final r = await OpenVpnPlatform.validate(
        'client',
        bound: const Duration(milliseconds: 50),
      );
      expect(r, 'CORE_UNAVAILABLE');
    });

    test('openvpn ping times out as no-response', () async {
      hangChannel = true;
      final r = await OpenVpnPlatform.ping(
        host: '203.0.113.7',
        port: 1194,
        proto: 'udp',
        authenticatedControl: false,
        bound: const Duration(milliseconds: 50),
      );
      expect(r.ms, -1);
      expect(r.method, 'NO_RESPONSE');
    });
  });
}
