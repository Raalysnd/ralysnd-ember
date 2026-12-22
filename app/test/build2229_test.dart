/// Build 2229 — Lantern connect regression fix.
///
/// Owner verdict 2026-12-22: Lantern does not connect at
/// all on 2228 (slow on 2227). Root cause: 2228's Dart
/// sustained-error cut stopped the connect after 12 s of
/// published error while unconnected. The published
/// error can be stale/transient — a failed server-list
/// fetch (ACTION_INFO) or live switch (ACTION_SWITCH)
/// sets serviceError while the session runs, and the
/// native ACTION_START reapply path never cleared it —
/// so a slow core redial under filtering was torn down
/// instead of landing inside the old 240 s budget.
///
/// Fix locked here: (1) no sustained-error stop in the
/// connect loop, full budget restored; (2) the immediate
/// throw is stage-gated — only native fail() (stage
/// 'error', running false) fails fast, a stale
/// info/switch error cannot; (3) native clears
/// serviceError at ACTION_START receipt (fresh + reapply
/// paths) and on reapply success.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';

String _src(String rel) => File(rel).readAsStringSync();

void main() {
  group('build 2229 Lantern connect regression fix', () {
    test('no sustained-error stop; full 240 s budget restored', () {
      expect(lanternConnectBudget, const Duration(seconds: 240));
      final src = _src('lib/lantern/lantern_controller.dart');
      expect(src, isNot(contains('lanternSustainedErrorGiveUp')));
      expect(src, isNot(contains('errorSince')));
      // The budget give-up is the loop's only timed exit.
      expect(
        src,
        contains(
          'DateTime.now().difference(started) >= lanternConnectBudget',
        ),
      );
    });

    test('immediate throw is stage-gated to a truly dead session', () {
      final src = _src('lib/lantern/lantern_controller.dart');
      expect(src, contains("_state.stage == 'error'"));
      // The ungated pre-2229 shape must not come back: a
      // stale error alone (stage idle/starting/up) never
      // throws out of the connect loop.
      expect(
        src,
        isNot(contains('if (_state.error != null && !_state.running) {')),
      );
    });

    test('native fail() is the stage-error path Dart gates on', () {
      final kt = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'LanternVpnService.kt',
      );
      final failAt = kt.indexOf('private fun fail()');
      expect(failAt, greaterThanOrEqualTo(0));
      final failBody = kt.substring(failAt, failAt + 400);
      expect(failBody, contains('LanternStateStore.running = false'));
      expect(failBody, contains('LanternStateStore.stage = "error"'));
      // Info/switch failures publish an error but never
      // set stage 'error' — exactly one assignment exists.
      expect('stage = "error"'.allMatches(kt).length, 1);
    });

    test('native clears serviceError at ACTION_START receipt', () {
      final kt = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'LanternVpnService.kt',
      );
      final startAt = kt.indexOf('ACTION_START -> {');
      expect(startAt, greaterThanOrEqualTo(0));
      final clearAt = kt.indexOf(
        'LanternStateStore.serviceError = null',
        startAt,
      );
      // Cleared before the fresh/reapply split, so both
      // paths inherit the clean state.
      final splitAt = kt.indexOf(
        'if (LanternStateStore.running) {',
        startAt,
      );
      expect(clearAt, greaterThan(startAt));
      expect(clearAt, lessThan(splitAt));
    });

    test('native clears serviceError on reapply success', () {
      final kt = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'LanternVpnService.kt',
      );
      final reapplyAt = kt.indexOf('"LanternVpnService.reapply"');
      expect(reapplyAt, greaterThanOrEqualTo(0));
      // The clear sits inside the reapply try, before its
      // catch appends the failure.
      final clearAt = kt.lastIndexOf(
        'LanternStateStore.serviceError = null',
        reapplyAt,
      );
      final tryAt = kt.lastIndexOf('try {', reapplyAt);
      expect(clearAt, greaterThan(tryAt));
      expect(clearAt, lessThan(reapplyAt));
    });

    test('stale error cannot abort the server-list wait', () {
      // Owner 2026-12-22: on Automatic the server list
      // does not load properly. refreshServers returned
      // on its first poll whenever any published error
      // existed — stale included.
      final src = _src('lib/lantern/lantern_controller.dart');
      final fnAt = src.indexOf('Future<void> refreshServers()');
      expect(fnAt, greaterThanOrEqualTo(0));
      final body = src.substring(fnAt, fnAt + 1400);
      expect(body, contains('final errorBefore = _state.error;'));
      expect(
        body,
        contains(
          'if (_state.error != null && _state.error != errorBefore) return;',
        ),
      );
      expect(body, contains("if (_state.stage == 'error') return;"));
      expect(body, isNot(contains('if (_state.error != null) return;')));
    });

    test('stale error cannot break live-switch confirmation', () {
      final src = _src('lib/lantern/lantern_controller.dart');
      expect(
        src,
        contains(
          'if (_state.error != null && _state.error != errorBefore) break;',
        ),
      );
      expect(src, isNot(contains('if (_state.error != null) break;')));
    });

    test('native clears serviceError when the list lands (info)', () {
      final kt = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'LanternVpnService.kt',
      );
      final infoAt = kt.indexOf('ACTION_INFO -> {');
      expect(infoAt, greaterThanOrEqualTo(0));
      final clearAt = kt.indexOf(
        'LanternStateStore.serviceError = null',
        infoAt,
      );
      final failAt = kt.indexOf('"LanternVpnService.info"', infoAt);
      // The clear is on the success path, before the
      // failure append.
      expect(clearAt, greaterThan(infoAt));
      expect(clearAt, lessThan(failAt));
    });

    test('Lantern core is the official v11.0.1 (owner order)', () {
      // Byte-exact from the official getlantern/lantern
      // v11.0.1 APK (digest == GitHub's published asset
      // digest); provenance in lantern-plugin-src/README.
      final lib = File(
        'android/app/src/main/jniLibs/arm64-v8a/liblantern_gojni.so',
      );
      expect(lib.lengthSync(), 91289000);
      final plugin = File(
        'android/app/src/main/assets/lantern-plugin.dex',
      );
      expect(plugin.lengthSync(), 234672);
      final bridge = _src(
        'android/lantern-plugin-src/com/ralysnd/ember/'
        'lanternplugin/LanternEngine.java',
      );
      expect(bridge, contains('opts.setAppVersion("11.0.1")'));
      // v11 PlatformInterface additions implemented in
      // the official unsupported/no-op shape — without
      // them the core hits AbstractMethodError.
      for (final m in [
        'cancelNotification',
        'checkPlatformShell',
        'startNeighborMonitor',
        'closeNeighborMonitor',
        'createBridge',
        'lookupSFTPServer',
        'lookupUser',
        'openShellSession',
        'readSystemSSHHostKey',
        'registerMyInterface',
        'tailscaleHostname',
        'usePlatformBridge',
        'usePlatformShell',
      ]) {
        expect(bridge, contains(m), reason: '$m must be implemented');
      }
      final readme = _src('android/lantern-plugin-src/README.md');
      expect(readme, contains('v11.0.1'));
      expect(
        readme,
        contains(
          '730d3a9de290da06945b1e88d44b77cfc6068c7c851386af0ae6a84e8f4beee7',
        ),
      );
    });

    test('live-switch sequence survives the state parse', () {
      // Found in the 2229 Lantern re-check: switchSeq was
      // published into lantern_state.json but
      // parsePublishedState never carried it through, so
      // Dart always read 0 and liveSwitch confirmation
      // (switchSeq > seqBefore) could never pass — every
      // live switch waited 20 s and reported unconfirmed.
      final kt = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'LanternVpnService.kt',
      );
      expect(kt, contains('.put("switchSeq", switchSeq)'));
      expect(kt, contains('"switchSeq" to json.optLong("switchSeq", 0L)'));
      expect(kt, contains('"switchSeq" to 0L'));
    });

    test('server-list refresh confirms by publish sequence', () {
      final kt = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'LanternVpnService.kt',
      );
      expect(kt, contains('LanternStateStore.serversSeq++'));
      expect(kt, contains('"serversSeq" to json.optLong("serversSeq", 0L)'));
      final dart = _src('lib/lantern/lantern_controller.dart');
      expect(dart, contains('_state.serversSeq != seqBefore'));
      final platform = _src('lib/lantern/lantern_platform.dart');
      expect(platform, contains("m['serversSeq']"));
    });

    test('core telemetry stays OFF (privacy law)', () {
      // v11.0.0 had an Android telemetry-consent bug,
      // fixed in v11.0.1; Ember never opts in either way.
      final bridge = _src(
        'android/lantern-plugin-src/com/ralysnd/ember/'
        'lanternplugin/LanternEngine.java',
      );
      expect(bridge, contains('opts.setTelemetryConsent(false)'));
      expect(bridge, isNot(contains('updateTelemetryConsent')));
      expect(bridge, isNot(contains('setTelemetryConsent(true)')));
    });

    test('version pin 2229', () {
      expect(_src('pubspec.yaml'), contains('version: 2.2.0+2229'));
    });
  });
}
