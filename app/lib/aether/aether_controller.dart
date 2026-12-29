import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../atomic_json_store.dart';
import '../cloudflare/warp_id_relay.dart';
import '../cloudflare/warp_ladder.dart';
import '../core/poll_policy.dart';
import '../core/android_core.dart';
import '../warp/warp_learning.dart';
import '../warp/warp_learning_runtime.dart';
import '../xray/wg_conf.dart';
import 'aether_platform.dart';
import 'wg_endpoint_memory.dart';

/// Build 2164 (WS-2(d)): the WG face's data-proof hunt
/// window, in seconds. The arithmetic: the core's own
/// stale detection (AETHER_WG_STALE_SECS, 120 s) plus one
/// full ironclad rescan inside a single connect — the
/// core's run loop resumes hunting past a failed endpoint
/// (retry last-good → cooldown-exclude → rescan → next
/// noize profile, diagnosis-round2-2163 §B.6(4)), and the
/// app must not pre-empt that loop by failing the connect
/// on the first endpoint's refusal.
const int wgHuntWindowSeconds = 240;

/// Build 2164 (WS-2(d)): the data-proof budget for one
/// connect — [wgHuntWindowSeconds] for WireGuard-protocol
/// runs, the standing budget ([nonWgBudget], the
/// controller's dataProofBudget field) for every other
/// run. Pure, so the lock executes the real rule.
/// [wgWindow] is the WG window's override seam — the
/// controller passes its wgHuntWindow field, whose
/// production value is always [wgHuntWindowSeconds];
/// tests shrink it exactly like the dataProofBudget
/// field shrinks the non-WG budget (the build-2115
/// failed-proof test drives a WG connect).
Duration aetherDataProofBudget({
  required bool wgFace,
  Duration nonWgBudget = const Duration(seconds: 90),
  Duration wgWindow = const Duration(seconds: wgHuntWindowSeconds),
}) => wgFace ? wgWindow : nonWgBudget;

/// Build 2164 (adversarial review B-1): whether a dataProbe
/// verdict's pass rested on evidence OTHER than this app's
/// own completed transfers — the engine-validation override
/// OR the counter corroboration. Both classes are barred
/// from compounding: the connect's trace leniency (the
/// 2163 anti-compounding gate) treats them identically.
/// The corroboration's guards are not independent of the
/// legs they corroborate (a passed leg's own TLS bytes can
/// satisfy the counter threshold), so it is not first-hand
/// evidence even though the stamp may land on it.
bool aetherVerdictViaOverride(Map<String, dynamic> verdict) =>
    verdict['viaEngineValidation'] == true ||
    verdict['viaCounterCorroboration'] == true;

/// Build 2164 (adversarial review B-1): whether a dataProbe
/// verdict may write an endpoint-memory winner (WS-2(b)'s
/// "genuine pass only" contract) — the app's own transfers
/// completed, with neither the override nor the
/// corroboration involved.
bool wgWinnerRecordable(Map<String, dynamic> verdict) =>
    verdict['viaEngineValidation'] != true &&
    verdict['viaCounterCorroboration'] != true;

/// Owns one Aether slot's state for the UI (build 2032):
/// 'cfwarp' (the standalone WARP page) or 'masque' (the MASQUE /
/// WireGuard / WARP-in-WARP page). Mirrors LanternController's
/// shape: platform state polled while anything runs, failures
/// kept verbatim and shown loudly, and a connect flow that
/// follows ralysnd's rules exactly:
///
///  1. An identity first — registered by the binary's own
///     ladder when the slot has none (never silently replaced).
///  2. The engine runs to its own CONNECTED stage.
///  3. Real data must move (both slots — MASQUE since build
///     2080, the WARP page since build 2087, analysis B3): the
///     CfDataProbe port runs bounded transfers through the
///     slot's SOCKS and every answer is validated. A stage
///     line and a SOCKS greeting are signals, not proof — the
///     Iranian-exit diagnosis (2026-11-15) is the record of
///     where trusting them led. Build 2115 runs this proof
///     FIRST: it is the stronger evidence, and the step after
///     it can no longer keep it from ever running.
///  4. A Cloudflare trace through the tunnel verifies the
///     exit: warp=on counts the exit verified — handshake
///     alone never counts (both slots since build 2080;
///     before, MASQUE fetched the trace for display and never
///     checked it). A trace that lands warp=off is still
///     fatal — the exit is PROVEN not to be WARP. But since
///     build 2115 a trace that never lands at all is NOT
///     fatal: the 2026-11-19 diagnosis proved the fetch
///     itself failing on a tunnel the engine had validated
///     end-to-end, and tearing the engine down over an
///     unanswered check showed a working WARP as "not
///     connected". That session connects with its exit
///     unverified (see [exitUnverified]). Build 2163
///     bounds that leniency: it stands only when the data
///     proof passed on its own transfers — when the data
///     proof passed via the engine-validation override, a
///     trace that never lands FAILS the connect, so the
///     two leniencies never compound (diagnosis §8.4).
///  5. Only then does the device TUN come up against the slot's
///     SOCKS, supervised by the VPN service.
///
/// For the MASQUE slot with transport 'auto' (the default
/// since build 2083), steps 2–4 run natively as ONE call —
/// the carrier ladder (AetherSlot.connectMasque): the rungs
/// H3 → H2 → H2+fragment → H2+semi-python+fragment →
/// H2+semi-python+tlshello each get a real engine run with
/// the same trace + data proofs, a rung fails after one
/// full scan cycle and the walk advances, and the winner is
/// remembered per network. An explicit h3/h2 transport and
/// the cfwarp slot keep the Dart-side flow above.
/// Build 2096 (post-2095 audit M22): thrown inside a
/// connect's proof waits when a disconnect supersedes
/// the attempt — the connect then tears its engine down
/// and returns quietly instead of burning minutes
/// proxy-only before the single pre-TUN check notices.
class _AetherSuperseded implements Exception {
  const _AetherSuperseded();
}

class AetherController extends ChangeNotifier {
  AetherController(this.slot);

  /// 'cfwarp' | 'masque'
  final String slot;

  bool get isWarp => slot == 'cfwarp';
  String get displayName => isWarp ? 'WARP' : 'MASQUE';
  int get socksPort =>
      isWarp ? AetherPlatform.cfwarpSocksPort : AetherPlatform.masqueSocksPort;

  AetherState _engine = const AetherState();
  AetherState get state => _engine;

  AetherOptions options = const AetherOptions();
  bool _optionsLoaded = false;

  bool tunRunning = false;

  /// The name on the shared TUN session (the xrayState
  /// map's 'name'): this slot's [displayName] when the TUN
  /// is an Aether one, the profile's name when it is an
  /// Xray session's. The TUN is shared by every engine, so
  /// [tunRunning] alone never proves the TUN is THIS
  /// engine's to drop (build 2098 verification, iteration 2).
  String tunName = '';
  int tunSinceMs = 0;
  int upBytes = 0;
  int downBytes = 0;
  int upRate = 0;
  int downRate = 0;

  /// The last Cloudflare trace through the tunnel (ip, loc,
  /// warp, …), from the connect proof or a manual refresh.
  Map<String, String>? exitTrace;

  /// Build 2115: this session connected on the data proof
  /// alone — real traffic moved through the tunnel, but no
  /// Cloudflare trace ever landed to verify the exit. The
  /// session is up; its exit is shown as unverified rather
  /// than the engine being torn down over an unanswered
  /// check (the 2026-11-19 diagnosis).
  bool exitUnverified = false;

  /// Build 2197: the MASQUE SNI the native probe tested
  /// and connected with, and its handshake ping — shown
  /// on the MASQUE page. '' / -1 until a ladder connect
  /// lands.
  String masqueSniUsed = '';
  int masqueSniPingMs = -1;

  /// The native side's last trace failure, in its own words
  /// (build 2115) — why the exit is unverified, when it is.
  String get exitTraceError => _engine.traceError;

  /// The connect proofs' retry budgets. Fields, not
  /// constants, so the behavioral tests can shrink them
  /// (build 2115); the shell never touches them and the
  /// shipped values are the long-standing ones.
  Duration dataProofBudget = const Duration(seconds: 90);
  Duration warpProofBudget = const Duration(seconds: 45);

  /// Build 2164 (WS-2(d)): the WG face's data-proof hunt
  /// window — the same field-not-constant convention as
  /// the budgets above, so a behavioural test can shrink
  /// it; the shipped value is [wgHuntWindowSeconds] and
  /// the shell never touches it.
  Duration wgHuntWindow = const Duration(seconds: wgHuntWindowSeconds);

  /// The last endpoint scan's outcome, when one ran this session.
  ({String server, String rtt, DateTime at})? lastScan;

  String? _lastError;

  /// The store's complaint, when it has one (build 2071,
  /// review §5.4): set when a save fails or the saved file
  /// was damaged at load, cleared by the next successful
  /// save. [lastError] reports it after the engine's own
  /// errors, so a failing disk is visible instead of every
  /// change being lost silently, forever.
  String? storeError;

  String? get lastError =>
      _engine.error.isNotEmpty ? _engine.error : _lastError ?? storeError;

  Future<bool> Function()? stopOtherEngine;

  /// Set by the shell: the global tunnel MTU (build 2038, queue 2f) —
  /// the Xray settings value, read at connect time. Defaults to 1500
  /// (the unchanged behaviour) when unwired.
  int Function() tunnelMtu = () => 1500;

  /// Set by the shell: the Settings kill switch (build
  /// 2097, post-2096 audit C7) — read at connect time and
  /// passed to the TUN start, whose native side has
  /// honoured it since build 2063. Defaults to false (the
  /// unchanged behaviour) when unwired.
  bool Function() killSwitchEnabled = () => false;

  /// Build 2125 (audit A25-15 / P-22): the user's tunnel
  /// DNS and IPv6 choices, read at connect time and passed
  /// to the TUN start — the same callback shape as
  /// [killSwitchEnabled] above. Up to 2124 the Aether TUN
  /// starts passed NEITHER, so every WARP/MASQUE session
  /// silently took the platform defaults (DNS 1.1.1.1,
  /// IPv6 on) while the Xray path honoured the Settings
  /// values: a custom DNS was bypassed and an IPv6-off
  /// choice leaked. The defaults here keep the platform
  /// values when unwired.
  String Function() tunDns = () => '1.1.1.1';
  bool Function() tunIpv6 = () => true;

  /// Build 2126 (audit A26-30): where the TUN-DNS
  /// family guard's substitution note goes when the
  /// shell wires one (the shared diagnostics journal) —
  /// the same callback shape as the reads above.
  void Function(String message)? dnsGuardNote;

  /// Build 2257 (A-M5/A-L2): chain-entry transitions
  /// (conversion, proof verdict, restore) journal
  /// through the shell's diagnostics, like dnsGuardNote.
  void Function(String message)? chainNote;

  /// Build 2159 (B2): the per-network WARP learning opt-ins,
  /// read at connect time — the same callback shape as
  /// [killSwitchEnabled] above. AetherController cannot see
  /// XraySettings (the shell owns it), so the shell wires
  /// these to XraySettings.warpPerNetworkLearning /
  /// warpDeepSearchEnabled; unwired they read false (the
  /// DEFAULT-OFF law).
  bool Function() warpPerNetworkLearning = () => false;
  bool Function() warpDeepSearchEnabled = () => false;

  /// Build 2175 fix C (H3): invoked (best-effort) with the peer in
  /// force when a connect throws. The shell wires it to the country
  /// demotion (recordWarpConnectFailure, only when a country peer
  /// was in force — the gate lives there, not here, because this
  /// controller cannot import the country client without cycling
  /// the import). Unwired it is null; the connect path never
  /// depends on it.
  Future<void> Function(String peer)? onConnectFailure;

  /// Build 2175 fix C (M4): whether the current network has an
  /// IPv6 route (donor WarpLadder.network's family fold). The shell
  /// wires it to WarpCountryClient.hasIpv6Route; unwired or
  /// unknown reads as v4, the donor's own else-branch.
  Future<bool?> Function()? warpHasIpv6Route;

  /// Build 2159 (B2): the learning runtime this slot records
  /// into. One shared instance is fine — the store is one
  /// file for both slots.
  final WarpLearningRuntime warpLearning = WarpLearningRuntime();

  /// Build 2159 (B2): a failed connect/search offered a deep
  /// search (see [deepSearch]). The aether page renders this
  /// as a 'Deep search' retry action.
  bool deepSearchOffered = false;

  /// Build 2159 (B2): the budget the offered deep search runs
  /// under (WarpSearchBudgets.deep) and why it was offered.
  Duration deepSearchBudget = WarpSearchBudgets.deep;
  String deepSearchReason = '';

  bool _deepSearchTried = false;
  String _attemptNetworkKey = '';
  WarpAttemptParams? _attemptParams;
  // Build 2175 (component 3), fixed in build 2175 fix C (H1):
  // the protocol this attempt ACTUALLY ran — the pick's result,
  // or the requested protocol when the pick keeps it — recorded
  // on EVERY connect (null only when the user pinned a peer,
  // which stops the ladder by the donor's rule). Before the fix
  // it was set only when the pick switched protocol, so the
  // normal path never recorded anything and no outcome was
  // ever learned. The outcome recorder marks it blocked /
  // working on this network.
  String? _ladderAttemptedProtocol;

  // Build 2175 fix C (H1): whether this attempt's protocol
  // CARRIED DATA — a genuine data proof, never TUN-up (the
  // donor's markWorks gate is received bytes: WarpLadder.kt
  // via TunnelVpnService.kt:5003-5009). Reset per connect; set
  // by the data proof (Dart path) or the native ladder's own
  // verdict (MASQUE path, whose proof precedes any TUN).
  bool _ladderDataProven = false;

  // Build 2175 fix C (M4): this attempt's ladder network key —
  // the hashed + family-folded key (warpLadderNetworkKey),
  // computed once per connect so the pick and the outcome
  // record file under the same key.
  String _ladderNetworkKey = '';

  // Build 2175 fix C (H3): the peer this connect actually
  // attempted — the configured peer at connect start (a country
  // peer when one is in force), updated if the WG winner pin
  // replaces it. The connect-failure hook reports it.
  String _attemptPeer = '';
  DateTime? _connectStartedAt;

  // Build 2198 (audit High 12): in-connect ladder handover.
  // _protocolOverrideOnce is the successor protocol the
  // next attempt must run (set only after a failure, so a
  // working first attempt is byte-for-byte the old path —
  // owner guard 2026-12-16); _ladderTried bounds the walk;
  // _attemptStage classifies the failure so only
  // engine/proof failures can mark a protocol blocked
  // (registration/TUN/cancel failures never do);
  // _forceNativeLadderOnce retries an explicit-transport
  // MASQUE failure through the native SNI-probe ladder
  // (audit Medium: SNI probe was auto-path only) — again
  // only after the working path has already failed.
  String? _protocolOverrideOnce;
  bool _forceNativeLadderOnce = false;
  final Set<String> _ladderTried = {};
  String _attemptStage = 'other';
  String _lastFailureStage = 'other';
  bool _countryDemotedThisConnect = false;

  Timer? _poller;

  /// Build 2097 (post-2096 audit C4/L-g): the busy flag has
  /// an OWNER, as in the OpenVPN controller — connect(),
  /// disconnect() and scanEndpoints() claim it with a token
  /// and release it only while the token is still theirs.
  /// The un-owned bool let a superseded operation's finally
  /// clear the flag mid-disconnect, and the scan's finally
  /// stop a slot a fresh connect had just started.
  /// disconnect() STEALS the claim (the superseding op).
  Object? _busyToken;
  bool get _busy => _busyToken != null;
  bool get connecting => _busy;

  /// Fully up: TUN raised AND the engine at its CONNECTED stage.
  bool get connected => tunRunning && _engine.connected;

  /// Build 2254: this slot is running proxy-only as the
  /// SS-inside-WARP entry hop (SOCKS only, no TUN of its
  /// own — the Xray session above it owns the TUN).
  bool chainProxyOnly = false;

  /// Build 2257 (A-M5): this chain entry was converted
  /// from a live plain WARP TUN session. Stopping the
  /// chain entry then RESTORES the plain WARP TUN
  /// instead of silently downgrading a working WARP
  /// session to nothing when the SS leg ends/fails.
  bool _chainConvertedFromTun = false;

  bool get _anyLive => _engine.running || tunRunning || _busy;

  Future<File> _optionsFile() async {
    final filesDir = File(await AndroidCore.dataDir()).parent.path;
    return File('$filesDir/aether_${slot}_options.json');
  }

  /// The shared atomic store for this slot's file (build 2054,
  /// audit F-H8), cached so every write for this file goes
  /// through one serialization chain.
  AtomicJsonStore? _store;

  Future<AtomicJsonStore> _atomicStore() async {
    return _store ??= AtomicJsonStore(await _optionsFile());
  }

  /// Build 2164 (WS-2(b/c)): the WG endpoint memory for
  /// this controller, loaded at connect time for
  /// WireGuard-protocol runs and persisted beside the
  /// options file (wg_endpoint_memory.json) through the
  /// same AtomicJsonStore pattern. Best-effort throughout:
  /// a memory failure never reaches a connect's verdict.
  WgEndpointMemory _wgMemory = WgEndpointMemory();
  bool _wgMemoryLoaded = false;

  /// The network key the current WG attempt's endpoint
  /// memory is filed under ('' when no WG attempt is in
  /// flight). Computed at connect() start for wg runs via
  /// warpLearning.networkKey() — NOT gated by the B2
  /// learning opt-in: this is a repair mechanism, not the
  /// learning feature.
  String _wgNetworkKey = '';

  AtomicJsonStore? _wgMemoryStore;

  Future<AtomicJsonStore> _wgMemoryAtomicStore() async {
    if (_wgMemoryStore != null) return _wgMemoryStore!;
    final optionsFile = await _optionsFile();
    return _wgMemoryStore = AtomicJsonStore(
      File('${optionsFile.parent.path}/wg_endpoint_memory.json'),
    );
  }

  Future<void> _loadWgMemory() async {
    if (_wgMemoryLoaded) return;
    _wgMemoryLoaded = true;
    try {
      final doc = await (await _wgMemoryAtomicStore()).read();
      if (doc != null) {
        _wgMemory = WgEndpointMemory.fromJson(doc);
        // Build 2208 round 3 (LB8R2-2): a legacy raw-SSID
        // key was hashed on decode — rewrite the file in
        // this same load so the plaintext leaves disk
        // now, not at the next proof/refusal record.
        if (_wgMemory.migratedLegacyKeys) await _saveWgMemory();
      }
    } catch (_) {
      // Best-effort: an unreadable memory is an empty one.
    }
  }

  Future<void> _saveWgMemory() async {
    try {
      await (await _wgMemoryAtomicStore()).write(_wgMemory.toJson());
    } catch (_) {
      // Best-effort, like every Aether store write.
    }
  }

  /// Build 2164 (WS-2(b)): the endpoint a data probe just
  /// proved (a GENUINE pass — the app's own transfers, not
  /// the engine-validation override, not the counter
  /// corroboration) is remembered as this network's
  /// winner. The endpoint is the verdict's own
  /// 'probedEndpoint' (2164 review M-2): the core can
  /// switch its selection mid-probe, and the write must
  /// be keyed to the endpoint the verdict is about, never
  /// to whatever happens to be selected at record time.
  Future<void> _recordWgProof(String endpoint) async {
    if (endpoint.isEmpty || _wgNetworkKey.isEmpty) return;
    await _loadWgMemory();
    _wgMemory.recordProof(
      endpoint,
      _wgNetworkKey,
      DateTime.now().millisecondsSinceEpoch,
    );
    await _saveWgMemory();
  }

  /// Build 2164 (WS-2(c)): the probed endpoint's verdict
  /// carried a data REFUSAL — demote it for the persistent
  /// cooldown and clear it as winner. Keyed to the
  /// verdict's 'probedEndpoint' (review M-2, as above).
  Future<void> _recordWgRefusal(String endpoint) async {
    if (endpoint.isEmpty || _wgNetworkKey.isEmpty) return;
    await _loadWgMemory();
    _wgMemory.recordRefusal(
      endpoint,
      _wgNetworkKey,
      DateTime.now().millisecondsSinceEpoch,
    );
    await _saveWgMemory();
  }

  /// The options document as persisted: the options plus
  /// the last scan (build 2095, whole-app journey audit
  /// #57 — the scan result used to live only in memory, so
  /// the Servers tab forgot it at every restart).
  /// Build 2095 (audit 1.4): the on-disk store belongs to
  /// a newer build; saves are refused.
  bool _storeFromNewerVersion = false;

  /// Build 2097 (post-2096 audit C-L7/C-L12): the on-disk
  /// document is not safely ours to overwrite — it was
  /// unreadable at load (intact), foreign (none of the
  /// options keys), or its fields failed to decode.
  /// Saves are refused while it exists; if the file
  /// disappears, saves resume.
  bool _storeProtected = false;

  Map<String, dynamic> _optionsDoc() => {
    'schemaVersion': 1,
    ...options.toJson(),
    // Build 2116 (B5-7): the exit-unverified stamp is a
    // session fact, not an option — it rides the same
    // document so a restarted app re-stamps the session it
    // re-adopts instead of calling it plain Connected
    // (2115-R2).
    'exitUnverified': exitUnverified,
    if (lastScan != null)
      'lastScan': {
        'server': lastScan!.server,
        'rtt': lastScan!.rtt,
        'at': lastScan!.at.millisecondsSinceEpoch,
      },
  };

  /// Persists the exit stamp through the same guarded
  /// write setOptions uses (build 2116, B5-7).
  Future<void> _saveStamp() async {
    if (!_optionsLoaded) return;
    try {
      final store = await _atomicStore();
      if (_storeProtected) {
        if (await store.file.exists()) return;
        _storeProtected = false;
      }
      if (!_storeFromNewerVersion) await store.write(_optionsDoc());
      // Build 2169 (mobile analysis L-1): this write's
      // outcome is read like every other save's (build
      // 2071) — until 2168 the stamp's save was the one
      // unchecked write left in this controller, so a
      // failed stamp write silently un-stamped the
      // session the stamp exists to keep honest (2115-R2).
      if (store.lastWriteError != null) {
        if (storeError != storeSaveFailedMessage) {
          storeError = storeSaveFailedMessage;
          notifyListeners();
        }
      } else if (storeError == storeSaveFailedMessage) {
        storeError = null;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> load() async {
    if (!_optionsLoaded) {
      _optionsLoaded = true;
      try {
        final store = await _atomicStore();
        final doc = await store.read();
        // Build 2071 (review §5.4): a damaged options file
        // still falls back to the defaults — but it says so
        // on the error surface instead of silently
        // pretending nothing was ever saved.
        if (store.lastReadProblem == 'damaged') {
          storeError = storeDamagedMessage;
        }
        // Build 2097 (post-2096 audit C-L7): an UNREADABLE
        // store (intact file, filesystem error) is not
        // damage — build 2096 set the damaged message and
        // let the first save overwrite the intact original.
        if (store.lastReadProblem == 'unreadable') {
          _storeProtected = true;
          storeError = storeUnreadableMessage;
        }
        if (doc != null && storeSchemaVersion(doc) > 1) {
          // Build 2095 (third-pass audit 1.4): never
          // overwrite a newer build's store.
          _storeFromNewerVersion = true;
          storeError =
              'Your saved data was written by a newer '
              'build of Ember — this build will not '
              'overwrite it.';
        }
        // Build 2096 (post-2095 audit L34): a newer
        // document decodes in-session like the other
        // stores — the flag still blocks every save.
        if (doc != null) {
          // Build 2097 (post-2096 audit C-L12): a FOREIGN
          // document (none of the options keys — a synced
          // or misplaced file) or one whose fields fail to
          // decode used to fall silently into the defaults,
          // and the next save overwrote it. Both are
          // damage-shaped now: surfaced, file protected.
          const knownKeys = {
            'protocol',
            'scan',
            'scanExplicit',
            'ip',
            'transport',
            'transportExplicit',
            'ech',
            'fragment',
            'noize',
            'keepalive',
            'peer',
            'lastScan',
            'schemaVersion',
            'exitUnverified',
          };
          // Build 2098 (post-2097 audit L10): the any-key
          // test also passed a document carrying ONLY
          // metadata keys (lastScan/schemaVersion) — no
          // actual options — which then reset every option
          // silently. A real Aether store always carries
          // option keys; metadata alone is foreign too.
          final hasOptionKey = doc.keys.any(
            (k) =>
                knownKeys.contains(k) &&
                k != 'lastScan' &&
                k != 'schemaVersion' &&
                k != 'exitUnverified',
          );
          if (doc.isNotEmpty && !hasOptionKey) {
            _storeProtected = true;
            storeError = storeDamagedMessage;
          } else {
            try {
              options = AetherOptions.fromJson(doc);
            } catch (_) {
              _storeProtected = true;
              storeError = storeDamagedMessage;
            }
          }
          // Build 2098 (post-2097 audit L10): the casts
          // below used to sit OUTSIDE the decode guard —
          // a wrong-typed 'server' (or 'at') threw out of
          // the load entirely. Type-test every field; a bad
          // lastScan is dropped, never fatal.
          // Build 2116 (B5-7): the persisted exit stamp.
          if (doc['exitUnverified'] == true) exitUnverified = true;
          final ls = doc['lastScan'];
          if (ls is Map &&
              ls['server'] is String &&
              (ls['server'] as String).isNotEmpty) {
            lastScan = (
              server: ls['server'] as String,
              rtt: ls['rtt'] is String ? ls['rtt'] as String : '',
              at: DateTime.fromMillisecondsSinceEpoch(
                ls['at'] is num ? (ls['at'] as num).toInt() : 0,
              ),
            );
          }
          // Build 2083: the one-time transport migration
          // (migrateMasqueTransport): a stored unmarked 'h3'
          // — indistinguishable from the old shipped default
          // — lands on 'auto'; an unmarked 'h2' is marked as
          // the explicit pick it can only be. Persisted when
          // it changes anything, so the stored file carries
          // the marker from now on; a failed write surfaces
          // like any other store failure (build 2071).
          // Build 2164 (WS-2(a)): the WG scan migration
          // (migrateWgScanMode) chains after the transport
          // one, with the same discipline: a stored
          // unmarked 'turbo' on a WireGuard-protocol run
          // lands on 'ironclad'.
          final migrated = migrateWgScanMode(migrateMasqueTransport(options));
          if (!identical(migrated, options)) {
            options = migrated;
            try {
              if (!_storeFromNewerVersion && !_storeProtected) {
                await store.write(_optionsDoc());
              }
              if (store.lastWriteError != null) {
                storeError = storeSaveFailedMessage;
              }
            } catch (_) {
              // Persistence is best-effort; the session keeps
              // the migrated choice.
            }
          }
        }
      } catch (_) {
        // A damaged options file falls back to the defaults.
      }
      if (isWarp) {
        // The cfwarp slot's protocol is WireGuard by construction.
        options = options.copyWith(protocol: 'wg');
        // Build 2164 (WS-2(a)): the WG scan migration also
        // lands on the no-file/default path — with no
        // stored document the migration block above never
        // ran, and this slot's in-memory default (scan
        // 'turbo', unmarked) is exactly the old shipped
        // default the migration exists to move. (With a
        // stored document this is a no-op: the document
        // path already migrated, and an explicit pick
        // stands.)
        options = migrateWgScanMode(options);
      }
    }
    await refresh();
  }

  Future<void> setOptions(AetherOptions next) async {
    // Build 2125 (audit A25-45): the restore path ran
    // neither of load()'s disciplines — a restored
    // pre-2083 unmarked 'h3' was thereafter read as an
    // explicit H3 pick (load() migrates it to 'auto'),
    // and a restore that arrived before the first load
    // assigned in memory, then silently never persisted
    // (the !_optionsLoaded return below). The migration
    // runs here exactly as in load(), and an unloaded
    // controller loads first so the restore lands.
    if (!_optionsLoaded) await load();
    // Build 2164 (WS-2(a)): the WG scan migration runs
    // here with the same discipline as the transport one.
    options = migrateWgScanMode(migrateMasqueTransport(next));
    notifyListeners();
    // Build 2054 (audit F-H8): never persist before load, and
    // write atomically through the shared store — the old
    // direct write could tear the file and silently reset the
    // options on the next launch.
    if (!_optionsLoaded) return;
    try {
      final store = await _atomicStore();
      // Build 2097 (post-2096 audit C-L7/C-L12): never
      // overwrite a protected document while it exists.
      if (_storeProtected) {
        if (await store.file.exists()) return;
        _storeProtected = false;
      }
      if (!_storeFromNewerVersion) await store.write(_optionsDoc());
      // Build 2071 (review §5.4): the store's write never
      // throws, so read its outcome — a failure surfaces on
      // the error surface and stays until a save succeeds.
      if (store.lastWriteError != null) {
        if (storeError != storeSaveFailedMessage) {
          storeError = storeSaveFailedMessage;
          notifyListeners();
        }
      } else if (storeError == storeSaveFailedMessage) {
        // A save landed: the save-failure complaint clears.
        // A damaged-at-load complaint is NOT cleared here —
        // it clears on the next clean load, so the notice
        // survives the session that started fresh.
        storeError = null;
        notifyListeners();
      }
    } catch (_) {
      // Persistence is best-effort; the session keeps the choice.
    }
  }

  /// [poll] ticks notify only on change (2213 C1, the
  /// 2212 L7 shape); an explicit refresh always
  /// republishes — the connect flows call refresh() and
  /// rely on the notify, WARP slot included, so only
  /// the poller's own ticks are guarded.
  Future<void> refresh({bool poll = false}) async {
    final beforeEngine = _engine;
    final beforeTunRunning = tunRunning;
    final beforeTunName = tunName;
    final beforeTunSinceMs = tunSinceMs;
    final beforeUpRate = upRate;
    final beforeDownRate = downRate;
    final beforeUp = upBytes;
    final beforeDown = downBytes;
    final beforeAt = _lastTick;
    _engine = await AetherPlatform.state(slot);
    final tun = await AetherPlatform.tunState();
    tunRunning = tun['running'] == true;
    tunName = (tun['name'] as String?) ?? '';
    tunSinceMs = (tun['sinceMs'] as num?)?.toInt() ?? 0;
    upBytes = (tun['up'] as num?)?.toInt() ?? 0;
    downBytes = (tun['down'] as num?)?.toInt() ?? 0;
    final now = DateTime.now();
    if (beforeAt != null && tunRunning) {
      final dt = now.difference(beforeAt).inMilliseconds / 1000.0;
      if (dt > 0) {
        upRate = ((upBytes - beforeUp) / dt).round().clamp(0, 1 << 62);
        downRate = ((downBytes - beforeDown) / dt).round().clamp(0, 1 << 62);
      }
    } else {
      upRate = 0;
      downRate = 0;
    }
    _lastTick = now;
    _syncPoller();
    // Build 2213 (C1): an unchanged poll tick does not
    // rebuild the shell.
    if (!poll ||
        _engine != beforeEngine ||
        tunRunning != beforeTunRunning ||
        tunName != beforeTunName ||
        tunSinceMs != beforeTunSinceMs ||
        upBytes != beforeUp ||
        downBytes != beforeDown ||
        upRate != beforeUpRate ||
        downRate != beforeDownRate) {
      notifyListeners();
    }
    // Build 2125 (audit A25-28 / P-33): the Dart-side
    // data-plane re-probe (see _maybeProbeDataPlane). The
    // cadence clock starts when a session ESTABLISHES
    // (the false→true edge of [connected] in this tick):
    // a probe must never fire inside the connect/proof
    // window — build 2115's discipline is that the trace
    // channel belongs to the proofs until they land, and
    // a mid-bring-up trace call corrupts their order.
    final established = connected;
    if (established && !_wasConnected) {
      _lastProbeAt = now;
      _probeFailures = 0;
    }
    _wasConnected = established;
    unawaited(_maybeProbeDataPlane(now));
  }

  bool _wasConnected = false;

  DateTime? _lastTick;

  /// Build 2125 (audit A25-28 / P-33): the Dart re-probe's
  /// verdict — the core still claims the session while
  /// repeated trace probes through it fail. Surfaced on
  /// the engine pages; NEVER acted on by teardown (build
  /// 2115's lesson: a probe's say-so does not kill a
  /// session — the MASQUE trace gate tore down healthy
  /// tunnels exactly that way).
  bool dataPlaneStale = false;
  int _probeFailures = 0;
  DateTime? _lastProbeAt;
  bool _probeBusy = false;

  /// While the core reports connected, one trace through
  /// the tunnel per minute; two consecutive failures (or
  /// warp=off answers — traffic leaving direct) mark the
  /// data plane stale, and one success clears it. Up to
  /// 2124 demotion rested solely on the core's own log
  /// lines: a core that stopped emitting recognisable
  /// retry lines while its data plane died read healthy
  /// forever.
  /// Build 2196 (battery): backgrounded, the probe stretches
  /// to 5 minutes (aetherTraceProbePeriod) — up to 2195 it
  /// fetched a trace every 60 s screen-off, duplicating the
  /// native supervision. After exactly one failure the next
  /// probe stays at 60 s so stale-marking is confirmed as
  /// fast as before; foreground behaviour is unchanged.
  Future<void> _maybeProbeDataPlane(DateTime now) async {
    if (!_engine.connected) {
      _probeFailures = 0;
      if (dataPlaneStale) {
        dataPlaneStale = false;
        notifyListeners();
      }
      return;
    }
    // Never during bring-up: the connect sequence's own
    // proofs own the trace channel until they finish
    // (build 2115), and a superseded connect must stop at
    // the proof it was in (build 2096, M22).
    if (connecting) return;
    // Scan A (L1): as the SS chain entry this slot's data
    // plane is proven by the Xray session above it (exit
    // proof + re-proof); a second 60 s trace probe here
    // only burned battery and radio.
    if (chainProxyOnly) return;
    if (_probeBusy) return;
    final last = _lastProbeAt;
    final probePeriod = aetherTraceProbePeriod(
      foreground: _foreground,
      probeFailures: _probeFailures,
    );
    if (last != null && now.difference(last) < probePeriod) {
      return;
    }
    _lastProbeAt = now;
    _probeBusy = true;
    try {
      final t = await AetherPlatform.trace(slot);
      final ok = t != null && (t['warp'] == 'on' || t['warp'] == 'plus');
      if (ok) {
        _probeFailures = 0;
        if (dataPlaneStale) {
          dataPlaneStale = false;
          notifyListeners();
        }
      } else if (++_probeFailures >= 2 && !dataPlaneStale) {
        dataPlaneStale = true;
        notifyListeners();
      }
    } catch (_) {
      // A probe error counts as a failed probe, never more.
      if (++_probeFailures >= 2 && !dataPlaneStale) {
        dataPlaneStale = true;
        notifyListeners();
      }
    } finally {
      _probeBusy = false;
    }
  }

  /// App-foreground state for the poll cadence (build 2050).
  bool _foreground = true;

  /// The shell's lifecycle feed (build 2050): live 2 s poll
  /// only while foregrounded; a 30 s heartbeat otherwise.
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
    if (_anyLive && _poller == null) {
      _poller = Timer.periodic(
        enginePollPeriod(foreground: _foreground),
        // Build 2205 (scan 40): a poll tick never becomes
        // an unhandled async error.
        (_) => unawaited(
          refresh(poll: true).catchError((Object e) {
            _lastError = 'State refresh failed: $e';
          }),
        ),
      );
    } else if (!_anyLive && _poller != null) {
      _poller!.cancel();
      _poller = null;
      upRate = 0;
      downRate = 0;
    }
  }

  /// Connects the slot end to end (see the class doc). Throws a
  /// StateError carrying the engine's own words on failure.
  int _connectGen = 0;

  /// Build 2198 (audit High 12): one user tap, the ladder
  /// walk. The first attempt is exactly the pre-2198
  /// connect; only when it FAILS in the identity/engine/
  /// proof stage does the successor protocol get its turn
  /// in the same connect (WarpLadder.next, previously
  /// caller-less), each member at most once. A TUN-stage
  /// failure never hands over (the TUN is
  /// protocol-independent) and never marks a block.
  Future<void> connect() async {
    if (_busy) return;
    _ladderTried.clear();
    _countryDemotedThisConnect = false;
    _protocolOverrideOnce = null;
    _forceNativeLadderOnce = false;
    while (true) {
      final genBefore = _connectGen;
      try {
        await _connectOnce();
        return;
      } catch (e) {
        // A disconnect that landed during/after the failed
        // attempt wins over any handover.
        if (_connectGen != genBefore + 1) rethrow;
        if (!await _prepareHandover()) rethrow;
      }
    }
  }

  /// After a failed attempt: arm the next attempt, or
  /// return false when the family is used up / the failure
  /// class must not hand over.
  Future<bool> _prepareHandover() async {
    // Owner guard 2026-12-16: the cfwarp slot is WireGuard
    // by construction and its connect works — it stays a
    // single attempt. Handover lives on the masque slot,
    // where the protocol choice lives.
    if (isWarp) return false;
    final failed = _ladderAttemptedProtocol;
    if (failed == null || _ladderNetworkKey.isEmpty) return false;
    if (_lastFailureStage == 'tun' || _lastFailureStage == 'ladder') {
      return false;
    }
    // Explicit-transport MASQUE: first retry the SAME
    // protocol through the native SNI-probe/rotation
    // ladder before abandoning the protocol.
    final ridesMasque =
        failed == 'masque' || failed == 'gool' || failed == 'mim';
    if (ridesMasque &&
        options.transport != 'auto' &&
        !_forceNativeLadderOnce &&
        (_lastFailureStage == 'engine' || _lastFailureStage == 'proof')) {
      _forceNativeLadderOnce = true;
      _protocolOverrideOnce = failed;
      return true;
    }
    _forceNativeLadderOnce = false;
    try {
      final ladder = WarpLadder(networkKey: _ladderNetworkKey);
      final next = await ladder.next(failed, _ladderTried);
      if (next == null) return false;
      _protocolOverrideOnce = next;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _connectOnce() async {
    if (_busy) return;
    // Build 2095 (third-pass audit 2.1): disconnect() bumps
    // the generation; the connect re-checks it before the
    // final setTun — the proof waits noticed a dead engine
    // but nothing stopped a disconnect mid-proof from
    // being followed by the TUN coming up.
    final gen = ++_connectGen;
    final busyToken = Object();
    _busyToken = busyToken;
    _lastError = null;
    exitUnverified = false;
    // Build 2159 (B2): a fresh attempt clears the last
    // attempt's deep-search offer and learning bookkeeping.
    deepSearchOffered = false;
    deepSearchReason = '';
    _deepSearchTried = false;
    _attemptParams = null;
    _attemptNetworkKey = '';
    _ladderAttemptedProtocol = null;
    // Build 2175 fix C (H1/H3/M4): a fresh attempt clears the
    // last attempt's ladder bookkeeping; the peer in force at
    // connect start is the attempt's peer unless a later pin
    // replaces it.
    _ladderDataProven = false;
    _ladderNetworkKey = '';
    _attemptStage = 'other';
    // Build 2198 (audit High 12): the attempt's options are
    // a LOCAL copy — the ladder pick used to assign the
    // picked protocol into the persisted `options` field,
    // permanently rewriting the user's protocol choice.
    var baseOptions = options;
    final override = _protocolOverrideOnce;
    _protocolOverrideOnce = null;
    if (override != null) {
      baseOptions = baseOptions.copyWith(protocol: override);
    }
    _attemptPeer = baseOptions.peer ?? '';
    _connectStartedAt = DateTime.now();
    notifyListeners();
    try {
      if (await stopOtherEngine?.call() == false) {
        _lastError =
            'Another engine did not stop, so this engine was '
            'not started. Disconnect it first, then connect '
            'again.';
        return;
      }
      if (gen != _connectGen) return;
      await refresh();
      // Build 2164 (WS-2(b/c)): for a WireGuard-protocol
      // run, file this attempt under its network key and
      // load the endpoint memory up front — the pin below
      // and the proof/refusal records in _awaitDataProof
      // both read them. Best-effort: an unidentifiable
      // network files under 'unknown', and the B2
      // learning opt-in does NOT gate any of this.
      _wgNetworkKey = '';
      if (baseOptions.protocol == 'wg' ||
          baseOptions.peer == null ||
          baseOptions.peer!.isEmpty) {
        try {
          _wgNetworkKey = await warpLearning.networkKey();
        } catch (_) {
          _wgNetworkKey = 'unknown';
        }
        await _loadWgMemory();
        if (gen != _connectGen) return;
      }
      // Build 2175 fix C (H1 + M4): the ladder pick runs on EVERY
      // connect, not only when the identity is missing — the
      // attempt's protocol is recorded here (the ACTUALLY
      // attempted protocol: the pick's result, or the requested
      // one when the pick keeps it), so a failed connect can
      // mark it blocked and a data-proven one can clear it. A
      // user-pinned peer stops the ladder (donor rule) and
      // leaves the record null. The network key is the hashed +
      // family-folded key (M4): the pick and the outcome record
      // share it, so neither can file under a different key.
      try {
        if (baseOptions.peer == null || baseOptions.peer!.isEmpty) {
          _ladderNetworkKey = await _deriveLadderKey();
          final ladder = WarpLadder(networkKey: _ladderNetworkKey);
          if (override == null &&
              await ladder.allClosedRecently(baseOptions.protocol)) {
            _attemptStage = 'ladder';
            throw StateError(
              'all WARP protocols were recently blocked on this network; try again later',
            );
          }
          // A handover attempt runs its successor as chosen
          // by WarpLadder.next — no second pick.
          final picked =
              override ??
              await ladder.pick(baseOptions.protocol, tried: _ladderTried);
          if (picked != baseOptions.protocol) {
            baseOptions = baseOptions.copyWith(protocol: picked);
          }
          _ladderAttemptedProtocol = baseOptions.protocol;
          _ladderTried.add(baseOptions.protocol);
        } else {
          _ladderAttemptedProtocol = null;
          _ladderNetworkKey = '';
        }
      } on StateError {
        rethrow;
      } catch (_) {
        _ladderAttemptedProtocol = null;
        _ladderNetworkKey = '';
      }
      // 1. Identity. Build 2198 (audit High 8): the gate is
      // per-protocol — a WG file no longer skips MASQUE
      // registration, and a gool run needs its inner file.
      _attemptStage = 'identity';
      if (!_engine.identityFor(baseOptions.protocol)) {
        // Build 2175 (component 2): the Warp identity relay runs
        // first, before the core's own ensureIdentity — when the
        // owner deployed a relay on his Cloudflare account, the
        // identity is provisioned through it (or restored from the
        // sealed copy) instead of the bare API. Fail-soft: a relay
        // failure leaves the core's own registration exactly as
        // today.
        try {
          await WarpIdRelay().ensureForSlot(slot, baseOptions.protocol);
        } on StateError catch (e) {
          // Build 2175 fix H9: `ensureForSlot` already ran the ECH
          // ladder and proved the line filtered (`IDENTITY_BLOCKED|`
          // — the donor throws BLOCKED and stops, WarpIdRelay.kt
          // :280-296). Swallowing it here and calling the core's
          // own `ensureIdentity` again burned a second full
          // registration ladder (up to 180 s) for the same verdict.
          // Let the verdict propagate as the readable message
          // instead — `connect()` records it in `_lastError` and
          // rethrows, so the user sees why instead of a generic
          // failure after minutes.
          final readable = identityBlockedReadable(e.message);
          if (readable != null) throw StateError(readable);
        } catch (_) {}
        final outcome = await AetherPlatform.ensureIdentity(
          slot,
          baseOptions.protocol,
        );
        await refresh();
        if (gen != _connectGen) return;
        if (!_engine.identityFor(baseOptions.protocol)) {
          throw StateError(
            outcome.isNotEmpty
                ? outcome
                : 'a WARP identity could not be made on this network',
          );
        }
      }
      // Build 2159 (B2): per-network learning — when the
      // opt-in is on, the recorded winner for THIS network
      // (same protocol only: a winner learned on another
      // flavour is not this slot's shape) is ordered first
      // and applied to this attempt; the attempt's params
      // are remembered so the outcome can be recorded when
      // the connect resolves. Learning is best-effort: any
      // failure leaves the user's own options untouched.
      var attemptOptions = baseOptions;
      if (warpPerNetworkLearning()) {
        try {
          final key = await warpLearning.networkKey();
          final current = WarpLearningRuntime.paramsFromAetherOptions(
            baseOptions,
          );
          // Build 2198 (audit High 10): only an Aether-
          // vocabulary winner may shape an Aether attempt.
          final winner = await warpLearning.winnerFor(key, engine: 'aether');
          final candidates = [
            current,
            if (winner != null &&
                winner != current &&
                winner.protocol == current.protocol)
              winner,
          ];
          final ordered = await warpLearning.orderFor(key, candidates);
          if (ordered.isNotEmpty) {
            _attemptNetworkKey = key;
            _attemptParams = ordered.first;
            if (ordered.first != current) {
              final w = ordered.first;
              attemptOptions = baseOptions.copyWith(
                noize: w.noiseMode,
                transport: w.transport,
                scan: w.scan,
                ip: w.ipVersion,
              );
            }
          }
        } catch (_) {
          _attemptParams = null;
        }
        if (gen != _connectGen) return;
      }
      // Build 2164 (WS-2(b)): pin the remembered winner.
      // attemptOptions is final now (post-learning); on a
      // WireGuard-protocol run with no user-pinned peer,
      // the endpoint this network last PROVED (and has not
      // since demoted) goes in through the existing peer
      // pin — the core verifies it and falls back to its
      // scan if the pin fails.
      if (attemptOptions.protocol == 'wg' &&
          (attemptOptions.peer == null || attemptOptions.peer!.isEmpty) &&
          _wgNetworkKey.isNotEmpty) {
        final winner = _wgMemory.winnerFor(
          _wgNetworkKey,
          DateTime.now().millisecondsSinceEpoch,
        );
        if (winner != null) {
          attemptOptions = attemptOptions.copyWith(peer: winner);
        }
      }
      // Build 2175 fix C (H3): the peer actually attempted from
      // here on (the winner pin above may have replaced the
      // configured peer) — the connect-failure hook reports it.
      _attemptPeer = attemptOptions.peer ?? '';
      // 2–4. The engine, proven. For MASQUE on 'auto' this
      // is the native carrier ladder (build 2083); every
      // other case runs the Dart-side flow.
      // Build 2129: mim rides the ladder too — both of its
      // hops are MASQUE on the one carrier.
      final ridesMasque =
          attemptOptions.protocol == 'masque' ||
          attemptOptions.protocol == 'gool' ||
          attemptOptions.protocol == 'mim';
      _attemptStage = 'engine';
      // Owner guard: the cfwarp slot keeps its Dart flow
      // even if the ladder pick lands on MASQUE there —
      // only the masque slot walks the native ladder.
      if (!isWarp &&
          ridesMasque &&
          (attemptOptions.transport == 'auto' || _forceNativeLadderOnce)) {
        // The ladder: one native call walks the rungs, each
        // a real engine run proven by the warp trace and the
        // data proof before any TUN exists, the winner
        // remembered per network. The Dart backstop
        // (masqueAutoConnectTimeout) mirrors the ladder's
        // own bound plus slack — the native side answers
        // first in every expected case; the backstop only
        // guards a wedged platform call, and the catch below
        // tears the engine down either way, so no state can
        // sit in "connecting" forever.
        final verdict = await AetherPlatform.connectMasque(slot, attemptOptions)
            .timeout(
              masqueAutoConnectTimeout(attemptOptions.scan),
              onTimeout: () => null,
            );
        await refresh();
        // Build 2096 (audit M22): a disconnect that landed
        // during the ladder is not a ladder failure.
        if (gen != _connectGen) {
          await _teardownIfOwned(busyToken);
          return;
        }
        if (verdict == null || verdict['ok'] != true) {
          throw StateError(
            (verdict?['error'] as String?) ??
                'the engine did not connect in time',
          );
        }
        // Build 2116 (B5-1): a rung that carried data
        // without a trace verdict stamps the session
        // exit-unverified, exactly like the Dart flow's
        // silent-trace outcome.
        exitUnverified = verdict['exitUnverified'] == true;
        // Build 2197: the tested SNI + its probe ping.
        masqueSniUsed = (verdict['sni'] as String?) ?? '';
        masqueSniPingMs = (verdict['sniPingMs'] as num?)?.toInt() ?? -1;
        // Build 2175 fix C (H1): the native ladder's verdict
        // is itself the data proof — each rung is proven by
        // the warp trace and the data proof before any TUN
        // exists (see the ladder comment above) — so this
        // protocol carried data on this network.
        _ladderDataProven = true;
      } else {
        // 2. The engine to its CONNECTED stage.
        final started = await AetherPlatform.start(slot, attemptOptions);
        if (!started) {
          throw StateError(
            _engine.error.isNotEmpty
                ? _engine.error
                : 'the engine could not start',
          );
        }
        await _awaitEngineConnected(gen, runOptions: attemptOptions);
        _attemptStage = 'proof';
        // 3. The data proof FIRST (build 2115; both slots —
        // MASQUE since build 2080, the WARP page since build
        // 2087, analysis B3): real transfers through the slot's
        // SOCKS, ralysnd's CfDataProbe rule — the TUN does not
        // exist until data has actually moved. It used to run
        // AFTER the trace gate, so a trace fetch that never
        // landed kept the stronger proof from ever running and
        // the connect died on the weaker evidence.
        final dataProofViaOverride = await _awaitDataProof(
          gen,
          wgFace: attemptOptions.protocol == 'wg',
        );
        // Build 2175 fix C (H1): the data proof is what the
        // ladder learns from — a GENUINE pass (this app's own
        // transfers, not the engine-validation override or the
        // counter corroboration) is the only thing that may
        // clear a block (donor markWorks = "carried data").
        // An overridden pass proves nothing about the
        // protocol, so it records no outcome either way.
        _ladderDataProven = !dataProofViaOverride;
        // 4. The WARP proof: the trace through the tunnel
        // verifies the exit — warp=on for BOTH slots (build
        // 2080). MASQUE used to fetch the trace here for the
        // exit card and never check it, so a session whose
        // core egressed direct still connected and showed the
        // Iranian exit as success. An answered warp=off is
        // still fatal inside the proof; a trace that never
        // lands is not (build 2115) — the data proof above
        // has already proven the tunnel, so the session
        // connects with its exit unverified.
        // Build 2163 (diagnosis §8 item 4): the 2115
        // leniency may NOT compound an overridden data
        // proof. When the data proof passed only via the
        // engine-validation override, a trace that never
        // lands leaves NOTHING proven by this app's own
        // transfers — the connect fails instead of raising
        // a hollow session (the 2162 screenshot session).
        final warpVerified = await _awaitWarpProof(gen);
        if (!warpVerified && dataProofViaOverride) {
          throw StateError(
            'the engine said this tunnel was validated, but '
            'no data passed this app\'s own check and the '
            'exit check never answered — the connection was '
            'not started',
          );
        }
        exitUnverified = !warpVerified;
      }
      // 5. The TUN.
      _attemptStage = 'tun';
      if (gen != _connectGen) {
        await _teardownIfOwned(busyToken);
        return;
      }
      // Build 2126 (audit A26-30): the TUN DNS is
      // family-guarded, like the plain-WireGuard leg
      // since build 2125 (A25-23) — up to 2125 the raw
      // value went to the builder unguarded, and an
      // IPv6-only DNS on an IPv6-off session filtered to
      // ZERO resolvers inside a "Connected" session.
      final guardedTunDns = wgPlainTunDnsGuarded(tunDns(), ipv6: tunIpv6());
      if (guardedTunDns.$2 != null) {
        dnsGuardNote?.call(guardedTunDns.$2!);
      }
      await AetherPlatform.setTun(
        on: true,
        name: displayName,
        socksPort: socksPort,
        engine: slot,
        mtu: tunnelMtu(),
        // Build 2125 (audit A25-15 / P-22): the user's own
        // DNS / IPv6 choices — see the tunDns/tunIpv6
        // callbacks. The platform defaults (1.1.1.1 / on)
        // were the silent behaviour up to 2124.
        dns: guardedTunDns.$1,
        ipv6: tunIpv6(),
        killSwitch: killSwitchEnabled(),
      );
      final deadline = DateTime.now().add(const Duration(seconds: 15));
      while (DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (gen != _connectGen) {
          await _teardownIfOwned(busyToken);
          return;
        }
        await refresh();
        if (tunRunning) {
          // Build 2116 (B5-7): persist the session's exit
          // stamp with the connect it belongs to, so a
          // restarted app re-stamps the adopted session.
          await _saveStamp();
          // Build 2159 (B2): this attempt's shape won on
          // this network — record it for the next connect.
          await _recordAttemptOutcome(true);
          return;
        }
      }
      throw StateError('the VPN tunnel did not come up');
    } on _AetherSuperseded {
      // Build 2096 (audit M22): the user's disconnect won —
      // tear the engine down and return quietly; this is
      // not a connect failure and must not surface as one.
      await _teardownIfOwned(busyToken);
      await refresh();
      return;
    } catch (e) {
      _lastFailureStage = _attemptStage;
      _lastError = e is StateError ? e.message : '$e';
      // Build 2175 fix C (H3): a failed connect demotes the
      // country peer that was in force, through the shell-wired
      // hook (the gate — selection non-empty — lives on the
      // shell side, in warpConnectFailureEndpoint). Best-effort:
      // a hook failure never changes the connect's own verdict.
      // A superseded connect never reaches this catch (it
      // returns through the _AetherSuperseded clause above),
      // so a user's own disconnect is never counted as a
      // gateway failure.
      final failedPeer = _attemptPeer;
      if (failedPeer.isNotEmpty && !_countryDemotedThisConnect) {
        _countryDemotedThisConnect = true;
        try {
          await onConnectFailure?.call(failedPeer);
        } catch (_) {}
      }
      // Build 2159 (B2): record the failed attempt, then —
      // when the deep-search opt-in is on and the policy
      // says offer — surface the offer state the aether
      // page renders as a 'Deep search' retry action.
      await _recordAttemptOutcome(false);
      if (warpDeepSearchEnabled()) {
        final offer = decideDeepSearchOffer(
          WarpNormalSearchOutcome(
            succeeded: false,
            candidatesFound: 0,
            elapsed: _connectStartedAt == null
                ? Duration.zero
                : DateTime.now().difference(_connectStartedAt!),
            deepAlreadyTried: _deepSearchTried,
          ),
        );
        if (offer.offer) {
          deepSearchOffered = true;
          deepSearchBudget = WarpSearchBudgets.deep;
          deepSearchReason = offer.reason;
        }
      }
      await _teardownIfOwned(busyToken);
      await refresh();
      // Build 2116 (B5-3): when the engine refused the
      // stored identity itself, the failure names the cure
      // — a network-shaped retry loop helps nobody whose
      // certificate no longer matches its key.
      if (_engine.identityRefused &&
          !(_lastError ?? '').contains('Reset identity')) {
        _lastError =
            '$_lastError — the saved identity was refused; '
            'use Reset identity on this page to register a fresh one.';
      }
      rethrow;
    } finally {
      if (identical(_busyToken, busyToken)) _busyToken = null;
      _syncPoller();
      notifyListeners();
    }
  }

  /// Waits for the engine's CONNECTED stage. The fixed
  /// 120 s wait stands for MASQUE-family runs; a
  /// WireGuard-protocol run's wait scales with its scan
  /// mode (build 2164, WS-2(a)): max(120 s,
  /// wgEngineConnectedTimeout(scan)) — an ironclad hunt
  /// (180 s core deadline) must not be killed by the
  /// Dart wait that was sized for turbo. (2164 review
  /// M-1: the bound is ONE scan's, not the 5-rung MASQUE
  /// ladder total masqueAutoConnectTimeout computes —
  /// that formula gave ~31 min here.)
  Future<void> _awaitEngineConnected(
    int gen, {
    required AetherOptions runOptions,
  }) async {
    var wait = const Duration(seconds: 120);
    if (runOptions.protocol == 'wg') {
      final scaled = wgEngineConnectedTimeout(runOptions.scan);
      if (scaled > wait) wait = scaled;
    }
    final deadline = DateTime.now().add(wait);
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      // Build 2096 (audit M22): notice a superseding
      // disconnect within one poll tick, not at the end
      // of the whole proof chain.
      if (gen != _connectGen) throw const _AetherSuperseded();
      await refresh();
      if (_engine.connected) return;
      if (_engine.failed) {
        throw StateError(
          _engine.error.isNotEmpty
              ? _engine.error
              : 'the engine failed (${_engine.stageLabel})',
        );
      }
      if (!_engine.running) {
        throw StateError('the engine exited before connecting');
      }
    }
    throw StateError(
      'the engine did not connect in time'
      '${_engine.probeTopReason.isNotEmpty ? ' — most probes failed with: ${_engine.probeTopReason}' : ''}',
    );
  }

  /// The WARP proof: a Cloudflare trace through the tunnel,
  /// retried for the budget the ralysnd engine allows a fresh
  /// identity's first proof. Returns true when a trace lands
  /// and says warp=on/plus. A trace that lands and says
  /// warp=off throws — the exit is PROVEN not to be WARP, the
  /// exact failure build 2080's gate exists for. A trace that
  /// never lands at all returns false (build 2115): the data
  /// proof has already proven this tunnel carries real
  /// traffic, and the 2026-11-19 diagnosis showed the fetch
  /// itself failing on such a tunnel — the session connects
  /// with its exit unverified instead of being torn down
  /// over an unanswered check.
  Future<bool> _awaitWarpProof(int gen) async {
    final deadline = DateTime.now().add(warpProofBudget);
    var sawOff = false;
    while (DateTime.now().isBefore(deadline)) {
      if (gen != _connectGen) throw const _AetherSuperseded();
      final t = await AetherPlatform.trace(slot);
      if (t != null) {
        exitTrace = t;
        if (t['warp'] == 'on' || t['warp'] == 'plus') return true;
        if (t['warp'] == 'off') sawOff = true;
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    if (sawOff) {
      throw StateError('the tunnel answered, but not through WARP (warp=off)');
    }
    // No trace ever landed: refresh once so the native
    // side's recorded trace error is current for the exit
    // card, then let the connect proceed on the data proof.
    await refresh();
    return false;
  }

  /// The data proof (build 2080): bounded real transfers
  /// through the slot's SOCKS — HTTP 204, HTTPS 204, an
  /// exact-byte download, an echoed upload — run natively
  /// (the CfDataProbe port). Retried inside a budget because
  /// the core may still be settling its chosen gateway in the
  /// first seconds after CONNECTED; an engine that fails,
  /// exits, or loses its (demotion-aware) connected state
  /// ends the wait early. Throws in plain language: the
  /// caller tears the engine down and NO TUN is raised, so a
  /// hollow session can never present as connected. Since
  /// build 2115 this is the connect's FIRST proof and the
  /// only one whose failure tears the engine down.
  ///
  /// Build 2163 (diagnosis §8 item 4): returns whether the
  /// PASSING verdict came from the native engine-validation
  /// override ('viaEngineValidation' on the dataProbe
  /// result map) rather than from this app's own transfers.
  /// The caller needs the distinction: the trace leniency
  /// (build 2115) may stand on a genuine data pass, but it
  /// must never compound an overridden one.
  /// Build 2164 (WS-2(b/c/d)): for a WireGuard-protocol
  /// run ([wgFace]) the budget is the hunt window
  /// (aetherDataProofBudget — the core's stale detection
  /// plus one rescan, so its own recovery loop gets its
  /// chance before the connect is declared failed), the
  /// core's selected endpoint is tracked across the loop
  /// (a mid-window endpoint change resets the remembered
  /// failure detail — the stale endpoint's detail must
  /// not be the thrown text for a new endpoint), and the
  /// endpoint memory is written: a genuine pass records
  /// the winner, a REFUSAL verdict demotes the refuser.
  /// Expiry throws the identical StateError as before.
  Future<bool> _awaitDataProof(int gen, {required bool wgFace}) async {
    final deadline = DateTime.now().add(
      aetherDataProofBudget(
        wgFace: wgFace,
        nonWgBudget: dataProofBudget,
        wgWindow: wgHuntWindow,
      ),
    );
    var detail = '';
    var trackedServer = _engine.server;
    // Build 2164 (review M-2): a refusal is recorded at
    // most once per endpoint per connect — repeated probe
    // iterations must not keep extending the demotion or
    // rewriting the store.
    final refusalsRecorded = <String>{};
    while (DateTime.now().isBefore(deadline)) {
      if (gen != _connectGen) throw const _AetherSuperseded();
      final verdict = await AetherPlatform.dataProbe(slot);
      if (verdict != null) {
        // The endpoint THIS verdict is about (review M-2):
        // the native probe captures it at entry; the live
        // selection is only the fallback for a verdict
        // that predates the field.
        final probed = verdict['probedEndpoint'] as String?;
        final endpoint = (probed != null && probed.isNotEmpty)
            ? probed
            : _engine.server;
        if (verdict['ok'] == true) {
          // Build 2164 (WS-2(b) + review B-1): a genuine
          // pass — the app's own transfers, neither the
          // engine-validation override nor the counter
          // corroboration — is the ONLY write of a winner.
          if (wgFace && wgWinnerRecordable(verdict)) {
            await _recordWgProof(endpoint);
          }
          // The anti-compounding return (2163 item 4)
          // counts BOTH non-genuine classes (review B-1).
          return aetherVerdictViaOverride(verdict);
        }
        // Build 2164 (WS-2(c)): a refusal verdict demotes
        // the endpoint that refused, once per connect.
        if (wgFace &&
            verdict['failureKind'] == 'REFUSAL' &&
            refusalsRecorded.add(endpoint)) {
          await _recordWgRefusal(endpoint);
        }
        detail = (verdict['detail'] as String?) ?? '';
      }
      await refresh();
      if (wgFace && _engine.server != trackedServer) {
        trackedServer = _engine.server;
        detail = '';
      }
      if (_engine.failed) {
        throw StateError(
          _engine.error.isNotEmpty
              ? _engine.error
              : 'the engine failed (${_engine.stageLabel})',
        );
      }
      if (!_engine.running) {
        throw StateError('the engine exited before its data could be proven');
      }
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    throw StateError(
      'the engine answered, but real data did not pass through it'
      '${detail.isNotEmpty ? ' ($detail)' : ''}'
      ' — the connection was not started',
    );
  }

  /// Build 2098 (post-2097 audit M6): teardown gated on
  /// still owning this attempt's busy claim. connect()'s
  /// gen-mismatch and catch paths used to tear down
  /// unconditionally — when attempt A was superseded (a
  /// disconnect stole the claim, did its own teardown, and
  /// a reconnect B claimed it and started the engine), A's
  /// unwind stopped B's freshly started engine and the new
  /// connection dropped for no visible reason. While A
  /// still owns the claim, nothing else can have started
  /// (connect() refuses while busy), so the gate is exact:
  /// own teardown only for the attempt that still owns the
  /// session.
  Future<void> _teardownIfOwned(Object busyToken) async {
    final attemptStartMs = _connectStartedAt?.millisecondsSinceEpoch ?? 0;
    if (identical(_busyToken, busyToken)) {
      await _teardown(token: busyToken);
      return;
    }
    // Build 2205 (scan 39): ownership lost to a
    // disconnect that already FINISHED (claim released)
    // left a proven engine orphaned with no TUN — the
    // ladder returned after the disconnect's teardown
    // had run. When nobody owns the claim, claim it
    // synchronously (no await between check and claim,
    // so a fresh connect cannot slip in) and tear down.
    // A claim held by a NEWER attempt still refuses.
    if (_busyToken == null) {
      // 2205r3 (R2-1): claim FIRST, synchronously — the
      // refresh below used to run before the claim, so a
      // fresh connect B could claim+start inside that
      // window and this teardown then overwrote B's token
      // and killed B's live session.
      _busyToken = busyToken;
      try {
        // 2205r2 (39): identity, not just an empty claim —
        // a session that started BEFORE this attempt (an
        // adopted/live one) is never torn down by it.
        await refresh();
        if (!identical(_busyToken, busyToken)) return;
        if (_engine.running &&
            _engine.sinceMs > 0 &&
            attemptStartMs > 0 &&
            _engine.sinceMs < attemptStartMs - 5000) {
          return;
        }
        await _teardown(token: busyToken);
      } finally {
        if (identical(_busyToken, busyToken)) _busyToken = null;
      }
    }
  }

  Future<void> _teardown({Object? token}) async {
    // Build 2205 (scan 80): teardown failures surface
    // instead of vanishing into empty catches — each
    // step still runs whatever the other did.
    // 2205r3 (R2-1): a token-scoped teardown re-checks
    // ownership before EACH step — a disconnect that
    // stole the claim (and a reconnect that followed it)
    // must not be stopped by this attempt's late step.
    bool owned() => token == null || identical(_busyToken, token);
    if (!owned()) return;
    try {
      await AetherPlatform.setTun(
        on: false,
        name: displayName,
        socksPort: socksPort,
        engine: slot,
        mtu: tunnelMtu(),
      );
    } catch (e) {
      _lastError = 'The VPN tunnel did not stop: $e';
    }
    if (!owned()) return;
    try {
      await AetherPlatform.stop(slot);
    } catch (e) {
      _lastError = 'The engine did not stop: $e';
    }
  }

  /// 2205r2 (5/N2): true only on a confirmed stop.
  Future<bool> disconnect() async {
    chainProxyOnly = false;
    _chainConvertedFromTun = false;
    // Build 2095 (audit 2.1): cancel any in-flight connect.
    _connectGen++;
    // Build 2097 (post-2096 audit C4): steal the busy claim.
    final busyToken = Object();
    _busyToken = busyToken;
    notifyListeners();
    try {
      await _teardown(token: busyToken);
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await refresh();
        // Build 2098 (verification F4): a connect in its TUN
        // bring-up can raise the TUN AFTER this disconnect's
        // first teardown was processed — the deferred rise
        // the connect's own wait loop exists for — and the
        // M6 ownership gate then refuses the connect's own
        // teardown, because this disconnect holds the claim.
        // The claim owner therefore re-issues teardown while
        // anything of ITS OWN is still up. Iteration 2 of
        // the verification loop scoped that "its own" twice
        // over, and both scopings are load-bearing:
        // - The TUN is SHARED (tunState reads the one
        //   XrayVpnService TUN): a foreign session's TUN —
        //   e.g. an Xray session resumed from its
        //   notification, which bypasses Dart arbitration
        //   entirely — is not this disconnect's to drop, and
        //   its presence alone must not keep the loop alive.
        //   Ours is the TUN carrying this slot's name.
        // - The claim can be STOLEN mid-poll: the shell's
        //   stop cascades call disconnect() precisely while
        //   one is already in flight. Once stolen, the
        //   stealer owns the session; a zombie poller still
        //   tearing down can kill the fresh session the
        //   stealer (or its successor) starts.
        final tunIsOurs = tunRunning && tunName == displayName;
        if (!_engine.running && !tunIsOurs) {
          // 2205r2 (5): confirm with a strict read — a
          // failed state read used to read as stopped.
          try {
            final strict = await AetherPlatform.stateStrict(slot);
            if (!strict.running) return true;
          } catch (_) {}
        }
        if (!identical(_busyToken, busyToken)) return false;
        if (_engine.running && tunRunning && !tunIsOurs) {
          // Only the engine is ours to stop right now; the
          // TUN up belongs to a foreign session. (If our own
          // TUN rises late anyway, a later poll sees its
          // name and takes the full teardown.)
          await AetherPlatform.stop(slot);
        } else {
          await _teardown(token: busyToken);
        }
      }
      // Build 2205 (scan 5): expiry is not success.
      // 2205r3 (R2-7): expiry NEVER confirms — the loop
      // above returns true only on a strict read; a
      // cached/fail-open "stopped" at expiry used to
      // return true with no confirmation at all.
      if (identical(_busyToken, busyToken)) {
        _lastError =
            'Disconnect did not finish — the session may '
            'still be running. Try Disconnect again.';
        notifyListeners();
      }
      return false;
    } finally {
      if (identical(_busyToken, busyToken)) _busyToken = null;
      // Build 2175 (component 2): seal this slot's identities on
      // disconnect, best-effort — the sealed copy is what the
      // relay restores from on the next connect.
      try {
        await WarpIdRelay().sealSlotIdentities(slot);
      } catch (_) {}
      await refresh();
    }
  }

  /// Build 2175 fix C (M4): this attempt's ladder network key —
  /// the raw network key hashed (SHA-256, first 16 hex — donor
  /// NetworkProfile.hashKey) with the IPv6 family folded in
  /// (donor WarpLadder.network: `|v6` / `|v4`). Best-effort: an
  /// unidentifiable network files under 'unknown', an unknown
  /// family as v4 (the donor's else-branch). The raw SSID /
  /// operator never reaches the store.
  Future<String> _deriveLadderKey() async {
    String raw;
    try {
      raw = _wgNetworkKey.isNotEmpty
          ? _wgNetworkKey
          : await warpLearning.networkKey();
    } catch (_) {
      raw = 'unknown';
    }
    var hasV6 = false;
    try {
      hasV6 = await warpHasIpv6Route?.call() ?? false;
    } catch (_) {}
    return warpLadderNetworkKey(raw, hasIpv6: hasV6);
  }

  /// Build 2159 (B2): records this connect attempt's outcome
  /// into the learning runtime, when learning was armed for
  /// it. Best-effort — a store failure never reaches the
  /// connect's own verdict.
  Future<void> _recordAttemptOutcome(bool success) async {
    // Build 2175 fix C (H1): the ladder learns from this attempt —
    // but ONLY on the donor's terms (TunnelVpnService.kt:5003-5009
    // and 5396-5398): markWorks means "carried data" (a genuine
    // data proof this connect, never TUN-up — the 2026-11-26
    // connected-but-dead class must not clear a block), and
    // markBlocked means "failed without carrying data". A success
    // with no data proof clears nothing; a failure after data
    // passed clears the block instead of setting it.
    final ladderProtocol = _ladderAttemptedProtocol;
    if (ladderProtocol != null && _ladderNetworkKey.isNotEmpty) {
      try {
        final ladder = WarpLadder(networkKey: _ladderNetworkKey);
        if (_ladderDataProven) {
          await ladder.markWorks(ladderProtocol);
        } else if (!success &&
            (_lastFailureStage == 'engine' || _lastFailureStage == 'proof')) {
          // Build 2198 (audit High 12): only a failure OF
          // the protocol (engine never came up / no data
          // passed) blocks it for 12 h. Registration, TUN
          // and ladder fail-fast failures are local faults
          // and must not poison the protocol.
          await ladder.markBlocked(ladderProtocol);
        }
      } catch (_) {}
    }
    final params = _attemptParams;
    if (params == null || _attemptNetworkKey.isEmpty) return;
    try {
      await warpLearning.record(_attemptNetworkKey, params, success: success);
    } catch (_) {}
  }

  /// Build 2159 (B2): accepts the offered deep search —
  /// re-runs the endpoint search (scanEndpoints) with the
  /// deep budget stamped on [deepSearchBudget] for the page
  /// to show. A second failure does not re-offer (the offer
  /// policy's deepAlreadyTried input). No-op when no offer
  /// is standing.
  Future<void> deepSearch() async {
    if (!deepSearchOffered) return;
    deepSearchOffered = false;
    _deepSearchTried = true;
    notifyListeners();
    await scanEndpoints();
  }

  /// Runs the engine proxy-only (no TUN) until it has scanned,
  /// chosen and validated an endpoint, then stops it — ralysnd's
  /// endpoint scan. The outcome (the engine's own choice) is
  /// kept in [lastScan]; the user may pin it for later connects.
  Future<void> scanEndpoints() async {
    if (_busy || tunRunning) {
      throw StateError('disconnect before scanning');
    }
    final busyToken = Object();
    _busyToken = busyToken;
    // Build 2097 (post-2096 audit C-L3): the generation is
    // captured HERE, at entry — build 2096 snapshotted it at
    // the wait, after the identity/start awaits, so a
    // disconnect landing in those phases bumped the gen
    // BEFORE the snapshot and the wait never noticed.
    final gen = _connectGen;
    _lastError = null;
    notifyListeners();
    try {
      await refresh();
      if (!_engine.identityFor(options.protocol)) {
        final outcome = await AetherPlatform.ensureIdentity(
          slot,
          options.protocol,
        );
        await refresh();
        if (gen != _connectGen) throw const _AetherSuperseded();
        if (!_engine.identityFor(options.protocol)) {
          throw StateError(
            outcome.isNotEmpty
                ? outcome
                : 'a WARP identity could not be made on this network',
          );
        }
      }
      final started = await AetherPlatform.start(
        slot,
        options.copyWith(clearPeer: true),
      );
      if (!started) throw StateError('the engine could not start');
      if (gen != _connectGen) throw const _AetherSuperseded();
      // Build 2096 (audit M22): the wait takes the scan's
      // generation — a disconnect during the scan ends it
      // via the on-clause below instead of waiting out
      // the budget against a dead engine.
      await _awaitEngineConnected(gen, runOptions: options);
      lastScan = (server: _engine.server, rtt: _engine.rtt, at: DateTime.now());
      // Build 2095 (audit #57): the scan result persists —
      // the write rides the normal options save.
      await setOptions(options);
      exitTrace = await AetherPlatform.trace(slot);
    } on _AetherSuperseded {
      // Build 2096 (audit M22): superseded mid-scan — the
      // finally stops the engine; nothing to report.
      return;
    } finally {
      // Build 2097 (post-2096 audit L-g): stop the slot
      // only while this scan still owns the busy claim —
      // after a disconnect stole it (and a fresh connect
      // re-claimed and started the slot), an unconditional
      // stop here killed the fresh connect's engine.
      if (identical(_busyToken, busyToken)) {
        try {
          await AetherPlatform.stop(slot);
        } catch (_) {}
        _busyToken = null;
      }
      await refresh();
    }
  }

  /// Build 2254: start this slot proxy-only as the
  /// SS-inside-WARP entry hop and KEEP it running (the
  /// scanEndpoints start shape — identity, engine start,
  /// CONNECTED wait, trace — minus the scan's stop and
  /// minus clearPeer: the country picker's peer is the
  /// entry country and must drive this hop). No TUN is
  /// raised; the Xray session dials the SS landing
  /// through this SOCKS (dialerProxy) and owns the TUN.
  /// A plain WARP session already up is converted: its
  /// TUN drops, the proven engine stays. Throws a clear
  /// StateError on any failure and leaves nothing running.
  Future<void> startChainProxyOnly() async {
    if (_busy) {
      throw StateError(
        'WARP is busy starting or stopping — wait for it, '
        'then connect SS inside WARP again.',
      );
    }
    // Scan A (M3): claim the busy token at ENTRY, before
    // any await — the refresh/conversion window used to
    // run unclaimed, so a concurrent connect/disconnect
    // could interleave and the late token then owned (or
    // stopped) the other operation's engine. Generation
    // likewise captured here, and options loaded before
    // they are read (a cold start dialed default options,
    // losing the country peer).
    final busyToken = Object();
    _busyToken = busyToken;
    final gen = _connectGen;
    var startedHere = false;
    try {
      if (!_optionsLoaded) await load();
      await refresh();
      if (gen != _connectGen) {
        throw StateError('SS inside WARP start was cancelled by a disconnect.');
      }
      if (chainProxyOnly && _engine.running && _engine.connected) {
        return;
      }
      if (tunRunning && tunName == displayName) {
        if (!_engine.running || !_engine.connected) {
          throw StateError(
            'The plain WARP session is not proven connected, '
            'so it cannot become the SS chain entry. '
            'Disconnect WARP, then connect SS inside WARP.',
          );
        }
        // Convert: drop only the TUN, keep the proven engine.
        // Build 2257 (A-M5): claim the chain entry BEFORE
        // the TUN drops and before the generation
        // re-check — a cancel landing in that window used
        // to orphan a running engine with no TUN, no
        // chain flag and no owner to stop it.
        chainProxyOnly = true;
        _chainConvertedFromTun = true;
        try {
          await AetherPlatform.setTun(
            on: false,
            name: displayName,
            socksPort: socksPort,
            engine: slot,
            mtu: tunnelMtu(),
          );
        } catch (_) {
          chainProxyOnly = false;
          _chainConvertedFromTun = false;
          rethrow;
        }
        chainNote?.call(
          'SS inside WARP: plain $displayName session '
          'converted to the chain entry (TUN dropped, '
          'proven engine kept).',
        );
        if (gen != _connectGen) {
          // Cancelled mid-conversion: the flag already
          // names the entry, so the disconnect path owns
          // stopping/restoring it — never an orphan.
          throw StateError(
            'SS inside WARP start was cancelled by a disconnect.',
          );
        }
        await refresh();
        notifyListeners();
        return;
      }
      if (tunRunning) {
        throw StateError(
          'Another engine holds the tunnel — disconnect it '
          'before connecting SS inside WARP.',
        );
      }
      if (_engine.running) {
        // A leftover proxy-only engine (scan/chain) that is
        // not proven connected must not be adopted blind.
        await AetherPlatform.stop(slot);
        await refresh();
      }
      _lastError = null;
      notifyListeners();
      if (!_engine.identityFor(options.protocol)) {
        final outcome = await AetherPlatform.ensureIdentity(
          slot,
          options.protocol,
        );
        await refresh();
        if (gen != _connectGen) throw const _AetherSuperseded();
        if (!_engine.identityFor(options.protocol)) {
          throw StateError(
            outcome.isNotEmpty
                ? outcome
                : 'a WARP identity could not be made on this network',
          );
        }
      }
      startedHere = true;
      final started = await AetherPlatform.start(slot, options);
      if (!started) {
        throw StateError(
          _engine.error.isNotEmpty
              ? _engine.error
              : 'the WARP engine could not start',
        );
      }
      if (gen != _connectGen) throw const _AetherSuperseded();
      await _awaitEngineConnected(gen, runOptions: options);
      // Build 2257 (A-M2): a null trace is NO proof the
      // entry leaves through WARP — it used to pass the
      // gate exactly like warp=on. Bounded retry, then
      // fail like warp=off, journaled.
      exitTrace = await AetherPlatform.trace(slot);
      for (var attempt = 0; exitTrace == null && attempt < 3; attempt++) {
        if (gen != _connectGen) throw const _AetherSuperseded();
        await Future<void>.delayed(const Duration(seconds: 2));
        exitTrace = await AetherPlatform.trace(slot);
      }
      final warp = exitTrace?['warp'];
      if (exitTrace == null) {
        chainNote?.call(
          'SS inside WARP entry proof: no Cloudflare trace '
          'answered after retries — entry not proven, '
          'chain not started.',
        );
        throw StateError(
          'WARP entry check never answered — traffic '
          'through WARP is unproven, so SS inside WARP '
          'was not started.',
        );
      }
      if (warp != 'on' && warp != 'plus') {
        chainNote?.call(
          'SS inside WARP entry proof: trace answered '
          'warp=$warp — chain not started.',
        );
        throw StateError(
          'WARP entry check answered warp=$warp — traffic '
          'would not leave through WARP, so SS inside WARP '
          'was not started.',
        );
      }
      chainNote?.call('SS inside WARP entry proven: trace warp=$warp.');
      chainProxyOnly = true;
    } catch (e) {
      // Only an engine THIS call started is reaped; a
      // failed conversion leaves the plain WARP session
      // exactly as it was.
      if (startedHere) {
        chainProxyOnly = false;
        if (identical(_busyToken, busyToken)) {
          try {
            await AetherPlatform.stop(slot);
          } catch (_) {}
        }
      }
      if (e is _AetherSuperseded) {
        throw StateError('SS inside WARP start was cancelled by a disconnect.');
      }
      _lastError = e is StateError ? e.message : '$e';
      rethrow;
    } finally {
      if (identical(_busyToken, busyToken)) _busyToken = null;
      await refresh();
      notifyListeners();
    }
  }

  /// Build 2254: stop the proxy-only chain entry. Engine
  /// only — never touches the TUN (the Xray session above
  /// owns it and is stopped first by the caller).
  /// True only on a confirmed stop.
  Future<bool> stopChainProxyOnly({bool restoreConverted = false}) async {
    if (!chainProxyOnly) {
      await refresh();
      if (!_engine.running) return true;
    }
    _connectGen++;
    // Build 2257 (A-M5): an entry converted from a live
    // plain WARP session restores that TUN instead of
    // stopping the engine — ending/failing the SS leg
    // must not silently downgrade working WARP.
    if (restoreConverted &&
        _chainConvertedFromTun &&
        _engine.running &&
        _engine.connected) {
      try {
        await AetherPlatform.setTun(
          on: true,
          name: displayName,
          socksPort: socksPort,
          engine: slot,
          mtu: tunnelMtu(),
        );
      } catch (e) {
        _lastError =
            'The plain $displayName session could '
            'not be restored: $e';
        chainNote?.call(
          'SS inside WARP entry stop: restoring the plain '
          '$displayName TUN failed — chain entry kept.',
        );
        notifyListeners();
        return false;
      }
      // A-L3: flags clear only after the confirmed move.
      chainProxyOnly = false;
      _chainConvertedFromTun = false;
      chainNote?.call(
        'SS inside WARP entry stopped: plain $displayName '
        'session restored.',
      );
      await refresh();
      notifyListeners();
      return true;
    }
    try {
      await AetherPlatform.stop(slot);
    } catch (e) {
      // A-L3: an unconfirmed stop keeps the flag, so the
      // entry stays named and supervised for a retry.
      _lastError = 'The WARP entry engine did not stop: $e';
      notifyListeners();
      return false;
    }
    await refresh();
    if (!_engine.running) {
      chainProxyOnly = false;
      _chainConvertedFromTun = false;
    }
    notifyListeners();
    return !_engine.running;
  }

  /// Deletes the slot's identity (the next connect registers a
  /// fresh one). Refused silently while connected — the UI
  /// disables it then; ralysnd's engines delete under a stop.
  Future<void> resetIdentity() async {
    await AetherPlatform.resetIdentity(slot);
    exitTrace = null;
    exitUnverified = false;
    await refresh();
  }

  /// A fresh trace through the live tunnel (the exit card's
  /// refresh action).
  Future<void> refreshTrace() async {
    exitTrace = await AetherPlatform.trace(slot);
    // Build 2115: a trace that lands answers the exit
    // question the connect left open.
    if (exitTrace != null) {
      exitUnverified = false;
      await _saveStamp();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }
}
