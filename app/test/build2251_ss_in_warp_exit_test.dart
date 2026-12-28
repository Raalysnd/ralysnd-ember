/// Build 2251 — owner verdict: SS-in-WARP exit was always
/// the WARP country (Germany), never the Shadowsocks exit.
/// Locks: generated config dials SS through WARP with SS
/// as final exit, latest chain choice wins (no silent
/// refusal leaving the overlay armed), panel has its own
/// connect, exit proof flags a WARP-country exit.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  test('version pin 2251', () {
    expect(_src('pubspec.yaml'), contains('+2255'));
  });

  test('generated SS-in-WARP config: SS exit, WARP first hop', () {
    final ss = Profile(
      id: 'ss1',
      name: 'ss',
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
    // Default route = first outbound = the SS profile.
    expect(outbounds.first['protocol'], 'shadowsocks');
    expect(outbounds.first['tag'], 'proxy');
    // SS dials THROUGH the WARP underlay.
    final stream =
        (outbounds.first['streamSettings'] as Map).cast<String, dynamic>();
    final sockopt = (stream['sockopt'] as Map).cast<String, dynamic>();
    expect(sockopt['dialerProxy'], warpUnderlayTag);
    // No overlay shape: nothing retagged ember-exit, no
    // WARP SOCKS wearing the proxy tag.
    expect(outbounds.any((o) => o['tag'] == chainExitTag), isFalse);
    // WARP core egress returns to direct exit-node only.
    final rules = ((config['routing'] as Map)['rules'] as List)
        .cast<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
    final secondary = rules.firstWhere(
      (r) => (r['inboundTag'] as List?)?.contains(warpSecondaryTag) ?? false,
    );
    expect(secondary['outboundTag'], warpExitTag);
  });

  test('exit proof flags WARP-country exit, passes SS country', () {
    expect(
      ssChainExitIsWarpCountry(
        sessionUnderlay: 'warp',
        shadowsocks: true,
        exitCountryCode: 'DE',
        warpCountrySelection: 'DE',
      ),
      isTrue,
    );
    expect(
      ssChainExitIsWarpCountry(
        sessionUnderlay: 'warp',
        shadowsocks: true,
        exitCountryCode: 'NL',
        warpCountrySelection: 'DE',
      ),
      isFalse,
    );
    expect(
      ssChainExitIsWarpCountry(
        sessionUnderlay: '',
        shadowsocks: true,
        exitCountryCode: 'DE',
        warpCountrySelection: 'DE',
      ),
      isFalse,
    );
  });

  test('latest chain choice wins, no silent refusal', () {
    final c = _src('lib/xray/xray_controller.dart');
    expect(c, contains("settings.chainOverlay = 'none';"));
    expect(c, contains("settings.underlay = 'none';"));
    expect(c, isNot(contains('The EmberWarp underlay was not set')));
    expect(c, isNot(contains('The WARP exit leg was not set')));
    expect(c, contains('ssChainExitWarning'));
  });

  test('SS panel has its own connect, not plain WARP', () {
    final panel = _src('lib/ui/ember/chain_panels_2249.dart');
    expect(panel, contains('Connect SS inside WARP'));
    // Build 2253: the panel rides the proof-gated chain
    // connect (which arms the underlay itself).
    expect(panel, contains('await xray.connectSsInWarp();'));
    expect(panel, contains('ssChainExitWarning'));
  });
}
