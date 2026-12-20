import 'dart:async';

import 'package:flutter/services.dart';

/// The Zurvan engine's state, as ZurvanVpnService reports
/// it (build 2228). [connected] is traffic-proven only:
/// the service reports phase `connected` after a request
/// through the core's local mixed inbound answers; a
/// tunnel that is up but unproven reads phase `unproven`,
/// never Connected (the Qeli doctrine).
class ZurvanState {
  const ZurvanState({
    this.available = false,
    this.running = false,
    this.connected = false,
    this.phase = 'idle',
    this.profileId = '',
    this.profileName = '',
    this.sinceMs = 0,
    this.upBytes = 0,
    this.downBytes = 0,
    this.countersReported = false,
    this.exitIp = '',
    this.exitCountry = '',
    this.ipv6Captured = false,
    this.killSwitchHeld = false,
    this.coreVersion = '',
    this.error,
    this.logTail = const [],
  });

  factory ZurvanState.fromMap(Map<dynamic, dynamic> m) => ZurvanState(
    available: m['available'] == true,
    running: m['running'] == true,
    connected: m['connected'] == true,
    phase: m['phase'] is String ? m['phase'] as String : 'idle',
    profileId: m['profileId'] is String ? m['profileId'] as String : '',
    profileName: m['profileName'] is String ? m['profileName'] as String : '',
    sinceMs: m['sinceMs'] is num ? (m['sinceMs'] as num).toInt() : 0,
    upBytes: m['up'] is num ? (m['up'] as num).toInt() : 0,
    downBytes: m['down'] is num ? (m['down'] as num).toInt() : 0,
    countersReported: m['up'] is num && m['down'] is num,
    exitIp: m['exitIp'] is String ? m['exitIp'] as String : '',
    exitCountry: m['exitCountry'] is String ? m['exitCountry'] as String : '',
    ipv6Captured: m['ipv6Captured'] == true,
    killSwitchHeld: m['killSwitchHeld'] == true,
    coreVersion: m['coreVersion'] is String ? m['coreVersion'] as String : '',
    error: m['error'] is String ? m['error'] as String : null,
    logTail: m['logTail'] is List
        ? (m['logTail'] as List).map((e) => e.toString()).toList()
        : const [],
  );

  final bool available;
  final bool running;

  /// Traffic proven through the core.
  final bool connected;

  /// idle | connecting | unproven | connected | error
  final String phase;
  final String profileId;
  final String profileName;
  final int sinceMs;
  final int upBytes;
  final int downBytes;
  final bool countersReported;
  final String exitIp;
  final String exitCountry;
  final bool ipv6Captured;
  final bool killSwitchHeld;
  final String coreVersion;
  final String? error;
  final List<String> logTail;

  @override
  bool operator ==(Object other) =>
      other is ZurvanState &&
      available == other.available &&
      running == other.running &&
      connected == other.connected &&
      phase == other.phase &&
      profileId == other.profileId &&
      profileName == other.profileName &&
      sinceMs == other.sinceMs &&
      upBytes == other.upBytes &&
      downBytes == other.downBytes &&
      countersReported == other.countersReported &&
      exitIp == other.exitIp &&
      exitCountry == other.exitCountry &&
      ipv6Captured == other.ipv6Captured &&
      killSwitchHeld == other.killSwitchHeld &&
      coreVersion == other.coreVersion &&
      error == other.error &&
      logTail.length == other.logTail.length &&
      logTail.join('\n') == other.logTail.join('\n');

  @override
  int get hashCode => Object.hash(
    available,
    running,
    connected,
    phase,
    profileId,
    sinceMs,
    upBytes,
    downBytes,
    exitIp,
    error,
    Object.hashAll(logTail),
  );

  /// A kill-switch hold is a live TUN with the core
  /// stopped; every arbitration read counts it as running
  /// (Qeli M-2209-2 doctrine).
  bool get heldOrRunning => running || killSwitchHeld;

  bool get starting => phase == 'connecting' || phase == 'unproven';

  String get exitLine {
    if (exitIp.isEmpty) return exitCountry;
    if (exitCountry.isEmpty) return exitIp;
    return '$exitIp · $exitCountry';
  }
}

/// Platform-channel surface (MainActivity's zurvan* cases).
class ZurvanPlatform {
  static const _channel = MethodChannel('app/android');

  /// [configJson] carries credentials: it rides this call
  /// and the start intent extra only — never persisted,
  /// never logged (the Qeli INI shape).
  static Future<void> start({
    required String profileId,
    required String name,
    required String configJson,
    required bool killSwitch,
  }) async {
    try {
      await _channel
          .invokeMethod('zurvanStart', {
            'profileId': profileId,
            'name': name,
            'config': configJson,
            'killSwitch': killSwitch,
          })
          .timeout(const Duration(minutes: 3));
    } on TimeoutException {
      // Cancel the parked consent start so a late consent
      // grant cannot start a tunnel nobody waits for.
      try {
        await _channel
            .invokeMethod<bool>('zurvanStop')
            .timeout(const Duration(seconds: 20));
      } catch (_) {}
      rethrow;
    }
  }

  /// Stop is confirmed by the native verdict: anything but
  /// true throws (the R2-3 doctrine).
  static Future<void> stop() async {
    final v = await _channel
        .invokeMethod<bool>('zurvanStop')
        .timeout(const Duration(seconds: 20));
    if (v != true) throw StateError('Zurvan stop unconfirmed');
  }

  static Future<ZurvanState> state() async {
    try {
      final m = await _channel
          .invokeMapMethod<dynamic, dynamic>('zurvanState')
          .timeout(const Duration(seconds: 10));
      if (m == null) return const ZurvanState();
      return ZurvanState.fromMap(m);
    } catch (e) {
      return ZurvanState(phase: 'error', error: '$e');
    }
  }

  /// Strict read for stop confirmation.
  static Future<ZurvanState> stateStrict() async {
    final m = await _channel
        .invokeMapMethod<dynamic, dynamic>('zurvanState')
        .timeout(const Duration(seconds: 10));
    if (m == null || m['running'] is! bool) {
      throw StateError('zurvanState unavailable');
    }
    return ZurvanState.fromMap(m);
  }
}
