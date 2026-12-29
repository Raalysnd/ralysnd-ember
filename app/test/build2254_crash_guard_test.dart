/// Build 2254 (owner add: mobile crashes constantly).
/// Locks: last-crash summary surfaced from crash.log,
/// uncaught journal dedupe/bounds, early startup errors
/// buffered, startup failure screen, OOM image-cache
/// guard, dead chain-session recovery, native exit
/// reasons naming low-memory kills.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/crash_guard.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  test('last crash summary parses the newest record, scrubbed', () {
    const log = '''
2026-12-28 01:00:00.000 +0330 [breadcrumb] process-birth com.ralysnd.ember
==== ember crash record ====
time: 2026-12-28 01:02:03.000 +0330
build: 2.2.0 (2253)
where: uncaught
thread: main
throwable: java.lang.OutOfMemoryError: failed to allocate
    at com.ralysnd.ember.Foo.bar(Foo.kt:1)
==== ember crash record ====
time: 2026-12-28 02:00:00.000 +0330
build: 2.2.0 (2253)
where: CoreService.onStartCommand
thread: main
throwable: java.lang.NullPointerException: boom at 203.0.113.9
    at com.ralysnd.ember.Baz.qux(Baz.kt:2)
''';
    final s = lastCrashSummary(log);
    expect(s, contains('2026-12-28 02:00:00'));
    expect(s, contains('CoreService.onStartCommand'));
    expect(s, contains('NullPointerException'));
    expect(s, isNot(contains('203.0.113.9')));
    expect(lastCrashSummary('no records here'), '');
    expect(lastBreadcrumb(log), contains('process-birth'));
  });

  test('uncaught record bounded + dedupe window', () {
    final stack = StackTrace.fromString(
      List.generate(100, (i) => '#$i frame$i').join('\n'),
    );
    final rec = formatUncaughtRecord('zone', 'x' * 2000, stack);
    expect(rec.length, lessThan(1200));
    expect(rec.split('\n').length, lessThanOrEqualTo(13));
    final now = DateTime(2026, 12, 28, 3);
    expect(
      shouldJournalUncaught(
        key: 'a',
        lastKey: 'a',
        lastAt: now,
        now: now.add(const Duration(seconds: 1)),
      ),
      isFalse,
    );
    expect(
      shouldJournalUncaught(
        key: 'a',
        lastKey: 'a',
        lastAt: now,
        now: now.add(const Duration(seconds: 11)),
      ),
      isTrue,
    );
    expect(
      shouldJournalUncaught(key: 'b', lastKey: 'a', lastAt: now, now: now),
      isTrue,
    );
  });

  test('startup net: early buffer, bounds, failure screen, OOM guard', () {
    final main = _src('lib/main.dart');
    expect(main, contains('_earlyAndroidErrors'));
    expect(main, contains('_flushEarlyAndroidErrors();'));
    expect(main, contains('shouldJournalUncaught('));
    expect(main, contains('512 * 1024'));
    expect(main, contains('startupFailureText(e)'));
    expect(_src('lib/crash_guard.dart'), contains('Ember failed to start.'));
    expect(main, contains('maximumSizeBytes = 64 << 20'));
    expect(main, contains('PlatformDispatcher.instance.onError'));
    expect(main, contains('runZonedGuarded'));
  });

  test('controller surfaces last crash + recovers dead chain', () {
    final c = _src('lib/xray/xray_controller.dart');
    expect(c, contains('String lastCrashReason'));
    expect(c, contains('lastCrashSummary(text)'));
    expect(c, contains("'Last crash: \$lastCrashReason'"));
    expect(c, contains('legacySsWarpSessionReaped2258')); // 2258 reap
    expect(c, contains('previous session crash: \$lastCrashReason'));
  });

  test('native exit reasons name low-memory + footprint', () {
    final k = _src(
      'android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt',
    );
    expect(k, contains('REASON_LOW_MEMORY'));
    expect(k, contains('REASON_CRASH_NATIVE'));
    expect(k, contains('REASON_EXCESSIVE_RESOURCE_USAGE'));
    expect(k, contains('pss'));
    final app = _src(
      'android/app/src/main/kotlin/com/ralysnd/ember/EmberApplication.kt',
    );
    expect(app, contains('CrashLog.install(base)'));
  });
}
