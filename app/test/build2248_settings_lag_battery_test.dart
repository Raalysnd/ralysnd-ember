/// Build 2248 — owner 2026-12-26: Settings toggles dead /
/// delayed tick, UI lag, battery V2Ray 20.7%/h Lantern
/// 28.5%/h. Root causes locked here:
/// 1. Settings page listened to nothing — notify rebuilt
///    only shell header/bar.
/// 2. _saveSection awaited whole-store write before notify.
/// 3. Every save re-vaulted every profile secret + queued
///    one full write per tap + encoded on UI isolate.
/// 4. Lantern settled status poll 3.5s forever screen-on.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';

String src(String p) => File(p).readAsStringSync();

void main() {
  test('version pin 2248', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2249'));
    expect(src('lib/app_info.dart'), contains("defaultValue: '2249'"));
  });

  test('settings page rebuilds on settingsVersion only', () {
    final page = src('lib/ui/ember/ember_settings.dart');
    expect(page, contains('valueListenable: xray.settingsVersion'));
    final ctl = src('lib/xray/xray_controller.dart');
    expect(ctl, contains('settingsVersion.value++'));
    // Poll must not bump it: only notifySettingsChanged does.
    expect('settingsVersion.value++'.allMatches(ctl).length, 1);
  });

  test('notify before save in settings save path', () {
    final page = src('lib/ui/ember/ember_settings.dart');
    final i = page.indexOf('Future<void> _saveSection()');
    final body = page.substring(i, i + 500);
    expect(
      body.indexOf('notifySettingsChanged'),
      lessThan(body.indexOf('await xray.save()')),
    );
  });

  test('save coalescing + vault unchanged-skip + compute encode', () {
    final ctl = src('lib/xray/xray_controller.dart');
    expect(ctl, contains('_savesPending >= 2'));
    expect(ctl, contains('_vaultWritten[vaultKey] == value'));
    expect(ctl, contains('_vaultWritten[vaultKey] == encoded'));
    expect(ctl, contains('compute(_encodeStoreDoc, doc)'));
  });

  test('lantern settled poll stretches, connecting unchanged', () {
    final kt = src(
      'android/app/src/main/kotlin/com/ralysnd/ember/LanternVpnService.kt',
    );
    expect(kt, contains('STATUS_POLL_SETTLED_MS = 10_000L'));
    expect(kt, contains('STATUS_POLL_MS = 3_500L'));
    expect(kt, contains('LanternStateStore.proven'));
  });

  testWidgets('toggle flips in tap frame without parent rebuild', (
    tester,
  ) async {
    bool? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmberToggle(
            value: false,
            label: 't2248',
            onChanged: (v) => tapped = v,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(EmberToggle));
    await tester.pump();
    expect(tapped, isTrue);
    // Parent never rebuilt with value:true, yet semantics
    // already report toggled — the optimistic flip.
    expect(
      tester
          .getSemantics(find.byType(EmberToggle))
          .flagsCollection
          .isToggled
          .name,
      'isTrue',
    );
  });
}
