import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/detour.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

Profile profile(
  String id,
  String name, {
  Protocol protocol = Protocol.trojan,
  String detourProfileId = '',
}) => Profile(
  id: id,
  name: name,
  protocol: protocol,
  address: '$id.example.com',
  port: 443,
  uuidOrPassword: protocol == Protocol.vless
      ? '11111111-1111-1111-1111-111111111111'
      : 'dummy',
  method: protocol == Protocol.shadowsocks ? 'aes-256-gcm' : '',
  username: protocol == Protocol.socks || protocol == Protocol.http
      ? 'dummy-user'
      : '',
  security: protocol == Protocol.trojan || protocol == Protocol.vless
      ? 'tls'
      : '',
  sni: protocol == Protocol.trojan || protocol == Protocol.vless
      ? '$id.example.com'
      : '',
  detourProfileId: detourProfileId,
);

Map<String, dynamic> decode(String config) =>
    (jsonDecode(config) as Map).cast<String, dynamic>();

Map<String, dynamic> outboundByTag(Map<String, dynamic> config, String tag) {
  final outbounds = (config['outbounds'] as List).cast<Map<String, dynamic>>();
  return outbounds.singleWhere((o) => o['tag'] == tag);
}

String? dialerProxy(Map<String, dynamic> outbound) {
  final stream = outbound['streamSettings'] as Map?;
  final sockopt = stream?['sockopt'] as Map?;
  return sockopt?['dialerProxy'] as String?;
}

List<String> tags(Map<String, dynamic> config) => (config['outbounds'] as List)
    .cast<Map<String, dynamic>>()
    .map((o) => o['tag'] as String)
    .toList();

void main() {
  group('build 2245 detour eligibility and chain resolution', () {
    test('only Xray-core TCP profiles are eligible', () {
      // PIN UPDATED by build 2259 (scan H1): SS is
      // detour-ineligible (core SS ignores dialerProxy).
      for (final protocol in [
        Protocol.vless,
        Protocol.vmess,
        Protocol.trojan,
        Protocol.socks,
        Protocol.http,
      ]) {
        expect(
          detourEligible(
            profile(protocol.name, protocol.name, protocol: protocol),
          ),
          isTrue,
          reason: protocol.name,
        );
      }
      for (final protocol in [
        Protocol.shadowsocks,
        Protocol.wireguard,
        Protocol.hysteria2,
        Protocol.tuic,
        Protocol.anytls,
        Protocol.snell,
        Protocol.naive,
        Protocol.ssh,
      ]) {
        expect(
          detourEligible(
            profile(protocol.name, protocol.name, protocol: protocol),
          ),
          isFalse,
          reason: protocol.name,
        );
      }
    });

    test('chain resolves in stored-link order', () {
      final exit = profile('exit', 'Exit', detourProfileId: 'd1');
      final d1 = profile('d1', 'D1', detourProfileId: 'd2');
      final d2 = profile('d2', 'D2');
      final resolved = resolveDetourChain(exit, {
        for (final p in [exit, d1, d2]) p.id: p,
      });

      expect(resolved.broken, isFalse);
      expect(resolved.chain.map((p) => p.id), ['d1', 'd2']);
    });

    test('missing, self and cyclic chains are broken', () {
      final missing = profile('missing', 'Missing', detourProfileId: 'gone');
      expect(resolveDetourChain(missing, {missing.id: missing}).broken, isTrue);

      final self = profile('self', 'Self', detourProfileId: 'self');
      expect(resolveDetourChain(self, {self.id: self}).broken, isTrue);

      final a = profile('a', 'A', detourProfileId: 'b');
      final b = profile('b', 'B', detourProfileId: 'a');
      final resolved = resolveDetourChain(a, {a.id: a, b.id: b});
      expect(resolved.broken, isTrue);
      expect(resolved.chain.map((p) => p.id), ['b']);
    });

    test('path text shows traffic order for existing/replace/add previews', () {
      final exit = profile('exit', 'Exit', detourProfileId: 'd1');
      final d1 = profile('d1', 'D1', detourProfileId: 'd2');
      final d2 = profile('d2', 'D2');
      final replacement = profile(
        'replacement',
        'Replacement',
        detourProfileId: 'r2',
      );
      final r2 = profile('r2', 'R2');
      final extra = profile('extra', 'Extra', detourProfileId: 'e2');
      final e2 = profile('e2', 'E2');
      final byId = {
        for (final p in [exit, d1, d2, replacement, r2, extra, e2]) p.id: p,
      };

      expect(detourPathText(exit, byId), 'You → D2 → D1 → Exit (exit)');
      expect(
        detourPathText(exit, byId, replaceWith: replacement),
        'You → R2 → Replacement → Exit (exit)',
      );
      expect(
        detourPathText(exit, byId, extraHop: extra),
        'You → E2 → Extra → D2 → D1 → Exit (exit)',
      );
    });
  });

  group('build 2245 bulk detour apply', () {
    test('replace sets the direct detour', () {
      final target = profile('target', 'Target', detourProfileId: 'old');
      final old = profile('old', 'Old');
      final detour = profile('detour', 'Detour');
      final result = applyBulkDetour(
        profiles: [target, old, detour],
        targetIds: ['target'],
        detourId: 'detour',
        mode: BulkDetourMode.replace,
      );

      expect(result.applied, ['target']);
      expect(result.skipped, isEmpty);
      expect(target.detourProfileId, 'detour');
    });

    test('add-to-all appends at the chain tail', () {
      final target = profile('target', 'Target', detourProfileId: 'd1');
      final d1 = profile('d1', 'D1');
      final detour = profile('detour', 'Detour');
      final result = applyBulkDetour(
        profiles: [target, d1, detour],
        targetIds: ['target'],
        detourId: 'detour',
        mode: BulkDetourMode.addToAll,
      );

      expect(result.applied, ['target']);
      expect(target.detourProfileId, 'd1');
      expect(d1.detourProfileId, 'detour');
    });

    test('missing, already-there, ineligible and cycle skips are named', () {
      final target = profile('target', 'Target', detourProfileId: 'hop');
      final hop = profile('hop', 'Hop');
      final sidecar = profile('sidecar', 'Sidecar', protocol: Protocol.tuic);
      final cycleTarget = profile('cycle-target', 'Cycle target');
      final cycleDetour = profile(
        'cycle-detour',
        'Cycle detour',
        detourProfileId: 'cycle-target',
      );
      final profiles = [target, hop, sidecar, cycleTarget, cycleDetour];

      expect(
        applyBulkDetour(
          profiles: profiles,
          targetIds: ['gone'],
          detourId: 'hop',
          mode: BulkDetourMode.replace,
        ).skipped['gone'],
        DetourSkip.missing,
      );
      expect(
        applyBulkDetour(
          profiles: profiles,
          targetIds: ['target'],
          detourId: 'target',
          mode: BulkDetourMode.replace,
        ).skipped['target'],
        DetourSkip.alreadyThere,
      );
      expect(
        applyBulkDetour(
          profiles: profiles,
          targetIds: ['target'],
          detourId: 'hop',
          mode: BulkDetourMode.replace,
        ).skipped['target'],
        DetourSkip.alreadyThere,
      );
      expect(
        applyBulkDetour(
          profiles: profiles,
          targetIds: ['sidecar'],
          detourId: 'hop',
          mode: BulkDetourMode.replace,
        ).skipped['sidecar'],
        DetourSkip.sidecarServed,
      );
      expect(
        applyBulkDetour(
          profiles: profiles,
          targetIds: ['cycle-target'],
          detourId: 'cycle-detour',
          mode: BulkDetourMode.replace,
        ).skipped['cycle-target'],
        DetourSkip.cycle,
      );
    });

    test('add-to-all refuses a tail shared outside the selection', () {
      final selected = profile('selected', 'Selected', detourProfileId: 'tail');
      final outside = profile('outside', 'Outside', detourProfileId: 'tail');
      final tail = profile('tail', 'Tail');
      final detour = profile('detour', 'Detour');
      final result = applyBulkDetour(
        profiles: [selected, outside, tail, detour],
        targetIds: ['selected'],
        detourId: 'detour',
        mode: BulkDetourMode.addToAll,
      );

      expect(result.applied, isEmpty);
      expect(result.skipped['selected'], DetourSkip.sharedTail);
      expect(tail.detourProfileId, isEmpty);
    });

    test('selected siblings sharing a tail both count as applied', () {
      final a = profile('a', 'A', detourProfileId: 'tail');
      final b = profile('b', 'B', detourProfileId: 'tail');
      final tail = profile('tail', 'Tail');
      final detour = profile('detour', 'Detour');
      final result = applyBulkDetour(
        profiles: [a, b, tail, detour],
        targetIds: ['a', 'b'],
        detourId: 'detour',
        mode: BulkDetourMode.addToAll,
      );

      expect(result.applied, containsAll(['a', 'b']));
      expect(result.skipped, isEmpty);
      expect(tail.detourProfileId, 'detour');
    });

    test('clear removes direct detours and reports the count', () {
      final a = profile('a', 'A', detourProfileId: 'hop');
      final b = profile('b', 'B');
      final hop = profile('hop', 'Hop');

      expect(clearBulkDetour([a, b, hop], ['a', 'b', 'gone']), 1);
      expect(a.detourProfileId, isEmpty);
    });

    test('profile JSON round-trips detour and old JSON defaults empty', () {
      final withDetour = profile('a', 'A', detourProfileId: 'hop');
      expect(Profile.fromJson(withDetour.toJson()).detourProfileId, 'hop');

      final oldJson = profile('b', 'B').toJson()..remove('detourProfileId');
      expect(Profile.fromJson(oldJson).detourProfileId, isEmpty);
    });
  });

  group('build 2245 detour config builder', () {
    test('empty chain is byte-identical and adds no detour tags', () {
      final exit = profile('exit', 'Exit');
      final implicit = buildTunnelConfig(exit, XraySettings());
      final explicit = buildTunnelConfig(
        exit,
        XraySettings(),
        detourChain: const [],
      );

      expect(explicit, implicit);
      expect(
        tags(decode(explicit)).where((t) => t.startsWith('detour-')),
        isEmpty,
      );
    });

    test('tunnel config chains proxy through detour hops in order', () {
      final exit = profile('exit', 'Exit');
      final d1 = profile('d1', 'D1');
      final d2 = profile('d2', 'D2');
      final config = decode(
        buildTunnelConfig(exit, XraySettings(), detourChain: [d1, d2]),
      );

      expect(dialerProxy(outboundByTag(config, 'proxy')), 'detour-1');
      expect(dialerProxy(outboundByTag(config, 'detour-1')), 'detour-2');
      expect(dialerProxy(outboundByTag(config, 'detour-2')), isNull);
    });

    test('fragment and underlay compose around the detour chain', () {
      final exit = profile('exit', 'Exit');
      final d1 = profile('d1', 'D1');
      final d2 = profile('d2', 'D2');
      final settings = XraySettings()..fragmentEnabled = true;
      final config = decode(
        buildTunnelConfig(
          exit,
          settings,
          psiphonUnderlay: true,
          detourChain: [d1, d2],
        ),
      );

      expect(dialerProxy(outboundByTag(config, 'proxy')), 'frag');
      expect(dialerProxy(outboundByTag(config, 'frag')), 'detour-1');
      expect(dialerProxy(outboundByTag(config, 'detour-1')), 'detour-2');
      expect(
        dialerProxy(outboundByTag(config, 'detour-2')),
        'psiphon-underlay',
      );
    });

    test('test config carries the chain; sidecar hop skips it', () {
      final exit = profile('exit', 'Exit');
      final d1 = profile('d1', 'D1');
      final chained = decode(
        buildTestConfig(exit, XraySettings(), detourChain: [d1]),
      );
      expect(dialerProxy(outboundByTag(chained, 'proxy')), 'detour-1');
      expect(tags(chained), contains('detour-1'));

      final sidecar = decode(
        buildTestConfig(
          exit,
          XraySettings(),
          sidecarSocksPort: 19000,
          detourChain: [d1],
        ),
      );
      expect(tags(sidecar).where((t) => t.startsWith('detour-')), isEmpty);
    });
  });
}
