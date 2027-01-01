import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../atomic_json_store.dart';
import '../core/android_core.dart';
import '../core/poll_policy.dart';
import 'qeli_link.dart';
import 'qeli_platform.dart';

/// Owns the Qeli engine's state for the UI (build 2209,
/// owner pick): imported profiles (noBackupFilesDir/qeli/
/// state.json carrying the SCRUBBED INI only — the
/// credential values ride the device vault, build 2209
/// round 2 L-2209-1, fail-closed like OpenVPN/Xray), the
/// platform state poll, and the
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
  bool _migratePlaintextSecrets = false;

  /// Build 2262 (scan H2): profile ids whose vault read
  /// FAILED at load — their in-memory blank secrets are
  /// unknown, not absent, so [_saveStore] must never
  /// delete their vault entries as "stale". Cleared per
  /// profile by a later successful vault write.
  final Set<String> _vaultLoadFailed = {};

  /// One profile's vaulted INI secrets; a missing or
  /// damaged blob reads as none (validation then refuses
  /// the credential-less profile honestly). A failed READ
  /// is recorded in [_vaultLoadFailed] (scan H2).
  Future<Map<String, String>> _vaultSecretsOf(String id) async {
    final checked = await SecretStore.loadChecked(qeliSecretsVaultKey(id));
    if (!checked.ok) {
      _vaultLoadFailed.add(id);
      return const {};
    }
    _vaultLoadFailed.remove(id);
    final raw = checked.value;
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return {
          for (final e in decoded.entries)
            if (e.key is String && e.value is String)
              e.key as String: e.value as String,
        };
      }
    } catch (_) {
      // Damaged blob: no secrets, named by validation.
    }
    return const {};
  }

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
          // Build 2209 round 2 (L-2209-1): rehydrate the
          // vaulted credentials into memory (the document
          // carries them blanked); a pre-vault document
          // still carrying them plaintext is migrated by
          // the re-save below (vault-first, fail-closed).
          var migrated = false;
          final hydrated = <QeliProfile>[];
          for (final profile in profiles) {
            if (extractQeliSecrets(profile.ini).isNotEmpty) {
              migrated = true;
            }
            hydrated.add(
              QeliProfile(
                id: profile.id,
                name: profile.name,
                ini: applyQeliSecrets(
                  profile.ini,
                  await _vaultSecretsOf(profile.id),
                ),
              ),
            );
          }
          profiles = hydrated;
          _migratePlaintextSecrets = migrated;
        }
      }
    } catch (_) {
      // Defaults in memory; the store error surface above
      // already named a damaged/unreadable file.
    }
    _loaded = true;
    if (_migratePlaintextSecrets) {
      _migratePlaintextSecrets = false;
      await _saveStore();
    }
    _state = await QeliPlatform.state();
    _syncPoller();
    notifyListeners();
  }

  /// Build 2262 (scan 14): true only when the document
  /// (and every vault write it depends on) landed —
  /// callers propagate the failure instead of reporting
  /// a save that never happened.
  Future<bool> _saveStore() async {
    if (!_loaded || _storeProtected) return false;
    // Build 2209 round 2 (L-2209-1): vault every
    // profile's credentials FIRST; the document is
    // written scrubbed only when every vault write
    // landed. A vault failure writes NOTHING (the
    // previous document stays, the failure surfaces,
    // the next save retries) — never plaintext.
    for (final profile in profiles) {
      final secrets = extractQeliSecrets(profile.ini);
      if (secrets.isEmpty) {
        // Build 2262 (scan H2): blank because the vault
        // read FAILED is not "removed" — never delete the
        // real entry on that evidence.
        if (_vaultLoadFailed.contains(profile.id)) continue;
        // No credential in memory: clear any stale vault
        // entry so a removed password cannot resurrect.
        if (!await SecretStore.deleteChecked(
          qeliSecretsVaultKey(profile.id),
        )) {
          storeError =
              'Could not update the Qeli profile securely '
              '(device vault unavailable) — nothing was '
              'written unencrypted.';
          notifyListeners();
          return false;
        }
        continue;
      }
      final ok = await SecretStore.store(
        qeliSecretsVaultKey(profile.id),
        jsonEncode(secrets),
      );
      if (!ok) {
        storeError =
            'Could not save the Qeli profile securely '
            '(device vault unavailable) — nothing was '
            'written unencrypted.';
        notifyListeners();
        return false;
      }
      // A landed vault write supersedes a failed read.
      _vaultLoadFailed.remove(profile.id);
    }
    final store = await _atomicStore();
    await store.write({
      'version': 1,
      'selectedId': selectedId,
      'profiles': [
        for (final p in profiles)
          QeliProfile(
            id: p.id,
            name: p.name,
            ini: scrubQeliIni(p.ini),
          ).toJson(),
      ],
    });
    storeError = store.lastWriteError == null ? null : storeSaveFailedMessage;
    if (storeError != null) notifyListeners();
    return store.lastWriteError == null;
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
    if (qeliHasControlChars(label)) {
      throw const FormatException(
        'The Qeli label contains control characters.',
      );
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
    if (!await _saveStore()) {
      notifyListeners();
      throw FormatException(
        storeError ?? 'The Qeli profile could not be saved.',
      );
    }
    notifyListeners();
    return profile;
  }

  Future<void> addManual(QeliProfile profile) async {
    if (qeliHasControlChars(profile.name)) {
      throw const FormatException(
        'The Qeli label contains control characters.',
      );
    }
    final err = qeliIniError(profile.ini);
    if (err != null) throw FormatException(err);
    profiles = [...profiles, profile];
    selectedId = profile.id;
    if (!await _saveStore()) {
      notifyListeners();
      throw FormatException(
        storeError ?? 'The Qeli profile could not be saved.',
      );
    }
    notifyListeners();
  }

  Future<void> select(String id) async {
    selectedId = id;
    await _saveStore();
    notifyListeners();
  }

  /// Deletes [id]; refuses the live/connecting profile.
  Future<bool> delete(String id) async {
    // M-2209-2: a kill-switch-held profile is live too.
    if (_state.heldOrRunning && _state.profileId == id) return false;
    if (_connectingId == id) return false;
    final previousProfiles = profiles;
    final previousSelectedId = selectedId;
    final previousPing = pings[id];
    profiles = [
      for (final p in profiles)
        if (p.id != id) p,
    ];
    if (selectedId == id) selectedId = profiles.firstOrNull?.id ?? '';
    pings.remove(id);
    // Build 2259 (Low): save BEFORE the vault delete —
    // if the document write fails, the profile
    // resurrects WITH its secrets, never without.
    // L-2209-1: the vault entry goes with the profile.
    // Build 2262 (scan 14): the vault entry is destroyed
    // ONLY after a confirmed document write, and the
    // delete's own verdict is the return value.
    if (!await _saveStore()) {
      // Build 2262 CI fix: the write did not land, so the
      // profile still exists on disk — restore it in
      // memory too instead of showing a deletion that
      // resurrects on the next load.
      profiles = previousProfiles;
      selectedId = previousSelectedId;
      if (previousPing != null) pings[id] = previousPing;
      notifyListeners();
      return false;
    }
    _vaultLoadFailed.remove(id);
    final vaultGone = await SecretStore.deleteChecked(
      qeliSecretsVaultKey(id),
    );
    notifyListeners();
    return vaultGone;
  }

  /// Build 2225 (Low B5): in-flight pings coalesce
  /// per profile — duplicate taps raced two
  /// platform pings and the slower verdict won.
  final Map<String, Future<QeliPing>> _pinging = {};
  bool isPinging(String id) => _pinging.containsKey(id);

  Future<QeliPing> ping(QeliProfile p) {
    final inFlight = _pinging[p.id];
    if (inFlight != null) return inFlight;
    final future = () async {
      try {
        final s = p.summary;
        final result = await QeliPlatform.ping(
          ini: p.ini,
          host: s.host,
          port: s.port,
          proto: s.proto,
        );
        pings[p.id] = result;
        return result;
      } finally {
        _pinging.remove(p.id);
        notifyListeners();
      }
    }();
    _pinging[p.id] = future;
    notifyListeners();
    return future;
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

  /// [poll] ticks notify only on change (2212 L7); an
  /// explicit refresh always republishes.
  Future<void> _refreshOnce({bool poll = false}) async {
    final before = _state;
    final beforeUp = upRate;
    final beforeDown = downRate;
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
    // Build 2212 (L7): unchanged tick, no shell rebuild.
    if (!poll ||
        _state != before ||
        upRate != beforeUp ||
        downRate != beforeDown) {
      notifyListeners();
    }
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
    // M-2209-2: a kill-switch hold is a live TUN; a
    // fresh connect releases it first (confirmed), or
    // refuses — never starts over the held slot.
    if (_state.killSwitchHeld && !_state.running) {
      if (!await disconnect()) {
        throw StateError(
          'The Qeli kill switch is holding the tunnel '
          'and did not release, so Qeli did not start.',
        );
      }
    }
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
  /// is running AND no kill-switch hold remains
  /// (M-2209-2: a held TUN is not a stopped engine —
  /// reporting it stopped let the next engine claim
  /// the slot over blocked traffic).
  Future<bool> disconnect() async {
    _connectGen++;
    final token = Object();
    _busyToken = token;
    notifyListeners();
    try {
      await QeliPlatform.stop();
      final st = await QeliPlatform.stateStrict();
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
