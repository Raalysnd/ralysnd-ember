/// Build 2209 lane A — rescan 2208 (2026-12-18) lane A
/// LA-1 (URnetwork proof inheritance across a
/// stop-then-start reconnect) and LA-2 (DNSCrypt stop
/// strict confirmation). Behavioural where the surface
/// allows (UR connect-over-running, DnsCryptPlatform
/// stop verdicts); source locks for the native handler
/// and the _sessionDnsCrypt marker sites, which have no
/// test seam. Device proof NOT claimed.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/urnetwork/ur_engine_controller.dart';
import 'package:firefox_vpn/urnetwork/urnetwork_client.dart';
import 'package:firefox_vpn/xray/sidecar_platform.dart';

String read(String path) => File(path).readAsStringSync();
const _kt = 'android/app/src/main/kotlin/com/ralysnd/ember';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LA-1 UR proof never inherits across sessions', () {
    late Directory tempDir;
    late Map<String, String> vault;
    late Map<String, Object?> stateMap;
    late UrEngineController controller;
    final account = UrAccount(id: 'u1x0', label: 'Main');

    String fixtureJwt() {
      String b64(Object? json) =>
          base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
      final exp =
          DateTime.now().millisecondsSinceEpoch ~/ 1000 + 30 * 24 * 3600;
      return '${b64({'alg': 'none'})}.${b64({'exp': exp})}.sig';
    }

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('ember2209a-');
      vault = {urNetworkVaultKey(account.id): 'urn_fixture'};
      // A live, proven previous session. No counter keys:
      // the LA-1 worse arm, where the connect proof block
      // never runs and inherited proof stood all session.
      stateMap = {
        'available': true,
        'running': true,
        'connected': true,
        'stage': 'up',
        'reqName': 'Germany',
        'reqCode': 'DE',
      };
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            switch (call.method) {
              case 'dataDir':
                return '${tempDir.path}/core';
              case 'urState':
                return stateMap;
              case 'urSetOn':
                final args = call.arguments as Map;
                stateMap = {
                  'available': true,
                  'running': true,
                  'connected': true,
                  'stage': 'up',
                  'reqName': args['locationName'] ?? '',
                  'reqCode': args['locationCode'] ?? '',
                };
                return null;
              case 'urStop':
                stateMap = {'available': true, 'running': false};
                return null;
              default:
                return null;
            }
          });
      controller = UrEngineController();
      controller.accountsProvider = () => [account];
      controller.clientFactory = (_) => UrNetworkClient(
        apiKey: 'urn_fixture',
        transport: (method, uri, {headers = const {}, jsonBody}) async {
          if (uri.path == '/network/auth-client') {
            return UrHttpResponse(
              200,
              jsonEncode({
                'by_client_jwt': fixtureJwt(),
                'client_id': 'client-1',
              }),
            );
          }
          return UrHttpResponse(200, '{}');
        },
      );
      controller.secretLoad = (k) async => vault[k];
      controller.secretStore = (k, v) async {
        vault[k] = v;
        return true;
      };
      controller.secretDelete = (k) async {
        vault.remove(k);
      };
      controller.stopBudget = const Duration(milliseconds: 900);
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), null);
      controller.dispose();
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // The poller may hold a file briefly.
      }
    });

    test('connect over a proven session starts unproven', () async {
      await controller.refresh();
      controller.trafficProven = true;
      await controller.connect();
      expect(controller.state.connected, isTrue);
      expect(controller.state.reqName, '');
      // The new session moved nothing and reports no
      // counters: proof must not be the old session's.
      expect(controller.trafficProven, isFalse);
    });

    test('confirmed disconnect clears proof', () async {
      await controller.refresh();
      controller.trafficProven = true;
      expect(await controller.disconnect(), isTrue);
      expect(controller.trafficProven, isFalse);
    });

    test('clear covers all proof bookkeeping, at entry + stop (pin)', () {
      final src = read('lib/urnetwork/ur_engine_controller.dart');
      final helper = src.substring(
        src.indexOf('void _clearTrafficProof()'),
        src.indexOf('static const proofSettle'),
      );
      for (final field in [
        'trafficProven = false;',
        '_proofBaseUp = null;',
        '_proofBaseDown = null;',
        '_proofConnectedSince = null;',
        '_proofSettled = false;',
      ]) {
        expect(helper, contains(field), reason: field);
      }
      // Connect entry: cleared before the session is
      // resolved or the old session stopped.
      final connect = src.substring(src.indexOf('Future<void> connect()'));
      expect(
        connect.indexOf('_clearTrafficProof();'),
        lessThan(connect.indexOf('resolveSession(account)')),
      );
      // Confirmed stop: cleared inside _stopAndAwait's
      // strict not-running verdict.
      final stop = src.substring(src.indexOf('Future<bool> _stopAndAwait()'));
      expect(stop, contains('if (strictOk && !_state.running) {'));
      expect(
        stop.indexOf('_clearTrafficProof();'),
        lessThan(stop.indexOf('return true;')),
      );
    });
  });

  group('LA-2 DNSCrypt stop is strict-confirmed', () {
    Object? stopVerdict;
    var stopThrows = false;

    setUp(() {
      stopVerdict = true;
      stopThrows = false;
      DnsCryptPlatform.lastStopError = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            if (call.method == 'dnscryptStop') {
              if (stopThrows) {
                throw PlatformException(code: 'stop', message: 'wedged');
              }
              return stopVerdict;
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), null);
    });

    test('native true confirms; error surface clears', () async {
      DnsCryptPlatform.lastStopError = 'stale';
      await DnsCryptPlatform.stop();
      expect(DnsCryptPlatform.lastStopError, '');
    });

    test('native false (survived the kill) throws', () async {
      stopVerdict = false;
      await expectLater(DnsCryptPlatform.stop(), throwsStateError);
      expect(DnsCryptPlatform.lastStopError, contains('unconfirmed'));
    });

    test('native null (handler threw) throws', () async {
      stopVerdict = null;
      await expectLater(DnsCryptPlatform.stop(), throwsStateError);
      expect(DnsCryptPlatform.lastStopError, isNotEmpty);
    });

    test('channel error propagates, recorded', () async {
      stopThrows = true;
      await expectLater(
        DnsCryptPlatform.stop(),
        throwsA(isA<PlatformException>()),
      );
      expect(DnsCryptPlatform.lastStopError, contains('wedged'));
    });

    test('native handler returns the stop verdict (pin)', () {
      final main = read('$_kt/MainActivity.kt');
      final handler = main.substring(
        main.indexOf('"dnscryptStop"'),
        main.indexOf('"dnscryptState"'),
      );
      expect(handler, contains('inControl(result) { DnsCryptCore.stop(sg) }'));
      expect(
        handler,
        isNot(contains('DnsCryptCore.stop(sg)\n                        null')),
      );
    });

    test('marker clears only on confirmation at every site (pin)', () {
      final c = read('lib/xray/xray_controller.dart');

      // Drop reap: clear in the confirmation, generation
      // guarded, never before the stop.
      final drop = c.substring(
        c.indexOf('final reapGen = _tunnelGen;'),
        c.indexOf('if (wasExpected && sample.userStopped)'),
      );
      expect(drop, contains('DnsCryptPlatform.stop()'));
      expect(drop, contains('.then((_) {'));
      expect(
        drop,
        contains('if (_tunnelGen == reapGen) _sessionDnsCrypt = false;'),
      );

      // Connect-failure cleanup: reap reports its verdict.
      expect(c, contains('Future<bool> reap('));
      expect(
        c,
        contains(
          "if (await reap('dnscrypt', DnsCryptPlatform.stop)) {\n"
          '                _sessionDnsCrypt = false;',
        ),
      );

      // Unconfirmed-Xray-stop arm: like the Bridge arm.
      final unconfirmed = c.substring(
        c.indexOf('Stop unconfirmed after 25 s; session kept.'),
        c.indexOf('if (bridgeSessionActive) _startBridgePolling();'),
      );
      expect(unconfirmed, contains("'dnscrypt-stop',"));
      expect(
        unconfirmed.indexOf('_sessionDnsCrypt = false;'),
        greaterThan(unconfirmed.indexOf('DnsCryptPlatform.stop')),
      );

      // Teardown: conditional clear + label marker kept
      // on an unconfirmed stop, disconnect not complete.
      expect(c, contains('if (dnscryptStopped) _sessionDnsCrypt = false;'));
      expect(
        c,
        contains(
          'if (!dnscryptStopped && _sessionDnsCrypt) {\n'
          '        _sessionDnsCryptMarker = true;',
        ),
      );
      expect(
        c,
        contains(
          '!sidecarsStopped ||\n        !bridgeStopped ||\n        !dnscryptStopped ||\n        !aetherWarpStopped',
        ), // 2254: chain entry stop joins the gate
      );

      // Connect entry: no unconditional reset dropping a
      // kept orphan marker.
      expect(
        c,
        isNot(
          contains(
            '_sessionDnsCrypt = false;\n'
            "      if (settings.remoteDnsProto == 'dnscrypt')",
          ),
        ),
      );
      expect(
        c,
        contains(
          "} else if (_sessionDnsCrypt) {\n"
          '        if (await _stopHelperJournaled('
          "'dnscrypt', DnsCryptPlatform.stop)) {",
        ),
      );

      // No site clears the marker immediately before a
      // stop any more (the LA-2 pre-clear shape).
      expect(
        c,
        isNot(
          contains(
            '_sessionDnsCrypt = false;\n'
            '              await reap(',
          ),
        ),
      );
      expect(
        c,
        isNot(
          contains(
            '_sessionDnsCrypt = false;\n'
            '              await _teardownStep(',
          ),
        ),
      );
    });
  });
}
