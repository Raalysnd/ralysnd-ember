/// Build 2260 — owner-picked ALL 15 smart features + NAT64
/// dead-gateway removal + optimization measurements.
/// Every smart gate DEFAULT OFF; off = 2259 behaviour.
library;

import 'dart:convert';
import 'dart:io';

import 'package:firefox_vpn/ui/ember/ember_sync.dart'
    show sealBackup, unsealBackup;
import 'package:firefox_vpn/warp_country/warp_country.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/smart_features_2260.dart';
import 'package:firefox_vpn/xray/sub_fetch.dart';
import 'package:firefox_vpn/xray/sub_fetcher.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

ProfileDna dnaWith(List<({bool ok, int ping})> events, {int startMs = 0}) {
  final dna = ProfileDna();
  var at = startMs;
  for (final e in events) {
    at += 60000;
    dna.record(ok: e.ok, pingMs: e.ping, atMs: at);
  }
  return dna;
}

void main() {
  test('version pin 2261 (2260 pin advanced)', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2262'));
    expect(src('lib/app_info.dart'), contains("defaultValue: '2262'"));
  });

  test('all 15 smart gates default OFF + round-trip + anySmart2260', () {
    final s = XraySettings();
    final gates = [
      s.smartExitTimeMachine,
      s.smartConfigDna,
      s.smartSilentGuardian,
      s.smartBatteryPerGb,
      s.smartRouteMap,
      s.smartRescueQr,
      s.smartIspMode,
      s.smartGraveyard,
      s.smartCallSafe,
      s.smartGamePingLock,
      s.smartConfigWeather,
      s.smartStealthSchedule,
      s.smartExitPassport,
      s.smartOfflineVault,
      s.smartSelfHealingSub,
    ];
    expect(gates.length, 15);
    expect(gates.every((g) => !g), isTrue, reason: 'every gate default OFF');
    expect(s.anySmart2260, isFalse);
    expect(s.smartStealthHours, isEmpty);
    expect(s.smartGraveyardThreshold, 3);

    s.smartConfigDna = true;
    s.smartStealthHours = [3, 23];
    expect(s.anySmart2260, isTrue);
    final restored = XraySettings.fromJson(
      jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
    );
    expect(restored.smartConfigDna, isTrue);
    expect(restored.smartStealthHours, [3, 23]);
    expect(restored.smartGraveyard, isFalse);

    // A pre-2260 store (no smart keys) keeps defaults.
    final old = XraySettings.fromJson(<String, dynamic>{});
    expect(old.anySmart2260, isFalse);
    // Corrupt values clamp instead of crashing.
    final corrupt = XraySettings.fromJson(<String, dynamic>{
      'smartGraveyardThreshold': 999,
      'smartStealthHours': [25, -1, 5, 'x'],
    });
    expect(corrupt.smartGraveyardThreshold, 20);
    expect(corrupt.smartStealthHours, [5]);
  });

  test('feature 1: best hour needs real samples, rate then ping', () {
    final data = SmartData();
    expect(bestHourFor(data, 'DE'), isNull);
    final buckets = List.generate(24, (_) => HourBucket());
    data.hourBuckets['DE'] = buckets;
    buckets[3]
      ..ok = 2
      ..fail = 0
      ..pingSum = 100
      ..pingCount = 2;
    expect(bestHourFor(data, 'DE'), isNull, reason: '2 samples < 3 minimum');
    buckets[3].ok = 9;
    buckets[3].fail = 1;
    buckets[3].pingSum = 900;
    buckets[3].pingCount = 9;
    buckets[14]
      ..ok = 10
      ..fail = 0
      ..pingSum = 3000
      ..pingCount = 10;
    // 14:00 has the better rate (100% vs 90%) despite worse ping.
    expect(bestHourFor(data, 'DE')!.hour, 14);
    buckets[14].fail = 2; // now 83% < 90%
    expect(bestHourFor(data, 'DE')!.hour, 3);
  });

  test('feature 2: DNA score shrinks small samples, punishes death', () {
    const now = 100 * 24 * 3600 * 1000;
    expect(dnaScore(null, nowMs: now), isNull);
    expect(dnaScore(ProfileDna(), nowMs: now), isNull);
    final lucky = dnaWith([(ok: true, ping: 50)], startMs: now - 3600000);
    final proven = dnaWith([
      for (var i = 0; i < 50; i++) (ok: true, ping: 50),
      (ok: false, ping: -1),
    ], startMs: now - 3600000);
    expect(
      dnaScore(proven, nowMs: now)!,
      greaterThan(dnaScore(lucky, nowMs: now)!),
      reason: '1 lucky success must not outrank 50',
    );
    final dead = dnaWith([
      for (var i = 0; i < 20; i++) (ok: true, ping: 50),
    ], startMs: 0);
    dead.record(ok: false, pingMs: -1, atMs: now - 1000);
    final alive = dnaWith([
      for (var i = 0; i < 20; i++) (ok: true, ping: 50),
    ], startMs: now - 3600000);
    expect(dnaScore(dead, nowMs: now)!, lessThan(dnaScore(alive, nowMs: now)!));
  });

  test('feature 3: guardian pick excludes current + quarantined', () {
    final data = SmartData();
    data.dna['a'] = dnaWith([(ok: true, ping: 100)]);
    data.dna['b'] = dnaWith([
      for (var i = 0; i < 20; i++) (ok: true, ping: 80),
    ]);
    data.dna['c'] = dnaWith([
      for (var i = 0; i < 30; i++) (ok: true, ping: 40),
    ]);
    final pick = bestFallbackId(
      data: data,
      candidateIds: ['cur', 'a', 'b', 'c'],
      excludeId: 'cur',
      quarantinedIds: {'c'},
      delayOf: (_) => -1,
      nowMs: 10000000,
    );
    expect(pick, 'b');
    // No DNA anywhere: lowest known delay wins.
    final empty = SmartData();
    expect(
      bestFallbackId(
        data: empty,
        candidateIds: ['x', 'y'],
        excludeId: 'cur',
        quarantinedIds: const {},
        delayOf: (id) => id == 'x' ? 300 : 120,
        nowMs: 0,
      ),
      'y',
    );
    expect(
      bestFallbackId(
        data: empty,
        candidateIds: ['cur'],
        excludeId: 'cur',
        quarantinedIds: const {},
        delayOf: (_) => 10,
        nowMs: 0,
      ),
      isNull,
    );
  });

  test('feature 4: battery-per-GB honest until enough data', () {
    final agg = BatteryGb();
    expect(agg.pctPerGb, isNull);
    agg
      ..drainedPct = 2
      ..bytes = 10 * 1000 * 1000;
    expect(agg.pctPerGb, isNull, reason: 'under 50 MB floor');
    agg.bytes = 500 * 1000 * 1000;
    expect(agg.pctPerGb, closeTo(4.0, 0.001));
    final noDrain = BatteryGb(drainedPct: 0, bytes: 2000000000);
    expect(noDrain.pctPerGb, isNull);
  });

  test('feature 5: route map lines from session state', () {
    expect(
      routeMapLines(
        running: false,
        verified: false,
        profileName: 'x',
        protocolLabel: 'Trojan',
        exitCountry: '',
        exitIp: '',
        chainText: '',
      ).single,
      contains('No session'),
    );
    final lines = routeMapLines(
      running: true,
      verified: true,
      profileName: 'DE-1',
      protocolLabel: 'Trojan',
      exitCountry: 'DE',
      exitIp: '203.0.113.9',
      chainText: 'You → DE-1 (exit)',
    );
    expect(lines.join('\n'), contains('Exit country: DE'));
    expect(lines.join('\n'), contains('verified'));
  });

  test('feature 6: rescue QR payload is the real share link', () {
    final p = Profile(
      id: 'p1',
      name: 'DE-1',
      protocol: Protocol.trojan,
      address: '203.0.113.7',
      port: 443,
      uuidOrPassword: 'secret-1',
      security: 'tls',
    );
    final link = profileToLink(p);
    expect(link, startsWith('trojan://'));
    // The page warns before showing it (credentials inside).
    // Build 2261: the warning text lives in the arb keys now
    // (localized page); the pin follows it there.
    final page = src('lib/ui/ember/smart_features_2260_pages.dart');
    expect(page, contains('ember2260PageRescueDialogBody'));
    expect(src('lib/l10n/app_en.arb'), contains('This QR contains the config'));
    expect(page, contains('showProfileQr'));
  });

  test('feature 8: graveyard quarantine + recheck due', () {
    final dna = dnaWith([(ok: false, ping: -1), (ok: false, ping: -1)]);
    expect(graveyardShouldQuarantine(dna, threshold: 3), isFalse);
    dna.record(ok: false, pingMs: -1, atMs: 999999);
    expect(graveyardShouldQuarantine(dna, threshold: 3), isTrue);
    dna.quarantinedAtMs = 1000000;
    expect(graveyardShouldQuarantine(dna, threshold: 3), isFalse);
    expect(graveyardRecheckDue(dna, nowMs: 1000000 + 3600000), isFalse);
    expect(graveyardRecheckDue(dna, nowMs: 1000000 + 6 * 3600 * 1000), isTrue);
    // A success resets the streak (revival evidence).
    dna.record(ok: true, pingMs: 90, atMs: 2000000);
    expect(dna.failStreak, 0);
  });

  test('feature 9: jitter + call-safe pick', () {
    final steady = dnaWith([
      (ok: true, ping: 100),
      (ok: true, ping: 104),
      (ok: true, ping: 98),
      (ok: true, ping: 102),
    ]);
    final wild = dnaWith([
      (ok: true, ping: 60),
      (ok: true, ping: 300),
      (ok: true, ping: 70),
      (ok: true, ping: 280),
    ]);
    expect(jitterOf(steady)!, lessThan(jitterOf(wild)!));
    expect(jitterOf(dnaWith([(ok: true, ping: 10)])), isNull);
    final data = SmartData()
      ..dna['steady'] = steady
      ..dna['wild'] = wild;
    final pick = callSafePick(
      data: data,
      candidateIds: ['steady', 'wild'],
      quarantinedIds: const {},
    );
    expect(pick!.id, 'steady');
  });

  test('feature 10: game lock degradation threshold', () {
    expect(
      gameLockDegraded(lockedPingMs: 80, currentPingMs: 120, failStreak: 0),
      isFalse,
    );
    expect(
      gameLockDegraded(lockedPingMs: 80, currentPingMs: 200, failStreak: 0),
      isTrue,
    );
    expect(
      gameLockDegraded(lockedPingMs: 80, currentPingMs: 80, failStreak: 2),
      isTrue,
    );
    expect(
      gameLockDegraded(lockedPingMs: -1, currentPingMs: 500, failStreak: 0),
      isFalse,
      reason: 'no locked ping = no ping judgement',
    );
  });

  test('feature 11: weather from DNA trend', () {
    expect(weatherRisk(null), 'unknown');
    expect(weatherRisk(dnaWith([(ok: true, ping: 50)])), 'unknown');
    final storm = dnaWith([
      for (var i = 0; i < 5; i++) (ok: true, ping: 80),
      for (var i = 0; i < 5; i++) (ok: false, ping: -1),
    ]);
    expect(weatherRisk(storm), 'storm');
    final stable = dnaWith([for (var i = 0; i < 10; i++) (ok: true, ping: 80)]);
    expect(weatherRisk(stable), 'stable');
    final clearing = dnaWith([
      for (var i = 0; i < 3; i++) (ok: false, ping: -1),
      for (var i = 0; i < 2; i++) (ok: true, ping: 80),
      for (var i = 0; i < 5; i++) (ok: true, ping: 80),
    ]);
    expect(weatherRisk(clearing), 'clearing');
  });

  test('feature 12: stealth due once per chosen hour + rotation', () {
    final at = DateTime(2026, 12, 30, 3, 15);
    expect(
      stealthRotationDue(hours: const [], now: at, lastRotationKey: ''),
      isFalse,
    );
    expect(
      stealthRotationDue(hours: const [4], now: at, lastRotationKey: ''),
      isFalse,
    );
    expect(
      stealthRotationDue(hours: const [3], now: at, lastRotationKey: ''),
      isTrue,
    );
    expect(
      stealthRotationDue(
        hours: const [3],
        now: at,
        lastRotationKey: stealthRotationKey(at),
      ),
      isFalse,
      reason: 'already rotated this hour',
    );
    final data = SmartData();
    final next = stealthNextId(
      data: data,
      candidates: const [
        (id: 'cur', protocol: 'trojan'),
        (id: 'same', protocol: 'trojan'),
        (id: 'diff', protocol: 'vless'),
      ],
      currentId: 'cur',
      currentProtocol: 'trojan',
      quarantinedIds: const {},
      nowMs: 0,
    );
    expect(next, 'diff', reason: 'protocol actually rotates');
  });

  test('feature 13: passport collapse, sudden-change alert, no IP', () {
    final data = SmartData();
    expect(
      passportRecord(data, country: 'DE', profileName: 'a', atMs: 1000),
      isNull,
    );
    expect(
      passportRecord(data, country: 'DE', profileName: 'a', atMs: 2000),
      isNull,
    );
    expect(data.passport.length, 1, reason: 'same country collapses');
    final alert = passportRecord(
      data,
      country: 'IR',
      profileName: 'a',
      atMs: 3000,
    );
    expect(alert, contains('DE → IR'));
    // A different config changing country is not "sudden".
    expect(
      passportRecord(data, country: 'NL', profileName: 'b', atMs: 4000),
      isNull,
    );
    // The stored document carries no IP field anywhere.
    final doc = jsonEncode(data.toJson());
    expect(doc.contains('exitIp'), isFalse);
    expect(RegExp(r'\d+\.\d+\.\d+\.\d+').hasMatch(doc), isFalse);
  });

  test('feature 14: offline vault seal round-trip (existing crypto)', () {
    const backup = '{"profiles":[],"settings":{}}';
    final sealed = sealBackup(backup, 'correct horse');
    expect(unsealBackup(sealed, 'correct horse'), backup);
    expect(unsealBackup(sealed, 'wrong'), isNull);
    expect(sealed.contains('profiles'), isFalse, reason: 'sealed, not plain');
  });

  test('feature 15: mirror leg + report names the serving path', () async {
    final calls = <String>[];
    Future<SubResult> fake(
      String url, {
      bool allowCleartext = false,
      bool allowCleartextFallback = false,
      String certPin = '',
      String hwid = '',
      Map<String, String> headers = const {},
      String fallbackUrl = '',
      Map<String, String> hosts = const {},
    }) async {
      calls.add(url);
      if (url.contains('primary')) {
        throw const SubFetchException(
          kind: SubFetchErrorKind.network,
          message: 'blocked',
        );
      }
      return const SubResult(profiles: []);
    }

    final result = await fetchSubscriptionResilient(
      'https://primary.example/sub',
      transports: [
        directSubTransport(fetcher: fake),
        mirrorSubTransport(fetcher: fake),
        viaTunnelSubTransport(tunnelSocksPort: () => null, fetcher: fake),
      ],
      fallbackUrl: 'https://mirror.example/sub',
    );
    expect(result.transportUsed, 'mirror');
    expect(calls, [
      'https://primary.example/sub',
      'https://mirror.example/sub',
    ]);
    expect(
      subHealReportText(
        subName: 'MySub',
        transportUsed: result.transportUsed,
        failedTransports: const ['direct'],
      ),
      'MySub refreshed via the mirror (fallback) address. '
      'Failed first: direct.',
    );

    // No mirror set: precondition, never masks the real error.
    await expectLater(
      fetchSubscriptionResilient(
        'https://primary.example/sub',
        transports: [
          directSubTransport(fetcher: fake),
          mirrorSubTransport(fetcher: fake),
        ],
      ),
      throwsA(
        isA<SubFetchException>().having((e) => e.message, 'message', 'blocked'),
      ),
    );
  });

  test('smart data codec round-trip + prune + tolerant decode', () {
    final data = SmartData();
    data.dna['a'] = dnaWith([(ok: true, ping: 42)]);
    data.hourBuckets['DE'] = List.generate(24, (_) => HourBucket(ok: 1));
    data.passport.add(
      const PassportEntry(atMs: 5, country: 'DE', profileName: 'a'),
    );
    data.ispMemory['net1'] = 'a';
    data.guardianPreparedId = 'ghost';
    final restored = SmartData.fromJson(
      jsonDecode(jsonEncode(data.toJson())) as Map<String, dynamic>,
    );
    expect(restored.dna['a']!.ok, 1);
    expect(restored.hourBuckets['DE']![0].ok, 1);
    expect(restored.passport.single.country, 'DE');
    restored.pruneToProfiles({'a'});
    expect(restored.guardianPreparedId, '');
    expect(restored.dna.containsKey('a'), isTrue);
    // Garbage decodes to empty, never throws.
    final garbage = SmartData.fromJson(<String, dynamic>{
      'dna': 'x',
      'hours': {'DE': 'y'},
      'passport': [42, null],
    });
    expect(garbage.dna, isEmpty);
    expect(garbage.passport, isEmpty);
  });

  test('smart store coalesces writes (optimization measurement)', () async {
    final dir = await Directory.systemTemp.createTemp('smart2260');
    try {
      final store = SmartStore(file: File('${dir.path}/smart.json'));
      await store.ensureLoaded();
      final sw = Stopwatch()..start();
      for (var i = 0; i < 200; i++) {
        store.data.dna['p$i'] = dnaWith([(ok: true, ping: 50)]);
        store.markDirty();
      }
      await store.flush();
      sw.stop();
      // 200 records -> ONE file write (debounced/coalesced).
      expect(store.writeCount, 1);
      // ignore: avoid_print
      print(
        '2260 MEASURE smart-store: 200 records, '
        '${store.writeCount} write, ${sw.elapsedMilliseconds} ms',
      );
      final reread = SmartStore(file: File('${dir.path}/smart.json'));
      await reread.ensureLoaded();
      expect(reread.data.dna.length, 200);
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test('NAT64 dead-gateway mirror matches the Kotlin contract', () {
    const now = 1000000000000;
    expect(
      warpGatewayDead(streak: 2, deadAtMs: now - 1000, nowMs: now),
      isFalse,
    );
    expect(
      warpGatewayDead(streak: 3, deadAtMs: now - 1000, nowMs: now),
      isTrue,
    );
    expect(warpGatewayDead(streak: 9, deadAtMs: 0, nowMs: now), isFalse);
    expect(
      warpGatewayDead(
        streak: 9,
        deadAtMs: now - kWarpDeadAgeOutMs - 1,
        nowMs: now,
      ),
      isFalse,
    );
    expect(warpGatewayRecheckDue(deadAtMs: now - 1000, nowMs: now), isFalse);
    expect(
      warpGatewayRecheckDue(deadAtMs: now - kWarpDeadRecheckMs, nowMs: now),
      isTrue,
    );
    // Kotlin side carries the same constants + the new source.
    final kt = src(
      'android/app/src/main/kotlin/com/ralysnd/ember/WarpCountryExits.kt',
    );
    expect(kt, contains('const val DEAD_STREAK = 3'));
    expect(kt, contains('data/providers.yaml'));
    expect(kt, contains('parseProvidersYaml'));
    expect(kt, contains('fun probeTargets'));
    // Catalogue unchanged: still the 19 built-ins / 9 countries
    // (no unverified prefix was invented in 2260).
    expect('Gateway("'.allMatches(kt).length, 19);
  });

  test('wiring pins: panel on V2Ray page, hooks gated, engines untouched', () {
    final home = src('lib/ui/ember/ember_home.dart');
    expect(home, contains('SmartFeatures2260Panel(xray: xray)'));
    final panels = src('lib/ui/ember/v2ray_feature_panels.dart');
    expect(panels, contains('class SmartFeatures2260Panel'));
    final controller = src('lib/xray/xray_controller.dart');
    // Every hook returns at the gate check when off.
    expect(controller, contains('if (!settings.anySmart2260) return;'));
    expect(controller, contains('_smartObserverTick();'));
    expect(controller, contains('settings.smartSelfHealingSub'));
    // SS-in-WARP stays removed (2258 owner order).
    expect(controller.contains('ssInWarp'), isFalse);
    expect(controller.contains('SsChainPanel'), isFalse);
  });

  test('optimization measurement: damaged-check algorithm', () {
    // Old shape: profiles.any(...) per damaged entry.
    // New shape: hoisted id set. Count comparisons, and
    // time both at store scale (2000 profiles, 200 damaged).
    final profileIds = [for (var i = 0; i < 2000; i++) 'p$i'];
    final damaged = [for (var i = 0; i < 200; i++) 'ghost$i'];
    var oldComparisons = 0;
    final swOld = Stopwatch()..start();
    for (final d in damaged) {
      for (final id in profileIds) {
        oldComparisons++;
        if (id == d) break;
      }
    }
    swOld.stop();
    final live = profileIds.toSet();
    var newComparisons = 0;
    final swNew = Stopwatch()..start();
    for (final d in damaged) {
      newComparisons++;
      live.contains(d);
    }
    swNew.stop();
    expect(oldComparisons, 200 * 2000);
    expect(newComparisons, 200);
    // ignore: avoid_print
    print(
      '2260 MEASURE damaged-check: old $oldComparisons comparisons '
      '${swOld.elapsedMicroseconds} us, new $newComparisons lookups '
      '${swNew.elapsedMicroseconds} us (2000 profiles x 200 damaged)',
    );

    // DNA scoring throughput at store scale.
    final data = SmartData();
    for (var i = 0; i < 2000; i++) {
      data.dna['p$i'] = dnaWith([
        for (var j = 0; j < 10; j++) (ok: j % 3 != 0, ping: 50 + j),
      ]);
    }
    final sw = Stopwatch()..start();
    var sum = 0.0;
    for (var i = 0; i < 2000; i++) {
      sum += dnaScore(data.dna['p$i'], nowMs: 10000000) ?? 0;
    }
    sw.stop();
    expect(sum, greaterThan(0));
    // ignore: avoid_print
    print('2260 MEASURE dnaScore x2000: ${sw.elapsedMilliseconds} ms');
  });
}
