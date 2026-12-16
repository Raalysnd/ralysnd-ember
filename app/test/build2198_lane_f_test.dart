/// Build 2198 lane F — misc protocols/import (2197 audit):
/// TrustTunnel, Naive/AnyTLS/ShadowTLS, Mieru,
/// import/export/link/Clash field loss, Snell.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/clash_import.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/mieru_config.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/singbox_config.dart';
import 'package:firefox_vpn/xray/trusttunnel_config.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

Map<String, dynamic> outboundOf(Map<String, dynamic> config) =>
    (config['outbounds'] as List).first as Map<String, dynamic>;

Profile tt({bool quic = false, bool antiDpi = false}) => Profile(
  id: 'tt',
  protocol: Protocol.trusttunnel,
  name: 'TT',
  address: 'tt.example',
  port: 8443,
  username: 'user',
  uuidOrPassword: 'pass',
  sni: 'sni.example',
  trustTunnelOptions: jsonEncode({
    if (quic) 'quic': true,
    if (antiDpi) 'antiDpi': true,
  }),
);

void main() {
  group('TrustTunnel', () {
    test('anti-DPI fragment never emitted on HTTP/3, named unapplied', () {
      final p = tt(quic: true, antiDpi: true);
      final tls = outboundOf(buildTrustTunnelConfig(p))['tls'] as Map;
      expect(tls.containsKey('fragment'), isFalse);
      expect(trustTunnelUnappliedFields(p).join(' '), contains('anti_dpi'));
    });

    test('global sidecar fragment reaches HTTP/2 only', () {
      final h2 =
          outboundOf(
                buildTrustTunnelConfig(tt(), sidecarTlsFragment: true),
              )['tls']
              as Map;
      expect(h2['fragment'], isTrue);
      final h3 =
          outboundOf(
                buildTrustTunnelConfig(
                  tt(quic: true),
                  sidecarTlsFragment: true,
                ),
              )['tls']
              as Map;
      expect(h3.containsKey('fragment'), isFalse);
      // Default off stays byte-identical shape: no fragment.
      final off = outboundOf(buildTrustTunnelConfig(tt()))['tls'] as Map;
      expect(off.containsKey('fragment'), isFalse);
    });

    test('cert+insecure contradiction disclosed, emission unchanged', () {
      final p = tt()..allowInsecure = true;
      p.trustTunnelOptions = jsonEncode({
        'certificatePem':
            '-----BEGIN CERTIFICATE-----\nX\n'
            '-----END CERTIFICATE-----',
      });
      final tls = outboundOf(buildTrustTunnelConfig(p))['tls'] as Map;
      // Deferred precedence (owner directive): both still
      // emit as before; the contradiction is journaled.
      expect(tls.containsKey('certificate'), isTrue);
      expect(tls['insecure'], isTrue);
      expect(
        trustTunnelUnappliedFields(p).join(' '),
        contains('contradictory'),
      );
    });

    test('share round-trip keeps auth key/cc/dns/ipv6/extras', () {
      final p = tt(quic: true);
      p.trustTunnelOptions = jsonEncode({
        'quic': true,
        'quicCongestionControl': 'cubic',
        'clientRandomPrefix': 'pre',
        'clientRandomAuthKey': 'key',
        'dnsUpstreams': ['1.1.1.1', '9.9.9.9'],
        'hasIpv6': false,
        'extraAddresses': ['b.example:443', 'c.example:8443'],
        'subscriptionUrl': 'https://secret.example/sub',
      });
      final link = profileToLink(p);
      expect(link, isNot(contains('secret.example')));
      final back = parseLink(link)!;
      final o = back.trustTunnelOpts;
      expect(o['quicCongestionControl'], 'cubic');
      expect(o['clientRandomAuthKey'], 'key');
      expect(o['dnsUpstreams'], ['1.1.1.1', '9.9.9.9']);
      expect(o['hasIpv6'], isFalse);
      expect(o['extraAddresses'], ['b.example:443', 'c.example:8443']);
      expect(
        trustTunnelUnappliedFields(back).join(' '),
        contains('extra endpoints'),
      );
    });

    test('invalid fingerprint named, chrome fallback kept', () {
      final p = tt()..fingerprint = 'netscape';
      final tls = outboundOf(buildTrustTunnelConfig(p))['tls'] as Map;
      expect((tls['utls'] as Map)['fingerprint'], 'chrome');
      expect(trustTunnelUnappliedFields(p).join(' '), contains('netscape'));
    });
  });

  group('Naive / AnyTLS / ShadowTLS / Snell', () {
    test('naive TLS fields consumed, emitted with empty/equal SNI', () {
      final p = parseLink(
        'naive+https://alice:secret@naive.example:443'
        '?alpn=h2&fp=firefox&insecure=1&padding=true&quic=1#N',
      )!;
      expect(p.alpn, 'h2');
      expect(p.fingerprint, 'firefox');
      expect(p.allowInsecure, isTrue);
      expect(p.naiveExtras.containsKey('alpn'), isFalse);
      final out = outboundOf(buildSingBoxConfig(p));
      final tls = out['tls'] as Map;
      expect(tls['server_name'], 'naive.example');
      expect(tls['alpn'], ['h2']);
      expect(tls['insecure'], isTrue);
      expect((tls['utls'] as Map)['fingerprint'], 'firefox');
      final plain = parseLink(
        'naive+https://alice:secret@naive.example:443#N',
      )!;
      expect(outboundOf(buildSingBoxConfig(plain)).containsKey('tls'), isFalse);
      expect(naiveUnappliedExtras(p), contains('padding'));
      expect(naiveUnappliedExtras(p), isNot(contains('quic')));
    });

    test('naive share keeps extras and TLS fields', () {
      final p = parseLink(
        'naive+https://alice:secret@naive.example:443'
        '?padding=true&insecure_concurrency=4&sni=sni.example&fp=edge#N',
      )!;
      final back = parseLink(profileToLink(p))!;
      expect(back.naiveExtras['padding'], 'true');
      expect(back.naiveExtras['insecure_concurrency'], '4');
      expect(back.sni, 'sni.example');
      expect(back.fingerprint, 'edge');
    });

    test('anytls share keeps ech/insecure; unapplied named', () {
      final p = parseLink(
        'anytls://pw@any.example:443/?sni=s.example&fp=badfp'
        '&ech=cloudflare-ech.com%2Budp%3A%2F%2F1.1.1.1&insecure=1#A',
      )!;
      final back = parseLink(profileToLink(p))!;
      expect(back.echConfigList, p.echConfigList);
      expect(back.allowInsecure, isTrue);
      final unapplied = anyTlsUnappliedFields(p).join(' ');
      expect(unapplied, contains('badfp'));
      expect(unapplied, contains('ech'));
    });

    test('snell version/obfs judged in plain words', () {
      Profile snell(int v, String obfs, String host) => Profile(
        id: 's',
        protocol: Protocol.snell,
        address: 'snell.example',
        port: 443,
        uuidOrPassword: 'psk',
        snellVersion: v,
        obfs: obfs,
        obfsPassword: host,
      );
      expect(singBoxConfigError(snell(4, 'http', 'cdn.example')), isNull);
      expect(singBoxConfigError(snell(5, '', '')), contains('1-4'));
      expect(singBoxConfigError(snell(0, '', '')), contains('1-4'));
      expect(singBoxConfigError(snell(4, 'ws', '')), contains('obfs'));
      expect(
        singBoxConfigError(snell(4, '', 'cdn.example')),
        contains('no obfs mode'),
      );
    });
  });

  group('Mieru', () {
    test('config error: port and transport judged', () {
      final p = Profile(
        id: 'm',
        protocol: Protocol.mieru,
        address: 'm.example',
        port: 0,
        username: 'u',
        uuidOrPassword: 'pw',
      );
      expect(mieruConfigError(p), contains('port'));
      p.port = 443;
      p.network = 'sctp';
      expect(mieruConfigError(p), contains('transport'));
      p.network = 'udp';
      expect(mieruConfigError(p), isNull);
    });

    test('link transport aliases', () {
      expect(
        parseLink('mieru://u:pw@m.example:443?protocol=UDP#M')!.network,
        'udp',
      );
      expect(
        parseLink('mieru://u:pw@m.example:443?network=udp#M')!.network,
        'udp',
      );
    });

    test('upstream client config JSON imports', () {
      final body = jsonEncode({
        'profiles': [
          {
            'profileName': 'main',
            'user': {'name': 'alice', 'password': 'secret'},
            'servers': [
              {
                'domainName': 'm.example',
                'portBindings': [
                  {'port': 2012, 'protocol': 'UDP'},
                  {'port': 2013, 'protocol': 'TCP'},
                ],
              },
            ],
          },
        ],
        'activeProfile': 'main',
      });
      final profiles = parseSubscription(body);
      expect(profiles, hasLength(2));
      expect(profiles.first.protocol, Protocol.mieru);
      expect(profiles.first.username, 'alice');
      expect(profiles.first.port, 2012);
      expect(profiles.first.network, 'udp');
      expect(profiles.last.network, 'tcp');
    });

    test('MieruCore stops before replace, bounds and cleans up', () {
      final src = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/MieruCore.kt',
      ).readAsStringSync();
      final stopAt = src.indexOf('stop()');
      final replaceAt = src.indexOf('"replace"');
      expect(stopAt, greaterThanOrEqualTo(0));
      expect(stopAt, lessThan(replaceAt));
      expect(src, contains('waitFor(10, TimeUnit.SECONDS)'));
      expect(src, contains('configFile.delete()'));
    });
  });

  group('link authority ports', () {
    test('missing port takes the protocol default', () {
      expect(parseLink('vless://uuid@v.example#V')!.port, 443);
      expect(
        parseLink('wireguard://key@wg.example?publickey=pk#W')!.port,
        51820,
      );
      expect(parseLink('anytls://pw@a.example/#A')!.port, 443);
      expect(parseLink('vless://uuid@[2001:db8::1]#V')!.port, 443);
    });

    test('malformed/out-of-range port rejects, never becomes 443', () {
      expect(parseLink('vless://uuid@v.example:abc#V'), isNull);
      expect(parseLink('vless://uuid@v.example:99999#V'), isNull);
      expect(parseLink('vless://uuid@v.example:0#V'), isNull);
      expect(parseLink('trojan://pw@t.example:443x#T'), isNull);
    });
  });

  group('import/export field loss + identity', () {
    test('tuic extras and hy2 mport/insecure round-trip', () {
      final tuic = parseLink(
        'tuic://uuid:pw@t.example:443?zero_rtt_handshake=1'
        '&heartbeat=10s&udp_over_stream=1&disable_sni=1'
        '&allow_insecure=1&ech=QUJD#T',
      )!;
      final tuicBack = parseLink(profileToLink(tuic))!;
      expect(tuicBack.zeroRttHandshake, isTrue);
      expect(tuicBack.tuicHeartbeat, '10s');
      expect(tuicBack.udpOverStream, isTrue);
      expect(tuicBack.disableSni, isTrue);
      expect(tuicBack.tuicAllowInsecure, isTrue);
      expect(tuicBack.echConfigList, 'QUJD');

      final hy = parseLink(
        'hysteria2://pw@h.example:443?mport=10000-20000&insecure=1#H',
      )!;
      final hyBack = parseLink(profileToLink(hy))!;
      expect(hyBack.hyMport, '10000-20000');
      expect(hyBack.allowInsecure, isTrue);
      // Distinct mport = distinct refresh identity.
      final hy2 = parseLink('hysteria2://pw@h.example:443#H')!;
      expect(profileIdentityLink(hy), isNot(profileIdentityLink(hy2)));
    });

    test('transport extra/headers/ed/mux round-trip', () {
      final p = parseLink(
        'vless://uuid@v.example:443?type=xhttp&security=tls'
        '&extra=%7B%22mode%22%3A%22stream%22%7D&ed=2048'
        '&headers=%7B%22X-Test%22%3A%221%22%7D&mux=off#V',
      )!;
      expect(p.xhttpExtra, contains('stream'));
      expect(p.wsEarlyData, 2048);
      expect(p.transportHeaders, contains('X-Test'));
      expect(p.muxOverride, 'off');
      final back = parseLink(profileToLink(p))!;
      expect(back.xhttpExtra, p.xhttpExtra);
      expect(back.wsEarlyData, 2048);
      expect(back.transportHeaders, p.transportHeaders);
      expect(back.muxOverride, 'off');
      // mux is a local edit: stripped from identity.
      expect(profileIdentityLink(p), isNot(contains('mux=')));
    });

    test('reality set emits even when security unset', () {
      final p = Profile(
        id: 'v',
        protocol: Protocol.vless,
        address: 'v.example',
        port: 443,
        uuidOrPassword: 'uuid',
        publicKey: 'pk',
        shortId: 'ab',
      );
      expect(profileToLink(p), contains('pbk=pk'));
    });
  });

  group('Clash field loss', () {
    List<Profile> clash(String yaml) =>
        parseClashYaml(yaml, newProfileId).profiles;

    test('ss plugin-opts compose the SIP002 plugin', () {
      final profiles = clash('''
proxies:
  - name: st
    type: ss
    server: ss.example
    port: 443
    cipher: aes-256-gcm
    password: pw
    plugin: shadow-tls
    plugin-opts:
      host: cdn.example
      password: stpw
      version: 3
  - name: ob
    type: ss
    server: ss2.example
    port: 443
    cipher: aes-256-gcm
    password: pw
    plugin: obfs
    plugin-opts:
      mode: http
      host: cdn2.example
''');
      expect(profiles, hasLength(2));
      final st = profiles.first.shadowTlsPlugin;
      expect(st, isNotNull);
      expect(st!.host, 'cdn.example');
      expect(st.password, 'stpw');
      expect(st.version, 3);
      expect(profiles.last.plugin, contains('obfs-local'));
      expect(profiles.last.plugin, contains('obfs=http'));
      expect(profiles.last.plugin, contains('obfs-host=cdn2.example'));
    });

    test('skip-cert-verify, anytls, ws headers/early-data', () {
      final profiles = clash('''
proxies:
  - name: v
    type: vless
    server: v.example
    port: 443
    uuid: uuid-1
    tls: true
    skip-cert-verify: true
    network: ws
    ws-opts:
      path: /ws
      max-early-data: 1024
      headers:
        Host: cdn.example
        X-Test: "1"
  - name: a
    type: anytls
    server: a.example
    port: 443
    password: pw
    sni: s.example
    skip-cert-verify: true
''');
      expect(profiles, hasLength(2));
      expect(profiles.first.allowInsecure, isTrue);
      expect(profiles.first.host, 'cdn.example');
      expect(profiles.first.transportHeaders, contains('X-Test'));
      expect(profiles.first.wsEarlyData, 1024);
      expect(profiles.last.protocol, Protocol.anytls);
      expect(profiles.last.allowInsecure, isTrue);
      expect(profiles.last.sni, 's.example');
    });

    test('tuic extras, wg keepalive, mieru port-range', () {
      final profiles = clash('''
proxies:
  - name: t
    type: tuic
    server: t.example
    port: 443
    uuid: uuid-1
    password: pw
    disable-sni: true
    reduce-rtt: true
    heartbeat-interval: 10
    skip-cert-verify: true
  - name: w
    type: wireguard
    server: wg.example
    port: 51820
    private-key: sk
    public-key: pk
    persistent-keepalive: 25
  - name: m
    type: mieru
    server: m.example
    port-range: 2012-2022
    transport: UDP
    username: u
    password: pw
''');
      expect(profiles, hasLength(3));
      expect(profiles[0].disableSni, isTrue);
      expect(profiles[0].zeroRttHandshake, isTrue);
      expect(profiles[0].tuicHeartbeat, '10s');
      expect(profiles[0].tuicAllowInsecure, isTrue);
      expect(profiles[1].keepAlive, 25);
      expect(profiles[2].port, 2012);
      expect(profiles[2].network, 'udp');
    });
  });

  test('stray warp/ladder.json is gone; provenance names engines', () {
    expect(File('warp/ladder.json').existsSync(), isFalse);
    final prov = File('PROVENANCE.md').readAsStringSync();
    expect(prov, contains('TrustTunnel'));
    expect(prov, contains('sing-trusttunnel'));
    expect(prov, contains('ByeDPI'));
  });
}
