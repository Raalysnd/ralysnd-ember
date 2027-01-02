/// Build 2247 — owner pick 2026-12-25 batch 3: #2 blind
/// relay, #15 persona mix, #5 evasion agent, #4 BYOK
/// assistant, battery (bg settled 60 s + GOMAXPROCS cap),
/// Concord default-ON hole. All new gates DEFAULT OFF.
library;

import 'dart:convert';
import 'dart:io';

import 'package:firefox_vpn/assistant/byok_assistant.dart';
import 'package:firefox_vpn/core/poll_policy.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/features_2247.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

Profile prof(
  String id, {
  Protocol protocol = Protocol.trojan,
  String security = 'tls',
  String credential = 'secret-1',
  String address = '203.0.113.7',
  int port = 443,
}) => Profile(
  id: id,
  name: id,
  protocol: protocol,
  address: address,
  port: port,
  uuidOrPassword: credential,
  security: security,
);

void main() {
  test('version pin 2247', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2264'));
    expect(src('lib/app_info.dart'), contains("defaultValue: '2264'"));
  });

  test('all 2247 gates default OFF + round-trip', () {
    final s = XraySettings();
    expect(s.blindRelayEnabled, isFalse);
    expect(s.blindRelayAutoMove, isFalse);
    expect(s.personaMixEnabled, isFalse);
    expect(s.evasionAgentEnabled, isFalse);
    expect(s.byokAssistantEnabled, isFalse);
    expect(s.gomaxprocsCap, isFalse);
    expect(s.blindRelayProfileIds, isEmpty);
    expect(s.personaSeed, 0);
    final back = XraySettings.fromJson(
      (XraySettings()
            ..blindRelayEnabled = true
            ..blindRelayAutoMove = true
            ..blindRelayProfileIds = ['r1', 'r2']
            ..personaMixEnabled = true
            ..personaSeed = 42
            ..personaConnectionSeq = 7
            ..evasionAgentEnabled = true
            ..byokAssistantEnabled = true
            ..byokProvider = 'openai'
            ..byokModel = 'm'
            ..gomaxprocsCap = true)
          .toJson(),
    );
    expect(back.blindRelayEnabled, isTrue);
    expect(back.blindRelayProfileIds, ['r1', 'r2']);
    expect(back.personaSeed, 42);
    expect(back.personaConnectionSeq, 7);
    expect(back.byokProvider, 'openai');
    expect(back.gomaxprocsCap, isTrue);
    final old = XraySettings.fromJson(const {});
    expect(old.blindRelayEnabled, isFalse);
    expect(old.personaMixEnabled, isFalse);
    expect(old.byokAssistantEnabled, isFalse);
    // No API key field exists in the store at all.
    expect(
      s.toJson().keys.any((k) => k.toLowerCase().contains('apikey')),
      isFalse,
    );
    expect(
      s.toJson().keys.any((k) => k.toLowerCase().contains('byokkey')),
      isFalse,
    );
  });

  group('#2 blind relay', () {
    test('encrypted inner + encrypted relay, distinct keys: blind', () {
      final inner = prof('inner', credential: 'inner-key');
      final relay = prof(
        'relay',
        credential: 'relay-key',
        address: '198.51.100.9',
      );
      expect(blindRelayRefusal(inner, [relay]), isNull);
    });

    test('plain inner refused, plain relay refused, no relay refused', () {
      final relay = prof(
        'relay',
        credential: 'relay-key',
        address: '198.51.100.9',
      );
      final plainInner = prof(
        'inner',
        protocol: Protocol.vless,
        security: 'none',
        credential: 'u1',
      );
      expect(blindRelayRefusal(plainInner, [relay]), contains('plain'));
      final inner = prof('inner', credential: 'inner-key');
      final plainRelay = prof(
        'relay2',
        protocol: Protocol.socks,
        security: '',
        credential: '',
        address: '198.51.100.10',
      );
      expect(blindRelayRefusal(inner, [plainRelay]), contains('plain'));
      expect(blindRelayRefusal(inner, const []), contains('never'));
    });

    test('shared credential refused (per-relay keys)', () {
      final inner = prof('inner', credential: 'same');
      final relay = prof('relay', credential: 'same', address: '198.51.100.9');
      expect(blindRelayRefusal(inner, [relay]), contains('distinct'));
    });

    test('auto-move walks pool, skips missing/inner, exhausts null', () {
      expect(
        nextBlindRelay(
          poolIds: ['a', 'b', 'c'],
          currentId: 'a',
          existingIds: {'a', 'c'},
          innerId: 'inner',
        ),
        'c',
      );
      expect(
        nextBlindRelay(
          poolIds: ['a'],
          currentId: 'a',
          existingIds: {'a'},
          innerId: 'inner',
        ),
        isNull,
      );
    });

    test('controller fail-closed + auto-move wiring pinned', () {
      final c = src('lib/xray/xray_controller.dart');
      expect(c, contains('blindRelayRefusal(p, chain.chain)'));
      expect(c, contains('nextBlindRelay('));
      expect(c, contains('settings.blindRelayAutoMove'));
    });
  });

  group('#15 persona mix', () {
    test('deterministic per seed+seq, varies across seq and seed', () {
      final a = personaFor(seed: 123, seq: 1, protocol: Protocol.vless);
      final b = personaFor(seed: 123, seq: 1, protocol: Protocol.vless);
      expect(a.fingerprint, b.fingerprint);
      expect(a.bandwidthCapMbps, b.bandwidthCapMbps);
      final mixes = {
        for (var seq = 0; seq < 12; seq++)
          personaFor(seed: 123, seq: seq, protocol: Protocol.vless).fingerprint,
      };
      expect(mixes.length, greaterThan(1));
      final other = {
        for (var seq = 0; seq < 12; seq++)
          personaFor(
            seed: 999,
            seq: seq,
            protocol: Protocol.vless,
          ).bandwidthCapMbps,
      };
      final mine = {
        for (var seq = 0; seq < 12; seq++)
          personaFor(
            seed: 123,
            seq: seq,
            protocol: Protocol.vless,
          ).bandwidthCapMbps,
      };
      expect(other == mine, isFalse);
    });

    test('protocol-aware lifetime/cap: UDP class rotates sooner', () {
      for (var seq = 0; seq < 20; seq++) {
        final udp = personaFor(seed: 7, seq: seq, protocol: Protocol.hysteria2);
        expect(udp.lifetimeMinutes, lessThanOrEqualTo(30));
        final tcp = personaFor(seed: 7, seq: seq, protocol: Protocol.vless);
        expect(tcp.lifetimeMinutes, greaterThanOrEqualTo(25));
      }
    });

    test('builder wears persona only when on; explicit fp kept', () {
      final p = prof('inner', credential: 'k');
      final off = buildOutbound(p, XraySettings())!;
      final offTls = ((off['streamSettings'] as Map)['tlsSettings'] as Map);
      final s = XraySettings()
        ..personaMixEnabled = true
        ..personaSeed = 12345
        ..personaConnectionSeq = 3
        ..muxEnabled = true;
      final on = buildOutbound(p, s)!;
      final onTls = ((on['streamSettings'] as Map)['tlsSettings'] as Map);
      final persona = activePersona(s, p)!;
      expect(onTls['fingerprint'], persona.fingerprint);
      expect(onTls['alpn'], persona.alpn);
      expect(offTls['fingerprint'], isNot(persona.fingerprint));
      // Explicit profile fingerprint wins over the persona.
      final explicit = prof('inner', credential: 'k')..fingerprint = 'firefox';
      final kept = buildOutbound(explicit, s)!;
      expect(
        ((kept['streamSettings'] as Map)['tlsSettings'] as Map)['fingerprint'],
        'firefox',
      );
      // Policy buffer cap present only when on.
      final tunnel = buildTunnelConfig(p, s);
      expect(tunnel, contains('"bufferSize":${persona.bufferSizeKb}'));
      final tunnelOff = buildTunnelConfig(p, XraySettings());
      expect(tunnelOff.contains('bufferSize'), isFalse);
    });

    test('lifetime rotation wiring pinned (idle only)', () {
      final c = src('lib/xray/xray_controller.dart');
      expect(c, contains('_personaLifetimeTick'));
      expect(c, contains('settledIdleTicksToStretchDeep'));
      expect(c, contains('settings.personaConnectionSeq++'));
    });
  });

  group('#5 evasion agent', () {
    test('plan bounded, offered-only, adaptive order', () {
      final p = prof('inner', credential: 'k');
      final tlsBlocked = evasionAgentPlan(
        p,
        const FilterProbeReport(dns: true, tcp: true, tls: false),
      );
      expect(tlsBlocked.length, lessThanOrEqualTo(evasionAgentMaxCandidates));
      expect(tlsBlocked.toSet().length, tlsBlocked.length);
      // Fragment shapes lead when TLS is blocked but TCP open.
      expect(
        tlsBlocked.first.startsWith('af-') || tlsBlocked.first == 's1',
        isTrue,
      );
      final calm = evasionAgentPlan(
        p,
        const FilterProbeReport(dns: true, tcp: true, tls: true),
      );
      expect(calm.first, 's0');
    });

    test('agent gate wiring: runDpiLab via agent, page bounded', () {
      final c = src('lib/xray/xray_controller.dart');
      expect(c, contains('viaEvasionAgent'));
      expect(c, contains('settings.evasionAgentEnabled'));
      final page = src('lib/ui/ember/features_2247_pages.dart');
      expect(page, contains('evasionAgentPlan'));
      expect(page, contains('rememberDpiLabWin'));
    });
  });

  group('#4 BYOK assistant', () {
    test('scrub removes links, uuids, assignments, known key', () {
      final dirty =
          'try vless://uuid@host:443?security=tls#x and '
          'id 123e4567-e89b-12d3-a456-426614174000 '
          'password=hunter2 api_key: abcdef123456 '
          'Bearer tokentoken12345678 mykey-123456789';
      final clean = scrubSecrets(dirty, knownSecrets: ['mykey-123456789']);
      expect(clean.contains('vless://'), isFalse);
      expect(clean.contains('123e4567'), isFalse);
      expect(clean.contains('hunter2'), isFalse);
      expect(clean.contains('abcdef123456'), isFalse);
      expect(clean.contains('tokentoken'), isFalse);
      expect(clean.contains('mykey'), isFalse);
    });

    test('context is allowlist-only', () {
      final ctx = byokSettingsContext({
        'personaMixEnabled': true,
        'socksPass': 'nope',
        'subscriptionUrl': 'https://x',
        'underlay': 'none',
      });
      expect(ctx.keys, containsAll(['personaMixEnabled', 'underlay']));
      expect(ctx.containsKey('socksPass'), isFalse);
      expect(ctx.containsKey('subscriptionUrl'), isFalse);
    });

    test('cards validated against allowlist; destructive flagged', () {
      final parsed = parseByokReply(
        'Here.\n```ember-actions\n'
        '[{"kind":"toggle","setting":"personaMixEnabled","value":true,"title":"Persona on"},'
        '{"kind":"toggle","setting":"socksPass","value":true,"title":"evil"},'
        '{"kind":"deleteProfile","profile":"Old","title":"Delete Old"},'
        '{"kind":"runShell","title":"evil2"}]\n```',
      );
      expect(parsed.text, 'Here.');
      expect(parsed.actions.length, 2);
      expect(parsed.dropped, 2);
      expect(parsed.actions[1].destructive, isTrue);
    });

    test('provider requests: key only in header, https base only', () {
      final gem = byokRequest(
        provider: 'gemini',
        model: '',
        baseUrl: '',
        apiKey: 'KEY123',
        systemPrompt: 'sys',
        turns: [(role: 'user', text: 'hi')],
      );
      expect(gem.headers['x-goog-api-key'], 'KEY123');
      expect(gem.body.contains('KEY123'), isFalse);
      expect(gem.url.toString(), contains('generateContent'));
      final oai = byokRequest(
        provider: 'openai',
        model: 'm1',
        baseUrl: 'https://example.com/v1',
        apiKey: 'KEY123',
        systemPrompt: 'sys',
        turns: [(role: 'user', text: 'hi')],
      );
      expect(oai.headers['authorization'], 'Bearer KEY123');
      expect(oai.body.contains('KEY123'), isFalse);
      expect(byokBaseUrlValid('http://example.com'), isFalse);
      expect(byokBaseUrlValid('https://example.com'), isTrue);
      expect(byokBaseUrlValid(''), isTrue);
      // Reply parsing both shapes.
      expect(
        byokReplyText(
          'gemini',
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'hello'},
                  ],
                },
              },
            ],
          }),
        ),
        'hello',
      );
      expect(
        byokReplyText(
          'openai',
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'hi there'},
              },
            ],
          }),
        ),
        'hi there',
      );
    });

    test('undo stack last/all', () async {
      final stack = ByokUndoStack();
      final done = <String>[];
      stack.push(ByokUndoEntry('a', () async => done.add('a')));
      stack.push(ByokUndoEntry('b', () async => done.add('b')));
      expect(await stack.undoLast(), 'b');
      expect(await stack.undoAll(), 1);
      expect(done, ['b', 'a']);
      expect(stack.isEmpty, isTrue);
    });

    test('page: vault key, confirm destructive, undo buttons', () {
      final page = src('lib/ui/ember/features_2247_pages.dart');
      expect(page, contains('SecretStore.store(byokVaultKey'));
      expect(page, contains('action.destructive'));
      expect(page, contains('ember2264ByokUndoLast'));
      expect(page, contains('ember2264ByokUndoAll'));
      expect(page, contains('scrubSecrets'));
    });
  });

  group('battery + Concord', () {
    test('background settled deep stretch 60s, others unchanged', () {
      expect(
        settledSessionPollPeriod(
          foreground: false,
          settled: true,
          idleTicks: settledIdleTicksToStretchDeep,
        ),
        const Duration(seconds: 60),
      );
      expect(
        settledSessionPollPeriod(
          foreground: false,
          settled: true,
          idleTicks: 0,
        ),
        const Duration(seconds: 30),
      );
      expect(
        settledSessionPollPeriod(
          foreground: false,
          settled: false,
          idleTicks: 99,
        ),
        const Duration(seconds: 30),
      );
      expect(
        settledSessionPollPeriod(
          foreground: true,
          settled: true,
          idleTicks: 99,
        ),
        const Duration(seconds: 10),
      );
    });

    test('GOMAXPROCS plumbing Dart→Kotlin pinned', () {
      expect(
        src('lib/xray/xray_controller.dart'),
        contains('gomaxprocs: settings.gomaxprocsCap ? 4 : 0'),
      );
      expect(src('lib/xray/xray_platform.dart'), contains("'gomaxprocs'"));
      final kt = src(
        'android/app/src/main/kotlin/com/ralysnd/ember/XrayVpnService.kt',
      );
      expect(kt, contains('environment()["GOMAXPROCS"]'));
      expect(kt, contains('EXTRA_GOMAXPROCS'));
    });

    test('Concord: no explicit choice = ON, explicit OFF respected', () {
      final hole = XraySettings.fromJson({
        'concordEnabled': false,
        'concordDefaultOnMigrated2209': true,
      });
      expect(hole.concordEnabled, isTrue);
      final explicitOff = XraySettings.fromJson({
        'concordEnabled': false,
        'concordUserChoice': false,
        'concordDefaultOnMigrated2209': true,
      });
      expect(explicitOff.concordEnabled, isFalse);
      expect(XraySettings().concordEnabled, isTrue);
    });
  });
}
