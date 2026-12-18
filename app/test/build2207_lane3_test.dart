/// Build 2207 lane 3 — UI/a11y/i18n rescan fixes
/// (rescan 2206 C-1, C-2, C-3, D4). Regression locks:
/// the third TalkBack population (settingsToggle rows,
/// bypass/rule/logs toggles, raw Switches) carries its
/// name; checkMenuItem announces checked; the 24 busy
/// labels outside ember_shell are localized with en/fa
/// parity (the 2 ember_shell sites are that lane's);
/// the hidden Settings tab builds lazily and caches
/// without losing scroll/state.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/core/core_api.dart';
import 'package:firefox_vpn/core/core_controller.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/app_localizations_en.dart';
import 'package:firefox_vpn/l10n/app_localizations_fa.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';
import 'package:firefox_vpn/openvpn/openvpn_controller.dart';
import 'package:firefox_vpn/psiphon/psiphon_controller.dart';
import 'package:firefox_vpn/ui/ember/ember_settings.dart';
import 'package:firefox_vpn/ui/settings_page.dart';
import 'package:firefox_vpn/ui/widgets.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('C-1 named toggles (third TalkBack population)', () {
    testWidgets('settingsToggle carries its row label + toggled', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var value = true;
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => settingsToggle(
                label: 'Show public IP',
                value: value,
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        ),
      );
      final finder = find.bySemanticsLabel('Show public IP');
      expect(finder, findsOneWidget);
      final node = tester.getSemantics(finder);
      expect(node.flagsCollection.isToggled, ui.Tristate.isTrue);
      handle.dispose();
    });

    testWidgets('LabeledSwitch switch carries label + toggled', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: LabeledSwitch(
              label: 'Auto-scroll',
              value: false,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      // The switch node itself is named (not a bare
      // "switch, off" beside a separate text node).
      final nodes = find
          .bySemanticsLabel(RegExp('Auto-scroll'))
          .evaluate()
          .map((e) => tester.getSemantics(find.byWidget(e.widget)))
          .toList();
      expect(
        nodes.any((n) => n.flagsCollection.isToggled == ui.Tristate.isFalse),
        isTrue,
        reason: 'a toggled node named Auto-scroll must exist',
      );
      handle.dispose();
    });

    test('every C-1 site passes its local label (source pins)', () {
      final settings = _read('lib/ui/settings_page.dart');
      // settingsToggle requires a label and forwards it to
      // both the Android MapToggle and the desktop Switch.
      expect(settings, contains('required String label'));
      expect(settings, contains('label: label'));
      // All 10 call sites name their row.
      for (final key in [
        'showPublicIp',
        'speedInNotification',
        'startOnBoot',
        'connectOnStartup',
        'autoUpdate',
        'routingDirect',
        'blockAds',
        'resolveDomains',
        'udpNoticeSetting',
        'dnsFallback',
      ]) {
        expect(
          settings,
          contains('label: l.$key,\n'),
          reason: 'settingsToggle site $key must pass its label',
        );
      }
      expect(
        _read('lib/ui/bypass_apps_page.dart'),
        contains('label: app.label.isEmpty'),
      );
      expect(
        _read('lib/ui/ember/rule_builder_page.dart'),
        contains('label: AppLocalizations.of(context).emberRuleBuilderPageNot'),
      );
      expect(
        _read('lib/ui/logs_page.dart'),
        contains('MapToggle(value: value, onChanged: onChanged, label: label)'),
      );
      final arena = _read('lib/ui/ember/arena_page.dart');
      expect(arena, contains('arenaFullRace'));
      expect(arena, contains('Semantics('));
      final accounts = _read('lib/ui/accounts_page.dart');
      // 2209: label localized at the site.
      expect(accounts, contains('(a.name.isEmpty ? a.email : a.name)'));
      expect(accounts, contains('label: localizeEngineMessage('));
      // 2209: label localized inside the Semantics.
      expect(
        _read('lib/ui/widgets.dart'),
        contains(
          'child: Semantics(\n'
          '              label: localizeEngineMessage(',
        ),
      );
    });
  });

  group('C-3 checkMenuItem checked semantics', () {
    testWidgets('checked state is announced, name once', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PopupMenuButton<void>(
              itemBuilder: (context) => [
                checkMenuItem(
                  label: 'Show system apps',
                  checked: true,
                  onTap: () => taps++,
                ),
                checkMenuItem(
                  label: 'Detailed logs',
                  checked: false,
                  onTap: () => taps++,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byType(PopupMenuButton<void>));
      await tester.pumpAndSettle();
      final on = tester.getSemantics(find.bySemanticsLabel('Show system apps'));
      expect(on.flagsCollection.isChecked, ui.CheckedState.isTrue);
      final off = tester.getSemantics(find.bySemanticsLabel('Detailed logs'));
      expect(off.flagsCollection.isChecked, ui.CheckedState.isFalse);
      // The item still works.
      await tester.tap(find.text('Show system apps'));
      await tester.pumpAndSettle();
      expect(taps, 1);
      handle.dispose();
    });
  });

  group('C-2 busy labels localized', () {
    test('en/fa parity and the new busy keys are Persian in fa', () {
      final en = jsonDecode(_read('lib/l10n/app_en.arb')) as Map;
      final fa = jsonDecode(_read('lib/l10n/app_fa.arb')) as Map;
      final enKeys = en.keys.where((k) => !'$k'.startsWith('@')).toSet();
      final faKeys = fa.keys.where((k) => !'$k'.startsWith('@')).toSet();
      expect(enKeys, faKeys);
      // 3022 lane-3 keys + 4 integrator same-family keys
      // (busyReadingCaps/busyRunningCaps/cloudflare*Configs);
      // PIN UPDATED 2208: keys only grow (LC-4 added 33).
      expect(enKeys.length, greaterThanOrEqualTo(3026));
      final enL = AppLocalizationsEn();
      final faL = AppLocalizationsFa();
      // English byte-identical to the literals replaced.
      expect(enL.busyRefreshing, 'Refreshing…');
      expect(enL.busyRunning, 'Running…');
      expect(enL.busyRemoving, 'Removing…');
      expect(enL.busyRestoring, 'Restoring…');
      expect(enL.busyScanning, 'Scanning…');
      expect(enL.busyImporting, 'Importing…');
      expect(enL.busyOpening, 'Opening…');
      expect(enL.busyStarting, 'Starting…');
      expect(enL.busyRenewing, 'Renewing…');
      expect(enL.busyResetting, 'Resetting…');
      for (final v in [
        faL.busyRefreshing,
        faL.busyRunning,
        faL.busyRemoving,
        faL.busyRestoring,
        faL.busyScanning,
        faL.busyImporting,
        faL.busyOpening,
        faL.busyStarting,
        faL.busyRenewing,
        faL.busyResetting,
      ]) {
        expect(v, contains(RegExp(r'[؀-ۿ]')), reason: 'fa busy label: $v');
        expect(v, endsWith('…'));
      }
    });

    test('no hardcoded busy literal outside ember_shell', () {
      final busy = RegExp(
        r"'(Testing|Working|Checking|Pinging|Saving|Refreshing|Running|"
        r"Scanning|Importing|Restoring|Opening|Starting|Stopping|Renewing|"
        r"Resetting|Removing|READING|RUNNING)…'"
        r"|'(Get configs|Getting the configs…)'",
      );
      final offenders = <String>[];
      for (final f in Directory('lib/ui').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        // Integrator: ember_shell residual landed in lane 1
        // (busyStarting/emberLabelStopping), so no exclusion.
        if (busy.hasMatch(f.readAsStringSync())) offenders.add(f.path);
      }
      expect(offenders, isEmpty);
    });
  });

  group('D4 hidden Settings tab lazy + cached', () {
    testWidgets('no eager build, hidden cache, state kept', (tester) async {
      final core = CoreController(
        () async => throw const CoreUnavailable(CoreProblem.refused, 'test'),
      );
      addTearDown(core.dispose);
      final xray = XrayController();
      addTearDown(xray.dispose);
      final psiphon = PsiphonController();
      addTearDown(psiphon.dispose);
      final lantern = LanternController();
      addTearDown(lantern.dispose);
      final openvpn = OpenVpnController();
      addTearDown(openvpn.dispose);
      final settings = AppSettings()..emberMode = 1;

      Widget app({required bool visible}) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TickerMode(
            enabled: visible,
            // Each pumpWidget is a fresh parent build
            // (the shell-setState shape) over the same
            // gate state.
            child: EmberSettings(
              core: core,
              xray: xray,
              psiphon: psiphon,
              lantern: lantern,
              openvpn: openvpn,
              settings: settings,
            ),
          ),
        ),
      );

      // Hidden at startup: nothing built.
      await tester.pumpWidget(app(visible: false));
      await tester.pump();
      expect(find.byType(ListView), findsNothing);
      expect(find.text('Settings'), findsNothing);

      // First visible: builds.
      await tester.pumpWidget(app(visible: true));
      await tester.pump();
      expect(find.byType(ListView), findsOneWidget);
      final built = tester.widget<ListView>(find.byType(ListView));

      // Scroll, then hide and rebuild the shell side:
      // the identical cached ListView is returned, so
      // no subtree rebuild and no state loss.
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pump();
      final offset = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels;
      expect(offset, greaterThan(0));
      await tester.pumpWidget(app(visible: false));
      await tester.pump();
      expect(
        identical(tester.widget<ListView>(find.byType(ListView)), built),
        isTrue,
        reason: 'hidden tab must return the cached widget verbatim',
      );

      // Visible again: fresh build, scroll position kept.
      await tester.pumpWidget(app(visible: true));
      await tester.pump();
      expect(find.byType(ListView), findsOneWidget);
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        offset,
      );
    });
  });
}
