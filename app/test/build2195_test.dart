// Build 2195 — regression locks for the 2194 analysis
// Medium/Low findings (owner order: fix ALL remaining).
// One lock per finding: M1 backup census, M2 sidecar log
// caps, M3 Clear displayed files, M4 per-subscription
// ping placement, M5 vault-failure surfacing, M6 safe
// size, M7 test residuals, L1 text scale, L2 bottom-bar
// type, L3 auto-refresh master opt-in, L4 debugPrint,
// L5 state words, L6 documented v2rayNG defaults (note).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/atomic_json_store.dart';
import 'package:firefox_vpn/regionhop/regionhop_client.dart';
import 'package:firefox_vpn/regionhop/regionhop_defaults.dart';
import 'package:firefox_vpn/xray/mieru_config.dart';
import 'package:firefox_vpn/xray/singbox_config.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _read(String rel) => File(rel).readAsStringSync();
String _dart(String rel) => _read('lib/$rel');

void main() {
  test('pubspec is 2.2.0+2206', () {
    expect(_read('pubspec.yaml'), contains('version: 2.2.0+2234'));
  });

  group('M1 backup census', () {
    test('Dart/arena stores excluded in all three sections', () {
      final backup = _read(
        'android/app/src/main/res/xml/backup_rules.xml',
      );
      final extraction = _read(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      );
      final sections = [
        backup,
        for (final s in ['cloud-backup', 'device-transfer'])
          extraction.substring(
            extraction.indexOf('<$s>'),
            extraction.indexOf('</$s>'),
          ),
      ];
      for (final path in [
        'arena/',
        'cfnet/',
        'warp/',
        'smart_iran.json',
        'battery-log.json',
        'lantern_options.json',
        'aether_cfwarp_options.json',
        'aether_masque_options.json',
        'urnetwork_engine_options.json',
        'openvpn/openvpn.log',
        'openvpn/breadcrumbs.log',
        'core/updates/',
      ]) {
        for (final xml in sections) {
          expect(
            xml.contains('<exclude domain="file" path="$path" />'),
            isTrue,
            reason: '$path must be excluded everywhere',
          );
        }
      }
      // The census itself is recursive + Dart-aware now
      // (build2161_test carries the full sweep).
      final census = _read('test/build2161_test.dart');
      expect(census, contains('listSync(recursive: true)'));
      expect(census, contains('_discoverPrefNames'));
    });
  });

  group('M2 sidecar log caps (privacy law)', () {
    test('sing-box family caps at warn, Mieru at WARN', () {
      for (final level in ['debug', 'info', 'warning', 'warn', 'bogus']) {
        expect(singBoxLogLevel(level), 'warn', reason: level);
      }
      expect(singBoxLogLevel('error'), 'error');
      for (final level in ['debug', 'info', 'warning', 'bogus']) {
        expect(mieruLogLevel(level), 'WARN', reason: level);
      }
      expect(mieruLogLevel('none'), 'ERROR');
      // Sudoku/TrustTunnel ride the same mapping.
      expect(
        _dart('xray/sudoku_config.dart'),
        contains('singBoxLogLevel(logLevel)'),
      );
    });

    test('detailed logging discloses destination recording', () {
      expect(
        _dart('xray/xray_controller.dart'),
        contains('records connection'),
      );
      expect(
        _dart('ui/ember/daily_report_page.dart'),
        contains('records connection'),
      );
    });
  });

  group('M3 Clear empties displayed files', () {
    test('xray.log.old is in the clear list', () {
      final src = _dart('xray/xray_controller.dart');
      final clear = src.substring(
        src.indexOf('Future<void> clearLogs() async'),
      );
      expect(clear, contains("'xray.log.old'"));
      expect(clear, contains("'awg-stderr.log.old'"));
      expect(clear, contains('crash.log'));
    });
  });

  group('M4 per-subscription ping placement', () {
    test('V2Ray page: own Ping card per subscription, no Ping All', () {
      final servers = _dart('ui/ember/ember_servers.dart');
      expect(servers, contains('_groupPingCard('));
      expect(servers, contains('for (final sub in xray.subscriptions)'));
      expect(servers, contains('group-ping-card-'));
      // Results under the card: summary inside the card.
      expect(servers, contains('pingSummaryText('));
      // No global ping surface returns (comments naming
      // the ban are fine; a rendered label is not).
      expect(servers.contains("Text('Ping All')"), isFalse);
      expect(servers.contains("label: 'Ping All'"), isFalse);
      expect(servers.contains('emberServersPingAll'), isFalse);
    });

    test('Accounts: every band rendered with its own Ping', () {
      final accounts = _dart('ui/ember/ember_accounts.dart');
      expect(accounts, contains('for (final sub in subs) ...['));
      expect(accounts, contains('_bandPingingId == sub.id'));
      expect(accounts, contains('onPing: () => unawaited(_pingSub(sub))'));
    });

    test('ping concurrency stays 16', () {
      expect(XraySettings().testAllConcurrency, 16);
    });
  });

  group('M5 vault failure surfaces', () {
    test('flag + message + journal on the Xray store', () {
      final src = _dart('xray/xray_controller.dart');
      expect(src, contains('bool vaultWriteFailed = false;'));
      expect(src, contains('vaultWriteFailedMessage'));
      expect(src, contains('Vault write failed: changes are not being saved'));
      expect(vaultWriteFailedMessage, contains('unencrypted'));
    });

    test('all vault settings keys are vaulted and overlaid', () {
      final src = _dart('xray/xray_controller.dart');
      // Vault side iterates the one list.
      expect(src, contains('for (final key in settingsSecretFields)'));
      // Overlay side names every key (2194 H3 keys included).
      for (final key in vaultSettingsSecretKeys) {
        expect(
          src.contains("'$key'"),
          isTrue,
          reason: '$key must appear in vault/overlay wiring',
        );
      }
      expect(vaultSettingsSecretKeys, hasLength(14)); // 2212 L6 +3
    });

    test('Lantern and Mozilla relay twins surface too', () {
      expect(
        _dart('lantern/lantern_controller.dart'),
        contains('vaultWriteFailed'),
      );
      expect(
        _dart('ui/ember/mozilla_bootstrap.dart'),
        contains('could not store the relay'),
      );
    });
  });

  group('M6 safe size only', () {
    test('arm64 filter declared; no stripping/minify/geo dedupe', () {
      final gradle = _read('android/app/build.gradle.kts');
      expect(gradle, contains('abiFilters += "arm64-v8a"'));
      expect(gradle, contains('isMinifyEnabled = true')); // 2205
      expect(gradle.contains('shrinkResources'), isFalse);
      // Both geo sets stay (genuinely different data).
      expect(File('assets/geo/geoip.dat').existsSync(), isTrue);
      expect(File('assets/mozilla-geo/geoip.dat').existsSync(), isTrue);
      expect(
        File('assets/geo/geoip.dat').lengthSync(),
        isNot(File('assets/mozilla-geo/geoip.dat').lengthSync()),
      );
    });
  });

  group('M7 test residuals', () {
    test('placeholder defaults never pin or silent-connect', () {
      if (regionHopDefaultsArePlaceholder) {
        expect(
          regionHopUsesPinnedContext(RegionHopDefaults.panelUrl),
          isFalse,
        );
        expect(
          regionHopSecurityContextFor(RegionHopDefaults.panelUrl),
          isNull,
        );
      }
      expect(
        _dart('ui/ember/regionhop_page.dart'),
        contains('placeholderOnly'),
      );
    });

    // Verifier regression lock: CI restores
    // regionhop_defaults.dart whole from a secret, so no
    // lib code may reference a member that only the
    // placeholder file carries (isPlaceholder broke that
    // contract — the secret file predates it and the CI
    // build would not compile). The derivation lives in
    // regionhop_client.dart instead.
    test('no lib code depends on placeholder-only members', () {
      for (final e in Directory('lib').listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        if (e.path.endsWith('regionhop_defaults.dart')) continue;
        expect(
          e.readAsStringSync().contains('RegionHopDefaults.isPlaceholder'),
          isFalse,
          reason: e.path,
        );
      }
      expect(
        _dart('regionhop/regionhop_client.dart'),
        contains('regionHopDefaultsArePlaceholder'),
      );
    });
  });

  group('L1/L2 appearance', () {
    test('text scale is honoured without a clamp (2205)', () {
      expect(_dart('ui/app.dart'), isNot(contains('maxScaleFactor')));
    });

    test('bottom-bar type is readable (11 / 11.5)', () {
      final bar = _dart('ui/ember/map_widgets.dart');
      expect(bar, contains('fontSize: 11,'));
      expect(bar, contains('fontSize: 11.5,'));
      expect(bar.contains('fontSize: 10,'), isFalse);
      expect(bar.contains('fontSize: 10.5,'), isFalse);
    });
  });

  group('L3 auto-refresh master opt-in', () {
    test('default OFF, persisted, gates the sweep', () {
      expect(XraySettings().autoRefreshOptIn, isFalse);
      final roundTrip = XraySettings.fromJson(
        XraySettings().toJson()..['autoRefreshOptIn'] = true,
      );
      expect(roundTrip.autoRefreshOptIn, isTrue);
      expect(
        _dart('xray/xray_controller.dart'),
        contains('if (!settings.autoRefreshOptIn) return;'),
      );
      expect(
        _dart('ui/ember/ember_settings.dart'),
        contains('emberSettingsAutomaticRefresh'),
      );
    });
  });

  group('L4/L5 hygiene and state words', () {
    test('no debugPrint calls in lib', () {
      final hits = <String>[];
      for (final e in Directory('lib').listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        for (final line in e.readAsLinesSync()) {
          final trimmed = line.trimLeft();
          if (trimmed.startsWith('//')) continue;
          if (trimmed.contains('debugPrint(')) hits.add(e.path);
        }
      }
      expect(hits, isEmpty);
    });

    test('header and headline key on proof', () {
      final shell = _dart('ui/ember/ember_shell.dart');
      expect(shell, contains('_trafficProven(running)'));
      expect(shell, contains('emberShellNotProven'));
      final home = _dart('ui/ember/ember_home.dart');
      expect(home, contains('xray.state.verified'));
      expect(home, contains('emberShellConnectedNotAnswering'));
    });
  });

  group('L6 documented v2rayNG defaults (left as-is)', () {
    test('sniff/UDP defaults remain v2rayNG shape', () {
      final s = XraySettings();
      expect(s.enableUdp, isTrue);
      // DNS default stays v2rayNG verbatim.
      expect(s.remoteDns, contains('cloudflare-dns.com'));
    });
  });

  test('name removal: owner name nowhere in lib', () {
    for (final e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      expect(
        e.readAsStringSync().contains('Rayan Vakili'),
        isFalse,
        reason: e.path,
      );
    }
  });
}
