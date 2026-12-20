/// Build 2221 regression lock: independent rescan 2220 —
/// A 1M+5L, B 1L, C 3M+7L. SOCKS/HTTP TLS preserved,
/// TUIC method vaulted/scrubbed, tombstone keys hashed,
/// deep-scrub stems/headers/unknown text, IPv6 authority
/// centralised, WG list accumulation, Clash verbatim
/// credentials, WG endpoint/Mieru empty-domain, editor
/// network clamp, scrub residual shapes, damaged-id
/// shapes, supersede purge paths, retention, diagnostic
/// visibility, damagedDeep apply-back + vault key
/// collision, Bridge poll pause/resume.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/urnetwork/urnetwork_client.dart';
import 'package:firefox_vpn/xray/clash_import.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/mieru_config.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/profile_validation.dart';
import 'package:firefox_vpn/xray/singbox_config.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/wg_conf.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

Profile _p(Protocol protocol) => Profile(
  id: 'p2221',
  name: 'n2221',
  protocol: protocol,
  address: 'proxy2221.example',
  port: 8443,
  uuidOrPassword: 'cred2221',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Medium A-M1 SOCKS/HTTP TLS', () {
    test('sanitizer keeps socks/http tls, strips reality + SS tls', () {
      for (final proto in [Protocol.socks, Protocol.http]) {
        final p = _p(proto)
          ..security = 'tls'
          ..sni = 'sni2221.example';
        sanitizeImportedProfile(p);
        expect(p.security, 'tls', reason: '$proto');
        expect(p.sni, 'sni2221.example');
        final r = _p(proto)..security = 'reality';
        sanitizeImportedProfile(r);
        expect(r.security, '', reason: '$proto reality');
      }
      final ss = _p(Protocol.shadowsocks)..security = 'tls';
      sanitizeImportedProfile(ss);
      expect(ss.security, '');
    });

    test('UR HTTPS profile survives store round-trip + export/import', () {
      final profiles = urProfilesForProxy(
        account: UrAccount(id: 'a2221', label: 'A'),
        proxy: const UrProxy(
          clientId: 'c2221',
          proxyId: 'x2221',
          host: 'ur2221.example',
          httpPort: 0,
          httpsPort: 9443,
          socksPort: 0,
          authToken: 'urtok2221',
          wgConfigText: '',
          exit: null,
          proFeatures: [],
        ),
        multiAccount: false,
        sameCountryOrdinal: 1,
      );
      expect(profiles, hasLength(1));
      final https = profiles.single;
      expect(https.security, 'tls');
      // Store round-trip (fromJson sanitizes).
      final restored = Profile.fromJson(https.toJson());
      expect(restored.security, 'tls');
      expect(restored.sni, 'ur2221.example');
      // Share export carries tls+SNI; import restores.
      final link = profileToLink(https);
      expect(link, contains('security=tls'));
      expect(link, contains('sni=ur2221.example'));
      final back = parseLink(link);
      expect(back, isNotNull);
      expect(back!.security, 'tls');
      expect(back.sni, 'ur2221.example');
      // Builder emits the TLS hop.
      final out = buildOutbound(restored, XraySettings())!;
      final stream = out['streamSettings'] as Map;
      expect(stream['security'], 'tls');
    });

    test('Clash tls:true socks/http import + builder TLS', () {
      var n = 0;
      final result = parseClashYaml(
        'proxies:\n'
        '  - {name: s1, type: socks5, server: s2221.example, port: 1080,'
        ' username: u2221, password: p2221, tls: true, sni: sni2221.example}\n'
        '  - {name: h1, type: http, server: h2221.example, port: 8080,'
        ' tls: true, sni: hsni2221.example}\n',
        () => 'id${n++}',
      );
      expect(result.profiles, hasLength(2));
      for (final p in result.profiles) {
        expect(p.security, 'tls', reason: p.name);
        expect(p.sni, contains('sni2221'));
        final out = buildOutbound(p, XraySettings())!;
        expect((out['streamSettings'] as Map)['security'], 'tls');
        final back = parseLink(profileToLink(p));
        expect(back!.security, 'tls');
        expect(back.sni, p.sni);
      }
    });

    test('editor shows SOCKS/HTTP security + SNI, reality clamps', () {
      final editor = _src('ui/ember/profile_editor.dart');
      expect(editor, contains('Build 2221 (Medium A-M1)'));
      expect(editor, contains("_p.security == 'tls' ? 'tls' : ''"));
    });
  });

  group('Medium C-M1 TUIC method', () {
    final tuic = <String, dynamic>{
      'id': 't2221',
      'name': 'tuic2221',
      'protocol': 'tuic',
      'address': 'tuic2221.example',
      'port': 443,
      'uuidOrPassword': 'uuid2221',
      'method': 'tuicpass2221',
    };

    test('live scrub/extract/apply/diagnostic', () {
      final scrubbed = scrubProfileJson(tuic);
      expect(scrubbed['method'], '');
      expect(jsonEncode(scrubbed), isNot(contains('tuicpass2221')));
      final blob = extractProfileSecrets(tuic);
      expect(blob['method'], 'tuicpass2221');
      final applied = applyProfileSecrets(scrubbed, blob);
      expect(applied['method'], 'tuicpass2221');
      expect(diagnosticTuicMethod(tuic), ['tuicpass2221']);
      expect(diagnosticDamagedSecrets(tuic), contains('tuicpass2221'));
    });

    test('tombstone + damaged trim/case; SS method untouched', () {
      final sub = <String, dynamic>{
        'id': 's2221',
        'name': 'sub2221',
        'deletedProfileData': {'k1': tuic},
      };
      final scrubbedSub = scrubSubscriptionJson(sub);
      expect(jsonEncode(scrubbedSub), isNot(contains('tuicpass2221')));
      final blob = extractSubscriptionSecrets(sub);
      expect(jsonEncode(blob), contains('tuicpass2221'));
      final applied = applySubscriptionSecrets(scrubbedSub, blob);
      expect(jsonEncode(applied), contains('tuicpass2221'));

      final damaged = {...tuic, 'protocol': ' TUIC '};
      expect(scrubDamagedProfileJson(damaged)['method'], '');
      expect(
        jsonEncode(extractDamagedProfileSecrets(damaged)),
        contains('tuicpass2221'),
      );
      expect(diagnosticDamagedSecrets(damaged), contains('tuicpass2221'));

      final ss = <String, dynamic>{
        'id': 'ss2221',
        'protocol': 'shadowsocks',
        'method': 'aes-256-gcm',
        'uuidOrPassword': 'sspass2221',
      };
      expect(scrubProfileJson(ss)['method'], 'aes-256-gcm');
      expect(extractProfileSecrets(ss).containsKey('method'), isFalse);
      expect(diagnosticTuicMethod(ss), isEmpty);
    });

    test('controller retention/diagnostic include TUIC method', () {
      final c = _src('xray/xray_controller.dart');
      expect(c, contains('diagnosticTuicMethod(json)'));
      expect(c, contains('diagnosticTuicMethod(oldJson)'));
      expect(c, contains('diagnosticTuicMethod(e.value)'));
      expect(c, contains("p.method = pick('method', p.method)"));
    });
  });

  group('Medium C-M2 tombstone keys hashed', () {
    Profile wg() => _p(Protocol.wireguard)
      ..secretKey = 'wgprivate2221'
      ..peerPublicKey = 'wgpeer2221'
      ..preSharedKey = 'wgpsk2221'
      ..localAddress = '10.0.0.2/32';

    test('key carries no credential; parse + stability', () {
      final key = profileTombstoneKey(wg());
      expect(key, startsWith('tk2|wireguard|'));
      for (final secret in ['wgprivate2221', 'wgpsk2221', 'wgpeer2221']) {
        expect(key, isNot(contains(secret)), reason: secret);
      }
      expect(profileTombstoneKey(wg()), key);
      final parsed = parseTombstoneKey(key)!;
      expect(parsed.protocol, 'wireguard');
      expect(parsed.address, 'proxy2221.example');
      expect(parsed.port, 8443);
      // A different credential is a different key.
      final other = wg()..secretKey = 'other2221';
      expect(profileTombstoneKey(other), isNot(key));
    });

    test('legacy key migrates to the same suppression key', () {
      final p = wg();
      final legacy =
          '${profileIdentityKey(p)}|${p.network}|${p.security}|'
          '${p.path}|${p.host}|${p.serviceName}|${p.flow}';
      expect(legacy, contains('wgprivate2221'));
      expect(migrateTombstoneKey(legacy), profileTombstoneKey(p));
      expect(tombstoneKeyComponents(legacy), contains('wgprivate2221'));
      // Subscription load migrates lists + data keys.
      final sub = Subscription.fromJson({
        'id': 's2221',
        'deletedProfileKeys': [legacy],
        'purgedProfileKeys': [legacy],
        'deletedProfileData': {legacy: p.toJson()},
      });
      expect(sub.deletedProfileKeys, [profileTombstoneKey(p)]);
      expect(sub.purgedProfileKeys, [profileTombstoneKey(p)]);
      expect(sub.deletedProfileData.keys, [profileTombstoneKey(p)]);
      // Scrubbed state/backup shape carries no private key.
      final scrubbed = scrubSubscriptionJson(sub.toJson());
      final text = jsonEncode(scrubbed);
      expect(text, isNot(contains('wgprivate2221')));
      expect(text, isNot(contains('wgpsk2221')));
      expect(text, contains('tk2|wireguard|'));
      // Diagnostic scrub knows the legacy components.
      final known = diagnosticDamagedSecrets({
        'id': 's2221',
        'deletedProfileKeys': [legacy],
      }, subscription: true);
      expect(known, contains('wgprivate2221'));
      final line = scrubDiagnosticText(
        'wg wgprivate2221 down',
        knownSecrets: known,
      );
      expect(line, isNot(contains('wgprivate2221')));
    });
  });

  group('Medium C-M3 deep scrub residuals', () {
    test('stems, header suffix, unknown text shapes', () {
      final entry = <String, dynamic>{
        'id': 'd2221',
        'name': 'damaged2221',
        'protocol': 'vless',
        'address': 'd2221.example',
        'credential': 'credval2221',
        'login': 'loginval2221',
        'bearer': 'bearerval2221',
        'signature': 'sigval2221',
        'seed': 'seedval2221',
        'otp': 'otpval2221',
        'requestHeaders': {'X-Api-Key': 'reqhead2221'},
        'extra': {
          'note1': 'password[0]=idx2221',
          'note2': 'password.value=dot2221',
          'note3': 'token hunter2221',
          'note4': '"password" quoted2221',
          'plain': 'keepme2221',
        },
        'publicKey': 'pub2221',
        'path': '/ws?token=path2221',
      };
      final scrubbed = scrubDamagedProfileJson(entry);
      final text = jsonEncode(scrubbed);
      for (final secret in [
        'credval2221',
        'loginval2221',
        'bearerval2221',
        'sigval2221',
        'seedval2221',
        'otpval2221',
        'reqhead2221',
        'idx2221',
        'dot2221',
        'hunter2221',
        'quoted2221',
      ]) {
        expect(text, isNot(contains(secret)), reason: secret);
      }
      // Schema/prose preserved.
      expect(text, contains('keepme2221'));
      expect(text, contains('pub2221'));
      expect(text, contains('path2221'));
      expect(scrubbed['name'], 'damaged2221');
      // Extract + diagnostic mirror.
      final blob = jsonEncode(extractDamagedProfileSecrets(entry));
      final known = diagnosticDamagedSecrets(entry);
      for (final secret in [
        'credval2221',
        'reqhead2221',
        'idx2221',
        'dot2221',
        'hunter2221',
      ]) {
        expect(blob, contains(secret), reason: 'extract $secret');
        expect(known, contains(secret), reason: 'diagnostic $secret');
      }
    });
  });

  group('Low A1-A5', () {
    test('A1 IPv6 authority centralised', () {
      final p = _p(Protocol.vless)..address = '[2001:db8::1]';
      sanitizeImportedProfile(p);
      expect(p.address, '2001:db8::1');
      final bracketed = _p(Protocol.vless)..address = '[2001:db8::1]';
      expect(profileToLink(bracketed), contains('@[2001:db8::1]:8443'));
      expect(profileToLink(bracketed), isNot(contains('[[')));
      final mieru = _p(Protocol.mieru)
        ..address = '[2001:db8::2]'
        ..username = 'u2221';
      final mc = buildMieruConfig(mieru);
      final server =
          (((mc['profiles'] as List).first as Map)['servers'] as List).first
              as Map;
      expect(server['ipAddress'], '2001:db8::2');
      final oc = _p(Protocol.openconnect)..address = '2001:db8::3';
      final sing = buildSingBoxConfig(oc);
      final endpoint = (sing['endpoints'] as List).first as Map;
      expect(endpoint['server'], '[2001:db8::3]:8443');
      final tuic = _p(Protocol.tuic)..address = '[2001:db8::4]';
      final sing2 = buildSingBoxConfig(tuic);
      final outbound = (sing2['outbounds'] as List).first as Map;
      expect(outbound['server'], '2001:db8::4');
    });

    test('A2 WG .conf repeated list keys accumulate', () {
      var n = 0;
      final r = parseWgConf(
        '[Interface]\n'
        'PrivateKey = priv2221\n'
        'Address = 10.0.0.2/32\n'
        'Address = fd00::2/128\n'
        'DNS = 1.1.1.1\n'
        'DNS = 8.8.8.8\n'
        '[Peer]\n'
        'PublicKey = peer2221\n'
        'Endpoint = wg2221.example:51820\n'
        'AllowedIPs = 0.0.0.0/0\n'
        'AllowedIPs = ::/0\n',
        baseName: 'wg2221',
        idFor: () => 'wg${n++}',
      );
      expect(r.ok, isTrue, reason: r.error);
      final p = r.profiles.single;
      expect(p.localAddress, contains('10.0.0.2/32'));
      expect(p.localAddress, contains('fd00::2/128'));
      expect(p.wgDns, contains('1.1.1.1'));
      expect(p.wgDns, contains('8.8.8.8'));
      expect(p.wgAllowedIPs, contains('0.0.0.0/0'));
      expect(p.wgAllowedIPs, contains('::/0'));
    });

    test('A3 Clash credentials verbatim (quoted spaces)', () {
      var n = 0;
      final result = parseClashYaml(
        'proxies:\n'
        '  - name: ss1\n'
        '    type: ss\n'
        '    server: ss2221.example\n'
        '    port: 8388\n'
        '    cipher: aes-256-gcm\n'
        '    password: " pass2221 "\n'
        '  - name: tuic1\n'
        '    type: tuic\n'
        '    server: t2221.example\n'
        '    port: 443\n'
        '    uuid: uuid2221\n'
        '    password: " tuic2221 "\n'
        '  - name: ssh1\n'
        '    type: ssh\n'
        '    server: ssh2221.example\n'
        '    port: 22\n'
        '    username: " user2221 "\n'
        '    password: " sshpass2221 "\n',
        () => 'id${n++}',
      );
      expect(result.profiles, hasLength(3));
      expect(result.profiles[0].uuidOrPassword, ' pass2221 ');
      expect(result.profiles[1].method, ' tuic2221 ');
      expect(result.profiles[2].sshUser, ' user2221 ');
      expect(result.profiles[2].sshPassword, ' sshpass2221 ');
      // Editor sshUser verbatim.
      expect(
        _src('ui/ember/profile_editor.dart'),
        contains("..sshUser = _raw('sshUser')"),
      );
    });

    test('A4 WG Xray-JSON endpoint without port', () {
      for (final endpoint in ['[2001:db8::1]', '2001:db8::1']) {
        final profiles = parseSubscription(
          jsonEncode({
            'outbounds': [
              {
                'protocol': 'wireguard',
                'settings': {
                  'secretKey': 'sk2221',
                  'address': ['10.0.0.2/32'],
                  'peers': [
                    {'publicKey': 'pk2221', 'endpoint': endpoint},
                  ],
                },
              },
            ],
          }),
        );
        expect(profiles, hasLength(1), reason: endpoint);
        expect(profiles.single.address, '2001:db8::1', reason: endpoint);
        expect(profiles.single.port, 51820, reason: endpoint);
      }
      final withPort = parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'wireguard',
              'settings': {
                'secretKey': 'sk2221',
                'peers': [
                  {'publicKey': 'pk2221', 'endpoint': '[2001:db8::1]:51821'},
                ],
              },
            },
          ],
        }),
      );
      expect(withPort.single.port, 51821);
    });

    test('A5 Mieru empty domainName falls back to ipAddress', () {
      final profiles = parseSubscription(
        jsonEncode({
          'profiles': [
            {
              'profileName': 'm2221',
              'user': {'name': 'u2221', 'password': 'p2221'},
              'servers': [
                {
                  'domainName': '',
                  'ipAddress': '188.114.99.1',
                  'portBindings': [
                    {'port': 443, 'protocol': 'TCP'},
                  ],
                },
              ],
            },
          ],
        }),
      );
      expect(profiles, hasLength(1));
      expect(profiles.single.address, '188.114.99.1');
    });
  });

  group('Low B1 editor network clamp', () {
    test('protocol switch clamps network leaving Mieru', () {
      final editor = _src('ui/ember/profile_editor.dart');
      final at = editor.indexOf('void _onProtocolChanged');
      final body = editor.substring(at, at + 1600);
      expect(body, contains("if (v == Protocol.mieru)"));
      expect(body, contains("_p.network = 'tcp'"));
      expect(body, contains("'quic'"));
    });
  });

  group('Low C1 scrub residual shapes', () {
    test('assignment + keyword-then + relay shapes; prose intact', () {
      for (final line in [
        'Bearer: hunter2221',
        'basic: hunter2221',
        'credential=hunter2221',
        'token,hunter2221',
        'token;hunter2221',
        'token. hunter2221',
        'token (hunter2221)',
        'token–hunter2221',
        'relay -myrelay2221',
        'relay—myrelay2221',
        'relay `myrelay2221`',
        'relay 2: myrelay2221',
        'relay #2 - myrelay2221',
        'relay# 2 myrelay2221',
        'dns myresolver2221',
        'dns: myresolver2221',
      ]) {
        final out = scrubDiagnosticText(line);
        expect(out, isNot(contains('hunter2221')), reason: line);
        expect(out, isNot(contains('myrelay2221')), reason: line);
        expect(out, isNot(contains('myresolver2221')), reason: line);
      }
      for (final prose in [
        'password reset',
        'basic settings',
        'basic authentication',
        'bearer token expired',
        'relay (failed)',
        'relay - failed',
        'dns settings',
        'dns failed',
        'token expired',
        'key-value pair',
      ]) {
        final out = scrubDiagnosticText(prose);
        expect(
          out,
          contains(prose.split(' ').last),
          reason: prose,
        );
      }
    });

    test('Kotlin mirror carries the shapes', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      for (final needle in [
        'credential|cred|login|bearer|basic|signature|seed|otp',
        'domain|dns|dial',
        r'\\s*#\\s*\\d+',
        r'\\d+\\s*[:=]\\s*',
      ]) {
        expect(kt, contains(needle), reason: needle);
      }
    });
  });

  group('Low C2/C6 damaged ids + vault keys', () {
    test('exotic ids get collision-proof vault keys', () {
      expect(profileSecretsVaultKey('p1'), 'profile_secrets_p1');
      final a = profileSecretsVaultKey('a/b');
      final b = profileSecretsVaultKey('a:b');
      expect(a, isNot(b));
      expect(a, startsWith('profile_secrets_a_b_'));
      // Orphan sweep: both live, legacy name live, dead swept.
      final orphans = vaultOrphanKeys(
        [a, b, 'profile_secrets_a_b', 'profile_secrets_dead2221'],
        liveProfileIds: {'a/b', 'a:b'},
        liveSubscriptionIds: const {},
      );
      expect(orphans, ['profile_secrets_dead2221']);
    });

    test('merge duplicates keeps both conflicting values', () {
      final merged = mergeDamagedVaultBlobs(
        {'uuidOrPassword': 'first2221'},
        {'uuidOrPassword': 'second2221'},
      );
      final text = jsonEncode(merged);
      expect(text, contains('first2221'));
      expect(text, contains('second2221'));
      // Apply-back reads a scalar, never crashes.
      final applied = applyProfileSecrets(
        {'protocol': 'vless', 'uuidOrPassword': ''},
        merged,
      );
      expect(applied['uuidOrPassword'], 'first2221');
    });

    test('damagedDeep applies back (profile + subscription)', () {
      final applied = applyProfileSecrets(
        {'protocol': 'tuic', 'method': '', 'uuidOrPassword': ''},
        {
          'damagedDeep': {'method': 'deeppass2221', 'uuidOrPassword': 'u1'},
        },
      );
      expect(applied['method'], 'deeppass2221');
      expect(applied['uuidOrPassword'], 'u1');
      final sub = applySubscriptionSecrets(
        {'url': '', 'customHeaders': <String, String>{}},
        {
          'damagedDeep': {
            'url': 'https://sub2221.example/tok',
            'customHeaders': {'Authorization': 'Bearer x2221'},
          },
        },
      );
      expect(sub['url'], contains('sub2221'));
      expect(jsonEncode(sub), contains('x2221'));
    });

    test('controller: integral double, synthetic id, merge', () {
      final c = _src('xray/xray_controller.dart');
      expect(c, contains('id.roundToDouble()'));
      expect(c, contains('_syntheticDamagedId'));
      expect(c, contains('mergeDamagedVaultBlobs'));
      expect(c, contains('_loadVaultBlobMerged'));
    });
  });

  group('Low C3/C4/C5/C7 controller source locks', () {
    test('supersede purge before every removal path', () {
      final c = _src('xray/xray_controller.dart');
      expect(
        '_purgeSupersededDamaged();'.allMatches(c).length,
        greaterThanOrEqualTo(11),
      );
      for (final needle in [
        '2221 Low C3: refresh removal',
        '2221 Low C3: UR removal',
        '2221 Low C3: UR refresh removal',
        '2221 Low C3: UR proxy removal',
      ]) {
        expect(c, contains(needle), reason: needle);
      }
    });

    test('retention: cap-trim, purge, restore-damaged, legacy restore', () {
      final c = _src('xray/xray_controller.dart');
      expect(c, contains('2221 (Low C4): cap-trim retains'));
      expect(c, contains('2221 (Low C4): the key components retain'));
      expect(c, contains('2221 (Low C4): the dropped data'));
      expect(c, contains('replacedSettingsJson'));
      expect(c, contains('replacedUrLabels'));
    });

    test('diagnostic: sub dns/header keys/bestPingName', () {
      final c = _src('xray/xray_controller.dart');
      expect(c, contains('s.bestPingName'));
      expect(c, contains('...s.customHeaders.keys'));
      expect(c, contains('tombstoneKeyComponents(k)'));
    });

    test('Bridge: Xray poll stops during, resumes after', () {
      final c = _src('xray/xray_controller.dart');
      expect(c, contains('2221 (rescan 2220 Low C7)'));
      final start = c.indexOf('void _startPolling()');
      expect(
        c.substring(start, start + 300),
        contains('if (bridgeSessionActive) return;'),
      );
      final bridge = c.indexOf('void _startBridgePolling()');
      expect(c.substring(bridge, bridge + 500), contains('_poll?.cancel()'));
      final clear = c.indexOf('void clearBridgeSession()');
      expect(c.substring(clear, clear + 600), contains('_startPolling()'));
    });
  });

  group('controller flow: damaged shapes + tombstone suppression', () {
    test(
      'integral-double + absent-id damaged vault; purged WG key absent; '
      'refresh suppression by hashed key',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('ember2221-');
        final vault = <String, String>{};
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('app/android'), (
              call,
            ) async {
              switch (call.method) {
                case 'dataDir':
                  return '${tempDir.path}/core';
                case 'secretStore':
                  final args = call.arguments as Map;
                  vault[args['key'] as String] = args['value'] as String;
                  return true;
                case 'secretLoad':
                  final args = call.arguments as Map;
                  return vault[args['key'] as String];
                case 'secretDelete':
                  final args = call.arguments as Map;
                  vault.remove(args['key'] as String);
                  return null;
                case 'secretList':
                  return vault.keys.toList();
                default:
                  return null;
              }
            });
        try {
          final stateDir = Directory('${tempDir.path}/xray');
          await stateDir.create(recursive: true);
          final stateFile = File('${stateDir.path}/state.json');
          final wg = _p(Protocol.wireguard)
            ..id = 'wg2221'
            ..secretKey = 'wgprivate2221'
            ..peerPublicKey = 'wgpeer2221'
            ..preSharedKey = 'wgpsk2221'
            ..localAddress = '10.0.0.2/32'
            ..subscriptionId = 'sub2221';
          await stateFile.writeAsString(
            jsonEncode({
              'schemaVersion': 1,
              'profiles': [
                {
                  'id': 2221.0,
                  'name': 'damaged2221',
                  'protocol': 'tuic',
                  'address': 'd2221.example',
                  'port': 443,
                  'uuidOrPassword': 'known2221',
                  'method': 'tuicpass2221',
                },
                {
                  // Absent id: synthetic stamp + vault.
                  'name': 'noid2221',
                  'protocol': 'vless',
                  'address': 'noid2221.example',
                  'port': 443,
                  'uuidOrPassword': 'noidsecret2221',
                  'port2': 'x',
                },
                wg.toJson(),
              ],
              'subscriptions': [
                {
                  'id': 'sub2221',
                  'name': 'sub2221',
                  'url': '',
                  'deletedProfileKeys': [profileTombstoneKey(wg)],
                  'purgedProfileKeys': [profileTombstoneKey(wg)],
                  'deletedProfileData': {
                    profileTombstoneKey(wg): wg.toJson(),
                  },
                },
              ],
              'settings': <String, dynamic>{},
            }),
          );
          final c = XrayController();
          await c.load();
          await c.addProfile(_p(Protocol.vless)..id = 'live2221');
          await Future<void>.delayed(const Duration(milliseconds: 150));
          final docText = await stateFile.readAsString();
          for (final secret in [
            'known2221',
            'tuicpass2221',
            'noidsecret2221',
            'wgprivate2221',
            'wgpsk2221',
          ]) {
            expect(docText, isNot(contains(secret)), reason: secret);
          }
          // Integral-double id vaults under '2221'.
          expect(vault['profile_secrets_2221'] ?? '', contains('known2221'));
          expect(
            vault['profile_secrets_2221'] ?? '',
            contains('tuicpass2221'),
          );
          // Absent-id secret vaulted under a synthetic key.
          expect(
            vault.values.join('\n'),
            contains('noidsecret2221'),
          );
          expect(
            vault.keys.any((k) => k.contains('damaged-')),
            isTrue,
            reason: '${vault.keys}',
          );
          // Diagnostic knows TUIC method + tombstone components.
          expect(c.diagnosticKnownSecrets, contains('tuicpass2221'));
          // Backup carries no purged WG private key.
          final backup = await c.exportBackup();
          expect(backup, isNotNull);
          expect(backup, isNot(contains('wgprivate2221')));
          expect(backup, isNot(contains('tuicpass2221')));
          // Suppression: the hashed tombstone matches the
          // refreshed profile's key exactly.
          final sub = c.subscriptions.single;
          expect(sub.purgedProfileKeys, contains(profileTombstoneKey(wg)));
          c.dispose();
        } finally {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(
                const MethodChannel('app/android'),
                null,
              );
          for (var i = 0; i < 10; i++) {
            try {
              await tempDir.delete(recursive: true);
              break;
            } on FileSystemException {
              await Future<void>.delayed(const Duration(milliseconds: 100));
            }
          }
        }
      },
    );
  });

  test('pubspec is 2.2.0+2221', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: 2.2.0+2221'),
    );
    expect(_src('app_info.dart'), contains("defaultValue: '2221'"));
  });
}
