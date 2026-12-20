/// Build 2228: Zurvan engine — config conversion,
/// default OFF, dialMode handling.
///
/// dialMode/Decoy222 is PRESENT upstream at the pinned
/// commit (crates/zurvan-net/src/dial_mode.rs +
/// sockopt.dial_mode in the config schema), so profiles
/// carrying it convert with the spec carried verbatim;
/// an inexpressible spec refuses by name. Nothing is
/// silently dropped either way.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:firefox_vpn/zurvan/zurvan_config.dart';

Profile _vless({
  String network = 'tcp',
  String security = 'reality',
  String dialMode = '',
}) => Profile(
  id: 'p1',
  name: 'test',
  protocol: Protocol.vless,
  address: 'example.com',
  port: 443,
  uuidOrPassword: '550e8400-e29b-41d4-a716-446655440000',
  network: network,
  security: security,
  sni: 'www.microsoft.com',
  publicKey: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
  shortId: 'abcd',
  flow: 'xtls-rprx-vision',
  dialMode: dialMode,
);

Map<String, dynamic> _outbound(ZurvanConfigResult r) {
  expect(r.ok, isTrue, reason: r.error ?? '');
  final config = jsonDecode(r.json!) as Map<String, dynamic>;
  return (config['outbounds'] as List).first as Map<String, dynamic>;
}

void main() {
  group('default OFF', () {
    test('zurvanEnabled defaults false and round-trips', () {
      final s = XraySettings();
      expect(s.zurvanEnabled, isFalse);
      expect(s.toJson()['zurvanEnabled'], isFalse);
      final restored = XraySettings.fromJson({'zurvanEnabled': true});
      expect(restored.zurvanEnabled, isTrue);
      final absent = XraySettings.fromJson({});
      expect(absent.zurvanEnabled, isFalse);
    });
  });

  group('conversion', () {
    test('vless reality tcp: schema shape', () {
      final r = zurvanConfigForProfile(_vless());
      final config = jsonDecode(r.json!) as Map<String, dynamic>;
      final inbound = (config['inbounds'] as List).first as Map;
      expect(inbound['type'], 'mixed');
      expect(inbound['listen'], '127.0.0.1');
      expect(inbound['listen_port'], zurvanMixedPort);
      expect((config['route'] as Map)['final'], 'proxy');
      final out = _outbound(r);
      expect(out['type'], 'vless');
      expect(out['server'], 'example.com');
      expect(out['server_port'], 443);
      expect(out['flow'], 'xtls-rprx-vision');
      final tls = out['tls'] as Map;
      expect(tls['server_name'], 'www.microsoft.com');
      expect((tls['reality'] as Map)['short_id'], 'abcd');
      expect(out.containsKey('transport'), isFalse);
      expect(out.containsKey('sockopt'), isFalse);
    });

    test('vless ws+tls carries path/host/early data', () {
      final p = _vless(network: 'ws', security: 'tls')
        ..path = '/ws'
        ..host = 'cdn.example.com'
        ..wsEarlyData = 2048;
      final out = _outbound(zurvanConfigForProfile(p));
      final transport = out['transport'] as Map;
      expect(transport['type'], 'ws');
      expect(transport['path'], '/ws');
      expect(transport['host'], 'cdn.example.com');
      expect(transport['max_early_data'], 2048);
    });

    test('vless grpc and xhttp transports', () {
      final grpc = _vless(network: 'grpc', security: 'tls')
        ..serviceName = 'svc';
      expect(
        (_outbound(zurvanConfigForProfile(grpc))['transport'] as Map)['type'],
        'grpc',
      );
      final xhttp = _vless(network: 'xhttp', security: 'tls')
        ..path = '/xh'
        ..mode = 'stream-one';
      final transport =
          _outbound(zurvanConfigForProfile(xhttp))['transport'] as Map;
      expect(transport['type'], 'xhttp');
      expect(transport['mode'], 'stream-one');
    });

    test('trojan, shadowsocks, hysteria2, tuic, wireguard', () {
      final trojan = Profile(
        id: 't',
        protocol: Protocol.trojan,
        address: 'example.com',
        port: 443,
        uuidOrPassword: 'secret',
        security: 'tls',
        sni: 'example.com',
      );
      expect(_outbound(zurvanConfigForProfile(trojan))['type'], 'trojan');

      final ss = Profile(
        id: 's',
        protocol: Protocol.shadowsocks,
        address: 'example.com',
        port: 8388,
        method: 'aes-256-gcm',
        uuidOrPassword: 'secret',
      );
      final ssOut = _outbound(zurvanConfigForProfile(ss));
      expect(ssOut['type'], 'shadowsocks');
      expect(ssOut['method'], 'aes-256-gcm');

      final hy2 = Profile(
        id: 'h',
        protocol: Protocol.hysteria2,
        address: 'example.com',
        port: 443,
        uuidOrPassword: 'secret',
        obfs: 'salamander',
        obfsPassword: 'obfs-secret',
        hyMport: '20000-30000',
        sni: 'example.com',
      );
      final hyOut = _outbound(zurvanConfigForProfile(hy2));
      expect(hyOut['type'], 'hysteria2');
      expect((hyOut['obfs'] as Map)['type'], 'salamander');
      expect(hyOut['ports'], '20000-30000');

      final tuic = Profile(
        id: 'u',
        protocol: Protocol.tuic,
        address: 'example.com',
        port: 443,
        uuidOrPassword: '550e8400-e29b-41d4-a716-446655440000',
        method: 'tuic-password',
        congestionControl: 'bbr',
        sni: 'example.com',
      );
      final tuicOut = _outbound(zurvanConfigForProfile(tuic));
      expect(tuicOut['type'], 'tuic');
      expect(tuicOut['password'], 'tuic-password');
      expect(tuicOut['congestion_control'], 'bbr');

      final wg = Profile(
        id: 'w',
        protocol: Protocol.wireguard,
        address: 'example.com',
        port: 51820,
        secretKey: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
        peerPublicKey: 'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=',
        localAddress: '10.0.0.2/32',
      );
      final wgOut = _outbound(zurvanConfigForProfile(wg));
      expect(wgOut['type'], 'wire-guard');
      expect(wgOut['local_address'], ['10.0.0.2/32']);
    });

    test('unsupported protocol refuses by name', () {
      final p = Profile(
        id: 'x',
        protocol: Protocol.snell,
        address: 'example.com',
        port: 443,
      );
      final r = zurvanConfigForProfile(p);
      expect(r.ok, isFalse);
      expect(r.error, contains('Snell'));
    });

    test('security features Zurvan cannot honour refuse', () {
      final pinned = _vless(security: 'tls')..tlsCertPin = 'ab' * 32;
      expect(zurvanConfigForProfile(pinned).error, contains('pin'));
      final masked = _vless()..finalMask = '{"tcp":[]}';
      expect(zurvanConfigForProfile(masked).error, contains('finalmask'));
      final plugin = Profile(
        id: 's',
        protocol: Protocol.shadowsocks,
        address: 'example.com',
        port: 8388,
        method: 'aes-256-gcm',
        uuidOrPassword: 'secret',
        plugin: 'obfs-local;obfs=http',
      );
      expect(zurvanConfigForProfile(plugin).error, contains('plugin'));
    });
  });

  group('dialMode/Decoy222', () {
    test('valid spec is carried into sockopt.dial_mode', () {
      final out = _outbound(
        zurvanConfigForProfile(_vless(dialMode: 'oob:_,0;ttl4:64')),
      );
      expect((out['sockopt'] as Map)['dial_mode'], 'oob:_,0;ttl4:64');
    });

    test('inexpressible spec refuses, never drops', () {
      for (final spec in [
        'oob.0',
        'frag:1,2',
        'oob:999',
        'ttl:0',
        'oob:1;oob:2',
        'oob:',
      ]) {
        final r = zurvanConfigForProfile(_vless(dialMode: spec));
        expect(r.ok, isFalse, reason: spec);
        expect(r.error, contains('dialMode'), reason: spec);
      }
    });

    test('grammar validator accepts the upstream shapes', () {
      expect(zurvanDialModeError(''), isNull);
      expect(zurvanDialModeError('oob:0'), isNull);
      expect(zurvanDialModeError('oob6:_,255;ttl:1'), isNull);
      expect(zurvanDialModeError('ttl4:64;ttl6:64'), isNull);
    });
  });
}
