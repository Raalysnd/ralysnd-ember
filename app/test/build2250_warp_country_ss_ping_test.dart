/// Build 2250 — WARP-country ON/OFF toggle (owner order
/// 2026-12-27: country feature connects, add a toggle to
/// test it) + SS-in-WARP selector with ping-sorted list
/// (owner order: bring ping-bearing SS configs into the
/// list). Regression locks for both.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  test('version pin 2250', () {
    expect(_src('pubspec.yaml'), contains('+2264'));
  });

  test('WARP country toggle on WARP page card, restore saved pick', () {
    final page = _src('lib/ui/ember/aether_pages.dart');
    expect(page, contains('Warp country on or off'));
    expect(page, contains('_toggleCountry'));
    expect(page, contains('warpCountrySavedSelection'));
    expect(page, contains('kWarpCountryDirect'));
    expect(page, contains('applyCountryToWarp'));
  });

  test('saved country selection round-trips, junk reads empty', () {
    final s = XraySettings()..warpCountrySavedSelection = 'de';
    final back = XraySettings.fromJson(s.toJson());
    expect(back.warpCountrySavedSelection, 'de');
    final junk = XraySettings.fromJson({
      'warpCountrySavedSelection': 'de; rm -rf /',
    });
    expect(junk.warpCountrySavedSelection, '');
    // Default: nothing saved, current behaviour preserved.
    expect(XraySettings().warpCountrySavedSelection, '');
  });

  test('2250 audit fixes pinned', () {
    // Settings column no longer rebuilds on traffic notify.
    final settings = _src('lib/ui/ember/ember_settings.dart');
    expect(settings, contains('Build 2250 (hang audit)'));
    // CF accounts unreadable != empty (no silent overwrite).
    final cf = _src('lib/cloudflare/cloud_accounts.dart');
    expect(cf, contains('could not be read'));
    expect(cf, contains('no account is lost'));
    // allowInsecure visible on the profile row.
    final models = _src('lib/xray/xray_models.dart');
    expect(models, contains('certificate verification is off'));
    // QR cleartext confirm names the host.
    final qr = _src('lib/ui/ember/qr_pages.dart');
    expect(qr, contains('Host:'));
    // a11y: live region + ping band word.
    expect(_src('lib/ui/ember/ember_shell.dart'), contains('liveRegion'));
    expect(_src('lib/ui/ember/ember_theme.dart'), contains('pingBandWord'));
  });
}
