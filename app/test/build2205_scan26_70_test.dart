/// Build 2205 scans 26 + 70.
///
/// 26: hidden shell tabs no longer rebuild on every 2 s
/// engine poll (EmberPollBuilder, the lane-C cache as a
/// drop-in for Settings/Accounts/engine views), and the
/// controller's grouped profile index replaces the
/// O(subs x profiles) rescans — invalidated by the store
/// list itself, so no mutation site can forget.
/// 70: Concord's profile YAML and apply overlay derive
/// their globals/DNS from one plan and cannot drift.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/xray/concord_config.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

Profile _p(String id, {String sub = ''}) => Profile(
  id: id,
  protocol: Protocol.vless,
  name: id,
  address: 'node.example.com',
  port: 443,
  uuidOrPassword: '11111111-1111-1111-1111-111111111111',
)..subscriptionId = sub;

Subscription _sub(String id) =>
    Subscription(id: id, name: id, url: 'https://example.com/$id');

void main() {
  group('scan 26 EmberPollBuilder', () {
    testWidgets('hidden tab does not rebuild on notify; '
        'becoming visible rebuilds fresh', (tester) async {
      final notifier = ChangeNotifier();
      addTearDown(notifier.dispose);
      var builds = 0;
      var value = 0;
      Widget tree(bool enabled) => MaterialApp(
        home: TickerMode(
          enabled: enabled,
          child: EmberPollBuilder(
            listenable: notifier,
            builder: (context, _) {
              builds++;
              return Text('$value', textDirection: TextDirection.ltr);
            },
          ),
        ),
      );

      // First build while hidden (IndexedStack builds every
      // tab once): builds, then caches.
      await tester.pumpWidget(tree(false));
      expect(builds, 1);
      expect(find.text('0'), findsOneWidget);

      // Poll ticks while hidden: no rebuild, stale text held.
      value = 1;
      notifier.notifyListeners();
      await tester.pump();
      value = 2;
      notifier.notifyListeners();
      await tester.pump();
      expect(builds, 1, reason: 'hidden tab rebuilt on a poll tick');
      expect(find.text('0'), findsOneWidget);

      // Becoming visible rebuilds with the latest state.
      await tester.pumpWidget(tree(true));
      expect(builds, 2);
      expect(find.text('2'), findsOneWidget);

      // Visible: exactly ListenableBuilder behaviour.
      value = 3;
      notifier.notifyListeners();
      await tester.pump();
      expect(builds, 3);
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('no TickerMode ancestor: always rebuilds', (tester) async {
      final notifier = ChangeNotifier();
      addTearDown(notifier.dispose);
      var builds = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: EmberPollBuilder(
            listenable: notifier,
            builder: (context, _) {
              builds++;
              return const SizedBox();
            },
          ),
        ),
      );
      notifier.notifyListeners();
      await tester.pump();
      expect(builds, 2);
    });
  });

  group('scan 26 grouped profile index', () {
    test('groups, counts, loose and selected come from the index', () {
      final c = XrayController();
      addTearDown(c.dispose);
      final s1 = _sub('s1');
      final s2 = _sub('s2');
      c.profiles = [
        _p('a', sub: 's1'),
        _p('b', sub: 's2'),
        _p('c', sub: 's1'),
        _p('d'),
      ];
      expect(c.profilesOf(s1).map((p) => p.id), ['a', 'c']);
      expect(c.profileCountOf(s1), 2);
      expect(c.profileCountOf(s2), 1);
      expect(c.profileCountOf(_sub('nope')), 0);
      expect(c.looseProfiles.map((p) => p.id), ['d']);
      expect(c.groupedProfiles['s1']!.map((p) => p.id), ['a', 'c']);
      expect(c.groupedLooseProfiles.map((p) => p.id), ['d']);
      c.selectedProfileId = 'c';
      expect(c.selected?.id, 'c');
      c.selectedProfileId = 'missing';
      expect(c.selected?.id, 'a', reason: 'falls back to first');
    });

    test('every store mutation invalidates the index', () {
      final c = XrayController();
      addTearDown(c.dispose);
      final s1 = _sub('s1');
      c.profiles.add(_p('a', sub: 's1'));
      expect(c.profileCountOf(s1), 1);

      c.profiles.addAll([_p('b', sub: 's1'), _p('c')]);
      expect(c.profileCountOf(s1), 2);
      expect(c.looseProfiles, hasLength(1));

      c.profiles.removeWhere((p) => p.id == 'a');
      expect(c.profilesOf(s1).map((p) => p.id), ['b']);

      // Index assignment (a same-length swap must not go stale).
      c.profiles[0] = _p('z', sub: 's1');
      expect(c.profilesOf(s1).map((p) => p.id), ['z']);
      c.selectedProfileId = 'z';
      expect(c.selected?.id, 'z');

      // Sort reorders the group.
      c.profiles.add(_p('y', sub: 's1'));
      c.profiles.sort((a, b) => b.id.compareTo(a.id));
      expect(c.profilesOf(s1).map((p) => p.id), ['z', 'y']);

      // Wholesale assignment, including to empty.
      c.profiles = [_p('only')];
      expect(c.profileCountOf(s1), 0);
      expect(c.looseProfiles.map((p) => p.id), ['only']);
      c.profiles = [];
      expect(c.selected, isNull);
      expect(c.groupedProfiles, isEmpty);
    });

    test('returned groups are copies; index lists unmodifiable', () {
      final c = XrayController();
      addTearDown(c.dispose);
      final s1 = _sub('s1');
      c.profiles = [_p('a', sub: 's1'), _p('b', sub: 's1')];
      final copy = c.profilesOf(s1)..removeAt(0);
      expect(copy, hasLength(1));
      expect(c.profileCountOf(s1), 2, reason: 'index untouched by caller');
      expect(
        () => c.groupedProfiles['s1']!.add(_p('x', sub: 's1')),
        throwsUnsupportedError,
      );
    });
  });

  group('scan 70 Concord globals single-sourced', () {
    test('YAML and overlay carry identical DNS/globals', () {
      final profile = _p('a')..address = '2001:db8::1';
      final yaml = buildConcordConfig(
        profile,
        logLevel: 'debug',
        dnsServers: const ['https://dns.example/dns-query', 'tcp://9.9.9.9'],
        localDns: '192.168.1.1',
      );
      final overlay = buildConcordOverlay(
        logLevel: 'debug',
        dnsServers: const ['https://dns.example/dns-query', 'tcp://9.9.9.9'],
        localDns: '192.168.1.1',
        endpointAddress: '2001:db8::1',
      );
      // IPv6-literal endpoint forces core IPv6 in both.
      expect(yaml, contains('ipv6: true'));
      expect(overlay['ipv6'], isTrue);
      expect(yaml, contains('log-level: "warning"'));
      expect(overlay['log-level'], 'warning');
      final dns = overlay['dns'] as Map;
      expect(dns['nameserver'], [
        'https://dns.example/dns-query#ember',
        'tcp://9.9.9.9#ember',
      ]);
      expect(dns['default-nameserver'], ['192.168.1.1']);
      expect(dns['proxy-server-nameserver'], ['192.168.1.1']);
      for (final n in dns['nameserver'] as List) {
        expect(yaml, contains('"$n"'));
      }
      expect(yaml, contains('default-nameserver: ["192.168.1.1"]'));
      expect(yaml, contains('- "192.168.1.1"'));
    });

    test('empty resolvers and non-IP localDns fall back identically', () {
      final yaml = buildConcordConfig(_p('a'), localDns: 'dns.example');
      final overlay = buildConcordOverlay(localDns: 'dns.example');
      final dns = overlay['dns'] as Map;
      expect(dns['nameserver'], ['https://cloudflare-dns.com/dns-query#ember']);
      expect(dns['default-nameserver'], ['1.1.1.1']);
      expect(yaml, contains('https://cloudflare-dns.com/dns-query#ember'));
      expect(yaml, contains('default-nameserver: ["1.1.1.1"]'));
      expect(yaml, contains('ipv6: false'));
      expect(overlay['ipv6'], isFalse);
    });
  });
}
