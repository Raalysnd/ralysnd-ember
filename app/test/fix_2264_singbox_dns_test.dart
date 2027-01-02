// Build 2264 fix lane C regression locks:
// H6 — sing-box-family sidecars (sing-box, Sudoku,
// TrustTunnel) carry a dns section: destination
// resolution detoured through the proxy, the proxy
// server's own hostname bootstrapped locally via
// route.default_domain_resolver (never through itself).
// M15 — Concord's proxy-server-nameserver is the
// bootstrap provider's IP-literal DoH endpoint when one
// is known; an arbitrary bootstrap stays plain.
// Config-shape only; no device proof is claimed here.
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/concord_config.dart';
import 'package:firefox_vpn/xray/singbox_config.dart';
import 'package:firefox_vpn/xray/sudoku_config.dart';
import 'package:firefox_vpn/xray/trusttunnel_config.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

Profile _tuic() => Profile(
  id: 'tuic1',
  protocol: Protocol.tuic,
  name: 'tuic',
  address: 'vpn.example.com',
  port: 443,
  uuidOrPassword: 'uuid-1',
);

Profile _tailscale() => Profile(
  id: 'ts1',
  protocol: Protocol.tailscale,
  name: 'ts',
  address: '',
  port: 0,
  tailscaleAuthKey: 'tskey-test',
);

Profile _sudoku() => Profile(
  id: 'sd1',
  protocol: Protocol.sudoku,
  name: 'sd',
  address: 'vpn.example.com',
  port: 8389,
  uuidOrPassword: 'sudoku-key',
);

Profile _trustTunnel() => Profile(
  id: 'tt1',
  protocol: Protocol.trusttunnel,
  name: 'tt',
  address: 'vpn.example.com',
  port: 443,
  username: 'alice',
  uuidOrPassword: 's3cret',
  sni: 'vpn.example.com',
);

/// The H6 shape every sidecar config must carry.
void _expectSidecarDns(Map<String, dynamic> cfg) {
  final dns = cfg['dns'] as Map<String, dynamic>;
  final servers = (dns['servers'] as List).cast<Map<String, dynamic>>();
  final remote = servers.singleWhere((s) => s['tag'] == 'dns-remote');
  expect(remote['type'], 'udp');
  expect(remote['server'], '8.8.8.8');
  expect(remote['server_port'], 53);
  // Destination resolution rides the proxy — never direct.
  expect(remote['detour'], 'proxy');
  final bootstrap = servers.singleWhere((s) => s['tag'] == 'dns-local-bootstrap');
  expect(bootstrap['type'], 'local');
  // The bootstrap must not detour through the proxy it
  // exists to resolve (connect-time loop).
  expect(bootstrap.containsKey('detour'), isFalse);
  expect(dns['rules'], [
    {'action': 'route', 'server': 'dns-remote'},
  ]);
  expect(dns['final'], 'dns-remote');
  final route = cfg['route'] as Map<String, dynamic>;
  expect(route['final'], 'proxy');
  expect(route['default_domain_resolver'], {'server': 'dns-local-bootstrap'});
}

void main() {
  group('H6 sing-box sidecar DNS', () {
    test('outbound profile (TUIC, hostname server)', () {
      _expectSidecarDns(buildSingBoxConfig(_tuic()));
    });

    test('endpoint profile (Tailscale) detours via the endpoint tag', () {
      final cfg = buildSingBoxConfig(_tailscale());
      expect((cfg['endpoints'] as List).single['tag'], 'proxy');
      _expectSidecarDns(cfg);
    });

    test('Sudoku sidecar', () {
      _expectSidecarDns(buildSudokuConfig(_sudoku()));
    });

    test('TrustTunnel sidecar keeps its monitoring silencer', () {
      final cfg = buildTrustTunnelConfig(_trustTunnel());
      _expectSidecarDns(cfg);
      expect(cfg['experimental'], {
        'monitoring': {'interval': '24h'},
      });
    });

    test('shared section is identical across the three builders', () {
      expect(
        buildSingBoxConfig(_tuic())['dns'],
        buildSudokuConfig(_sudoku())['dns'],
      );
      expect(
        buildSudokuConfig(_sudoku())['dns'],
        buildTrustTunnelConfig(_trustTunnel())['dns'],
      );
    });
  });

  group('M15 Concord bootstrap DoH', () {
    test('default bootstrap: proxy server name resolves over DoH', () {
      final o = buildConcordOverlay();
      final dns = o['dns'] as Map;
      expect(dns['default-nameserver'], ['1.1.1.1']);
      expect(dns['proxy-server-nameserver'], ['https://1.1.1.1/dns-query']);
    });

    test('known providers map to their IP-literal DoH endpoint', () {
      for (final entry in {
        '1.0.0.1': 'https://1.1.1.1/dns-query',
        '8.8.8.8': 'https://8.8.8.8/dns-query',
        '8.8.4.4': 'https://8.8.8.8/dns-query',
        '9.9.9.9': 'https://9.9.9.9/dns-query',
        '149.112.112.112': 'https://9.9.9.9/dns-query',
      }.entries) {
        final dns = buildConcordOverlay(localDns: entry.key)['dns'] as Map;
        expect(dns['default-nameserver'], [entry.key], reason: entry.key);
        expect(dns['proxy-server-nameserver'], [
          entry.value,
        ], reason: entry.key);
      }
    });

    test('arbitrary bootstrap stays plain (no invented DoH service)', () {
      for (final local in ['192.168.1.1', '127.0.0.1', '203.0.113.53']) {
        final dns = buildConcordOverlay(localDns: local)['dns'] as Map;
        expect(dns['proxy-server-nameserver'], [local], reason: local);
      }
    });

    test('YAML and overlay agree on the proxy-server-nameserver', () {
      final p = Profile(
        id: 'v1',
        protocol: Protocol.vless,
        name: 'v',
        address: 'vpn.example.com',
        port: 443,
        uuidOrPassword: 'uuid-1',
      );
      final yaml = buildConcordConfig(p, localDns: '1.1.1.1');
      expect(yaml, contains('proxy-server-nameserver:'));
      expect(yaml, contains('"https://1.1.1.1/dns-query"'));
      expect(yaml, contains('default-nameserver: ["1.1.1.1"]'));
    });
  });
}
