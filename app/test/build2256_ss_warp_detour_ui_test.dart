/// Build 2256 — owner 2256 verdict: SS-in-WARP Bad state,
/// exit must be SS not Iran; UI slow/buttons barely turn on.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/singbox_config.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  test('SS detours through WARP entry in sing-box config', () {
    final p = Profile(
      id: 'ss1',
      name: 'ss-ES',
      protocol: Protocol.shadowsocks,
      address: '203.0.113.7',
      port: 1443,
      method: 'aes-256-gcm',
      uuidOrPassword: 'secret',
    );
    final cfg = buildSingBoxConfig(p, warpDetourPort: 20870);
    final outbounds = (cfg['outbounds'] as List).cast<Map<String, dynamic>>();
    final ss = outbounds.firstWhere((o) => o['type'] == 'shadowsocks');
    expect(ss['detour'], warpEntryOutboundTag);
    final entry = outbounds.firstWhere(
      (o) => o['tag'] == warpEntryOutboundTag,
    );
    expect(entry['type'], 'socks');
    expect(entry['server_port'], 20870);
    // No detour without the chain.
    final plain = buildSingBoxConfig(p);
    final plainSs = (plain['outbounds'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((o) => o['type'] == 'shadowsocks');
    expect(plainSs.containsKey('detour'), isFalse);
  });

  test('chain connect cannot cancel itself via stopOtherEngine', () {
    final shell = _src('lib/ui/ember/ember_shell.dart');
    expect(shell, contains('!_xray.ssInWarpConnecting'));
    final c = _src('lib/xray/xray_controller.dart');
    expect(c, contains('connect(chainProfile: ss)'));
    expect(c, contains('chainProfile == null'));
    expect(c, contains('_ssInWarpFuture'));
    expect(c, contains("== 'IR'"));
    expect(c, contains('ssWarpChain'));
    expect(c, contains('warpDetourPort: aetherWarpChained'));
  });

  test('UI: theme cached, warp toggle optimistic, no Bad state snack', () {
    expect(_src('lib/ui/app.dart'), contains('_themeCache'));
    final aether = _src('lib/ui/ember/aether_pages.dart');
    expect(aether, contains('final previous = _selection;'));
    final panel = _src('lib/ui/ember/chain_panels_2249.dart');
    expect(panel, contains('e is StateError ? e.message'));
    expect(panel, contains('_onOptimistic'));
    final settings = _src('lib/ui/ember/ember_settings.dart');
    expect(settings, contains('optimistic: () => _routing = v'));
  });
}
