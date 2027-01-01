/// Build 2209 round 2 — independent rescan 2209
/// (2026-12-18) fixes, regression-locked:
/// M-2209-1 INI injection via percent-decoded link
/// user/pass/label and manual-form fields;
/// M-2209-2 Qeli kill-switch hold counts as running in
/// Dart arbitration (UR hook, _stopQeli, toggle, chip);
/// L-2209-1 Qeli secrets vaulted fail-closed + share on
/// the self-clearing clipboard;
/// L-2209-2 build.yml actions SHA-pinned;
/// L-2209-3 fa error templates + house ping colours +
/// reactive TOFU note;
/// L-2209-4 share link preserves carryable fields and
/// names the lossy rest.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/engine_message_localizer.dart';
import 'package:firefox_vpn/qeli/qeli_link.dart';
import 'package:firefox_vpn/qeli/qeli_platform.dart';

const _key =
    '0123456789abcdef0123456789abcdef'
    '0123456789abcdef0123456789abcdef';

void main() {
  group('M-2209-1 INI injection rejected', () {
    test('percent-decoded newline in password cannot inject', () {
      expect(
        () => qeliLinkToIni(
          'qeli://u:p%0Aexclude%20=%200.0.0.0/0@h.example.com'
          '?bind_static=0',
        ),
        throwsFormatException,
      );
      expect(
        () => qeliLinkToIni(
          'qeli://u:p%0Agateway=false@h.example.com?bind_static=0',
        ),
        throwsFormatException,
      );
    });

    test('control chars in user and label rejected', () {
      expect(
        () => qeliLinkToIni('qeli://u%0Aapps_mode=all:p@h?bind_static=0'),
        throwsFormatException,
      );
      expect(
        () => qeliLinkToIni('qeli://u:p@h?bind_static=0#x%0Ay'),
        throwsFormatException,
      );
      expect(
        () => qeliLinkToIni('qeli://u:p%00@h?bind_static=0'),
        throwsFormatException,
      );
      expect(
        () => qeliLinkToIni('qeli://u:p%1b@h?bind_static=0'),
        throwsFormatException,
      );
    });

    test('manual form fields reject pasted newlines', () {
      expect(
        () => buildQeliIni(
          host: 'h',
          port: 443,
          user: 'u',
          pass: 'p\nexclude = 0.0.0.0/0',
        ),
        throwsFormatException,
      );
      expect(
        () => buildQeliIni(
          host: 'h\ndns = 8.8.8.8',
          port: 443,
          user: 'u',
          pass: 'p',
        ),
        throwsFormatException,
      );
      expect(
        () => buildQeliIni(
          host: 'h',
          port: 443,
          user: 'u',
          pass: 'p',
          sni: 'a\rb',
        ),
        throwsFormatException,
      );
    });

    test('INI text with stray control chars refused', () {
      const ini =
          '[qeli]\nserver = h:443\nuser = u\npass = p\x07\n'
          'bind_static = false\n';
      expect(qeliIniError(ini), contains('control'));
    });

    test('clean link/manual still build', () {
      final r = qeliLinkToIni('qeli://u:p%20ss@h?bind_static=0');
      expect(qeliIniPairs(r.ini)['pass'], 'p ss');
      expect(
        qeliIniError(
          buildQeliIni(host: 'h', port: 443, user: 'u', pass: 'p ss'),
        ),
        isNull,
      );
    });
  });

  group('M-2209-2 kill-switch hold counts as running', () {
    test('heldOrRunning truth table', () {
      expect(const QeliState().heldOrRunning, isFalse);
      expect(const QeliState(running: true).heldOrRunning, isTrue);
      expect(const QeliState(killSwitchHeld: true).heldOrRunning, isTrue);
    });

    test('shell arbitration reads the hold everywhere', () {
      final shell = File('lib/ui/ember/ember_shell.dart').readAsStringSync();
      // UR hook stops Qeli like every other hook.
      final urHook = shell.substring(
        shell.indexOf('_ur.stopOtherEngine'),
        shell.indexOf('_qeli.stopOtherEngine'),
      );
      expect(urHook, contains('_stopQeli()'));
      // _stopQeli, toggle, connecting, chip, bar.
      expect(
        shell,
        contains('if (_qeli.state.heldOrRunning || _qeli.connecting)'),
      );
      expect(shell, contains('if (_qeli.state.heldOrRunning) {'));
      expect(
        shell,
        contains('(_qeli.state.heldOrRunning && !_qeli.state.connected)'),
      );
      expect(shell, contains('_qeli.state.heldOrRunning ||'));
      expect(shell, contains('state.heldOrRunning && !on'));
    });

    test('controller disconnect verdict and delete read hold', () {
      final c = File('lib/qeli/qeli_controller.dart').readAsStringSync();
      expect(c, contains('return !st.heldOrRunning;'));
      expect(c, contains('_state.heldOrRunning && _state.profileId == id'));
      expect(c, contains('if (!_state.heldOrRunning && !_busy) return;'));
      // Connect releases a hold first, confirmed.
      expect(c, contains('_state.killSwitchHeld && !_state.running'));
    });
  });

  group('L-2209-1 secrets vault + sensitive clipboard', () {
    const ini =
        '[qeli]\nserver = h:443\nuser = alice\npass = secret\n'
        'obfs_key = obfssecret\nbind_static = false\n'
        'exclude = 10.0.0.0/8\n';

    test('scrub blanks credentials, keeps policy; apply restores', () {
      final scrubbed = scrubQeliIni(ini);
      expect(scrubbed, isNot(contains('secret')));
      expect(scrubbed, isNot(contains('alice')));
      expect(scrubbed, contains('exclude = 10.0.0.0/8'));
      expect(scrubQeliIni(scrubbed), scrubbed); // idempotent
      final secrets = extractQeliSecrets(ini);
      expect(secrets, {
        'user': 'alice',
        'pass': 'secret',
        'obfs_key': 'obfssecret',
      });
      expect(applyQeliSecrets(scrubbed, secrets), ini);
      // No vault entry: stays credential-less, validation
      // refuses honestly.
      expect(qeliIniError(scrubbed), contains('no user'));
    });

    test('document value wins over vault (pre-vault migration)', () {
      final applied = applyQeliSecrets(ini, const {'pass': 'stale'});
      expect(qeliIniPairs(applied)['pass'], 'secret');
    });

    test('controller vaults first, fail-closed, scrubbed doc', () {
      final c = File('lib/qeli/qeli_controller.dart').readAsStringSync();
      expect(c, contains('SecretStore.store('));
      expect(c, contains('qeliSecretsVaultKey(profile.id)'));
      expect(c, contains('ini: scrubQeliIni(p.ini)'));
      expect(c, contains('nothing was '));
      expect(c, contains('applyQeliSecrets('));
      // Delete removes the vault entry — build 2262
      // (scan 14): via deleteChecked, so a failed vault
      // delete is reported, never folded into success.
      expect(c, contains('SecretStore.deleteChecked('));
      expect(c, contains('qeliSecretsVaultKey(id)'));
    });

    test('share uses copySensitive, never raw clipboard', () {
      final pages = File('lib/ui/ember/qeli_pages.dart').readAsStringSync();
      expect(pages, contains('await copySensitive(link);'));
      expect(pages, isNot(contains('Clipboard.setData(')));
    });
  });

  group('L-2209-2 build.yml SHA-pinned', () {
    test('every uses: in build.yml is a full SHA pin', () {
      final yml = File('../.github/workflows/build.yml').readAsStringSync();
      final uses = RegExp(r'uses:\s*(\S+)').allMatches(yml).toList();
      expect(uses, isNotEmpty);
      for (final m in uses) {
        expect(
          m.group(1),
          matches(RegExp(r'^[\w./-]+@[0-9a-f]{40}$')),
          reason: m.group(1),
        );
      }
    });
  });

  group('L-2209-3 fa errors, ping colours, TOFU note', () {
    final en = lookupAppLocalizations(const ui.Locale('en'));
    final fa = lookupAppLocalizations(const ui.Locale('fa'));

    test('Qeli canonical errors render in fa, en identical', () {
      const samples = [
        'The Qeli config is empty.',
        'The qeli:// link contains control characters.',
        'No Qeli profile yet — import a qeli:// link first.',
        'The Qeli config repeats "server" — the client '
            'rejects duplicate keys.',
        'Qeli proto "sctp" is not tcp or udp.',
        'Qeli jc "x" is not a valid number.',
        'The Qeli password contains control characters — '
            'rejected, it could inject extra config lines.',
      ];
      for (final s in samples) {
        expect(localizeEngineMessage(en, s), s, reason: s);
        final rendered = localizeEngineMessage(fa, s);
        expect(rendered, isNot(s), reason: s);
        expect(
          RegExp(r'[\u0600-\u06FF]').hasMatch(rendered),
          isTrue,
          reason: rendered,
        );
      }
    });

    test('pages wrap errors, house ping colour, reactive TOFU', () {
      final pages = File('lib/ui/ember/qeli_pages.dart').readAsStringSync();
      expect(pages, contains('localizeEngineMessage('));
      expect(pages, contains('mapPingColor(ping.ms)'));
      expect(pages, isNot(contains('ping.measured ? Ember.green')));
      expect(pages, contains('onChanged: (_) => setState(() {})'));
      // No raw error Text/SnackBar left.
      expect(pages, isNot(contains('Text(error,')));
      expect(pages, isNot(contains('Text(e.message)')));
    });
  });

  group('L-2209-4 share link preserves or names loss', () {
    test('carryable fields round-trip whole', () {
      const ini =
          '[qeli]\nserver = h.example.com:8443\nuser = alice\n'
          'pass = secret\nproto = udp\nmode = obfs\n'
          'key = $_key\nsni = cdn.example.com\n'
          'reality_sid = ab12\nobfs_key = obfssecret\n'
          'front = front.example.com\nquic = true\n'
          'awg = true\njc = 5\njmin = 40\njmax = 300\n'
          'mtu = 1280\nroaming = required\n'
          'bind_static = true\nmtu_probe = true\n';
      const p = QeliProfile(id: 'x', name: 'Mine', ini: ini);
      expect(qeliShareLossyFields(p), isEmpty);
      final back = qeliLinkToIni(qeliProfileToLink(p));
      final pairs = qeliIniPairs(back.ini);
      expect(pairs['front'], 'front.example.com');
      expect(pairs['awg'], 'true');
      expect(pairs['jc'], '5');
      expect(pairs['jmin'], '40');
      expect(pairs['jmax'], '300');
      expect(pairs['mtu'], '1280');
      expect(pairs['roaming'], 'required');
      expect(pairs['bind_static'], 'true');
      expect(pairs['mtu_probe'], 'true');
      expect(pairs['obfs_key'], 'obfssecret');
      expect(back.label, 'Mine');
    });

    test('TOFU profile shares as TOFU and re-imports', () {
      final ini = buildQeliIni(
        host: 'h.example.com',
        port: 443,
        user: 'u',
        pass: 'p',
      );
      final p = QeliProfile(id: 'x', name: 'Tofu', ini: ini);
      final link = qeliProfileToLink(p);
      expect(link, contains('bind_static=0'));
      expect(qeliIniError(qeliLinkToIni(link).ini), isNull);
    });

    test('local policy fields are named lossy, defaults not', () {
      const ini =
          '[qeli]\nserver = h:443\nuser = u\npass = p\n'
          'bind_static = false\ngateway = false\n'
          'exclude = 10.0.0.0/8\ndns = 1.1.1.1\n'
          'kill_switch = true\njc = 5\n';
      const p = QeliProfile(id: 'x', name: 'n', ini: ini);
      expect(
        qeliShareLossyFields(p),
        containsAll(['gateway', 'exclude', 'dns', 'kill_switch', 'jc']),
      );
      const plain =
          '[qeli]\nserver = h:443\nuser = u\npass = p\n'
          'bind_static = false\ngateway = true\nroaming = auto\n';
      expect(
        qeliShareLossyFields(const QeliProfile(id: 'y', name: 'n', ini: plain)),
        isEmpty,
      );
    });

    test('share UI warns with the named fields before copying', () {
      final pages = File('lib/ui/ember/qeli_pages.dart').readAsStringSync();
      expect(pages, contains('qeliShareLossyFields(p)'));
      expect(pages, contains('qeliShareLossyMessage'));
      expect(pages, contains('showEmberConfirm'));
    });
  });
}
