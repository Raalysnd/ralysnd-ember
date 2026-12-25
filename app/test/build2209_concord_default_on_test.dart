// Build 2209 (owner order 2026-12-18): Concord
// DEFAULT ON, overriding the 2197 default OFF, with
// a bounded fallback to the profile's normal engine
// (the Xray core where it can dial the profile) when
// Concord cannot start or carry traffic.
//
// Migration locks: fresh install ON; untouched
// pre-2209 store ON once; explicit choice (the
// concordUserChoice marker the Settings switch now
// stamps) respected forever, OFF included; the
// migration never re-fires. Pre-2209 explicit OFF is
// indistinguishable in the old store shape
// (concordEnabled:false was written on every save
// since 2197, no marker existed) — that one case
// flips ON once, the 2103/2114 doctrine, and the
// marker makes every later OFF stick.
//
// Fallback locks: the pure guard tables
// (concordFallbackDue / concordProofFallbackDue)
// veto on every guard; source locks pin the wrapper
// shape (one retry, suppression per-attempt, honest
// journal + chain notice, setting untouched).
// Engine behaviour on device is the owner's verdict —
// nothing here claims it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:firefox_vpn/xray/xray_platform.dart';

String _read(String rel) => File(rel).readAsStringSync();

void main() {
  group('2209 migration — default ON', () {
    test('fresh install: ON, no explicit choice, no migration', () {
      final s = XraySettings();
      expect(s.concordEnabled, isTrue);
      expect(s.concordUserChoice, isNull);
      expect(s.concordDefaultOnMigrated2209, isTrue);
      expect(s.concordJustMigrated2209, isFalse);
      // First save + reload keeps ON and never migrates.
      final back = XraySettings.fromJson(s.toJson());
      expect(back.concordEnabled, isTrue);
      expect(back.concordUserChoice, isNull);
      expect(back.concordJustMigrated2209, isFalse);
    });

    test('untouched existing (pre-2197 store, no keys): ON once', () {
      final s = XraySettings.fromJson(<String, dynamic>{});
      expect(s.concordEnabled, isTrue);
      expect(s.concordUserChoice, isNull);
      expect(s.concordDefaultOnMigrated2209, isTrue);
      expect(s.concordJustMigrated2209, isTrue);
      // Persisted shape never re-fires.
      final back = XraySettings.fromJson(s.toJson());
      expect(back.concordEnabled, isTrue);
      expect(back.concordJustMigrated2209, isFalse);
    });

    test('untouched existing (2197-2208 store, stored false): ON once', () {
      // The shipped-default shape: false written on
      // every save, no marker, no stamp.
      final s = XraySettings.fromJson(<String, dynamic>{
        'concordEnabled': false,
      });
      expect(s.concordEnabled, isTrue);
      expect(s.concordJustMigrated2209, isTrue);
      final back = XraySettings.fromJson(s.toJson());
      expect(back.concordEnabled, isTrue);
      expect(back.concordJustMigrated2209, isFalse);
    });

    test('existing explicit ON (pre-2209 stored true): stays ON', () {
      final s = XraySettings.fromJson(<String, dynamic>{
        'concordEnabled': true,
      });
      expect(s.concordEnabled, isTrue);
    });

    test('explicit OFF (marker): respected, beats stale enabled', () {
      final s = XraySettings.fromJson(<String, dynamic>{
        'concordEnabled': true,
        'concordUserChoice': false,
      });
      expect(s.concordEnabled, isFalse);
      expect(s.concordUserChoice, isFalse);
      expect(s.concordJustMigrated2209, isFalse);
      // And across a save/reload cycle, forever.
      final back = XraySettings.fromJson(s.toJson());
      expect(back.concordEnabled, isFalse);
      expect(back.concordUserChoice, isFalse);
    });

    test('explicit ON (marker): respected, beats stale disabled', () {
      final s = XraySettings.fromJson(<String, dynamic>{
        'concordEnabled': false,
        'concordUserChoice': true,
        'concordDefaultOnMigrated2209': true,
      });
      expect(s.concordEnabled, isTrue);
      expect(s.concordUserChoice, isTrue);
    });

    test('post-2209 OFF shape (stamp, no marker): ON (2247)', () {
      // Build 2247 (owner re-order: default ON): the
      // switch always stamps a marker, so stamp+false
      // with NO marker was never a proven explicit OFF
      // (edited/restored backup, marker-less save) and
      // the default rules. Explicit OFF above (marker)
      // is still respected forever.
      final s = XraySettings.fromJson(<String, dynamic>{
        'concordEnabled': false,
        'concordDefaultOnMigrated2209': true,
      });
      expect(s.concordEnabled, isTrue);
      expect(s.concordJustMigrated2209, isTrue);
      final back = XraySettings.fromJson(s.toJson());
      expect(back.concordEnabled, isTrue);
      expect(back.concordJustMigrated2209, isFalse);
    });

    test('toggle OFF after migration sticks (marker round-trip)', () {
      final s = XraySettings.fromJson(<String, dynamic>{
        'concordEnabled': false,
      });
      expect(s.concordEnabled, isTrue);
      // What the Settings switch writes on toggle.
      s.concordEnabled = false;
      s.concordUserChoice = false;
      final back = XraySettings.fromJson(s.toJson());
      expect(back.concordEnabled, isFalse);
      expect(back.concordUserChoice, isFalse);
    });

    test('corrupt marker type reads as never-touched, migrates ON', () {
      final s = XraySettings.fromJson(<String, dynamic>{
        'concordEnabled': false,
        'concordUserChoice': 'off',
      });
      expect(s.concordUserChoice, isNull);
      expect(s.concordEnabled, isTrue);
    });
  });

  group('2209 fallback guards', () {
    bool startDue({
      bool concordDial = true,
      bool concordStartAttempted = true,
      bool generationCurrent = true,
      bool alreadySuppressed = false,
      String errorText = 'StateError: The Concord engine could not start.',
    }) => concordFallbackDue(
      concordDial: concordDial,
      concordStartAttempted: concordStartAttempted,
      generationCurrent: generationCurrent,
      alreadySuppressed: alreadySuppressed,
      errorText: errorText,
    );

    test('start fallback: all-clear is the only true', () {
      expect(startDue(), isTrue);
      expect(startDue(concordDial: false), isFalse);
      expect(startDue(concordStartAttempted: false), isFalse);
      // A disconnect/newer connect superseded the attempt.
      expect(startDue(generationCurrent: false), isFalse);
      // Already spent for this attempt — no loop.
      expect(startDue(alreadySuppressed: true), isFalse);
      expect(
        startDue(
          errorText: 'StateError: The Concord engine start was superseded.',
        ),
        isFalse,
      );
    });

    bool proofDue({
      bool sessionRunning = true,
      String sessionSidecarKind = 'concord',
      bool proofVerifiedThisSession = false,
      int sessionSinceMs = 12345,
      int fallbackSpentForSinceMs = 0,
      bool connecting = false,
      bool labRunning = false,
      bool expectRunning = true,
      bool generationCurrent = true,
      bool sessionPaused = false,
      bool sessionUserStopped = false,
    }) => concordProofFallbackDue(
      sessionRunning: sessionRunning,
      sessionSidecarKind: sessionSidecarKind,
      proofVerifiedThisSession: proofVerifiedThisSession,
      sessionSinceMs: sessionSinceMs,
      fallbackSpentForSinceMs: fallbackSpentForSinceMs,
      connecting: connecting,
      labRunning: labRunning,
      expectRunning: expectRunning,
      generationCurrent: generationCurrent,
      sessionPaused: sessionPaused,
      sessionUserStopped: sessionUserStopped,
    );

    test('proof fallback: all-clear is the only true', () {
      expect(proofDue(), isTrue);
      expect(proofDue(sessionRunning: false), isFalse);
      expect(proofDue(sessionSidecarKind: ''), isFalse);
      expect(proofDue(sessionSidecarKind: 'singbox'), isFalse);
      // Carried traffic once: watchdog territory, no swap.
      expect(proofDue(proofVerifiedThisSession: true), isFalse);
      expect(proofDue(sessionSinceMs: 0), isFalse);
      // Spent for this session start — no loop back.
      expect(proofDue(fallbackSpentForSinceMs: 12345), isFalse);
      expect(proofDue(connecting: true), isFalse);
      expect(proofDue(labRunning: true), isFalse);
    });

    test('proof fallback: user disconnect vetoes (rescan M-1)', () {
      // The proof was in flight, the user pressed
      // Disconnect, the cached sample still reads
      // running — every disconnect signal vetoes alone.
      expect(proofDue(expectRunning: false), isFalse);
      expect(proofDue(generationCurrent: false), isFalse);
      expect(proofDue(sessionPaused: true), isFalse);
      expect(proofDue(sessionUserStopped: true), isFalse);
    });
  });

  group('2209 wiring locks', () {
    test('controller: wrapper, one retry, honest surface', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('Future<void> _connectSelected('));
      expect(c, contains('Future<void> _connectSelectedInner('));
      expect(c, contains('_connectWithoutConcordOnce'));
      expect(c, contains('concordFallbackDue('));
      expect(c, contains('concordProofFallbackDue('));
      expect(c, contains('_maybeConcordProofFallback('));
      // Rescan 2209-final M-1: the proof captures its
      // generation at schedule time and the fallback
      // checks it plus the expectation flag; disconnect
      // clears the cached running flag synchronously
      // and hands the pre-clear value to teardown so
      // the stats tail still lands.
      expect(c, contains('final proofGen = _tunnelGen;'));
      expect(c, contains('proofGen: proofGen'));
      expect(c, contains('expectRunning: _expectRunning'));
      expect(c, contains('generationCurrent: proofGen == _tunnelGen'));
      expect(c, contains('sessionPaused: state.paused'));
      expect(c, contains('sessionUserStopped: state.userStopped'));
      expect(c, contains('state = state.withRunning(false);'));
      expect(c, contains('_stopTunnel(sessionWasRunning: wasRunning)'));
      expect(
        _read('lib/xray/xray_platform.dart'),
        contains('XrayState withRunning(bool value)'),
      );
      // Suppression is per-attempt and cleared in finally.
      expect(c, contains('_concordSuppressedProfileId = p.id'));
      expect(c, contains("p.id == _concordSuppressedProfileId"));
      // Honest surface: journal + Home chain notice.
      expect(c, contains('falling back to \$engine for this session'));
      expect(c, contains('this session runs on \$engine instead'));
      // The setting itself is never flipped by fallback.
      expect(c, isNot(contains('settings.concordEnabled =')));
      // Migration persists at load; restore never stamps
      // the migration flag over a pre-2209 backup.
      expect(c, contains('settings.concordJustMigrated2209'));
      expect(c, contains('NO concordDefaultOnMigrated2209'));
    });

    test('withRunning(false) clears running+verified, keeps identity', () {
      const s = XrayState(
        running: true,
        name: 'p',
        sinceMs: 12345,
        upBytes: 10,
        downBytes: 20,
        verified: true,
        xrayUserStopSeq: 7,
      );
      final cleared = s.withRunning(false);
      expect(cleared.running, isFalse);
      expect(cleared.verified, isFalse);
      // Teardown capture survives the clear.
      expect(cleared.name, 'p');
      expect(cleared.sinceMs, 12345);
      expect(cleared.upBytes, 10);
      expect(cleared.downBytes, 20);
      expect(cleared.xrayUserStopSeq, 7);
    });

    test('settings switch stamps the explicit choice', () {
      final s = _read('lib/ui/ember/ember_settings.dart');
      expect(s, contains('s.concordUserChoice = v'));
      expect(s, contains('ON by default'));
    });

    test('UI text says default ON + fallback, en and fa', () {
      final en = _read('lib/l10n/app_en.arb');
      expect(en, contains('On by default. Dial V2Ray profiles'));
      expect(en, contains('falls back to the normal engine'));
      expect(en, isNot(contains('Off: nothing changes')));
      final fa = _read('lib/l10n/app_fa.arb');
      expect(fa, contains('به‌طور پیش‌فرض روشن است'));
      final licenses = _read('lib/ui/ember/licenses_page.dart');
      expect(licenses, contains('on by default'));
      expect(licenses, isNot(contains('optional Concord')));
    });
  });
}
