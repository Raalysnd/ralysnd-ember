import 'dart:async';

import 'package:flutter/services.dart';

/// The Qeli engine's state, as QeliVpnService reports it
/// (build 2209). [connected] is traffic-proven only: the
/// service reports phase `connected` after its
/// through-tunnel proof answers; a tunnel that is up but
/// unproven reads phase `unproven`, never Connected.
class QeliState {
  const QeliState({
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
    this.error,
    this.logTail = const [],
  });

  factory QeliState.fromMap(Map<dynamic, dynamic> m) => QeliState(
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
    error: m['error'] is String ? m['error'] as String : null,
    logTail: m['logTail'] is List
        ? (m['logTail'] as List).map((e) => e.toString()).toList()
        : const [],
  );

  final bool available;
  final bool running;

  /// Traffic proven through the tunnel.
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
  final String? error;
  final List<String> logTail;

  /// Build 2209 round 2 (M-2209-2): the kill-switch
  /// hold is a live TUN with the core stopped
  /// (running=false, killSwitchHeld=true). Every
  /// arbitration / toggle / visibility read must count
  /// it as running — otherwise another engine starts
  /// over the held TUN unconfirmed, the toggle
  /// reconnects instead of releasing, and the chip
  /// vanishes with the traffic still blocked.
  // Build 2212 (L7): value equality for the poll guard.
  @override
  bool operator ==(Object other) =>
      other is QeliState &&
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

  bool get heldOrRunning => running || killSwitchHeld;

  bool get starting =>
      phase == 'connecting' || phase == 'unproven' || phase == 'verifying';

  String get phaseLabel => switch (phase) {
    'connecting' => 'Connecting…',
    'unproven' || 'verifying' => 'Tunnel up — traffic unproven',
    'connected' => 'Connected',
    'error' => 'Failed',
    _ => running ? 'Connecting…' : 'Not connected',
  };

  String get exitLine {
    if (exitIp.isEmpty) return exitCountry;
    if (exitCountry.isEmpty) return exitIp;
    return '$exitIp · $exitCountry';
  }
}

class QeliPing {
  const QeliPing({required this.ms, required this.method, this.error});
  final int ms;

  /// QELI_UDP_HELLO | TCP_CONNECT | NO_RESPONSE | ERROR
  final String method;
  final String? error;
  bool get measured => ms >= 0;
  factory QeliPing.fromMap(Map<dynamic, dynamic> m) => QeliPing(
    ms: m['ms'] is num ? (m['ms'] as num).toInt() : -1,
    method: m['method'] is String ? m['method'] as String : 'NO_RESPONSE',
    error: m['error'] is String ? m['error'] as String : null,
  );
}

/// Platform-channel surface (MainActivity's qeli* cases).
class QeliPlatform {
  static const _channel = MethodChannel('app/android');

  static Future<void> start({
    required String profileId,
    required String name,
    required String ini,
    required bool killSwitch,
  }) async {
    try {
      await _channel
          .invokeMethod('qeliStart', {
            'profileId': profileId,
            'name': name,
            'ini': ini,
            'killSwitch': killSwitch,
          })
          // Build 2214 (rescan 2213 A2): 3 minutes, the
          // other engines' start bound — the consent wait
          // is inside this call, and 60 s gave up on a
          // slow consent while the parked start could
          // still fire later.
          .timeout(const Duration(minutes: 3));
    } on TimeoutException {
      // Cancel the parked consent start (qeliStop runs
      // cancelParkedQeli natively) so a late consent
      // grant cannot start a tunnel nobody is waiting
      // for. Best-effort: the timeout is the error.
      try {
        await _channel
            .invokeMethod<bool>('qeliStop')
            .timeout(const Duration(seconds: 20));
      } catch (_) {}
      rethrow;
    }
  }

  /// Stop is confirmed by the native verdict: anything
  /// but true throws, so teardown never believes a stop
  /// that did not happen (the R2-3 doctrine).
  static Future<void> stop() async {
    final v = await _channel
        .invokeMethod<bool>('qeliStop')
        .timeout(const Duration(seconds: 20));
    if (v != true) throw StateError('Qeli stop unconfirmed');
  }

  static Future<QeliState> state() async {
    try {
      final m = await _channel
          .invokeMapMethod<dynamic, dynamic>('qeliState')
          .timeout(const Duration(seconds: 10));
      if (m == null) return const QeliState();
      return QeliState.fromMap(m);
    } catch (e) {
      return QeliState(phase: 'error', error: '$e');
    }
  }

  /// Strict read for stop confirmation: a broken channel
  /// throws instead of reading running=false.
  static Future<QeliState> stateStrict() async {
    final m = await _channel
        .invokeMapMethod<dynamic, dynamic>('qeliState')
        .timeout(const Duration(seconds: 10));
    if (m == null || m['running'] is! bool) {
      throw StateError('qeliState unavailable');
    }
    return QeliState.fromMap(m);
  }

  static Future<QeliPing> ping({
    required String ini,
    required String host,
    required int port,
    required String proto,
  }) async {
    final m = await _channel
        .invokeMapMethod<dynamic, dynamic>('qeliPing', {
          'ini': ini,
          'host': host,
          'port': port,
          'proto': proto,
        })
        .timeout(const Duration(seconds: 15));
    if (m == null) {
      return const QeliPing(ms: -1, method: 'ERROR', error: 'no answer');
    }
    return QeliPing.fromMap(m);
  }
}
