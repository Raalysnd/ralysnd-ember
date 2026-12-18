import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../atomic_json_store.dart';
import '../core/android_core.dart';
import '../core/poll_policy.dart';
import 'qeli_link.dart';
import 'qeli_platform.dart';

/// Owns the Qeli engine's state for the UI (build 2209,
/// owner pick): imported profiles (noBackupFilesDir/qeli/
/// state.json — the INI carries credentials, so it never
/// enters a backup), the platform state poll, and the
/// connect flow. The engine is gated by the qeliEnabled
/// Settings switch (default OFF): [enabled] is wired by
/// the shell; off, connect refuses in plain words and the
/// shell hides the engine row. Mirrors OpenVpnController's
/// busy-token / generation discipline.
class QeliController extends ChangeNotifier {
  QeliState _state = const QeliState();
  QeliState get state => _state;

  String? _lastError;
  String? storeError;
  String? get lastError => _state.error ?? _lastError ?? storeError;

  /// Shell-wired: the qeliEnabled Settings switch.
  bool Function() enabled = () => false;

  /// Shell-wired: stop every other engine, confirmed.
  Future<bool> Function()? stopOtherEngine;

  /// Shell-wired: the Settings kill switch.
  bool Function() killSwitchEnabled = () => false;

  Timer? _poller;
  bool _foreground = true;

  Object? _busyToken;
  bool get _busy => _busyToken != null;
  bool get connecting => _busy;
  int _connectGen = 0;
  String _connectingId = '';

  int _lastUp = 0;
  int _lastDown = 0;
  DateTime? _lastTick;
  int upRate = 0;
  int downRate = 0;

  List<QeliProfile> profiles = const [];
  String selectedId = '';
  QeliProfile? get selected {
    for (final p in profiles) {
      if (p.id == selectedId) return p;
    }
    return profiles.firstOrNull;
  }

  final Map<String, QeliPing> pings = {};

  AtomicJsonStore? _store;
  bool _loaded = false;
  bool _storeProtected = false;

  Future<AtomicJsonStore> _atomicStore() async {
    if (_store != null) return _store!;
    final noBackup = await AndroidCore.noBackupDir();
    final base = noBackup.isNotEmpty
        ? noBackup
        : File(await AndroidCore.dataDir()).parent.path;
    return _store = AtomicJsonStore(File('$base/qeli/state.json'));
  }

  Future<void> load() async {
    try {
      final store = await _atomicStore();
      final doc = await store.read();
      if (store.lastReadProblem == 'damaged') {
        storeError = storeDamagedMessage;
      }
      if (store.lastReadProblem == 'unreadable') {
        _storeProtected = true;
        storeError = storeUnreadableMessage;
      }
      if (doc != null) {
        if (doc.isNotEmpty &&
            !doc.containsKey('profiles') &&
            !doc.containsKey('selectedId')) {
          _storeProtected = true;
          storeError = storeDamagedMessage;
        } else {
          selectedId = doc['selectedId'] is String
              ? doc['selectedId'] as String
              : '';
          final raw = doc['profiles'];
          if (raw is List) {
            profiles = [for (final e in raw) ?QeliProfile.fromJson(e)];
          }
        }
      }
    } catch (_) {
      // Defaults in memory; the store error surface above
      // already named a damaged/unreadable file.
    }
    _loaded = true;
    _state = await QeliPlatform.state();
    _syncPoller();
    notifyListeners();
  }

  Future<void> _saveStore() async {
    if (!_loaded || _storeProtected) return;
    final store = await _atomicStore();
    await store.write({
      'version': 1,
      'selectedId': selectedId,
      'profiles': [for (final p in profiles) p.toJson()],
    });
    storeError = store.lastWriteError == null ? null : storeSaveFailedMessage;
  }

  /// Imports a qeli:// link, an INI text, or throws
  /// [FormatException] with the plain reason. Returns the
  /// stored profile (selected).
  Future<QeliProfile> importText(String text, {String name = ''}) async {
    final trimmed = text.trim();
    final String ini;
    var label = name.trim();
    if (trimmed.toLowerCase().startsWith('qeli://')) {
      final expanded = qeliLinkToIni(trimmed);
      ini = expanded.ini;
      if (label.isEmpty) label = expanded.label;
    } else {
      ini = trimmed.endsWith('\n') ? trimmed : '$trimmed\n';
      if (label.isEmpty) {
        final s = summarizeQeliIni(ini);
        label = s.host.isEmpty ? 'Qeli' : 'Qeli ${s.host}';
      }
    }
    final err = qeliIniError(ini);
    if (err != null) throw FormatException(err);
    final profile = QeliProfile(
      id: 'qeli-${DateTime.now().millisecondsSinceEpoch}',
      name: label,
      ini: ini,
    );
    profiles = [...profiles, profile];
    selectedId = profile.id;
    await _saveStore();
    notifyListeners();
    return profile;
  }

  Future<void> addManual(QeliProfile profile) async {
    final err = qeliIniError(profile.ini);
    if (err != null) throw FormatException(err);
    profiles = [...profiles, profile];
    selectedId = profile.id;
    await _saveStore();
    notifyListeners();
  }

  Future<void> select(String id) async {
    selectedId = id;
    await _saveStore();
    notifyListeners();
  }

  /// Deletes [id]; refuses the live/connecting profile.
  Future<bool> delete(String id) async {
    if (_state.running && _state.profileId == id) return false;
    if (_connectingId == id) return false;
    profiles = [
      for (final p in profiles)
        if (p.id != id) p,
    ];
    if (selectedId == id) selectedId = profiles.firstOrNull?.id ?? '';
    pings.remove(id);
    await _saveStore();
    notifyListeners();
    return true;
  }

  Future<QeliPing> ping(QeliProfile p) async {
    final s = p.summary;
    final result = await QeliPlatform.ping(
      ini: p.ini,
      host: s.host,
      port: s.port,
      proto: s.proto,
    );
    pings[p.id] = result;
    notifyListeners();
    return result;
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
    if (!_state.running && !_busy) return;
    _poller = Timer.periodic(
      enginePollPeriod(foreground: _foreground),
      (_) => unawaited(refresh()),
    );
  }

  Future<void> refresh() async {
    final next = await QeliPlatform.state();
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
    notifyListeners();
  }

  /// Connects the selected profile. Throws StateError
  /// with a plain reason on gate/validation/arbitration
  /// failure; the tunnel itself reports through [state]
  /// (connected only when traffic is proven).
  Future<void> connect() async {
    if (_busy) return;
    if (!enabled()) {
      throw StateError(
        'The Qeli engine is off. Turn it on in Settings '
        'to connect Qeli profiles.',
      );
    }
    final profile = selected;
    if (profile == null) {
      throw StateError('No Qeli profile yet — import a qeli:// link first.');
    }
    final err = qeliIniError(profile.ini);
    if (err != null) throw StateError(err);
    final token = Object();
    _busyToken = token;
    final gen = ++_connectGen;
    _connectingId = profile.id;
    _lastError = null;
    notifyListeners();
    _syncPoller();
    try {
      final stopOthers = stopOtherEngine;
      if (stopOthers != null && !await stopOthers()) {
        throw StateError('Another engine did not stop, so Qeli did not start.');
      }
      if (gen != _connectGen) return; // superseded by disconnect
      await QeliPlatform.start(
        profileId: profile.id,
        name: profile.name,
        ini: profile.ini,
        killSwitch: killSwitchEnabled() || profile.summary.killSwitch,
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

  /// Confirmed disconnect: true only when the native
  /// stop verdict and a strict state read agree nothing
  /// is running (kill-switch hold counts as stopped-core
  /// but held TUN — reported through state, and a second
  /// disconnect releases it).
  Future<bool> disconnect() async {
    _connectGen++;
    final token = Object();
    _busyToken = token;
    notifyListeners();
    try {
      await QeliPlatform.stop();
      final st = await QeliPlatform.stateStrict();
      _state = st;
      return !st.running;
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
