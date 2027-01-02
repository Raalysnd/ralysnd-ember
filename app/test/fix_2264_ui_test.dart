/// Build 2264 sub-task D (UI/settings/shell/updater):
/// regression locks for M11/M12-adjacent pure seams and
/// Lane B M1-M8 / cheap Lows. The shell arbitration
/// itself is widget-bound; its heldOrRunning getters
/// mirror Qeli's shape and are covered by analyze + the
/// source shape, the pure helpers here by behaviour.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/core/android_core.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_settings.dart' show setKillSwitch;
import 'package:firefox_vpn/ui/ember/ember_shell.dart' show ovpnLinkFetchHost;
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/ember_updater.dart';
import 'package:firefox_vpn/ui/ember/features_2247_pages.dart'
    show localizeBlindRefusal, localizeProbeLine;
import 'package:firefox_vpn/xray/xray_controller.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final fa = lookupAppLocalizations(const Locale('fa'));

  group('M11 kill-switch centralized setter', () {
    test('mutates, mirrors to AndroidCore, saves', () async {
      final xray = XrayController();
      AndroidCore.killSwitch.value = false;
      var saved = false;
      await setKillSwitch(xray, true, save: () async => saved = true);
      expect(xray.settings.killSwitch, isTrue);
      // The Mozilla mirror — the leg the WARP/MASQUE copy
      // used to skip.
      expect(AndroidCore.killSwitch.value, isTrue);
      expect(saved, isTrue);
      await setKillSwitch(xray, false, save: () async {});
      expect(AndroidCore.killSwitch.value, isFalse);
    });
  });

  group('B-M2 FlagCircle', () {
    test('only two-letter codes name an asset', () {
      expect(isFlagAssetCode('DE'), isTrue);
      expect(isFlagAssetCode('de'), isTrue);
      expect(isFlagAssetCode(''), isFalse);
      expect(isFlagAssetCode('ZZZ'), isFalse);
      expect(isFlagAssetCode('../x'), isFalse);
      expect(isFlagAssetCode('D1'), isFalse);
    });

    Future<void> pumpFlag(WidgetTester tester, String code) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: FlagCircle(code: code)),
        ),
      );
      await tester.pump();
    }

    testWidgets('unbundled code shows initials, not blank', (tester) async {
      // ZZ has no bundled asset (only ~43 flags ship).
      await pumpFlag(tester, 'ZZ');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('ZZ'), findsOneWidget);
    });

    testWidgets('invalid code shows initials, empty shows globe', (
      tester,
    ) async {
      await pumpFlag(tester, 'XYZ');
      expect(find.text('XYZ'), findsOneWidget);
      await pumpFlag(tester, '');
      expect(find.byIcon(Icons.public), findsOneWidget);
    });
  });

  group('B-M3 pickerListHeight', () {
    test('bounded by max, compact for short lists', () {
      expect(pickerListHeight(maxHeight: 500, count: 3, rowHeight: 64), 192);
      expect(pickerListHeight(maxHeight: 500, count: 3000, rowHeight: 64), 500);
      expect(pickerListHeight(maxHeight: 500, count: 0, rowHeight: 64), 0);
    });
  });

  group('B-M4 localizeLogDump cap', () {
    test('over length cap returns raw', () {
      final dump = 'x' * (logLocalizeMaxChars + 1);
      expect(localizeLogDump(fa, dump), same(dump));
    });
    test('over line cap returns raw', () {
      final dump = List.filled(logLocalizeMaxLines + 1, 'line').join('\n');
      expect(localizeLogDump(fa, dump), same(dump));
    });
    test('short text still localizes', () {
      // A canonical engine message with a fa rendering.
      final out = localizeLogDump(fa, 'Subscription fetch failed.');
      expect(out, isNot('Subscription fetch failed.'));
    });
  });

  group('Lane B M1 updater free-space preflight', () {
    test('required is about 1.1 GB, unknown never blocks', () {
      expect(updaterRequiredFreeBytes, greaterThan(1000 * 1024 * 1024));
      expect(updaterRequiredFreeBytes, lessThan(1200 * 1024 * 1024));
      expect(updaterSpaceSufficient(null), isTrue);
      expect(updaterSpaceSufficient(updaterRequiredFreeBytes), isTrue);
      expect(updaterSpaceSufficient(updaterRequiredFreeBytes - 1), isFalse);
    });

    test('download refuses on known shortfall, naming amounts', () async {
      final u = EmberUpdater(settings: AppSettings(), dataDir: '')
        ..l10n = en
        ..urlPolicyOverride = ((_) => true)
          ..freeSpaceResolver = (() async => 200 * 1024 * 1024)
            ..release = const EmberRelease(
              tag: 'v2264',
              build: 2264,
              name: 'test',
              notes: '',
              apkUrl: 'https://example.invalid/app.apk',
              apkSize: 279 * 1024 * 1024,
            );
      await u.download();
      expect(u.state, EmberUpdateState.error);
      expect(u.errorText, contains('free space'));
      // B-M7: the error keeps the way forward visible
      // when a partial/download exists.
      expect(updaterShowsResume(u.state, 1024, 0), isTrue);
    });

    test('install refuses on known shortfall, keeps the file', () async {
      final u = EmberUpdater(settings: AppSettings(), dataDir: '')
        ..l10n = en
        ..freeSpaceResolver = (() async => 10 * 1024 * 1024)
          ..downloadedPath = '/nonexistent/app.apk';
      await u.install();
      expect(u.state, EmberUpdateState.error);
      expect(u.downloadedPath, isNotNull);
      expect(updaterShowsInstall(u.state, u.downloadedPath), isTrue);
    });
  });

  group('B-M7 error state keeps Resume/Install', () {
    test('resume visibility', () {
      expect(updaterShowsResume(EmberUpdateState.available, 0, 0), isTrue);
      expect(updaterShowsResume(EmberUpdateState.error, 5, 0), isTrue);
      expect(updaterShowsResume(EmberUpdateState.error, 0, 0.5), isTrue);
      expect(updaterShowsResume(EmberUpdateState.error, 0, 0), isFalse);
      expect(updaterShowsResume(EmberUpdateState.idle, 5, 0.5), isFalse);
    });
    test('install visibility', () {
      expect(updaterShowsInstall(EmberUpdateState.downloaded, '/a'), isTrue);
      expect(updaterShowsInstall(EmberUpdateState.error, '/a'), isTrue);
      expect(updaterShowsInstall(EmberUpdateState.error, null), isFalse);
      expect(updaterShowsInstall(EmberUpdateState.available, '/a'), isFalse);
    });
  });

  group('B-M8 OpenVPN confirm fetch host', () {
    test('official import-profile form names the fetch host', () {
      expect(
        ovpnLinkFetchHost(
          'openvpn://import-profile/https://vpn.example.com/p.ovpn',
        ),
        'vpn.example.com',
      );
      expect(
        ovpnLinkFetchHost(
          'ovpn://import-profile?url='
          '${Uri.encodeComponent('https://as.example.org/x.ovpn')}',
        ),
        'as.example.org',
      );
      expect(
        ovpnLinkFetchHost('ovpn://https://host.example.net/a.ovpn#Name'),
        'host.example.net',
      );
    });
    test('payload and non-ovpn links name no host', () {
      expect(ovpnLinkFetchHost('vless://uuid@host.example.com:443'), isNull);
      expect(ovpnLinkFetchHost('ovpn://not-a-profile'), isNull);
    });
  });

  group('B-M6 refusal + probe localization', () {
    test('blind refusal shapes render in fa', () {
      final out = localizeBlindRefusal(
        fa,
        'Relay Tehran-1 (SOCKS) cannot ride the detour chain — '
        'blind relay needs TCP configs the Xray core serves.',
      );
      expect(out, contains('Tehran-1'));
      expect(out, isNot(contains('cannot ride')));
      final plain = localizeBlindRefusal(
        fa,
        'The foreign config is plain VLESS (security "none") — '
        'the relay would read destinations and content. '
        'Pick a TLS, REALITY or VLESS-encryption config.',
      );
      expect(plain, contains('VLESS'));
      expect(plain, isNot(contains('plain VLESS')));
      final shared = localizeBlindRefusal(
        fa,
        'Relay A shares a credential with another leg — '
        'per-relay keys must be distinct, or one key opens '
        'the whole chain.',
      );
      expect(shared, isNot(contains('shares a credential')));
    });
    test('en rendering keeps the canonical words', () {
      final out = localizeBlindRefusal(
        en,
        'No relay is set for Foo — pick an in-country relay '
        'first; a blind session never dials direct.',
      );
      expect(out, contains('No relay is set for Foo'));
    });
    test('probe line verdict localizes, name stays', () {
      expect(localizeProbeLine(fa, 'DNS: answered'), startsWith('DNS: '));
      expect(
        localizeProbeLine(fa, 'DNS: answered'),
        isNot(contains('answered')),
      );
      expect(
        localizeProbeLine(en, 'TCP: blocked/failed'),
        'TCP: blocked/failed',
      );
    });
  });

  group('B-L9 ping band word', () {
    test('bands and localization', () {
      expect(pingBandWord(en, -1), 'no ping');
      expect(pingBandWord(en, 120), 'good ping');
      expect(pingBandWord(en, 121), 'fair ping');
      expect(pingBandWord(en, 399), 'fair ping');
      expect(pingBandWord(en, 400), 'poor ping');
      expect(pingBandWord(fa, 50), isNot('good ping'));
    });
  });

  group('B-L6 fa Latin digits', () {
    test('the nine fixed strings carry no Persian digits', () {
      final persian = RegExp(r'[۰-۹٠-٩]');
      for (final s in [
        fa.emberSettingsL3BridgeOnlyWireguardTailscale,
        fa.cloudflareNoUsage,
        fa.ember2230DnsModeSub,
        fa.ember2246AutoPingSub,
        fa.ember2246PoisonedSub,
        fa.ember2260PageGraveyardNote('3'),
        fa.ember2260PageCallSafeNoHistory,
        fa.ember2260PageGameLockLocked('a', '1', 'b'),
        fa.ember2260PageVaultTooShort,
      ]) {
        expect(persian.hasMatch(s), isFalse, reason: s);
      }
    });
  });
}
