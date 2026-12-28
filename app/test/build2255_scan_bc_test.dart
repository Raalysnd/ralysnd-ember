/// Scan B+C regression locks (queue-2255, version still
/// 2254): B M1 stale Settings controls (MTU chips, daily
/// report) repaint in every mode; B M2 store scrub+encode
/// in a worker isolate; B M3 eager pickers become
/// ListView.builder; B M4 Settings mega-list lazy panels;
/// B L1 search haystack cache, L2 heroScaler consistency,
/// L3 Account 48dp, L5 Mozilla ping band word, L7
/// Image.memory cache sizes; C M3 duplicate worker assets
/// removed (native reads the Flutter-asset copy).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/xray_controller.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  group('B M1 stale Settings controls', () {
    test('settings page listens to settingsVersion in every mode', () {
      final page = _src('lib/ui/ember/ember_settings.dart');
      final guarded = page.substring(
        page.indexOf('Widget _buildGuarded'),
        page.indexOf('Widget _settingsList'),
      );
      expect(guarded, contains('valueListenable: xray.settingsVersion'));
      // The V2Ray-only gate was the stale-controls cause.
      expect(guarded, isNot(contains('if (v2ray)')));
    });

    test('MTU chip tap notifies before save', () {
      final page = _src('lib/ui/ember/ember_settings.dart');
      final mtu = page.indexOf('xray.settings.tunnelMtu = n;');
      expect(mtu, greaterThan(0));
      final after = page.substring(mtu, mtu + 900);
      expect(after, contains('xray.notifySettingsChanged();'));
      expect(
        after.indexOf('notifySettingsChanged'),
        lessThan(after.indexOf('await xray.save()')),
      );
    });

    test('daily report toggle bumps settingsVersion at once', () {
      final ctl = _src('lib/xray/xray_controller.dart');
      final start = ctl.indexOf('Future<void> setProblemReportEnabled');
      final body = ctl.substring(start, start + 600);
      expect(body, contains('notifySettingsChanged();'));
      expect(
        body.indexOf('notifySettingsChanged'),
        lessThan(body.indexOf('await _save()')),
      );
    });
  });

  group('B M2 store-doc worker', () {
    Map<String, Object?> rawDoc() => {
      'schemaVersion': 1,
      'profiles': [
        {
          'id': 'p1',
          'name': 'keep-me',
          'protocol': 'vless',
          'uuid': 'secret-uuid',
          'password': 'secret-pass',
        },
      ],
      'subscriptions': [
        {
          'id': 's1',
          'name': 'sub',
          'url': 'https://example.invalid/secret-token',
          'customHeaders': {'Authorization': 'Bearer x'},
        },
      ],
      'settings': {'tunnelMtu': 1400},
      'warpProfile': {'id': 'w1', 'finalMask': 'secret-mask'},
      'directExitBaselineIp': '203.0.113.7',
    };

    test('scrub=true blanks secrets, keeps shape', () {
      final out =
          jsonDecode(scrubAndEncodeStoreDoc((rawDoc(), true)))
              as Map<String, dynamic>;
      final profile = (out['profiles'] as List).single as Map;
      expect(profile['name'], 'keep-me');
      expect(profile['uuid'], isNot('secret-uuid'));
      expect(profile['password'], isNot('secret-pass'));
      final sub = (out['subscriptions'] as List).single as Map;
      expect(sub['url'], isNot(contains('secret-token')));
      expect(sub['customHeaders'], isEmpty);
      expect((out['warpProfile'] as Map)['finalMask'], '');
      expect(out['directExitBaselineIp'], '');
      expect((out['settings'] as Map)['tunnelMtu'], 1400);
    });

    test('scrub=false is a plain encode (vault-failed path unused)', () {
      final out =
          jsonDecode(scrubAndEncodeStoreDoc((rawDoc(), false)))
              as Map<String, dynamic>;
      expect(
        ((out['profiles'] as List).single as Map)['uuid'],
        'secret-uuid',
      );
    });

    test('write path routes through the worker with same-fn fallback', () {
      final ctl = _src('lib/xray/xray_controller.dart');
      expect(
        ctl,
        contains('compute(scrubAndEncodeStoreDoc, (doc, scrubbed))'),
      );
      expect(ctl, contains('encoded = scrubAndEncodeStoreDoc((doc, scrubbed));'));
      // Fail-closed unchanged: no document write on vault failure.
      expect(ctl, contains('storeDocumentMayPersist(vaultWriteOk: scrubbed)'));
    });
  });

  group('B M3/M4 lazy lists', () {
    test('chain profile picker is a builder', () {
      final src = _src('lib/ui/ember/chain_panels_2249.dart');
      final picker = src.substring(
        src.indexOf('Future<Profile?> _pickProfile'),
        src.indexOf('List<Profile> sortSsByPing'),
      );
      expect(picker, contains('ListView.builder('));
      expect(picker, contains('itemCount: profiles.length + 1'));
    });

    test('dpi lab config picker is a builder', () {
      final src = _src('lib/ui/ember/dpi_lab_page.dart');
      expect(src, contains('itemCount: _eligible.length'));
      final picker = src.substring(src.indexOf('itemCount: _eligible.length'));
      expect(picker, contains('final p = _eligible[i];'));
    });

    test('settings list is a builder over panel closures', () {
      final page = _src('lib/ui/ember/ember_settings.dart');
      final list = page.substring(
        page.indexOf('Widget _settingsList'),
        page.indexOf('class _WireGuardSection'),
      );
      expect(list, contains('ListView.builder('));
      expect(list, contains('final panels = <Widget Function()>['));
      expect(list, contains('itemBuilder: (context, i) => panels[i]()'));
    });
  });

  group('B lows', () {
    test('L1 search haystack cache validated by source fields', () {
      final src = _src('lib/ui/ember/ember_servers.dart');
      expect(src, contains('_searchHaystacks'));
      expect(src, contains('hit.\$1 == source'));
      expect(src, contains('_haystack(p).contains(q)'));
    });

    test('L2 hero texts carry heroScaler on the fixed surfaces', () {
      for (final f in [
        'lib/ui/ember/aether_pages.dart',
        'lib/ui/ember/app_lock.dart',
        'lib/ui/ember/ember_home.dart',
        'lib/ui/ember/openvpn_pages.dart',
        'lib/ui/ember/urnetwork_engine_pages.dart',
        'lib/ui/ember/warp_country_page.dart',
        'lib/ui/ember/warp_settings_page.dart',
        'lib/ui/ember/wireguard_pages.dart',
      ]) {
        expect(_src(f), contains('Ember.heroScaler(context)'), reason: f);
      }
    });

    test('L3 account add row and back pill guarantee 48dp', () {
      final src = _src('lib/ui/ember/ember_accounts.dart');
      expect(
        'minHeight: 48'.allMatches(src).length,
        greaterThanOrEqualTo(3),
      );
    });

    test('L5 Mozilla location row announces the ping band word', () {
      final src = _src('lib/ui/ember/ember_servers.dart');
      final row = src.substring(src.indexOf('class _LocationRow'));
      expect(row, contains('pingBandWord(ms)'));
    });

    test('L7 Image.memory decodes at display size', () {
      expect(_src('lib/ui/bypass_apps_page.dart'), contains('cacheWidth:'));
      expect(
        _src('lib/ui/ember/smart_iran_page.dart'),
        contains('cacheWidth:'),
      );
      expect(_src('lib/ui/signin_dialog.dart'), contains('cacheHeight:'));
    });
  });

  group('C M3 duplicate worker assets', () {
    test('android-asset duplicates are gone, flutter copies remain', () {
      for (final name in [
        'mlm_worker.js',
        'worker.js',
        'edg_worker.js',
        'nahan_worker.js',
      ]) {
        expect(
          File('android/app/src/main/assets/$name').existsSync(),
          isFalse,
          reason: name,
        );
        expect(File('assets/cloudflare/$name').existsSync(), isTrue);
      }
      expect(
        Directory('android/app/src/main/assets/edge_gateway').existsSync(),
        isFalse,
      );
      expect(
        Directory('assets/cloudflare/edge_gateway').existsSync(),
        isTrue,
      );
    });

    test('native reads the flutter-asset copy with plain fallback', () {
      final store = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/arena/'
        'ArenaStoreFiles.kt',
      );
      expect(store, contains('flutter_assets/assets/cloudflare/'));
      expect(store, contains('"mlm_worker.js"'));
      expect(store, contains('return context.assets.open(asset)'));
      final gw = _src(
        'android/app/src/main/kotlin/com/ralysnd/ember/arena/'
        'EdgeGateway.kt',
      );
      expect(gw, contains('flutter_assets/assets/cloudflare/'));
    });

    test('pubspec still bundles the single copies', () {
      expect(_src('pubspec.yaml'), contains('- assets/cloudflare/'));
      final deployers = _src('lib/cloudflare/deployers.dart');
      expect(deployers, contains("ctx.asset('assets/cloudflare/mlm_worker.js')"));
    });
  });
}
