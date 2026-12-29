/// Build 2254 — SS-inside-WARP fix (delta study
/// ss-in-warp-delta-2254.md). Root causes: (1) the chain
/// entry was the EmberWarp core looping back via
/// --upstream into Xray's secondary inbound/exit-node,
/// never ready on the owner's phone, while the WARP that
/// connects is Aether cfwarp SOCKS 20870; (2) the shell
/// switched the user to V2Ray (mode=1).
/// Fix, faithful to sing-box detour / mihomo
/// dialer-proxy: entry = Aether WARP proxy-only 20870,
/// landing SS outbound dialerProxy -> that SOCKS, no
/// EmberWarp spawn/--upstream/secondary/exit-node for
/// the SS chain, user stays in WARP mode, disconnect
/// stops both legs, proof gate kept.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String p) => File(p).readAsStringSync();

Profile _ss() => Profile(
  id: 'ss1',
  name: 'ss-nl',
  protocol: Protocol.shadowsocks,
  address: '203.0.113.10',
  port: 8388,
  uuidOrPassword: 'pw',
  method: 'aes-256-gcm',
);

Map<String, dynamic> _cfg(String json) =>
    (jsonDecode(json) as Map).cast<String, dynamic>();

List<Map<String, dynamic>> _outbounds(Map<String, dynamic> c) =>
    (c['outbounds'] as List)
        .cast<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();

void main() {
  test('version pin 2256', () {
    expect(_src('pubspec.yaml'), contains('+2257'));
  });

  test('SS chain config: SS exit dials through Aether 20870, '
      'no secondary, no exit-node, no overlay', () {
    final config = _cfg(
      buildTunnelConfig(_ss(), XraySettings(), aetherWarpUnderlay: true),
    );
    final outbounds = _outbounds(config);
    // Landing node first = the address the site sees.
    expect(outbounds.first['protocol'], 'shadowsocks');
    expect(outbounds.first['tag'], 'proxy');
    final stream = (outbounds.first['streamSettings'] as Map)
        .cast<String, dynamic>();
    expect((stream['sockopt'] as Map)['dialerProxy'], warpUnderlayTag);
    // Entry hop = Aether cfwarp SOCKS 20870, not EmberWarp 20850.
    final entry = outbounds.firstWhere((o) => o['tag'] == warpUnderlayTag);
    expect(entry['protocol'], 'socks');
    expect((entry['settings'] as Map)['address'], '127.0.0.1');
    expect((entry['settings'] as Map)['port'], 20870);
    expect(aetherWarpSocksPort, 20870);
    // No return loop at all.
    expect(outbounds.any((o) => o['tag'] == warpExitTag), isFalse);
    expect(outbounds.any((o) => o['tag'] == chainExitTag), isFalse);
    final inbounds = (config['inbounds'] as List)
        .cast<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
    expect(inbounds.any((i) => i['tag'] == warpSecondaryTag), isFalse);
    final rules = ((config['routing'] as Map)['rules'] as List)
        .cast<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
    expect(
      rules.any(
        (r) => (r['inboundTag'] as List?)?.contains(warpSecondaryTag) ?? false,
      ),
      isFalse,
    );
  });

  test('aether entry wins even if warpUnderlay also passed', () {
    final config = _cfg(
      buildTunnelConfig(
        _ss(),
        XraySettings(),
        warpUnderlay: true,
        aetherWarpUnderlay: true,
      ),
    );
    final outbounds = _outbounds(config);
    final entry = outbounds.firstWhere((o) => o['tag'] == warpUnderlayTag);
    expect((entry['settings'] as Map)['port'], 20870);
    expect(outbounds.any((o) => o['tag'] == warpExitTag), isFalse);
  });

  test('regression: generic EmberWarp underlay unchanged '
      '(20850 + secondary + exit-node)', () {
    final vless = Profile(
      id: 'v1',
      name: 'v',
      protocol: Protocol.vless,
      address: '203.0.113.20',
      port: 443,
      uuidOrPassword: '00000000-0000-4000-8000-000000000001',
    );
    final config = _cfg(
      buildTunnelConfig(vless, XraySettings(), warpUnderlay: true),
    );
    final outbounds = _outbounds(config);
    final entry = outbounds.firstWhere((o) => o['tag'] == warpUnderlayTag);
    expect((entry['settings'] as Map)['port'], 20850);
    expect(outbounds.any((o) => o['tag'] == warpExitTag), isTrue);
    final inbounds = (config['inbounds'] as List)
        .cast<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
    expect(inbounds.any((i) => i['tag'] == warpSecondaryTag), isTrue);
  });

  test('regression: plain SS and WireGuard configs carry '
      'no WARP entry', () {
    final plain = _cfg(buildTunnelConfig(_ss(), XraySettings()));
    expect(_outbounds(plain).any((o) => o['tag'] == warpUnderlayTag), isFalse);
    final wg = Profile(
      id: 'wg1',
      name: 'wg',
      protocol: Protocol.wireguard,
      address: '203.0.113.30',
      port: 51820,
      uuidOrPassword: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
      publicKey: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
    );
    final wgCfg = _cfg(buildTunnelConfig(wg, XraySettings()));
    expect(_outbounds(wgCfg).any((o) => o['tag'] == warpUnderlayTag), isFalse);
    expect(_outbounds(wgCfg).first['protocol'], 'wireguard');
  });

  test('controller: SS chain starts Aether, never EmberWarp '
      'spawn/upstream; proof gate kept', () {
    final c = _src('lib/xray/xray_controller.dart');
    expect(
      c,
      contains(
        'aetherWarpChained = ssWarpChain;',
      ),
    );
    expect(c, contains('startAetherWarpProxy'));
    expect(c, contains('aetherWarpUnderlay: aetherWarpChained'));
    expect(c, contains('(warpChained && !aetherWarpChained) || warpOverlayOn'));
    // Proof gate: WARP-country exit disconnects + errors.
    expect(c, contains('ssChainExitIsWarpCountry('));
    expect(c, contains('!_sessionAetherWarp'));
    expect(c, contains('The SS leg is NOT proven'));
    // Rotations/hot-swap keep the Aether shape.
    expect(c, contains('aetherWarpUnderlay: _sessionAetherWarp'));
    // Disconnect stops both legs; entry death tears down.
    expect(c, contains('endingAetherWarp'));
    expect(c, contains('stopAetherWarpProxy'));
    expect(c, contains('the Aether WARP '));
  });

  test('aether: proxy-only start keeps running, peer kept, '
      'stop is engine-only', () {
    final a = _src('lib/aether/aether_controller.dart');
    expect(a, contains('Future<void> startChainProxyOnly()'));
    expect(a, contains('chainProxyOnly = true;'));
    // Country picker peer drives the entry: no clearPeer
    // in the chain start (scanEndpoints keeps its own).
    final start = a.substring(
      a.indexOf('Future<void> startChainProxyOnly()'),
      a.indexOf('Future<bool> stopChainProxyOnly('),
    );
    expect(start, isNot(contains('clearPeer')));
    expect(start, contains('AetherPlatform.start(slot, options)'));
    expect(start, contains('_awaitEngineConnected'));
    final stop = a.substring(a.indexOf('Future<bool> stopChainProxyOnly('));
    expect(stop, contains('AetherPlatform.stop(slot)'));
    // 2257 (A-M5): engine-only stop, except an entry
    // converted from a plain WARP TUN restores that TUN.
    expect(stop, contains('_chainConvertedFromTun'));
    expect(stop, contains('on: true'));
  });

  test('shell: no mode switch to V2Ray, WARP shows chain, '
      'power stops both legs', () {
    final shell = _src('lib/ui/ember/ember_shell.dart');
    final toggle = shell.substring(
      shell.indexOf('Future<void> _toggleAether('),
      shell.indexOf('Future<void> _togglePsiphon('),
    );
    expect(toggle, contains('_xray.connectSsInWarp()'));
    expect(toggle, isNot(contains('mode = 1')));
    expect(shell, contains('ssInWarpConnecting) return 6;'));
    expect(shell, contains('_warp.connected || _xray.ssInWarpSession'));
    expect(shell, contains('_xray.startAetherWarpProxy'));
    final panel = _src('lib/ui/ember/chain_panels_2249.dart');
    expect(panel, contains('SS inside WARP — connected'));
    expect(panel, contains('await xray.disconnect();'));
  });
}
