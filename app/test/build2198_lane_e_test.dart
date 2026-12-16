/// Build 2198 lane E — URnetwork + AWG/WG audit fixes
/// (build2197-full-audit.md High 6 UR half, 21, 22, 23,
/// 24, 26, 27 + Medium wg_conf/store_secrets/UR/AWG).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/urnetwork/ur_engine_controller.dart';
import 'package:firefox_vpn/urnetwork/urnetwork_client.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/wg_conf.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

const _key = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';
const _peer = 'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=';
const _peer2 = 'CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC=';

String kotlinSrc(String rel) =>
    File('android/app/src/main/kotlin/com/ralysnd/ember/$rel')
        .readAsStringSync();

Profile wgProfile({
  String id = 'p1',
  String dns = '',
  int mtu = 1420,
  String jc = '',
  String preUp = '',
}) => Profile(
  id: id,
  name: id,
  protocol: Protocol.wireguard,
  address: '203.0.113.10',
  port: 51820,
  secretKey: _key,
  peerPublicKey: _peer,
  localAddress: '10.0.0.2/32',
  wgDns: dns,
  mtu: mtu,
  awgJc: jc,
  wgPreUp: preUp,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('High 26 — WG peer-group interface identity', () {
    test('same interface groups; any interface difference splits', () {
      final a = wgProfile();
      expect(wgGroupKey(a), wgGroupKey(wgProfile(id: 'p2')));
      expect(wgGroupKey(a), isNot(wgGroupKey(wgProfile(dns: '1.1.1.1'))));
      expect(wgGroupKey(a), isNot(wgGroupKey(wgProfile(mtu: 1280))));
      expect(wgGroupKey(a), isNot(wgGroupKey(wgProfile(jc: '5'))));
      expect(wgGroupKey(a), isNot(wgGroupKey(wgProfile(preUp: 'echo x'))));
    });

    test('group serializer takes interface extras from any member', () {
      final first = wgProfile(id: 'sel');
      final sibling = wgProfile(id: 'sib')
        ..peerPublicKey = _peer2
        ..wgExtraKeys = jsonEncode({
          'i': {'itime': '7'},
        });
      final text = wgConfFromProfiles([first, sibling]);
      expect(text, contains('itime = 7'));
      expect('[Peer]'.allMatches(text), hasLength(2));
    });

    test('wgExtraKeyNames names carried-not-applied keys', () {
      final p = wgProfile()
        ..wgExtraKeys = jsonEncode({
          'i': {'itime': '7'},
          'p': {'x-peer-thing': '1'},
        });
      expect(wgExtraKeyNames(p), ['itime', 'x-peer-thing']);
      expect(wgExtraKeyNames(wgProfile()), isEmpty);
    });
  });

  group('Medium — wg_conf parser hardening', () {
    test('interface extras ride on every peer', () {
      var n = 0;
      final r = parseWgConf(
        '[Interface]\nPrivateKey = $_key\nAddress = 10.0.0.2/32\n'
        'Itime = 7\n\n'
        '[Peer]\nPublicKey = $_peer\nEndpoint = 203.0.113.10:51820\n\n'
        '[Peer]\nPublicKey = $_peer2\nEndpoint = 203.0.113.11:51820\n',
        baseName: 'm',
        idFor: () => 'm${n++}',
      );
      expect(r.ok, isTrue);
      for (final p in r.profiles) {
        expect(wgExtraKeyNames(p), contains('itime'));
      }
    });

    test('a repeated [Interface] merges instead of replacing', () {
      var n = 0;
      final r = parseWgConf(
        '[Interface]\nPrivateKey = $_key\n\n'
        '[Interface]\nAddress = 10.0.0.2/32\nDNS = 1.1.1.1\n\n'
        '[Peer]\nPublicKey = $_peer\nEndpoint = 203.0.113.10:51820\n',
        baseName: 'm',
        idFor: () => 'm${n++}',
      );
      expect(r.ok, isTrue);
      expect(r.profiles.single.localAddress, '10.0.0.2/32');
      expect(r.profiles.single.wgDns, '1.1.1.1');
    });

    test('malformed endpoints and values do not import', () {
      var n = 0;
      WgConfResult parse(String endpoint, {String extra = ''}) => parseWgConf(
        '[Interface]\nPrivateKey = $_key\nAddress = 10.0.0.2/32\n$extra\n'
        '[Peer]\nPublicKey = $_peer\nEndpoint = $endpoint\n',
        baseName: 'm',
        idFor: () => 'm${n++}',
      );
      expect(parse('203.0.113.10:99999').ok, isFalse);
      expect(parse('https://host.example:51820').ok, isFalse);
      expect(parse('[2001:db8::1]:51820').profiles.single.address,
          '2001:db8::1');
      final clamped = parse('203.0.113.10:51820',
          extra: 'MTU = -5\n');
      expect(clamped.profiles.single.mtu, 1420);
    });
  });

  group('Medium — store_secrets down scripts vaulted', () {
    test('wgPreDown/wgPostDown extract, scrub and apply', () {
      final json = <String, dynamic>{
        'id': 'p1',
        'wgPreUp': 'up',
        'wgPostDown': 'down-secret',
        'wgPreDown': 'pre-down-secret',
      };
      final blob = extractProfileSecrets(json);
      expect(blob['wgPostDown'], 'down-secret');
      expect(blob['wgPreDown'], 'pre-down-secret');
      final scrubbed = scrubProfileJson(json);
      expect(scrubbed['wgPostDown'], '');
      expect(scrubbed['wgPreDown'], '');
      final restored = applyProfileSecrets(scrubbed, blob);
      expect(restored['wgPostDown'], 'down-secret');
      expect(restored['wgPreDown'], 'pre-down-secret');
    });
  });

  group('High 27 — account vault keys', () {
    test('removal key set covers API key and cached JWT', () {
      expect(urAccountVaultKeys('u1'), [
        urNetworkVaultKey('u1'),
        urClientJwtVaultKey('u1'),
      ]);
    });
  });

  group('UR controller — timeout, restart, disconnect, forget', () {
    late Directory tempDir;
    late Map<String, String> vault;
    late List<MethodCall> channelCalls;
    late List<String> apiCalls;
    late Map<String, Object?> stateMap;
    late UrEngineController controller;
    final account = UrAccount(id: 'u1x0', label: 'Main');
    var stopWorks = true;
    var connectLands = true;

    String fixtureJwt() {
      String b64(Object? json) => base64Url
          .encode(utf8.encode(jsonEncode(json)))
          .replaceAll('=', '');
      final exp =
          DateTime.now().millisecondsSinceEpoch ~/ 1000 + 30 * 24 * 3600;
      return '${b64({'alg': 'none'})}.${b64({'exp': exp})}.sig';
    }

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('ember2198e-');
      vault = {urNetworkVaultKey(account.id): 'urn_fixture'};
      channelCalls = [];
      apiCalls = [];
      stopWorks = true;
      connectLands = true;
      stateMap = {'available': true, 'running': false, 'connected': false};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'),
              (call) async {
        channelCalls.add(call);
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
              'connected': connectLands,
              'stage': connectLands ? 'up' : 'starting',
              'reqName': args['locationName'] ?? '',
              'reqCode': args['locationCode'] ?? '',
              'up': 0,
              'down': 0,
            };
            return null;
          case 'urStop':
            if (stopWorks) {
              stateMap = {'available': true, 'running': false};
            }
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
          apiCalls.add(uri.path);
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
      controller.connectBudget = const Duration(milliseconds: 100);
      controller.stopBudget = const Duration(milliseconds: 900);
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), null);
      controller.dispose();
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // The poller may hold a file briefly; temp dirs are
        // reclaimed by the OS.
      }
    });

    test('High 6: a connect that times out stops the engine', () async {
      connectLands = false;
      await controller.connect();
      expect(controller.lastError, contains('did not connect'));
      expect(channelCalls.where((c) => c.method == 'urStop'), isNotEmpty);
      expect(controller.state.running, isFalse);
    });

    test('High 22: connect over a running session stops it first',
        () async {
      stateMap = {
        'available': true,
        'running': true,
        'connected': true,
        'stage': 'up',
        'reqName': 'Germany',
        'reqCode': 'DE',
      };
      await controller.connect();
      final methods = channelCalls.map((c) => c.method).toList();
      expect(methods.indexOf('urStop'),
          lessThan(methods.indexOf('urSetOn')));
      expect(controller.state.connected, isTrue);
      expect(controller.state.reqName, '');
    });

    test('Medium: a disconnect that does not land says so', () async {
      stateMap = {
        'available': true,
        'running': true,
        'connected': true,
        'stage': 'up',
      };
      stopWorks = false;
      await controller.disconnect();
      expect(controller.lastError, contains('did not stop'));
      expect(controller.state.running, isTrue);
    });

    test('High 27: forgetAccount revokes, deletes JWT, stops session',
        () async {
      await controller.connect();
      expect(controller.state.connected, isTrue);
      expect(vault[urClientJwtVaultKey(account.id)], isNotNull);
      controller.accountId = account.id;
      await controller.forgetAccount(account.id);
      expect(apiCalls, contains('/network/remove-client'));
      expect(vault[urClientJwtVaultKey(account.id)], isNull);
      expect(controller.state.running, isFalse);
      expect(controller.accountId, '');
    });
  });

  group('Kotlin pins — UR service + AWG engine', () {
    final ur = kotlinSrc('UrVpnService.kt');
    final wg = kotlinSrc('WgTunnelEngine.kt');

    test('High 22/23: second START restarts; hold kept until replaced', () {
      expect(ur, contains('restarting with new parameters'));
      expect(ur, contains('same session already running'));
      // The hold clears only in establishTun, after the new
      // TUN is up — not up front in the START handler.
      final startHandler = ur.substring(
        ur.indexOf('ACTION_START ->'),
        ur.indexOf('private fun startTunnel'),
      );
      expect(startHandler, isNot(contains('killSwitchHeld = false')));
      expect(startHandler, isNot(contains('closeTun()')));
    });

    test('High 24: no-v6 sessions capture-and-drop IPv6', () {
      expect(ur, contains('IPV6_BLACKHOLE'));
      expect(ur, contains('IPv6 captured and dropped'));
    });

    test('High 21: pre-commit AWG failure keeps previous session', () {
      expect(wg, contains('var committed = false'));
      expect(wg, contains('prevSessionActive'));
      // Metadata lands at the commit point, not in start().
      final startFn = wg.substring(
        wg.indexOf('fun start('),
        wg.indexOf('startsInFlight.incrementAndGet()'),
      );
      expect(startFn, isNot(contains('sessionName = name')));
      expect(startFn, isNot(contains('killSwitchHeld = false')));
    });

    test('High 26: handshake age is the selected peer\'s', () {
      expect(wg, contains('peers.firstOrNull()'));
      expect(wg, contains('selectedRxBytes'));
      expect(wg, isNot(contains('.maxOrNull()')));
    });
  });
}
