/// Build 2208 round 4 lane B (security) — rescan 2208r3
/// findings LB8R3-1 (cross-origin 307/308 body re-send
/// refused) and LB8R3-2 (legacy raw-SSID startup scrub
/// over all per-network stores and their
/// .bak/.corrupt/.corrupt.1/.tmp siblings, damaged files
/// included). Behavioural: live loopback redirect
/// servers, on-disk store trees; source lock for the
/// startup wiring order. Device/CI proof NOT claimed.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firefox_vpn/cloudflare/cloudflare_http.dart';
import 'package:firefox_vpn/cloudflare/panel_config_fetch.dart';
import 'package:firefox_vpn/net/legacy_ssid_scrub.dart';
import 'package:firefox_vpn/net/network_key.dart';
import 'package:firefox_vpn/xray/provider_dns.dart';
import 'package:firefox_vpn/xray/sub_fetcher.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

const _ssid = 'HomeNetSentinel2208r4';
const _rawKey = 'wifi:$_ssid';
String get _hashedKey => persistedNetworkKey(_rawKey);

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
    } catch (_) {}
    try {
      await req.response.close();
    } catch (_) {}
  });
  return server;
}

void _redirect(HttpRequest req, String location, {int status = 307}) {
  req.response.statusCode = status;
  req.response.headers.set(HttpHeaders.locationHeader, location);
  req.response.contentLength = 0;
}

HttpClient _testClient() {
  final client = HttpClient();
  client.findProxy = (_) => 'DIRECT';
  client.badCertificateCallback = (cert, host, port) => true;
  return client;
}

Future<String> _bodyOf(HttpRequest req) async => utf8.decode(
  await req.fold<List<int>>([], (all, chunk) => all..addAll(chunk)),
  allowMalformed: true,
);

void main() {
  group('LB8R3-1 cross-origin 307/308 body re-send refused', () {
    test('panel login POST 307/308 to another origin refused '
        'pre-socket; password never reaches the target', () async {
      for (final status in [307, 308]) {
        var targetHits = 0;
        var bodyAtTarget = '';
        final other = await _serve((req) async {
          targetHits++;
          bodyAtTarget = await _bodyOf(req);
          req.response.write('{"success":true}');
        }, secure: true);
        addTearDown(() => other.close(force: true));
        final panel = await _serve((req) async {
          await req.drain<void>();
          _redirect(
            req,
            'https://127.0.0.1:${other.port}/login',
            status: status,
          );
        }, secure: true);
        addTearDown(() => panel.close(force: true));

        await expectLater(
          defaultPanelFetchHttp(
            'POST',
            Uri.parse('https://127.0.0.1:${panel.port}/login'),
            headers: {'Content-Type': 'application/json'},
            body: '{"password":"sentinel-r4"}',
            clientForTest: _testClient(),
          ),
          throwsA(
            isA<CheckedRedirectRefusal>()
                .having((e) => e.statusCode, 'statusCode', status)
                .having(
                  (e) => e.message,
                  'message',
                  contains('re-send this request'),
                ),
          ),
          reason: 'HTTP $status',
        );
        expect(targetHits, 0, reason: 'HTTP $status target never contacted');
        expect(bodyAtTarget, isNot(contains('sentinel-r4')));
      }
    });

    test('same-origin 307 re-sends the login body (donor shape '
        'kept); cross-origin 307 with no body still serves', () async {
      String? methodAtTarget;
      var bodyAtTarget = '';
      final panel = await _serve((req) async {
        final body = await _bodyOf(req);
        if (req.uri.path == '/login') {
          _redirect(req, '/login2');
        } else {
          methodAtTarget = req.method;
          bodyAtTarget = body;
          req.response.headers.add('set-cookie', 'session=abc; Path=/');
          req.response.write('{"success":true}');
        }
      }, secure: true);
      addTearDown(() => panel.close(force: true));

      final r = await defaultPanelFetchHttp(
        'POST',
        Uri.parse('https://127.0.0.1:${panel.port}/login'),
        headers: {'Content-Type': 'application/json'},
        body: '{"password":"sentinel-r4"}',
        clientForTest: _testClient(),
      );
      expect(r.status, 200);
      expect(methodAtTarget, 'POST');
      expect(bodyAtTarget, contains('sentinel-r4'));
      expect(r.setCookies, ['session=abc']);

      // No body to leak: a cross-origin 307 GET is the
      // round-3 shape and keeps serving (headers still
      // stripped by setCheckedRedirectHeaders).
      String? authAtTarget;
      final other = await _serve((req) {
        authAtTarget = req.headers.value('authorization');
        req.response.write('config-body');
      }, secure: true);
      addTearDown(() => other.close(force: true));
      final getter = await _serve((req) {
        _redirect(req, 'https://127.0.0.1:${other.port}/sub');
      }, secure: true);
      addTearDown(() => getter.close(force: true));
      final g = await defaultPanelFetchHttp(
        'GET',
        Uri.parse('https://127.0.0.1:${getter.port}/sub'),
        headers: {'Authorization': 'Bearer sentinel'},
        clientForTest: _testClient(),
      );
      expect(g.body, 'config-body');
      expect(authAtTarget, isNull);
    });

    test('same-origin hop then cross-origin 307: refused at '
        'the crossing hop', () async {
      var targetHits = 0;
      final other = await _serve((req) async {
        targetHits++;
        await req.drain<void>();
        req.response.write('{}');
      }, secure: true);
      addTearDown(() => other.close(force: true));
      final panel = await _serve((req) async {
        await req.drain<void>();
        if (req.uri.path == '/a') {
          _redirect(req, '/b');
        } else {
          _redirect(req, 'https://127.0.0.1:${other.port}/c');
        }
      }, secure: true);
      addTearDown(() => panel.close(force: true));

      await expectLater(
        defaultPanelFetchHttp(
          'POST',
          Uri.parse('https://127.0.0.1:${panel.port}/a'),
          body: 'password=sentinel-r4',
          clientForTest: _testClient(),
        ),
        throwsA(isA<CheckedRedirectRefusal>()),
      );
      expect(targetHits, 0);
    });

    test('Cloudflare upload + API POST 307 cross-origin refused; '
        'provider DoH 307 cross-origin yields no pin', () async {
      var targetHits = 0;
      final other = await _serve((req) async {
        targetHits++;
        await req.drain<void>();
        req.response.write('{"success":true}');
      }, secure: true);
      addTearDown(() => other.close(force: true));
      final api = await _serve((req) async {
        await req.drain<void>();
        _redirect(req, 'https://127.0.0.1:${other.port}/x');
      }, secure: true);
      addTearDown(() => api.close(force: true));
      final client = _testClient();
      addTearDown(() => client.close(force: true));
      final http = DartCloudflareHttp(client: client);
      final base = 'https://127.0.0.1:${api.port}';

      await expectLater(
        http.request('POST', Uri.parse('$base/create'), body: '{"a":1}'),
        throwsA(isA<CheckedRedirectRefusal>()),
      );
      await expectLater(
        http.uploadMultipart(
          Uri.parse('$base/upload'),
          headers: {'Authorization': 'Bearer sentinel'},
          metadataJson: '{"main_module":"worker.js"}',
          files: const [
            (
              filename: 'worker.js',
              contentType: 'application/javascript',
              content: 'export default {}',
            ),
          ],
        ),
        throwsA(isA<CheckedRedirectRefusal>()),
      );
      final answers = await resolveViaProviderDns(
        'node.example.com',
        '$base/dns-query',
        clientForTest: _testClient(),
      );
      expect(answers, isEmpty, reason: 'refused DoH hop yields no pin');
      expect(targetHits, 0, reason: 'no body ever reached the other origin');
    });
  });

  group('LB8R3-2 legacy SSID startup scrub', () {
    Future<Directory> tree() async {
      final dir = await Directory.systemTemp.createTemp('ember2208r4-');
      addTearDown(() => dir.delete(recursive: true));
      return dir;
    }

    Future<File> put(Directory root, String rel, String content) async {
      final f = File('${root.path}/$rel');
      await f.parent.create(recursive: true);
      await f.writeAsString(content);
      return f;
    }

    test('all stores + .bak/.corrupt/.corrupt.1/.tmp scrubbed '
        'without any feature load; shapes preserved', () async {
      final root = await tree();
      // dataDir is the core folder; stores live in its
      // parent (filesDir) except app-settings.
      final dataDir = '${root.path}/core';
      await Directory(dataDir).create(recursive: true);

      final docs = <String, String>{
        // The three lazy stores.
        'warp/learning.json': jsonEncode({
          'version': 1,
          'networks': [
            {
              'networkKey': _rawKey,
              'entries': [
                {'successes': 3},
              ],
            },
          ],
        }),
        'cfnet/strategy_store.json': jsonEncode({
          'v': 99, // foreign version: preserved, keys scrubbed
          'nets': {
            _rawKey: {
              'stats': {
                'identity|s1': {'s': 2},
              },
            },
          },
        }),
        'wg_endpoint_memory.json': jsonEncode({
          'winners': [
            {
              'endpoint': '1.2.3.4:443',
              'networkKey': _rawKey,
              'provenAtMs': 100,
            },
          ],
          'demotions': [
            {'endpoint': '5.6.7.8:443', 'networkKey': _rawKey, 'untilMs': 999},
          ],
        }),
        // Eager-load stores.
        'xray/state.json': jsonEncode({
          'schemaVersion': 1,
          'settings': {
            'lastProfileByNetwork': {_rawKey: 'profile-1'},
          },
          'profiles': [
            {'id': 'p1', 'name': 'keep-me'},
          ],
        }),
        'xray/stats.json': jsonEncode({
          'schemaVersion': 1,
          'delayHistory2159': {
            _rawKey: {
              'p1': [
                {'delayMs': 42},
              ],
            },
          },
        }),
        'psiphon/state.json': jsonEncode({
          'settings': {
            'lastMethodByNetwork': {_rawKey: 'method-1'},
          },
        }),
      };
      final files = <File>[];
      for (final e in docs.entries) {
        files.add(await put(root, e.key, e.value));
        for (final suffix in ['.bak', '.corrupt', '.corrupt.1', '.tmp']) {
          files.add(await put(root, '${e.key}$suffix', e.value));
        }
      }
      // App settings: main keeps its legacy trusted list
      // for the vault migration; siblings are cleared.
      final settingsMain = await put(
        root,
        'core/app-settings.json',
        jsonEncode({
          'trusted_ssids': [_ssid],
        }),
      );
      final settingsSiblings = [
        for (final suffix in ['.bak', '.corrupt', '.corrupt.1', '.tmp'])
          await put(
            root,
            'core/app-settings.json$suffix',
            jsonEncode({
              'trusted_ssids': [_ssid],
              'language': 'en',
            }),
          ),
      ];

      final scrubbed = await scrubLegacySsidStoresAtStartup(dataDir);
      // Each store's main-file rewrite rides its own
      // `.tmp` sibling (atomic write), consuming the
      // stranded legacy `.tmp` in the process — those
      // six are gone rather than rewritten, SSID and all.
      expect(scrubbed, files.length - docs.length + settingsSiblings.length);

      for (final f in files) {
        if (!await f.exists()) {
          expect(f.path, endsWith('.tmp'), reason: f.path);
          continue;
        }
        final text = await f.readAsString();
        expect(text.contains(_ssid), isFalse, reason: f.path);
        expect(text.contains(_hashedKey), isTrue, reason: f.path);
      }
      // Shapes preserved.
      final cfnet = jsonDecode(
        await File('${root.path}/cfnet/strategy_store.json').readAsString(),
      ) as Map;
      expect(cfnet['v'], 99, reason: 'foreign version preserved');
      expect(
        ((cfnet['nets'] as Map)[_hashedKey] as Map)['stats'],
        contains('identity|s1'),
      );
      final xray = jsonDecode(
        await File('${root.path}/xray/state.json').readAsString(),
      ) as Map;
      expect((xray['profiles'] as List).single['name'], 'keep-me');
      expect(
        ((xray['settings'] as Map)['lastProfileByNetwork'] as Map)[_hashedKey],
        'profile-1',
      );
      // Trusted list: main untouched, siblings cleared.
      expect((await settingsMain.readAsString()).contains(_ssid), isTrue);
      for (final f in settingsSiblings) {
        final doc = jsonDecode(await f.readAsString()) as Map;
        expect(doc['trusted_ssids'], isEmpty, reason: f.path);
        expect(doc['language'], 'en', reason: f.path);
      }

      // Idempotent: a second startup rewrites nothing.
      expect(await scrubLegacySsidStoresAtStartup(dataDir), 0);
    });

    test('raw + hashed collision merges, later leaf wins; '
        'mtime restored; clean file untouched', () async {
      final root = await tree();
      final cfnet = await put(
        root,
        'cfnet/strategy_store.json',
        jsonEncode({
          'v': 3,
          'nets': {
            _hashedKey: {
              'stats': {
                'identity|old': {'s': 1},
                'identity|shared': {'s': 1},
              },
            },
            _rawKey: {
              'stats': {
                'identity|new': {'s': 5},
                'identity|shared': {'s': 9},
              },
            },
          },
        }),
      );
      final old = DateTime(2020, 1, 2, 3, 4, 5);
      await cfnet.setLastModified(old);
      expect(await scrubLegacySsidFile(cfnet), isTrue);
      final doc = jsonDecode(await cfnet.readAsString()) as Map;
      final stats = ((doc['nets'] as Map)[_hashedKey] as Map)['stats'] as Map;
      expect(stats.keys, containsAll(['identity|old', 'identity|new']));
      expect((stats['identity|shared'] as Map)['s'], 9);
      expect(
        (await cfnet.stat()).modified.millisecondsSinceEpoch,
        old.millisecondsSinceEpoch,
        reason: 'freshness judgements see the original mtime',
      );

      // Already-hashed / coarse keys: no rewrite at all.
      final cleanText = jsonEncode({
        'v': 3,
        'nets': {
          _hashedKey: {'stats': <String, Object?>{}},
          'wifi': {'stats': <String, Object?>{}},
          'mobile:op': {'stats': <String, Object?>{}},
        },
      });
      final clean = await put(root, 'clean.json', cleanText);
      await clean.setLastModified(old);
      expect(await scrubLegacySsidFile(clean), isFalse);
      expect(await clean.readAsString(), cleanText);
      expect(
        (await clean.stat()).modified.millisecondsSinceEpoch,
        old.millisecondsSinceEpoch,
      );
    });

    test('damaged/truncated files: complete wifi tokens hash '
        'in place, other bytes preserved; mid-parse semantic '
        'damage scrubbed structurally', () async {
      final root = await tree();
      // Truncated mid-document, SSID needing JSON escapes.
      const trickySsid = 'Home "5G" \\ net';
      final damaged = await put(
        root,
        'warp/learning.json.corrupt',
        '{"version":1,"networks":[{"networkKey":'
            '${jsonEncode('wifi:$trickySsid')},"entries":[{"succ',
      );
      expect(await scrubLegacySsidFile(damaged), isTrue);
      final damagedText = await damaged.readAsString();
      expect(damagedText.contains(trickySsid), isFalse);
      expect(damagedText, contains(persistedNetworkKey('wifi:$trickySsid')));
      expect(damagedText, endsWith('"entries":[{"succ'));

      // Damaged cfnet in main (the round-3 left-as-found
      // shape) + a non-UTF8 byte elsewhere in the file.
      final cfnetDamaged = File('${root.path}/cfnet/strategy_store.json');
      await cfnetDamaged.parent.create(recursive: true);
      await cfnetDamaged.writeAsBytes([
        ...utf8.encode('{"v":3,"nets":{"$_rawKey":{"stats":{'),
        0xFF,
        ...utf8.encode('}}}}'),
      ]);
      expect(await scrubLegacySsidFile(cfnetDamaged), isTrue);
      final bytes = await cfnetDamaged.readAsBytes();
      expect(utf8.decode(bytes, allowMalformed: true).contains(_ssid), isFalse);
      expect(bytes, contains(0xFF), reason: 'damage bytes preserved');

      // Valid JSON, semantically damaged stats (round-3
      // mid-parse shape): document preserved, key hashed.
      final semantic = await put(
        root,
        'semantic.json',
        jsonEncode({
          'v': 3,
          'nets': {
            _rawKey: {'stats': <String, Object?>{}},
            'mobile:op': {
              'stats': {
                'identity|s1': {'s': 'not-a-number'},
              },
            },
          },
        }),
      );
      expect(await scrubLegacySsidFile(semantic), isTrue);
      final doc = jsonDecode(await semantic.readAsString()) as Map;
      expect((doc['nets'] as Map).length, 2);
      expect(jsonEncode(doc).contains(_ssid), isFalse);
    });

    test('missing/empty dataDir and missing files are no-ops; '
        'startup wiring awaited before settings load', () async {
      expect(await scrubLegacySsidStoresAtStartup(''), 0);
      final root = await tree();
      expect(
        await scrubLegacySsidStoresAtStartup('${root.path}/core'),
        0,
        reason: 'no store files yet',
      );
      final main = read('lib/main.dart');
      final scrubAt = main.indexOf(
        'await scrubLegacySsidStoresAtStartup(dataDir);',
      );
      final settingsAt = main.indexOf(
        'final settings = await AppSettings.load(dataDir);',
        scrubAt,
      );
      expect(scrubAt, greaterThanOrEqualTo(0));
      expect(settingsAt, greaterThan(scrubAt));
    });
  });
}
