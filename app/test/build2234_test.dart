/// Build 2234 — owner pick batch 3: #5 stall-triggered
/// switch, #6 bridge traffic-proof fallback, #9 per-node
/// engine bridging, #10 hot-swap outbounds. DEFAULT OFF.
library;

import 'dart:io';

import 'package:firefox_vpn/xray/features_2234.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:firefox_vpn/xray/zapret_args.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

Profile prof(Protocol p) => Profile(
  id: 'x-${p.name}',
  name: p.name,
  protocol: p,
  address: '203.0.113.7',
  port: 443,
  uuidOrPassword: 'secret',
);

void main() {
  test('version pin 2234', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2239'));
    expect(src('lib/app_info.dart'), contains("defaultValue: '2239'"));
  });

  test('all four gates default OFF + round-trip', () {
    final s = XraySettings();
    expect(s.stallProbeSwitch, isFalse);
    expect(s.bridgeProofFallback, isFalse);
    expect(s.perNodeEngineBridging, isFalse);
    expect(s.hotSwapOutbounds, isFalse);
    final back = XraySettings.fromJson(
      (XraySettings()
            ..stallProbeSwitch = true
            ..bridgeProofFallback = true
            ..perNodeEngineBridging = true
            ..hotSwapOutbounds = true)
          .toJson(),
    );
    expect(back.stallProbeSwitch, isTrue);
    expect(back.bridgeProofFallback, isTrue);
    expect(back.perNodeEngineBridging, isTrue);
    expect(back.hotSwapOutbounds, isTrue);
  });

  group('#5 stall probe', () {
    test('due only gate+running+foreground+proven+interval', () {
      bool due({bool gate = true, int last = 0}) => stallProbeDue(
        gateOn: gate,
        running: true,
        foreground: true,
        proven: true,
        nowMs: stallProbeIntervalMs,
        lastProbeMs: last,
      );
      expect(due(), isTrue);
      expect(due(gate: false), isFalse);
      expect(due(last: stallProbeIntervalMs - 1), isFalse);
    });
  });

  group('#6 bridge fallback sequence', () {
    test('walks candidates then exhausts', () {
      var cur = '';
      final seen = <String>[];
      while (true) {
        cur = nextBridgeTransport(cur);
        if (cur.isEmpty) break;
        seen.add(cur);
      }
      expect(seen, zapretCandidateIds);
      expect(nextBridgeTransport('unknown'), '');
    });
  });

  group('#9 per-node bridging', () {
    test('split core / bridged / unbridged', () {
      final split = splitBalancerMembers([
        prof(Protocol.vless),
        prof(Protocol.tuic),
        prof(Protocol.mieru),
      ]);
      expect(split.core.length, 1);
      expect(split.bridged.length, 1);
      expect(split.unbridged.length, 1);
    });
    test('bridged config carries urltest + nodes', () {
      final built = buildBridgedSingBoxConfig([
        prof(Protocol.tuic),
        prof(Protocol.anytls),
      ]);
      expect(built.skipped, 0);
      final outbounds = built.config!['outbounds'] as List;
      expect((outbounds.first as Map)['type'], 'urltest');
      expect(outbounds.length, 3);
      expect((built.config!['route'] as Map)['final'], 'proxy');
    });
  });

  group('#10 hot-swap', () {
    test('due only for the live session subscription', () {
      bool due({bool gate = true, String sub = 'a'}) => hotSwapDue(
        gateOn: gate,
        running: true,
        connecting: false,
        sessionSubscriptionId: 'a',
        refreshedSubscriptionId: sub,
        sidecarSession: false,
      );
      expect(due(), isTrue);
      expect(due(gate: false), isFalse);
      expect(due(sub: 'b'), isFalse);
    });
    test('controller wires all four', () {
      final c = src('lib/xray/xray_controller.dart');
      expect(c, contains('_stallProbeTick'));
      expect(c, contains('_maybeBridgeProofFallback'));
      expect(c, contains('_startBridgedSidecar'));
      expect(c, contains('_maybeHotSwapOutbounds'));
    });
  });
}
