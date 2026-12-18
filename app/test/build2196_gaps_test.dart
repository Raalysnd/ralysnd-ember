/// Build 2196 — feature gap-closure (F7 reserves, F9 bridge
/// DNS):
///
/// (a) Balancer reserve picker: the subscription card now
///     writes settings.balancerPoolReserveIds (it was read at
///     connect but written by no UI), a picked same-group
///     profile is partitioned OUT of the active pool so
///     promotion is actually reachable, and the pick
///     persists through the settings JSON round-trip.
/// (b) L3 bridge DNS: the sing-box dns block dials the user's
///     configured resolver instead of the hardcoded 8.8.8.8,
///     falling back to that constant when the configured
///     value is unset/invalid. The Xray path's DNS
///     (v2rayNG's) is untouched — primaryResolvers is only
///     READ here.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/core/core_api.dart';
import 'package:firefox_vpn/core/core_controller.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_accounts.dart';
import 'package:firefox_vpn/xray/balancer_pool.dart';
import 'package:firefox_vpn/xray/bridge_config.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

Profile _wg() => Profile(
  id: 'wg1',
  protocol: Protocol.wireguard,
  name: 'wg-test',
  address: '203.0.113.10',
  port: 51820,
  secretKey: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
  localAddress: '10.0.0.2/32',
  peerPublicKey: 'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=',
);

Map _dnsServerOf(Map<String, dynamic> cfg) =>
    ((cfg['dns'] as Map)['servers'] as List).single as Map;

void main() {
  group('2196 bridge DNS: configured resolver, constant fallback', () {
    test('unset / invalid / unusable values fall back to 8.8.8.8:53', () {
      for (final v in <String?>[
        null,
        '',
        '   ',
        'fakedns',
        'localhost',
        '127.0.0.1:20530', // DNSCrypt loopback sidecar
        '127.0.0.1',
        '::1',
        '0.0.0.0',
        'not a resolver',
        'https://dns.example.invalid/dns-query', // unknown host
        'https://',
      ]) {
        expect(
          bridgeDnsServerFor(v),
          (server: '8.8.8.8', port: 53),
          reason: '$v',
        );
      }
    });

    test('bare IPs, IP:port and comma lists ride as configured', () {
      expect(bridgeDnsServerFor('9.9.9.9'), (server: '9.9.9.9', port: 53));
      expect(
        bridgeDnsServerFor(' 1.0.0.1 , 8.8.4.4'),
        (server: '1.0.0.1', port: 53),
      );
      expect(
        bridgeDnsServerFor('94.140.14.14:5353'),
        (server: '94.140.14.14', port: 5353),
      );
      expect(
        bridgeDnsServerFor('2620:fe::fe'),
        (server: '2620:fe::fe', port: 53),
      );
    });

    test('transport forms map to the same provider address', () {
      // The shipped default (v2rayNG's Cloudflare DoH).
      expect(
        bridgeDnsServerFor('https://cloudflare-dns.com/dns-query'),
        (server: '1.1.1.1', port: 53),
      );
      expect(
        bridgeDnsServerFor('https://dns.google/dns-query'),
        (server: '8.8.8.8', port: 53),
      );
      expect(
        bridgeDnsServerFor('https://dns.quad9.net/dns-query'),
        (server: '9.9.9.9', port: 53),
      );
      expect(
        bridgeDnsServerFor('https://dns.adguard-dns.com/dns-query'),
        (server: '94.140.14.14', port: 53),
      );
      expect(
        bridgeDnsServerFor('tcp://9.9.9.9'),
        (server: '9.9.9.9', port: 53),
      );
      expect(
        bridgeDnsServerFor('tcp://dns.google'),
        (server: '8.8.8.8', port: 53),
      );
      expect(
        bridgeDnsServerFor('quic+local://dns.quad9.net'),
        (server: '9.9.9.9', port: 53),
      );
      // A DoH URL's HTTPS port is never taken as a DNS port.
      expect(
        bridgeDnsServerFor('https://dns.google:443/dns-query'),
        (server: '8.8.8.8', port: 53),
      );
    });

    test('buildBridgeConfig emits the configured resolver', () {
      final cfg = buildBridgeConfig(_wg(), dnsServer: '9.9.9.9');
      expect(_dnsServerOf(cfg), {
        'type': 'udp',
        'tag': 'dns-remote',
        'server': '9.9.9.9',
        'server_port': 53,
        'detour': 'wg-ep',
      });
    });

    test('no dnsServer: byte-identical to the pre-2196 config', () {
      expect(
        jsonEncode(buildBridgeConfig(_wg())),
        jsonEncode(buildBridgeConfig(_wg(), dnsServer: 'garbage')),
      );
      expect(_dnsServerOf(buildBridgeConfig(_wg()))['server'], '8.8.8.8');
    });

    test('the stored settings resolver feeds the bridge', () {
      // Default settings: v2rayNG's Cloudflare DoH → 1.1.1.1.
      final s = XraySettings();
      expect(
        bridgeDnsServerFor(primaryResolvers(s).first),
        (server: '1.1.1.1', port: 53),
      );
      // A user-picked plain resolver rides verbatim.
      s.remoteDns = '9.9.9.9';
      expect(
        bridgeDnsServerFor(primaryResolvers(s).first),
        (server: '9.9.9.9', port: 53),
      );
      // The ad-block preset's provider rides too.
      s.adBlockDoh = true;
      expect(
        bridgeDnsServerFor(primaryResolvers(s).first),
        (server: '94.140.14.14', port: 53),
      );
      // DNSCrypt's loopback sidecar cannot ride the endpoint:
      // the constant fallback stands.
      s.adBlockDoh = false;
      s.remoteDnsProto = 'dnscrypt';
      expect(
        bridgeDnsServerFor(primaryResolvers(s).first),
        (server: '8.8.8.8', port: 53),
      );
    });
  });

  group('2196 reserve picker persistence (toggleBalancerReserveId)', () {
    const eligible = {'a', 'b', 'c', 'd'};

    test('pick, then unpick removes the group key entirely', () {
      final picked = toggleBalancerReserveId(
        {},
        groupId: 'sub',
        profileId: 'c',
        eligibleProfileIds: eligible,
      );
      expect(picked, {
        'sub': ['c'],
      });
      final unpicked = toggleBalancerReserveId(
        picked,
        groupId: 'sub',
        profileId: 'c',
        eligibleProfileIds: eligible,
      );
      expect(unpicked, isEmpty);
    });

    test('at least two configs always stay in the active pool', () {
      var m = toggleBalancerReserveId(
        {},
        groupId: 'sub',
        profileId: 'c',
        eligibleProfileIds: eligible,
      );
      m = toggleBalancerReserveId(
        m,
        groupId: 'sub',
        profileId: 'd',
        eligibleProfileIds: eligible,
      );
      expect(m['sub'], ['c', 'd']);
      // A third pick would leave one active member: refused.
      m = toggleBalancerReserveId(
        m,
        groupId: 'sub',
        profileId: 'b',
        eligibleProfileIds: eligible,
      );
      expect(m['sub'], ['c', 'd']);
      // A two-profile group can hold no reserve at all.
      expect(
        toggleBalancerReserveId(
          {},
          groupId: 'sub',
          profileId: 'a',
          eligibleProfileIds: {'a', 'b'},
        ),
        isEmpty,
      );
    });

    test('stale ids clean out, other groups untouched, input intact', () {
      final before = {
        'sub': ['gone', 'c', 'c'],
        'other': ['x'],
      };
      final after = toggleBalancerReserveId(
        before,
        groupId: 'sub',
        profileId: 'd',
        eligibleProfileIds: eligible,
      );
      expect(after, {
        'sub': ['c', 'd'],
        'other': ['x'],
      });
      expect(before, {
        'sub': ['gone', 'c', 'c'],
        'other': ['x'],
      });
      // An ineligible profile is never picked.
      expect(
        toggleBalancerReserveId(
          {},
          groupId: 'sub',
          profileId: 'gone',
          eligibleProfileIds: eligible,
        ),
        isEmpty,
      );
    });

    test('the pick survives the settings JSON round-trip', () {
      final s = XraySettings();
      expect(s.balancerPoolReserveIds, isEmpty); // default unchanged
      s.balancerPoolReserveIds = toggleBalancerReserveId(
        s.balancerPoolReserveIds,
        groupId: 'sub-1',
        profileId: 'p3',
        eligibleProfileIds: {'p1', 'p2', 'p3'},
      );
      final restored = XraySettings.fromJson(
        jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
      );
      expect(restored.balancerPoolReserveIds, {
        'sub-1': ['p3'],
      });
    });
  });

  group('2196 reserve partition + promotion reachability', () {
    test('picked reserves are held back, pick order kept', () {
      final part = partitionBalancerPoolMembers(
        memberIds: ['a', 'b', 'c', 'd'],
        reserveIds: ['d', 'c'],
      );
      expect(part.activeIds, ['a', 'b']);
      expect(part.reserveIds, ['d', 'c']);
    });

    test('no picks / unknown picks: members ride unchanged', () {
      final none = partitionBalancerPoolMembers(
        memberIds: ['a', 'b'],
        reserveIds: const [],
      );
      expect(none.activeIds, ['a', 'b']);
      expect(none.reserveIds, isEmpty);
      final unknown = partitionBalancerPoolMembers(
        memberIds: ['a', 'b', 'c'],
        reserveIds: ['elsewhere'],
      );
      expect(unknown.activeIds, ['a', 'b', 'c']);
      expect(unknown.reserveIds, isEmpty);
    });

    test('a shrunken group returns stale picks to the pool', () {
      // Picked c+d when the group had four; now three remain.
      final part = partitionBalancerPoolMembers(
        memberIds: ['a', 'b', 'c'],
        reserveIds: ['c', 'd'],
      );
      expect(part.activeIds, ['a', 'b']);
      expect(part.reserveIds, ['c']);
      // Two remain: no reserve can be held back.
      final part2 = partitionBalancerPoolMembers(
        memberIds: ['a', 'c'],
        reserveIds: ['c'],
      );
      expect(part2.activeIds, ['a', 'c']);
      expect(part2.reserveIds, isEmpty);
    });

    test('quarantine promotes the held-back reserve', () {
      final part = partitionBalancerPoolMembers(
        memberIds: ['a', 'b', 'c'],
        reserveIds: ['c'],
      );
      final pool = BalancerPool(
        BalancerPoolDefinition(
          memberIds: part.activeIds,
          reserveIds: part.reserveIds,
        ),
        nodes: const [
          PoolNode(id: 'a', address: 'a.example.com:443'),
          PoolNode(id: 'b', address: 'b.example.com:443'),
          PoolNode(id: 'c', address: 'c.example.com:443'),
        ],
        failureThreshold: 2,
      );
      pool.recordProbe('a', success: false, nowMs: 1000);
      pool.recordProbe('a', success: false, nowMs: 2000);
      final snap = pool.snapshot(nowMs: 3000);
      expect(snap.quarantinedNodeIds, ['a']);
      expect(snap.promotedReserveIds, ['c']);
      expect(snap.slotNodes, ['c', 'b']);
    });
  });

  group('2196 reserve picker on the subscription card', () {
    setUpAll(_loadRealFonts);

    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('ember2196-');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            if (call.method == 'dataDir') return '${tempDir.path}/core';
            return null;
          });
    });
    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), null);
      await tempDir.delete(recursive: true);
    });

    testWidgets('balancer + pool on: pick persists, row counts it', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final xray = _seed(poolOn: true);
      addTearDown(xray.dispose);
      final core = CoreController(
        () async => throw const CoreUnavailable(CoreProblem.refused, 'test'),
      );
      addTearDown(core.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: EmberAccounts(core: core, xray: xray, v2ray: true),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Reserves: none held back'), findsOneWidget);
      await tester.tap(find.text('Pick reserves'));
      await tester.pumpAndSettle();
      expect(find.text('Balancer reserves'), findsOneWidget);
      // The profile row under the band carries the same name;
      // tap the picker's checkbox tile.
      await tester.tap(
        find.widgetWithText(CheckboxListTile, 'Node Three'),
      );
      await tester.pumpAndSettle();
      expect(xray.settings.balancerPoolReserveIds, {
        'sub-a': ['a3'],
      });
      expect(xray.saveCount, greaterThan(0));
      // Dismiss the sheet; the band row now counts the pick.
      await tester.tapAt(const Offset(206, 60));
      await tester.pumpAndSettle();
      expect(find.text('Reserves: 1 held back'), findsOneWidget);
    });

    testWidgets('pool gate off: no reserve row, band unchanged', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final xray = _seed(poolOn: false);
      addTearDown(xray.dispose);
      final core = CoreController(
        () async => throw const CoreUnavailable(CoreProblem.refused, 'test'),
      );
      addTearDown(core.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: EmberAccounts(core: core, xray: xray, v2ray: true),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Pick reserves'), findsNothing);
      expect(find.textContaining('Reserves:'), findsNothing);
    });
  });
}

class _FakeXray extends XrayController {
  int saveCount = 0;

  @override
  Future<void> save() async {
    saveCount++;
  }
}

_FakeXray _seed({required bool poolOn}) {
  final x = _FakeXray();
  x.subscriptions = [
    Subscription(id: 'sub-a', name: 'Alpha Sub', url: 'https://a.example.com/sub'),
  ];
  x.profiles = [
    for (final (id, name) in [
      ('a1', 'Node One'),
      ('a2', 'Node Two'),
      ('a3', 'Node Three'),
      ('a4', 'Node Four'),
    ])
      Profile(
          id: id,
          name: name,
          protocol: Protocol.vless,
          address: 's.example.com',
          port: 443,
          uuidOrPassword: '00000000-0000-4000-8000-000000000000',
          security: 'tls',
          network: 'ws',
        )
        ..subscriptionId = 'sub-a',
  ];
  x.selectedProfileId = 'a1';
  x.settings.balancerGroupIds = ['sub-a'];
  x.settings.balancerPoolEnabled = poolOn;
  return x;
}

/// Real Roboto metrics (the build2183 render harness's
/// loader): the default test font inflates text widths and
/// overflows the band's actions row.
Future<void> _loadRealFonts() async {
  Future<void> load(String family, List<String> files) async {
    if (!files.every((f) => File(f).existsSync())) return;
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = await File(f).readAsBytes();
      loader.addFont(
        Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)),
      );
    }
    await loader.load();
  }

  // CI fix (2209): resolve material_fonts from the SDK that
  // is actually running the tests (FLUTTER_ROOT, else derived
  // from the flutter_tester binary), never a developer-machine
  // path. The hardcoded path silently loaded nothing on the CI
  // runner, so every golden/overflow gate measured the wide
  // fallback font instead of Roboto (52 of the 90 CI failures).
  // Failing loudly here keeps that from masquerading as golden
  // diffs again.
  final sdkFonts = <String>[
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
    '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts',
    '/home/hatch/workspace/ember-app/toolchain/flutter/bin/cache/artifacts/material_fonts',
    '/home/hatch/workspace/flutter/bin/cache/artifacts/material_fonts',
  ];
  var robotoLoaded = false;
  for (final dir in sdkFonts) {
    if (!File('$dir/Roboto-Regular.ttf').existsSync()) continue;
    await load('Roboto', [
      '$dir/Roboto-Regular.ttf',
      '$dir/Roboto-Medium.ttf',
      '$dir/Roboto-Bold.ttf',
      '$dir/Roboto-Italic.ttf',
      '$dir/Roboto-BoldItalic.ttf',
    ]);
    await load('MaterialIcons', ['$dir/MaterialIcons-Regular.otf']);
    robotoLoaded = true;
    break;
  }
  if (!robotoLoaded) {
    throw StateError('material_fonts not found in any of: $sdkFonts');
  }
}
