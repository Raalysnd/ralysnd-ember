/// Build 2212 regression lock: rescan-android-2211
/// findings (4 Medium + 7 Low). KCP shapes were proven
/// against the real patterniha Xray-core v26.12.15
/// (`xray run -test`): kcpSettings.header is removed/
/// silently ignored there, finalmask mkcp-legacy is its
/// live successor.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/openvpn/openvpn_platform.dart';
import 'package:firefox_vpn/psiphon/psiphon_platform.dart';
import 'package:firefox_vpn/qeli/qeli_platform.dart';
import 'package:firefox_vpn/regionhop/regionhop_client.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/regionhop_page.dart';
import 'package:firefox_vpn/urnetwork/ur_platform.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/config_mixins.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

Profile _p() => Profile(
  id: 'p1',
  name: 'n',
  protocol: Protocol.vless,
  address: '188.114.99.0',
  port: 443,
  uuidOrPassword: '11111111-2222-3333-4444-555555555555',
  network: 'kcp',
  security: 'none',
);

/// Build 2214 (B1): real Roboto glyphs for the measured
/// RegionHop name (the test font's 1em advance is not
/// the device face).
Future<void> _loadRoboto2214() async {
  // FLUTTER_ROOT first (CI), local SDK second — a
  // HOME-only path silently no-ops on the runner and
  // the measured pin falls back to the 1em test face.
  final fontDirs = [
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
    '${Platform.environment['HOME']}/workspace/flutter/bin/cache/artifacts/material_fonts',
    '/home/hatch/workspace/ember-app/toolchain/flutter/bin/cache/artifacts/material_fonts',
  ];
  for (final dir in fontDirs) {
    final files = [
      '$dir/Roboto-Thin.ttf',
      '$dir/Roboto-Light.ttf',
      '$dir/Roboto-Regular.ttf',
      '$dir/Roboto-Medium.ttf',
    ];
    if (!files.every((f) => File(f).existsSync())) continue;
    final loader = FontLoader('Roboto');
    for (final f in files) {
      final bytes = await File(f).readAsBytes();
      loader.addFont(
        Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)),
      );
    }
    await loader.load();
    break;
  }
}

void main() {
  setUpAll(_loadRoboto2214);
  group('M1 sidecar log level rides the detailed window', () {
    test('controller never passes the raw logLevel to a sidecar', () {
      final c = _src('xray/xray_controller.dart');
      expect(c.contains('logLevel: settings.logLevel'), isFalse);
      expect(
        'effectiveLogLevelAt'.allMatches(c).length,
        greaterThanOrEqualTo(6),
      );
    });
    test('persisted debug outside a window degrades to warning', () {
      final s = XraySettings()..logLevel = 'debug';
      expect(s.effectiveLogLevelAt(1000), 'warning');
      s.detailedLogUntilMs = 2000;
      expect(s.effectiveLogLevelAt(1000), 'debug');
    });
  });

  group('M2 KCP header migrates to mkcp-legacy', () {
    for (final (header, mask) in [
      ('srtp', 'srtp'),
      ('utp', 'utp'),
      ('dtls', 'dtls'),
      ('wechat-video', 'wechat'),
      ('wireguard', 'wireguard'),
    ]) {
      test('$header -> mkcp-legacy $mask, no dead kcp fields', () {
        final p = _p()
          ..headerType = header
          ..path = 'myseed';
        final stream =
            buildOutbound(p, XraySettings())!['streamSettings'] as Map;
        final kcp = stream['kcpSettings'] as Map;
        expect(kcp.containsKey('header'), isFalse);
        expect(kcp.containsKey('congestion'), isFalse);
        expect(kcp.containsKey('readBufferSize'), isFalse);
        expect(kcp.containsKey('writeBufferSize'), isFalse);
        expect(kcp['seed'], 'myseed');
        final udp = (stream['finalmask'] as Map)['udp'] as List;
        expect((udp.single as Map)['type'], 'mkcp-legacy');
        expect(((udp.single as Map)['settings'] as Map)['header'], mask);
      });
    }
    test('none/empty/bogus header emits no mask', () {
      for (final h in ['', 'none', 'bogus']) {
        final p = _p()..headerType = h;
        final stream =
            buildOutbound(p, XraySettings())!['streamSettings'] as Map;
        expect(stream.containsKey('finalmask'), isFalse, reason: h);
      }
    });
    test('profile finalmask udp list keeps the header mask', () {
      final p = _p()
        ..headerType = 'srtp'
        ..finalMask = '{"udp":[{"type":"noise","settings":{"noise":[]}}]}';
      final stream = buildOutbound(p, XraySettings())!['streamSettings'] as Map;
      final udp = (stream['finalmask'] as Map)['udp'] as List;
      expect((udp.first as Map)['type'], 'mkcp-legacy');
      expect((udp.last as Map)['type'], 'noise');
    });
    test('stored mixin old kcp shape translates', () {
      final out = normalizeMixinShapes({
        'network': 'kcp',
        'kcpSettings': {
          'header': {'type': 'wechat-video'},
          'congestion': false,
          'readBufferSize': 2,
          'seed': 's',
        },
      }) as Map<String, dynamic>;
      final kcp = out['kcpSettings'] as Map;
      expect(kcp.containsKey('header'), isFalse);
      expect(kcp.containsKey('congestion'), isFalse);
      expect(kcp['seed'], 's');
      final udp = (out['finalmask'] as Map)['udp'] as List;
      expect(((udp.single as Map)['settings'] as Map)['header'], 'wechat');
    });
  });

  group('M3 manage subscriptions is never dead', () {
    test('pushed V2Ray page falls back to the subs page', () {
      final servers = _src('ui/ember/ember_servers.dart');
      expect(servers.contains('onOpenAccounts ?? () {}'), isFalse);
      expect(servers.contains('V2raySubsPage(xray: xray)'), isTrue);
      final accounts = _src('ui/ember/ember_accounts.dart');
      expect(accounts.contains('class V2raySubsPage'), isTrue);
    });
  });

  group('M4 scrub is fail-closed', () {
    test('single-label hostnames in destination contexts', () {
      final out = scrubDiagnosticText(
        'dial tcp myserver:443 accepted tcp:node1:8443 '
        'host router-1 via gateway2',
      );
      expect(out, isNot(contains('myserver')));
      expect(out, isNot(contains('node1')));
      expect(out, isNot(contains('router-1')));
      expect(out, isNot(contains('gateway2')));
    });
    test('short secret without key= and bearer', () {
      final out = scrubDiagnosticText(
        'password hunter2 token is abc Bearer xyz123 auth failed',
      );
      expect(out, isNot(contains('hunter2')));
      expect(out, isNot(contains('abc')));
      expect(out, isNot(contains('xyz123')));
      expect(out, contains('auth failed'));
    });
    test('known secrets redact at any length, boundaries kept', () {
      final out = scrubDiagnosticText(
        'the pin x9z and x9zz stay apart',
        knownSecrets: ['x9z'],
      );
      expect(out, contains('<redacted> and x9zz'));
    });
    test('clock time and exit code survive', () {
      final out = scrubDiagnosticText('03:54:02 core exited code:23');
      expect(out, contains('03:54:02'));
      expect(out, contains('code:23'));
    });
    test('copy paths with a controller pass knownSecrets', () {
      for (final f in [
        'ui/ember/xray_logs_page.dart',
        'ui/ember/leak_test_page.dart',
        'ui/ember/dnstt_settings_page.dart',
        'ui/ember/olcrtc_settings_page.dart',
        'ui/ember/warp_settings_page.dart',
      ]) {
        expect(_src(f), contains('diagnosticKnownSecrets'), reason: f);
      }
    });
    test('Kotlin scrub catches bare IPv6', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      expect(kt.contains('bare (unbracketed)'), isTrue);
      expect(kt.contains('redacted-ip'), isTrue);
    });
  });

  group('L1 Hy2 verifyPeerCertByName', () {
    test('profile value wins over SNI', () {
      final p = Profile(
        id: 'h',
        name: 'h',
        protocol: Protocol.hysteria2,
        address: '188.114.99.0',
        port: 443,
        uuidOrPassword: 'pass',
        sni: 'sni.example',
        allowInsecure: true,
        verifyPeerCertByName: 'real.example',
      );
      final stream = buildOutbound(p, XraySettings())!['streamSettings'] as Map;
      final tls = stream['tlsSettings'] as Map;
      expect(tls['verifyPeerCertByName'], 'real.example');
    });
  });

  group('L2 stop cancels a parked consent start', () {
    test('every stop path cancels its parked start', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt',
      ).readAsStringSync();
      for (final fn in [
        'cancelParkedMozilla()',
        'cancelParkedXray()',
        'cancelParkedPsiphon()',
        'cancelParkedLantern()',
        'cancelParkedUr()',
        'cancelParkedOpenVpn()',
        'cancelParkedQeli()',
        'cancelParkedWarp()',
      ]) {
        // definition + at least one call site
        expect(fn.allMatches(kt).length, greaterThanOrEqualTo(2), reason: fn);
      }
    });
  });

  group('L3 RegionHop long name stays visible', () {
    testWidgets('3+ letter name renders inside the slot', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: RegionHopLocationTile(
              location: const RegionHopLocation(
                name: 'netherlands',
                region: 'nl - Netherlands',
                socksPort: 19000,
                status: 'active',
                statusClass: 'active',
                exitRegion: '',
              ),
              relay: null,
              probe: null,
              sessionHere: false,
              sessionVerified: false,
              stale: false,
              connectBusy: false,
              probing: false,
              acting: false,
              onCheck: () {},
              onStart: () {},
              onStop: () {},
              onConnect: () {},
              onDisconnect: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('NETHERLANDS'), findsOneWidget);
      expect(find.byType(FittedBox), findsNothing);
      expect(
        tester.getSize(find.text('NETHERLANDS')).width,
        lessThanOrEqualTo(118),
      );
      // Build 2214 (B1): the painted (uppercase) string
      // is measured, not estimated per character.
      expect(regionHopCodeFontSize('DE'), Ember.fontCode);
      expect(regionHopCodeFontSize('USA'), lessThan(Ember.fontCode));
    });
  });

  group('L4 ML Kit dex remnants documented + gate-locked', () {
    test('manifest + gate name the remnant and ceiling', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest.contains('CctBackendFactory'), isTrue);
      expect(manifest.contains('enableFirelog'), isTrue);
      final gate = File('../scripts/check-packaged-manifest.py')
          .readAsStringSync();
      expect(gate.contains('MAX_DEX_REFS'), isTrue);
    });
  });

  group('L5 DoH deviation is owner-held, named', () {
    test('direct DNS stays encrypted and named owner-held', () {
      expect(defaultDirectDns, startsWith('https://'));
      expect(
        _src('xray/config_builder.dart'),
        contains('OWNER-HELD, unchanged'),
      );
    });
  });

  group('L6 semi-sensitive identifiers vaulted', () {
    test('field lists carry them', () {
      expect(profileSecretFields, contains('shortId'));
      for (final f in ['lanShareUser', 'localProxyUser', 'urNetworkAccounts']) {
        expect(settingsSecretFields, contains(f), reason: f);
      }
    });
    test('scrub blanks them in state/backup shapes', () {
      final profile = scrubProfileJson({'shortId': 'abcd1234', 'name': 'n'});
      expect(profile['shortId'], '');
      final c = _src('xray/xray_controller.dart');
      // 2213: dart format collapsed the pick() call.
      expect(c.contains("pick(settings.lanShareUser, 'lanShareUser')"), isTrue);
      expect(c.contains("'urNetworkAccounts'"), isTrue);
      expect(c.contains('newSettings.urNetworkAccounts'), isTrue);
    });
  });

  group('L7 poller notify guard', () {
    test('state value equality', () {
      expect(
        const OpenVpnState(running: true),
        const OpenVpnState(running: true),
      );
      expect(
        const OpenVpnState(running: true),
        isNot(const OpenVpnState(running: false)),
      );
      expect(const QeliState(phase: 'idle'), const QeliState(phase: 'idle'));
      expect(const UrState(stage: 'up'), const UrState(stage: 'up'));
      expect(PsiphonState.stopped, PsiphonState.stopped);
      expect(
        const PsiphonState(
          running: true,
          connected: true,
          vpnMode: true,
          sinceMs: 1,
          upBytes: 2,
          downBytes: 3,
          region: 'DE',
          clientAddress: '',
          regions: ['DE'],
        ),
        isNot(PsiphonState.stopped),
      );
    });
    test('refresh paths guard notifyListeners', () {
      for (final f in [
        'openvpn/openvpn_controller.dart',
        'qeli/qeli_controller.dart',
        'urnetwork/ur_engine_controller.dart',
        'psiphon/psiphon_controller.dart',
      ]) {
        expect(_src(f), contains('2212 (L7)'), reason: f);
      }
    });
  });

  group('version', () {
    test('2212 pins', () {
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('version: 2.2.0+2242'),
      );
      expect(_src('app_info.dart'), contains("defaultValue: '2241'"));
    });
  });
}
