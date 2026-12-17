/// Build 2208 round 2, lane C — rescan 2208 LD-1 + LD-2.
/// LD-1: Psiphon method rows announce button + selected +
/// localized name/hint; method and transport display names
/// are localized en/fa (en byte-identical to the canonical
/// tables). LD-2: the whole Combine-with-clean-IPs flow
/// (offer dialog, steps, statuses, failures/diagnoses,
/// result rows) is localized with en/fa parity.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firefox_vpn/cloudflare/clean_ip.dart';
import 'package:firefox_vpn/cloudflare/cloud_groups.dart';
import 'package:firefox_vpn/cloudflare/combine_engine.dart';
import 'package:firefox_vpn/cloudflare/combine_flow.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/app_localizations_en.dart';
import 'package:firefox_vpn/l10n/app_localizations_fa.dart';
import 'package:firefox_vpn/psiphon/psiphon_controller.dart';
import 'package:firefox_vpn/psiphon/psiphon_strategy.dart';
import 'package:firefox_vpn/ui/ember/psiphon_pages.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

const _vless =
    'vless://11111111-2222-3333-4444-555555555555@worker.example.com:443'
    '?encryption=none&security=tls&type=ws&path=%2F#Old%20Name';

CloudGroup _group(List<CloudGroupNode> nodes) => CloudGroup(
  id: 'ntr_acct1_1',
  accountId: 'acct1',
  date: '2026-12-08 19:00',
  title: 'Rostam',
  nodes: nodes,
);

Widget _app(Widget home, {Locale locale = const Locale('en')}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void main() {
  group('LD-1 Psiphon method rows (real widget)', () {
    testWidgets('selected announced, name+hint label, tap action', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final psiphon = PsiphonController();
      psiphon.settings.method = 'E';
      await tester.pumpWidget(_app(PsiphonMethodPage(psiphon: psiphon)));
      await tester.pump();
      final en = AppLocalizationsEn();
      final cleanIp = tester.getSemantics(
        find.bySemanticsLabel(
          RegExp('^${RegExp.escape(en.psiphonMethodCleanIp)}, '),
        ),
      );
      expect(cleanIp.flagsCollection.isSelected, ui.Tristate.isTrue);
      expect(cleanIp.flagsCollection.isButton, isTrue);
      expect(cleanIp.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      final auto = tester.getSemantics(
        find.bySemanticsLabel(
          RegExp('^${RegExp.escape(en.psiphonMethodAuto)}, '),
        ),
      );
      expect(auto.flagsCollection.isSelected, ui.Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('fa method + transport names are Persian', (tester) async {
      final psiphon = PsiphonController();
      await tester.pumpWidget(
        _app(PsiphonMethodPage(psiphon: psiphon), locale: const Locale('fa')),
      );
      await tester.pump();
      final fa = AppLocalizationsFa();
      expect(find.text(fa.psiphonMethodAuto), findsOneWidget);
      expect(find.text(fa.psiphonMethodDirect), findsOneWidget);
      expect(find.text('Auto (ladder)'), findsNothing);
      expect(find.text('Direct (all protocols)'), findsNothing);

      await tester.pumpWidget(
        _app(
          PsiphonTransportsPage(psiphon: psiphon),
          locale: const Locale('fa'),
        ),
      );
      await tester.pump();
      expect(find.text(fa.psiphonTransportMeekFronted), findsOneWidget);
      expect(find.text(fa.psiphonTransportObfuscatedSsh), findsOneWidget);
      expect(find.text('Meek (fronted)'), findsNothing);
      expect(find.text('Obfuscated SSH'), findsNothing);
    });

    test('en labels byte-identical to canonical tables; fa localized', () {
      final en = AppLocalizationsEn();
      final fa = AppLocalizationsFa();
      for (final e in psiphonMethods.entries) {
        expect(psiphonMethodLabel(en, e.key), e.value, reason: e.key);
        expect(psiphonMethodLabel(fa, e.key), isNot(e.value), reason: e.key);
      }
      // Proper protocol names stay; descriptive words localize.
      const properOnly = {'SSH', 'QUIC-OSSH', 'CONJURE-OSSH'};
      for (final t in psiphonTransports) {
        expect(psiphonTransportLabel(en, t), t.label, reason: t.value);
        if (properOnly.contains(t.value)) {
          expect(psiphonTransportLabel(fa, t), t.label, reason: t.value);
        } else {
          expect(psiphonTransportLabel(fa, t), isNot(t.label), reason: t.value);
        }
      }
      // Unknown rung/value fall back as before.
      expect(psiphonMethodLabel(en, 'Z'), 'Z');
      expect(
        psiphonTransportLabel(en, const PsiphonTransport('X', 'X-OSSH')),
        'X',
      );
    });

    test('UI never prints the canonical tables raw (source pin)', () {
      final src = File('lib/ui/ember/psiphon_pages.dart').readAsStringSync();
      expect(src, isNot(contains('psiphonMethodName(')));
      expect(src, isNot(contains('psiphonMethods.values')));
      expect(src, isNot(contains('psiphonTransports[i].label')));
      expect(src, contains('selected:'));
      expect(src, contains('psiphonMethodLabel('));
      expect(src, contains('psiphonTransportLabel('));
    });
  });

  group('LD-2 combine flow localized', () {
    test('diagnosis kinds cover every branch; English unchanged', () {
      CombineDiagnosis kind({
        String base = _vless,
        int tested = 5,
        int found = 2,
        int combined = 4,
        int healthy = 1,
        bool tunnel = false,
      }) => diagnoseCombineKind(
        baseConfig: base,
        testedCount: tested,
        foundCount: found,
        combinedCount: combined,
        healthyCount: healthy,
        tunnelRunning: tunnel,
      );
      expect(kind(base: ''), CombineDiagnosis.emptyBase);
      expect(kind(base: 'not a link'), CombineDiagnosis.unparsableBase);
      expect(
        kind(base: 'vless://u@127.0.0.1:443?encryption=none#x'),
        CombineDiagnosis.localBase,
      );
      expect(kind(tunnel: true), CombineDiagnosis.tunnelRunning);
      expect(kind(tested: 0), CombineDiagnosis.noneTested);
      expect(kind(found: 0), CombineDiagnosis.noneAnswered);
      expect(kind(combined: 0), CombineDiagnosis.noCombinations);
      expect(kind(healthy: 0), CombineDiagnosis.noneHealthy);
      expect(kind(), CombineDiagnosis.nothingBuilt);
      // The donor English sentences are byte-identical.
      expect(
        diagnoseCombine(
          baseConfig: '',
          testedCount: 0,
          foundCount: 0,
          combinedCount: 0,
          healthyCount: 0,
        ),
        'The base config is empty — pick a config first.',
      );
      expect(
        diagnoseCombine(
          baseConfig: _vless,
          testedCount: 5,
          foundCount: 0,
          combinedCount: 0,
          healthyCount: 0,
        ),
        startsWith('None of the 5 IPs tested answered.'),
      );
      // fa diagnosis text is Persian for every kind.
      final fa = AppLocalizationsFa();
      final en = AppLocalizationsEn();
      for (final k in CombineDiagnosis.values) {
        final faText = combineDiagnosisText(
          fa,
          k,
          testedCount: 5,
          combinedCount: 4,
        );
        final enText = combineDiagnosisText(
          en,
          k,
          testedCount: 5,
          combinedCount: 4,
        );
        expect(faText, isNot(enText), reason: '$k');
        expect(faText, isNotEmpty, reason: '$k');
      }
    });

    test('pipeline statuses/failures follow the supplied locale', () async {
      final fa = AppLocalizationsFa();
      final statuses = <String>[];
      final noNet = await runCombinePipeline(
        source: _group([
          CloudGroupNode(
            id: 'a',
            name: 'Alpha',
            uri: _vless,
            type: 'vless',
            engineType: 'NTR',
          ),
        ]),
        wantIps: 2,
        groupStore: CloudGroupStore(storage: MemoryGroupStorage()),
        winnerStore: CleanIpWinnerStore(storage: MemoryCleanIpStorage()),
        networkKey: 'none',
        strings: fa,
        noNetworkCheck: () async => true,
        delayForCleanIp: (_) async => 100,
        delayForCombined: (_) async => 100,
        transfer: (_) async => 0,
      );
      expect(noNet.failureReason, fa.combineNoNetwork);

      final noneAnswered = await runCombinePipeline(
        source: _group([
          CloudGroupNode(
            id: 'a',
            name: 'Alpha',
            uri: _vless,
            type: 'vless',
            engineType: 'NTR',
          ),
        ]),
        wantIps: 1,
        groupStore: CloudGroupStore(storage: MemoryGroupStorage()),
        winnerStore: CleanIpWinnerStore(storage: MemoryCleanIpStorage()),
        networkKey: 'wifi:Home',
        strings: fa,
        delayForCleanIp: (_) async => -1,
        delayForCombined: (_) async => 100,
        transfer: (_) async => 0,
        onProgress: (_, status, _) => statuses.add(status),
      );
      expect(noneAnswered.status, CombineStatus.failed);
      expect(statuses.first, fa.combineScanning);
      expect(
        noneAnswered.failureReason,
        contains('پاسخ ندادند'),
        reason: 'fa none-answered diagnosis',
      );
      // Default (no strings) stays English, as before LD-2.
      final enDefault = await runCombinePipeline(
        source: _group(const []),
        wantIps: 1,
        groupStore: CloudGroupStore(storage: MemoryGroupStorage()),
        winnerStore: CleanIpWinnerStore(storage: MemoryCleanIpStorage()),
        networkKey: 'wifi:Home',
        delayForCleanIp: (_) async => 100,
        delayForCombined: (_) async => 100,
        transfer: (_) async => 0,
      );
      expect(
        enDefault.failureReason,
        'The base config is empty — pick a config first.',
      );
    });

    testWidgets('fa flow page + offer dialog are Persian', (tester) async {
      final fa = AppLocalizationsFa();
      final group = _group([
        CloudGroupNode(
          id: 'a',
          name: 'Alpha',
          uri: _vless,
          type: 'vless',
          engineType: 'NTR',
        ),
      ]);
      await tester.pumpWidget(
        _app(
          CombineFlowPage(
            group: group,
            xray: XrayController(),
            groupStore: CloudGroupStore(storage: MemoryGroupStorage()),
            winnerStore: CleanIpWinnerStore(storage: MemoryCleanIpStorage()),
          ),
          locale: const Locale('fa'),
        ),
      );
      await tester.pump();
      expect(find.text(fa.combineTitle), findsOneWidget);
      expect(find.text(fa.combineStepCount), findsOneWidget);
      expect(find.text(fa.combineStepScanIps), findsOneWidget);
      expect(find.text(fa.combineStepMeasure), findsOneWidget);
      expect(find.text(fa.combineHowMany), findsOneWidget);
      expect(find.text(fa.combineStartScan), findsOneWidget);
      expect(find.text(fa.profilesCount('1')), findsOneWidget);
      expect(find.text('Combine with clean IPs'), findsNothing);
      expect(find.text('Start scan'), findsNothing);
      expect(find.text('Count'), findsNothing);

      // Offer dialog in fa, dismissed via its localized button.
      late BuildContext ctx;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox();
            },
          ),
          locale: const Locale('fa'),
        ),
      );
      final opened = openCombineFlow(ctx, group, xray: XrayController());
      await tester.pumpAndSettle();
      expect(find.text(fa.combineOfferTitle), findsOneWidget);
      expect(find.text(fa.combineOfferBody), findsOneWidget);
      expect(find.text(fa.combineYesStart), findsOneWidget);
      expect(find.text('Not now'), findsNothing);
      await tester.tap(find.text(fa.notNow));
      await tester.pumpAndSettle();
      await opened;
    });

    test('no hardcoded flow literals remain (source pin)', () {
      final src = File('lib/cloudflare/combine_flow.dart').readAsStringSync();
      for (final literal in [
        'Combine these configs',
        'Not now',
        'Yes, start',
        "'Count'",
        'Scan IPs',
        "'Measure'",
        'Scanning clean Cloudflare',
        'Building combinations',
        'Measuring combinations',
        'Filing the healthy',
        'How many clean IPs',
        'Start scan',
        'Combined and measured',
        'Clean IPs that answered',
        'Combinations built',
        'Healthy — filed',
        'Combined group',
        'Open connection list',
        'Nothing to combine',
        'No network connection',
        'Stopped — nothing',
        'Nothing was built',
        'stopped unexpectedly',
        'diagnoseCombine(',
      ]) {
        expect(src, isNot(contains(literal)), reason: literal);
      }
    });
  });

  group('en/fa parity for the new keys', () {
    test('key sets equal, placeholders match, fa present', () {
      Map<String, dynamic> arb(String p) =>
          jsonDecode(File(p).readAsStringSync()) as Map<String, dynamic>;
      final en = arb('lib/l10n/app_en.arb');
      final fa = arb('lib/l10n/app_fa.arb');
      final enKeys = en.keys.where((k) => !k.startsWith('@')).toSet();
      final faKeys = fa.keys.where((k) => !k.startsWith('@')).toSet();
      expect(enKeys, faKeys);
      expect(enKeys.length, greaterThanOrEqualTo(3119));
      final newKeys = enKeys.where(
        (k) =>
            k.startsWith('combine') ||
            k.startsWith('psiphonMethod') ||
            (k.startsWith('psiphonTransport') &&
                k != 'psiphonTransports' &&
                k != 'psiphonTransportsAuto'),
      );
      expect(newKeys.length, 59);
      final placeholder = RegExp(r'\{(\w+)\}');
      for (final k in newKeys) {
        expect((fa[k] as String).trim(), isNotEmpty, reason: k);
        expect(
          placeholder
              .allMatches(fa[k] as String)
              .map((m) => m.group(1))
              .toSet(),
          placeholder
              .allMatches(en[k] as String)
              .map((m) => m.group(1))
              .toSet(),
          reason: k,
        );
      }
    });
  });
}
