/// Build 2235 — owner pick batch 4: #11 multi-port loss
/// scanner, #12 packet-size discovery + battery pass.
/// Gates DEFAULT OFF.
library;

import 'dart:io';

import 'package:firefox_vpn/xray/wg_probe.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

void main() {
  test('version pin 2235', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2245'));
    expect(src('lib/app_info.dart'), contains("defaultValue: '2245'"));
  });

  test('gates default OFF + round-trip', () {
    final s = XraySettings();
    expect(s.multiPortLossScan, isFalse);
    expect(s.packetSizeDiscovery, isFalse);
    final back = XraySettings.fromJson(
      (XraySettings()
            ..multiPortLossScan = true
            ..packetSizeDiscovery = true)
          .toJson(),
    );
    expect(back.multiPortLossScan, isTrue);
    expect(back.packetSizeDiscovery, isTrue);
  });

  group('#11 multi-port loss scanner', () {
    test('loss percent + loss-first ranking', () {
      const fastLossy = WgScanResult(
        address: '1.1.1.1',
        port: 2408,
        handshakeMs: 50,
        attempts: 3,
        answered: 2,
      );
      const slowClean = WgScanResult(
        address: '2.2.2.2',
        port: 500,
        handshakeMs: 200,
        attempts: 3,
        answered: 3,
      );
      expect(fastLossy.lossPercent, 33);
      expect(slowClean.lossPercent, 0);
      expect(sortScanResults([fastLossy, slowClean]).first, slowClean);
    });
    test('multi-port candidates cross more ports', () {
      final p = Profile(
        id: 'w',
        name: 'warp',
        protocol: Protocol.wireguard,
        address: '162.159.192.1',
        port: 2408,
      );
      final single = warpScanCandidates(p);
      final multi = warpScanCandidates(p, multiPort: true);
      expect(multi.length, greaterThan(single.length * 2));
      expect(multi.map((c) => c.$2).toSet(), containsAll(warpMultiScanPorts));
    });
  });

  group('#12 packet-size discovery', () {
    test('padded STUN request shape', () {
      final tid = List<int>.generate(12, (i) => i);
      final req = buildPaddedStunRequest(1200, tid);
      expect(req.length, 1200);
      expect(req[0], 0);
      expect(req[1], 1);
      expect(isStunBindingSuccess(req, tid), isFalse);
      final resp = List<int>.from(req);
      resp[0] = 0x01;
      resp[1] = 0x01;
      expect(isStunBindingSuccess(resp, tid), isTrue);
      expect(isStunBindingSuccess(resp, List.filled(12, 9)), isFalse);
    });
    test('suggested MTU caps at 1500', () {
      expect(suggestedMtuForPayload(1200), 1228);
      expect(suggestedMtuForPayload(1472), 1500);
      const r = PacketSizeResult(answered: [512, 1200], dropped: [1400]);
      expect(r.largestAnswered, 1200);
      expect(r.suggestedMtu, 1228);
    });
  });

  group('battery 2235', () {
    test('observatory probe 180 s in both emitters', () {
      expect(
        src('lib/xray/config_builder.dart'),
        contains("'probeInterval': '180s'"),
      );
      expect(
        src('lib/xray/balancer_pool.dart'),
        contains("'probeInterval': '180s'"),
      );
    });
    test('exit monitor 300 s foreground, housekeeping 15 min', () {
      final c = src('lib/xray/xray_controller.dart');
      expect(c, contains('const Duration(seconds: 300)'));
      expect(c, contains('const Duration(minutes: 15)'));
    });
  });
}
