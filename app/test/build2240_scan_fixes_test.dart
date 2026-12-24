/// Build 2240 — Android full-scan fixes (2026-12-24 scan,
/// 0B/3H/9M/8L on 2233). Pinned here:
/// - M6: allowInsecure import warning is uniform — the
///   synchronous importLinks path (cloud group / Senpai /
///   combine) journals it, and a pasted subscription BODY
///   (base64) surfaces it in the import report, like the
///   paste/QR link path already did.
/// - M5: teardown breadcrumbs are allowlisted by stage and
///   carry the error TYPE only, never its message.
/// - M7: the diagnostics-QR LAN payload is served no-store
///   + nosniff.
/// - L7: every Kotlin SharedPreferences store name is in
///   the inventory below AND excluded in both backup rule
///   files — a new store fails this test until inventoried.
/// - L4/L6/H2 source pins: exported components are exactly
///   the reviewed set; the gradle TODO is gone; the
///   packaged-manifest gate allowlists the Google surface.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/diagnostics.dart';
import 'package:firefox_vpn/xray/diagnostics_qr.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';

const _insecureLink =
    'anytls://secretpw@at.example.com:8443/'
    '?security=tls&sni=at.example.com&insecure=1#AT%20one';

String _read(String path) => File(path).readAsStringSync();

// The super call IS the behaviour: it bypasses flutter_test's
// 400-mock and returns a real client.
class _RealHttpOverrides extends HttpOverrides {
  @override
  // ignore: unnecessary_overrides
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('M6 allowInsecure warning uniformity', () {
    test('sync importLinks journals the warning', () {
      final c = XrayController();
      addTearDown(c.dispose);
      final added = c.importLinks(_insecureLink);
      expect(added, 1);
      expect(
        c.diagnostics.entries.any(
          (e) => e.source == 'import' && e.text.contains('allowInsecure'),
        ),
        isTrue,
        reason: 'sync import must not enable allowInsecure silently',
      );
    });

    test('pasted subscription body surfaces the warning', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      final body = base64Encode(utf8.encode(_insecureLink));
      final r = await c.importLinksAsync(body);
      expect(r.added, 1);
      expect(
        r.errors.any((e) => e.contains('allowInsecure')),
        isTrue,
        reason: 'body route must warn like the link route',
      );
    });

    test('secure import stays warning-free', () {
      final c = XrayController();
      addTearDown(c.dispose);
      c.importLinks(
        'vless://11111111-1111-1111-1111-111111111111'
        '@node.example.com:443?encryption=none&security=tls'
        '&type=ws#Node',
      );
      expect(
        c.diagnostics.entries.any((e) => e.text.contains('allowInsecure')),
        isFalse,
      );
    });
  });

  group('M5 teardown breadcrumbs', () {
    test('allowlisted stage, type only, no message leak', () {
      final note = teardownBreadcrumb2240(
        'helper-stop-verify',
        StateError('secret-token-at-10.0.0.1'),
      );
      expect(note, isNotNull);
      expect(note, contains('helper-stop-verify'));
      expect(note, contains('StateError'));
      expect(note, isNot(contains('secret-token')));
      expect(note, isNot(contains('10.0.0.1')));
    });

    test('free-text stage is refused', () {
      expect(
        teardownBreadcrumb2240('anything the caller wants', StateError('x')),
        isNull,
      );
    });
  });

  group('M7 diagnostics QR cleartext hardening', () {
    test('payload served no-store + nosniff, wrong path 404', () async {
      // flutter_test mocks HttpClient to 400; run this one
      // against a real loopback server.
      await HttpOverrides.runZoned(
        () async {
          final server = await startDiagnosticsQrServer(
            host: '127.0.0.1',
            payload: 'report-body',
          );
          addTearDown(server.close);
          final client = HttpClient();
          addTearDown(() => client.close(force: true));
          final req = await client.getUrl(Uri.parse(server.url));
          final resp = await req.close();
          expect(resp.statusCode, 200);
          expect(resp.headers.value('cache-control'), 'no-store');
          expect(resp.headers.value('x-content-type-options'), 'nosniff');
          await resp.drain<void>();
          final bad = await client.getUrl(
            Uri.parse(server.url.replaceAll(server.token, 'wrong')),
          );
          final badResp = await bad.close();
          expect(badResp.statusCode, 404);
          await badResp.drain<void>();
        },
        createHttpClient: (context) =>
            _RealHttpOverrides().createHttpClient(context),
      );
    });
  });

  group('L7 SharedPreferences inventory guard', () {
    const inventory = {
      'aether_register',
      'aether_slots',
      'app_locale_prefs',
      'arena_prefs',
      'cf_edge',
      'edge_gateway',
      'ember_autoconnect',
      'ember_intents',
      'ember_sensitive_clipboard',
      'ember_widget',
      'gozargah_panel',
      'group_manager_prefs',
      'masque_carrier',
      'masque_sni',
      'nat64_exit',
      'netra_panel',
      'nova_panel',
      'psiphon_strategy',
      'spider_panel',
      'vpn',
    };

    test('kotlin stores == inventory, all backup-excluded', () {
      final found = <String>{};
      final dir = Directory('android/app/src/main/kotlin');
      for (final f in dir.listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.kt')) continue;
        final src = f.readAsStringSync();
        for (final m in RegExp(
          r'''(?:PREFS|PREFS_NAME)\s*=\s*"([a-z0-9_]+)"''',
        ).allMatches(src)) {
          found.add(m.group(1)!);
        }
        for (final m in RegExp(
          r'''getSharedPreferences\(\s*"([a-z0-9_]+)"''',
        ).allMatches(src)) {
          found.add(m.group(1)!);
        }
        // PsiphonMethods passes the literal on its own line.
        if (src.contains('"psiphon_strategy"')) found.add('psiphon_strategy');
      }
      expect(
        found,
        inventory,
        reason:
            'a new SharedPreferences store must be inventoried '
            'here and backup-excluded (or vault-backed) first',
      );
      final backup = _read('android/app/src/main/res/xml/backup_rules.xml');
      final extraction = _read(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      );
      for (final name in inventory) {
        expect(backup, contains('path="$name.xml"'), reason: name);
        expect(extraction, contains('path="$name.xml"'), reason: name);
      }
    });
  });

  group('L4/L6/H2 source pins', () {
    test('exported components are exactly the reviewed set', () {
      final manifest = _read('android/app/src/main/AndroidManifest.xml');
      final exported = RegExp(
        r'android:name="([^"]+)"[^>]*?android:exported="true"',
        dotAll: true,
      ).allMatches(manifest).map((m) => m.group(1)).toSet();
      // Reviewed 2240: launcher activity + 2 icon aliases
      // (launcher-required), QuickTile (permission-guarded),
      // ConnectWidget (widget host), BootReceiver (protected
      // BOOT_COMPLETED broadcast). Nothing else may export
      // without a fresh review.
      expect(exported, {
        '.MainActivity',
        '.QuickTile',
        '.ConnectWidget',
        '.BootReceiver',
        '.IconDefault',
        '.IconCamo',
      });
      expect(manifest, contains('android:allowBackup="false"'));
    });

    test('gradle TODO noise gone', () {
      expect(
        _read('android/app/build.gradle.kts'),
        isNot(contains('TODO: Specify your own unique Application ID')),
      );
    });

    test('packaged gate allowlists the Google surface (H2)', () {
      final gate = _read('../scripts/check-packaged-manifest.py');
      expect(gate, contains('ALLOWED_GOOGLE_COMPONENTS'));
      expect(gate, contains('firebase_analytics_collection_enabled'));
      // Scanner init stays required — QR must not break.
      expect(gate, contains('MlKitInitProvider'));
    });

    test('PowerRing carries button semantics (L5)', () {
      final theme = _read('lib/ui/ember/ember_theme.dart');
      expect(theme, contains("label: on ? 'Disconnect' : 'Connect'"));
    });
  });
}
