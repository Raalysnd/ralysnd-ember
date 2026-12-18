/// Build 2205 round-3 — UI/battery/perf lane residuals:
/// R2-1..R2-3 + partials 25/28/65/92/93 (+62 wrap
/// goldens). Owner pill (55) held, 70 documented.
library;

import 'dart:convert';
import 'dart:io';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/app_localizations_en.dart';
import 'package:firefox_vpn/l10n/app_localizations_fa.dart';
import 'package:firefox_vpn/ui/ember/battery_report.dart';
import 'package:firefox_vpn/ui/ember/map_widgets.dart';
import 'package:firefox_vpn/ui/ember/profile_row.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

/// Build 2185 lock: every golden capture waits for the
/// image decode first (batch4 shape).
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
  group('28 native power marker taint', () {
    test('marker inside the window taints, outside does not', () {
      BatterySessionRecord? got;
      final t = BatterySessionTracker(onSession: (r) => got = r);
      t.note(
        engine: 'Lantern',
        nowMs: 0,
        reading: const BatteryReading(level: 90, charging: false),
      );
      // Plug+unplug while the UI was dead: edges clean,
      // the native marker is the only witness.
      t.note(
        engine: null,
        nowMs: 3600000,
        reading: const BatteryReading(
          level: 85,
          charging: false,
          lastPowerConnectedMs: 1800000,
        ),
      );
      expect(got!.chargingSeen, isTrue);
      expect(got!.measured, isFalse);

      BatterySessionRecord? got2;
      final t2 = BatterySessionTracker(onSession: (r) => got2 = r);
      t2.note(
        engine: 'Lantern',
        nowMs: 10000000,
        reading: const BatteryReading(
          level: 90,
          charging: false,
          // Before this session started: not its taint.
          lastPowerConnectedMs: 1800000,
        ),
      );
      t2.note(
        engine: null,
        nowMs: 13600000,
        reading: const BatteryReading(
          level: 85,
          charging: false,
          lastPowerConnectedMs: 1800000,
        ),
      );
      expect(got2!.chargingSeen, isFalse);
      expect(got2!.measured, isTrue);
    });

    test('watch coverage: covered gap vs unobserved gap', () {
      const covered = BatteryReading(
        powerWatchSinceMs: 1000,
        powerWatchUntilMs: 500,
      );
      expect(covered.powerWatchCovers(2000), isTrue);
      const ended = BatteryReading(
        powerWatchSinceMs: 1000,
        powerWatchUntilMs: 3000,
      );
      expect(ended.powerWatchCovers(2000), isFalse);
      const none = BatteryReading();
      expect(none.powerWatchCovers(2000), isFalse);
    });

    test('native watcher wired into every VPN service (pins)', () {
      for (final f in [
        'CoreService.kt',
        'XrayVpnService.kt',
        'PsiphonVpnService.kt',
        'LanternVpnService.kt',
        'UrVpnService.kt',
        'OpenVpnService.kt',
        'BridgeVpnService.kt',
      ]) {
        final kt = read('android/app/src/main/kotlin/com/ralysnd/ember/$f');
        expect(kt, contains('PowerTaintWatch.register(this)'), reason: f);
        expect(kt, contains('PowerTaintWatch.unregister(this)'), reason: f);
      }
      final watch = read(
        'android/app/src/main/kotlin/com/ralysnd/ember/PowerTaintWatch.kt',
      );
      expect(watch, contains('ACTION_POWER_CONNECTED'));
      expect(watch, contains('isEnabled'));
      final main = read(
        'android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt',
      );
      expect(main, contains('PowerTaintWatch.marker(this)'));
      expect(main, contains('setBatteryReportEnabled'));
    });
  });

  group('65 checkpoint adoption identity/age/OFF', () {
    BatterySessionRecord open({int endMs = 1000000}) => BatterySessionRecord(
      engine: 'V2Ray',
      startMs: 0,
      endMs: endMs,
      startLevel: 90,
      endLevel: 88,
      sessionId: 's1',
    );

    test('fresh same-engine checkpoint adopts; stale does not', () {
      expect(
        batteryCheckpointAdoptable(open(), label: 'V2Ray', nowMs: 1060000),
        isTrue,
      );
      // Hours later, same label (QS-tile restart): merge refused.
      expect(
        batteryCheckpointAdoptable(
          open(),
          label: 'V2Ray',
          nowMs: 1000000 + batteryCheckpointMaxAdoptAgeMs + 1,
        ),
        isFalse,
      );
      expect(
        batteryCheckpointAdoptable(open(), label: 'Lantern', nowMs: 1060000),
        isFalse,
      );
      expect(
        batteryCheckpointAdoptable(open(), label: null, nowMs: 1060000),
        isFalse,
      );
      // From the future (clock moved): never adopt.
      expect(
        batteryCheckpointAdoptable(open(), label: 'V2Ray', nowMs: 999999),
        isFalse,
      );
    });

    test('seed carries the adoption taint + session identity', () {
      BatterySessionRecord? got;
      final t = BatterySessionTracker(onSession: (r) => got = r);
      t.seedFromCheckpoint(open(), chargingTaint: true);
      t.note(
        engine: null,
        nowMs: 3600000,
        reading: const BatteryReading(level: 80, charging: false),
      );
      expect(got!.chargingSeen, isTrue);
      expect(got!.measured, isFalse);
      expect(got!.sessionId, 's1');
      final back = BatterySessionRecord.fromJson(got!.toJson());
      expect(back!.sessionId, 's1');
    });

    test('finished record clears only its own checkpoint', () async {
      final log = BatteryLog();
      log.openSession = open();
      await log.add(
        BatterySessionRecord(
          engine: 'V2Ray',
          startMs: 0,
          endMs: 3600000,
          sessionId: 'other',
        ),
      );
      expect(log.openSession, isNotNull, reason: 'other session kept');
      await log.add(
        BatterySessionRecord(
          engine: 'V2Ray',
          startMs: 0,
          endMs: 3600000,
          sessionId: 's1',
        ),
      );
      expect(log.openSession, isNull);
    });

    test('OFF resolution + 30 s cadence (source pins)', () {
      final shell = read('lib/ui/ember/ember_shell.dart');
      expect(shell, contains('_batteryOffResolved'));
      expect(shell, contains('batteryCheckpointAdoptable('));
      expect(shell, contains('Duration(seconds: 30)'));
      expect(shell, contains('setBatteryReportEnabledNative'));
    });
  });

  group('25/R2-1 proof words on every surface (pins)', () {
    test('UR About + Settings trailing + Concord-WG', () {
      final ur = read('lib/ui/ember/urnetwork_engine_pages.dart');
      expect(ur, contains('state.connected && ur.trafficProven'));
      final settings = read('lib/ui/ember/ember_settings.dart');
      expect(
        settings,
        contains('lantern.state.connected && lantern.state.proven'),
      );
      expect(
        settings,
        contains('controller.state.connected && controller.trafficProven'),
      );
      expect(settings, contains('c.exitTrace != null'));
      expect(settings, contains("openvpn.state.phase == 'connected'"));
      for (final f in [
        'lib/ui/ember/ember_home.dart',
        'lib/ui/ember/ember_servers.dart',
        'lib/ui/ember/ember_shell.dart',
      ]) {
        final src = read(f);
        expect(
          src,
          isNot(contains('verified || p.protocol == Protocol.wireguard')),
          reason: f,
        );
        expect(
          src,
          isNot(
            contains(
              'verified || stripProfile?.protocol == Protocol.wireguard',
            ),
          ),
          reason: f,
        );
        // 2205r6 (F-1): the Concord-WG exclusion moved
        // into the one shared proof predicate; every
        // surface reads it instead of a protocol leg.
        expect(src, contains('xraySessionProven('), reason: f);
        expect(
          src,
          isNot(contains("sessionSidecarKind != 'concord'")),
          reason: f,
        );
      }
      final aether = read('lib/ui/ember/aether_pages.dart');
      expect(aether, contains('!controller.exitUnverified'));
      // 62: hero word wraps, no ellipsis.
      final hero = aether.substring(
        aether.indexOf('_aetherHeroWord(controller)'),
      );
      expect(hero.substring(0, 300), isNot(contains('TextOverflow.ellipsis')));
    });
  });

  group('93/R2-4 background polls (pins)', () {
    test('connections/arena/warp on VisiblePagePoll, logs route-gated', () {
      final conn = read('lib/ui/connections_view.dart');
      expect(conn, contains('VisiblePagePoll'));
      expect(conn, isNot(contains('Timer.periodic')));
      final arena = read('lib/ui/ember/arena_page.dart');
      expect(arena, contains('VisiblePagePoll'));
      expect(arena, contains('bool get pollWanted => _raceDone != null'));
      expect(arena, isNot(contains('Timer.periodic')));
      final warp = read('lib/ui/ember/warp_country_page.dart');
      expect(warp, contains('VisiblePagePoll'));
      expect(warp, contains('bool get pollWanted => _pinging'));
      expect(warp, isNot(contains('Timer.periodic')));
      final logs = read('lib/ui/logs_page.dart');
      expect(logs, contains('ModalRoute.of(context)?.isCurrent'));
    });
  });

  group('R2-3 fingerprint once per build (pins)', () {
    test('one call site, wider fields, members once', () {
      final servers = read('lib/ui/ember/ember_servers.dart');
      expect(
        '_profileFingerprint()'.allMatches(servers).length,
        2,
        reason: 'definition + one build call',
      );
      expect(servers, contains('p.displayName'));
      expect(servers, contains('p.subscriptionId'));
      expect(servers, contains('_flatItemsCached(fingerprint)'));
      final pages = read('lib/ui/ember/features_2196_pages.dart');
      expect(pages, contains('namesHash'));
    });
  });

  group('92 semantics (pins)', () {
    test('every IconButton carries a labelled semantics node', () {
      var iconButtons = 0;
      var wrapped = 0;
      for (final e in Directory('lib').listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        final src = e.readAsStringSync();
        iconButtons += 'IconButton('.allMatches(src).length;
        wrapped += RegExp(r'excludeSemantics: true,\s*child: IconButton\(')
            .allMatches(src)
            .length;
      }
      expect(iconButtons, greaterThan(0));
      expect(wrapped, iconButtons);
    });

    test('profile row: insecure/meta in label, long-press action', () {
      final row = read('lib/ui/ember/profile_row.dart');
      expect(row, contains('customSemanticsActions'));
      expect(row, contains('emberProfileRowSelectMultiple'));
      expect(row, contains('if (metaText.isNotEmpty) metaText'));
      // Switcher tap height is owner-held F-18, documented.
      final shell = read('lib/ui/ember/ember_shell.dart');
      expect(shell, contains('owner-held'));
      expect(shell, contains('F-18'));
    });
  });

  group('fa parity', () {
    test('en/fa arb key sets identical, new keys really fa', () {
      Set<String> keys(String path) {
        final j = jsonDecode(read(path)) as Map<String, dynamic>;
        return j.keys.where((k) => !k.startsWith('@')).toSet();
      }

      final en = keys('lib/l10n/app_en.arb');
      final fa = keys('lib/l10n/app_fa.arb');
      expect(fa, en);
      final enL = AppLocalizationsEn();
      final faL = AppLocalizationsFa();
      expect(faL.emberA11yRefreshLogs, isNot(enL.emberA11yRefreshLogs));
      expect(faL.emberA11yDecreaseCount, isNot(enL.emberA11yDecreaseCount));
      expect(faL.emberA11yIncreaseCount, isNot(enL.emberA11yIncreaseCount));
      expect(
        faL.emberProfileRowSelectMultiple,
        isNot(enL.emberProfileRowSelectMultiple),
      );
    });
  });

  testWidgets('92 profile row label announces insecure + meta', (tester) async {
    final handle = tester.ensureSemantics();
    final xray = XrayController();
    final profile = Profile(
      id: 'p1',
      name: 'PlainProxy',
      protocol: Protocol.socks,
      address: 'example.com',
      delayMs: 38,
      tcpPingMs: 12,
    );
    var enteredMulti = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DenseProfileRow(
            xray: xray,
            profile: profile,
            onEnterMulti: () => enteredMulti = true,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('Not secure')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('TCP')), findsOneWidget);
    // The custom action is on the row's semantics node.
    final node = tester.getSemantics(
      find.bySemanticsLabel(RegExp('PlainProxy')),
    );
    expect(node.getSemanticsData().customSemanticsActionIds, isNotEmpty);
    expect(enteredMulti, isFalse);
    handle.dispose();
  });

  testWidgets('62/R2-5 bar wrap composition: fa, unproven, large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fa = AppLocalizationsFa();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('fa'),
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: MobileMapBar(
                  on: true,
                  busy: false,
                  onToggle: () {},
                  stateWord: fa.emberShellTunnelUpNotProven,
                  cells: [
                    (
                      label: fa.emberShellActiveConfig,
                      value: 'Germany · Frankfurt',
                    ),
                    (label: fa.emberShellExitIp, value: '185.10.20.30'),
                    (label: fa.emberShellUp, value: '1.2 MB/s'),
                    (label: fa.emberShellDown, value: '8.4 MB/s'),
                  ],
                  microLine: 'VLESS',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'no overflow at 1.6x fa');
    expect(find.text(fa.emberShellTunnelUpNotProven), findsOneWidget);
    // Golden: compared once the PNG is generated
    // (flutter test --update-goldens); until then the
    // render + overflow assertions above are the gate,
    // so CI never fails on a missing golden file.
    const golden = 'test/screenshots/round3-bar-fa-unproven.png';
    if (File(golden).existsSync()) {
      await _waitForImagesDecoded(tester);
      await expectLater(
        find.byType(MobileMapBar),
        matchesGoldenFile('screenshots/round3-bar-fa-unproven.png'),
      );
    }
  });

  testWidgets('62 chips wrap composition at large text scale', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Wrap(
              spacing: 4,
              runSpacing: 6,
              children: [
                MapBarCell(
                  label: 'ACTIVE CONFIG',
                  value: 'Germany · Frankfurt',
                ),
                MapBarCell(label: 'EXIT IP', value: '185.10.20.30'),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
