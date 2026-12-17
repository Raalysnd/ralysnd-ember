// Build 2205 round-3 engines lane regression locks:
// rescan2205r2-engines R2-1..R2-23. Behavioural tests
// for pure Dart pieces; source locks for native/Dart
// race contracts (established suite style).
// Device proof is NOT claimed here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/core/models.dart';
import 'package:firefox_vpn/xray/bridge_config.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _read(String rel) => File(rel).readAsStringSync();
const _kt = 'android/app/src/main/kotlin/com/ralysnd/ember';

Profile _wg({String wgAllowedIPs = ''}) => Profile(
  id: 'wg1',
  protocol: Protocol.wireguard,
  name: 'wg-test',
  address: '203.0.113.10',
  port: 51820,
  secretKey: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
  localAddress: '10.0.0.2/32',
  peerPublicKey: 'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=',
  wgAllowedIPs: wgAllowedIPs,
);

void main() {
  group('R2-10 strict DNS literals', () {
    test('invalid IPv6 shapes rejected', () {
      expect(validTunDns('abcd:ef'), isNull);
      expect(validTunDns(':::'), isNull);
      expect(validTunDns('1:2:3'), isNull);
      expect(validTunDns('12345::1'), isNull);
      expect(validTunDns('::ffff:999.1.1.1'), isNull);
      expect(validTunDns('2606:4700:4700::1111'), '2606:4700:4700::1111');
      expect(validTunDns('::1'), '::1');
      expect(validTunDns('1:2:3:4:5:6:7:8'), '1:2:3:4:5:6:7:8');
      expect(isValidIpv6Literal('fe80::1%eth0'), isFalse);
    });
    test('native validators parse, not pattern-match', () {
      expect(
        _read('$_kt/XrayVpnService.kt'),
        contains('InetAddress.getByName'),
      );
      expect(
        _read('$_kt/LanternVpnService.kt'),
        contains('InetAddress.getByName'),
      );
    });
  });

  group('R2-9 bridge allowedIPs', () {
    test('CIDR validation', () {
      expect(isValidCidr('10.0.0.0/8'), isTrue);
      expect(isValidCidr('::/0'), isTrue);
      expect(isValidCidr('10.0.0.0/33'), isFalse);
      expect(isValidCidr('junk/8'), isFalse);
      expect(isValidCidr('10.0.0.1'), isFalse);
    });
    test('v6-only allowedIPs routes no v4', () {
      final cfg = buildBridgeConfig(
        _wg(wgAllowedIPs: 'fd00::/8'),
        ipv6Route: true,
      );
      final inbound = (cfg['inbounds'] as List).single as Map;
      expect(inbound['route_address'], contains('fd00::/8'));
      expect(inbound['route_address'], isNot(contains('0.0.0.0/0')));
    });
    test('invalid allowedIPs is a named config error', () {
      expect(
        bridgeConfigError(_wg(wgAllowedIPs: 'not-a-cidr')),
        contains('invalid'),
      );
    });
  });

  group('R2-8/R2-23 proof stamps', () {
    test('UR proof bar is settle + both-way volume', () {
      final ur = _read('lib/urnetwork/ur_engine_controller.dart');
      expect(ur, contains('proofDownBytes = 131072'));
      expect(ur, contains('proofUpBytes = 8192'));
      expect(ur, isNot(contains('_state.upBytes > _proofBaseUp!')));
    });
    test('failed Mozilla test stamps unconfirmed evidence', () {
      final t = ConnectionTest.failed(DateTime(2026, 12, 17));
      expect(t.ok, isFalse);
      expect(t.at, DateTime(2026, 12, 17));
      expect(
        _read('lib/core/core_controller.dart'),
        contains('ConnectionTest.failed'),
      );
    });
  });

  group('race/arbitration source locks', () {
    test('R2-1 claim before refresh, token-scoped teardown', () {
      final a = _read('lib/aether/aether_controller.dart');
      final claim = a.indexOf('// 2205r3 (R2-1): claim FIRST');
      final refresh = a.indexOf('await refresh();', claim);
      expect(claim, greaterThan(0));
      expect(a.indexOf('_busyToken = busyToken;', claim), lessThan(refresh));
      expect(a, contains('_teardown(token: busyToken)'));
      // R2-7 expiry never confirms.
      expect(a, contains('expiry NEVER confirms'));
    });
    test('R2-2/R2-3 sidecar ownership + strict confirm', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('claim ownership before start'));
      expect(c, contains('stateStrict'));
      expect(c, isNot(contains('await _deleteSidecarConfigs();')));
      final s = _read('lib/xray/sidecar_platform.dart');
      expect(s, contains('e is TimeoutException'));
      expect(s, contains("m['running'] is! bool"));
    });
    test('R2-4/R2-6 Mozilla stop + donor + disconnectMode bool', () {
      final shell = _read('lib/ui/ember/ember_shell.dart');
      expect(shell, contains('final fresh = await core.refreshFresh();'));
      expect(shell, contains('return stopped;'));
      final boot = _read('lib/ui/ember/mozilla_bootstrap.dart');
      expect(boot, contains('Future<bool> _stopDonor()'));
      expect(boot, contains('if (!await _stopDonor())'));
    });
    test('R2-5 start bodies recheck superseded', () {
      for (final f in ['OpenVpnService.kt', 'PsiphonVpnService.kt']) {
        final k = _read('$_kt/$f');
        expect('superseded()'.allMatches(k).length, greaterThan(3), reason: f);
      }
    });
    test('R2-11/R2-12 strict state + cleanup fail-closed', () {
      expect(
        _read('lib/xray/xray_platform.dart'),
        contains("strict && m['running'] is! bool"),
      );
      expect(
        _read('lib/xray/xray_controller.dart'),
        contains('if (freshRunning == false)'),
      );
    });
    test('R2-13/R2-14/R2-21 supervision, proof budget, Lab journal', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('helperOwned'));
      expect(c, contains('remainingMs.clamp(1000, 8000)'));
      expect(c, contains('Lab Zapret stop failed'));
      // 2207 N4: shared supervision arm, label-built word.
      expect(c, contains("label: 'DNSCrypt proxy'"));
      expect(c, contains("'\$label restart failed:"));
    });
    test('R2-15/R2-16 identity + reap fail-closed', () {
      final k = _read('$_kt/SubprocessCore.kt');
      expect(k, contains('no pid = no identity'));
      expect(k, contains('alive-or-unreadable'));
      expect(k, contains('if (!tcpProbe && udpPortBound())'));
    });
    test('R2-17 setOn family bounded', () {
      for (final f in [
        'lib/xray/xray_platform.dart',
        'lib/psiphon/psiphon_platform.dart',
        'lib/lantern/lantern_platform.dart',
        'lib/openvpn/openvpn_platform.dart',
        'lib/urnetwork/ur_platform.dart',
        'lib/aether/aether_platform.dart',
      ]) {
        expect(_read(f), contains('.timeout('), reason: f);
      }
    });
    test('R2-18/R2-22 ladder deadline + bounded pools', () {
      final a = _read('$_kt/AetherCore.kt');
      expect(a, contains('rungDeadline'));
      expect(a, contains('deadlineMs'));
      final m = _read('$_kt/MainActivity.kt');
      expect(m, contains('ArrayBlockingQueue(32)'));
      expect(m, isNot(contains('newCachedThreadPool')));
    });
    test('R2-19/R2-20 psiphon gen + lantern verdict tag', () {
      final p = _read('lib/psiphon/psiphon_controller.dart');
      final record = p.indexOf('await _recordWinner(state.method);');
      final proven = p.indexOf('trafficProven = true;', record);
      expect(record, greaterThan(0));
      expect(proven, greaterThan(record));
      final l = _read('$_kt/LanternVpnService.kt');
      expect(l, contains(r'"error|${verdictTag(tag)}|Adding'));
      expect(l, contains('131_072'));
    });
  });
}
