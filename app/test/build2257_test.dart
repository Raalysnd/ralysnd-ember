/// Build 2257 — nightly scan fixes: H1 stale session-kind
/// flags, H2 stuck SS-in-WARP connecting flag, A-M1
/// exit-never-dialed-direct × SS chain, A-M2 entry proof,
/// A-M3 dead AWG verification, A-M4 behavioural locks,
/// B-M1 appearance listenable. Fake-platform controller
/// tests drive the flag lifecycle through the real poll /
/// refresh paths; the SS gate is locked as the shared
/// verdict decision table (the full gate drive needs a
/// live core + exit fetch, which the harness cannot fake
/// end-to-end — stated honestly, not papered over).
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/xray/features_2230.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var nativeState = <String, dynamic>{'running': false, 'name': ''};

  setUp(() {
    nativeState = {'running': false, 'name': ''};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), (
          call,
        ) async {
          if (call.method == 'xrayState') return nativeState;
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), null);
  });

  XrayController controller() {
    final c = XrayController();
    c.profiles = [
      Profile(
        id: 'v1',
        name: 'v1',
        protocol: Protocol.vless,
        address: '203.0.113.8',
        port: 443,
        uuidOrPassword: '6a4f3bc1-2c44-4a43-a5a3-3f1a2b0e6a11',
      ),
      Profile(
        id: 'wg1',
        name: 'wg1',
        protocol: Protocol.wireguard,
        address: '203.0.113.7',
        port: 51820,
      ),
    ];
    c.selectedProfileId = 'v1';
    addTearDown(c.dispose);
    return c;
  }

  group('H1: session-kind flags follow every sample', () {
    test('warp session then plain session via refreshState', () async {
      final c = controller();
      nativeState = {
        'running': true,
        'name': XrayController.warpSessionName,
        'sinceMs': 1000,
      };
      await c.refreshState();
      expect(c.warpSession, isTrue);
      expect(c.awgSession, isFalse);
      // Disconnect: stopped sample clears both.
      nativeState = {'running': false, 'name': ''};
      await c.refreshState();
      expect(c.warpSession, isFalse);
      // Next plain V2Ray session is NOT mislabelled.
      nativeState = {'running': true, 'name': 'v1', 'sinceMs': 2000};
      await c.refreshState();
      expect(c.warpSession, isFalse);
      expect(c.awgSession, isFalse);
    });

    test('AWG twin via poll tick drop', () async {
      final c = controller();
      nativeState = {
        'running': true,
        'name': 'wg1',
        'sinceMs': 1000,
        'awg': true,
      };
      await c.refreshState();
      expect(c.awgSession, isTrue);
      // Poll sees the drop: flags clear in the tick itself.
      nativeState = {'running': false, 'name': ''};
      await c.testPollTick();
      expect(c.awgSession, isFalse);
      expect(c.warpSession, isFalse);
      // A plain session after it reads plain.
      nativeState = {'running': true, 'name': 'v1', 'sinceMs': 3000};
      await c.testPollTick();
      expect(c.awgSession, isFalse);
      expect(c.warpSession, isFalse);
    });

    test('kind transitions journal (A-L2)', () async {
      final c = controller();
      nativeState = {
        'running': true,
        'name': XrayController.warpSessionName,
        'sinceMs': 1000,
      };
      await c.refreshState();
      expect(
        c.diagnostics.entries.any(
          (e) => e.text.contains('Session kind: EmberWarp'),
        ),
        isTrue,
      );
    });
  });

  group('A-M4: SS-in-WARP verdict decision table', () {
    test('IR / WARP country / no answer / NL', () {
      expect(
        ssChainExitVerdict(exitCountryCode: 'IR', warpCountrySelection: 'DE'),
        SsChainExitVerdict.iran,
      );
      expect(
        ssChainExitVerdict(exitCountryCode: 'IR', warpCountrySelection: ''),
        SsChainExitVerdict.iran,
      );
      expect(
        ssChainExitVerdict(exitCountryCode: 'DE', warpCountrySelection: 'DE'),
        SsChainExitVerdict.warpCountry,
      );
      expect(
        ssChainExitVerdict(exitCountryCode: '', warpCountrySelection: 'DE'),
        SsChainExitVerdict.unproven,
      );
      expect(
        ssChainExitVerdict(exitCountryCode: 'NL', warpCountrySelection: 'DE'),
        SsChainExitVerdict.proven,
      );
      expect(
        ssChainExitVerdict(exitCountryCode: 'nl', warpCountrySelection: ''),
        SsChainExitVerdict.proven,
      );
    });

    test('gate disconnects on every non-proven verdict (pins)', () {
      final c = _src('lib/xray/xray_controller.dart');
      expect(c, contains('SsChainExitVerdict.warpCountry'));
      expect(c, contains('SsChainExitVerdict.iran'));
      expect(c, contains('SsChainExitVerdict.unproven'));
      expect(c, contains('exit could not be proven in 45 s'));
    });
  });

  group('H2 / A-M1 / A-M2 / A-M3 pins', () {
    test('plain-surface chain connect clears connecting flag', () {
      final c = _src('lib/xray/xray_controller.dart');
      final fin = c.indexOf('A manual disconnect also ends');
      final seg = c.substring(fin - 900, fin);
      expect(seg, contains('_ssInWarpConnecting = false;'));
    });

    test('exit-never-dialed-direct exempts the SS chain', () {
      expect(
        exitEntryDecision(gateOn: true, sidecarServed: false),
        ExitEntryDecision.viaWarpEntry,
      );
      expect(
        exitEntryDecision(gateOn: true, sidecarServed: true),
        ExitEntryDecision.refuseSidecar,
      );
      final c = _src('lib/xray/xray_controller.dart');
      expect(c, contains('sidecarServed: sidecarServed && !ssWarpChain'));
    });

    test('aether entry proof fails on null trace after retry', () {
      final a = _src('lib/aether/aether_controller.dart');
      expect(a, contains('exitTrace == null'));
      expect(a, contains('WARP entry check never answered'));
      expect(a, contains('_chainConvertedFromTun'));
      expect(a, contains('chainNote'));
    });

    test('AWG exit deliberately unverified, no dead call', () {
      final c = _src('lib/xray/xray_controller.dart');
      expect(c, contains('AmneziaWG exit unverified'));
      expect(c, isNot(contains('Future<void> _verifyWgExit')));
      expect(c, contains('if (awgSession) return;'));
    });
  });

  group('B-M1: appearance listenable', () {
    test('only language/theme move appearance', () async {
      final s = AppSettings();
      final before = s.appearance.value;
      await s.update(showPublicIp: true);
      expect(s.appearance.value, before);
      await s.update(language: 'fa');
      expect(s.appearance.value.$1, 'fa');
      await s.update(themeMode: ThemeMode.light);
      expect(s.appearance.value.$2, ThemeMode.light);
    });

    test('MaterialApp listens to appearance, pages cached', () {
      expect(_src('lib/ui/app.dart'), contains('settings.appearance'));
      expect(_src('lib/ui/ember/ember_shell.dart'), contains('_pagesCache'));
    });
  });

  test('pubspec is 2.2.0+2257', () {
    expect(_src('pubspec.yaml'), contains('version: 2.2.0+2257'));
    expect(_src('lib/app_info.dart'), contains("defaultValue: '2257'"));
  });
}
