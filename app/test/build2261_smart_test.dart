/// Build 2261 — nightly fix round over 2260: NAT64
/// all-failed-run guard + country floor (H1), mirror leg
/// under strict fetch policy (A-M1), smart store load
/// race (A-M2), auto-select re-arm on gate enable (A-M3),
/// observer dirty-flag + prune (A-M4), smart picks never
/// disarm the SS chain (A-M5), smart page themed +
/// localized (B-M1), vault password rules (B-M2), About
/// source names patterniha-only, and the cheap lows.
/// Defaults unchanged: every smart gate OFF, Concord ON.
library;

import 'dart:convert';
import 'dart:io';

import 'package:firefox_vpn/xray/smart_features_2260.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

void main() {
  test('version pin 2261 + smart gates still default OFF', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2263'));
    expect(src('lib/app_info.dart'), contains("defaultValue: '2263'"));
    expect(XraySettings().anySmart2260, isFalse);
  });

  test('H1: Kotlin all-failed guard + country floor seams', () {
    final exits = src(
      'android/app/src/main/kotlin/com/ralysnd/ember/WarpCountryExits.kt',
    );
    expect(exits, contains('fun runCountsTowardDead'));
    expect(exits, contains('fun applyCountryFloor'));
    expect(exits, contains('countTowardDead: Boolean = true'));
    expect(exits, contains('fun countProbeFailureTowardDead'));
    // Custom gateways stay exempt from the dead filter.
    expect(exits, contains('it.source != Source.CUSTOM'));
    final probe = src(
      'android/app/src/main/kotlin/com/ralysnd/ember/WarpCountryProbe.kt',
    );
    // Failures count only after the whole run is judged,
    // and a cancelled run counts nothing.
    expect(probe, contains('runCountsTowardDead(measured.map { it.second })'));
    expect(probe, contains('countTowardDead = false'));
    expect(probe, contains('if (isActive && WarpCountryExits'));
    final ktTest = src(
      'android/app/src/test/kotlin/com/ralysnd/ember/WarpCountryNat64Test.kt',
    );
    expect(ktTest, contains('H1 an all-failed run does not count'));
    expect(ktTest, contains('H1 floor never drops the last gateway'));
  });

  test('A-M1: mirror leg omitted under strict, report honest', () {
    final controller = src('lib/xray/xray_controller.dart');
    expect(
      controller,
      contains(
        'if (!settings.strictFetchPolicy)\n'
        '                    mirrorSubTransport(fetcher: subscriptionFetcher),',
      ),
    );
    expect(controller, contains('mirrorSkippedStrict:'));
    final report = subHealReportText(
      subName: 'MySub',
      transportUsed: 'via-tunnel',
      failedTransports: const [],
      mirrorSkippedStrict: true,
    );
    expect(report, contains('mirror address was not tried'));
    expect(report, contains('strict'));
    // Default report unchanged (2260 shape).
    expect(
      subHealReportText(
        subName: 'MySub',
        transportUsed: 'mirror',
        failedTransports: const ['direct'],
      ),
      'MySub refreshed via the mirror (fallback) address. '
      'Failed first: direct.',
    );
  });

  test('A-M2: concurrent ensureLoaded shares one load, no wipe', () async {
    final dir = await Directory.systemTemp.createTemp('smart2261');
    try {
      final file = File('${dir.path}/smart.json');
      final seed = SmartStore(file: file);
      await seed.ensureLoaded();
      seed.data.dna['keep'] = ProfileDna(ok: 7);
      seed.markDirty();
      await seed.flush();

      final store = SmartStore(file: file);
      // Two concurrent loads + a flush racing them: the
      // recorded document must survive all three.
      final loads = Future.wait([store.ensureLoaded(), store.ensureLoaded()]);
      final racingFlush = store.flush();
      await loads;
      await racingFlush;
      expect(store.data.dna['keep']?.ok, 7);
      expect(store.loaded, isTrue);
      // Mutation after load is not overwritten by a later
      // ensureLoaded call (memoized future).
      store.data.dna['keep']!.ok = 8;
      await store.ensureLoaded();
      expect(store.data.dna['keep']?.ok, 8);
      // A flush with nothing dirty encodes nothing (A-M4).
      final encodes = store.encodeCount;
      await store.flush();
      expect(store.encodeCount, encodes);
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test('A-M3: gate enable re-arms auto-select, manual still respected', () {
    final controller = src('lib/xray/xray_controller.dart');
    expect(controller, contains('void smartAutoSelectGateEnabled'));
    expect(controller, contains('_userChoseSelection = false;'));
    // Manual pick still sets the flag in select().
    expect(controller, contains('_userChoseSelection = true;'));
    final panels = src('lib/ui/ember/v2ray_feature_panels.dart');
    expect(panels, contains("smartAutoSelectGateEnabled('ISP mode')"));
    expect(panels, contains("smartAutoSelectGateEnabled('Call-safe mode')"));
    expect(panels, contains("smartAutoSelectGateEnabled('Stealth schedule')"));
  });

  test('A-M4: observer dirty-flag (no whole-doc encode), prune wired', () {
    final controller = src('lib/xray/xray_controller.dart');
    final start = controller.indexOf('Future<void> _smartObserve');
    final end = controller.indexOf('_delayHistoryFor2159', start);
    final observe = controller.substring(start, end);
    expect(observe.contains('jsonEncode(data.toJson())'), isFalse);
    expect(observe, contains('var changed = false;'));
    expect(observe, contains('if (changed) store.markDirty();'));
    expect(observe, contains('data.pruneToProfiles(liveIds)'));
    // Load-time prune in ensureSmartStore, empty-list guarded.
    expect(controller, contains('store.data.pruneToProfiles'));
    expect(controller, contains('if (profiles.isNotEmpty)'));
    // Prune itself drops ghost records (pure logic).
    final data = SmartData();
    data.dna['ghost'] = ProfileDna(ok: 1);
    data.dna['live'] = ProfileDna(ok: 2);
    data.ispMemory['net'] = 'ghost';
    data.guardianPreparedId = 'ghost';
    data.pruneToProfiles({'live'});
    expect(data.dna.keys, ['live']);
    expect(data.ispMemory, isEmpty);
    expect(data.guardianPreparedId, '');
  });

  test('A-M5: smart picks skip SS under armed chain, never disarm', () {
    final controller = src('lib/xray/xray_controller.dart');
    final start = controller.indexOf('void _smartSelect(Profile p)');
    final select = controller.substring(start, start + 1200);
    expect(select, contains('_smartSkipsSs(p)'));
    expect(select.contains('neutralizeSsChainFor'), isFalse);
    // Candidate filtering at every smart pick site.
    expect(controller, contains('profiles.where((p) => !_smartSkipsSs(p))'));
    expect(controller, contains('if (!_smartSkipsSs(p))'));
    expect(controller, contains('_smartSkipsSs(p)'));
    // Manual select() still neutralizes with notice (2259).
    expect(controller, contains('bool neutralizeSsChainFor(Profile? p)'));
  });

  test('B-M1: smart page themed + localized en/fa', () {
    final page = src('lib/ui/ember/smart_features_2260_pages.dart');
    expect(page, contains('EmberBackground('));
    expect(page, contains('extendBodyBehindAppBar: true'));
    expect(page, contains('AppLocalizations.of(context)'));
    // No leftover hardcoded section titles.
    expect(page.contains("'Silent guardian'"), isFalse);
    expect(page.contains("'Offline vault'"), isFalse);
    expect(page.contains("'Smart features (2260)'"), isFalse);
    final en = jsonDecode(src('lib/l10n/app_en.arb')) as Map;
    final fa = jsonDecode(src('lib/l10n/app_fa.arb')) as Map;
    final pageKeys = en.keys
        .whereType<String>()
        .where((k) => k.startsWith('ember2260Page'))
        .toList();
    expect(pageKeys.length, greaterThanOrEqualTo(70));
    for (final k in pageKeys) {
      expect(fa.containsKey(k), isTrue, reason: 'fa missing $k');
      expect(fa[k], isNot(en[k]), reason: 'fa untranslated $k');
    }
  });

  test('B-M2 + lows: vault password rules, sealed behind Show, Wrap', () {
    expect(vaultExportPasswordProblem('short', 'short'), 'too-short');
    expect(vaultExportPasswordProblem('longenough', 'different'), 'mismatch');
    expect(vaultExportPasswordProblem('longenough', 'longenough'), isNull);
    expect(vaultExportPasswordProblem('12345678', '12345678'), isNull);
    final page = src('lib/ui/ember/smart_features_2260_pages.dart');
    expect(page, contains('_vaultConfirm'));
    expect(page, contains('vaultExportPasswordProblem'));
    expect(page, contains('_showSealed'));
    expect(page, contains('ember2260PageVaultShowSealed'));
    // Sealed text no longer lands in the status line.
    expect(page.contains('Copyable vault text'), isFalse);
    // B-L4 Wrap buttons, B-L1 compute, B-L3 try/catch,
    // A-L7 unique timestamped filename, B-L2 graveyard cap.
    expect(page, contains('Wrap('));
    expect(page, contains('compute(_sealVaultIsolate'));
    expect(page, contains('compute(_unsealVaultIsolate'));
    expect(page, contains('ember2260PageVaultExportFailed'));
    expect(page, contains('ember-vault-\$stamp'));
    expect(page, contains('ember2260PageGraveyardMore'));
  });

  test('About: only patterniha named as source, licences untouched', () {
    const banned = ['armanlife', 'litvinovtd', 'ZethRise', 'parsa222'];
    // Every arb: the About-surface keys carry none of the
    // banned names; licences keys keep their credits.
    for (final f in Directory('lib/l10n').listSync().whereType<File>()) {
      if (!f.path.endsWith('.arb')) continue;
      final arb = jsonDecode(f.readAsStringSync()) as Map;
      for (final key in [
        'licenseNote',
        'qeliAbout',
        'zurvanAbout',
        'emberSettingsServesQeliProfiles',
      ]) {
        final value = arb[key];
        if (value is! String) continue;
        for (final name in banned) {
          expect(
            value.contains(name),
            isFalse,
            reason: '${f.path} $key still names $name',
          );
        }
      }
      expect(
        (arb['licenseNote'] as String).contains('patterniha'),
        isTrue,
        reason: '${f.path} licenseNote must name patterniha',
      );
    }
    // Licences surface untouched: credits still there.
    final en = jsonDecode(src('lib/l10n/app_en.arb')) as Map;
    expect(en['licensesQeliTitle'], contains('litvinovtd'));
    expect(en['licensesZurvanTitle'], contains('ZethRise'));
    // Hardcoded Zurvan page credit cleaned.
    final zurvan = src('lib/ui/ember/zurvan_pages.dart');
    for (final name in banned) {
      expect(zurvan.contains(name), isFalse, reason: 'zurvan page: $name');
    }
    // Owner name absent from the touched surfaces.
    final page = src('lib/ui/ember/smart_features_2260_pages.dart');
    expect(page.contains('Rayan Vakili'), isFalse);
  });

  test('cheap lows: graveyard due, game-lock refresh, call-safe latch', () {
    // A-L1: due measured from max(quarantinedAt, lastRecheck).
    final dna = ProfileDna(quarantinedAtMs: 1000000);
    expect(
      graveyardRecheckDue(dna, nowMs: 1000000 + 3600000),
      isFalse,
      reason: 'fresh burial is not instantly due',
    );
    expect(graveyardRecheckDue(dna, nowMs: 1000000 + 6 * 3600000), isTrue);
    dna.lastRecheckMs = 1000000 + 6 * 3600000;
    expect(
      graveyardRecheckDue(dna, nowMs: 1000000 + 7 * 3600000),
      isFalse,
      reason: 'last conclusive recheck pushes the next one out',
    );
    final controller = src('lib/xray/xray_controller.dart');
    // A-L1: stamp only in the conclusive-outcome hook.
    expect(controller, contains('dna.lastRecheckMs = nowMs;'));
    expect(controller, contains('_smartGraveyardRecheckInFlight'));
    // A-L3: locked ping refreshes when a real delay appears.
    expect(controller, contains('data.gameLockPingMs < 0'));
    // A-L4: latch cleared on selection change by others.
    expect(
      controller,
      contains('if (p.id != _smartCallSafeAppliedId) _smartCallSafeAppliedId'),
    );
  });
}
