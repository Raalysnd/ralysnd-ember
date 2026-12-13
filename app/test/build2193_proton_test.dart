/// Build 2193: Proton engine unit tests — crypto vectors,
/// logicals parsing/free filter, ping bands, profile
/// construction, error mapping. Live Proton login is UNTESTED
/// here (no account; device test by the owner).
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/proton/proton_client.dart';
import 'package:firefox_vpn/proton/proton_controller.dart';
import 'package:firefox_vpn/proton/proton_crypto.dart';
import 'package:firefox_vpn/ui/ember/ember_shell.dart'
    show claimAdoptMode, xraySectionActive;
import 'package:firefox_vpn/ui/ember/proton_pages.dart'
    show protonCaptchaHostAllowed;
import 'package:firefox_vpn/xray/fallback_groups.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  group('crypto vectors', () {
    test('expandHash is SHA-512(data||counter 0..3), 256 bytes', () {
      final out = protonExpandHash(utf8.encode('ember-proton'));
      expect(out.length, 256);
      expect(
        _hex(out),
        '647390cf71e91edb385e9e5e718fc8a244a7fbe25d4afe8c6d8c90d0b7e25d92'
        'b43fd7e1afb8402459fd80c63b38a95c7b24dd75b85e2222677848f1fc23b607'
        '1b487d8491d773c0ce412a2883779a92d8fa236da5462ccddf64b5b5f6879c5b'
        '9bd78fbe540052ed522dd62ff281bda56b12daaad3403624da6859c8653b25fc'
        'c90c5cfbcefa3df001f8c1464aa2a8c6ad3ddf981f3729282efdbad3563e5754'
        '9b71ead5e6e1f6aa7eb2e70b196bfb54e3e8ac78575eb411097c2f22c99c875a'
        'd1dfec8173ed6a7f3a7c3f3826fc64f3131ed97f03ae1f70ee0c03719e273978'
        'b7803e4cce962711ac28eda801bbb366bf9c61ba7f132334b623c5102805dc64',
      );
    });

    test('bcrypt matches the system-crypt vector', () {
      // crypt('hello', '$2b$10$abcdefghijklmnopqrstuu')
      final salt = bcryptBase64Decode('abcdefghijklmnopqrstuu', 16);
      expect(
        bcryptHash('hello', salt),
        r'$2y$10$abcdefghijklmnopqrstuubpco9BuLQZBZtn/gwh0hqaJSVqpe2FC',
      );
    });

    test('bcrypt base64 round-trips the salt form', () {
      final salt = List<int>.generate(16, (i) => i * 17 % 256);
      final encoded = bcryptBase64Encode(salt, 22);
      expect(encoded.length, 22);
      expect(bcryptBase64Decode(encoded, 16), salt);
    });

    test('Ed25519 public key matches RFC 8032 test 1', () {
      final seed = [
        0x9d, 0x61, 0xb1, 0x9d, 0xef, 0xfd, 0x5a, 0x60, //
        0xba, 0x84, 0x4a, 0xf4, 0x92, 0xec, 0x2c, 0xc4,
        0x44, 0x49, 0xc5, 0x69, 0x7b, 0x32, 0x69, 0x19,
        0x70, 0x3b, 0xac, 0x03, 0x1c, 0xae, 0x7f, 0x60,
      ];
      expect(
        _hex(ed25519PublicKey(seed)),
        'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a',
      );
      final pem = ed25519PublicKeyPem(ed25519PublicKey(seed));
      expect(pem, contains('-----BEGIN PUBLIC KEY-----'));
      expect(pem, contains('MCowBQYDK2VwAyEA'));
    });

    test('modulus body extraction from cleartext-signed message', () {
      const signed =
          '-----BEGIN PGP SIGNED MESSAGE-----\n'
          'Hash: SHA256\n'
          '\n'
          'QUJDZA==\n'
          '-----BEGIN PGP SIGNATURE-----\n'
          '\n'
          'xxxx\n'
          '-----END PGP SIGNATURE-----';
      expect(extractSignedModulus(signed), 'QUJDZA==');
    });
  });

  group('SRP proof self-consistency (server-side verify)', () {
    // A generated 2048-bit safe prime, 3 mod 8 (openssl
    // prime -generate -safe). Proton's modulus is per-user;
    // any safe prime exercises the same algebra.
    const primeHex =
        'DCED7F879060CA38D4A412EB30727B492FE722A32EB589AFF290B6C07D5269AF'
        '1AD0FD4984C5EC3AFF74E997870A51CEA9902B15D49D21375A725EE032F65EEE'
        'E46139455FC40476B8993D2D2882F5DED929E80ED014EDE0CABAD840A63EC5E3'
        '057B6DC819EE687D5F3DD57EF1A5BC065443BF37D34D148D2A213D565DF05789'
        '93845B340839F88B4A27B5D97A8EC33D32B1DE588B65F63832678266079E7B03'
        'A64C4DC899386CF0CC3AAC3A44AAB44EC6DF74A91CC5FB824F3A6927E05A6DC3'
        '3C0456C976CA3AB2827D3F6B415EAB12DA23900ED10591C10345D85603D68353'
        'BB69AE91EB81C4DFE5CD4F5086F42D2001E092CEB89F47268C1939505EBFF1FB';

    BigInt leToInt(List<int> b) {
      var v = BigInt.zero;
      for (var i = b.length - 1; i >= 0; i--) {
        v = (v << 8) | BigInt.from(b[i]);
      }
      return v;
    }

    Uint8List intToLe(BigInt v, int len) {
      final out = Uint8List(len);
      var x = v;
      for (var i = 0; i < len && x > BigInt.zero; i++) {
        out[i] = (x & BigInt.from(0xff)).toInt();
        x >>= 8;
      }
      return out;
    }

    test('client proof verifies against the verifier', () {
      final n = BigInt.parse(primeHex, radix: 16);
      final modulus = intToLe(n, 256);
      final salt = List<int>.generate(10, (i) => 40 + i);
      const password = 'correct horse battery staple';
      final x = leToInt(protonHashPassword(password, salt, modulus));
      final g = BigInt.two;
      final v = g.modPow(x, n);
      final k =
          leToInt(protonExpandHash([...intToLe(g, 256), ...intToLe(n, 256)])) %
          n;
      final b = BigInt.from(123456789) * BigInt.from(987654321);
      final serverEphemeralInt = (k * v + g.modPow(b, n)) % n;
      final serverEphemeral = intToLe(serverEphemeralInt, 256);

      final proofs = protonSrpProofs(
        password: password,
        salt: salt,
        modulus: modulus,
        serverEphemeral: serverEphemeral,
        clientSecret: List<int>.generate(64, (i) => 200 - i),
      );
      final aPub = leToInt(proofs.clientEphemeral);
      final u = leToInt(
        protonExpandHash([...proofs.clientEphemeral, ...serverEphemeral]),
      );
      final sServer = (aPub * v.modPow(u, n) % n).modPow(b, n);
      final expectedProof = protonExpandHash([
        ...proofs.clientEphemeral,
        ...serverEphemeral,
        ...intToLe(sServer, 256),
      ]);
      expect(proofs.clientProof, expectedProof);
      final expectedServerProof = protonExpandHash([
        ...proofs.clientEphemeral,
        ...proofs.clientProof,
        ...intToLe(sServer, 256),
      ]);
      expect(proofs.expectedServerProof, expectedServerProof);
    });

    test('wrong password produces a different proof', () {
      final n = BigInt.parse(primeHex, radix: 16);
      final modulus = intToLe(n, 256);
      final salt = List<int>.generate(10, (i) => 40 + i);
      final serverEphemeral = intToLe(BigInt.from(4242424242), 256);
      final a = protonSrpProofs(
        password: 'right',
        salt: salt,
        modulus: modulus,
        serverEphemeral: serverEphemeral,
        clientSecret: List<int>.generate(64, (i) => 200 - i),
      );
      final b = protonSrpProofs(
        password: 'wrong',
        salt: salt,
        modulus: modulus,
        serverEphemeral: serverEphemeral,
        clientSecret: List<int>.generate(64, (i) => 200 - i),
      );
      expect(a.clientProof, isNot(b.clientProof));
    });
  });

  group('logicals parsing + free filter', () {
    final body = {
      'Code': 1000,
      'LogicalServers': [
        {
          'ID': 'free1',
          'Name': 'NL-FREE#1',
          'Tier': 0,
          'EntryCountry': 'NL',
          'ExitCountry': 'NL',
          'City': 'Amsterdam',
          'Load': 42,
          'Servers': [
            {
              'ID': 'phys1',
              'Domain': 'nl-free-01.protonvpn.net',
              'ExitIP': '185.159.157.1',
              'Status': 1,
              'X25519PublicKey': 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
            },
            {
              'ID': 'phys-down',
              'Domain': 'nl-free-02.protonvpn.net',
              'ExitIP': '185.159.157.2',
              'Status': 0,
              'X25519PublicKey': 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
            },
          ],
        },
        {
          'ID': 'plus1',
          'Name': 'DE#1',
          'Tier': 2,
          'EntryCountry': 'DE',
          'ExitCountry': 'DE',
          'City': 'Frankfurt',
          'Servers': [
            {
              'ID': 'phys2',
              'Domain': 'de-01.protonvpn.net',
              'ExitIP': '1.2.3.4',
              'Status': 1,
              'X25519PublicKey': 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
            },
          ],
        },
        {
          'ID': 'free-nokey',
          'Name': 'JP-FREE#1',
          'Tier': 0,
          'EntryCountry': 'JP',
          'ExitCountry': 'JP',
          'City': 'Tokyo',
          'Servers': [
            {'ID': 'phys3', 'Domain': 'jp.protonvpn.net', 'Status': 1},
          ],
        },
      ],
    };

    test('free account sees Tier 0 only, online+keyed only', () {
      final logicals = parseProtonLogicals(body, maxTier: 0);
      expect(logicals.map((l) => l.id), ['free1']);
      expect(logicals.single.onlineServers.map((s) => s.id), ['phys1']);
    });

    test('paid tier sees up to MaxTier', () {
      final logicals = parseProtonLogicals(body, maxTier: 2);
      expect(logicals.map((l) => l.id), containsAll(['free1', 'plus1']));
    });

    test('garbage body parses empty, never throws', () {
      expect(parseProtonLogicals(null, maxTier: 0), isEmpty);
      expect(parseProtonLogicals({'LogicalServers': 'x'}, maxTier: 0), isEmpty);
    });
  });

  group('ping bands', () {
    test('owner thresholds', () {
      expect(protonPingBand(0), ProtonPingBand.green);
      expect(protonPingBand(120), ProtonPingBand.green);
      expect(protonPingBand(121), ProtonPingBand.yellow);
      expect(protonPingBand(399), ProtonPingBand.yellow);
      expect(protonPingBand(400), ProtonPingBand.red);
      expect(protonPingBand(-1), ProtonPingBand.failed);
      expect(protonPingBand(null), ProtonPingBand.failed);
    });
  });

  group('profile construction', () {
    test('managed proton profile is tagged plain WG', () {
      const logical = ProtonLogical(
        id: 'free1',
        name: 'NL-FREE#1',
        tier: 0,
        entryCountry: 'NL',
        exitCountry: 'NL',
        city: 'Amsterdam',
        servers: [],
      );
      const physical = ProtonPhysical(
        id: 'phys1',
        domain: 'nl-free-01.protonvpn.net',
        exitIp: '185.159.157.1',
        status: 1,
        x25519PublicKey: 'cGVlci1rZXk=',
      );
      const cert = ProtonCertificate(
        ipv4: '10.2.0.2',
        ipv6: '2a07:b944::2:2',
        dns: ['10.2.0.1'],
        expirationTime: 0,
        refreshTime: 0,
      );
      final p = buildProtonProfile(
        logical: logical,
        physical: physical,
        endpointIp: '185.159.157.1',
        wgPrivateKeyBase64: 'cHJpdmF0ZQ==',
        cert: cert,
      );
      expect(p.id, 'proton-phys1');
      expect(p.subscriptionId, 'proton');
      expect(isProtonProfile(p), isTrue);
      expect(p.protocol, Protocol.wireguard);
      expect(p.port, 51820);
      expect(p.localAddress, '10.2.0.2/32,2a07:b944::2:2/128');
      expect(p.wgAllowedIPs, '0.0.0.0/0,::/0');
      expect(p.wgDns, '10.2.0.1');
      expect(p.keepAlive, 25);
      // Plain WG: no Amnezia parameters.
      expect(p.awgJc, isEmpty);
      expect(p.hasSupportedAmneziaParams, isFalse);
    });
  });

  group('error mapping', () {
    test('9001 captcha carries WebUrl and token', () {
      final e = protonMapError(
        httpStatus: 422,
        body: {
          'Code': 9001,
          'Details': {
            'WebUrl': 'https://verify.proton.me/?token=x',
            'HumanVerificationToken': 'tok',
          },
        },
      );
      expect(e.kind, ProtonErrorKind.captcha);
      expect(e.captchaWebUrl, contains('verify.proton.me'));
      expect(e.captchaToken, 'tok');
    });

    test('12087 captcha expired', () {
      final e = protonMapError(httpStatus: 422, body: {'Code': 12087});
      expect(e.kind, ProtonErrorKind.captchaExpired);
    });

    test('429 honours Retry-After', () {
      final e = protonMapError(
        httpStatus: 429,
        body: {'Code': 429},
        retryAfterHeader: '90',
      );
      expect(e.kind, ProtonErrorKind.rateLimited);
      expect(e.retryAfter, const Duration(seconds: 90));
      expect(e.message, contains('90'));
    });

    test('401 unauthorized, 5003 version, 422 credentials', () {
      expect(
        protonMapError(httpStatus: 401, body: {'Code': 401}).kind,
        ProtonErrorKind.unauthorized,
      );
      expect(
        protonMapError(httpStatus: 400, body: {'Code': 5003}).kind,
        ProtonErrorKind.versionTooOld,
      );
      expect(
        protonMapError(httpStatus: 422, body: {'Code': 8002}).kind,
        ProtonErrorKind.wrongCredentials,
      );
    });
  });

  group('client transport seam', () {
    test('login sends SRP proof, never the password', () async {
      final seen = <({String method, String path, String? body})>[];
      final client = ProtonClient(
        transport: (method, url, headers, body) async {
          seen.add((method: method, path: url.path, body: body));
          expect(headers['x-pm-country'], isNull);
          if (url.path.endsWith('auth/v4/info')) {
            return (
              status: 200,
              headers: <String, String>{},
              body: jsonEncode({
                'Code': 1000,
                'Version': 4,
                'Modulus': 'QUJD',
                'ServerEphemeral': base64Encode(List.filled(256, 7)),
                'Salt': base64Encode(List.filled(10, 3)),
                'SRPSession': 'sess',
              }),
            );
          }
          return (
            status: 200,
            headers: <String, String>{},
            body: jsonEncode({
              'Code': 1000,
              'AccessToken': 'at',
              'RefreshToken': 'rt',
              'UID': 'uid1',
              'Scopes': ['vpn'],
            }),
          );
        },
      );
      // Modulus 'ABC' is not a safe prime: login must refuse
      // before any proof is sent, and the password must not
      // appear in any request body.
      final pending = ProtonPendingLogin(
        username: 'user',
        anonAccessToken: 'anon',
        anonUid: 'anon-uid',
        challengePayload: ProtonClient.challengePayload(),
      );
      await expectLater(
        client.login(pending, 'my-secret-password'),
        throwsA(anything),
      );
      for (final r in seen) {
        expect(r.body ?? '', isNot(contains('my-secret-password')));
      }
    });
  });

  group('adversarial fixes (2193 review)', () {
    Profile prof(String id, String sub, {Protocol protocol = Protocol.vless}) =>
        Profile(
          id: id,
          name: id,
          protocol: protocol,
          address: '1.2.3.4',
          port: 443,
          subscriptionId: sub,
          secretKey: 'a2V5',
          localAddress: '10.2.0.2/32',
        );

    test('fallback walk never leaves/enters Proton', () {
      final proton = prof(
        'proton-phys1',
        'proton',
        protocol: Protocol.wireguard,
      );
      final other = prof('user1', 'sub1');
      final wgCopy = prof('copy1', '', protocol: Protocol.wireguard);
      final all = [proton, other, wgCopy];
      // A failed Proton connect walks nowhere (adaptive
      // failover must not connect an unrelated config).
      expect(fallbackOrder(all: all, current: proton), isEmpty);
      expect(priorityFallbackOrder(all: all, current: proton), isEmpty);
      expect(fallbackGroupMembersOf(all, proton), [proton]);
      expect(wgPeerGroupOf(all, proton), [proton]);
      expect(nextWgPeer(all, proton), isNull);
      // Other profiles never walk INTO the managed profile.
      expect(
        fallbackOrder(all: all, current: other).map((p) => p.id),
        isNot(contains('proton-phys1')),
      );
      expect(
        wgPeerGroupOf(all, wgCopy).map((p) => p.id),
        isNot(contains('proton-phys1')),
      );
    });

    test('claim re-arbitration adopts Proton over WG/V2Ray screen', () {
      expect(claimAdoptMode(family: {5, 9}, mode: 5, running: 9), 9);
      expect(claimAdoptMode(family: {1, 5, 6, 7, 9}, mode: 1, running: 9), 9);
      expect(claimAdoptMode(family: {5, 9}, mode: 9, running: 5), 5);
      // Same-family non-Proton stays (no screen churn).
      expect(claimAdoptMode(family: {1, 5}, mode: 1, running: 5), isNull);
      expect(claimAdoptMode(family: {5, 9}, mode: 9, running: 9), isNull);
      expect(claimAdoptMode(family: {5, 9}, mode: 0, running: 9), 9);
      expect(claimAdoptMode(family: {5, 9}, mode: 5, running: null), isNull);
    });

    test('proton session lights neither V2Ray nor WG section', () {
      // sessionIsWireGuard is false for a Proton profile
      // (shell discriminator); both sections stay dark.
      expect(
        xraySectionActive(
          running: true,
          connecting: false,
          sessionIsWireGuard: false,
          wireGuardSection: true,
        ),
        isFalse,
      );
    });

    test('captcha host allowlist is Proton-https only', () {
      expect(protonCaptchaHostAllowed('https://verify.proton.me/?t=1'), isTrue);
      expect(protonCaptchaHostAllowed('https://account.proton.me/x'), isTrue);
      expect(protonCaptchaHostAllowed('https://evil.com/'), isFalse);
      expect(protonCaptchaHostAllowed('https://proton.me.evil.com/'), isFalse);
      expect(protonCaptchaHostAllowed('http://verify.proton.me/'), isFalse);
      expect(protonCaptchaHostAllowed('not a url'), isFalse);
    });

    test('HTTP 200 without Code 1000 is not success', () async {
      final client = ProtonClient(
        transport: (method, url, headers, body) async =>
            (status: 200, headers: <String, String>{}, body: '{}'),
      );
      await expectLater(
        client.refresh(
          const ProtonSession(accessToken: 'a', refreshToken: 'r', uid: 'u'),
        ),
        throwsA(
          isA<ProtonException>().having(
            (e) => e.kind,
            'kind',
            ProtonErrorKind.malformed,
          ),
        ),
      );
    });

    test('future SRP version refused before proof', () async {
      var authCalled = false;
      final client = ProtonClient(
        transport: (method, url, headers, body) async {
          if (url.path.endsWith('auth/v4/info')) {
            return (
              status: 200,
              headers: <String, String>{},
              body: jsonEncode({'Code': 1000, 'Version': 5}),
            );
          }
          authCalled = true;
          return (
            status: 200,
            headers: <String, String>{},
            body: jsonEncode({'Code': 1000}),
          );
        },
      );
      final pending = ProtonPendingLogin(
        username: 'user',
        anonAccessToken: 'anon',
        anonUid: 'anon-uid',
        challengePayload: ProtonClient.challengePayload(),
      );
      await expectLater(
        client.login(pending, 'pw'),
        throwsA(
          isA<ProtonException>().having(
            (e) => e.kind,
            'kind',
            ProtonErrorKind.versionTooOld,
          ),
        ),
      );
      expect(authCalled, isFalse);
    });

    test('captcha token retries only its own phase', () async {
      final captchaHeaders = <String, String?>{};
      final client = ProtonClient(
        transport: (method, url, headers, body) async {
          captchaHeaders[url.path] = headers['x-pm-human-verification-token'];
          if (url.path.endsWith('auth/v4/info')) {
            return (
              status: 422,
              headers: <String, String>{},
              body: jsonEncode({
                'Code': 9001,
                'Details': {
                  'WebUrl': 'https://verify.proton.me/',
                  'HumanVerificationToken': 'tok',
                },
              }),
            );
          }
          return (
            status: 200,
            headers: <String, String>{},
            body: jsonEncode({'Code': 1000}),
          );
        },
      );
      final pending = ProtonPendingLogin(
        username: 'user',
        anonAccessToken: 'anon',
        anonUid: 'anon-uid',
        challengePayload: ProtonClient.challengePayload(),
      );
      // Solved token bound to 'auth' must NOT be spent on info.
      await expectLater(
        client.login(
          pending,
          'pw',
          captchaToken: 'solved',
          captchaPhase: 'auth',
        ),
        throwsA(isA<ProtonException>()),
      );
      expect(captchaHeaders.values, everyElement(isNull));
    });

    test('empty credentials never hit the network', () async {
      var calls = 0;
      final controller = ProtonController(
        clientFactory: () => ProtonClient(
          transport: (method, url, headers, body) async {
            calls++;
            return (
              status: 200,
              headers: <String, String>{},
              body: jsonEncode({'Code': 1000}),
            );
          },
        ),
      );
      await controller.login('  ', '');
      expect(calls, 0);
      expect(controller.loginStage, ProtonLoginStage.failed);
    });
  });
}
