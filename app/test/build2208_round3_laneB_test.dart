/// Build 2208 round 3 lane B (security) — rescan 2208r2
/// findings LB8R2-1 (provider DoH + panel fetch redirect
/// checked) and LB8R2-2 (legacy SSID migration rewrite on
/// load in the WARP learning / cfnet strategy / WG endpoint
/// memory stores). Behavioural where the surface allows
/// (live loopback redirect servers, on-disk store files);
/// source lock for the WG controller wiring, whose load
/// only runs inside a connect. Device/CI proof NOT claimed.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firefox_vpn/aether/wg_endpoint_memory.dart';
import 'package:firefox_vpn/cfnet/cf_model.dart';
import 'package:firefox_vpn/cfnet/strategy_store.dart';
import 'package:firefox_vpn/cloudflare/cloudflare_http.dart';
import 'package:firefox_vpn/cloudflare/panel_config_fetch.dart';
import 'package:firefox_vpn/net/network_key.dart';
import 'package:firefox_vpn/warp/warp_learning.dart';
import 'package:firefox_vpn/xray/provider_dns.dart';
import 'package:firefox_vpn/xray/sub_fetcher.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

const _ssid = 'HomeNetSentinel2208r3';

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
      // Client cancelled a discarded body — expected.
    }
    try {
      await req.response.close();
    } catch (_) {}
  });
  return server;
}

void _redirect(HttpRequest req, String location, {int status = 302}) {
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

/// A DoH answer to the query in [query]: QR set, one
/// A/AAAA answer matching the question's type.
List<int> _dnsAnswer(List<int> query) {
  final qtype = (query[query.length - 4] << 8) | query[query.length - 3];
  final bytes = Uint8List.fromList(query);
  bytes[2] |= 0x80; // QR
  bytes[3] = 0x80; // RA, rcode 0
  bytes[6] = 0;
  bytes[7] = 1; // ANCOUNT
  final answer = BytesBuilder()
    ..add(bytes)
    ..add([0xC0, 0x0C, qtype >> 8, qtype & 0xFF, 0, 1, 0, 0, 0, 60]);
  if (qtype == 28) {
    answer
      ..add([0, 16])
      ..add(InternetAddress('2001:db8::7').rawAddress);
  } else {
    answer..add([0, 4, 203, 0, 113, 7]);
  }
  return answer.toBytes();
}

void main() {
  group('LB8R2-1 provider DoH rides the checked redirect helper', () {
    test('https->http downgrade refused pre-socket, no pin; '
        '307 https->https re-sends the query and pins', () async {
      var plainHits = 0;
      final plain = await _serve((req) {
        plainHits++;
        req.response.write('poisoned');
      });
      addTearDown(() => plain.close(force: true));
      final secure = await _serve((req) async {
        final body = await req.fold<List<int>>(
          [],
          (all, chunk) => all..addAll(chunk),
        );
        if (req.uri.path == '/down') {
          _redirect(req, 'http://127.0.0.1:${plain.port}/dns-query');
        } else if (req.uri.path == '/hop') {
          _redirect(req, '/dns2', status: 307);
        } else {
          req.response.headers.contentType = ContentType(
            'application',
            'dns-message',
          );
          req.response.add(_dnsAnswer(body));
        }
      }, secure: true);
      addTearDown(() => secure.close(force: true));

      final down = await resolveViaProviderDns(
        'node.example.com',
        'https://127.0.0.1:${secure.port}/down',
        clientForTest: _testClient(),
      );
      expect(down, isEmpty, reason: 'downgrade yields no pin');
      expect(plainHits, 0, reason: 'downgrade target never contacted');

      final ok = await resolveViaProviderDns(
        'node.example.com',
        'https://127.0.0.1:${secure.port}/hop',
        clientForTest: _testClient(),
      );
      expect(ok, contains('203.0.113.7'));
      expect(ok, contains('2001:db8:0:0:0:0:0:7'));
    });

    test('302 converting the POST to a bodyless GET is refused', () async {
      var targetHits = 0;
      final secure = await _serve((req) async {
        await req.drain<void>();
        if (req.uri.path == '/dns-query') {
          _redirect(req, '/dns2');
        } else {
          targetHits++;
          req.response.write('should not serve');
        }
      }, secure: true);
      addTearDown(() => secure.close(force: true));

      final answers = await resolveViaProviderDns(
        'node.example.com',
        'https://127.0.0.1:${secure.port}/dns-query',
        clientForTest: _testClient(),
      );
      expect(answers, isEmpty);
      expect(targetHits, 0);
    });
  });

  group('LB8R2-1 panel fetch rides the checked redirect helper', () {
    test('https->http downgrade refused pre-socket in plain words', () async {
      var plainHits = 0;
      final plain = await _serve((req) {
        plainHits++;
        req.response.write('{"uuid":"poisoned"}');
      });
      addTearDown(() => plain.close(force: true));
      final secure = await _serve((req) {
        _redirect(req, 'http://127.0.0.1:${plain.port}/admin/config.json');
      }, secure: true);
      addTearDown(() => secure.close(force: true));

      await expectLater(
        defaultPanelFetchHttp(
          'GET',
          Uri.parse('https://127.0.0.1:${secure.port}/admin/config.json'),
          headers: {'Cookie': 'session=sentinel'},
          clientForTest: _testClient(),
        ),
        throwsA(
          isA<CheckedRedirectRefusal>().having(
            (e) => e.message,
            'message',
            contains('plain http'),
          ),
        ),
      );
      expect(plainHits, 0);
    });

    test('same-origin https hop serves, credentials ride, '
        'final Set-Cookie kept', () async {
      String? authAtTarget;
      final secure = await _serve((req) {
        if (req.uri.path == '/api/users') {
          _redirect(req, '/api/users/');
        } else {
          authAtTarget = req.headers.value('authorization');
          req.response.headers.add('set-cookie', 'session=abc; Path=/');
          req.response.write('{"users":[]}');
        }
      }, secure: true);
      addTearDown(() => secure.close(force: true));

      final r = await defaultPanelFetchHttp(
        'GET',
        Uri.parse('https://127.0.0.1:${secure.port}/api/users'),
        headers: {'Authorization': 'Bearer sentinel'},
        clientForTest: _testClient(),
      );
      expect(r.status, 200);
      expect(r.body, contains('"users"'));
      expect(authAtTarget, 'Bearer sentinel');
      expect(r.setCookies, ['session=abc']);
    });

    test('cross-origin https hop serves without credential headers', () async {
      String? authAtTarget;
      String? cookieAtTarget;
      String? acceptAtTarget;
      final other = await _serve((req) {
        authAtTarget = req.headers.value('authorization');
        cookieAtTarget = req.headers.value('cookie');
        acceptAtTarget = req.headers.value('accept');
        req.response.write('config-body');
      }, secure: true);
      addTearDown(() => other.close(force: true));
      final secure = await _serve((req) {
        _redirect(req, 'https://127.0.0.1:${other.port}/sub');
      }, secure: true);
      addTearDown(() => secure.close(force: true));

      final r = await defaultPanelFetchHttp(
        'GET',
        Uri.parse('https://127.0.0.1:${secure.port}/sub'),
        headers: {
          'Authorization': 'Bearer sentinel',
          'Cookie': 'session=sentinel',
          'Accept': 'application/json',
        },
        clientForTest: _testClient(),
      );
      expect(r.body, 'config-body');
      expect(
        authAtTarget,
        isNull,
        reason: 'Authorization never rides cross-origin',
      );
      expect(cookieAtTarget, isNull, reason: 'Cookie never rides cross-origin');
      expect(acceptAtTarget, 'application/json');
    });

    test('login POST 302 converts to GET (donor OkHttp shape)', () async {
      String? methodAtTarget;
      var bodyAtTarget = 'unset';
      final secure = await _serve((req) async {
        final body = await req.fold<List<int>>(
          [],
          (all, chunk) => all..addAll(chunk),
        );
        if (req.uri.path == '/login') {
          _redirect(req, '/home');
        } else {
          methodAtTarget = req.method;
          bodyAtTarget = utf8.decode(body);
          req.response.headers.add('set-cookie', 'session=xyz; Path=/');
          req.response.write('{"success":true}');
        }
      }, secure: true);
      addTearDown(() => secure.close(force: true));

      final r = await defaultPanelFetchHttp(
        'POST',
        Uri.parse('https://127.0.0.1:${secure.port}/login'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: 'password=sentinel',
        clientForTest: _testClient(),
      );
      expect(r.status, 200);
      expect(methodAtTarget, 'GET');
      expect(bodyAtTarget, isEmpty, reason: 'the password body is not re-sent');
      expect(r.setCookies, ['session=xyz']);
    });
  });

  group('LB8R2-1 Cloudflare/deployer HTTP rides the checked helper', () {
    test('downgrade refused pre-socket; https hop serves; '
        'POST 302 refused rather than becoming a GET', () async {
      var plainHits = 0;
      var postTargetHits = 0;
      final plain = await _serve((req) {
        plainHits++;
        req.response.write('poisoned');
      });
      addTearDown(() => plain.close(force: true));
      final secure = await _serve((req) async {
        await req.drain<void>();
        switch (req.uri.path) {
          case '/down':
            _redirect(req, 'http://127.0.0.1:${plain.port}/x');
          case '/hop':
            _redirect(req, '/ok');
          case '/create':
            _redirect(req, '/created');
          case '/created':
            postTargetHits++;
            req.response.write('{"success":true}');
          default:
            req.response.write('{"success":true}');
        }
      }, secure: true);
      addTearDown(() => secure.close(force: true));
      final client = _testClient();
      addTearDown(() => client.close(force: true));
      final http = DartCloudflareHttp(client: client);
      final base = 'https://127.0.0.1:${secure.port}';

      await expectLater(
        http.request('GET', Uri.parse('$base/down')),
        throwsA(isA<CheckedRedirectRefusal>()),
      );
      expect(plainHits, 0);

      final ok = await http.request('GET', Uri.parse('$base/hop'));
      expect(ok.status, 200);
      expect(ok.body, contains('"success"'));

      await expectLater(
        http.request('POST', Uri.parse('$base/create'), body: '{}'),
        throwsA(
          isA<CheckedRedirectRefusal>().having(
            (e) => e.message,
            'message',
            contains('turn this POST into a GET'),
          ),
        ),
      );
      expect(postTargetHits, 0);
    });

    test('upload: 307 re-sends PUT + body; 302 refused', () async {
      String? methodAtTarget;
      var bodyAtTarget = '';
      var refusedTargetHits = 0;
      final secure = await _serve((req) async {
        final body = await req.fold<List<int>>(
          [],
          (all, chunk) => all..addAll(chunk),
        );
        switch (req.uri.path) {
          case '/upload307':
            _redirect(req, '/put', status: 307);
          case '/upload302':
            _redirect(req, '/put302');
          case '/put302':
            refusedTargetHits++;
            req.response.write('{}');
          default:
            methodAtTarget = req.method;
            bodyAtTarget = utf8.decode(body, allowMalformed: true);
            req.response.write('{"success":true}');
        }
      }, secure: true);
      addTearDown(() => secure.close(force: true));
      final client = _testClient();
      addTearDown(() => client.close(force: true));
      final http = DartCloudflareHttp(client: client);
      final base = 'https://127.0.0.1:${secure.port}';

      final ok = await http.uploadMultipart(
        Uri.parse('$base/upload307'),
        headers: {'Authorization': 'Bearer sentinel'},
        metadataJson: '{"main_module":"worker.js"}',
        files: [
          (
            filename: 'worker.js',
            contentType: 'application/javascript',
            content: 'export default {}',
          ),
        ],
      );
      expect(ok.status, 200);
      expect(methodAtTarget, 'PUT');
      expect(bodyAtTarget, contains('main_module'));

      await expectLater(
        http.uploadMultipart(
          Uri.parse('$base/upload302'),
          headers: {'Authorization': 'Bearer sentinel'},
          metadataJson: '{}',
          files: const [],
        ),
        throwsA(isA<CheckedRedirectRefusal>()),
      );
      expect(refusedTargetHits, 0);
    });

    test('all three transports ride the helper, cleartext refused '
        '(source lock)', () {
      for (final path in [
        'lib/xray/provider_dns.dart',
        'lib/cloudflare/panel_config_fetch.dart',
        'lib/cloudflare/cloudflare_http.dart',
      ]) {
        final src = read(path);
        expect(src, contains('openRedirectCheckedRequest('), reason: path);
        expect(src, contains('allowCleartext: false'), reason: path);
        expect(src, isNot(contains('.openUrl(')), reason: path);
        expect(src, isNot(contains('.postUrl(')), reason: path);
        expect(src, isNot(contains('.getUrl(')), reason: path);
      }
    });
  });

  group('LB8R2-2 legacy SSID migration rewrite on load', () {
    test('warp learning: load alone rewrites the file hashed; '
        'already-hashed load does not rewrite', () async {
      Map<String, dynamic> doc(String key) => {
        'version': 1,
        'networks': [
          {
            'networkKey': key,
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
      };
      final store = MemoryWarpLearningStore(jsonEncode(doc('wifi:$_ssid')));
      final book = WarpLearning(store: store);
      await book.load();
      // No recordOutcome: the load itself rewrote the store.
      expect(store.value!.contains(_ssid), isFalse);
      expect(store.value, contains(persistedNetworkKey('wifi:$_ssid')));
      expect(book.winnerFor('wifi:$_ssid', engine: 'aether'), isNotNull);

      final hashed = jsonEncode(doc(persistedNetworkKey('wifi:$_ssid')));
      final store2 = MemoryWarpLearningStore(hashed);
      await WarpLearning(store: store2).load();
      expect(store2.value, hashed, reason: 'no migration, no rewrite');
    });

    test('cfnet strategy store: load rewrites main + scrubs .bak; '
        'version-mismatched doc scrubbed in place, version kept', () async {
      final dir = await Directory.systemTemp.createTemp('ember2208r3-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/strategy_store.json');
      final bak = File('${file.path}.bak');
      String doc(int v) => jsonEncode({
        'v': v,
        'nets': {
          'wifi:$_ssid': {'stats': <String, Object?>{}},
        },
      });
      await file.writeAsString(doc(cfStrategyEngineVersion));
      await bak.writeAsString(doc(cfStrategyEngineVersion));

      final store = StrategyStore(file: Future.value(file));
      // A read-path call loads the store; no record happens.
      await store.score(
        'wifi:$_ssid',
        CfStage.identity,
        CfStrategy(
          id: 's1',
          name: 's1',
          stages: const {CfStage.identity},
          layer: CfLayer.control,
          prior: 0.5,
          cost: 1,
          timeoutMs: 1000,
          retries: 1,
          route: const RouteSpec(AddressSource.currentTunnel),
        ),
      );
      expect((await file.readAsString()).contains(_ssid), isFalse);
      expect((await bak.readAsString()).contains(_ssid), isFalse);

      // A foreign-version document is not loaded or wiped,
      // but its raw SSID still leaves disk.
      final foreign = File('${dir.path}/foreign.json');
      await foreign.writeAsString(doc(99));
      final store2 = StrategyStore(file: Future.value(foreign));
      await store2.score(
        'wifi:$_ssid',
        CfStage.identity,
        CfStrategy(
          id: 's1',
          name: 's1',
          stages: const {CfStage.identity},
          layer: CfLayer.control,
          prior: 0.5,
          cost: 1,
          timeoutMs: 1000,
          retries: 1,
          route: const RouteSpec(AddressSource.currentTunnel),
        ),
      );
      final scrubbed = jsonDecode(await foreign.readAsString()) as Map;
      expect(scrubbed['v'], 99, reason: 'foreign version preserved');
      expect(jsonEncode(scrubbed).contains(_ssid), isFalse);
    });

    test('cfnet: .bak-only legacy store migrates to main and '
        'the .bak is scrubbed', () async {
      final dir = await Directory.systemTemp.createTemp('ember2208r3-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/strategy_store.json');
      final bak = File('${file.path}.bak');
      await bak.writeAsString(
        jsonEncode({
          'v': cfStrategyEngineVersion,
          'nets': {
            'wifi:$_ssid': {'stats': <String, Object?>{}},
          },
        }),
      );
      final store = StrategyStore(file: Future.value(file));
      await store.score(
        'wifi:$_ssid',
        CfStage.identity,
        CfStrategy(
          id: 's1',
          name: 's1',
          stages: const {CfStage.identity},
          layer: CfLayer.control,
          prior: 0.5,
          cost: 1,
          timeoutMs: 1000,
          retries: 1,
          route: const RouteSpec(AddressSource.currentTunnel),
        ),
      );
      expect(await file.exists(), isTrue);
      expect((await file.readAsString()).contains(_ssid), isFalse);
      expect((await bak.readAsString()).contains(_ssid), isFalse);
    });

    test('cfnet: mid-parse failure scrubs in place, never '
        'wipes the store with the empty book', () async {
      final dir = await Directory.systemTemp.createTemp('ember2208r3-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/strategy_store.json');
      await file.writeAsString(
        jsonEncode({
          'v': cfStrategyEngineVersion,
          'nets': {
            'wifi:$_ssid': {'stats': <String, Object?>{}},
            'mobile:op': {
              'stats': {
                'identity|s1': {'s': 'not-a-number'},
              },
            },
          },
        }),
      );
      final store = StrategyStore(file: Future.value(file));
      await store.score(
        'wifi:$_ssid',
        CfStage.identity,
        CfStrategy(
          id: 's1',
          name: 's1',
          stages: const {CfStage.identity},
          layer: CfLayer.control,
          prior: 0.5,
          cost: 1,
          timeoutMs: 1000,
          retries: 1,
          route: const RouteSpec(AddressSource.currentTunnel),
        ),
      );
      final doc = jsonDecode(await file.readAsString()) as Map;
      final nets = doc['nets'] as Map;
      expect(nets.length, 2, reason: 'document preserved, not wiped');
      expect(jsonEncode(doc).contains(_ssid), isFalse);
    });

    test('wg endpoint memory: legacy decode flags migration; '
        'controller rewrites on load (source lock)', () {
      final legacy = WgEndpointMemory.fromJson({
        'winners': [
          {
            'endpoint': '1.2.3.4:443',
            'networkKey': 'wifi:$_ssid',
            'provenAtMs': 100,
          },
        ],
        'demotions': <Object?>[],
      });
      expect(legacy.migratedLegacyKeys, isTrue);
      expect(jsonEncode(legacy.toJson()).contains(_ssid), isFalse);
      expect(legacy.winnerFor('wifi:$_ssid', 200), '1.2.3.4:443');

      final hashed = WgEndpointMemory.fromJson(legacy.toJson());
      expect(hashed.migratedLegacyKeys, isFalse);

      final demotionOnly = WgEndpointMemory.fromJson({
        'winners': <Object?>[],
        'demotions': [
          {
            'endpoint': '1.2.3.4:443',
            'networkKey': 'wifi:$_ssid',
            'untilMs': 999,
          },
        ],
      });
      expect(demotionOnly.migratedLegacyKeys, isTrue);

      // The controller's load only runs inside a connect,
      // so the rewrite wiring is locked at source: the
      // flag is checked in _loadWgMemory and saves there.
      final ctrl = read('lib/aether/aether_controller.dart');
      final loadStart = ctrl.indexOf('Future<void> _loadWgMemory()');
      final loadEnd = ctrl.indexOf('Future<void> _saveWgMemory()');
      expect(loadStart, greaterThanOrEqualTo(0));
      final loadBody = ctrl.substring(loadStart, loadEnd);
      expect(loadBody, contains('migratedLegacyKeys'));
      expect(loadBody, contains('await _saveWgMemory()'));
    });
  });
}
