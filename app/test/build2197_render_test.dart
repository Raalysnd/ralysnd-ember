/// Build 2197 render: the Concord engine settings row at
/// the owner's device size, 411x915 logical.
///   flutter test --update-goldens test/build2197_render_test.dart
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/map_widgets.dart';

void main() {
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
    expect(find.text('Concord engine'), findsOneWidget);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/build2197-concord-settings.png'),
    );
  });
}
