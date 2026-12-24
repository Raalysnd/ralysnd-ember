/// Build 2225 regression lock: independent rescan 2224 —
/// A 7 Low, B 5 Low, C 3 Medium + 9 Low, D 0.
/// Every finding probed at its surface; B lane
/// source/widget-locked, Kotlin needle-locked.
import 'dart:convert';
import 'dart:io';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/ui/ember/ember_theme.dart';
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
  group('Medium C1 multi-word stem tails', () {
    test('whole rest of line redacts, tails know every word', () {
      const words = 'alpha2225 bravo2225 charlie2225 delta2225';
      for (final stem in [
        'secretAnswerText',
        'secretAnswerValue',
        'securityAnswerValue',
        'credentialsValue',
        'credentialsText',
        'credentialValue',
        'backupWordsText',
        'walletWordsValue',
        'seedValue',
        'seedText',
        'mnemonicValue',
        'mnemonicText',
        'backupPhraseValue',
        'secretPhraseValue',
        'secretWordsValue',
        'backupWords2',
        'backupWords.2',
        'secretPhrase2',
        'secretAnswer2',
        'credentials2',
        'passWordsText',
        'passWordsValue',
        'passWords2',
        'passWords.2',
      ]) {
        final shape = '$stem: $words';
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('bravo2225')),
          reason: shape,
        );
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('delta2225')),
          reason: shape,
        );
        final diag = diagnosticDamagedSecrets({'id': 'e', 'note': shape});
        expect(diag, contains('bravo2225'), reason: 'tails $shape');
        expect(diag, contains('delta2225'), reason: 'tails $shape');
      }
      final kt = _kt();
      expect(kt, contains('challenge[\\\\s_-]?answer'));
      expect(kt, contains('memorable[\\\\s_-]?words?'));
      expect(kt, contains('[A-Za-z0-9_-]{0,64}?passWords'));
    });
  });

  group('Medium C2 new stems', () {
    const stems = [
      'authenticator',
      'authenticatorCode',
      'smsCode',
      'emailCode',
      'confirmationCode',
      'confirmCode',
      'activationCode',
      'inviteCode',
      'jwt',
      'csrf',
      'xsrf',
      'keystore',
      'challengeAnswer',
      'recoveryAnswer',
      'backupAnswer',
      'memorableWord',
      'passkeys',
      'passkey',
      'oneTime',
    ];
    test('deep + extract + diagnostic + text, prose survives', () {
      for (final stem in stems) {
        final entry = <String, dynamic>{
          'id': 'e2225',
          'protocol': 'vless',
          'extra': {stem: 'value2225secret'},
        };
        expect(
          jsonEncode(scrubDamagedProfileJson(entry)),
          isNot(contains('value2225secret')),
          reason: stem,
        );
        expect(
          jsonEncode(extractDamagedProfileSecrets(entry)),
          contains('value2225secret'),
          reason: 'extract $stem',
        );
        expect(
          diagnosticDamagedSecrets(entry),
          contains('value2225secret'),
          reason: 'diag $stem',
        );
        for (final shape in [
          '$stem: value2225secret',
          '$stem=value2225secret',
          '{"$stem":"value2225secret"}',
          '$stem value2225secret',
        ]) {
          expect(
            scrubDiagnosticText(shape),
            isNot(contains('value2225secret')),
            reason: shape,
          );
        }
      }
      for (final prose in [
        'jwt expired',
        'csrf check failed',
        'one time password required',
        'passkeys enabled',
        'keystore error',
        'authenticator app required',
        'invite code field',
      ]) {
        expect(scrubDiagnosticText(prose), prose, reason: prose);
      }
      final kt = _kt();
      for (final needle in [
        'authenticator(?:[\\\\s_-]?code)?',
        'sms[\\\\s_-]?code',
        'confirmation[\\\\s_-]?code',
        'jwt|csrf|xsrf|keystore',
        'memorable[\\\\s_-]?word',
        'passkeys?',
        'one[\\\\s_-]?time',
      ]) {
        expect(kt, contains(needle), reason: needle);
      }
    });
  });

  group('Medium C3 scrub bounded', () {
    test('128KB + 50k token fast, redaction correct', () {
      final big =
          '${'log line normal words here 12345\n' * 2500}'
          'token ${'a' * 50000}\n'
          'password hunter2225secret\n';
      scrubDiagnosticText('warm up token abc');
      final sw = Stopwatch()..start();
      final out = scrubDiagnosticText(big);
      sw.stop();
      expect(out, isNot(contains('hunter2225secret')));
      expect(out, isNot(contains('a' * 100)));
      // Generous CI bound; local target <1s.
      expect(sw.elapsedMilliseconds, lessThan(3000));
      for (final evil in ['a.' * 30000, 'a:' * 30000, 'a@' * 30000]) {
        final sw2 = Stopwatch()..start();
        scrubDiagnosticText(evil);
        sw2.stop();
        expect(sw2.elapsedMilliseconds, lessThan(3000));
      }
      // Known long secret still redacts whole.
      final secret = 's' * 300;
      expect(
        scrubDiagnosticText('x $secret y', knownSecrets: [secret]),
        isNot(contains(secret)),
      );
      final kt = _kt();
      expect(kt, contains('\\\\S{193,}'));
      expect(kt, contains('rxCache'));
      expect(kt, contains('[A-Za-z0-9]{0,64}?'));
    });
  });

  group('Low C', () {
    test('L1/L2 authorization/cookie tails, proxyAuthorization', () {
      for (final shape in [
        'proxyAuthorization: hunter2225',
        'headers[Proxy-Authorization]=hunter2225',
        'headers[Authorization] hunter2225',
        'authorization.2: hunter2225',
        'proxyAuthorizationValue: hunter2225',
        'cookie hunter2225',
        'set-cookie hunter2225',
        'headers[proxy-authorization]=hunter2225',
        'headers.proxyAuthorization=hunter2225',
        'authorizationValue: hunter2225',
        'cookie2: hunter2225',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('hunter2225')),
          reason: shape,
        );
      }
      final kt = _kt();
      expect(kt, contains('proxy[-_]?authorization'));
      expect(kt, contains('secretTail'));
      expect(kt, contains('secretSuffixAssign'));
    });

    test('L3 header containers vault/box/table/row/column/X', () {
      for (final shape in [
        'vault[Authorization]=hunter2225',
        'box[Authorization]=hunter2225',
        'table[Authorization]=hunter2225',
        'row[Authorization]=hunter2225',
        'column[Authorization]=hunter2225',
        'headersVault[Authorization]=hunter2225',
        'headersBox[Authorization]=hunter2225',
        'headerTable[Authorization]=hunter2225',
        'headersRow[Authorization]=hunter2225',
        'headersColumn[Authorization]=hunter2225',
        'headersX[Authorization]=hunter2225',
        'headerX[Authorization]=hunter2225',
        'headersListX[Authorization]=hunter2225',
        'vaultList[Authorization]=hunter2225',
        'boxMap[Authorization]=hunter2225',
        'headersVault hunter2225',
        'box[Authorization] hunter2225',
        'headersBox: hunter2225',
        'vault: hunter2225',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('hunter2225')),
          reason: shape,
        );
      }
      final kt = _kt();
      expect(kt, contains('headerContainer'));
      expect(kt, contains('vault|box|table|row|column'));
    });

    test('L4 digit/dot/plural tails, plural prose stays', () {
      for (final shape in [
        'passwords: hunter2225',
        'tokens: hunter2225',
        'secrets: hunter2225',
        'cookies: hunter2225',
        'apiKeys: hunter2225',
        'privateKeys: hunter2225',
        'passphrases: hunter2225',
        'usernames: hunter2225',
        'uuids: hunter2225',
        'auths: hunter2225',
        'logins: hunter2225',
        'bearers: hunter2225',
        'otps: hunter2225',
        'mnemonics: hunter2225',
        'passwords2: hunter2225',
        'tokens2: hunter2225',
        'passwords.2: hunter2225',
        'tokens.value: hunter2225',
        'secrets.text: hunter2225',
        'passwordsValue: hunter2225',
        'tokensValue: hunter2225',
        'cookiesValue: hunter2225',
        'apiKeysValue: hunter2225',
        'sessionsValue: hunter2225',
        'pinsValue: hunter2225',
        'keysValue: hunter2225',
        'seedsValue: hunter2225',
        'token..2: hunter2225',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('hunter2225')),
          reason: shape,
        );
      }
      // Keyword-then plural prose survives (2219 rule).
      expect(scrubDiagnosticText('passwords hunter2225'), contains('hunter'));
    });

    test('L5 separators', () {
      for (final sep in [
        '<',
        '>',
        '*',
        '`',
        '‐',
        '‑',
        '‒',
        '―',
        '→',
        '⇒',
        '•',
        '¶',
        '§',
      ]) {
        for (final shape in [
          'token $sep hunter2225',
          'token${sep}hunter2225',
        ]) {
          expect(
            scrubDiagnosticText(shape),
            isNot(contains('hunter2225')),
            reason: shape,
          );
        }
      }
      expect(scrubDiagnosticText('token • required'), contains('required'));
      expect(_kt(), contains('•¶§'));
    });

    test('L6 private-key forms, JWK d, privateExponent', () {
      for (final shape in [
        'private-key: hunter2225',
        'private_key hunter2225',
        'privateExponent: hunter2225',
        'jwk: hunter2225',
        '{"kty":"EC","d":"hunter2225"}',
        '{"d":"hunter2225","kty":"EC"}',
      ]) {
        expect(
          scrubDiagnosticText(shape),
          isNot(contains('hunter2225')),
          reason: shape,
        );
      }
      expect(scrubDiagnosticText('d value'), contains('value'));
      final entry = <String, dynamic>{
        'id': 'e',
        'extra': {'kty': 'EC', 'd': 'hunter2225'},
      };
      expect(
        jsonEncode(scrubDamagedProfileJson(entry)),
        isNot(contains('hunter2225')),
      );
      expect(
        jsonEncode(extractDamagedProfileSecrets(entry)),
        contains('hunter2225'),
      );
      expect(diagnosticDamagedSecrets(entry), contains('hunter2225'));
      expect(_kt(), contains('kty'));
    });

    test('L7 tombstone top-level nonMap extract/diag preserve', () {
      for (final tomb in [
        'token hunter2225',
        ['hunter2225'],
        2225,
      ]) {
        final entry = <String, dynamic>{'id': 'e', 'deletedProfileData': tomb};
        if (tomb is! int) {
          expect(
            jsonEncode(extractDamagedProfileSecrets(entry)),
            contains('hunter'),
            reason: '$tomb',
          );
        } else {
          expect(
            jsonEncode(extractDamagedProfileSecrets(entry)),
            contains('2225'),
          );
        }
        if (tomb is! int) {
          expect(
            diagnosticDamagedSecrets(entry).join(' '),
            contains('hunter2225'),
            reason: 'diag $tomb',
          );
        }
      }
    });

    test('L8 destination keywords, prose survives', () {
      for (final kw in [
        'resolver',
        'nameserver',
        'hostname',
        'fqdn',
        'node',
        'exitNode',
        'bootstrap',
        'remoteDns',
        'localDns',
        'dnsServer',
      ]) {
        expect(
          scrubDiagnosticText('$kw myhost2225'),
          isNot(contains('myhost2225')),
          reason: kw,
        );
        expect(
          diagnosticDamagedSecrets({'id': 'e', 'note': '$kw myhost2225'}),
          contains('myhost2225'),
          reason: 'tails $kw',
        );
      }
      for (final prose in [
        'hostname resolution failed',
        'node connected',
        'bootstrap failed',
      ]) {
        expect(scrubDiagnosticText(prose), prose, reason: prose);
      }
      expect(_kt(), contains('resolver|nameserver|hostname|fqdn'));
    });

    test('L9 device id stems deep/text, prose survives', () {
      for (final stem in [
        'deviceId',
        'androidId',
        'imei',
        'serial',
        'macAddress',
        'ssid',
        'bssid',
      ]) {
        expect(
          scrubDiagnosticText('$stem: hunter2225'),
          isNot(contains('hunter2225')),
          reason: stem,
        );
        final entry = <String, dynamic>{
          'id': 'e',
          'extra': {stem: 'hunter2225'},
        };
        expect(
          jsonEncode(scrubDamagedProfileJson(entry)),
          isNot(contains('hunter2225')),
          reason: 'deep $stem',
        );
        expect(
          jsonEncode(extractDamagedProfileSecrets(entry)),
          contains('hunter2225'),
          reason: 'extract $stem',
        );
      }
      for (final prose in [
        'serial number is required',
        'device id field',
        'ssid settings page',
      ]) {
        expect(scrubDiagnosticText(prose), prose, reason: prose);
      }
      expect(_kt(), contains('device[\\\\s_-]?id'));
    });
  });

  group('Low A', () {
    test('A1 whitespace/duplicate alias sni/fp', () {
      final p = parseLink(
        'vless://uuid2225@host2225.example:443?security=tls&sni=%20&peer=real2225.example&fp=%20&fingerprint=firefox#x',
      );
      expect(p!.sni, 'real2225.example');
      expect(p.fingerprint, 'firefox');
      final dup = parseLink(
        'vless://uuid2225@host2225.example:443?security=tls&sni=real2225.example&sni=#x',
      );
      expect(dup!.sni, 'real2225.example');
      final padded = parseLink(
        'vless://uuid2225@host2225.example:443?security=tls&sni=%20real2225.example%20#x',
      );
      expect(padded!.sni, 'real2225.example');
    });

    test('A2 Hy2 pin alias empty, fingerprint trim', () {
      const pin =
          'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
      final p = parseLink(
        'hy2://pass2225@host2225.example:443?pinSHA256=&pinnedPeerCertSha256=$pin&fp=%20firefox%20#x',
      );
      expect(p!.tlsCertPin, pin);
      expect(p.fingerprint, 'firefox');
    });

    test('A3 JSON/Clash/Mieru ports + SS slash host', () {
      List<Profile> jsonOut(Map<String, dynamic> outbound) => parseSubscription(
        jsonEncode({
          'outbounds': [outbound],
        }),
      );
      // Absent defaults.
      expect(
        jsonOut({
          'protocol': 'vless',
          'settings': {'address': 'h2225.example', 'id': 'u'},
        }).single.port,
        443,
      );
      expect(
        jsonOut({
          'protocol': 'shadowsocks',
          'settings': {'address': 'h2225.example', 'password': 'p'},
        }).single.port,
        8388,
      );
      expect(
        jsonOut({
          'protocol': 'socks',
          'settings': {'address': 'h2225.example'},
        }).single.port,
        1080,
      );
      // Present-invalid refuses.
      for (final bad in ['abc', 0, 99999, -1, 443.5]) {
        expect(
          jsonOut({
            'protocol': 'vless',
            'settings': {'address': 'h2225.example', 'port': bad, 'id': 'u'},
          }),
          isEmpty,
          reason: '$bad',
        );
      }
      // Slash address refuses.
      expect(
        jsonOut({
          'protocol': 'vless',
          'settings': {'address': 'h2225.example/extra', 'id': 'u'},
        }),
        isEmpty,
      );
      // Clash absent defaults, present-invalid skips.
      var n = 0;
      final clash = parseClashYaml(
        'proxies:\n'
        '  - {name: a, type: ss, server: a2225.example, cipher: aes-256-gcm, password: p}\n'
        '  - {name: b, type: socks5, server: b2225.example}\n'
        '  - {name: c, type: vless, server: c2225.example, port: abc, uuid: u}\n'
        '  - {name: d, type: ssh, server: d2225.example, username: u}\n',
        () => 'id${n++}',
      );
      expect(clash.profiles.map((p) => p.port), containsAll([8388, 1080, 22]));
      expect(clash.profiles, hasLength(3));
      // Mieru JSON absent binding port defaults; invalid refuses.
      List<Profile> mieru(Map<String, dynamic> binding) => parseSubscription(
        jsonEncode({
          'profiles': [
            {
              'profileName': 'm2225',
              'user': {'name': 'u2225', 'password': 'p2225'},
              'servers': [
                {
                  'domainName': 'host2225.example',
                  'portBindings': [binding],
                },
              ],
            },
          ],
        }),
      );
      expect(mieru({'protocol': 'TCP'}).single.port, 443);
      expect(mieru({'port': 'abc', 'protocol': 'TCP'}), isEmpty);
      expect(mieru({'portRange': '1000-99999', 'protocol': 'TCP'}), isEmpty);
      expect(mieru({'portRange': '2000-1000', 'protocol': 'TCP'}), isEmpty);
      expect(mieru({'portRange': '1000-abc', 'protocol': 'TCP'}), isEmpty);
      expect(
        mieru({'portRange': '1000-2000', 'protocol': 'TCP'}).single.port,
        1000,
      );
      // SS slash host is a path.
      final ss = parseLink(
        'ss://aes-256-gcm:pass2225@host2225.example/extra#x',
      );
      expect(ss!.address, 'host2225.example');
      expect(ss.port, 8388);
      final ss2 = parseLink('ss://aes-256-gcm:pass2225@[2001:db8::1]/path#x');
      expect(ss2!.address, '2001:db8::1');
      expect(ss2.port, 8388);
    });

    test('A4 REALITY invalid pbk validate journal/TLS', () {
      final p = Profile(
        id: 'p2225',
        name: 'n',
        protocol: Protocol.vless,
        address: 'host2225.example',
        port: 443,
        uuidOrPassword: 'uuid2225',
        security: 'reality',
        sni: 'sni2225.example',
        publicKey: 'not-a-real-key',
      );
      expect(p.hasRealityInvalidPublicKey, isTrue);
      final out = buildOutbound(p, XraySettings())!;
      final stream = out['streamSettings'] as Map;
      expect(stream['security'], 'tls');
      expect(stream.containsKey('realitySettings'), isFalse);
      // Stored key preserved for the editor.
      expect(p.publicKey, 'not-a-real-key');
      p.publicKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
      expect(p.hasRealityInvalidPublicKey, isFalse);
      final out2 = buildOutbound(p, XraySettings())!;
      expect((out2['streamSettings'] as Map)['security'], 'reality');
      expect(
        _src('xray/xray_controller.dart'),
        contains('hasRealityInvalidPublicKey'),
      );
    });

    test('A5 Mieru transport alias empty, range, Clash creds', () {
      expect(
        parseLink(
          'mieru://u2225:p2225@host2225.example:443?transport=&protocol=sctp#x',
        ),
        isNull,
      );
      expect(
        parseLink(
          'mieru://u2225:p2225@host2225.example:443?transport=&protocol=udp#x',
        )!.network,
        'udp',
      );
      var n = 0;
      final clash = parseClashYaml(
        'proxies:\n'
        '  - {name: a, type: mieru, server: a2225.example, port: 443, username: " ", password: p2225}\n'
        '  - {name: b, type: mieru, server: b2225.example, port: 443, username: u2225, password: "  "}\n'
        '  - {name: c, type: mieru, server: c2225.example, username: u2225, password: p2225, transport: "", protocol: sctp}\n'
        '  - {name: d, type: mieru, server: d2225.example, username: u2225, password: p2225, port-range: "1000-99999"}\n'
        '  - {name: e, type: mieru, server: e2225.example, username: u2225, password: p2225, port-range: "1000-2000"}\n',
        () => 'id${n++}',
      );
      expect(clash.profiles, hasLength(1));
      expect(clash.profiles.single.name, 'e');
      expect(clash.profiles.single.port, 1000);
    });

    test('A6 WG host link/Clash validate trailing dot zone', () {
      expect(wgEndpointHostPlausible('host2225.example.'), isFalse);
      expect(wgEndpointHostPlausible('fe80::1%'), isFalse);
      expect(wgEndpointHostPlausible('fe80::1%a%b'), isFalse);
      expect(wgEndpointHostPlausible('fe80::1%eth0'), isTrue);
      expect(
        parseLink('wireguard://sk2225@host2225.example.:51820?publickey=pk#x'),
        isNull,
      );
      expect(
        parseLink('wireguard://sk2225@host2225.example:51820?publickey=pk#x'),
        isNotNull,
      );
      var n = 0;
      final clash = parseClashYaml(
        'proxies:\n'
        '  - {name: a, type: wireguard, server: a2225.example., port: 51820, private-key: sk, public-key: pk}\n'
        '  - {name: b, type: wireguard, server: b2225.example, private-key: sk, public-key: pk}\n',
        () => 'id${n++}',
      );
      expect(clash.profiles, hasLength(1));
      expect(clash.profiles.single.port, 51820);
    });

    test('A7 https servername gate, TUIC, vless publicKey/shortId', () {
      final https = parseLink(
        'https://user2225:pass2225@host2225.example:443?servername=sni2225.example#x',
      );
      expect(https, isNotNull);
      expect(https!.sni, 'sni2225.example');
      final tuic = parseLink(
        'tuic://uuid2225:pass2225@host2225.example:443?servername=sni2225.example#x',
      );
      expect(tuic!.sni, 'sni2225.example');
      final tuicPeer = parseLink(
        'tuic://uuid2225:pass2225@host2225.example:443?peer=sni2225.example#x',
      );
      expect(tuicPeer!.sni, 'sni2225.example');
      final vless = parseLink(
        'vless://uuid2225@host2225.example:443?security=reality&publicKey=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA&shortId=abcd#x',
      );
      expect(vless!.publicKey, 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA');
      expect(vless.shortId, 'abcd');
      // Invalid shortId emits empty, never dead.
      vless.shortId = 'xyz-not-hex';
      final out = buildOutbound(vless, XraySettings())!;
      final reality = (out['streamSettings'] as Map)['realitySettings'] as Map;
      expect(reality['shortId'], '');
    });
  });

  group('Low B', () {
    test('B1 v2go preset chip enabled wiring', () {
      expect(_src('ui/ember/ember_accounts.dart'), contains('enabled: !busy'));
    });

    testWidgets('B2 ModeSwitch geometry + EmberToggle dim', (tester) async {
      // ModeSwitch is private; geometry locked by source
      // + the toggle widget behaviour below.
      final overview = _src('ui/overview_page.dart');
      expect(overview, contains('BoxConstraints(minHeight: 48)'));
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmberToggle(value: true, onChanged: null, label: 't2225'),
          ),
        ),
      );
      final opacity = tester.widget<Opacity>(
        find.descendant(
          of: find.byType(EmberToggle),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacity.opacity, 0.45);
      final semantics = tester.getSemantics(find.byType(EmberToggle));
      expect(semantics.hasFlag(ui.SemanticsFlag.isEnabled), isFalse);
    });

    test('B3 disabled cluster source locks', () {
      expect(
        _src('ui/ember/ember_theme.dart'),
        contains('opacity: onChanged == null && dimWhenDisabled ? 0.45 : 1'),
      );
      expect(
        _src('ui/ember/warp_country_page.dart'),
        contains('opacity: onTap == null ? 0.45 : 1'),
      );
      final cf = _src('ui/ember/cloudflare_page.dart');
      expect(cf, contains('opacity: onTap == null ? 0.45 : 1'));
      expect(cf, contains('opacity: (fetching || _busy) ? 0.45 : 1'));
      expect(
        _src('ui/ember/mozilla_bootstrap.dart'),
        contains('opacity: _b.busy ? 0.45 : 1'),
      );
      expect(
        _src('ui/ember/ember_servers.dart'),
        contains(
          'xray.subscriptions.isNotEmpty\n                                ? 1\n                                : 0.45',
        ),
      );
      // Mozilla outer wrappers gone (central dim).
      expect(
        _src('ui/ember/ember_settings.dart'),
        isNot(contains('opacity: _routing == null ? 0.5 : 1')),
      );
    });

    test('B4 empty subscription Ping disable', () {
      final accounts = _src('ui/ember/ember_accounts.dart');
      expect(accounts, contains('count == 0 && !widget.pinging'));
    });

    test('B5 WG/Qeli ping busy guard, testDelay reentry', () {
      // PIN UPDATED by build 2239: the WireGuard ping is
      // the plain coloured number (no chip) — busy test
      // still disables via a null onTap + Semantics
      // enabled: !testing, where testing is
      // xray.isTesting(p.id).
      expect(
        _src('ui/ember/wireguard_pages.dart'),
        contains('final testing = xray.isTesting(p.id);'),
      );
      expect(
        _src('ui/ember/wireguard_pages.dart'),
        contains('enabled: !testing'),
      );
      expect(
        _src('ui/ember/wireguard_pages.dart'),
        contains('onTap: testing ? null : () => xray.testDelay(p)'),
      );
      expect(
        _src('ui/ember/qeli_pages.dart'),
        contains('enabled: !qeli.isPinging(p.id)'),
      );
      expect(_src('qeli/qeli_controller.dart'), contains('_pinging'));
      expect(_src('xray/xray_controller.dart'), contains('_testDelayInFlight'));
    });
  });
}
