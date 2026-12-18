/// The Dart side of the build-2075 sidecar engines'
/// platform calls (the same 'app/android' channel
/// MainActivity serves; the native sides are
/// SingBoxCore.kt, MieruCore.kt and DnsCryptCore.kt, all on
/// the 2072 SubprocessCore lifecycle). One state shape for
/// all three — the native `state()` maps are identical.

import 'dart:async';

import 'package:flutter/services.dart';

class SidecarState {
  final bool available;
  final bool running;

  /// The helper's local listener accepts connections.
  final bool ready;

  /// idle | starting | ready | error
  final String stage;
  final String error;
  final String logTail;

  /// Build 2203: start diagnostics — the exact step a
  /// sidecar start died at and a stable code, both from
  /// a fixed vocabulary (never a host/credential), so
  /// the problem report names the step instead of a
  /// generic 'stopped while starting'.
  final String step;
  final String code;

  const SidecarState({
    this.available = false,
    this.running = false,
    this.ready = false,
    this.stage = 'idle',
    this.error = '',
    this.logTail = '',
    this.step = '',
    this.code = '',
  });
}

SidecarState _stateFrom(Map<String, dynamic>? m) {
  if (m == null) return const SidecarState();
  // Build 2198: type-checked reads — a wrong-typed
  // native value reads as absent instead of throwing
  // into every supervision poll.
  bool b(String k) => m[k] is bool ? m[k] as bool : false;
  String t(String k, String dflt) => m[k] is String ? m[k] as String : dflt;
  return SidecarState(
    available: b('available'),
    running: b('running'),
    ready: b('ready'),
    stage: t('stage', 'idle'),
    error: t('error', ''),
    logTail: t('logTail', ''),
    step: t('step', ''),
    code: t('code', ''),
  );
}

/// 2205r3 (R2-3): stop-confirmation read — a channel
/// error, a null map, or a missing/non-bool `running`
/// THROWS instead of reading running=false. The lenient
/// state() above remains for supervision polls.
Future<SidecarState> _stateStrict(
  MethodChannel channel,
  String method,
  String startError,
  String stopError,
) async {
  final m = await channel
      .invokeMapMethod<String, dynamic>(method)
      .timeout(const Duration(seconds: 10));
  if (m == null || m['running'] is! bool) {
    throw StateError('$method state unavailable');
  }
  return _withStopError(_withStartError(_stateFrom(m), startError), stopError);
}

/// Build 2198 (audit High 25): a stop() whose channel
/// call threw used to read as stopped while the process
/// lived on. The failure is kept per engine and
/// surfaces through state() while the engine still
/// reports running, so supervision sees the truth.
SidecarState _withStopError(SidecarState s, String stopError) {
  if (!s.running || stopError.isEmpty || s.error.isNotEmpty) return s;
  return SidecarState(
    available: s.available,
    running: s.running,
    ready: s.ready,
    stage: 'error',
    error: 'stop failed: $stopError',
    logTail: s.logTail,
    step: s.step,
    code: s.code,
  );
}

/// Build 2116 (AB-10): a start() whose channel call threw
/// used to read exactly like a core that declined — false,
/// then an idle state with an empty error, and the connect
/// waited out its full budget before reporting a generic
/// sentence. The exception text is kept per engine and
/// surfaces through state() (the surface every caller
/// already reads after a failed start) whenever the core
/// itself reports no error and is not running.
SidecarState _withStartError(SidecarState s, String startError) {
  if (s.running || s.error.isNotEmpty || startError.isEmpty) return s;
  return SidecarState(
    available: s.available,
    running: s.running,
    ready: s.ready,
    stage: s.stage == 'idle' ? 'error' : s.stage,
    error: startError,
    logTail: s.logTail,
  );
}

/// The sing-box engine: TUIC / Snell / NaiveProxy outbounds
/// and the Tailscale / OpenConnect endpoints. The caller
/// writes the generated config (singbox_config.dart) into
/// noBackupFilesDir/singbox/config.json first, then starts the
/// engine with `run -c <path>`.
class SingBoxPlatform {
  static const _channel = MethodChannel('app/android');

  /// The last start() channel failure's text (build 2116,
  /// AB-10) — see [_withStartError].
  static String lastStartError = '';
  static String lastStopError = '';

  static Future<bool> start(List<String> args) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('singboxStart', {'args': args})
          .timeout(const Duration(seconds: 45));
      if (v == true) lastStartError = '';
      return v ?? false;
    } catch (e) {
      lastStartError = '$e';
      // 2205r3 (R2-2): a Dart-side timeout does not cancel
      // the native start — issue the stop so its receipt
      // bumps the generation and a queued/late spawn is
      // refused or killed, never orphaned unsupervised.
      if (e is TimeoutException) await stop();
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel
          .invokeMethod('singboxStop')
          .timeout(const Duration(seconds: 15));
      lastStopError = '';
    } catch (e) {
      lastStopError = '$e';
    }
  }

  static Future<SidecarState> state() async {
    try {
      return _withStopError(
        _withStartError(
          _stateFrom(
            await _channel
                .invokeMapMethod<String, dynamic>('singboxState')
                .timeout(const Duration(seconds: 10)),
          ),
          lastStartError,
        ),
        lastStopError,
      );
    } catch (e) {
      return SidecarState(stage: 'error', error: '$e');
    }
  }

  /// 2205r3 (R2-3): strict stop-confirmation read.
  static Future<SidecarState> stateStrict() =>
      _stateStrict(_channel, 'singboxState', lastStartError, lastStopError);
}

/// The Sudoku engine (build 2127, H2): Hiddify's sing-box
/// fork as its own binary (libsudokubox.so) — the official
/// sing-box sidecar above stays untouched for the profiles
/// it serves. The caller writes the generated config
/// (sudoku_config.dart) into noBackupFilesDir/sudokubox/config.json
/// first, then starts the engine with `run -c <path>`.
class SudokuBoxPlatform {
  static const _channel = MethodChannel('app/android');

  /// The last start() channel failure's text (build 2116,
  /// AB-10) — see [_withStartError].
  static String lastStartError = '';
  static String lastStopError = '';

  static Future<bool> start(List<String> args) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('sudokuBoxStart', {'args': args})
          .timeout(const Duration(seconds: 45));
      if (v == true) lastStartError = '';
      return v ?? false;
    } catch (e) {
      lastStartError = '$e';
      // 2205r3 (R2-2): a Dart-side timeout does not cancel
      // the native start — issue the stop so its receipt
      // bumps the generation and a queued/late spawn is
      // refused or killed, never orphaned unsupervised.
      if (e is TimeoutException) await stop();
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel
          .invokeMethod('sudokuBoxStop')
          .timeout(const Duration(seconds: 15));
      lastStopError = '';
    } catch (e) {
      lastStopError = '$e';
    }
  }

  static Future<SidecarState> state() async {
    try {
      return _withStopError(
        _withStartError(
          _stateFrom(
            await _channel
                .invokeMapMethod<String, dynamic>('sudokuBoxState')
                .timeout(const Duration(seconds: 10)),
          ),
          lastStartError,
        ),
        lastStopError,
      );
    } catch (e) {
      return SidecarState(stage: 'error', error: '$e');
    }
  }

  /// 2205r3 (R2-3): strict stop-confirmation read.
  static Future<SidecarState> stateStrict() =>
      _stateStrict(_channel, 'sudokuBoxState', lastStartError, lastStopError);
}

/// The TrustTunnel engine (2026-12-13): the same
/// Hiddify-fork binary as Sudoku (libsudokubox.so), its
/// own process face — own config directory, own port
/// (20867). The caller writes the generated config
/// (trusttunnel_config.dart) into
/// noBackupFilesDir/trusttunnel/config.json first, then starts
/// the engine with `run -c <path>`.
class TrustTunnelBoxPlatform {
  static const _channel = MethodChannel('app/android');

  /// The last start() channel failure's text (build 2116,
  /// AB-10) — see [_withStartError].
  static String lastStartError = '';
  static String lastStopError = '';

  static Future<bool> start(List<String> args) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('trustTunnelBoxStart', {'args': args})
          .timeout(const Duration(seconds: 45));
      if (v == true) lastStartError = '';
      return v ?? false;
    } catch (e) {
      lastStartError = '$e';
      // 2205r3 (R2-2): a Dart-side timeout does not cancel
      // the native start — issue the stop so its receipt
      // bumps the generation and a queued/late spawn is
      // refused or killed, never orphaned unsupervised.
      if (e is TimeoutException) await stop();
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel
          .invokeMethod('trustTunnelBoxStop')
          .timeout(const Duration(seconds: 15));
      lastStopError = '';
    } catch (e) {
      lastStopError = '$e';
    }
  }

  static Future<SidecarState> state() async {
    try {
      return _withStopError(
        _withStartError(
          _stateFrom(
            await _channel
                .invokeMapMethod<String, dynamic>('trustTunnelBoxState')
                .timeout(const Duration(seconds: 10)),
          ),
          lastStartError,
        ),
        lastStopError,
      );
    } catch (e) {
      return SidecarState(stage: 'error', error: '$e');
    }
  }

  /// 2205r3 (R2-3): strict stop-confirmation read.
  static Future<SidecarState> stateStrict() => _stateStrict(
    _channel,
    'trustTunnelBoxState',
    lastStartError,
    lastStopError,
  );
}

/// The Concord engine (build 2197): concord-net's Rust
/// core (libconcord.so, built from source in CI) as an
/// optional sidecar dialer — own config directory
/// (noBackupFilesDir/concord, the core's home), own port
/// (20868). The caller writes the generated Clash YAML
/// (concord_config.dart) into noBackupFilesDir/concord first,
/// then starts the engine with its path; the native
/// side applies it over JSON-RPC and opens the
/// mixed-port listener.
class ConcordPlatform {
  static const _channel = MethodChannel('app/android');

  /// The last start() channel failure's text (build 2116,
  /// AB-10) — see [_withStartError].
  static String lastStartError = '';
  static String lastStopError = '';

  static Future<bool> start(
    String configPath, {
    Map<String, dynamic> overlay = const {},
  }) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('concordStart', {
            'configPath': configPath,
            // Build 2203: config.apply takes listeners/DNS/
            // MITM/TUN from the overlay only — without it
            // mixed-port is dropped and nothing listens.
            'overlay': overlay,
          })
          .timeout(const Duration(seconds: 45));
      if (v == true) lastStartError = '';
      return v ?? false;
    } catch (e) {
      lastStartError = '$e';
      // 2205r3 (R2-2): a Dart-side timeout does not cancel
      // the native start — issue the stop so its receipt
      // bumps the generation and a queued/late spawn is
      // refused or killed, never orphaned unsupervised.
      if (e is TimeoutException) await stop();
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel
          .invokeMethod('concordStop')
          .timeout(const Duration(seconds: 20));
      lastStopError = '';
    } catch (e) {
      lastStopError = '$e';
    }
  }

  static Future<SidecarState> state() async {
    try {
      return _withStopError(
        _withStartError(
          _stateFrom(
            await _channel
                .invokeMapMethod<String, dynamic>('concordState')
                .timeout(const Duration(seconds: 10)),
          ),
          lastStartError,
        ),
        lastStopError,
      );
    } catch (e) {
      return SidecarState(stage: 'error', error: '$e');
    }
  }

  /// 2205r3 (R2-3): strict stop-confirmation read.
  static Future<SidecarState> stateStrict() =>
      _stateStrict(_channel, 'concordState', lastStartError, lastStopError);
}

/// The Zapret desync proxy (build 2127, H1): ciadpi, a
/// userspace SOCKS5 proxy on loopback. Start carries the
/// full command line (zapret_args.dart — listen flags
/// plus the candidate's desync flags); there is no
/// config file. Used by the DPI Lab's zap candidates
/// and by a connect whose applied Lab win is one.
class ZapretPlatform {
  static const _channel = MethodChannel('app/android');

  /// The last start() channel failure's text (build 2116,
  /// AB-10) — see [_withStartError].
  static String lastStartError = '';
  static String lastStopError = '';

  static Future<bool> start(List<String> args) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('zapretStart', {'args': args})
          .timeout(const Duration(seconds: 45));
      if (v == true) lastStartError = '';
      return v ?? false;
    } catch (e) {
      lastStartError = '$e';
      // 2205r3 (R2-2): a Dart-side timeout does not cancel
      // the native start — issue the stop so its receipt
      // bumps the generation and a queued/late spawn is
      // refused or killed, never orphaned unsupervised.
      if (e is TimeoutException) await stop();
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel
          .invokeMethod('zapretStop')
          .timeout(const Duration(seconds: 15));
      lastStopError = '';
    } catch (e) {
      lastStopError = '$e';
    }
  }

  static Future<SidecarState> state() async {
    try {
      return _withStopError(
        _withStartError(
          _stateFrom(
            await _channel
                .invokeMapMethod<String, dynamic>('zapretState')
                .timeout(const Duration(seconds: 10)),
          ),
          lastStartError,
        ),
        lastStopError,
      );
    } catch (e) {
      return SidecarState(stage: 'error', error: '$e');
    }
  }

  /// 2205r3 (R2-3): strict stop-confirmation read.
  static Future<SidecarState> stateStrict() =>
      _stateStrict(_channel, 'zapretState', lastStartError, lastStopError);
}

/// The Mieru client: start carries the whole client config
/// JSON (mieru_config.dart); the native core applies it
/// (`replace config`) before spawning the daemon.
class MieruPlatform {
  static const _channel = MethodChannel('app/android');

  /// The last start() channel failure's text (build 2116,
  /// AB-10) — see [_withStartError].
  static String lastStartError = '';
  static String lastStopError = '';

  static Future<bool> start(String configJson) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('mieruStart', {'config': configJson})
          .timeout(const Duration(seconds: 45));
      if (v == true) lastStartError = '';
      return v ?? false;
    } catch (e) {
      lastStartError = '$e';
      // 2205r3 (R2-2): a Dart-side timeout does not cancel
      // the native start — issue the stop so its receipt
      // bumps the generation and a queued/late spawn is
      // refused or killed, never orphaned unsupervised.
      if (e is TimeoutException) await stop();
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel
          .invokeMethod('mieruStop')
          .timeout(const Duration(seconds: 15));
      lastStopError = '';
    } catch (e) {
      lastStopError = '$e';
    }
  }

  static Future<SidecarState> state() async {
    try {
      return _withStopError(
        _withStartError(
          _stateFrom(
            await _channel
                .invokeMapMethod<String, dynamic>('mieruState')
                .timeout(const Duration(seconds: 10)),
          ),
          lastStartError,
        ),
        lastStopError,
      );
    } catch (e) {
      return SidecarState(stage: 'error', error: '$e');
    }
  }

  /// 2205r3 (R2-3): strict stop-confirmation read.
  static Future<SidecarState> stateStrict() =>
      _stateStrict(_channel, 'mieruState', lastStartError, lastStopError);
}

/// The DNSCrypt proxy: the caller writes the generated TOML
/// (dnscrypt_config.dart) into filesDir/dnscrypt/ first,
/// then starts the proxy with `-config <path>`.
class DnsCryptPlatform {
  static const _channel = MethodChannel('app/android');

  /// The last start() channel failure's text (build 2116,
  /// AB-10) — see [_withStartError].
  static String lastStartError = '';
  static String lastStopError = '';

  static Future<bool> start(List<String> args) async {
    try {
      final v = await _channel
          .invokeMethod<bool>('dnscryptStart', {'args': args})
          .timeout(const Duration(seconds: 45));
      if (v == true) lastStartError = '';
      return v ?? false;
    } catch (e) {
      lastStartError = '$e';
      // 2205r3 (R2-2): a Dart-side timeout does not cancel
      // the native start — issue the stop so its receipt
      // bumps the generation and a queued/late spawn is
      // refused or killed, never orphaned unsupervised.
      // 2209 (LA-2): stop() throws on an unconfirmed
      // stop now; start() keeps its bool contract — the
      // failure is recorded in lastStopError and the
      // caller's marker/stateStrict check judges it.
      if (e is TimeoutException) {
        try {
          await stop();
        } catch (_) {}
      }
      return false;
    }
  }

  /// 2209 (rescan 2208 lane A, LA-2): stop failures
  /// PROPAGATE, and only the native verdict confirms.
  /// Up to 2208 this swallowed every channel error and
  /// the native handler discarded
  /// SubprocessCore.stop()'s Boolean, so a proxy that
  /// survived the kill read as a finished disconnect
  /// and lost its ownership marker — the one helper
  /// outside the R2-3 strict-confirmation doctrine.
  /// The handler returns the verdict now; anything but
  /// true (false, null from a native throw, a channel
  /// error, a timeout) throws, recorded in
  /// [lastStopError] like the Bridge/DNSTT shape, so
  /// teardown steps keep the marker and journal it.
  static Future<void> stop() async {
    try {
      final v = await _channel
          .invokeMethod<bool>('dnscryptStop')
          .timeout(const Duration(seconds: 15));
      if (v != true) {
        throw StateError('dnscrypt stop unconfirmed');
      }
      lastStopError = '';
    } catch (e) {
      lastStopError = '$e';
      rethrow;
    }
  }

  static Future<SidecarState> state() async {
    try {
      return _withStopError(
        _withStartError(
          _stateFrom(
            await _channel
                .invokeMapMethod<String, dynamic>('dnscryptState')
                .timeout(const Duration(seconds: 10)),
          ),
          lastStartError,
        ),
        lastStopError,
      );
    } catch (e) {
      return SidecarState(stage: 'error', error: '$e');
    }
  }

  /// 2205r3 (R2-3): strict stop-confirmation read.
  static Future<SidecarState> stateStrict() =>
      _stateStrict(_channel, 'dnscryptState', lastStartError, lastStopError);
}
