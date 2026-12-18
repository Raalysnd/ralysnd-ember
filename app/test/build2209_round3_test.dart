/// Build 2209 round 3 — rescan r2 lows locked:
/// commented Qeli credentials scrubbed, quoted
/// edge-space password round-trips, build.yml analyze
/// uses --no-fatal-infos.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/qeli/qeli_link.dart';

void main() {
  test('commented credentials do not survive scrub', () {
    const ini = '[qeli]\nserver = h:443\n# pass = hunter2\n'
        '; obfs_key = abc\nuser = u\npass = real\n';
    final scrubbed = scrubQeliIni(ini);
    expect(scrubbed, isNot(contains('hunter2')));
    expect(scrubbed, isNot(contains('abc')));
    expect(scrubbed, isNot(contains('real')));
    expect(scrubQeliIni(scrubbed), scrubbed);
  });

  test('edge-space password round-trips extract/apply', () {
    const ini = '[qeli]\nserver = h:443\nuser = u\npass = " pad "\n';
    final secrets = extractQeliSecrets(ini);
    expect(secrets['pass'], ' pad ');
    final applied = applyQeliSecrets(scrubQeliIni(ini), secrets);
    expect(extractQeliSecrets(applied)['pass'], ' pad ');
  });

  test('build.yml analyze is not fatal on infos', () {
    final yml = File('../.github/workflows/build.yml').readAsStringSync();
    expect(yml, contains('flutter analyze --no-fatal-infos'));
  });
}
