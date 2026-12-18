// Build 2194 (owner order 2026-12-15): the Proton engine is
// removed completely — no engine code, no UI page/chip, no
// mode 9; its managed profiles, SecretStore entries and
// options file are purged on launch. TrustTunnel stays.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/ui/ember/ember_shell.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _dart(String rel) => File('lib/$rel').readAsStringSync();

void main() {
  group('2194 Proton removal', () {
    test('engine code and page are gone', () {
      expect(Directory('lib/proton').existsSync(), isFalse);
      expect(File('lib/ui/ember/proton_pages.dart').existsSync(), isFalse);
      final shell = _dart('ui/ember/ember_shell.dart');
      expect(shell.contains('ProtonController'), isFalse);
      expect(shell.contains("'Proton'"), isFalse);
      expect(
        shell.contains('_homeEngineOrder = [1, 0, 3, 5, 6, 2, 4, 7, 8, 9]'),
        isTrue,
      );
    });

    test('stored mode clamp admits 0..9 (2209: Qeli reuses 9)', () {
      // The decode clamp is the gate (private _decode); pin
      // its shape plus the shell's own clamp.
      expect(
        _dart('app_settings.dart')
            .contains('emberMode = v >= 0 && v <= 9 ? v : 0;'),
        isTrue,
      );
      expect(
        _dart('ui/ember/ember_shell.dart')
            .contains('return m >= 0 && m <= 9 ? m : 0;'),
        isTrue,
      );
      expect(AppSettings().emberMode, 0);
    });

    test('purge removes managed profiles, keeps user profiles', () async {
      final x = XrayController();
      x.profiles.addAll([
        Profile(
          id: 'proton-abc',
          protocol: Protocol.wireguard,
          name: 'Proton NL',
          address: '203.0.113.1',
          port: 51820,
          subscriptionId: 'proton',
        ),
        Profile(
          id: 'user-1',
          protocol: Protocol.vless,
          name: 'Mine',
          address: '203.0.113.2',
          port: 443,
        ),
      ]);
      await x.purgeRemovedProton2194();
      expect(x.profiles.map((p) => p.id), ['user-1']);
      // Idempotent: a second run is a no-op.
      await x.purgeRemovedProton2194();
      expect(x.profiles.map((p) => p.id), ['user-1']);
    });

    test('claim adoption shape kept without mode 9', () {
      expect(claimAdoptMode(family: {1, 5}, mode: 1, running: 5), isNull);
      expect(claimAdoptMode(family: {1, 5}, mode: 0, running: 5), 5);
      expect(claimAdoptMode(family: {1, 5}, mode: 0, running: null), isNull);
    });

    test('TrustTunnel stays', () {
      expect(File('lib/xray/trusttunnel_link.dart').existsSync(), isTrue);
      expect(File('lib/xray/trusttunnel_config.dart').existsSync(), isTrue);
    });
  });
}
