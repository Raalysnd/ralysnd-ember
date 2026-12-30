/// Build 2249 — WG exit chain, SS inside WARP, engine-page
/// reorganization (owner orders 2026-12-26).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  test('version pin 2249 (superseded by 2250, decade prefix)', () {
    // 2249 pinned '+2249' exactly; 2250 relaxed it to the
    // decade prefix '+225' so 2250–2259 bumps need no
    // re-pin. 2260 rolls the decade: same shape, '+226'
    // covers 2260–2269.
    expect(_src('pubspec.yaml'), contains('+226'));
  });

  test('WG hop eligible, AWG refused, WG target still refused', () {
    final detour = _src('lib/xray/detour.dart');
    expect(detour, contains('bool detourHopEligible'));
    expect(detour, contains('p.awgJc.isEmpty'));
    // Target eligibility unchanged: WG cannot ride a detour.
    expect(detour, contains('p.protocol != Protocol.wireguard'));
  });

  test('chain panels on engine pages, not Settings', () {
    expect(
      _src('lib/ui/ember/wireguard_pages.dart'),
      contains('WgExitChainPanel'),
    );
    // 2258: SS-in-WARP panel removed by owner order.
    expect(
      _src('lib/ui/ember/aether_pages.dart'),
      isNot(contains('WarpSsChainPanel')),
    );
    final settings = _src('lib/ui/ember/ember_settings.dart');
    expect(settings, isNot(contains('Features2247Panel(xray')));
    expect(settings, isNot(contains('IranFeatures2147Panel(xray')));
    final home = _src('lib/ui/ember/ember_home.dart');
    expect(home, contains('Features2247Panel(xray: xray)'));
    expect(home, contains('IranFeatures2147Panel(xray: xray)'));
  });

  test('WG panel stays; SS-in-WARP panel gone (2258)', () {
    final panel = _src('lib/ui/ember/chain_panels_2249.dart');
    expect(panel, contains('WgExitChainPanel'));
    expect(panel, contains("setChainOverlay(on ? 'warp' : 'none')"));
    expect(panel, isNot(contains('WarpSsChainPanel')));
    expect(panel, isNot(contains('sortSsByPing')));
  });

  test('Concord does not swallow an armed WARP chain', () {
    final c = _src('lib/xray/xray_controller.dart');
    expect(c, contains("settings.chainOverlay == 'warp'"));
    expect(c, contains('detourHopEligible(h)'));
  });
}
