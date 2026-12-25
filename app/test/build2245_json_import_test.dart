import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/xray/json_import_2245.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/profile_validation.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String Function() ids() {
  var next = 0;
  return () => 'json-${next++}';
}

void main() {
  group('build 2245 SIP008 import', () {
    test('valid server imports with plugin and verbatim password', () {
      final result = parseSip008OrSingBox(
        jsonEncode({
          'version': 1,
          'servers': [
            {
              'remarks': 'Example SS',
              'server': 'ss.example.com',
              'server_port': '8388',
              'password': ' dummy password ',
              'method': 'aes-256-gcm',
              'plugin': 'v2ray-plugin',
              'plugin_opts': 'tls;host=cdn.example.com',
            },
          ],
        }),
        ids(),
      );

      expect(result, isNotNull);
      expect(result!.skipped, 0);
      expect(result.droppedDetours, 0);
      expect(result.profiles, hasLength(1));
      final profile = result.profiles.single;
      expect(profile.protocol, Protocol.shadowsocks);
      expect(profile.name, 'Example SS');
      expect(profile.address, 'ss.example.com');
      expect(profile.port, 8388);
      expect(profile.method, 'aes-256-gcm');
      expect(profile.uuidOrPassword, ' dummy password ');
      expect(profile.plugin, 'v2ray-plugin;tls;host=cdn.example.com');
    });

    test('invalid entries are skipped whole', () {
      final result = parseSip008OrSingBox(
        jsonEncode({
          'version': 1,
          'servers': [
            {
              'server': 'bad..example.com',
              'server_port': 8388,
              'password': 'dummy',
              'method': 'aes-256-gcm',
            },
            {
              'server': 'ss.example.com',
              'server_port': 70000,
              'password': 'dummy',
              'method': 'aes-256-gcm',
            },
            {
              'server': 'ss.example.com',
              'server_port': 8388.5,
              'password': 'dummy',
              'method': 'aes-256-gcm',
            },
            {
              'server': 'ss.example.com',
              'server_port': 8388,
              'password': '',
              'method': 'aes-256-gcm',
            },
            {
              'server': 'ss.example.com',
              'server_port': 8388,
              'password': 'dummy',
              'method': '',
            },
          ],
        }),
        ids(),
      );

      expect(result, isNotNull);
      expect(result!.profiles, isEmpty);
      expect(result.skipped, 5);
    });

    test('import cap is enforced', () {
      final servers = List.generate(
        kMaxImportedProfiles + 1,
        (i) => {
          'remarks': 'SS $i',
          'server': 'ss$i.example.com',
          'server_port': 8388,
          'password': 'dummy',
          'method': 'aes-256-gcm',
        },
      );
      final result = parseSip008OrSingBox(
        jsonEncode({'version': 1, 'servers': servers}),
        ids(),
      );

      expect(result!.profiles, hasLength(kMaxImportedProfiles));
      expect(result.skipped, 1);
    });

    test('parseSubscription routes SIP008 and base64 SIP008', () {
      final body = jsonEncode({
        'version': 1,
        'servers': [
          {
            'server': 'ss.example.com',
            'server_port': 8388,
            'password': 'dummy',
            'method': 'aes-256-gcm',
          },
        ],
      });

      final direct = parseSubscription(body);
      expect(direct, hasLength(1));
      expect(direct.single.protocol, Protocol.shadowsocks);
      expect(direct.single.name, isNotEmpty);

      final encoded = base64Encode(utf8.encode(body));
      final decoded = parseSubscription(encoded);
      expect(decoded, hasLength(1));
      expect(decoded.single.address, 'ss.example.com');
      expect(decoded.single.name, isNotEmpty);
    });
  });

  group('build 2245 sing-box JSON import', () {
    test('vless reality websocket fields are carried', () {
      final result = parseSip008OrSingBox(
        jsonEncode({
          'outbounds': [
            {
              'type': 'vless',
              'tag': 'Reality WS',
              'server': 'vless.example.com',
              'server_port': 443,
              'uuid': '11111111-1111-1111-1111-111111111111',
              'flow': 'xtls-rprx-vision',
              'tls': {
                'enabled': true,
                'server_name': 'www.example.com',
                'insecure': true,
                'alpn': ['h2', 'http/1.1'],
                'utls': {'enabled': true, 'fingerprint': 'chrome'},
                'reality': {
                  'enabled': true,
                  'public_key': 'dummy-public-key',
                  'short_id': 'abcd',
                },
              },
              'transport': {
                'type': 'ws',
                'path': '/ws?ed=2048',
                'headers': {'Host': 'cdn.example.com', 'X-Test': 'dummy'},
                'max_early_data': 2048,
              },
            },
          ],
        }),
        ids(),
      );

      final profile = result!.profiles.single;
      expect(profile.protocol, Protocol.vless);
      expect(profile.uuidOrPassword, '11111111-1111-1111-1111-111111111111');
      expect(profile.flow, 'xtls-rprx-vision');
      expect(profile.security, 'reality');
      expect(profile.publicKey, 'dummy-public-key');
      expect(profile.shortId, 'abcd');
      expect(profile.sni, 'www.example.com');
      expect(profile.allowInsecure, isTrue);
      expect(profile.tuicAllowInsecure, isTrue);
      expect(profile.alpn, 'h2,http/1.1');
      expect(profile.fingerprint, 'chrome');
      expect(profile.network, 'ws');
      expect(profile.path, '/ws?ed=2048');
      expect(profile.host, 'cdn.example.com');
      expect(jsonDecode(profile.transportHeaders), {'X-Test': 'dummy'});
      expect(profile.wsEarlyData, 2048);
    });

    test('representative supported outbound types import', () {
      final result = parseSip008OrSingBox(
        jsonEncode({
          'outbounds': [
            {
              'type': 'vmess',
              'tag': 'VMess',
              'server': 'vmess.example.com',
              'server_port': 443,
              'uuid': '11111111-1111-1111-1111-111111111111',
              'alter_id': 2,
              'security': 'aes-128-gcm',
              'transport': {'type': 'grpc', 'service_name': 'svc'},
            },
            {
              'type': 'trojan',
              'tag': 'Trojan',
              'server': 'trojan.example.com',
              'server_port': 443,
              'password': ' dummy ',
            },
            {
              'type': 'shadowsocks',
              'tag': 'SS',
              'server': 'ss.example.com',
              'server_port': 8388,
              'method': 'chacha20-ietf-poly1305',
              'password': 'dummy',
              'plugin': 'obfs-local',
              'plugin_opts': 'obfs=http',
            },
            {
              'type': 'hysteria2',
              'tag': 'HY2',
              'server': 'hy2.example.com',
              'server_port': 443,
              'password': 'dummy',
              'obfs': {'type': 'salamander', 'password': 'obfs-dummy'},
              'server_ports': ['443', '8443-8445'],
              'up_mbps': 20,
              'down_mbps': 100,
            },
            {
              'type': 'tuic',
              'tag': 'TUIC',
              'server': 'tuic.example.com',
              'server_port': 443,
              'uuid': '11111111-1111-1111-1111-111111111111',
              'password': 'tuic-dummy',
              'congestion_control': 'bbr',
              'udp_relay_mode': 'native',
              'zero_rtt_handshake': true,
              'heartbeat': '10s',
            },
            {
              'type': 'anytls',
              'tag': 'AnyTLS',
              'server': 'anytls.example.com',
              'server_port': 443,
              'password': 'dummy',
            },
            {
              'type': 'snell',
              'tag': 'Snell',
              'server': 'snell.example.com',
              'server_port': 443,
              'psk': 'dummy',
              'version': 4,
              'obfs': {'type': 'http', 'host': 'cdn.example.com'},
            },
            {
              'type': 'naive',
              'tag': 'Naive',
              'server': 'naive.example.com',
              'server_port': 443,
              'username': 'dummy-user',
              'password': 'dummy',
            },
            {
              'type': 'socks',
              'tag': 'SOCKS',
              'server': 'socks.example.com',
              'server_port': 1080,
              'username': 'dummy-user',
              'password': 'dummy',
            },
            {
              'type': 'http',
              'tag': 'HTTP',
              'server': 'http.example.com',
              'server_port': 8080,
              'username': 'dummy-user',
              'password': 'dummy',
            },
            {
              'type': 'ssh',
              'tag': 'SSH',
              'server': 'ssh.example.com',
              'server_port': 22,
              'user': 'dummy-user',
              'password': 'dummy',
              'private_key': 'dummy-private-key',
              'private_key_passphrase': 'dummy-passphrase',
              'host_key': ['ssh-ed25519 dummy'],
            },
          ],
          'endpoints': [
            {
              'type': 'wireguard',
              'tag': 'WG endpoint',
              'private_key': 'dummy-private-key',
              'address': ['10.0.0.2/32'],
              'mtu': 1280,
              'peers': [
                {
                  'address': 'wg.example.com',
                  'port': 51820,
                  'public_key': 'dummy-public-key',
                  'pre_shared_key': 'dummy-preshared-key',
                  'allowed_ips': ['0.0.0.0/0'],
                  'reserved': [1, 2, 3],
                  'persistent_keepalive_interval': 25,
                },
              ],
            },
          ],
        }),
        ids(),
      );

      expect(result, isNotNull);
      expect(result!.skipped, 0);
      expect(result.profiles, hasLength(12));
      final byName = {for (final p in result.profiles) p.name: p};
      expect(byName['VMess']!.aid, 2);
      expect(byName['VMess']!.scy, 'aes-128-gcm');
      expect(byName['VMess']!.network, 'grpc');
      expect(byName['VMess']!.serviceName, 'svc');
      expect(byName['Trojan']!.uuidOrPassword, ' dummy ');
      expect(byName['SS']!.plugin, 'obfs-local;obfs=http');
      expect(byName['HY2']!.obfs, 'salamander');
      expect(byName['HY2']!.obfsPassword, 'obfs-dummy');
      expect(byName['HY2']!.hyMport, '443,8443-8445');
      expect(byName['HY2']!.upMbps, 20);
      expect(byName['HY2']!.downMbps, 100);
      expect(byName['TUIC']!.method, 'tuic-dummy');
      expect(byName['TUIC']!.congestionControl, 'bbr');
      expect(byName['TUIC']!.udpRelayMode, 'native');
      expect(byName['TUIC']!.zeroRttHandshake, isTrue);
      expect(byName['TUIC']!.tuicHeartbeat, '10s');
      expect(byName['AnyTLS']!.protocol, Protocol.anytls);
      expect(byName['Snell']!.snellVersion, 4);
      expect(byName['Snell']!.obfsPassword, 'cdn.example.com');
      expect(byName['Naive']!.security, 'tls');
      expect(byName['SOCKS']!.username, 'dummy-user');
      expect(byName['HTTP']!.protocol, Protocol.http);
      expect(byName['SSH']!.sshUser, 'dummy-user');
      expect(byName['SSH']!.sshPrivateKey, 'dummy-private-key');
      expect(byName['SSH']!.sshHostKeyPin, 'ssh-ed25519 dummy');
      expect(byName['WG endpoint']!.protocol, Protocol.wireguard);
      expect(byName['WG endpoint']!.localAddress, '10.0.0.2/32');
      expect(byName['WG endpoint']!.wgAllowedIPs, '0.0.0.0/0');
      expect(byName['WG endpoint']!.reserved, '1,2,3');
      expect(byName['WG endpoint']!.mtu, 1280);
      expect(byName['WG endpoint']!.keepAlive, 25);
    });

    test('group plumbing and unknown types are skipped and counted', () {
      final result = parseSip008OrSingBox(
        jsonEncode({
          'outbounds': [
            {
              'type': 'selector',
              'tag': 'Select',
              'outbounds': ['A'],
            },
            {
              'type': 'urltest',
              'tag': 'Auto',
              'outbounds': ['A'],
            },
            {'type': 'direct', 'tag': 'Direct'},
            {'type': 'block', 'tag': 'Block'},
            {'type': 'dns', 'tag': 'DNS'},
            {'type': 'mystery', 'tag': 'Mystery'},
            {
              'type': 'trojan',
              'tag': 'A',
              'server': 'trojan.example.com',
              'server_port': 443,
              'password': 'dummy',
              'transport': {'type': 'unknown-transport'},
            },
          ],
        }),
        ids(),
      );

      expect(result!.profiles, hasLength(1));
      expect(result.skipped, 6);
      // Honest limit: an unknown transport is coerced to tcp.
      expect(result.profiles.single.network, 'tcp');
    });

    test('valid core detour maps; ineligible and unknown detours drop', () {
      final result = parseSip008OrSingBox(
        jsonEncode({
          'outbounds': [
            {
              'type': 'trojan',
              'tag': 'Exit',
              'server': 'exit.example.com',
              'server_port': 443,
              'password': 'dummy',
              'detour': 'Hop',
            },
            {
              'type': 'vless',
              'tag': 'Hop',
              'server': 'hop.example.com',
              'server_port': 443,
              'uuid': '11111111-1111-1111-1111-111111111111',
            },
            {
              'type': 'trojan',
              'tag': 'Unknown detour',
              'server': 'unknown.example.com',
              'server_port': 443,
              'password': 'dummy',
              'detour': 'Missing',
            },
            {
              'type': 'tuic',
              'tag': 'Sidecar target',
              'server': 'tuic.example.com',
              'server_port': 443,
              'uuid': '11111111-1111-1111-1111-111111111111',
              'detour': 'Hop',
            },
            {
              'type': 'trojan',
              'tag': 'Self detour',
              'server': 'self.example.com',
              'server_port': 443,
              'password': 'dummy',
              'detour': 'Self detour',
            },
          ],
        }),
        ids(),
      );

      final byName = {for (final p in result!.profiles) p.name: p};
      expect(byName['Exit']!.detourProfileId, byName['Hop']!.id);
      expect(byName['Unknown detour']!.detourProfileId, isEmpty);
      expect(byName['Sidecar target']!.detourProfileId, isEmpty);
      expect(byName['Self detour']!.detourProfileId, isEmpty);
      expect(result.droppedDetours, 3);
    });

    test('detour cycle does not leave both cyclic links', () {
      final result = parseSip008OrSingBox(
        jsonEncode({
          'outbounds': [
            {
              'type': 'trojan',
              'tag': 'A',
              'server': 'a.example.com',
              'server_port': 443,
              'password': 'dummy',
              'detour': 'B',
            },
            {
              'type': 'trojan',
              'tag': 'B',
              'server': 'b.example.com',
              'server_port': 443,
              'password': 'dummy',
              'detour': 'A',
            },
          ],
        }),
        ids(),
      );

      final byName = {for (final p in result!.profiles) p.name: p};
      final bothRemain =
          byName['A']!.detourProfileId == byName['B']!.id &&
          byName['B']!.detourProfileId == byName['A']!.id;
      expect(bothRemain, isFalse);
      expect(result.droppedDetours, greaterThanOrEqualTo(1));
    });

    test('non-sing-box JSON falls through; empty shape returns empty', () {
      expect(parseSip008OrSingBox('not json', ids()), isNull);
      expect(
        parseSip008OrSingBox(
          jsonEncode({
            'outbounds': [
              {'protocol': 'vless', 'tag': 'proxy'},
            ],
          }),
          ids(),
        ),
        isNull,
      );
      final empty = parseSip008OrSingBox(
        jsonEncode({
          'outbounds': [
            {'type': 'selector', 'tag': 'Select'},
          ],
        }),
        ids(),
      );
      expect(empty, isNotNull);
      expect(empty!.profiles, isEmpty);
      expect(empty.skipped, 1);
    });

    test('parseSubscription routes sing-box JSON', () {
      final profiles = parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'type': 'trojan',
              'server': 'trojan.example.com',
              'server_port': 443,
              'password': 'dummy',
            },
          ],
        }),
      );
      expect(profiles, hasLength(1));
      expect(profiles.single.protocol, Protocol.trojan);
      expect(profiles.single.name, isNotEmpty);
    });
  });
}
