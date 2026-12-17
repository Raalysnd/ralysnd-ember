/// Build 2205 round 3, security lane: rescan R2-1 (warp
/// secondary inbound noauth) + the same-class loopback
/// SOCKS audit. Pure halves run; native halves are pinned
/// by source assertions where they cannot run on the host.
/// The audit record (every engine, auth or proven-recorded)
/// is ~/workspace/ember-app/rescan2205r3-loopback-audit.md;
/// finding 71 stays a recorded residual, untouched here.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/singbox_config.dart';
import 'package:firefox_vpn/xray/sudoku_config.dart';
import 'package:firefox_vpn/xray/trusttunnel_config.dart';
import 'package:firefox_vpn/xray/warp_args.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

Profile _p() => Profile(
  id: 'p1',
  name: 'p1',
  protocol: Protocol.vless,
  address: 'srv.example.com',
  port: 443,
  uuidOrPassword: '11111111-2222-3333-4444-555555555555',
  security: 'tls',
  sni: 'srv.example.com',
);

XraySettings _authed() {
  final s = XraySettings();
  ensureLocalProxyCredentials(s, random: Random(23));
  return s;
}

Map<String, dynamic> _inbound(Map<String, dynamic> cfg, String tag) =>
    (cfg['inbounds'] as List)
        .cast<Map>()
        .firstWhere((i) => i['tag'] == tag)
        .cast<String, dynamic>();

String _kt(String name) =>
    File('android/app/src/main/kotlin/com/ralysnd/ember/$name')
        .readAsStringSync();

void main() {
  group('R2-1 warp secondary inbound', () {
    test('chain shape: secondary demands the generated login', () {
      final s = _authed();
      final cfg = jsonDecode(
        buildTunnelConfig(_p(), s, warpUnderlay: true),
      ) as Map<String, dynamic>;
      final secondary = _inbound(cfg, warpSecondaryTag);
      expect(secondary['listen'], '127.0.0.1');
      expect(secondary['port'], warpExitPort);
      expect(secondary['settings']['auth'], 'password');
      expect(secondary['settings']['accounts'], [
        {'user': s.inboundAuthUser, 'pass': s.inboundAuthPass},
      ]);
      // Same pair as the main loopback inbound — one login.
      expect(
        _inbound(cfg, 'socks')['settings']['accounts'],
        secondary['settings']['accounts'],
      );
    });

    test('overlay shape: secondary demands the same login', () {
      final s = _authed();
      final cfg = jsonDecode(
        buildTunnelConfig(_p(), s, warpOverlay: true),
      ) as Map<String, dynamic>;
      final secondary = _inbound(cfg, warpSecondaryTag);
      expect(secondary['settings']['auth'], 'password');
      expect(
        (secondary['settings']['accounts'] as List).single['user'],
        s.inboundAuthUser,
      );
    });

    test('LAN pair wins; deliberate auth-off stays noauth', () {
      final lan = XraySettings()
        ..lanShareEnabled = true
        ..lanShareAuth = true
        ..lanShareUser = 'lan'
        ..lanSharePass = 'lanpass';
      ensureLocalProxyCredentials(lan, random: Random(29));
      final cfg = jsonDecode(
        buildTunnelConfig(_p(), lan, warpUnderlay: true),
      ) as Map<String, dynamic>;
      expect(
        (_inbound(cfg, warpSecondaryTag)['settings']['accounts'] as List)
            .single['user'],
        'lan',
      );
      final off = XraySettings()..localProxyAuth = false;
      final cfgOff = jsonDecode(
        buildTunnelConfig(_p(), off, warpUnderlay: true),
      ) as Map<String, dynamic>;
      final secondary = _inbound(cfgOff, warpSecondaryTag);
      expect(secondary['settings']['auth'], 'noauth');
      expect(secondary['settings'], isNot(contains('accounts')));
    });

    test('warp core presents the pair as encoded userinfo', () {
      expect(warpUpstreamUrl(), 'socks5://127.0.0.1:$warpExitPort');
      expect(
        warpUpstreamUrl(user: 'ember-ab', pass: 'p@ss:w/rd'),
        'socks5://ember-ab:p%40ss%3Aw%2Frd@127.0.0.1:$warpExitPort',
      );
      // Half a pair never rides: plain URL, matching the
      // builder's noauth emission for that state.
      expect(warpUpstreamUrl(user: 'u'), 'socks5://127.0.0.1:$warpExitPort');
      final args = buildWarpArgs(
        WarpProfile(),
        upstream: warpUpstreamUrl(user: 'u', pass: 'p'),
      );
      expect(args, contains('socks5://u:p@127.0.0.1:$warpExitPort'));
      // The controller wires the one selection, not a copy.
      final controller = File('lib/xray/xray_controller.dart')
          .readAsStringSync();
      expect(controller, contains('upstream: warpUpstreamUrl('));
      expect(controller, contains('settings.inboundAuthUser'));
    });
  });

  group('same-class audit: sidecars + test core', () {
    test('sing-box family inbounds carry users when authed', () {
      final s = _authed();
      final tuic = _p()..protocol = Protocol.tuic;
      final sing = buildSingBoxConfig(
        tuic,
        inboundUser: s.inboundAuthUser,
        inboundPass: s.inboundAuthPass,
      );
      final singIn = (sing['inbounds'] as List).cast<Map>().single;
      expect(singIn['users'], [
        {'username': s.inboundAuthUser, 'password': s.inboundAuthPass},
      ]);
      // Empty pair = no users key (deliberate auth-off).
      final plain = buildSingBoxConfig(tuic);
      expect(
        (plain['inbounds'] as List).cast<Map>().single,
        isNot(contains('users')),
      );
      final sudoku = buildSudokuConfig(
        _p(),
        inboundUser: 'u',
        inboundPass: 'p',
      );
      expect(((sudoku['inbounds'] as List).cast<Map>().single)['users'], [
        {'username': 'u', 'password': 'p'},
      ]);
      final tt = buildTrustTunnelConfig(
        _p(),
        inboundUser: 'u',
        inboundPass: 'p',
      );
      expect(((tt['inbounds'] as List).cast<Map>().single)['users'], [
        {'username': 'u', 'password': 'p'},
      ]);
    });

    test('xray sidecar outbound presents only to authed ports', () {
      final s = _authed();
      for (final port in authedSidecarPorts) {
        final out = sidecarProxyOutbound(port, s);
        final server = ((out['settings'] as Map)['servers'] as List)
            .cast<Map>()
            .single;
        expect(server['users'], [
          {'user': s.inboundAuthUser, 'pass': s.inboundAuthPass},
        ], reason: 'port $port');
      }
      // Mieru 20863 / Concord 20868: no proven inbound-auth
      // grammar, nothing presented.
      for (final port in [20863, 20868]) {
        final out = sidecarProxyOutbound(port, s);
        final server = ((out['settings'] as Map)['servers'] as List)
            .cast<Map>()
            .single;
        expect(server, isNot(contains('users')), reason: 'port $port');
      }
      // Auth off: nothing presented anywhere.
      final off = XraySettings()..localProxyAuth = false;
      final out = sidecarProxyOutbound(20862, off);
      final server = ((out['settings'] as Map)['servers'] as List)
          .cast<Map>()
          .single;
      expect(server, isNot(contains('users')));
    });

    test('throwaway test config carries the login', () {
      final s = _authed();
      final cfg = jsonDecode(buildTestConfig(_p(), s)) as Map<String, dynamic>;
      final ib = (cfg['inbounds'] as List).cast<Map>().single;
      expect(ib['settings']['auth'], 'password');
      expect(ib['settings']['accounts'], [
        {'user': s.inboundAuthUser, 'pass': s.inboundAuthPass},
      ]);
      final off = XraySettings()..localProxyAuth = false;
      final cfgOff =
          jsonDecode(buildTestConfig(_p(), off)) as Map<String, dynamic>;
      expect(
        ((cfgOff['inbounds'] as List).cast<Map>().single)['settings']['auth'],
        'noauth',
      );
    });

    test('native tester registers + presents the test account', () {
      final kt = _kt('XrayTester.kt');
      expect(kt, contains('registerTestCoreAuth(configJson, port)'));
      expect(kt, contains('private fun socksGreeting('));
      // The old test-core clearings are gone.
      expect(kt, isNot(contains('Test cores are noauth')));
    });

    test('probeSocks accepts an authed core as identity', () {
      final kt = _kt('XrayVpnService.kt');
      expect(kt, contains('byteArrayOf(5, 2, 0, 2)'));
      expect(kt, contains('resp[1].toInt() == 2'));
    });

    test('AetherXrayExit ephemeral login, cleared on stop', () {
      final kt = _kt('AetherCore.kt');
      expect(kt, contains('"auth": "password"'));
      expect(kt, contains('newExitCredentials()'));
      expect(kt, contains('exitUser = ""'));
      expect(kt, isNot(contains('"auth": "noauth"')));
    });
  });

  group('recorded residuals stay recorded', () {
    test('71 gate entry untouched by this round', () {
      final gate = File('../scripts/check-concord-dex.py');
      // The gate lives beside src2 in some checkouts and
      // inside it in others; either way this round does
      // not edit it — assert only when present.
      if (gate.existsSync()) {
        expect(gate.readAsStringSync(), contains('4096'));
      }
    });
  });
}
