import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/poll_policy.dart';
import '../xray/xray_models.dart';
import 'zurvan_config.dart';
import 'zurvan_platform.dart';

/// Owns the Zurvan engine's state for the UI (build 2228):
/// the platform state poll and the connect flow over the
/// existing V2Ray profile list (the shell wires
/// [profilesProvider]; Zurvan keeps no profile store of
/// its own, so no new secret copy exists). The engine is
/// gated by the zurvanEnabled Settings switch (default
/// OFF): [enabled] is wired by the shell; off, connect
/// refuses in plain words and Settings hides the entry.
/// Mirrors QeliController's busy-token / generation
/// discipline.
class ZurvanController extends ChangeNotifier {
  ZurvanState _state = const ZurvanState();
  ZurvanState get state => _state;

  String? _lastError;
  String? get lastError => _state.error ?? _lastError;

  /// Shell-wired: the zurvanEnabled Settings switch.
  bool Function() enabled = () => false;

  /// Shell-wired: stop every other engine, confirmed.
  Future<bool> Function()? stopOtherEngine;

  /// Shell-wired: the Settings kill switch.
  bool Function() killSwitchEnabled = () => false;

  /// Shell-wired: the existing V2Ray profiles.
  List<Profile> Function() profilesProvider = () => const [];

  Timer? _poller;
  bool _foreground = true;

  Object? _busyToken;
  bool get _busy => _busyToken != null;
  bool get connecting => _busy;
  int _connectGen = 0;
  String _connectingId = '';
  String get connectingId => _connectingId;

  int _lastUp = 0;
  int _lastDown = 0;
  DateTime? _lastTick;
  int upRate = 0;
  int downRate = 0;

  /// The profile the user picked on the Zurvan page
  /// (in-memory only; the V2Ray selection is untouched).
  String selectedId = '';

  List<Profile> get profiles => profilesProvider();

  Profile? get selected {
    for (final p in profiles) {
      if (p.id == selectedId) return p;
    }
    return null;
  }

  void select(String id) {
    selectedId = id;
    notifyListeners();
  }

  Future<void> load() async {
    _state = await ZurvanPlatform.state();
    _syncPoller();
    notifyListeners();
  }

  void setForeground(bool fg) {
    if (fg == _foreground) return;
    _foreground = fg;
    _syncPoller();
    if (fg) unawaited(refresh());
  }

  void _syncPoller() {
    _poller?.cancel();
    _poller = null;
    if (!_state.heldOrRunning && !_busy) return;
    _poller = Timer.periodic(
      enginePollPeriod(foreground: _foreground),
      (_) => unawaited(refresh(poll: true)),
    );
  }

  /// Build 2262 (scan 16): refresh coalescing, the Mozilla
  /// _polling discipline — overlapping reads raced and the
  /// slower (staler) verdict won. A poll tick joins the
  /// in-flight read; an explicit refresh queues ONE
  /// trailing read so its caller still gets post-call
  /// state (e.g. right after connect).
  Future<void>? _refreshInFlight;

  Future<void> refresh({bool poll = false}) {
    final inFlight = _refreshInFlight;
    if (inFlight != null) {
      if (poll) return inFlight;
      return inFlight.then((_) => refresh(), onError: (_) => refresh());
    }
    final future = _refreshOnce(poll: poll);
    _refreshInFlight = future;
    future.then(
      (_) {
        if (identical(_refreshInFlight, future)) _refreshInFlight = null;
      },
      onError: (_) {
        if (identical(_refreshInFlight, future)) _refreshInFlight = null;
      },
    );
    return future;
  }

  /// [poll] ticks notify only on change (2212 L7).
  Future<void> _refreshOnce({bool poll = false}) async {
    final before = _state;
    final beforeUp = upRate;
    final beforeDown = downRate;
    final next = await ZurvanPlatform.state();
    final now = DateTime.now();
    if (_lastTick != null && next.running) {
      final secs = now.difference(_lastTick!).inMilliseconds / 1000;
      if (secs > 0) {
        upRate = ((next.upBytes - _lastUp) / secs).round().clamp(0, 1 << 62);
        downRate = ((next.downBytes - _lastDown) / secs).round().clamp(
          0,
          1 << 62,
        );
      }
    }
    _lastUp = next.upBytes;
    _lastDown = next.downBytes;
    _lastTick = now;
    _state = next;
    _syncPoller();
    if (!poll ||
        _state != before ||
        upRate != beforeUp ||
        downRate != beforeDown) {
      notifyListeners();
    }
  }

  /// Connects [profile] through Zurvan. Throws StateError
  /// with a plain reason on gate/conversion/arbitration
  /// failure; the tunnel itself reports through [state]
  /// (connected only when traffic is proven).
  Future<void> connect(Profile profile) async {
    if (_busy) return;
    if (!enabled()) {
      throw StateError(
        'The Zurvan engine is off. Turn it on in Settings '
        'to connect profiles through Zurvan.',
      );
    }
    final converted = zurvanConfigForProfile(profile);
    if (!converted.ok) {
      throw StateError(converted.error ?? 'Zurvan cannot serve this profile.');
    }
    // A kill-switch hold is a live TUN; a fresh connect
    // releases it first (confirmed), or refuses.
    if (_state.killSwitchHeld && !_state.running) {
      if (!await disconnect()) {
        throw StateError(
          'The Zurvan kill switch is holding the tunnel '
          'and did not release, so Zurvan did not start.',
        );
      }
    }
    final token = Object();
    _busyToken = token;
    final gen = ++_connectGen;
    _connectingId = profile.id;
    selectedId = profile.id;
    _lastError = null;
    notifyListeners();
    _syncPoller();
    try {
      final stopOthers = stopOtherEngine;
      if (stopOthers != null && !await stopOthers()) {
        throw StateError(
          'Another engine did not stop, so Zurvan did not start.',
        );
      }
      if (gen != _connectGen) return; // superseded by disconnect
      await ZurvanPlatform.start(
        profileId: profile.id,
        name: profile.name,
        configJson: converted.json!,
        killSwitch: killSwitchEnabled(),
      );
      await refresh();
    } catch (e) {
      _lastError = e is StateError ? e.message : '$e';
      rethrow;
    } finally {
      if (identical(_busyToken, token)) _busyToken = null;
      if (gen == _connectGen) _connectingId = '';
      _syncPoller();
      notifyListeners();
    }
  }

  /// Confirmed disconnect: true only when the native stop
  /// verdict and a strict state read agree nothing is
  /// running AND no kill-switch hold remains.
  Future<bool> disconnect() async {
    _connectGen++;
    final token = Object();
    _busyToken = token;
    notifyListeners();
    try {
      await ZurvanPlatform.stop();
      final st = await ZurvanPlatform.stateStrict();
      _state = st;
      return !st.heldOrRunning;
    } catch (e) {
      _lastError = '$e';
      return false;
    } finally {
      if (identical(_busyToken, token)) _busyToken = null;
      _connectingId = '';
      _syncPoller();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }
}
