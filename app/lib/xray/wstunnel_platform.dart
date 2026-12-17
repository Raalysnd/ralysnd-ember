/// The Dart side of the wstunnel client's platform calls
/// (build 2072; the same 'app/android' channel MainActivity
/// serves). The native side (WstunnelCore.kt) owns the
/// subprocess, the separate stdout/stderr drains and the
/// PID-file reaper; this side owns the option and the
/// command line (wstunnel_args.dart).

import 'package:flutter/services.dart';

class WstunnelState {
  final bool available;
  final bool running;

  /// The forwarder survived its startup window: its args
  /// parsed and its UDP listener bound. A UDP forwarder has
  /// no handshake to probe — the WireGuard handshake above
  /// it is the end-to-end proof.
  final bool ready;

  /// idle | starting | ready | error
  final String stage;
  final String error;

  /// The tail of the client's stderr (its log stream).
  final String logTail;

  const WstunnelState({
    this.available = false,
    this.running = false,
    this.ready = false,
    this.stage = 'idle',
    this.error = '',
    this.logTail = '',
  });
}

class WstunnelPlatform {
  static const _channel = MethodChannel('app/android');

  /// The last start() channel failure's text (build 2116,
  /// AB-10) — state() surfaces it when the client reports
  /// no error of its own.
  static String lastStartError = '';

  /// Build 2206 (rescan A2): the last stop() channel
  /// failure's text — surfaces through state() while
  /// the client still reports running (the sidecar
  /// family's _withStopError shape).
  static String lastStopError = '';

  /// Spawns the client with [args]. Returns once the process
  /// exists; readiness completes asynchronously — poll [state]
  /// until [WstunnelState.ready].
  static Future<bool> start(List<String> args) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('wstunnelStart', {'args': args})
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
          .invokeMethod('wstunnelStop')
          .timeout(const Duration(seconds: 15));
      lastStopError = '';
    } catch (e) {
      lastStopError = '$e';
      rethrow;
    }
  }

  static WstunnelState _fromMap(Map<String, dynamic> m) => WstunnelState(
    available: m['available'] as bool? ?? false,
    running: m['running'] as bool? ?? false,
    ready: m['ready'] as bool? ?? false,
    stage: m['stage'] as String? ?? 'idle',
    error: m['error'] as String? ?? '',
    logTail: m['logTail'] as String? ?? '',
  );

  /// Build 2116 (AB-10) + 2206 (rescan A2): a start
  /// failure surfaces while not running, a stop failure
  /// while still running — neither outlives relevance.
  static WstunnelState _decorate(WstunnelState s) {
    if (s.error.isNotEmpty) return s;
    if (!s.running && lastStartError.isNotEmpty) {
      return WstunnelState(
        available: s.available,
        running: s.running,
        ready: s.ready,
        logTail: s.logTail,
        stage: s.stage == 'idle' ? 'error' : s.stage,
        error: lastStartError,
      );
    }
    if (s.running && lastStopError.isNotEmpty) {
      return WstunnelState(
        available: s.available,
        running: s.running,
        ready: s.ready,
        logTail: s.logTail,
        stage: 'error',
        error: 'stop failed: $lastStopError',
      );
    }
    return s;
  }

  static Future<WstunnelState> state() async {
    try {
      final m = await _channel
          .invokeMapMethod<String, dynamic>('wstunnelState')
          .timeout(const Duration(seconds: 10));
      if (m == null) return const WstunnelState();
      return _decorate(_fromMap(m));
    } catch (e) {
      return WstunnelState(stage: 'error', error: '$e');
    }
  }

  /// Build 2206 (rescan A2): strict stop-confirmation
  /// read (the sidecar family's stateStrict) — a
  /// channel error, a null map, or a missing/non-bool
  /// `running` THROWS instead of reading running=false.
  static Future<WstunnelState> stateStrict() async {
    final m = await _channel
        .invokeMapMethod<String, dynamic>('wstunnelState')
        .timeout(const Duration(seconds: 10));
    if (m == null || m['running'] is! bool) {
      throw StateError('wstunnelState state unavailable');
    }
    return _decorate(_fromMap(m));
  }
}
