// Build 2204 (owner report 2203): Concord config.apply
// died at config-apply. Root cause in Concord source
// (pinned 62ba5f98, platform home/mod.rs read_caller):
// a non-elevated caller's profile path is opened AS
// GIVEN, so the home-relative "ember.yaml" resolved
// against the process cwd and never existed there.
// Locks: absolute profile path, sanitized core error in
// the problem reason, step/code surviving stop errors.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/concord_config.dart';

String _read(String rel) => File(rel).readAsStringSync();

void main() {
  test('Kotlin sends the absolute profile path', () {
    final k = _read(
      'android/app/src/main/kotlin/com/ralysnd/ember/ConcordCore.kt',
    );
    expect(k, contains('.put("path", configPath)'));
    expect(k, isNot(contains('.put("path", rel)')));
    // Still confined to the core home.
    expect(k, contains('config is outside the Concord home'));
  });

  test('problem reason carries the sanitized core error', () {
    final c = _read('lib/xray/xray_controller.dart');
    expect(c, contains('sanitizeSidecarError(st.error)'));
    final p = _read('lib/xray/sidecar_platform.dart');
    expect(p, contains('step: s.step'));
    expect(p, contains('code: s.code'));
  });

  group('sanitizeSidecarError', () {
    test('keeps the failure class', () {
      expect(
        sanitizeSidecarError(
          'Concord engine config.apply failed: '
          'dns.nameserver: invalid DNS server',
        ),
        'Concord engine config.apply failed: '
        'dns.nameserver: invalid DNS server',
      );
    });

    test('strips paths, urls, ips, quoted values, tokens', () {
      final out = sanitizeSidecarError(
        'open /data/user/0/com.ralysnd.ember/files/concord/'
        'ember.yaml failed for "secret-host.example" via '
        'https://example.test/x at 203.0.113.7:443 '
        '2001:db8::1 token abcdefghijklmnopqrstuvwxyz0123456789',
      );
      expect(out, isNot(contains('/data')));
      expect(out, isNot(contains('secret-host')));
      expect(out, isNot(contains('example.test')));
      expect(out, isNot(contains('203.0.113.7')));
      expect(out, isNot(contains('2001:db8')));
      expect(out, isNot(contains('abcdefghijklmnopqrstuvwxyz')));
    });

    test('caps length, empty stays empty', () {
      expect(sanitizeSidecarError(''), '');
      expect(sanitizeSidecarError('x ' * 200).length, lessThanOrEqualTo(120));
    });
  });
}
