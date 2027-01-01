/// Build 2214 regression lock: independent rescan 2213
/// findings — Medium A finalMask dropped on ss/socks/
/// http/WG/Hy2, Medium B Qeli delete confirm, Medium C
/// scrub holes (JSON-quoted keys, keyword variants,
/// multi-word quoted, numeric leaves), Lows A1 raw-JSON
/// network guards, A2 Qeli start timeout, A3 KCP/TCP
/// round-trip, B1 RegionHop measured name, B2 48dp
/// buttons, B3 Qeli dropdown/import names, B4 Mozilla
/// stale + busy semantics, B5 chip selected state, B6
/// incomplete locales not offered, C1 knownSecrets,
/// C2 problem-report name scrub, C3 clipboard self-clear.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/qeli/qeli_controller.dart';
import 'package:firefox_vpn/qeli/qeli_link.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/map_widgets.dart';
import 'package:firefox_vpn/ui/ember/qeli_pages.dart';
import 'package:firefox_vpn/ui/ember/regionhop_page.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/problem_report.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

Future<void> _loadRoboto() async {
  final fontDirs = [
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
    '${Platform.environment['HOME']}/workspace/flutter/bin/cache/artifacts/material_fonts',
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

Profile _p(
  Protocol protocol, {
  String finalMask = '{"tcp":[{"type":"merge","settings":{"times":3}}]}',
}) => Profile(
  id: 'p2214-${protocol.name}',
  name: 'n2214',
  protocol: protocol,
  address: '188.114.99.0',
  port: 443,
  uuidOrPassword: 'cred2214',
  method: 'aes-256-gcm',
  username: 'user2214',
  secretKey: 'wgsecret2214',
  peerPublicKey: 'wgpeer2214',
  finalMask: finalMask,
);

Map _stream(Profile p) =>
    buildOutbound(p, XraySettings())!['streamSettings'] as Map;

void main() {
  setUpAll(_loadRoboto);

  group('Medium A finalMask merges on every branch', () {
    test('ss/socks/http/WG keep the profile finalMask', () {
      for (final protocol in [
        Protocol.shadowsocks,
        Protocol.socks,
        Protocol.http,
        Protocol.wireguard,
      ]) {
        final fm = _stream(_p(protocol))['finalmask'] as Map?;
        expect(fm, isNotNull, reason: protocol.name);
        expect(
          ((fm!['tcp'] as List).single as Map)['type'],
          'merge',
          reason: protocol.name,
        );
      }
    });

    test('Hy2 merges over salamander + quicParams', () {
      final p =
          _p(
              Protocol.hysteria2,
              finalMask:
                  '{"udp":[{"type":"noise","settings":{"noise":[]}}],'
                  '"tcp":[{"type":"merge"}]}',
            )
            ..obfs = 'salamander'
            ..obfsPassword = 'salamanderpass2214'
            ..hyCongestion = 'bbr-standard'
            ..upMbps = 50
            ..downMbps = 100;
      final fm = _stream(p)['finalmask'] as Map;
      final udp = fm['udp'] as List;
      // Built salamander survives in front of the stored list.
      expect(udp.map((e) => (e as Map)['type']), ['salamander', 'noise']);
      expect(fm['quicParams'], isNotNull);
      expect(((fm['tcp'] as List).single as Map)['type'], 'merge');
    });

    test('Hy2 stored quicParams wins over built', () {
      final p =
          _p(
              Protocol.hysteria2,
              finalMask: '{"quicParams":{"congestion":"reno"}}',
            )
            ..hyCongestion = 'bbr-standard'
            ..upMbps = 50
            ..downMbps = 100;
      final fm = _stream(p)['finalmask'] as Map;
      expect((fm['quicParams'] as Map)['congestion'], 'reno');
    });

    test('no finalMask = no finalmask key (byte-identical default)', () {
      for (final protocol in [
        Protocol.shadowsocks,
        Protocol.socks,
        Protocol.http,
        Protocol.wireguard,
        Protocol.hysteria2,
      ]) {
        expect(
          _stream(_p(protocol, finalMask: ''))['finalmask'],
          isNull,
          reason: protocol.name,
        );
      }
    });
  });

  group('Medium C scrub holes', () {
    test('JSON-quoted keys, variants, numeric leaf', () {
      final out = scrubDiagnosticText(
        '{"password":"hunter2x","api_key":"AKIA2214SECRET",'
        '"user":"bob2214","username":"alice2214",'
        '"privateKey":"pk2214secret","pwd":"pwd2214secret",'
        '"passphrase":"phrase2214secret"}',
      );
      for (final v in [
        'hunter2x',
        'AKIA2214SECRET',
        'bob2214',
        'alice2214',
        'pk2214secret',
        'pwd2214secret',
        'phrase2214secret',
      ]) {
        expect(out, isNot(contains(v)), reason: v);
      }
      final numeric = scrubDiagnosticText('{"password":123456,"port":443}');
      expect(numeric, isNot(contains('123456')));
      expect(numeric, contains('443'));
    });

    test('keyword variants in assignment shapes', () {
      final out = scrubDiagnosticText(
        'pwd=hunter2x passphrase: correcthorse2214 '
        'privateKey=abc2214 username: bob2214 user=alice2214 '
        'api_key=key2214secret',
      );
      for (final v in [
        'hunter2x',
        'correcthorse2214',
        'abc2214',
        'bob2214',
        'alice2214',
        'key2214secret',
      ]) {
        expect(out, isNot(contains(v)), reason: v);
      }
    });

    test('multi-word quoted password whole', () {
      for (final input in [
        'password: "correct horse battery staple" tail',
        "password 'correct horse battery' tail",
        'passphrase is "four word secret phrase" tail',
      ]) {
        final out = scrubDiagnosticText(input);
        expect(out, isNot(contains('horse')), reason: input);
        expect(out, isNot(contains('battery')), reason: input);
        expect(out, isNot(contains('phrase"')), reason: input);
        expect(out, contains('tail'), reason: input);
      }
    });

    test('prose and clock preserved', () {
      const prose =
          'the user connected at 03:54:02, password is missing, '
          'host unreachable, server error, exit code 23, '
          'user agent string, password reset link, '
          'key rotation policy, username field is empty';
      expect(scrubDiagnosticText(prose), prose);
    });

    test('numeric blob leaves are known secrets', () {
      final values = diagnosticSecretValues(
        '{"password":123456,"port":443,"nested":{"api_key":998877}}',
      ).toList();
      expect(values, contains('123456'));
      expect(values, contains('998877'));
      expect(values, isNot(contains('443')));
      expect(
        diagnosticSecretValues('password=123456;port=443'),
        contains('123456'),
      );
    });

    test('Kotlin CrashLog mirrors the shapes', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      expect(kt, contains('secretKeyword'));
      // PIN UPDATED 2216 (Medium C1): passcode joined.
      expect(kt, contains('passphrase|password|passwd|passcode|pwd'));
      expect(kt, contains('username|user'));
      expect(kt, contains('private[_-]?key|api[_-]?key'));
    });
  });

  group('A1/A3 raw JSON guards + round-trip', () {
    String doc(Map stream) => jsonEncode({
      'outbounds': [
        {
          'protocol': 'vless',
          'settings': {
            'address': '188.114.99.0',
            'port': 443,
            'id': '11111111-2222-3333-4444-555555555555',
          },
          'streamSettings': stream,
        },
      ],
    });

    test('stray kcp/tcp blocks do not clobber a ws profile', () {
      final p = parseSubscription(
        doc({
          'network': 'ws',
          'security': 'none',
          'wsSettings': {'path': '/ws2214'},
          'kcpSettings': {'seed': 'seed2214'},
          'tcpSettings': {
            'header': {
              'type': 'http',
              'request': {
                'path': ['/tcp2214'],
                'headers': {
                  'Host': ['tcp2214.example'],
                },
              },
            },
          },
        }),
      ).single;
      expect(p.path, '/ws2214');
      expect(p.headerType, isNot('http'));
      expect(p.host, isNot(contains('tcp2214')));
    });

    test('kcp tuning round-trips import -> builder -> store', () {
      final p = parseSubscription(
        doc({
          'network': 'kcp',
          'security': 'none',
          'kcpSettings': {
            'mtu': 1200,
            'tti': 30,
            'uplinkCapacity': 20,
            'downlinkCapacity': 80,
            'seed': 'seed2214',
          },
        }),
      ).single;
      expect(p.kcpMtu, 1200);
      expect(p.kcpTti, 30);
      expect(p.kcpUplinkCapacity, 20);
      expect(p.kcpDownlinkCapacity, 80);
      final kcp = _stream(p)['kcpSettings'] as Map;
      expect(kcp['mtu'], 1200);
      expect(kcp['tti'], 30);
      expect(kcp['uplinkCapacity'], 20);
      expect(kcp['downlinkCapacity'], 80);
      final back = Profile.fromJson(p.toJson());
      expect(back.kcpMtu, 1200);
      expect(back.kcpDownlinkCapacity, 80);
      // Defaults stay the pre-2214 constants.
      final d = _p(Protocol.vless)..network = 'kcp';
      final dk = _stream(d)['kcpSettings'] as Map;
      expect(dk['mtu'], 1350);
      expect(dk['tti'], 50);
      expect(dk['uplinkCapacity'], 12);
      expect(dk['downlinkCapacity'], 100);
    });

    test('tcp header method/headers/response round-trip (raw too)', () {
      for (final network in ['tcp', 'raw']) {
        final p = parseSubscription(
          doc({
            'network': network,
            'security': 'none',
            'tcpSettings': {
              'header': {
                'type': 'http',
                'request': {
                  'method': 'PUT',
                  'path': ['/cam2214'],
                  'headers': {
                    'Host': ['cdn2214.example'],
                    'X-Custom': ['v2214'],
                  },
                },
                'response': {
                  'version': '1.1',
                  'status': '200',
                  'reason': 'OK',
                  'headers': {
                    'Content-Type': ['text/html'],
                  },
                },
              },
            },
          }),
        ).single;
        expect(p.tcpHeaderMethod, 'PUT', reason: network);
        final header = (_stream(p)['tcpSettings'] as Map)['header'] as Map;
        final request = header['request'] as Map;
        expect(request['method'], 'PUT', reason: network);
        expect(
          ((request['headers'] as Map)['X-Custom'] as List).first,
          'v2214',
          reason: network,
        );
        expect(
          ((request['headers'] as Map)['Host'] as List).first,
          'cdn2214.example',
          reason: network,
        );
        expect((header['response'] as Map)['status'], '200', reason: network);
        final back = Profile.fromJson(p.toJson());
        expect(back.tcpHeaderMethod, 'PUT', reason: network);
        expect(back.tcpHeaderResponse, contains('200'), reason: network);
      }
    });
  });

  group('B1/B2 RegionHop measured name + 48dp', () {
    double paintedWidth(String text, double size, TextScaler scaler) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: Ember.numeral.copyWith(fontSize: size, fontFamily: 'Roboto'),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    test('wide glyphs and localized length fit the 118 slot', () {
      for (final name in ['DE', 'WMW', 'NETHERLANDS', 'آلمان-شمالی']) {
        for (final scale in [1.0, 1.3, 2.0]) {
          final scaler = TextScaler.linear(scale);
          final size = regionHopCodeFontSize(name, textScaler: scaler);
          expect(
            paintedWidth(name, size, scaler),
            lessThanOrEqualTo(112.5),
            reason: '$name @$scale size $size',
          );
        }
      }
      // Wide glyphs step down harder than narrow ones
      // (measured in Roboto, the device face).
      const roboto = TextStyle(
        fontFamily: 'Roboto',
        fontWeight: FontWeight.w200,
      );
      expect(
        regionHopCodeFontSize('WWW', baseStyle: roboto),
        lessThan(regionHopCodeFontSize('III', baseStyle: roboto)),
      );
      expect(regionHopCodeFontSize('DE'), Ember.fontCode);
    });

    testWidgets('small button is 48dp tall', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: regionHopSmallButton('Check', () {})),
        ),
      );
      expect(
        tester.getSize(find.byType(TextButton)).height,
        greaterThanOrEqualTo(48),
      );
    });
  });

  group('Medium B + B3 Qeli delete confirm, names', () {
    testWidgets('delete confirms, cancel keeps, confirm deletes + feedback', (
      tester,
    ) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      // Build 2262 (scan 14): delete now requires a
      // confirmed store write before the vault entry is
      // destroyed, so the harness runs a LOADED
      // controller (the production state) backed by a
      // temp store directory.
      final storeDir = Directory.systemTemp.createTempSync('qeli2214');
      addTearDown(() => storeDir.deleteSync(recursive: true));
      messenger.setMockMethodCallHandler(
        const MethodChannel('app/android'),
        (call) async => switch (call.method) {
          'noBackupDir' || 'dataDir' => storeDir.path,
          // Void channel calls must answer null, or the
          // checked delete reads a cast failure as a
          // vault failure (build 2262 scan 14).
          'secretDelete' => null,
          _ => true,
        },
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel('app/android'),
          null,
        ),
      );
      final qeli = QeliController();
      await tester.runAsync(() => qeli.load());
      qeli.profiles = [
        QeliProfile(
          id: 'q2214',
          name: 'Qeli2214',
          ini: buildQeliIni(
            host: '188.114.99.0',
            port: 443,
            user: 'u2214',
            pass: 'p2214',
          ),
        ),
      ];
      qeli.selectedId = 'q2214';
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: QeliServersView(qeli: qeli)),
        ),
      );
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Qeli2214'), findsWidgets);
      expect(qeli.profiles, hasLength(1));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(qeli.profiles, hasLength(1));
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      // Confirm button in the dialog.
      // The confirmed store write is real file I/O, so
      // the confirm tap runs in real async (a fake-zone
      // I/O chain never completes); pumpAndSettle would
      // also advance the fake clock past the feedback
      // SnackBar's lifetime.
      await tester.tap(find.text('Delete').last);
      // The confirmed store write is real file I/O:
      // alternate real-async waits with fake-zone pumps
      // until the feedback lands (pumpAndSettle would
      // advance the fake clock past the SnackBar).
      for (var i = 0; i < 60; i++) {
        await tester.pump();
        if (find.text('Profile deleted').evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(qeli.profiles, isEmpty);
      expect(find.text('Profile deleted'), findsOneWidget);
      qeli.dispose();
    });

    testWidgets('import label + dropdown accessible names', (tester) async {
      final semantics = tester.ensureSemantics();
      final qeli = QeliController();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: QeliServersView(qeli: qeli)),
        ),
      );
      await tester.tap(find.text('Import'));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.decoration?.labelText, isNotNull);
      expect(field.decoration?.labelText, isNotEmpty);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add manually'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Protocol')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Mode')), findsWidgets);
      semantics.dispose();
      qeli.dispose();
    });
  });

  group('A2 Qeli start timeout parity', () {
    test('3 minutes + cancel parked on timeout (source lock)', () {
      final src = _src('qeli/qeli_platform.dart');
      expect(src, contains('Duration(minutes: 3)'));
      expect(src, contains('on TimeoutException'));
      expect(src, contains("'qeliStop'"));
      expect(src, isNot(contains('Duration(seconds: 60)')));
    });
  });

  group('B4/B5 semantics pins', () {
    test('Mozilla stale marker + ghost busy + chip selected', () {
      expect(
        _src('ui/ember/ember_servers.dart'),
        contains('emberServersStalePing'),
      );
      final mw = _src('ui/ember/map_widgets.dart');
      expect(mw, contains('emberA11yBusy'));
      expect(mw, contains('enabled: !busy && onTap != null'));
      final pe = _src('ui/ember/profile_editor.dart');
      expect(pe, contains('selected: value.text == preset'));
      expect(pe, contains('selected: value.text.isEmpty'));
    });

    testWidgets('ghost button busy announces disabled + busy', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MapGhostButton(
              icon: Icons.refresh,
              label: 'Ping',
              busy: true,
              onTap: () {},
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel(RegExp('Ping.*busy')), findsOneWidget);
      semantics.dispose();
    });
  });

  group('B6 incomplete locales not offered', () {
    test('picker list is en/fa, ARB files kept, resolution en/fa', () {
      expect(AppSettings.supportedLanguages, ['en', 'fa']);
      expect(AppSettings.languageFor(const Locale('ru')), 'en');
      expect(AppSettings.languageFor(const Locale('fa')), 'fa');
      expect(
        AppSettings.languageForList(const [Locale('ar'), Locale('fa')]),
        'fa',
      );
      // ARB files stay for a future complete locale.
      expect(File('lib/l10n/app_ru.arb').existsSync(), isTrue);
      expect(File('lib/l10n/app_ar.arb').existsSync(), isTrue);
      // en/fa complete: same key count.
      int keys(String f) => (jsonDecode(File(f).readAsStringSync()) as Map).keys
          .where((k) => !k.toString().startsWith('@'))
          .length;
      expect(keys('lib/l10n/app_fa.arb'), keys('lib/l10n/app_en.arb'));
    });
  });

  group('C1/C2/C3', () {
    test('knownSecrets carries path/service/authority/ech/reserved', () {
      final c = XrayController();
      final p = _p(Protocol.vless)
        ..path = '/secretpath2214'
        ..serviceName = 'svc2214'
        ..grpcAuthority = 'auth2214.example'
        ..echConfigList = 'ech2214blob'
        ..reserved = '11,22,33';
      c.profiles = [p];
      final secrets = c.diagnosticKnownSecrets;
      for (final v in [
        '/secretpath2214',
        'svc2214',
        'auth2214.example',
        'ech2214blob',
        '11,22,33',
      ]) {
        expect(secrets, contains(v), reason: v);
      }
    });

    test('problem report scrubs profile names like diagnostics', () {
      final now = DateTime(2026, 12, 19, 10, 0);
      final journal = ProblemJournal([
        ProblemEvent(
          atMs: now.millisecondsSinceEpoch,
          type: ProblemTypes.connectFailure,
          engine: 'V2Ray',
          profileName: 'MySecretName2214',
          shape: 'VLESS · ws+tls',
          stage: 'dial',
          reason: 'code-x',
        ),
      ]);
      final digest = journal.digestText(
        now,
        knownSecrets: const ['MySecretName2214'],
      );
      expect(digest, isNot(contains('MySecretName2214')));
      expect(digest, contains('<redacted>'));
      final report = oneTapReportText(
        journal,
        now: now,
        appLine: 'App 2.2.0 (build 2214)',
        knownSecrets: const ['MySecretName2214'],
      );
      expect(report, isNot(contains('MySecretName2214')));
      // Callers pass the diagnostics known secrets.
      expect(
        _src('ui/ember/daily_report_page.dart'),
        contains('knownSecrets: xray.diagnosticKnownSecrets'),
      );
      expect(
        _src('ui/ember/diagnostics_qr_dialog.dart'),
        contains('knownSecrets: widget.xray.diagnosticKnownSecrets'),
      );
    });

    test('raw clipboard copies use copySensitive', () {
      final overview = _src('ui/overview_page.dart');
      expect(overview, contains('copySensitive(address)'));
      expect(overview, isNot(contains('Clipboard.setData')));
      final iran = _src('ui/ember/iran_pages_2147.dart');
      expect(iran, contains('copySensitive(r.host)'));
      expect(iran, isNot(contains('Clipboard.setData')));
    });
  });

  test('version pin 2214', () {
    expect(_src('app_info.dart'), contains("defaultValue: '2262'"));
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: 2.2.0+2262'),
    );
  });
}
