import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/poll_policy.dart';
import '../atomic_json_store.dart';
import '../log_tail.dart';
import '../core/android_core.dart';
import '../xray/lantern_import.dart';
import 'lantern_platform.dart';
import 'lantern_private.dart';

/// The connect budget (build 2129): the gomobile core
/// fetches its server list in-process at init; a first fetch
/// on a filtered network can take minutes, and the list is
/// needed only once — later connects reuse the core's kept
/// list and land in seconds. The pre-2129 warm/cold ladder
/// and its WARP-leg bootstrap died with the CLI subprocess
/// contract they drove (the leg rerouted a stdin the new
/// core does not have).
const lanternConnectBudget = Duration(seconds: 240);

/// Build 2229 (owner verdict 2026-12-22: Lantern does
/// not connect at all on 2228): the 2228 sustained-error
/// cut (12 s of published error while unconnected ->
/// stop + throw) is REMOVED. The published error can be
/// stale/transient — a failed server-list fetch or live
/// switch sets it while the session runs, and the native
/// reapply path never cleared it — so a slow core redial
/// under filtering (the owner's 2227 symptom: connects,
/// slowly) was torn down at 12 s instead of landing
/// inside the 240 s budget, exactly as pre-2228. The
/// connect loop again waits out [lanternConnectBudget];
/// only a truly dead session (native fail(), stage
/// 'error') fails fast.

/// Build 2228 cut the proof wait 20 s -> 8 s; build
/// 2232 restores 20 s: the earliest native proof lands
/// around 10.5 s (settle + counters), so an 8 s wait
/// stamped every healthy session Unproven before proof
/// could possibly arrive. A session still unproven
/// after 20 s stays up and surfaces as Unproven —
/// only the wait is honest again.
const lanternProofWait = Duration(seconds: 20);

/// Build 2232: fleet-readiness budget. After a core
/// state reset the fleet re-fetches from nothing; an
/// Automatic/pinned connect into an empty server list
/// is a connect into the void (tunnel up, no exit).
/// The connect waits this long for a non-empty list,
/// then fails in plain words instead.
const lanternFleetWait = Duration(seconds: 60);

/// Build 2159 (S-3): the SecretStore vault key holding the
/// Lantern private-server key (the lantern:// link token —
/// the owner's most sensitive single-server secret). Before
/// this build the key sat PLAINTEXT in lantern_options.json;
/// now it lives only in the vault, like every other service's
/// secret. Build 2205 round 2 (scan 44): fail-closed like
/// Xray/OpenVPN — a failed vault write writes NOTHING (the
/// previous document stays, the key stays in memory, the
/// failure surfaces, the next save retries); the plaintext
/// fallback document is gone.
const lanternPrivateKeyVaultKey = 'lantern_private_key';

/// Build 2159 (S-3): the legacy plaintext key a pre-2159
/// options document may still carry ("" when it carries
/// none). Pure, so the migration is testable off the
/// controller.
String lanternKeyFromDoc(Map<String, dynamic> doc) =>
    (doc['privateKey'] as String?) ?? '';

/// Build 2159 (S-3): [doc] with the private-server key
/// removed — the shape every post-2159 write takes once the
/// key is safe in the vault, and the shape a legacy document
/// is rewritten to by the load-time migration. Every other
/// field rides through untouched.
Map<String, dynamic> lanternDocWithoutKey(Map<String, dynamic> doc) =>
    Map<String, dynamic>.of(doc)..remove('privateKey');

/// Build 2205 round 2 (scan 44): fail-closed vault policy
/// for the Lantern options document — the document may be
/// written only when there is no key to vault or the vault
/// write landed. Pure, mirroring storeDocumentMayPersist.
bool lanternOptionsMayPersist({
  required bool hasPrivateKey,
  required bool vaultWriteOk,
}) => !hasPrivateKey || vaultWriteOk;

/// Build 2205 round 2 (scan 44): the options document shape
/// — it NEVER carries the private key, on any path. Pure.
Map<String, dynamic> lanternOptionsDoc({
  required bool privateMode,
  required String privateName,
  required String privateCountry,
  required String privateCode,
  required String selectedTag,
  required bool smartRouting,
}) => {
  'privateMode': privateMode,
  'privateName': privateName,
  'privateCountry': privateCountry,
  'privateCode': privateCode,
  'selectedTag': selectedTag,
  'smartRouting': smartRouting,
};

/// Build 2205 (scan 10): a private-registration verdict
/// belongs to ONE tag (`ok|<tag>|<stamp>` /
/// `error|<tag>|<words>`). A verdict for another tag —
/// an earlier registration landing late over a live
/// session — is not this attempt's verdict.
bool lanternVerdictOkFor(String result, String tag) {
  final parts = result.split('|');
  // 2205r2 (N18): the tag rides URL-encoded (a '|' in it
  // broke the framing); plain tags decode to themselves.
  return parts.length >= 2 &&
      parts[0] == 'ok' &&
      _verdictTagMatches(parts[1], tag);
}

String? lanternVerdictErrorFor(String result, String tag) {
  final parts = result.split('|');
  if (parts.length >= 3 &&
      parts[0] == 'error' &&
      _verdictTagMatches(parts[1], tag)) {
    return parts.sublist(2).join('|');
  }
  return null;
}

bool _verdictTagMatches(String encoded, String tag) {
  if (encoded == tag) return true;
  try {
    return Uri.decodeQueryComponent(encoded) == tag;
  } catch (_) {
    return false;
  }
}

/// The give-up words for a connect that never landed.
String lanternGiveUpMessage() {
  return 'Lantern did not connect in four minutes. Try again a '
      'little later — the first server list is needed only once, '
      'and later connects take seconds.';
}

/// Owns the Lantern engine's state for the UI, mirroring
/// PsiphonController: fetches the platform state (the
/// :lantern process's published snapshot), polls while the
/// engine runs, derives the per-second rates, and keeps the
/// last failure verbatim so the UI can show it loudly.
/// Build 2259 (scan M10): whether the supervision
/// poller stays armed after [failures] consecutive
/// state-read failures. A session that was live (or a
/// start in flight) keeps its poller and retries —
/// a transient channel failure must not kill
/// supervision and freeze the card on a dead sample.
/// A never-live controller retries a bounded number
/// of times (the initial read racing process start),
/// then stands down. Pure, unit-locked.
bool lanternStateRetryKeepsPoller({
  required int failures,
  required bool wasLive,
}) => failures > 0 && (wasLive || failures <= 15);

class LanternController extends ChangeNotifier {
  LanternState _state = const LanternState();

  /// Build 2259 (scan M10): consecutive state-read
  /// failures; reset by any successful read.
  int _stateReadFailures = 0;

  LanternState get state => _state;

  /// The captured platform error of the last failed start, when
  /// the state itself carries none.
  String? _lastError;
  String? get lastError => _state.error ?? _lastError ?? storeError;

  /// Build 2231: the unproven-session notice is NOT an
  /// error. It used to ride [_lastError], so when the
  /// session later ended (core death, user disconnect,
  /// arbitration) the failure card showed it under
  /// "The Lantern engine failed to start" — the engine
  /// had started and reported connected; only traffic
  /// proof was missing (owner screenshot 2026-12-22).
  /// The notice now lives apart and reads only while
  /// the session is actually up and unproven; a later
  /// proof, disconnect or death clears it, and a death
  /// publishes its own real error natively.
  String? _unprovenNotice;
  String? get unprovenNotice =>
      (_state.connected && !_state.proven) ? _unprovenNotice : null;

  /// Build 2169 (mobile analysis M-2): the options store's
  /// save outcome, on the build-2071 standard every other
  /// store-backed controller already keeps (aether /
  /// openvpn / psiphon): a failed save surfaces here (and
  /// through [lastError], which the page renders) until a
  /// save succeeds again. Until 2168 this controller's
  /// saves were silent — a failed write looked saved and
  /// quietly reverted on the next launch.
  String? storeError;

  /// Build 2195 (analysis M5), fail-closed since 2205
  /// round 2 (scan 44): true while the last vault write
  /// failed and options are therefore not being saved —
  /// surfaced via [storeError], never silent.
  bool vaultWriteFailed = false;

  Future<bool> Function()? stopOtherEngine;

  /// Set by the shell: the global tunnel MTU (build 2038, queue 2f) —
  /// the Xray settings value, read at connect time. Defaults to 1500
  /// (the unchanged behaviour) when unwired.
  int Function() tunnelMtu = () => 1500;

  /// Set by the shell: the tunnel's DNS (build 2057, audit §6
  /// engine low) — the Xray settings localDns, read at connect
  /// time. Defaults to 1.1.1.1 (the unchanged behaviour) when
  /// unwired.
  String Function() localDns = () => '1.1.1.1';

  /// Set by the shell: the Settings kill switch (build
  /// 2125, audit A25-04) — read at connect time and passed
  /// to the TUN start; with it on, an unexpectedly dead
  /// session's TUN is held as a blackhole instead of
  /// being closed to direct traffic. Defaults to false
  /// when unwired.
  bool Function() killSwitchEnabled = () => false;

  /// Build 2198 (audit H4): set by the shell — the Xray
  /// settings ipv6Route choice, read at connect time like
  /// Psiphon's tunnelIpv6. Until this build Lantern never
  /// received it and always ran IPv6-on. Defaults to true
  /// (the unchanged behaviour) when unwired; the shell
  /// wiring is `_lantern.tunnelIpv6 = () =>
  /// _xray.settings.ipv6Route;` beside _psiphon's.
  /// OWNER GUARD: ipv6Route defaults OFF, so wiring this
  /// flips Lantern's working IPv6-on behaviour by default
  /// — do not wire it in 2198 without an owner device
  /// test; the callback + bridge support land first.
  bool Function() tunnelIpv6 = () => true;

  Timer? _poller;

  /// Build 2097 (post-2096 audit C4): the busy flag has an
  /// OWNER, as in the OpenVPN/Aether controllers — connect()
  /// and disconnect() claim it with a token and release it
  /// only while the token is still theirs; disconnect()
  /// STEALS the claim (the superseding operation).
  Object? _busyToken;
  bool get _busy => _busyToken != null;
  bool _startRequested = false;

  bool get connecting => _busy;

  // The last poll's counters, for the per-second rates.
  int _lastUp = 0;
  int _lastDown = 0;
  DateTime? _lastTick;
  int upRate = 0;
  int downRate = 0;

  Future<void> load() async {
    // The persisted options: the server mode + the private
    // server's key and confirmed identity, the picked server
    // tag and the smart-routing toggle (build 2129).
    try {
      final store = await _optionsStore();
      final doc = await store.read();
      if (doc != null) {
        privateMode = doc['privateMode'] == true;
        // Build 2159 (S-3): the key itself is resolved after
        // the document fields below — see the vault block
        // after this one.
        privateName = (doc['privateName'] as String?) ?? '';
        privateCountry = (doc['privateCountry'] as String?) ?? '';
        privateCode = (doc['privateCode'] as String?) ?? '';
        selectedTag = (doc['selectedTag'] as String?) ?? '';
        // DEFAULT OFF: an absent key is off, and the core is
        // forced off at every init regardless (bridge init).
        // Build 2149 (audit A43-27): a stored ON is now
        // actually re-applied — here at load (the service
        // initializes the core to apply it) and again on
        // every connect (the start intent carries it and
        // startTunnel applies it after init). Before this
        // build nothing re-applied it: the comment above
        // claimed a page-open re-application that did not
        // exist, and the core's init reset silently undid
        // the stored choice.
        smartRouting = doc['smartRouting'] == true;
        if (smartRouting) {
          try {
            await LanternPlatform.setSmartRouting(true);
          } catch (_) {}
        }
      }
      // Build 2159 (S-3): the private-server key comes from
      // the SecretStore vault, never the document — except a
      // legacy pre-2159 document that still carries it in
      // plaintext. That legacy value is used as-is and, when
      // the vault accepts it, the document is rewritten
      // WITHOUT the key (self-migrating); when the vault
      // write fails the document value is kept and the
      // document left untouched, so the token is never lost.
      // No key in the document (the post-2159 shape, or no
      // document at all) — the vault is the source.
      final legacyKey = doc == null ? '' : lanternKeyFromDoc(doc);
      // Build 2159 (adversarial review M-3): the vault wins
      // whenever it holds a key. A legacy document value may
      // be STALE — it survives in the document only when a
      // past document write failed after a successful vault
      // write — so it must never overwrite the vaulted key;
      // it migrates only when the vault is empty (the true
      // pre-2159 store), and a stale copy left in the
      // document is scrubbed on this load.
      final vaultKey = await SecretStore.load(lanternPrivateKeyVaultKey);
      if (vaultKey != null && vaultKey.isNotEmpty) {
        privateKey = vaultKey;
        if (doc != null && legacyKey.isNotEmpty) {
          try {
            await store.write(lanternDocWithoutKey(doc));
          } catch (_) {}
        }
      } else if (doc != null && legacyKey.isNotEmpty) {
        privateKey = legacyKey;
        if (await SecretStore.store(lanternPrivateKeyVaultKey, legacyKey)) {
          try {
            await store.write(lanternDocWithoutKey(doc));
          } catch (_) {}
        } else {
          // Build 2205 round 2 (scan 44): fail-closed — the
          // pre-existing legacy document is left untouched
          // (rewriting it without the key before the vault
          // holds it would lose the token; writing the key
          // again is the plaintext fallback, now banned),
          // the key stays in memory, and the failure
          // surfaces instead of passing silently. The next
          // save retries the vault.
          vaultWriteFailed = true;
          storeError = vaultWriteFailedMessage;
        }
      } else {
        privateKey = vaultKey ?? '';
      }
    } catch (_) {}
    // Build 2259 (scan M10): strict read — a transient
    // failure keeps the previous sample and arms the
    // retry poller instead of reading as stopped.
    try {
      _state = await LanternPlatform.stateStrict();
      _stateReadFailures = 0;
    } catch (_) {
      _stateReadFailures++;
    }
    _syncPoller();
    notifyListeners();
  }

  /// Writes the whole options document: the store replaces
  /// the document on write, so every writer carries every
  /// field.
  Future<void> _persistOptions() async {
    try {
      // Build 2205 round 2 (scan 44): FAIL-CLOSED, the
      // Xray/OpenVPN standard. The private-server key goes
      // to the SecretStore vault FIRST; when that write
      // fails, NOTHING is written — the previous document
      // stays on disk, the key stays in memory for the
      // session, the failure surfaces, and the next save
      // retries. The pre-2205 plaintext fallback (key
      // written into lantern_options.json) is gone. An
      // empty key is a cleared private server: the vault
      // entry is deleted and the document carries no key.
      var vaultOk = true;
      if (privateKey.isEmpty) {
        await SecretStore.delete(lanternPrivateKeyVaultKey);
      } else {
        vaultOk = await SecretStore.store(
          lanternPrivateKeyVaultKey,
          privateKey,
        );
      }
      if (!lanternOptionsMayPersist(
        hasPrivateKey: privateKey.isNotEmpty,
        vaultWriteOk: vaultOk,
      )) {
        if (!vaultWriteFailed) {
          vaultWriteFailed = true;
          storeError = vaultWriteFailedMessage;
          notifyListeners();
        }
        return;
      }
      if (vaultWriteFailed) {
        vaultWriteFailed = false;
        if (storeError == vaultWriteFailedMessage) storeError = null;
        notifyListeners();
      }
      final store = await _optionsStore();
      await store.write(
        lanternOptionsDoc(
          privateMode: privateMode,
          privateName: privateName,
          privateCountry: privateCountry,
          privateCode: privateCode,
          selectedTag: selectedTag,
          smartRouting: smartRouting,
        ),
      );
      // Build 2169 (mobile analysis M-2): the build-2071
      // surfacing standard — the store's write never
      // throws, so read its outcome: a failure surfaces on
      // the error surface and stays until a save succeeds.
      if (store.lastWriteError != null) {
        if (storeError != storeSaveFailedMessage && !vaultWriteFailed) {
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
    return AtomicJsonStore(File('$filesDir/lantern_options.json'));
  }

  /// Build 2228 (battery): consecutive refreshes whose
  /// byte counters did not move, and the earliest moment
  /// the periodic poller may execute again. A settled
  /// (connected + proven) foreground session idle for
  /// [settledIdleTicksToStretch] ticks stretches its
  /// poll executions from 2 s to 5 s (poll_policy
  /// settledSessionPollPeriod) — each execution is a
  /// channel round-trip plus the native state-file read
  /// and JSON parse, server-list string included. The
  /// timer itself keeps its base period and simply
  /// skips executions that are not due; connect/proof
  /// loops call [refresh] directly and are never gated.
  int _idlePollTicks = 0;
  int _nextPollDueMs = 0;

  Future<void> refresh() async {
    final before = _state;
    final beforeUpRate = upRate;
    final beforeDownRate = downRate;
    // Build 2259 (scan M10): a transient state-read
    // failure keeps the last sample and the poller
    // (retry next tick) — up to 2258 state() read a
    // failure as STOPPED, _syncPoller killed
    // supervision, and a live session froze on screen.
    try {
      _state = await LanternPlatform.stateStrict();
      _stateReadFailures = 0;
    } catch (_) {
      _stateReadFailures++;
      _syncPoller();
      return;
    }
    // Build 2231: proof landed or the session ended —
    // the unproven notice has nothing left to say.
    if (_state.proven || !_state.connected) {
      _unprovenNotice = null;
    }
    // Build 2228 (battery): idle accounting for the
    // settled-session poll stretch. Counters moving —
    // or no running session at all — resets it, so the
    // first busy tick restores the 2 s cadence.
    if (_state.running &&
        before.running &&
        _state.upBytes == before.upBytes &&
        _state.downBytes == before.downBytes) {
      _idlePollTicks++;
    } else {
      _idlePollTicks = 0;
    }
    _deriveRates(before);
    _syncPoller();
    // Build 2209 (battery): an unchanged sample (state +
    // rates) does not rebuild the shell — an idle Lantern
    // session's 2 s foreground / 30 s background poll was
    // a full notify + header/home rebuild every tick.
    // Any real edge (connect, proof, exit, list, error,
    // traffic) changes the comparison and notifies as
    // before, so the battery-label listener still sees
    // every session edge.
    if (_state != before ||
        upRate != beforeUpRate ||
        downRate != beforeDownRate) {
      notifyListeners();
    }
  }

  /// App-foreground state for the poll cadence (build 2050).
  bool _foreground = true;

  /// The shell's lifecycle feed (build 2050): live 2 s poll
  /// only while foregrounded; a 30 s heartbeat otherwise.
  void setForeground(bool fg) {
    if (fg == _foreground) return;
    _foreground = fg;
    // Build 2228 (battery): a lifecycle flip executes
    // the next poll tick at once — the idle stretch
    // never delays the return-to-foreground refresh.
    _nextPollDueMs = 0;
    if (_poller != null) {
      _poller!.cancel();
      _poller = null;
      _syncPoller();
    }
  }

  void _syncPoller() {
    final want =
        _state.running ||
        _state.coreRunning ||
        _startRequested ||
        lanternStateRetryKeepsPoller(
          failures: _stateReadFailures,
          wasLive: _state.running || _state.coreRunning || _startRequested,
        );
    if (want && _poller == null) {
      _poller = Timer.periodic(
        enginePollPeriod(foreground: _foreground),
        (_) => _pollTimerTick(),
      );
    } else if (!want && _poller != null) {
      _poller!.cancel();
      _poller = null;
      _idlePollTicks = 0;
      _nextPollDueMs = 0;
      upRate = 0;
      downRate = 0;
    }
  }

  /// Build 2228 (battery): one periodic-poller firing.
  /// Executes [refresh] unless the settled-idle stretch
  /// (poll_policy settledSessionPollPeriod) says this
  /// execution is not due yet. Settled means connected
  /// AND proven with no start in flight — connecting,
  /// unproven, kill-switch-held and busy sessions poll
  /// at the unchanged 2 s, as does any session whose
  /// counters moved on the last tick. The gate only
  /// ever skips when the policy period exceeds the
  /// timer's own base period, so background (30 s =
  /// 30 s) can never skip a whole heartbeat on timer
  /// drift.
  void _pollTimerTick() {
    final period = settledSessionPollPeriod(
      foreground: _foreground,
      settled:
          _state.connected &&
          _state.proven &&
          !_busy &&
          !_startRequested &&
          !_state.killSwitchHeld,
      idleTicks: _idlePollTicks,
    );
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (period > enginePollPeriod(foreground: _foreground) &&
        nowMs < _nextPollDueMs) {
      return;
    }
    _nextPollDueMs = nowMs + period.inMilliseconds;
    refresh();
  }

  void _deriveRates(LanternState before) {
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

  // ---- Build 2129: server selection ----

  /// The picked server's tag, persisted like LML's
  /// lanternTag: "" (the default) is Automatic —
  /// Mobile.startVPN() — and a tag pins the connect through
  /// Mobile.connectToServer(tag).
  String selectedTag = '';

  Future<void> setSelectedTag(String tag) async {
    if (tag == selectedTag) return;
    selectedTag = tag;
    notifyListeners();
    await _persistOptions();
  }

  /// Asks the core for its server list (the service
  /// initializes the core if needed and publishes the list);
  /// polls the state until the list lands or the budget ends.
  Future<void> refreshServers() async {
    final before = _state.serversJson;
    // Build 2229 (owner 2026-12-22: on Automatic the
    // server list does not load properly): a stale
    // published error — a failed info/switch from an
    // earlier attempt, never cleared before this build —
    // aborted this wait on its first poll, so the list
    // never got its budget to land over a filtered
    // network. Only a FRESH failure ends the wait: an
    // error that was not there when the fetch was asked
    // for, or the truly-dead stage 'error'.
    final errorBefore = _state.error;
    final seqBefore = _state.serversSeq;
    try {
      await LanternPlatform.fetchServers();
    } catch (_) {
      return;
    }
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      await refresh();
      // Build 2229: confirm by publish sequence too —
      // an unchanged fleet list is still a landed fetch.
      if ((_state.serversJson != before || _state.serversSeq != seqBefore) &&
          _state.servers >= 0) {
        return;
      }
      if (_state.stage == 'error') return;
      if (_state.error != null && _state.error != errorBefore) return;
    }
  }

  // ---- Build 2129: smart routing (the real API) ----

  /// The user's smart-routing choice, DEFAULT OFF. Distinct
  /// from the Smart/Private server-mode buttons: this is
  /// Lantern's routing setting itself (rule-listed
  /// destinations sent direct), backed by
  /// Mobile.setSmartRoutingEnabled. The bridge forces it OFF
  /// at every core init; turning it on here applies it to the
  /// core and persists the choice.
  bool smartRouting = false;

  Future<void> setSmartRouting(bool on) async {
    smartRouting = on;
    notifyListeners();
    try {
      await LanternPlatform.setSmartRouting(on);
    } catch (e) {
      _lastError = 'Smart routing could not be changed: $e';
    }
    // Build 2198 (audit medium): the core's readback is
    // the truth, but the platform call is an async intent
    // — poll briefly for the readback to land before
    // judging, so a slow service never triggers a
    // spurious revert of a working toggle.
    for (var i = 0; i < 10; i++) {
      await refresh();
      if (_state.smartRouting == on) break;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (_state.smartRouting != on) {
      smartRouting = _state.smartRouting;
      _lastError ??= 'The Lantern core did not take the smart-routing change.';
      notifyListeners();
    }
    await _persistOptions();
  }

  // ---- Private server (build 2129: the API replaces H8) ----

  /// The server mode — false is Smart (Lantern's public
  /// fleet, the core's own choice; the default), true is
  /// Private: the owner's own server, registered with the
  /// core through Mobile.addServerManagerInstance before the
  /// connect, then PINNED via connectToServer(tag).
  bool privateMode = false;

  /// The private server's invite link (the access key),
  /// held verbatim; the app parses it at registration.
  /// Build 2159 (S-3): persisted ONLY in the SecretStore
  /// vault ([lanternPrivateKeyVaultKey]) — the options
  /// document carries it solely as the fallback when a
  /// vault write fails.
  String privateKey = '';

  /// The private entry's identity: its tag (the invite's
  /// name/alias, else its IP) and its geolocated country.
  String privateName = '';
  String privateCountry = '';
  String privateCode = '';

  /// The VIP entry's headline (owner's naming, build
  /// 2127): "VIP · `country`" once the country is known,
  /// plain "VIP" before the first registration lands it.
  String get vipLabel =>
      privateCountry.isNotEmpty ? 'VIP · $privateCountry' : 'VIP';

  Future<void> setPrivateMode(bool value) async {
    privateMode = value;
    notifyListeners();
    await _persistOptions();
  }

  /// The tag the stored private key registers under
  /// ("" when the key does not parse) — the picker's
  /// private row carries this same tag in the core's list.
  String get privateTag {
    final link = parseLanternPrivateServerLink(privateKey);
    return link == null ? '' : lanternPrivateTag(link);
  }

  /// Build 2132: the rows the Servers picker shows — the
  /// core's list with the owner's private server GUARANTEED
  /// present. The core list only carries the private entry
  /// when getAvailableServers surfaces the stored
  /// registration, which the owner's device did not do
  /// reliably; the app knows the key and its tag, so when
  /// the list lacks the tag the row is synthesized from the
  /// saved key's identity (its geolocated country/code ride
  /// along). No key — or an unparseable one — and the core
  /// list stands as-is.
  List<LanternServer> get pickerServers {
    final servers = _state.serverList;
    if (privateKey.trim().isEmpty) return servers;
    final tag = privateTag;
    if (tag.isEmpty) return servers;
    if (servers.any((s) => s.tag == tag)) return servers;
    return [
      ...servers,
      LanternServer(
        tag: tag,
        country: privateCountry,
        countryCode: privateCode,
        isLantern: false,
      ),
    ];
  }

  /// Build 2131: the registration connect() performs,
  /// exposed for a live switch — the Servers page registers
  /// the private server with the core before switching a
  /// running session to it. False (with [lastError] set)
  /// means the caller must NOT switch.
  Future<bool> registerPrivateForSwitch() => _registerPrivateServer();

  /// Build 2131: switches a RUNNING session to [tag]
  /// ("" = Automatic) inside the live tunnel — no TUN
  /// rebuild; the core re-selects via SelectServer. The
  /// poller and the refresh below surface the new exit.
  /// Build 2149: switching to the private tag carries its
  /// stored identity for the service's exit lookup (audit
  /// A43-09), and a failed switch is SURFACED in
  /// [lastError] instead of swallowed (audit A43-28) —
  /// the refresh still runs, so the display settles on
  /// the session's real exit either way.
  /// Build 2205 (scan 11): confirmed, not fire-and-
  /// forget — polls until the published selectedTag is
  /// the requested tag (automatic: a connected session
  /// with a core-picked tag), or surfaces the failure.
  /// True only when confirmed.
  Future<bool> liveSwitch(String tag) async {
    // 2205r2 (N7): confirm THIS switch by its native
    // sequence — Automatic used to confirm instantly on
    // the pre-switch state.
    await refresh();
    final seqBefore = _state.switchSeq;
    // Build 2229: a stale published error must not break
    // this switch's confirmation on its first poll (the
    // refreshServers shape) — only a fresh error does.
    final errorBefore = _state.error;
    try {
      await LanternPlatform.switchServer(
        tag,
        pinCountry: tag == privateTag ? privateCountry : '',
        pinCode: tag == privateTag ? privateCode : '',
      );
    } catch (e) {
      _lastError = 'Switching the Lantern server failed: $e';
      await refresh();
      return false;
    }
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(deadline)) {
      await refresh();
      if (!_state.running) break;
      if (_state.error != null && _state.error != errorBefore) break;
      final confirmed =
          _state.switchSeq > seqBefore &&
          (tag.isEmpty
              ? _state.connected && _state.selectedTag.isNotEmpty
              : _state.selectedTag == tag);
      if (confirmed) {
        _lastError = null;
        return true;
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    _lastError =
        'Switching the Lantern server was not confirmed — '
        'the session is still on '
        '${_state.selectedTag.isEmpty ? 'its previous server' : _state.selectedTag}.';
    notifyListeners();
    return false;
  }

  /// Stores a newly pasted key. A different key is a
  /// different server: the previous entry's identity is
  /// cleared (it re-lands at the next registration) and its
  /// registration is removed from the core best-effort
  /// (Mobile.deletePrivateServerByName).
  Future<void> setPrivateKey(String value) async {
    final key = value.trim();
    if (key == privateKey) return;
    final old = parseLanternPrivateServerLink(privateKey);
    privateKey = key;
    privateName = '';
    privateCountry = '';
    privateCode = '';
    notifyListeners();
    await _persistOptions();
    if (old != null) {
      try {
        await LanternPlatform.removePrivateServer(lanternPrivateTag(old));
      } catch (_) {}
    }
  }

  /// Registers the private server with the core through the
  /// API and waits for the service's verdict in the state.
  /// Returns false with [_lastError] set in plain words when
  /// the registration fails; the caller then does NOT start
  /// the core — a failed registration never falls back to
  /// public servers silently.
  Future<bool> _registerPrivateServer() async {
    final link = parseLanternPrivateServerLink(privateKey);
    if (link == null) {
      _lastError =
          'That key is not a Lantern private-server link — paste '
          'the whole lantern:// key from your server.';
      return false;
    }
    final tag = lanternPrivateTag(link);
    final before = _state.privateResult;
    try {
      await LanternPlatform.addPrivateServer(
        ip: link.ip,
        port: link.port,
        token: link.token,
        tag: tag,
      );
    } catch (e) {
      _lastError = 'Adding your private server failed: $e';
      return false;
    }
    // Build 2198 (audit medium, owner guard: Lantern works
    // on the owner's phone, regression-lock the connect
    // path): the service clears the previous verdict
    // before registering and stamps every fresh ok
    // uniquely, so a stale ok from an earlier attempt is
    // never accepted as this one's. The service still
    // reads core silence as registered (the proven
    // behaviour); strict confirmation is staged until
    // proven on device. A verdict that never arrives
    // within the budget fails loudly.
    final started = DateTime.now();
    final deadline = started.add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await refresh();
      final result = _state.privateResult;
      final verdictError = lanternVerdictErrorFor(result, tag);
      if (verdictError != null) {
        _lastError = verdictError;
        return false;
      }
      if (lanternVerdictOkFor(result, tag) && result != before) {
        break;
      }
    }
    final verdictError = lanternVerdictErrorFor(_state.privateResult, tag);
    if (verdictError != null) {
      _lastError = verdictError;
      return false;
    }
    if (!lanternVerdictOkFor(_state.privateResult, tag) ||
        _state.privateResult == before) {
      _lastError =
          'Your private server was not confirmed by the Lantern '
          'core — check the key and try again.';
      return false;
    }
    privateName = tag;
    // Build 2183 (privacy): no geo lookup here anymore —
    // the automatic geo.getiantem.org call that filled
    // privateCountry/privateCode is dropped (see
    // lantern_private.dart); the VIP label stays plain "VIP"
    // and no server IP leaves the phone for a label.
    privateCountry = '';
    privateCode = '';
    await _persistOptions();
    return true;
  }

  // ---- Connect / disconnect ----

  int _startGen = 0;

  Future<void> connect() async {
    if (_busy) return; // Build 2095 (audit 2.2).
    // Build 2095 (audit 2.1): disconnect() bumps the
    // generation; _startAndAwait's wait loop honours it.
    final gen = ++_startGen;
    final busyToken = Object();
    _busyToken = busyToken;
    _lastError = null;
    _startRequested = true;
    notifyListeners();
    try {
      // Private mode without a key has nothing to connect
      // through — fail in plain words before any engine
      // arbitration moves.
      if (privateMode && privateKey.trim().isEmpty) {
        _lastError =
            'Private mode needs your server key first — paste the '
            'lantern:// key from your server on the Lantern page.';
        return;
      }
      if (await stopOtherEngine?.call() == false) {
        _lastError =
            'Another engine did not stop, so Lantern was not '
            'started. Disconnect it first, then connect again.';
        return;
      }
      // Build 2096 (post-2095 audit H5): a disconnect that
      // landed during the arbitration await must not be
      // followed by starting the core at all.
      if (gen != _startGen) return;
      // Private mode registers the owner's server with the
      // core BEFORE the start, then pins the connect to its
      // tag. A failed registration ends the connect here,
      // loudly: no core start, no silent fall-back to the
      // public fleet.
      var tag = selectedTag;
      if (!privateMode) {
        // Build 2232: fleet readiness (see
        // [lanternFleetWait]). Private mode is unchanged
        // — its registration gate below is its readiness.
        if (!await _awaitFleet(gen)) return;
      }
      if (privateMode) {
        if (!await _registerPrivateServer()) return;
        if (gen != _startGen) return;
        tag = lanternPrivateTag(parseLanternPrivateServerLink(privateKey)!);
      }
      await _startAndAwait(
        tag: tag,
        gen: gen,
        // Build 2149 (audit A43-09): the private pin's
        // stored identity rides to the service.
        pinCountry: privateMode ? privateCountry : '',
        pinCode: privateMode ? privateCode : '',
      );
    } catch (e) {
      // Build 2198 (audit H6): a failed/timed-out connect
      // surfaces here and _startAndAwait has already torn
      // the engine down, so the next tap retries instead
      // of disconnecting a zombie session.
      _lastError = e is StateError ? e.message : '$e';
    } finally {
      if (identical(_busyToken, busyToken)) {
        _busyToken = null;
        _startRequested = false;
      }
      await refresh();
    }
  }

  /// Build 2232: waits (bounded) for a non-empty fleet
  /// list before an Automatic/pinned connect. True when
  /// the list is non-empty; false with [_lastError] set
  /// when it stays empty for [lanternFleetWait], or when
  /// a disconnect superseded this connect.
  Future<bool> _awaitFleet(int gen) async {
    await refresh();
    if (_state.servers > 0) return true;
    final deadline = DateTime.now().add(lanternFleetWait);
    while (DateTime.now().isBefore(deadline)) {
      await refreshServers();
      if (gen != _startGen) return false;
      if (_state.servers > 0) return true;
      await Future<void>.delayed(const Duration(seconds: 2));
      if (gen != _startGen) return false;
      await refresh();
      if (_state.servers > 0) return true;
    }
    _lastError =
        'Lantern has no servers yet — its server list is '
        'still empty after a minute. Check the connection '
        'and try again; the list loads once and later '
        'connects are fast.';
    notifyListeners();
    return false;
  }

  Future<void> _startAndAwait({
    required String tag,
    int gen = 0,
    String pinCountry = '',
    String pinCode = '',
  }) async {
    // Build 2096 (post-2095 audit H5): the start is
    // gen-gated, and a superseded wait stops its own core on
    // the way out (a disconnect during connect must not
    // resurrect the core).
    if (gen != _startGen) return;
    await LanternPlatform.setOn(
      on: true,
      // Build 2198 (audit H4): the user's IPv6 choice
      // reaches the TUN start at last.
      ipv6: tunnelIpv6(),
      mtu: tunnelMtu(),
      dns: localDns(),
      // Build 2125 (A25-04): the kill switch.
      killSwitch: killSwitchEnabled(),
      tag: tag,
      pinCountry: pinCountry,
      pinCode: pinCode,
      // Build 2149 (audit A43-27): the stored smart-routing
      // choice rides the start; the service applies it
      // after the core init that would otherwise reset it.
      smartOn: smartRouting,
    );
    final started = DateTime.now();
    while (true) {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (gen != _startGen) {
        await LanternPlatform.stop();
        return;
      }
      await refresh();
      // Honesty rule: "connected" is the core's own verdict
      // in the published state, nothing local.
      // Build 2205 (scan 16): connected is the core's
      // flag; PROVEN (traffic moved, native counters) is
      // the proof. Wait a bounded window for it; a
      // session that stays unproven is left up (Lantern
      // works on the owner's phone — no teardown on a
      // counter that may simply be idle) but surfaces as
      // unproven, never as a plain success.
      if (_state.connected) {
        final proofDeadline = DateTime.now().add(lanternProofWait);
        while (!_state.proven &&
            _state.connected &&
            DateTime.now().isBefore(proofDeadline)) {
          if (gen != _startGen) {
            await LanternPlatform.stop();
            return;
          }
          await Future<void>.delayed(const Duration(milliseconds: 600));
          await refresh();
        }
        // 2205r2 (N12): a disconnect during the proof wait
        // owns the outcome — never stamp success after it.
        if (gen != _startGen) return;
        // Build 2262 (scan 3): the session died inside the
        // proof wait (connected flipped false without a
        // supersede) — that is a failed connect, never the
        // plain success the fall-through used to stamp.
        if (!_state.connected) {
          await LanternPlatform.stop();
          throw StateError(
            _state.error ??
                'Lantern disconnected before the session '
                    'could be proven.',
          );
        }
        if (!_state.proven) {
          // Build 2231: a notice, not an error — see
          // [unprovenNotice]. The session stays up.
          _unprovenNotice =
              'Lantern connected, but no traffic has moved '
              'yet — the session is unproven.';
        } else {
          _unprovenNotice = null;
        }
        return;
      }
      // Build 2229: fail fast only when the session is
      // truly dead — native fail() is the one path that
      // sets stage 'error' (with running false), e.g. a
      // startTunnel throw. A published error WITHOUT
      // stage 'error' is a stale/transient info/switch
      // error and must not kill a fresh connect; the loop
      // waits out the budget for the core to land.
      if (_state.error != null && !_state.running && _state.stage == 'error') {
        // Build 2198 (audit H6): tear down before throwing
        // — a throw that left the engine running made the
        // next tap a disconnect instead of a retry.
        await LanternPlatform.stop();
        throw StateError(_state.error!);
      }
      if (DateTime.now().difference(started) >= lanternConnectBudget) {
        await LanternPlatform.stop();
        throw StateError(lanternGiveUpMessage());
      }
    }
  }

  /// 2205r2 (5/N2): true only when the stop is CONFIRMED
  /// by a strict state read; arbitration must not start
  /// another engine over an unconfirmed Lantern session.
  Future<bool> disconnect() async {
    // Build 2095 (audit 2.1): break any in-flight start.
    _startGen++;
    // Build 2097 (post-2096 audit C4): steal the busy claim.
    final busyToken = Object();
    _busyToken = busyToken;
    // Build 2098 (post-2097 audit L1): the superseding
    // operation owns _startRequested now.
    _startRequested = false;
    notifyListeners();
    try {
      try {
        await LanternPlatform.stop();
      } catch (e) {
        _lastError = 'Lantern did not stop: $e';
      }
      final deadline = DateTime.now().add(const Duration(seconds: 15));
      var polls = 0;
      while (DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        try {
          _state = await LanternPlatform.stateStrict();
          notifyListeners();
        } catch (_) {
          // A failed read confirms nothing (2205r2 scan 5).
          continue;
        }
        if (!_state.running && !_state.coreRunning) return true;
        if (++polls % 5 == 0) {
          try {
            await LanternPlatform.stop();
          } catch (_) {}
        }
      }
      // Build 2205 (scan 5): expiry is not success — the
      // session may still be live; say so, keep the
      // state contradicting any "disconnected" reading.
      _lastError =
          'Lantern did not stop — the session may still be '
          'running. Try Disconnect again.';
      notifyListeners();
      return false;
    } finally {
      if (identical(_busyToken, busyToken)) _busyToken = null;
      await refresh();
    }
  }

  // ---- Logs (diagnostics) ----

  /// The engine's on-disk logs: the gomobile core's logDir
  /// files (filesDir/lantern/logs — the bridge's Opts logDir,
  /// reachable by the diagnostics export) plus crash.log.
  Future<String> readLogs() async {
    final filesDir = File(await AndroidCore.dataDir()).parent.path;
    final out = StringBuffer();
    final logDir = Directory('$filesDir/lantern/logs');
    var found = false;
    try {
      if (await logDir.exists()) {
        final files = await logDir.list().toList();
        files.sort((a, b) => a.path.compareTo(b.path));
        for (final entity in files) {
          if (entity is! File) continue;
          found = true;
          out.writeln('══ ${entity.path.split('/').last} ══');
          final lines = await entity.readAsLines();
          out.writeln(
            lines.skip(lines.length > 300 ? lines.length - 300 : 0).join('\n'),
          );
          out.writeln();
        }
      }
    } catch (_) {}
    if (!found) {
      out.writeln('══ core logs ══');
      out.writeln('(none yet)');
      out.writeln();
    }
    // Build 2070 (review §3.4): the crash.log section — the
    // recorder's file lives in filesDir itself, and this
    // service's start net writes to it; decoded leniently
    // because a stack trace must never break the viewer.
    final crash = File('$filesDir/crash.log');
    out.writeln('══ crash.log ══');
    try {
      final lines = await readLogTailLines(crash);
      if (lines != null) {
        out.writeln(lines.join('\n'));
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
    final logDir = Directory('$filesDir/lantern/logs');
    try {
      if (await logDir.exists()) {
        await for (final entity in logDir.list()) {
          if (entity is File) await entity.delete();
        }
      }
    } catch (_) {}
    // Build 2070 (review §3.4): Clear means all of it — the
    // shared crash.log is truncated, not deleted (the
    // recorder appends to it from every engine).
    try {
      await File('$filesDir/crash.log').writeAsString('');
    } catch (_) {
      // Not there yet.
    }
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }
}
