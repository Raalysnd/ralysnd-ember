/// Build 2206 lane 3 — UI/a11y/i18n rescan fixes
/// (rescan2205-laneC C1, C5, C6, C8). Regression locks:
/// named settings switches, selectable segmented/mode
/// semantics, no FittedBox shrink at the three sites,
/// en/fa parity + the newly localized strings, lazy
/// chain-picker rows, bucketed PowerRing pulse.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/app_localizations_en.dart';
import 'package:firefox_vpn/l10n/app_localizations_fa.dart';
import 'package:firefox_vpn/ui/ember/chain_builder_page.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/map_widgets.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('C1 named switches', () {
    testWidgets('EmberToggle carries its label + toggled state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: EmberToggle(
              label: 'Kill switch',
              value: true,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      final node = tester.getSemantics(find.byType(EmberToggle));
      expect(node.label, 'Kill switch');
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isToggled, ui.Tristate.isTrue);
      handle.dispose();
    });

    testWidgets('MapSettingRow merges label+subtitle into the switch', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var value = false;
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: MapSettingRow(
                label: 'Concord engine',
                subtitle: 'Dial through the Concord core',
                trailing: MapToggle(
                  value: value,
                  onChanged: (v) => setState(() => value = v),
                ),
              ),
            ),
          ),
        ),
      );
      // One merged node naming the switch, not an unnamed
      // on/off beside a separate text node.
      final finder = find.bySemanticsLabel(RegExp('Concord engine'));
      expect(finder, findsOneWidget);
      final node = tester.getSemantics(finder);
      expect(node.label, contains('Dial through the Concord core'));
      expect(node.flagsCollection.isToggled, ui.Tristate.isFalse);
      // The merged node's tap action operates the switch.
      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(value, isTrue);
      handle.dispose();
    });

    testWidgets('tappable row: toggle named, actions stay separate', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var value = false;
      var rowTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: MapSettingRow(
                label: 'Auto-connect',
                subtitle: 'On untrusted Wi-Fi',
                onTap: () => rowTaps++,
                trailing: MapToggle(
                  value: value,
                  onChanged: (v) => setState(() => value = v),
                ),
              ),
            ),
          ),
        ),
      );
      final node = tester.getSemantics(find.byType(MapToggle));
      expect(node.label, 'Auto-connect');
      expect(node.flagsCollection.isToggled, ui.Tristate.isFalse);
      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(value, isTrue);
      expect(rowTaps, 0, reason: 'toggle action must not open the row');
      handle.dispose();
    });

    testWidgets('ModeSwitch options are selectable buttons', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ModeSwitch(
              index: 1,
              labels: const ['Mozilla', 'V2Ray'],
              onChanged: (_) {},
            ),
          ),
        ),
      );
      final mozilla = tester.getSemantics(find.bySemanticsLabel('Mozilla'));
      final v2ray = tester.getSemantics(find.bySemanticsLabel('V2Ray'));
      expect(mozilla.flagsCollection.isButton, isTrue);
      expect(mozilla.flagsCollection.isSelected, ui.Tristate.isFalse);
      expect(v2ray.flagsCollection.isButton, isTrue);
      expect(v2ray.flagsCollection.isSelected, ui.Tristate.isTrue);
      handle.dispose();
    });

    testWidgets('EmberSegmented both forms announce selection', (tester) async {
      final handle = tester.ensureSemantics();
      for (final flat in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: EmberSegmented<String>(
                flat: flat,
                value: 'proxy',
                options: const [('vpn', 'VPN', null), ('proxy', 'Proxy', null)],
                onChanged: (_) {},
              ),
            ),
          ),
        );
        final vpn = tester.getSemantics(find.bySemanticsLabel('VPN'));
        final proxy = tester.getSemantics(find.bySemanticsLabel('Proxy'));
        expect(vpn.flagsCollection.isButton, isTrue, reason: 'flat=$flat');
        expect(
          vpn.flagsCollection.isSelected,
          ui.Tristate.isFalse,
          reason: 'flat=$flat',
        );
        expect(
          proxy.flagsCollection.isSelected,
          ui.Tristate.isTrue,
          reason: 'flat=$flat',
        );
      }
      handle.dispose();
    });
  });

  group('C5 no shrink-to-fit', () {
    test('the three FittedBox sites are gone (wrap instead)', () {
      for (final path in [
        'lib/ui/ember/app_lock.dart',
        'lib/ui/ember/dpi_lab_page.dart',
        'lib/ui/ember/regionhop_page.dart',
      ]) {
        expect(
          _read(path),
          isNot(contains('FittedBox(')),
          reason: '$path must wrap text, never shrink it',
        );
      }
    });
  });

  group('C6 Persian parity + localized strings', () {
    test('en and fa arb key sets are exactly equal', () {
      Set<String> keys(String path) => (jsonDecode(_read(path)) as Map).keys
          .cast<String>()
          .where((k) => !k.startsWith('@'))
          .toSet();
      final en = keys('lib/l10n/app_en.arb');
      final fa = keys('lib/l10n/app_fa.arb');
      expect(fa.difference(en), isEmpty);
      expect(en.difference(fa), isEmpty);
      expect(en.length, fa.length);
    });

    test('new strings are real fa, en unchanged', () {
      final en = AppLocalizationsEn();
      final fa = AppLocalizationsFa();
      expect(en.emberSettingsConcordEngine, 'Concord engine');
      expect(en.emberSettingsTrustTunnelEngine, 'TrustTunnel engine');
      expect(en.emberSettingsDoqQuicDirect, 'DoQ (QUIC, direct)');
      expect(en.emberSettingsTcpPort53, 'TCP (port 53)');
      expect(en.emberLeakTestPageLeaks, 'LEAKS');
      expect(en.emberLeakTestPageProven, 'PROVEN');
      for (final pair in [
        (en.emberSettingsConcordEngine, fa.emberSettingsConcordEngine),
        (
          en.emberSettingsDialV2rayProfilesThrough,
          fa.emberSettingsDialV2rayProfilesThrough,
        ),
        (en.emberSettingsTrustTunnelEngine, fa.emberSettingsTrustTunnelEngine),
        (
          en.emberSettingsServesTrustTunnelProfilesThrough,
          fa.emberSettingsServesTrustTunnelProfilesThrough,
        ),
        (en.emberSettingsDoqQuicDirect, fa.emberSettingsDoqQuicDirect),
        (en.emberSettingsTcpPort53, fa.emberSettingsTcpPort53),
        (en.emberLeakTestPageLeaks, fa.emberLeakTestPageLeaks),
        (en.emberLeakTestPageProven, fa.emberLeakTestPageProven),
      ]) {
        expect(pair.$2, isNot(pair.$1), reason: 'fa must not be the English');
        expect(
          RegExp(r'[\u0600-\u06FF]').hasMatch(pair.$2),
          isTrue,
          reason: 'fa value carries Persian: ${pair.$2}',
        );
      }
    });

    test('hardcoded literals are gone from the call sites', () {
      final settings = _read('lib/ui/ember/ember_settings.dart');
      expect(settings, isNot(contains("label: 'Concord engine'")));
      expect(settings, isNot(contains("label: 'TrustTunnel engine'")));
      expect(settings, isNot(contains("label: 'DoQ (QUIC, direct)'")));
      expect(settings, isNot(contains("label: 'TCP (port 53)'")));
      final home = _read('lib/ui/ember/ember_home.dart');
      expect(home, isNot(contains("label: 'DOWN'")));
      expect(home, isNot(contains("label: 'UP'")));
      expect(home, contains('emberShellDown'));
      expect(home, contains('emberShellUp'));
      final leak = _read('lib/ui/ember/leak_test_page.dart');
      expect(leak, isNot(contains("label: 'LEAKS'")));
      expect(leak, isNot(contains("label: 'PROVEN'")));
    });
  });

  group('C8 eager builds', () {
    testWidgets('chain picker sheet builds rows lazily', (tester) async {
      final profiles = [
        for (var i = 0; i < 500; i++)
          Profile(id: 'p$i', protocol: Protocol.vless, name: 'Config $i'),
      ];
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChainExitProfileSheet(
              profiles: profiles,
              selectedId: 'p0',
              title: 'Exit config',
            ),
          ),
        ),
      );
      expect(find.text('Config 0'), findsOneWidget);
      expect(find.text('Config 499'), findsNothing);
      // Only the visible window (+ cache extent) is built.
      expect(find.byType(Text).evaluate().length, lessThan(100));
    });

    testWidgets('chain field shows hint/selection, no dropdown items', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      String? picked;
      final profiles = [
        Profile(id: 'a', protocol: Protocol.vless, name: 'Alpha'),
        Profile(id: 'b', protocol: Protocol.vless, name: 'Beta'),
      ];
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChainExitProfileField(
              profiles: profiles,
              selectedId: 'gone',
              label: 'Exit config',
              hint: 'Pick a config',
              onPicked: (v) => picked = v,
            ),
          ),
        ),
      );
      // A deleted selection shows the hint (DropdownButton
      // asserted here); nothing per-profile is built closed.
      expect(find.text('Pick a config'), findsOneWidget);
      expect(find.text('Alpha'), findsNothing);
      expect(
        tester.getSemantics(find.byType(ChainExitProfileField)).label,
        'Exit config: Pick a config',
      );
      await tester.tap(find.byType(ChainExitProfileField));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beta'));
      await tester.pumpAndSettle();
      expect(picked, 'b');
      handle.dispose();
    });

    test('WG servers list is a builder, chain has no DropdownButton', () {
      final wg = _read('lib/ui/ember/wireguard_pages.dart');
      expect(wg, contains('ListView.builder('));
      final chain = _read('lib/ui/ember/chain_builder_page.dart');
      expect(chain, isNot(contains('DropdownButton<')));
      expect(chain, isNot(contains('DropdownMenuItem(')));
      expect(chain, contains('ListView.builder('));
    });

    testWidgets('PowerRing pulse is bucketed, still animates', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: PowerRing(on: true, busy: false, onTap: () {})),
      );
      // Bucketed ~12 fps timer, no per-frame ticker: the
      // glow alpha is unchanged inside a bucket and steps
      // on the tick; the ring still pulses over time.
      double glowAlpha() {
        final container = tester.widget<Container>(
          find.descendant(
            of: find.byType(PowerRing),
            matching: find.byType(Container),
          ),
        );
        final decoration = container.decoration! as BoxDecoration;
        return decoration.boxShadow!.single.color.a;
      }

      final start = glowAlpha();
      await tester.pump(const Duration(milliseconds: 30));
      expect(glowAlpha(), start, reason: 'no repaint inside a bucket');
      await tester.pump(const Duration(milliseconds: 200));
      expect(glowAlpha(), greaterThan(start), reason: 'pulse stepped');
      await tester.pumpWidget(MaterialApp(home: SizedBox()));
    });
  });

  group('F1 standalone toggles named (final rescan)', () {
    test('every standalone toggle site passes label', () {
      String read(String f) => File(f).readAsStringSync();
      final pins = <String, List<String>>{
        'lib/ui/ember/aether_pages.dart': [
          'emberAetherPagesFragmentTheHttp2,\n                              value: o.fragment',
        ],
        'lib/ui/ember/lantern_pages.dart': ['emberLanternPagesSmartRouting,'],
        'lib/ui/ember/wireguard_pages.dart': [
          'emberWireguardPagesWireguardOverWebsocket,',
        ],
        'lib/ui/ember/openvpn_pages.dart': [
          'emberOpenvpnPagesSaveOnThisDevice,',
        ],
        'lib/ui/ember/psiphon_pages.dart': [
          'label: l.psiphonProxyOnly',
          'MapToggle(label: label',
        ],
        'lib/ui/ember/profile_editor.dart': [
          'label: label,\n              value: value',
        ],
        'lib/ui/ember/warp_settings_page.dart': [
          'label: label,\n              value: value',
        ],
        'lib/ui/ember/urnetwork_page.dart': [
          'emberUrnetworkPageUniqueExitUrPro,',
        ],
        'lib/ui/ember/senpai_page.dart': [
          'emberSettingsSenpaiScanner,',
          'label: label,\n              value: value',
        ],
        'lib/ui/ember/smart_iran_page.dart': ['EmberToggle(label: app.label'],
        'lib/ui/ember/ember_accounts.dart': [
          'label: AppLocalizations.of(context).autoRotation',
          'emberAccountsBalancer,',
        ],
        'lib/ui/ember/ember_settings.dart': ['label: entry.name,'],
      };
      pins.forEach((file, needles) {
        final src = read(file);
        for (final n in needles) {
          expect(src, contains(n), reason: '$file missing $n');
        }
      });
      // Both aether fragment toggles labelled.
      final aether = read('lib/ui/ember/aether_pages.dart');
      expect('value: o.fragment'.allMatches(aether).length, 2);
      expect(
        'emberAetherPagesFragmentTheHttp2,\n                              value: o.fragment'
            .allMatches(aether)
            .length,
        2,
      );
    });
  });
}
