// Build 2198 — Psiphon audit-fix lane B (build2197-full-audit
// High 2, 3, 7-Psiphon; Medium edge-scan/Smart-Iran; Low
// identity/DeviceRegion/dead sidecar), owner-filtered: fixes
// that could tear down a working tunnel are deferred, not
// shipped — the hard SOCKS proof gate and the PsiphonBoxCore
// deletion are pinned as deferred below so nobody mistakes
// their absence for an oversight.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/psiphon/edge_scan.dart';
import 'package:firefox_vpn/psiphon/psiphon_controller.dart';
import 'package:firefox_vpn/psiphon/psiphon_strategy.dart';

String kt(String rel) =>
    File('android/app/src/main/kotlin/com/ralysnd/ember/$rel')
        .readAsStringSync();
String dart(String rel) => File('lib/$rel').readAsStringSync();

void main() {
  group('High 3 — ladder Dart/Kotlin contract', () {
    test('Auto includes X in front when an upstream is set', () {
      final order = psiphonRungOrder(
        method: '',
        lastWinner: '',
        hasEdges: true,
        hasPairing: false,
        hasUpstream: true,
      );
      expect(order, ['X', 'A', 'E', 'D', 'C']);
    });

    test('Auto without upstream is the old ladder', () {
      expect(
        psiphonRungOrder(
          method: '',
          lastWinner: '',
          hasEdges: true,
          hasPairing: true,
          hasUpstream: false,
        ),
        ['A', 'E', 'D', 'C'],
      );
    });

    test('per-network winner still goes first, X included', () {
      expect(
        psiphonRungOrder(
          method: '',
          lastWinner: 'D',
          hasEdges: true,
          hasPairing: false,
          hasUpstream: true,
        ).first,
        'D',
      );
      expect(
        psiphonRungOrder(
          method: '',
          lastWinner: 'X',
          hasEdges: false,
          hasPairing: false,
          hasUpstream: true,
        ).first,
        'X',
      );
    });

    test('pinned X runs alone; pinned P never joins Auto', () {
      expect(
        psiphonRungOrder(
          method: 'X',
          lastWinner: '',
          hasEdges: true,
          hasPairing: true,
          hasUpstream: true,
        ),
        ['X'],
      );
      expect(
        psiphonRungOrder(
          method: '',
          lastWinner: 'P',
          hasEdges: true,
          hasPairing: true,
          hasUpstream: false,
        ),
        isNot(contains('P')),
      );
    });

    test('Kotlin honours the Dart order, lone X pinned', () {
      final svc = kt('PsiphonVpnService.kt');
      expect(svc, contains('inRungs.size == 1'));
      expect(svc, contains('"X" -> upstream.firstOrNull()'));
      expect(svc, contains('inRungs.map { it.uppercase() }.distinct()'));
      // The membership-set conversion that discarded the
      // winner is gone.
      expect(svc, isNot(contains('inRungs.toSet()')));
    });
  });

  group('High 2 — dead settings are consumed', () {
    test('Kotlin applies transports, DNS, timeouts, CDN gate', () {
      final svc = kt('PsiphonVpnService.kt');
      expect(svc, contains('applyUserProtocols(config'));
      expect(svc, contains('transportCompatible'));
      expect(svc, contains('validatedDns(inDns)'));
      expect(svc, contains('builder.addDnsServer(userDns)'));
      expect(svc, contains('"NetworkLatencyMultiplierLambda", 0.1'));
      expect(svc, contains('DISABLE_TIMEOUTS_FACTOR'));
      expect(svc, contains('if (!inCdnFront) return emptyMap()'));
      expect(svc, isNot(contains('parked-inputs-noted')));
      expect(svc, isNot(contains('carried-but-unused')));
    });

    test('IPv6 containment is unconditional and documented', () {
      final svc = kt('PsiphonVpnService.kt');
      expect(svc, contains('.addAddress(IPV6_BLACKHOLE, 128)'));
      expect(svc, contains('containment holds regardless'));
      final platform = dart('psiphon/psiphon_platform.dart');
      expect(platform, contains('captures IPv6 into the'));
    });

    test('Dart gates the edge feed on the CDN-fronting toggle', () {
      final controller = dart('psiphon/psiphon_controller.dart');
      expect(controller, contains('settings.cdnFronting'));
      expect(controller, contains('Clean IP needs CDN fronting on'));
    });
  });

  group('High 7 — proof without teardown (owner-filtered)', () {
    test('proxy-only and upstream run a logged SOCKS proof', () {
      final svc = kt('PsiphonVpnService.kt');
      expect(svc, contains('psiphonTrafficProof("proxy-only")'));
      expect(svc, contains('psiphonTrafficProof("upstream rung")'));
      expect(svc, contains('UNPROVEN'));
      // Deferred explicitly: proof failure never stops the
      // session (Windows 2086 lesson).
      expect(svc, contains('hard proof gate'));
    });
  });

  group('Medium — edge scan staleness', () {
    CdnEdge edge(String address, {bool ok = false, int at = 0, int? ms}) =>
        CdnEdge(
          address: address,
          sni: 'a1014.dscg.akamai.net',
          provider: 'akamai',
          lastOk: ok,
          lastTestAtMs: at,
          lastMs: ms,
        );

    test('only fresh reachable edges feed the core', () {
      const now = 100000000;
      final feed = cdnEdgesForCore(
        [
          edge('10.0.0.1', ok: true, at: now - 1000, ms: 90),
          edge('10.0.0.2', ok: true, at: now - psiphonEdgeMaxAgeMs - 1, ms: 10),
          edge('10.0.0.3'),
        ],
        autoUse: true,
        pinnedId: '',
        nowMs: now,
      );
      expect(feed.akamai, ['10.0.0.1']);
    });

    test('no fresh edge means an empty feed, not untested IPs', () {
      const now = 100000000;
      final feed = cdnEdgesForCore(
        [edge('10.0.0.3'), edge('10.0.0.4', ok: true, at: 5, ms: 10)],
        autoUse: true,
        pinnedId: '',
        nowMs: now,
      );
      expect(feed.akamai, isEmpty);
      expect(feed.fastly, isEmpty);
    });

    test('pinned edge still feeds regardless of age', () {
      const now = 100000000;
      final pinned = edge('10.0.0.7', ok: true, at: 5, ms: 400);
      final feed = cdnEdgesForCore(
        [pinned],
        autoUse: false,
        pinnedId: pinned.id,
        nowMs: now,
      );
      expect(feed.akamai, ['10.0.0.7']);
    });

    test('scan reports failed candidates by identity', () async {
      final result = await scanCdnEdges(
        const [
          EdgeScanCandidate(address: '10.0.0.1', sni: 'a', provider: 'akamai'),
          EdgeScanCandidate(address: '10.0.0.2', sni: 'a', provider: 'akamai'),
        ],
        probe: (c, _) async => c.address.endsWith('.1')
            ? const EdgeProbeOutcome(ok: true, ms: 42, ip: '10.0.0.1')
            : EdgeProbeOutcome.failed,
      );
      expect(result.reachable, hasLength(1));
      expect(
        result.failedCandidates.map((c) => c.address),
        ['10.0.0.2'],
      );
    });

    test('controller writes scan failures back and invalidates fully', () {
      final controller = dart('psiphon/psiphon_controller.dart');
      expect(controller, contains('result.failedCandidates'));
      expect(controller, contains('e.lastOk = false'));
      expect(controller, contains('_discoverEdges'));
    });

    test('discovered edges merge capped and deduped', () {
      final edges = [edge('10.0.0.1')];
      final discovered = [
        edge('10.0.0.1'),
        edge('not-an-ip'),
        for (var i = 0; i < 12; i++) edge('10.0.1.$i'),
      ];
      final added = mergeDiscoveredEdges(edges, discovered);
      expect(added, 8);
      expect(edges, hasLength(9));
    });
  });

  group('Medium — Smart Iran reaches Psiphon', () {
    test('applyApps merges the outside-apps list', () {
      final svc = kt('PsiphonVpnService.kt');
      expect(svc, contains('SmartIranNative.loadOutsideApps(this)'));
      expect(svc, contains('SmartIranNative.effectiveSets('));
    });
  });

  group('Low — DeviceRegion, identity, dead sidecar', () {
    test('DeviceRegion comes from the carrier, IR fallback', () {
      final svc = kt('PsiphonVpnService.kt');
      expect(svc, contains('put("DeviceRegion", deviceRegion())'));
      expect(svc, contains('networkCountryIso'));
      expect(svc, isNot(contains('put("DeviceRegion", "IR")')));
    });

    test('bootstrap set and entries staleness are logged', () {
      final svc = kt('PsiphonVpnService.kt');
      expect(svc, contains('embedded entries'));
      expect(svc, contains('downloaded server list is'));
      expect(svc, contains('Psiphon server entries are missing'));
    });

    test('PsiphonBoxCore deletion is deferred explicitly', () {
      final svc = kt('PsiphonVpnService.kt');
      expect(svc, contains('deletion deferred'));
      expect(
        File(
          'android/app/src/main/kotlin/com/ralysnd/ember/PsiphonBoxCore.kt',
        ).existsSync(),
        isTrue,
      );
      // Still no callers on the start path.
      expect(svc, isNot(contains('PsiphonBoxCore.start(')));
    });
  });

  group('settings round-trip unchanged', () {
    test('transports/timeouts/fronting persist', () {
      final s = PsiphonSettings()
        ..protocols = {'SSH', 'FRONTED-MEEK-OSSH'}
        ..disableTimeouts = true
        ..cdnFronting = true
        ..defaultsReset2125 = true;
      final back = PsiphonSettings.fromJson(s.toJson());
      expect(back.protocols, {'SSH', 'FRONTED-MEEK-OSSH'});
      expect(back.disableTimeouts, isTrue);
      expect(back.cdnFronting, isTrue);
    });
  });
}
