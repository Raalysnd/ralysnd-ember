// Build 2199 — crash-proof connect + core start + proof
// budgeting (diagnosis-proven shapes):
//
//  1. CRASH-PROOF CONNECT: ConcordCore's start thread and
//     ensureCore caught only Exception (and only
//     UnsatisfiedLinkError around loadLibrary), so a
//     nativeStart/nativeOpen/nativeSend Error escaped the
//     thread and killed the process on a connect tap.
//     MainActivity.inBackground/inBackgroundErr had the
//     same Exception-only hole for every sidecar start.
//     Dart: select()'s unawaited _switchOrConnect had NO
//     catch and connectFromTest caught only StateError —
//     a row tap could die as an unhandled async error
//     with Concord OFF (that path never loads native).
//     runAndroid now runs in a guarded zone with a
//     PlatformDispatcher handler journaling instead of
//     dying. XrayVpnService.watchProcesses gets the start
//     bodies' Throwable net.
//     R8: proguard-rules.pro had NO Concord keep rule —
//     the packaged 2198 dex renamed every JNI callback
//     (hostProtect/hostResolveUid/hostResolvePackage/
//     onConcordMessage: 0 occurrences), so Concord could
//     never start. Keep rule + packaged-dex CI gate +
//     SONAME/static-libc++ link contract.
//  2. CORE START: waitForPort conflated core-exited with
//     timeout; the split outcome carries exit code + last
//     sanitised xray.log line into coreProblem. The Dart
//     adoption poll was a flat 10 s, shorter than the
//     native worst case (3 s sweep + 15 s core wait +
//     15 s TUN handoff); it now waits for the terminal
//     state (running or a NEW coreProblem) under a 45 s
//     cap.
//  3. PROOF: one bridge fetch could consume the whole
//     12 s window; attempts now cap at ~4 s, at least two
//     fit, deadline-aware. The proof problem event names
//     the dialer kind (xray vs concord).
//
// Lantern/WARP paths are untouched by this build.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_platform.dart';

String _read(String rel) => File(rel).readAsStringSync();

const _kt = 'android/app/src/main/kotlin/com/ralysnd/ember';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('proof attempt budgeting (pure)', () {
    test('one attempt caps at ~4 s, never the whole window', () {
      expect(proofBridgeFetchTimeoutMs, 4000);
      expect(proofWindowMs, 12000);
      expect(proofAttemptBudgetMs(remainingMs: 12000), 4000);
      expect(proofAttemptBudgetMs(remainingMs: 4000), 4000);
    });

    test('the budget is deadline-aware', () {
      expect(proofAttemptBudgetMs(remainingMs: 2500), 2500);
      expect(proofAttemptBudgetMs(remainingMs: 1), 1);
      expect(proofAttemptBudgetMs(remainingMs: 0), 0);
      expect(proofAttemptBudgetMs(remainingMs: -500), 0);
    });

    test('at least two attempts fit the 12 s window', () {
      // Worst case: every attempt hangs for its full
      // budget, with the loop's 800 ms poll between them.
      var remaining = proofWindowMs;
      var attempts = 0;
      while (remaining > 0) {
        final budget = proofAttemptBudgetMs(remainingMs: remaining);
        if (budget <= 0) break;
        attempts++;
        remaining -= budget + 800;
      }
      expect(attempts, greaterThanOrEqualTo(2));
    });
  });

  group('core-start terminal state (pure)', () {
    test('running is terminal success', () {
      expect(
        coreStartTerminal(
          running: true,
          coreProblem: '',
          coreProblemSeq: 3,
          seqBefore: 3,
        ),
        isTrue,
      );
    });

    test('a NEW problem is terminal failure at once', () {
      expect(
        coreStartTerminal(
          running: false,
          coreProblem:
              'the V2Ray core exited (code 23) '
              'before opening its local port: bad config',
          coreProblemSeq: 4,
          seqBefore: 3,
        ),
        isTrue,
      );
    });

    test('a stale problem never ends a fresh start', () {
      expect(
        coreStartTerminal(
          running: false,
          coreProblem: 'an old failure',
          coreProblemSeq: 3,
          seqBefore: 3,
        ),
        isFalse,
      );
      expect(
        coreStartTerminal(
          running: false,
          coreProblem: '',
          coreProblemSeq: 9,
          seqBefore: 3,
        ),
        isFalse,
      );
    });

    test('the adoption cap covers the native worst case', () {
      // 3 s orphan-sweep port wait + 15 s core-port wait +
      // 15 s TUN handoff accept = 33 s native worst case.
      expect(coreStartAdoptionCapMs, greaterThan(33000));
    });
  });

  group('fresh proof runs at least two budgeted attempts', () {
    late XrayController controller;
    var fetchCalls = 0;
    final fetchTimeouts = <int>[];

    setUp(() {
      fetchCalls = 0;
      fetchTimeouts.clear();
      controller = XrayController();
      controller.state = const XrayState(
        running: true,
        name: 'p',
        sinceMs: 4242,
        upBytes: 0,
        downBytes: 0,
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            switch (call.method) {
              case 'xrayState':
                return {
                  'running': true,
                  'name': 'p',
                  'sinceMs': 4242,
                  'up': 0,
                  'down': 0,
                };
              case 'xrayTunnelCheck':
                return 42;
              case 'xrayRealPathFetch':
                fetchCalls++;
                final args = call.arguments as Map;
                fetchTimeouts.add((args['timeoutMs'] as num).toInt());
                // First attempt fails, second carries: the
                // old single-fetch verdict returned false.
                final ok = fetchCalls >= 2;
                return {
                  'ok': ok ? 1 : 0,
                  'ms': 210,
                  'bytes': ok ? 240 : 0,
                  'status': ok ? 200 : -1,
                  'error': ok ? '' : 'timeout',
                };
              default:
                return null;
            }
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), null);
    });

    test('a failed first attempt does not end the proof', () async {
      expect(
        await controller.awaitXrayCarries(() {}, freshProof: true),
        isTrue,
      );
      expect(fetchCalls, 2);
      // Every attempt was capped at ~4 s, none at 12 s.
      expect(fetchTimeouts, everyElement(lessThanOrEqualTo(4000)));
    });
  });

  group('native Throwable nets (source pins)', () {
    test('ConcordCore: Throwable nets + breadcrumbs', () {
      final src = _read('$_kt/ConcordCore.kt');
      // Breadcrumbs land BEFORE the native calls they name.
      expect(
        src,
        contains('CrashLog.breadcrumb(context, "concord:loadLibrary")'),
      );
      expect(
        src,
        contains('CrashLog.breadcrumb(context, "concord:nativeStart")'),
      );
      expect(
        src.indexOf('concord:loadLibrary'),
        lessThan(src.indexOf('System.loadLibrary("concord")')),
      );
      // (The external-fun declaration sits above both;
      // the call site is the `val rc = try` shape.)
      expect(
        src.indexOf('concord:nativeStart'),
        lessThan(src.indexOf('val rc = try')),
      );
      // No Exception-only catch remains on the start path.
      expect(src, isNot(contains('catch (e: Exception)')));
      expect(src, isNot(contains('catch (e: UnsatisfiedLinkError)')));
      expect(src, contains('catch (e: Throwable)'));
      // Stage + error are recorded for Dart's state poll.
      expect(src, contains('stage = "error"'));
      expect(src, contains('CrashLog.append(appCtx, "ConcordCore.start", e)'));
    });

    test('MainActivity: background funnels catch Throwable', () {
      final src = _read('$_kt/MainActivity.kt');
      for (final fn in ['inBackground', 'inBackgroundErr', 'inPingPool']) {
        final at = src.indexOf('private fun $fn(');
        expect(at, isNonNegative, reason: fn);
        final seg = src.substring(at, at + 1400);
        expect(seg, contains('catch (e: Throwable)'), reason: fn);
        expect(seg, isNot(contains('catch (e: Exception)')), reason: fn);
      }
      // The problem sequence rides xrayState.
      expect(src, contains('"coreProblemSeq"'));
    });

    test('XrayVpnService: watch loop net + split wait', () {
      final src = _read('$_kt/XrayVpnService.kt');
      expect(src, contains('watchProcessesLoop()'));
      expect(
        src,
        contains('catch (e: Throwable) {\n                watchFailed(e)'),
      );
      // The conflated Boolean wait is gone from this service.
      expect(src, isNot(contains('private fun waitForPort(')));
      expect(src, contains('enum class CorePortWait'));
      expect(src, contains('CorePortWait.CORE_EXITED'));
      expect(src, contains('CorePortWait.TIMED_OUT'));
      // Exit code + sanitised log line reach the reason.
      expect(src, contains('coreStartFailureReason('));
      expect(src, contains('exitCodeOf(spawned)'));
      expect(src, contains('lastSanitisedXrayLogLine()'));
      expect(src, contains('fun sanitiseCoreLogLine('));
      // The sequence advances on every new problem.
      expect(src, contains('coreProblemSeqCounter.incrementAndGet()'));
    });
  });

  group('R8 / JNI contract (source pins)', () {
    test('proguard keeps ConcordCore whole', () {
      final src = _read('android/app/proguard-rules.pro');
      expect(src, contains('-keep class com.ralysnd.ember.ConcordCore { *; }'));
    });

    test('CI gates the packaged dex and the link contract', () {
      final ci = _read('../.github/workflows/android.yml');
      expect(
        ci,
        contains('scripts/check-concord-dex.py pkg/RalysndEmber2.apk'),
      );
      expect(ci, contains('-Wl,-soname,libconcord.so'));
      expect(ci, contains('-Wl,-soname,libconcordjni.so'));
      expect(ci, contains('-static-libstdc++'));
      expect(ci, contains('libc++_shared.so'));
      final gate = _read('../scripts/check-concord-dex.py');
      for (final name in [
        'Lcom/ralysnd/ember/ConcordCore;',
        'hostProtect',
        'hostResolveUid',
        'hostResolvePackage',
        'onConcordMessage',
        'nativeStart',
        'nativeOpen',
        'nativeSend',
        'nativeClose',
      ]) {
        expect(gate, contains(name), reason: name);
      }
    });
  });

  group('Dart error nets (source pins)', () {
    test('select() nets the switch/connect future', () {
      final src = _read('lib/xray/xray_controller.dart');
      expect(src, isNot(contains('unawaited(_switchOrConnect(p));')));
      expect(src, contains('_guardSwitchOrConnect(p);'));
      final at = src.indexOf('void _guardSwitchOrConnect(');
      expect(at, isNonNegative);
      final seg = src.substring(at, at + 900);
      expect(seg, contains('.catchError('));
      expect(seg, contains("diagnostics.add('start'"));
    });

    test('connectFromTest catches beyond StateError', () {
      final src = _read('lib/ui/ember/profile_row.dart');
      final at = src.indexOf('Future<void> connectFromTest(');
      expect(at, isNonNegative);
      final seg = src.substring(at, at + 2200);
      expect(seg, contains('on StateError catch (e)'));
      expect(seg, contains('} catch (e) {'));
      expect(seg, contains("xray.diagnostics.add('start'"));
    });

    test('runAndroid journals uncaught errors instead of dying', () {
      final src = _read('lib/main.dart');
      expect(src, contains('runZonedGuarded'));
      expect(src, contains('PlatformDispatcher.instance.onError'));
      expect(src, contains('FlutterError.onError'));
      expect(src, contains('_journalAndroidError'));
    });

    test('adoption poll waits for the terminal state', () {
      final src = _read('lib/xray/xray_controller.dart');
      expect(src, contains('final coreProblemSeqBefore ='));
      expect(src, contains('coreStartTerminal('));
      expect(src, contains('coreStartAdoptionCapMs'));
      // The flat 10 s poll is gone from the Xray connect
      // path (the WARP/AWG polls keep their own shapes).
      final at = src.indexOf('final coreProblemSeqBefore =');
      final seg = src.substring(at, at + 4200);
      expect(seg, isNot(contains('for (var i = 0; i < 40; i++)')));
    });

    test('proof problem event names the dialer kind', () {
      final src = _read('lib/xray/xray_controller.dart');
      expect(src, contains("String get _proofDialerKind =>"));
      expect(
        src,
        contains("_sessionSidecarKind == 'concord' ? 'concord' : 'xray'"),
      );
      expect(src, contains('(dialer: \$_proofDialerKind)'));
    });
  });
}
