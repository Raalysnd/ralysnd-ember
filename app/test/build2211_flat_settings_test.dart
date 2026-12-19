/// Build 2211 regression lock: Xray core v26.12.15 REMOVED
/// settings.vnext (vless/vmess) and settings.servers
/// (trojan/ss/socks/http); emitting them exits code 23
/// (owner device verdict 2210, no config connected).
/// Every generated outbound is FLAT settings, matching
/// PattNG/ArasClient and the owner's golden sample
/// (sanitized: no credentials).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/config_mixins.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

const uuid = '11111111-2222-3333-4444-555555555555';
const wgKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';

Profile prof(Protocol protocol) => Profile(
  id: 'p-${protocol.name}',
  name: 'n',
  protocol: protocol,
  address: '188.114.99.0',
  port: 443,
  uuidOrPassword: protocol == Protocol.vless || protocol == Protocol.vmess
      ? uuid
      : 'pass',
  method: 'aes-256-gcm',
  username: 'user',
  secretKey: wgKey,
  peerPublicKey: wgKey,
  localAddress: '172.16.0.2/32',
  network: 'ws',
  security: 'tls',
  sni: 'chatgpt.com',
  host: 'chatgpt.com',
  path: '/',
  dialMode: 'Decoy222.auto-ipopt.chatgpt.com',
);

void main() {
  group('flat outbound settings (2211)', () {
    for (final protocol in [
      Protocol.vless,
      Protocol.vmess,
      Protocol.trojan,
      Protocol.shadowsocks,
      Protocol.socks,
      Protocol.http,
    ]) {
      test('${protocol.name}: flat, no vnext/servers', () {
        final out = buildOutbound(prof(protocol), XraySettings())!;
        final settings = (out['settings'] as Map).cast<String, dynamic>();
        expect(settings.containsKey('vnext'), isFalse);
        expect(settings.containsKey('servers'), isFalse);
        expect(settings['address'], '188.114.99.0');
        expect(settings['port'], 443);
      });
    }

    test('golden sample shape: vless ws+tls Decoy222', () {
      final out = buildOutbound(prof(Protocol.vless), XraySettings())!;
      final settings = (out['settings'] as Map).cast<String, dynamic>();
      expect(settings['id'], uuid);
      expect(settings['encryption'], 'none');
      final stream = (out['streamSettings'] as Map).cast<String, dynamic>();
      expect(stream['network'], 'ws');
      expect(stream['security'], 'tls');
      expect(
        (stream['sockopt'] as Map)['dialMode'],
        'Decoy222.auto-ipopt.chatgpt.com',
      );
    });

    test('no vnext/servers anywhere in tunnel/test/balancer', () {
      for (final protocol in [
        Protocol.vless,
        Protocol.vmess,
        Protocol.trojan,
        Protocol.shadowsocks,
        Protocol.socks,
        Protocol.http,
        Protocol.wireguard,
        Protocol.hysteria2,
      ]) {
        final p = prof(protocol);
        final other = prof(protocol)..id = 'p-other';
        for (final config in [
          buildTunnelConfig(p, XraySettings()),
          buildTestConfig(p, XraySettings()),
          buildBalancerTunnelConfig([p, other], XraySettings()),
          buildTunnelConfig(
            p,
            XraySettings(),
            warpUnderlay: true,
            warp: WarpProfile(),
          ),
          buildTunnelConfig(p, XraySettings(), warpOverlay: true),
        ]) {
          expect(config.contains('"vnext"'), isFalse, reason: protocol.name);
          // dns.servers is a list of strings, not outbound servers.
          final decoded = jsonDecode(config) as Map<String, dynamic>;
          for (final raw in decoded['outbounds'] as List) {
            final settings = (raw as Map)['settings'];
            if (settings is Map) {
              expect(
                settings.containsKey('servers'),
                isFalse,
                reason: '${protocol.name} ${raw['tag']}',
              );
            }
          }
        }
      }
    });

    test('sidecar socks outbound flat with users', () {
      final s = XraySettings()
        ..lanShareEnabled = true
        ..lanShareUser = 'u'
        ..lanSharePass = 'p';
      final out = sidecarProxyOutbound(20862, s);
      final settings = (out['settings'] as Map).cast<String, dynamic>();
      expect(settings['address'], '127.0.0.1');
      expect(settings['port'], 20862);
      expect(settings.containsKey('servers'), isFalse);
    });
  });

  group('flat JSON import (2211)', () {
    test('vless flat sample imports with dialMode', () {
      final doc = jsonEncode({
        'outbounds': [
          {
            'tag': 'proxy',
            'protocol': 'vless',
            'settings': {
              'address': '188.114.99.0',
              'port': 443,
              'id': uuid,
              'encryption': 'none',
            },
            'streamSettings': {
              'network': 'ws',
              'security': 'tls',
              'tlsSettings': {'serverName': 'chatgpt.com'},
              'wsSettings': {'path': '/'},
              'sockopt': {'dialMode': 'Decoy222.auto-ipopt.chatgpt.com'},
            },
          },
        ],
      });
      final p = parseSubscription(doc).firstOrNull;
      expect(p, isNotNull);
      expect(p!.address, '188.114.99.0');
      expect(p.uuidOrPassword, uuid);
      expect(p.dialMode, 'Decoy222.auto-ipopt.chatgpt.com');
    });

    test('trojan/ss/socks/http flat import', () {
      for (final protocol in ['trojan', 'shadowsocks', 'socks', 'http']) {
        final doc = jsonEncode({
          'outbounds': [
            {
              'protocol': protocol,
              'settings': {
                'address': 'example.com',
                'port': 443,
                'password': 'pass',
                'method': 'aes-256-gcm',
                'users': [
                  {'user': 'user', 'pass': 'pass'},
                ],
              },
            },
          ],
        });
        final p = parseSubscription(doc).firstOrNull;
        expect(p, isNotNull, reason: protocol);
        expect(p!.address, 'example.com', reason: protocol);
      }
    });
  });

  group('mixin translation (2211)', () {
    test('old vnext/allowInsecure/geosite shapes are translated', () {
      final base = <String, dynamic>{'outbounds': <dynamic>[]};
      final merged = applyConfigMixins(base, {
        'outbounds': [
          {
            'tag': 'extra',
            'protocol': 'vless',
            'settings': {
              'vnext': [
                {
                  'address': 'example.com',
                  'port': 443,
                  'users': [
                    {'id': '11111111-2222-3333-4444-555555555555', 'encryption': 'none'},
                  ],
                },
              ],
            },
            'streamSettings': {
              'tlsSettings': {
                'serverName': 'example.com',
                'allowInsecure': true,
              },
            },
          },
        ],
        'routing': {
          'rules': [
            {
              'domain': ['geosite:ir'],
            },
          ],
        },
        'dns': {
          'servers': ['1.1.1.1'],
        },
      });
      final text = jsonEncode(merged);
      expect(text, isNot(contains('vnext')));
      expect(text, isNot(contains('allowInsecure')));
      expect(text, contains('verifyPeerCertByName'));
      expect(text, contains('geosite:category-ir'));
      expect((merged['dns'] as Map)['servers'], ['1.1.1.1']);
    });
  });

  group('round1/2 regression locks (2211)', () {
    test('xhttp flat import keeps host/path/mode, vcn, multiplex', () {
      final doc = jsonEncode({
        'outbounds': [
          {
            'tag': 'proxy',
            'protocol': 'vless',
            'settings': {
              'address': 'example.com',
              'port': 443,
              'id': uuid,
              'encryption': 'none',
              'multiplex': {'concurrency': 2},
            },
            'streamSettings': {
              'network': 'xhttp',
              'security': 'tls',
              'tlsSettings': {
                'serverName': 'sni.example',
                'verifyPeerCertByName': 'real.example',
              },
              'xhttpSettings': {
                'host': 'cdn.example.com',
                'path': '/xh',
                'mode': 'stream-one',
              },
            },
          },
        ],
      });
      final p = parseSubscription(doc).firstOrNull!;
      expect(p.host, 'cdn.example.com');
      expect(p.path, '/xh');
      expect(p.mode, 'stream-one');
      expect(p.verifyPeerCertByName, 'real.example');
      expect(p.muxOverride, 'on');
      expect(p.muxConcurrency, 2);
      final out = buildOutbound(p, XraySettings())!;
      final settings = out['settings'] as Map;
      expect((settings['multiplex'] as Map)['concurrency'], 2);
      final tls = (out['streamSettings'] as Map)['tlsSettings'] as Map;
      expect(tls['verifyPeerCertByName'], 'real.example');
    });

    test('multiplex enabled:false imports as mux off; trojan ignored', () {
      String doc(String protocol) => jsonEncode({
            'outbounds': [
              {
                'tag': 'proxy',
                'protocol': protocol,
                'settings': {
                  'address': 'example.com',
                  'port': 443,
                  'id': uuid,
                  'encryption': 'none',
                  'password': 'pass',
                  'multiplex': {'enabled': false},
                },
                'streamSettings': {'network': 'tcp', 'security': 'none'},
              },
            ],
          });
      expect(parseSubscription(doc('vless')).firstOrNull!.muxOverride, 'off');
      expect(parseSubscription(doc('trojan')).firstOrNull!.muxOverride, '');
    });

    test('custom geosite:ir is translated in tunnel config', () {
      final p = Profile(
        id: 'p',
        name: 'n',
        protocol: Protocol.vless,
        address: 'example.com',
        port: 443,
        uuidOrPassword: uuid,
      );
      final s = XraySettings()..customDirectDomains = ['geosite:ir'];
      final cfg = buildTunnelConfig(p, s);
      expect(cfg, isNot(contains('geosite:ir"')));
      expect(cfg, contains('geosite:category-ir'));
    });
  });

    test('vcn preservation + xhttp key order in mixin normalize', () {
      for (final mixin in [
        {
          'tlsSettings': {
            'verifyPeerCertByName': 'real.example',
            'allowInsecure': true,
            'serverName': 'sni.example',
          },
        },
        {
          'tlsSettings': {
            'allowInsecure': true,
            'serverName': 'sni.example',
            'verifyPeerCertByName': 'real.example',
          },
        },
      ]) {
        final merged = applyConfigMixins(<String, dynamic>{}, mixin);
        final tls = merged['tlsSettings'] as Map;
        expect(tls['verifyPeerCertByName'], 'real.example');
        expect(tls.containsKey('allowInsecure'), isFalse);
      }
      final merged = applyConfigMixins(<String, dynamic>{}, {
        'streamSettings': {
          'network': 'http',
          'httpSettings': {'path': '/dl', 'host': 'h.example'},
          'xhttpSettings': {'mode': 'packet-up', 'path': '/keep'},
        },
      });
      final stream = merged['streamSettings'] as Map;
      expect(stream['network'], 'xhttp');
      final xh = stream['xhttpSettings'] as Map;
      expect(xh['mode'], 'packet-up');
      expect(xh['path'], '/keep');
      expect(xh['host'], 'h.example');
    });

    test('normalizer survives non-map httpSettings', () {
      final merged = applyConfigMixins(<String, dynamic>{}, {
        'streamSettings': {'network': 'http', 'httpSettings': 'x'},
        'dns': {'mux': true},
        'settings': {'password': 'geosite:ir'},
      });
      expect((merged['streamSettings'] as Map)['network'], 'xhttp');
      expect((merged['dns'] as Map)['mux'], isTrue);
      expect((merged['settings'] as Map)['password'], 'geosite:ir');
    });
}
