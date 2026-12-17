/// The Dart side of the build-2181 (F9) L3 bridge engine's
/// platform calls (the same 'app/android' channel
/// MainActivity serves; the native side is BridgeCore.kt +
/// BridgeVpnService.kt, running libbox in the :bridge
/// process — the libbox Go runtime cannot share a process
/// with Mozilla's, the :psiphon/:lantern precedent).
///
/// The caller builds the config with bridge_config.dart and
/// starts the bridge service with it; the service owns the
/// single VPN slot for the session (EngineClaim 'bridge')
/// and publishes its state to a file the main process reads
/// for state(). No Xray core and no sidecar run in bridge
/// mode. The proof signal ([BridgeState.trafficProven]) is
/// the honesty gate: the UI shows full-orange Connected
/// only when libbox's status stream has reported traffic
/// through the tunnel — a running service alone is
/// "Connecting…".

import 'package:flutter/services.dart';

class BridgeState {
  final bool available;
  final bool running;

  /// The libbox service answered its start and the TUN is
  /// up (the service is started, not yet proven).
  final bool ready;

  /// idle | starting | ready | error
  final String stage;
  final String error;
  final String logTail;

  /// Data-plane proof (build 2181 F9, the connect honesty
  /// rule): libbox's status stream has reported bytes
  /// through the tunnel. False until the first bytes flow.
  final bool trafficProven;
  final int upBytes;
  final int downBytes;

  /// Build 2190 (LC6-1): the published session's name and
  /// kind ('wireguard' / 'tailscale') and whether the
  /// kill-switch hold owns the TUN — the native snapshot
  /// always carried them; Dart now reads them so claim
  /// re-arbitration after a process restart can re-adopt
  /// a Bridge session it never saw connect (kind names
  /// its section) instead of clearing its claim blind.
  final String name;
  final String kind;
  final bool killSwitchHeld;

  const BridgeState({
    this.available = false,
    this.running = false,
    this.ready = false,
    this.stage = 'idle',
    this.error = '',
    this.logTail = '',
    this.trafficProven = false,
    this.upBytes = 0,
    this.downBytes = 0,
    this.name = '',
    this.kind = '',
    this.killSwitchHeld = false,
  });
}

BridgeState _stateFrom(Map<String, dynamic>? m) {
  if (m == null) return const BridgeState();
  return BridgeState(
    available: m['available'] as bool? ?? false,
    running: m['running'] as bool? ?? false,
    ready: m['ready'] as bool? ?? false,
    stage: m['stage'] as String? ?? 'idle',
    error: m['error'] as String? ?? '',
    logTail: m['logTail'] as String? ?? '',
    trafficProven: m['trafficProven'] as bool? ?? false,
    // 2208r3 (rescan r2 lane A G1): the native snapshot
    // publishes the counters as 'up'/'down' (Long,
    // BridgeVpnService.publishState/parsePublishedState
    // — the Lantern/Psiphon/UR shape); Dart read
    // 'upBytes'/'downBytes', keys the map never carries,
    // so every Bridge snapshot's counters were frozen
    // zero. Read the native keys (num-tolerant: a Long
    // crosses the channel as int), legacy keys as
    // fallback only.
    upBytes: (m['up'] as num?)?.toInt() ?? (m['upBytes'] as num?)?.toInt() ?? 0,
    downBytes:
        (m['down'] as num?)?.toInt() ?? (m['downBytes'] as num?)?.toInt() ?? 0,
    name: m['name'] as String? ?? '',
    kind: m['kind'] as String? ?? '',
    killSwitchHeld: m['killSwitchHeld'] as bool? ?? false,
  );
}

/// Build 2116 (AB-10) pattern, as in sidecar_platform.dart:
/// a start() whose channel call threw reads exactly like a
/// core that declined — false, then an idle state with an
/// empty error. The exception text is kept and surfaces
/// through state() whenever the service itself reports no
/// error and is not running.
BridgeState _withStartError(BridgeState s, String startError) {
  if (s.running || s.error.isNotEmpty || startError.isEmpty) return s;
  return BridgeState(
    available: s.available,
    running: s.running,
    ready: s.ready,
    stage: s.stage == 'idle' ? 'error' : s.stage,
    error: startError,
    logTail: s.logTail,
    trafficProven: s.trafficProven,
    upBytes: s.upBytes,
    downBytes: s.downBytes,
    name: s.name,
    kind: s.kind,
    killSwitchHeld: s.killSwitchHeld,
  );
}

/// Build 2206 (rescan A2): a stop() whose channel
/// call threw surfaces through state() while the
/// service still reports running, so supervision and
/// disconnect see the truth instead of a clean stop.
BridgeState _withStopError(BridgeState s, String stopError) {
  if (!s.running || stopError.isEmpty || s.error.isNotEmpty) return s;
  return BridgeState(
    available: s.available,
    running: s.running,
    ready: s.ready,
    stage: 'error',
    error: 'stop failed: $stopError',
    logTail: s.logTail,
    trafficProven: s.trafficProven,
    upBytes: s.upBytes,
    downBytes: s.downBytes,
    name: s.name,
    kind: s.kind,
    killSwitchHeld: s.killSwitchHeld,
  );
}

/// The L3 bridge service: one start per session. [configJson]
/// is the bridge_config.dart output for the selected profile;
/// [name] is the profile's display name; [killSwitch] holds
/// the TUN as a blackhole when libbox stops mid-session.
class BridgePlatform {
  static const _channel = MethodChannel('app/android');

  /// The last start() channel failure's text (build 2116,
  /// AB-10) — see [_withStartError].
  static String lastStartError = '';

  /// Build 2206 (rescan A2): the last stop() channel
  /// failure's text — surfaces through state() while
  /// the service still reports running (the sidecar
  /// family's _withStopError shape).
  static String lastStopError = '';

  static Future<bool> start(
    String configJson, {
    String name = '',
    String kind = 'wireguard',
    bool killSwitch = false,
    bool reuseTun = false,
    int mtu = 1500,
    List<String> includePackages = const [],
    List<String> excludePackages = const [],
  }) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('bridgeStart', {
            'config': configJson,
            'name': name,
            'kind': kind,
            'killSwitch': killSwitch,
            'reuseTun': reuseTun,
            'mtu': mtu,
            'includePackages': includePackages,
            'excludePackages': excludePackages,
          })
          .timeout(const Duration(seconds: 45));
      if (v == true) lastStartError = '';
      return v ?? false;
    } catch (e) {
      lastStartError = '$e';
      return false;
    }
  }

  /// Build 2206 (rescan A2): stop failures PROPAGATE.
  /// Up to 2205 this catch swallowed every error
  /// (timeout included) and returned normally, so the
  /// confirmed-stop contract judged a stop that may
  /// never have landed as success. The failure is
  /// recorded in [lastStopError] (the sidecar-family
  /// shape) AND rethrown, so teardown steps and
  /// catchError journals see the truth.
  static Future<void> stop() async {
    try {
      await _channel
          .invokeMethod('bridgeStop')
          .timeout(const Duration(seconds: 15));
      lastStopError = '';
    } catch (e) {
      lastStopError = '$e';
      rethrow;
    }
  }

  static BridgeState _decorate(BridgeState s) =>
      _withStopError(_withStartError(s, lastStartError), lastStopError);

  static Future<Map<String, dynamic>?> _stateRaw() => _channel
      .invokeMapMethod<String, dynamic>('bridgeState')
      .timeout(const Duration(seconds: 10));

  static Future<BridgeState> state() async {
    try {
      return _decorate(_stateFrom(await _stateRaw()));
    } catch (e) {
      return BridgeState(stage: 'error', error: '$e');
    }
  }

  /// Build 2206 (rescan A2): strict stop-confirmation
  /// read (the sidecar family's stateStrict) — a
  /// channel error, a null map, or a missing/non-bool
  /// `running` THROWS instead of reading running=false.
  static Future<BridgeState> stateStrict() async {
    final m = await _stateRaw();
    if (m == null || m['running'] is! bool) {
      throw StateError('bridgeState state unavailable');
    }
    return _decorate(_stateFrom(m));
  }
}
