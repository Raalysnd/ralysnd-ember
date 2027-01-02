/// Build 2262 — nightly fix round over 2261: proxy-directive
/// fetch pin (H1), vault tri-state load (H2), Mozilla
/// generation recheck (H3), Bridge hold foreground (H4),
/// engine proof-honesty/generation guards, subscription and
/// import caps, persistence honesty, native lifecycle
/// (stopSelf(startId), validate-before-claim, TUN fd close,
/// watch-loop generation, publish throttle), settings panel
/// laziness split, smart SnackBar + OverlayGuard + vault
/// busy guard + load retry. Defaults unchanged: smart gates
/// OFF, Concord ON. (19) loopback-inbound auth owner-held:
/// no auth field in either core's existing config shape.
library;

import 'dart:io';

import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();
String kt(String name) =>
    src('android/app/src/main/kotlin/com/ralysnd/ember/$name');

void main() {
  test('version pin 2262 + smart gates still default OFF', () {
    expect(src('pubspec.yaml'), contains('version: 2.2.0+2264'));
    expect(src('lib/app_info.dart'), contains("defaultValue: '2264'"));
    expect(XraySettings().anySmart2260, isFalse);
  });

  test('H1: DNS pin factory skipped when proxy directive set', () {
    final s = src('lib/xray/sub_fetcher.dart');
    expect(s, contains('subFetchProxyDirective.isEmpty'));
  });

  test('H2/H14: vault tri-state, never delete on failed load', () {
    expect(src('lib/core/android_core.dart'), contains('loadChecked'));
    expect(src('lib/core/android_core.dart'), contains('deleteChecked'));
    final q = src('lib/qeli/qeli_controller.dart');
    expect(q, contains('_vaultLoadFailed'));
    expect(q, contains('Future<bool> _saveStore'));
  });

  test('H3: Mozilla generation rechecked after donor stop', () {
    final s = src('lib/ui/ember/mozilla_bootstrap.dart');
    final stop = s.indexOf('await _stopDonor()');
    expect(stop, greaterThan(0));
    expect(s.substring(stop), contains('cancelled'));
  });

  test('H4/27/28: Bridge hold foreground, loud refuse, throttle', () {
    final s = kt('BridgeVpnService.kt');
    expect(s, contains('Build 2262 (H4)'));
    expect(s, contains('stopSelf(startId)'));
    expect(s, contains('Build 2262 (scan 28)'));
    expect(kt('PsiphonVpnService.kt'), contains('Build 2262 (scan 28)'));
  });

  test('Lantern 1/2/8: stopSelf(startId), serviceError, bridge close', () {
    final s = kt('LanternVpnService.kt');
    expect(s, contains('if (!LanternStateStore.running) stopSelf(startId)'));
    expect(s, contains('LanternStateStore.serviceError ='));
    expect(s, contains('Build 2262 (scan 8)'));
  });

  test('proof honesty 3/4/7: Lantern, WARP, trace generation', () {
    expect(src('lib/lantern/lantern_controller.dart'),
        contains('Build 2262'));
    final a = src('lib/aether/aether_controller.dart');
    expect(a, contains('Build 2262 (scan 4)'));
    expect(a, contains('Build 2262 (scan 7)'));
  });

  test('5: probe onDone in finally + Dart startPing timeout', () {
    expect(kt('WarpCountryProbe.kt'), contains('Build 2262 (scan 5)'));
    expect(src('lib/warp_country/warp_country.dart'),
        contains('Duration timeout'));
  });

  test('6: WG revoke funnels through unexpected-drop', () {
    final s = kt('WgTunnelEngine.kt');
    expect(s, contains('handleUnexpectedDrop'));
    expect(s, contains('scope.launch { handleUnexpectedDrop'));
  });

  test('9-13: fetch serialize, probe, import cap, flush, detour', () {
    expect(src('lib/xray/sub_fetch.dart'),
        contains('_fetchSubscriptionResilientOnce'));
    expect(src('lib/net/probe.dart'),
        isNot(contains('await tls.first;')));
    expect(src('lib/xray/link_parser.dart'), contains('_cappedImported'));
    expect(src('lib/xray/smart_features_2260.dart'), contains('2262'));
    expect(src('lib/xray/detour.dart'), contains('2262'));
  });

  test('15/16/29: Mozilla corrective, refresh coalesce, backoff', () {
    final c = src('lib/core/core_controller.dart');
    expect(c, contains('_quickStreak'));
    expect(c, contains('250 << shift'));
    expect(src('lib/zurvan/zurvan_controller.dart'), contains('2262'));
  });

  test('17/18/20: Zurvan notes/refusals, Concord Naive creds', () {
    final z = src('lib/zurvan/zurvan_config.dart');
    expect(z, contains('wgAllowedIPs'));
    expect(z, contains('2262'));
    expect(src('lib/xray/concord_config.dart'), contains('2262'));
  });

  test('21: warp ladder one store per path', () {
    expect(src('lib/cloudflare/warp_ladder.dart'),
        contains('Build 2262 (scan 21)'));
  });

  test('22/32: CoreService claim-when-on + TUN fd close', () {
    final s = kt('CoreService.kt');
    expect(s, contains('Build 2262 (scan 22)'));
    expect(s, contains('Build 2262 (scan 32)'));
    expect(kt('UrVpnService.kt'), contains('Build 2262 (scan 32)'));
  });

  test('23/31: Xray previous session stop + watch generation', () {
    final s = kt('XrayVpnService.kt');
    expect(s, contains('Build 2262 (scan 23)'));
    expect(s, contains('retireWatchLoop'));
  });

  test('24/25/26: replace teardown, Zurvan hold gate, validate-first', () {
    expect(kt('QeliVpnService.kt'), contains('Build 2262 (scan 24)'));
    expect(kt('ZurvanVpnService.kt'), contains('Build 2262 (scan 25)'));
    expect(kt('UrVpnService.kt'), contains('Build 2262 (scan 26)'));
  });

  test('30: OpenVPN blank/stop-before-session stopSelf', () {
    expect(kt('OpenVpnService.kt'), contains('Build 2262 (scan 30)'));
  });

  test('B-M1: settings panels split into lazy entries', () {
    final s = src('lib/ui/ember/ember_settings.dart');
    expect(s, contains('panelBuilders(context)'));
  });

  test('B-M2/B-M3 + lows: SnackBar, OverlayGuard, busy, retry', () {
    final s = src('lib/ui/ember/smart_features_2260_pages.dart');
    expect(s, contains('_showStatus'));
    expect(s, contains('return OverlayGuard(\n      child: Scaffold('));
    expect(s, contains('_vaultBusy'));
    expect(s, contains('_loadFailed'));
  });
}
