/// Build 2208 round 2 lane B (security) — rescan 2208
/// findings LB8-1, LB8-2, LB8-3 + lane D F2. Behavioural
/// where the surface allows (live loopback redirect
/// servers for the three trusted fetchers, controller
/// vault/stats flow through a mocked Keystore channel,
/// pure key hashing); source locks for wiring that cannot
/// run on the host. Device/CI proof NOT claimed.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firefox_vpn/aether/wg_endpoint_memory.dart';
import 'package:firefox_vpn/cfnet/strategy_store.dart';
import 'package:firefox_vpn/cfnet/cf_model.dart';
import 'package:firefox_vpn/net/network_info.dart';
import 'package:firefox_vpn/openvpn/ovpn_link.dart';
import 'package:firefox_vpn/psiphon/psiphon_controller.dart';
import 'package:firefox_vpn/warp/warp_learning.dart';
import 'package:firefox_vpn/xray/dpi_remote.dart';
import 'package:firefox_vpn/xray/lantern_import.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/sub_fetcher.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

const _ssid = 'HomeNetSentinel2208';
const _exitIp = '203.0.113.55';

Future<HttpServer> _serve(
  FutureOr<void> Function(HttpRequest) handler, {
  bool secure = false,
}) async {
  final HttpServer server;
  if (secure) {
    final ctx = SecurityContext()
      ..useCertificateChain('test/fixtures/sub_tls_cert.pem')
      ..usePrivateKey('test/fixtures/sub_tls_key.pem');
    server = await HttpServer.bindSecure('127.0.0.1', 0, ctx);
  } else {
    server = await HttpServer.bind('127.0.0.1', 0);
  }
  server.listen((req) async {
    try {
      await handler(req);
    } catch (_) {
      // Client cancelled a discarded body (F2) — expected.
    }
    try {
      await req.response.close();
    } catch (_) {}
  });
  return server;
}

void _redirect(HttpRequest req, String location) {
  req.response.statusCode = 302;
  req.response.headers.set(HttpHeaders.locationHeader, location);
  req.response.contentLength = 0;
}

HttpClient _testClient() {
  final client = HttpClient();
  client.findProxy = (_) => 'DIRECT';
  client.badCertificateCallback = (cert, host, port) => true;
  return client;
}

void main() {
  // No TestWidgetsFlutterBinding for the fetcher groups:
  // they run real loopback servers (the lane-2 shape).
  // The controller group installs its own channel mock.

  group('LB8-1 trusted fetchers ride the checked redirect helper', () {
    test('ovpn: https->http downgrade refused pre-socket, '
        'https->https serves', () async {
      var plainHits = 0;
      final plain = await _serve((req) {
        plainHits++;
        req.response.write('client\nremote evil 1194\ndev tun\n');
      });
      addTearDown(() => plain.close(force: true));
      final secure = await _serve((req) {
        if (req.uri.path == '/down') {
          _redirect(req, 'http://127.0.0.1:${plain.port}/p.ovpn');
        } else if (req.uri.path == '/hop') {
          _redirect(req, '/p.ovpn');
        } else {
          req.response.write('client\nremote good 1194\ndev tun\n');
        }
      }, secure: true);
      addTearDown(() => secure.close(force: true));

      final down = await fetchOvpnProfileText(
        'https://127.0.0.1:${secure.port}/down',
        clientForTest: _testClient(),
      );
      expect(down, isNull);
      expect(plainHits, 0, reason: 'downgrade target never contacted');

      final ok = await fetchOvpnProfileText(
        'https://127.0.0.1:${secure.port}/hop',
        clientForTest: _testClient(),
      );
      expect(ok, contains('remote good'));
    });

    test('lantern import: downgrade refused in plain words, '
        'https->https serves the profile', () async {
      var plainHits = 0;
      final plain = await _serve((req) {
        plainHits++;
        req.response.write('{}');
      });
      addTearDown(() => plain.close(force: true));
      const config =
          '{"outbounds":[{"type":"shadowsocks","server":"198.51.100.9",'
          '"server_port":8388,"method":"aes-256-gcm",'
          '"password":"pw-sentinel"}]}';
      final secure = await _serve((req) {
        if (req.uri.queryParameters['token'] == 'down') {
          _redirect(req, 'http://127.0.0.1:${plain.port}/cfg');
        } else if (req.uri.queryParameters['token'] == 'hop') {
          _redirect(req, '/api/v1/connect-config?token=ok');
        } else {
          req.response.write(config);
        }
      }, secure: true);
      addTearDown(() => secure.close(force: true));

      LanternPrivateServerLink link(String token) => LanternPrivateServerLink(
        ip: '127.0.0.1',
        port: secure.port,
        token: token,
      );
      await expectLater(
        fetchLanternPrivateServerProfile(
          link('down'),
          clientForTest: _testClient(),
        ),
        throwsA(
          isA<LanternImportException>().having(
            (e) => e.message,
            'message',
            contains('plain http'),
          ),
        ),
      );
      expect(plainHits, 0);

      final profile = await fetchLanternPrivateServerProfile(
        link('hop'),
        clientForTest: _testClient(),
      );
      expect(profile.address, '198.51.100.9');
      expect(profile.uuidOrPassword, 'pw-sentinel');
    });

    test('dpi feed: downgrade refused in plain words, '
        'https->https serves', () async {
      var plainHits = 0;
      final plain = await _serve((req) {
        plainHits++;
        req.response.write('{"version":1,"strategies":[]}');
      });
      addTearDown(() => plain.close(force: true));
      final secure = await _serve((req) {
        if (req.uri.path == '/down') {
          _redirect(req, 'http://127.0.0.1:${plain.port}/feed.json');
        } else if (req.uri.path == '/hop') {
          _redirect(req, '/feed.json');
        } else {
          req.response.write('{"version":1,"strategies":[]}');
        }
      }, secure: true);
      addTearDown(() => secure.close(force: true));

      await expectLater(
        fetchDpiStrategyFeedBody(
          feedUrlForTest: 'https://127.0.0.1:${secure.port}/down',
          clientForTest: _testClient(),
        ),
        throwsA(
          isA<DpiStrategyFeedException>().having(
            (e) => e.message,
            'message',
            contains('plain http'),
          ),
        ),
      );
      expect(plainHits, 0);

      final body = await fetchDpiStrategyFeedBody(
        feedUrlForTest: 'https://127.0.0.1:${secure.port}/hop',
        clientForTest: _testClient(),
      );
      expect(body, contains('"strategies"'));
    });

    test('all three fetchers ride the helper, cleartext refused '
        '(source lock)', () {
      for (final path in [
        'lib/openvpn/ovpn_link.dart',
        'lib/xray/lantern_import.dart',
        'lib/xray/dpi_remote.dart',
      ]) {
        final src = read(path);
        expect(src, contains('openRedirectCheckedGet('), reason: path);
        expect(src, contains('allowCleartext: false'), reason: path);
        expect(src, isNot(contains('.getUrl(')), reason: path);
      }
    });
  });

  group('F2 discarded-body drain is byte-capped', () {
    test('a flooding redirect body is cancelled at the cap, '
        'not drained for the full timeout', () async {
      var chunksWritten = 0;
      final server = await _serve((req) async {
        req.response.statusCode = 302;
        req.response.headers.set(HttpHeaders.locationHeader, '/final');
        // Stream 64 KiB every 50 ms without end (well past
        // the cap) — a drain-to-completion would sit here
        // for the whole 5 s timeout.
        for (var i = 0; i < 200; i++) {
          req.response.add(List<int>.filled(64 * 1024, 65));
          chunksWritten++;
          await req.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      addTearDown(() => server.close(force: true));

      final client = _testClient();
      addTearDown(() => client.close(force: true));
      final req = await client.getUrl(
        Uri.parse('http://127.0.0.1:${server.port}/hop'),
      );
      req.followRedirects = false;
      final resp = await req.close();
      final clock = Stopwatch()..start();
      await drainDiscardedBodyBounded(resp);
      clock.stop();
      expect(clock.elapsed, lessThan(const Duration(seconds: 2)));
      expect(chunksWritten, lessThan(20));
    });

    test('a slow-drip discarded body still ends at the timeout', () async {
      final server = await _serve((req) async {
        req.response.write('x');
        await req.response.flush();
        await Future<void>.delayed(const Duration(seconds: 10));
      });
      addTearDown(() => server.close(force: true));
      final client = _testClient();
      addTearDown(() => client.close(force: true));
      final resp = await (await client.getUrl(
        Uri.parse('http://127.0.0.1:${server.port}/'),
      )).close();
      final clock = Stopwatch()..start();
      await drainDiscardedBodyBounded(
        resp,
        timeout: const Duration(milliseconds: 300),
      );
      clock.stop();
      expect(clock.elapsed, lessThan(const Duration(seconds: 2)));
    });
  });

  group('LB8-2 SSID network keys hashed everywhere they persist', () {
    test('pure key policy', () {
      final hashed = persistedNetworkKey('wifi:$_ssid');
      expect(hashed, matches(RegExp(r'^wifi:h:[0-9a-f]{64}$')));
      expect(hashed.contains(_ssid), isFalse);
      expect(persistedNetworkKey(hashed), hashed, reason: 'idempotent');
      expect(persistedNetworkKey('wifi'), 'wifi');
      expect(persistedNetworkKey('mobile:Irancell'), 'mobile:Irancell');
      expect(persistedNetworkKey('any'), 'any');
      expect(isPlaintextSsidNetworkKey('wifi:$_ssid'), isTrue);
      expect(isPlaintextSsidNetworkKey(hashed), isFalse);
      expect(isPlaintextSsidNetworkKey('wifi'), isFalse);
      final map = persistedNetworkKeyMap({'wifi:$_ssid': 'p1', 'wifi': 'p2'});
      expect(map.keys.any((k) => k.contains(_ssid)), isFalse);
      expect(map[hashed], 'p1');
    });

    test('psiphon winner keys: setter, lookup, decode, scrub', () {
      final s = PsiphonSettings();
      s.networkKey = 'wifi:$_ssid';
      expect(s.networkKey.contains(_ssid), isFalse);
      s.lastMethodByNetwork[s.networkKey] = 'D';
      expect(s.winnerFor('wifi:$_ssid'), 'D');
      final scrubbed = scrubPsiphonSettingsJson({
        'upstream': 'socks5://u:p@h:1',
        'lastMethodByNetwork': {'wifi:$_ssid': 'D'},
      });
      expect(jsonEncode(scrubbed).contains(_ssid), isFalse);
      final legacy = PsiphonSettings.fromJson({
        'lastMethodByNetwork': {'wifi:$_ssid': 'D'},
      });
      expect(legacy.winnerFor('wifi:$_ssid'), 'D');
      expect(
        legacy.lastMethodByNetwork.keys.any((k) => k.contains(_ssid)),
        isFalse,
      );
    });

    test(
      'warp learning: legacy raw key migrates, record stays hashed',
      () async {
        final legacy = jsonEncode({
          'version': 1,
          'networks': [
            {
              'networkKey': 'wifi:$_ssid',
              'entries': [
                {
                  'params': {
                    'engine': 'aether',
                    'noiseMode': '',
                    'protocol': 'masque',
                    'transport': 'h3',
                    'scan': '',
                    'ipVersion': '',
                  },
                  'successes': 3,
                  'failures': 0,
                  'lastWinMs': DateTime.now().millisecondsSinceEpoch,
                  'lastAttemptMs': DateTime.now().millisecondsSinceEpoch,
                },
              ],
            },
          ],
        });
        final store = MemoryWarpLearningStore(legacy);
        final book = WarpLearning(store: store);
        await book.load();
        expect(book.winnerFor('wifi:$_ssid', engine: 'aether'), isNotNull);
        await book.recordOutcome(
          'wifi:$_ssid',
          const WarpAttemptParams(engine: 'aether', protocol: 'wg'),
          success: true,
        );
        expect(store.value!.contains(_ssid), isFalse);
      },
    );

    test('wg endpoint memory: hashed by construction, legacy decodes', () {
      final mem = WgEndpointMemory.fromJson({
        'winners': [
          {
            'endpoint': '1.2.3.4:443',
            'networkKey': 'wifi:$_ssid',
            'provenAtMs': 100,
          },
        ],
        'demotions': <Object?>[],
      });
      expect(mem.winnerFor('wifi:$_ssid', 200), '1.2.3.4:443');
      expect(jsonEncode(mem.toJson()).contains(_ssid), isFalse);
      mem.recordProof('5.6.7.8:443', 'wifi:$_ssid', 300);
      expect(jsonEncode(mem.toJson()).contains(_ssid), isFalse);
      expect(mem.winnerFor('wifi:$_ssid', 400), '5.6.7.8:443');
    });

    test(
      'cfnet strategy store: legacy nets hash, record stays hashed',
      () async {
        final dir = await Directory.systemTemp.createTemp('ember2208r2-');
        addTearDown(() => dir.delete(recursive: true));
        final file = File('${dir.path}/strategy_store.json');
        await file.writeAsString(
          jsonEncode({
            'v': 3,
            'nets': {
              'wifi:$_ssid': {'stats': <String, Object?>{}},
            },
          }),
        );
        final store = StrategyStore(file: Future.value(file));
        await store.record(
          'wifi:$_ssid',
          CfStage.identity,
          's1',
          ok: true,
          latencyMs: 10,
        );
        final disk = await file.readAsString();
        expect(disk.contains(_ssid), isFalse);
      },
    );
  });

  group('LB8-2/LB8-3 controller: state, backup, stats, vault', () {
    late Directory tempDir;
    late Map<String, String> vault;

    File stateFile() => File('${tempDir.path}/xray/state.json');
    File statsFile() => File('${tempDir.path}/xray/stats.json');

    Profile profile(String id) => Profile(
      id: id,
      name: id,
      protocol: Protocol.vless,
      address: 'node.example.com',
      port: 443,
      uuidOrPassword: '11111111-2222-3333-4444-555555555555',
      security: 'tls',
    );

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      tempDir = await Directory.systemTemp.createTemp('ember2208r2-');
      vault = {};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            switch (call.method) {
              case 'dataDir':
                return '${tempDir.path}/core';
              case 'secretStore':
                final args = call.arguments as Map;
                vault[args['key'] as String] = args['value'] as String;
                return true;
              case 'secretLoad':
                final args = call.arguments as Map;
                return vault[args['key'] as String];
              case 'secretDelete':
                final args = call.arguments as Map;
                vault.remove(args['key'] as String);
                return null;
              default:
                return null;
            }
          });
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), null);
      for (var i = 0; i < 10; i++) {
        try {
          await tempDir.delete(recursive: true);
          break;
        } on FileSystemException {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
    });

    Future<void> seedLegacy({required bool statsFresh}) async {
      await stateFile().parent.create(recursive: true);
      final settings = XraySettings()
        ..lastProfileByNetwork = {'wifi:$_ssid': 'p1', 'wifi': 'p2'};
      await stateFile().writeAsString(
        jsonEncode({
          'schemaVersion': 1,
          'profiles': [profile('p1').toJson(), profile('p2').toJson()],
          'subscriptions': <Object?>[],
          'settings': settings.toJson(),
          'warpProfile': WarpProfile().toJson(),
          'selectedProfileId': 'p2',
        }),
      );
      await statsFile().writeAsString(
        jsonEncode({
          'schemaVersion': 1,
          'profiles': {
            'p1': {
              'delayMs': 42,
              'delayFailed': false,
              'delayStage': 'core',
              'totalDown': 0,
              'totalUp': 0,
              'statsUpdatedMs': 1,
              'exitIp': _exitIp,
              'exitCountryCode': 'NL',
            },
          },
          'delayHistory2159': {
            'wifi:$_ssid': {
              'p1': [
                {'delayMs': 42, 'failed': false, 'stage': 'core', 'atMs': 1},
              ],
            },
          },
        }),
      );
      final now = DateTime.now();
      await stateFile().setLastModified(
        statsFresh ? now.subtract(const Duration(minutes: 5)) : now,
      );
      await statsFile().setLastModified(
        statsFresh ? now : now.subtract(const Duration(minutes: 5)),
      );
    }

    Future<void> settleDispose(XrayController c) async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      c.dispose();
    }

    test('legacy SSID + sidecar exit migrate: hashed keys, '
        'exit vaulted, nothing plaintext on disk or in backup', () async {
      await seedLegacy(statsFresh: true);
      final c = XrayController();
      await c.load();

      // Winner memory hashed in memory, still keyed by the
      // raw identity the shell hands in.
      expect(
        c.settings.lastProfileByNetwork.keys.any((k) => k.contains(_ssid)),
        isFalse,
      );
      expect(c.preselectForNetwork('wifi:$_ssid'), isTrue);
      expect(c.selectedProfileId, 'p1');

      // Legacy sidecar exit adopted and vaulted by the
      // migration save; sidecar scrubbed in place.
      final p1 = c.profiles.firstWhere((p) => p.id == 'p1');
      expect(p1.exitIp, _exitIp);
      expect(p1.exitCountryCode, 'NL');
      final blob = jsonDecode(vault[profileSecretsVaultKey('p1')]!) as Map;
      expect(blob['exitIp'], _exitIp);

      final disk = await stateFile().readAsString();
      expect(disk.contains(_ssid), isFalse);
      expect(disk.contains(_exitIp), isFalse);
      final stats = await statsFile().readAsString();
      expect(stats.contains(_ssid), isFalse);
      expect(stats.contains(_exitIp), isFalse);
      expect(stats.contains('exitIp'), isFalse);
      expect(stats.contains(persistedNetworkKey('wifi:$_ssid')), isTrue);

      final backup = await c.exportBackup();
      expect(backup, isNotNull);
      expect(backup!.contains(_ssid), isFalse);
      expect(backup.contains(_exitIp), isFalse);
      await settleDispose(c);

      // Next load: exit rehydrates from the vault alone.
      final c2 = XrayController();
      await c2.load();
      final p1b = c2.profiles.firstWhere((p) => p.id == 'p1');
      expect(p1b.exitIp, _exitIp);
      expect(p1b.exitCountryCode, 'NL');
      await settleDispose(c2);
    });

    test('stale legacy sidecar is scrubbed in place, '
        'exit not adopted over newer state', () async {
      await seedLegacy(statsFresh: false);
      final before = (await statsFile().stat()).modified;
      final c = XrayController();
      await c.load();
      final stats = await statsFile().readAsString();
      expect(stats.contains(_ssid), isFalse);
      expect(stats.contains(_exitIp), isFalse);
      // Freshness preserved: the scrub must not make a
      // stale sidecar look newer than state.json.
      final after = (await statsFile().stat()).modified;
      expect(after.difference(before).inSeconds.abs(), lessThan(2));
      final p1 = c.profiles.firstWhere((p) => p.id == 'p1');
      expect(p1.exitIp, isEmpty);
      await settleDispose(c);
    });

    test('legacy backup SSID keys hash on restore', () async {
      await seedLegacy(statsFresh: true);
      final c = XrayController();
      await c.load();
      final settings = XraySettings()
        ..lastProfileByNetwork = {'wifi:OtherNetSentinel': 'p1'};
      final legacyBackup = jsonEncode({
        'schemaVersion': 1,
        'profiles': [profile('p1').toJson()],
        'subscriptions': <Object?>[],
        'settings': settings.toJson(),
        'warpProfile': WarpProfile().toJson(),
        'selectedProfileId': 'p1',
      });
      final result = await c.importBackup(legacyBackup);
      expect(result, isNotNull);
      expect(
        c.settings.lastProfileByNetwork.keys.any(
          (k) => k.contains('OtherNetSentinel'),
        ),
        isFalse,
      );
      final disk = await stateFile().readAsString();
      expect(disk.contains('OtherNetSentinel'), isFalse);
      await settleDispose(c);
    });

    test('every vaulted profile field rehydrates (source lock)', () {
      final ctrl = read('lib/xray/xray_controller.dart');
      for (final field in profileSecretFields) {
        expect(
          RegExp("pick\\(\\s*'$field'").hasMatch(ctrl),
          isTrue,
          reason: field,
        );
      }
      // The sidecar document carries no exit identity.
      expect(ctrl, isNot(contains("'exitIp': p.exitIp")));
      expect(ctrl, isNot(contains("'exitCountryCode': p.exitCountryCode")));
    });
  });
}
