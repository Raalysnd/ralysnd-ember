/// Build 2232 — Lantern TUN shape restored to the
/// official/donor contract.
///
/// Diagnosis (3-lane): net 2227->2231 the core/plugin
/// set is byte-identical to the proven set; the
/// remaining Ember-only deltas vs the official v10+v11
/// client AND the LML donor are openTun's user DNS
/// (1.1.1.1) replacing the core's getDNSServerAddress
/// and user MTU 1500 replacing the core's getMTU (both
/// since 2198, no clean Lantern verdict since). 2231's
/// wipe also sealed its stamp before a verified delete,
/// swallowed delete failures and left no breadcrumb;
/// the first post-wipe connect had no fleet-readiness
/// gate; and the 8 s proof wait was shorter than the
/// earliest native proof (~10.5 s), stamping healthy
/// sessions Unproven. WARP/V2Ray untouched.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';

String _src(String rel) => File(rel).readAsStringSync();

void main() {
  group('build 2232 Lantern TUN shape', () {
    final bridge = _src(
      'android/lantern-plugin-src/com/ralysnd/ember/'
      'lanternplugin/LanternEngine.java',
    );
    final controller = _src('lib/lantern/lantern_controller.dart');

    test('openTun installs core MTU and core DNS', () {
      expect(bridge, contains('int coreMtu = options.getMTU();'));
      expect(
        bridge,
        contains('int tunMtu = coreMtu > 0 ? coreMtu : this.mtu;'),
      );
      expect(bridge, contains('.setMtu(tunMtu)'));
      expect(bridge, contains('options.getDNSServerAddress()'));
      expect(bridge, contains('.getValue()'));
      expect(
        'builder.addDnsServer(tunDns)'.allMatches(bridge).length,
        2,
      );
      // The 2198 user-value override is gone from the TUN.
      expect(bridge, isNot(contains('.setMtu(this.mtu)')));
      expect(
        bridge,
        isNot(contains('builder.addDnsServer(this.dns)')),
      );
      // Owner-visible evidence, no destinations.
      expect(bridge, contains('lantern:openTun coreMtu='));
      expect(bridge, contains('coreDns='));
    });

    test('wipe verified, stamp sealed only after setup', () {
      expect(
        bridge,
        contains('private static boolean deleteRecursively(File file)'),
      );
      expect(bridge, contains('boolean wiped = deleteRecursively(data);'));
      expect(bridge, contains('lantern:core-state-reset ran result='));
      expect(bridge, contains('reset incomplete'));
      // Stamp write sits after setupRadiance success
      // (this.ready = true), never before the wipe.
      final wipeAt = bridge.indexOf('deleteRecursively(data)');
      final readyAt = bridge.indexOf('this.ready = true;');
      final stampAt = bridge.indexOf('Files.write(');
      expect(wipeAt, greaterThan(0));
      expect(readyAt, greaterThan(wipeAt));
      expect(stampAt, greaterThan(readyAt));
      expect(bridge, contains('lantern:core-state-reset sealed'));
    });

    test('fleet readiness gate before public connect', () {
      expect(lanternFleetWait, const Duration(seconds: 60));
      expect(controller, contains('Future<bool> _awaitFleet(int gen)'));
      expect(controller, contains('if (_state.servers > 0) return true;'));
      expect(controller, contains('Lantern has no servers yet'));
      // Private mode keeps its registration gate, no fleet wait.
      final gateAt = controller.indexOf('if (!await _awaitFleet(gen))');
      final privateAt = controller.indexOf('if (privateMode) {', gateAt);
      expect(gateAt, greaterThan(0));
      expect(privateAt, greaterThan(gateAt));
      expect(controller, contains('if (!privateMode) {'));
    });

    test('proof wait restored to 20 s', () {
      expect(lanternProofWait, const Duration(seconds: 20));
      expect(controller, contains('DateTime.now().add(lanternProofWait)'));
    });

    test('version pin 2232', () {
      expect(_src('pubspec.yaml'), contains('version: 2.2.0+2246'));
      expect(
        _src('lib/app_info.dart'),
        contains("defaultValue: '2246'"),
      );
    });
  });
}
