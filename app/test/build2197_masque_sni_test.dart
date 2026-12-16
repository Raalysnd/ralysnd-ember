// Build 2197 (owner order 2026-12-16): MASQUE never
// connected because the native path never set
// AETHER_MASQUE_SNI and the core default
// www.cloudflare.com is filtered in Iran. Locks: SNI
// always written, tested-SNI probe + rotation +
// per-network memory, settings SNI wired to the native
// options, UI shows tested SNI + ping. Device verdict
// is the owner's.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/aether/aether_platform.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _read(String rel) => File(rel).readAsStringSync();
const _kt = 'android/app/src/main/kotlin/com/ralysnd/ember';

void main() {
  test('AETHER_MASQUE_SNI always written, never the filtered default', () {
    final kt = _read('$_kt/AetherCore.kt');
    expect(kt, contains('env["AETHER_MASQUE_SNI"] ='));
    expect(kt, contains('MasqueSni.validSni(o.sni)'));
    expect(kt, contains('const val DEFAULT = "chatgpt.com"'));
    // cloudflare stays only as last candidate
    final cand = kt.substring(kt.indexOf('val CANDIDATES'));
    expect(
      cand.indexOf('chatgpt.com'),
      lessThan(cand.indexOf('www.cloudflare.com')),
    );
  });

  test('SNI probe, rotation and per-network memory exist', () {
    final kt = _read('$_kt/AetherCore.kt');
    expect(kt, contains('object MasqueSni'));
    expect(kt, contains('fun probe(sni: String'));
    expect(kt, contains('SNIHostName(sni)'));
    expect(kt, contains('MasqueSni.order(context, options.sni)'));
    expect(kt, contains('MasqueSni.remember(context, sni)'));
    expect(kt, contains('MasqueSni.forget(context)'));
    expect(kt, contains('"sni" to sni'));
    expect(kt, contains('"sniPingMs" to sniProbe.pingMs'));
  });

  test('settings SNI reaches native options', () {
    expect(WarpProfile().masqueSni, 'chatgpt.com');
    final o = const AetherOptions(sni: 'chatgpt.com');
    expect(o.toMap('masque')['sni'], 'chatgpt.com');
    expect(AetherOptions.fromJson(o.toJson()).sni, 'chatgpt.com');
    final m = _read('$_kt/MainActivity.kt');
    expect('sni = call.argument<String>("sni")'.allMatches(m).length, 2);
  });

  test('identity env paths match registration (diagnosis fix)', () {
    final kt = _read('$_kt/AetherCore.kt');
    expect(kt, contains('env["AETHER_CONFIG"] = File(dir, "tunnel.toml")'));
    expect(kt, contains('env["AETHER_MASQUE_CONFIG"]'));
    expect(kt, contains('"tunnel-masque.toml").absolutePath'));
    expect(kt, contains('env["AETHER_WG_CONFIG"]'));
    expect(kt, contains('env["AETHER_REPROVISION"] = "0"'));
    expect(kt, contains('migrateLegacyIdentity(dir)'));
    expect(
      kt,
      isNot(contains('env["AETHER_CONFIG"] = File(dir, "aether.toml")')),
    );
  });

  test('warp ladder members are real protocol names', () {
    final dart = _read('lib/cloudflare/warp_ladder.dart');
    expect(dart, contains("{'masque', 'wg', 'gool'}"));
    expect(dart, isNot(contains("return ['wireguard']")));
  });

  test('UI shows tested SNI + ping', () {
    final c = _read('lib/aether/aether_controller.dart');
    expect(c, contains('masqueSniUsed'));
    expect(c, contains('masqueSniPingMs'));
    final ui = _read('lib/ui/ember/aether_pages.dart');
    expect(ui, contains("'SNI'"));
    expect(ui, contains('masqueSniPingMs'));
  });
}
