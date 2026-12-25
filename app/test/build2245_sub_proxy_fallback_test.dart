import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/xray/sub_fetch.dart';
import 'package:firefox_vpn/xray/sub_fetcher.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

SubscriptionFetcher fakeFetcher({
  required void Function() onCall,
  Object? error,
  void Function()? during,
}) {
  return (
    String url, {
    bool allowCleartext = false,
    bool allowCleartextFallback = false,
    String certPin = '',
    String hwid = '',
    Map<String, String> headers = const {},
    String fallbackUrl = '',
    Map<String, String> hosts = const {},
  }) async {
    onCall();
    during?.call();
    if (error != null) throw error;
    return const SubResult(profiles: []);
  };
}

void resetDirectives() {
  subFetchProxyDirective = '';
  subFetchProxyUser = '';
  subFetchProxyPass = '';
}

Future<void> withFakeSocks(
  Future<void> Function(Socket socket) handle,
  Future<void> Function(int port) body,
) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final sockets = <Socket>[];
  final subscription = server.listen((socket) {
    sockets.add(socket);
    unawaited(handle(socket));
  });
  try {
    await body(server.port);
  } finally {
    await subscription.cancel();
    for (final socket in sockets) {
      socket.destroy();
    }
    await server.close();
  }
}

void main() {
  setUp(resetDirectives);
  tearDown(resetDirectives);

  group('build 2245 subscription local-proxy fallback', () {
    test('new behavior remains default OFF', () {
      final settings = XraySettings();
      expect(settings.subResilientDownload, isFalse);
      expect(settings.strictFetchPolicy, isFalse);
    });

    test('direct leg is really direct and restores the snapshot', () async {
      subFetchProxyDirective = 'SOCKS 127.0.0.1:19000';
      subFetchProxyUser = 'old-user';
      subFetchProxyPass = 'old-pass';
      var calls = 0;
      String? seenDirective;
      String? seenUser;
      String? seenPass;
      final transport = directSubTransport(
        fetcher: fakeFetcher(
          onCall: () => calls++,
          during: () {
            seenDirective = subFetchProxyDirective;
            seenUser = subFetchProxyUser;
            seenPass = subFetchProxyPass;
          },
        ),
      );

      await transport.fetcher('https://subs.example.com/feed');

      expect(calls, 1);
      expect(seenDirective, isEmpty);
      expect(seenUser, isEmpty);
      expect(seenPass, isEmpty);
      expect(subFetchProxyDirective, 'SOCKS 127.0.0.1:19000');
      expect(subFetchProxyUser, 'old-user');
      expect(subFetchProxyPass, 'old-pass');
    });

    test('direct leg does not clobber a fresher directive', () async {
      subFetchProxyDirective = 'SOCKS 127.0.0.1:19000';
      final transport = directSubTransport(
        fetcher: fakeFetcher(
          onCall: () {},
          during: () {
            subFetchProxyDirective = 'SOCKS 127.0.0.1:19001';
            subFetchProxyUser = 'fresh-user';
            subFetchProxyPass = 'fresh-pass';
          },
        ),
      );

      await transport.fetcher('https://subs.example.com/feed');

      expect(subFetchProxyDirective, 'SOCKS 127.0.0.1:19001');
      expect(subFetchProxyUser, 'fresh-user');
      expect(subFetchProxyPass, 'fresh-pass');
    });

    test('via-tunnel leg does not fetch when the proxy probe fails', () async {
      var calls = 0;
      final transport = viaTunnelSubTransport(
        tunnelSocksPort: () => 19000,
        tunnelSocksCredentials: () => (user: 'dummy-user', pass: 'dummy-pass'),
        fetcher: fakeFetcher(onCall: () => calls++),
        proxyProbe: (port, user, pass) async {
          expect(port, 19000);
          expect(user, 'dummy-user');
          expect(pass, 'dummy-pass');
          return false;
        },
      );

      await expectLater(
        transport.fetcher('https://subs.example.com/feed'),
        throwsA(
          isA<SubFetchException>().having(
            (e) => e.message,
            'message',
            localProxyUnreachableMessage,
          ),
        ),
      );
      expect(calls, 0);
    });

    test('via-tunnel leg fetches once through the answering proxy', () async {
      subFetchProxyDirective = 'SOCKS 127.0.0.1:18000';
      subFetchProxyUser = 'old-user';
      subFetchProxyPass = 'old-pass';
      var calls = 0;
      String? seenDirective;
      String? seenUser;
      String? seenPass;
      final transport = viaTunnelSubTransport(
        tunnelSocksPort: () => 19000,
        tunnelSocksCredentials: () => (user: 'dummy-user', pass: 'dummy-pass'),
        fetcher: fakeFetcher(
          onCall: () => calls++,
          during: () {
            seenDirective = subFetchProxyDirective;
            seenUser = subFetchProxyUser;
            seenPass = subFetchProxyPass;
          },
        ),
        proxyProbe: (port, user, pass) async => true,
      );

      await transport.fetcher('https://subs.example.com/feed');

      expect(calls, 1);
      expect(seenDirective, 'SOCKS 127.0.0.1:19000');
      expect(seenUser, 'dummy-user');
      expect(seenPass, 'dummy-pass');
      expect(subFetchProxyDirective, 'SOCKS 127.0.0.1:18000');
      expect(subFetchProxyUser, 'old-user');
      expect(subFetchProxyPass, 'old-pass');
    });

    test('direct success does not try the proxy', () async {
      var directCalls = 0;
      var tunnelCalls = 0;
      final result = await fetchSubscriptionResilient(
        'https://subs.example.com/feed',
        transports: defaultResilientTransports(
          tunnelSocksPort: () => 19000,
          directFetcher: fakeFetcher(onCall: () => directCalls++),
          tunnelFetcher: fakeFetcher(onCall: () => tunnelCalls++),
          proxyProbe: (port, user, pass) async => true,
        ),
      );

      expect(result.transportUsed, 'direct');
      expect(result.attempts, hasLength(1));
      expect(directCalls, 1);
      expect(tunnelCalls, 0);
    });

    test('direct failure retries once through the answering proxy', () async {
      var directCalls = 0;
      var tunnelCalls = 0;
      final result = await fetchSubscriptionResilient(
        'https://subs.example.com/feed',
        transports: defaultResilientTransports(
          tunnelSocksPort: () => 19000,
          directFetcher: fakeFetcher(
            onCall: () => directCalls++,
            error: const SubFetchException(
              kind: SubFetchErrorKind.network,
              message: 'direct failed',
            ),
          ),
          tunnelFetcher: fakeFetcher(onCall: () => tunnelCalls++),
          proxyProbe: (port, user, pass) async => true,
        ),
      );

      expect(result.transportUsed, 'via-tunnel');
      expect(result.attempts, hasLength(2));
      expect(result.attempts.first.succeeded, isFalse);
      expect(result.attempts.last.succeeded, isTrue);
      expect(directCalls, 1);
      expect(tunnelCalls, 1);
    });

    test('dead proxy precondition does not mask the direct error', () async {
      var tunnelCalls = 0;
      await expectLater(
        fetchSubscriptionResilient(
          'https://subs.example.com/feed',
          transports: defaultResilientTransports(
            tunnelSocksPort: () => 19000,
            directFetcher: fakeFetcher(
              onCall: () {},
              error: const SubFetchException(
                kind: SubFetchErrorKind.http,
                message: 'direct HTTP failure',
                statusCode: 403,
              ),
            ),
            tunnelFetcher: fakeFetcher(onCall: () => tunnelCalls++),
            proxyProbe: (port, user, pass) async => false,
          ),
        ),
        throwsA(
          isA<SubFetchException>().having(
            (e) => e.message,
            'message',
            'direct HTTP failure',
          ),
        ),
      );
      expect(tunnelCalls, 0);
    });

    test('strict policy offers no direct leg', () async {
      var directCalls = 0;
      var tunnelCalls = 0;
      final transports = defaultResilientTransports(
        tunnelSocksPort: () => 19000,
        directAllowed: false,
        directFetcher: fakeFetcher(onCall: () => directCalls++),
        tunnelFetcher: fakeFetcher(onCall: () => tunnelCalls++),
        proxyProbe: (port, user, pass) async => true,
      );

      expect(transports.map((t) => t.name), ['via-tunnel']);
      final result = await fetchSubscriptionResilient(
        'https://subs.example.com/feed',
        transports: transports,
      );
      expect(result.transportUsed, 'via-tunnel');
      expect(directCalls, 0);
      expect(tunnelCalls, 1);
    });
  });

  group('build 2245 local SOCKS probe', () {
    test('no-auth greeting succeeds', () async {
      await withFakeSocks(
        (socket) async {
          final greeting = await socket.first;
          expect(greeting, [0x05, 0x01, 0x00]);
          socket.add([0x05, 0x00]);
          await socket.flush();
        },
        (port) async {
          expect(
            await probeLocalSocksProxy(
              port,
              timeout: const Duration(seconds: 2),
            ),
            isTrue,
          );
        },
      );
    });

    test('username/password greeting succeeds', () async {
      await withFakeSocks(
        (socket) async {
          final packets = StreamIterator(socket);
          expect(await packets.moveNext(), isTrue);
          expect(packets.current, [0x05, 0x02, 0x00, 0x02]);
          socket.add([0x05, 0x02]);
          await socket.flush();
          expect(await packets.moveNext(), isTrue);
          expect(packets.current, [
            0x01,
            0x04,
            ...'user'.codeUnits,
            0x04,
            ...'pass'.codeUnits,
          ]);
          socket.add([0x01, 0x00]);
          await socket.flush();
          await packets.cancel();
        },
        (port) async {
          expect(
            await probeLocalSocksProxy(
              port,
              user: 'user',
              pass: 'pass',
              timeout: const Duration(seconds: 2),
            ),
            isTrue,
          );
        },
      );
    });

    test('bad greeting and closed port fail', () async {
      await withFakeSocks(
        (socket) async {
          await socket.first;
          socket.add([0x05, 0xff]);
          await socket.flush();
        },
        (port) async {
          expect(
            await probeLocalSocksProxy(
              port,
              timeout: const Duration(seconds: 2),
            ),
            isFalse,
          );
        },
      );

      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final closedPort = server.port;
      await server.close();
      expect(
        await probeLocalSocksProxy(
          closedPort,
          timeout: const Duration(milliseconds: 500),
        ),
        isFalse,
      );
    });
  });
}
