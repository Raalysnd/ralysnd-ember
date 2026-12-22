/// Build 2218 regression lock: independent rescan 2217 —
/// Medium C orphan sweep race (generation + recheck
/// before each delete, damaged entry ids not orphan),
/// Low A1 case fold obfs/hyCongestion/addressMode/
/// method/scy, A2 editor naive fm blob strip, B1
/// openvpn mounted guard, B2 48dp mozilla signin pill /
/// settings save pill / lab offer row, B3 dead l10n
/// emberMozillaBootstrapSharedRelaySub, B4 dead
/// countryFlagEmoji, C1 indexed scrub shapes, C2
/// symmetric diagnostic stems, C3 Kotlin escaped
/// single-quote bracket, C4 relay shapes, C5 retention
/// name-only / editor update+rename / sub tombstone-
/// only / cap slot refresh.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/profile_validation.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

Profile _p([Protocol protocol = Protocol.vless]) => Profile(
  id: 'p2218',
  name: 'n2218',
  protocol: protocol,
  address: '188.114.99.0',
  port: 443,
  uuidOrPassword: 'cred2218',
);

void main() {
  group('Medium C orphan sweep race + damaged ids', () {
    test('damaged entry ids are live, true orphans sweep', () {
      final orphans = vaultOrphanKeys(
        [
          'profile_secrets_damaged1',
          'profile_secrets_live1',
          'profile_secrets_gone1',
          'subscription_secrets_damaged2',
          'subscription_secrets_gone2',
        ],
        // The controller passes live + damaged ids.
        liveProfileIds: {'live1', 'damaged1'},
        liveSubscriptionIds: {'damaged2'},
        liveUrAccountIds: const {},
      );
      expect(orphans, ['profile_secrets_gone1', 'subscription_secrets_gone2']);
    });

    test('controller: generation, recheck, damaged capture', () {
      final c = _src('xray/xray_controller.dart');
      expect(c, contains('_damagedProfileIds'));
      expect(c, contains('_damagedSubscriptionIds'));
      expect(c, contains('damagedIds: _damagedProfileIds'));
      expect(c, contains('damagedIds: restoredDamagedProfiles'));
      expect(c, contains('final generation = _storeGeneration;'));
      expect(c, contains('if (generation != _storeGeneration) return;'));
      expect(c, contains('stillOrphan'));
      // _save moves the generation under a running sweep.
      final saveAt = c.indexOf('Future<void> _save()');
      expect(c.substring(saveAt, saveAt + 300), contains('_storeGeneration++'));
    });
  });

  group('Low A1 case fold', () {
    test('sanitizer folds obfs/hyCongestion/addressMode/method/scy', () {
      final p = _p(Protocol.hysteria2)
        ..obfs = ' Salamander '
        ..hyCongestion = 'BBR-Standard'
        ..addressMode = 'Gateway'
        ..method = 'AES-256-GCM'
        ..scy = 'AES-128-GCM';
      sanitizeImportedProfile(p);
      expect(p.obfs, 'salamander');
      expect(p.hyCongestion, 'bbr-standard');
      expect(p.addressMode, 'gateway');
      // Pin updated 2219 (HIGH A): method folds only
      // for Shadowsocks — TUIC's method is its password.
      expect(p.method, 'AES-256-GCM');
      expect(p.scy, 'aes-128-gcm');
      final ss = _p(Protocol.shadowsocks)..method = ' AES-256-GCM ';
      sanitizeImportedProfile(ss);
      expect(ss.method, 'aes-256-gcm');
      final q = _p()..addressMode = 'FIXED';
      sanitizeImportedProfile(q);
      expect(q.addressMode, 'fixed');
    });

    test('fromJson folds the same fields', () {
      final p = Profile.fromJson({
        'id': 'x2218',
        'name': 'n',
        'protocol': 'hysteria2',
        'address': '188.114.99.0',
        'port': 443,
        'obfs': 'Gecko',
        'hyCongestion': 'RENO',
        'addressMode': 'Gateway',
        'method': 'CHACHA20-POLY1305',
        'scy': 'AUTO',
      });
      expect(p.obfs, 'gecko');
      expect(p.hyCongestion, 'reno');
      expect(p.addressMode, 'gateway');
      // Pin updated 2219 (HIGH A): non-SS method verbatim.
      expect(p.method, 'CHACHA20-POLY1305');
      expect(p.scy, 'auto');
    });
  });

  group('Low A2 editor naive fm strip', () {
    test('editor strips fm from the blob as it migrates', () {
      final editor = _src('ui/ember/profile_editor.dart');
      // Pin updated 2219 (Low A2): the editor calls the
      // shared migration instead of its own fm strip.
      expect(editor, contains('migrateNaiveBlobFields(_p)'));
      // Sanitizer behaviour the editor mirrors: clearing
      // the field cannot resurrect the mask from the blob.
      final p = _p(Protocol.naive)
        ..naiveExtraParams = '{"fm":"{\\"tcp\\":[]}","x":1}';
      sanitizeImportedProfile(p);
      expect(p.finalMask, '{"tcp":[]}');
      expect(p.naiveExtraParams, isNot(contains('fm')));
      p.finalMask = '';
      sanitizeImportedProfile(p);
      expect(p.finalMask, isEmpty);
    });
  });

  group('Low B1-B4 UI', () {
    test('openvpn credential sheet guards setState', () {
      final page = _src('ui/ember/openvpn_pages.dart');
      final at = page.indexOf('Low B1');
      expect(at, greaterThan(0));
      expect(page.substring(at, at + 400), contains('context.mounted'));
    });

    test('48dp: mozilla signin pill, settings save pill, lab row', () {
      final accounts = _src('ui/ember/ember_accounts.dart');
      expect(accounts, contains('Low B2'));
      expect(accounts, isNot(contains('height: 46')));
      final settings = _src('ui/ember/ember_settings.dart');
      expect(settings, contains('Low B2'));
      expect(settings, isNot(contains('height: 46')));
      final home = _src('ui/ember/ember_home.dart');
      final labAt = home.indexOf('Widget _labOfferRow');
      expect(
        home.substring(labAt, labAt + 2000),
        contains('BoxConstraints(minHeight: 48)'),
      );
    });

    test('dead l10n key and countryFlagEmoji gone', () {
      for (final arb in ['app_en.arb', 'app_fa.arb']) {
        expect(
          File('lib/l10n/$arb').readAsStringSync(),
          isNot(contains('emberMozillaBootstrapSharedRelaySub')),
          reason: arb,
        );
      }
      expect(
        _src('l10n/app_localizations.dart'),
        isNot(contains('emberMozillaBootstrapSharedRelaySub')),
      );
      expect(
        _src('ui/ember/profile_country.dart'),
        isNot(contains('countryFlagEmoji')),
      );
      // The live neighbours stay.
      expect(_src('ui/ember/profile_country.dart'), contains('flagEmojiCode'));
    });
  });

  group('Low C1/C2/C4 scrub', () {
    test('indexed shapes redact', () {
      for (final line in [
        'token[0] [1]=hunter2218',
        'password [0]=hunter2218',
        "headers['X-Api-Key']=hunter2218 rest",
        'headers["Authorization"]=Token abc2218 rest',
        'headers[X-Api-Key][0]=hunter2218',
        'token[0].value=hunter2218',
        "['password']=hunter2218",
        '"password"[0]=hunter2218',
        'password.value=hunter2218',
        'password.value hunter2218',
        "['password'] hunter2218",
        r"password['a\'b']=hunter2218",
      ]) {
        final out = scrubDiagnosticText(line);
        expect(out, isNot(contains('hunter2218')), reason: line);
        expect(out, isNot(contains('abc2218')), reason: line);
      }
      // The key itself survives for diagnosis.
      expect(
        scrubDiagnosticText('password.value=hunter2218'),
        contains('password.value='),
      );
      expect(
        scrubDiagnosticText('"password" reset requested'),
        contains('reset'),
      );
    });

    test('symmetric diagnostic stems force blob leaves', () {
      for (final key in [
        'authHash',
        'authCode',
        'authMaterial',
        'pinHash',
        'uuidHash',
        'keyHash',
        'keyCode',
        'usernameHash',
        'passHash',
        // The rest of the matrix rides too.
        'pinMaterial',
        'uuidCode',
        'usernameCode',
        'passMaterial',
      ]) {
        expect(
          diagnosticSecretValues({key: 123456}).toList(),
          contains('123456'),
          reason: key,
        );
      }
      expect(diagnosticSecretValues({'author': 123456}).toList(), isEmpty);
    });

    test('relay shapes redact; prose survives', () {
      for (final line in [
        'relays: myrelay2218',
        'relay2 myrelay2218',
        'relay-2 myrelay2218',
        'relay (myrelay2218)',
        'relay [myrelay2218]',
        'relay -> myrelay2218',
        'relay->myrelay2218',
      ]) {
        expect(
          scrubDiagnosticText(line),
          isNot(contains('myrelay2218')),
          reason: line,
        );
      }
      expect(scrubDiagnosticText('relay (failed)'), contains('failed'));
      expect(scrubDiagnosticText('relays failed'), contains('failed'));
      expect(scrubDiagnosticText('relay failed'), contains('failed'));
    });

    test('Kotlin mirror: C1/C3/C4 shapes', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      for (final needle in [
        'indexSegment',
        'quotedSecretKey',
        // Escaped single quote inside a bracket index.
        r"'(?:\\\\.|[^'\\\\\\n])*'",
        // Pin updated 2219 (Low C3): #n suffix joins.
        'relays?(?:[-_#]?',
        'password.value',
      ]) {
        expect(kt, contains(needle), reason: needle);
      }
    });
  });

  group('Low C5 retention', () {
    test('controller: name-only, editor, tombstone, cap slot', () {
      final c = _src('xray/xray_controller.dart');
      expect(c, contains('_retainReplacedIdentifiers'));
      // Name-only replacement: identifier-set compare,
      // not the import key (which excludes the name).
      final at = c.indexOf('void _retainReplacedProfile');
      expect(c.substring(at, at + 500), isNot(contains('profileImportKey')));
      // Editor update + rename retain.
      final upd = c.indexOf('Future<void> updateProfile');
      expect(
        c.substring(upd, upd + 700),
        contains('_retainReplacedIdentifiers'),
      );
      final ren = c.indexOf('Future<void> renameProfile');
      expect(c.substring(ren, ren + 1200), contains('oldDisplay'));
      // Tombstone-only sub replacement retains per entry.
      expect(c, contains('TOMBSTONE-ONLY'));
      expect(c, contains('_retainSubscriptionScrubValues(old, live: live)'));
      // Cap slot refresh: remove before reinsert.
      final ret = c.indexOf('void _retainDeletedScrubValues');
      expect(
        c.substring(ret, ret + 900),
        contains('_deletedScrubValues.remove(v)'),
      );
    });
  });

  test('pubspec is 2.2.0+2220 (bumped by 2219)', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: 2.2.0+2229'),
    );
    expect(_src('app_info.dart'), contains("defaultValue: '2228'"));
  });
}
