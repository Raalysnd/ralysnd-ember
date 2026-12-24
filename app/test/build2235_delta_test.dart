// Build 2235 — delta update regression lock (owner
// 2026-12-24 «دلتا هم کار نمیکنه میگه حجمش زیاده همش»).
//
// Root causes pinned here:
// 1. The repo moved Mojdee12 -> Raalysnd (releases since
//    2026-12-14). The feed redirects and asset URLs carry
//    the new owner, but the initial-URL path rule only
//    allowed Mojdee12 — every delta AND full-APK download
//    was refused before a byte was fetched.
// 2. Delta updates defaulted OFF with the toggle row
//    hidden (2205), so the delta path never ran and the
//    button always named the whole ~279 MB APK. Default
//    is ON now, under a new storage key (the old key's
//    stored false recorded no user choice).
// Sizes below are the real v2233 release figures.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/ui/ember/ember_updater.dart';

void main() {
  group('2235 delta updater', () {
    test('Raalysnd asset URLs are allowed, other owners refused', () {
      expect(
        emberUpdateDeltaUrlAllowed(
          'https://github.com/Raalysnd/ralysnd-ember/releases/download/'
          'v2233/RalysndEmber2-v2232-to-v2233.delta',
        ),
        isTrue,
      );
      expect(
        emberUpdateInitialUrlAllowed(
          'https://github.com/Raalysnd/ralysnd-ember/releases/download/'
          'v2233/RalysndEmber2.apk',
        ),
        isTrue,
      );
      // Legacy owner still allowed (redirect-era links).
      expect(
        emberUpdateDeltaUrlAllowed(
          'https://github.com/Mojdee12/ralysnd-ember/releases/download/'
          'v2184/RalysndEmber2-v2183-to-v2184.delta',
        ),
        isTrue,
      );
      // Any other owner / scheme stays refused.
      expect(
        emberUpdateDeltaUrlAllowed(
          'https://github.com/SomeoneElse/ralysnd-ember/releases/download/'
          'v2233/RalysndEmber2-v2232-to-v2233.delta',
        ),
        isFalse,
      );
      expect(
        emberUpdateInitialUrlAllowed(
          'http://github.com/Raalysnd/ralysnd-ember/releases/download/'
          'v2233/RalysndEmber2.apk',
        ),
        isFalse,
      );
    });

    test('real v2233 feed shape picks the delta, size acceptable', () {
      final r = parseLatestRelease(
        {
          'tag_name': 'v2233',
          'name': 'Ralysnd Ember 2.2.0 — build 2233',
          'body': '',
          'assets': [
            {
              'name': 'RalysndEmber2-v2232-to-v2233.delta',
              'size': 13075180,
              'browser_download_url':
                  'https://github.com/Raalysnd/ralysnd-ember/releases/'
                  'download/v2233/RalysndEmber2-v2232-to-v2233.delta',
            },
            {
              'name': 'RalysndEmber2.apk',
              'size': 279256802,
              'browser_download_url':
                  'https://github.com/Raalysnd/ralysnd-ember/releases/'
                  'download/v2233/RalysndEmber2.apk',
            },
          ],
        },
        currentBuild: 2232,
      );
      expect(r, isNotNull);
      expect(r!.deltaSize, 13075180);
      expect(emberDeltaSizeAcceptable(r.deltaSize, r.apkSize), isTrue);
      expect(emberUpdateDeltaUrlAllowed(r.deltaUrl), isTrue);
      expect(emberUpdateInitialUrlAllowed(r.apkUrl), isTrue);
    });

    test('delta updates default ON; old stored false is not a choice',
        () async {
      expect(AppSettings().deltaUpdatesEnabled, isTrue);
      final dir = Directory.systemTemp.createTempSync('b2235_');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/app-settings.json')
          .writeAsStringSync(jsonEncode({'delta_updates': false}));
      final s = await AppSettings.load(dir.path);
      expect(s.deltaUpdatesEnabled, isTrue);
    });

    test('explicit v2 false is honoured', () async {
      final dir = Directory.systemTemp.createTempSync('b2235_');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/app-settings.json')
          .writeAsStringSync(jsonEncode({'delta_updates_v2': false}));
      final s = await AppSettings.load(dir.path);
      expect(s.deltaUpdatesEnabled, isFalse);
    });
  });
}
