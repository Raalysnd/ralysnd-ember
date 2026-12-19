/// Build 2196 — today's 15 feature-watch items.
///
/// Implemented and pinned here: #2 import quarantine,
/// #3 usage ranking (node), #4 streaming delay notify
/// gate, #5 protected local edits, #6 outbound quality,
/// #9 mKCP (already shipped; seed= gap closed), #11
/// DNSTT resolver pool, #13 gRPC path preservation,
/// #15 routing-data hash check. #8 already ships as the
/// olcrtc underlay (provider set locked). Recorded as
/// unimplementable in build2196-features.md: #1, #7,
/// #10, #12, #14 (and the app/domain half of #3, the
/// memory half of #6). Every new gate defaults OFF.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/dynamic_selection.dart';
import 'package:firefox_vpn/xray/features_2196.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/olcrtc_args.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/sub_fetcher.dart';
import 'package:firefox_vpn/xray/traffic_history.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

Profile _vless(String id, {String address = 'node.example.com'}) => Profile(
  id: id,
  protocol: Protocol.vless,
  name: 'Node $id',
  address: address,
  port: 443,
  uuidOrPassword: '11111111-1111-1111-1111-111111111111',
);

void main() {
  group('2196 gates: all default OFF, round-trip', () {
    test('defaults are off and an empty store keeps them off', () {
      final s = XraySettings();
      expect(s.importQuarantineEnabled, isFalse);
      expect(s.usageRankingEnabled, isFalse);
      expect(s.streamingDelayResultsEnabled, isFalse);
      expect(s.protectLocalEditsEnabled, isFalse);
      expect(s.outboundQualityEnabled, isFalse);
      expect(s.smartResolverPoolEnabled, isFalse);
      expect(s.grpcPathPreservationEnabled, isFalse);
      expect(s.routingDataHashCheckEnabled, isFalse);
      final restored = XraySettings.fromJson(const {});
      expect(restored.importQuarantineEnabled, isFalse);
      expect(restored.grpcPathPreservationEnabled, isFalse);
    });

    test('on values and pool survive the JSON round-trip', () {
      final s = XraySettings()
        ..importQuarantineEnabled = true
        ..protectLocalEditsEnabled = true
        ..smartResolverPoolEnabled = true
        ..dnsttResolverPool = ['https://dns.example/dns-query', '9.9.9.9']
        ..dnsttResolverScores = {'9.9.9.9': 3};
      final restored = XraySettings.fromJson(s.toJson());
      expect(restored.importQuarantineEnabled, isTrue);
      expect(restored.protectLocalEditsEnabled, isTrue);
      expect(restored.smartResolverPoolEnabled, isTrue);
      expect(restored.dnsttResolverPool, s.dnsttResolverPool);
      expect(restored.dnsttResolverScores, {'9.9.9.9': 3});
    });

    test('profile protect flag and sub warning round-trip', () {
      final p = _vless('a')..localEditsProtected = true;
      expect(Profile.fromJson(p.toJson()).localEditsProtected, isTrue);
      final sub = Subscription(id: 's1')
        ..lastImportWarning = 'Import warning: x';
      expect(
        Subscription.fromJson(sub.toJson()).lastImportWarning,
        'Import warning: x',
      );
    });
  });

  group('#2 import quarantine', () {
    test('warning names counts/schemes, never config lines', () {
      final w = importQuarantineWarning(
        unsupportedSchemes: ['ssr'],
        corruptSchemes: ['vless', 'vless', 'trojan'],
        quarantinedCount: 1,
      );
      expect(w, contains('1 unsupported protocol scheme'));
      expect(w, contains('ssr'));
      expect(w, contains('3 unreadable config lines'));
      expect(w, contains('vless ×2'));
      expect(w, contains('1 config quarantined'));
      expect(
        importQuarantineWarning(
          unsupportedSchemes: const [],
          corruptSchemes: const [],
          quarantinedCount: 0,
        ),
        isEmpty,
      );
    });

    test('only known un-runnable shapes are quarantined', () {
      expect(importQuarantineReason(_vless('a')), isNull);
      final ss = Profile(
        id: 'ss',
        protocol: Protocol.shadowsocks,
        name: 'ss',
        address: 'node.example.com',
        port: 8388,
        uuidOrPassword: 'pw',
        method: 'aes-256-gcm',
        plugin: 'obfs-local;obfs=http',
      );
      expect(importQuarantineReason(ss), contains('plugin'));
    });

    test('refresh sets warning + quarantines, rest imports', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      c.settings.importQuarantineEnabled = true;
      final ss = Profile(
        id: 'ss1',
        protocol: Protocol.shadowsocks,
        name: 'SS plugin',
        address: 'ss.example.com',
        port: 8388,
        uuidOrPassword: 'pw',
        method: 'aes-256-gcm',
        plugin: 'obfs-local;obfs=http',
      );
      c.subscriptionFetcher =
          (
            url, {
            allowCleartext = false,
            allowCleartextFallback = false,
            certPin = '',
            hwid = '',
            headers = const {},
            fallbackUrl = '',
            hosts = const {},
          }) async => SubResult(
            profiles: [_vless('ok1'), ss],
            unsupportedSchemes: const ['ssr'],
            corruptSchemes: const ['vmess'],
          );
      final sub = await c.addSubscription('https://panel.example/sub');
      await c.updateSubscription(sub);
      expect(sub.lastImportWarning, contains('Import warning'));
      expect(sub.lastImportWarning, contains('ssr'));
      final members = c.profilesOf(sub);
      expect(members, hasLength(2));
      final cut = members.singleWhere((p) => p.name == 'SS plugin');
      expect(cut.quarantined, isTrue);
      expect(cut.quarantineReason, contains('plugin'));
      expect(
        members.singleWhere((p) => p.name == 'Node ok1').quarantined,
        isFalse,
      );
    });

    test('gate off: no warning, no quarantine (2195 behaviour)', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      final ss = Profile(
        id: 'ss1',
        protocol: Protocol.shadowsocks,
        name: 'SS plugin',
        address: 'ss.example.com',
        port: 8388,
        uuidOrPassword: 'pw',
        method: 'aes-256-gcm',
        plugin: 'obfs-local;obfs=http',
      );
      c.subscriptionFetcher = (
        url, {
        allowCleartext = false,
        allowCleartextFallback = false,
        certPin = '',
        hwid = '',
        headers = const {},
        fallbackUrl = '',
        hosts = const {},
      }) async => SubResult(profiles: [ss], unsupportedSchemes: const ['ssr']);
      final sub = await c.addSubscription('https://panel.example/sub');
      await c.updateSubscription(sub);
      expect(sub.lastImportWarning, isEmpty);
      expect(c.profilesOf(sub).single.quarantined, isFalse);
    });
  });

  group('#5 protected local edits', () {
    Future<XrayController> seeded({required bool gate}) async {
      final c = XrayController();
      addTearDown(c.dispose);
      c.settings.protectLocalEditsEnabled = gate;
      var fetch = 0;
      c.subscriptionFetcher =
          (
            url, {
            allowCleartext = false,
            allowCleartextFallback = false,
            certPin = '',
            hwid = '',
            headers = const {},
            fallbackUrl = '',
            hosts = const {},
          }) async {
            fetch++;
            // Second fetch: the provider renamed the node
            // and dropped the second one entirely.
            return SubResult(
              profiles: [
                _vless('n1')..name = fetch <= 2 ? 'Original' : 'Provider v2',
                if (fetch <= 2) _vless('n2', address: 'two.example.com'),
              ],
            );
          };
      final sub = await c.addSubscription('https://panel.example/sub');
      await c.updateSubscription(sub);
      // The user edits both locally (editor marks them).
      for (final p in c.profilesOf(sub)) {
        p
          ..name = 'My template ${p.address}'
          ..localEditsProtected = true;
      }
      await c.updateSubscription(sub);
      return c;
    }

    test('gate on: refresh keeps local templates, even dropped ones', () async {
      final c = await seeded(gate: true);
      final names = c.profiles.map((p) => p.displayName).toList();
      expect(names, contains('My template node.example.com'));
      expect(names, contains('My template two.example.com'));
      expect(names, isNot(contains('Provider v2')));
    });

    test('gate off: provider copy wins exactly as before', () async {
      final c = await seeded(gate: false);
      final names = c.profiles.map((p) => p.displayName).toList();
      expect(names, contains('Provider v2'));
      expect(names, isNot(contains('My template two.example.com')));
    });
  });

  group('#3 usage ranking by node', () {
    test('all-time ranks by lifetime totals with share', () {
      final a = _vless('a')
        ..totalUpBytes = 100
        ..totalDownBytes = 300;
      final b = _vless('b')
        ..totalUpBytes = 600
        ..totalDownBytes = 0;
      final idle = _vless('idle');
      final ranks = usageRanking(
        [a, b, idle],
        window: UsageWindow.allTime,
        nowMs: 0,
      );
      expect(ranks.map((r) => r.profile.id), ['b', 'a']);
      expect(ranks.first.share, closeTo(0.6, 1e-9));
      expect(ranks.last.share, closeTo(0.4, 1e-9));
    });

    test('bounded window reads only buckets inside it', () {
      const now = 100 * 24 * 60 * 60 * 1000;
      final a = _vless('a');
      final ranks = usageRanking(
        [a],
        window: UsageWindow.day,
        nowMs: now,
        bucketsOf: (_) => [
          TrafficBucket(now - 1000, 10, 20),
          TrafficBucket(now - 48 * 60 * 60 * 1000, 999, 999),
        ],
      );
      expect(ranks.single.totalBytes, 30);
    });
  });

  group('#6 outbound quality', () {
    test('success rate, mean, jitter from outcomes', () {
      final q = outboundQuality(_vless('a'), const [
        DelayOutcome(delayMs: 100, failed: false, atMs: 1),
        DelayOutcome(delayMs: 140, failed: false, atMs: 2),
        DelayOutcome(delayMs: -1, failed: true, atMs: 3),
        DelayOutcome(delayMs: -1, failed: false, atMs: 4),
      ]);
      expect(q.tests, 4);
      expect(q.successRate, closeTo(2 / 3, 1e-9));
      expect(q.meanMs, 120);
      expect(q.bestMs, 100);
      expect(q.worstMs, 140);
      expect(q.jitterMs, 40);
    });

    test('no outcomes: nulls, never fabricated zeros', () {
      final q = outboundQuality(_vless('a'), const []);
      expect(q.successRate, isNull);
      expect(q.meanMs, isNull);
      expect(outboundQualityRanking([_vless('a')], const {}), isEmpty);
    });
  });

  group('#9 mKCP (already shipped, locked)', () {
    test('link with seed= and headerType parses whole', () {
      final p = parseLink(
        'vless://11111111-1111-1111-1111-111111111111@node.example.com:443'
        '?type=kcp&headerType=srtp&seed=myseed&security=none#kcp-node',
      );
      expect(p, isNotNull);
      expect(p!.network, 'kcp');
      expect(p.headerType, 'srtp');
      expect(p.path, 'myseed');
    });

    test('builder emits kcpSettings with header and seed', () {
      // Build 2212 (M2): core v26.12.15 removed
      // kcpSettings.header (silently ignored); the header
      // rides the finalmask mkcp-legacy mask, seed stays.
      final p = _vless('k')
        ..network = 'kcp'
        ..headerType = 'srtp'
        ..path = 'myseed';
      final out = buildOutbound(p, XraySettings())!;
      final stream = out['streamSettings'] as Map;
      expect(stream['network'], 'kcp');
      final kcp = stream['kcpSettings'] as Map;
      expect(kcp.containsKey('header'), isFalse);
      expect(kcp['seed'], 'myseed');
      final udp = (stream['finalmask'] as Map)['udp'] as List;
      expect((udp.single as Map)['type'], 'mkcp-legacy');
      expect(((udp.single as Map)['settings'] as Map)['header'], 'srtp');
    });

    test('share codec round-trips the kcp shape', () {
      final p = _vless('k')
        ..network = 'kcp'
        ..headerType = 'wechat-video'
        ..path = 'seed2';
      final back = parseLink(profileToLink(p));
      expect(back, isNotNull);
      expect(back!.network, 'kcp');
      expect(back.headerType, 'wechat-video');
      expect(back.path, 'seed2');
    });
  });

  group('#11 smart resolver pool', () {
    test('highest score wins, configured resolver is a candidate', () {
      final s = XraySettings()
        ..dnsttResolver = 'https://dns.google/dns-query'
        ..dnsttResolverPool = ['https://dns.example/dns-query', '9.9.9.9']
        ..dnsttResolverScores = {'9.9.9.9': 2};
      expect(pickPoolResolver(s), '9.9.9.9');
      s.dnsttResolverScores = {'https://dns.google/dns-query': 5};
      expect(pickPoolResolver(s), 'https://dns.google/dns-query');
      // Empty pool: the configured resolver, as before.
      final bare = XraySettings()..dnsttResolver = '1.1.1.1';
      expect(pickPoolResolver(bare), '1.1.1.1');
      expect(pickPoolResolver(XraySettings()), isNull);
    });

    test('scoring: success +1, failure -2, clamped', () {
      expect(resolverScoreAfter(0, success: true), 1);
      expect(resolverScoreAfter(0, success: false), -2);
      expect(resolverScoreAfter(10, success: true), 10);
      expect(resolverScoreAfter(-10, success: false), -10);
    });
  });

  group('#13 gRPC path preservation', () {
    Profile grpc() => _vless('g')
      ..network = 'grpc'
      ..path = '/myservice/mystream';

    test('gate on: path honoured as serviceName', () {
      final s = XraySettings()..grpcPathPreservationEnabled = true;
      final out = buildOutbound(grpc(), s)!;
      final grpcSettings =
          (out['streamSettings'] as Map)['grpcSettings'] as Map;
      expect(grpcSettings['serviceName'], '/myservice/mystream');
    });

    test('gate off: byte-identical empty serviceName', () {
      final out = buildOutbound(grpc(), XraySettings())!;
      final grpcSettings =
          (out['streamSettings'] as Map)['grpcSettings'] as Map;
      expect(grpcSettings['serviceName'], '');
    });

    test('a stored serviceName always wins over path', () {
      final s = XraySettings()..grpcPathPreservationEnabled = true;
      final p = grpc()..serviceName = 'real-service';
      final out = buildOutbound(p, s)!;
      final grpcSettings =
          (out['streamSettings'] as Map)['grpcSettings'] as Map;
      expect(grpcSettings['serviceName'], 'real-service');
    });
  });

  group('#15 routing-data hash check', () {
    test('hash on: identical bytes skip, same-length diff installs', () {
      expect(
        geoFileAction(
          hashCheckEnabled: true,
          installedBytes: [1, 2, 3],
          bundledBytes: [1, 2, 3],
        ),
        GeoFileAction.alreadyUpToDate,
      );
      expect(
        geoFileAction(
          hashCheckEnabled: true,
          installedBytes: [1, 2, 4],
          bundledBytes: [1, 2, 3],
        ),
        GeoFileAction.install,
      );
    });

    test('hash off: the old length rule decides', () {
      expect(
        geoFileAction(
          hashCheckEnabled: false,
          installedBytes: [1, 2, 4],
          bundledBytes: [1, 2, 3],
        ),
        GeoFileAction.alreadyUpToDate,
      );
      expect(
        geoFileAction(
          hashCheckEnabled: false,
          installedBytes: null,
          bundledBytes: [1],
        ),
        GeoFileAction.install,
      );
    });
  });

  group('#8 call tunnel (already shipped as olcrtc underlay)', () {
    test('provider/transport sets are the upstream ones', () {
      expect(kOlcrtcProviders, {'jitsi', 'telemost', 'wbstream'});
      expect(kOlcrtcTransports, contains('videochannel'));
    });
  });
}
