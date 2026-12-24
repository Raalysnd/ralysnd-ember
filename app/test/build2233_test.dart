/// Build 2233 — owner pick batch 2: #3 Disorder, #4 TLS
/// fingerprint memory, #7 session resumption, #8 VLESS
/// 0-RTT retry. All gates DEFAULT OFF; off = byte-identical.
library;

import 'dart:io';

import 'package:firefox_vpn/xray/features_2233.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

void main() {
  test('version pin 2233', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2233'));
    expect(src('lib/app_info.dart'), contains("defaultValue: '2233'"));
  });

  test('all four gates default OFF', () {
    final s = XraySettings();
    expect(s.disorderTlsFragmentation, isFalse);
    expect(s.utlsSessionResumption, isFalse);
    expect(s.vlessZeroRttRetry, isFalse);
    expect(s.tlsFingerprintMemory, isFalse);
    expect(s.fingerprintMemoryByProfile, isEmpty);
  });

  test('settings round-trip', () {
    final s = XraySettings()
      ..disorderTlsFragmentation = true
      ..utlsSessionResumption = true
      ..vlessZeroRttRetry = true
      ..tlsFingerprintMemory = true
      ..fingerprintMemoryByProfile = {'p1': 'firefox'};
    final back = XraySettings.fromJson(s.toJson());
    expect(back.disorderTlsFragmentation, isTrue);
    expect(back.utlsSessionResumption, isTrue);
    expect(back.vlessZeroRttRetry, isTrue);
    expect(back.tlsFingerprintMemory, isTrue);
    expect(back.fingerprintMemoryByProfile, {'p1': 'firefox'});
  });

  group('#3 disorder hop', () {
    test('gate forces zap-disorder, off keeps hand pick', () {
      expect(
        effectiveDesyncHop(disorderGateOn: true, handPickedHop: 'zap-split'),
        'zap-disorder',
      );
      expect(
        effectiveDesyncHop(disorderGateOn: false, handPickedHop: 'zap-split'),
        'zap-split',
      );
      expect(effectiveDesyncHop(disorderGateOn: false, handPickedHop: ''), '');
    });
    test('controller wires connect + switch', () {
      final c = src('lib/xray/xray_controller.dart');
      expect(c, contains('effectiveDesyncHop('));
      expect(c, contains('settings.disorderTlsFragmentation'));
    });
  });

  group('#7 session resumption', () {
    test('stamps every tlsSettings, nested included', () {
      final config = <String, dynamic>{
        'outbounds': [
          {
            'tag': 'proxy',
            'streamSettings': {
              'security': 'tls',
              'tlsSettings': {'serverName': 'a.example'},
            },
          },
          {
            'tag': 'direct',
            'protocol': 'freedom',
            'streamSettings': {'security': 'none'},
          },
        ],
      };
      applySessionResumption(config);
      final out = (config['outbounds'] as List).first as Map;
      final tls = (out['streamSettings'] as Map)['tlsSettings'] as Map;
      expect(tls['enableSessionResumption'], isTrue);
      final direct = (config['outbounds'] as List).last as Map;
      expect(
        (direct['streamSettings'] as Map).containsKey('tlsSettings'),
        isFalse,
      );
    });
    test('builder gate is off-identical', () {
      final b = src('lib/xray/config_builder.dart');
      expect(b, contains('if (s.utlsSessionResumption)'));
    });
  });

  group('#8 vless 0-rtt retry', () {
    const enc =
        'mlkem768x25519plus.native.0rtt.100-111-1111.75-0-111.'
        '50-0-3333.ptjHQxBQxTJ9MWr2cd5qWIflBSACHOevTauCQwa_71U';
    test('detects and forces 1rtt', () {
      expect(vlessEncryptionIsZeroRtt(enc), isTrue);
      final forced = vlessEncryptionForceOneRtt(enc);
      expect(forced, contains('.native.1rtt.'));
      expect(vlessEncryptionIsZeroRtt(forced), isFalse);
    });
    test('non-0rtt untouched', () {
      expect(vlessEncryptionIsZeroRtt(''), isFalse);
      expect(vlessEncryptionIsZeroRtt('none'), isFalse);
      expect(vlessEncryptionForceOneRtt('none'), '');
    });
  });

  group('#4 fingerprint memory', () {
    test('remembered wins only with gate on and no pin', () {
      expect(
        rememberedFingerprint(
          gateOn: true,
          profileFingerprint: '',
          profileId: 'p1',
          memory: {'p1': 'safari'},
        ),
        'safari',
      );
      expect(
        rememberedFingerprint(
          gateOn: false,
          profileFingerprint: '',
          profileId: 'p1',
          memory: {'p1': 'safari'},
        ),
        '',
      );
      expect(
        rememberedFingerprint(
          gateOn: true,
          profileFingerprint: 'chrome',
          profileId: 'p1',
          memory: {'p1': 'safari'},
        ),
        '',
      );
    });
    test('cycle wraps, pinned never cycles', () {
      expect(
        nextFingerprintToTry('chrome', tlsFingerprintRotationSet),
        'firefox',
      );
      expect(nextFingerprintToTry('ios', tlsFingerprintRotationSet), 'chrome');
      expect(nextFingerprintToTry('edge', tlsFingerprintRotationSet), '');
    });
  });
}
