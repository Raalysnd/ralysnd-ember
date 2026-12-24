/// Build 2239 — WireGuard profiles appearance (owner-approved
/// sample 2026-12-24 «خوبه اصلاحاتو انجام بده»).
///
/// Each owner-created profile is a black+ember glass card:
/// Connected / Not connected + plain coloured ping (no pill,
/// green <=120, yellow 121-399, red >=400), full name and
/// endpoint wrapping with no ellipsis, live DOWNLOAD/UPLOAD
/// rates on the connected profile, TOTAL DOWN/UP on every
/// profile, full-width Connect outline / Disconnect filled
/// orange. Appearance only — values are the controller's real
/// downRate/upRate and the profiles' stored totals; Edit /
/// Copy link / Export .conf / Delete and the imports stay.
///
/// Screenshot verification is opt-in (writes a PNG outside
/// the repo, fresh filename):
///
///   EMBER_VISUAL_CAPTURE=1 flutter test \
///     test/build2239_wireguard_profiles_test.dart
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/wireguard_pages.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:firefox_vpn/xray/xray_platform.dart';

import 'widget_test.dart' as wt;

String src(String rel) => File(rel).readAsStringSync();

final bool _capture = Platform.environment['EMBER_VISUAL_CAPTURE'] == '1';
final GlobalKey _shotKey = GlobalKey();

const _gb = 1024 * 1024 * 1024;
const _mb = 1024 * 1024;
const _kb = 1024;

XrayController _sampleXray() {
  final xray = XrayController();
  addTearDown(xray.dispose);
  xray.profiles = [
    Profile(
      id: 'wg1',
      name: 'My Frankfurt profile',
      protocol: Protocol.wireguard,
      address: '162.159.192.1',
      port: 2408,
      delayMs: 84,
      secretKey: 'fixture-key-1',
      localAddress: '172.16.0.2/32',
      wgAllowedIPs: '0.0.0.0/0, ::/0',
      totalDownBytes: (13.6 * _gb).round(),
      totalUpBytes: 673 * _mb,
    ),
    Profile(
      id: 'wg2',
      name: 'Home server — Tehran relay',
      protocol: Protocol.wireguard,
      address: '185.143.232.10',
      port: 51820,
      delayMs: 286,
      secretKey: 'fixture-key-2',
      localAddress: '10.0.0.2/32',
      wgAllowedIPs: '0.0.0.0/0, ::/0',
      totalDownBytes: (1.2 * _gb).round(),
      totalUpBytes: 98 * _mb,
    ),
    Profile(
      id: 'wg3',
      name: 'AmneziaWG backup profile',
      protocol: Protocol.wireguard,
      address: 'engage.cloudflareclient.com',
      port: 2408,
      delayMs: 512,
      totalDownBytes: 337 * _kb,
      totalUpBytes: 240 * _kb,
      awgJc: '4',
      secretKey: 'fixture-key-3',
      localAddress: '172.16.0.3/32',
      wgAllowedIPs: '0.0.0.0/0, ::/0',
    ),
  ];
  xray.selectedProfileId = 'wg1';
  xray.state = const XrayState(
    running: true,
    name: 'My Frankfurt profile',
    sinceMs: 0,
    upBytes: 0,
    downBytes: 0,
  );
  xray.downRate = (4.82 * _mb).round();
  xray.upRate = 612 * _kb;
  return xray;
}

Future<void> _loadRealFonts() async {
  Future<void> load(String family, List<String> files) async {
    if (!files.every((f) => File(f).existsSync())) return;
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = await File(f).readAsBytes();
      loader.addFont(
        Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)),
      );
    }
    await loader.load();
  }

  const dir =
      '/home/hatch/workspace/flutter/bin/cache/artifacts/material_fonts';
  await load('Roboto', [
    '$dir/Roboto-Regular.ttf',
    '$dir/Roboto-Medium.ttf',
    '$dir/Roboto-Bold.ttf',
  ]);
  await load('MaterialIcons', ['$dir/MaterialIcons-Regular.otf']);
  // The endpoint line is monospace on device; the test
  // host has no such family, so stand Roboto in for it
  // instead of rendering tofu boxes in the capture.
  await load('monospace', ['$dir/Roboto-Regular.ttf']);
}

Widget _page(XrayController xray) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Ember.bg,
  ),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    backgroundColor: Ember.bg,
    body: RepaintBoundary(
      key: _shotKey,
      child: EmberBackground(child: WireGuardServersView(xray: xray)),
    ),
  ),
);

void main() {
  setUpAll(_loadRealFonts);
  group('build 2239 wireguard profiles locks', () {
    test('row wraps fully, plain ping, real rates and totals', () {
      final page = src('lib/ui/ember/wireguard_pages.dart');
      final row = page.substring(
        page.indexOf('class _WgProfileRow'),
        page.indexOf('/// The Accounts tab in WireGuard mode'),
      );
      expect(row.contains('TextOverflow.ellipsis'), isFalse);
      // Plain coloured ping, no chip/pill for it.
      expect(row.contains("latDigits('\${p.delayMs} ms')"), isTrue);
      expect(row.contains('mapPingColor(p.delayMs)'), isTrue);
      // Live rates and stored totals are the real data.
      expect(row.contains('fmtRate(xray.downRate)'), isTrue);
      expect(row.contains('fmtRate(xray.upRate)'), isTrue);
      expect(row.contains('fmtBytes(p.totalDownBytes)'), isTrue);
      expect(row.contains('fmtBytes(p.totalUpBytes)'), isTrue);
      for (final label in [
        'DOWNLOAD',
        'UPLOAD',
        'TOTAL DOWN',
        'TOTAL UP',
        'ENGINE · WIREGUARD',
      ]) {
        expect(page.contains(label), isTrue, reason: label);
      }
      // Ping thresholds stay the house rule.
      expect(mapPingColor(120), pingColor(120));
      expect(mapPingColor(121), isNot(mapPingColor(120)));
      expect(mapPingColor(399), mapPingColor(121));
      expect(mapPingColor(400), isNot(mapPingColor(399)));
    });

    testWidgets('cards show status, ping, stats and actions', (tester) async {
      wt.stillMotion(tester);
      // Phone width, tall viewport: all three cards must be
      // built (the list is lazy) even under CI's fallback
      // font metrics, which make the cards taller than the
      // real-font local render — at 2712 the third card
      // never built on CI and its Not connected was absent.
      tester.view.physicalSize = const Size(1220, 6000);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_page(_sampleXray()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(tester.takeException(), isNull);

      expect(find.text('WireGuard configurations'), findsOneWidget);
      for (final label in [
        'Import file',
        'Paste .conf',
        'Paste link',
        'Scan QR',
        'Add manually',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Not connected'), findsNWidgets(2));
      expect(find.text('84 ms'), findsOneWidget);
      expect(find.text('286 ms'), findsOneWidget);
      expect(find.text('512 ms'), findsOneWidget);
      expect(find.text('My Frankfurt profile'), findsOneWidget);
      expect(find.text('162.159.192.1:2408'), findsOneWidget);
      expect(find.text('engage.cloudflareclient.com:2408'), findsOneWidget);
      expect(find.text('DOWNLOAD'), findsOneWidget);
      expect(find.text('UPLOAD'), findsOneWidget);
      expect(find.text('4.8 MB/s'), findsOneWidget);
      expect(find.text('612 KB/s'), findsOneWidget);
      expect(find.text('TOTAL DOWN'), findsNWidgets(3));
      expect(find.text('TOTAL UP'), findsNWidgets(3));
      expect(find.text('13.6 GB'), findsOneWidget);
      expect(find.text('673 MB'), findsOneWidget);
      expect(find.text('Disconnect'), findsOneWidget);
      expect(find.text('Connect'), findsNWidgets(2));
      for (final label in ['Edit', 'Copy link', 'Export .conf', 'Delete']) {
        expect(find.text(label), findsNWidgets(3), reason: label);
      }
      // Ping colours: green / yellow / red bands.
      Color pingColorOf(String text) =>
          tester.widget<Text>(find.text(text)).style!.color!;
      expect(pingColorOf('84 ms'), mapPingColor(84));
      expect(pingColorOf('286 ms'), mapPingColor(286));
      expect(pingColorOf('512 ms'), mapPingColor(512));
      expect(pingColorOf('84 ms'), isNot(pingColorOf('286 ms')));
      expect(pingColorOf('286 ms'), isNot(pingColorOf('512 ms')));
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('capture wireguard-profiles 1220x2712', (tester) async {
    wt.stillMotion(tester);
    // POCO X6 Pro 5G: 1220x2712 physical at DPR 2.75.
    tester.view.physicalSize = const Size(1220, 2712);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_page(_sampleXray()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final boundary =
        _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.75);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(
        '/home/hatch/workspace/ember-app/renders-2239-wireguard',
      )..createSync(recursive: true);
      File('${dir.path}/v2239-wireguard-profiles-20261224-0642.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
  }, skip: !_capture);
}
