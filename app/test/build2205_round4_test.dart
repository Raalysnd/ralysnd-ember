/// Build 2205 round-4 — rescan2205r3 residuals
/// R3-1..R3-4. Behavioural where the surface allows
/// (WG liveness, Senpai channel timeouts, the UR
/// settings page); source locks for the native
/// cross-process marker lock. Device proof NOT claimed.
library;

import 'dart:async';
import 'dart:io';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/urnetwork_engine_pages.dart';
import 'package:firefox_vpn/ui/ember/wireguard_pages.dart';
import 'package:firefox_vpn/urnetwork/ur_engine_controller.dart';
import 'package:firefox_vpn/xray/exit_info.dart';
import 'package:firefox_vpn/xray/senpai.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();
const _kt = 'android/app/src/main/kotlin/com/ralysnd/ember';

void main() {
  group('R3-1 UR settings page proof word', () {
    test('settings segment gates Connected on trafficProven (pin)', () {
      final ur = read('lib/ui/ember/urnetwork_engine_pages.dart');
      final start = ur.indexOf('class UrEngineSettingsPage');
      final end = ur.indexOf('class UrLogsPage');
      expect(start, greaterThan(0));
      expect(end, greaterThan(start));
      final segment = ur.substring(start, end);
      expect(segment, contains('state.connected && ur.trafficProven'));
      expect(segment, contains('emberShellTunnelUpNotProven'));
      // The Connected string is reached only through
      // the proof-gated branch above it.
      expect(
        segment.indexOf('emberUrnetworkEnginePagesConnected'),
        greaterThan(segment.indexOf('state.connected && ur.trafficProven')),
      );
    });

    testWidgets('unproven reads tunnel-up, proven reads Connected', (
      tester,
    ) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            if (call.method == 'urState') {
              return <String, Object?>{
                'available': true,
                // running false keeps the poller disarmed
                // in the fake-async zone; the page's word
                // keys on connected + proof either way.
                'running': false,
                'connected': true,
                'stage': 'up',
                'exitCountry': 'Germany',
                'exitCode': 'DE',
              };
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding
            .instance
            .defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('app/android'),
              null,
            ),
      );
      final ur = UrEngineController();
      addTearDown(ur.dispose);
      await ur.refresh();
      expect(ur.state.connected, isTrue);
      expect(ur.trafficProven, isFalse);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: UrEngineSettingsPage(ur: ur),
        ),
      );
      await tester.pump();
      expect(
        find.textContaining('Tunnel up — traffic not proven'),
        findsOneWidget,
      );
      expect(find.textContaining('Connected'), findsNothing);

      ur.trafficProven = true;
      await ur.refresh();
      await tester.pump();
      expect(find.textContaining('Connected'), findsOneWidget);
      expect(
        find.textContaining('Tunnel up — traffic not proven'),
        findsNothing,
      );
    });
  });

  group('R3-2 Senpai channel futures bounded', () {
    late List<String> calls;
    late Set<String> hang;

    setUp(() {
      calls = [];
      hang = {};
      SenpaiPlatform.lastStartError = '';
      SenpaiPlatform.lastStopError = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            calls.add(call.method);
            if (hang.contains(call.method)) {
              return Completer<Object?>().future;
            }
            switch (call.method) {
              case 'senpaiStart':
                return true;
              case 'senpaiState':
                return <String, Object?>{
                  'available': true,
                  'running': false,
                  'stage': 'idle',
                  'error': '',
                  'rows': '',
                };
              default:
                return null;
            }
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), null);
      SenpaiPlatform.lastStartError = '';
      SenpaiPlatform.lastStopError = '';
    });

    testWidgets('hung start times out, issues stop, returns false', (
      tester,
    ) async {
      hang.add('senpaiStart');
      bool? result;
      unawaited(SenpaiPlatform.start('{}').then((v) => result = v));
      await tester.pump(const Duration(seconds: 46));
      await tester.pump();
      expect(result, isFalse);
      expect(calls, contains('senpaiStop'));
      expect(SenpaiPlatform.lastStartError, contains('TimeoutException'));
    });

    testWidgets('hung stop times out instead of hanging', (tester) async {
      hang.add('senpaiStop');
      var done = false;
      unawaited(SenpaiPlatform.stop().then((_) => done = true));
      await tester.pump(const Duration(seconds: 16));
      await tester.pump();
      expect(done, isTrue);
      expect(SenpaiPlatform.lastStopError, contains('TimeoutException'));
    });

    testWidgets('hung state read is an error state, not a hang', (
      tester,
    ) async {
      hang.add('senpaiState');
      SenpaiState? s;
      unawaited(SenpaiPlatform.state().then((v) => s = v));
      await tester.pump(const Duration(seconds: 11));
      await tester.pump();
      expect(s, isNotNull);
      expect(s!.stage, 'error');
      expect(s!.error, contains('TimeoutException'));
    });

    testWidgets('start error surfaces through state()', (tester) async {
      SenpaiPlatform.lastStartError = 'boom';
      final s = await SenpaiPlatform.state();
      expect(s.error, 'boom');
      final ok = await SenpaiPlatform.start('{}');
      expect(ok, isTrue);
      expect(SenpaiPlatform.lastStartError, '');
    });

    test('timeouts + refresh guard (pins)', () {
      final senpai = read('lib/xray/senpai.dart');
      expect(senpai, contains('.timeout(const Duration(seconds: 45))'));
      expect(senpai, contains('.timeout(const Duration(seconds: 15))'));
      expect(senpai, contains('.timeout(const Duration(seconds: 10))'));
      expect(senpai, contains('e is TimeoutException'));
      final page = read('lib/ui/ember/senpai_page.dart');
      expect(page, contains('_refreshing'));
      expect(page, contains('_refreshAgain'));
    });
  });

  group('R3-3 WireGuard counter-proof bar', () {
    XrayController controllerWith(XrayState state) {
      final c = XrayController();
      c.state = state;
      addTearDown(c.dispose);
      return c;
    }

    XrayState running({
      int sinceMs = 1000000,
      int up = 0,
      int down = 0,
    }) => XrayState(
      running: true,
      name: 'wg',
      sinceMs: sinceMs,
      upBytes: up,
      downBytes: down,
    );

    const settled = 1000000 + wgProofSettleMs;

    test('one byte / small traffic does not prove', () {
      expect(
        wgPeerLiveness(controllerWith(running(down: 1)), null, settled)
            .proven,
        isFalse,
      );
      final small = wgPeerLiveness(
        controllerWith(running(up: 1200, down: 1200)),
        null,
        settled,
      );
      expect(small.proven, isFalse);
      // Honest line: traffic moved, so not "no traffic".
      expect(small.line, contains('not proven'));
    });

    test('both directions at the bar, after settle, prove', () {
      final c = controllerWith(
        running(up: wgProofUpBytes, down: wgProofDownBytes),
      );
      expect(wgPeerLiveness(c, null, settled).proven, isTrue);
      // Before the settle window closes: not yet.
      expect(
        wgPeerLiveness(c, null, settled - 1).proven,
        isFalse,
      );
    });

    test('one direction alone never proves', () {
      expect(
        wgPeerLiveness(
          controllerWith(running(down: wgProofDownBytes * 4)),
          null,
          settled,
        ).proven,
        isFalse,
      );
      expect(
        wgPeerLiveness(
          controllerWith(running(up: wgProofUpBytes * 4)),
          null,
          settled,
        ).proven,
        isFalse,
      );
      // Just under either bar: no.
      expect(
        wgPeerLiveness(
          controllerWith(
            running(up: wgProofUpBytes, down: wgProofDownBytes - 1),
          ),
          null,
          settled,
        ).proven,
        isFalse,
      );
    });

    test('unknown session start cannot settle-prove', () {
      final c = controllerWith(
        running(
          sinceMs: 0,
          up: wgProofUpBytes,
          down: wgProofDownBytes,
        ),
      );
      expect(wgPeerLiveness(c, null, settled).proven, isFalse);
    });

    test('verified exit still proves at once', () {
      final c = controllerWith(running());
      c.exitInfo = const ExitInfo(
        ip: '1.2.3.4',
        countryCode: 'NL',
        countryEn: 'Netherlands',
      );
      expect(wgPeerLiveness(c, null, 1000000).proven, isTrue);
    });

    test('bar matches the Lantern/UR numbers (pin)', () {
      expect(wgProofDownBytes, 131072);
      expect(wgProofUpBytes, 8192);
      expect(wgProofSettleMs, 5000);
      final wg = read('lib/ui/ember/wireguard_pages.dart');
      expect(wg, isNot(contains('if (s.downBytes > 0) {')));
    });
  });

  group('R3-4 PowerTaintWatch cross-process lock (pins)', () {
    test('marker RMW under monitor + FileLock', () {
      final kt = read('$_kt/PowerTaintWatch.kt');
      expect(kt, contains('withMarkerLock'));
      expect(kt, contains('synchronized(markerMonitor)'));
      expect(kt, contains('raf.channel.lock()'));
      expect(kt, contains('"\$MARKER_FILE.lock"'));
      // The old in-process-only update is gone.
      expect(kt, isNot(contains('private fun update(')));
      expect(kt, contains('private fun updateLocked('));
      expect(kt, contains('private fun updateIfEnabled('));
    });

    test('enabled check + toggle transaction inside the lock', () {
      final kt = read('$_kt/PowerTaintWatch.kt');
      // recordConnected / register / unregister all go
      // through the check-inside-lock helper.
      expect('updateIfEnabled('.allMatches(kt).length, greaterThan(3));
      final setEnabled = kt.substring(kt.indexOf('fun setEnabled'));
      final lockAt = setEnabled.indexOf('withMarkerLock(context)');
      final flagAt = setEnabled.indexOf('flag.delete()');
      final markerAt = setEnabled.indexOf('MARKER_FILE).delete()');
      expect(lockAt, greaterThan(0));
      expect(flagAt, greaterThan(lockAt));
      expect(markerAt, greaterThan(lockAt));
      // Fail-open, never break the service.
      expect(kt, contains('fails OPEN'));
    });
  });
}
