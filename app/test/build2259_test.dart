/// Build 2259 — nightly scan 2026-12-30 fixes.
/// H1 SS dials direct through non-WARP chains; H2 Aether
/// refreshTrace warp=on/plus only; H3 AWG fresh-handshake
/// bound + wgExitUnverified; M4/M5 seamless + selection
/// neutralization; M7 stale demotes orange; M8 Lantern
/// onDestroy; M10 Lantern state-read retry; M11 stale
/// exit identity; M12/M13 rotate shape; M14 fragment
/// dead control; Lane B + safe Lows.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/aether/aether_controller.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';
import 'package:firefox_vpn/ui/ember/chain_builder_page.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/detour.dart';
import 'package:firefox_vpn/xray/shapes.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String p) => File(p).readAsStringSync();

Profile _p(
  String id,
  Protocol protocol, {
  String detourProfileId = '',
  String zapretStrategy = '',
}) => Profile(
  id: id,
  name: id,
  protocol: protocol,
  address: '$id.example.com',
  port: 443,
  uuidOrPassword: protocol == Protocol.vless
      ? '11111111-1111-1111-1111-111111111111'
      : 'dummy',
  method: protocol == Protocol.shadowsocks ? 'aes-256-gcm' : '',
  username: protocol == Protocol.socks || protocol == Protocol.http ? 'u' : '',
  security: protocol == Protocol.vless || protocol == Protocol.trojan
      ? 'tls'
      : '',
  sni: protocol == Protocol.vless || protocol == Protocol.trojan
      ? '$id.example.com'
      : '',
  detourProfileId: detourProfileId,
  zapretStrategy: zapretStrategy,
);

List<String> _tags(String config) =>
    ((jsonDecode(config) as Map)['outbounds'] as List)
        .map((o) => (o as Map)['tag'] as String)
        .toList();

void main() {
  test('pubspec is 2.2.0+2259', () {
    expect(_src('pubspec.yaml'), contains('version: 2.2.0+2259'));
    expect(_src('lib/app_info.dart'), contains("defaultValue: '2259'"));
  });

  group('H1 SS never rides a chain entry', () {
    test('ssChainComboBlocked covers every underlay + exitNever', () {
      for (final u in ['psiphon', 'dnstt', 'olcrtc', 'warp']) {
        expect(
          ssChainComboBlocked(underlay: u, shadowsocks: true),
          isTrue,
          reason: u,
        );
        expect(
          ssChainComboBlocked(underlay: u, shadowsocks: false),
          isFalse,
          reason: u,
        );
      }
      expect(ssChainComboBlocked(underlay: 'none', shadowsocks: true), isFalse);
      expect(ssChainComboBlocked(underlay: '', shadowsocks: true), isFalse);
      expect(
        ssChainComboBlocked(
          underlay: 'none',
          shadowsocks: true,
          exitNeverDialedDirect: true,
        ),
        isTrue,
      );
    });

    test('detourEligible refuses SS, keeps plain TCP protocols', () {
      expect(detourEligible(_p('ss', Protocol.shadowsocks)), isFalse);
      expect(detourHopEligible(_p('ss', Protocol.shadowsocks)), isFalse);
      for (final protocol in [
        Protocol.vless,
        Protocol.vmess,
        Protocol.trojan,
        Protocol.socks,
        Protocol.http,
      ]) {
        expect(detourEligible(_p('x', protocol)), isTrue, reason: '$protocol');
      }
    });

    test('chain builder refuses SS under every underlay', () {
      final pool = [_p('ss1', Protocol.shadowsocks), _p('v1', Protocol.vless)];
      for (final u in ['psiphon', 'dnstt', 'olcrtc', 'warp']) {
        expect(
          validateChainEntry(
            name: 'c',
            underlay: u,
            profileId: 'ss1',
            profiles: pool,
          ),
          isNotNull,
          reason: u,
        );
        expect(
          validateChainEntry(
            name: 'c',
            underlay: u,
            profileId: 'v1',
            profiles: pool,
          ),
          isNull,
          reason: u,
        );
      }
      // 'none' is not a chain first hop at all.
      expect(
        validateChainEntry(
          name: 'c',
          underlay: 'none',
          profileId: 'ss1',
          profiles: pool,
        ),
        isNotNull,
      );
    });

    test('builder lock: SS config wires no underlay/detour/zapret', () {
      final ss = _p('ss', Protocol.shadowsocks, zapretStrategy: 'zap1');
      final tags = _tags(
        buildTunnelConfig(
          ss,
          XraySettings(),
          psiphonUnderlay: true,
          dnsttUnderlay: true,
          olcrtcUnderlay: true,
          warpUnderlay: true,
          detourChain: [_p('hop', Protocol.vless)],
        ),
      );
      for (final t in [
        psiphonUnderlayTag,
        dnsttUnderlayTag,
        olcrtcUnderlayTag,
        warpUnderlayTag,
        'zapret-underlay',
      ]) {
        expect(tags, isNot(contains(t)), reason: t);
      }
      // Plain SS still builds; non-SS chains unchanged.
      final vTags = _tags(
        buildTunnelConfig(
          _p('v', Protocol.vless),
          XraySettings(),
          psiphonUnderlay: true,
        ),
      );
      expect(vTags, contains(psiphonUnderlayTag));
    });

    test('builder lock: SS hop in a detour chain wires no detour', () {
      final tags = _tags(
        buildTunnelConfig(
          _p('v', Protocol.vless),
          XraySettings(),
          detourChain: [_p('ss', Protocol.shadowsocks)],
        ),
      );
      expect(tags.where((t) => t.startsWith('detour')), isEmpty);
    });

    test('zapret desync does not apply to SS', () {
      // Any candidate id: SS is refused before SNI checks.
      expect(tcpDesyncApplies(_p('ss', Protocol.shadowsocks), 'zap1'), isFalse);
    });
  });

  group('H2/M7/M11 Aether proof', () {
    test('only warp=on/plus proves', () {
      expect(aetherTraceProvesWarp({'warp': 'on'}), isTrue);
      expect(aetherTraceProvesWarp({'warp': 'plus'}), isTrue);
      expect(aetherTraceProvesWarp({'warp': 'off'}), isFalse);
      expect(aetherTraceProvesWarp({}), isFalse);
      expect(aetherTraceProvesWarp(null), isFalse);
    });

    test('aetherExitProven demotes warp=off and stale', () {
      bool proven({Map<String, String>? trace, bool stale = false}) =>
          aetherExitProven(
            connected: true,
            exitUnverified: false,
            exitTrace: trace,
            dataPlaneStale: stale,
          );
      expect(proven(trace: {'warp': 'on'}), isTrue);
      expect(proven(trace: {'warp': 'off'}), isFalse);
      expect(proven(trace: {'warp': 'on'}, stale: true), isFalse);
      expect(proven(trace: null), isFalse);
    });

    test('refreshTrace/scan/connect clear stale identity (source)', () {
      final c = _src('lib/aether/aether_controller.dart');
      expect(c, contains('if (aetherTraceProvesWarp(trace))'));
      expect(c, contains('exitTrace = null;'));
      final shell = _src('lib/ui/ember/ember_shell.dart');
      expect(shell, contains('aetherExitProven('));
      expect(shell, contains('dataPlaneStale: _warp.dataPlaneStale'));
    });
  });

  group('H3 AWG proven bound', () {
    test('fresh handshake + verified exit only', () {
      expect(
        awgSessionProven(handshakeAgeSec: 10, exitUnverified: false),
        isTrue,
      );
      expect(
        awgSessionProven(handshakeAgeSec: 180, exitUnverified: false),
        isTrue,
      );
      expect(
        awgSessionProven(handshakeAgeSec: 181, exitUnverified: false),
        isFalse,
      );
      expect(
        awgSessionProven(handshakeAgeSec: -1, exitUnverified: false),
        isFalse,
      );
      expect(
        awgSessionProven(handshakeAgeSec: 10, exitUnverified: true),
        isFalse,
      );
    });
  });

  group('M4/M5/M12/M13 controller shape (source pins)', () {
    final c = _src('lib/xray/xray_controller.dart');
    test('central neutralization + selection paths', () {
      expect(c, contains('bool neutralizeSsChainFor(Profile? p)'));
      expect(c, contains('neutralizeSsChainFor(p);'));
      expect(c, contains('neutralizeSsChainFor(next);'));
      expect(c, contains('neutralizeSsChainFor(best);'));
      expect(c, contains('neutralizeSsChainFor(member);'));
      final arena = _src('lib/ui/ember/arena_page.dart');
      expect(arena, contains('neutralizeSsChainFor(profile)'));
      final rh = _src('lib/ui/ember/regionhop_page.dart');
      expect(rh, contains('neutralizeSsChainFor(profile)'));
    });
    test('seamless guard + wg peers + hot-swap shape', () {
      expect(c, contains('scan M4'));
      expect(c, contains('wgPeerProfiles: _wgPeersFor(dialProfile)'));
      expect(c, contains('scan M13'));
      expect(c, contains('wgPeerProfiles: _wgPeersFor(fresh)'));
      expect(
        c,
        contains('sniffGuardFragment: _sessionSniffGuardFor2181(fresh)'),
      );
    });
  });

  group('M14 fragment dead control', () {
    test('fragmentAppliesTo is TLS-stream only', () {
      for (final protocol in [
        Protocol.vless,
        Protocol.vmess,
        Protocol.trojan,
      ]) {
        expect(
          fragmentAppliesTo(_p('x', protocol)),
          isTrue,
          reason: '$protocol',
        );
      }
      for (final protocol in [
        Protocol.shadowsocks,
        Protocol.socks,
        Protocol.http,
        Protocol.wireguard,
        Protocol.hysteria2,
      ]) {
        expect(
          fragmentAppliesTo(_p('x', protocol)),
          isFalse,
          reason: '$protocol',
        );
      }
    });

    test('no orphan frag outbound for SS/SOCKS with fragment on', () {
      final s = XraySettings()..fragmentEnabled = true;
      for (final protocol in [Protocol.shadowsocks, Protocol.socks]) {
        final tags = _tags(buildTunnelConfig(_p('x', protocol), s));
        expect(tags, isNot(contains('frag')), reason: '$protocol');
      }
      final vTags = _tags(buildTunnelConfig(_p('v', Protocol.vless), s));
      expect(vTags, contains('frag'));
    });
  });

  group('M7/M8/M10 Lantern', () {
    test('state-read retry keeps poller', () {
      expect(lanternStateRetryKeepsPoller(failures: 1, wasLive: true), isTrue);
      expect(
        lanternStateRetryKeepsPoller(failures: 100, wasLive: true),
        isTrue,
      );
      expect(
        lanternStateRetryKeepsPoller(failures: 15, wasLive: false),
        isTrue,
      );
      expect(
        lanternStateRetryKeepsPoller(failures: 16, wasLive: false),
        isFalse,
      );
      expect(lanternStateRetryKeepsPoller(failures: 0, wasLive: true), isFalse);
    });

    test('Kotlin stale latch + onDestroy clear (source)', () {
      final k = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/LanternVpnService.kt',
      );
      expect(k, contains('lantern:proven-stale'));
      expect(k, contains('600_000'));
      final destroy = k.substring(k.indexOf('override fun onDestroy()'));
      expect(destroy, contains('LanternStateStore.connected = false'));
      expect(destroy, contains('LanternStateStore.republish()'));
    });
  });

  group('Lane B + safe Lows', () {
    test('tray assets dropped, locales en/fa, ARBs kept', () {
      expect(_src('pubspec.yaml'), isNot(contains('assets/tray/')));
      final app = _src('lib/ui/app.dart');
      expect(
        app,
        contains("supportedLocales: const [Locale('en'), Locale('fa')]"),
      );
      expect(File('lib/l10n/app_ar.arb').existsSync(), isTrue);
      expect(File('lib/l10n/app_fa.arb').existsSync(), isTrue);
    });

    test('EmberWarp-named profile does not stamp warpSession', () {
      expect(
        warpSessionStamp(
          running: true,
          sampleName: 'EmberWarp',
          connectedProfileName: 'EmberWarp',
        ),
        isFalse,
      );
      expect(
        warpSessionStamp(
          running: true,
          sampleName: 'EmberWarp',
          connectedProfileName: null,
        ),
        isTrue,
      );
      expect(
        warpSessionStamp(
          running: false,
          sampleName: 'EmberWarp',
          connectedProfileName: null,
        ),
        isFalse,
      );
    });

    test('Qeli delete saves before vault delete (source order)', () {
      final q = _src('lib/qeli/qeli_controller.dart');
      final del = q.substring(q.indexOf('Future<bool> delete(String id)'));
      expect(
        del.indexOf('await _saveStore();'),
        lessThan(del.indexOf('SecretStore.delete')),
      );
    });

    test('Mozilla geo reseed floor (source)', () {
      final k = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/CoreService.kt',
      );
      expect(k, contains('expectedBytes / 4'));
    });
  });
}
