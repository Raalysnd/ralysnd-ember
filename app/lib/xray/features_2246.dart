/// Build 2246 — owner pick 2026-12-25, batch 2: #7
/// exit-vs-server country + hosting badge, #10 silent dead
/// WG/AWG peer, #14 auto-ping second pass for slow engines,
/// #3 poisoned-connection retirement. Pure half. Every
/// gate DEFAULT OFF; off = today's behaviour exactly.
///
/// Honesty rules baked into this file:
/// - #7 reads ONLY data the app already has (the through-
///   tunnel exit lookup, the remark's server claim, and the
///   exit-quality cache the user already fetched). It
///   starts no lookup of its own, so it can leak nothing
///   new; an unknown org shows no badge at all.
/// - #3 acts only on measured counters plus a failed
///   through-tunnel proof probe — never on a guess.
library;

import 'xray_models.dart';

// ------------------------------------------------------------------
// #7 — exit vs server country + hosting-company badge
// ------------------------------------------------------------------

/// How sure the app is about a country it shows (build
/// 2246 #7): [proven] was measured through the live
/// tunnel, [claimed] is only what the profile's remark
/// says, [unknown] shows nothing.
enum CountryConfidence { proven, claimed, unknown }

/// The display model for the exit/server split. [exitCode]
/// is the big flag (proven through the tunnel); [serverCode]
/// is the small split flag, present ONLY when the remark
/// claims a different country than the proven exit — when
/// they agree (or the remark claims nothing) there is no
/// split to show. [hostingBadge] is null when the org is
/// unknown or not a known hosting company: unknown shows
/// nothing, never a guessed badge.
class ExitServerBadge {
  const ExitServerBadge({
    required this.exitCode,
    required this.exitConfidence,
    required this.serverCode,
    required this.hostingBadge,
  });

  /// Proven exit country ('' when no exit was measured).
  final String exitCode;
  final CountryConfidence exitConfidence;

  /// Remark-claimed server country, only when it differs
  /// from a proven exit ('' otherwise).
  final String serverCode;

  /// Canonical hosting-company name, or null (unknown).
  final String? hostingBadge;

  bool get hasSplit => exitCode.isNotEmpty && serverCode.isNotEmpty;
}

/// Builds the #7 model from already-available data only:
/// [exitCountryCode] from the through-tunnel exit lookup
/// ('' when unmeasured), [serverClaimCode] from the
/// profile remark (null/'' when it claims nothing), and
/// [exitOrg] from the already-fetched exit-quality verdict
/// ('' when the user never fetched one — no badge).
ExitServerBadge exitServerBadge2246({
  required String exitCountryCode,
  required String? serverClaimCode,
  required String exitOrg,
}) {
  final exit = exitCountryCode.trim().toUpperCase();
  final server = (serverClaimCode ?? '').trim().toUpperCase();
  final exitKnown = exit.length == 2;
  return ExitServerBadge(
    exitCode: exitKnown ? exit : '',
    exitConfidence: exitKnown
        ? CountryConfidence.proven
        : CountryConfidence.unknown,
    // The split exists only against a PROVEN exit: with no
    // measured exit the remark claim must not pose as one
    // half of a comparison.
    serverCode: exitKnown && server.length == 2 && server != exit ? server : '',
    hostingBadge: hostingCompanyBadge(exitOrg),
  );
}

/// Known hosting companies, matched on the org/ISP string
/// the exit-quality source already returned. Order is
/// most-specific first (e.g. "Amazon" before a generic
/// substring could steal it). A miss returns null — the
/// badge is absent, never invented.
const _hostingCompanies = <(List<String>, String)>[
  (['cloudflare'], 'Cloudflare'),
  (['amazon', 'aws'], 'AWS'),
  (['hetzner'], 'Hetzner'),
  (['digitalocean'], 'DigitalOcean'),
  (['google'], 'Google Cloud'),
  (['microsoft', 'azure'], 'Azure'),
  (['oracle'], 'Oracle Cloud'),
  (['ovh'], 'OVH'),
  (['linode', 'akamai'], 'Akamai/Linode'),
  (['vultr'], 'Vultr'),
  (['contabo'], 'Contabo'),
  (['leaseweb'], 'LeaseWeb'),
  (['scaleway'], 'Scaleway'),
  (['alibaba', 'aliyun'], 'Alibaba Cloud'),
  (['tencent'], 'Tencent Cloud'),
  (['hostinger'], 'Hostinger'),
  (['m247'], 'M247'),
  (['datacamp'], 'Datacamp'),
  (['gcore'], 'Gcore'),
  (['upcloud'], 'UpCloud'),
  (['kamatera'], 'Kamatera'),
  (['choopa'], 'Choopa'),
  (['psychz'], 'Psychz'),
  (['cogent'], 'Cogent'),
  (['hurricane electric'], 'Hurricane Electric'),
];

/// The canonical hosting-company badge for an exit org
/// string, or null when [org] is empty/unknown. Word-ish
/// matching: a needle must appear as its own token (or as
/// a phrase), so "aws" inside an unrelated word never
/// badges a residential ISP as AWS.
String? hostingCompanyBadge(String org) {
  final hay = org.trim().toLowerCase();
  if (hay.isEmpty) return null;
  final tokens = hay.split(RegExp(r'[^a-z0-9]+')).where((t) => t.isNotEmpty);
  final tokenSet = tokens.toSet();
  for (final (needles, label) in _hostingCompanies) {
    for (final needle in needles) {
      if (needle.contains(' ')) {
        if (hay.contains(needle)) return label;
      } else if (tokenSet.contains(needle)) {
        return label;
      }
    }
  }
  return null;
}

// ------------------------------------------------------------------
// #10 — silent dead WG/AWG peer
// ------------------------------------------------------------------

/// #10 decision: a WG/AWG peer that never answered inside
/// its adoption window goes QUIET — the tunnel stays up
/// (traffic blackholed into it, never direct), the walk
/// stops (no de-shaped retry, no plain leg, no next peer),
/// and no watcher/reconnect churns the battery for it.
/// The session reads Unproven, honestly. A peer that DIED
/// (session ended) is not silence and keeps today's walk;
/// a peer that answered is adopted normally.
bool quietDeadPeer2246({
  required bool gateOn,
  required bool answered,
  required bool sessionDied,
  required bool sessionRunning,
}) => gateOn && !answered && !sessionDied && sessionRunning;

// ------------------------------------------------------------------
// #14 — auto-ping second pass for slow engines
// ------------------------------------------------------------------

/// #14: the pause before the second pass rechecks the
/// profiles the automatic ping could not wake. Slow
/// engines (sidecar cores, cold starts) often answer on
/// the second asking once their first attempt warmed the
/// path.
const autoPingSecondPassDelay = Duration(seconds: 10);

/// The profiles a second pass may recheck: connectable,
/// measured-and-failed by the automatic ping. Indeterminate
/// stamps are excluded — 'no-network' measured nothing,
/// 'wg-live'/'sidecar-busy' ran no test — rechecking those
/// would stamp a verdict the first pass never earned.
List<Profile> autoPingSecondPassTargets(List<Profile> members) => [
  for (final p in members)
    if (p.protocol.connectable &&
        p.delayMs < 0 &&
        p.delayFailed &&
        p.delayStage != 'no-network' &&
        p.delayStage != 'wg-live' &&
        p.delayStage != 'sidecar-busy')
      p,
];

/// #14 due check at fire time. The second pass NEVER
/// cancels a manual ping: if any scan (manual or other)
/// is running when the pause ends, the pass is skipped
/// outright, and likewise while a tunnel is up, a connect
/// is in flight, or a Lab run owns the device.
bool autoPingSecondPassDue({
  required bool gateOn,
  required bool scanRunning,
  required bool sessionUp,
  required bool connecting,
  required bool labRunning,
  required int targetCount,
}) =>
    gateOn &&
    !scanRunning &&
    !sessionUp &&
    !connecting &&
    !labRunning &&
    targetCount > 0;

// ------------------------------------------------------------------
// #3 — poisoned-connection retirement
// ------------------------------------------------------------------

/// #3 thresholds. "Early-quiet": inside the session's
/// first [poisonedEarlyWindowMs], after a measurable
/// baseline of real downlink, the downlink collapses to
/// at most ~20% of that baseline over a full
/// [poisonedWindowMs] window while the uplink still
/// advances (apps are trying; this is not an idle tunnel
/// and not a finished download). The controller then
/// confirms with a through-tunnel proof probe before it
/// retires anything — counters alone never retire.
const poisonedEarlyWindowMs = 240000; // first 4 minutes
const poisonedWindowMs = 10000; // 10 s measurement windows
const poisonedMinSessionAgeMs = 20000;
const poisonedMinBaselineDownBytes = 512 * 1024;
const poisonedMinTotalDownBytes = 512 * 1024;
const poisonedMinUplinkAdvanceBytes = 8 * 1024;

/// One poisoned verdict: the measured numbers behind it,
/// so the journal states evidence, not a claim.
class PoisonedVerdict {
  const PoisonedVerdict({
    required this.baselineDownBytes,
    required this.recentDownBytes,
    required this.recentUpBytes,
  });

  /// Best full-window downlink earlier in the session.
  final int baselineDownBytes;

  /// Downlink in the latest full window (<= ~20% of base).
  final int recentDownBytes;

  /// Uplink advance in the latest window (apps trying).
  final int recentUpBytes;

  /// Recent downlink as a whole percent of baseline.
  int get percentOfBaseline =>
      baselineDownBytes <= 0 ? 0 : recentDownBytes * 100 ~/ baselineDownBytes;
}

class _PoisonSample {
  const _PoisonSample(this.atMs, this.upBytes, this.downBytes);
  final int atMs;
  final int upBytes;
  final int downBytes;
}

/// Stateful #3 detector, fed the poll tick's counter
/// samples for ONE session (reset on session change).
/// Windows are measured between real samples ~10 s apart;
/// sparse samples (background heartbeat) simply never
/// complete a window pair, so no verdict can form from
/// them. A counter reset (core restart) clears the
/// history instead of reading as a collapse.
class PoisonedConnectionDetector {
  final List<_PoisonSample> _samples = [];
  int _sinceMs = 0;
  int _baselineDownBytes = 0;
  bool _fired = false;

  void reset() {
    _samples.clear();
    _sinceMs = 0;
    _baselineDownBytes = 0;
    _fired = false;
  }

  /// Feeds one sample; returns a verdict at most once per
  /// session, when every measurable condition holds.
  PoisonedVerdict? feed({
    required int sinceMs,
    required int nowMs,
    required int upBytes,
    required int downBytes,
  }) {
    if (sinceMs != _sinceMs) {
      reset();
      _sinceMs = sinceMs;
    }
    if (_fired || sinceMs == 0) return null;
    final ageMs = nowMs - sinceMs;
    if (ageMs > poisonedEarlyWindowMs) return null;
    final last = _samples.isEmpty ? null : _samples.last;
    if (last != null &&
        (upBytes < last.upBytes || downBytes < last.downBytes)) {
      // Counter reset (core restart): history is void.
      _samples.clear();
      _baselineDownBytes = 0;
    }
    _samples.add(_PoisonSample(nowMs, upBytes, downBytes));
    // Keep a little over two windows of history.
    _samples.removeWhere((s) => nowMs - s.atMs > poisonedWindowMs * 3);

    // The sample ~one window ago (the newest sample at
    // least a window old, but not much older — a sparse
    // cadence must not stretch the window).
    _PoisonSample? windowStart;
    for (final s in _samples) {
      final span = nowMs - s.atMs;
      if (span >= poisonedWindowMs && span <= poisonedWindowMs + 4000) {
        windowStart = s;
      }
    }
    if (windowStart == null) return null;
    final recentDown = downBytes - windowStart.downBytes;
    final recentUp = upBytes - windowStart.upBytes;
    if (recentDown < 0 || recentUp < 0) return null;

    // Baseline first: a healthy window raises the bar and
    // can never itself be the collapse. Only windows that
    // END before the recent window's start count as
    // baseline evidence — approximated by requiring the
    // baseline to have been set by an earlier feed, which
    // is why the verdict check runs before the update
    // below using the PREVIOUS baseline.
    final baseline = _baselineDownBytes;
    PoisonedVerdict? verdict;
    if (ageMs >= poisonedMinSessionAgeMs &&
        baseline >= poisonedMinBaselineDownBytes &&
        downBytes >= poisonedMinTotalDownBytes &&
        recentUp >= poisonedMinUplinkAdvanceBytes &&
        recentDown * 5 <= baseline) {
      verdict = PoisonedVerdict(
        baselineDownBytes: baseline,
        recentDownBytes: recentDown,
        recentUpBytes: recentUp,
      );
      _fired = true;
    }
    if (recentDown > _baselineDownBytes) {
      _baselineDownBytes = recentDown;
    }
    return verdict;
  }
}
