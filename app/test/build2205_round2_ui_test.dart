/// Build 2205 round-2 — UI/battery/perf lane fixes:
/// partials 25, 28, 62, 63, 65, 92, 93 + NEW 1-6
/// (rescan2205-ui.md). 55 held, 70 documented minimal.
library;

import 'dart:io';

import 'package:firefox_vpn/aether/aether_platform.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/app_localizations_en.dart';
import 'package:firefox_vpn/l10n/app_localizations_fa.dart';
import 'package:firefox_vpn/ui/ember/battery_report.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/map_widgets.dart';
import 'package:firefox_vpn/ui/ember/profile_row.dart';
import 'package:firefox_vpn/ui/ember/stage_labels.dart';
import 'package:firefox_vpn/ui/ember/visible_poll.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

void main() {
  group('battery 28/65', () {
    test('mid-session charging taints even with clean edges', () {
      BatterySessionRecord? got;
      final t = BatterySessionTracker(onSession: (r) => got = r);
      t.note(
        engine: 'V2Ray',
        nowMs: 0,
        reading: const BatteryReading(level: 90, charging: false),
      );
      // Plug in mid-session, unplug before the end, net drain.
      t.note(
        engine: 'V2Ray',
        nowMs: 1800000,
        reading: const BatteryReading(level: 95, charging: true),
      );
      t.note(
        engine: null,
        nowMs: 3600000,
        reading: const BatteryReading(level: 85, charging: false),
      );
      expect(got, isNotNull);
      expect(got!.chargingSeen, isTrue);
      expect(got!.chargingTainted, isTrue);
      expect(got!.measured, isFalse);
      // And it survives the JSON round-trip.
      final back = BatterySessionRecord.fromJson(got!.toJson());
      expect(back!.chargingSeen, isTrue);
    });

    test('checkpoint carries last level; adoption keeps the session', () {
      final t = BatterySessionTracker(onSession: (_) {});
      t.note(
        engine: 'Lantern',
        nowMs: 1000,
        reading: const BatteryReading(level: 80, charging: false),
      );
      t.note(
        engine: 'Lantern',
        nowMs: 61000,
        reading: const BatteryReading(level: 78, charging: false),
      );
      final snap = t.openSnapshot(62000)!;
      expect(snap.endLevel, 78);

      // App restart, same engine still live: adopt, no split.
      BatterySessionRecord? got;
      final t2 = BatterySessionTracker(onSession: (r) => got = r);
      t2.seedFromCheckpoint(snap);
      expect(t2.hasOpenSession, isTrue);
      t2.note(
        engine: null,
        nowMs: 3601000,
        reading: const BatteryReading(level: 70, charging: false),
      );
      expect(got!.startMs, 1000);
      expect(got!.startLevel, 80);
      expect(got!.endLevel, 70);
      expect(got!.incomplete, isFalse);
      expect(got!.measured, isTrue);
    });

    test('load does not auto-recover; shell resolves (source pin)', () {
      final report = read('lib/ui/ember/battery_report.dart');
      expect(report, isNot(contains('if (log.recoverOpenSession())')));
      final shell = read('lib/ui/ember/ember_shell.dart');
      // Round-3: adoption carries the gap taint and the
      // checkpoint cadence is 30 s (scan 65).
      expect(shell, contains('seedFromCheckpoint('));
      expect(shell, contains('chargingTaint: taint'));
      expect(shell, contains('Duration(seconds: 30)'));
      expect(shell, contains('powerChanges.listen'));
    });
  });

  group('25/NEW-1 proof words + pill action (source pins)', () {
    final shell = read('lib/ui/ember/ember_shell.dart');
    test('bar upgrades Psiphon/UR on proof', () {
      expect(shell, contains('on && _psiphon.trafficProven'));
      expect(shell, contains('emberShellConnectedViaPsiphon'));
      expect(shell, contains('on && _ur.trafficProven'));
      expect(shell, contains('emberShellConnectedViaUrnetwork'));
    });
    test('pill action keys on session-up, fill rule held', () {
      expect(shell, contains('if (on) return'));
      expect(shell, contains('emberShellDisconnect'));
      // Owner-held scan 55: orange fill still prefix-based.
      expect(shell, contains('bool _pillConnected'));
      expect(
        shell,
        contains(
          'stateWord.startsWith(AppLocalizations.of(context).emberHomeConnected)',
        ),
      );
    });
    test('green dots are proof-gated', () {
      expect(
        read('lib/ui/ember/urnetwork_engine_pages.dart'),
        contains('on && ur.trafficProven'),
      );
      expect(
        read('lib/ui/ember/psiphon_pages.dart'),
        contains('state.connected && psiphon.trafficProven'),
      );
      expect(
        read('lib/ui/ember/aether_pages.dart'),
        contains('aetherExitProven('), // PIN 2259 H2/M7
      );
    });
  });

  group('62/NEW-6 no shrink-to-fit (source pins)', () {
    test('cited FittedBox sites are gone', () {
      final shell = read('lib/ui/ember/ember_shell.dart');
      expect(shell, isNot(contains('Scale-down backstop')));
      final home = read('lib/ui/ember/ember_home.dart');
      expect(home, isNot(contains('heroScaled')));
      final theme = read('lib/ui/ember/ember_theme.dart');
      final button = theme.substring(theme.indexOf('class EmberButton'));
      expect(
        button.substring(0, button.indexOf('class ', 10)),
        isNot(contains('FittedBox')),
      );
      final accounts = read('lib/ui/ember/ember_accounts.dart');
      // 2209 visual lane: ONE deliberate scaleDown —
      // the remaining-quota numeral+unit figure scales
      // as one piece inside a Flexible so 'GB
      // REMAINING' cannot clip at 1.3 font scale.
      // Labels still never shrink-to-fit; a second
      // FittedBox anywhere in the file breaks this.
      expect('FittedBox('.allMatches(accounts).length, 1);
      expect(accounts, contains('fit: BoxFit.scaleDown'));
      expect(accounts, isNot(contains('Size(0, 40)')));
    });
    test('no internal build/audit refs in en/fa subtitles', () {
      for (final arb in ['lib/l10n/app_en.arb', 'lib/l10n/app_fa.arb']) {
        final text = read(arb);
        expect(text, isNot(contains('build 21')), reason: arb);
        expect(text, isNot(contains('audit A')), reason: arb);
        expect(text, isNot(contains('ساخت 21')), reason: arb);
      }
    });
  });

  group('63 fa stage labels + parity', () {
    test('aether native labels localize, unknown passes through', () {
      final en = AppLocalizationsEn();
      final fa = AppLocalizationsFa();
      AetherState s(String label) => AetherState(stageLabel: label);
      expect(aetherStageLabel(en, s('Handshake')), 'Handshake');
      expect(aetherStageLabel(fa, s('Handshake')), isNot('Handshake'));
      expect(aetherStageLabel(fa, s('Engine exited (code 3)')), contains('3'));
      expect(aetherStageLabel(fa, s('weird detail')), 'weird detail');
    });
    test('new keys have real fa', () {
      final en = AppLocalizationsEn();
      final fa = AppLocalizationsFa();
      expect(fa.arenaPanelRace, isNot(en.arenaPanelRace));
      expect(
        fa.emberSettingsAutomaticRefresh,
        isNot(en.emberSettingsAutomaticRefresh),
      );
      expect(fa.emberServersDirectScan, isNot(en.emberServersDirectScan));
      expect(
        fa.emberAccountsBalancerReserves,
        isNot(en.emberAccountsBalancerReserves),
      );
      expect(fa.emberImportFromLinkTitle, isNot(en.emberImportFromLinkTitle));
      expect(fa.emberStageStartingCore, isNot(en.emberStageStartingCore));
      expect(
        fa.emberSettingsRulesetImportGate,
        isNot(en.emberSettingsRulesetImportGate),
      );
      expect(
        fa.emberSettingsEffectiveJsonGate,
        isNot(en.emberSettingsEffectiveJsonGate),
      );
    });
    test('arena page has no hardcoded status words', () {
      final arena = read('lib/ui/ember/arena_page.dart');
      for (final word in [
        "'Panel race'",
        "'Run the race'",
        "'Results'",
        "'Lanes'",
        "'Preparation'",
      ]) {
        expect(arena, isNot(contains(word)), reason: word);
      }
    });
  });

  group('NEW-2 dead gates get setters (source pins)', () {
    test('all four gates are settable and gate their surfaces', () {
      final settings = read('lib/ui/ember/ember_settings.dart') + read('lib/ui/ember/v2ray_feature_panels.dart'); // 2249
      expect(settings, contains('s.rulesetImportEnabled = v'));
      expect(settings, contains('s.effectiveJsonEnabled = v'));
      expect(settings, contains('s.usageRankingEnabled = v'));
      expect(settings, contains('s.outboundQualityEnabled = v'));
      expect(settings, contains('if (s.usageRankingEnabled)'));
      expect(settings, contains('if (s.outboundQualityEnabled)'));
    });
  });

  group('NEW-4 native screen-off loops (source pins)', () {
    String kt(String f) =>
        read('android/app/src/main/kotlin/com/ralysnd/ember/$f');
    test('republish stretches screen-off in all three stores', () {
      for (final f in [
        'LanternVpnService.kt',
        'UrVpnService.kt',
        'PsiphonVpnService.kt',
      ]) {
        expect(kt(f), contains('REPUBLISH_SCREEN_OFF_MS = 60_000L'), reason: f);
        expect(kt(f), contains('republishDelayMs()'), reason: f);
      }
    });
    test('emberwarp log tail + psiphon bridge watch stretch', () {
      expect(kt('EmberWarpCore.kt'), contains('logWatchSleepMs'));
      expect(
        kt('PsiphonVpnService.kt'),
        contains('if (screenOn) 5000 else 30000'),
      );
    });
    test('power broadcast receiver registered', () {
      final main = kt('MainActivity.kt');
      expect(main, contains('ACTION_POWER_CONNECTED'));
      expect(main, contains('registerPowerReceiver()'));
    });
  });

  group('NEW-5 memoization (source pins)', () {
    test('versions + caches exist', () {
      final controller = read('lib/xray/xray_controller.dart');
      expect(controller, contains('int get profilesVersion'));
      expect(controller, contains('int get delayHistoryVersion'));
      final servers = read('lib/ui/ember/ember_servers.dart');
      expect(servers, contains('_flatItemsCached(fingerprint)'));
      expect(servers, contains('_pingSummaryCached('));
      final pages = read('lib/ui/ember/features_2196_pages.dart');
      expect(pages, contains('_ranksCache'));
      expect(pages, contains('_rowsCache'));
    });
  });

  testWidgets('NEW-3/92 profile row: RTL menu at end, single semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final xray = XrayController();
    final profile = Profile(
      id: 'p1',
      name: 'Frankfurt',
      protocol: Protocol.vless,
      address: 'example.com',
      delayMs: 38,
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('fa'),
        home: Scaffold(
          body: DenseProfileRow(xray: xray, profile: profile),
        ),
      ),
    );
    await tester.pump();
    // RTL: the ⋮ menu overlay sits at the physical left
    // (the end side), over the reserved spacer.
    final menu = find.byIcon(Icons.more_vert_rounded);
    expect(menu, findsOneWidget);
    final menuRect = tester.getRect(menu);
    final rowRect = tester.getRect(find.byType(DenseProfileRow));
    expect(menuRect.center.dx, lessThan(rowRect.center.dx));
    // One semantics node carries the row label; the child
    // texts are excluded (no double announcement).
    // Exactly one semantics node carries the row label
    // (child texts excluded — no double announcement).
    expect(find.bySemanticsLabel(RegExp('Frankfurt')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('38 ms')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('62 EmberButton label wraps at large text scale', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: EmberButton(
                  label: 'A very long primary action label here',
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // Wrapped: taller than a single-line button.
    expect(tester.getSize(find.byType(EmberButton)).height, greaterThan(60));
  });

  testWidgets('62 MapBarCell wraps instead of ellipsising', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 80,
            child: MapBarCell(
              label: 'ACTIVE CONFIG',
              value: 'Germany · Frankfurt',
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final label = tester.widget<Text>(find.text('ACTIVE CONFIG'));
    expect(label.maxLines, 2);
  });

  testWidgets('93 VisiblePagePoll stops in background, resumes fresh', (
    tester,
  ) async {
    var ticks = 0;
    await tester.pumpWidget(
      MaterialApp(home: _PollProbe(onTick: () => ticks++)),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(ticks, greaterThanOrEqualTo(2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final atPause = ticks;
    await tester.pump(const Duration(seconds: 5));
    expect(ticks, atPause, reason: 'no polls while backgrounded');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(ticks, greaterThan(atPause), reason: 'fresh tick on resume');
  });
}

class _PollProbe extends StatefulWidget {
  const _PollProbe({required this.onTick});
  final VoidCallback onTick;
  @override
  State<_PollProbe> createState() => _PollProbeState();
}

class _PollProbeState extends State<_PollProbe>
    with WidgetsBindingObserver, VisiblePagePoll {
  @override
  Duration get pollPeriod => const Duration(seconds: 1);
  @override
  void onPollTick() => widget.onTick();
  @override
  Widget build(BuildContext context) => const SizedBox();
}
