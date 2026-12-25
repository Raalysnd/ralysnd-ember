/// Build 2237 — V2Ray appearance fundamentals (owner order
/// 2026-12-24 «نه همون ظاهر خودمون یکم مشکلات ظاهری
/// اصولیشو بگیر», rejecting redesign samples A/B).
///
/// Same design, appearance only: clipped/truncated texts
/// wrap fully, protocol/group chips wrap instead of
/// clipping at the right edge of a horizontal strip,
/// secondary text lifted faint->dim, config rows less
/// cramped, and the dotted-map scrim settles earlier so
/// header/card text is readable. No functional change.
///
/// Screenshot verification is opt-in (writes PNGs outside
/// the repo, fresh filenames):
///
///   EMBER_VISUAL_CAPTURE=1 flutter test \
///     test/build2237_v2ray_appearance_test.dart
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_servers.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

import 'widget_test.dart' as wt;

String src(String rel) => File(rel).readAsStringSync();

final bool _capture = Platform.environment['EMBER_VISUAL_CAPTURE'] == '1';
final GlobalKey _shotKey = GlobalKey();

XrayController _longNameXray() {
  final xray = XrayController();
  addTearDown(xray.dispose);
  xray.profiles = [
    Profile(
      id: 'p1',
      name:
          '🇳🇱 Netherlands Amsterdam XHTTP CDN Optimized Premium '
          'Server 04 — very long provider name that used to clip',
      protocol: Protocol.vless,
      address: 'nl2.very-long-hostname.example-provider.net',
      port: 443,
      security: 'reality',
      network: 'xhttp',
      delayMs: 132,
      subscriptionId: 'sub1',
    ),
    Profile(
      id: 'p2',
      name: 'Frankfurt · Reality',
      protocol: Protocol.vless,
      address: 'de1.example.net',
      port: 443,
      security: 'reality',
      network: 'tcp',
      delayMs: 86,
      subscriptionId: 'sub1',
    ),
    Profile(
      id: 'p3',
      name: 'Istanbul · Hysteria2 with an extra long trailing label',
      protocol: Protocol.hysteria2,
      address: 'tr1.example.net',
      port: 443,
      delayMs: 64,
      subscriptionId: 'sub2',
    ),
  ];
  xray.selectedProfileId = 'p1';
  xray.subscriptions = [
    Subscription(
      id: 'sub1',
      name: 'My Panel — Premium Unlimited Subscription With Long Name',
      url: 'https://panel.example.net/sub/token',
      profileCount: 2,
    ),
    Subscription(
      id: 'sub2',
      name: 'Backup Provider',
      url: 'https://backup.example.net/link/token',
      profileCount: 1,
    ),
  ];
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
}

void main() {
  setUpAll(_loadRealFonts);
  group('build 2237 v2ray appearance locks', () {
    test('no ellipsis truncation left on the V2Ray surface', () {
      final servers = src('lib/ui/ember/ember_servers.dart');
      final v2ray = servers.substring(servers.indexOf('class _V2rayServers'));
      expect(v2ray.contains('TextOverflow.ellipsis'), isFalse);
      expect(
        src('lib/ui/ember/profile_row.dart')
            .contains('overflow: TextOverflow.ellipsis'),
        isFalse,
      );
    });

    test('protocol chips horizontal; sub strip horizontal (2246)', () {
      // PIN UPDATED by build 2241: owner named the horizontal
      // subscription strip and approved that sample; 2237's
      // Wrap for group chips deviated.
      // PIN UPDATED by build 2246: owner screenshot — the
      // protocol Wrap spread over ~5 rows; protocol chips
      // are one horizontal scrolling row like the sub strip.
      final servers = src('lib/ui/ember/ember_servers.dart');
      final v2ray = servers.substring(servers.indexOf('class _V2rayServers'));
      expect(
        'scrollDirection: Axis.horizontal'.allMatches(v2ray).length,
        greaterThanOrEqualTo(2),
      );
    });

    test('secondary text lifted, deeper map scrim on V2Ray page', () {
      final row = src('lib/ui/ember/profile_row.dart');
      // PIN UPDATED by build 2238: the protocol segment
      // moved to its own meta line under the full-width
      // name, brighter still (MapUi.body, was dim).
      expect(
        row.contains('color: metaIsFailedTcpOnly ? Ember.red : MapUi.body'),
        isTrue,
      );
      expect(
        src('lib/ui/ember/ember_servers.dart')
            .contains('MapBackdropVisual(banded: true, bandDeep: true)'),
        isTrue,
      );
      expect(src('lib/ui/ember/map_widgets.dart').contains('bandDeep'), isTrue);
    });
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('capture v2ray-page fontScale $scale', (tester) async {
      wt.stillMotion(tester);
      // POCO X6 Pro 5G: 1220x2712 physical at DPR 2.75.
      tester.view.physicalSize = const Size(1220, 2712);
      tester.view.devicePixelRatio = 2.75;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: Brightness.dark,
            scaffoldBackgroundColor: Ember.bg,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(
            key: _shotKey,
            child: V2RayPage(xray: _longNameXray(), onOpenAccounts: () {}),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      // Decode the backdrop before capture.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      final ex = tester.takeException();
      expect(ex, isNull, reason: 'layout exception at fontScale $scale');
      final boundary =
          _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory(
          '/home/hatch/workspace/ember-app/renders-2237-v2ray',
        )..createSync(recursive: true);
        final suffix = scale == 1.0 ? '' : '-f13';
        File('${dir.path}/v2237-v2ray-page$suffix.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
    }, skip: !_capture);
  }
}
