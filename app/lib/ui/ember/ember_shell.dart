/// The Ember shell, Map Control edition (2.2.0): the baked
/// dotted world map as the ground, the floating brand panel and
/// engine chips as the navigation, the live map actors (home
/// marker, exit pin, arc) over the map, the pages floating in
/// glass panels, and the wide bottom control bar that drives
/// whichever engine the chips have chosen. Exactly one tunnel
/// is ever up: the arbitration hooks below are unchanged from
/// the pre-reskin shell.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;

import '../../aether/aether_controller.dart';
import '../../app_settings.dart';
import '../../core/android_core.dart';
import '../../core/core_controller.dart';
import '../../core/system_ui_flight.dart';
import '../../core/models.dart';
import '../../core/poll_policy.dart';
import '../../lantern/lantern_controller.dart';
import '../../l10n/app_localizations.dart';
import '../../net/conflict_facts.dart';
import '../../net/network_info.dart';
import '../../openvpn/openvpn_controller.dart';
import '../../openvpn/ovpn_link.dart';
import '../../psiphon/psiphon_controller.dart';
import '../../qeli/qeli_controller.dart';
import '../../zurvan/zurvan_controller.dart';
import '../../urnetwork/ur_engine_controller.dart';
import '../../warp_country/warp_country.dart';
import '../../xray/bridge_platform.dart';
import '../../xray/ember_link.dart';
import '../../xray/link_parser.dart';
import '../../xray/fallback_groups.dart';
import '../../xray/wg_conf.dart';
import '../../xray/xray_controller.dart';
import '../../xray/xray_models.dart';
import '../../xray/xray_platform.dart';
import 'aether_pages.dart';
import 'app_lock.dart';
import 'battery_report.dart';
import 'ember_accounts.dart';
import 'ember_dialogs.dart';
import 'mozilla_bootstrap.dart';
import 'qr_pages.dart';
import 'session_budget.dart';
import 'emergency.dart';
import 'ember_format.dart';
import 'ember_home.dart';
import 'ember_servers.dart';
import 'ember_settings.dart';
import 'ember_theme.dart';
import 'stage_labels.dart';
import 'ember_updater.dart';
import 'lantern_pages.dart';
import 'map_widgets.dart';
import 'openvpn_pages.dart';
import 'profile_country.dart';
import 'psiphon_pages.dart';
import 'qeli_pages.dart';
import 'urnetwork_engine_pages.dart';
import 'wireguard_pages.dart';
import 'world_map.dart';
import '../../l10n/engine_message_localizer.dart';

/// Build 2083: which Xray section a session lights. WireGuard
/// is a section over the shared Xray core (build 2032), so both
/// section chips used to read the same engine state and lit
/// together on ANY session (owner screenshot, 2026-11-15: a
/// VLESS session showed V2Ray and WireGuard ACTIVE at once).
/// The split follows the session profile's protocol.
bool xraySectionActive({
  required bool running,
  required bool connecting,
  required bool sessionIsWireGuard,
  required bool wireGuardSection,
}) {
  if (!running && !connecting) return false;
  return wireGuardSection == sessionIsWireGuard;
}

/// 2205r5: the proof bar a session must clear before it is
/// LEARNED as this network's winner — the same bar round 3
/// set for Lantern/URnetwork (R2-8) and round 4 for plain
/// WireGuard (R3-3, [wgPeerLiveness]): the controller's
/// data-plane proof ([XrayState.verified], stamped only for
/// the session it verified), or real volume both ways past
/// a settle window — 128 KiB down + 8 KiB up. Up to 2205r4
/// the winner was learned on up+down > 0 after 10 s, so
/// handshake retries / control traffic on a session that
/// never carried data taught the preselection a dead
/// profile. [nowMs] is the test seam for the settle window.
/// Pure.
bool xrayWinnerProofMet(XrayState st, {required int nowMs}) {
  if (!st.running) return false;
  if (st.verified) return true;
  return st.sinceMs > 0 &&
      nowMs - st.sinceMs >= wgProofSettleMs &&
      st.downBytes >= wgProofDownBytes &&
      st.upBytes >= wgProofUpBytes;
}

/// Claim re-arbitration adoption (build 2193 shape, kept
/// after the Proton removal in 2194): when the live mode is
/// outside the claimed family, adopt it; when the family
/// contains the mode on screen, stay. Pure.
int? claimAdoptMode({
  required Set<int> family,
  required int mode,
  required int? running,
}) {
  if (running == null || !family.contains(running)) return null;
  if (running == mode) return null;
  if (family.contains(mode)) return null;
  return running;
}

/// The app lock's re-lock grace (build 2095, whole-app
/// journey audit #4: "short grace allowed"): a brief
/// backgrounding — a system picker, a permission dialog, a
/// quick app switch — does not re-lock; a real one does.
const Duration relockGrace = Duration(seconds: 30);

/// Build 2095 (audit #4): the pure re-lock decision — the
/// lock re-arms when the app was backgrounded at least the
/// grace span. Pinned by tests.
/// Build 2097 (IMP-1): a backgrounding that belongs to a
/// system-UI flight the app itself launched (a file
/// picker, the gallery picker, the document creator)
/// NEVER re-locks, however long the user browses — build
/// 2095's re-lock disposed the importing page mid-pick and
/// the completed pick was discarded at the page's
/// `context.mounted` check, which is how WireGuard and
/// OpenVPN file imports silently died on any pick slower
/// than the 30 s grace.
bool relockDue({
  required DateTime backgroundedAt,
  required DateTime resumedAt,
  Duration grace = relockGrace,
  bool systemUiFlight = false,
  Duration? monotonicElapsed,
}) =>
    !systemUiFlight &&
    // Build 2171 (L-1): when the caller supplies a monotonic
    // elapsed (a Stopwatch started at backgrounding), it is
    // the decision's basis — a backward wall-clock change
    // while backgrounded must not extend the unlock. The
    // wall-clock difference remains the fallback.
    (monotonicElapsed ?? resumedAt.difference(backgroundedAt)) >= grace;

class EmberShell extends StatefulWidget {
  const EmberShell({
    super.key,
    required this.core,
    required this.settings,
    this.banner,
    this.noCore,
  });

  final CoreController core;
  final AppSettings settings;
  final Widget? banner;
  final Widget? noCore;

  @override
  State<EmberShell> createState() => _EmberShellState();
}

class _EmberShellState extends State<EmberShell> with WidgetsBindingObserver {
  int _tab = 0;

  /// Build 2257 (B-M1): the tab pages, cached by mode.
  /// Recreating the list on every shell build handed
  /// every page a fresh widget and rebuilt all four
  /// subtrees; identical widgets skip the rebuild and
  /// each page's own controller listenables still drive
  /// its internals. Locale/theme ride inherited-widget
  /// notifications, which reach dependents regardless.
  List<Widget>? _pagesCache;
  (int, bool)? _pagesKey;

  /// The app lock's session state (build 2075): false while
  /// a PIN is set and not yet entered this launch.
  bool _unlocked = false;

  /// Build 2095 (whole-app journey audit #4): when the app
  /// last left the foreground — the re-lock decision's input.
  DateTime? _backgroundedAt;

  /// Build 2171 (L-1): the monotonic anchor for the re-lock
  /// decision — a Stopwatch started at the same backgrounding
  /// as [_backgroundedAt]; immune to wall-clock changes.
  Stopwatch? _backgroundedClock;

  /// Build 2097 (IMP-1): whether that backgrounding belonged
  /// to a system-UI flight (see [relockDue]).
  bool _bgWasSystemUiFlight = false;

  /// Build 2095 (whole-app journey audit #5): actions that
  /// arrived while the app was locked. They never execute
  /// behind the lock page; they queue here and replay once
  /// after the unlock.
  /// Build 2096 (post-2095 audit L24): per-kind QUEUES —
  /// build 2095's single slots overwrote each other, so
  /// of two shortcut taps behind the lock only the second
  /// ever replayed.
  final List<String> _pendingShortcutIds = [];
  final List<OvpnIntentFile> _pendingOvpnFiles = [];

  /// Build 2095 (whole-app journey audit #38): config
  /// links that arrived behind the app lock.
  final List<String> _pendingDeepLinks = [];
  bool _pendingRotate = false;
  bool _pendingAutoConnect = false;
  int? _pendingResumeMode;

  /// True while the lock page is (or should be) up.
  bool get _lockedNow => widget.settings.appLockEnabled && !_unlocked;
  late final XrayController _xray = XrayController();
  late final PsiphonController _psiphon = PsiphonController();
  late final LanternController _lantern = LanternController();
  late final OpenVpnController _openvpn = OpenVpnController();
  // Build 2032: the ralysnd Aether engines — the standalone
  // WARP slot and the MASQUE slot.
  late final AetherController _warp = AetherController('cfwarp');
  late final AetherController _masque = AetherController('masque');
  // Build 2156: the URnetwork engine (SDK DeviceLocal core
  // in the :urnetwork process; the build-2154 accounts are
  // its sign-in — no login UI of its own).
  late final UrEngineController _ur = UrEngineController();
  // Build 2209 (owner pick): the Qeli engine (mode 9,
  // litvinovtd/qeli Rust core, own VpnService). Optional,
  // default OFF — the chip/row exist only while
  // settings.qeliEnabled is on.
  late final QeliController _qeli = QeliController();
  // Build 2228: the Zurvan engine (Zurvan-Core/Zurvan Rust
  // core, own VpnService, dials existing profiles). Not a
  // home mode — a Settings-gated page (default OFF); the
  // shell still owns its arbitration, battery label and
  // claim family so no engine starts over its TUN.
  late final ZurvanController _zurvan = ZurvanController();

  /// The Mozilla bootstrap helper (build 2034): runs the
  /// one-handoff pass fetch before a Mozilla connect when the
  /// region blocks Guardian and no stored pass is valid.
  late final MozillaBootstrap _bootstrap = MozillaBootstrap(
    core: core,
    settings: widget.settings,
    psiphon: _psiphon,
    xray: _xray,
    warp: _warp,
  );
  bool _defaultsApplied = false;
  bool _mozBusy = false;

  /// Build 2205 (scan 56): the one-time Mozilla defaults
  /// retry while any of them is still unapplied — a launch
  /// that found a session already running (or the core not
  /// answering) used to skip them for the whole process,
  /// and _applyEmber2Defaults even set its done-flag
  /// without applying anything, skipping them forever.
  /// The timer exists only until all three flags land.
  Timer? _defaultsRetryTimer;

  void _scheduleDefaultsRetry() {
    if (_defaultsRetryTimer != null || !mounted) return;
    final s = widget.settings;
    if (s.ember2DefaultsApplied &&
        s.transportPinned &&
        s.upstreamConnectionsPinned) {
      return;
    }
    _defaultsRetryTimer = Timer(const Duration(minutes: 2), () {
      _defaultsRetryTimer = null;
      if (!mounted) return;
      unawaited(_applyEmber2Defaults());
      unawaited(
        _applyTransportDefault().then(
          (_) => _applyUpstreamConnectionsDefault(),
        ),
      );
    });
  }

  // Build 2147 (fix item #23): the build 2075 compact-rail
  // mechanism is gone — the non-Home header no longer stacks
  // the chips in a column at all (see _header), so there is
  // no short-window fold left to compute.

  // Pause with auto-resume (build 2033): the mode whose
  // connection is paused, when it comes back, and the timers
  // that drive the countdown and the resume. In-memory only —
  // if the app process dies, the pause dies with it and the
  // engine simply stays off (nothing is faked with a native
  // alarm the tree does not have).
  int? _pausedMode;
  DateTime? _resumeAt;

  /// Build 2092 (item 33): the 1 s pause-countdown tick. It
  /// used to setState the whole shell every second; now only
  /// the countdown Text listens to it.
  final ValueNotifier<int> _pauseTick = ValueNotifier<int>(0);
  Timer? _pauseTimer;
  Timer? _pauseTicker;

  CoreController get core => widget.core;

  /// Whether the app is in the foreground, for the poll
  /// cadence feed (build 2050, audit §3 battery): every engine
  /// controller polls at its live 2 s cadence only while this
  /// is true, and the Mozilla core poller also keys on the
  /// engine on stage. Tunnels behave identically either way —
  /// only the UI-side supervision slows down.
  bool _foreground = true;

  /// Build 2181 (F1): the core forgets the relay key on
  /// restart, so the vault key is re-pushed the first time the
  /// core answers. Best-effort and silent — the relay paths
  /// push it again before they need it, so a missed push here
  /// degrades to a direct retry, never to a broken connect.
  /// Build 2181 FIX (review M5): the legacy migration runs
  /// first, so a pre-2181 file key is copied to the vault
  /// and cleared from config.json on the first answer after
  /// upgrade, before the push.
  void _pushRelayKeyWhenCoreReady() {
    Future<void> migrateAndPush() async {
      await _bootstrap.migrateLegacyRelayKey();
      await _bootstrap.pushRelayKey();
    }

    if (core.status != null) {
      unawaited(migrateAndPush());
      return;
    }
    void listener() {
      if (core.status == null) return;
      core.removeListener(listener);
      unawaited(migrateAndPush());
    }

    core.addListener(listener);
  }

  /// Pushes the cadence state into every controller.
  void _applyCadence() {
    _xray.setForeground(_foreground);
    _psiphon.setForeground(_foreground);
    _lantern.setForeground(_foreground);
    _openvpn.setForeground(_foreground);
    _warp.setForeground(_foreground);
    _masque.setForeground(_foreground);
    _ur.setForeground(_foreground);
    _qeli.setForeground(_foreground);
    _zurvan.setForeground(_foreground);
    core.setForeground(_foreground);
    core.setEngineFocus(mode == 0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _applyCadence();
    // Build 2207 (rescan D1): the opt-in timers follow
    // the foreground — budget stretches to the counters'
    // background freshness, the pause countdown ticker
    // stops while nobody can see it.
    _syncBudgetTimer();
    _syncPauseTicker();
    // Build 2095 (whole-app journey audit #4): the lock
    // re-arms after a real backgrounding. It used to be
    // one-unlock-per-process: _unlocked was set once and
    // never reset, despite the Settings copy "a PIN asked
    // when the app opens".
    if (state == AppLifecycleState.paused) {
      _backgroundedAt = DateTime.now();
      _backgroundedClock = Stopwatch()..start(); // Build 2171 (L-1)
      // Build 2098 (post-2097 audit L28): the snapshot is
      // the flight's say over THIS backgrounding — a live
      // flight suppresses the re-lock, a stranded one
      // (stranded pick, IMP-R) no longer does.
      _bgWasSystemUiFlight = SystemUiFlight.suppressesRelock;
    } else if (state == AppLifecycleState.resumed) {
      final bg = _backgroundedAt;
      _backgroundedAt = null;
      final bgClock = _backgroundedClock;
      _backgroundedClock = null;
      bgClock?.stop();
      final wasFlight = _bgWasSystemUiFlight;
      _bgWasSystemUiFlight = false;
      if (bg != null &&
          _unlocked &&
          widget.settings.appLockEnabled &&
          relockDue(
            backgroundedAt: bg,
            resumedAt: DateTime.now(),
            systemUiFlight: wasFlight,
            monotonicElapsed: bgClock?.elapsed, // Build 2171 (L-1)
          )) {
        setState(() => _unlocked = false);
      }
      // Build 2116 (B7-1): re-arbitrate against the native
      // VPN-slot claim — an engine may have been started
      // (or resurrected) while the app was away.
      unawaited(_reArbitrateFromClaim());
    }
    // Build 2055 (audit B-M1): leaving the foreground lands
    // any debounced stats totals — a backgrounded app may be
    // killed before the next 30 s write, and the disconnect
    // flush never runs for a killed process.
    if (!_foreground) {
      unawaited(_xray.flushStatsOnBackground());
      // Build 2205 (scan 65): checkpoint the open battery
      // session before a possible background kill.
      final log = _batteryLog;
      final snap = _batteryTracker?.openSnapshot(
        DateTime.now().millisecondsSinceEpoch,
      );
      if (log != null && snap != null) unawaited(log.checkpointOpen(snap));
    }
  }

  /// The engine the panel shows: 0 = Mozilla, 1 = V2Ray,
  /// 2 = Psiphon, 3 = Lantern, 4 = OpenVPN (persisted). 2024:
  /// Lantern is back as mode 3; 2025: OpenVPN takes mode 4 —
  /// the slot WARP held before 2023, so a stored 4 from that
  /// era now opens OpenVPN, the same benign resurrection
  /// Lantern's 3 had. Build 2032 adds 5 = WireGuard (the Xray
  /// carrier's own section), 6 = WARP and 7 = MASQUE (the
  /// ralysnd Aether engines). Build 2156 adds 8 = URnetwork
  /// (the SDK engine). Build 2194 removes the Proton mode 9
  /// (added 2193, removed by owner order). Build 2209
  /// (owner pick) reuses 9 for Qeli: a stored 9 from the
  /// Proton era now opens the Qeli page — benign like the
  /// Lantern/WARP resurrections above, since the engine is
  /// default OFF and its connect refuses plainly until
  /// switched on in Settings. Values outside 0..9 read as
  /// Mozilla, never a dead page.
  int get mode {
    final m = widget.settings.emberMode;
    return m >= 0 && m <= 9 ? m : 0;
  }

  set mode(int value) => widget.settings.update(emberMode: value);

  /// Build 2133: the V2Ray servers surface is a dedicated
  /// full-screen page now (the owner's approved full
  /// tab), pushed over the shell from the V2Ray entry
  /// points. Other modes keep the Servers tab — their
  /// lists live there (Mozilla locations, Psiphon
  /// regions, Lantern's list).
  void _openServersTab() {
    if (mode == 1) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => V2RayPage(
            xray: _xray,
            psiphon: _psiphon,
            onOpenAccounts: () => setState(() => _tab = 2),
          ),
        ),
      );
    } else {
      setState(() => _tab = 1);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _applyCadence();
    // Build 2181 (F1): the core forgets the relay key on
    // restart — re-push the vault key the first time it
    // answers, so the always-on fallback can use it.
    _pushRelayKeyWhenCoreReady();
    // Build 2161 (camouflage icon): re-assert the remembered
    // launcher face at every shell start — an OS component
    // reset (or a restore onto a new phone) must not silently
    // un-disguise the app, nor leave it disguised after the
    // owner turned the setting off.
    unawaited(
      LauncherIconChannel.setCamouflage(widget.settings.camouflageIcon),
    );
    // Build 2098 (post-2097 audit §7, item U-A): while an
    // Xray session is up, the updater reaches GitHub through
    // the session's own local HTTP inbound instead of only
    // connecting directly — the direct check is the first
    // thing a filtered network eats (see ember_updater.dart).
    EmberUpdater.instance?.localProxyResolver = () =>
        _xray.state.running ? '127.0.0.1:${_xray.settings.httpPort}' : null;
    // Build 2098 (verification V-3): the credentials for
    // that proxy when the session's inbound demands them —
    // the config builder's own selection, mirrored (the LAN
    // login when it is ready, else the local-proxy login).
    EmberUpdater.instance?.localProxyCredentialsResolver = () {
      final s = _xray.settings;
      // Build 2205 round 2 (scan 47): the ONE selection.
      if (!s.inboundAuthReady) return null;
      return (user: s.inboundAuthUser, pass: s.inboundAuthPass);
    };
    _xray.stopOtherEngine = () async {
      // 2205r2 (N2): every stop's confirmation counts; a
      // false anywhere aborts the connect that asked.
      var ok = await _stopMozilla(cascadeFrom: 'v2ray');
      ok = await _stopPsiphon() && ok;
      ok = await _stopLantern() && ok;
      ok = await _stopOpenVpn() && ok;
      ok = await _stopAether() && ok;
      ok = await _stopUr() && ok;
      ok = await _stopQeli() && ok;
      ok = await _stopZurvan() && ok;
      return ok;
    };
    // Build 2254: SS-inside-WARP entry = Aether cfwarp
    // proxy-only (20870); Xray owns the TUN above it.
    _xray.startAetherWarpProxy = () => _warp.startChainProxyOnly();
    _warp.chainNote = (m) => _xray.diagnostics.add('chain', m);
    _xray.stopAetherWarpProxy = () => _warp.stopChainProxyOnly();
    _xray.restoreAetherWarpProxy = () =>
        _warp.stopChainProxyOnly(restoreConverted: true);
    // Scan A (L1/M5): alive means THIS process owns the
    // chain entry (chainProxyOnly) and it runs — a cached
    // running=true from before a UI restart, with no owner,
    // must not keep a dead chain presented as live; the
    // supervision then disconnects honestly. (connected is
    // not required: a reconnecting entry keeps running.)
    _xray.aetherWarpProxyAlive = () =>
        _warp.chainProxyOnly && _warp.state.running;
    // Build 2190 (LC2-1): the Lab run-start refusal and
    // phase/restore vetoes read the shell's engine state
    // through these — a connect in flight (any engine,
    // chain, emergency, bootstrap donor) refuses the run
    // start; a live non-Xray session vetoes the phase
    // borrow and the restore dial.
    // Build 2191 (R2191-3 round 4): an automatic
    // setMode (first-run defaults) in flight counts
    // as connect-in-flight — the run start refuses
    // honestly instead of starting during the
    // defaults channel call and being cycled over
    // (AndroidCore.setMode serializes on this).
    _xray.labExternalConnectInFlight = () =>
        _anyEngineConnecting ||
        _chainRunning ||
        _emergencyRunning ||
        AndroidCore.automaticSetModeInFlight;
    // Build 2190 (LC5-1): a live L3 Bridge session counts
    // here too — it is the V2Ray/WireGuard sections'
    // session (modes 1/5, so _engineActive(1)/(5) cannot
    // name it without also naming the borrowable Xray
    // session), but the phase must never borrow over it
    // or restore over it. bridgeSessionActive is the
    // Dart-adopted evidence beside the native claim
    // (bridgeRunning) the controller also reads.
    _xray.labExternalEngineActive = () =>
        _xray.bridgeSessionActive ||
        _engineActive(0) ||
        _engineActive(2) ||
        _engineActive(3) ||
        _engineActive(4) ||
        _engineActive(6) ||
        _engineActive(7) ||
        _engineActive(8) ||
        _engineActive(9) ||
        _zurvan.state.heldOrRunning;
    // Build 2191 (R2191-1 round 9): per-engine
    // identity for the non-snapshot engines — the
    // OR above masks a Mozilla waiting->running
    // transition or a WARP/MASQUE landing behind an
    // already-active engine. WARP/MASQUE ride
    // running / connected / stage / sinceMs /
    // server / tun, so a landing, reconnect or
    // endpoint switch moves the string. Snapshot
    // engines (Psiphon/Lantern/UR/Bridge/OpenVPN)
    // are judged natively per engine and are not
    // repeated here.
    // Build 2191 (R2191-1 round 10): Mozilla rides a
    // session identity, not the phase name alone —
    // phase / state-since (the Go supervisor stamps
    // it on every phase/message change, so a
    // running->waiting->running flip-flop between
    // probes moves it) / proxy upstream (the
    // server) / country / city / transport / proxy
    // started-at / sleeping-since / sleep-wake
    // generation (round 11: a sleep+wake pair
    // between probes leaves sleeping-since null
    // again, same server — the generation moves) /
    // session generation (round 12: an internal
    // session replacement — Reconnect, rebuild
    // redial, pass-renewal swap — inside the live
    // controller moves no other leg in proxy mode)
    // / pool-slot generation (rounds 13-14:
    // replacement INSIDE the pool — a slot emptied
    // by retire (served or not), a saturation
    // fallback serve, a replenished slot
    // installing — moves
    // no session-generation leg; h1's fresh dial
    // per tunnel is deliberately not counted and is
    // named in the Lab journal caveat)
    // / network-changed-at (round 12: the phone's
    // last network-change report, already in the
    // status payload) / exit IPv4+IPv6+ country /
    // selection. A server switch
    // preserving running moves upstream/exit; an
    // internal reconnect moves since/started-at.
    // The run start and the per-probe judge force
    // fresh phase reads while it is on/non-off, so
    // this never judges the stale cache alone (the
    // pre-marker comparator is fresh too, round
    // 10). Compared in memory only — the string
    // carries the exit address and is never
    // journaled or persisted.
    _xray.labExternalEngineStates = () => {
      'mozilla': core.status == null
          ? 'unknown'
          : '${core.status!.state.phase.name}/'
                '${core.status!.state.since?.millisecondsSinceEpoch}/'
                '${core.status!.proxy?.upstream}/'
                '${core.status!.proxy?.countryCode}/'
                '${core.status!.proxy?.cityName}/'
                '${core.status!.proxy?.transport}/'
                '${core.status!.proxy?.startedAt?.millisecondsSinceEpoch}/'
                '${core.status!.proxy?.sleepingSince?.millisecondsSinceEpoch}/'
                '${core.status!.proxy?.sleepWakeGeneration}/'
                '${core.status!.proxy?.sessionGeneration}/'
                '${core.status!.proxy?.poolSlotGeneration}/'
                '${core.status!.networkChangedAt?.millisecondsSinceEpoch}/'
                '${core.status!.exit?.ipv4}/'
                '${core.status!.exit?.ipv6}/'
                '${core.status!.exit?.countryCode}/'
                '${core.status!.selection}',
      'warp':
          '${_warp.state.running}/${_warp.connected}/'
          '${_warp.state.stage}/${_warp.state.sinceMs}/'
          '${_warp.state.server}/${_warp.tunRunning}',
      'masque':
          '${_masque.state.running}/${_masque.connected}/'
          '${_masque.state.stage}/${_masque.state.sinceMs}/'
          '${_masque.state.server}/${_masque.tunRunning}',
    };
    // Build 2191 (R2191-1 round 2): _engineActive(0)
    // and _engineConnecting(0) read core.status, a
    // poll cache (30 s heartbeat while Mozilla is
    // unfocused, and refresh() is swallowable by an
    // in-flight poll) — the Lab run start forces
    // this fresh, unswallowable read before its
    // external baseline and after its settle, so a
    // pre-marker widget/QS tap cannot hide behind
    // the stale phase. Mozilla is the only engine a
    // native tap can start (widget/QS; every other
    // engine's notification action is stop-only) and
    // the only one whose Dart connecting flag is not
    // set synchronously by the start itself — the
    // lag-invisible leg was this one.
    _xray.labFreshExternalStatus = () => core.refreshFresh();
    // Build 2191 (R2191-1 round 3): the synchronously-
    // set native on-state beside the fresh phase —
    // the phase flips in the Go supervisor goroutine,
    // so a pre-marker tap fully landed can read
    // phase-off in both fresh reads; CoreService.on /
    // isOn() cannot lag that way. Wired here in
    // initState, before the Lab page is reachable
    // (the lock pins the placement: the controller's
    // null-callback reading is no-shell only).
    _xray.labExternalOnState = () => AndroidCore.mozillaOnState();
    // Build 2191 (R2191-1 round 10): Mozilla's native
    // session identity (on / on-since / connect
    // generation) beside the on-state — a
    // turnOff+turnOn flip-flop between probes
    // preserving the phase moves the generation.
    // Wired here in initState like the on-state.
    _xray.labExternalOnIdentity = () => AndroidCore.mozillaOnIdentity();
    // Build 2191 (R2191-3): AndroidCore.setMode's Lab
    // gate — a user mode change (Settings) cancels
    // the run like a user connect; an automatic one
    // (first-run defaults below) stands down. Wired
    // here in initState so no Settings surface is
    // reachable unwired.
    AndroidCore.labCancelForUserAction = () =>
        _xray.cancelDpiLabRunForUserAction();
    AndroidCore.labRunActive = () => _xray.dpiLabRunActive;
    // Build 2116 (audit AB-04): Mozilla pass boundaries
    // land in the connect journal the Diagnostics export
    // carries.
    core.journalLine = (line) => _xray.diagnostics.add('mozilla', line);
    // The chain underlay (build 2029A) starts with the Psiphon
    // engine's own settings — region, upstream, protocols —
    // so the Psiphon page stays the one place they are chosen.
    _xray.underlayParams = () => (
      region: _psiphon.settings.region,
      upstream: _psiphon.settings.upstream,
      protocols: _psiphon.settings.protocols.toList(),
    );
    // Launcher shortcuts (build 2093): the starred configs
    // publish as long-press app-icon shortcuts while the switch
    // in Settings is on — the same callback shape as the tunnel
    // MTU and the local DNS below.
    _xray.launcherShortcutsEnabled = () =>
        widget.settings.launcherShortcutsEnabled;
    // The global tunnel MTU (build 2038, queue 2f) lives in the
    // Xray settings; the other engines read it at connect time
    // through these callbacks, so a change in Settings applies
    // to the next connect without an app restart.
    _psiphon.tunnelMtu = () => _xray.settings.tunnelMtu;
    _lantern.tunnelMtu = () => _xray.settings.tunnelMtu;
    _warp.tunnelMtu = () => _xray.settings.tunnelMtu;
    _masque.tunnelMtu = () => _xray.settings.tunnelMtu;
    // Build 2156: the URnetwork engine reads the kill
    // switch at connect time, and its accounts are the
    // build-2154 URnetwork accounts the Xray controller
    // owns (labels + ids; the keys stay in the vault).
    // Build 2158: it no longer reads the tunnel MTU — the
    // UR TUN takes the SDK's own MTU inside the service.
    _ur.killSwitchEnabled = () => _xray.settings.killSwitch;
    // Build 2209: Qeli reads its gate + the kill switch
    // at connect time, the same callback shape.
    _qeli.enabled = () => _xray.settings.qeliEnabled;
    _qeli.killSwitchEnabled = () => _xray.settings.killSwitch;
    // Build 2228: Zurvan reads its gate + the kill switch
    // at connect time, and dials the existing profile list.
    _zurvan.enabled = () => _xray.settings.zurvanEnabled;
    _zurvan.killSwitchEnabled = () => _xray.settings.killSwitch;
    _zurvan.profilesProvider = () => _xray.profiles;
    _ur.accountsProvider = () => _xray.urAccounts;
    // Build 2097 (post-2096 audit C7): the kill switch
    // reaches the Aether slots' TUN starts the same way —
    // its Settings copy has promised WARP coverage since
    // build 2063, but the value never left the Xray path.
    _warp.killSwitchEnabled = () => _xray.settings.killSwitch;
    _masque.killSwitchEnabled = () => _xray.settings.killSwitch;
    // Build 2159 (B2): the WARP learning opt-ins reach the
    // Aether slots the same callback way.
    _warp.warpPerNetworkLearning = () => _xray.settings.warpPerNetworkLearning;
    _masque.warpPerNetworkLearning = () =>
        _xray.settings.warpPerNetworkLearning;
    _warp.warpDeepSearchEnabled = () => _xray.settings.warpDeepSearchEnabled;
    _masque.warpDeepSearchEnabled = () => _xray.settings.warpDeepSearchEnabled;
    // Build 2175 fix C (H3 + M4): the Aether slots' connect-failure
    // demotion and ladder family fold reach the country plugin the
    // same callback way — the controller cannot import the country
    // client without cycling the import.
    _warp.onConnectFailure = _demoteWarpCountryPeer;
    _masque.onConnectFailure = _demoteWarpCountryPeer;
    _warp.warpHasIpv6Route = () => WarpCountryClient().hasIpv6Route();
    _masque.warpHasIpv6Route = () => WarpCountryClient().hasIpv6Route();
    // Build 2125 (audit A25-15 / P-22): the Aether TUN
    // starts take the user's tunnel DNS and IPv6 choices
    // from the same Xray settings, like the MTU and the
    // kill switch above — up to 2124 they silently ran on
    // the platform defaults (1.1.1.1, IPv6 on).
    _warp.tunDns = () => _xray.settings.localDns;
    _warp.tunIpv6 = () => _xray.settings.ipv6Route;
    _masque.tunDns = () => _xray.settings.localDns;
    _masque.tunIpv6 = () => _xray.settings.ipv6Route;
    // Build 2126 (audit A26-30): the Aether TUN-DNS
    // family guard's substitution note lands in the
    // shared diagnostics journal.
    _warp.dnsGuardNote = (m) => _xray.diagnostics.add('dns', m, ok: false);
    _masque.dnsGuardNote = (m) => _xray.diagnostics.add('dns', m, ok: false);
    // The tunnel DNS (build 2057, audit §6 engine low) lives in
    // the Xray settings too; Psiphon and Lantern read it at
    // connect time through these callbacks, so a change in
    // Settings applies to the next connect without an app
    // restart — neither tunnel silently keeps 1.1.1.1 anymore.
    _psiphon.localDns = () => _xray.settings.localDns;
    // Build 2125 (audit A25-04 / plan S-4): the kill
    // switch reaches the standalone Psiphon TUN start the
    // same way — up to 2124 it enforced only in
    // XrayVpnService, so a dead Psiphon session silently
    // returned the device to direct traffic.
    _psiphon.killSwitchEnabled = () => _xray.settings.killSwitch;
    _lantern.localDns = () => _xray.settings.localDns;
    // Build 2125 (audit A25-04): the kill switch reaches
    // the Lantern TUN start the same way.
    _lantern.killSwitchEnabled = () => _xray.settings.killSwitch;
    // Build 2057 (audit F-M4): Psiphon's TUN captures IPv6 only
    // when the Xray settings say so (ipv6Route) — same callback
    // shape as the MTU/DNS above, read at connect time.
    _psiphon.tunnelIpv6 = () => _xray.settings.ipv6Route;
    _psiphon.stopOtherEngine = () async {
      var ok = true;
      ok = await _stopMozilla(cascadeFrom: 'psiphon') && ok;
      if (_xraySessionLive) ok = await _xray.disconnect() && ok; // 2206 A1
      ok = await _stopLantern() && ok;
      ok = await _stopOpenVpn() && ok;
      ok = await _stopAether() && ok;
      ok = await _stopUr() && ok;
      ok = await _stopQeli() && ok;
      ok = await _stopZurvan() && ok;
      return ok;
    };
    _lantern.stopOtherEngine = () async {
      var ok = true;
      ok = await _stopMozilla(cascadeFrom: 'lantern') && ok;
      if (_xraySessionLive) ok = await _xray.disconnect() && ok; // 2206 A1
      ok = await _stopPsiphon() && ok;
      ok = await _stopOpenVpn() && ok;
      ok = await _stopAether() && ok;
      ok = await _stopUr() && ok;
      ok = await _stopQeli() && ok;
      ok = await _stopZurvan() && ok;
      return ok;
    };
    _openvpn.stopOtherEngine = () async {
      var ok = true;
      ok = await _stopMozilla(cascadeFrom: 'openvpn') && ok;
      if (_xraySessionLive) ok = await _xray.disconnect() && ok; // 2206 A1
      ok = await _stopPsiphon() && ok;
      ok = await _stopLantern() && ok;
      ok = await _stopAether() && ok;
      ok = await _stopUr() && ok;
      ok = await _stopQeli() && ok;
      ok = await _stopZurvan() && ok;
      return ok;
    };
    _ur.stopOtherEngine = () async {
      var ok = true;
      ok = await _stopMozilla(cascadeFrom: 'urnetwork') && ok;
      if (_xraySessionLive) ok = await _xray.disconnect() && ok; // 2206 A1
      ok = await _stopPsiphon() && ok;
      ok = await _stopLantern() && ok;
      ok = await _stopOpenVpn() && ok;
      ok = await _stopAether() && ok;
      // Build 2209 round 2 (M-2209-2): Qeli was the one
      // engine this hook did not stop — URnetwork could
      // start over a live (or kill-switch-held) Qeli TUN
      // with only the native fire-and-forget claim
      // between them. A false here aborts the connect.
      ok = await _stopQeli() && ok;
      ok = await _stopZurvan() && ok;
      return ok;
    };
    _qeli.stopOtherEngine = () async {
      var ok = true;
      ok = await _stopMozilla(cascadeFrom: 'qeli') && ok;
      if (_xraySessionLive) ok = await _xray.disconnect() && ok; // 2206 A1
      ok = await _stopPsiphon() && ok;
      ok = await _stopLantern() && ok;
      ok = await _stopOpenVpn() && ok;
      ok = await _stopAether() && ok;
      ok = await _stopUr() && ok;
      ok = await _stopZurvan() && ok;
      return ok;
    };
    _zurvan.stopOtherEngine = () async {
      var ok = true;
      ok = await _stopMozilla(cascadeFrom: 'zurvan') && ok;
      if (_xraySessionLive) ok = await _xray.disconnect() && ok; // 2206 A1
      ok = await _stopPsiphon() && ok;
      ok = await _stopLantern() && ok;
      ok = await _stopOpenVpn() && ok;
      ok = await _stopAether() && ok;
      ok = await _stopUr() && ok;
      ok = await _stopQeli() && ok;
      return ok;
    };
    // Build 2125 (audit A25-04): the kill switch reaches
    // the OpenVPN TUN start the same way.
    _openvpn.killSwitchEnabled = () => _xray.settings.killSwitch;
    _warp.stopOtherEngine = () async {
      var ok = true;
      ok = await _stopMozilla(cascadeFrom: 'warp') && ok;
      if (_xraySessionLive) ok = await _xray.disconnect() && ok; // 2206 A1
      ok = await _stopPsiphon() && ok;
      ok = await _stopLantern() && ok;
      ok = await _stopOpenVpn() && ok;
      ok = await _stopUr() && ok;
      ok = await _stopQeli() && ok;
      ok = await _stopZurvan() && ok;
      if (_masque.state.running || _masque.tunRunning) {
        ok = await _masque.disconnect() && ok;
      }
      return ok;
    };
    _masque.stopOtherEngine = () async {
      var ok = true;
      ok = await _stopMozilla(cascadeFrom: 'masque') && ok;
      if (_xraySessionLive) ok = await _xray.disconnect() && ok; // 2206 A1
      ok = await _stopPsiphon() && ok;
      ok = await _stopLantern() && ok;
      ok = await _stopOpenVpn() && ok;
      ok = await _stopUr() && ok;
      ok = await _stopQeli() && ok;
      ok = await _stopZurvan() && ok;
      if (_warp.state.running || _warp.tunRunning) {
        ok = await _warp.disconnect() && ok;
      }
      return ok;
    };
    unawaited(
      _xray.load().then((_) async {
        // The Mozilla connect path (AndroidCore.setOn) cannot take
        // the MTU as an argument — CoreController's turnOn is (bool)
        // and shared with desktop — so the shell mirrors the loaded
        // value into AndroidCore.tunnelMtu (build 2038, queue 2f);
        // the settings page keeps it in sync on every change.
        AndroidCore.tunnelMtu.value = _xray.settings.tunnelMtu;
        // Build 2127 (H4): the same mirror for the kill
        // switch (the Mozilla engine's hold reads it).
        AndroidCore.killSwitch.value = _xray.settings.killSwitch;
        // Build 2181 (F5): the same mirror for TUN reuse
        // (the Mozilla reconnect path reads it — the same
        // setting that gates the Xray path).
        AndroidCore.tunReuseOnReconnect.value =
            _xray.settings.tunReuseOnReconnect;
        // Build 2194: purge the removed Proton engine's
        // managed profiles / vault entries / options file
        // BEFORE shortcuts/seed read the profile list, so a
        // managed profile is never shortcut or shown.
        await _xray.purgeRemovedProton2194();
        // Build 2093: the starred set becomes the shortcut set
        // once the profiles are loaded.
        unawaited(_xray.syncLauncherShortcuts());
        // Build 2147 (feature #21b): the one-time seeding of
        // the built-in default subscriptions.
        unawaited(_xray.seedDefaultSubscriptions2147());
      }),
    );
    _psiphon.load();
    _lantern.load();
    _openvpn.load();
    _warp.load();
    _masque.load();
    _ur.load();
    _qeli.load();
    _zurvan.load();
    // Build 2065: per-network winner memory, auto-connect
    // triggers and the scheduled-health tick all ride the
    // platform network callback armed here.
    _armNetworkTracking();
    _applyEmber2Defaults();
    // Build 2112: the upstream-connections pin runs AFTER the
    // transport pin, not beside it — editSettings is a
    // read-modify-write over the core's settings document, and
    // two one-time pins editing it concurrently could each
    // write back a copy missing the other's change.
    unawaited(
      _applyTransportDefault().then((_) => _applyUpstreamConnectionsDefault()),
    );
    // Keep the controllers' view of their services fresh on return.
    unawaited(_xray.refreshState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pauseTimer?.cancel();
    _pauseTicker?.cancel();
    _pauseTick.dispose();
    _netSub?.cancel();
    _rotateSub?.cancel();
    _screenOffSub?.cancel();
    _powerSub?.cancel();
    _ovpnFileSub?.cancel();
    _shortcutSub?.cancel();
    _deepLinkSub?.cancel();
    _defaultsRetryTimer?.cancel();
    widget.settings.removeListener(_syncBudgetTimer);
    for (final l in _batteryListenables) {
      l.removeListener(_onEngineNotifyBattery);
    }
    _budgetTimer?.cancel();
    _batteryCheckpointTimer?.cancel();
    _batteryPendingTimer?.cancel();
    _batteryLogRetryTimer?.cancel();
    // Round-2 (scan 65): checkpoint the open battery
    // session synchronously instead of closing it — the
    // engine may still be running in its service process
    // after this shell is gone, and the next shell either
    // adopts the checkpoint (same engine live) or
    // recovers it as incomplete. Closing here split one
    // live session into a finished record plus a fresh
    // session. (Supersedes the 2116 takeOpen+addSync
    // dispose shape; the sync write itself is kept.)
    final batterySnapshot = _batteryTracker?.openSnapshot(
      DateTime.now().millisecondsSinceEpoch,
    );
    if (batterySnapshot != null) {
      try {
        _batteryLog?.checkpointOpenSync(batterySnapshot);
      } catch (_) {
        // Teardown hygiene only — a failed checkpoint
        // write must never break dispose.
      }
    }
    _xray.dispose();
    _psiphon.dispose();
    _lantern.dispose();
    _openvpn.dispose();
    _warp.dispose();
    _masque.dispose();
    _ur.dispose();
    _qeli.dispose();
    _zurvan.dispose();
    super.dispose();
  }

  /// Ember 2's baked-in first-run defaults, applied once per install:
  /// VPN mode (not proxy), smart routing off, encrypted DNS on — the
  /// three settings behind the "sites do not open" reports on v1.
  /// Applied only while neither engine is connected.
  Future<void> _applyEmber2Defaults() async {
    if (widget.settings.ember2DefaultsApplied || _defaultsApplied) return;
    _defaultsApplied = true;
    // The Mozilla core needs a moment to answer after launch.
    for (var i = 0; i < 30 && core.status == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (core.status == null || core.status?.state.phase == Phase.running) {
      // Build 2205 (scan 56): nothing applied — the done
      // flag must NOT be set (it was, skipping the defaults
      // forever); retry in this process and next launch.
      _defaultsApplied = false;
      _scheduleDefaultsRetry();
      return;
    }
    try {
      {
        // 1. The connection mode: VPN.
        // Build 2191 (R2191-3): automatic — stands
        // down (throws) while a Lab run is active;
        // the catch below leaves the defaults flag
        // unset so a later launch retries, instead of
        // cycling a session mid-run.
        await AndroidCore.setMode('vpn', automatic: true);
        // 2. Smart routing off, 3. DoH defaults in place.
        await core.editSettings((config) {
          final routing = config['routing'];
          if (routing is Map<String, Object?>) {
            routing['enabled'] = false;
          }
          final dns = config['dns'];
          if (dns is Map<String, Object?>) {
            final servers = dns['servers'];
            final list = servers is List ? servers : const [];
            final encrypted =
                list.isNotEmpty &&
                list.every(
                  (s) =>
                      s.toString().startsWith('https://') ||
                      s.toString().startsWith('tls://'),
                );
            if (!encrypted) {
              dns['servers'] = [
                'https://1.1.1.1/dns-query',
                'https://8.8.8.8/dns-query',
                'https://9.9.9.9/dns-query',
              ];
            }
          }
        });
      }
    } catch (_) {
      // A core that is not answering keeps its settings; the flag stays
      // unset so the next launch tries again.
      _defaultsApplied = false;
      _scheduleDefaultsRetry();
      return;
    }
    // Build 2057 (audit F-H10): this runs from an async continuation
    // (core-status waits + platform calls) that the test clock — and
    // on a slow device, a frame boundary — can land inside a build,
    // and notifyListeners() mid-build throws "setState() called
    // during build" on the shell's ListenableBuilders. The flag is
    // bookkeeping; apply it after the current frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.settings.update(ember2DefaultsApplied: true);
    });
  }

  bool _transportApplied = false;

  /// The Mozilla transport default, pinned once (2024 — the
  /// desktop 2.0.5 pin brought to Android): proxy.transport =
  /// "h2". The core's factory default is already "h2" (its
  /// config defaults set it), but an install whose SAVED core
  /// config says "h3" — the Settings transport choice writes it,
  /// and its unset state displays as h3 — pays for it on every
  /// connect on a UDP-hostile network: the H3 (QUIC) session
  /// attempt runs under the core's whole 20 s ConnectTimeout
  /// across the server's addresses before the engine falls back
  /// to H2. That is the owner's ~10 s Android connect. Pin H2
  /// once, while the engine is not running; afterwards the
  /// Settings choice owns the value (AppSettings.transportPinned).
  Future<void> _applyTransportDefault() async {
    if (widget.settings.transportPinned || _transportApplied) return;
    _transportApplied = true;
    // The Mozilla core needs a moment to answer after launch.
    for (var i = 0; i < 30 && core.status == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    final status = core.status;
    if (status == null || status.state.phase == Phase.running) {
      // Nothing answered, or a tunnel is already up: keep the flag
      // unset so a later launch tries again.
      _transportApplied = false;
      _scheduleDefaultsRetry();
      return;
    }
    try {
      await core.editSettings((config) {
        final proxy = config['proxy'];
        if (proxy is Map<String, Object?>) {
          proxy['transport'] = 'h2';
        }
      });
    } catch (_) {
      _transportApplied = false;
      _scheduleDefaultsRetry();
      return;
    }
    // Build 2057 (audit F-H10): same mid-build notify hazard as
    // _applyEmber2Defaults above — the flag is bookkeeping, so it
    // lands after the current frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.settings.update(transportPinned: true);
    });
  }

  bool _upstreamConnectionsApplied = false;

  /// The Mozilla session pool, pinned once (build 2112 —
  /// mozilla-fix-plan.md, fix A): proxy.upstream_connections
  /// = 4. The core ships the value at its desktop default of
  /// 1 — ONE H2 session carrying every app on the phone, its
  /// stream ceiling set by the server; saturation waits (a
  /// tunnel can sit 10 s for a free stream) and single-session
  /// rebuild churn follow, and sites fail while the tunnel
  /// shows connected — the shape the owner proved against
  /// Arman VPN on 2026-11-18. The core's pool machinery for
  /// >1 already exists and round-robins on the TUN path; only
  /// the value was wrong for a phone. The core's own Default()
  /// is 4 from this build, but an install whose SAVED core
  /// config says 1 keeps 1 — so pin it once here, while the
  /// engine is not running; afterwards the core config owns
  /// the value (AppSettings.upstreamConnectionsPinned).
  Future<void> _applyUpstreamConnectionsDefault() async {
    if (widget.settings.upstreamConnectionsPinned ||
        _upstreamConnectionsApplied) {
      return;
    }
    _upstreamConnectionsApplied = true;
    // The Mozilla core needs a moment to answer after launch.
    for (var i = 0; i < 30 && core.status == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    final status = core.status;
    if (status == null || status.state.phase == Phase.running) {
      // Nothing answered, or a tunnel is already up: keep the flag
      // unset so a later launch tries again.
      _upstreamConnectionsApplied = false;
      _scheduleDefaultsRetry();
      return;
    }
    try {
      await core.editSettings((config) {
        final proxy = config['proxy'];
        if (proxy is Map<String, Object?>) {
          proxy['upstream_connections'] = 4;
        }
      });
    } catch (_) {
      _upstreamConnectionsApplied = false;
      _scheduleDefaultsRetry();
      return;
    }
    // Build 2057 (audit F-H10): same mid-build notify hazard as
    // _applyTransportDefault above — the flag is bookkeeping, so
    // it lands after the current frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.settings.update(upstreamConnectionsPinned: true);
    });
  }

  /// The Xray engine's arbitration hook: Mozilla goes fully off first.
  ///
  /// [cascadeFrom] names the engine whose stopOtherEngine
  /// hook is calling (build 2098 verification, iteration
  /// 2): when the Mozilla bootstrap itself is starting that
  /// very engine as its donor, the hook call is the donor's
  /// own cascade and must not cancel the prepare; a cascade
  /// from any OTHER engine — or a direct call, which passes
  /// null — cancels it. See MozillaBootstrap.cancelFromCascade.
  Future<bool> _stopMozilla({String? cascadeFrom}) async {
    // Build 2098 (post-2097 audit M17): cancel any in-flight
    // bootstrap preparation FIRST. The stop used to no-op
    // through the whole bootstrap window (nothing was
    // running or starting yet), so a Stop or engine switch
    // during preparation let the bootstrap finish and
    // complete a connect the user had already abandoned.
    // cancel() only bumps the bootstrap's generation — the
    // in-flight prepareIfNeeded returns cancelled at its
    // next check (donor and relay branches alike).
    // Build 2098 verification V-1: through the CASCADE entry
    // (cancelFromCascade), not a bare cancel() — _stopMozilla
    // is also what a donor engine's stopOtherEngine hook
    // calls while the bootstrap itself is starting that
    // donor, and a bare cancel there aborted every
    // engine-donor bootstrap. Genuine stops keep their own
    // direct cancel() calls (_disconnectMode case 0, the
    // chip switch, the shortcut handlers).
    _bootstrap.cancelFromCascade(cascadeFrom);
    // Build 2097 (post-2096 audit C-L2): an in-flight setOn
    // counts too — the stop used to no-op during the
    // toggle's own await (phase not yet starting), and the
    // toggle then completed behind the stopper's back. The
    // setOn below supersedes it via the core's generation
    // guard, so the in-flight call bails at its next poll.
    // Build 2205 (scan 9): waiting/error phases stop too,
    // and only Phase.off counts as off. 2205r2 (9/N17):
    // judge on a FRESH status, never the poll cache — a
    // stale phase burned 30 s or skipped the stop, and a
    // null status with the native side on stopped nothing.
    // 2205r3 (R2-4): refreshFresh is fail-closed — its
    // bool was discarded and a stale cached "off" judged
    // over a live Mozilla. A failed fresh read (or a
    // null phase) consults the native on-state, and an
    // unknown native state stops anyway (setOn(false)
    // is idempotent) instead of returning true.
    final fresh = await core.refreshFresh();
    var phase = fresh ? core.status?.state.phase : null;
    final nativeState = phase == null
        ? await AndroidCore.mozillaOnState()
        : null;
    final nativeOn = phase == null && nativeState != false;
    if (phase == Phase.running ||
        phase == Phase.starting ||
        phase == Phase.waiting ||
        phase == Phase.error ||
        phase == Phase.unknown ||
        core.switchingProxy ||
        nativeOn) {
      await core.setOn(false);
      var confirmedOff = false;
      for (var i = 0; i < 150; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        if (i % 5 == 4 || core.status?.state.phase == Phase.off) {
          // Only a FRESH read confirms off (R2-4).
          if (await core.refreshFresh() &&
              core.status?.state.phase == Phase.off) {
            confirmedOff = true;
            break;
          }
        }
      }
      if (!confirmedOff &&
          await core.refreshFresh() &&
          core.status?.state.phase == Phase.off) {
        confirmedOff = true;
      }
      phase = core.status?.state.phase;
      if (!confirmedOff) {
        _xray.diagnostics.add(
          'connect',
          'Mozilla did not turn off (phase: ${phase?.name}).',
          ok: false,
        );
        return false;
      }
    }
    return true;
  }

  /// The Psiphon engine goes off (the other engines' hooks pass
  /// through here).
  Future<bool> _stopPsiphon() async {
    // Build 2095: the connecting window counts too — a chip
    // switch mid-connect must stop the attempt, and the
    // controller's disconnect is the same call the power
    // capsule already makes in that window.
    if (_psiphon.state.running || _psiphon.connecting) {
      return _psiphon.disconnect();
    }
    return true;
  }

  /// The Lantern engine goes off (the other engines' hooks pass
  /// through here).
  Future<bool> _stopLantern() async {
    // Build 2096 (post-2095 audit H6): the connecting
    // window counts too, as it already did for Psiphon
    // and Aether — an engine mid-connect when another
    // engine starts must be stopped, or its connect
    // completes alongside the new one. (Every Xray hook
    // above gained the same `|| _xray.connecting`.)
    if (_lantern.state.running ||
        _lantern.state.coreRunning ||
        _lantern.connecting) {
      return _lantern.disconnect();
    }
    return true;
  }

  /// The OpenVPN engine goes off (the other engines' hooks
  /// pass through here).
  Future<bool> _stopOpenVpn() async {
    // Build 2096 (audit H6): connecting counts too.
    if (_openvpn.state.running || _openvpn.connecting) {
      return _openvpn.disconnect();
    }
    return true;
  }

  /// Both Aether slots go off (the other engines' hooks pass
  /// through here; each slot's own hook spares itself).
  Future<bool> _stopAether() async {
    // Build 2254: an SS-in-WARP session stops through
    // Xray first (its disconnect stops the Aether entry
    // after the TUN is confirmed down) — stopping Aether
    // directly would drop the shared TUN under a live
    // Xray core.
    if ((_xray.ssInWarpSession || _xray.sessionAetherWarp) &&
        !_xray.ssInWarpConnecting) {
      return _xray.disconnect();
    }
    // Build 2256 (owner 2255 verdict, root cause): while a
    // NEW SS-in-WARP connect is in flight, stopOtherEngine
    // must NOT disconnect Xray here — disconnect() bumps
    // _tunnelGen after _connectSelected captured it, so the
    // attempt cancelled itself silently, connect() returned
    // success with nothing running, and the proof gate
    // reported 'did not land over the WARP underlay'. The
    // connect's own sessionUp stop (_stopTunnel, no gen
    // bump) ends the previous chain session and both legs;
    // a stale sessionAetherWarp flag with nothing running
    // is overwritten at adoption. MASQUE still stops below.
    // Scan A (M1): a chain connect in flight converts a
    // proven plain-WARP session into the SS entry
    // (startChainProxyOnly drops only its TUN). Killing
    // cfwarp here first — stopOtherEngine runs before the
    // conversion — threw the proven entry away and forced
    // a full re-scan. Exempt cfwarp while the SS chain is
    // connecting/armed-and-connecting; MASQUE still stops.
    final chainConverting =
        _xray.ssInWarpConnecting || (_xray.ssInWarpArmed && _xray.connecting);
    // Build 2095: connecting counts too (see _stopPsiphon).
    var ok = true;
    if (!chainConverting &&
        (_warp.state.running || _warp.tunRunning || _warp.connecting)) {
      ok = await _warp.disconnect() && ok;
    }
    if (_masque.state.running || _masque.tunRunning || _masque.connecting) {
      ok = await _masque.disconnect() && ok;
    }
    return ok;
  }

  /// The URnetwork engine goes off (the other engines'
  /// hooks pass through here).
  Future<bool> _stopUr() async {
    // The connecting window counts too (build 2096, H6).
    if (_ur.state.running || _ur.connecting) {
      return _ur.disconnect();
    }
    return true;
  }

  /// The Qeli engine goes off (build 2209; the other
  /// engines' hooks pass through here). A kill-switch hold
  /// counts as running — the held TUN must be released
  /// before another engine claims the slot.
  Future<bool> _stopQeli() async {
    // M-2209-2: heldOrRunning — the hold the comment
    // above always named is now actually read.
    if (_qeli.state.heldOrRunning || _qeli.connecting) {
      return _qeli.disconnect();
    }
    return true;
  }

  /// The Zurvan engine goes off (build 2228; the other
  /// engines' hooks pass through here). A kill-switch hold
  /// counts as running, like Qeli's.
  Future<bool> _stopZurvan() async {
    if (_zurvan.state.heldOrRunning || _zurvan.connecting) {
      return _zurvan.disconnect();
    }
    return true;
  }

  /// The Mozilla engine's matching hook, used by the home page:
  /// all other engines go off before Mozilla starts.
  Future<bool> stopXray() async {
    // Build 2190 (LC-1/LC-4): stopping the Xray engine to
    // start another (or by hand) during a Lab run cancels
    // the run first — even when no Xray session is up for
    // disconnect() to cancel through — and waits out the
    // Lab's restore dial so it cannot stop the session
    // started after it.
    await _xray.cancelDpiLabRunForUserAction();
    var ok = true;
    if (_xraySessionLive) {
      // 2206 A1: adopted Bridge included.
      ok = await _xray.disconnect() && ok;
    }
    ok = await _stopPsiphon() && ok;
    ok = await _stopLantern() && ok;
    ok = await _stopOpenVpn() && ok;
    ok = await _stopAether() && ok;
    ok = await _stopUr() && ok;
    ok = await _stopQeli() && ok;
    ok = await _stopZurvan() && ok;
    return ok;
  }

  // ------------------------------------------------------------ toggles
  // The bottom bar's power capsule drives the current engine.
  // These are the home pages' old toggles, moved here unchanged
  // in behavior (same arbitration, same error faces).

  /// Build 2095 (whole-app journey audit #25): shows the
  /// VPN-permission sentence when [e] is a denial — the
  /// Mozilla path throws [VpnNotAllowed], every other
  /// engine's channel answers with the `vpn_denied` error
  /// code — and returns true when it did, so the toggle
  /// skips its generic start-failed line. The user is told
  /// they denied the permission, which is the one start
  /// failure they can fix with a tap.
  bool _showVpnDenied(BuildContext context, Object e) {
    final denied =
        e is VpnNotAllowed ||
        (e is PlatformException && e.code == 'vpn_denied');
    if (!denied || !context.mounted) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).vpnNotAllowed)),
    );
    return true;
  }

  Future<void> _toggleMozilla(BuildContext context) async {
    final l = AppLocalizations.of(context); // build 2216, Low B4
    final on = core.status?.state.phase == Phase.running;
    setState(() => _mozBusy = true);
    try {
      if (!on) {
        // Build 2034: the bootstrap handoff runs BEFORE Mozilla
        // takes over — the donor engine connects, the core
        // fetches and stores a Guardian pass through it, the
        // donor stops, and only then does Mozilla connect,
        // directly, on the stored pass.
        // Build 2152 (DART-2): snapshot the gate BEFORE the
        // call — donor chosen AND the stored pass below the
        // freshness floor is exactly prepareIfNeeded's own
        // early-return condition (the same shared predicate,
        // passReady), so a proceed verdict after this
        // snapshot can only mean a handoff actually ran.
        // That is how the shell, which owns the journal
        // wiring, learns a floor-triggered refresh happened
        // without giving MozillaBootstrap journal access.
        final floorRefresh = _bootstrap.donor != 'off' && !_bootstrap.passReady;
        final verdict = await _bootstrap.prepareIfNeeded(
          l: AppLocalizations.of(context),
        );
        if (verdict.cancelled) return;
        // Build 2190 (LC2-1): a run that started during
        // the bootstrap donor handoff — stand down before
        // Mozilla lands in it (the donor is already
        // stopped by prepareIfNeeded's own cleanup).
        if (_labRunStartedAfterAction) {
          _xray.diagnostics.add(
            'dpilab',
            'Mozilla connect stood down: a DPI Lab run '
                'started while it was preparing.',
          );
          return;
        }
        if (!verdict.proceed) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  localizeEngineMessage(
                    AppLocalizations.of(context),
                    (verdict.message ??
                        AppLocalizations.of(context).emberShellBootstrapFailed),
                  ),
                ),
              ),
            );
          }
          return;
        }
        if (floorRefresh) {
          // Through the same producer the pass-boundary
          // lines use: core.journalLine, wired above to the
          // diagnostics journal as source 'mozilla'.
          core.journalLine?.call(l.emberShellMozillaPassRefreshedBefore);
        }
        if (!await stopXray()) {
          // 2205r2 (N2): never land Mozilla over an
          // unconfirmed previous session.
          _xray.diagnostics.add(
            'connect',
            'Mozilla not started: the previous engine did '
                'not confirm its stop.',
            ok: false,
          );
          return;
        }
        // Build 2190 (LC3-1): landing re-check after the
        // stopXray await — a run that started while the
        // previous session was stopping (stopXray's cancel
        // hook ran before it existed) must not get Mozilla
        // landed in it uncancelled. _mozBusy now also
        // refuses that run start; this is the backstop.
        if (_labRunStartedAfterAction) {
          _xray.diagnostics.add(
            'dpilab',
            'Mozilla connect stood down: a DPI Lab run '
                'started while the previous session was '
                'stopping.',
          );
          return;
        }
        // Build 2181 (F2): with the WARP-backup gate on, the
        // connect goes through the backup path — Mozilla gets
        // its full 45 s budget first, and only a failure after
        // that falls back to WARP by itself. Gate off (the
        // default) keeps today's behaviour byte-identical.
        // Build 2181 FIX (review L3): the gate is skipped
        // while the chain runs — that is covered, not a hole:
        // the chain owns the fallback order
        // ([_connectWithChain] tries each engine in the
        // owner's chain, WARP included when it is in the
        // chain, each with its own budget), so the standalone
        // backup path must not ALSO fire and double-connect.
        if (widget.settings.mozillaWarpBackupEnabled &&
            !_chainRunning &&
            context.mounted) {
          await _toggleMozillaWithWarpBackup(context);
        } else {
          await core.setOn(true);
          // Build 2190 (LC3-1): landing re-check after
          // setOn — a run that started during the connect
          // (the busy-flag refusal is the first line, this
          // is the backstop) is cancelled honestly, as a
          // user connect starting now would cancel it; the
          // session the user asked for stays up.
          if (_labRunStartedAfterAction) {
            await _xray.cancelDpiLabRunForUserAction();
          }
        }
      } else {
        await core.setOn(false);
      }
    } catch (e) {
      if (context.mounted && _showVpnDenied(context, e)) return;
      // Build 2070 (review §3.4): a plain line, not the raw
      // exception — the technical detail lives in the core's
      // own log and, for native failures, in crash.log.
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).startFailed)),
        );
        _offerAlternative(context, 0, '$e');
      }
    } finally {
      if (mounted) setState(() => _mozBusy = false);
    }
  }

  /// Build 2181 (F2): Mozilla connect with the WARP backup.
  /// Mozilla gets the same 45 s budget the chain gives it
  /// ([_tryConnectMode] case 0) plus the 10 s running poll, so
  /// the core's own retry loop is never pre-empted — only a
  /// failure after that budget triggers the backup. The backup
  /// is a WARP connection by itself (the Aether engine, the
  /// same 60 s budget as the chain's case 6); on success the
  /// mode becomes 6, so the UI honestly shows WARP carrying
  /// the session, and on failure the real WARP error is shown
  /// (plus today's alternative-engine offer for mode 6).
  Future<void> _toggleMozillaWithWarpBackup(BuildContext context) async {
    final mozillaUp = await _connectWithBudget(
      0,
      core.setOn(true),
      const Duration(seconds: 45),
    );
    var running = mozillaUp;
    if (mozillaUp) {
      running = false;
      for (var i = 0; i < 20; i++) {
        if (core.status?.state.phase == Phase.running) {
          running = true;
          break;
        }
        if (core.status?.state.phase == Phase.off) break;
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      running = running || core.status?.state.phase == Phase.running;
    }
    if (running) {
      // Build 2190 (LC3-1): Mozilla landed during a run
      // that started after this toggle began — cancel the
      // run honestly (user connect), session stays up.
      if (_labRunStartedAfterAction) {
        await _xray.cancelDpiLabRunForUserAction();
      }
      return;
    }
    // Build 2190 (LC2-1): re-gate after the 45 s Mozilla
    // budget — a run that started during it must not get
    // the warp-backup fallback landed in it.
    if (_labRunStartedAfterAction) {
      _xray.diagnostics.add(
        'dpilab',
        'WARP backup stood down: a DPI Lab run started '
            'while Mozilla was connecting.',
      );
      return;
    }
    if (!MozillaWarpBackup.shouldAttempt(
      gateOn: widget.settings.mozillaWarpBackupEnabled,
      mozillaFailed: true,
      chainRunning: _chainRunning,
    )) {
      return;
    }
    // Mozilla failed: stop it, then try WARP by itself.
    await _disconnectMode(0, automatic: true);
    // Build 2190 (LC3-1): re-gate after the disconnect
    // await too — the re-gate above ran before it, and a
    // run starting in that window must not get the WARP
    // fallback landed in it (its landing stop would come
    // only after the connect churn was measured).
    if (_labRunStartedAfterAction) {
      _xray.diagnostics.add(
        'dpilab',
        'WARP backup stood down: a DPI Lab run started '
            'while Mozilla was stopping.',
      );
      return;
    }
    var warpConnected = false;
    String? warpError;
    try {
      final warpUp = await _connectWithBudget(
        6,
        _warp.connect(),
        const Duration(seconds: 60),
      );
      warpConnected = warpUp && _warp.connected;
      if (!warpConnected) warpError = _warp.lastError;
    } catch (e) {
      warpError = '$e';
    }
    if (!mounted) return;
    // Build 2190 (LC2-1): warp landed during a run that
    // started after the backup began — stop it as an
    // automatic cleanup, without cancelling the run.
    if (warpConnected && _labRunStartedAfterAction) {
      await _disconnectMode(6, automatic: true);
      return;
    }
    if (warpConnected) {
      // Build 2217 (Low B1): the disconnect await above
      // can outlive the shell.
      if (!mounted) return;
      setState(() => mode = 6);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).emberMozillaBootstrapWarpBackupOn,
            ),
          ),
        );
      }
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).emberMozillaBootstrapWarpBackupFailed,
          ),
        ),
      );
      _offerAlternative(context, 6, warpError ?? '');
    }
  }

  /// Build 2159 (B13): the conflict warnings for one connect
  /// attempt — shown ONCE, non-blocking (the connect proceeds
  /// regardless), with the detector's texts verbatim. Off
  /// unless XraySettings.conflictWarningsEnabled is on.
  Future<void> _maybeShowConflictWarnings(BuildContext context) async {
    if (!_xray.settings.conflictWarningsEnabled) return;
    final warnings = await gatherConflictWarnings();
    if (warnings.isEmpty || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          AppLocalizations.of(context).emberShellPossibleInterference,
        ),
        content: Text(
          localizeEngineMessage(
            AppLocalizations.of(context),
            (warnings.map((w) => w.text).join('\n\n')),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(AppLocalizations.of(context).emberShellOk),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleXray(BuildContext context) async {
    final l = AppLocalizations.of(context);
    try {
      // 2206 A1: an adopted Bridge session (running
      // false) disconnects here instead of a fresh
      // connect landing over its TUN.
      if (_xray.state.running || _xray.bridgeSessionActive) {
        await _xray.disconnect();
      } else {
        // Build 2159 (B13): warn once per connect attempt —
        // fired WITHOUT awaiting (adversarial review M-1):
        // the dialog must never sit between the tap and the
        // tunnel; the connect proceeds immediately and the
        // warning surfaces alongside it.
        unawaited(_maybeShowConflictWarnings(context));
        await _xray.connect();
        // Build 2065 (item 4): a connect that stays up and
        // carries traffic becomes this network's winner.
        unawaited(_recordXrayWinnerDelayed());
      }
    } on StateError catch (e) {
      if (!context.mounted) return;
      final message = switch (e.message) {
        'no-profile' => l.noProfileSelected,
        'unsupported' => l.unsupportedProtocol,
        // Build 2127 (H2): the Sudoku engine switch is
        // off — say so plainly (Map Control copy is
        // literal English, the l10n precedent for the
        // engine-specific refusals).
        'quarantined' => AppLocalizations.of(
          context,
        ).emberShellThisConfigIsQuarantined,
        'sudoku-off' => AppLocalizations.of(
          context,
        ).emberShellSudokuIsOffEnable,
        // Build 2147 (feature #6): the SSH engine switch is
        // off — the same plain-words refusal.
        'ssh-off' => AppLocalizations.of(context).emberShellSshIsOffEnable,
        // TrustTunnel (2026-12-13): the engine switch is
        // off — plain words (localized build 2208 LC-4,
        // like the other engine-specific refusals).
        'trusttunnel-off' => l.shellTrustTunnelOff,
        // Build 2162 (item 8): a gateway-mode SOCKS profile
        // on a network that reports no default gateway.
        'gateway-unavailable' => AppLocalizations.of(
          context,
        ).emberShellThisConfigUsesThe,
        // Build 2127 (H1): the session dials through the
        // Zapret desync proxy (a DPI Lab win) and the proxy
        // would not start — the connect failed loudly
        // rather than blackholing through a dead port.
        'zapret-start' => AppLocalizations.of(
          context,
        ).emberShellTheZapretDesyncProxy,
        _ => l.startFailed,
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizeEngineMessage(AppLocalizations.of(context), (message)),
          ),
        ),
      );
      _offerAlternative(context, 1, e.message);
    } catch (e) {
      if (context.mounted && _showVpnDenied(context, e)) return;
      // Build 2070 (review §3.4): the technical detail is
      // journaled — it lands in diagnostics.log, the log
      // viewer's first section — and the snackbar shows the
      // plain line instead of the raw exception.
      _xray.diagnostics.add('start', '$e', ok: false);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.startFailed)));
        _offerAlternative(context, 1, '$e');
      }
    }
  }

  Future<void> _toggleLantern(BuildContext context) async {
    try {
      if (_lantern.state.running) {
        await _lantern.disconnect();
      } else {
        await _lantern.connect();
      }
    } on StateError catch (e) {
      if (!context.mounted) return;
      // Loud failure, by design: the platform's own words (the
      // core's error or the service's) reach the user, not a
      // generic line — the log tail is on the Lantern page.
      final message = _lantern.lastError ?? e.message;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizeEngineMessageTruncated(
              AppLocalizations.of(context),
              message,
              160,
            ),
          ),
        ),
      );
      _offerAlternative(context, 3, message);
    } catch (e) {
      if (context.mounted && _showVpnDenied(context, e)) return;
      // Build 2070 (review §3.4): a plain line, not the raw
      // exception — the detail stays in the controller's
      // lastError and the engine's log page.
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).startFailed)),
        );
        // Build 2096 (post-2095 audit L8): the smart
        // alternative is offered from the generic catch
        // too, not only the StateError branch.
        _offerAlternative(context, 3, '$e');
      }
    }
  }

  /// The URnetwork engine's toggle (build 2156): the
  /// Lantern shape — loud failure with the platform's own
  /// words, the log tail on the engine's page.
  Future<void> _toggleUr(BuildContext context) async {
    try {
      if (_ur.state.running) {
        await _ur.disconnect();
      } else {
        await _ur.connect();
      }
    } on StateError catch (e) {
      if (!context.mounted) return;
      final message = _ur.lastError ?? e.message;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizeEngineMessageTruncated(
              AppLocalizations.of(context),
              message,
              160,
            ),
          ),
        ),
      );
      _offerAlternative(context, 8, message);
    } catch (e) {
      if (context.mounted && _showVpnDenied(context, e)) return;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).startFailed)),
        );
        _offerAlternative(context, 8, '$e');
      }
    }
  }

  /// The Qeli engine's toggle (build 2209): the URnetwork
  /// shape — loud failure with the platform's own words.
  Future<void> _toggleQeli(BuildContext context) async {
    try {
      // M-2209-2: while the kill switch holds, the
      // toggle releases the TUN — it must not reconnect.
      if (_qeli.state.heldOrRunning) {
        await _qeli.disconnect();
      } else {
        await _qeli.connect();
      }
    } on StateError catch (e) {
      if (!context.mounted) return;
      final message = _qeli.lastError ?? e.message;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizeEngineMessageTruncated(
              AppLocalizations.of(context),
              message,
              160,
            ),
          ),
        ),
      );
      _offerAlternative(context, 9, message);
    } catch (e) {
      if (context.mounted && _showVpnDenied(context, e)) return;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).startFailed)),
        );
        _offerAlternative(context, 9, '$e');
      }
    }
  }

  Future<void> _toggleOpenVpn(BuildContext context) async {
    try {
      if (_openvpn.state.running) {
        await _openvpn.disconnect();
      } else {
        await connectOpenVpnWithPrompt(context, _openvpn);
      }
    } on StateError catch (e) {
      if (!context.mounted) return;
      // Loud failure, like Lantern's: the platform's own words
      // reach the user; the log tail is on the OpenVPN page.
      final message = _openvpn.lastError ?? e.message;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizeEngineMessageTruncated(
              AppLocalizations.of(context),
              message,
              160,
            ),
          ),
        ),
      );
      _offerAlternative(context, 4, message);
    } catch (e) {
      if (context.mounted && _showVpnDenied(context, e)) return;
      // Build 2070 (review §3.4): a plain line, not the raw
      // exception — the detail stays in the controller's
      // lastError and the engine's log page.
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).startFailed)),
        );
        // Build 2096 (post-2095 audit L8): the smart
        // alternative is offered from the generic catch
        // too, not only the StateError branch.
        _offerAlternative(context, 4, '$e');
      }
    }
  }

  /// The WireGuard section's toggle: the Xray engine's, except
  /// a WireGuard selection connects with peer fallback.
  Future<void> _toggleWireGuard(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final selected = _xray.selected;
    try {
      if (_xray.state.running || _xray.bridgeSessionActive) {
        // 2206 A1: adopted Bridge disconnects.
        await _xray.disconnect();
      } else if (selected != null && selected.protocol == Protocol.wireguard) {
        await _xray.connectWireGuardWithFallback(selected);
      } else {
        // Build 2095 (whole-app journey audit #2): no fall-
        // through to _toggleXray — the WireGuard screen's
        // power button must never connect a V2Ray profile
        // and light the V2Ray section from here.
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context).emberShellSelectAWireguardConfig,
              ),
            ),
          );
        }
      }
    } on StateError catch (e) {
      if (context.mounted) {
        // Build 2074 (audit item 6): the plain-sentence pattern
        // like the sibling toggles — the raw StateError message
        // (unbounded, possibly platform-localised) no longer
        // reaches the SnackBar; only the one known code keeps
        // its own plain sentence, everything else is the
        // shared start-failed line.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              localizeEngineMessage(
                AppLocalizations.of(context),
                (e.message == 'wg-all-peers-failed'
                    ? AppLocalizations.of(context).emberShellNoPeerOfThis
                    : l.startFailed),
              ),
            ),
          ),
        );
        _offerAlternative(context, 5, e.message);
      }
    } catch (e) {
      if (context.mounted && _showVpnDenied(context, e)) return;
      // Build 2070 (review §3.4): a plain line, not the raw
      // exception — the detail stays in the controller's
      // lastError and the engine's log page.
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).startFailed)),
        );
        // Build 2096 (post-2095 audit L8): the smart
        // alternative is offered from the generic catch
        // too, not only the StateError branch.
        _offerAlternative(context, 5, '$e');
      }
    }
  }

  /// Build 2175 fix C (H3): a failed Aether connect demotes the
  /// country peer that was in force (donor reportOutcome /
  /// `fail_<key>`). The controller calls this with the attempted
  /// peer; the gate lives here — only a stored non-Auto selection
  /// counts as "a country peer in force" (see
  /// [warpConnectFailureEndpoint]). Best-effort throughout: the
  /// plugin no-ops for an endpoint that belongs to no gateway,
  /// and a missing plugin is not an error.
  Future<void> _demoteWarpCountryPeer(String peer) async {
    try {
      final client = WarpCountryClient();
      final selection = await client.getSelection();
      final endpoint = warpConnectFailureEndpoint(
        peer: peer,
        selection: selection,
      );
      if (endpoint == null) return;
      await recordWarpConnectFailure(client: client, endpoint: endpoint);
    } catch (_) {}
  }

  Future<void> _toggleAether(
    BuildContext context,
    AetherController controller,
  ) async {
    try {
      if (controller == _warp &&
          (_xray.ssInWarpSession || _xray.ssInWarpConnecting)) {
        // Build 2254: the chain lives on the WARP page —
        // power stops both legs (Xray + Aether entry),
        // user stays in WARP mode.
        await _xray.disconnect();
      } else if (controller.tunRunning || controller.state.running) {
        await controller.disconnect();
      } else if (controller == _warp && _xray.ssInWarpArmed) {
        // Build 2252 (owner verdict: NL SS, DE exit):
        // SS-in-WARP armed + the plain WARP power tap used
        // to start a WARP-only Aether session exiting in
        // Germany. The tap now runs the proof-gated chain
        // connect; the session is Xray's, so the mode
        // follows it honestly.
        // Build 2254: entry is this Aether WARP itself,
        // so the user STAYS on WARP — no mode switch to
        // V2Ray (the old setState mode=1 is gone).
        await _xray.connectSsInWarp();
        if (mounted) setState(() {});
      } else {
        await controller.connect();
      }
    } on StateError catch (e) {
      if (!context.mounted) return;
      // Build 2254: a chain failure's own words win over
      // a stale Aether lastError.
      final message = _xray.ssInWarpArmed && controller == _warp
          ? e.message
          : controller.lastError ?? e.message;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizeEngineMessageTruncated(
              AppLocalizations.of(context),
              message,
              160,
            ),
          ),
        ),
      );
      _offerAlternative(context, controller == _warp ? 6 : 7, message);
    } catch (e) {
      if (context.mounted && _showVpnDenied(context, e)) return;
      // Build 2070 (review §3.4): a plain line, not the raw
      // exception — the detail stays in the controller's
      // lastError and the engine's log page.
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).startFailed)),
        );
        // Build 2096 (post-2095 audit L8): the smart
        // alternative is offered from the generic catch
        // too, not only the StateError branch.
        _offerAlternative(context, controller == _warp ? 6 : 7, '$e');
      }
    }
  }

  Future<void> _togglePsiphon(BuildContext context) async {
    final l = AppLocalizations.of(context);
    try {
      if (_psiphon.state.running) {
        await _psiphon.disconnect();
      } else {
        await _psiphon.connect();
      }
    } on StateError catch (e) {
      if (context.mounted) {
        // Build 2095 (whole-app journey audit #26): the
        // controller's own plain-language reason reaches the
        // user (truncated like the sibling toggles), not only
        // the generic start-failed line — Lantern/OpenVPN/
        // Aether already did this; Psiphon swallowed it.
        final message = _psiphon.lastError ?? e.message;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              localizeEngineMessageTruncated(
                AppLocalizations.of(context),
                message,
                160,
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted && _showVpnDenied(context, e)) return;
      // Build 2070 (review §3.4): a plain line, not the raw
      // exception — the detail stays in the controller's
      // lastError and the engine's log page.
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.startFailed)));
      }
    }
  }

  // -------------------------------------------------------------- state

  /// Build 2083: the Xray session's section, by the session
  /// profile's protocol — see [xraySectionActive].
  /// 2207 (N1): an adopted Bridge session's section is
  /// its kind's (the session profile may be unknown
  /// until adoption restores its identity).
  bool get _xraySessionIsWireGuard => _xray.adoptedBridgeSession
      ? _xray.bridgeSessionIsWireGuard
      : _xray.sessionProfile?.protocol == Protocol.wireguard;

  bool _engineActive(int m) {
    // Build 2092 (UI audit 2026-11-16 items 5, 35): ACTIVE
    // means connected — nothing else. Connecting has its own
    // half state (_engineConnecting, the chip's dimmed-ember
    // treatment); the chips used to light ACTIVE for the
    // whole connecting window while the bar said
    // "Connecting…". A standalone EmberWarp session
    // (warpSession) lights NEITHER Xray section: the underlay
    // is WARP's session, and sessionProfile is null for it.
    switch (m) {
      case 0:
        return core.status?.state.phase == Phase.running;
      case 1:
        return xraySectionActive(
          // 2207 (N1): sessionUp — adopted Bridge lights
          // its section like a running session.
          running:
              _xray.sessionUp && !_xray.warpSession && !_xray.ssInWarpSession,
          connecting: false,
          sessionIsWireGuard: _xraySessionIsWireGuard,
          wireGuardSection: false,
        );
      case 2:
        return _psiphon.state.connected;
      case 3:
        return _lantern.state.connected;
      case 4:
        return _openvpn.state.connected;
      case 5:
        return xraySectionActive(
          running: _xray.sessionUp && !_xray.warpSession,
          connecting: false,
          sessionIsWireGuard: _xraySessionIsWireGuard,
          wireGuardSection: true,
        );
      case 6:
        // Build 2254: SS-in-WARP connected shows on WARP.
        return _warp.connected || _xray.ssInWarpSession;
      case 7:
        return _masque.connected;
      case 8:
        return _ur.state.connected;
      case 9:
        // Build 2209: connected is proven-only in the
        // Qeli state itself.
        return _qeli.state.connected;
    }
    return false;
  }

  /// Build 2092 (item 35): the connecting half state, per
  /// engine — the window the bottom bar calls "Connecting…".
  bool _engineConnecting(int m) {
    switch (m) {
      case 0:
        // Build 2097 (post-2096 audit C-L2): a setOn in
        // flight counts too — the phase only flips to
        // starting once the core picks the request up, and
        // the toggle's own await used to be invisible here,
        // so cross-engine arbitration could start a second
        // engine over a Mozilla that was mid-toggle.
        // Build 2098 (post-2097 audit M17): the bootstrap
        // preparation window counts too — it can run for up
        // to ~150 s before any setOn exists, and arbitration
        // used to see Mozilla as fully idle throughout it.
        // Build 2190 (LC3-1): the toggle's own busy flag
        // counts too — with the donor off / pass fresh,
        // prepareIfNeeded returns at once and _bootstrap.busy
        // never sets, so the stopXray() await before setOn
        // read as fully idle and a DPI Lab run could start
        // into the landing (the run-start refusal reads this
        // through labExternalConnectInFlight).
        return _mozBusy ||
            core.switchingProxy ||
            core.status?.state.phase == Phase.starting ||
            _bootstrap.busy;
      case 1:
        return xraySectionActive(
          running: false,
          connecting: _xray.connecting,
          sessionIsWireGuard: _xraySessionIsWireGuard,
          wireGuardSection: false,
        );
      case 2:
        return _psiphon.connecting ||
            (_psiphon.state.running && !_psiphon.state.connected);
      case 3:
        return _lantern.connecting ||
            ((_lantern.state.running || _lantern.state.coreRunning) &&
                !_lantern.state.connected);
      case 4:
        // Build 2096 (audit H6): the controller's busy
        // window (credential prompt, validation, start)
        // is a connecting window too — chip-tap
        // arbitration could not see it before.
        return _openvpn.connecting ||
            (_openvpn.state.running && !_openvpn.state.connected);
      case 5:
        return xraySectionActive(
          running: false,
          connecting: _xray.connecting,
          sessionIsWireGuard: _xraySessionIsWireGuard,
          wireGuardSection: true,
        );
      case 6:
        return _warp.connecting ||
            _xray.ssInWarpConnecting ||
            (_warp.state.running && !_warp.connected);
      case 7:
        return _masque.connecting ||
            (_masque.state.running && !_masque.connected);
      case 8:
        return _ur.connecting || (_ur.state.running && !_ur.state.connected);
      case 9:
        // M-2209-2: a kill-switch hold counts here, so
        // _runningMode/_anyEngineConnecting/chip-switch
        // arbitration all see the held TUN as Qeli's.
        return _qeli.connecting ||
            (_qeli.state.heldOrRunning && !_qeli.state.connected);
    }
    return false;
  }

  void _chipTap(int m) {
    // Switching to a different engine abandons a pending
    // pause-resume (build 2033): the timer must never connect
    // an engine the user has navigated away from.
    if (_pausedMode != null && m != _pausedMode) _cancelPause();
    // Same rule for a Mozilla bootstrap handoff (build 2034):
    // navigating away cancels it, and its cleanup stops the
    // donor it started.
    if (m != 0) _bootstrap.cancel();
    // Build 2095 (whole-app journey audit #1): switching to a
    // DIFFERENT engine stops the one that is running. The tap
    // used to navigate only — the old tunnel kept carrying
    // the device's traffic while the new screen's bar read
    // "Not connected" and its power button connected a second
    // engine over the live one. Moving between the V2Ray and
    // WireGuard sections (one engine) stops nothing.
    final running = _runningMode;
    if (running != null && running != m && !_sameXraySection(running, m)) {
      // Build 2181 (F10): a cross-engine switch is a FULL
      // restart, not an in-place switch — the tunnel drops
      // and the new engine connects from scratch. Labelled
      // here (and journaled) so it is never mistaken for a
      // seamless switch: there is no unifying connection
      // object across engines, each owns its lifecycle.
      _xray.diagnostics.add(
        'engine',
        'Switching engines is a full restart — the current '
            'tunnel stops and the new engine connects from '
            'scratch.',
        ok: false,
      );
      // Build 2181 FIX (review M4): the label is the
      // home-row switch line now, not a SnackBar. The old
      // full-width SnackBar overlaid the bottom bar for ~4 s,
      // so every bottom-bar tap after a switch did nothing
      // until it dismissed — and a floating one does not fix
      // it here: the bar is the shell's own composition in a
      // Stack, not a Scaffold bottomNavigationBar, so a
      // floating SnackBar still lays out over it (proven by
      // the header23 test's hit test). The line is set AFTER
      // the stop lands: the stop's own clearing
      // (XrayController.disconnect clears switchNotice)
      // would wipe a line set before it. It persists like
      // the other switch lines until the next switch or
      // disconnect, and the journal entry above keeps the
      // record even on pages without the row.
      // Build 2096 (post-2095 audit M24): the stop joins
      // the serialization queue — unqueued, it raced the
      // power tap that followed the chip tap, and the
      // toggle evaluated state before the stop landed
      // (the "tap power twice" swallow). The queued stop
      // below is the ONE stop (the notice chains off it).
      final notice = AppLocalizations.of(context)
          .emberShellEngineSwitchRestartsTunnel;
      unawaited(
        _serialized(() => _disconnectMode(running)).then((_) {
          if (!mounted) return;
          _xray.switchNotice = notice;
          setState(() {});
        }),
      );
    }
    setState(() {
      if (m == mode && _tab != 0) {
        _tab = 0;
      } else {
        mode = m;
        if (_tab == 3) _tab = 0;
      }
    });
    _applyCadence();
  }

  // ------------------------------------------------------ pause (2033)

  /// The current mode's own power toggle — the same matched
  /// connect/disconnect pair the bottom bar drives.
  /// Build 2095 (feature 7): session bytes (up + down) for
  /// the engine running in [mode]; null when that engine
  /// does not report session totals.
  int? _sessionUsedBytes(int mode) {
    switch (mode) {
      case 0:
        final t = core.status?.traffic;
        return t == null ? null : t.up + t.down;
      case 1:
      case 5:
        return _xray.state.upBytes + _xray.state.downBytes;
      case 2:
        return _psiphon.state.upBytes + _psiphon.state.downBytes;
      case 3:
        // Build 2096 (post-2095 audit M19): engines whose
        // state carries no counters report null (unknown),
        // not 0 — 0 made the verdict permanently "ok" and
        // the cap silently inert on those engines.
        return _lantern.state.countersReported
            ? _lantern.state.upBytes + _lantern.state.downBytes
            : null;
      case 4:
        return _openvpn.state.countersReported
            ? _openvpn.state.upBytes + _openvpn.state.downBytes
            : null;
      case 6:
        return _warp.upBytes + _warp.downBytes;
      case 7:
        return _masque.upBytes + _masque.downBytes;
      case 8:
        // Build 2156: the same M19 rule as Lantern — no
        // counters in the snapshot, no verdict.
        return _ur.state.countersReported
            ? _ur.state.upBytes + _ur.state.downBytes
            : null;
      case 9:
        // Build 2209: the same M19 rule.
        return _qeli.state.countersReported
            ? _qeli.state.upBytes + _qeli.state.downBytes
            : null;
      default:
        return null;
    }
  }

  /// Build 2105: the battery-report sampler. While the
  /// report is enabled, each tick notes the connected engine
  /// (if any) into the session tracker, which records the
  /// battery level at each session's edges (battery_report
  /// .dart). Disabled costs one field read; the log and the
  /// tracker are built lazily on the first enabled tick, and
  /// toggling off closes any open session.
  BatteryLog? _batteryLog;
  BatterySessionTracker? _batteryTracker;
  bool _batteryLogLoading = false;

  /// Build 2205 (scans 65/67): the sampler is event-driven
  /// now — engine controllers already notify on their
  /// polls, so a label CHANGE (checked cheaply, no channel
  /// read) triggers the edge tick, a power-connected
  /// broadcast ticks for the charging taint (scan 28),
  /// and a 1-minute timer checkpoints the open session
  /// to disk. The old 5 s timer woke 720x/hour to
  /// re-note the same engine.
  String? _batteryLastLabel;
  Timer? _batteryCheckpointTimer;

  /// Round-2 (scan 65): when a leftover checkpoint was
  /// first seen with no live label yet — controllers may
  /// not have polled their service state on the first
  /// tick, so recovery waits out a grace window instead
  /// of splitting a session that is about to report in.
  int _batteryPendingSinceMs = 0;
  Timer? _batteryPendingTimer;
  int _batteryLastCheckpointMs = 0;

  /// Round-3 (scan 65): a leftover checkpoint has been
  /// resolved while the report is OFF (see the OFF arm
  /// of _batteryTickInner). Reset whenever the report
  /// is enabled, so toggling off again re-resolves.
  bool _batteryOffResolved = false;

  /// Build 2208 (rescan E1): bounded backoff for a
  /// persistently failing BatteryLog.loadDefault(). The
  /// D1 tick-end re-sync re-fired the load immediately
  /// on failure — an unbounded spin, from startup, even
  /// with the report OFF. Now: consecutive failures wait
  /// batteryLogRetryDelay (30 s -> 5 min cap) behind a
  /// one-shot retry timer, the sync branches below do
  /// not fire a tick while a retry is pending, and the
  /// OFF arm gives up after batteryLogOffMaxAttempts
  /// (latching _batteryOffResolved) instead of waking
  /// forever for a feature that is off.
  int _batteryLogLoadFailures = 0;
  int _batteryLogRetryAfterMs = 0;
  Timer? _batteryLogRetryTimer;

  bool get _batteryLogLoadDue =>
      DateTime.now().millisecondsSinceEpoch >= _batteryLogRetryAfterMs;

  void _noteBatteryLogLoadSuccess() {
    _batteryLogLoadFailures = 0;
    _batteryLogRetryAfterMs = 0;
    _batteryLogRetryTimer?.cancel();
    _batteryLogRetryTimer = null;
  }

  /// Records one load failure and arms the one-shot
  /// retry when policy allows another attempt. Returns
  /// whether a retry was armed; false = the OFF arm has
  /// exhausted its bounded attempts and must latch.
  bool _noteBatteryLogLoadFailure({required bool reportEnabled}) {
    _batteryLogLoadFailures++;
    if (!batteryLogRetryAllowed(
      reportEnabled: reportEnabled,
      failures: _batteryLogLoadFailures,
    )) {
      // No retry pending: clear the gate so toggling the
      // report ON later attempts at once instead of
      // waiting out a delay nobody will re-fire.
      _batteryLogRetryAfterMs = 0;
      _batteryLogRetryTimer?.cancel();
      _batteryLogRetryTimer = null;
      return false;
    }
    final delay = batteryLogRetryDelay(_batteryLogLoadFailures);
    _batteryLogRetryAfterMs =
        DateTime.now().millisecondsSinceEpoch + delay.inMilliseconds;
    _batteryLogRetryTimer?.cancel();
    _batteryLogRetryTimer = Timer(delay, () {
      _batteryLogRetryTimer = null;
      if (mounted) unawaited(_batteryTick());
    });
    return true;
  }

  /// The battery label for the live Xray session: Concord
  /// and every sidecar get their OWN label (scan 27) —
  /// folding them into 'V2Ray' made Concord-vs-Xray drain
  /// comparison impossible, which is the report's point.
  String _xrayBatteryLabel(int m) {
    final p = _xray.sessionProfile;
    // Build 2206 (rescan A6): a Bridge session is its
    // own row, not plain V2Ray/WireGuard.
    if (_xray.bridgeSessionActive) return 'Bridge';
    // Build 2205 (scan 27): exact session sidecar kind,
    // not current-settings served checks. Build 2206
    // (C7): SSH names itself in the kind now, so no
    // current-settings fallback remains for it.
    var base = switch (_xray.sessionSidecarKind) {
      'concord' => 'Concord',
      'trusttunnelbox' => 'TrustTunnel',
      'sudokubox' => 'Sudoku',
      'mieru' => 'Mieru',
      'ssh' => 'V2Ray + SSH',
      'singbox' => 'V2Ray + sing-box',
      _ => null,
    };
    if (base == null &&
        p != null &&
        (_xray.shadowTlsServed(p) || p.servedBySidecar)) {
      base = 'V2Ray + sing-box';
    }
    base ??= _engineLabel(m);
    // Build 2206 (rescan A6): Zapret-desync and
    // WARP-overlay sessions get their own rows instead
    // of folding into plain V2Ray. Build 2207 (rescan
    // N3/D3): the chain underlay (over
    // Psiphon/WARP/DNSTT/OLCRTC), DNSCrypt and
    // WG-over-wstunnel legs name themselves too —
    // session markers only, never current settings,
    // and the markers persist so an adopted session
    // keeps its row.
    return xrayBatteryLabel(
      base: base,
      underlay: _xray.sessionUnderlay,
      zapret: _xray.sessionZapretActive,
      warpOverlay: _xray.sessionChainOverlay == 'warp',
      dnsCrypt: _xray.sessionDnsCryptActive,
      wgWstunnel: _xray.sessionWgWstunnelActive,
    );
  }

  String? _batteryLabel() {
    for (var m = 0; m <= 9; m++) {
      if (_engineActive(m)) {
        return (m == 1 || m == 5) ? _xrayBatteryLabel(m) : _engineLabel(m);
      }
    }
    // A standalone EmberWarp session lights neither Xray
    // section but is a running engine. Canonical label
    // (scan 94): never localized, so a language switch
    // cannot split its history into two rows.
    if (_xray.state.running && _xray.warpSession) return 'EmberWarp';
    // Build 2206 (A1/A6): an adopted Bridge session
    // lights neither Xray section (state.running is
    // false) but is a running engine with its own
    // battery row.
    if (_xray.bridgeSessionActive) return 'Bridge';
    // Build 2228: Zurvan is not a home mode, so no
    // _engineActive arm names it; its own row label is
    // registered here (battery_report.dart untouched).
    if (_zurvan.state.heldOrRunning) return 'Zurvan';
    return null;
  }

  void _onEngineNotifyBattery() {
    if (!mounted) return;
    // Build 2207 (rescan D1): session edges arm/disarm
    // the opt-in timers (budget needs a live session,
    // the battery checkpoint an open/live one) — the
    // timers no longer run session-less.
    _syncBudgetTimer();
    if (!widget.settings.batteryReportEnabled) return;
    if (_batteryTracker != null && _batteryLabel() == _batteryLastLabel) {
      return;
    }
    unawaited(_batteryTick());
  }

  List<Listenable> get _batteryListenables => [
    core,
    _xray,
    _psiphon,
    _lantern,
    _openvpn,
    _warp,
    _masque,
    _ur,
    _qeli,
    _zurvan,
  ];

  bool _batteryTickBusy = false;

  Future<void> _batteryTick() async {
    // One tick at a time: the ticks are unawaited on a 5 s
    // timer, and a battery read stalled past one interval
    // would otherwise let two ticks note() engines out of
    // order (a stale label closing the new engine's session).
    // A sampler skips a beat; it never queues them.
    if (_batteryTickBusy) return;
    _batteryTickBusy = true;
    try {
      await _batteryTickInner();
    } finally {
      _batteryTickBusy = false;
      // Build 2207 (rescan D1): a tick that closed the
      // last session / resolved the last checkpoint
      // disarms the checkpoint timer here instead of
      // leaving it waking session-less.
      if (mounted) _syncBudgetTimer();
    }
  }

  Future<void> _batteryTickInner() async {
    if (!widget.settings.batteryReportEnabled) {
      _batteryTracker?.closeOpen(DateTime.now().millisecondsSinceEpoch);
      _batteryTracker = null;
      _batteryLastLabel = null;
      // Round-3 (scan 65): resolve a leftover checkpoint
      // even while OFF. Before, an OFF restart never
      // loaded the log, so the checkpoint sat on disk
      // until the report was enabled again — then it
      // could be adopted arbitrarily stale, merging a
      // dead session into a live one. Cleanup of a
      // checkpoint written while ON is not new
      // recording: it recovers as incomplete (or drops
      // under the noise floor) and is cleared, once.
      if (!_batteryOffResolved) {
        // Build 2208 (E1): a pending backoff retry is
        // the only re-fire — never the tick-end re-sync.
        if (_batteryLog == null && !_batteryLogLoadDue) return;
        _batteryOffResolved = true;
        try {
          _batteryLog ??= await BatteryLog.loadDefault();
        } catch (_) {
          // Bounded retry (E1): backoff behind a one-shot
          // timer, and after batteryLogOffMaxAttempts the
          // OFF arm latches resolved — the age gate at
          // adoption is the backstop either way, and an
          // OFF feature must not wake the process forever.
          final retryArmed = _noteBatteryLogLoadFailure(reportEnabled: false);
          _batteryOffResolved = !retryArmed;
          return;
        }
        _noteBatteryLogLoadSuccess();
        final log = _batteryLog;
        if (log != null && log.openSession != null) {
          log.recoverOpenSession();
          unawaited(log.checkpointOpen(null));
        }
      }
      return;
    }
    _batteryOffResolved = false;
    if (_batteryTracker == null) {
      if (_batteryLogLoading) return;
      // Build 2208 (E1): while a backoff retry is
      // pending, ticks (event, checkpoint timer, tick-end
      // re-sync) must not re-attempt the load — the
      // one-shot retry timer is the re-fire.
      if (_batteryLog == null && !_batteryLogLoadDue) return;
      _batteryLogLoading = true;
      try {
        _batteryLog ??= await BatteryLog.loadDefault();
      } catch (_) {
        // The load is retried after a bounded backoff
        // (E1; BatteryLog does not cache the failure);
        // the flag must reset either way or no tick
        // would ever retry.
        _batteryLogLoading = false;
        _noteBatteryLogLoadFailure(reportEnabled: true);
        return;
      }
      _batteryLogLoading = false;
      _noteBatteryLogLoadSuccess();
      _batteryTracker = BatterySessionTracker(
        onSession: (record) {
          final log = _batteryLog;
          if (log != null) unawaited(log.add(record));
        },
      );
    }
    final label = _batteryLabel();
    // Round-3 (scan 65): an idle tick (no session open,
    // none running, no checkpoint to resolve) reads
    // nothing — the 30 s checkpoint timer costs a label
    // check, not a channel read + disk write.
    if (label == null &&
        !_batteryTracker!.hasOpenSession &&
        _batteryLog?.openSession == null) {
      _batteryLastLabel = null;
      return;
    }
    // The reading comes first now: adoption needs the
    // native power marker + watch window (scan 28).
    final reading = await readBatteryStatus();
    if (!mounted) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    // Round-2 (scan 65): resolve a checkpoint left by a
    // previous process exactly once. Same engine still
    // running -> adopt it as this session (no split);
    // a different engine running -> recover it as
    // incomplete. No label yet is ambiguous on the first
    // ticks (controllers have not polled their service
    // state), so recovery waits out a 15 s grace window
    // with re-ticks; the checkpoint is never cleared
    // while unresolved (see the checkpoint write below).
    // Round-3: adoption additionally requires a FRESH
    // checkpoint (batteryCheckpointAdoptable) — a stale
    // one is a dead session, however well the label
    // matches, and recovers as incomplete instead of
    // merging into the live run.
    final pendingOpen = _batteryLog?.openSession;
    var pendingUnresolved = false;
    if (pendingOpen != null && !_batteryTracker!.hasOpenSession) {
      if (batteryCheckpointAdoptable(pendingOpen, label: label, nowMs: nowMs)) {
        // Taint what the gap cannot prove clean: a
        // power marker inside the window, or a gap
        // longer than the checkpoint cadence that the
        // native watch did not cover (plug+unplug
        // while every watcher was dead).
        final marker = reading.lastPowerConnectedMs;
        final gapMs = nowMs - pendingOpen.endMs;
        final taint =
            (marker != null &&
                marker > pendingOpen.startMs &&
                marker <= nowMs) ||
            (gapMs > 180000 && !reading.powerWatchCovers(pendingOpen.endMs));
        _batteryTracker!.seedFromCheckpoint(pendingOpen, chargingTaint: taint);
        _batteryLastLabel = label;
        _batteryPendingSinceMs = 0;
      } else if (label != null ||
          nowMs - pendingOpen.endMs > batteryCheckpointMaxAdoptAgeMs) {
        // Wrong engine, or too stale to ever adopt —
        // no grace window can change either verdict.
        if (_batteryLog!.recoverOpenSession()) {
          unawaited(_batteryLog!.checkpointOpen(null));
        }
        _batteryPendingSinceMs = 0;
      } else {
        if (_batteryPendingSinceMs == 0) {
          _batteryPendingSinceMs = nowMs;
        }
        if (nowMs - _batteryPendingSinceMs >= 15000) {
          if (_batteryLog!.recoverOpenSession()) {
            unawaited(_batteryLog!.checkpointOpen(null));
          }
          _batteryPendingSinceMs = 0;
        } else {
          pendingUnresolved = true;
          _batteryPendingTimer?.cancel();
          _batteryPendingTimer = Timer(
            const Duration(seconds: 5),
            () => unawaited(_batteryTick()),
          );
        }
      }
    }
    final changed = label != _batteryLastLabel;
    _batteryTracker?.note(engine: label, nowMs: nowMs, reading: reading);
    _batteryLastLabel = label;
    // Checkpoint the open session on every edge and
    // every 30 s (the checkpoint timer calls
    // _batteryTick too): a process death then recovers
    // an incomplete record at most 30 s stale
    // (round-3 scan 65; was 1 minute, before that 5),
    // and the sample also catches mid-session charging
    // (scan 28) even without the power broadcast.
    if (!pendingUnresolved &&
        (changed || nowMs - _batteryLastCheckpointMs >= 30000)) {
      _batteryLastCheckpointMs = nowMs;
      final log = _batteryLog;
      if (log != null) {
        unawaited(log.checkpointOpen(_batteryTracker?.openSnapshot(nowMs)));
      }
    }
  }

  /// Build 2095 (feature 7): the data-budget tick — warns
  /// once at 80% of the cap and disconnects the running
  /// engine at the cap. Off (cap 0) costs one field read.
  void _budgetTick() {
    final capMb = widget.settings.sessionBudgetMb;
    final mode = _runningMode;
    if (capMb <= 0 || mode == null) {
      _budgetWarned = false;
      _budgetUnmeasurableNotedFor = null;
      _budgetDisconnecting = false;
      _budgetLastUsedBytes = null;
      return;
    }
    final used = _sessionUsedBytes(mode);
    if (used != null) {
      // Build 2098 (post-2097 audit L26): a counter DROP
      // means the session restarted — the disconnect this
      // tick chain issued (or the user) ended one session
      // and a new one began inside a single 5 s tick, so no
      // tick ever saw "no session" and cleared the episode
      // flags; the new session's own exceed then hit the
      // still-set _budgetDisconnecting and never fired.
      // Session counters are cumulative and monotonic
      // within a session, so a drop is a new episode:
      // re-arm both once-flags.
      final last = _budgetLastUsedBytes;
      if (last != null && used < last) {
        _budgetDisconnecting = false;
        _budgetWarned = false;
      }
      _budgetLastUsedBytes = used;
    }
    if (used == null) {
      // Build 2096 (post-2095 audit M19): say once per
      // session that the cap cannot be measured on this
      // engine, instead of silently never applying it.
      if (_budgetUnmeasurableNotedFor != mode && mounted) {
        _budgetUnmeasurableNotedFor = mode;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).emberShellTheDataBudgetCannot(
                (emergencyModeNames[mode] ??
                        AppLocalizations.of(context).emberShellThisEngine)
                    .toString(),
              ),
            ),
          ),
        );
      }
      return;
    }
    // A measurable reading re-arms the unmeasurable note
    // (build 2097, audit L-k).
    _budgetUnmeasurableNotedFor = null;
    switch (sessionBudgetVerdict(usedBytes: used, capMb: capMb)) {
      case BudgetVerdict.warn:
        if (!_budgetWarned && mounted) {
          _budgetWarned = true;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context).emberShellDataBudgetOfMb(
                  (fmtBytes(used)).toString(),
                  (latDigits(capMb)).toString(),
                ),
              ),
            ),
          );
        }
      case BudgetVerdict.exceeded:
        // Build 2190 (LC2-3): the session-budget stop
        // stands down during a Lab run — it must not stop
        // the phase's test session or cancel the run. The
        // tick repeats, so the cap applies after the run.
        if (_xray.dpiLabRunActive) return;
        _budgetWarned = false;
        // Build 2097 (post-2096 audit L-n): once per
        // exceeded episode — build 2096 re-showed the
        // message and re-issued the disconnect on every
        // 5 s tick while the stop was still in flight.
        if (_budgetDisconnecting) return;
        _budgetDisconnecting = true;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                localizeEngineMessage(
                  AppLocalizations.of(context),
                  (AppLocalizations.of(context)
                      .emberShellDataBudgetReachedDisconnecting),
                ),
              ),
            ),
          );
        }
        // Build 2098 (post-2097 audit L27): through the
        // shell's serializer, like every other disconnect
        // the shell issues — the raw unawaited call used to
        // race a toggle the user tapped in the same moment.
        // Build 2191 (SA-3): labStandDown — the gate
        // above ran at enqueue; a Lab run starting
        // during the serializer wait must stand this
        // disconnect down at execution too, and the
        // budget episode re-arms so the cap still
        // applies on a later tick after the run.
        unawaited(
          _serialized(() async {
            if (!await _disconnectMode(
              mode,
              automatic: true,
              labStandDown: true,
            )) {
              _budgetDisconnecting = false;
            }
          }),
        );
      case BudgetVerdict.ok:
        // Build 2096 (post-2095 audit M25): the warn-once
        // flag resets when the verdict returns to ok —
        // build 2095 only reset it on the exceeded path,
        // so raising the cap mid-session silenced the 80%
        // warning for the new cap entirely.
        _budgetWarned = false;
    }
  }

  /// Build 2095 (feature 9): when a connect failure looks
  /// like blocking, offer the likely-working alternative
  /// with one tap. Never auto-connects — the tap is the
  /// user's.
  void _offerAlternative(
    BuildContext context,
    int failedMode,
    String errorText,
  ) {
    final alt = alternativeForFailure(
      failedMode,
      errorText,
      AppLocalizations.of(context),
    );
    if (alt == null || !context.mounted) return;
    final (altMode, label) = alt;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).emberShellThisFailureLooksLike,
        ),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: localizeEngineMessage(AppLocalizations.of(context), (label)),
          onPressed: () {
            _chipTap(altMode);
            unawaited(_powerToggle(context, altMode));
          },
        ),
      ),
    );
  }

  /// Build 2095 (feature 1): one emergency attempt — stop
  /// whatever holds the tunnel, toggle [m], then poll for
  /// the engine's own active signal as the proof. The
  /// logic lives in [runEmergencyAttempt] (emergency.dart)
  /// so it is testable without the shell; build 2096
  /// (post-2095 audit H7/H8/L2) repaired it there: the
  /// proof credits either Xray section, a cancel acts on
  /// an in-flight toggle, and the proof must hold.
  Future<bool> _emergencyAttempt(BuildContext context, int m) =>
      runEmergencyAttempt(
        mode: m,
        runningMode: _runningMode,
        disconnectMode: (m) => _disconnectMode(m, automatic: true),
        toggle: (mode) => _toggleForMode(context, mode),
        engineActive: _engineActive,
        cancelled: () => _emergencyCancel,
        onXraySection: (s) => _emergencyXraySection = s,
      );

  /// Build 2095 (feature 1): the emergency walk — engines
  /// in [emergencyModeOrder] until one proves a connect.
  /// Psiphon is skipped (parked). Cancellable throughout.
  Future<void> _runEmergency() => _serialized(_runEmergencyInner);

  Future<void> _runEmergencyInner() async {
    if (_emergencyRunning) return;
    // Build 2098 (post-2097 audit L29): a tap while an
    // engine runs used to no-op silently — the button
    // looked dead. It says why now.
    if (_runningMode != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).emberShellEmergencyConnectNeedsEvery,
            ),
          ),
        );
      }
      return;
    }
    // Build 2190 (LC-1): the emergency walk is a user
    // connect — it cancels a Lab run cleanly before the
    // first attempt (each attempt's toggle re-gates).
    final l = AppLocalizations.of(context); // build 2216, Low B4
    await _xray.cancelDpiLabRunForUserAction();
    if (!mounted) return;
    _emergencyRunning = true;
    _emergencyCancel = false;
    _emergencyXraySection = 1;
    // 2207 (C-2 residual): localized busy words.
    final progress = ValueNotifier<String>(l.busyStarting);
    var dialogOpen = true;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(l.emberShellEmergencyConnect, style: Ember.heading),
          content: ValueListenableBuilder<String>(
            valueListenable: progress,
            builder: (_, v, _) => Text(
              localizeEngineMessage(AppLocalizations.of(context), (v)),
              style: Ember.body,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                // Build 2096 (post-2095 audit L1): Cancel
                // only FLAGS the cancel — the walk below is
                // the single pop site. Build 2095 popped
                // here AND after the walk; when the walk
                // returned before whenComplete fired, the
                // second pop removed the route UNDER the
                // dialog. With H8 the flagged cancel unwinds
                // the in-flight attempt promptly, so the
                // dialog closes a moment later, once.
                _emergencyCancel = true;
                progress.value = AppLocalizations.of(context)
                    .emberLabelStopping;
              },
              child: Text(AppLocalizations.of(context).emberShellCancel),
            ),
          ],
        ),
      ).whenComplete(() => dialogOpen = false),
    );
    final winner = await runEmergencyWalk(
      order: emergencyModeOrder,
      cancelled: () => _emergencyCancel,
      onTry: (m) => progress.value = AppLocalizations.of(context)
          .emberShellTryingPsiphonIsSkipped((emergencyModeNames[m]).toString()),
      attempt: (m) => _emergencyAttempt(context, m),
      // Build 2098 (post-2097 audit L5): a winner cancelled
      // in its final moment is disconnected, not declared.
      disconnectMode: (m) => _disconnectMode(m, automatic: true),
    );
    if (dialogOpen && mounted) Navigator.of(context).pop();
    _emergencyRunning = false;
    if (!mounted) return;
    // Build 2096 (audit H7): report the section that
    // actually lit — a WireGuard config can win under the
    // V2Ray attempt and vice versa.
    final winnerMode = winner == null
        ? null
        : (winner == 1 || winner == 5)
        ? _emergencyXraySection
        : winner;
    if (winnerMode != null) {
      _chipTap(winnerMode);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).emberShellConnectedVia(
              (emergencyModeNames[winnerMode]).toString(),
            ),
          ),
        ),
      );
    } else if (!_emergencyCancel) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).emberShellNoEngineConnectedCheck,
          ),
        ),
      );
    }
  }

  /// Build 2190 (LC2-1): a Lab run is active and was NOT
  /// cancelled by the action now landing — the run
  /// started after that action began (its start refusal
  /// is the primary guard; this is the landing-side
  /// backstop). The landing connect stands down without
  /// cancelling the run.
  bool get _labRunStartedAfterAction =>
      _xray.dpiLabRunActive && !_xray.dpiLabRunCancelledByConnect;

  /// Build 2190 (LC-1): the one shell gate every engine
  /// connect/stop entry passes through. A user action
  /// during a DPI Lab run cancels the run cleanly (the
  /// same honest path as a user Xray connect, restore
  /// dial vetoed / waited out) and proceeds; an automatic
  /// action stands down and never cancels the user's run.
  /// Returns true when the caller may proceed.
  Future<bool> _labGateForEngineAction({required bool automatic}) async {
    if (!_xray.dpiLabRunActive) return true;
    if (automatic) return false;
    await _xray.cancelDpiLabRunForUserAction();
    return true;
  }

  Future<void> _toggleForMode(
    BuildContext context,
    int m, {
    bool automatic = false,
  }) async {
    // Build 2190 (LC-1): every engine toggle — Mozilla,
    // Lantern, Psiphon, OpenVPN, Aether WARP/MASQUE,
    // URnetwork, Xray/WireGuard — passes the Lab gate,
    // connect and stop directions alike (LC-4).
    if (!await _labGateForEngineAction(automatic: automatic)) return;
    if (!context.mounted) return;
    switch (m) {
      case 0:
        return _toggleMozilla(context);
      case 1:
        return _toggleXray(context);
      case 2:
        return _togglePsiphon(context);
      case 3:
        return _toggleLantern(context);
      case 4:
        return _toggleOpenVpn(context);
      case 5:
        return _toggleWireGuard(context);
      case 6:
        return _toggleAether(context, _warp);
      case 7:
        return _toggleAether(context, _masque);
      case 8:
        return _toggleUr(context);
      case 9:
        return _toggleQeli(context);
    }
  }

  /// Build 2206 (rescan A1): the Xray carrier has a
  /// session arbitration must stop — running,
  /// connecting, OR an adopted Bridge session.
  /// bridgeSessionActive is re-adopted after a process
  /// restart while state.running (the Xray service's
  /// flag) stays false for a Bridge session, so every
  /// gate that read running/connecting alone was
  /// blind to it: disconnect reported success over a
  /// live Bridge TUN and other engines connected over
  /// it, orphaning the libbox core. disconnect()
  /// itself stops the Bridge (the _stopTunnel
  /// funnel), so naming it here is the whole fix.
  // 2207 (N1): the controller's one predicate — every
  // surface and guard in both files reads the same
  // live-session truth.
  bool get _xraySessionLive => _xray.xraySessionLive;

  bool get _anyEngineActive =>
      _xray.bridgeSessionActive ||
      _engineActive(0) ||
      _engineActive(1) ||
      _engineActive(2) ||
      _engineActive(3) ||
      _engineActive(4) ||
      // Build 2083: case 5 is disjoint from case 1 since the
      // chip split, so it must be counted here explicitly.
      _engineActive(5) ||
      _engineActive(6) ||
      _engineActive(7) ||
      _engineActive(8) ||
      _engineActive(9);

  /// Build 2095 (verification loop, third-pass audit 2.2
  /// shell half): an engine CONNECTING counts for the
  /// auto-connect / resume / chain decisions too — those
  /// guards used to see only connected engines, so a
  /// pause timer expiring during a manual connect queued
  /// a toggle that switched the just-established session
  /// straight back off. (The serialization queue and the
  /// controllers' re-entry guards already prevented two
  /// tunnels; this closes the toggle-semantics hole.)
  bool get _anyEngineConnecting =>
      _engineConnecting(0) ||
      _engineConnecting(1) ||
      _engineConnecting(2) ||
      _engineConnecting(3) ||
      _engineConnecting(4) ||
      _engineConnecting(5) ||
      _engineConnecting(6) ||
      _engineConnecting(7) ||
      _engineConnecting(8) ||
      _engineConnecting(9) ||
      _zurvan.connecting;

  /// Build 2095 (whole-app journey audit #1): the mode whose
  /// engine is actually carrying (or starting) a session, or
  /// null when nothing is up. The Aether slots are checked
  /// before the Xray engine: their TUN rides the shared VPN
  /// service, and their own controllers are the authority on
  /// their sessions. Modes 1 and 5 are the same Xray engine —
  /// the session profile's protocol decides which section
  /// owns it; a standalone EmberWarp session (warpSession)
  /// belongs to neither section but IS a running Xray engine,
  /// reported as 1 so a chip switch or the power capsule
  /// stops it instead of leaving it running behind another
  /// screen's "Not connected" bar.
  /// Build 2195 (analysis L5): whether the running
  /// engine's traffic is PROVEN, per the same evidence
  /// the bottom bar's state word uses — Mozilla's
  /// confirmation, the Xray session's shared proof
  /// predicate (2205r6 F-1: verified / R3-3 WireGuard
  /// liveness, never running alone), the other engines'
  /// connected state. The header must not claim
  /// PROTECTED for a session the bar calls
  /// "Connected — not answering".
  bool _trafficProven(int m) {
    switch (m) {
      case 0:
        final status = core.status;
        return status != null &&
            status.state.phase == Phase.running &&
            status.confirmedBy(core.lastTest);
      case 1:
      case 5:
        return xraySessionProven(_xray);
      // Build 2205 (scans 24/25): the engine's own
      // connected word is NOT proof. Lantern carries a
      // real proven flag; OpenVPN reports connected only
      // after its through-tunnel proof; WARP/MASQUE need
      // a verified exit trace. Psiphon and URnetwork
      // carry controller trafficProven flags (connect
      // proofCheck / counters moved) — until one passes,
      // the bar reads 'Tunnel up — traffic not proven'.
      case 2:
        return _psiphon.state.connected && _psiphon.trafficProven;
      case 3:
        return _lantern.state.connected && _lantern.state.proven;
      case 4:
        return _openvpn.state.connected && _openvpn.state.phase == 'connected';
      case 6:
        // Scan A (H2): an SS-in-WARP session proves by the
        // SS EXIT (xray.ssChainProven), never by the WARP
        // entry's trace — the entry answering used to read
        // PROTECTED before the SS leg carried anything.
        if (_xray.ssInWarpSession || _xray.ssInWarpConnecting) {
          return _xray.ssChainProven;
        }
        return _warp.connected &&
            !_warp.exitUnverified &&
            _warp.exitTrace != null;
      case 7:
        return _masque.connected &&
            !_masque.exitUnverified &&
            _masque.exitTrace != null;
      case 8:
        return _ur.state.connected && _ur.trafficProven;
      case 9:
        // Build 2209: Qeli's connected is already
        // proven-only (the service's through-tunnel proof).
        return _qeli.state.connected;
      default:
        return false;
    }
  }

  int? get _runningMode {
    // Build 2254: SS-in-WARP is WARP mode, never V2Ray.
    if (_xray.ssInWarpSession || _xray.ssInWarpConnecting) return 6;
    if (_engineActive(0) || _engineConnecting(0)) return 0;
    if (_engineActive(6) || _engineConnecting(6)) return 6;
    if (_engineActive(7) || _engineConnecting(7)) return 7;
    if (_xray.bridgeSessionActive && !_xray.state.running) {
      // Build 2206 (A1): an adopted Bridge session is
      // the running mode (its kind names the section)
      // so chip switches and cleanups disconnect it
      // instead of reading "nothing running".
      return _xray.bridgeSessionKind == 'wireguard' ? 5 : 1;
    }
    if (_xray.state.running || _xray.connecting) {
      if (_xray.warpSession) return 1;
      return _xraySessionIsWireGuard ? 5 : 1;
    }
    if (_engineActive(2) || _engineConnecting(2)) return 2;
    if (_engineActive(3) || _engineConnecting(3)) return 3;
    if (_engineActive(4) || _engineConnecting(4)) return 4;
    if (_engineActive(8) || _engineConnecting(8)) return 8;
    if (_engineActive(9) || _engineConnecting(9)) return 9;
    return null;
  }

  /// Build 2116 (B7-1, AB-08): foreground re-arbitration
  /// against the native VPN-slot claim. Engine starts that
  /// bypass Dart (the QS tile, an Xray notification resume,
  /// a WG Tunnel resurrection) claim the slot natively; when
  /// the app returns to the foreground the shell makes its
  /// mode agree with the slot's owner:
  ///   - the claimed engine is verifiably live (per the
  ///     controllers' own state, via [_runningMode]) and is
  ///     not the mode on screen → the shell adopts its mode;
  ///   - nothing is live → the marker outlived its session
  ///     (a killed process) and is cleared, so it cannot
  ///     mislead the next native start;
  ///   - a DIFFERENT engine is live → the shell does NOT
  ///     switch away from the live session, but the marker
  ///     itself is stale and is CORRECTED to name the live
  ///     engine (build 2125, audit A25-17 / P-24): up to
  ///     2124 this branch fell through doing nothing, so
  ///     every later native reader of the marker (the WG
  ///     stand-down, the next claim's displacement) acted
  ///     on the wrong owner until some start overwrote it.
  Future<void> _reArbitrateFromClaim() async {
    final owner = await EngineClaimChannel.owner();
    if (owner == null || !mounted) return;
    const families = <String, Set<int>>{
      'mozilla': {0},
      'xray': {1, 5, 6, 7},
      // Build 2119 (audit F-04): the XrayVpnService-hosted
      // kinds claim under their own names now — the
      // standalone WARP session is mode 6's engine, the
      // Aether tunnel serves the WARP/MASQUE modes.
      'warp': {6},
      'aether': {6, 7},
      'wireguard': {5},
      'psiphon': {2},
      'lantern': {3},
      'openvpn': {4},
      // Build 2156: the URnetwork engine claims under its
      // EngineClaim name, like the other own-process engines.
      'urnetwork': {8},
      // Build 2209: Qeli claims under its EngineClaim name.
      'qeli': {9},
      // Build 2228: Zurvan claims under its EngineClaim
      // name; it has no home mode, so the family is empty
      // and the live check below is its controller state.
      'zurvan': <int>{},
      // Build 2190 (LC5-1): the L3 Bridge session claims
      // 'bridge' (BridgeVpnService, its own process) and
      // is the V2Ray/WireGuard sections' session — its
      // profiles are WireGuard (mode 5) or Tailscale
      // (mode 1). Without this family every resume read
      // the live claim as unknown and cleared it, which
      // defeated bridgeRunning visibility entirely: a
      // Lab run then snapshotted no Bridge session, its
      // phase claim-displaced the Bridge TUN and
      // restored nothing, and a resume mid-run read
      // claim-gone as a shade stop and false-cancelled.
      'bridge': {1, 5},
    };
    final family = families[owner];
    if (family == null) {
      await EngineClaimChannel.clear();
      return;
    }
    // Build 2190 (LC6-1): Bridge is the one family Dart
    // cannot positively see dead from its own state —
    // bridgeSessionActive is process state set only by
    // the connect that adopted it (dead after a process
    // restart), and state.running is the Xray service's
    // flag, false for a Bridge session. Every other
    // family has a polling controller whose state is
    // positive evidence; Bridge has only the native
    // claim and its published snapshot. Consult that
    // snapshot before any branch can clear the claim:
    // a stopped publish (available, nothing running/
    // ready/held, stage cleared by stopBridge) is
    // positive evidence of death; anything else — a
    // live, starting, held, stale-demoted or unreadable
    // snapshot — is not, and the claim stands. A claim
    // that is not positively dead re-adopts the session
    // flag (and its kind, which names the section), so
    // labExternalEngineActive and the Lab phase refusal
    // see the session this process never connected.
    var bridgePositivelyDead = false;
    var bridgeKind = '';
    if (owner == 'bridge') {
      final bridge = await BridgePlatform.state();
      if (!mounted) return;
      bridgeKind = bridge.kind;
      bridgePositivelyDead =
          bridge.available &&
          !bridge.running &&
          !bridge.ready &&
          !bridge.killSwitchHeld &&
          bridge.stage.isEmpty;
      if (!bridgePositivelyDead) {
        // 2207 (N1): adoption carries the snapshot's
        // kind, name (identity restore) and proof —
        // proven only when the native side reports the
        // session running AND traffic proven; a
        // starting/held Bridge adopts unproven.
        _xray.adoptBridgeSession(
          kind: bridge.kind,
          name: bridge.name,
          proven: bridge.running && bridge.trafficProven,
        );
      }
    }
    if (owner == 'zurvan' && _zurvan.state.heldOrRunning) {
      // Build 2228: Zurvan has no mode to adopt; its live
      // controller state is the agreement evidence.
      return;
    }
    final running = _runningMode;
    final adopt = claimAdoptMode(family: family, mode: mode, running: running);
    if (adopt != null) {
      setState(() => mode = adopt);
    } else if (running != null && family.contains(running)) {
      // Live session already agrees with the screen (or the
      // same Xray section family) — nothing to adopt.
      return;
    } else if (running == null) {
      if (owner == 'bridge' && !bridgePositivelyDead) {
        // LC6-1: nothing Dart can see is live, but the
        // Bridge claim is not positively dead either
        // (restart + chip-switch away + resume was the
        // reachable shape) — clearing it here blinded
        // bridgeRunning, and a Lab phase then displaced
        // the live Bridge TUN and restored nothing.
        // Preserve the claim and adopt the session's
        // section when its kind names one.
        if (bridgeKind == 'tailscale') {
          setState(() => mode = 1);
        } else if (bridgeKind == 'wireguard') {
          setState(() => mode = 5);
        }
        return;
      }
      await EngineClaimChannel.clear();
    } else {
      // Build 2125 (audit A25-17 / P-24): a different
      // engine is verifiably live while the marker names
      // [owner] — the marker is stale. The shell stays on
      // the live session (no mode switch), and the marker
      // is corrected to the live engine's claim name so
      // native readers stop acting on the lie.
      // LC6-1: a different engine verifiably holding the
      // slot IS positive evidence the Bridge session was
      // displaced from the TUN, so the flag re-adopted
      // above ends here instead of refusing Lab phases
      // for a session that no longer carries traffic.
      if (owner == 'bridge') {
        _xray.clearBridgeSession();
      }
      final liveName = _liveClaimName;
      if (liveName != null && liveName != owner) {
        await EngineClaimChannel.setOwner(liveName);
      }
    }
  }

  /// Build 2125 (audit A25-17 / P-24): the EngineClaim
  /// name of the engine verifiably live right now, per the
  /// same controller evidence [_runningMode] reads — or
  /// null when nothing is live. The Xray carrier's three
  /// hosted kinds are told apart by the session flags (the
  /// WG Tunnel backend reports through the Xray state as
  /// `awgSession`; a standalone EmberWarp session is
  /// `warpSession`), and the Aether slots both claim
  /// AETHER natively.
  String? get _liveClaimName {
    // Build 2126 (audit A26-14): ACTIVE only — a merely
    // CONNECTING engine does not count as live here. The
    // 2125 getter counted connecting too, so the marker
    // could be rewritten to an engine that then never
    // established, naming a dead engine as the slot's
    // owner. A connecting engine claims for itself in
    // its own start path; this rewrite exists to correct
    // the marker toward a session that verifiably runs.
    if (_engineActive(0)) return 'mozilla';
    if (_engineActive(6)) return 'aether';
    if (_engineActive(7)) return 'aether';
    // Build 2190 (LC5-1): a live Bridge session is named
    // before the Xray arm — it reports through the Xray
    // state (running, its profile's section), so the arm
    // below would rewrite its claim to 'xray'/'wireguard'
    // and bridgeRunning would go blind the same way the
    // missing family cleared it.
    // 2207 (N1): adopted Bridge too — state.running
    // is false for it, so the old conjunction never
    // corrected a stale non-bridge claim over it.
    if (_xray.bridgeSessionActive) {
      return 'bridge';
    }
    if (_xray.state.running) {
      if (_xray.awgSession) return 'wireguard';
      if (_xray.warpSession) return 'warp';
      return 'xray';
    }
    if (_engineActive(2)) return 'psiphon';
    if (_engineActive(3)) return 'lantern';
    if (_engineActive(4)) return 'openvpn';
    if (_engineActive(8)) return 'urnetwork';
    if (_engineActive(9)) return 'qeli';
    if (_zurvan.state.heldOrRunning) return 'zurvan';
    return null;
  }

  /// Modes 1 and 5 are one engine (the Xray carrier's two
  /// sections): moving between them, or powering one while
  /// the other section's session runs, is the SAME engine.
  static bool _sameXraySection(int a, int b) =>
      (a == 1 || a == 5) && (b == 1 || b == 5);

  // ------------------------------------- build 2065: fallback chain
  // (item 5), per-network winner memory (item 4), auto-connect
  // triggers (item 14), scheduled subscription health (item 12).

  StreamSubscription<NetworkIdentity>? _netSub;
  StreamSubscription<void>? _rotateSub;
  StreamSubscription<void>? _screenOffSub;
  StreamSubscription<bool>? _powerSub;
  StreamSubscription<OvpnIntentFile>? _ovpnFileSub;
  StreamSubscription<String>? _shortcutSub;
  StreamSubscription<String>? _deepLinkSub;
  // Build 2095 (feature 7): the session data budget tick.
  Timer? _budgetTimer;

  /// Build 2207 (rescan D1): the budget timer's armed
  /// period (null = disarmed) — re-armed only when the
  /// policy period actually changes.
  Duration? _budgetPeriod;

  /// Build 2207 (rescan D1): last value pushed to the
  /// native battery-report watchers, so the now
  /// notify-driven sync does not re-push it per notify.
  bool? _batteryNativeEnabled;
  bool _budgetWarned = false;

  /// Build 2098 (post-2097 audit L26): the previous
  /// tick's session byte count — a drop means the
  /// session restarted inside one tick (see _budgetTick).
  int? _budgetLastUsedBytes;

  /// Build 2096 (audit M19): the unmeasurable-budget
  /// note fires once per session. Build 2097 (post-2096
  /// audit L-k): keyed by MODE, not a bare bool — build
  /// 2096 reset it only on the no-session early return,
  /// so a direct engine switch (the running mode never
  /// read null between ticks) carried the note's
  /// suppression into the next session, which then never
  /// got its note. A measurable reading clears it too.
  int? _budgetUnmeasurableNotedFor;

  /// Build 2097 (post-2096 audit L-n): a budget-exceeded
  /// disconnect is in flight — the tick must not re-show
  /// the message and re-issue the disconnect every 5 s
  /// until the engine reports off.
  bool _budgetDisconnecting = false;
  // Build 2095 (feature 1): emergency-walk state.
  bool _emergencyRunning = false;
  bool _emergencyCancel = false;

  /// Build 2096 (post-2095 audit H7): the Xray section an
  /// emergency attempt actually lit (1 V2Ray / 5 WireGuard)
  /// — a WireGuard config connects under either attempt.
  int _emergencyXraySection = 1;
  String _currentNetworkKey = '';

  /// The cross-engine chain's live status line, shown above the
  /// power bar while a chain run is in flight (and briefly after).
  String _chainStatus = '';
  bool _chainRunning = false;

  static String _engineLabel(int m) => switch (m) {
    0 => 'Mozilla',
    1 => 'V2Ray',
    2 => 'Psiphon',
    3 => 'Lantern',
    4 => 'OpenVPN',
    5 => 'WireGuard',
    6 => 'WARP',
    7 => 'MASQUE',
    8 => 'URnetwork',
    9 => 'Qeli',
    _ => 'Engine',
  };

  // Build 2095 (third-pass audit 2.3): shell-level connect
  // serialization. Two top-level connect entries landing in
  // the same frame (a shortcut tap racing auto-connect, a
  // notification rotate racing a power tap) each passed
  // their own "nothing is running" check and interleaved
  // at the controller awaits — the native services got
  // concurrent start requests for two engines. Top-level
  // entries now chain through one queue; the internals
  // (_toggleForMode, chain steps, emergency attempts) call
  // the un-queued helpers directly, so nothing deadlocks.
  Future<void> _connectQueue = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() op) {
    final run = _connectQueue.then((_) => op());
    _connectQueue = run.then((_) {}, onError: (_) {});
    return run;
  }

  /// The power capsule's single entry point (build 2065): a
  /// power-off always goes to the current engine's own toggle; a
  /// power-on routes through the fallback chain when the owner
  /// enabled it and the current engine is part of the chain.
  Future<void> _powerToggle(BuildContext context, int m) =>
      _serialized(() => _powerToggleInner(context, m));

  Future<void> _powerToggleInner(BuildContext context, int m) async {
    if (_chainRunning) return;
    // Build 2095 (whole-app journey audit #1): the capsule
    // acts on the engine that is actually running. When a
    // DIFFERENT engine holds the tunnel, power disconnects
    // THAT engine — it used to toggle the selected mode,
    // which connected a second engine over the live one and
    // left the bar claiming "Not connected" for a screen
    // whose traffic still flowed through the old tunnel.
    final running = _runningMode;
    if (running != null) {
      if (running == m || _sameXraySection(running, m)) {
        await _toggleForMode(context, m);
      } else {
        await _disconnectMode(running);
      }
      return;
    }
    final s = widget.settings;
    if (s.fallbackChainEnabled && s.fallbackChain.contains(m)) {
      await _connectWithChain(context);
      return;
    }
    await _toggleForMode(context, m);
  }

  /// One engine's raw connect with a hard budget. Returns true
  /// only when the engine reports itself up afterwards. A connect
  /// that outlives its budget is treated as failed and stopped by
  /// the caller before the next engine starts (single-engine
  /// rule). The chain advances on CONNECT failure only — a tunnel
  /// that drops later belongs to auto-reconnect and the kill
  /// switch, not to the chain.
  /// Build 2095 (third-pass audit 2.4): runs one engine's
  /// connect under a budget COOPERATIVELY. The old
  /// .timeout() wrapper abandoned the future at the budget
  /// while the connect kept running underneath — its late
  /// setOn could land after the next engine started. On
  /// budget expiry this disconnects the engine (which bumps
  /// its generation, cancelling the attempt) and waits for
  /// the abandoned future to actually settle, bounded by a
  /// second 10 s window, before reporting failure.
  Future<bool> _connectWithBudget(
    int m,
    Future<void> connect,
    Duration budget,
  ) async {
    var done = false;
    Object? error;
    unawaited(
      connect.then(
        (_) => done = true,
        onError: (Object e) {
          done = true;
          error = e;
        },
      ),
    );
    final sw = Stopwatch()..start();
    while (!done && sw.elapsed < budget) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    if (!done) {
      // LC2-3: budget-expiry cleanup is automatic.
      await _disconnectMode(m, automatic: true);
      final sw2 = Stopwatch()..start();
      while (!done && sw2.elapsed < const Duration(seconds: 10)) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
    return done && error == null;
  }

  Future<bool> _tryConnectMode(int m, {bool automatic = false}) async {
    try {
      switch (m) {
        case 0:
          if (!await _connectWithBudget(
            m,
            core.setOn(true),
            const Duration(seconds: 45),
          )) {
            return false;
          }
          for (var i = 0; i < 20; i++) {
            if (core.status?.state.phase == Phase.running) break;
            if (core.status?.state.phase == Phase.off) break;
            await Future<void>.delayed(const Duration(milliseconds: 500));
          }
          if (core.status?.state.phase != Phase.running) {
            return false;
          }
          break;
        case 1:
        case 5:
          if (!await _connectWithBudget(
            m,
            _xray.connect(),
            const Duration(seconds: 60),
          )) {
            return false;
          }
          if (!_xray.state.running) return false;
          break;
        case 2:
          if (!await _connectWithBudget(
            m,
            _psiphon.connect(),
            const Duration(seconds: 150),
          )) {
            return false;
          }
          if (!_psiphon.state.running) return false;
          break;
        case 3:
          if (!await _connectWithBudget(
            m,
            _lantern.connect(),
            const Duration(seconds: 90),
          )) {
            return false;
          }
          if (!_lantern.state.running) return false;
          break;
        case 4:
          if (!await _connectWithBudget(
            m,
            _openvpn.connect(),
            const Duration(seconds: 60),
          )) {
            return false;
          }
          if (!_openvpn.state.running) return false;
          break;
        case 6:
        case 7:
          // Build 2252: SS-in-WARP armed — a chain step
          // landing on WARP/MASQUE must run the SS chain
          // with exit proof, never a WARP-only session
          // exiting in the WARP country.
          if (_xray.ssInWarpArmed) {
            if (!await _connectWithBudget(
              m,
              _xray.connectSsInWarp(),
              const Duration(seconds: 150),
            )) {
              return false;
            }
            if (!_xray.state.running) return false;
            break;
          }
          final aether = m == 6 ? _warp : _masque;
          if (!await _connectWithBudget(
            m,
            aether.connect(),
            const Duration(seconds: 60),
          )) {
            return false;
          }
          if (!aether.connected) return false;
          break;
        case 9:
          // Build 2209: reachable only when the owner put
          // Qeli in the chain; the controller's gate refuses
          // plainly while the engine is switched off.
          if (!await _connectWithBudget(
            m,
            _qeli.connect(),
            const Duration(seconds: 60),
          )) {
            return false;
          }
          if (!_qeli.state.running) return false;
          break;
        default:
          return false;
      }
    } catch (_) {
      return false;
    }
    // Build 2190 (LC2-1): landing-side re-check — an
    // automatic chain attempt that landed in a run that
    // started during the attempt is stopped as an
    // automatic cleanup (no cancel, no user implication)
    // and the chain stands down at its per-step gate. A
    // user chain attempt landing the same way cancels
    // honestly, as a user connect starting now would —
    // unless its entry gate already cancelled the run.
    if (_labRunStartedAfterAction) {
      if (automatic) {
        await _disconnectMode(m, automatic: true);
        return false;
      }
      await _xray.cancelDpiLabRunForUserAction();
    }
    return true;
  }

  /// Build 2191 (SA-3): returns false only when a
  /// [labStandDown] disconnect stood down at execution
  /// because a Lab run is active (the budget caller
  /// re-arms its episode on that); true when the stop
  /// was issued. [labStandDown] is the ORIGIN
  /// discriminator, not a synonym for [automatic]: only
  /// the enqueue-gated timers (budget tick, screen-off)
  /// pass it — their gate ran before the serializer
  /// queue, so a run starting during the wait would
  /// otherwise get its live/borrowed session stopped
  /// mid-run with no cancel. Every other automatic
  /// cleanup is an own-attempt cleanup (chain landing
  /// and attempt cleanup, budget-expiry, emergency,
  /// warp-backup) and must still stop its own attempt
  /// even while a run is active — standing those down
  /// would leave the landed attempt up inside the run.
  Future<bool> _disconnectMode(
    int m, {
    bool automatic = false,
    bool labStandDown = false,
  }) async {
    // Build 2191 (SA-3): execution-side re-check for
    // the enqueue-gated timers — stand down means do
    // NOT stop, and never cancel the run.
    if (automatic && labStandDown && _xray.dpiLabRunActive) {
      _xray.diagnostics.add(
        'dpilab',
        'Automatic cleanup of ${_engineLabel(m)} stood '
            'down at execution: a DPI Lab run is active.',
      );
      return false;
    }
    // Build 2190 (LC-4/LC2-3): a USER stop during a Lab
    // run is a cancel, never a fabricated verdict —
    // power and chip switch pass here. An AUTOMATIC
    // cleanup (chain attempt cleanup, budget-expiry,
    // emergency cleanup, warp-backup step) stands down
    // without cancelling the run and without implying a
    // user action in the journal. Idempotent when the
    // connect that owns the stop already cancelled.
    if (automatic) {
      if (_xray.dpiLabRunActive) {
        _xray.diagnostics.add(
          'dpilab',
          'Automatic cleanup stopped ${_engineLabel(m)} '
              'without cancelling the DPI Lab run.',
        );
      }
    } else {
      await _xray.cancelDpiLabRunForUserAction(stopOrigin: true);
    }
    var stopped = true;
    try {
      switch (m) {
        case 0:
          // Build 2097 (post-2096 audit N1): cancel an
          // in-flight bootstrap preparation too — _stopMozilla
          // no-ops while the core is neither running nor
          // starting (the donor handoff is still running),
          // and the toggle then proceeded to setOn AFTER the
          // stop. The bootstrap's generation check turns the
          // cancel into a cancelled verdict, and the toggle
          // returns before setOn.
          _bootstrap.cancel();
          stopped = await _stopMozilla();
        case 1:
        case 5:
          // Build 2095: connecting counts too — disconnect()
          // is generation-guarded, so calling it mid-connect
          // aborts the attempt instead of letting it complete
          // behind the screen the user switched to.
          // 2206 A1: adopted Bridge included — before,
          // this returned stopped=true over its live TUN.
          if (_xraySessionLive) {
            stopped = await _xray.disconnect(labAutomatic: automatic);
          }
        case 2:
          stopped = await _stopPsiphon();
        case 3:
          stopped = await _stopLantern();
        case 4:
          stopped = await _stopOpenVpn();
        case 6:
        case 7:
          stopped = await _stopAether();
        case 8:
          stopped = await _stopUr();
        case 9:
          stopped = await _stopQeli();
      }
    } catch (_) {
      // 2205r3 (R2-6): a failed stop is reported false —
      // the next engine's own stopOtherEngine arbitration
      // is the backstop, but this contract no longer
      // claims a stop it did not confirm.
      stopped = false;
    }
    return stopped;
  }

  /// The cross-engine fallback run (build 2065, item 5): tries the
  /// owner's chain starting from the selected engine, each with
  /// its own budget, until one connects. Bounded by the chain
  /// length — no loops.
  Future<void> _connectWithChain(
    BuildContext context, {
    bool automatic = false,
  }) async {
    if (_chainRunning || _anyEngineActive || _anyEngineConnecting) return;
    final chain = widget.settings.fallbackChain;
    if (chain.isEmpty) return;
    // Build 2190 (LC-1): a user power tap with the chain
    // on is a user connect — it cancels a Lab run before
    // the first engine (which may be Mozilla); an
    // automatic chain stands down instead.
    if (!await _labGateForEngineAction(automatic: automatic)) return;
    final start = mode;
    final idx = chain.indexOf(start);
    final order = idx >= 0
        ? [...chain.sublist(idx), ...chain.sublist(0, idx)]
        : [...chain];
    _chainRunning = true;
    try {
      for (var i = 0; i < order.length; i++) {
        final m = order[i];
        if (!mounted) return;
        // Build 2190 (LC-1/LC-2): re-gate before every
        // step — a run that started during the previous
        // engine's attempt stands an automatic chain down
        // before the next connect lands in it.
        if (!await _labGateForEngineAction(automatic: automatic)) return;
        // Build 2217 (Low B1): the gate await can outlive
        // the shell.
        if (!mounted) return;
        setState(() {
          mode = m;
          // Build 2074 (audit item 27): the counts route
          // through latDigits like every displayed number.
          _chainStatus = AppLocalizations.of(context)
              .emberShellFallbackChainTryingOf(
                (_engineLabel(m)).toString(),
                (latDigits(i + 1)).toString(),
                (latDigits(order.length)).toString(),
                (order.map(_engineLabel).join(' → ')).toString(),
              );
        });
        _applyCadence();
        final ok = await _tryConnectMode(m, automatic: automatic);
        if (ok) {
          if (mounted) {
            setState(
              () => _chainStatus = AppLocalizations.of(context)
                  .emberShellFallbackChainConnectedVia(
                    (_engineLabel(m)).toString(),
                  ),
            );
          }
          if (m == 1 || m == 5) unawaited(_recordXrayWinnerDelayed());
          return;
        }
        // LC2-3: chain attempt cleanup is automatic.
        await _disconnectMode(m, automatic: true);
      }
      if (mounted) {
        setState(
          () =>
              _chainStatus = AppLocalizations.of(context)
                  .emberShellFallbackChainEveryEngine,
        );
      }
    } finally {
      _chainRunning = false;
    }
  }

  /// Records the Xray winner for the current network once the
  /// tunnel has had time to prove it carries traffic (item 4).
  /// 2205r5: learning takes the full proof bar
  /// ([xrayWinnerProofMet] — data proof, or settle + 128 KiB
  /// down + 8 KiB up), not any byte movement.
  /// 2205r6 (F-2): the identity learned is captured HERE, at
  /// connect — the session's connected profile, the network
  /// key, and the session start — never read back after the
  /// delay. Up to 2205r5 the learn read `selected` on the
  /// then-current network 10 s later, so tapping another
  /// server (selection moves at once, the switch runs async)
  /// or changing network inside the window taught the winner
  /// memory an unproven profile, or keyed the proven session
  /// to the wrong network. After the delay the captured
  /// session must still be the live one (same connected
  /// profile, same session start) before its proof counts.
  Future<void> _recordXrayWinnerDelayed() async {
    final profileId = _xray.connectedProfileId;
    final networkKey = _currentNetworkKey;
    final sinceMs = _xray.state.sinceMs;
    if (profileId.isEmpty || networkKey.isEmpty) return;
    await Future<void>.delayed(const Duration(seconds: 10));
    if (!mounted) return;
    if (_xray.connectedProfileId != profileId) return;
    final st = _xray.state;
    if (sinceMs != 0 && st.sinceMs != sinceMs) return;
    if (xrayWinnerProofMet(st, nowMs: DateTime.now().millisecondsSinceEpoch)) {
      await _xray.rememberWinnerForNetwork(networkKey, profileId: profileId);
    }
  }

  bool _isTrustedNetwork(NetworkIdentity id) =>
      id.isWifi &&
      id.ssid.isNotEmpty &&
      widget.settings.trustedSsids.contains(id.ssid);

  /// Applies a network identity: keys the winner memories,
  /// preselects the remembered Xray profile, and fires the
  /// auto-connect triggers the owner enabled (item 14).
  /// Build 2125 (audit A25-29 / P-34): arms the 5 s
  /// budget/battery timer while either feature is on and
  /// disarms it when both are off. Called at start and on
  /// every settings change.
  void _syncBudgetTimer() {
    // Build 2205 (scan 67): the 5 s timer is the BUDGET's
    // alone. Build 2207 (rescan D1): it exists only
    // while a cap is set AND a session is live (5 s
    // foreground, 30 s backgrounded — the counters'
    // own background freshness); session-less it was
    // 720 no-op wakeups/hour. Session edges reach here
    // through _onEngineNotifyBattery, foreground edges
    // through the lifecycle callback, cap changes
    // through the settings listener.
    final period = budgetTimerPeriod(
      capEnabled: widget.settings.sessionBudgetMb > 0,
      sessionLive: _runningMode != null,
      foreground: _foreground,
    );
    if (period != _budgetPeriod) {
      _budgetTimer?.cancel();
      _budgetTimer = null;
      _budgetPeriod = period;
      if (period != null) {
        _budgetTimer = Timer.periodic(period, (_) => _budgetTick());
      } else {
        // One event-driven tick resets the episode flags
        // the periodic tick used to clear on its
        // no-session arm.
        _budgetTick();
      }
    }
    // Build 2207 (rescan D1): the 30 s checkpoint timer
    // exists only while a battery session is open, one
    // is live, or a leftover checkpoint is pending —
    // idle it was 120 no-op wakeups/hour forever. The
    // label-change path stays event-driven
    // (_onEngineNotifyBattery).
    final reportEnabled = widget.settings.batteryReportEnabled;
    // Round-3 (scan 28): the native power watchers in
    // the VPN services record plug-ins only while the
    // report is on (default OFF records nothing).
    if (_batteryNativeEnabled != reportEnabled) {
      _batteryNativeEnabled = reportEnabled;
      unawaited(setBatteryReportEnabledNative(reportEnabled));
    }
    final batteryNeeded = batteryCheckpointTimerNeeded(
      reportEnabled: reportEnabled,
      sessionLive: _batteryLabel() != null,
      sessionOpen: _batteryTracker?.hasOpenSession ?? false,
      checkpointPending: _batteryLog?.openSession != null,
    );
    if (batteryNeeded && _batteryCheckpointTimer == null) {
      _batteryCheckpointTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => unawaited(_batteryTick()),
      );
      unawaited(_batteryTick());
    } else if (!batteryNeeded && _batteryCheckpointTimer != null) {
      _batteryCheckpointTimer?.cancel();
      _batteryCheckpointTimer = null;
      unawaited(_batteryTick()); // closes any open session
    } else if (!batteryNeeded &&
        reportEnabled &&
        _batteryLog == null &&
        !_batteryLogLoading &&
        // Build 2208 (E1): never fire the first-sync tick
        // into a pending backoff — tick-end re-sync would
        // loop it. The retry timer re-fires when due.
        _batteryLogLoadDue) {
      // First sync before the log has loaded: one
      // event tick loads it and resolves/adopts any
      // leftover checkpoint; the tick-end re-sync arms
      // the timer if one is pending or a session is
      // live by then.
      unawaited(_batteryTick());
    } else if (!batteryNeeded &&
        !reportEnabled &&
        !_batteryOffResolved &&
        // Build 2208 (E1): same backoff gate on the OFF
        // resolve tick — no loop while the report is OFF.
        (_batteryLog != null || _batteryLogLoadDue)) {
      // Round-3 (scan 65): an OFF start still resolves
      // a leftover checkpoint once, instead of leaving
      // it on disk for a later enable to adopt stale.
      unawaited(_batteryTick());
    }
  }

  /// Build 2207 (rescan D1): the 1 s pause-countdown
  /// ticker runs only while a pause is scheduled AND
  /// the app is foregrounded — backgrounded/screen-off
  /// it woke up to 3,600x/hour for a countdown nobody
  /// could see. The one-shot resume timer is separate
  /// and unaffected.
  void _syncPauseTicker() {
    final needed = pauseCountdownTickerNeeded(
      pauseScheduled: _pausedMode != null && _resumeAt != null,
      foreground: _foreground,
    );
    if (needed && _pauseTicker == null) {
      _pauseTick.value++;
      _pauseTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) _pauseTick.value++;
      });
    } else if (!needed && _pauseTicker != null) {
      _pauseTicker?.cancel();
      _pauseTicker = null;
    }
  }

  /// Build 2125 (audit A25-45 / P-49): network-change
  /// handling is SERIALIZED on its own queue — up to 2124
  /// two runs could overlap (Wi-Fi↔mobile flapping), and
  /// the slower, old-network run could land last and key
  /// the per-network winner memories / preselection to
  /// the network just left. The queue is DEDICATED: the
  /// body calls _autoConnect, which serializes on
  /// _connectQueue — sharing that queue would deadlock.
  Future<void> _networkQueue = Future<void>.value();

  Future<void> _handleNetwork(NetworkIdentity id, {required bool initial}) {
    final run = _networkQueue.then(
      (_) => _handleNetworkInner(id, initial: initial),
    );
    _networkQueue = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<void> _handleNetworkInner(
    NetworkIdentity id, {
    required bool initial,
  }) async {
    final changed = !initial && id.key != _currentNetworkKey;
    _currentNetworkKey = id.key;
    _psiphon.settings.networkKey = id.key;
    // Build 2066: edge results measured on the old network are
    // void on the new one — the next Psiphon connect re-probes
    // before feeding anything to the core at probability 1.0.
    if (changed) unawaited(_psiphon.invalidateEdgeResults());
    // Build 2190 (LC-7): no measurement churn during a
    // Lab run — preselection, routing-preset moves and
    // scheduled health all stand down (the controller
    // guards each too); the run's own sessions flip the
    // network identity that lands here.
    if (!_xray.dpiLabRunActive) {
      _xray.preselectForNetwork(id.key);
      // Routing by network type (build 2075, feature item 26):
      // the active preset follows the transport when enabled.
      unawaited(_xray.applyRoutingForNetwork(id));
      unawaited(_xray.maybeRunScheduledHealth());
    }
    final s = widget.settings;
    // Build 2190: no network-change auto-connect into the
    // middle of a DPI Lab run — the run's own real-check
    // sessions flip the network identity, and an
    // auto-connect landing mid-run failed every remaining
    // strategy (owner report, v2189).
    if (!s.emberAutoConnect ||
        _xray.dpiLabRunActive ||
        _anyEngineActive ||
        _anyEngineConnecting ||
        _chainRunning) {
      return;
    }
    if (initial) {
      final booted = await NetworkInfoService.consumeBootPending();
      if (booted && s.autoConnectOnBoot) {
        await _autoConnect();
        return;
      }
      if (s.autoConnectOnUntrustedWifi && id.isWifi && !_isTrustedNetwork(id)) {
        await _autoConnect();
      }
      return;
    }
    if (changed &&
        ((s.autoConnectOnNetworkChange && !_isTrustedNetwork(id)) ||
            // Build 2095 (V2Ray journey audit #2): the
            // untrusted-Wi-Fi trigger is evaluated on network
            // CHANGES too — it used to be read only in the
            // initial branch above, so joining an untrusted
            // Wi-Fi while the app was already running never
            // fired unless the separate network-change
            // toggle was also on.
            (s.autoConnectOnUntrustedWifi &&
                id.isWifi &&
                !_isTrustedNetwork(id)))) {
      await _autoConnect();
    }
  }

  Future<void> _autoConnect() => _serialized(_autoConnectInner);

  Future<void> _autoConnectInner() async {
    // Build 2190: auto-connect stands down during a DPI
    // Lab run (see _handleNetworkInner).
    if (!mounted ||
        _xray.dpiLabRunActive ||
        _anyEngineActive ||
        _anyEngineConnecting ||
        _chainRunning) {
      return;
    }
    // Build 2095 (whole-app journey audit #5): an automatic
    // connect never starts behind the lock page; it replays
    // after the unlock if nothing is running by then.
    if (_lockedNow) {
      _pendingAutoConnect = true;
      return;
    }
    final s = widget.settings;
    if (s.fallbackChainEnabled && s.fallbackChain.contains(mode)) {
      await _connectWithChain(context, automatic: true);
    } else {
      await _toggleForMode(context, mode, automatic: true);
    }
  }

  /// The V2Ray notification's Switch-server action (build
  /// 2075, feature item 12): switch the live V2Ray session
  /// to the next member of its fallback group — seamlessly
  /// when the session can rotate, through a full connect
  /// otherwise. Engines without rotation still reach this
  /// handler when their notification carries the action —
  /// since build 2104 the AmneziaWG notification carries
  /// Switch-server too, and for such a session the switch
  /// below takes the full-connect path (verification
  /// iteration 2, L7: the previous "Disconnect only" claim
  /// went stale with the WG Tunnel port).
  Future<void> _notificationRotate() => _serialized(_notificationRotateInner);

  Future<void> _notificationRotateInner() async {
    // Build 2095 (whole-app journey audit #5): a notification
    // action never executes behind the lock page.
    if (_lockedNow) {
      _pendingRotate = true;
      return;
    }
    // Build 2096 (post-2095 audit M7): the connecting
    // guard the verification-pass record claimed for this
    // decision point — a background notification action
    // never fights an in-flight connect.
    if (_anyEngineConnecting) return;
    // 2207 (N1): an adopted Bridge session rotates too
    // (select() takes the full-connect path for it).
    if (!_xray.sessionUp) return;
    // Build 2106 (journey audit F-03): the switch is
    // anchored to the LIVE session's profile, never the UI
    // selection — builds ≤2105 keyed off _xray.selected, so
    // a selection changed after connecting computed the
    // switch against the wrong server entirely.
    final current = _xray.sessionProfile;
    if (current == null) {
      // A session with no Xray/WireGuard profile of its
      // own (a standalone WARP session) has nothing to
      // switch to — say so (build 2106, verification
      // iteration 1, L4) instead of returning silently;
      // builds ≤2105 keyed off the selection here and
      // could hijack the session into an unrelated
      // connect.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).emberShellServerSwitchingIsNot,
            ),
          ),
        );
      }
      return;
    }
    if (current.protocol == Protocol.wireguard) {
      // A WireGuard session switches WITHIN its own peer
      // group (the imported config's sibling peers — the
      // same group the connect-time peer walk walks), never
      // the app-wide subscription fallback order: that order
      // could jump the user to an unrelated V2Ray profile,
      // or claim "No other server in this group" while WG
      // peers exist (build 2106, F-03). The step is the
      // group's NEXT peer, cyclically (verification L3).
      final nextWg = nextWgPeer(_xray.profiles, current);
      if (nextWg == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context).emberShellNoOtherServerIn,
              ),
            ),
          );
        }
        return;
      }
      // Build 2181 (F10): the generation the fallback
      // guard below compares against.
      final genWg = _xray.tunnelGen;
      if (await _xray.switchServer(nextWg)) return;
      // Build 2181 (F10): a disconnect landing mid-switch
      // must not be followed by a resurrecting full connect
      // (the _switchOrConnect guard, applied here too), and
      // the fallback is never silent — the switch's reason
      // is shown before the full connect runs.
      if (_xray.tunnelGen != genWg) return;
      _showSwitchFallbackReason();
      _xray.select(nextWg);
      await _xray.connect();
      return;
    }
    final candidates = _xray.fallbackCandidates(current);
    if (candidates.isEmpty) {
      // Build 2095 (whole-app journey audit #22): the tap
      // used to just open the app and silently do nothing
      // for a profile with no fallback group — say so.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).emberShellNoOtherServerIn,
            ),
          ),
        );
      }
      return;
    }
    final next = candidates.first;
    // Build 2181 (F10): the generation the fallback guard
    // below compares against.
    final gen = _xray.tunnelGen;
    if (await _xray.switchServer(next)) return;
    // Build 2181 (F10): a disconnect landing mid-switch
    // must not be followed by a resurrecting full connect
    // (the _switchOrConnect guard, applied here too), and
    // the fallback is never silent — the switch's reason is
    // shown before the full connect runs.
    if (_xray.tunnelGen != gen) return;
    _showSwitchFallbackReason();
    _xray.select(next);
    await _xray.connect();
  }

  /// Build 2181 (F10): shows the in-place switch's failure
  /// reason when a server switch falls back to a full
  /// reconnect — the fallback is never silent. The reason is
  /// the controller's plain-words string, the same one the
  /// home card shows; nothing is shown when the switch
  /// failed only because the session ended meanwhile.
  void _showSwitchFallbackReason() {
    final reason = _xray.switchFailureReason;
    if (reason.isEmpty || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          localizeEngineMessage(AppLocalizations.of(context), (reason)),
        ),
      ),
    );
  }

  /// An .ovpn file opened with / shared to Ember (build 2085,
  /// audit F-H15): switch to the OpenVPN list and import it
  /// through the same path the file/paste buttons use, so the
  /// user sees the imported profile (or the named failure).
  /// Switching engines abandons a pending pause-resume and a
  /// Mozilla bootstrap handoff, exactly as a manual engine
  /// switch does (see _chipTap).
  /// Build 2095 (whole-app journey audit #38): a config
  /// link opened from another app routes through the same
  /// import paths as a scan — and queues behind the lock
  /// like every other non-UI entry point (audit #5).
  Future<void> _importDeepLink(String link) async {
    if (_lockedNow) {
      _pendingDeepLinks.add(link);
      return;
    }
    // Build 2205 (scan 49): a VIEW/SEND link never imports
    // silently — confirm first, naming scheme + host +
    // profile count (parsed without persisting), with the
    // allowInsecure count riding the same dialog. Never
    // auto-connects (the import paths only add).
    if (!mounted) return;
    // Build 2245 (feature 6): an ember:// sub/node link
    // goes straight to its preview — the preview IS the
    // confirm (nothing added/downloaded before Add), so
    // the generic confirm below would ask twice.
    if (isEmberLinkLine(link)) {
      await importScannedCode(context, _xray, link);
      return;
    }
    final uri = Uri.tryParse(link.trim());
    final detailed = parseLinksDetailed(link);
    final l = AppLocalizations.of(context);
    final insecure = detailed.insecureCount > 0
        ? l.emberImportInsecureWarning(detailed.insecureCount.toString())
        : null;
    final confirmed = await showEmberConfirm(
      context,
      title: l.emberImportFromLinkTitle,
      message:
          l.emberImportFromLinkMessage(
            uri?.scheme.isNotEmpty == true ? uri!.scheme : 'config',
            uri != null && uri.host.isNotEmpty
                ? l.emberImportLinkHostPart(uri.host)
                : '',
            detailed.profiles.isNotEmpty
                ? l.emberImportLinkCountPart(
                    detailed.profiles.length.toString(),
                  )
                : '',
          ) +
          (insecure == null ? '' : '\n\n$insecure'),
      confirmLabel: AppLocalizations.of(context).importAction,
    );
    if (!confirmed || !mounted) return;
    // Build 2157 (feature pick 1): an ovpn:// link routes
    // to the OpenVPN importer — the generic link parser
    // below cannot read it and would only fail.
    if (isOvpnLink(link)) {
      await _importOvpnLink(link);
      return;
    }
    // Build 2209: a qeli:// link routes to the Qeli
    // importer (same confirm-first rule above).
    if (link.trim().toLowerCase().startsWith('qeli://')) {
      await _importQeliLink(link);
      return;
    }
    await importScannedCode(context, _xray, link);
  }

  /// An ovpn:// / openvpn:// link opened from another app
  /// (build 2157, feature pick 1): the payload form imports
  /// directly; the official import-profile form downloads
  /// its profile first (https only, the file intake's
  /// 4 MB cap). Either way the profile lands through the
  /// same import path as a picked file, on the OpenVPN
  /// list, with the same plain failure sentences.
  Future<void> _importOvpnLink(String link) async {
    if (!mounted) return;
    final payload = parseOvpnLink(link);
    if (payload == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).emberShellThatLinkIsNot),
        ),
      );
      return;
    }
    if (_pausedMode != null) _cancelPause();
    _bootstrap.cancel();
    final name = payload.name.isEmpty
        ? AppLocalizations.of(context).emberShellImportedProfile
        : payload.name;
    switch (payload) {
      case OvpnLinkText(:final text):
        setState(() {
          mode = 4;
          _tab = 1;
        });
        await importOpenVpnText(
          _openvpn,
          name,
          text,
          messenger: ScaffoldMessenger.of(context),
          l: AppLocalizations.of(context),
        );
      case OvpnLinkFetch(:final url):
        final text = await fetchOvpnProfileText(url);
        if (!mounted) return;
        if (text == null || !isOvpnProfileText(text)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context).emberShellCouldNotDownloadThat,
              ),
            ),
          );
          return;
        }
        setState(() {
          mode = 4;
          _tab = 1;
        });
        await importOpenVpnText(
          _openvpn,
          name,
          text,
          messenger: ScaffoldMessenger.of(context),
          l: AppLocalizations.of(context),
        );
    }
  }

  /// A qeli:// link opened from another app (build
  /// 2209): imports onto the Qeli list, never
  /// auto-connects; the engine gate still applies at
  /// connect time.
  Future<void> _importQeliLink(String link) async {
    if (!mounted) return;
    if (_pausedMode != null) _cancelPause();
    _bootstrap.cancel();
    setState(() {
      mode = 9;
      _tab = 1;
    });
    try {
      await _qeli.importText(link);
    } on FormatException catch (e) {
      if (mounted) {
        // L-2209-3: the fa rendering, like the toggle.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              localizeEngineMessage(AppLocalizations.of(context), e.message),
            ),
          ),
        );
      }
    }
  }

  Future<void> _importOpenVpnIntent(OvpnIntentFile file) async {
    if (!mounted) return;
    // Build 2095 (whole-app journey audit #5): an incoming
    // file never imports behind the lock page; it replays
    // after the unlock.
    if (_lockedNow) {
      _pendingOvpnFiles.add(file);
      return;
    }
    if (file.isError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizeEngineMessage(
              AppLocalizations.of(context),
              (ovpnIntakeErrorText(file.error!, AppLocalizations.of(context))),
            ),
          ),
        ),
      );
      return;
    }
    // Build 2205 (scan 49): a shared/opened file confirms
    // before import, like a deep link.
    if (!mounted) return;
    final fileConfirmed = await showEmberConfirm(
      context,
      title: AppLocalizations.of(context).emberImportThisFileTitle,
      message: AppLocalizations.of(context)
          .emberImportThisFileMessage(file.name),
      confirmLabel: AppLocalizations.of(context).importAction,
    );
    if (!fileConfirmed || !mounted) return;
    // Build 2102 (wg-ipv6-import-diagnosis.md, I1): the
    // intake is content-routed — a shared/opened WireGuard
    // .conf goes to the WireGuard importer, not the OpenVPN
    // one. Builds ≤2101 forwarded EVERY file here, so a
    // .conf shared from Telegram/Files landed on the
    // OpenVPN tab and failed with "Import failed". The gate
    // is the shared isWgConfText — the same rule the scan
    // intake (importScannedCode) routes by.
    if (isWgConfText(file.content)) {
      if (_pausedMode != null) _cancelPause();
      _bootstrap.cancel();
      setState(() {
        mode = 5;
        _tab = 1;
      });
      var base = file.name;
      final lower = base.toLowerCase();
      if (lower.endsWith('.conf') || lower.endsWith('.ovpn')) {
        base = base.substring(0, base.length - 5);
      }
      if (base.trim().isEmpty) base = 'WireGuard';
      await importWgConfText(context, _xray, file.content, suggestedName: base);
      return;
    }
    if (_pausedMode != null) _cancelPause();
    _bootstrap.cancel();
    setState(() {
      mode = 4;
      _tab = 1;
    });
    await importOpenVpnText(
      _openvpn,
      file.name,
      file.content,
      messenger: ScaffoldMessenger.of(context),
      l: AppLocalizations.of(context),
    );
  }

  /// A launcher-shortcut tap (build 2093): connect straight to
  /// the starred config it names. A stale shortcut (its profile
  /// is gone) republishes and does nothing — the tap never
  /// connects to the wrong profile. An already-connected target
  /// is a no-op; a live or in-flight V2Ray session switches
  /// through select() (a _toggleXray here would disconnect it);
  /// any other engine stops through the Xray connect's own
  /// stopOtherEngine hook, exactly as a manual V2Ray connect does.
  Future<void> _connectFromShortcut(String profileId) =>
      _serialized(() => _connectFromShortcutInner(profileId));

  Future<void> _connectFromShortcutInner(String profileId) async {
    if (!mounted) return;
    // Build 2095 (whole-app journey audit #5): a shortcut
    // tap never connects behind the lock page; it replays
    // after the unlock.
    if (_lockedNow) {
      _pendingShortcutIds.add(profileId);
      return;
    }
    Profile? target;
    for (final p in _xray.profiles) {
      if (p.id == profileId) {
        target = p;
        break;
      }
    }
    if (target == null) {
      unawaited(_xray.syncLauncherShortcuts());
      return;
    }
    // 2207 (N1): already on the shortcut target —
    // adopted Bridge included — is a no-op.
    if (_xray.sessionUp && _xray.sessionProfile?.id == profileId) {
      return;
    }
    if (_pausedMode != null) _cancelPause();
    _bootstrap.cancel();
    setState(() {
      mode = 1;
      _tab = 0;
    });
    _applyCadence();
    // 2207 (N1): a live session (adopted Bridge
    // included) switches through select(); falling
    // through to _toggleXray disconnected the Bridge
    // and never connected the shortcut target.
    if (_xraySessionLive) {
      _xray.select(target);
      return;
    }
    _xray.select(target);
    await _toggleXray(context);
  }

  void _armNetworkTracking() {
    _netSub = NetworkInfoService.changes.listen((id) {
      if (mounted) unawaited(_handleNetwork(id, initial: false));
    });
    // The V2Ray notification's Switch-server action (build
    // 2075, feature item 12).
    _rotateSub = NetworkInfoService.rotateRequests.listen((_) {
      if (mounted) unawaited(_notificationRotate());
    });
    // Build 2136 (item 1): stop-on-sleep — a screen-off
    // broadcast disconnects the running engine when the
    // owner opted in. Off (the default), the broadcast is
    // ignored and sleep behaviour is 2135's exactly.
    _screenOffSub = NetworkInfoService.screenOffRequests.listen((_) {
      if (!mounted) return;
      final running = _runningMode;
      if (_xray.settings.stopVpnOnSleep && running != null) {
        // Build 2190 (LC2-3): screen-off stop stands
        // down during a Lab run instead of cancelling it
        // or stopping the phase's test session.
        if (_xray.dpiLabRunActive) {
          _xray.diagnostics.add(
            'dpilab',
            'Screen-off stop stood down while the DPI '
                'Lab run is active.',
          );
          return;
        }
        // Build 2191 (SA-3): labStandDown, as the
        // budget tick — execution re-checks the run,
        // not only this enqueue gate.
        unawaited(
          _serialized(
            () => _disconnectMode(running, automatic: true, labStandDown: true),
          ),
        );
      }
    });
    // Round-2 (scan 28): plug-in/unplug during a battery
    // session ticks the sampler at once, so charging
    // seen mid-session taints the window even when both
    // edges are unplugged. The tick itself no-ops while
    // the report is off.
    _powerSub = NetworkInfoService.powerChanges.listen((_) {
      if (mounted && widget.settings.batteryReportEnabled) {
        unawaited(_batteryTick());
      }
    });
    // "Open with Ember" / share-to-Ember for an .ovpn file
    // (build 2085, audit F-H15).
    _ovpnFileSub = NetworkInfoService.openOvpnFiles.listen((file) {
      if (mounted) unawaited(_importOpenVpnIntent(file));
    });
    // A launcher-shortcut tap (build 2093): connect straight
    // to the starred config it names.
    _deepLinkSub = NetworkInfoService.deepLinks.listen((link) {
      if (mounted) unawaited(_importDeepLink(link));
    });
    _shortcutSub = NetworkInfoService.shortcutConnectRequests.listen((id) {
      if (mounted) unawaited(_connectFromShortcut(id));
    });
    // Build 2206 (rescan C3): no shell health timer —
    // the controller arms the 30-minute cadence only
    // while foregrounded AND subHealthEnabled
    // (_syncHousekeepingTimers). This unconditional
    // timer woke 48x a day to no-op.
    // Build 2125 (audit A25-29 / P-34): the budget/battery
    // timer is armed only while one of its two features
    // is on — both default OFF, and up to 2124 the 5 s
    // timer woke ~17k times a day for the process's whole
    // life doing two no-op checks. Settings changes
    // re-evaluate it.
    _syncBudgetTimer();
    widget.settings.addListener(_syncBudgetTimer);
    for (final l in _batteryListenables) {
      l.addListener(_onEngineNotifyBattery);
    }
    // Build 2095 (feature 5): sync the widget's lock
    // marker with the stored setting at every start.
    unawaited(AndroidCore.setWidgetLock(widget.settings.appLockEnabled));
    // Build 2190 (LC2-1): heal a stale native Lab marker
    // (process killed mid-run) — no run is active at
    // shell start, so the widget/QS/Resume gate lifts.
    unawaited(AndroidCore.setDpiLabRunning(false));
    unawaited(
      NetworkInfoService.current().then((id) {
        if (mounted) unawaited(_handleNetwork(id, initial: true));
      }),
    );
  }

  /// The unlock (build 2095, whole-app journey audit #5):
  /// actions that arrived behind the lock page replay
  /// here — build 2096 (audit L24) made them per-kind
  /// queues that ALL replay (shortcuts, then files, then
  /// deep links); a queued rotate runs when a V2Ray
  /// session is live; a queued auto-connect / pause-resume
  /// runs only when nothing was queued and nothing is
  /// running by then.
  void _onUnlocked() {
    setState(() => _unlocked = true);
    // Build 2096 (post-2095 audit L24): every queued
    // action replays, in arrival order per kind —
    // shortcuts first (the most explicit taps), then
    // .ovpn files, then deep links.
    final shortcuts = List.of(_pendingShortcutIds);
    _pendingShortcutIds.clear();
    final files = List.of(_pendingOvpnFiles);
    _pendingOvpnFiles.clear();
    final deepLinks = List.of(_pendingDeepLinks);
    _pendingDeepLinks.clear();
    final rotate = _pendingRotate;
    _pendingRotate = false;
    final autoConnect = _pendingAutoConnect;
    _pendingAutoConnect = false;
    final resumeMode = _pendingResumeMode;
    _pendingResumeMode = null;
    for (final id in shortcuts) {
      unawaited(_connectFromShortcut(id));
    }
    for (final file in files) {
      unawaited(_importOpenVpnIntent(file));
    }
    for (final link in deepLinks) {
      unawaited(_importDeepLink(link));
    }
    // Build 2096 (post-2095 audit M23): a queued rotate
    // replays only when no shortcut was queued — the
    // shortcut's connect decides the session; rotating
    // right after it would switch away from the server
    // the user just picked.
    // Build 2097 (post-2096 audit C-L4): queued .ovpn
    // files and deep links suppress the rotate the same
    // way — they are navigation actions too (an imported
    // config the user then connects), and build 2096
    // suppressed the rotate only for shortcuts, so a
    // queued import followed by a replayed rotate switched
    // the session away from what the user had just added.
    // Build 2098 (post-2097 audit L13): a queued intent
    // that the navigation actions below suppress is no
    // longer dropped SILENTLY — the suppression itself is
    // unchanged (the navigation action owns the tunnel
    // decision), but the user hears that something queued
    // behind the lock did not run.
    var skippedQueued = false;
    if (rotate && shortcuts.isEmpty && files.isEmpty && deepLinks.isEmpty) {
      unawaited(_notificationRotate());
    } else if (rotate) {
      skippedQueued = true;
    }
    // Build 2096 (audit M23): when a navigation action was
    // queued, IT owns the tunnel decision — build 2095
    // evaluated the any-engine check before the queued
    // shortcut had even started, so a pending resume /
    // auto-connect fired alongside it (two connects, the
    // second toggle-semantics one switching the first
    // straight back off).
    if (shortcuts.isNotEmpty || files.isNotEmpty || deepLinks.isNotEmpty) {
      if (resumeMode != null || autoConnect) skippedQueued = true;
      if (skippedQueued && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).emberShellAnActionQueuedBehind,
            ),
          ),
        );
      }
      return;
    }
    if (_anyEngineActive || _anyEngineConnecting || _chainRunning) return;
    if (resumeMode != null) {
      // Build 2097 (post-2096 audit C-L16): the queued
      // resume is an ensure-ON intent, re-evaluated when it
      // executes — not a bare toggle.
      unawaited(
        _serialized(() => _ensureModeOn(context, resumeMode, automatic: true)),
      );
    } else if (autoConnect) {
      unawaited(_autoConnect());
    }
  }

  /// Build 2097 (post-2096 audit C-L16): intent-carrying
  /// engine actions for the QUEUED paths. A queued entry
  /// used to execute a bare toggle with its guards evaluated
  /// at ENQUEUE time — by execution time the world had moved
  /// (the user connected the paused engine by hand during a
  /// long queue wait) and the "resume" toggle switched it
  /// straight back OFF; the pause's disconnect had the
  /// mirror-image flip. These re-evaluate the intent at
  /// execution: ensure-on no-ops when the mode is already
  /// up or coming up; ensure-off no-ops when it is already
  /// down.
  Future<void> _ensureModeOn(
    BuildContext context,
    int m, {
    bool automatic = false,
  }) async {
    // Build 2190 (LC-1): a scheduled resume (pause timer /
    // unlock replay) is automatic — during a Lab run it
    // defers like the pause timer does, re-arming the
    // pause strip, instead of connecting into the run or
    // cancelling it. A user Resume-now tap is not
    // automatic: its toggle cancels the run and connects.
    if (automatic && _xray.dpiLabRunActive) {
      _pausedMode = m;
      _resumeAt = DateTime.now().add(const Duration(seconds: 30));
      _pauseTimer?.cancel();
      _pauseTimer = Timer(const Duration(seconds: 30), _onPauseTimer);
      _syncPauseTicker(); // 2207 D1: foreground-only ticker
      if (mounted) setState(() {});
      return;
    }
    // Build 2190 (LC2-4): a user Resume-now gates FIRST —
    // during the real-check phase mode 1 reads connecting
    // (the phase's flag), and the active/connecting early
    // return below swallowed the resume while the pause
    // schedule was already cleared. Cancel the run
    // honestly and connect; a genuinely active engine
    // satisfies the resume as-is.
    if (!automatic && _xray.dpiLabRunActive) {
      final wasPhase = _xray.dpiLabPhaseOpen;
      await _xray.cancelDpiLabRunForUserAction();
      if ((m == 1 || m == 5) && wasPhase) {
        await _xray.connect();
        return;
      }
      if (_engineActive(m) || _engineConnecting(m)) return;
      if (!context.mounted) return; // build 2216, Low B4
      await _toggleForMode(context, m);
      return;
    }
    if (_engineActive(m) || _engineConnecting(m)) return;
    await _toggleForMode(context, m, automatic: automatic);
  }

  Future<void> _ensureModeOff(BuildContext context, int m) async {
    if (_engineActive(m)) {
      await _toggleForMode(context, m);
      return;
    }
    // Build 2098 (post-2097 audit L4): a mode that is only
    // CONNECTING must not be delegated to its toggle —
    // the Psiphon/Lantern/OpenVPN/Aether toggles are
    // running-only (`if (running) disconnect, else
    // connect`), so in the connecting window the "ensure
    // off" intent called connect() a second time instead
    // of cancelling the attempt. _disconnectMode performs
    // the per-mode stop, which cancels in-flight attempts
    // (and, for Mozilla, the bootstrap — build 2098 M17).
    if (_engineConnecting(m)) {
      await _disconnectMode(m);
    }
  }

  /// Disconnects the current engine and schedules its return.
  Future<void> _pauseConnection(BuildContext context, Duration d) async {
    final m = mode;
    setState(() {
      _pausedMode = m;
      _resumeAt = DateTime.now().add(d);
    });
    _pauseTimer?.cancel();
    _pauseTimer = Timer(d, _onPauseTimer);
    // Build 2092 (item 33): tick the countdown's own
    // listenable, not the whole shell. Build 2207
    // (rescan D1): foreground-only.
    _syncPauseTicker();
    // Build 2096 (post-2095 audit M24): the pause's
    // disconnect joins the serialization queue like every
    // other engine action. Build 2097 (C-L16): as an
    // ensure-OFF intent, re-evaluated at execution.
    await _serialized(() => _ensureModeOff(context, m));
  }

  void _onPauseTimer() {
    // Build 2190: a scheduled pause-resume is a
    // self-connect — it defers while a DPI Lab run is
    // active instead of landing in the middle of it.
    if (_xray.dpiLabRunActive) {
      // Build 2190 (LC-7): the countdown follows the
      // deferral instead of sitting at 0:00 for the run.
      _resumeAt = DateTime.now().add(const Duration(seconds: 30));
      _pauseTimer = Timer(const Duration(seconds: 30), _onPauseTimer);
      return;
    }
    _pauseTicker?.cancel();
    _pauseTicker = null;
    final m = _pausedMode;
    _pausedMode = null;
    _resumeAt = null;
    if (!mounted || m == null) return;
    setState(() {});
    // The user resumed by hand meanwhile, or connected
    // something else: the pause's job is done either way —
    // never toggle an engine that is already up.
    if (_anyEngineActive || _anyEngineConnecting) return;
    // Build 2095 (whole-app journey audit #5): a scheduled
    // resume never connects behind the lock page either.
    if (_lockedNow) {
      _pendingResumeMode = m;
      return;
    }
    // Build 2096 (post-2095 audit M24): serialized, like
    // every other engine action. Build 2097 (C-L16): as an
    // ensure-ON intent — the guards above ran at enqueue
    // time; the intent re-checks at execution, so a manual
    // reconnect during the queue wait is never toggled off.
    unawaited(_serialized(() => _ensureModeOn(context, m, automatic: true)));
  }

  /// Resume now: cancel the schedule and reconnect at once.
  void _resumePause(BuildContext context) {
    final m = _pausedMode;
    if (m == null) return;
    _pauseTimer?.cancel();
    _pauseTimer = null;
    _pauseTicker?.cancel();
    _pauseTicker = null;
    setState(() {
      _pausedMode = null;
      _resumeAt = null;
    });
    // Build 2190 (LC-1): during a Lab run the connecting
    // engine may be the Lab's own phase — a user Resume
    // must not be swallowed by it; the serialized
    // ensure-ON gates on the run (cancel + connect) and
    // re-evaluates the engine state at execution.
    if ((_anyEngineActive || _anyEngineConnecting) && !_xray.dpiLabRunActive) {
      return;
    }
    // Build 2096 (post-2095 audit M24): serialized, like
    // every other engine action. Build 2097 (C-L16):
    // ensure-ON intent, re-evaluated at execution.
    unawaited(_serialized(() => _ensureModeOn(context, m)));
  }

  /// Cancel the schedule; the engine stays off.
  void _cancelPause() {
    _pauseTimer?.cancel();
    _pauseTimer = null;
    _pauseTicker?.cancel();
    _pauseTicker = null;
    if (mounted) {
      setState(() {
        _pausedMode = null;
        _resumeAt = null;
      });
    } else {
      _pausedMode = null;
      _resumeAt = null;
    }
  }

  String get _pauseCountdown {
    final at = _resumeAt;
    if (at == null) return '';
    final left = at.difference(DateTime.now());
    if (left.isNegative) return '0:00';
    final mm = left.inMinutes;
    final ss = (left.inSeconds % 60).toString().padLeft(2, '0');
    // Build 2074 (audit item 27): Latin digits, like every
    // other displayed number.
    return latDigits('$mm:$ss');
  }

  /// The strip above the bottom bar (build 2033): a Pause
  /// button while the current engine is connected; the
  /// countdown with Resume/Cancel while a pause is pending
  /// for the mode on screen.
  Widget _pauseStrip(BuildContext context, {required bool engineOn}) {
    if (_pausedMode != null) {
      if (_pausedMode != mode) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.pause_circle_rounded,
              size: 17,
              color: Ember.orange,
            ),
            const SizedBox(width: 6),
            // Build 2058 (audit §5 Shell/Home): the strip was a
            // non-wrapping Row — "Paused · resumes in 59:59" +
            // two buttons overflowed a 360 px phone. The label
            // flexes and ellipsises; the actions stay put.
            Flexible(
              // Build 2092 (item 33): only this Text rebuilds
              // on the 1 s tick.
              child: ValueListenableBuilder<int>(
                valueListenable: _pauseTick,
                builder: (context, _, _) => Text(
                  localizeEngineMessage(
                    AppLocalizations.of(context),
                    (AppLocalizations.of(
                      context,
                    ).emberShellPausedResumesIn((_pauseCountdown).toString())),
                  ),
                  style: Ember.caption.copyWith(color: Ember.text),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
            ),
            const SizedBox(width: 10),
            TextButton(
              onPressed: () => _resumePause(context),
              child: Text(AppLocalizations.of(context).emberShellResumeNow),
            ),
            TextButton(
              onPressed: _cancelPause,
              child: Text(AppLocalizations.of(context).emberShellCancel),
            ),
          ],
        ),
      );
    }
    if (!engineOn) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: () => unawaited(_pickPauseDuration(context)),
          icon: const Icon(Icons.pause_rounded, size: 16),
          label: Text(AppLocalizations.of(context).emberShellPause),
        ),
      ),
    );
  }

  Future<void> _pickPauseDuration(BuildContext context) async {
    final d = await showModalBottomSheet<Duration>(
      context: context,
      backgroundColor: Ember.surface,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Build 2058 (audit §5 Shell/Home): the sheet was a
            // bare stock list — now a titled Ember sheet with
            // the orange pause mark on every duration row.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.pause_rounded,
                    size: 17,
                    color: Ember.orange,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppLocalizations.of(context).emberShellPauseConnection,
                    style: Ember.heading,
                  ),
                ],
              ),
            ),
            for (final (label, dur) in [
              (
                AppLocalizations.of(context).emberShellPauseFor5Minutes,
                const Duration(minutes: 5),
              ),
              (
                AppLocalizations.of(context).emberShellPauseFor15Minutes,
                const Duration(minutes: 15),
              ),
              (
                AppLocalizations.of(context).emberShellPauseFor30Minutes,
                const Duration(minutes: 30),
              ),
              (
                AppLocalizations.of(context).emberShellPauseFor1Hour,
                const Duration(hours: 1),
              ),
            ])
              ListTile(
                leading: const Icon(
                  Icons.pause_rounded,
                  size: 18,
                  color: Ember.orange,
                ),
                title: Text(
                  localizeEngineMessage(AppLocalizations.of(context), (label)),
                  style: Ember.body,
                ),
                onTap: () => Navigator.of(sheetContext).pop(dur),
              ),
          ],
        ),
      ),
    );
    if (d == null || !context.mounted) return;
    await _pauseConnection(context, d);
  }

  /// The map actors for the current mode, derived only from real
  /// data: a chosen location, profile remarks, or a through-tunnel
  /// exit lookup. Null selection = no pin, no arc.
  ({Set<String> pins, String? selected, bool connected, String? badge})
  _actors() {
    final home = (
      pins: <String>{},
      selected: null,
      connected: false,
      badge: null,
    );
    switch (mode) {
      case 0:
        final status = core.status;
        final on = status?.state.phase == Phase.running;
        final exit = status?.exit;
        final proxy = status?.proxy;
        final code = on && exit != null && exit.countryCode.isNotEmpty
            ? exit.countryCode
            : proxy?.countryCode;
        if (code == null || code.isEmpty) return home;
        final country = on && exit != null && exit.countryName.isNotEmpty
            ? exit.countryName
            : proxy?.countryName ?? '';
        final city = on && exit != null && exit.city.isNotEmpty
            ? exit.city
            : proxy?.cityName ?? '';
        final badge = country.isEmpty
            ? null
            : (city.isEmpty ? country : '$country • $city').toUpperCase();
        return (pins: <String>{}, selected: code, connected: on, badge: badge);
      case 1:
        final pins = <String>{};
        for (final profile in _xray.profiles) {
          final code = profileDisplayCountryCode(profile);
          if (code != null) pins.add(code);
        }
        final on = _xray.sessionUp; // 2207 N1: adopted Bridge arc too
        final exitCode = on ? _xray.exitInfo?.countryCode : null;
        if (exitCode != null && exitCode.isNotEmpty) pins.add(exitCode);
        final selected = _xray.selected == null
            ? null
            : profileDisplayCountryCode(_xray.selected!);
        final active =
            selected ??
            (exitCode != null && exitCode.isNotEmpty ? exitCode : null);
        final badge = on && _xray.exitInfo != null
            ? _xray.exitInfo!.displayName.toUpperCase()
            : null;
        return (pins: pins, selected: active, connected: on, badge: badge);
      case 2:
        final state = _psiphon.state;
        final code = state.connected && state.region.isNotEmpty
            ? state.region
            : (_psiphon.settings.region.isNotEmpty
                  ? _psiphon.settings.region
                  : null);
        return (
          pins: <String>{},
          selected: code,
          connected: state.connected,
          badge: code == null
              ? null
              : AppLocalizations.of(
                  context,
                ).emberShellExit((regionName(code).toUpperCase()).toString()),
        );
      case 3:
        final state = _lantern.state;
        final code = state.connected && state.exitCode.isNotEmpty
            ? state.exitCode
            : null;
        final badge = !state.connected || state.exitLine.isEmpty
            ? null
            : AppLocalizations.of(context)
                  .emberShellExit2((state.exitLine.toUpperCase()).toString());
        return (
          pins: <String>{},
          selected: code,
          connected: state.connected,
          badge: badge,
        );
      case 4:
        final state = _openvpn.state;
        // Build 2028: imported profiles carry no country —
        // the pin is the exit's code once connected, nothing
        // before (the bundled TunnelBear list that supplied a
        // per-profile code is gone).
        final code = state.connected && state.exitCode.isNotEmpty
            ? state.exitCode
            : null;
        final badge = !state.connected || state.exitCountry.isEmpty
            ? null
            : AppLocalizations.of(
                context,
              ).emberShellExit2((state.exitCountry.toUpperCase()).toString());
        return (
          pins: <String>{},
          selected: code,
          connected: state.connected,
          badge: badge,
        );
      case 5:
        // WireGuard: V2Ray's actors, narrowed to the section —
        // pins from WG profiles' remarks, the badge from the
        // live exit lookup.
        final pins = <String>{};
        for (final profile in _xray.profiles) {
          if (profile.protocol != Protocol.wireguard) continue;
          final code = profileDisplayCountryCode(profile);
          if (code != null) pins.add(code);
        }
        final on = _xray.sessionUp; // 2207 N1
        final exitCode = on ? _xray.exitInfo?.countryCode : null;
        if (exitCode != null && exitCode.isNotEmpty) pins.add(exitCode);
        final sel = _xray.selected;
        final selected = (sel != null && sel.protocol == Protocol.wireguard)
            ? profileDisplayCountryCode(sel)
            : (exitCode != null && exitCode.isNotEmpty ? exitCode : null);
        final badge = on && _xray.exitInfo != null
            ? _xray.exitInfo!.displayName.toUpperCase()
            : null;
        return (pins: pins, selected: selected, connected: on, badge: badge);
      case 6:
      case 7:
        // WARP / MASQUE: the pin is the trace's country once
        // the engine is connected and a trace has answered.
        final c = mode == 6 ? _warp : _masque;
        final t = c.exitTrace;
        final loc = (t?['loc'] ?? '').toUpperCase();
        final code = c.connected && loc.length == 2 ? loc : null;
        final badge = code == null
            ? null
            : AppLocalizations.of(context).emberShellExit2(
                ((t?['ip'] ?? '').isEmpty ? code : '${t!['ip']} • $code')
                    .toString(),
              );
        return (
          pins: <String>{},
          selected: code,
          connected: c.connected,
          badge: badge,
        );
      case 8:
        // Build 2156: the pin is the SDK device's own exit
        // readback once connected (the Lantern shape).
        final state = _ur.state;
        final code = state.connected && state.exitCode.isNotEmpty
            ? state.exitCode
            : null;
        final badge = !state.connected || state.exitLine.isEmpty
            ? null
            : AppLocalizations.of(context)
                  .emberShellExit2((state.exitLine.toUpperCase()).toString());
        return (
          pins: <String>{},
          selected: code,
          connected: state.connected,
          badge: badge,
        );
      case 9:
        // Build 2209: the pin is the proven exit's country
        // (the Lantern shape); no pin before proof.
        final state = _qeli.state;
        final code = state.connected && state.exitCountry.length == 2
            ? state.exitCountry
            : null;
        final badge = !state.connected || state.exitLine.isEmpty
            ? null
            : AppLocalizations.of(context)
                  .emberShellExit2((state.exitLine.toUpperCase()).toString());
        return (
          pins: <String>{},
          selected: code,
          connected: state.connected,
          badge: badge,
        );
    }
    return home;
  }

  /// The bottom bar's model for the current engine: the power
  /// state, the state word, up to four telemetry cells (real
  /// backend values only; "—" where an engine has none), and the
  /// latency/engine micro-line.
  /// Build 2092 (item 33): the engine controller the actors
  /// layer reads for the current mode (see _actors).
  Listenable get _actorsListenable => switch (mode) {
    0 => core,
    1 || 5 => _xray,
    2 => _psiphon,
    3 => _lantern,
    4 => _openvpn,
    6 => _warp,
    // Build 2156: URnetwork gets its own listenable — the
    // wildcard below means MASQUE and must not swallow it.
    8 => _ur,
    9 => _qeli,
    _ => _masque,
  };

  ({
    bool on,
    bool busy,
    String stateWord,
    List<({String label, String value})> cells,
    String microLine,
    VoidCallback onToggle,
  })
  _barModel(BuildContext context) {
    // Build 2095 (whole-app journey audit #28): the
    // public-IP privacy switch gates every EXIT IP cell
    // below — the Ember shell used to ignore it (only the
    // stock overview page honoured it).
    final showIp = widget.settings.showPublicIp;
    switch (mode) {
      case 0:
        final status = core.status;
        final phase = status?.state.phase ?? Phase.off;
        final on = phase == Phase.running;
        final busy = _mozBusy || phase == Phase.starting;
        // Build 2087 (analysis A3): with no network at all the
        // word says so — the one state where 'Connected' is
        // flatly false, and the legacy shell's immediate
        // message. Test failures with a network present keep
        // the settled phase word (build 2057, audit F-H10);
        // the bar makes no latency claim until a test passes.
        final noNet = on && (status?.noNetwork ?? false);
        // Build 2116 (audit AB-02): the word keys on the
        // confirmation, not the phase alone — a running
        // session no test has confirmed is "Connecting…"
        // inside its confirmation window (the core's own
        // model: confirmedBy) and "Connected — not
        // answering" past it, instead of a bare "Connected"
        // a rotted session kept forever.
        final proxy = status?.proxy;
        final traffic = status?.traffic;
        final cityCountry = proxy == null
            ? ''
            : [
                if (proxy.cityName.isNotEmpty) proxy.cityName,
                if (proxy.countryName.isNotEmpty) proxy.countryName,
              ].join(' • ');
        final exitIp = status?.exit?.ipv4.isNotEmpty == true
            ? status!.exit!.ipv4
            : (status?.lastTest?.exitIpv4 ?? '');
        final test = status?.lastTest;
        final confirmed = on && (status?.confirmedBy(core.lastTest) ?? false);
        return (
          on: on,
          busy: busy,
          stateWord: noNet
              ? AppLocalizations.of(context).emberShellNoInternetConnection
              : on && !confirmed && core.runningUnconfirmed
              ? AppLocalizations.of(context).emberShellConnectedNotAnswering
              : on && !confirmed
              ? AppLocalizations.of(context).emberShellConnecting
              : on
              ? AppLocalizations.of(context).emberHomeConnected
              : busy
              ? AppLocalizations.of(context).emberShellConnecting
              : AppLocalizations.of(context).emberShellNotConnected,
          cells: [
            // Build 2095 (whole-app journey audit #10):
            // LOCATION and EXIT IP are gated on `on` like
            // UP/DOWN — after a disconnect they used to keep
            // presenting the chosen location and the last
            // test's exit IP as current facts.
            (
              label: AppLocalizations.of(context).emberShellLocation,
              value: on && cityCountry.isNotEmpty ? cityCountry : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellExitIp,
              value: on && showIp && exitIp.isNotEmpty ? exitIp : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellUp,
              value: on && traffic != null ? fmtRate(traffic.upRate) : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellDown,
              value: on && traffic != null ? fmtRate(traffic.downRate) : '—',
            ),
          ],
          microLine: on && test != null && test.ok && test.responseMs > 0
              ? AppLocalizations.of(context).emberShellLatencyMsMozilla(
                  (latDigits(test.responseMs)).toString(),
                )
              : 'MOZILLA',
          onToggle: () => unawaited(_powerToggle(context, mode)),
        );
      case 1:
        // Build 2092 (UI audit item 5): a standalone EmberWarp
        // session is not a V2Ray session — this bar stays dark
        // for it, and the config cell names the SESSION's
        // profile (sessionProfile), not the current selection.
        // 2207 (N1): sessionUp — an adopted Bridge bar
        // reads Connected/DISCONNECT, never Not
        // connected/CONNECT over its live TUN.
        final on = _xray.sessionUp && !_xray.warpSession;
        final p = _xray.sessionProfile ?? _xray.selected;
        final exit = _xray.exitInfo;
        final proto = p?.protocol.label;
        // Build 2119 (audit F-02): the bar consumes
        // XrayState.verified at last. A plain-Xray session
        // proven in this process reads "Connected"; one
        // adopted after an app restart reads the honest
        // "Connected — not answering" until the adoption
        // proof passes (the 2116 Mozilla word).
        // 2205r6 (F-1): the shared proof predicate — a
        // WireGuard session (this bar can carry one)
        // proves by verified / R3-3 liveness, never by
        // the protocol on running alone; Concord-dialed
        // WireGuard by the data proof only.
        final proven = xraySessionProven(_xray);
        return (
          on: on,
          busy: _xray.connecting,
          stateWord: on
              ? (proven
                    ? AppLocalizations.of(context).emberHomeConnected
                    : _xray.connecting
                    ? AppLocalizations.of(context).emberShellConnecting
                    : AppLocalizations.of(context)
                          .emberShellConnectedNotAnswering)
              : _xray.connecting
              ? AppLocalizations.of(context).emberShellConnecting
              : AppLocalizations.of(context).emberShellNotConnected,
          cells: [
            // Build 2027: a running core whose config is no
            // longer in the list (see the V2Ray home card)
            // reads "Running", never a contradictory "—"
            // beside a connected engine.
            (
              label: AppLocalizations.of(context).emberShellActiveConfig,
              value:
                  p?.displayName ??
                  (on ? AppLocalizations.of(context).emberLabelRunning : '—'),
            ),
            (
              label: AppLocalizations.of(context).emberShellExitIp,
              value: on && showIp && exit != null && exit.ip.isNotEmpty
                  ? exit.ip
                  : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellUp,
              value: on ? fmtRate(_xray.upRate) : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellDown,
              value: on ? fmtRate(_xray.downRate) : '—',
            ),
          ],
          // Build 2095 (whole-app journey audit #11): the
          // number is the profile's last delay-TEST result,
          // possibly hours old — it is labelled as what it
          // is, not as the live session's latency.
          // Build 2205 (Concord audit): the bar names the
          // dialer — a Concord-dialed session read as a
          // plain V2Ray session.
          microLine:
              (on && p != null && p.delayMs >= 0
                  ? AppLocalizations.of(context).emberShellLastTestMs(
                      (latDigits(p.delayMs)).toString(),
                      (proto!.toUpperCase()).toString(),
                    )
                  : (proto?.toUpperCase() ?? 'V2RAY')) +
              (_xray.sessionSidecarKind == 'concord' ? ' • CONCORD' : ''),
          onToggle: () => unawaited(_powerToggle(context, mode)),
        );
      case 2:
        final state = _psiphon.state;
        final on = state.connected;
        final busy = _psiphon.connecting || (state.running && !on);
        return (
          on: on,
          busy: busy,
          // Round-2 (scan 25): proven Psiphon reads
          // Connected, matching header/About — the bar
          // used to say 'not proven' for the whole session.
          stateWord: on && _psiphon.trafficProven
              ? AppLocalizations.of(context).emberShellConnectedViaPsiphon
              : on
              ? AppLocalizations.of(context).emberShellTunnelUpNotProven
              : busy
              ? AppLocalizations.of(context).emberShellConnecting
              : AppLocalizations.of(context).emberShellNotConnected,
          cells: [
            // Build 2095 (whole-app journey audit #12): EXIT
            // REGION is where the core actually landed
            // (state.region), shown only while connected —
            // it used to present the REQUESTED region (or
            // "Automatic") as fact even while disconnected.
            // UP/DOWN gate on `connected`, not `running`.
            (
              label: AppLocalizations.of(context).emberShellExitRegion,
              value: on && state.region.isNotEmpty
                  ? regionName(state.region)
                  : '—',
            ),
            (
              label: AppLocalizations.of(context).emberHomeSession,
              value: state.running && state.sinceMs > 0
                  ? fmtDuration(
                      DateTime.now().difference(
                        DateTime.fromMillisecondsSinceEpoch(state.sinceMs),
                      ),
                    )
                  : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellUp,
              value: on ? fmtRate(_psiphon.upRate) : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellDown,
              value: on ? fmtRate(_psiphon.downRate) : '—',
            ),
          ],
          microLine: 'PSIPHON',
          onToggle: () => unawaited(_powerToggle(context, mode)),
        );
      case 3:
        final state = _lantern.state;
        final on = state.connected;
        final busy =
            _lantern.connecting ||
            (state.running && !on) ||
            (state.coreRunning && !on);
        return (
          on: on,
          busy: busy,
          stateWord: on && state.proven
              ? AppLocalizations.of(context).emberShellConnectedViaLantern
              : on
              ? AppLocalizations.of(context).emberShellTunnelUpNotProven
              : busy
              ? AppLocalizations.of(context).emberShellConnecting
              : AppLocalizations.of(context).emberShellNotConnected,
          cells: [
            (
              label: AppLocalizations.of(context).emberLabelExit,
              value: state.exitLine.isEmpty ? '—' : state.exitLine,
            ),
            (
              label: AppLocalizations.of(context).emberShellServers,
              value: state.servers >= 0 ? latDigits(state.servers) : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellUp,
              value: state.running ? fmtRate(_lantern.upRate) : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellDown,
              value: state.running ? fmtRate(_lantern.downRate) : '—',
            ),
          ],
          microLine: 'LANTERN',
          onToggle: () => unawaited(_powerToggle(context, mode)),
        );
      case 4:
        final state = _openvpn.state;
        final on = state.connected;
        final busy = _openvpn.connecting || (state.running && !on);
        final p = _openvpn.selected;
        return (
          on: on,
          busy: busy,
          stateWord: on && state.phase == 'connected'
              ? AppLocalizations.of(context).emberShellConnectedViaOpenvpn
              : on
              ? AppLocalizations.of(context).emberShellTunnelUpNotProven
              : busy
              ? AppLocalizations.of(context).emberShellConnecting
              : AppLocalizations.of(context).emberShellNotConnected,
          cells: [
            (
              label: AppLocalizations.of(context).emberShellProfile,
              value: p?.name ?? '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellExitIp,
              value: on && showIp && state.exitIp.isNotEmpty
                  ? state.exitIp
                  : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellUp,
              value: state.running ? fmtRate(_openvpn.upRate) : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellDown,
              value: state.running ? fmtRate(_openvpn.downRate) : '—',
            ),
          ],
          microLine: 'OPENVPN',
          onToggle: () => unawaited(_powerToggle(context, mode)),
        );
      case 5:
        // Build 2092 (item 5): same session-truth as case 1 —
        // the CONFIG cell reads the session's profile, and a
        // standalone EmberWarp session lights nothing here.
        final on = _xray.sessionUp && !_xray.warpSession; // 2207 N1
        final p = _xray.sessionProfile ?? _xray.selected;
        final wg = p != null && p.protocol == Protocol.wireguard ? p : null;
        final exit = _xray.exitInfo;
        // Build 2119 (audit F-02): same verified
        // consumption as the V2Ray bar — a session adopted
        // unproven in this process does not read bare
        // "Connected" here either. 2205r6 (F-1): the
        // shared proof predicate — plain WireGuard proves
        // by verified / R3-3 liveness (handshake age,
        // verified exit, counter bar), never by running
        // alone; Concord-dialed WireGuard by the data
        // proof only.
        final proven = xraySessionProven(_xray);
        return (
          on: on,
          busy: _xray.connecting,
          stateWord: on
              ? (proven
                    ? AppLocalizations.of(context).emberHomeConnected
                    : _xray.connecting
                    ? AppLocalizations.of(context).emberShellConnecting
                    : AppLocalizations.of(context)
                          .emberShellConnectedNotAnswering)
              : _xray.connecting
              ? AppLocalizations.of(context).emberShellConnecting
              : AppLocalizations.of(context).emberShellNotConnected,
          cells: [
            (
              label: AppLocalizations.of(context).emberLabelConfig,
              value:
                  wg?.displayName ??
                  (on ? AppLocalizations.of(context).emberLabelRunning : '—'),
            ),
            (
              label: AppLocalizations.of(context).emberShellExitIp,
              value: on && showIp && exit != null && exit.ip.isNotEmpty
                  ? exit.ip
                  : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellUp,
              value: on ? fmtRate(_xray.upRate) : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellDown,
              value: on ? fmtRate(_xray.downRate) : '—',
            ),
          ],
          microLine: 'WIREGUARD',
          onToggle: () => unawaited(_powerToggle(context, mode)),
        );
      case 6:
      case 7:
        final c = mode == 6 ? _warp : _masque;
        final state = c.state;
        final on = c.connected;
        final busy = c.connecting || (state.running && !on);
        final t = c.exitTrace;
        return (
          on: on,
          busy: busy,
          stateWord: on && _trafficProven(mode)
              ? AppLocalizations.of(context).emberShellConnectedVia(
                  (mode == 6 ? 'WARP' : 'MASQUE').toString(),
                )
              : on
              ? AppLocalizations.of(context).emberShellTunnelUpNotProven
              : busy
              ? (state.stageLabel.isNotEmpty
                    ? aetherStageLabel(AppLocalizations.of(context), state)
                    : AppLocalizations.of(context).emberShellConnecting)
              : AppLocalizations.of(context).emberShellNotConnected,
          cells: [
            (
              label: AppLocalizations.of(context).emberLabelEndpoint,
              value: state.server.isEmpty ? '—' : state.server,
            ),
            (
              label: AppLocalizations.of(context).emberShellExitIp,
              // Build 2115: a session the data proof carried
              // but no trace ever verified says so, instead of
              // the bare dash that used to mean "not connected"
              // after a teardown.
              value: on && showIp && t != null && (t['ip'] ?? '').isNotEmpty
                  ? t['ip']!
                  : on && c.exitUnverified
                  ? AppLocalizations.of(context).emberLabelUnverified
                  : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellUp,
              value: c.tunRunning ? fmtRate(c.upRate) : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellDown,
              value: c.tunRunning ? fmtRate(c.downRate) : '—',
            ),
          ],
          microLine: mode == 6
              ? 'WARP'
              : AppLocalizations.of(context).emberShellMasque(
                  (c.options.protocol.toUpperCase()).toString(),
                ),
          onToggle: () => unawaited(_powerToggle(context, mode)),
        );
      case 8:
        // Build 2156: the URnetwork bar — the Lantern
        // shape, with the session's location in place of
        // a server count.
        final state = _ur.state;
        final on = state.connected;
        final busy = _ur.connecting || (state.running && !on);
        return (
          on: on,
          busy: busy,
          stateWord: on && _ur.trafficProven
              ? AppLocalizations.of(context).emberShellConnectedViaUrnetwork
              : on
              ? AppLocalizations.of(context).emberShellTunnelUpNotProven
              : busy
              ? AppLocalizations.of(context).emberShellConnecting
              : AppLocalizations.of(context).emberShellNotConnected,
          cells: [
            (
              label: AppLocalizations.of(context).emberLabelExit,
              value: state.exitLine.isEmpty ? '—' : state.exitLine,
            ),
            (
              label: AppLocalizations.of(context).emberShellLocation,
              value: state.reqName.isNotEmpty
                  ? state.reqName
                  : AppLocalizations.of(context).emberShellBestAvailable,
            ),
            (
              label: AppLocalizations.of(context).emberShellUp,
              value: state.running ? fmtRate(_ur.upRate) : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellDown,
              value: state.running ? fmtRate(_ur.downRate) : '—',
            ),
          ],
          microLine: 'URNETWORK',
          onToggle: () => unawaited(_powerToggle(context, mode)),
        );
      case 9:
        // Build 2209: the Qeli bar — Connected only when
        // proven; an up-but-unproven tunnel says so.
        final state = _qeli.state;
        final on = state.connected;
        final busy = _qeli.connecting || (state.heldOrRunning && !on);
        return (
          on: on,
          busy: busy,
          stateWord: on
              ? AppLocalizations.of(context)
                    .emberShellConnectedVia(('Qeli').toString())
              : state.killSwitchHeld
              ? AppLocalizations.of(context).qeliKillSwitchHolding
              : busy
              ? (state.phase == 'unproven'
                    ? AppLocalizations.of(context).emberShellTunnelUpNotProven
                    : AppLocalizations.of(context).emberShellConnecting)
              : AppLocalizations.of(context).emberShellNotConnected,
          cells: [
            (
              label: AppLocalizations.of(context).emberLabelExit,
              value: state.exitLine.isEmpty ? '—' : state.exitLine,
            ),
            (
              label: AppLocalizations.of(context).emberLabelEndpoint,
              value: _qeli.selected?.summary.endpoint ?? '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellUp,
              value: state.running ? fmtRate(_qeli.upRate) : '—',
            ),
            (
              label: AppLocalizations.of(context).emberShellDown,
              value: state.running ? fmtRate(_qeli.downRate) : '—',
            ),
          ],
          microLine: 'QELI',
          onToggle: () => unawaited(_powerToggle(context, mode)),
        );
    }
    throw StateError(
      AppLocalizations.of(context).emberShellUnknownMode((mode).toString()),
    );
  }

  // --------------------------------------------------------------- build

  /// Engine names by mode index (the rail's set, build 2075).
  static const _engineNames = [
    'Mozilla',
    'V2Ray',
    'Psiphon',
    'Lantern',
    'OpenVPN',
    'WireGuard',
    'WARP',
    'MASQUE',
    // Build 2156: the URnetwork engine joins the board.
    'URnetwork',
    // Build 2209: Qeli (mode 9) — shown only while its
    // Settings switch is on (see _visibleHomeEngineOrder).
    'Qeli',
  ];

  /// The samples' engine order for the Home switcher
  /// (pro3 line / pro5 chip row), MASQUE last until build
  /// 2156 appended URnetwork after it.
  static const _homeEngineOrder = [1, 0, 3, 5, 6, 2, 4, 7, 8, 9];

  /// Build 2209: Qeli's chip exists only while the engine
  /// is switched on in Settings (default OFF) — or while a
  /// Qeli session is live, so a running tunnel never loses
  /// its way back. Every other engine is always shown.
  List<int> get _visibleHomeEngineOrder => [
    for (final m in _homeEngineOrder)
      if (m != 9 ||
          mode == 9 ||
          _xray.settings.qeliEnabled ||
          // M-2209-2: the chip stays while the kill
          // switch holds, switch off or not — the way
          // back to release the TUN never vanishes.
          _qeli.state.heldOrRunning ||
          _qeli.connecting)
        m,
  ];

  /// Home fidelity round R1 (owner order 2026-11-23, restated
  /// 20:17 — functionality preserved, appearance rebuilt 0–100
  /// to the approved samples): on the Home tab the brand panel
  /// and the nine-chip rail LEAVE the header. The pro3/pro5
  /// header is only the tracked EMBER wordmark with its orange
  /// dot and, at the right, the protection state in tracked
  /// micro-caps. Engine switching moves to the switcher above
  /// the control bar (see _homeEngineSwitcher), wired to the
  /// same _chipTap as the rail; the rail itself is untouched
  /// on every other tab.
  Widget _homeHeader({bool backToHome = false}) {
    // Build 2195 (L5): PROTECTED only when traffic is
    // proven; a running-but-unproven session reads NOT
    // ANSWERING (the bar's word), a connecting one
    // CONNECTING — never a protection claim the bar denies.
    final running = _runningMode;
    final protectedNow = running != null && _trafficProven(running);
    final headerWord = protectedNow
        ? AppLocalizations.of(context).emberShellProtected
        : running != null
        ? (_engineConnecting(running) && !_engineActive(running)
              ? AppLocalizations.of(context).emberShellConnecting
              : AppLocalizations.of(context).emberShellNotProven)
        : AppLocalizations.of(context).emberShellNotProtected;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          // Build 2148 (owner order 2026-11-24 — supersedes
          // 2147's #23 chip row and the build-2092 rail
          // constraint): on every non-Home tab the header
          // leads with a BACK control returning to the main
          // (Home) page. Engine choice lives on Home only;
          // no engine selector rides the other pages. The
          // control is a labelled pill (arrow + BACK in the
          // header's own tracked-orange label), 48 dp tall,
          // so the way back reads at a glance. Home itself
          // (backToHome false) is byte-for-byte the R1
          // header, unchanged.
          if (backToHome) ...[
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => setState(() => _tab = 0),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 15,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.arrow_back_rounded,
                        size: 18,
                        color: Ember.orange,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppLocalizations.of(context).emberShellBack,
                        style: Ember.microLabelOrange,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Text(
            AppLocalizations.of(context).emberShellEmber,
            style: TextStyle(
              fontSize: Ember.fontDisplay,
              fontWeight: FontWeight.w300,
              letterSpacing: 6,
              color: Ember.text,
            ),
          ),
          const SizedBox(width: 5),
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: Ember.orange,
              shape: BoxShape.circle,
            ),
          ),
          const Spacer(),
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: protectedNow
                  ? const Color(0xFF3DDC84)
                  : running != null
                  ? Ember.amber
                  : const Color(0xFF6E6E73),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                localizeEngineMessage(
                  AppLocalizations.of(context),
                  (headerWord),
                ),
                style: Ember.microLabel,
              ),
              // Fidelity repair (post-batch-3, widget_test):
              // R1's header recomposition retired the legacy
              // header wholesale, and with it the Mozilla
              // home's one-tap Account route (the old header's
              // mode-0 Account pill) — a dropped navigation
              // contract, flagged as a concern in the R1
              // record, not an approved removal: in Mozilla
              // mode the account IS the home's subject (the
              // pro6-mozilla sample is an account surface),
              // and the Accounts tab otherwise takes a detour
              // through Servers. The route returns in the new
              // language: a quiet tracked 'Account' text action
              // under the status word, Mozilla mode only, the
              // same tab jump the pill made.
              if (mode == 0)
                InkWell(
                  onTap: () => setState(() => _tab = 2),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    // Build 2209 (visual lane): the tap
                    // target was 57x20 dp; the padding is
                    // part of the InkWell, the word and
                    // its place are unchanged.
                    padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
                    child: Text(
                      AppLocalizations.of(context).emberShellAccount,
                      style: Ember.microLabelOrange,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// The Home tab's engine switcher (R1), sitting directly
  /// above the control bar where the samples put it. Connected:
  /// pro3's single quiet text line — the engine names separated
  /// by middle dots, the current engine in orange. Disconnected:
  /// two rows of filled chips — the current engine wears the
  /// orange rim and text. Every entry taps the rail's own
  /// _chipTap, so arbitration and cadence are unchanged.
  /// History: the disconnected arm's two-row filled-chip form
  /// (~78 dp) was the owner's ACCEPTED R2 composition. Build
  /// 2150 (engine appearance audit E49-12) compressed it to
  /// ONE row of hairline chips toward the pro5 sample (chips
  /// flexed by name length, squarer radius, scale-down fit) —
  /// a recorded deviation from the accepted composition.
  /// Build 2159 (A-1, owner order): the two-row composition
  /// is RESTORED, superseding the 2150 E49-12 deviation. The
  /// chip is the 2149 (R2) chip verbatim — filled surface,
  /// pill radius, fontSmall — and the order list, now NINE
  /// engines (URnetwork mode 8 joined in build 2156, after
  /// the 2149 snapshot), splits 5 / 4 across the two rows.
  /// Each row keeps a scale-down fit as the backstop so a
  /// narrow width or a large text scale shrinks the row as
  /// one piece instead of overflowing or wrapping into a
  /// third row. The connected arm is untouched.
  Widget _homeEngineSwitcher({required bool anyRunning}) {
    if (anyRunning) {
      // Round-2 (NEW-6): nine names no longer hold the
      // sample's single line — URnetwork wrapped alone
      // onto a centred second line. The connected line
      // now splits 5 / 4, the disconnected chips' own
      // split, so both states share one composition and
      // no name orphans. Each row still wraps (never
      // shrinks) at large text scales.
      // Round-3 (scan 92): the connected name's tap
      // height (~fontMicro + 8) stays as-is — enlarging
      // engine-switcher touch areas is owner-held
      // decision F-18 (it touches the composition he
      // reverted by order in 2159); never auto-fix.
      Widget name(int k) => Semantics(
        button: true,
        selected: _visibleHomeEngineOrder[k] == mode,
        label: localizeEngineMessage(
          AppLocalizations.of(context),
          (_engineNames[_visibleHomeEngineOrder[k]]),
        ),
        excludeSemantics: true,
        onTap: () => _chipTap(_visibleHomeEngineOrder[k]),
        child: InkWell(
          onTap: () => _chipTap(_visibleHomeEngineOrder[k]),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
            child: Text(
              localizeEngineMessage(
                AppLocalizations.of(context),
                (_engineNames[_visibleHomeEngineOrder[k]]),
              ),
              style: TextStyle(
                fontSize: Ember.fontMicro,
                letterSpacing: -0.4,
                fontWeight: _visibleHomeEngineOrder[k] == mode
                    ? FontWeight.w600
                    : FontWeight.w400,
                color: _visibleHomeEngineOrder[k] == mode
                    ? Ember.orange
                    : MapUi.dim,
              ),
            ),
          ),
        ),
      );
      Widget row(List<int> ks) => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        runSpacing: 2,
        children: [
          for (var i = 0; i < ks.length; i++) ...[
            if (i > 0)
              const Text(
                '·',
                style: TextStyle(fontSize: Ember.fontMicro, color: MapUi.faint),
              ),
            name(ks[i]),
          ],
        ],
      );
      return Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            row([for (var k = 0; k < 5; k++) k]),
            row([for (var k = 5; k < _visibleHomeEngineOrder.length; k++) k]),
          ],
        ),
      );
    }
    // Build 2159 (A-1): the restored R2 two-row arm. The
    // nine-engine order list (2149 had eight; URnetwork
    // joined in 2156) splits 5 / 4 — the split that keeps
    // the rows closest in total name length. The chip is
    // the 2149 chip: filled, pill radius, fontSmall, the
    // selected engine in orange rim and text, every chip
    // on the same _chipTap.
    final visibleOrder = _visibleHomeEngineOrder;
    final rows = <List<int>>[
      visibleOrder.sublist(0, 5),
      visibleOrder.sublist(5),
    ];
    Widget chip(int i) => Semantics(
      button: true,
      selected: i == mode,
      label: localizeEngineMessage(
        AppLocalizations.of(context),
        (_engineNames[i]),
      ),
      excludeSemantics: true,
      onTap: () => _chipTap(i),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _chipTap(i),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            // Tighter than the 2149 chip so five names hold
            // one row at 390 dp without shrink-to-fit.
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF141518),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: i == mode ? Ember.orange : MapUi.line),
            ),
            child: Text(
              localizeEngineMessage(
                AppLocalizations.of(context),
                (_engineNames[i]),
              ),
              style: TextStyle(
                fontSize: Ember.fontSmall,
                color: i == mode ? Ember.orange : MapUi.dim,
              ),
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) const SizedBox(height: 6),
            // Round-2 (scan 62): no shrink-to-fit — a
            // narrow width or large text scale wraps the
            // chips onto another line at full size.
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              runSpacing: 6,
              children: [for (final i in rows[r]) chip(i)],
            ),
          ],
        ],
      ),
    );
  }

  Widget _header() {
    // The header's status line reads every engine's live
    // state, so the header rebuilds on every engine
    // controller — not only Mozilla's (build 2025 fix: the
    // shell's own rebuild used to be the only trigger, and
    // a non-Mozilla state could sit stale until an
    // incidental rebuild). Build 2148: the chips that used
    // to be built here are gone from the non-Home header
    // (owner's navigation ruling — see the builder below);
    // the merge stays for the status line.
    return ListenableBuilder(
      listenable: Listenable.merge([
        core,
        _xray,
        _psiphon,
        _lantern,
        _openvpn,
        _warp,
        _masque,
        _ur,
        _qeli,
      ]),
      builder: (context, _) {
        // R1 (2026-11-23): the Home tab wears the samples'
        // header (see _homeHeader).
        if (_tab == 0) return _homeHeader();
        // Build 2147 (#23) put one horizontal chip row under
        // the brand line here. Build 2148 (owner order
        // 2026-11-24, on device with screenshots) SUPERSEDES
        // it — and the build-2092 rail constraint with it:
        // the engine pages must not carry an engine selector
        // at all. Engine choice happens on the main (Home)
        // page only (Home's own switcher, untouched below);
        // every other tab's header is the same slim brand
        // line, led by the BACK control that returns to
        // Home (see _homeHeader). The Settings tab keeps its
        // close-to-Home behaviour through that same control.
        return _homeHeader(backToHome: true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.noCore != null) {
      return Scaffold(
        backgroundColor: MapUi.baseBottom,
        body: EmberBackground(child: SafeArea(child: widget.noCore!)),
      );
    }
    // The app lock (build 2075, feature item 11): with a PIN
    // set, the shell stays behind the lock page until the
    // PIN is entered. The engines are not started by the
    // lock page; auto-connect arms only after the unlock
    // (the shell's init already ran, but every engine start
    // is user- or trigger-driven from the built UI).
    // Build 2095 (whole-app journey audit #4/#5): the lock
    // also RE-ARMS after a real backgrounding (see
    // didChangeAppLifecycleState), and non-UI entry points
    // queue behind it instead of executing (see _lockedNow).
    if (widget.settings.appLockEnabled && !_unlocked) {
      return AppLockPage(settings: widget.settings, onUnlocked: _onUnlocked);
    }
    final v2ray = mode == 1;
    final psiphonMode = mode == 2;
    final lanternMode = mode == 3;
    final openvpnMode = mode == 4;
    final wgMode = mode == 5;
    final warpMode = mode == 6;
    final masqueMode = mode == 7;
    final urMode = mode == 8;
    final qeliMode = mode == 9;
    final pagesKey = (mode, widget.settings.signinBrowserFallbackOffer);
    var pages = _pagesCache;
    if (pages == null || _pagesKey != pagesKey) {
      pages = [
        EmberHome(
          core: core,
          xray: _xray,
          psiphon: _psiphon,
          lantern: _lantern,
          openvpn: _openvpn,
          warp: _warp,
          masque: _masque,
          ur: _ur,
          qeli: _qeli,
          mode: mode,
          onModeChanged: (m) {
            setState(() => mode = m);
            _applyCadence();
          },
          onOpenServers: _openServersTab,
          onOpenAccounts: () => setState(() => _tab = 2),
          onPowerTap: () => unawaited(_powerToggle(context, mode)),
          stopOtherEngine: stopXray,
        ),
        // In Psiphon mode the Servers tab is the exit-region list and
        // the Accounts tab the no-account status page; Lantern mode
        // swaps in its list-state view and its own status page.
        // Build 2032: WireGuard swaps in its own configurations
        // view; WARP/MASQUE swap in the endpoint view.
        if (psiphonMode)
          PsiphonRegionsView(psiphon: _psiphon)
        else if (lanternMode)
          LanternServersView(lantern: _lantern)
        else if (openvpnMode)
          OpenVpnServersView(openvpn: _openvpn)
        else if (wgMode)
          WireGuardServersView(
            xray: _xray,
            onClose: () => setState(() => _tab = 0),
          )
        else if (warpMode)
          AetherServersView(controller: _warp)
        else if (masqueMode)
          AetherServersView(controller: _masque)
        else if (urMode)
          UrServersView(ur: _ur)
        else if (qeliMode)
          QeliServersView(qeli: _qeli)
        else
          EmberServers(
            core: core,
            xray: _xray,
            v2ray: v2ray,
            onOpenAccounts: () => setState(() => _tab = 2),
            onClose: () => setState(() => _tab = 0),
            psiphon: _psiphon,
          ),
        if (psiphonMode)
          PsiphonAboutView(psiphon: _psiphon)
        else if (lanternMode)
          LanternAboutView(lantern: _lantern)
        else if (openvpnMode)
          OpenVpnStatusView(openvpn: _openvpn)
        else if (wgMode)
          WireGuardAboutView(xray: _xray)
        else if (warpMode)
          AetherAboutView(controller: _warp)
        else if (masqueMode)
          AetherAboutView(controller: _masque)
        else if (urMode)
          UrAboutView(ur: _ur)
        else if (qeliMode)
          QeliStatusView(qeli: _qeli)
        else
          EmberAccounts(
            core: core,
            xray: _xray,
            v2ray: v2ray,
            bootstrap: _bootstrap,
            // Build 2105 (Mozilla feature 1): the failure-screen
            // browser offer follows the owner's AppSettings toggle.
            signinBrowserFallbackOffer:
                widget.settings.signinBrowserFallbackOffer,
          ),
        EmberSettings(
          core: core,
          xray: _xray,
          psiphon: _psiphon,
          lantern: _lantern,
          openvpn: _openvpn,
          settings: widget.settings,
          // Build 2056 (audit A-H5): the WARP/MASQUE modes need
          // their controllers for their own Settings sections.
          warp: _warp,
          masque: _masque,
          bootstrap: _bootstrap,
          // Build 2156: the URnetwork engine's Settings section.
          ur: _ur,
          // Build 2209: the Qeli engine's Settings section.
          qeli: _qeli,
          // Build 2228: the Zurvan engine's Settings entry.
          zurvan: _zurvan,
        ),
      ];
      _pagesCache = pages;
      _pagesKey = pagesKey;
    }
    // Build 2050 (battery): hidden tabs get no tickers.
    // IndexedStack keeps every page mounted, so without this a
    // hidden page's perpetual animations (the Home power ring
    // above all) kept ticking — and repainting — through every
    // other tab.
    final gatedPages = [
      for (var i = 0; i < pages.length; i++)
        TickerMode(enabled: _tab == i, child: pages[i]),
    ];
    // The actors ride the map on the home page only; panels
    // elsewhere get the clean map. (Build 2149, audit
    // A48-05: the Mozilla locations surface kept the actors
    // from its sheet era — "the arc visible around the
    // sheet" — but since build 2148 it is a full-page LIST,
    // and the shipped render shows the filament arc and a
    // pulsing pin overlapping the search field and the
    // Recommended card. The samples keep the arc on the
    // Home composition; list surfaces get none.)
    final showActors = _tab == 0;
    // Build 2145 (UI-review fix A3): text-heavy surfaces get
    // the banded backdrop — the map as a faint top band, rows
    // on plain near-black (the approved pro6 settings sample).
    // Every tab past Home is a text surface; on Home itself
    // only the aether text homes (WARP / MASQUE, the surfaces
    // the review named) band — the map compositions (Mozilla,
    // V2Ray, and the other engine heroes) keep the full map.
    final bandedGround = _tab != 0 || warpMode || masqueMode;
    return Scaffold(
      backgroundColor: MapUi.baseBottom,
      body: Stack(
        children: [
          // Build 2209 (performance lane): the static
          // backdrop and the pulsing actors each sit in
          // their own RepaintBoundary, so the actors'
          // 12 fps pulse repaint and page rebuilds never
          // re-raster the full-screen map image/gradients.
          Positioned.fill(
            child: RepaintBoundary(
              child: MapBackdropVisual(banded: bandedGround, faint: _tab == 0),
            ),
          ),
          if (showActors)
            Positioned.fill(
              child: ListenableBuilder(
                // Build 2092 (item 33): only the on-screen
                // mode's engine drives this layer — the merge
                // of all seven rebuilt and repainted the
                // full-screen painter on every engine's tick,
                // including the 2 s Xray stats poll while
                // another engine was on screen.
                listenable: _actorsListenable,
                builder: (context, _) {
                  final a = _actors();
                  return RepaintBoundary(
                    child: _ActorsLayer(
                      pins: a.pins,
                      selected: a.selected,
                      connected: a.connected,
                      badge: a.badge,
                      // R1 (pro3 home): the actors wear the
                      // filament composition. Build 2149 (audit
                      // A48-05): the layer renders on the Home
                      // tab only (see showActors above), so the
                      // filament form and the TEHRAN label are
                      // unconditional here.
                      filament: true,
                      homeLabel: 'TEHRAN',
                    ),
                  );
                },
              ),
            ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                if (widget.banner != null) widget.banner!,
                _header(),
                Expanded(
                  child: IndexedStack(index: _tab, children: gatedPages),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: ListenableBuilder(
                      listenable: Listenable.merge([
                        core,
                        _xray,
                        _psiphon,
                        _lantern,
                        _openvpn,
                        _warp,
                        _masque,
                        _ur,
                        _qeli,
                      ]),
                      builder: (context, _) {
                        final bar = _barModel(context);
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_chainStatus.isNotEmpty)
                              // Build 2074 (audit item 10): the
                              // chain line caps at two lines with
                              // an ellipsis so it can no longer
                              // push the bottom bar over the page;
                              // the full chain stays one tap (or
                              // long-press tooltip) away in a sheet.
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Tooltip(
                                  message: localizeEngineMessage(
                                    AppLocalizations.of(context),
                                    (_chainStatus),
                                  ),
                                  child: Semantics(
                                    button: true,
                                    label: localizeEngineMessage(
                                      AppLocalizations.of(context),
                                      (_chainStatus),
                                    ),
                                    excludeSemantics: true,
                                    onTap: () {
                                      showModalBottomSheet<void>(
                                        context: context,
                                        backgroundColor: Ember.surface,
                                        builder: (sheetContext) => SafeArea(
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              20,
                                              18,
                                              20,
                                              18,
                                            ),
                                            child: Text(
                                              localizeEngineMessage(
                                                AppLocalizations.of(context),
                                                (_chainStatus),
                                              ),
                                              style: Ember.body,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                    child: GestureDetector(
                                      // Build 2216 (rescan 2215
                                      // Low B2): the chain line
                                      // was a caption-height tap
                                      // target; floor it at 48.
                                      onTap: () {
                                        showModalBottomSheet<void>(
                                          context: context,
                                          backgroundColor: Ember.surface,
                                          builder: (sheetContext) => SafeArea(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    20,
                                                    18,
                                                    20,
                                                    18,
                                                  ),
                                              child: Text(
                                                localizeEngineMessage(
                                                  AppLocalizations.of(context),
                                                  (_chainStatus),
                                                ),
                                                style: Ember.body,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: 48,
                                        ),
                                        child: Center(
                                          child: Text(
                                            localizeEngineMessage(
                                              AppLocalizations.of(context),
                                              (_chainStatus),
                                            ),
                                            style: Ember.caption,
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            // Build 2095 (feature 1): the
                            // emergency entry — one tap,
                            // shown only while nothing runs.
                            // Build 2145 (UI-review fix A13): the
                            // floating glass pill is retired — the
                            // entry now wears the composition's own
                            // vocabulary: a flat tracked text action
                            // with a leading glyph, right-aligned
                            // over the map, same tap, same 48 dp
                            // floor.
                            if (_runningMode == null && !_emergencyRunning)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () => unawaited(_runEmergency()),
                                      borderRadius: BorderRadius.circular(8),
                                      // Build 2216 (Low B2):
                                      // measured 44dp despite
                                      // the 48 floor claimed
                                      // above — floor it for
                                      // real.
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: 48,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 14,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.bolt_rounded,
                                                size: 15,
                                                color: Ember.orange,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                localizeEngineMessage(
                                                  AppLocalizations.of(context),
                                                  (AppLocalizations.of(
                                                    context,
                                                  ).emberShellEmergencyConnect),
                                                ),
                                                style: Ember.microLabelOrange,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            // R1 (pro3/pro5 home): the engine
                            // switcher lives here on the Home
                            // tab — the header rail no longer
                            // reaches into this tab.
                            if (_tab == 0)
                              _homeEngineSwitcher(
                                anyRunning: _runningMode != null,
                              ),
                            _pauseStrip(context, engineOn: bar.on && !bar.busy),
                            // Build 2144 (reskin, pro3 sample):
                            // the bottom bar is the shell's own
                            // composition now — gear round
                            // button, the flat-orange power pill
                            // carrying the bar model's existing
                            // action and state word, shield
                            // round button — with the model's
                            // telemetry cells and micro-line
                            // kept above the pill (see
                            // _ShellControlBar).
                            // R1: on the Home tab the bar goes
                            // quiet (quiet: true) — the telemetry
                            // cells and micro-line duplicate the
                            // hero block the samples compose, so
                            // only the hairline + control row
                            // remain, as in pro3.
                            _ShellControlBar(
                              on: bar.on,
                              busy: bar.busy,
                              onToggle: bar.onToggle,
                              stateWord: bar.stateWord,
                              cells: bar.cells,
                              microLine: bar.microLine,
                              quiet: _tab == 0,
                              onSettings: () =>
                                  setState(() => _tab = _tab == 3 ? 0 : 3),
                              onServers: _openServersTab,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The bottom control bar (build 2144, pro3 sample): the
/// bar model's telemetry cells in one quiet row (rendered by
/// MapBarCell, so the bar's owner-ordered 10/10.5 sp type
/// exception is untouched), the latency/engine micro-line
/// right-aligned under them, then the control row — a round
/// hairline gear button (the header rail's Settings action),
/// the long flat-orange pill carrying the model's existing
/// power action and state word in black semibold, and a
/// round hairline shield button (the Locations action).
/// Busy keeps the old bar's contract: the pill will not
/// fire while the engine is mid-toggle, and shows a spinner.
///
/// Home fidelity round R2 (owner order 2026-11-23): on the
/// Home tab ([quiet]) the fat filled-orange pill is retired
/// — it was the last loud piece of the old appearance on the
/// page. The Home bar is the samples' slim bar instead: a
/// quiet dark tray with a hairline frame, the gear and
/// shield as the same quiet round marks, and the power
/// action as a hairline-outlined slim pill carrying a
/// tracked uppercase ACTION word (CONNECT / DISCONNECT,
/// pro3/pro5) with the small power glyph. Transitional and
/// honest-exception state words (Connecting…, Connected —
/// not answering, No internet connection) keep their word,
/// tracked and uppercased, so the bar loses no information;
/// busy still shows the spinner and will not fire. Every
/// other tab keeps the full bar above, byte-identical.
///
/// Fidelity repair (post-batch-3, widget_test): R1/R2's
/// quieting went one step too far — the slim tray dropped
/// the bar's claim contract wholesale (the verbatim state
/// word, the telemetry cells, the latency micro-line). On
/// most homes the page body repeats those claims, but the
/// Mozilla home is an empty map: the bar is the ONLY place
/// the state word, the exit IP and the post-test latency
/// claim exist, so dropping them changed user-visible
/// behaviour, not just composition (the contract itself is
/// builds 2057/2087/2116: 'Connected' only once a test has
/// confirmed the session, no latency claim before one
/// passes, no-network said in the word). The slim tray now
/// carries the same three in the slim language — the cells
/// as the full bar's own MapBarCell row, the state word
/// verbatim as a tracked micro-label, the micro-line
/// verbatim right-aligned — above the unchanged slim
/// control row. The pill keeps the samples' action verbs.
class _ShellControlBar extends StatelessWidget {
  const _ShellControlBar({
    required this.on,
    required this.busy,
    required this.onToggle,
    required this.stateWord,
    required this.cells,
    required this.microLine,
    required this.onSettings,
    required this.onServers,
    this.quiet = false,
  });

  /// Whether a session is up (proven or not) — the
  /// pill's action keys on this (NEW-1), not on the
  /// state word's wording.
  final bool on;
  final bool busy;
  final VoidCallback? onToggle;
  final String stateWord;
  final List<({String label, String value})> cells;
  final String microLine;
  final VoidCallback onSettings;
  final VoidCallback onServers;

  /// R1 (pro3 home): the Home tab's bar — no telemetry
  /// cells, no micro-line. R2: rendered by [_slimBar], the
  /// samples' slim dark tray; the filled pill is gone.
  /// Every other tab keeps the full bar.
  final bool quiet;

  /// Build 2148 (owner device verdict on 2147, 2026-11-24):
  /// «دکمه کانکت دیسکانکت درست کن وصل میشه نارنجی شه الان
  /// فرقی نداره اصلا» — the pill wore the SAME treatment in
  /// both settled states (the full bar was filled orange
  /// even for 'Not connected'; the slim bar was the same
  /// hairline pill for CONNECT and DISCONNECT), so the
  /// button showed no visible difference between states.
  /// The ruling now, identical in both bar forms: a settled
  /// CONNECTED word ('Connected', 'Connected via …',
  /// 'Connected — not answering' — the session is up, the
  /// word itself carries any caveat) fills the pill ORANGE
  /// with dark text; every other settled state is the
  /// neutral dark pill (near-black fill, hairline rim,
  /// light text, orange glyph). Busy keeps the dark pill
  /// with its spinner — transitional, confusable with
  /// neither settled state.
  bool _pillConnected(BuildContext context) =>
      stateWord.startsWith(AppLocalizations.of(context).emberHomeConnected);

  Widget _roundButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) => Builder(
    builder: (context) => Tooltip(
      message: localizeEngineMessage(AppLocalizations.of(context), (tooltip)),
      // Round-2 (scan 92): icon-only controls announce
      // their tooltip as a button label, not silence.
      child: Semantics(
        button: true,
        label: localizeEngineMessage(AppLocalizations.of(context), (tooltip)),
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: MapUi.line),
              ),
              child: Icon(icon, size: 20, color: MapUi.dim),
            ),
          ),
        ),
      ),
    ),
  );

  /// R2: the word the bar's action carries. The two
  /// settled states take the samples' action verbs; every
  /// other word the model can settle on (a transition)
  /// keeps its own text, tracked and uppercased — the bar
  /// must not flatten information the model carries.
  /// Build 2149 (audit A48-01): BOTH bar forms use this
  /// word — before this build only the slim bar did, and
  /// the full bar's pill still read 'Connected' where the
  /// owner's order (and the slim bar) say DISCONNECT.
  /// Build 2150 (engine appearance audit E49-17): the
  /// Connected FAMILY takes DISCONNECT, not only the two
  /// exact settled words — the pill already fills orange
  /// for any word starting with 'Connected' (_pillConnected),
  /// so in 'Connected — not answering' the orange pill
  /// carried the capitalised state text instead of the
  /// action. No information is flattened: the state word
  /// itself still renders verbatim on the bar (the slim
  /// bar's tracked line, the full bar's telemetry) — only
  /// the ACTION word is unified. ('Connecting…' is safe:
  /// it does not share the 'Connected' prefix.)
  String _actionWord(BuildContext context) {
    if (!busy) {
      // Round-2 (NEW-1): the action keys on the session
      // being up (`on`), not on the state word's prefix —
      // an unproven 'Tunnel up — traffic not proven'
      // session (and Mozilla's no-internet word) still
      // disconnects on tap, so the pill must say
      // DISCONNECT, not echo the state sentence. The
      // orange fill rule (_pillConnected, owner-held
      // scan 55) is unchanged: unproven stays dark.
      if (on) return AppLocalizations.of(context).emberShellDisconnect;
      if (stateWord == AppLocalizations.of(context).emberShellNotConnected) {
        return AppLocalizations.of(context).emberHomeConnect;
      }
    }
    return stateWord.toUpperCase();
  }

  /// R2: the Home tab's slim bar (see the class doc): a
  /// quiet dark tray with a hairline frame, the gear and
  /// shield round marks at either end, and the power action
  /// as a slim hairline-outlined pill — tracked uppercase
  /// action text with the small power glyph (orange, the
  /// page's one accent). Same callbacks, same busy contract
  /// as the full bar: no fire mid-toggle, spinner while busy.
  Widget _slimBar(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: MapUi.card,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: MapUi.line),
    ),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Fidelity repair (see the class doc): the bar's
        // claim contract, carried in the slim language —
        // the telemetry cells exactly as the full bar
        // renders them, then the state word verbatim as a
        // tracked micro-label with the micro-line verbatim
        // at the right. Nothing here is restyled text: the
        // model's words render as the model settled them.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < cells.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: MapBarCell(label: cells[i].label, value: cells[i].value),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Flexible(
              // Build 2250 (a11y): state changes announce
              // to TalkBack (live region, state word only).
              child: Semantics(
                liveRegion: true,
                label: stateWord,
                excludeSemantics: true,
                child: Text(
                  localizeEngineMessage(
                    AppLocalizations.of(context),
                    (stateWord),
                  ),
                  style: Ember.microLabel.copyWith(color: MapUi.text),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              localizeEngineMessage(AppLocalizations.of(context), (microLine)),
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: Ember.fontMicro,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
                color: Color(0xFF8E8E93),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(height: 1, color: MapUi.line),
        const SizedBox(height: 8),
        Row(
          children: [
            _roundButton(
              icon: Icons.settings_rounded,
              tooltip: AppLocalizations.of(context).navSettings,
              onTap: onSettings,
            ),
            const SizedBox(width: 10),
            Expanded(
              // Round-2 (scan 92): the power pill announces
              // its action as a button (state word rides
              // the bar's own line above).
              child: Semantics(
                button: true,
                enabled: !busy,
                label: localizeEngineMessage(
                  AppLocalizations.of(context),
                  (_actionWord(context)),
                ),
                excludeSemantics: true,
                onTap: busy ? null : onToggle,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: busy ? null : onToggle,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      // Build 2147 (strict-audit F10): 46 -> 48,
                      // the sample's slim-pill height.
                      // Build 2148: the fill follows the state (see
                      // _pillConnected) — orange while a session is
                      // up, the hairline dark pill otherwise.
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _pillConnected(context) ? Ember.orange : null,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _pillConnected(context)
                              ? Ember.orange
                              : const Color(0x40FFFFFF),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (busy) ...[
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _pillConnected(context)
                                    ? const Color(0xFF1A1206)
                                    : Ember.orange,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ] else ...[
                            Icon(
                              Icons.power_settings_new_rounded,
                              size: 16,
                              color: _pillConnected(context)
                                  ? const Color(0xFF1A1206)
                                  : Ember.orange,
                            ),
                            const SizedBox(width: 10),
                          ],
                          Flexible(
                            child: Text(
                              localizeEngineMessage(
                                AppLocalizations.of(context),
                                (_actionWord(context)),
                              ),
                              style: TextStyle(
                                fontSize: Ember.fontBody,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 2,
                                color: _pillConnected(context)
                                    ? const Color(0xFF1A1206)
                                    : MapUi.text,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _roundButton(
              icon: Icons.shield_rounded,
              tooltip: AppLocalizations.of(context).locationsSection,
              onTap: onServers,
            ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    // R2: the Home tab renders the slim bar; the full bar
    // below is every other tab's, unchanged.
    if (quiet) return _slimBar(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < cells.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: MapBarCell(label: cells[i].label, value: cells[i].value),
              ),
            ],
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 5, right: 8),
          child: Text(
            localizeEngineMessage(AppLocalizations.of(context), (microLine)),
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: Ember.fontMicro,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: Color(0xFF8E8E93),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _roundButton(
              icon: Icons.settings_rounded,
              tooltip: AppLocalizations.of(context).navSettings,
              onTap: onSettings,
            ),
            const SizedBox(width: 10),
            Expanded(
              // Round-2 (scan 92): the power pill announces
              // its action as a button (state word rides
              // the bar's own line above).
              child: Semantics(
                button: true,
                enabled: !busy,
                label: localizeEngineMessage(
                  AppLocalizations.of(context),
                  (_actionWord(context)),
                ),
                excludeSemantics: true,
                onTap: busy ? null : onToggle,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: busy ? null : onToggle,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        // Build 2148 (see _pillConnected): the
                        // pill used to be filled orange in EVERY
                        // state — 'Not connected' rode the same
                        // orange as 'Connected'. Now orange is
                        // the connected state only; disconnected
                        // and busy wear the neutral dark pill
                        // (near-black fill, hairline rim), the
                        // same treatment as the slim bar's.
                        color: _pillConnected(context)
                            ? Ember.orange
                            : MapUi.card,
                        borderRadius: BorderRadius.circular(999),
                        border: _pillConnected(context)
                            ? null
                            : Border.all(color: const Color(0x40FFFFFF)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (busy) ...[
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _pillConnected(context)
                                    ? const Color(0xFF1A1206)
                                    : Ember.orange,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ] else ...[
                            // Build 2144: the samples' power glyph
                            // rides the pill beside the state word
                            // (pro5-off centres the whole state on
                            // this glyph); same icon the pre-reskin
                            // power switch carried. Build 2148:
                            // dark on the orange (connected) pill,
                            // orange on the dark pill.
                            Icon(
                              Icons.power_settings_new_rounded,
                              size: 18,
                              color: _pillConnected(context)
                                  ? const Color(0xFF1A1206)
                                  : Ember.orange,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              localizeEngineMessage(
                                AppLocalizations.of(context),
                                ( // Build 2149 (audit A48-01): the
                                // action word, as the slim bar —
                                // DISCONNECT on the connected pill,
                                // not the state word 'Connected'.
                                // Caveat words ('Connected — not
                                // answering') still render verbatim
                                // via _actionWord's fall-through.
                                _actionWord(context)),
                              ),
                              style: TextStyle(
                                fontSize: Ember.fontTitle,
                                fontWeight: FontWeight.w600,
                                color: _pillConnected(context)
                                    ? const Color(0xFF1A1206)
                                    : MapUi.text,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _roundButton(
              icon: Icons.shield_rounded,
              tooltip: AppLocalizations.of(context).locationsSection,
              onTap: onServers,
            ),
          ],
        ),
      ],
    );
  }
}

/// The pulsing live-actors layer over the baked backdrop
/// (home marker, exit pin and badge, arc). Pointer-transparent:
/// it is pure decoration over the map.
class _ActorsLayer extends StatefulWidget {
  _ActorsLayer({
    required this.pins,
    required this.selected,
    required this.connected,
    required this.badge,
    this.filament = false,
    this.homeLabel,
  });

  final Set<String> pins;
  final String? selected;
  final bool connected;
  final String? badge;

  /// R1 (pro3 home): the filament arc + hollow-ring origin,
  /// Home tab only.
  final bool filament;
  final String? homeLabel;

  @override
  State<_ActorsLayer> createState() => _ActorsLayerState();
}

class _ActorsLayerState extends State<_ActorsLayer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  /// The painter's repaint clock (build 2050, audit B-H4):
  /// bucketed to ~12 fps. This layer paints the FULL screen;
  /// at frame rate it repainted the whole display for the
  /// entire connected time. A 1700 ms pulse is
  /// indistinguishable at 12 fps.
  late final _BucketedRepaint _repaint = _BucketedRepaint(_pulse);

  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // No _sync() here: it reads MediaQuery (disableAnimations),
    // which initState may not subscribe to — didChangeDependencies
    // runs right after initState and on every MediaQuery change.
  }

  @override
  void didUpdateWidget(_ActorsLayer old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    // Build 2057 (audit F-H10): a user (or the test harness) who
    // turns animations off gets no pulse — the perpetual controller
    // otherwise never lets pumpAndSettle settle, so no widget test
    // could ever cover the connected phone shell.
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (widget.connected && widget.selected != null && _foreground && !still) {
      if (!_pulse.isAnimating) _pulse.repeat();
    } else {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repaint.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: MapActorsPainter(
        pins: widget.pins,
        selected: widget.selected,
        connected: widget.connected,
        homeLabel:
            widget.homeLabel ?? AppLocalizations.of(context).emberShellHomeIran,
        exitBadge: widget.badge,
        pulseAnim: _pulse,
        filament: widget.filament,
        repaint: _repaint,
      ),
      size: Size.infinite,
    ),
  );
}

/// A repaint listenable that quantizes an animation into
/// [stepsPerCycle] buckets, so a CustomPaint listening to it
/// repaints at a bounded rate instead of every frame
/// (build 2050).
class _BucketedRepaint extends ChangeNotifier {
  _BucketedRepaint(this._source) {
    _source.addListener(_onTick);
  }

  /// 20 buckets over the 1700 ms pulse cycle ≈ a 12 fps repaint.
  static const int stepsPerCycle = 20;

  final Animation<double> _source;
  int _bucket = -1;

  void _onTick() {
    final b = (_source.value * stepsPerCycle).floor();
    if (b != _bucket) {
      _bucket = b;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _source.removeListener(_onTick);
    super.dispose();
  }
}
