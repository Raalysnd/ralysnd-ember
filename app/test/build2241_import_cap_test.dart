import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
void main() {
  test('2241: profile file import cap is 4 MB, not 256 KB', () {
    final kt = File('android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt').readAsStringSync();
    expect(kt, contains('buffer.size() > 4 * 1024 * 1024'));
    expect(kt, isNot(contains('buffer.size() > 256 * 1024')));
    final arb = File('lib/l10n/app_en.arb').readAsStringSync();
    expect(arb, contains('That file is too large to import (4 MB max)'));
  });
  test('2241 gaps: repo name, link caps, sub strip, home wrap', () {
    expect(File('lib/app_info.dart').readAsStringSync(),
        contains("githubRepo = 'Raalysnd/ralysnd-ember'"));
    expect(File('lib/ui/ember/ember_updater.dart').readAsStringSync(),
        contains('repos/Raalysnd/ralysnd-ember/releases/latest'));
    expect(File('lib/openvpn/ovpn_link.dart').readAsStringSync(),
        contains('ovpnLinkFetchCapBytes = 4 * 1024 * 1024'));
    expect(File('lib/qeli/qeli_link.dart').readAsStringSync(),
        contains('ini.length > 4 * 1024 * 1024'));
    final servers = File('lib/ui/ember/ember_servers.dart').readAsStringSync();
    expect(servers, contains('scrollDirection: Axis.horizontal'));
    expect(servers, contains('_selectedGroupPingRow'));
  });
}
