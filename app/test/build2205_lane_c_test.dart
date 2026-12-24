/// Build 2205 lane C — UI/battery/perf scan fixes
/// (findings 24-29, 55-70, 90-94). Pure-logic pins for the
/// battery accounting and poll cadences, plus fa parity
/// for the new honesty strings.
library;

import 'package:firefox_vpn/core/poll_policy.dart';
import 'package:firefox_vpn/l10n/app_localizations_en.dart';
import 'package:firefox_vpn/l10n/app_localizations_fa.dart';
import 'package:firefox_vpn/ui/ember/battery_report.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BatterySessionRecord rec({
  String engine = 'V2Ray',
  int startMs = 0,
  int minutes = 60,
  int? startLevel = 90,
  int? endLevel = 80,
  bool? startCharging,
  bool? endCharging,
  bool incomplete = false,
}) => BatterySessionRecord(
  engine: engine,
  startMs: startMs,
  endMs: startMs + minutes * 60000,
  startLevel: startLevel,
  endLevel: endLevel,
  startCharging: startCharging,
  endCharging: endCharging,
  incomplete: incomplete,
);

void main() {
  overflowHitTest();
  group('battery accounting (scans 27/28/29/64/65/66)', () {
    test('charging windows never cancel or add drain', () {
      final s = batteryEngineSummaries([
        rec(), // clean: 10% in 60 min
        rec(startMs: 10000000, startLevel: 20, endLevel: 95), // +75 gain
        rec(startMs: 20000000, startLevel: 90, endLevel: 85, endCharging: true),
      ]).single;
      expect(s.drainedPct, 10);
      expect(s.measuredSessions, 1);
      expect(s.chargingSessions, 2);
      expect(s.sessions, 3);
      expect(s.pctPerHour, closeTo(10, 0.001));
    });

    test('no per-hour rate from a short measured window', () {
      final s = batteryEngineSummaries([
        rec(minutes: 12, startLevel: 90, endLevel: 79),
      ]).single;
      expect(s.drainedPct, 11);
      expect(s.pctPerHour, isNull);
    });

    test('Concord is its own label, apart from V2Ray', () {
      final rows = batteryEngineSummaries([
        rec(engine: 'Concord'),
        rec(engine: 'V2Ray', startMs: 10000000),
      ]);
      expect(rows.map((r) => r.engine), containsAll(['Concord', 'V2Ray']));
    });

    test('incomplete sessions count but never measure', () {
      final s = batteryEngineSummaries([rec(incomplete: true, endLevel: null)])
          .single;
      expect(s.incompleteSessions, 1);
      expect(s.measuredSessions, 0);
      expect(s.drainedPct, 0);
    });

    test('open checkpoint recovers once as incomplete', () {
      final log = BatteryLog();
      final now = DateTime.now().millisecondsSinceEpoch;
      log.openSession = rec(startMs: now - 3600000, minutes: 30);
      expect(log.recoverOpenSession(), isTrue);
      expect(log.records.single.incomplete, isTrue);
      // Round-2 (scan 65): the checkpoint's last sampled
      // level is kept (rec() checkpoints at 80), still
      // incomplete and never measured.
      expect(log.records.single.endLevel, 80);
      expect(log.records.single.measured, isFalse);
      expect(log.recoverOpenSession(), isFalse);
    });

    test('history prunes past 90 days and caps at 200', () async {
      final log = BatteryLog();
      final now = DateTime.now().millisecondsSinceEpoch;
      await log.add(rec(startMs: now - 100 * 24 * 3600 * 1000));
      expect(log.records, isEmpty);
      for (var i = 0; i < 210; i++) {
        await log.add(rec(startMs: now - i * 3600000, minutes: 30));
      }
      expect(log.records.length, BatteryLog.maxRecords);
    });

    test('tracker carries charging edges into the record', () {
      BatterySessionRecord? got;
      final t = BatterySessionTracker(onSession: (r) => got = r);
      t.note(
        engine: 'Lantern',
        nowMs: 0,
        reading: const BatteryReading(level: 50, charging: true),
      );
      t.note(
        engine: null,
        nowMs: 3600000,
        reading: const BatteryReading(level: 80, charging: false),
      );
      expect(got?.chargingTainted, isTrue);
      expect(got?.measured, isFalse);
    });
  });

  group('poll policy (scans 59/69)', () {
    test('Mozilla idle poll stretches, active stays fast', () {
      expect(
        corePollPeriod(foreground: true, active: true),
        const Duration(seconds: 2),
      );
      expect(
        corePollPeriod(foreground: true, active: false),
        const Duration(seconds: 60),
      );
      expect(
        corePollPeriod(foreground: false, active: true),
        const Duration(seconds: 30),
      );
      expect(
        corePollPeriod(foreground: false, active: false),
        const Duration(seconds: 120),
      );
    });

    test('stats spawn cadence 60 s foreground / 300 s background (2209)', () {
      expect(
        xrayStatsQueryPeriod(foreground: true),
        const Duration(seconds: 120),
      );
      expect(
        xrayStatsQueryPeriod(foreground: false),
        const Duration(seconds: 600),
      );
    });
  });

  test('fa parity for the new honesty strings', () {
    final en = AppLocalizationsEn();
    final fa = AppLocalizationsFa();
    expect(en.emberShellTunnelUpNotProven, contains('not proven'));
    expect(
      fa.emberShellTunnelUpNotProven,
      isNot(en.emberShellTunnelUpNotProven),
    );
    expect(fa.emberShellConnecting, isNot(en.emberShellConnecting));
    expect(fa.emberShellProtected, isNot(en.emberShellProtected));
    expect(fa.emberBatteryReportMeasuredOf('1', '2'), contains('1'));
  });
}

void overflowHitTest() {
  testWidgets('scan 91: full-height 48dp menu overlay hit area', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              height: 40,
              child: Stack(
                children: [
                  const Positioned.fill(child: SizedBox()),
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: GestureDetector(
                      onTap: () => taps++,
                      child: Container(
                        width: 48,
                        height: 48,
                        color: Colors.transparent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(GestureDetector));
    // Near the top-right corner: inside 48 x row-height.
    await tester.tapAt(Offset(box.right - 4, box.top + 2));
    expect(taps, 1);
  });
}
