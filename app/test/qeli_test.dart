/// Build 2209 (owner pick): the Qeli engine — link/INI
/// contract faithful to litvinovtd/qeli, default OFF,
/// gate refusal, and the wiring regression locks (battery
/// label, licenses credit, CI pin, manifest service).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/qeli/qeli_controller.dart';
import 'package:firefox_vpn/qeli/qeli_link.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

const _key =
    '0123456789abcdef0123456789abcdef'
    '0123456789abcdef0123456789abcdef';

void main() {
  group('qeli:// link expansion', () {
    test('full link expands to INI with label', () {
      final r = qeliLinkToIni(
        'qeli://alice:secret@vpn.example.com:8443'
        '?proto=tcp&mode=reality-tls&key=$_key&sni=cdn.example.com'
        '#My%20Server',
      );
      expect(r.label, 'My Server');
      final p = qeliIniPairs(r.ini);
      expect(p['server'], 'vpn.example.com:8443');
      expect(p['user'], 'alice');
      expect(p['pass'], 'secret');
      expect(p['mode'], 'reality-tls');
      expect(p['key'], _key);
      expect(p['sni'], 'cdn.example.com');
      expect(qeliIniError(r.ini), isNull);
    });

    test('udp-quic alias expands to udp + fake-tls + quic', () {
      final r = qeliLinkToIni(
        'qeli://u:p@h.example.com?mode=udp-quic&bind_static=0',
      );
      final p = qeliIniPairs(r.ini);
      expect(p['proto'], 'udp');
      expect(p['mode'], 'fake-tls');
      expect(p['quic'], 'true');
      expect(p['server'], 'h.example.com:443');
    });

    test('udp-obfs alias expands to udp + obfs', () {
      final r = qeliLinkToIni(
        'qeli://u:p@h.example.com?mode=udp-obfs&obfs=k&bind_static=0',
      );
      final p = qeliIniPairs(r.ini);
      expect(p['proto'], 'udp');
      expect(p['mode'], 'obfs');
      expect(p['obfs_key'], 'k');
    });

    test('duplicate known param is rejected, unknown ignored', () {
      expect(
        () => qeliLinkToIni('qeli://u:p@h?mode=obfs&mode=plain'),
        throwsFormatException,
      );
      final r = qeliLinkToIni('qeli://u:p@h?future=1&bind_static=0');
      expect(r.ini, isNot(contains('future')));
    });

    test('plus stays a plus; percent-decoding applies', () {
      final r = qeliLinkToIni('qeli://u%40x:p+ss@h.example.com?bind_static=0');
      final p = qeliIniPairs(r.ini);
      expect(p['user'], 'u@x');
      expect(p['pass'], 'p+ss');
    });

    test('control characters are rejected', () {
      expect(
        () => qeliLinkToIni('qeli://u:p@h?sni=a%0Ab'),
        throwsFormatException,
      );
    });

    test('roaming unknown rejected, auto omitted', () {
      expect(
        () => qeliLinkToIni('qeli://u:p@h?roaming=maybe'),
        throwsFormatException,
      );
      final r = qeliLinkToIni('qeli://u:p@h?roaming=auto&bind_static=0');
      expect(r.ini, isNot(contains('roaming')));
    });

    test('AWG defaults and caps', () {
      final r = qeliLinkToIni(
        'qeli://u:p@h?awg=1&jc=999&jmin=900&jmax=100&bind_static=0',
      );
      final p = qeliIniPairs(r.ini);
      expect(p['jc'], '128');
      expect(p['jmin'], '100'); // jmin > jmax -> jmin = jmax
      expect(p['jmax'], '100');
      final d = qeliLinkToIni('qeli://u:p@h?awg=1&bind_static=0');
      final dp = qeliIniPairs(d.ini);
      expect(dp['jmin'], '40');
      expect(dp['jmax'], '300');
    });

    test('IPv6 host is bracketed in the INI', () {
      final r = qeliLinkToIni('qeli://u:p@[2001:db8::1]:443?bind_static=0');
      expect(qeliIniPairs(r.ini)['server'], '[2001:db8::1]:443');
      expect(qeliIniError(r.ini), isNull);
    });
  });

  group('INI validation', () {
    test('bind_static without key refuses plainly', () {
      const ini = '[qeli]\nserver = h:443\nuser = u\npass = p\n';
      expect(qeliIniError(ini), contains('bind_static'));
    });

    test('duplicate scalar key rejected; repeatables allowed', () {
      const dup =
          '[qeli]\nserver = h:443\nserver = h:444\n'
          'user = u\npass = p\nbind_static = false\n';
      expect(qeliIniError(dup), contains('repeats'));
      const ok =
          '[qeli]\nserver = h:443\nuser = u\npass = p\n'
          'bind_static = false\nexclude = 10.0.0.0/8\n'
          'exclude = 192.168.0.0/16\n';
      expect(qeliIniError(ok), isNull);
    });

    test('bare IPv6 + port rejected', () {
      const ini =
          '[qeli]\nserver = 2001:db8::1:443\nuser = u\n'
          'pass = p\nbind_static = false\n';
      expect(qeliIniError(ini), contains('host:port'));
    });

    test('bad key shape rejected', () {
      const ini = '[qeli]\nserver = h:443\nuser = u\npass = p\nkey = xyz\n';
      expect(qeliIniError(ini), contains('64 hex'));
    });

    test('manual build writes explicit TOFU and round-trips', () {
      final ini = buildQeliIni(
        host: 'vpn.example.com',
        port: 8443,
        user: 'alice',
        pass: 'secret',
        proto: 'udp',
        mode: 'obfs',
        obfsKey: 'k',
      );
      expect(ini, contains('bind_static = false'));
      expect(qeliIniError(ini), isNull);
      final profile = QeliProfile(id: 'x', name: 'Mine', ini: ini);
      final link = qeliProfileToLink(profile);
      expect(link, startsWith('qeli://alice:secret@vpn.example.com:8443'));
      final back = qeliLinkToIni(link);
      expect(qeliIniPairs(back.ini)['obfs_key'], 'k');
      expect(back.label, 'Mine');
    });

    test('share link refuses password_file profiles', () {
      const ini =
          '[qeli]\nserver = h:443\nuser = u\n'
          'password_file = /tmp/pw\nbind_static = false\n';
      expect(
        () =>
            qeliProfileToLink(const QeliProfile(id: 'x', name: 'n', ini: ini)),
        throwsFormatException,
      );
    });

    test('profile JSON round-trip', () {
      const p = QeliProfile(id: 'a', name: 'n', ini: '[qeli]\n');
      final back = QeliProfile.fromJson(p.toJson());
      expect(back?.id, 'a');
      expect(back?.ini, '[qeli]\n');
      expect(QeliProfile.fromJson({'id': 'a'}), isNull);
    });
  });

  group('engine gate', () {
    test('qeliEnabled defaults OFF and round-trips', () {
      expect(XraySettings().qeliEnabled, isFalse);
      final s = XraySettings()..qeliEnabled = true;
      expect(XraySettings.fromJson(s.toJson()).qeliEnabled, isTrue);
      expect(
        XraySettings.fromJson(const <String, dynamic>{}).qeliEnabled,
        isFalse,
      );
    });

    test('controller refuses connect while the gate is off', () async {
      final c = QeliController();
      c.profiles = [
        QeliProfile(
          id: 'a',
          name: 'n',
          ini: buildQeliIni(host: 'h', port: 443, user: 'u', pass: 'p'),
        ),
      ];
      c.selectedId = 'a';
      await expectLater(c.connect(), throwsStateError);
      c.dispose();
    });
  });

  group('wiring locks', () {
    String read(String path) => File(path).readAsStringSync();

    test('battery label is exactly Qeli (mode 9)', () {
      final shell = read('lib/ui/ember/ember_shell.dart');
      expect(shell, contains("9 => 'Qeli'"));
      expect(shell, contains('for (var m = 0; m <= 9; m++)'));
      expect(shell, contains("'qeli': {9}"));
    });

    test('licenses credit litvinovtd/qeli with AGPL + MPL', () {
      final page = read('lib/ui/ember/licenses_page.dart');
      // PIN UPDATED by build 2217 (Low B4): localized;
      // en text byte-identical in app_en.arb.
      expect(page, contains('licensesQeliTitle'));
      final en = read('lib/l10n/app_en.arb');
      expect(en, contains('Qeli core (litvinovtd)'));
      expect(en, contains('AGPL-3.0-only'));
      expect(page, contains('https://github.com/litvinovtd/qeli'));
    });

    test('CI builds libqeli.so from the pinned source', () {
      final yml = read('../.github/workflows/android.yml');
      expect(yml, contains('litvinovtd/qeli'));
      expect(yml, contains('1b8d8ecee207341b9b0d9645e85efdadfe95b0db'));
      expect(yml, contains('libqeli.so'));
      expect(yml, contains('transport-core-ffi'));
    });

    test('manifest declares the Qeli VPN service + scheme', () {
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      expect(manifest, contains('.QeliVpnService'));
      expect(manifest, contains('android:scheme="qeli"'));
    });

    test('proguard keeps the JNI owner package', () {
      final rules = read('android/app/proguard-rules.pro');
      expect(rules, contains('com.qeli'));
    });
  });
}
