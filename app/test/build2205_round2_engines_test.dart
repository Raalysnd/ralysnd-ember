// Build 2205 round-2 engines lane regression locks:
// rescan2205-engines partials + N1-N18. Behavioural tests
// for the pure Dart pieces; source locks for the native
// generation/lane contracts (established suite style).
// Device proof is NOT claimed here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/lantern/lantern_controller.dart';
import 'package:firefox_vpn/xray/bridge_config.dart';
import 'package:firefox_vpn/xray/concord_config.dart';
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
  group('N11 validTunDns', () {
    test('accepts literals, rejects free text', () {
      expect(validTunDns('1.1.1.1'), '1.1.1.1');
      expect(validTunDns(' 9.9.9.9 , 8.8.8.8 '), '9.9.9.9');
      expect(validTunDns('2606:4700:4700::1111'), '2606:4700:4700::1111');
      expect(validTunDns('https://dns.example/dns-query'), isNull);
      expect(validTunDns('dns.example'), isNull);
      expect(validTunDns('999.1.1.1'), isNull);
      expect(validTunDns(''), isNull);
      expect(validTunDns(null), isNull);
    });
  });

  group('N10 bridge DNS transport + routes', () {
    test('DoH stays DoH, detoured, with bootstrap', () {
      final servers = bridgeDnsServersFor(
        'https://cloudflare-dns.com/dns-query',
        'wg-out',
      );
      final main = servers.first;
      expect(main['type'], 'https');
      expect(main['detour'], 'wg-out');
      expect(main['domain_resolver'], 'dns-bootstrap');
      expect(servers.last['tag'], 'dns-bootstrap');
    });
    test('DoT stays tls; plain stays udp; junk falls back', () {
      expect(bridgeDnsServersFor('tls://1.1.1.1', 'x').first['type'], 'tls');
      expect(bridgeDnsServersFor('8.8.8.8', 'x').first['type'], 'udp');
      expect(bridgeDnsServersFor('fakedns', 'x').first['server'], '8.8.8.8');
    });
    test('ipv6 off: captured and rejected, not routed', () {
      final cfg = buildBridgeConfig(_wg(), ipv6Route: false);
      final rules = (cfg['route'] as Map)['rules'] as List;
      expect(
        rules.any(
          (r) => r is Map && r['action'] == 'reject' && r['ip_version'] == 6,
        ),
        isTrue,
      );
    });
    test('split allowedIPs shape the TUN routes', () {
      final cfg = buildBridgeConfig(
        _wg(wgAllowedIPs: '10.0.0.0/8'),
        ipv6Route: true,
      );
      final inbound = (cfg['inbounds'] as List).single as Map;
      expect(inbound['route_address'], contains('10.0.0.0/8'));
      expect(inbound['route_address'], isNot(contains('0.0.0.0/0')));
    });
  });

  group('N16 Concord DNS IPv6/fragment', () {
    test('bare v6 resolver bracketed, fragment replaced', () {
      final yaml = buildConcordConfig(
        _wg(),
        dnsServers: ['2606:4700:4700::1111', 'https://dns.example/q#old'],
        localDns: '2606:4700:4700::1001',
      );
      expect(yaml, contains('[2606:4700:4700::1111]#ember'));
      expect(yaml, contains('https://dns.example/q#ember'));
      expect(yaml, isNot(contains('#old')));
      expect(yaml, contains('[2606:4700:4700::1001]'));
    });
  });

  group('N18 Lantern verdict tag encoding', () {
    test('encoded tag with pipe still matches', () {
      final encoded = Uri.encodeQueryComponent('priv|ate');
      expect(lanternVerdictOkFor('ok|$encoded|123', 'priv|ate'), isTrue);
      expect(lanternVerdictOkFor('ok|$encoded|123', 'other'), isFalse);
    });
  });

  group('native generation-at-receipt locks (1/N1/N4/N6)', () {
    test('every core bumps at receipt, stop yields to newer claim', () {
      for (final f in [
        'SubprocessCore.kt',
        'ConcordCore.kt',
        'AetherCore.kt',
        'EmberWarpCore.kt',
        'SenpaiCore.kt',
      ]) {
        final k = _read('$_kt/$f');
        expect(k, contains('noteStopIntent'), reason: f);
        expect(k, contains('stopGen'), reason: f);
      }
    });
    test('queued service starts cannot resurrect (N1)', () {
      for (final f in [
        'LanternVpnService.kt',
        'OpenVpnService.kt',
        'PsiphonVpnService.kt',
      ]) {
        final k = _read('$_kt/$f');
        expect(k, contains('startGen'), reason: f);
      }
    });
    test('MASQUE per-SNI slice (N14)', () {
      final k = _read('$_kt/AetherCore.kt');
      expect(k, contains('sniSliceMs'));
    });
    test('sidecar identity fail-closed (36)', () {
      final k = _read('$_kt/SubprocessCore.kt');
      expect(k, contains('udpPortBound()'));
    });
  });

  group('Dart arbitration locks (N2/4/5/9/N3)', () {
    test('disconnects return confirmed bool', () {
      for (final f in [
        'lib/lantern/lantern_controller.dart',
        'lib/psiphon/psiphon_controller.dart',
        'lib/openvpn/openvpn_controller.dart',
        'lib/urnetwork/ur_engine_controller.dart',
        'lib/aether/aether_controller.dart',
        'lib/xray/xray_controller.dart',
      ]) {
        expect(_read(f), contains('Future<bool> disconnect('), reason: f);
      }
    });
    test('proof needs real bytes after settle (N7/N8)', () {
      final k = _read('$_kt/LanternVpnService.kt');
      // 2205r3 (R2-8): proof bar raised both-ways.
      expect(k, contains('131_072'));
      expect(k, contains('switchSeq'));
      final ur = _read('lib/urnetwork/ur_engine_controller.dart');
      expect(ur, contains('proofDownBytes = 131072'));
    });
    test('sidecar stop owned-only + confirmed (34/N15)', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('Future<bool> _stopSidecars()'));
      expect(c, contains('did not confirm its stop'));
    });
    test('supervision time-based, aux supervised (37/N9)', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('superviseDue'));
      // PIN UPDATED 2208r3: 2208r2 A5/F1 unified the
      // per-helper tick counters into the supervision-
      // owned _helperUnreadyTicks map (an overlapping
      // tick could overwrite a newer count with its
      // stale caller-assigned one) — both aux helpers
      // still supervise through _superviseHelper with
      // their own tags, two unready checks to restart.
      expect(c, contains('_helperUnreadyTicks'));
      expect(c, contains("tag: 'dnscrypt'"));
      expect(c, contains("tag: 'zapret'"));
      expect('_superviseHelper('.allMatches(c).length, greaterThanOrEqualTo(2));
    });
  });
}
