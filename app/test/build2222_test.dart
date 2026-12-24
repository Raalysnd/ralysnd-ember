/// Build 2222 regression lock: independent rescan 2221 —
/// A 1M+6L, B 3L, C 1M+5L, D 0. Xray-JSON TLS ech/cs
/// import, credential stems (deep/text/extract/diag,
/// Dart+Kotlin), SOCKS/HTTP share transport+cs, WG conf
/// empty repeat, WG JSON malformed endpoint skip, Mieru
/// whitespace domain, Clash servername alias + verbatim
/// client-random-prefix, IPv6 double-bracket/embedded
/// port, editor save-then-connect, Qeli plain chip,
/// WARP reset mounted guard, digit-suffix keys,
/// separator residuals, header containers,
/// addSubscription rollback purge, duplicate tombstone
/// merge.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/clash_import.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/profile_validation.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/wg_conf.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

Profile _p(Protocol protocol) => Profile(
  id: 'p2222',
  name: 'n2222',
  protocol: protocol,
  address: 'proxy2222.example',
  port: 8443,
  uuidOrPassword: 'cred2222',
);

void main() {
  group('Medium A-M1 Xray-JSON tls ech/cs import', () {
    test('all base() protocols keep echConfigList + cipherSuites', () {
      Map<String, dynamic> doc(
        String protocol,
        Map<String, dynamic> settings,
      ) => {
        'outbounds': [
          {
            'protocol': protocol,
            'settings': settings,
            'streamSettings': {
              'network': 'ws',
              'security': 'tls',
              'tlsSettings': {
                'serverName': 'sni2222.example',
                'echConfigList': 'ech2222list',
                'cipherSuites': 'cs2222:cs2222b',
              },
              'wsSettings': {'path': '/ws2222'},
            },
          },
        ],
      };
      final cases = <String, Map<String, dynamic>>{
        'vless': {'address': 'a2222.example', 'port': 443, 'id': 'u2222'},
        'vmess': {'address': 'a2222.example', 'port': 443, 'id': 'u2222'},
        'trojan': {'address': 'a2222.example', 'port': 443, 'password': 'p'},
        'shadowsocks': {
          'address': 'a2222.example',
          'port': 443,
          'password': 'p',
          'method': 'aes-256-gcm',
        },
        'socks': {'address': 'a2222.example', 'port': 1080},
        'http': {'address': 'a2222.example', 'port': 8080},
      };
      for (final e in cases.entries) {
        final profiles = parseSubscription(jsonEncode(doc(e.key, e.value)));
        expect(profiles, hasLength(1), reason: e.key);
        expect(profiles.single.echConfigList, 'ech2222list', reason: e.key);
        expect(profiles.single.cipherSuites, 'cs2222:cs2222b', reason: e.key);
        // Builder re-emits both (the round-trip that was broken).
        final out = buildOutbound(profiles.single, XraySettings());
        if (out != null) {
          final tls = (out['streamSettings'] as Map?)?['tlsSettings'] as Map?;
          if (tls != null) {
            expect(tls['echConfigList'], 'ech2222list', reason: e.key);
            expect(tls['cipherSuites'], 'cs2222:cs2222b', reason: e.key);
          }
        }
      }
    });

    test('link aliases ech/cs read, canonical wins', () {
      Profile one(Map<String, dynamic> tls) => parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'vless',
              'settings': {'address': 'a.example', 'port': 443, 'id': 'u'},
              'streamSettings': {'security': 'tls', 'tlsSettings': tls},
            },
          ],
        }),
      ).single;
      final alias = one({'ech': 'echalias', 'cs': 'csalias'});
      expect(alias.echConfigList, 'echalias');
      expect(alias.cipherSuites, 'csalias');
      final canon = one({
        'echConfigList': 'echcanon',
        'ech': 'echalias',
        'cipherSuites': 'cscanon',
        'cs': 'csalias',
      });
      expect(canon.echConfigList, 'echcanon');
      expect(canon.cipherSuites, 'cscanon');
    });
  });

  group('Medium C-M1 credential stems', () {
    const stems = [
      'mnemonic',
      'recoveryPhrase',
      'backupPhrase',
      'seedPhrase',
      'preshared',
      'preShared',
      'authStr',
      'auth_str',
      'accessCode',
      'securityCode',
      'backupCode',
      'recoveryCode',
      'oneTimeCode',
    ];
    test('deep scrub + extract + diagnostic know every stem', () {
      for (final stem in stems) {
        final entry = <String, dynamic>{
          'id': 'd2222',
          'protocol': 'vless',
          'extra2222': {stem: 'stemsecret2222'},
        };
        final scrubbed = scrubProfileJson(entry);
        expect(
          jsonEncode(scrubbed),
          isNot(contains('stemsecret2222')),
          reason: stem,
        );
        final blob = extractDamagedProfileSecrets(entry);
        expect(jsonEncode(blob), contains('stemsecret2222'), reason: stem);
        expect(
          diagnosticDamagedSecrets(entry),
          contains('stemsecret2222'),
          reason: stem,
        );
        expect(
          diagnosticSecretValues({stem: 123456}),
          contains('123456'),
          reason: stem,
        );
      }
    });

    test('text scrub: assignment + keyword-then, seedPhrase whole', () {
      for (final stem in stems) {
        expect(
          scrubDiagnosticText('$stem: stemsecret2222'),
          isNot(contains('stemsecret2222')),
          reason: stem,
        );
        expect(
          scrubDiagnosticText('$stem stemsecret2222'),
          isNot(contains('stemsecret2222')),
          reason: '$stem keyword-then',
        );
      }
      // The named leak: 'seed <redacted>: x'.
      final out = scrubDiagnosticText('seedPhrase: stemsecret2222');
      expect(out, isNot(contains('stemsecret2222')));
      expect(out, contains('seedPhrase'));
      // Spaced forms.
      expect(
        scrubDiagnosticText('seed phrase: stemsecret2222'),
        isNot(contains('stemsecret2222')),
      );
      expect(
        scrubDiagnosticText('recovery code stemsecret2222'),
        isNot(contains('stemsecret2222')),
      );
      // Prose + schema intact.
      expect(scrubDiagnosticText('mnemonic failed'), 'mnemonic failed');
      expect(
        scrubDiagnosticText('recovery code expired'),
        'recovery code expired',
      );
      expect(
        scrubDiagnosticText('access code settings'),
        'access code settings',
      );
      final schema = scrubProfileJson({
        'id': 's2222',
        'protocol': 'vless',
        'address': 'a2222.example',
        'path': '/ws?token=keep2222',
      });
      expect(schema['path'], '/ws?token=keep2222');
    });

    test('Kotlin mirror carries the stems', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      expect(kt, contains('mnemonic|recovery'));
      expect(kt, contains('one'));
      expect(kt, contains('time'));
      expect(kt, contains('Build 2222 (Medium C-M1)'));
    });
  });

  group('Low A', () {
    test('A1 SOCKS/HTTP share codec cs + transport round-trip', () {
      for (final proto in [Protocol.socks, Protocol.http]) {
        final p = _p(proto)
          ..username = 'u2222'
          ..security = 'tls'
          ..sni = 'sni2222.example'
          ..cipherSuites = 'cs2222'
          ..network = 'ws'
          ..host = 'host2222.example'
          ..path = '/ws2222'
          ..transportHeaders = '{"X-Test2222":"v2222"}';
        final link = profileToLink(p);
        expect(link, contains('cs=cs2222'), reason: '$proto');
        expect(link, contains('type=ws'), reason: '$proto');
        final back = parseLink(link);
        expect(back, isNotNull, reason: '$proto $link');
        expect(back!.cipherSuites, 'cs2222', reason: '$proto');
        expect(back.network, 'ws', reason: '$proto');
        expect(back.host, 'host2222.example', reason: '$proto');
        expect(back.path, '/ws2222', reason: '$proto');
        expect(back.transportHeaders, contains('X-Test2222'), reason: '$proto');
        // gRPC serviceName, no TLS.
        final g = _p(proto)
          ..network = 'grpc'
          ..serviceName = 'svc2222'
          ..mode = 'multi';
        final gBack = parseLink(profileToLink(g));
        expect(gBack!.network, 'grpc', reason: '$proto grpc');
        expect(gBack.serviceName, 'svc2222', reason: '$proto grpc');
        // Plain profile byte-identical shape: no query at all.
        final plain = _p(proto);
        expect(profileToLink(plain), isNot(contains('?')), reason: '$proto');
      }
    });

    test('A2 WG conf empty repeated list key keeps accumulated', () {
      final result = parseWgConf(
        '[Interface]\n'
        'PrivateKey = priv2222\n'
        'Address = 10.0.0.2/32\n'
        'Address =\n'
        'DNS = 1.1.1.1\n'
        'DNS =\n'
        '[Peer]\n'
        'PublicKey = pub2222\n'
        'Endpoint = wg2222.example:51820\n'
        'AllowedIPs = 10.0.0.0/8\n'
        'AllowedIPs =\n',
        baseName: 'wg2222',
        idFor: () => 'wg2222',
      );
      expect(result.profiles, hasLength(1));
      final p = result.profiles.single;
      expect(p.localAddress, contains('10.0.0.2/32'));
      expect(p.wgDns, contains('1.1.1.1'));
      expect(p.wgAllowedIPs, '10.0.0.0/8');
    });

    test('A3 WG JSON malformed endpoint skips, never manufactures', () {
      List<Profile> wg(String endpoint) => parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'wireguard',
              'settings': {
                'secretKey': 'sk2222',
                'peers': [
                  {'publicKey': 'pk2222', 'endpoint': endpoint},
                ],
              },
            },
          ],
        }),
      );
      for (final bad in [
        'host2222.example:99999',
        'host2222.example:0',
        'host2222.example:abc',
        '[2001:db8::1]:99999',
        '[2001:db8::1]:0',
        '[2001:db8::1',
        '',
        ':51820',
      ]) {
        expect(wg(bad), isEmpty, reason: bad);
      }
      // No port defaults; explicit valid port parses.
      expect(wg('host2222.example').single.port, 51820);
      expect(wg('host2222.example').single.address, 'host2222.example');
      expect(wg('[2001:db8::1]').single.port, 51820);
      expect(wg('[2001:db8::1]:51821').single.port, 51821);
      expect(wg('host2222.example:51822').single.port, 51822);
    });

    test('A4 Mieru whitespace domainName falls back to ip', () {
      final profiles = parseSubscription(
        jsonEncode({
          'profiles': [
            {
              'profileName': 'm2222',
              'user': {'name': 'u2222', 'password': 'p2222'},
              'servers': [
                {
                  'domainName': '   ',
                  'ipAddress': '188.114.99.2',
                  'portBindings': [
                    {'port': 443, 'protocol': 'TCP'},
                  ],
                },
                {
                  'domainName': ' mieru2222.example ',
                  'ipAddress': '188.114.99.3',
                  'portBindings': [
                    {'port': 8443, 'protocol': 'UDP'},
                  ],
                },
              ],
            },
          ],
        }),
      );
      expect(profiles, hasLength(2));
      expect(profiles[0].address, '188.114.99.2');
      expect(profiles[1].address, 'mieru2222.example');
    });

    test('A5 Clash servername alias + verbatim client-random-prefix', () {
      var n = 0;
      final result = parseClashYaml(
        'proxies:\n'
        '  - {name: s1, type: socks5, server: s2222.example, port: 1080,'
        ' tls: true, servername: ssni2222.example}\n'
        '  - {name: h1, type: http, server: h2222.example, port: 8080,'
        ' tls: true, servername: hsni2222.example}\n'
        '  - name: t1\n'
        '    type: trusttunnel\n'
        '    server: t2222.example\n'
        '    port: 443\n'
        '    username: u2222\n'
        '    password: p2222\n'
        '    client-random-prefix: "  pref2222  "\n',
        () => 'id${n++}',
      );
      expect(result.profiles, hasLength(3));
      expect(result.profiles[0].sni, 'ssni2222.example');
      expect(result.profiles[1].sni, 'hsni2222.example');
      final opts = jsonDecode(result.profiles[2].trustTunnelOptions) as Map;
      expect(opts['clientRandomPrefix'], '  pref2222  ');
    });

    test('A6 IPv6 double-bracket + embedded port normalize', () {
      expect(unbracketedHost('[[2001:db8::1]]'), '2001:db8::1');
      expect(unbracketedHost('[2001:db8::1]:8443'), '2001:db8::1');
      expect(unbracketedHost('[[2001:db8::1]]:8443'), '2001:db8::1');
      expect(unbracketedHost('[2001:db8::1]'), '2001:db8::1');
      expect(unbracketedHost('2001:db8::1'), '2001:db8::1');
      expect(unbracketedHost('host2222.example'), 'host2222.example');
      expect(authorityHost('[[2001:db8::1]]'), '[2001:db8::1]');
      expect(authorityHost('[2001:db8::1]:8443'), '[2001:db8::1]');
      // Sanitizer + export round-trip.
      final p = _p(Protocol.vless)..address = '[[2001:db8::9]]:8443';
      sanitizeImportedProfile(p);
      expect(p.address, '2001:db8::9');
      final link = profileToLink(p);
      expect(link, contains('@[2001:db8::9]:8443'));
      expect(link, isNot(contains('[[')));
      expect(parseLink(link)!.address, '2001:db8::9');
    });
  });

  group('Low B', () {
    test('B1 editor Connect saves first, label says so', () {
      final editor = _src('ui/ember/profile_editor.dart');
      expect(editor, contains('Build 2222 (rescan 2221 Low B1)'));
      expect(editor, contains('_saveInner(pop: false)'));
      expect(editor, contains('saveAction'));
      expect(editor, contains('connectAction'));
      // Disconnect path untouched (no save).
      final connect = editor.substring(editor.indexOf('_connectFromEditor'));
      expect(
        connect.indexOf('await xray.disconnect()'),
        lessThan(connect.indexOf('_saveInner(pop: false)')),
      );
    });

    test('B2 Qeli Profiles chip plain when no opener', () {
      final qeli = _src('ui/ember/qeli_pages.dart');
      expect(qeli, contains('onTap: onOpenServers)'));
      expect(qeli, isNot(contains('onOpenServers ?? () {}')));
    });

    test('B3 WARP reset mounted guard after confirm', () {
      final warp = _src('ui/ember/warp_settings_page.dart');
      // Build 2223 (Low B3): the busy slot claims
      // before the dialog; the mounted guard rides
      // the confirm check itself.
      expect(warp, contains('if (!confirmed || !mounted) return;'));
      expect(
        warp.indexOf('setState(() => _resetting = true)'),
        lessThan(warp.indexOf('showEmberConfirm')),
      );
    });
  });

  group('Low C', () {
    test('C1 digit-suffix keys text + deep', () {
      for (final key in ['password2', 'token2', 'secret2', 'credential2']) {
        expect(
          scrubDiagnosticText('$key: digitsecret2222'),
          isNot(contains('digitsecret2222')),
          reason: key,
        );
        expect(
          scrubDiagnosticText('$key digitsecret2222'),
          isNot(contains('digitsecret2222')),
          reason: '$key keyword-then',
        );
      }
      for (final key in [
        'basic2',
        'key2',
        'auth2',
        'pin2',
        'uuid2',
        'user2',
        'pass2',
        'password2',
        'token2',
        'secret2',
        'credential2',
      ]) {
        final entry = <String, dynamic>{
          'id': 'd2222',
          'extra2222': {key: 'digitsecret2222'},
        };
        expect(
          jsonEncode(scrubProfileJson(entry)),
          isNot(contains('digitsecret2222')),
          reason: key,
        );
        expect(
          diagnosticDamagedSecrets(entry),
          contains('digitsecret2222'),
          reason: key,
        );
        expect(
          diagnosticSecretValues({key: 654321}),
          contains('654321'),
          reason: key,
        );
      }
      expect(scrubDiagnosticText('token2 expired'), 'token2 expired');
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      expect(kt, contains('Build 2222 (Low C1)'));
    });

    test('C2 separator residuals Dart (+Kotlin mirror locks)', () {
      for (final shape in [
        'token/sepsecret2222',
        'token| sepsecret2222',
        'token|sepsecret2222',
        'token#sepsecret2222',
        'token# sepsecret2222',
        'token@sepsecret2222',
        'token->sepsecret2222',
        'token -> sepsecret2222',
        '<token> sepsecret2222',
        '*token* sepsecret2222',
        '_token_ sepsecret2222',
        'token：sepsecret2222',
        'relay/relayhost2222',
        'host/hostlabel2222',
      ]) {
        final out = scrubDiagnosticText(shape);
        expect(out, isNot(contains('sepsecret2222')), reason: shape);
        expect(out, isNot(contains('relayhost2222')), reason: shape);
        expect(out, isNot(contains('hostlabel2222')), reason: shape);
      }
      // Prose intact.
      expect(scrubDiagnosticText('*token* expired'), '*token* expired');
      expect(scrubDiagnosticText('token/expired'), 'token/expired');
      expect(scrubDiagnosticText('relay/failed'), 'relay/failed');
      expect(scrubDiagnosticText('host unreachable'), 'host unreachable');
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      expect(kt, contains('Build 2222 (Low C2)'));
      expect(kt, contains('：'));
    });

    test('C3 header containers deep + extract + diagnostic', () {
      for (final key in [
        'headersList',
        'headerList',
        'headerMap',
        'headersMap',
        'headers2',
        'headerx',
        'requestHeadersList',
      ]) {
        final entry = <String, dynamic>{
          'id': 'd2222',
          'extra2222': {
            key: {'Authorization': 'headersecret2222'},
          },
        };
        expect(
          jsonEncode(scrubProfileJson(entry)),
          isNot(contains('headersecret2222')),
          reason: key,
        );
        expect(
          jsonEncode(extractDamagedProfileSecrets(entry)),
          contains('headersecret2222'),
          reason: key,
        );
        expect(
          diagnosticDamagedSecrets(entry),
          contains('headersecret2222'),
          reason: key,
        );
      }
    });

    test('C4 addSubscription rollback purges before remove', () {
      final controller = _src('xray/xray_controller.dart');
      final add = controller.substring(
        controller.indexOf('Future<Subscription> addSubscription('),
      );
      final rollback = add.substring(0, add.indexOf('return sub;'));
      expect(rollback, contains('Build 2222 (rescan 2221 Low C4)'));
      expect(
        rollback.indexOf('_purgeSupersededDamaged();'),
        lessThan(rollback.indexOf('subscriptions.remove(sub);')),
      );
    });

    test('C5 duplicate legacy+hashed tombstone merges, plaintext wins', () {
      final legacy = 'vless|cred2222|a2222.example|443|tcp|tls|sni2222|ws|/p|h';
      final hashed = migrateTombstoneKey(legacy);
      Map<String, dynamic> profileJson(String cred) => {
        'id': 't2222',
        'protocol': 'vless',
        'address': 'a2222.example',
        'port': 443,
        'uuidOrPassword': cred,
        'name': 'tomb2222',
      };
      for (final order in [0, 1]) {
        final data = order == 0
            ? {legacy: profileJson('cred2222'), hashed: profileJson('')}
            : {hashed: profileJson(''), legacy: profileJson('cred2222')};
        final sub = Subscription.fromJson({
          'id': 's2222',
          'deletedProfileData': data,
        });
        expect(sub.deletedProfileData.keys, [hashed], reason: '$order');
        expect(
          sub.deletedProfileData[hashed]!['uuidOrPassword'],
          'cred2222',
          reason: '$order',
        );
        // Vault fold keeps the credential either order.
        final blob = extractSubscriptionSecrets({
          'id': 's2222',
          'deletedProfileData': data,
        });
        expect(jsonEncode(blob), contains('cred2222'), reason: '$order');
        // Deep scrub merge: one hashed entry, scrubbed.
        final scrubbed = scrubSubscriptionJson({
          'id': 's2222',
          'deletedProfileData': data,
        });
        final scrubbedData = scrubbed['deletedProfileData'] as Map;
        expect(scrubbedData.keys, [hashed], reason: '$order');
        expect(jsonEncode(scrubbed), isNot(contains('cred2222')));
        // Apply-back restores the credential.
        final applied = applySubscriptionSecrets(scrubbed, blob);
        final appliedData = applied['deletedProfileData'] as Map;
        expect(
          (appliedData[hashed] as Map)['uuidOrPassword'],
          'cred2222',
          reason: '$order',
        );
      }
    });
  });

  test('pubspec is 2.2.0+2240', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: 2.2.0+2240'),
    );
    expect(_src('app_info.dart'), contains("defaultValue: '2240'"));
  });
}
