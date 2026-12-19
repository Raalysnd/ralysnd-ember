/// Build 2213 regression lock: independent rescan 2212
/// findings — Medium scrub incomplete (knownSecrets
/// derivation, pattern holes, pattern-only copy paths,
/// Kotlin destination rule), A1 anti_filter finalmask
/// merge, A2 consent cancel on *SetOn(off), A3 raw
/// core-JSON import drops, B1 RegionHop textScaler,
/// C1 Aether poller notify guard, ML Kit dex wording.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/aether/aether_platform.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/regionhop/regionhop_client.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/regionhop_page.dart';
import 'package:firefox_vpn/xray/anti_filter.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

/// Real Roboto glyphs (the batch5 loader shape): the
/// test font's 1em advance would measure a face the
/// device never renders. Loaded in setUpAll (real
/// async) — inside testWidgets it would hang.
Future<void> _loadRoboto() async {
  // Real Roboto glyphs (the batch5 loader shape): the
  // test font's 1em advance would measure a face the
  // device never renders.
  final fontDirs = [
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
    '${Platform.environment['HOME']}/workspace/flutter/bin/cache/artifacts/material_fonts',
    '/home/hatch/workspace/ember-app/toolchain/flutter/bin/cache/artifacts/material_fonts',
  ];
  for (final dir in fontDirs) {
    final files = [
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
  setUpAll(_loadRoboto);
  group('Medium scrub derivation cannot drift', () {
    test('every secret-field set derives whole', () {
      for (final fields in [
        profileSecretFields,
        settingsSecretFields,
        subscriptionSecretFields,
        warpProfileSecretFields,
      ]) {
        final json = {for (final f in fields) f: 'val-$f-2213'};
        final derived = diagnosticSecretsFromFields(json, fields);
        for (final f in fields) {
          expect(derived, contains('val-$f-2213'), reason: f);
        }
      }
    });

    test('controller knownSecrets covers the omitted fields + leaves', () {
      final c = XrayController();
      final p =
          Profile(
              id: 'p2213',
              name: 'n2213',
              protocol: Protocol.vless,
              address: 'addr2213.example',
              port: 443,
              uuidOrPassword: 'uuid2213',
            )
            ..sshPassword = 'sshpass2213'
            ..sshPrivateKeyPassphrase = 'keypass2213'
            ..obfsPassword = 'obfspass2213'
            ..spiderX = '/spider2213'
            ..secretKey = 'wgsecret2213'
            ..preSharedKey = 'wgpsk2213'
            ..tailscaleAuthKey = 'tskey2213'
            ..trustTunnelOptions =
                '{"subscription_url":"https://tt2213.example/sub",'
                '"client_random_auth_key":"ttauth2213"}'
            ..sudokuOptions = '{"password":"sudoku2213"}'
            ..naiveExtraParams = 'password=naive2213'
            ..xhttpExtra = '{"downloadSettings":{"address":"dlhost2213"}}'
            ..finalMask =
                '{"udp":[{"type":"noise","settings":{"noise":["maskleaf2213"]}}]}';
      c.profiles = [p];
      c.subscriptions = [
        Subscription(
          id: 's2213',
          url: 'https://sub2213.example/x',
          customHeaders: const {'Authorization': 'Bearer header2213'},
        ),
      ];
      c.settings
        ..olcrtcToken = 'olctoken2213'
        ..regionHopRelays = '[{"host":"relayhost2213","pass":"relaypass2213"}]'
        ..configMixins =
            '{"outbounds":[{"settings":{"password":"mixinpass2213"}}]}'
        ..urNetworkAccounts = '[{"label":"uracct2213","jwt":"urjwt2213"}]';
      final secrets = c.diagnosticKnownSecrets;
      for (final v in [
        'sshpass2213',
        'keypass2213',
        'obfspass2213',
        '/spider2213',
        'wgsecret2213',
        'wgpsk2213',
        'tskey2213',
        'ttauth2213',
        'sudoku2213',
        'naive2213',
        'dlhost2213',
        'maskleaf2213',
        'header2213',
        'olctoken2213',
        'relayhost2213',
        'relaypass2213',
        'mixinpass2213',
        'uracct2213',
        'urjwt2213',
      ]) {
        expect(secrets, contains(v), reason: v);
        final out = scrubDiagnosticText(
          'log line $v end',
          knownSecrets: secrets,
        );
        expect(out, isNot(contains(v)), reason: v);
      }
      // The controller registered the accessor copy paths use.
      expect(currentDiagnosticKnownSecrets(), contains('sshpass2213'));
    });

    test('pattern holes: plain destination labels + quoted passwords', () {
      final out = scrubDiagnosticText(
        'connected to myserver server: myserver host myserver '
        'via gateway password \'hunter2\' password "hunter2" '
        "password: 'hunter2' token='hunter2'",
      );
      expect(out, isNot(contains('myserver')));
      expect(out, isNot(contains('gateway')));
      expect(out, isNot(contains('hunter2')));
    });

    test('prose, clock and exit code survive', () {
      final out = scrubDiagnosticText(
        '03:54:02 core exited code:23 host unreachable '
        'server error via tunnel auth failed',
      );
      expect(out, contains('03:54:02'));
      expect(out, contains('code:23'));
      expect(out, contains('host unreachable'));
      expect(out, contains('server error'));
      expect(out, contains('via tunnel'));
      expect(out, contains('auth failed'));
    });

    test('no pattern-only copy path remains', () {
      for (final f in [
        'ui/ember/lantern_pages.dart',
        'ui/ember/openvpn_pages.dart',
        'ui/ember/psiphon_pages.dart',
        'ui/ember/aether_pages.dart',
        'ui/ember/cfdoctor_page.dart',
        'ui/logs_page.dart',
      ]) {
        expect(
          _src(f),
          contains('knownSecrets: currentDiagnosticKnownSecrets()'),
          reason: f,
        );
      }
      // Every scrub call in lib passes knownSecrets (the
      // multi-line ones carry it on the next line).
      final lib = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      for (final f in lib) {
        final s = f.readAsStringSync();
        for (final m in 'scrubDiagnosticText('.allMatches(s)) {
          if (f.path.endsWith('store_secrets.dart')) continue;
          final window = s.substring(
            m.start,
            (m.start + 220).clamp(0, s.length),
          );
          expect(window, contains('knownSecrets'), reason: f.path);
        }
      }
    });

    test('Kotlin CrashLog has the destination + quoted rules', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      expect(kt, contains('destination-'));
      expect(kt, contains('connected to myserver'));
      expect(kt, contains('via'));
      expect(kt, contains("password: 'hunter2'"));
    });
  });

  group('A1 anti_filter merges finalmask', () {
    Map<String, dynamic> streamWithMasks() => {
      'tlsSettings': <String, dynamic>{'serverName': 'sni.example'},
      'finalmask': {
        'tcp': [
          {
            'type': 'fragment',
            'settings': {'packets': 'tlshello'},
          },
          {
            'type': 'merge',
            'settings': {'times': 3},
          },
        ],
        'udp': [
          {
            'type': 'mkcp-legacy',
            'settings': {'header': 'srtp'},
          },
          {
            'type': 'noise',
            'settings': {'noise': []},
          },
        ],
      },
    };
    Profile tlsProfile() => Profile(
      id: 'a1',
      name: 'a1',
      protocol: Protocol.vless,
      address: '188.114.99.0',
      port: 443,
      uuidOrPassword: 'uuid',
      network: 'kcp',
      security: 'tls',
    );

    test('afEch drops only tcp fragment masks', () {
      final stream = streamWithMasks();
      applyAntiFilter(stream, tlsProfile()..afEch = true);
      final fm = stream['finalmask'] as Map;
      final tcp = fm['tcp'] as List;
      expect(tcp.map((e) => (e as Map)['type']), ['merge']);
      final udp = fm['udp'] as List;
      expect(udp.map((e) => (e as Map)['type']), ['mkcp-legacy', 'noise']);
    });

    test('afUnfilter merges, keeping udp + non-fragment tcp', () {
      final stream = streamWithMasks();
      applyAntiFilter(stream, tlsProfile()..afUnfilter = true);
      final fm = stream['finalmask'] as Map;
      final tcp = fm['tcp'] as List;
      expect(tcp.map((e) => (e as Map)['type']), [
        'fragment',
        'fragment',
        'merge',
      ]);
      expect((fm['udp'] as List).length, 2);
    });

    test('explicit shape merges over unfilter, udp survives', () {
      final stream = streamWithMasks();
      applyAntiFilter(
        stream,
        tlsProfile()
          ..afUnfilter = true
          ..afFragment = 'f1',
      );
      final fm = stream['finalmask'] as Map;
      final tcp = fm['tcp'] as List;
      expect(tcp.map((e) => (e as Map)['type']), ['fragment', 'merge']);
      expect(((tcp.first as Map)['settings'] as Map)['lengths'], ['1']);
      expect(((fm['udp'] as List).first as Map)['type'], 'mkcp-legacy');
    });

    test('built KCP+TLS config keeps mkcp-legacy under afUnfilter', () {
      final p = tlsProfile()
        ..headerType = 'srtp'
        ..afUnfilter = true;
      final stream = buildOutbound(p, XraySettings())!['streamSettings'] as Map;
      final fm = stream['finalmask'] as Map;
      expect(((fm['udp'] as List).single as Map)['type'], 'mkcp-legacy');
      expect((fm['tcp'] as List), isNotEmpty);
    });
  });

  group('A2 consent cancel on SetOn(off) branches', () {
    test('each of the 8 branches cancels its parked start', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt',
      ).readAsStringSync();
      const branches = {
        'xraySetOn': 'cancelParkedXray()',
        'awgSetOn': 'cancelParkedXray()',
        'xraySetOnWarp': 'cancelParkedWarp()',
        'socksTunSetOn': 'cancelParkedWarp()',
        'psiphonSetOn': 'cancelParkedPsiphon()',
        'lanternSetOn': 'cancelParkedLantern()',
        'urSetOn': 'cancelParkedUr()',
        'openVpnSetOn': 'cancelParkedOpenVpn()',
      };
      branches.forEach((branch, cancel) {
        final start = kt.indexOf('"$branch" -> {');
        expect(start, greaterThanOrEqualTo(0), reason: branch);
        // The off-branch is the head of the handler: the
        // cancel must sit inside it, before the on-path.
        final window = kt.substring(start, start + 1600);
        expect(window, contains('on") != true'), reason: branch);
        expect(window, contains(cancel), reason: branch);
        expect(
          window.indexOf(cancel),
          lessThan(window.indexOf('} else {')),
          reason: branch,
        );
      });
    });
  });

  group('A3 raw core-JSON import keeps stream shapes', () {
    test('kcp seed/header + finalmask import and round-trip', () {
      final doc = jsonEncode({
        'remarks': 'kcp2213',
        'outbounds': [
          {
            'protocol': 'vless',
            'settings': {
              'address': '188.114.99.0',
              'port': 443,
              'id': '11111111-2222-3333-4444-555555555555',
            },
            'streamSettings': {
              'network': 'kcp',
              'security': 'none',
              'kcpSettings': {
                'seed': 'seed2213',
                'header': {'type': 'wechat-video'},
              },
              'finalmask': {
                'udp': [
                  {
                    'type': 'noise',
                    'settings': {'noise': []},
                  },
                ],
              },
            },
          },
        ],
      });
      final p = parseSubscription(doc).single;
      expect(p.path, 'seed2213');
      expect(p.headerType, 'wechat-video');
      expect(p.finalMask, contains('noise'));
      final stream = buildOutbound(p, XraySettings())!['streamSettings'] as Map;
      expect((stream['kcpSettings'] as Map)['seed'], 'seed2213');
      final udp = (stream['finalmask'] as Map)['udp'] as List;
      expect(udp.map((e) => (e as Map)['type']), ['mkcp-legacy', 'noise']);
      expect(((udp.first as Map)['settings'] as Map)['header'], 'wechat');
    });

    test('tcp header http import and round-trip', () {
      final doc = jsonEncode({
        'outbounds': [
          {
            'protocol': 'vless',
            'settings': {
              'address': '188.114.99.0',
              'port': 443,
              'id': '11111111-2222-3333-4444-555555555555',
            },
            'streamSettings': {
              'network': 'tcp',
              'security': 'none',
              'tcpSettings': {
                'header': {
                  'type': 'http',
                  'request': {
                    'path': ['/cam2213'],
                    'headers': {
                      'Host': ['cdn2213.example', 'cdn2.example'],
                    },
                  },
                },
              },
              'finalmask': {
                'tcp': [
                  {
                    'type': 'merge',
                    'settings': {'times': 2},
                  },
                ],
              },
            },
          },
        ],
      });
      final p = parseSubscription(doc).single;
      expect(p.headerType, 'http');
      expect(p.path, '/cam2213');
      expect(p.host, 'cdn2213.example,cdn2.example');
      expect(p.finalMask, contains('merge'));
      final stream = buildOutbound(p, XraySettings())!['streamSettings'] as Map;
      final header = (stream['tcpSettings'] as Map)['header'] as Map;
      expect(header['type'], 'http');
      final request = header['request'] as Map;
      expect((request['path'] as List).first, '/cam2213');
      expect(
        ((request['headers'] as Map)['Host'] as List).first,
        'cdn2213.example',
      );
      expect(
        (((stream['finalmask'] as Map)['tcp'] as List).single as Map)['type'],
        'merge',
      );
    });
  });

  group('B1 RegionHop name accounts for textScaler', () {
    test('font size steps with scaler and long names, margin kept', () {
      expect(regionHopCodeFontSize('de'), Ember.fontCode);
      final at13 = regionHopCodeFontSize(
        'de',
        textScaler: const TextScaler.linear(1.3),
      );
      expect(at13, lessThan(Ember.fontCode));
      // Glyph estimate fits the 118 slot with margin.
      expect(0.66 * 2 * at13 * 1.3, lessThanOrEqualTo(112.001));
      final long = regionHopCodeFontSize(
        'liechtenstein',
        textScaler: const TextScaler.linear(1.3),
      );
      expect(long, lessThan(14));
      expect(0.66 * 13 * long * 1.3, lessThanOrEqualTo(112.001));
    });

    testWidgets('long name glyphs fit at 1.3 scale', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            body: RegionHopLocationTile(
              location: const RegionHopLocation(
                name: 'liechtenstein',
                region: 'li - Liechtenstein',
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
      final text = tester.widget<Text>(find.text('LIECHTENSTEIN'));
      // Measure the glyphs themselves, not the SizedBox.
      final painter = TextPainter(
        text: TextSpan(
          text: 'LIECHTENSTEIN',
          // The device face: Ember.numeral carries no
          // family, so Android renders Roboto; the test
          // default (Ahem, 1em advance) is not that face.
          style: text.style?.copyWith(fontFamily: 'Roboto'),
        ),
        textDirection: TextDirection.ltr,
        textScaler: const TextScaler.linear(1.3),
        maxLines: 1,
      )..layout();
      expect(painter.width, lessThanOrEqualTo(118));
      expect(find.byType(FittedBox), findsNothing);
    });
  });

  group('C1 Aether poller notify guard', () {
    test('AetherState value equality', () {
      expect(
        const AetherState(running: true, stage: 'connected', log: 'x'),
        const AetherState(running: true, stage: 'connected', log: 'x'),
      );
      expect(
        const AetherState(running: true),
        isNot(const AetherState(running: false)),
      );
      expect(
        const AetherState(identityByProtocol: {'wg': true}),
        const AetherState(identityByProtocol: {'wg': true}),
      );
      expect(
        const AetherState(identityByProtocol: {'wg': true}),
        isNot(const AetherState(identityByProtocol: {'wg': false})),
      );
    });

    test('poller ticks guarded, explicit refresh republishes', () {
      final c = _src('aether/aether_controller.dart');
      expect(c, contains('refresh({bool poll = false})'));
      expect(c, contains('refresh(poll: true)'));
      expect(c, contains('2213 (C1)'));
      // Explicit refresh is the default everywhere else:
      // only the poller passes poll: true.
      expect('poll: true'.allMatches(c).length, 1);
    });
  });

  group('ML Kit dex wording is accurate, ceiling stays', () {
    test('manifest + gate name class definition + reflection', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('CctBackendFactory'));
      expect(manifest, contains('class DEFINITION'));
      expect(manifest, contains('discovery reflection'));
      expect(manifest, contains('no upload path is proven'));
      expect(manifest, isNot(contains('no datatransport class definitions')));
      final gate = File('../scripts/check-packaged-manifest.py')
          .readAsStringSync();
      expect(gate, contains('MAX_DEX_REFS = 2'));
      expect(gate, contains('class definition'));
      expect(gate, contains('discovery'));
      expect(gate, isNot(contains('inert "')));
    });
  });

  group('version', () {
    test('2213 pins', () {
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('version: 2.2.0+2213'),
      );
      expect(_src('app_info.dart'), contains("defaultValue: '2213'"));
    });
  });
}
