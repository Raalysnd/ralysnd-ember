/// Build 2230 — Lantern core revert (owner verdict
/// 2026-12-22 06:21 on 2229: VPN key icon appears, the
/// connect button never shows connected, nothing opens).
///
/// Diagnosis (delta study vs the official v11.0.1
/// client): state publication and the button are sound —
/// `connected` comes only from Mobile.isVPNConnected()
/// and the v11 core never reported it despite building
/// the TUN. The 13 new PlatformInterface methods match
/// the official shape, but three platform deltas sit on
/// the core's DNS/dial path: localDNSTransport (official
/// raw()=true + DnsResolver.rawQuery exchange; ours
/// raw()=false + exchange errorCode(2)), openTun DNS
/// (official installs the core's getDNSServerAddress
/// when getDNSMode() != "disabled"; ours installs the
/// user's DNS), and MTU/protect (official core MTU and
/// ignored protect result; ours user MTU and a throw).
/// With several unproven deltas and no device to test
/// on, 2230 takes the conservative fallback: core back
/// to the v10.0.5-beta.1 proven on the owner's phone,
/// every 2229 Dart/native fix kept. WARP/V2Ray untouched.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src(String rel) => File(rel).readAsStringSync();

void main() {
  group('build 2230 Lantern core revert', () {
    test('core binaries are the proven v10.0.5-beta.1 set', () {
      final lib = File(
        'android/app/src/main/jniLibs/arm64-v8a/liblantern_gojni.so',
      );
      expect(lib.lengthSync(), 75821184);
      final plugin = File(
        'android/app/src/main/assets/lantern-plugin.dex',
      );
      expect(plugin.lengthSync(), 152428);
      final bridgeDex = File(
        'android/app/src/main/assets/lantern-bridge.dex',
      );
      expect(bridgeDex.lengthSync(), 22808);
    });

    test('bridge speaks the v10 contract, appVersion exact', () {
      final bridge = _src(
        'android/lantern-plugin-src/com/ralysnd/ember/'
        'lanternplugin/LanternEngine.java',
      );
      expect(bridge, contains('opts.setAppVersion("10.0.5-beta.1")'));
      expect(bridge, contains('Mobile.startVPN()'));
      expect(bridge, contains('Mobile.isVPNConnected()'));
      // The v11-only PlatformInterface additions are gone
      // with the v11 core; the v10 interface has
      // systemCertificates instead.
      expect(bridge, contains('systemCertificates'));
      expect(bridge, isNot(contains('checkPlatformShell')));
    });

    test('2229 Dart/native fixes stay', () {
      final dart = _src('lib/lantern/lantern_controller.dart');
      expect(dart, isNot(contains('lanternSustainedErrorGiveUp')));
      final kt = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/'
        'LanternVpnService.kt',
      );
      expect(kt, contains('"switchSeq" to json.optLong("switchSeq", 0L)'));
      expect(kt, contains('LanternStateStore.serversSeq++'));
    });

    test('version is 2232', () {
      expect(_src('pubspec.yaml'), contains('version: 2.2.0+2242'));
      expect(_src('lib/app_info.dart'), contains("defaultValue: '2241'"));
    });
  });
}
