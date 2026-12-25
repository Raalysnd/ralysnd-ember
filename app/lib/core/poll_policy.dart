/// Poll cadence policy (build 2050, audit §3 battery).
///
/// Every engine controller polls its native side every 2 s
/// while its session runs — and until this build it did so at
/// full rate forever: app backgrounded, screen off, another
/// engine on screen. The decisions here are pure so the
/// contract is unit-tested, and every controller applies the
/// same numbers:
///
/// - foreground: the live 2 s cadence the UI rates need;
/// - backgrounded: a 30 s heartbeat — sessions stay supervised
///   (drop detection, auto-reconnect, stats catch-up all still
///   run, just slower), and the accumulated traffic deltas are
///   read whole on the next tick, so no totals are ever lost.
library;

/// The poll period for an engine session poller.
Duration enginePollPeriod({required bool foreground}) =>
    foreground ? const Duration(seconds: 2) : const Duration(seconds: 30);

/// The poll period for the Mozilla core poller, which runs
/// even with no session: fast only while the app is foregrounded
/// AND the Mozilla engine is the one on stage (or on); a 30 s
/// heartbeat otherwise (audit B-H2 — it previously ticked at
/// 2 s from app launch, forever, whatever was on screen).
/// Build 2196 (battery): backgrounded AND inactive — no Mozilla
/// session to supervise, nobody looking — stretches to 120 s.
/// The other three cells are unchanged: foreground+active 2 s,
/// and 30 s whenever either the app is foregrounded (state the
/// user may switch to must stay near-true) or a session is
/// active (drop detection / auto-reconnect supervision).
/// Coming back to the foreground still refreshes at once
/// (CoreController.setForeground), so the longer idle
/// heartbeat is never user-visible.
Duration corePollPeriod({required bool foreground, required bool active}) {
  if (foreground && active) return const Duration(seconds: 2);
  // Build 2205 (scan 59): foreground-but-inactive means
  // another engine is on stage and Mozilla has no session
  // (a live session makes it active) — 30 s forever was
  // pure wakeups. 60 s keeps the state near-true for a
  // switch to Mozilla; backgrounded-inactive stays 120 s.
  if (foreground && !active) return const Duration(seconds: 60);
  if (!foreground && !active) return const Duration(seconds: 120);
  return const Duration(seconds: 30);
}

/// The minimum interval between Xray traffic-stats queries
/// (build 2196, battery). Each query spawns a native stats
/// process and, when it consumes deltas, fsyncs the stats
/// sidecar. Build 2236 (battery): foreground 120 s,
/// backgrounded 600 s — each query spawns a native stats
/// process; counters are cumulative/lossless and the
/// session-end flush persists the tail, so only accounting
/// granularity coarsens (the 30 s session poll
/// tick itself is unchanged — drop detection and the
/// watchdogs keep their heartbeat). Lossless either way: the
/// core's counters are cumulative and are never reset on
/// read, so a longer gap only coarsens accounting
/// granularity; the whole accumulated delta lands on the
/// next read, and session-end / backgrounding flushes still
/// persist whatever is pending.
Duration xrayStatsQueryPeriod({required bool foreground}) =>
    foreground ? const Duration(seconds: 120) : const Duration(seconds: 600);

/// The minimum interval between Aether data-plane trace
/// probes (build 2196, battery). Foreground keeps the
/// build-2125 60 s cadence. Backgrounded it stretches to
/// 5 minutes — native supervision owns the session while the
/// screen is off, and the Dart trace is only a stale-plane
/// marker (never a teardown). One exception preserves
/// failure detection: after exactly one failed probe the
/// next probe stays at 60 s, so the second consecutive
/// failure that marks the plane stale is confirmed as fast
/// as before; once confirmed (or cleared) the background
/// cadence stretches again.
Duration aetherTraceProbePeriod({
  required bool foreground,
  required int probeFailures,
}) {
  if (foreground || probeFailures == 1) {
    return const Duration(seconds: 60);
  }
  return const Duration(minutes: 5);
}

/// The wait before the next exit-IP lookup after [failures]
/// consecutive failures (build 2050, audit B-H3): 5 s, 15 s,
/// 45 s, then a 2-minute cap. Until this build a failed lookup
/// retried at the full 2 s poll cadence forever — up to two
/// sequential 6 s-timeout requests per attempt — keeping the
/// radio hot on exactly the broken networks where it fails.
Duration exitRetryDelay(int failures) {
  if (failures <= 1) return const Duration(seconds: 5);
  if (failures == 2) return const Duration(seconds: 15);
  if (failures == 3) return const Duration(seconds: 45);
  return const Duration(seconds: 120);
}

/// Build 2207 (rescan D1): the opt-in data-budget timer's
/// period, or null when it must not exist at all. The cap
/// is default OFF; even with a cap set, no live session
/// means nothing to measure — the 5 s timer used to wake
/// 720x/hour idle/backgrounded/screen-off to read two
/// fields and return. Backgrounded with a session, the
/// counters it reads only refresh on the 30 s background
/// poll, so 5 s bought nothing there either: 30 s keeps
/// the cap enforced at the counters' own freshness.
Duration? budgetTimerPeriod({
  required bool capEnabled,
  required bool sessionLive,
  required bool foreground,
}) {
  if (!capEnabled || !sessionLive) return null;
  return foreground ? const Duration(seconds: 5) : const Duration(seconds: 30);
}

/// Build 2207 (rescan D1): whether the battery-report
/// checkpoint timer (30 s, default OFF) should be armed.
/// It exists to checkpoint an OPEN session (process-death
/// recovery) and to resolve a leftover checkpoint; with
/// no session open, none live and nothing pending, the
/// label-change path is already event-driven, so the
/// timer was 120 no-op wakeups/hour forever. A live
/// session whose tracker has not opened yet (first
/// notify) still arms it — the tick that opens the
/// session is event-driven, the checkpoint cadence is
/// the timer's.
bool batteryCheckpointTimerNeeded({
  required bool reportEnabled,
  required bool sessionLive,
  required bool sessionOpen,
  required bool checkpointPending,
}) => reportEnabled && (sessionLive || sessionOpen || checkpointPending);

/// Build 2207 (rescan D1): the pause countdown ticker
/// (1 s) drives a UI-only ValueNotifier — it runs only
/// while a pause is scheduled AND the app is foregrounded
/// to see it. The resume itself is the separate one-shot
/// pause timer, unaffected by this gate.
bool pauseCountdownTickerNeeded({
  required bool pauseScheduled,
  required bool foreground,
}) => pauseScheduled && foreground;

/// Build 2208 (rescan E1): the wait before the next
/// BatteryLog.loadDefault() retry after [failures]
/// consecutive failures: 30 s, 60 s, 120 s, then a
/// 5-minute cap. The D1 wiring made the tick-end re-sync
/// re-fire the load immediately, so a persistently
/// failing load (the exact case BatteryLog's uncached
/// failure anticipates) spun channel/CPU churn for the
/// process's life — from startup, even with the report
/// at its default OFF. Bounded backoff, never a spin;
/// 30 s first matches the pre-2207 checkpoint cadence
/// the retry used to ride.
Duration batteryLogRetryDelay(int failures) {
  if (failures <= 1) return const Duration(seconds: 30);
  if (failures == 2) return const Duration(seconds: 60);
  if (failures == 3) return const Duration(seconds: 120);
  return const Duration(minutes: 5);
}

/// Build 2208 (rescan E1): how many consecutive load
/// failures the report-OFF arm tolerates before it
/// stops retrying entirely. OFF, the load exists only
/// to resolve a leftover checkpoint once — a cleanup,
/// not recording — so a persistently failing load must
/// not wake the process forever for a feature that is
/// off. After this many attempts the OFF arm latches
/// resolved (the checkpoint's age gate at adoption is
/// the backstop, as before); toggling the report on
/// and off again re-arms a fresh bounded round. With
/// the report ON the retry continues at the capped
/// backoff — a live session's checkpointing is waiting
/// on the load — but never faster than
/// [batteryLogRetryDelay].
const batteryLogOffMaxAttempts = 4;

bool batteryLogRetryAllowed({
  required bool reportEnabled,
  required int failures,
}) => reportEnabled || failures < batteryLogOffMaxAttempts;

/// Build 2209 (battery): the verified latch's re-proof
/// cadence. Foreground keeps the build-2125 10 minutes —
/// the wording on screen is never older than that.
/// Backgrounded/screen-off nobody reads the wording, and
/// each re-proof is a tunnelCheck plus a bridge-crossing
/// HTTPS fetch (radio wakeup), so it stretches to
/// 30 minutes; the first foreground poll after the
/// 10-minute mark re-proves at once, so returning to the
/// app never shows a proof older than the foreground
/// cadence. A FAILED re-proof's 60 s retry is unchanged
/// in both states (failure detection is not stretched).
Duration xrayReproofPeriod({required bool foreground}) =>
    foreground ? const Duration(minutes: 10) : const Duration(minutes: 30);

/// Build 2228 (battery): how many consecutive foreground
/// poll ticks with flat byte counters mark a settled
/// session idle enough to stretch. At the 2 s base
/// cadence that is ~6 s of no traffic either way.
const int settledIdleTicksToStretch = 3;

/// Build 2228 (battery): the effective poll period for a
/// SETTLED V2Ray/Lantern session (connected and proven,
/// no connect/switch/lab in flight — the callers judge
/// settled, this stays pure). Traffic-aware, foreground
/// only:
///
/// - backgrounded: the 30 s heartbeat, unchanged;
/// - not settled (connecting, unproven, switching): the
///   live 2 s cadence, unchanged — connect and proof
///   detection never slow down;
/// - settled with traffic moving (or only briefly flat):
///   2 s, unchanged — live rates and the watchdog /
///   adaptive-probe tick counts keep their wall-clock
///   meaning exactly while the tunnel is in use;
/// - settled and idle for [settledIdleTicksToStretch]
///   consecutive ticks: 5 s. The rates being displayed
///   are zero either way; what is saved is the sample
///   read itself (channel round-trip, and for Lantern
///   the state-file read + JSON parse incl. the server
///   list string) plus the tick's supervision checks,
///   ~1,800 -> ~720 executions/hour foreground-idle.
///   The stated tradeoff: a drop of an idle foreground
///   session is noticed up to ~3 s later than before
///   (5 s worst case instead of 2 s), and tick-counted
///   supervision (the adaptive probe's every-N-ticks)
///   stretches in wall time while — and only while —
///   the tunnel carries nothing. The first tick that
///   sees counters move resets the idle count and the
///   2 s cadence resumes at once. Counters are
///   cumulative, so no totals are lost by reading less
///   often, and the stats/reproof cadences above are
///   untouched.
/// Build 2230 (battery): second settled-idle tier. After
/// this many consecutive flat ticks (~6 s at 2 s, then ~1 min
/// at the 5 s tier) the foreground poll stretches to 10 s:
/// the displayed rates are zero, supervision tick-counts
/// stretch only while nothing moves, and a drop of a long-
/// idle foreground session is noticed up to ~8 s later than
/// the 2 s cadence — the stated tradeoff. First moving tick
/// resets to 2 s at once; counters are cumulative.
const int settledIdleTicksToStretchDeep = 15;

Duration settledSessionPollPeriod({
  required bool foreground,
  required bool settled,
  required int idleTicks,
}) {
  // Build 2247 (battery, owner screenshot V2Ray 18.4%/h
  // + Lantern 28.5%/h after 2235/2236): the audit's
  // remaining background stretch. A settled session
  // whose counters have been flat through the deep
  // stretch polls at 60 s backgrounded instead of 30 s
  // (the callers' gate skips alternate heartbeat ticks;
  // counters are cumulative, a drop of a long-idle
  // background session is noticed up to ~30 s later —
  // the stated tradeoff). Not settled, or traffic
  // moving, keeps the 30 s heartbeat exactly; the
  // foreground tiers are unchanged.
  if (!foreground) {
    return settled && idleTicks >= settledIdleTicksToStretchDeep
        ? const Duration(seconds: 60)
        : const Duration(seconds: 30);
  }
  if (!settled) return const Duration(seconds: 2);
  if (idleTicks >= settledIdleTicksToStretchDeep) {
    return const Duration(seconds: 10);
  }
  return idleTicks >= settledIdleTicksToStretch
      ? const Duration(seconds: 5)
      : const Duration(seconds: 2);
}
