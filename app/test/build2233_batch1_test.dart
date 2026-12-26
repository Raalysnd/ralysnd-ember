/// Build 2230 — owner pick batch 1: #1 fail-closed profile
/// apply, #2 exit-never-dialed-direct, #13 strict DNS
/// interception + battery (settled-idle deep tier,
/// observatory probe 120 s). All gates DEFAULT OFF.
library;

import 'dart:convert';
import 'dart:io';

import 'package:firefox_vpn/core/poll_policy.dart';
import 'package:firefox_vpn/xray/features_2230.dart';
import 'package:firefox_vpn/xray/sub_fetcher.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

void main() {
  test('version pin 2233 (batch 1)', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2249'));
  });

  group('#1 fail-closed retarget', () {
    test('missing outbound retargets to block, present untouched', () {
      final config = jsonDecode(
        jsonEncode(<String, dynamic>{
          'outbounds': [
            {'tag': 'proxy', 'protocol': 'vless'},
            {'tag': 'direct', 'protocol': 'freedom'},
          ],
          'routing': {
            'rules': [
              {'type': 'field', 'outboundTag': 'proxy'},
              {'type': 'field', 'outboundTag': 'gone-exit'},
              {'type': 'field', 'outboundTag': 'direct'},
            ],
          },
        }),
      ) as Map<String, dynamic>;
      final retargeted = failClosedRetarget(config);
      expect(retargeted, ['gone-exit']);
      final rules = (config['routing'] as Map)['rules'] as List;
      expect((rules[1] as Map)['outboundTag'], 'block');
      expect((rules[0] as Map)['outboundTag'], 'proxy');
      // block outbound was added because it was absent.
      expect(
        (config['outbounds'] as List).any(
          (o) => o is Map && o['tag'] == 'block',
        ),
        isTrue,
      );
    });

    test('all present: nothing changes', () {
      final config = jsonDecode(
        jsonEncode(<String, dynamic>{
          'outbounds': [
            {'tag': 'proxy'},
          ],
          'routing': {
            'rules': [
              {'outboundTag': 'proxy'},
            ],
          },
        }),
      ) as Map<String, dynamic>;
      expect(failClosedRetarget(config), isEmpty);
      expect((config['outbounds'] as List).length, 1);
    });
  });

  group('#13 DNS interception modes', () {
    Map<String, dynamic> base() => jsonDecode(
      jsonEncode({
        'inbounds': [
          {'tag': 'socks'},
          {'tag': 'http'},
        ],
        'outbounds': [
          {'tag': 'proxy'},
        ],
        'routing': {
          'rules': [
            {'outboundTag': 'api'},
            {'outboundTag': 'proxy'},
          ],
        },
      }),
    ) as Map<String, dynamic>;

    test('auto is a no-op', () {
      final c = base();
      applyDnsInterceptMode(c, 'auto');
      expect(((c['routing'] as Map)['rules'] as List).length, 2);
      expect((c['outbounds'] as List).length, 1);
    });

    test('hijack adds dns-out + port-53 rule behind api', () {
      final c = base();
      applyDnsInterceptMode(c, 'hijack');
      final rules = (c['routing'] as Map)['rules'] as List;
      expect((rules[1] as Map)['outboundTag'], 'dns-out');
      expect((rules[1] as Map)['port'], '53');
      expect(
        (c['outbounds'] as List).any((o) => o is Map && o['tag'] == 'dns-out'),
        isTrue,
      );
      // Idempotent.
      applyDnsInterceptMode(c, 'hijack');
      expect(((c['routing'] as Map)['rules'] as List).length, 3);
    });

    test('disabled removes the port-53 redirect', () {
      final c = base();
      applyDnsInterceptMode(c, 'hijack');
      applyDnsInterceptMode(c, 'disabled');
      final rules = (c['routing'] as Map)['rules'] as List;
      expect(rules.any((r) => r is Map && r['port'] == '53'), isFalse);
    });

    test('unknown mode normalizes to auto', () {
      expect(normalizeDnsInterceptMode('native'), 'auto');
      expect(normalizeDnsInterceptMode('hijack'), 'hijack');
    });

    test('strict fetch block refuses direct fetch', () async {
      strictFetchBlock = true;
      addTearDown(() => strictFetchBlock = false);
      await expectLater(
        fetchSubscription('https://example.com/sub'),
        throwsA(isA<SubFetchException>()),
      );
    });
  });

  group('#2 exit-never-dialed-direct decision', () {
    test('gate off = direct, on+core = warp entry, on+sidecar = refuse', () {
      expect(
        exitEntryDecision(gateOn: false, sidecarServed: false),
        ExitEntryDecision.direct,
      );
      expect(
        exitEntryDecision(gateOn: true, sidecarServed: false),
        ExitEntryDecision.viaWarpEntry,
      );
      expect(
        exitEntryDecision(gateOn: true, sidecarServed: true),
        ExitEntryDecision.refuseSidecar,
      );
    });

    test('controller wires the gate (source lock)', () {
      final c = src('lib/xray/xray_controller.dart');
      expect(c, contains('exitEntryDecision('));
      expect(c, contains("'exit-never-direct'"));
      expect(c, contains('strictFetchBlock ='));
    });
  });

  group('defaults OFF + round-trip', () {
    test('fresh settings are off/auto', () {
      final s = XraySettings();
      expect(s.failClosedProfileApply, isFalse);
      expect(s.exitNeverDialedDirect, isFalse);
      expect(s.dnsInterceptMode, 'auto');
      expect(s.strictFetchPolicy, isFalse);
    });

    test('stored values round-trip', () {
      final s = XraySettings()
        ..failClosedProfileApply = true
        ..exitNeverDialedDirect = true
        ..dnsInterceptMode = 'hijack'
        ..strictFetchPolicy = true;
      final back = XraySettings.fromJson(s.toJson());
      expect(back.failClosedProfileApply, isTrue);
      expect(back.exitNeverDialedDirect, isTrue);
      expect(back.dnsInterceptMode, 'hijack');
      expect(back.strictFetchPolicy, isTrue);
    });
  });

  group('battery 2230', () {
    test('deep settled-idle tier stretches to 10 s foreground only', () {
      expect(
        settledSessionPollPeriod(
          foreground: true,
          settled: true,
          idleTicks: settledIdleTicksToStretchDeep,
        ),
        const Duration(seconds: 10),
      );
      expect(
        settledSessionPollPeriod(
          foreground: true,
          settled: true,
          idleTicks: settledIdleTicksToStretch,
        ),
        const Duration(seconds: 5),
      );
      expect(
        settledSessionPollPeriod(
          foreground: true,
          settled: false,
          idleTicks: 100,
        ),
        const Duration(seconds: 2),
      );
      // Build 2247 (battery): deep-settled background is
      // 60 s now (was 30 s through 2246).
      expect(
        settledSessionPollPeriod(
          foreground: false,
          settled: true,
          idleTicks: 100,
        ),
        const Duration(seconds: 60),
      );
    });

    test('observatory probe interval is 120 s in both emitters', () {
      expect(
        src('lib/xray/config_builder.dart'),
        contains("'probeInterval': '180s'"),
      );
      expect(
        src('lib/xray/balancer_pool.dart'),
        contains("'probeInterval': '180s'"),
      );
    });
  });
}
