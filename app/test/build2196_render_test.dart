/// Build 2196 renders: the new surfaces (usage ranking,
/// outbound quality, import quarantine) at the owner's
/// device size, 411x915 logical. Iteration captures:
///   flutter test --update-goldens test/build2196_render_test.dart
/// PNGs are copied to
/// ~/workspace/ember-app/build2196-renders-20261216/ for
/// the build report.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/features_2196_pages.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

import 'widget_test.dart' as wt;

void _device(WidgetTester tester) {
  tester.view.physicalSize = const Size(822, 1830);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

Widget _ground(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Ember.bg,
  ),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

XrayController _sample() {
  final xray = XrayController();
  addTearDown(xray.dispose);
  xray.profiles = [
    Profile(
      id: 'p1',
      name: 'Frankfurt · VLESS',
      protocol: Protocol.vless,
      address: 'de1.example.net',
      port: 443,
      totalUpBytes: 2 << 30,
      totalDownBytes: 9 << 30,
      subscriptionId: 'sub1',
    ),
    Profile(
      id: 'p2',
      name: 'Amsterdam · Trojan',
      protocol: Protocol.trojan,
      address: 'nl1.example.net',
      port: 443,
      totalUpBytes: 1 << 30,
      totalDownBytes: 3 << 30,
      subscriptionId: 'sub1',
    ),
    Profile(
      id: 'p3',
      name: 'Old SS plugin node',
      protocol: Protocol.shadowsocks,
      address: 'ss.example.net',
      port: 8388,
      quarantined: true,
      quarantineReason:
          'Its Shadowsocks plugin (obfs-local) cannot be '
          'applied by the bundled core.',
      subscriptionId: 'sub1',
    ),
  ];
  xray.subscriptions = [
    Subscription(id: 'sub1', name: 'Netra', url: 'https://example.net/sub')
      ..lastImportWarning =
          'Import warning: 1 unsupported protocol scheme set '
          'aside (ssr); 1 config quarantined — the core '
          'cannot run it as fetched. The rest of the '
          'subscription imported normally.',
  ];
  return xray;
}

/// Real fonts, the batch-render shape — without them the
/// capture is Ahem boxes and proves nothing.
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

  // CI fix (2209): resolve material_fonts from the SDK that
  // is actually running the tests (FLUTTER_ROOT, else derived
  // from the flutter_tester binary), never a developer-machine
  // path. The hardcoded path silently loaded nothing on the CI
  // runner, so every golden/overflow gate measured the wide
  // fallback font instead of Roboto (52 of the 90 CI failures).
  // Failing loudly here keeps that from masquerading as golden
  // diffs again.
  final sdkFonts = <String>[
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
    '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts',
    '/home/hatch/workspace/ember-app/toolchain/flutter/bin/cache/artifacts/material_fonts',
    '/home/hatch/workspace/flutter/bin/cache/artifacts/material_fonts',
  ];
  var robotoLoaded = false;
  for (final dir in sdkFonts) {
    if (!File('$dir/Roboto-Regular.ttf').existsSync()) continue;
    await load('Roboto', [
      '$dir/Roboto-Regular.ttf',
      '$dir/Roboto-Medium.ttf',
      '$dir/Roboto-Bold.ttf',
    ]);
    await load('MaterialIcons', ['$dir/MaterialIcons-Regular.otf']);
    robotoLoaded = true;
    break;
  }
  if (!robotoLoaded) {
    throw StateError('material_fonts not found in any of: $sdkFonts');
  }
  await load('Vazirmatn', const [
    'assets/fonts/Vazirmatn-Regular.ttf',
    'assets/fonts/Vazirmatn-Medium.ttf',
    'assets/fonts/Vazirmatn-SemiBold.ttf',
    'assets/fonts/Vazirmatn-Bold.ttf',
  ]);
}


/// Build 2205 repair: precache wait (2185 F-1 shape) so
/// captures never bake a backdrop-less frame. These pages
/// may carry no Image; an empty set is a no-op here.
Future<void> _waitForImagesDecoded(WidgetTester tester) async {
  final providers = <ImageProvider<Object>, BuildContext>{};
  for (final element in find.byType(Image).evaluate()) {
    final image = element.widget as Image;
    providers.putIfAbsent(image.image, () => element);
  }
  await tester.runAsync(
    () => Future.wait([
      for (final entry in providers.entries)
        precacheImage(entry.key, entry.value),
    ]),
  );
}

void main() {
  setUpAll(_loadRealFonts);
  testWidgets('render: usage ranking 2196', (tester) async {
    wt.stillMotion(tester);
    _device(tester);
    await tester.pumpWidget(
      _ground(UsageRankingPage2196(xray: _sample())),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _waitForImagesDecoded(tester);
    expect(find.text('Frankfurt · VLESS'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('screenshots/build2196-usage-ranking.png'),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('render: outbound quality 2196 (empty state)', (
    tester,
  ) async {
    wt.stillMotion(tester);
    _device(tester);
    await tester.pumpWidget(
      _ground(OutboundQualityPage2196(xray: _sample())),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _waitForImagesDecoded(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('screenshots/build2196-outbound-quality.png'),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('render: import quarantine 2196', (tester) async {
    wt.stillMotion(tester);
    _device(tester);
    await tester.pumpWidget(
      _ground(ImportQuarantinePage2196(xray: _sample())),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _waitForImagesDecoded(tester);
    expect(find.textContaining('Import warning'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('screenshots/build2196-import-quarantine.png'),
    );
    await tester.pumpWidget(const SizedBox());
  });
}
