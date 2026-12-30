// Build 2198 audit-fix lane A — Lantern + Mozilla.
//
// Regression locks for the 2197 full-audit Lantern/Mozilla
// findings, under the owner guard (2026-12-16): Lantern
// works on the owner's phone, so the working connect path
// is locked as-is (silence still registers a private
// server, IPv6 callback defaults on, no mid-session TUN
// restart) and only genuine improvements land.
import 'dart:io';

import 'package:firefox_vpn/lantern/lantern_platform.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String rel) => File(rel).readAsStringSync();

void main() {
  final lanternKt = read(
    'android/app/src/main/kotlin/com/ralysnd/ember/LanternVpnService.kt',
  );
  final coreKt = read(
    'android/app/src/main/kotlin/com/ralysnd/ember/CoreService.kt',
  );
  final bridge = read(
    'android/lantern-plugin-src/com/ralysnd/ember/lanternplugin/'
    'LanternEngine.java',
  );
  final controller = read('lib/lantern/lantern_controller.dart');
  final settings = read('lib/ui/ember/ember_settings.dart');
  final bootstrap = read('lib/ui/ember/mozilla_bootstrap.dart');
  final ci = read('../.github/workflows/android.yml');

  group('H1 — Lantern actions run while connected', () {
    test('status poll has its own executor', () {
      expect(lanternKt, contains('statusWorker'));
      expect(lanternKt, contains('statusWorker.execute'));
      // The poll loop must not occupy the control worker.
      expect(
        lanternKt,
        isNot(contains('private fun watchStatus() {\n        worker.execute')),
      );
    });
    test('queued switch cannot resurrect a stopped session', () {
      expect(
        lanternKt,
        contains('stopping.get() || !LanternStateStore.running'),
      );
    });
  });

  group('H4 — Lantern IPv6/MTU/DNS', () {
    test('controller carries tunnelIpv6, default on (owner guard)', () {
      expect(controller, contains('bool Function() tunnelIpv6 = () => true'));
      expect(controller, contains('ipv6: tunnelIpv6()'));
    });
    test('bridge: core MTU/DNS win (2232), IPv6 off blackholes', () {
      // Build 2232 re-point: 2198's user-MTU/DNS override
      // was the last Ember-only delta vs the official
      // client and the LML donor on the TUN path, with no
      // clean Lantern verdict since. Core values win;
      // user values are only the fallback.
      expect(bridge, contains('int coreMtu = options.getMTU();'));
      expect(bridge, contains('.setMtu(tunMtu)'));
      expect(bridge, contains('options.getDNSServerAddress()'));
      expect(bridge, contains('builder.addDnsServer(tunDns)'));
      expect(bridge, isNot(contains('builder.addDnsServer(this.dns)')));
      expect(bridge, contains('fd00:6e64:6f63::1'));
    });
  });

  group('H5 — native freshness', () {
    test('CI rebuilds the Lantern bridge and gates core.aar', () {
      expect(ci, contains('scripts/build-lantern-bridge.sh'));
      expect(ci, contains('scripts/check-native-freshness.py'));
      expect(File('../scripts/build-lantern-bridge.sh').existsSync(), isTrue);
      expect(File('../scripts/check-native-freshness.py').existsSync(), isTrue);
    });
  });

  group('H6 — Lantern timeout teardown', () {
    test('timeout and error stop the engine before throwing', () {
      final stops = 'await LanternPlatform.stop();'.allMatches(controller);
      expect(stops.length, greaterThanOrEqualTo(3));
      expect(controller, contains('lanternGiveUpMessage()'));
    });
  });

  group('H7 — proof without traffic', () {
    test('Lantern state carries proven + unproven stage', () {
      const s = LanternState(running: true, connected: true, stage: 'unproven');
      expect(s.proven, isFalse);
      expect(s.stageLabel, 'Tunnel up — traffic not proven');
      final parsed = LanternState.fromMap(const {
        'connected': true,
        'proven': true,
        'stage': 'up',
      });
      expect(parsed.proven, isTrue);
      expect(parsed.stageLabel, 'Connected');
    });
    test('service proves by traffic movement, not self-report', () {
      expect(lanternKt, contains('PROOF_WINDOW_MS'));
      expect(lanternKt, contains('LanternStateStore.proven = true'));
    });
  });

  group('mediums', () {
    test('private registration: stale verdict cleared, unique stamp', () {
      expect(lanternKt, contains('LanternStateStore.privateResult = ""'));
      expect(lanternKt, contains('"ok|\${verdictTag(tag)}|\${System.currentTimeMillis()}"'));
      // Owner guard: silence still registers (working path).
      expect(lanternKt, contains('silence still reads'));
    });
    test('smart routing verifies the core readback', () {
      expect(controller, contains('_state.smartRouting != on'));
    });
    test('start-while-running applies tag/smart, defers TUN shape', () {
      expect(lanternKt, contains('lantern:tun-shape-change-deferred'));
      expect(lanternKt, contains('LanternVpnService.reapply'));
    });
    test('Smart Iran reaches the Lantern bridge', () {
      expect(bridge, contains('smartIranSets'));
      expect(bridge, contains('loadOutsideApps'));
    });
    test('Mozilla transport fallback is the core default h2', () {
      expect(settings, contains("value: _transport ?? 'h2'"));
      expect(settings, isNot(contains("value: _transport ?? 'h3'")));
    });
    test('Mozilla settings edits create missing sections', () {
      expect(settings, contains('static Map<String, Object?> _section('));
      // Shared-relay write lives in the bootstrap handoff;
      // it creates the network section when absent.
      expect(bootstrap, contains("config['network'] = network;"));
      expect(
        bootstrap,
        contains("network['shared_relay_enabled'] = "
            'sharedRelayEnabledForDonor(donor);'),
      );
    });
    test('Mozilla TUN IPv6 shape + geo seed floor (2259 Low)', () {
      expect(coreKt, contains('fun setIpv6Route'));
      // PIN UPDATED by build 2259 (Low): a corrupt
      // non-empty list below a quarter of the seed
      // reseeds; a whole newer list still stands.
      expect(coreKt, contains('target.length() >= expectedBytes / 4'));
    });
  });
}
