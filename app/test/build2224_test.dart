/// Build 2224 regression lock: independent rescan 2223 —
/// Medium C (credential stems + multi-word values),
/// Low A1-A6, B1-B5, C1-C5, D1. Every finding probed
/// at its surface; B lane source-locked, Kotlin
/// needle-locked like the earlier builds.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/clash_import.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/wg_conf.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();
String _kt() =>
    File('android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt')
        .readAsStringSync();

void main() {
  group('Medium C stems', () {
    const stems = [
      'backupWords',
      'backupWord',
      'walletWords',
      'secretPhrase',
      'secretWords',
      'mfa',
      'twoFactor',
      '2fa',
      '2faCode',
      'verification',
      'securityQuestion',
      'hintAnswer',
      'questionAnswer',
      'secretQuestion',
    ];
    test('deep scrub + extract + diagnostic know every stem', () {
      for (final stem in stems) {
        final entry = <String, dynamic>{
          'id': 'e2224',
          'protocol': 'vless',
          'extra': {stem: 'value2224secret'},
        };
        expect(
          jsonEncode(scrubDamagedProfileJson(entry)),
          isNot(contains('value2224secret')),
          reason: stem,
        );
        expect(
          jsonEncode(extractDamagedProfileSecrets(entry)),
          contains('value2224secret'),
          reason: 'extract $stem',
        );
        expect(
          diagnosticDamagedSecrets(entry),
          contains('value2224secret'),
          reason: 'diag $stem',
        );
      }
    });

    test('text scrub knows every stem, prose survives', () {
      for (final stem in stems) {
        for (final shape in [
          '$stem: value2224secret',
          '$stem=value2224secret',
          '{"$stem":"value2224secret"}',
        ]) {
          expect(
            scrubDiagnosticText(shape),
            isNot(contains('value2224secret')),
            reason: shape,
          );
        }
      }
      expect(
        scrubDiagnosticText('verification required'),
        contains('required'),
      );
      expect(scrubDiagnosticText('mfa enabled'), contains('enabled'));
      expect(
        scrubDiagnosticText('security question field is empty'),
        contains('field'),
      );
      final kt = _kt();
      for (final needle in [
        'backup[\\\\s_-]?words?',
        'wallet[\\\\s_-]?(?:words|seed)',
        'secret[\\\\s_-]?(?:phrase|words|question)',
        'security[\\\\s_-]?question',
        'hint[\\\\s_-]?answer',
        'question[\\\\s_-]?answer',
        '2fa(?:[\\\\s_-]?code)?',
      ]) {
        expect(kt, contains(needle), reason: needle);
      }
    });
  });

  group('Medium C multi-word values', () {
    test('whole rest of line redacts, tails know every word', () {
      const words = 'alpha2224 bravo2224 charlie2224 delta2224';
      for (final shape in [
        'secretAnswer: $words',
        'securityAnswer: $words',
        'passWords: $words',
        'credentials: $words',
        'mnemonicPhraseValue: $words',
        'seedPhraseValue: $words',
        'seed: $words',
        'walletSeed: $words',
        'recoverySeed: $words',
        'mnemonicWordsList: $words',
        'seedWordsArray: $words',
        'recoveryPhraseText: $words',
        'backupWords: $words',
        'walletWords $words',
        'secretPhrase is $words',
      ]) {
        final out = scrubDiagnosticText(shape);
        for (final w in words.split(' ')) {
          expect(out, isNot(contains(w)), reason: shape);
        }
        // Diagnostic tails know every word.
        final diag = diagnosticDamagedSecrets({'id': 'e', 'note': shape});
        for (final w in words.split(' ')) {
          expect(diag, contains(w), reason: 'tails $shape $w');
        }
      }
      // Next line + prose survive.
      final two = scrubDiagnosticText('seed: $words\nstatus ok2224');
      expect(two, contains('status'));
      expect(
        scrubDiagnosticText('seed phrase field is empty'),
        contains('field'),
      );
      expect(scrubDiagnosticText('credentials required'), contains('required'));
      expect(_kt(), contains('wallet[\\\\s_-]?(?:words|seed)'));
    });
  });

  group('Low A', () {
    test('A1 empty sni/fp blocks peer/fingerprint; WG iface empty', () {
      final p = parseLink(
        'vless://uuid2224@host2224.example:443?security=tls&sni=&peer=sni2224.example&fp=&fingerprint=firefox#x',
      );
      expect(p!.sni, 'sni2224.example');
      expect(p.fingerprint, 'firefox');
      final wg = parseLink(
        'wireguard://sk2224@host2224.example:51820?publickey=&publicKey=pk2224#x',
      );
      expect(wg!.peerPublicKey, 'pk2224');
      // WG .conf: empty [Interface] DialMode/Jc, real [Peer].
      final conf = parseWgConf(
        '[Interface]\nPrivateKey = sk2224\nAddress = 10.0.0.2/32\n'
        'DialMode =\nJc =\n'
        '[Peer]\nPublicKey = pk2224\nEndpoint = host2224.example:51820\n'
        'AllowedIPs = 0.0.0.0/0\nDialMode = Decoy222.x2224.example\nJc = 5\n',
        baseName: 'wg2224',
        idFor: () => 'wg2224',
      );
      expect(conf.profiles.single.dialMode, 'Decoy222.x2224.example');
      expect(conf.profiles.single.awgJc, '5');
    });

    test('A2 absent-port defaults + socks5h', () {
      expect(parseLink('https://host2224.example#x')!.port, 443);
      expect(parseLink('https://host2224.example#x')!.security, 'tls');
      expect(parseLink('http://host2224.example#x')!.port, 80);
      expect(parseLink('https://[2001:db8::1]#x')!.port, 443);
      expect(
        parseLink('ss://aes-256-gcm:pass2224@host2224.example#x')!.port,
        8388,
      );
      expect(
        parseLink('ss://aes-256-gcm:pass2224@[2001:db8::1]#x')!.port,
        8388,
      );
      expect(
        parseLink('mieru://user2224:pass2224@host2224.example#x')!.port,
        443,
      );
      final socks = parseLink('socks5h://host2224.example:1080#x');
      expect(socks!.protocol, Protocol.socks);
      expect(socks.port, 1080);
      // Present-but-invalid still skips.
      expect(parseLink('https://host2224.example:abc#x'), isNull);
      expect(
        parseLink('ss://aes-256-gcm:pass2224@host2224.example:99999#x'),
        isNull,
      );
    });

    test('A3 REALITY empty publicKey: no dead emit, journal source', () {
      final p = Profile(
        id: 'p2224',
        name: 'n',
        protocol: Protocol.vless,
        address: 'host2224.example',
        port: 443,
        uuidOrPassword: 'uuid2224',
        security: 'reality',
        sni: 'sni2224.example',
      );
      expect(p.hasRealityMissingPublicKey, isTrue);
      final out = buildOutbound(p, XraySettings())!;
      final stream = out['streamSettings'] as Map;
      expect(stream['security'], 'tls');
      expect(stream.containsKey('realitySettings'), isFalse);
      // Build 2225 (Low A4): a valid 32-byte key
      // emits REALITY; 'pk2224' is invalid now.
      p.publicKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
      expect(p.hasRealityMissingPublicKey, isFalse);
      final out2 = buildOutbound(p, XraySettings())!;
      expect((out2['streamSettings'] as Map)['security'], 'reality');
      expect(
        _src('xray/xray_controller.dart'),
        contains('hasRealityMissingPublicKey'),
      );
    });

    test('A4 Mieru portRange/SCTP/empty/whitespace/transport', () {
      List<Profile> mieru(Map<String, dynamic> binding) => parseSubscription(
        jsonEncode({
          'profiles': [
            {
              'profileName': 'm2224',
              'user': {'name': 'u2224', 'password': 'p2224'},
              'servers': [
                {
                  'domainName': 'host2224.example',
                  'portBindings': [binding],
                },
              ],
            },
          ],
        }),
      );
      expect(
        mieru({'portRange': '1000-2000', 'protocol': 'TCP'}).single.port,
        1000,
      );
      expect(mieru({'port': 443, 'protocol': 'SCTP'}), isEmpty);
      expect(mieru({'port': 443, 'protocol': ''}), isEmpty);
      expect(mieru({'port': 443, 'protocol': ' UDP '}).single.network, 'udp');
      // Link route.
      expect(parseLink('mieru://%20:%20@host2224.example:443#x'), isNull);
      expect(
        parseLink('mieru://u2224:p2224@host2224.example:443?transport=sctp#x'),
        isNull,
      );
      expect(
        parseLink(
          'mieru://u2224:p2224@host2224.example:443?transport=%20UDP%20#x',
        )!.network,
        'udp',
      );
      // Clash SCTP refuses.
      var n = 0;
      final clash = parseClashYaml(
        'proxies:\n'
        '  - name: m2224\n'
        '    type: mieru\n'
        '    server: host2224.example\n'
        '    port: 443\n'
        '    username: u2224\n'
        '    password: p2224\n'
        '    transport: SCTP\n',
        () => 'id${n++}',
      );
      expect(clash.profiles, isEmpty);
    });

    test('A5 WG host..example / 999 IP reject, v4-mapped accept', () {
      List<Profile> wg(String endpoint) => parseSubscription(
        jsonEncode({
          'outbounds': [
            {
              'protocol': 'wireguard',
              'settings': {
                'secretKey': 'sk2224',
                'peers': [
                  {'publicKey': 'pk2224', 'endpoint': endpoint},
                ],
              },
            },
          ],
        }),
      );
      for (final bad in [
        'host..example:51820',
        '999.1.1.1:51820',
        '1.2.3:51820',
        '::ffff:999.1.1.1',
        '-host.example:51820',
      ]) {
        expect(wg(bad), isEmpty, reason: bad);
      }
      expect(wg('::ffff:1.2.3.4').single.address, '::ffff:1.2.3.4');
      expect(wg('[::ffff:1.2.3.4]:51820').single.port, 51820);
      expect(wgEndpointHostPlausible('host..example'), isFalse);
      expect(wgEndpointHostPlausible('999.1.1.1'), isFalse);
      expect(wgEndpointHostPlausible('::ffff:1.2.3.4'), isTrue);
      expect(wgEndpointHostPlausible('host2224.example'), isTrue);
    });

    test('A6 Hy2 fingerprint long alias', () {
      final p = parseLink(
        'hy2://pass2224@host2224.example:443?fingerprint=firefox&sni=&peer=sni2224.example#x',
      );
      expect(p!.fingerprint, 'firefox');
      expect(p.sni, 'sni2224.example');
      final empty = parseLink(
        'hy2://pass2224@host2224.example:443?fp=&fingerprint=chrome#x',
      );
      expect(empty!.fingerprint, 'chrome');
    });
  });

  group('Low B', () {
    test('B1 disabled visual Save pill / WARP check', () {
      final editor = _src('ui/ember/profile_editor.dart');
      expect(editor, contains('opacity: _connecting && !_saving ? 0.45 : 1'));
      final warp = _src('ui/ember/warp_settings_page.dart');
      expect(warp, contains('Ember.orange.withValues(alpha: 0.45)'));
    });

    test('B2 EmberChip disabled wiring + component ignores onTap', () {
      final theme = _src('ui/ember/ember_theme.dart');
      expect(theme, contains('if (onTap == null || !enabled)'));
      expect(_src('ui/ember/pairing.dart'), contains('enabled: _page > 0'));
      // PIN UPDATED by build 2239: the WireGuard card's
      // Connect/Disconnect is the approved sample's
      // full-width button, not an EmberChip — disabled
      // while connecting via a null onTap (Semantics
      // enabled derives from it, label reads Working).
      expect(
        _src('ui/ember/wireguard_pages.dart'),
        contains('onTap: xray.connecting ? null : onConnect'),
      );
      expect(
        _src('ui/ember/aether_pages.dart'),
        contains('enabled: onPick != null'),
      );
      expect(
        _src('ui/ember/automation_pages.dart'),
        contains('s.fallbackChain.length <= 1'),
      );
      expect(
        _src('ui/ember/automation_pages.dart'),
        contains('!(s.fallbackChain.contains(m)'),
      );
    });

    test('B3 MapActionPill/Ghost disabled dim', () {
      final map = _src('ui/ember/map_widgets.dart');
      expect(
        'opacity: !busy && onTap == null ? 0.45 : 1'.allMatches(map).length,
        2,
      );
    });

    test('B4 WARP Renew/Reset in-handler busy guard', () {
      final warp = _src('ui/ember/warp_settings_page.dart');
      expect(
        'if (_busy) return;'.allMatches(warp).length,
        greaterThanOrEqualTo(3),
      );
    });

    test('B5 Mozilla ModeSwitch 48dp', () {
      final overview = _src('ui/overview_page.dart');
      // Build 2225 (Low B2): 48 inside the InkWell
      // itself, superseding 2224's 40+padding.
      expect(overview, contains('BoxConstraints(minHeight: 48)'));
    });
  });

  group('Low C', () {
    test('C1 stem digit/dot/slash/suffix tails', () {
      for (final shape in [
        'password.2: value2224secret',
        'password/2: value2224secret',
        'token/value: value2224secret',
        'secretText: value2224secret',
        'tokenString=value2224secret',
        'passwordData value2224secret',
        'password2value: value2224secret',
        'token.2 value2224secret',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('value2224secret')),
          reason: shape,
        );
      }
      for (final key in ['secretText', 'tokenString', 'passwordData']) {
        final entry = <String, dynamic>{
          'id': 'e2224',
          'extra': {key: 'value2224secret'},
        };
        expect(
          jsonEncode(scrubDamagedProfileJson(entry)),
          isNot(contains('value2224secret')),
          reason: key,
        );
      }
    });

    test('C2 separators backslash/brackets/quotes/dots/minus/::/=>/:=', () {
      for (final shape in [
        r'token\value2224secret',
        'token(value2224secret)',
        'token[value2224secret]',
        'token"value2224secret"',
        "token'value2224secret'",
        'token：value2224secret',
        'token·value2224secret',
        'token・value2224secret',
        'token−value2224secret',
        'token - value2224secret',
        'token::value2224secret',
        'token=>value2224secret',
        'token:=value2224secret',
        'password:: value2224secret',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('value2224secret')),
          reason: shape,
        );
      }
      expect(scrubDiagnosticText('token! expired'), contains('expired'));
      expect(_kt(), contains('(?:::|=>|:=)'));
    });

    test('C3 header containers full family + double/dotted/prefixed', () {
      for (final key in [
        'headersSet',
        'headerBag',
        'headersObject',
        'headerRecord',
        'headersInfo',
        'headerBlob',
        'headersRaw',
        'headerText',
        'headersString',
        'headerContent',
        'headersPayload',
        'headerFields',
        'headersParams',
        'headerProps',
        'headersEntry',
        'headerItems',
        'headersPairs',
        'headerGroup',
        'headersBlock',
        'headerContainer',
        'headersWrapper',
        'headerStore',
        'headersCache',
        'headersListMap',
        'header2List',
        'customHeadersSet',
      ]) {
        final entry = <String, dynamic>{
          'id': 'e2224',
          'extra': {
            key: {'Authorization': 'value2224secret'},
          },
        };
        expect(
          jsonEncode(scrubDamagedProfileJson(entry)),
          isNot(contains('value2224secret')),
          reason: key,
        );
        expect(
          diagnosticDamagedSecrets(entry),
          contains('value2224secret'),
          reason: 'diag $key',
        );
      }
      for (final shape in [
        'headersSet[Authorization]=value2224secret',
        'headersListMap[X-Api-Key]=value2224secret',
        'headers.list[Authorization]=value2224secret',
        'headers.list.Authorization=value2224secret',
        'myHeaders2[Authorization]=value2224secret',
        'header2[Authorization]=value2224secret',
        'customHeaderCache[X-Api-Key]=value2224secret',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('value2224secret')),
          reason: shape,
        );
      }
      expect(_kt(), contains('Set|Bag|Object|Record|Info|Blob'));
    });

    test('C4 tombstone fromJson non-Map twins merge preserve', () {
      const legacy = 'vless|cred2224|a2224.example|443';
      final hashed = migrateTombstoneKey(legacy);
      final sub = Subscription.fromJson({
        'id': 's2224',
        'deletedProfileData': {legacy: 'one2224note', hashed: 'two2224note'},
      });
      final merged = sub.deletedProfileData[hashed]!;
      expect(jsonEncode(merged), contains('one2224note'));
      expect(jsonEncode(merged), contains('two2224note'));
      // Map + non-Map still merge.
      final sub2 = Subscription.fromJson({
        'id': 's2224',
        'deletedProfileData': {
          legacy: 'note2224',
          hashed: {'name': 'gone2224'},
        },
      });
      expect(sub2.deletedProfileData[hashed]!['name'], 'gone2224');
      expect(
        sub2.deletedProfileData[hashed]!['__nonMapTombstone__'],
        'note2224',
      );
    });

    test('C5 privatekey double-space/tab/4-dash/PuTTY', () {
      const body = 'MII2224secretmaterial';
      for (final shape in [
        '-----BEGIN  PRIVATE KEY-----\n$body\n-----END  PRIVATE KEY-----',
        '-----BEGIN\tPRIVATE\tKEY-----\n$body\n-----END\tPRIVATE\tKEY-----',
        '---- BEGIN SSH2 ENCRYPTED PRIVATE KEY ----\n$body\n'
            '---- END SSH2 ENCRYPTED PRIVATE KEY ----',
        'PuTTY-User-Key-File-2: ssh-rsa\nEncryption: none\n'
            'Comment: x\nPublic-Lines: 1\nAAAApub\nPrivate-Lines: 1\n'
            '$body\nPrivate-MAC: abc2224',
      ]) {
        expect(
          scrubDiagnosticText('x $shape y'),
          isNot(contains(body)),
          reason: shape.split('\n').first,
        );
      }
      expect(
        scrubDiagnosticText(
          '-----BEGIN PUBLIC KEY-----\n$body\n-----END PUBLIC KEY-----',
        ),
        contains('PUBLIC KEY'),
      );
      expect(_kt(), contains('PuTTY-User-Key-File'));
    });
  });

  group('Low D', () {
    test('D1 concord gate consults provenance manifest', () {
      final gate = File('../scripts/check-concord-dex.py');
      // In the repo tree the script sits at ../../scripts.
      final text = gate.existsSync()
          ? gate.readAsStringSync()
          : File('../../scripts/check-concord-dex.py').readAsStringSync();
      expect(text, contains('native-provenance.json'));
      expect(text, contains('manifest_hashes'));
    });
  });
}
