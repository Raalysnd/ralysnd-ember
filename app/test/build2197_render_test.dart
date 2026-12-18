/// Build 2197 render: the Concord engine settings row at
/// the owner's device size, 411x915 logical.
///   flutter test --update-goldens test/build2197_render_test.dart
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/map_widgets.dart';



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
  testWidgets('concord settings row', (tester) async {
    tester.view.physicalSize = const Size(822, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: Ember.bg,
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          backgroundColor: Ember.bg,
          body: Padding(
            padding: const EdgeInsets.all(18),
            child: MapSettingsPanel(
              title: 'Advanced',
              children: [
                MapSettingRow(
                  label: 'Concord engine',
                  subtitle:
                      'Dial V2Ray profiles through the Concord '
                      'Rust core (concord-net) instead of the '
                      'Xray core. Profiles it cannot express '
                      'keep their normal engine. Off: nothing '
                      'changes.',
                  trailing: MapToggle(value: false, onChanged: (_) {}),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _waitForImagesDecoded(tester);
    expect(find.text('Concord engine'), findsOneWidget);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/build2197-concord-settings.png'),
    );
  });
}
