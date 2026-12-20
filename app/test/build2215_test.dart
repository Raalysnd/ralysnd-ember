/// Build 2215 regression lock: independent rescan 2214
/// unique findings — Medium 1 tcpHeader secret fields,
/// Medium 2 fm share/import ss/socks/http/WG/Hy2 +
/// dedupe distinguishes, Medium 3 compound-key scrub
/// (JSON/assignment/Kotlin), Medium 4 deleted-profile
/// identifiers + digest scrub, Lows A1 raw-JSON guards,
/// A2 kcp/tcp share + refresh carry, A3 Concord tcp
/// header, B1 48dp pill/ghost, B2 busy semantics,
/// B3 Qeli chip names/selected + EmberChip action
/// chips, B4 Mozilla stale word, B5 Preparing fa +
/// editor mounted guards, C1 sensitive clipboard.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/qeli/qeli_controller.dart';
import 'package:firefox_vpn/qeli/qeli_link.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/map_widgets.dart';
import 'package:firefox_vpn/ui/ember/qeli_pages.dart';
import 'package:firefox_vpn/ui/ember/regionhop_page.dart';
import 'package:firefox_vpn/xray/concord_config.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/problem_report.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/sub_pipeline.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

const _fm = '{"tcp":[{"type":"merge","settings":{"times":3}}]}';

Profile _p(Protocol protocol) => Profile(
  id: 'p2215-${protocol.name}',
  name: 'n2215',
  protocol: protocol,
  address: '188.114.99.0',
  port: 443,
  uuidOrPassword: 'cred2215',
  method: 'aes-256-gcm',
  username: 'user2215',
  secretKey: 'wgsecret2215',
  peerPublicKey: 'wgpeer2215',
  finalMask: _fm,
);

Widget _app(Widget child, {Locale? locale}) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: locale,
  home: Scaffold(body: child),
);

void main() {
  group('Medium 1 tcpHeader secret fields', () {
    test('vault/backup/knownSecrets cover both fields', () {
      expect(profileSecretFields, contains('tcpHeaderHeaders'));
      expect(profileSecretFields, contains('tcpHeaderResponse'));
      final json = _p(Protocol.vless).toJson()
        ..['tcpHeaderHeaders'] = '{"Authorization":["Bearer hdr2215"]}'
        ..['tcpHeaderResponse'] = '{"status":"200","x":"resp2215"}';
      final blob = extractProfileSecrets(json);
      expect(blob['tcpHeaderHeaders'], contains('hdr2215'));
      expect(blob['tcpHeaderResponse'], contains('resp2215'));
      final scrubbed = scrubProfileJson(json);
      expect(scrubbed['tcpHeaderHeaders'], '');
      expect(scrubbed['tcpHeaderResponse'], '');
      final applied = applyProfileSecrets(scrubbed, blob);
      expect(applied['tcpHeaderHeaders'], contains('hdr2215'));
      expect(applied['tcpHeaderResponse'], contains('resp2215'));
      final known = diagnosticSecretsFromFields(json, profileSecretFields);
      expect(known.join(' '), contains('hdr2215'));
      // Controller rehydrate picks exist (source lock).
      final xc = _src('xray/xray_controller.dart');
      expect(xc, contains("pick('tcpHeaderHeaders'"));
      expect(xc, contains("pick('tcpHeaderResponse'"));
    });
  });

  group('Medium 2 fm share/import both ways', () {
    test('ss/socks/http/WG/Hy2 round-trip fm', () {
      for (final protocol in [
        Protocol.shadowsocks,
        Protocol.socks,
        Protocol.http,
        Protocol.wireguard,
        Protocol.hysteria2,
      ]) {
        final link = profileToLink(_p(protocol));
        expect(link, contains('fm='), reason: protocol.name);
        final back = parseLink(link);
        expect(back, isNotNull, reason: protocol.name);
        expect(back!.finalMask, _fm, reason: protocol.name);
        expect(back.protocol, protocol, reason: protocol.name);
      }
    });

    test('no fm = no fm param (byte-identical default)', () {
      for (final protocol in [
        Protocol.shadowsocks,
        Protocol.socks,
        Protocol.http,
        Protocol.wireguard,
        Protocol.hysteria2,
      ]) {
        final p = _p(protocol)..finalMask = '';
        expect(profileToLink(p), isNot(contains('fm=')), reason: protocol.name);
      }
    });

    test('dedupe distinguishes fm copies', () {
      final a = _p(Protocol.shadowsocks);
      final b = _p(Protocol.shadowsocks)..finalMask = '{"tcp":[]}';
      final c = _p(Protocol.shadowsocks);
      final result = dedupeProfiles([a, b, c]);
      expect(result.kept, hasLength(2));
      expect(result.removed, hasLength(1));
    });
  });

  group('Medium 3 compound-key scrub', () {
    const keys = [
      'sshPassword',
      'obfsPassword',
      'uuidOrPassword',
      'secretKey',
      'preSharedKey',
      'lanSharePass',
      'olcrtcKey',
      'client_secret',
      'authToken',
      'db_password',
      'x-api-key',
      'set-cookie',
    ];

    test('JSON-quoted compound keys', () {
      final input =
          '{${keys.map((k) => '"$k":"val2215$k"').join(',')},'
          '"Authorization":"Token authval2215","port":443}';
      final out = scrubDiagnosticText(input);
      for (final k in keys) {
        expect(out, isNot(contains('val2215$k')), reason: k);
      }
      expect(out, isNot(contains('authval2215')));
      expect(out, contains('443'));
    });

    test('assignment + keyword-then compound keys', () {
      final input = [
        for (final k in keys) '$k=assign2215$k',
        'Authorization: Token headerval2215',
        'Authorization: Digest username="u2215", response="r2215"',
        'set-cookie: session=sess2215; Path=/',
        'sshPassword thenval2215',
        'authToken is thenval2215b',
      ].join(' ');
      final out = scrubDiagnosticText(input);
      for (final k in keys) {
        expect(out, isNot(contains('assign2215$k')), reason: k);
      }
      for (final v in [
        'headerval2215',
        'u2215',
        'r2215',
        'sess2215',
        'thenval2215',
      ]) {
        expect(out, isNot(contains(v)), reason: v);
      }
    });

    test('prose preserved', () {
      const prose =
          'the user connected at 03:54:02, password is missing, '
          'password reset link, authToken expired, secretKey rotation, '
          'Authorization failed, Authorization: required, '
          'host unreachable, server error, exit code 23';
      expect(scrubDiagnosticText(prose), prose);
    });

    test('blob secret-key endsWith completed', () {
      final values = diagnosticSecretValues(
        '{"lanSharePass":112233,"set-cookie":445566,'
        '"Authorization":778899,"sshUser":101010,"port":443}',
      ).toList();
      expect(values, containsAll(['112233', '445566', '778899', '101010']));
      expect(values, isNot(contains('443')));
    });

    test('Kotlin CrashLog mirrors compound keys', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      expect(kt, contains('secretSuffix'));
      // PIN UPDATED by build 2217 (Medium C1): authorization
      // takes the repeating suffix tail.
      expect(
        kt,
        contains('authorization(?:[_-]?\\\\d+)?(?:[_-]?(?:id|hash|code|value|material))*(?:[_-]?\\\\d+)?|'),
      );
      expect(kt, contains('set-cookie|cookie'));
    });
  });

  group('Medium 4 deleted identifiers + digest', () {
    test('identifier list incl. new fields', () {
      final p = _p(Protocol.vless)
        ..pqv = 'pqv2215'
        ..tlsCertPin = 'pin2215'
        ..sshHostKeyPin = 'sshpin2215'
        ..verifyPeerCertByName = 'vcn2215.example'
        ..xdnsDomain = 'xdns2215.example'
        ..wgFallbackEndpoints = 'fallback2215.example:51820';
      final ids = diagnosticProfileIdentifiers(p.toJson());
      expect(
        ids,
        containsAll([
          'n2215',
          '188.114.99.0',
          'pqv2215',
          'pin2215',
          'sshpin2215',
          'vcn2215.example',
          'xdns2215.example',
          'fallback2215.example:51820',
        ]),
      );
    });

    test('tombstone + manual delete scrub-known', () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('app/android'),
        (call) async => true,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel('app/android'),
          null,
        ),
      );
      final xray = XrayController();
      final sub = Subscription(id: 'sub2215', name: 'Sub2215');
      final tomb = _p(Protocol.vless)
        ..name = 'tomb2215'
        ..address = 'tomb2215.example'
        ..subscriptionId = 'sub2215';
      sub.deletedProfileData = {'k1': tomb.toJson()};
      xray.subscriptions = [sub];
      expect(xray.diagnosticKnownSecrets, contains('tomb2215'));
      expect(xray.diagnosticKnownSecrets, contains('tomb2215.example'));

      final manual = _p(Protocol.trojan)
        ..name = 'manual2215'
        ..address = 'manual2215.example';
      xray.profiles = [manual];
      await xray.deleteProfile(manual);
      expect(xray.profiles, isEmpty);
      expect(xray.diagnosticKnownSecrets, contains('manual2215'));
      expect(xray.diagnosticKnownSecrets, contains('manual2215.example'));
      final scrubbed = scrubDiagnosticText(
        'dial manual2215.example for manual2215',
        knownSecrets: xray.diagnosticKnownSecrets,
      );
      expect(scrubbed, isNot(contains('manual2215')));
      xray.dispose();
    });

    test('digest shape/stage/reason scrub', () {
      final now = DateTime(2026, 12, 19, 12);
      final journal = ProblemJournal([
        ProblemEvent(
          atMs: now.millisecondsSinceEpoch,
          type: ProblemTypes.connectFailure,
          engine: 'V2Ray',
          profileName: 'gone2215',
          shape: 'VLESS gone2215.example',
          stage: 'dial gone2215.example',
          reason: 'failed gone2215',
        ),
      ]);
      final digest = journal.digestText(
        now,
        knownSecrets: const ['gone2215', 'gone2215.example'],
      );
      expect(digest, isNot(contains('gone2215')));
      final oneTap = oneTapReportText(
        journal,
        now: now,
        appLine: 'App 2.2.0 (build 2215)',
        knownSecrets: const ['gone2215', 'gone2215.example'],
      );
      expect(oneTap, isNot(contains('gone2215')));
    });
  });

  group('A1 raw-JSON guards', () {
    String config({
      required String network,
      String security = '',
      Map<String, dynamic> streamExtra = const {},
    }) => jsonEncode({
      'remarks': 'raw2215',
      'outbounds': [
        {
          'protocol': 'vless',
          'settings': {
            'address': '188.114.99.0',
            'port': 443,
            'id': '11111111-2222-3333-4444-555555555555',
          },
          'streamSettings': {
            'network': network,
            if (security.isNotEmpty) 'security': security,
            ...streamExtra,
          },
        },
      ],
    });

    test('stray blocks do not clobber the real transport', () {
      final profiles = parseSubscription(
        config(
          network: 'ws',
          security: 'tls',
          streamExtra: {
            'wsSettings': {
              'path': '/real2215',
              'headers': {'Host': 'real.example'},
            },
            'grpcSettings': {
              'serviceName': 'stray2215',
              'authority': 'stray.example',
            },
            'xhttpSettings': {'path': '/stray', 'host': 'stray.example'},
            'httpupgradeSettings': {
              'path': '/stray2',
              'host': 'stray2.example',
            },
            'httpSettings': {
              'path': '/stray3',
              'host': ['stray3.example'],
            },
            'tlsSettings': {'serverName': 'tls2215.example'},
            'realitySettings': {
              'serverName': 'reality2215.example',
              'publicKey': 'straykey2215',
              'shortId': 'abcd',
            },
          },
        ),
      );
      expect(profiles, hasLength(1));
      final p = profiles.single;
      expect(p.path, '/real2215');
      expect(p.host, 'real.example');
      expect(p.serviceName, isEmpty);
      expect(p.grpcAuthority, isEmpty);
      expect(p.sni, 'tls2215.example');
      expect(p.publicKey, isEmpty);
      expect(p.shortId, isEmpty);
    });

    test('matching blocks still apply (grpc/xhttp/reality)', () {
      final grpc = parseSubscription(
        config(
          network: 'grpc',
          security: 'reality',
          streamExtra: {
            'grpcSettings': {
              'serviceName': 'svc2215',
              'authority': 'auth2215.example',
            },
            'wsSettings': {'path': '/stray'},
            'realitySettings': {
              'serverName': 'reality2215.example',
              'publicKey': 'key2215',
              'shortId': 'abcd',
            },
            'tlsSettings': {'serverName': 'tls2215.example'},
          },
        ),
      ).single;
      expect(grpc.serviceName, 'svc2215');
      expect(grpc.grpcAuthority, 'auth2215.example');
      expect(grpc.path, isEmpty);
      expect(grpc.sni, 'reality2215.example');
      expect(grpc.publicKey, 'key2215');

      final xhttp = parseSubscription(
        config(
          network: 'xhttp',
          streamExtra: {
            'xhttpSettings': {
              'path': '/xh2215',
              'host': 'xh.example',
              'mode': 'stream-one',
            },
            'httpSettings': {
              'path': '/stray',
              'host': ['stray.example'],
            },
          },
        ),
      ).single;
      expect(xhttp.path, '/xh2215');
      expect(xhttp.host, 'xh.example');
    });
  });

  group('A2 kcp/tcp share links', () {
    test('vless + vmess round-trip tuning and header detail', () {
      for (final protocol in [Protocol.vless, Protocol.vmess]) {
        final p = _p(protocol)
          ..network = 'kcp'
          ..kcpMtu = 1200
          ..kcpTti = 30
          ..kcpUplinkCapacity = 20
          ..kcpDownlinkCapacity = 80
          ..tcpHeaderMethod = 'PUT'
          ..tcpHeaderHeaders = '{"X-Test":["h2215"]}'
          ..tcpHeaderResponse = '{"status":"200"}';
        final back = parseLink(profileToLink(p))!;
        expect(back.kcpMtu, 1200, reason: protocol.name);
        expect(back.kcpTti, 30, reason: protocol.name);
        expect(back.kcpUplinkCapacity, 20, reason: protocol.name);
        expect(back.kcpDownlinkCapacity, 80, reason: protocol.name);
        expect(back.tcpHeaderMethod, 'PUT', reason: protocol.name);
        expect(back.tcpHeaderHeaders, contains('h2215'), reason: protocol.name);
        expect(back.tcpHeaderResponse, contains('200'), reason: protocol.name);
        // Identity strips them (refresh match survives).
        final plain = _p(protocol)..network = 'kcp';
        expect(
          profileIdentityLink(p),
          profileIdentityLink(plain),
          reason: protocol.name,
        );
      }
    });

    test('refresh carry present in controller (source lock)', () {
      final xc = _src('xray/xray_controller.dart');
      expect(xc, contains('p.kcpMtu = old.kcpMtu'));
      expect(xc, contains('p.tcpHeaderHeaders = old.tcpHeaderHeaders'));
      expect(xc, contains('p.tcpHeaderResponse = old.tcpHeaderResponse'));
    });
  });

  group('A3 Concord tcp header detail', () {
    Profile tcpHeader() => _p(Protocol.vless)
      ..uuidOrPassword = '11111111-2222-3333-4444-555555555555'
      ..finalMask = ''
      ..network = 'tcp'
      ..headerType = 'http'
      ..path = '/cam2215'
      ..host = 'cam2215.example'
      ..tcpHeaderMethod = 'PUT'
      ..tcpHeaderHeaders = '{"User-Agent":["ua2215"],"X-Test":"x2215"}';

    test('method/headers emit into http-opts', () {
      final p = tcpHeader();
      expect(concordConfigError(p), isNull);
      final yaml = buildConcordConfig(p);
      expect(yaml, contains('http-opts:'));
      expect(yaml, contains('PUT'));
      expect(yaml, contains('ua2215'));
      expect(yaml, contains('x2215'));
      expect(yaml, contains('cam2215.example'));
    });

    test('response / stray detail refuse by name', () {
      final withResponse = tcpHeader()..tcpHeaderResponse = '{"status":"200"}';
      expect(concordConfigError(withResponse), contains('TCP header response'));
      final stray = tcpHeader()..network = 'ws';
      expect(concordConfigError(stray), contains('TCP header detail'));
      final malformed = tcpHeader()..tcpHeaderHeaders = '{not json';
      expect(concordConfigError(malformed), contains('TCP header detail'));
    });
  });

  group('B1/B2 size + busy semantics', () {
    testWidgets('connect pill and ghost button are 48dp', (tester) async {
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              regionHopConnectPill('Connect', () {}, filled: false),
              MapGhostButton(icon: Icons.refresh, label: 'Ping', onTap: () {}),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.text('Connect').first).height, greaterThan(0));
      final pill = find.ancestor(
        of: find.text('Connect'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(pill.first).height, greaterThanOrEqualTo(48));
      final ghost = find.ancestor(
        of: find.text('Ping'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(ghost.first).height, greaterThanOrEqualTo(48));
    });

    testWidgets('busy pill/action announce disabled + busy', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              regionHopConnectPill('Connect', null, filled: false, busy: true),
              MapActionPill(
                icon: Icons.refresh,
                label: 'Import',
                busy: true,
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      expect(find.bySemanticsLabel(RegExp('Connect.*busy')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Import.*busy')), findsOneWidget);
      semantics.dispose();
    });
  });

  group('B3 Qeli chips + EmberChip action chips', () {
    testWidgets('profile name in chip labels, selected announced', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final qeli = QeliController();
      qeli.profiles = [
        QeliProfile(
          id: 'q2215a',
          name: 'Alpha2215',
          ini: buildQeliIni(
            host: '188.114.99.0',
            port: 443,
            user: 'u2215',
            pass: 'p2215',
          ),
        ),
        QeliProfile(
          id: 'q2215b',
          name: 'Beta2215',
          ini: buildQeliIni(
            host: '188.114.99.1',
            port: 443,
            user: 'u2215',
            pass: 'p2215',
          ),
        ),
      ];
      qeli.selectedId = 'q2215a';
      await tester.pumpWidget(_app(QeliServersView(qeli: qeli)));
      expect(
        find.bySemanticsLabel(RegExp('Alpha2215, selected')),
        findsWidgets,
      );
      expect(find.bySemanticsLabel(RegExp('Ping Beta2215')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Delete Alpha2215')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Select Beta2215')), findsOneWidget);
      semantics.dispose();
      qeli.dispose();
    });

    testWidgets('action chip has no selected state', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app(EmberChip(label: 'Ping', onTap: () {})));
      final node = tester.getSemantics(find.bySemanticsLabel('Ping'));
      expect(node.flagsCollection.isSelected, Tristate.none);
      // The spurious state is the hasSelectedState flag:
      // an action chip must not carry it at all.
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
      // Source lock: nullable selected, passed through.
      final theme = _src('ui/ember/ember_theme.dart');
      expect(theme, contains('final bool? selected;'));
      expect(theme, isNot(contains('selected: selected ?? false')));
    });
  });

  group('B4/B5 stale word, Preparing fa, editor guards', () {
    test('stale word + Preparing localized + captured l', () {
      expect(
        _src('ui/ember/ember_servers.dart'),
        contains('emberServersStaleWord'),
      );
      final mb = _src('ui/ember/mozilla_bootstrap.dart');
      expect(mb, contains('arenaPhasePreparing'));
      expect(mb, isNot(contains("'Preparing")));
      final pe = _src('ui/ember/profile_editor.dart');
      expect(pe, contains('final l = AppLocalizations.of(context);'));
      expect(pe, contains('l.emberProfileEditorConfigValidationUnavailable'));
      expect(pe, contains('l.emberProfileEditorCoreRejectedTheShaped'));
    });

    test('fa Preparing exists', () async {
      final l = await AppLocalizations.delegate.load(const Locale('fa'));
      expect(l.arenaPhasePreparing, isNot('Preparing'));
      expect(l.qeliSelected, isNot('selected'));
      expect(l.emberServersStaleWord, isNot('stale'));
    });
  });

  group('C1 sensitive clipboard', () {
    test('native flag + persisted expiry + resume check', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/SensitiveClipboard.kt',
      ).readAsStringSync();
      expect(kt, contains('EXTRA_IS_SENSITIVE'));
      expect(kt, contains('KEY_EXPIRY'));
      expect(kt, contains('checkOnResume'));
      expect(kt, contains('clearPrimaryClip'));
      // Only the hash persists, never the text.
      expect(kt, contains('sha256(text)'));
      expect(kt, isNot(contains('putString(KEY_HASH, text)')));
      final main = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt',
      ).readAsStringSync();
      expect(main, contains('"copySensitive"'));
      expect(main, contains('SensitiveClipboard.checkOnResume(this)'));
      expect(
        _src('ui/ember/map_widgets.dart'),
        contains('copySensitiveNative'),
      );
    });
  });

  group('version', () {
    test('2215 pins', () {
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('version: 2.2.0+2224'),
      );
      expect(_src('app_info.dart'), contains("defaultValue: '2223'"));
    });
  });
}
