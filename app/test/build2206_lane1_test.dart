// Build 2206 lane 1 (engines/identity) regression locks
// for rescan2205 lane A (A1, A3, A5, A6, A8, A9) and
// lane C (C2, C3, C7). Pure-function tests where the
// logic is extractable (Concord gRPC path); source
// locks for the shell/controller contracts, the
// established style for lifecycle code in this suite.
// Device behaviour remains the owner's verdict.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

import 'package:firefox_vpn/xray/concord_config.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _read(String rel) => File(rel).readAsStringSync();

int _count(String hay, String needle) => needle.allMatches(hay).length;

Profile _grpc() => Profile(
  id: 't1',
  name: 'test',
  protocol: Protocol.vless,
  address: '203.0.113.7',
  port: 443,
  uuidOrPassword: '6a4f3bc1-2c44-4a43-a5a3-3f1a2b0e6a11',
)..network = 'grpc';

String _grpcService(String yaml) {
  final doc = loadYaml(yaml) as YamlMap;
  final proxy = (doc['proxies'] as YamlList).single as YamlMap;
  return (proxy['grpc-opts'] as YamlMap)['grpc-service-name'] as String;
}

void main() {
  group('A5: Concord honours gRPC path preservation', () {
    test('preservation on: path becomes the service name', () {
      final p = _grpc()..path = '/myservice/Tun';
      expect(concordConfigError(p), isNull);
      expect(
        _grpcService(buildConcordConfig(p, preserveGrpcPath: true)),
        '/myservice/Tun',
      );
    });
    test('preservation off: GunService, as before', () {
      final p = _grpc()..path = '/myservice/Tun';
      expect(_grpcService(buildConcordConfig(p)), 'GunService');
    });
    test('stored serviceName wins either way', () {
      final p = _grpc()
        ..path = '/myservice/Tun'
        ..serviceName = 'RealService';
      expect(
        _grpcService(buildConcordConfig(p, preserveGrpcPath: true)),
        'RealService',
      );
      expect(_grpcService(buildConcordConfig(p)), 'RealService');
    });
    test('controller passes the setting through', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(
        c,
        contains('preserveGrpcPath: settings.grpcPathPreservationEnabled'),
      );
    });
  });

  group('A1: adopted Bridge visible to arbitration/disconnect', () {
    final shell = _read('lib/ui/ember/ember_shell.dart');
    test('one live-session predicate includes the Bridge', () {
      expect(shell, contains('bool get _xraySessionLive =>'));
      // 2207 N1: the predicate moved to the controller
      // (xraySessionLive) and the shell delegates.
      expect(shell, contains('_xray.xraySessionLive;'));
      // PIN UPDATED 2264 (M12): arbitration reads
      // _xrayHeldOrLive (= _xraySessionLive ||
      // killSwitchHeld, defined above from the same
      // predicate) — six stopOtherEngine hooks +
      // stopXray + disconnectMode + toggles/shortcut.
      expect(
        shell,
        contains(
          'bool get _xrayHeldOrLive => '
          '_xraySessionLive || _xray.state.killSwitchHeld;',
        ),
      );
      expect(_count(shell, '_xrayHeldOrLive'), greaterThanOrEqualTo(9));
    });
    test('no arbitration gate reads running/connecting alone', () {
      expect(
        shell,
        isNot(
          contains(
            'if (_xray.state.running || _xray.connecting)\n'
            '        ok = await _xray.disconnect()',
          ),
        ),
      );
      expect(
        shell,
        contains('stopped = await _xray.disconnect(labAutomatic: automatic);'),
      );
    });
    test('running mode and toggles name the adopted Bridge', () {
      expect(shell, contains("bridgeSessionKind == 'wireguard' ? 5 : 1"));
      // PIN UPDATED 2264 (M12): both toggles read
      // _xrayHeldOrLive, whose predicate
      // (xraySessionLive = running || connecting ||
      // bridgeSessionActive, plus killSwitchHeld) is a
      // superset of running||bridge — the adopted
      // Bridge still disconnects from either toggle.
      expect(
        _count(shell, 'if (_xrayHeldOrLive) {'),
        greaterThanOrEqualTo(2),
      );
    });
  });

  group('A3: exit-proof identity ends with the session', () {
    final c = _read('lib/xray/xray_controller.dart');
    test('xray: generation bumps at every boundary', () {
      expect(c, contains('void _invalidateExitIdentity()'));
      // stop funnel, connect entry, bridge entry,
      // refresh, drop/pause/death, connect paths.
      expect(_count(c, '_invalidateExitIdentity()'), greaterThanOrEqualTo(12));
      // No bare exit clearing outside the helper.
      expect(_count(c, 'exitInfo = null;'), 1);
    });
    test('xray: landing checks captured session identity', () {
      expect(c, contains('bool stillThisSession() =>'));
      expect(c, contains('state.sinceMs == fetchSinceMs'));
      expect(c, contains('_connectedProfileId == fetchProfileId'));
      expect(c, contains('if (!stillThisSession()) return;'));
    });
    test('psiphon: generation captured and checked', () {
      final p = _read('lib/psiphon/psiphon_controller.dart');
      expect(p, contains('int _exitGen = 0;'));
      expect(p, contains('final gen = _exitGen;'));
      expect(_count(p, 'gen != _exitGen'), greaterThanOrEqualTo(2));
      expect(_count(p, '_invalidateExitIdentity()'), greaterThanOrEqualTo(4));
      expect(_count(p, 'exitInfo = null;'), 1);
    });
  });

  group('A6/C7: battery labels exact', () {
    final shell = _read('lib/ui/ember/ember_shell.dart');
    final c = _read('lib/xray/xray_controller.dart');
    test('Bridge, Zapret and WARP-overlay rows exist', () {
      expect(shell, contains("return 'Bridge';"));
      // PIN UPDATED 2207 (N3/D3): label composition moved to
      // the pure xrayBatteryLabel helper; shell passes the
      // session markers, helper appends the legs.
      expect(shell, contains('zapret: _xray.sessionZapretActive,'));
      expect(
        shell,
        contains("warpOverlay: _xray.sessionChainOverlay == 'warp',"),
      );
      final battery = _read('lib/ui/ember/battery_report.dart');
      expect(battery, contains("label = '\$label + Zapret';"));
      expect(battery, contains("label = '\$label + WARP overlay';"));
      expect(shell, contains('sessionChainOverlay'));
      expect(c, contains('bool get sessionZapretActive'));
    });
    test('SSH kind is session truth, persisted for adoption', () {
      expect(
        c,
        contains(
          "_sessionSidecarKind = p.protocol == Protocol.ssh ? 'ssh' : 'singbox';",
        ),
      );
      expect(shell, contains("'ssh' => 'V2Ray + SSH'"));
      // No current-settings SSH fallback in the label.
      expect(shell, isNot(contains('sshServed(p)) return')));
      expect(c, contains("'sessionSidecarKind': _sessionSidecarKind,"));
      expect(c, contains("doc['sessionSidecarKind']"));
      // Stop funnel treats ssh as the sing-box helper.
      expect(c, contains("kind == 'singbox' || kind == 'ssh'"));
    });
  });

  group('A8: sidecar supervision strict reads', () {
    test('one fast channel error cannot tear down the session', () {
      final c = _read('lib/xray/xray_controller.dart');
      for (final m in [
        'MieruPlatform.stateStrict()',
        'SudokuBoxPlatform.stateStrict()',
        'TrustTunnelBoxPlatform.stateStrict()',
        'ConcordPlatform.stateStrict()',
        'SingBoxPlatform.stateStrict()',
      ]) {
        expect(c, contains(m), reason: m);
      }
    });
  });

  group('A9: bounded invokes + journaled reap', () {
    test('xray platform named invokes carry timeouts', () {
      final p = _read('lib/xray/xray_platform.dart');
      for (final m in [
        "'xrayEndurance'",
        "'networkFingerprint'",
        "'getDefaultGateway'",
        "'xrayValidateConfig'",
        "'xrayExitInfo'",
      ]) {
        final i = p.indexOf(m);
        expect(i, greaterThanOrEqualTo(0), reason: m);
        expect(
          p.substring(
            i - 120 < 0 ? 0 : i - 120,
            i + 400 > p.length ? p.length : i + 400,
          ),
          contains('boundedChannel('),
          reason: '$m bounded',
        );
      }
    });
    test('android core family bounded, consent-safe', () {
      final a = _read('lib/core/android_core.dart');
      for (final m in ["'startCore'", "'isRunning'", "'setOn'"]) {
        final i = a.indexOf(m);
        expect(i, greaterThanOrEqualTo(0), reason: m);
        expect(
          a.substring(
            i - 120 < 0 ? 0 : i - 120,
            i + 500 > a.length ? a.length : i + 500,
          ),
          contains('boundedChannel('),
          reason: '$m bounded',
        );
      }
      expect(a, contains('Duration(minutes: 5)'));
    });
    test('zapret orphan reap journals its failure', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('Zapret orphan reap failed'));
      expect(c, contains('ZapretPlatform.lastStopError'));
    });
  });

  group('C2: 2196 toggles have real consumers', () {
    final c = _read('lib/xray/xray_controller.dart');
    test('usage ranking drives bucket recording', () {
      expect(c, contains('settings.usageRankingEnabled'));
      expect(c, contains('settings.trafficHistoryEnabled ||'));
    });
    test('outbound quality drives history depth', () {
      expect(c, contains('settings.outboundQualityEnabled ? 64 : 8'));
    });
    test('both still default OFF', () {
      final s = XraySettings();
      expect(s.usageRankingEnabled, isFalse);
      expect(s.outboundQualityEnabled, isFalse);
    });
  });

  group('C3: health timer arms only enabled+foreground', () {
    test('controller owns the cadence, shell timer gone', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(
        c,
        contains(
          'final wantHealth = _foreground && settings.subHealthEnabled;',
        ),
      );
      expect(c, contains('_healthTimer2206?.cancel();'));
      final shell = _read('lib/ui/ember/ember_shell.dart');
      expect(shell, isNot(contains('_healthTimer')));
      expect(shell, isNot(contains('_healthTimer = Timer.periodic')));
    });
  });
}
