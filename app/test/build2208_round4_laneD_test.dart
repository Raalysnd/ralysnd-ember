/// Build 2208 round 4, lane D — rescan 2208r3 H1/H2.
/// H1: fa localizer memoized (bounded LRU), catch-all
/// bucket scanned once for non-ASCII-letter starts,
/// no-ASCII-letter strings short-circuit, literal
/// prefilter before the regex scan.
/// H2: alternating fail/ready helper read cannot journal
/// every failing check (window budget, not streak).
library;

import 'dart:ui' as ui;

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/engine_message_localizer.dart';
import 'package:firefox_vpn/xray/sidecar_platform.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final en = lookupAppLocalizations(const ui.Locale('en'));
  final fa = lookupAppLocalizations(const ui.Locale('fa'));
  final persian = RegExp(r'[\u0600-\u06FF]');

  group('H1: localizer cache / no double scan', () {
    setUp(debugClearLocalizerCache);

    test('rendering unchanged: matched, exact, unknown, en', () {
      expect(
        localizeEngineMessage(en, 'Subscription fetch failed.'),
        'Subscription fetch failed.',
      );
      final matched = localizeEngineMessage(
        fa,
        'Subscription answered HTTP 403.',
      );
      expect(persian.hasMatch(matched), isTrue);
      expect(matched, contains('403'));
      // Repeat (cache hit) renders identically.
      expect(
        localizeEngineMessage(fa, 'Subscription answered HTTP 403.'),
        matched,
      );
      const unknown = 'My own server note from the provider';
      expect(localizeEngineMessage(fa, unknown), unknown);
      expect(localizeEngineMessage(fa, unknown), unknown);
    });

    test('digit-start catch-all template still matches (single scan)', () {
      final out = localizeEngineMessage(
        fa,
        '3 of 5 services answered through this node.',
      );
      expect(out, isNot('3 of 5 services answered through this node.'));
      expect(persian.hasMatch(out), isTrue);
      expect(out, contains('3'));
      expect(out, contains('5'));
    });

    test('no-ASCII-letter strings pass through and are not cached', () {
      const alreadyFa = 'اتصال برقرار شد';
      expect(localizeEngineMessage(fa, alreadyFa), alreadyFa);
      expect(localizeEngineMessage(fa, '۱۲۳'), '۱۲۳');
      expect(debugLocalizerCacheSize, 0);
    });

    test('cache memoizes repeats and stays bounded under churn', () {
      localizeEngineMessage(fa, '123 ms');
      localizeEngineMessage(fa, '123 ms');
      localizeEngineMessage(fa, '123 ms');
      expect(debugLocalizerCacheSize, 1);
      // 2000 unique log-ish lines: bounded at 512.
      for (var i = 0; i < 2000; i++) {
        localizeEngineMessage(
          fa,
          '2026/12/17 [Info] [$i] tunneling to tcp:host$i.example.com:443',
        );
      }
      expect(debugLocalizerCacheSize, lessThanOrEqualTo(512));
      // Still correct after evictions.
      expect(localizeEngineMessage(fa, '123 ms'), '123 ms');
      final matched = localizeEngineMessage(fa, 'Subscription fetch failed.');
      expect(persian.hasMatch(matched), isTrue);
    });

    test('oversized messages render but are not retained', () {
      final big = 'The ${'x' * 2000} end.';
      expect(localizeEngineMessage(fa, big), big);
      expect(debugLocalizerCacheSize, 0);
    });

    test('requiredLiteralOf is conservative', () {
      expect(
        requiredLiteralOf(r'^Subscription\ answered\ HTTP\ (.+?)\.$'),
        'Subscription answered HTTP ',
      );
      expect(
        requiredLiteralOf(r'^(.+?)\ imported\ config\(s\)\.$'),
        ' imported config(s).',
      );
      // Constructs outside the template shape: no prefilter.
      expect(requiredLiteralOf(r'^(foo|bar)\ baz\ qux$'), isNull);
      expect(requiredLiteralOf(r'^[A-Z]+\ failed\ here$'), isNull);
      expect(requiredLiteralOf(r'^a\ b$'), isNull); // run too short
      expect(requiredLiteralOf(r'^\d+\ services\ answered$'), isNull);
    });

    test('benchmark: cached repeats and unique log lines', () {
      const cases = {
        'unmatched The': 'The quick brown fox jumps over the lazy dog near the river bank today.',
        'ping 123 ms': '123 ms',
        'matched pattern': 'Subscription answered HTTP 403.',
        'city row': 'Frankfurt am Main',
      };
      for (final e in cases.entries) {
        localizeEngineMessage(fa, e.value); // warm + cache
        const n = 5000;
        final sw = Stopwatch()..start();
        var sink = 0;
        for (var i = 0; i < n; i++) {
          sink += localizeEngineMessage(fa, e.value).length;
        }
        sw.stop();
        // ignore: avoid_print
        print(
          'BENCH cached ${e.key}: '
          '${(sw.elapsedMicroseconds / n).toStringAsFixed(2)} us/call sink=$sink',
        );
        // Generous bound: a cache hit is a hash lookup;
        // the pre-fix scan measured 25–188 us/call here.
        expect(sw.elapsedMicroseconds / n, lessThan(20));
      }
      // Unique lines (cache misses): literal prefilter +
      // single catch-all scan. Pre-fix: ~349 us/call.
      final sw = Stopwatch()..start();
      var sink = 0;
      for (var i = 0; i < 5000; i++) {
        sink += localizeEngineMessage(
          fa,
          '2026/12/17 22:40:01 [Info] [$i] proxy/vless/outbound: tunneling request to tcp:host$i.example.com:443',
        ).length;
      }
      sw.stop();
      // ignore: avoid_print
      print(
        'BENCH unique log lines: '
        '${(sw.elapsedMicroseconds / 5000).toStringAsFixed(2)} us/call sink=$sink',
      );
      expect(sw.elapsedMicroseconds / 5000, lessThan(100));
    });
  });

  group('H2: alternating helper read journals bounded', () {
    SidecarState ready() =>
        const SidecarState(available: true, running: true, ready: true);

    int readFailedLines(XrayController c) => c.diagnostics.entries
        .where((e) => e.text.contains('state read failed'))
        .length;

    test(
      'fail/ready alternating for an hour journals once per window',
      () async {
        final c = XrayController();
        addTearDown(c.dispose);
        var now = DateTime(2026, 12, 17, 20);
        c.nowForHelperSupervision = () => now;
        var restarts = 0;
        Future<SidecarState> wedged() async =>
            throw StateError('channel wedged');
        // 180 alternating pairs at 10 s supervision cadence
        // (60 min): pre-fix this journaled 180 lines.
        for (var i = 0; i < 180; i++) {
          await c.testSuperviseHelper(
            read: wedged,
            ticks: 0,
            restart: () async => restarts++,
          );
          now = now.add(const Duration(seconds: 10));
          await c.testSuperviseHelper(
            read: () async => ready(),
            ticks: 0,
            restart: () async => restarts++,
          );
          now = now.add(const Duration(seconds: 10));
        }
        expect(restarts, 0);
        // One line per 10-minute window over the hour.
        expect(readFailedLines(c), 6);
        // The re-journaled line reports the suppressed count.
        expect(
          c.diagnostics.entries
              .where((e) => e.text.contains('were not journaled'))
              .length,
          greaterThanOrEqualTo(1),
        );
      },
    );

    test(
      'a different error journals; a third distinct one is capped',
      () async {
        final c = XrayController();
        addTearDown(c.dispose);
        var now = DateTime(2026, 12, 17, 20);
        c.nowForHelperSupervision = () => now;
        Future<void> fail(String msg) async {
          await c.testSuperviseHelper(
            read: () async => throw StateError(msg),
            ticks: 0,
            restart: () async {},
          );
          now = now.add(const Duration(seconds: 10));
          await c.testSuperviseHelper(
            read: () async => ready(),
            ticks: 0,
            restart: () async {},
          );
          now = now.add(const Duration(seconds: 10));
        }

        await fail('alpha');
        await fail('alpha'); // identical repeat: suppressed
        expect(readFailedLines(c), 1);
        await fail('beta'); // new evidence: journals
        expect(readFailedLines(c), 2);
        await fail('gamma'); // window cap: suppressed
        await fail('delta');
        expect(readFailedLines(c), helperReadErrorJournalMaxInWindow);
      },
    );

    test('sustained ready clears the budget (new incident journals)', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      var now = DateTime(2026, 12, 17, 20);
      c.nowForHelperSupervision = () => now;
      Future<SidecarState> wedged() async => throw StateError('channel wedged');
      await c.testSuperviseHelper(read: wedged, ticks: 0, restart: () async {});
      expect(readFailedLines(c), 1);
      // Ready streak sustained past helperSustainedReadyMs.
      await c.testSuperviseHelper(
        read: () async => ready(),
        ticks: 0,
        restart: () async {},
      );
      now = now.add(
        const Duration(milliseconds: helperSustainedReadyMs + 1000),
      );
      await c.testSuperviseHelper(
        read: () async => ready(),
        ticks: 0,
        restart: () async {},
      );
      // Same error again: a new incident, journals at once
      // even though the 10-minute window has not slid.
      await c.testSuperviseHelper(read: wedged, ticks: 0, restart: () async {});
      expect(readFailedLines(c), 2);
    });
  });
}
