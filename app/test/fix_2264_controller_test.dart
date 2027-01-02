/// Build 2264 controller fixes (sub-task A):
/// H1 plain-WG/AWG proof never disconnects a
/// byte-carrying session; H2 Concord proof-fallback
/// only on zero traffic; H3 one false state sample is
/// not a drop; H4 DPI Lab claims its slot before the
/// settle wait; H5 stale-flag heal is generation-
/// tokened on a monotonic clock; M3 PersistentKeepalive
/// 25 s default; M5 dead Concord degrades instead of
/// stopping the session; M6 conditional watchers stand
/// down for WireGuard; M7 sibling/duplicate/detour-live
/// delay tests refused; M8 connect-during-Lab lifts the
/// Concord suppression; M9 remembered win suppresses
/// Concord only when it can actually fire; M10 network
/// fingerprint refreshed at connect/switch decisions.
///
/// Defaults regression-locked: Concord ON, Lab OFF,
/// every conditional watcher OFF, SS-in-WARP removed.
library;

import 'dart:io';

import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';
import 'package:firefox_vpn/xray/xray_platform.dart';
import 'package:flutter_test/flutter_test.dart';

String src(String rel) => File(rel).readAsStringSync();

void main() {
  group('H1/H2 byte-carrying verdict', () {
    test('bidirectional real traffic carries', () {
      expect(sessionByteCarrying(upBytes: 5000, downBytes: 200000), isTrue);
      expect(
        proofWindowByteCarrying(upDelta: 1200, downDelta: 4096),
        isTrue,
      );
    });

    test('silent peer / proof chatter does not carry', () {
      // Uplink only: handshake initiations to a dead peer.
      expect(sessionByteCarrying(upBytes: 5000, downBytes: 0), isFalse);
      // A trace-body-sized trickle is not user traffic.
      expect(sessionByteCarrying(upBytes: 300, downBytes: 200), isFalse);
      expect(sessionByteCarrying(upBytes: 0, downBytes: 0), isFalse);
      // Downlink without uplink demand is not bidirectional.
      expect(sessionByteCarrying(upBytes: 0, downBytes: 999999), isFalse);
    });

    test('Concord proof fallback vetoed while carrying', () {
      bool due({required bool carrying}) => concordProofFallbackDue(
        sessionRunning: true,
        sessionSidecarKind: 'concord',
        proofVerifiedThisSession: false,
        sessionSinceMs: 1000,
        fallbackSpentForSinceMs: 0,
        connecting: false,
        labRunning: false,
        expectRunning: true,
        generationCurrent: true,
        sessionPaused: false,
        sessionUserStopped: false,
        byteCarrying: carrying,
      );
      // Zero-traffic + failed proof: fallback still due.
      expect(due(carrying: false), isTrue);
      // Working WG/Concord session: never reconnected.
      expect(due(carrying: true), isFalse);
    });
  });

  group('H3 single false sample is not a drop', () {
    bool confirmed({
      int samples = 1,
      bool wasRunning = true,
      bool userStopped = false,
      bool paused = false,
      bool held = false,
    }) => sessionDropConfirmed(
      consecutiveFalseSamples: samples,
      wasRunning: wasRunning,
      userStopped: userStopped,
      paused: paused,
      killSwitchHeld: held,
    );

    test('one false sample over a live session: not a drop', () {
      expect(confirmed(samples: 1), isFalse);
    });

    test('two consecutive strict false samples: drop', () {
      expect(confirmed(samples: 2), isTrue);
      expect(confirmed(samples: 3), isTrue);
    });

    test('positive evidence of its own end: immediate', () {
      expect(confirmed(userStopped: true), isTrue);
      expect(confirmed(paused: true), isTrue);
      expect(confirmed(held: true), isTrue);
    });

    test('nothing was running: false sample is just state', () {
      expect(confirmed(wasRunning: false), isTrue);
    });

    test('failed-read sample shape is distinguishable', () {
      expect(XrayState.stopped.isFailedSample, isTrue);
      const real = XrayState(
        running: false,
        name: '',
        sinceMs: 0,
        upBytes: 0,
        downBytes: 0,
        awgUserStopSeq: 0,
        xrayUserStopSeq: 0,
        labUserStopSeq: 0,
      );
      expect(real.isFailedSample, isFalse);
    });
  });

  group('H4/H5 Lab claim generation', () {
    test('claim due only when free or stale', () {
      expect(dpiLabClaimDue(running: false, stale: false), isTrue);
      expect(dpiLabClaimDue(running: true, stale: true), isTrue);
      expect(dpiLabClaimDue(running: true, stale: false), isFalse);
    });

    test('only the current generation may clean up', () {
      expect(
        dpiLabGenerationCurrent(runGeneration: 3, activeGeneration: 3),
        isTrue,
      );
      expect(
        dpiLabGenerationCurrent(runGeneration: 2, activeGeneration: 3),
        isFalse,
      );
      expect(
        dpiLabGenerationCurrent(runGeneration: 0, activeGeneration: 0),
        isFalse,
      );
    });

    test('claim is synchronous, before the settle wait', () {
      final c = src('lib/xray/xray_controller.dart');
      final run = c.substring(
        c.indexOf('Future<List<DpiLabResult>> runDpiLab('),
        c.indexOf('Future<List<DpiLabResult>> _runDpiLabGuarded('),
      );
      // Slot claimed (flag + generation + monotonic clock)
      // before the settle/refusal helper is awaited, so
      // dpiLabRunActive is true during the wait.
      expect(run.indexOf('_dpiLabRunning = true;'), greaterThan(-1));
      expect(
        run.indexOf('_dpiLabRunning = true;'),
        lessThan(run.indexOf('_dpiLabClaimRefused(')),
      );
      expect(run, contains('_dpiLabRunClock = Stopwatch()..start();'));
      expect(run, contains('releaseClaim();'));
      // Cancel during the wait aborts before any probe.
      expect(c, contains('cancelled while '));
      // Heartbeat + finally are generation-guarded.
      expect(c, contains('dpiLabGenerationCurrent('));
    });
  });

  group('M3 PersistentKeepalive default', () {
    test('new WireGuard profile defaults to 25 s', () {
      final p = Profile(id: 'wg1', protocol: Protocol.wireguard);
      expect(p.keepAlive, 25);
    });

    test('explicit keepalive respected', () {
      final p = Profile(
        id: 'wg2',
        protocol: Protocol.wireguard,
        keepAlive: 10,
      );
      expect(p.keepAlive, 10);
      final back = Profile.fromJson(p.toJson());
      expect(back.keepAlive, 10);
    });

    test('stored 0 (old unset) reads back as 25', () {
      final p = Profile(id: 'wg3', protocol: Protocol.wireguard);
      final j = p.toJson()..['keepAlive'] = 0;
      expect(Profile.fromJson(j).keepAlive, 25);
      final j2 = p.toJson()..remove('keepAlive');
      expect(Profile.fromJson(j2).keepAlive, 25);
    });
  });

  group('M6 watcher stand-down + stall verdict', () {
    test('every WG shape stands watchers down', () {
      bool down({
        bool awg = false,
        bool wg = false,
        bool detour = false,
        bool wstunnel = false,
      }) => watcherStandsDownForWg(
        awgSession: awg,
        wireguardProfile: wg,
        wireguardDetour: detour,
        wgWstunnelSession: wstunnel,
      );
      expect(down(awg: true), isTrue);
      expect(down(wg: true), isTrue);
      expect(down(detour: true), isTrue);
      expect(down(wstunnel: true), isTrue);
      expect(down(), isFalse);
    });

    test('stall move needs demand + failed probe', () {
      bool move({required bool demand, required bool probe}) =>
          stallFailoverMoveDue(
            downlinkFlat: true,
            uplinkAdvanced: demand,
            probeAnswered: probe,
          );
      // Idle tunnel: never moved.
      expect(move(demand: false, probe: false), isFalse);
      // Demand but tunnel answers: stays.
      expect(move(demand: true, probe: true), isFalse);
      // Demand, flat downlink, probe dead: moves.
      expect(move(demand: true, probe: false), isTrue);
    });
  });

  group('M7 sibling peer identity', () {
    bool same({
      String secretA = 'client-secret',
      String secretB = 'client-secret',
      String peerA = 'peer-pub',
      String peerB = 'peer-pub',
      Set<String> endsA = const {'vpn.example:51820'},
      Set<String> endsB = const {'vpn.example:51820'},
    }) => wgSamePeerIdentity(
      secretKeyA: secretA,
      secretKeyB: secretB,
      peerPublicKeyA: peerA,
      peerPublicKeyB: peerB,
      endpointsA: endsA,
      endpointsB: endsB,
    );

    test('duplicate profile names the same peer', () {
      expect(same(), isTrue);
      // Shared fallback endpoint also matches.
      expect(
        same(
          endsA: const {'a.example:1', 'vpn.example:51820'},
          endsB: const {'vpn.example:51820'},
        ),
        isTrue,
      );
    });

    test('different client key or peer or endpoint: safe', () {
      expect(same(secretB: 'other-secret'), isFalse);
      expect(same(peerB: 'other-peer'), isFalse);
      expect(same(endsB: const {'other.example:51820'}), isFalse);
      expect(same(secretA: '', secretB: ''), isFalse);
    });

    test('housekeeping tests gated on no live session', () {
      final c = src('lib/xray/xray_controller.dart');
      final tick = c.substring(
        c.indexOf('Future<void> _housekeepingTick2147()'),
        c.indexOf('Future<void> _watchdogTick('),
      );
      expect(tick, contains('if (sessionUp) return;'));
      expect(
        tick.indexOf('if (sessionUp) return;'),
        lessThan(tick.indexOf('testDelay(p)')),
      );
    });
  });

  group('M9 remembered-win can-fire table', () {
    bool canFire({
      bool lab = true,
      bool win = true,
      bool stock = false,
      bool applies = true,
      bool candidate = true,
      bool shapeWin = false,
      bool otherSidecar = false,
    }) => dpiLabWinCanFire(
      labEnabled: lab,
      winPresent: win,
      winIsStock: stock,
      winAppliesToProfile: applies,
      candidateApplies: candidate,
      shapeCacheWinPresent: shapeWin,
      otherSidecarServes: otherSidecar,
    );

    test('full can-fire suppresses Concord', () {
      expect(canFire(), isTrue);
    });

    test('every non-firing leg keeps Concord', () {
      expect(canFire(lab: false), isFalse);
      expect(canFire(win: false), isFalse);
      expect(canFire(stock: true), isFalse);
      expect(canFire(applies: false), isFalse);
      // Candidate no longer applies: Lab will not dial.
      expect(canFire(candidate: false), isFalse);
      // Shape-cache precedence: Lab dial not consulted.
      expect(canFire(shapeWin: true), isFalse);
      expect(canFire(otherSidecar: true), isFalse);
    });
  });

  group('defaults + regression locks', () {
    test('Concord ON, Lab OFF, watchers OFF', () {
      final s = XraySettings();
      expect(s.concordEnabled, isTrue);
      expect(s.dpiLabEnabled, isFalse);
      expect(s.adaptiveFailover, isFalse);
      expect(s.stallWatchdog, isFalse);
      expect(s.stallFailover, isFalse);
      expect(s.stallProbeSwitch, isFalse);
    });

    test('SS-in-WARP stays removed', () {
      expect(ssWarpComboBlocked(underlay: 'warp', shadowsocks: true), isTrue);
      expect(
        migratedUnderlay2258(underlay: 'warp', selectedIsShadowsocks: true),
        'none',
      );
    });

    test('M5/M8/M10 wiring present', () {
      final c = src('lib/xray/xray_controller.dart');
      // Dead Concord degrades; AWG never dual-stopped.
      expect(c, contains('_recoverDeadSidecarSession('));
      expect(c, contains('sidecar supervision does '));
      // Cancel-for-connect lifts Lab Concord suppression.
      final cancel = c.substring(
        c.indexOf('void _cancelDpiLabRunForConnect('),
        c.indexOf('bool _labSeqAdvanced('),
      );
      expect(cancel, contains("_labConcordSuppressedProfileId = '';"));
      // Fingerprint refresh at connect + switch decisions.
      expect(
        '_refreshNetworkFpForLabConcord()'.allMatches(c).length,
        greaterThanOrEqualTo(3),
      );
    });
  });
}
