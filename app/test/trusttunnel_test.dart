// TrustTunnel (2026-12-13, owner order): tt:// import
// (official TLV deep link + Throne form), sidecar config
// golden, named errors, secret vaulting, settings gate
// default OFF, ping colour thresholds (green <=120,
// yellow 121-399, red >=400). Engine behaviour on device
// is the owner's verdict — nothing here claims it.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/xray/clash_import.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/trusttunnel_config.dart';
import 'package:firefox_vpn/xray/trusttunnel_link.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _dart(String rel) => File('lib/$rel').readAsStringSync();
String _kotlin(String rel) =>
    File('android/app/src/main/kotlin/com/ralysnd/ember/$rel')
        .readAsStringSync();

// --- TLV encoder (test-side mirror of DEEP_LINK.md) ---
List<int> _varint(int v) {
  if (v < 64) return [v];
  if (v < 16384) return [0x40 | (v >> 8), v & 0xff];
  return [0x80 | (v >> 24), (v >> 16) & 0xff, (v >> 8) & 0xff, v & 0xff];
}

List<int> _tlv(int tag, List<int> value) => [
  ..._varint(tag),
  ..._varint(value.length),
  ...value,
];

List<int> _str(int tag, String v) => _tlv(tag, utf8.encode(v));

String _deepLink(List<int> payload) =>
    'tt://?${base64Url.encode(payload).replaceAll('=', '')}';

List<int> _minimalPayload() => [
  ..._tlv(0x00, _varint(2)),
  ..._str(0x01, 'vpn.example.com'),
  ..._str(0x02, '203.0.113.9:443'),
  ..._str(0x05, 'alice'),
  ..._str(0x06, 's3cret'),
];

Profile _tt({String options = ''}) => Profile(
  id: 'tt1',
  protocol: Protocol.trusttunnel,
  name: 'tt',
  address: '203.0.113.9',
  port: 443,
  username: 'alice',
  uuidOrPassword: 's3cret',
  sni: 'vpn.example.com',
  trustTunnelOptions: options,
);

void main() {
  group('TrustTunnel official deep link', () {
    test('minimal v2 link parses to a profile', () {
      final p = parseLink(_deepLink(_minimalPayload()));
      expect(p, isNotNull);
      expect(p!.protocol, Protocol.trusttunnel);
      expect(p.address, '203.0.113.9');
      expect(p.port, 443);
      expect(p.username, 'alice');
      expect(p.uuidOrPassword, 's3cret');
      expect(p.sni, 'vpn.example.com');
      expect(p.allowInsecure, isFalse);
      expect(p.trustTunnelOpts, isEmpty);
    });

    test('full link: http3, anti-dpi, custom sni, name, '
        'skip_verification, stored unapplied fields', () {
      final payload = [
        ..._minimalPayload(),
        ..._str(0x03, 'cdn.example.net'),
        ..._tlv(0x04, [0]),
        ..._tlv(0x07, [1]),
        ..._tlv(0x09, _varint(2)),
        ..._tlv(0x0a, [1]),
        ..._str(0x0b, 'aabb/ccdd'),
        ..._str(0x0c, 'My Server'),
        ..._tlv(0x0d, [..._varint(7), ...utf8.encode('8.8.8.8')]),
        ..._str(0x0e, 'https://alice:s3cret@vpn.example.com/sub'),
        ..._str(0x0f, 'deadbeef'),
        ..._str(0x40, 'future-field'), // unknown tag ignored
      ];
      final p = parseLink(_deepLink(payload))!;
      expect(p.name, 'My Server');
      expect(p.sni, 'cdn.example.net');
      expect(p.allowInsecure, isTrue);
      expect(p.trustTunnelOpts['quic'], isTrue);
      expect(p.trustTunnelOpts['antiDpi'], isTrue);
      expect(p.trustTunnelOpts['clientRandomPrefix'], 'aabb/ccdd');
      expect(p.trustTunnelOpts['subscriptionUrl'], contains('/sub'));
      expect(
        trustTunnelUnappliedFields(p),
        containsAll([
          'client_random_prefix',
          'client_random_auth_key',
          'dns_upstreams',
          'has_ipv6=false',
        ]),
      );
    });

    test('DER certificate chain becomes PEM', () {
      // Two minimal DER SEQUENCEs.
      final der = Uint8List.fromList([
        0x30,
        0x03,
        0x02,
        0x01,
        0x05,
        0x30,
        0x03,
        0x02,
        0x01,
        0x06,
      ]);
      final pem = derChainToPem(der)!;
      expect('BEGIN CERTIFICATE'.allMatches(pem).length, 2);
      final p = parseLink(
        _deepLink([..._minimalPayload(), ..._tlv(0x08, der)]),
      )!;
      expect(p.trustTunnelOpts['certificatePem'], pem);
      expect(derChainToPem(Uint8List.fromList([0x31, 0x00])), isNull);
      expect(
        parseLink(
          _deepLink([
            ..._minimalPayload(),
            ..._tlv(0x08, [0x31, 0x00]),
          ]),
        ),
        isNull,
      );
    });

    test('invalid shapes are refused, never throw', () {
      expect(parseLink('tt://?'), isNull);
      expect(parseLink('tt://?!!!not-base64!!!'), isNull);
      expect(
        parseLink(_deepLink([0x01, 0x7f, 0x41])),
        isNull,
        reason: 'truncated TLV',
      );
      expect(
        parseLink(_deepLink([..._tlv(0x00, _varint(3)), ..._minimalPayload()])),
        isNull,
        reason: 'version newer than 2',
      );
      expect(
        parseLink(_deepLink([..._minimalPayload(), ..._tlv(0x09, _varint(9))])),
        isNull,
        reason: 'unknown upstream protocol',
      );
      expect(
        parseLink(
          _deepLink([
            ..._minimalPayload(),
            ..._tlv(0x07, [1, 0]),
          ]),
        ),
        isNull,
        reason: 'bool must be one byte',
      );
      // Subscription-only: no static fields.
      expect(
        parseLink(_deepLink(_str(0x0e, 'https://u:p@h.example/sub'))),
        isNull,
      );
      // Missing password.
      expect(
        parseLink(
          _deepLink([
            ..._str(0x01, 'vpn.example.com'),
            ..._str(0x02, '203.0.113.9:443'),
            ..._str(0x05, 'alice'),
          ]),
        ),
        isNull,
      );
      // Bad address port.
      expect(
        parseLink(
          _deepLink([
            ..._str(0x01, 'vpn.example.com'),
            ..._str(0x02, '203.0.113.9:99999'),
            ..._str(0x05, 'alice'),
            ..._str(0x06, 's3cret'),
          ]),
        ),
        isNull,
      );
    });

    test('ipv6 address entry and bare host default port', () {
      final p = parseLink(
        _deepLink([
          ..._str(0x01, 'vpn.example.com'),
          ..._str(0x02, '[2001:db8::1]:8443'),
          ..._str(0x05, 'alice'),
          ..._str(0x06, 's3cret'),
        ]),
      )!;
      expect(p.address, '2001:db8::1');
      expect(p.port, 8443);
    });
  });

  group('TrustTunnel Throne-form link', () {
    test('user:pass@host:port with query', () {
      final p = parseLink(
        'tt://alice:s3cret@203.0.113.9:443'
        '?sni=vpn.example.com&quic=1&anti_dpi=1&insecure=1#Node',
      )!;
      expect(p.protocol, Protocol.trusttunnel);
      expect(p.name, 'Node');
      expect(p.username, 'alice');
      expect(p.sni, 'vpn.example.com');
      expect(p.allowInsecure, isTrue);
      expect(p.trustTunnelOpts['quic'], isTrue);
      expect(p.trustTunnelOpts['antiDpi'], isTrue);
    });

    test('missing credential half is refused', () {
      expect(parseLink('tt://alice@203.0.113.9:443'), isNull);
      expect(parseLink('tt://alice:@203.0.113.9:443'), isNull);
      expect(parseLink('tt://:s3cret@203.0.113.9:443'), isNull);
    });

    test('share codec round-trips', () {
      final p = _tt(options: jsonEncode({'quic': true, 'antiDpi': true}))
        ..allowInsecure = true;
      final link = profileToLink(p);
      expect(link, startsWith('tt://alice:s3cret@203.0.113.9:443?'));
      final back = parseLink(link)!;
      expect(back.username, 'alice');
      expect(back.uuidOrPassword, 's3cret');
      expect(back.sni, 'vpn.example.com');
      expect(back.allowInsecure, isTrue);
      expect(back.trustTunnelOpts['quic'], isTrue);
      expect(back.trustTunnelOpts['antiDpi'], isTrue);
    });

    test('clash entry imports', () {
      final p = clashEntryToProfile({
        'name': 'tt-clash',
        'type': 'trusttunnel',
        'server': '203.0.113.9',
        'port': 443,
        'username': 'alice',
        'password': 's3cret',
        'sni': 'vpn.example.com',
        'skip-cert-verify': true,
        'quic': true,
      }, 'c1')!;
      expect(p.protocol, Protocol.trusttunnel);
      expect(p.username, 'alice');
      expect(p.allowInsecure, isTrue);
      expect(p.trustTunnelOpts['quic'], isTrue);
    });
  });

  group('TrustTunnel sidecar config', () {
    test('H2 golden', () {
      final cfg = buildTrustTunnelConfig(_tt());
      expect(cfg['inbounds'], [
        {
          'type': 'mixed',
          'tag': 'in',
          'listen': '127.0.0.1',
          'listen_port': 20867,
        },
      ]);
      expect(cfg['outbounds'], [
        {
          'type': 'trusttunnel',
          'tag': 'proxy',
          'server': '203.0.113.9',
          'server_port': 443,
          'username': 'alice',
          'password': 's3cret',
          'tls': {
            'enabled': true,
            'server_name': 'vpn.example.com',
            'alpn': ['h2'],
            'utls': {'enabled': true, 'fingerprint': 'chrome'},
          },
        },
      ]);
      expect(cfg['route'], {
        'final': 'proxy',
        'default_domain_resolver': {'server': 'dns-local-bootstrap'},
      });
      expect(cfg['experimental'], {
        'monitoring': {'interval': '24h'},
      });
      expect(trustTunnelListenPort, 20867);
    });

    test('H3 golden: quic, h3 alpn, no utls', () {
      final cfg = buildTrustTunnelConfig(
        _tt(options: jsonEncode({'quic': true, 'antiDpi': true})),
      );
      final out = (cfg['outbounds'] as List).first as Map;
      expect(out['quic'], isTrue);
      final tls = out['tls'] as Map;
      expect(tls['alpn'], ['h3']);
      expect(tls.containsKey('utls'), isFalse);
      // Build 2198 (2197 audit): fragment is a TLS-record
      // effect, meaningless on HTTP/3 — no longer emitted
      // there (the golden previously pinned the bug).
      expect(tls.containsKey('fragment'), isFalse);
    });

    test('log level capped at warn (privacy: no destinations)', () {
      for (final level in ['debug', 'info', 'warning']) {
        final cfg = buildTrustTunnelConfig(_tt(), logLevel: level);
        expect((cfg['log'] as Map)['level'], 'warn', reason: level);
      }
      final off = buildTrustTunnelConfig(_tt(), logLevel: 'none');
      expect((off['log'] as Map)['disabled'], isTrue);
    });

    test('named errors', () {
      expect(trustTunnelConfigError(_tt()), isNull);
      expect(
        trustTunnelConfigError(_tt()..username = ''),
        contains('username'),
      );
      expect(
        trustTunnelConfigError(_tt()..uuidOrPassword = ''),
        contains('password'),
      );
      expect(
        trustTunnelConfigError(_tt()..address = ''),
        contains('server address'),
      );
      expect(
        trustTunnelConfigError(_tt()..port = 0),
        contains('valid server port'),
      );
      expect(
        trustTunnelConfigError(_tt()..sni = ''),
        contains('server name'),
        reason: 'IP address without SNI',
      );
      expect(
        trustTunnelConfigError(
          _tt()
            ..address = 'vpn.example.com'
            ..sni = '',
        ),
        isNull,
        reason: 'hostname address needs no separate SNI',
      );
    });
  });

  group('TrustTunnel storage + gate', () {
    test('credentials are vaulted secrets', () {
      expect(profileSecretFields, contains('username'));
      expect(profileSecretFields, contains('trustTunnelOptions'));
      expect(profileSecretFields, contains('uuidOrPassword'));
      final json = _tt(
        options: jsonEncode({'subscriptionUrl': 'https://u:p@h/sub'}),
      ).toJson();
      final secrets = extractProfileSecrets(json);
      expect(secrets['username'], 'alice');
      expect(secrets['uuidOrPassword'], 's3cret');
      expect(secrets['trustTunnelOptions'], contains('subscriptionUrl'));
      final scrubbed = scrubProfileJson(json);
      expect(scrubbed['username'], '');
      expect(scrubbed['uuidOrPassword'], '');
      expect(scrubbed['trustTunnelOptions'], '');
      final restored = applyProfileSecrets(scrubbed, secrets);
      expect(restored['username'], 'alice');
    });

    test('settings gate defaults OFF and persists', () {
      final s = XraySettings();
      expect(s.trustTunnelEnabled, isFalse);
      s.trustTunnelEnabled = true;
      final back = XraySettings.fromJson(s.toJson());
      expect(back.trustTunnelEnabled, isTrue);
    });

    test('profile JSON round-trips options', () {
      final p = _tt(options: jsonEncode({'quic': true}));
      final back = Profile.fromJson(p.toJson());
      expect(back.protocol, Protocol.trusttunnel);
      expect(back.trustTunnelOpts['quic'], isTrue);
      expect(back.username, 'alice');
    });

    test('native face pins', () {
      final core = _kotlin('TrustTunnelBoxCore.kt');
      expect(core, contains('libName = "libsudokubox.so"'));
      expect(core, contains('dirName = "trusttunnel"'));
      expect(core, contains('port = 20867'));
      final main = _kotlin('MainActivity.kt');
      expect(main, contains('"trustTunnelBoxStart"'));
      expect(main, contains('"trustTunnelBoxStop"'));
      expect(main, contains('"trustTunnelBoxState"'));
      expect(
        _kotlin('EmberApplication.kt'),
        contains('TrustTunnelBoxCore.reapOrphan'),
      );
      final controller = _dart('xray/xray_controller.dart');
      expect(controller, contains("'trusttunnel-off'"));
      expect(controller, contains('trustTunnelServed'));
      // QR import routes through parseLink — tt:// works
      // there with no QR-specific change.
      expect(_dart('ui/ember/qr_pages.dart'), contains('parseLink(code)'));
    });
  });

  group('ping colour thresholds', () {
    test('green <=120, yellow 121-399, red >=400', () {
      expect(pingColor(0), MapUi.pingGreen);
      expect(pingColor(120), MapUi.pingGreen);
      expect(pingColor(121), MapUi.pingYellow);
      expect(pingColor(399), MapUi.pingYellow);
      expect(pingColor(400), Ember.red);
      expect(pingColor(2000), Ember.red);
      expect(pingColor(-1), Ember.faint);
      expect(mapPingColor(120), MapUi.pingGreen);
      expect(mapPingColor(400), Ember.red);
    });
  });
}
