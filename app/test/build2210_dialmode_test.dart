/// Build 2210 lane B: dialMode (Decoy222.domain /
/// oob.0 / ttl.10) preserved verbatim on EVERY import
/// route, shown/edited for every stream protocol,
/// emitted as sockopt.dialMode on every relevant
/// outbound, and round-tripped on export. Default OFF:
/// empty dialMode emits/writes nothing anywhere.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/clash_import.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/shapes.dart';
import 'package:firefox_vpn/xray/singbox_config.dart';
import 'package:firefox_vpn/xray/sub_pipeline.dart';
import 'package:firefox_vpn/xray/wg_conf.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

const decoy = 'Decoy222.auto.chatgpt.com';
const uuid = 'b831381d-6324-4d53-ad4f-8cda48b30811';
const wgKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';

String b64(String s) => base64.encode(utf8.encode(s));

Map<String, dynamic> sockoptOf(Map<String, dynamic> outbound) =>
    ((outbound['streamSettings'] as Map)['sockopt'] as Map)
        .cast<String, dynamic>();

void main() {
  group('link import preserves dialMode verbatim (2210)', () {
    final links = <String, String>{
      'vless':
          'vless://$uuid@example.com:443?security=tls&sni=example.com'
          '&dialMode=$decoy#n',
      'vmess-json':
          'vmess://${b64(jsonEncode({'v': '2', 'ps': 'n', 'add': 'example.com', 'port': '443', 'id': uuid, 'net': 'tcp', 'tls': 'tls', 'dialMode': decoy}))}',
      'vmess-query':
          'vmess://$uuid@example.com:443?security=tls&dialMode=$decoy#n',
      'trojan': 'trojan://pass@example.com:443?dialMode=$decoy#n',
      'ss':
          'ss://${b64('aes-256-gcm:pass')}@example.com:8388'
          '?plugin=obfs-local&dialMode=$decoy#n',
      'hy2': 'hysteria2://pass@example.com:443?dialMode=$decoy#n',
      'hy2-alias': 'hy2://pass@example.com:443?dialMode=ttl.10#n',
      'wg':
          'wireguard://${Uri.encodeComponent(wgKey)}@example.com:51820'
          '?publickey=${Uri.encodeComponent(wgKey)}&address=172.16.0.2/32'
          '&dialMode=$decoy#n',
      'tuic': 'tuic://$uuid:pass@example.com:443?dialMode=$decoy#n',
      'anytls': 'anytls://pass@example.com:443?dialMode=$decoy#n',
      'socks-auth':
          'socks://${b64('user:pass')}@example.com:1080?dialMode=$decoy#n',
      'socks-noauth': 'socks://example.com:1080?dialMode=oob.0#n',
      'socks5': 'socks5://user:pass@example.com:1080?dialMode=$decoy#n',
      'http-auth': 'http://user:pass@example.com:8080?dialMode=$decoy#n',
      'http-noauth': 'http://example.com:8080?dialMode=ttl.10#n',
      'naive': 'naive+https://user:pass@example.com:443?dialMode=$decoy#n',
      'snell': 'snell://pass@example.com:443?version=4&dialMode=$decoy#n',
      'mieru': 'mieru://user:pass@example.com:443?dialMode=$decoy#n',
      'ssh': 'ssh://user:pass@example.com:22?dialMode=$decoy#n',
      'sudoku': 'sudoku://key@example.com:443?dialMode=$decoy#n',
      'tt': 'tt://user:pass@example.com:443?dialMode=$decoy#n',
      'openconnect':
          'openconnect://user:pass@example.com:443?dialMode=$decoy#n',
      'tailscale': 'tailscale://authkey@tailnet?dialMode=$decoy#n',
    };
    for (final e in links.entries) {
      test(e.key, () {
        final p = parseLink(e.value);
        expect(p, isNotNull, reason: e.value);
        final expected = e.value.contains('dialMode=ttl.10')
            ? 'ttl.10'
            : e.value.contains('dialMode=oob.0')
            ? 'oob.0'
            : decoy;
        expect(p!.dialMode, expected);
      });
    }

    test('case is never folded (EXACT rule)', () {
      final p = parseLink(
        'ss://${b64('aes-256-gcm:pass')}@example.com:8388'
        '?dialMode=Decoy222.Example.COM#n',
      );
      expect(p!.dialMode, 'Decoy222.Example.COM');
    });

    test('http subscription URL still refused (2097 guard)', () {
      expect(
        parseLink('https://example.com/sub?token=abc&dialMode=$decoy'),
        isNull,
      );
      expect(parseLink('https://example.com:8443/path'), isNull);
    });

    test('no dialMode parameter reads as empty (default OFF)', () {
      expect(parseLink('trojan://pass@example.com:443#n')!.dialMode, isEmpty);
      expect(Profile(id: 'x', protocol: Protocol.vless).dialMode, isEmpty);
    });

    test('QR route is parseLink: a scanned ss Decoy222 link keeps it', () {
      // qr_pages.dart hands the scanned text to parseLink /
      // parseWgConf / importBackup — the same parsers pinned
      // here, so the scan route cannot diverge.
      final p = parseLink(links['ss']!);
      expect(p!.dialMode, decoy);
    });
  });

  group('clash import preserves dialMode (2210)', () {
    test('every entry type, both spellings', () {
      final yaml =
          '''
proxies:
  - {name: a, type: vless, server: example.com, port: 443, uuid: $uuid, tls: true, dialMode: $decoy}
  - {name: b, type: ss, server: example.com, port: 8388, cipher: aes-256-gcm, password: pass, dial-mode: ttl.10}
  - {name: c, type: hysteria2, server: example.com, port: 443, password: pass, dialMode: $decoy}
  - {name: d, type: tuic, server: example.com, port: 443, uuid: $uuid, password: pass, dialMode: oob.0}
  - {name: e, type: anytls, server: example.com, port: 443, password: pass, dialMode: $decoy}
  - {name: f, type: socks5, server: example.com, port: 1080, dialMode: $decoy}
  - {name: g, type: http, server: example.com, port: 8080, dialMode: ttl.10}
  - {name: h, type: wireguard, server: example.com, port: 51820, private-key: $wgKey, public-key: $wgKey, ip: 172.16.0.2, dialMode: $decoy}
  - {name: i, type: trojan, server: example.com, port: 443, password: pass}
''';
      final result = parseClashYaml(yaml, newProfileId);
      expect(result.profiles, hasLength(9));
      expect(result.profiles.map((p) => p.dialMode).toList(), [
        decoy,
        'ttl.10',
        decoy,
        'oob.0',
        decoy,
        decoy,
        'ttl.10',
        decoy,
        '',
      ]);
    });
  });

  group('config-JSON sockopt import (2210)', () {
    Map<String, dynamic> doc(String protocol, Map<String, dynamic> settings) =>
        {
          'remarks': 'n',
          'outbounds': [
            {
              'tag': 'proxy',
              'protocol': protocol,
              'settings': settings,
              'streamSettings': {
                'network': 'tcp',
                'security': 'tls',
                'sockopt': {'dialMode': decoy},
              },
            },
          ],
        };

    test('every outbound shape reads streamSettings.sockopt.dialMode', () {
      final docs = [
        doc('vless', {
          'vnext': [
            {
              'address': 'example.com',
              'port': 443,
              'users': [
                {'id': uuid},
              ],
            },
          ],
        }),
        doc('vmess', {
          'vnext': [
            {
              'address': 'example.com',
              'port': 443,
              'users': [
                {'id': uuid},
              ],
            },
          ],
        }),
        doc('trojan', {
          'servers': [
            {'address': 'example.com', 'port': 443, 'password': 'pass'},
          ],
        }),
        doc('shadowsocks', {
          'servers': [
            {
              'address': 'example.com',
              'port': 8388,
              'method': 'aes-256-gcm',
              'password': 'pass',
            },
          ],
        }),
        doc('socks', {
          'servers': [
            {'address': 'example.com', 'port': 1080},
          ],
        }),
        doc('http', {
          'servers': [
            {'address': 'example.com', 'port': 8080},
          ],
        }),
        doc('wireguard', {
          'secretKey': wgKey,
          'address': ['172.16.0.2/32'],
          'peers': [
            {'publicKey': wgKey, 'endpoint': 'example.com:51820'},
          ],
        }),
        doc('hysteria', {'address': 'example.com', 'port': 443}),
      ];
      final profiles = parseSubscription(jsonEncode(docs));
      expect(profiles, hasLength(docs.length));
      for (final p in profiles) {
        expect(p.dialMode, decoy, reason: '${p.protocol}');
      }
    });

    test('a non-string sockopt dialMode reads as absent, never throws', () {
      final d = doc('trojan', {
        'servers': [
          {'address': 'example.com', 'port': 443, 'password': 'pass'},
        ],
      });
      ((d['outbounds'] as List).first as Map)['streamSettings'] = {
        'sockopt': {'dialMode': 222},
      };
      final profiles = parseSubscription(jsonEncode(d));
      expect(profiles.single.dialMode, isEmpty);
    });
  });

  group('subscription + backup routes (2210)', () {
    test('raw and base64 link lists keep dialMode per profile', () {
      final body =
          'ss://${b64('aes-256-gcm:pass')}@example.com:8388?dialMode=$decoy#a\n'
          'http://example.com:8080?dialMode=ttl.10#b\n';
      for (final variant in [body, b64(body)]) {
        final profiles = parseSubscription(variant);
        expect(profiles.map((p) => p.dialMode), [decoy, 'ttl.10']);
      }
    });

    test('backup document round-trip keeps dialMode (profile + warp)', () {
      final p = Profile(
        id: 'p1',
        protocol: Protocol.shadowsocks,
        address: 'example.com',
        port: 8388,
        method: 'aes-256-gcm',
        uuidOrPassword: 'pass',
        dialMode: decoy,
      );
      // The backup document is the store document: profiles
      // ride Profile.toJson, restore reads Profile.fromJson.
      final backup = jsonEncode({
        'schemaVersion': 1,
        'profiles': [p.toJson()],
        'warpProfile': (WarpProfile()..dialMode = 'oob.0').toJson(),
      });
      final decoded = (jsonDecode(backup) as Map).cast<String, dynamic>();
      final restored = Profile.fromJson(
        ((decoded['profiles'] as List).first as Map).cast<String, dynamic>(),
      );
      expect(restored.dialMode, decoy);
      final warp = WarpProfile.fromJson(
        (decoded['warpProfile'] as Map).cast<String, dynamic>(),
      );
      expect(warp.dialMode, 'oob.0');
    });

    test('wg .conf DialMode key imports, exports, is not an extra', () {
      final conf =
          '[Interface]\nPrivateKey = $wgKey\nAddress = 172.16.0.2/32\n'
          'DialMode = $decoy\n\n[Peer]\nPublicKey = $wgKey\n'
          'Endpoint = example.com:51820\nAllowedIPs = 0.0.0.0/0\n';
      final result = parseWgConf(conf, baseName: 'wg', idFor: newProfileId);
      final p = result.profiles.single;
      expect(p.dialMode, decoy);
      expect(p.wgExtraKeys, isNot(contains('dialmode')));
      expect(wgConfFromProfile(p), contains('DialMode = $decoy'));
      final again = parseWgConf(
        wgConfFromProfile(p),
        baseName: 'wg',
        idFor: newProfileId,
      );
      expect(again.profiles.single.dialMode, decoy);
    });
  });

  group('export round-trip (2210)', () {
    Profile prof(Protocol protocol) => Profile(
      id: 'p-${protocol.name}',
      name: 'n',
      protocol: protocol,
      address: 'example.com',
      port: 443,
      uuidOrPassword: protocol == Protocol.tuic ? uuid : 'pass',
      method: protocol == Protocol.tuic ? 'pass' : 'aes-256-gcm',
      username: 'user',
      secretKey: wgKey,
      peerPublicKey: wgKey,
      localAddress: '172.16.0.2/32',
      security: 'tls',
      sni: 'example.com',
      tailscaleAuthKey: 'authkey',
      sshUser: 'user',
      sshPassword: 'pass',
      dialMode: decoy,
    );

    for (final protocol in Protocol.values) {
      test('${protocol.name} share link round-trips dialMode', () {
        final link = profileToLink(prof(protocol));
        // VMess carries it inside the base64 JSON, the
        // rest as a query parameter.
        if (protocol != Protocol.vmess) {
          expect(link, contains('dialMode='), reason: link);
        }
        final back = parseLink(link);
        expect(back, isNotNull, reason: link);
        expect(back!.dialMode, decoy, reason: link);
      });
    }

    test('empty dialMode exports no parameter (default OFF)', () {
      for (final protocol in Protocol.values) {
        final p = prof(protocol)..dialMode = '';
        expect(
          profileToLink(p),
          isNot(contains('dialMode')),
          reason: protocol.name,
        );
      }
    });

    test('refresh identity strips dialMode (provider/user edits match)', () {
      final withMode = prof(Protocol.shadowsocks);
      final without = prof(Protocol.shadowsocks)..dialMode = '';
      expect(profileIdentityLink(withMode), profileIdentityLink(without));
      final httpWith = prof(Protocol.http);
      final httpWithout = prof(Protocol.http)..dialMode = '';
      expect(profileIdentityLink(httpWith), profileIdentityLink(httpWithout));
    });
  });

  group('config_builder sockopt.dialMode (2210)', () {
    Profile prof(Protocol protocol) => Profile(
      id: 'p-${protocol.name}',
      name: 'n',
      protocol: protocol,
      address: 'example.com',
      port: 443,
      uuidOrPassword: uuid,
      method: 'aes-256-gcm',
      username: 'user',
      secretKey: wgKey,
      peerPublicKey: wgKey,
      localAddress: '172.16.0.2/32',
      security: 'tls',
      sni: 'example.com',
      dialMode: decoy,
    );

    for (final protocol in [
      Protocol.vless,
      Protocol.vmess,
      Protocol.trojan,
      Protocol.shadowsocks,
      Protocol.wireguard,
      Protocol.hysteria2,
      Protocol.socks,
      Protocol.http,
    ]) {
      test('${protocol.name} outbound carries sockopt.dialMode', () {
        final out = buildOutbound(prof(protocol), XraySettings());
        expect(out, isNotNull);
        expect(sockoptOf(out!)['dialMode'], decoy);
      });

      test('${protocol.name} empty dialMode emits no key', () {
        final p = prof(protocol)..dialMode = '';
        final out = buildOutbound(p, XraySettings());
        expect(sockoptOf(out!).containsKey('dialMode'), isFalse);
      });
    }

    test('plain http (no TLS) carries it too', () {
      final p = prof(Protocol.http)..security = '';
      expect(sockoptOf(buildOutbound(p, XraySettings())!)['dialMode'], decoy);
    });

    test('tunnel + test + balancer configs carry it (ss)', () {
      final p = prof(Protocol.shadowsocks);
      Map<String, dynamic> proxyOf(String config) =>
          ((jsonDecode(config) as Map)['outbounds'] as List)
              .cast<Map>()
              .map((e) => e.cast<String, dynamic>())
              .firstWhere((o) => (o['tag'] as String).startsWith('proxy'));
      expect(
        sockoptOf(proxyOf(buildTunnelConfig(p, XraySettings())))['dialMode'],
        decoy,
      );
      expect(
        sockoptOf(proxyOf(buildTestConfig(p, XraySettings())))['dialMode'],
        decoy,
      );
      final other = prof(Protocol.shadowsocks)..id = 'p-other';
      expect(
        sockoptOf(
          proxyOf(buildBalancerTunnelConfig([p, other], XraySettings())),
        )['dialMode'],
        decoy,
      );
    });

    test('fragment chain: both hops carry it, dialerProxy survives', () {
      // PIN UPDATED by build 2259 (scan M14): fragment
      // applies to TLS-stream protocols only, not SS.
      final p = prof(Protocol.trojan);
      final s = XraySettings()..fragmentEnabled = true;
      final config = (jsonDecode(buildTunnelConfig(p, s)) as Map)
          .cast<String, dynamic>();
      final outbounds = (config['outbounds'] as List).cast<Map>().map(
        (e) => e.cast<String, dynamic>(),
      );
      final proxy = outbounds.firstWhere((o) => o['tag'] == 'proxy');
      expect(sockoptOf(proxy)['dialMode'], decoy);
      expect(sockoptOf(proxy)['dialerProxy'], 'frag');
      final frag = outbounds.firstWhere((o) => o['tag'] == 'frag');
      expect(sockoptOf(frag)['dialMode'], decoy);
    });

    test('WARP guard: exit node keeps warp dialMode, proxy keeps its own', () {
      // PIN UPDATED by build 2259 (scan H1): SS+WARP
      // underlay is builder-locked; trojan carries it.
      final p = prof(Protocol.trojan);
      final warp = WarpProfile()..dialMode = 'oob.0';
      final config = (jsonDecode(
        buildTunnelConfig(p, XraySettings(), warpUnderlay: true, warp: warp),
      ) as Map).cast<String, dynamic>();
      final outbounds = (config['outbounds'] as List).cast<Map>().map(
        (e) => e.cast<String, dynamic>(),
      );
      final exit = outbounds.firstWhere((o) => o['tag'] == 'exit-node');
      expect(sockoptOf(exit)['dialMode'], 'oob.0');
      final proxy = outbounds.firstWhere((o) => o['tag'] == 'proxy');
      expect(sockoptOf(proxy)['dialMode'], decoy);
    });
  });

  group('editor presets + protocol coverage (2210)', () {
    test('preset chips: Decoy222 auto, oob.0, ttl.10 exact', () {
      expect(dialModeFieldPresets, contains(decoy));
      expect(dialModeFieldPresets, contains('oob.0'));
      expect(dialModeFieldPresets, contains('ttl.10'));
    });

    test('patched-core section covers all stream protocols', () {
      final src = File('lib/ui/ember/profile_editor.dart').readAsStringSync();
      // Rescan 2210 L-1/L-2: the patched-core section
      // (preset chips + core-checked caption) is only for
      // the core-dialed eight; tuic/anytls and every other
      // sidecar protocol get the unapplied section.
      final start = src.indexOf('final dialModeAppliedProtocols');
      expect(start, greaterThanOrEqualTo(0));
      final block = src.substring(
        start,
        src.indexOf('}.contains(proto);', start),
      );
      for (final name in [
        'vless',
        'vmess',
        'trojan',
        'shadowsocks',
        'wireguard',
        'hysteria2',
        'socks',
        'http',
      ]) {
        expect(block, contains('Protocol.$name'), reason: name);
      }
      for (final name in ['tuic', 'anytls']) {
        expect(block, isNot(contains('Protocol.$name')), reason: name);
      }
      expect(src, contains('if (dialModeAppliedProtocols)'));
      expect(src, contains('if (!dialModeAppliedProtocols)'));
      expect(src, contains('for (final preset in dialModeFieldPresets)'));
      // The field binds and reads back exact text (no trim).
      expect(src, contains("_field('dialMode', _p.dialMode)"));
      expect(src, contains("..dialMode = _fields['dialMode']?.text ?? ''"));
    });

    test('plain vs Decoy222 variant are not import duplicates', () {
      Profile variant(String mode) => Profile(
        id: 'v-$mode',
        protocol: Protocol.shadowsocks,
        address: 'example.com',
        port: 8388,
        method: 'aes-256-gcm',
        uuidOrPassword: 'pass',
        dialMode: mode,
      );
      expect(
        profileImportKey(variant('')),
        isNot(profileImportKey(variant(decoy))),
      );
      expect(
        profileImportKey(variant(decoy)),
        profileImportKey(variant(decoy)),
      );
      final deduped = dedupeProfiles([
        variant(''),
        variant(decoy),
        variant(decoy),
      ]);
      expect(deduped.kept, hasLength(2));
      expect(deduped.removed, hasLength(1));
    });

    test('anytls dialMode is named unapplied on the sidecar', () {
      final p = Profile(
        id: 'a',
        protocol: Protocol.anytls,
        address: 'example.com',
        dialMode: decoy,
      );
      expect(anyTlsUnappliedFields(p).join(' '), contains('dialMode'));
    });
  });
}
