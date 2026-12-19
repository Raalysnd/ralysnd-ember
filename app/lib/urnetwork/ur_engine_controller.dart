import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../atomic_json_store.dart';
import '../core/android_core.dart';
import '../core/poll_policy.dart';
import 'ur_platform.dart';
import 'urnetwork_client.dart';

/// The connect budget (build 2156): the SDK device builds
/// its provider grid in-process; on a filtered network the
/// first connect can take a while. The Lantern engine's
/// budget is the precedent.
const urConnectBudget = Duration(seconds: 240);

/// The give-up words for a connect that never landed.
String urGiveUpMessage() {
  return 'URnetwork did not connect in four minutes. Try again a '
      'little later.';
}

/// Owns the URnetwork engine's state for the UI (build
/// 2156), mirroring LanternController: fetches the platform
/// state (the :urnetwork process's published snapshot),
/// polls while the engine runs, derives the per-second
/// rates, and keeps the last failure verbatim.
///
/// Auth has no login UI: the engine reuses the build-2154
/// accounts. A connect resolves the account's device
/// session — the cached client JWT from the SecretStore
/// vault while it is fresh (see [urClientJwtCacheFresh]),
/// a new auth-client exchange when it is not — and hands
/// the JWT to the service as a start argument. Keys and
/// JWTs never touch the settings JSON, the state file or
/// a journal line.
class UrEngineController extends ChangeNotifier {
  UrState _state = const UrState();

  UrState get state => _state;

  /// Build 2205 (scans 24/25): real traffic proof for
  /// THIS session — the counters moved past their
  /// connected baseline. Cleared when the session ends.
  bool trafficProven = false;
  int? _proofBaseUp;
  int? _proofBaseDown;
  DateTime? _proofConnectedSince;
  bool _proofSettled = false;

  /// 2209 (rescan 2208 lane A, LA-1): proof belongs to
  /// ONE session. It used to clear only when a refresh
  /// poll observed not-connected, so the supported
  /// stop-then-start reconnect could inherit the old
  /// session's proof when the new session reported
  /// connected before any poll saw the gap (and kept
  /// it for the whole session when counters were not
  /// reported). Cleared at connect() entry (the
  /// Psiphon shape) and on a confirmed stop, so a new
  /// session always re-earns it.
  void _clearTrafficProof() {
    trafficProven = false;
    _proofBaseUp = null;
    _proofBaseDown = null;
    _proofConnectedSince = null;
    _proofSettled = false;
  }

  /// 2205r3 (R2-8): counter-proof bar, shared by the
  /// poll and the connect wait — settle, then real
  /// volume both ways (control traffic alone is neither).
  static const proofSettle = Duration(seconds: 5);
  static const proofDownBytes = 131072;
  static const proofUpBytes = 8192;

  String? _lastError;
  String? get lastError => _state.error ?? _lastError ?? storeError;

  /// Build 2169 (mobile analysis M-2): the options store's
  /// save outcome, on the build-2071 standard every other
  /// store-backed controller already keeps (aether /
  /// openvpn / psiphon): a failed save surfaces here (and
  /// through [lastError], which the page renders) until a
  /// save succeeds again. Until 2168 this controller's
  /// saves were silent — a failed write looked saved and
  /// quietly reverted on the next launch.
  String? storeError;

  Future<bool> Function()? stopOtherEngine;

  /// Set by the shell: the Settings kill switch — read at
  /// connect time; with it on, an unexpectedly dead
  /// session's TUN is held as a blackhole and the SDK
  /// device is told traffic must not fall back to local
  /// routes. Defaults to false when unwired.
  bool Function() killSwitchEnabled = () => false;

  /// Set by the shell: the build-2154 URnetwork accounts
  /// (labels + ids only — the keys stay in the vault).
  List<UrAccount> Function() accountsProvider = () => const [];

  /// The client seam (tests): builds the API client for
  /// one account key. Production is the real client.
  UrNetworkClient Function(String apiKey) clientFactory = (key) =>
      UrNetworkClient(apiKey: key);

  /// The vault seams (tests): the SecretStore statics in
  /// production.
  Future<bool> Function(String key, String value) secretStore =
      SecretStore.store;
  Future<String?> Function(String key) secretLoad = SecretStore.load;
  Future<void> Function(String key) secretDelete = SecretStore.delete;

  /// Test seams (build 2198): the connect budget and the
  /// stop wait, so the timeout/teardown paths are
  /// exercisable without waiting four minutes. Production
  /// keeps the constants.
  @visibleForTesting
  Duration connectBudget = urConnectBudget;
  @visibleForTesting
  Duration stopBudget = const Duration(seconds: 15);

  /// The account the live (or starting) session was
  /// started with (build 2198, High 27): account removal
  /// must know whether the SDK engine is running on the
  /// removed account. Null when no session of ours is up;
  /// a session adopted after an app restart is unknown
  /// here, and forgetAccount treats that conservatively.
  String? _sessionAccountId;

  Timer? _poller;

  /// The busy flag has an OWNER, as in the Lantern
  /// controller — connect() and disconnect() claim it with
  /// a token and release it only while the token is still
  /// theirs; disconnect() STEALS the claim.
  Object? _busyToken;
  bool get _busy => _busyToken != null;
  bool _startRequested = false;

  bool get connecting => _busy;

  int _lastUp = 0;
  int _lastDown = 0;
  DateTime? _lastTick;
  int upRate = 0;
  int downRate = 0;

  // ---- Persisted options (the Lantern precedent: an
  // options document beside the data dir, NOT the settings
  // JSON — nothing here is a credential) ----

  /// The account the engine connects with; '' = the first
  /// account. Only meaningful when more than one account
  /// exists (the picker shows only then).
  String accountId = '';

  /// The picked country's provider-locations id; '' =
  /// Best Available (the owner's one-tap default).
  String locationId = '';

  /// The picked country's display name + ISO code, kept
  /// with the id so the picker can render the choice
  /// before the catalogue is fetched.
  String locationName = '';
  String locationCode = '';

  /// The account a connect will use: the picked one when
  /// it still exists, else the first account, else null.
  UrAccount? get activeAccount {
    final accounts = accountsProvider();
    if (accounts.isEmpty) return null;
    for (final account in accounts) {
      if (account.id == accountId) return account;
    }
    return accounts.first;
  }

  Future<void> load() async {
    try {
      final doc = await (await _optionsStore()).read();
      if (doc != null) {
        accountId = (doc['accountId'] as String?) ?? '';
        locationId = (doc['locationId'] as String?) ?? '';
        locationName = (doc['locationName'] as String?) ?? '';
        locationCode = (doc['locationCode'] as String?) ?? '';
      }
    } catch (_) {}
    _state = await UrPlatform.state();
    _syncPoller();
    notifyListeners();
  }

  Future<void> _persistOptions() async {
    try {
      final store = await _optionsStore();
      await store.write({
        'accountId': accountId,
        'locationId': locationId,
        'locationName': locationName,
        'locationCode': locationCode,
      });
      // Build 2169 (mobile analysis M-2): the build-2071
      // surfacing standard — the store's write never
      // throws, so read its outcome: a failure surfaces on
      // the error surface and stays until a save succeeds.
      if (store.lastWriteError != null) {
        if (storeError != storeSaveFailedMessage) {
          storeError = storeSaveFailedMessage;
          notifyListeners();
        }
      } else if (storeError == storeSaveFailedMessage) {
        // A save landed: the save-failure complaint clears.
        storeError = null;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<AtomicJsonStore> _optionsStore() async {
    final filesDir = File(await AndroidCore.dataDir()).parent.path;
    return AtomicJsonStore(File('$filesDir/urnetwork_engine_options.json'));
  }

  Future<void> setAccount(String id) async {
    if (id == accountId) return;
    accountId = id;
    notifyListeners();
    await _persistOptions();
  }

  /// Picks the connect location: a catalogue row, or null
  /// for Best Available. Persisted; a live session is NOT
  /// switched — the pick applies to the next connect (the
  /// page says so).
  Future<void> setLocation(UrCountry? country) async {
    locationId = country?.locationId ?? '';
    locationName = country?.name ?? '';
    locationCode = country?.countryCode ?? '';
    notifyListeners();
    await _persistOptions();
  }

  // ---- The country catalogue ----

  List<UrCountry> countries = const [];
  bool countriesLoading = false;
  String? countriesError;

  /// Fetches the provider-locations catalogue through the
  /// active account (the same catalogue the 2154 source
  /// uses for its create sheet). A failure keeps the last
  /// good list and words itself plainly.
  Future<void> refreshCountries() async {
    final account = activeAccount;
    if (account == null || countriesLoading) return;
    countriesLoading = true;
    countriesError = null;
    notifyListeners();
    try {
      final client = await _clientFor(account);
      countries = await client.fetchCountries();
    } on UrNetworkException catch (e) {
      countriesError = e.message;
    } catch (_) {
      countriesError = 'The location list could not be loaded.';
    } finally {
      countriesLoading = false;
      notifyListeners();
    }
  }

  // ---- Session resolution (auth) ----

  Future<UrNetworkClient> _clientFor(UrAccount account) async {
    final key = await secretLoad(urNetworkVaultKey(account.id));
    if (key == null || key.isEmpty) {
      throw const UrNetworkException(
        UrErrorKind.keyRefused,
        'This account has no saved key — remove the account and add it again.',
      );
    }
    return clientFactory(key);
  }

  /// Resolves the account's device session for a connect:
  /// the vault-cached client JWT while it is fresh, else
  /// one auth-client exchange (which mints a NEW client —
  /// the superseded cached client is then removed from
  /// the account, best-effort, so exchanges do not pile
  /// clients up). The fresh session replaces the cache in
  /// the vault before it is used; a vault refusal fails
  /// the connect rather than starting on an uncached
  /// session that would re-exchange at every connect.
  Future<UrClientSession> resolveSession(
    UrAccount account, {
    int? nowMs,
  }) async {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final cached = decodeUrClientJwtCache(
      await secretLoad(urClientJwtVaultKey(account.id)),
    );
    if (urClientJwtCacheFresh(cached, now)) return cached!;
    final client = await _clientFor(account);
    final session = await client.exchangeClientSession();
    final stored = await secretStore(
      urClientJwtVaultKey(account.id),
      encodeUrClientJwtCache(session),
    );
    if (!stored) {
      throw StateError('The device session could not be saved to the vault.');
    }
    final superseded = cached?.clientId ?? '';
    if (superseded.isNotEmpty && superseded != session.clientId) {
      try {
        await client.removeProxy(superseded);
      } catch (_) {
        // Best-effort housekeeping only: a stale client on
        // the account never blocks a connect.
      }
    }
    return session;
  }

  /// Drops the account's cached session (a connect that
  /// ended in a platform error may have been rejected
  /// server-side; the next tap then re-exchanges instead
  /// of retrying a dead token).
  Future<void> _dropCachedSession(String forAccountId) async {
    try {
      await secretDelete(urClientJwtVaultKey(forAccountId));
    } catch (_) {}
  }

  // ---- Polling ----

  /// [poll] ticks notify only on change (2212 L7); an
  /// explicit refresh always republishes.
  Future<void> refresh({bool poll = false}) async {
    final before = _state;
    final beforeUp = upRate;
    final beforeDown = downRate;
    final beforeProven = trafficProven;
    _state = await UrPlatform.state();
    // Build 2205 (scans 24/25): proof bookkeeping.
    // 2205r3 (R2-8): the poll used to prove on ONE byte —
    // the connect path's settle+volume bar now applies
    // here too, so the Connected word/colour never rides
    // control traffic.
    if (!_state.connected) {
      _clearTrafficProof();
    } else if (_state.countersReported && !trafficProven) {
      _proofConnectedSince ??= DateTime.now();
      if (!_proofSettled) {
        if (DateTime.now().difference(_proofConnectedSince!) >= proofSettle) {
          _proofSettled = true;
          _proofBaseUp = _state.upBytes;
          _proofBaseDown = _state.downBytes;
        }
      } else if (_proofBaseUp != null &&
          _state.downBytes - _proofBaseDown! >= proofDownBytes &&
          _state.upBytes - _proofBaseUp! >= proofUpBytes) {
        trafficProven = true;
      }
    }
    // Build 2198: a session that is no longer running is
    // no longer ours to attribute to an account.
    if (!_state.running && !_startRequested) _sessionAccountId = null;
    _deriveRates(before);
    _syncPoller();
    // Build 2212 (L7): unchanged tick, no shell rebuild.
    if (!poll ||
        _state != before ||
        upRate != beforeUp ||
        downRate != beforeDown ||
        trafficProven != beforeProven) {
      notifyListeners();
    }
  }

  bool _foreground = true;

  void setForeground(bool fg) {
    if (fg == _foreground) return;
    _foreground = fg;
    if (_poller != null) {
      _poller!.cancel();
      _poller = null;
      _syncPoller();
    }
  }

  void _syncPoller() {
    final want = _state.running || _startRequested;
    if (want && _poller == null) {
      _poller = Timer.periodic(
        enginePollPeriod(foreground: _foreground),
        (_) => refresh(poll: true),
      );
    } else if (!want && _poller != null) {
      _poller!.cancel();
      _poller = null;
      upRate = 0;
      downRate = 0;
    }
  }

  void _deriveRates(UrState before) {
    final now = DateTime.now();
    final last = _lastTick;
    if (!before.running || !_state.running || last == null) {
      _lastUp = _state.upBytes;
      _lastDown = _state.downBytes;
      _lastTick = now;
      upRate = 0;
      downRate = 0;
      return;
    }
    final dt = now.difference(last).inMilliseconds / 1000.0;
    if (dt > 0) {
      upRate = ((_state.upBytes - _lastUp) / dt).round().clamp(0, 1 << 62);
      downRate = ((_state.downBytes - _lastDown) / dt).round().clamp(
        0,
        1 << 62,
      );
    }
    _lastUp = _state.upBytes;
    _lastDown = _state.downBytes;
    _lastTick = now;
  }

  // ---- Connect / disconnect ----

  int _startGen = 0;

  Future<void> connect() async {
    if (_busy) return;
    final gen = ++_startGen;
    final busyToken = Object();
    _busyToken = busyToken;
    _lastError = null;
    // 2209 (LA-1): a new connect never inherits the
    // previous session's proof (see _clearTrafficProof).
    _clearTrafficProof();
    _startRequested = true;
    notifyListeners();
    try {
      final account = activeAccount;
      if (account == null) {
        _lastError =
            'Add a URnetwork account first — Settings → URnetwork '
            'holds the accounts this engine connects with.';
        return;
      }
      final UrClientSession session;
      try {
        session = await resolveSession(account);
      } on UrNetworkException catch (e) {
        _lastError = e.message;
        return;
      } on StateError catch (e) {
        _lastError = e.message;
        return;
      }
      if (gen != _startGen) return;
      if (await stopOtherEngine?.call() == false) {
        _lastError =
            'Another engine did not stop, so URnetwork was '
            'not started. Disconnect it first, then connect '
            'again.';
        return;
      }
      if (gen != _startGen) return;
      // Build 2198 (2197 audit High 22): a session already
      // running is STOPPED first, so this connect's
      // account/location/kill-switch are the ones that
      // actually start. Up to 2197 the second START was
      // silently ignored by the service while this
      // controller waited on the OLD session's connected
      // verdict and claimed the new account/location. (The
      // service also restarts on a differing START now —
      // defence in depth for callers that do not come
      // through here — but the honest Dart shape is
      // stop-then-start, whose verdict cannot be the old
      // session's.) A kill-switch HOLD (not running) is
      // deliberately not stopped: the service keeps the
      // blackhole until the replacement TUN is up.
      await refresh();
      if (gen != _startGen) return;
      if (_state.running) {
        if (!await _stopAndAwait()) {
          _lastError =
              'The previous URnetwork session did not stop, so the '
              'new one was not started. Try Disconnect, then connect '
              'again.';
          return;
        }
        if (gen != _startGen) return;
      }
      _sessionAccountId = account.id;
      try {
        await _startAndAwait(session: session, account: account, gen: gen);
      } on StateError catch (e) {
        // Build 2198 (2197 audit High 6, UR half): a
        // connect that gives up — budget expired or the
        // platform reported failure — STOPS the engine
        // before surfacing the error. Up to 2197 the throw
        // escaped with the engine still starting, so the
        // next tap read as a disconnect instead of a retry
        // and the TUN sat capturing traffic for a session
        // the UI called failed.
        _lastError = e.message;
        if (gen == _startGen) {
          await _stopAndAwait();
          _sessionAccountId = null;
        }
      } catch (_) {
        _lastError = 'URnetwork could not be started.';
        if (gen == _startGen) {
          await _stopAndAwait();
          _sessionAccountId = null;
        }
      }
    } finally {
      if (identical(_busyToken, busyToken)) {
        _busyToken = null;
        _startRequested = false;
      }
      await refresh();
    }
  }

  Future<void> _startAndAwait({
    required UrClientSession session,
    required UrAccount account,
    int gen = 0,
  }) async {
    if (gen != _startGen) return;
    await UrPlatform.setOn(
      on: true,
      jwt: session.jwt,
      locationId: locationId,
      locationName: locationName,
      locationCode: locationCode,
      killSwitch: killSwitchEnabled(),
    );
    final started = DateTime.now();
    while (true) {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (gen != _startGen) {
        await UrPlatform.stop();
        return;
      }
      await refresh();
      // Honesty rule: "connected" is the SDK device's own
      // verdict in the published state, nothing local.
      // Build 2198 (High 22): it must also be THIS
      // request's session — the published reqName/reqCode
      // echo the location the service was asked for, so a
      // connected verdict for a different location is not
      // claimed as this connect's success.
      if (_state.connected &&
          _state.reqName == locationName &&
          _state.reqCode == locationCode) {
        // Build 2205 (scan 16): connected is the SDK's
        // flag; traffic counters moving is the proof.
        // Bounded wait; unproven stays up but surfaces,
        // never a plain success. (No SOCKS face exists
        // for a request-level proof in this shape.)
        if (_state.countersReported) {
          // 2205r2 (N8): the UID counter counts the SDK's
          // own control traffic — settle 3 s, rebase, then
          // require real volume, not one byte. Bounded;
          // unproven stays up (never torn down on proof).
          final proofDeadline = DateTime.now().add(const Duration(seconds: 25));
          await Future<void>.delayed(proofSettle);
          if (gen != _startGen) {
            await UrPlatform.stop();
            return;
          }
          await refresh();
          final baseUp = _state.upBytes;
          final baseDown = _state.downBytes;
          bool moved() =>
              _state.downBytes - baseDown >= proofDownBytes &&
              _state.upBytes - baseUp >= proofUpBytes;
          var proven = moved();
          while (!proven &&
              _state.connected &&
              DateTime.now().isBefore(proofDeadline)) {
            if (gen != _startGen) {
              await UrPlatform.stop();
              return;
            }
            await Future<void>.delayed(const Duration(milliseconds: 600));
            await refresh();
            proven = moved();
          }
          if (gen != _startGen) return;
          if (_state.connected && proven) trafficProven = true;
          if (_state.connected && !proven) {
            _lastError =
                'URnetwork connected, but no traffic has '
                'moved yet — the session is unproven.';
          }
        }
        return;
      }
      if (_state.error != null && !_state.running) {
        await _dropCachedSession(account.id);
        throw StateError(_state.error!);
      }
      if (DateTime.now().difference(started) >= connectBudget) {
        throw StateError(urGiveUpMessage());
      }
    }
  }

  /// Stops the engine and waits (bounded) for the
  /// published state to agree. True only when the engine
  /// actually stopped — build 2198 (2197 audit, Medium):
  /// up to 2197 disconnect() waited out its deadline and
  /// returned silently either way, so a session that
  /// refused to stop read as disconnected.
  Future<bool> _stopAndAwait() async {
    try {
      await UrPlatform.stop();
    } catch (_) {}
    final deadline = DateTime.now().add(stopBudget);
    var polls = 0;
    while (true) {
      var strictOk = false;
      try {
        _state = await UrPlatform.stateStrict();
        strictOk = true;
        notifyListeners();
      } catch (_) {
        // A failed read confirms nothing (2205r2 scan 5).
      }
      if (strictOk && !_state.running) {
        // 2209 (LA-1): a confirmed stop ends the proof
        // with the session — _stopAndAwait writes _state
        // directly and never refreshes, so the poll's
        // not-connected clear may never be observed.
        _clearTrafficProof();
        return true;
      }
      if (!DateTime.now().isBefore(deadline)) return false;
      if (++polls % 5 == 0) {
        try {
          await UrPlatform.stop();
        } catch (_) {}
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
  }

  /// 2205r2 (N2): true only on a confirmed stop.
  Future<bool> disconnect() async {
    _startGen++;
    final busyToken = Object();
    _busyToken = busyToken;
    _startRequested = false;
    notifyListeners();
    try {
      final stopped = await _stopAndAwait();
      if (stopped) {
        _sessionAccountId = null;
        if (_lastError != null &&
            _lastError!.startsWith('URnetwork did not stop')) {
          _lastError = null;
        }
      } else {
        // The engine is still running: say so, keep the
        // session attribution, and let the state (running)
        // contradict any "disconnected" reading.
        _lastError =
            'URnetwork did not stop — the session is still running. '
            'Try Disconnect again.';
      }
      return stopped;
    } finally {
      if (identical(_busyToken, busyToken)) _busyToken = null;
      await refresh();
    }
  }

  /// Account removal's engine half (build 2198, 2197
  /// audit High 27). Call BEFORE the account record and
  /// its API key are deleted, so the cached client can
  /// still be revoked server-side:
  ///  - a live session running on this account is
  ///    disconnected (a session whose account is unknown
  ///    to this controller — adopted after an app restart
  ///    — is disconnected too when this account is the
  ///    picked one, the only attribution available);
  ///  - the cached client is removed from the account
  ///    (best-effort: the JWT dies with its client);
  ///  - the cached JWT is deleted from the vault — up to
  ///    2197 removal deleted only the API key and left a
  ///    working JWT behind;
  ///  - a pick pointing at the removed account clears.
  Future<void> forgetAccount(String accountId) async {
    await refresh();
    final runningOnIt =
        _state.running &&
        (_sessionAccountId == accountId ||
            (_sessionAccountId == null && this.accountId == accountId));
    if (runningOnIt) await disconnect();
    final cached = decodeUrClientJwtCache(
      await secretLoad(urClientJwtVaultKey(accountId)),
    );
    if (cached != null && cached.clientId.isNotEmpty) {
      UrAccount? account;
      for (final a in accountsProvider()) {
        if (a.id == accountId) account = a;
      }
      if (account != null) {
        try {
          final client = await _clientFor(account);
          await client.removeProxy(cached.clientId);
        } catch (_) {
          // Best-effort revocation: the vault deletion
          // below still removes the credential locally.
        }
      }
    }
    await _dropCachedSession(accountId);
    if (this.accountId == accountId) {
      this.accountId = '';
      notifyListeners();
      await _persistOptions();
    }
  }

  // ---- Logs (diagnostics) ----

  /// The engine's on-disk logs: the :urnetwork service's
  /// own journal (lifecycle lines — names and stages only,
  /// never a credential) plus the shared crash.log tail.
  Future<String> readLogs() async {
    final filesDir = File(await AndroidCore.dataDir()).parent.path;
    final out = StringBuffer();
    final journal = File('$filesDir/urnetwork/service.log');
    out.writeln('══ urnetwork service.log ══');
    try {
      if (await journal.exists()) {
        final lines = await journal.readAsLines();
        out.writeln(
          lines.skip(lines.length > 300 ? lines.length - 300 : 0).join('\n'),
        );
      } else {
        out.writeln('(none yet)');
      }
    } catch (e) {
      out.writeln('($e)');
    }
    out.writeln();
    final crash = File('$filesDir/crash.log');
    out.writeln('══ crash.log ══');
    try {
      if (await crash.exists()) {
        final text = await crash.readAsString();
        final lines = text.split('\n');
        out.writeln(
          lines.skip(lines.length > 300 ? lines.length - 300 : 0).join('\n'),
        );
      } else {
        out.writeln('(none yet)');
      }
    } catch (e) {
      out.writeln('($e)');
    }
    out.writeln();
    return out.toString();
  }

  Future<void> clearLogs() async {
    final filesDir = File(await AndroidCore.dataDir()).parent.path;
    try {
      await File('$filesDir/urnetwork/service.log').writeAsString('');
    } catch (_) {}
    try {
      await File('$filesDir/crash.log').writeAsString('');
    } catch (_) {}
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }
}
