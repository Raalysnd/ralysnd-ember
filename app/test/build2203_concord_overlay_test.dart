// Build 2203 (owner report 2202): Concord config.apply
// takes listeners/DNS/MITM/TUN from the overlay only;
// the profile contributes proxies+rules. Without the
// overlay mixed-port was dropped, no listener opened,
// and the start died as a generic 'stopped while
// starting'. Locks: overlay shape, wiring through
// platform/channel/Kotlin, fatal-warning codes only,
// step/code diagnostics in the problem reason.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/concord_config.dart';

String _read(String rel) => File(rel).readAsStringSync();

void main() {
  group('overlay', () {
    test('carries listener, DNS, MITM off, TUN off; no rules', () {
      final o = buildConcordOverlay();
      expect(o['mixed-port'], concordListenPort);
      expect(o['allow-lan'], isFalse);
      expect(o['bind-address'], '127.0.0.1');
      expect(o['mode'], 'rule');
      expect(o['log-level'], 'warning');
      expect((o['mitm'] as Map)['enable'], isFalse);
      expect((o['tun'] as Map)['enable'], isFalse);
      final dns = o['dns'] as Map;
      expect(dns['enable'], isTrue);
      expect(dns['enhanced-mode'], 'redir-host');
      expect(dns['default-nameserver'], ['1.1.1.1']);
      expect(
        (dns['nameserver'] as List).single,
        'https://cloudflare-dns.com/dns-query#ember',
      );
      // Overlay rules would be prepended — never emit.
      expect(o.containsKey('rules'), isFalse);
      expect(o.containsKey('proxies'), isFalse);
    });

    test('log level capped, user resolvers pinned', () {
      final o = buildConcordOverlay(
        logLevel: 'debug',
        dnsServers: ['https://dns.example/dns-query'],
        localDns: '9.9.9.9',
        ipv6: true,
      );
      expect(o['log-level'], 'warning');
      expect(o['ipv6'], isTrue);
      final dns = o['dns'] as Map;
      expect(dns['default-nameserver'], ['9.9.9.9']);
      expect(
        (dns['nameserver'] as List).single,
        'https://dns.example/dns-query#ember',
      );
    });
  });

  group('wiring', () {
    test('controller passes overlay, platform sends it', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains('overlay: buildConcordOverlay('));
      final p = _read('lib/xray/sidecar_platform.dart');
      expect(p, contains("'overlay': overlay"));
      expect(p, contains('final String step;'));
      expect(p, contains('final String code;'));
    });

    test('channel and Kotlin apply the overlay', () {
      final m = _read(
        'android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt',
      );
      expect(m, contains('call.argument<Map<*, *>>("overlay")'));
      final k = _read(
        'android/app/src/main/kotlin/com/ralysnd/ember/ConcordCore.kt',
      );
      expect(k, contains('applyParams.put("overlay", overlay)'));
      expect(k, contains('"step" to step'));
      expect(k, contains('"code" to code'));
      expect(k, contains('listener-not-open'));
      // Only fatal warning codes fail the start.
      expect(k, contains('"proxy_quarantined"'));
      expect(k, isNot(contains('level != "info"')));
    });

    test('problem reason names step and code', () {
      final c = _read('lib/xray/xray_controller.dart');
      expect(c, contains("'the sidecar stopped while starting'"));
      expect(c, contains("at \$step"));
      expect(c, contains('(\$code)'));
    });
  });
}
