// Build 2205 (owner report 2026-12-17): an IPv6 config
// does not open/connect while IPv4 is fine. Locks: an
// IPv6-literal endpoint parses, dials (Concord core IPv6
// forced on even with ipv6Route OFF — routed IPv6 stays
// capture-and-drop/blackholed), and the Xray outbound +
// resolver forms carry the literal correctly.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

import 'package:firefox_vpn/xray/concord_config.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

Profile _v6() => Profile(
  id: 'v6',
  name: 'v6',
  protocol: Protocol.vless,
  address: '2001:db8::10',
  port: 443,
  uuidOrPassword: '6a4f3bc1-2c44-4a43-a5a3-3f1a2b0e6a11',
);

void main() {
  test('IPv6-literal link parses to the bare address', () {
    final profiles = parseLinks(
      'vless://6a4f3bc1-2c44-4a43-a5a3-3f1a2b0e6a11@'
      '[2001:db8::10]:443?security=tls&sni=example.test#v6',
    );
    expect(profiles, hasLength(1));
    expect(profiles.single.address, '2001:db8::10');
    expect(profiles.single.port, 443);
  });

  test('Concord: IPv6 endpoint forces core IPv6 on, '
      'ipv6Route off notwithstanding', () {
    final doc = loadYaml(buildConcordConfig(_v6(), ipv6: false)) as YamlMap;
    expect(doc['ipv6'], isTrue);
    expect((doc['dns'] as YamlMap)['ipv6'], isTrue);
    final proxy = (doc['proxies'] as YamlList).single as YamlMap;
    expect(proxy['server'], '2001:db8::10');
    final overlay = buildConcordOverlay(
      ipv6: false,
      endpointAddress: '2001:db8::10',
    );
    expect(overlay['ipv6'], isTrue);
    expect((overlay['dns'] as Map)['ipv6'], isTrue);
  });

  test('Concord: IPv4 endpoint keeps ipv6Route choice', () {
    final p = _v6()..address = '203.0.113.7';
    final doc = loadYaml(buildConcordConfig(p, ipv6: false)) as YamlMap;
    expect(doc['ipv6'], isFalse);
    final overlay = buildConcordOverlay(
      ipv6: false,
      endpointAddress: '203.0.113.7',
    );
    expect(overlay['ipv6'], isFalse);
    expect(concordEndpointIsIpv6('[2001:db8::10]'), isTrue);
    expect(concordEndpointIsIpv6('example.test'), isFalse);
  });

  test('Xray: IPv6 endpoint outbound unchanged; ::/0 '
      'blackhole matches proxy inbounds only', () {
    final s = XraySettings()..ipv6Route = false;
    final cfg =
        jsonDecode(buildTunnelConfig(_v6(), s)) as Map<String, dynamic>;
    final outbounds = (cfg['outbounds'] as List).cast<Map>();
    final proxy = outbounds.firstWhere((o) => o['tag'] == 'proxy');
    final vnext = ((proxy['settings'] as Map)['vnext'] as List).first as Map;
    expect(vnext['address'], '2001:db8::10');
    final rules = ((cfg['routing'] as Map)['rules'] as List).cast<Map>();
    final blackhole = rules.where(
      (r) => (r['ip'] as List?)?.contains('::/0') ?? false,
    );
    expect(blackhole, hasLength(1));
    expect(blackhole.single['inboundTag'], contains('socks'));
    expect(blackhole.single['outboundTag'], 'block');
  });

  test('IPv6-literal resolver forms are bracketed', () {
    expect(
      resolverUnderTransport('2001:4860:4860::8888', 'tcp'),
      'tcp://[2001:4860:4860::8888]',
    );
    expect(
      resolverUnderTransport('2001:4860:4860::8888', 'doq'),
      'quic+local://[2001:4860:4860::8888]',
    );
  });

  test('Concord home and Dart config dir agree '
      '(noBackupFilesDir)', () {
    final kt = File(
      'android/app/src/main/kotlin/com/ralysnd/ember/ConcordCore.kt',
    ).readAsStringSync();
    expect(kt, contains('File(context.noBackupFilesDir, "concord")'));
    expect(kt, isNot(contains('File(context.filesDir, "concord")')));
    expect(kt, isNot(contains('File(appCtx.filesDir, "concord")')));
  });
}
