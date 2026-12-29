/// Scan A regression locks (queue-2256, version still
/// 2254): H1 seamless switch judged on session chain, H2
/// PROTECTED from SS exit proof only, M1 proven WARP entry
/// exempt from stopOtherEngine during chain conversion,
/// M2 explicit unverified on every SS-in-WARP path, M3
/// busy token at entry + options loaded, M4 scrubbed
/// startup screen + binding in zone, M5 honest disconnect
/// after entry reap, L1 no duplicate trace probe / owned
/// alive check, L2 connected (not selected) profile in
/// exit proof, L3 bounded crash.log tail reads.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/crash_guard.dart';
import 'package:firefox_vpn/log_tail.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  test('H1 seamless switch refuses session chain shapes', () {
    bool allowed({
      String underlay = '',
      String chainOverlay = '',
      bool aether = false,
    }) => XrayController.seamlessSwitchAllowed(
      running: true,
      warpSession: false,
      underlay: underlay,
      chainOverlay: chainOverlay,
      aetherWarpSession: aether,
    );
    expect(allowed(), isTrue);
    expect(allowed(underlay: 'none'), isTrue);
    expect(allowed(underlay: 'warp'), isFalse);
    expect(allowed(underlay: 'psiphon'), isFalse);
    expect(allowed(chainOverlay: 'warp'), isFalse);
    expect(allowed(aether: true), isFalse);
    // Call site reads the session, never live settings.
    final c = _src('lib/xray/xray_controller.dart');
    final at = c.indexOf('if (!seamlessSwitchAllowed(');
    final call = c.substring(at, at + 700);
    expect(call, contains('underlay: _sessionUnderlay'));
    expect(call, contains('chainOverlay: _sessionChainOverlay'));
    expect(call, contains('aetherWarpSession: _sessionAetherWarp'));
    expect(call, isNot(contains('settings.underlay')));
    // Rotation rebuilds likewise use session chain values.
    expect(c, isNot(contains("psiphonUnderlay: settings.underlay")));
    expect(c, isNot(contains("warpUnderlay: settings.underlay")));
    expect(
      c,
      isNot(contains("settings.chainOverlay == 'warp' && _sessionSidecarPort")),
    );
  });

  test('H2/M2 proven only by SS exit; unverified stamped', () {
    final shell = _src('lib/ui/ember/ember_shell.dart');
    final at = shell.indexOf('bool _trafficProven(int m)');
    final body = shell.substring(at, at + 1600);
    expect(body, contains('return _xray.ssChainProven;'));
    final c = _src('lib/xray/xray_controller.dart');
    expect(c, contains('bool get ssChainProven'));
    expect(c, contains('ssChainExitWarning = ssChainUnverifiedWarning;'));
    // Empty-country answer is not proof in either gate.
    // Build 2257 (A-M4/A-L4): both gates share the pure
    // ssChainExitVerdict table — no country (trimmed code
    // not two letters) is unproven there, and the live
    // fetch stamps the unverified warning from that
    // verdict instead of the old inline length check.
    expect(
      c,
      contains('if (cc.length != 2) return SsChainExitVerdict.unproven;'),
    );
    expect(c, contains('verdict == SsChainExitVerdict.unproven'));
  });

  test('M1 cfwarp exempt while chain converting', () {
    final shell = _src('lib/ui/ember/ember_shell.dart');
    expect(shell, contains('final chainConverting ='));
    expect(shell, contains('if (!chainConverting &&'));
  });

  test('M3 busy token at entry, options loaded first', () {
    final a = _src('lib/aether/aether_controller.dart');
    final at = a.indexOf('Future<void> startChainProxyOnly()');
    final body = a.substring(at, at + 1400);
    expect(
      body.indexOf('_busyToken = busyToken;'),
      lessThan(body.indexOf('await refresh();')),
    );
    expect(body, contains('if (!_optionsLoaded) await load();'));
    // L1: no duplicate trace probe as chain entry.
    expect(a, contains('if (chainProxyOnly) return;'));
  });

  test('M4 startup screen scrubbed, binding inside zone', () {
    final text = startupFailureText(
      'StateError: token=supersecretvalue host example.com',
    );
    expect(text, isNot(contains('supersecretvalue')));
    expect(text, contains('Ember failed to start.'));
    final m = _src('lib/main.dart');
    expect(m, contains('startupFailureText(e)'));
    expect(m, isNot(contains("'Ember failed to start.\\n\\n\$e")));
    final mainAt = m.indexOf('Future<void> main(');
    final mainBody = m.substring(mainAt, mainAt + 600);
    expect(
      mainBody.indexOf('runAndroid()'),
      lessThan(mainBody.indexOf('ensureInitialized')),
    );
  });

  test('M5 honest disconnect, adoption not attempted', () {
    final c = _src('lib/xray/xray_controller.dart');
    expect(c, contains('did not survive the app restart'));
    expect(c, contains('cannot '));
    final kt = _src(
      'android/app/src/main/kotlin/com/ralysnd/ember/AetherCore.kt',
    );
    expect(kt, contains('adoption is NOT safe'));
    final shell = _src('lib/ui/ember/ember_shell.dart');
    expect(shell, contains('_warp.chainProxyOnly && _warp.state.running'));
  });

  test('L2 exit proof reads connected profile', () {
    final c = _src('lib/xray/xray_controller.dart');
    final at = c.indexOf('void _fetchExitInfo()');
    final body = c.substring(at, at + 6000);
    expect(body, contains('_profileById(_connectedProfileId)?.protocol'));
    expect(body, isNot(contains('selected?.protocol')));
  });

  test('L3 bounded tail read returns only the tail', () async {
    final dir = await Directory.systemTemp.createTemp('logtail');
    addTearDown(() => dir.delete(recursive: true));
    final f = File('${dir.path}/crash.log');
    await f.writeAsString('${'x' * 100000}\nLAST-LINE\n');
    final tail = await readLogTail(f, maxBytes: 1024);
    expect(tail, isNotNull);
    expect(tail!.length, lessThanOrEqualTo(1024));
    expect(tail, contains('LAST-LINE'));
    expect(await readLogTail(File('${dir.path}/nope.log')), isNull);
    final lines = await readLogTailLines(f, maxLines: 5, maxBytes: 2048);
    expect(lines!.last, isEmpty); // trailing newline
    expect(lines, contains('LAST-LINE'));
    // No full crash.log reads remain in the viewers.
    for (final p in [
      'lib/xray/xray_controller.dart',
      'lib/lantern/lantern_controller.dart',
      'lib/urnetwork/ur_engine_controller.dart',
      'lib/psiphon/psiphon_controller.dart',
    ]) {
      expect(_src(p), contains('readLogTail'), reason: p);
    }
    expect(
      _src('lib/lantern/lantern_controller.dart'),
      isNot(contains('crash.readAsBytes')),
    );
    expect(
      _src('lib/urnetwork/ur_engine_controller.dart'),
      isNot(contains('crash.readAsString')),
    );
  });
}
