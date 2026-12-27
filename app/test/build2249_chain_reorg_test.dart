/// Build 2249 — WG exit chain, SS inside WARP, engine-page
/// reorganization (owner orders 2026-12-26).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  test('version pin 2249 (superseded by 2250)', () {
    expect(_src('pubspec.yaml'), contains('+225'));
  });

  test('WG hop eligible, AWG refused, WG target still refused', () {
    final detour = _src('lib/xray/detour.dart');
    expect(detour, contains('bool detourHopEligible'));
    expect(detour, contains('p.awgJc.isEmpty'));
    // Target eligibility unchanged: WG cannot ride a detour.
    expect(detour, contains('p.protocol != Protocol.wireguard'));
  });

  test('chain panels on engine pages, not Settings', () {
    expect(_src('lib/ui/ember/wireguard_pages.dart'),
        contains('WgExitChainPanel'));
    expect(_src('lib/ui/ember/aether_pages.dart'),
        contains('WarpSsChainPanel'));
    final settings = _src('lib/ui/ember/ember_settings.dart');
    expect(settings, isNot(contains('Features2247Panel(xray')));
    expect(settings, isNot(contains('IranFeatures2147Panel(xray')));
    final home = _src('lib/ui/ember/ember_home.dart');
    expect(home, contains('Features2247Panel(xray: xray)'));
    expect(home, contains('IranFeatures2147Panel(xray: xray)'));
  });

  test('SS panel arms existing underlay only; WARP connect untouched', () {
    final panel = _src('lib/ui/ember/chain_panels_2249.dart');
    expect(panel, contains("setUnderlay(on ? 'warp' : 'none')"));
    expect(panel, contains("setChainOverlay(on ? 'warp' : 'none')"));
    expect(panel, contains('RoutingPreset.bypassIran'));
    expect(panel, contains('Exit IP: not proven yet'));
  });

  test('Concord does not swallow an armed WARP chain', () {
    final c = _src('lib/xray/xray_controller.dart');
    expect(c, contains("settings.chainOverlay == 'warp'"));
    expect(c, contains('detourHopEligible(h)'));
  });
}
