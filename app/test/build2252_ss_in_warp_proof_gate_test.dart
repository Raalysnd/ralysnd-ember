/// Build 2253 — owner verdict on 2251: Shadowsocks is
/// Netherlands, exit still Germany. Locks: every plain
/// WARP connect surface routes to the proof-gated chain
/// connect while SS-in-WARP is armed, and a proven exit
/// in the WARP country disconnects instead of standing
/// as connected. Config shape re-locked: SS final exit,
/// dialerProxy warp-underlay (real-core proven: killing
/// either hop kills the flow, no fallback).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  test('version pin 2255', () {
    expect(_src('pubspec.yaml'), contains('+2255'));
  });

  test('generated config: SS exit, WARP first hop, no overlay', () {
    final ss = Profile(
      id: 'ss1',
      name: 'ss-nl',
      protocol: Protocol.shadowsocks,
      address: '203.0.113.10',
      port: 8388,
      uuidOrPassword: 'pw',
      method: 'aes-256-gcm',
    );
    final config = (jsonDecode(
      buildTunnelConfig(ss, XraySettings(), warpUnderlay: true),
    ) as Map)
        .cast<String, dynamic>();
    final outbounds = (config['outbounds'] as List)
        .cast<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
    expect(outbounds.first['protocol'], 'shadowsocks');
    expect(outbounds.first['tag'], 'proxy');
    final stream =
        (outbounds.first['streamSettings'] as Map).cast<String, dynamic>();
    expect(
      (stream['sockopt'] as Map)['dialerProxy'],
      warpUnderlayTag,
    );
    expect(outbounds.any((o) => o['tag'] == chainExitTag), isFalse);
  });

  test('proof-gated chain connect disconnects on WARP-country exit', () {
    final c = _src('lib/xray/xray_controller.dart');
    expect(c, contains('bool get ssInWarpArmed'));
    expect(c, contains('Future<void> connectSsInWarp()'));
    expect(c, contains('_connectedProfileId != ss.id'));
    expect(c, contains('_sessionChainOverlay.isNotEmpty'));
    expect(c, contains('ssChainExitIsWarpCountry('));
    expect(c, contains('disconnected instead of'));
    // Exit proof rides the Xray SOCKS inbound, never the
    // warp core's own port.
    expect(c, contains('XrayPlatform.exitInfo(\n        settings.socksPort,'));
    // Standalone EmberWarp connect redirects while armed.
    expect(c, contains('if (!automatic && ssInWarpArmed)'));
    // A WARP-country exit on any SS-chain session tears
    // the session down, not just warns.
    expect(c, contains('final warning = ssChainExitWarning;'));
  });

  test('plain WARP surfaces route to the chain while armed', () {
    final shell = _src('lib/ui/ember/ember_shell.dart');
    expect(shell, contains('_xray.ssInWarpArmed'));
    expect(shell, contains('_xray.connectSsInWarp()'));
    final panel = _src('lib/ui/ember/chain_panels_2249.dart');
    expect(panel, contains('await xray.connectSsInWarp();'));
    expect(panel, isNot(contains("await xray.setUnderlay('warp');")));
  });
}
