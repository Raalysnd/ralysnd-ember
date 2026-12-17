/// Build 2205 round-6 — final strict analysis F-1/F-2.
/// F-1: a plain WireGuard session auto-proved on
/// `state.running` alone on home/shell/servers
/// (`verified || protocol == wireguard && sidecar !=
/// concord`), so a silent peer read Connected/PROTECTED
/// there and "no response yet" on the WireGuard page.
/// Every surface now reads the one shared predicate
/// [xraySessionProven]: verified, or R3-3 peer liveness
/// for plain WG/AWG, Concord-WG data-proof only.
/// F-2: winner learning read `selected` on the current
/// network 10 s after connect; it now learns the
/// identity captured at connect (connected profile +
/// network key + session start). Behavioural on the
/// predicate and the controller learn; source pins for
/// the shell capture and the Concord exclusion (no
/// setters exist for either). Device proof NOT claimed.
library;

import 'dart:io';

import 'package:firefox_vpn/net/network_key.dart';
import 'package:firefox_vpn/ui/ember/wireguard_pages.dart';
import 'package:firefox_vpn/xray/exit_info.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:firefox_vpn/xray/xray_platform.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

void main() {
  Profile profile(String id, Protocol protocol) => Profile(
    id: id,
    protocol: protocol,
    name: id,
    address: '127.0.0.1',
    port: 51820,
  );

  XrayState state({
    bool running = true,
    int sinceMs = 1000000,
    int up = 0,
    int down = 0,
    bool verified = false,
    int awgHandshakeAgeSec = -1,
  }) => XrayState(
    running: running,
    name: 'xray',
    sinceMs: sinceMs,
    upBytes: up,
    downBytes: down,
    verified: verified,
    awgHandshakeAgeSec: awgHandshakeAgeSec,
  );

  const settled = 1000000 + wgProofSettleMs;

  XrayController controllerWith(
    XrayState st, {
    Protocol protocol = Protocol.wireguard,
  }) {
    final c = XrayController();
    c.profiles = [profile('p1', protocol)];
    c.selectedProfileId = 'p1';
    c.state = st;
    addTearDown(c.dispose);
    return c;
  }

  group('F-1 shared session proof predicate', () {
    test('plain WG running alone does not prove (the bug)', () {
      final c = controllerWith(state());
      expect(xraySessionProven(c, nowMs: settled), isFalse);
      // Small / one-direction traffic does not prove.
      final small = controllerWith(state(up: 1200, down: 1200));
      expect(xraySessionProven(small, nowMs: settled), isFalse);
      final downOnly = controllerWith(
        state(down: wgProofDownBytes * 4),
      );
      expect(xraySessionProven(downOnly, nowMs: settled), isFalse);
    });

    test('plain WG proves at the R3-3 counter bar, after settle', () {
      final c = controllerWith(
        state(up: wgProofUpBytes, down: wgProofDownBytes),
      );
      expect(xraySessionProven(c, nowMs: settled), isTrue);
      expect(xraySessionProven(c, nowMs: settled - 1), isFalse);
    });

    test('plain WG proves on verified exit and on data proof', () {
      final exit = controllerWith(state());
      exit.exitInfo = const ExitInfo(
        ip: '1.2.3.4',
        countryCode: 'NL',
        countryEn: 'Netherlands',
      );
      expect(xraySessionProven(exit, nowMs: 1000000), isTrue);

      final verified = controllerWith(state(verified: true));
      expect(xraySessionProven(verified, nowMs: 1000000), isTrue);
      // The WireGuard page agrees (same evidence).
      expect(wgPeerLiveness(verified, null, 1000000).proven, isTrue);
    });

    test('AWG proves on handshake age only', () {
      final silent = controllerWith(state());
      silent.awgSession = true;
      expect(xraySessionProven(silent, nowMs: settled), isFalse);

      final answered = controllerWith(state(awgHandshakeAgeSec: 3));
      answered.awgSession = true;
      expect(xraySessionProven(answered, nowMs: 1000000), isTrue);
    });

    test('non-WG counters alone never prove; verified does', () {
      final c = controllerWith(
        state(up: wgProofUpBytes, down: wgProofDownBytes),
        protocol: Protocol.vless,
      );
      expect(xraySessionProven(c, nowMs: settled), isFalse);

      final verified = controllerWith(
        state(verified: true),
        protocol: Protocol.vless,
      );
      expect(xraySessionProven(verified, nowMs: 1000000), isTrue);
    });

    test('stopped and standalone-Warp sessions never prove here', () {
      final stopped = controllerWith(
        state(running: false, verified: true),
      );
      expect(xraySessionProven(stopped, nowMs: settled), isFalse);

      final warp = controllerWith(
        state(up: wgProofUpBytes, down: wgProofDownBytes),
      );
      warp.warpSession = true;
      expect(xraySessionProven(warp, nowMs: settled), isFalse);
    });

    test('every surface reads the shared predicate (pins)', () {
      for (final f in [
        'lib/ui/ember/ember_home.dart',
        'lib/ui/ember/ember_servers.dart',
        'lib/ui/ember/ember_shell.dart',
      ]) {
        final src = read(f);
        expect(src, contains('xraySessionProven('), reason: f);
        // The protocol auto-proof leg is gone.
        expect(
          src,
          isNot(contains("sessionSidecarKind != 'concord'")),
          reason: f,
        );
        expect(src, isNot(contains('verified ||')), reason: f);
      }
      // Concord-WG exclusion lives in the one predicate.
      final wg = read('lib/ui/ember/wireguard_pages.dart');
      final start = wg.indexOf('bool xraySessionProven(');
      expect(start, greaterThan(0));
      final body = wg.substring(start, wg.indexOf('\n}', start));
      expect(body, contains("sessionSidecarKind == 'concord'"));
      expect(body, contains('wgPeerLiveness('));
      expect(body, contains('s.verified'));
    });
  });

  group('F-2 winner learning identity', () {
    test('learns the captured profile, not the selection', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      c.profiles = [
        profile('proven', Protocol.vless),
        profile('tapped', Protocol.vless),
      ];
      // The tap inside the learn window moved the selection.
      c.selectedProfileId = 'tapped';
      await c.rememberWinnerForNetwork(
        'wifi:home',
        profileId: 'proven',
      );
      // Pin updated 2208 round 2 (LB8-2): the winner map
      // keys on the hashed network form, never the SSID.
      expect(
        c.settings.lastProfileByNetwork[persistedNetworkKey('wifi:home')],
        'proven',
      );
      expect(c.settings.lastProfileByNetwork.containsKey('wifi:home'),
          isFalse);
    });

    test('unknown / deleted captured id learns nothing', () async {
      final c = XrayController();
      addTearDown(c.dispose);
      c.profiles = [profile('tapped', Protocol.vless)];
      c.selectedProfileId = 'tapped';
      await c.rememberWinnerForNetwork('wifi:home', profileId: 'gone');
      expect(c.settings.lastProfileByNetwork, isEmpty);
      await c.rememberWinnerForNetwork('', profileId: 'tapped');
      expect(c.settings.lastProfileByNetwork, isEmpty);
    });

    test('shell captures identity at connect, before the delay (pin)', () {
      final shell = read('lib/ui/ember/ember_shell.dart');
      final start = shell.indexOf(
        'Future<void> _recordXrayWinnerDelayed()',
      );
      expect(start, greaterThan(0));
      final body = shell.substring(start, shell.indexOf('\n  }', start));
      final capture = body.indexOf('final profileId =');
      final delay = body.indexOf('Future<void>.delayed');
      expect(capture, greaterThan(0));
      expect(delay, greaterThan(capture));
      expect(body, contains('_xray.connectedProfileId'));
      expect(body, contains('final networkKey = _currentNetworkKey'));
      // Same live session after the delay, then learn THAT.
      expect(body, contains('_xray.connectedProfileId != profileId'));
      expect(body, contains('st.sinceMs != sinceMs'));
      expect(body, contains('profileId: profileId'));
      expect(
        body,
        isNot(contains('rememberWinnerForNetwork(_currentNetworkKey)')),
      );
    });
  });
}
