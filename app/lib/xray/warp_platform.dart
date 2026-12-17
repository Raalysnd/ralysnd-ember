/// The Dart side of the EmberWarp core's platform calls
/// (build 2030; the same 'app/android' channel MainActivity
/// serves). The native side (EmberWarpCore.kt) owns the
/// subprocess, the identity directory in noBackupFilesDir,
/// the single-socket readiness wait and the PID-file reaper;
/// this side owns the profile and the command line
/// (warp_args.dart).

import 'package:flutter/services.dart';

class WarpCoreState {
  final bool available;
  final bool running;

  /// The data-plane gate passed: the core answers its SOCKS
  /// greeting, which it only does after a gateway carried a
  /// real check.
  final bool ready;

  /// idle | starting | ready | error | refused
  final String stage;

  /// A saved WARP identity exists on this device.
  final bool identityPresent;

  /// Cloudflare refused the saved identity (the core's fatal
  /// log line was seen): only an explicit Renew fixes it.
  final bool renewNeeded;
  final String error;
  final String logTail;

  const WarpCoreState({
    this.available = false,
    this.running = false,
    this.ready = false,
    this.stage = 'idle',
    this.identityPresent = false,
    this.renewNeeded = false,
    this.error = '',
    this.logTail = '',
  });
}

class WarpPlatform {
  static const _channel = MethodChannel('app/android');

  /// The last start() channel failure's text (build 2116,
  /// AB-10): start() keeps its bool contract, but the
  /// exception is no longer swallowed — state() surfaces
  /// it when the core reports no error of its own.
  static String lastStartError = '';

  /// Build 2206 (rescan A2): the last stop() channel
  /// failure's text — surfaces through state() while
  /// the core still reports running (the sidecar
  /// family's _withStopError shape).
  static String lastStopError = '';

  /// Spawns the core with [args]. Returns once the process
  /// exists; readiness completes asynchronously — poll [state]
  /// until [WarpCoreState.ready] (the native wait is a single
  /// SOCKS greeting, up to 45 s). [greetingWaitMs] overrides
  /// the native readiness budget (build 2087): the chain
  /// path's identity-registration run passes the chain grace
  /// (150 s), because registration precedes its first scan.
  static Future<bool> start(
    List<String> args, {
    int port = 20850,
    int? greetingWaitMs,
  }) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('warpStart', {
            'args': args,
            'port': port,
            if (greetingWaitMs != null) 'greetingWaitMs': greetingWaitMs,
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
          .invokeMethod('warpStop')
          .timeout(const Duration(seconds: 15));
      lastStopError = '';
    } catch (e) {
      lastStopError = '$e';
      rethrow;
    }
  }

  static WarpCoreState _fromMap(Map<String, dynamic> m) => WarpCoreState(
    available: m['available'] as bool? ?? false,
    running: m['running'] as bool? ?? false,
    ready: m['ready'] as bool? ?? false,
    stage: m['stage'] as String? ?? 'idle',
    identityPresent: m['identityPresent'] as bool? ?? false,
    renewNeeded: m['renewNeeded'] as bool? ?? false,
    error: m['error'] as String? ?? '',
    logTail: m['logTail'] as String? ?? '',
  );

  /// Build 2116 (AB-10) + 2206 (rescan A2): a start
  /// failure surfaces while not running, a stop failure
  /// while still running — neither outlives relevance.
  static WarpCoreState _decorate(WarpCoreState s) {
    if (s.error.isNotEmpty) return s;
    if (!s.running && lastStartError.isNotEmpty) {
      return WarpCoreState(
        available: s.available,
        running: s.running,
        ready: s.ready,
        identityPresent: s.identityPresent,
        renewNeeded: s.renewNeeded,
        logTail: s.logTail,
        stage: s.stage == 'idle' ? 'error' : s.stage,
        error: lastStartError,
      );
    }
    if (s.running && lastStopError.isNotEmpty) {
      return WarpCoreState(
        available: s.available,
        running: s.running,
        ready: s.ready,
        identityPresent: s.identityPresent,
        renewNeeded: s.renewNeeded,
        logTail: s.logTail,
        stage: 'error',
        error: 'stop failed: $lastStopError',
      );
    }
    return s;
  }

  static Future<WarpCoreState> state() async {
    try {
      final m = await _channel
          .invokeMapMethod<String, dynamic>('warpState')
          .timeout(const Duration(seconds: 10));
      if (m == null) return const WarpCoreState();
      return _decorate(_fromMap(m));
    } catch (e) {
      return WarpCoreState(stage: 'error', error: '$e');
    }
  }

  /// Build 2206 (rescan A2): strict stop-confirmation
  /// read (the sidecar family's stateStrict) — a
  /// channel error, a null map, or a missing/non-bool
  /// `running` THROWS instead of reading running=false.
  static Future<WarpCoreState> stateStrict() async {
    final m = await _channel
        .invokeMapMethod<String, dynamic>('warpState')
        .timeout(const Duration(seconds: 10));
    if (m == null || m['running'] is! bool) {
      throw StateError('warpState state unavailable');
    }
    return _decorate(_fromMap(m));
  }

  /// The ONLY identity renewal path (dossier Q1): registers a
  /// fresh identity ([kind] = masque | wg | gool) into staging
  /// and settles it over the live one. Blocking on the native
  /// side (up to ~2 minutes); true when a new identity landed.
  static Future<bool> renew(String kind) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('warpRenew', {'kind': kind})
          .timeout(const Duration(seconds: 45));
      return v ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Explicit identity wipe: the next connect registers fresh
  /// because nothing is saved.
  static Future<void> resetIdentity() async {
    try {
      await _channel
          .invokeMethod('warpResetIdentity')
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      // Nothing to reset.
    }
  }

  /// Finishes an interrupted renewal settle, if one is staged.
  static Future<void> settle() async {
    try {
      await _channel
          .invokeMethod('warpSettle')
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      // Nothing staged.
    }
  }
}
