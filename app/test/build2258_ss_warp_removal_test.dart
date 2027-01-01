/// Build 2258 — Shadowsocks-inside-WARP REMOVED (owner
/// order). Regression locks: the SS+WARP combo is blocked
/// at every surface, the upgrade migration neutralizes
/// armed settings and reaps a stored chain session, and
/// plain WARP / WARP-country / WG exit chain / plain SS /
/// generic non-SS WARP underlay / sing-box sidecar stay.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/ui/ember/chain_builder_page.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/singbox_config.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String p) => File(p).readAsStringSync();

Profile _ss() => Profile(
  id: 'ss1',
  name: 'ss',
  protocol: Protocol.shadowsocks,
  address: 'example.com',
  port: 443,
  uuidOrPassword: 'pw',
  method: 'aes-128-gcm',
);

Profile _vless() => Profile(
  id: 'v1',
  name: 'v',
  protocol: Protocol.vless,
  address: 'example.com',
  port: 443,
  uuidOrPassword: 'b831381d-6324-4d53-ad4f-8cda48b30811',
  security: 'tls',
  sni: 'example.com',
);

void main() {
  test('pubspec is 2.2.0+2263', () {
    expect(_src('pubspec.yaml'), contains('version: 2.2.0+2263'));
    expect(_src('lib/app_info.dart'), contains("defaultValue: '2263'"));
  });

  group('combo block + migration decision', () {
    test('only SS + warp underlay is blocked', () {
      expect(ssWarpComboBlocked(underlay: 'warp', shadowsocks: true), isTrue);
      expect(ssWarpComboBlocked(underlay: 'warp', shadowsocks: false), isFalse);
      expect(
        ssWarpComboBlocked(underlay: 'psiphon', shadowsocks: true),
        isFalse,
      );
      expect(ssWarpComboBlocked(underlay: 'none', shadowsocks: true), isFalse);
    });

    test('armed settings neutralize, others untouched', () {
      expect(
        migratedUnderlay2258(underlay: 'warp', selectedIsShadowsocks: true),
        'none',
      );
      expect(
        migratedUnderlay2258(underlay: 'warp', selectedIsShadowsocks: false),
        'warp',
      );
      expect(
        migratedUnderlay2258(underlay: 'psiphon', selectedIsShadowsocks: true),
        'psiphon',
      );
    });

    test('chain builder refuses SS+warp/psiphon, allows VLESS+warp (2259 H1)', () {
      final pool = [_ss(), _vless()];
      expect(
        validateChainEntry(
          name: 'c',
          underlay: 'warp',
          profileId: 'ss1',
          profiles: pool,
        ),
        isNotNull,
      );
      expect(
        validateChainEntry(
          name: 'c',
          underlay: 'warp',
          profileId: 'v1',
          profiles: pool,
        ),
        isNull,
      );
      // PIN UPDATED by build 2259 (scan H1): SS+psiphon
      // is refused too — SS ignores dialerProxy under
      // every underlay, not only WARP.
      expect(
        validateChainEntry(
          name: 'c',
          underlay: 'psiphon',
          profileId: 'ss1',
          profiles: pool,
        ),
        isNotNull,
      );
    });
  });

  group('kept shapes still build', () {
    test('generic WARP underlay for non-SS (VLESS) unchanged', () {
      final c = jsonDecode(
        buildTunnelConfig(_vless(), XraySettings(), warpUnderlay: true),
      ) as Map<String, dynamic>;
      final tags = (c['outbounds'] as List)
          .map((o) => (o as Map)['tag'])
          .toList();
      expect(tags, contains(warpUnderlayTag));
      expect(tags, contains(warpExitTag));
    });

    test('plain SS config has no WARP leg', () {
      final c = jsonDecode(
        buildTunnelConfig(_ss(), XraySettings()),
      ) as Map<String, dynamic>;
      final tags = (c['outbounds'] as List)
          .map((o) => (o as Map)['tag'])
          .toList();
      expect(tags, isNot(contains(warpUnderlayTag)));
      expect(tags, contains('proxy'));
    });

    test('sing-box sidecar SS has no warp detour', () {
      final c = buildSingBoxConfig(_ss());
      final outs = (c['outbounds'] as List).cast<Map<String, dynamic>>();
      expect(outs.single['type'], 'shadowsocks');
      expect(outs.single.containsKey('detour'), isFalse);
    });
  });

  group('removal pins', () {
    test('no SS-in-WARP surface remains in lib', () {
      final lib = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .map((f) => f.readAsStringSync())
          .join('\n');
      for (final gone in [
        'connectSsInWarp',
        'WarpSsChainPanel',
        'ssInWarpArmed',
        'ssInWarpSession',
        'chainProxyOnly',
        'startChainProxyOnly',
        'warpDetourPort',
        'aetherWarpUnderlay',
        'sortSsByPing',
      ]) {
        expect(lib, isNot(contains(gone)), reason: gone);
      }
    });

    test('migration + reap + connect-funnel block are wired', () {
      final c = _src('lib/xray/xray_controller.dart');
      expect(c, contains('_legacySsWarpSession'));
      expect(c, contains('legacySsWarpSessionReaped2258'));
      expect(c, contains('migratedUnderlay2258'));
      // Connect funnel refuses SS+warp/entry, never dials.
      expect(c, contains('settings.exitNeverDialedDirect'));
      // PIN UPDATED by build 2259 (scan H1): the funnel
      // refusal now covers every chain entry.
      expect(c, contains('connect is refused instead of'));
      // setUnderlay + select guards.
      expect(c, contains('ssWarpComboBlocked('));
      final shell = _src('lib/ui/ember/ember_shell.dart');
      // Plain WARP power is controller.connect() only.
      expect(shell, contains('await controller.connect();'));
      expect(shell, contains('return _warp.connected;'));
      // WG exit chain panel kept.
      expect(
        _src('lib/ui/ember/chain_panels_2249.dart'),
        contains('WgExitChainPanel'),
      );
      // Build 2258 (scan M9): Aether settled-idle poll
      // stretch, same policy as Xray/Lantern.
      final aether = _src('lib/aether/aether_controller.dart');
      expect(aether, contains('settledSessionPollPeriod('));
      // PIN UPDATED by build 2259 (Low): settled also
      // requires a proven exit.
      expect(aether, contains('!exitUnverified'));
      expect(aether, contains('aetherTraceProvesWarp(exitTrace)'));
      // WARP-country card kept.
      expect(
        _src('lib/ui/ember/aether_pages.dart'),
        contains('_WarpCountryCard'),
      );
    });
  });
}
