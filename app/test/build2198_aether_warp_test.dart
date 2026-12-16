/// Build 2198 lane C — Aether/WARP audit fixes (High 8-12,
/// Medium renew/country/noise/ECH/SNI/port/gateway, Low
/// fragment/registration-ECH/readText), regression-locked
/// against the working connect behaviour (owner guard
/// 2026-12-16: a successful first attempt is unchanged;
/// handover/rotation only ever follow a failure).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/aether/aether_controller.dart';
import 'package:firefox_vpn/aether/aether_platform.dart';
import 'package:firefox_vpn/cloudflare/warp_ladder.dart';
import 'package:firefox_vpn/warp/warp_learning.dart';
import 'package:firefox_vpn/warp_country/warp_probe_identity.dart';
import 'package:firefox_vpn/xray/warp_args.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _read(String rel) => File(rel).readAsStringSync();
const _kt = 'android/app/src/main/kotlin/com/ralysnd/ember';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('High 9 — probe identity real directory shape', () {
    test('lane dir is <app>/no_backup/warp/probe<i> from '
        '<files>/core dataDir', () async {
      final temp = Directory.systemTemp.createTempSync('warp2198');
      addTearDown(() => temp.deleteSync(recursive: true));
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('app/android'),
        (call) async =>
            call.method == 'dataDir' ? '${temp.path}/files/core' : null,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel('app/android'),
          null,
        ),
      );
      // The Kotlin probe reads noBackupFilesDir/warp/probe<i>;
      // files/no_backup/... (the old one-parent shape) is wrong.
      expect(
        (await warpProbeLaneDir(0)).path,
        '${temp.path}/no_backup/warp/probe0',
      );
      expect(
        (await warpProbeLaneDir(3)).path,
        '${temp.path}/no_backup/warp/probe3',
      );
    });
  });

  group('High 8 — identity gate is per-protocol', () {
    test('identityFor reads the per-protocol map, falls back '
        'only when absent', () {
      final s = AetherState.fromMap(const {
        'identity': true,
        'identityByProtocol': {
          'wg': true,
          'masque': false,
          'gool': false,
          'mim': false,
        },
      });
      expect(s.identityFor('wg'), isTrue);
      expect(s.identityFor('masque'), isFalse);
      expect(s.identityFor('gool'), isFalse);
      final legacy = AetherState.fromMap(const {'identity': true});
      expect(legacy.identityFor('masque'), isTrue);
    });

    test('Kotlin: gool needs inner file, reads guarded, '
        'quarantine restores on failure', () {
      final kt = _read('$_kt/AetherCore.kt');
      expect(kt, contains('tunnel-masque-gool.toml'));
      expect(kt, contains('fun identityByProtocol'));
      expect(kt, contains('runCatching { file.readText() }'));
      expect(kt, contains('.invalid'));
      expect(kt, contains('identityValid(context, protocol)'));
      // The protocol-blind gate is gone.
      expect(kt, isNot(contains('f.readText().contains("device_id")')));
    });
  });

  group('High 10 — learning never crosses engines', () {
    const ember = WarpAttemptParams(
      engine: 'emberwarp',
      noiseMode: 'quic',
      protocol: 'masque',
      transport: 'h2',
      scan: 'balanced',
      ipVersion: 'dual',
    );
    const aether = WarpAttemptParams(
      engine: 'aether',
      noiseMode: 'firewall',
      protocol: 'masque',
      transport: 'h2',
      scan: 'balanced',
      ipVersion: 'v4',
    );

    test('winner is engine-scoped; unnamed engine fails closed', () async {
      final book = WarpLearning(store: MemoryWarpLearningStore());
      await book.load();
      await book.recordOutcome('wifi', ember, success: true);
      expect(book.winnerFor('wifi', engine: 'aether'), isNull);
      expect(book.winnerFor('wifi'), isNull);
      expect(book.winnerFor('wifi', engine: 'emberwarp')?.params, ember);
      // Ordering an Aether candidate list ignores EmberWarp records.
      expect(book.orderCandidates('wifi', [aether, ember]).first, aether);
    });

    test('legacy untagged records are quarantined', () async {
      final legacy = jsonEncode({
        'version': 1,
        'networks': [
          {
            'networkKey': 'wifi',
            'entries': [
              {
                'params': {
                  'noiseMode': 'quic',
                  'protocol': 'masque',
                  'transport': 'h2',
                  'scan': 'balanced',
                  'ipVersion': 'dual',
                },
                'successes': 5,
                'failures': 0,
                'lastWinMs': DateTime.now().millisecondsSinceEpoch,
                'lastAttemptMs': 0,
              },
            ],
          },
        ],
      });
      final book = WarpLearning(store: MemoryWarpLearningStore(legacy));
      await book.load();
      expect(book.winnerFor('wifi', engine: 'aether'), isNull);
      expect(book.winnerFor('wifi', engine: 'emberwarp'), isNull);
    });

    test('untagged outcomes are not stored', () async {
      final store = MemoryWarpLearningStore();
      final book = WarpLearning(store: store);
      await book.load();
      await book.recordOutcome(
        'wifi',
        const WarpAttemptParams(protocol: 'masque'),
        success: true,
      );
      expect(store.value, isNull);
    });
  });

  group('High 11 — stale filtered SNI', () {
    test('stored legacy/empty/invalid SNI migrates', () {
      expect(
        WarpProfile.fromJson(const {'masqueSni': 'www.cloudflare.com'})
            .masqueSni,
        'chatgpt.com',
      );
      expect(
        WarpProfile.fromJson(const {'masqueSni': ''}).masqueSni,
        'chatgpt.com',
      );
      expect(
        WarpProfile.fromJson(const {'masqueSni': 'not a host!'}).masqueSni,
        'chatgpt.com',
      );
      expect(
        WarpProfile.fromJson(const {'masqueSni': 'example.org'}).masqueSni,
        'example.org',
      );
    });

    test('argv never carries the filtered SNI; settings clear '
        'writes the default', () {
      final args = buildWarpArgs(
        WarpProfile()..masqueSni = 'www.cloudflare.com',
      );
      expect(args, containsAllInOrder(['--masque-sni', 'chatgpt.com']));
      final page = _read('lib/ui/ember/warp_settings_page.dart');
      expect(page, contains('warpEffectiveMasqueSni(_v('));
      expect(page, isNot(contains("? 'www.cloudflare.com'")));
    });
  });

  group('High 12 — ladder classification + handover', () {
    test('markBlocked ignores non-members and prunes stale', () async {
      final store = MemoryWarpLadderStore();
      var now = DateTime.fromMillisecondsSinceEpoch(1000000000000);
      final ladder = WarpLadder(
        networkKey: 'net|v4',
        store: store,
        now: () => now,
      );
      await ladder.markBlocked('mim');
      expect(store.marks, isEmpty);
      await ladder.markBlocked('masque');
      expect(store.marks.keys, ['net|v4|masque']);
      now = now.add(const Duration(hours: 13));
      await ladder.markBlocked('wg');
      expect(store.marks.keys, [
        'net|v4|wg',
      ], reason: 'the expired masque mark is pruned');
    });

    test('next() walks successors once', () async {
      final ladder = WarpLadder(
        networkKey: 'net|v4',
        store: MemoryWarpLadderStore(),
      );
      expect(await ladder.next('masque', {'masque'}), 'wg');
      expect(await ladder.next('gool', {'gool'}), 'wg');
      expect(await ladder.next('wg', {'wg', 'masque'}), isNull);
    });

    test('controller: pick is local, block is stage-gated, '
        'handover only after failure', () {
      final c = _read('lib/aether/aether_controller.dart');
      expect(
        c,
        isNot(contains('options = options.copyWith(protocol: picked)')),
      );
      expect(c, contains('var baseOptions = options;'));
      expect(c, contains("_lastFailureStage == 'engine'"));
      expect(c, contains('Future<bool> _prepareHandover()'));
      expect(c, contains('ladder.next(failed, _ladderTried)'));
      // cfwarp working path stays single-attempt (owner guard).
      expect(c, contains('if (isWarp) return false;'));
    });
  });

  group('Medium — noise/ECH/SNI/port/gateway validation', () {
    test('protocol switch clears foreign noise; stored value '
        'preserved', () {
      const masque = AetherOptions(protocol: 'masque', noize: 'firewall');
      expect(masque.copyWith(protocol: 'wg').noize, '');
      const wg = AetherOptions(protocol: 'wg', noize: 'balanced');
      expect(wg.copyWith(protocol: 'masque').noize, '');
      // Stored foreign value stands until a switch (owner guard);
      // the page displays it honestly instead of Default.
      final stored = AetherOptions.fromJson(const {
        'protocol': 'masque',
        'noize': 'balanced',
      });
      expect(stored.noize, 'balanced');
      final page = _read('lib/ui/ember/aether_pages.dart');
      expect(page, contains('current: o.noize'));
    });

    test('ECH: new invalid value rejected, wg never sends it', () {
      const o = AetherOptions(protocol: 'masque');
      expect(o.copyWith(ech: 'not base64!!').ech, '');
      expect(o.copyWith(ech: 'auto').ech, 'auto');
      const wg = AetherOptions(protocol: 'wg', ech: 'auto');
      expect(wg.toMap('cfwarp')['ech'], '');
      final args = buildWarpArgs(
        WarpProfile()
          ..protocol = 'wg'
          ..ech = true,
      );
      expect(args, isNot(contains('--ech')));
    });

    test('ECH resolver is https-only in argv and at load', () {
      final args = buildWarpArgs(
        WarpProfile()
          ..ech = true
          ..echDns = 'udp://1.1.1.1',
      );
      expect(args[args.indexOf('--ech-dns') + 1], warpDefaultEchDns);
      expect(
        WarpProfile.fromJson(const {'echDns': 'udp://1.1.1.1'}).echDns,
        '',
      );
    });

    test('peer port validation at load and argv', () {
      expect(WarpProfile.fromJson(const {'peer': 'host:99999'}).peer, '');
      expect(WarpProfile.fromJson(const {'peer': 'host:0'}).peer, '');
      expect(
        WarpProfile.fromJson(const {'peer': 'host:2408'}).peer,
        'host:2408',
      );
      final args = buildWarpArgs(
        WarpProfile()
          ..protocol = 'wg'
          ..peer = 'host:99999',
      );
      expect(args, isNot(contains('--peer')));
      expect(
        const AetherOptions(peer: 'host:70000').toMap('x'),
        isNot(contains('peer')),
      );
    });

    test('WG gateway pins are not MASQUE peers', () {
      final masque = buildWarpArgs(
        WarpProfile()..peer = kKnownWarpEndpoints.first,
      );
      expect(masque, isNot(contains('--peer')));
      final wg = buildWarpArgs(
        WarpProfile()
          ..protocol = 'wg'
          ..peer = kKnownWarpEndpoints.first,
      );
      expect(wg, containsAllInOrder(['--peer', kKnownWarpEndpoints.first]));
      final page = _read('lib/ui/ember/warp_settings_page.dart');
      expect(page, contains("if (_w.protocol == 'wg')"));
    });

    test('SNI has a UI and explicit transport rotates', () {
      final page = _read('lib/ui/ember/aether_pages.dart');
      expect(page, contains('_editSni'));
      expect(page, contains('MASQUE SNI'));
      final c = _read('lib/aether/aether_controller.dart');
      expect(c, contains('_forceNativeLadderOnce'));
      final kt = _read('$_kt/AetherCore.kt');
      expect(kt, contains('Executors.newFixedThreadPool'));
      expect(kt, contains('"h3" -> listOf(MasqueRung.H3)'));
    });
  });

  group('Medium — EmberWarp renew / country peer', () {
    test('renew: fresh-log marker + complete staged set only', () {
      final kt = _read('$_kt/EmberWarpCore.kt');
      expect(kt, contains('val logOffset'));
      expect(kt, contains('stagedIdentityValid(staging)'));
      expect(kt, contains('staged identity incomplete'));
      expect(
        kt,
        isNot(contains('log.readText().contains("identities ready:")')),
      );
    });

    test('country Auto clears every slot regardless of protocol', () {
      final dart = _read('lib/warp_country/warp_country.dart');
      final apply = dart.substring(
        dart.indexOf('Future<String?> applyCountryToWarp'),
      );
      expect(
        apply,
        contains(
          'await masque.setOptions(masque.options.copyWith(clearPeer: true));',
        ),
      );
    });
  });

  group('Low — fragment H3, registration ECH order', () {
    test('fragment is H2-only in Dart map, Kotlin env and UI', () {
      const h3 = AetherOptions(transport: 'h3', fragment: true);
      expect(h3.toMap('masque')['fragment'], isFalse);
      const h2 = AetherOptions(transport: 'h2', fragment: true);
      expect(h2.toMap('masque')['fragment'], isTrue);
      final kt = _read('$_kt/AetherCore.kt');
      expect(kt, contains('o.fragment && o.transport == "h2"'));
      final page = _read('lib/ui/ember/aether_pages.dart');
      expect(page, contains("if (o.transport == 'h2')"));
    });

    test('registration: DoH leads, plain UDP last ECH fallback', () {
      final kt = _read('$_kt/AetherCore.kt');
      final rungs = kt.substring(kt.indexOf('private val rungs'));
      expect(rungs.indexOf('ech-doh'), lessThan(rungs.indexOf('ech-udp')));
    });
  });

  group('connect regression lock (owner guard)', () {
    test('masque auto success is one native ladder call; '
        'user protocol untouched', () async {
      final temp = Directory.systemTemp.createTempSync('warp2198c');
      addTearDown(() => temp.deleteSync(recursive: true));
      final calls = <String>[];
      var tunOn = false;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(const MethodChannel('app/android'), (
        call,
      ) async {
        calls.add(call.method);
        switch (call.method) {
          case 'dataDir':
            return '${temp.path}/files/core';
          case 'aetherState':
            return <String, Object?>{
              'running': tunOn,
              'stage': tunOn ? 'connected' : 'idle',
              'connected': tunOn,
              'identity': true,
              'identityByProtocol': {
                'wg': true,
                'masque': true,
                'gool': true,
                'mim': true,
              },
              'error': '',
            };
          case 'xrayState':
            return <String, Object?>{
              'running': tunOn,
              'name': tunOn ? 'MASQUE' : '',
              'sinceMs': 1000,
              'up': 0,
              'down': 0,
            };
          case 'aetherConnectMasque':
            return <String, Object?>{
              'ok': true,
              'carrier': 'h3',
              'label': 'HTTP/3',
              'sni': 'chatgpt.com',
              'sniPingMs': 42,
              'exitUnverified': false,
            };
          case 'socksTunSetOn':
            tunOn = (call.arguments as Map)['on'] == true;
            return null;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel('app/android'),
          null,
        ),
      );
      final c = AetherController('masque');
      addTearDown(c.dispose);
      c.options = const AetherOptions(protocol: 'masque');
      await c.connect().timeout(const Duration(seconds: 30));
      expect(
        calls.where((m) => m == 'aetherConnectMasque').length,
        1,
        reason: 'working first attempt: no handover, no retry',
      );
      expect(c.options.protocol, 'masque');
      expect(c.masqueSniUsed, 'chatgpt.com');
    });
  });
}
