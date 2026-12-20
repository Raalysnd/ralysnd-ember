/// Build 2223 regression lock: independent rescan 2222 —
/// Medium A (https proxy downgrade), Medium C1/C2
/// (credential stems + multi-word mnemonic), Low A1-A9,
/// B1-B3, C1-C6. Every finding probed at its surface;
/// B lane source-locked (widget behaviour), Kotlin
/// needle-locked like the earlier builds.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/clash_import.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/mieru_config.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/wg_conf.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();
String _kt() =>
    File('android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt')
        .readAsStringSync();

Profile _p(Protocol protocol) => Profile(
  id: 'p2223',
  name: 'n2223',
  protocol: protocol,
  address: 'proxy2223.example',
  port: 8443,
  uuidOrPassword: 'cred2223',
);

void main() {
  group('Medium A https proxy link', () {
    test('https scheme is a TLS hop, http stays plain, round-trip', () {
      final tls = parseLink(
        'https://user2223:pass2223@proxy2223.example:8443#T',
      );
      expect(tls, isNotNull);
      expect(tls!.protocol, Protocol.http);
      expect(tls.security, 'tls');
      expect(tls.sni, 'proxy2223.example');
      // Export carries the TLS hop; re-import keeps it.
      final back = parseLink(profileToLink(tls));
      expect(back!.security, 'tls');
      expect(back.sni, 'proxy2223.example');
      // Builder emits the TLS stream settings.
      final out = buildOutbound(tls, XraySettings())!;
      final stream = out['streamSettings'] as Map;
      expect(stream['security'], 'tls');
      // Plain http stays plain.
      final plain = parseLink('http://proxy2223.example:8080#P');
      expect(plain!.security, isNot('tls'));
      // Explicit query shaping stands over the scheme default.
      final shaped = parseLink(
        'https://proxy2223.example:8443?sni=other2223.example&cs=cs2223#S',
      );
      expect(shaped!.security, 'tls');
      expect(shaped.sni, 'other2223.example');
      expect(shaped.cipherSuites, 'cs2223');
    });
  });

  group('Low A', () {
    test('A1 WG JSON endpoint host validation', () {
      List<Profile> wg(String endpoint) => parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'wireguard',
              'settings': {
                'secretKey': 'sk2223',
                'peers': [
                  {'publicKey': 'pk2223', 'endpoint': endpoint},
                ],
              },
            },
          ],
        }),
      );
      for (final bad in [
        'host2223.example:51820:extra',
        'a:b:c',
        'user@host2223.example',
        'user@host2223.example:51820',
        'ho st:51820',
        'ho st',
        '[user@host]:51820',
        'gggg::1',
      ]) {
        expect(wg(bad), isEmpty, reason: bad);
      }
      expect(wg('host2223.example:51820').single.port, 51820);
      expect(wg('2001:db8::1').single.address, '2001:db8::1');
      expect(wg('[fe80::1%eth0]:51820').single.address, 'fe80::1%eth0');
    });

    test('A2 manufactured ports skip, never manufacture', () {
      for (final bad in [
        'socks://host2223.example:abc#x',
        'socks://host2223.example:99999#x',
        'socks://host2223.example:0#x',
        'socks://[2001:db8::1]x1080#x',
        'socks://[2001:db8::1]:abc#x',
        'http://host2223.example:abc#x',
        'http://host2223.example:99999#x',
        'http://host2223.example:0#x',
        'https://host2223.example:abc#x',
      ]) {
        expect(parseLink(bad), isNull, reason: bad);
      }
      // Absent socks port keeps the 1080 default.
      expect(parseLink('socks://host2223.example#x')!.port, 1080);
      expect(parseLink('socks://[2001:db8::1]#x')!.port, 1080);
      expect(parseLink('socks://host2223.example:1081#x')!.port, 1081);
      // Clash invalid port skips; ABSENT port takes
      // the protocol default (build 2225 Low A3 —
      // the link/JSON rule, superseding 2223).
      var n = 0;
      final result = parseClashYaml(
        'proxies:\n'
        '  - {name: a, type: vless, server: a2223.example, port: abc, uuid: u1}\n'
        '  - {name: b, type: vless, server: b2223.example, port: 99999, uuid: u2}\n'
        '  - {name: c, type: vless, server: c2223.example, port: 0, uuid: u3}\n'
        '  - {name: d, type: vless, server: d2223.example, uuid: u4}\n'
        '  - {name: e, type: vless, server: e2223.example, port: 443, uuid: u5}\n',
        () => 'id${n++}',
      );
      expect(result.profiles, hasLength(2));
      expect(result.profiles.map((p) => p.name), containsAll(['d', 'e']));
      expect(
        result.profiles.firstWhere((p) => p.name == 'd').port,
        443,
      );
      expect(result.skipped, 3);
    });

    test('A3 WG conf empty scalar repeat keeps the real value', () {
      final result = parseWgConf(
        '[Interface]\n'
        'PrivateKey = priv2223\n'
        'PrivateKey =\n'
        'Address = 10.0.0.2/32\n'
        'MTU = 1280\n'
        'MTU =\n'
        '[Peer]\n'
        'PublicKey = pub2223\n'
        'PublicKey =\n'
        'Endpoint = wg2223.example:51820\n'
        'Endpoint =\n'
        'PersistentKeepalive = 25\n'
        'PersistentKeepalive =\n',
        baseName: 'wg2223',
        idFor: () => 'wg2223',
      );
      expect(result.profiles, hasLength(1));
      final p = result.profiles.single;
      expect(p.secretKey, 'priv2223');
      expect(p.peerPublicKey, 'pub2223');
      expect(p.address, 'wg2223.example');
      expect(p.port, 51820);
      expect(p.mtu, 1280);
      expect(p.keepAlive, 25);
    });

    test('A4 Clash aliases sni/servername + socks/http transport', () {
      var n = 0;
      final result = parseClashYaml(
        'proxies:\n'
        '  - {name: v, type: vless, server: v2223.example, port: 443, uuid: u, tls: true, sni: vsni2223.example}\n'
        '  - {name: m, type: vmess, server: m2223.example, port: 443, uuid: u, tls: true, sni: msni2223.example}\n'
        '  - {name: h, type: hysteria2, server: h2223.example, port: 443, password: p, servername: hsni2223.example}\n'
        '  - {name: t, type: tuic, server: t2223.example, port: 443, uuid: u, password: p, servername: tsni2223.example}\n'
        '  - name: s\n'
        '    type: socks5\n'
        '    server: s2223.example\n'
        '    port: 1080\n'
        '    tls: true\n'
        '    sni: ssni2223.example\n'
        '    alpn: [h2, http/1.1]\n'
        '    ech-opts: {enable: true, config: ech2223list}\n'
        '    network: ws\n'
        '    ws-opts: {path: /ws2223, headers: {Host: whost2223.example}}\n'
        '  - name: x\n'
        '    type: http\n'
        '    server: x2223.example\n'
        '    port: 8080\n'
        '    tls: true\n'
        '    servername: xsni2223.example\n'
        '    alpn: [h2]\n'
        '    ech-opts: {enable: true, config: ech2223x}\n'
        '    network: grpc\n'
        '    grpc-opts: {grpc-service-name: svc2223}\n',
        () => 'id${n++}',
      );
      expect(result.profiles, hasLength(6));
      final byName = {for (final p in result.profiles) p.name: p};
      expect(byName['v']!.sni, 'vsni2223.example');
      expect(byName['m']!.sni, 'msni2223.example');
      expect(byName['h']!.sni, 'hsni2223.example');
      expect(byName['t']!.sni, 'tsni2223.example');
      final s = byName['s']!;
      expect(s.alpn, contains('h2'));
      expect(s.echConfigList, 'ech2223list');
      expect(s.network, 'ws');
      expect(s.path, '/ws2223');
      expect(s.host, 'whost2223.example');
      final x = byName['x']!;
      expect(x.sni, 'xsni2223.example');
      expect(x.alpn, 'h2');
      expect(x.echConfigList, 'ech2223x');
      expect(x.network, 'grpc');
      expect(x.serviceName, 'svc2223');
    });

    test('A5 Clash WG peers[] mihomo shape', () {
      var n = 0;
      final result = parseClashYaml(
        'proxies:\n'
        '  - name: wg\n'
        '    type: wireguard\n'
        '    private-key: priv2223\n'
        '    ip: 10.0.0.2/32\n'
        '    peers:\n'
        '      - server: peer2223.example\n'
        '        port: 51821\n'
        '        public-key: pub2223\n'
        '        pre-shared-key: psk2223\n'
        '        allowed-ips: [10.0.0.0/8]\n'
        '        persistent-keepalive: 25\n',
        () => 'id${n++}',
      );
      expect(result.profiles, hasLength(1));
      final p = result.profiles.single;
      expect(p.address, 'peer2223.example');
      expect(p.port, 51821);
      expect(p.peerPublicKey, 'pub2223');
      expect(p.preSharedKey, 'psk2223');
      expect(p.wgAllowedIPs, '10.0.0.0/8');
      expect(p.keepAlive, 25);
      expect(p.secretKey, 'priv2223');
    });

    test('A6 empty canonical falls through to alias', () {
      // Xray-JSON tls ech/cs + sockopt dialMode + fm.
      final profiles = parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'vless',
              'settings': {'address': 'a2223.example', 'port': 443, 'id': 'u'},
              'streamSettings': {
                'network': 'tcp',
                'security': 'tls',
                'tlsSettings': {
                  'serverName': 'sni2223.example',
                  'echConfigList': '',
                  'ech': 'ech2223alias',
                  'cipherSuites': '',
                  'cs': 'cs2223alias',
                },
                'sockopt': {'dialMode': '', 'dial-mode': 'oob.0'},
                'finalmask': <String, dynamic>{},
                'fm': 'fm2223alias',
              },
            },
          ],
        }),
      );
      final p = profiles.single;
      expect(p.echConfigList, 'ech2223alias');
      expect(p.cipherSuites, 'cs2223alias');
      expect(p.dialMode, 'oob.0');
      expect(p.finalMask, 'fm2223alias');
      // Link query canonical/alias both ways.
      final link = parseLink(
        'vless://u2223@a2223.example:443?security=tls&echConfigList=&ech=ech2223q'
        '&cipherSuites=cs2223q&cs=&dialMode=&dial-mode=ttl.10&finalMask=&fm=fm2223q#x',
      );
      expect(link!.echConfigList, 'ech2223q');
      expect(link.cipherSuites, 'cs2223q');
      expect(link.dialMode, 'ttl.10');
      expect(link.finalMask, 'fm2223q');
      // Clash empty dialMode/fm/ech config.
      var n = 0;
      final clash = parseClashYaml(
        'proxies:\n'
        '  - name: c\n'
        '    type: vless\n'
        '    server: c2223.example\n'
        '    port: 443\n'
        '    uuid: u\n'
        '    tls: true\n'
        '    dialMode: ""\n'
        '    dial-mode: oob.1\n'
        '    fm: ""\n'
        '    finalMask: fm2223clash\n'
        '    ech-opts: {enable: true, config: ""}\n'
        '    ech: ech2223clash\n',
        () => 'id${n++}',
      );
      final c = clash.profiles.single;
      expect(c.dialMode, 'oob.1');
      expect(c.finalMask, 'fm2223clash');
      expect(c.echConfigList, 'ech2223clash');
    });

    test('A7 Mieru whitespace creds + UDP trim', () {
      final profiles = parseSubscription(
        jsonEncode({
          'profiles': [
            {
              'profileName': 'bad',
              'user': {'name': '   ', 'password': 'p2223'},
              'servers': [
                {
                  'domainName': 'm2223.example',
                  'portBindings': [
                    {'port': 443, 'protocol': 'TCP'},
                  ],
                },
              ],
            },
            {
              'profileName': 'good',
              'user': {'name': 'u2223', 'password': 'p2223'},
              'servers': [
                {
                  'domainName': 'm2223.example',
                  'portBindings': [
                    {'port': 8443, 'protocol': ' UDP '},
                  ],
                },
              ],
            },
          ],
        }),
      );
      expect(profiles, hasLength(1));
      expect(profiles.single.network, 'udp');
      final ws = _p(Protocol.mieru)
        ..username = '  '
        ..uuidOrPassword = 'p2223';
      expect(mieruConfigError(ws), isNotNull);
      final udp = _p(Protocol.mieru)
        ..username = 'u2223'
        ..uuidOrPassword = 'p2223'
        ..network = ' UDP ';
      final cfg = buildMieruConfig(udp);
      final server =
          ((cfg['profiles'] as List).first as Map)['servers'] as List;
      final binding = ((server.first as Map)['portBindings'] as List).first;
      expect((binding as Map)['protocol'], 'UDP');
    });

    test('A8 IPv6 malformed brackets, zone encode, Hy2 SNI', () {
      expect(unbracketedHost('[2001:db8::1'), '2001:db8::1');
      expect(unbracketedHost('2001:db8::1]'), '2001:db8::1');
      expect(unbracketedHost('[[2001:db8::1]'), '2001:db8::1');
      expect(unbracketedHost('[2001:db8::1]]'), '2001:db8::1');
      expect(unbracketedHost('[]'), '');
      expect(unbracketedHost('fe80::1%25eth0'), 'fe80::1%eth0');
      expect(authorityHost('fe80::1%eth0'), '[fe80::1%25eth0]');
      expect(authorityHost('[fe80::1%25eth0]'), '[fe80::1%25eth0]');
      // Zone round-trips through a share link.
      final p = _p(Protocol.vless)..address = 'fe80::1%eth0';
      final link = profileToLink(p);
      expect(link, contains('@[fe80::1%25eth0]:8443'));
      expect(parseLink(link)!.address, 'fe80::1%eth0');
      // Hy2 builder SNI unbracketed.
      final hy = _p(Protocol.hysteria2)..address = '[2001:db8::7]';
      final out = buildOutbound(hy, XraySettings())!;
      final tls = (out['streamSettings'] as Map)['tlsSettings'] as Map;
      expect(tls['serverName'], '2001:db8::7');
      final hy2 = _p(Protocol.hysteria2)..sni = '[sni2223.example]';
      final out2 = buildOutbound(hy2, XraySettings())!;
      final tls2 = (out2['streamSettings'] as Map)['tlsSettings'] as Map;
      expect(tls2['serverName'], 'sni2223.example');
    });

    test('A9 Hy2 builder cs/fp/alpn + share cs', () {
      final hy = _p(Protocol.hysteria2)
        ..sni = 'sni2223.example'
        ..alpn = 'h3,h2'
        ..fingerprint = 'chrome'
        ..cipherSuites = 'cs2223a:cs2223b';
      final out = buildOutbound(hy, XraySettings())!;
      final tls = (out['streamSettings'] as Map)['tlsSettings'] as Map;
      expect(tls['alpn'], ['h3', 'h2']);
      expect(tls['fingerprint'], 'chrome');
      expect(tls['cipherSuites'], 'cs2223a:cs2223b');
      // Default ALPN stays h3.
      final plain = buildOutbound(_p(Protocol.hysteria2), XraySettings())!;
      final plainTls = (plain['streamSettings'] as Map)['tlsSettings'] as Map;
      expect(plainTls['alpn'], ['h3']);
      // Share round-trip keeps cs.
      final back = parseLink(profileToLink(hy));
      expect(back!.cipherSuites, 'cs2223a:cs2223b');
      expect(back.alpn, 'h3,h2');
      expect(back.fingerprint, 'chrome');
    });
  });

  group('Low B', () {
    test('B1 editor Save vs Save & Connect exclusion', () {
      final editor = _src('ui/ember/profile_editor.dart');
      expect(editor, contains('if (_saving || _connecting) return;'));
      expect(editor, contains('if (_connecting || _saving) return;'));
      expect(editor, contains('enabled: saved && !_connecting && !_saving'));
    });

    test('B2 disabled chip/button visual + TalkBack', () {
      final theme = _src('ui/ember/ember_theme.dart');
      expect(theme, contains('final bool enabled;'));
      expect(theme, contains('enabled: false,'));
      expect(theme, contains('Opacity('));
      // EmberButton + DashedAddButton announce button state.
      expect('button: true,'.allMatches(theme).length, greaterThanOrEqualTo(3));
      expect(theme, contains('enabled: onTap != null,'));
    });

    test('B3 WARP Reset/Renew/Save exclusion', () {
      final warp = _src('ui/ember/warp_settings_page.dart');
      expect(
        warp,
        contains('bool get _busy => _saving || _renewing || _resetting;'),
      );
      expect(warp, contains('if (_busy) return;'));
      expect(warp, contains('enabled: !_busy,'));
      expect(warp, isNot(contains('onTap: _renewing')));
      expect(warp, isNot(contains('onTap: _resetting')));
    });
  });

  group('Medium C1 stems', () {
    const stems = [
      'mnemonicPhrase',
      'mnemonicWords',
      'seedWords',
      'recoveryWords',
      'authString',
      'credentials',
      'passWords',
      'secretAnswer',
      'mfaCode',
      'twoFactorCode',
      'verificationCode',
      'resetCode',
      'securityAnswer',
    ];
    test('deep scrub + extract + diagnostic know every stem', () {
      for (final stem in stems) {
        final entry = <String, dynamic>{
          'id': 'e2223',
          'protocol': 'vless',
          'extra': {stem: 'value2223secret'},
        };
        final scrubbed = scrubDamagedProfileJson(entry);
        expect(
          jsonEncode(scrubbed),
          isNot(contains('value2223secret')),
          reason: stem,
        );
        expect(
          jsonEncode(extractDamagedProfileSecrets(entry)),
          contains('value2223secret'),
          reason: 'extract $stem',
        );
        expect(
          diagnosticDamagedSecrets(entry),
          contains('value2223secret'),
          reason: 'diag $stem',
        );
      }
    });

    test('text scrub knows every stem, prose survives', () {
      for (final stem in stems) {
        for (final shape in [
          '$stem: value2223secret',
          '$stem=value2223secret',
          '$stem value2223secret',
          '{"$stem":"value2223secret"}',
        ]) {
          expect(
            scrubDiagnosticText(shape),
            isNot(contains('value2223secret')),
            reason: shape,
          );
        }
      }
      // Prose stays readable.
      expect(
        scrubDiagnosticText('verification code required'),
        contains('required'),
      );
      expect(scrubDiagnosticText('reset code expired'), contains('expired'));
      expect(
        scrubDiagnosticText('security answer field is empty'),
        contains('field'),
      );
      // Kotlin mirror needles.
      final kt = _kt();
      for (final needle in [
        'mnemonic[\\\\s_-]?(?:phrase|words)',
        'auth[\\\\s_-]?string',
        'credentials',
        'secret[\\\\s_-]?answer',
        'mfa(?:[\\\\s_-]?code)?',
        'two[\\\\s_-]?factor(?:[\\\\s_-]?code)?',
        'verification(?:[\\\\s_-]?code)?',
        'reset[\\\\s_-]?code',
        'security[\\\\s_-]?answer',
      ]) {
        expect(kt, contains(needle), reason: needle);
      }
    });
  });

  group('Medium C2 multi-word mnemonic', () {
    test('whole rest of line redacts, tails know every word', () {
      const words = 'alpha2223 bravo2223 charlie2223 delta2223 echo2223';
      for (final shape in [
        'mnemonic: $words',
        'mnemonicPhrase: $words',
        'seed phrase $words',
        'recoveryWords = $words',
        'backup phrase is $words',
        'mnemonic - $words',
      ]) {
        final out = scrubDiagnosticText(shape);
        for (final w in words.split(' ')) {
          expect(out, isNot(contains(w)), reason: shape);
        }
      }
      // Next line survives.
      final two = scrubDiagnosticText('mnemonic: $words\nstatus ok2223');
      expect(two, contains('status'));
      // Prose survives.
      expect(
        scrubDiagnosticText('mnemonic phrase is required'),
        contains('required'),
      );
      expect(
        scrubDiagnosticText('seed phrase field is empty'),
        contains('field'),
      );
      // Diagnostic tails carry every word.
      final entry = <String, dynamic>{
        'id': 'e2223',
        'note': 'mnemonic: $words',
      };
      final diag = diagnosticDamagedSecrets(entry);
      for (final w in words.split(' ')) {
        expect(diag, contains(w), reason: w);
      }
      // Unknown-context deep scrub too.
      final scrubbed = scrubDamagedProfileJson(entry);
      expect(jsonEncode(scrubbed), isNot(contains('bravo2223')));
      // Kotlin mirror.
      expect(_kt(), contains('multi-'));
      expect(_kt(), contains('backup[\\\\s_-]?(?:phrase|words?|answer)'));
    });
  });

  group('Low C', () {
    test('C1 digit tail deep + password_2 text', () {
      for (final key in [
        'password2value',
        'token_2_hash',
        'secret2id',
        'password_2',
        'key2material',
      ]) {
        final entry = <String, dynamic>{
          'id': 'e2223',
          'extra': {key: 'value2223secret'},
        };
        expect(
          jsonEncode(scrubDamagedProfileJson(entry)),
          isNot(contains('value2223secret')),
          reason: key,
        );
      }
      for (final shape in [
        'password_2: value2223secret',
        'password_2=value2223secret',
        'token-2 value2223secret',
        'password_2_value: value2223secret',
        'authorization_2: value2223secret',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('value2223secret')),
          reason: shape,
        );
      }
      expect(_kt(), contains('password_2 tail'));
    });

    test('C2 separators token~+%&^# etc', () {
      for (final sep in ['~', '+', '%', '&', '^', '\$', '!', '?']) {
        for (final shape in [
          'token${sep}value2223secret',
          'token $sep value2223secret',
          'password${sep}value2223secret',
        ]) {
          expect(
            scrubDiagnosticText(shape),
            isNot(contains('value2223secret')),
            reason: shape,
          );
        }
      }
      // Prose after a separator stays.
      expect(scrubDiagnosticText('token! expired'), contains('expired'));
      expect(scrubDiagnosticText('host! unreachable'), contains('unreachable'));
      expect(_kt(), contains('[,;/|#@~+%&^'));
    });

    test('C3 header containers array/collection/entries/...', () {
      for (final key in [
        'headersArray',
        'headerCollection',
        'headersEntries',
        'headerDict',
        'headersData',
        'headerValues',
        'headersJson',
        'customHeadersArray',
      ]) {
        final entry = <String, dynamic>{
          'id': 'e2223',
          'extra': {
            key: {'Authorization': 'value2223secret'},
          },
        };
        expect(
          jsonEncode(scrubDamagedProfileJson(entry)),
          isNot(contains('value2223secret')),
          reason: key,
        );
        expect(
          diagnosticDamagedSecrets(entry),
          contains('value2223secret'),
          reason: 'diag $key',
        );
      }
      // Text shape behind a container name.
      expect(
        scrubDiagnosticText('headersArray[Authorization]=value2223secret'),
        isNot(contains('value2223secret')),
      );
      expect(
        scrubDiagnosticText('headersJson[X-Api-Key]=value2223secret'),
        isNot(contains('value2223secret')),
      );
      expect(_kt(), contains('Array|Collection|Entries|Dict|Data|Values|Json'));
    });

    test('C4 tombstone non-Map merge keeps both sides', () {
      const legacy = 'vless|cred2223|a2223.example|443';
      final hashed = migrateTombstoneKey(legacy);
      final doc = <String, dynamic>{
        'id': 's2223',
        'deletedProfileData': {
          legacy: 'password=value2223secret',
          hashed: {'name': 'gone2223', 'uuidOrPassword': 'cred2223'},
        },
      };
      // Deep scrub merge: map side + scrubbed non-Map side.
      final scrubbed = scrubSubscriptionJson(doc);
      final data = (scrubbed['deletedProfileData'] as Map)[hashed] as Map;
      expect(data['name'], 'gone2223');
      expect(data.containsKey('__nonMapTombstone__'), isTrue);
      expect(jsonEncode(scrubbed), isNot(contains('value2223secret')));
      // Extract preserves both; apply restores both.
      final blob = extractDamagedSubscriptionSecrets(doc);
      expect(jsonEncode(blob), contains('value2223secret'));
      final applied = applySubscriptionSecrets(scrubbed, {
        ...extractSubscriptionSecrets(doc),
        'damagedDeep': blob['damagedDeep'],
      });
      final restored = (applied['deletedProfileData'] as Map)[hashed] as Map;
      expect(restored['__nonMapTombstone__'], 'password=value2223secret');
      expect(restored['uuidOrPassword'], 'cred2223');
      // fromJson wraps + merges instead of skipping.
      final sub = Subscription.fromJson({
        'id': 's2223',
        'deletedProfileData': {
          legacy: 'note2223',
          hashed: {'name': 'gone2223'},
        },
      });
      expect(sub.deletedProfileData[hashed]!['name'], 'gone2223');
      expect(
        sub.deletedProfileData[hashed]!['__nonMapTombstone__'],
        'note2223',
      );
      // Two distinct non-Maps keep both.
      final merged = mergeTombstoneEntry('one2223', 'two2223') as Map;
      expect(merged['__dup__'], containsAll(['one2223', 'two2223']));
    });

    test('C5 tombstone cap load trim + retention stash', () {
      final keys = [
        for (var i = 0; i < 620; i++) 'tk2|vless|h$i|a.example|443',
      ];
      final sub = Subscription.fromJson({
        'id': 's2223',
        'deletedProfileKeys': keys,
        'purgedProfileKeys': keys,
        'deletedProfileData': {
          for (var i = 0; i < 620; i++)
            keys[i]: {'name': 'gone$i', 'uuidOrPassword': 'cred$i'},
        },
      });
      expect(sub.deletedProfileKeys, hasLength(tombstoneCap));
      expect(sub.purgedProfileKeys, hasLength(tombstoneCap));
      expect(sub.deletedProfileData, hasLength(tombstoneCap));
      expect(sub.deletedProfileKeys.first, keys[120]);
      // Dropped side stashed for controller retention.
      expect(sub.trimmedTombstoneKeys, contains(keys.first));
      expect(sub.trimmedTombstoneData.map((e) => e['name']), contains('gone0'));
      // Controller retains + clears (source lock).
      final ctrl = _src('xray/xray_controller.dart');
      expect(ctrl, contains('_retainTrimmedTombstones(subscriptions);'));
      expect(ctrl, contains('sub.trimmedTombstoneKeys = [];'));
    });

    test('C6 private-key lowercase/PGP Dart + Kotlin block', () {
      const body = 'MII2223secretmaterial';
      for (final shape in [
        '-----BEGIN PRIVATE KEY-----\n$body\n-----END PRIVATE KEY-----',
        '-----begin private key-----\n$body\n-----end private key-----',
        '-----BEGIN PGP PRIVATE KEY BLOCK-----\n$body\n'
            '-----END PGP PRIVATE KEY BLOCK-----',
        '-----begin pgp private key block-----\n$body\n'
            '-----end pgp private key block-----',
        '-----BEGIN RSA PRIVATE KEY-----\n$body',
      ]) {
        expect(
          scrubDiagnosticText('x $shape y'),
          isNot(contains(body)),
          reason: shape.split('\n').first,
        );
      }
      // Public key block is not a private key.
      expect(
        scrubDiagnosticText(
          '-----BEGIN PUBLIC KEY-----\n$body\n-----END PUBLIC KEY-----',
        ),
        contains('PUBLIC KEY'),
      );
      final kt = _kt();
      expect(kt, contains('PRIVATE[ \\\\t]+KEY'));
      expect(kt, contains('<redacted-key>'));
    });
  });
}
