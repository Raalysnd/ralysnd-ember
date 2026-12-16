/// Build 2196 — today's 15 feature-watch items, pure half.
///
/// Implemented here (each behind its own DEFAULT-OFF
/// XraySettings gate; off = the 2195 behaviour exactly):
///  #2 import quarantine warning text + which fetched
///     profiles are set aside as un-runnable,
///  #3 usage ranking by node (app/domain are never
///     recorded — the privacy law forbids destination
///     logging, so node totals are the honest ranking),
///  #6 outbound quality from the existing delay history
///     (core memory is sampled nowhere — recorded gap),
///  #11 DNSTT smart resolver pool scoring/selection,
///  #15 routing-data hash check (skip unchanged files).
/// The rest of the 15 live at their own seams
/// (config_builder #13, link_parser #9, the scan notify
/// #4, the refresh merge #5) or are recorded as
/// unimplementable in build2196-features.md (#1, #7,
/// #10, #12, #14; #8 already ships as the olcrtc
/// underlay). Nothing here fakes a core capability.
library;

import 'dynamic_selection.dart';
import 'sha256.dart';
import 'traffic_history.dart';
import 'xray_models.dart';

// ------------------------------------------------------------------
// #2 — unsupported profile items quarantined with warning
// ------------------------------------------------------------------

/// Why [p] cannot run as fetched, in plain words, or null
/// when it can. Only shapes the app already knows are
/// un-runnable are named — a profile that merely might
/// fail (dead server, wrong password) is NOT quarantined.
String? importQuarantineReason(Profile p) {
  if (!p.protocol.connectable) {
    return 'No engine in Ember serves ${p.protocol.label} yet.';
  }
  if (p.hasUnsupportedPlugin && p.shadowTlsPlugin == null) {
    return 'Its Shadowsocks plugin (${p.plugin}) cannot be '
        'applied by the bundled core.';
  }
  return null;
}

/// The visible warning for one refresh's set-aside items,
/// or '' when nothing was set aside. [unsupportedSchemes]
/// and [corruptSchemes] are SubResult's accounting;
/// [quarantinedCount] is fetched profiles set aside by
/// [importQuarantineReason]. Never quotes a config line
/// (they hold credentials) — schemes and counts only.
String importQuarantineWarning({
  required List<String> unsupportedSchemes,
  required List<String> corruptSchemes,
  required int quarantinedCount,
}) {
  final parts = <String>[];
  if (unsupportedSchemes.isNotEmpty) {
    parts.add(
      '${unsupportedSchemes.length} unsupported protocol '
      '${unsupportedSchemes.length == 1 ? 'scheme' : 'schemes'} '
      'set aside (${unsupportedSchemes.join(', ')})',
    );
  }
  if (corruptSchemes.isNotEmpty) {
    final tally = <String, int>{};
    for (final scheme in corruptSchemes) {
      tally[scheme] = (tally[scheme] ?? 0) + 1;
    }
    final named = tally.entries
        .map((e) => e.value == 1 ? e.key : '${e.key} ×${e.value}')
        .join(', ');
    parts.add(
      '${corruptSchemes.length} unreadable config '
      '${corruptSchemes.length == 1 ? 'line' : 'lines'} '
      'set aside ($named)',
    );
  }
  if (quarantinedCount > 0) {
    parts.add(
      '$quarantinedCount '
      '${quarantinedCount == 1 ? 'config' : 'configs'} '
      'quarantined — the core cannot run '
      '${quarantinedCount == 1 ? 'it' : 'them'} as fetched',
    );
  }
  if (parts.isEmpty) return '';
  return 'Import warning: ${parts.join('; ')}. '
      'The rest of the subscription imported normally.';
}

// ------------------------------------------------------------------
// #3 — usage ranking by node
// ------------------------------------------------------------------

/// The ranking window. [allTime] reads the per-profile
/// lifetime totals; the others read the traffic-history
/// hourly buckets (recorded only while the traffic
/// history toggle is on — an empty window says so in the
/// UI instead of inventing numbers).
enum UsageWindow { day, week, month, allTime }

extension UsageWindowX on UsageWindow {
  String get label => switch (this) {
    UsageWindow.day => 'Day',
    UsageWindow.week => 'Week',
    UsageWindow.month => 'Month',
    UsageWindow.allTime => 'All time',
  };

  int get spanMs => switch (this) {
    UsageWindow.day => 24 * 60 * 60 * 1000,
    UsageWindow.week => 7 * 24 * 60 * 60 * 1000,
    UsageWindow.month => 30 * 24 * 60 * 60 * 1000,
    UsageWindow.allTime => 0,
  };
}

/// One ranked node: its totals in the window and its
/// share of the window's whole traffic (the proxy-share
/// ring's number, per node).
class UsageRank {
  const UsageRank({
    required this.profile,
    required this.upBytes,
    required this.downBytes,
    required this.share,
  });

  final Profile profile;
  final int upBytes;
  final int downBytes;

  /// 0..1 of the window total; 0 when the window is empty.
  final double share;

  int get totalBytes => upBytes + downBytes;
}

/// Nodes ranked by traffic in [window], biggest first.
/// Zero-traffic nodes are omitted (a ranking of nothing
/// is noise). [bucketsOf] supplies the traffic-history
/// buckets per profile id for the bounded windows.
List<UsageRank> usageRanking(
  List<Profile> profiles, {
  required UsageWindow window,
  required int nowMs,
  List<TrafficBucket> Function(String profileId)? bucketsOf,
}) {
  final rows = <({Profile p, int up, int down})>[];
  for (final p in profiles) {
    int up;
    int down;
    if (window == UsageWindow.allTime) {
      up = p.totalUpBytes;
      down = p.totalDownBytes;
    } else {
      up = 0;
      down = 0;
      final cutoff = nowMs - window.spanMs;
      for (final b in bucketsOf?.call(p.id) ?? const <TrafficBucket>[]) {
        if (b.hourMs >= cutoff) {
          up += b.up;
          down += b.down;
        }
      }
    }
    if (up + down > 0) rows.add((p: p, up: up, down: down));
  }
  rows.sort((a, b) => (b.up + b.down).compareTo(a.up + a.down));
  final total = rows.fold<int>(0, (sum, r) => sum + r.up + r.down);
  return [
    for (final r in rows)
      UsageRank(
        profile: r.p,
        upBytes: r.up,
        downBytes: r.down,
        share: total > 0 ? (r.up + r.down) / total : 0,
      ),
  ];
}

// ------------------------------------------------------------------
// #6 — outbound quality history (memory: not sampled)
// ------------------------------------------------------------------

/// One outbound's quality summary from its delay
/// outcomes: success rate, mean/best/worst delay and
/// jitter (mean absolute step between consecutive
/// successes). Null fields when there is nothing to
/// measure — the dashboard shows "no tests yet", never
/// a fabricated zero.
class OutboundQuality {
  const OutboundQuality({
    required this.profile,
    required this.tests,
    required this.successRate,
    required this.meanMs,
    required this.bestMs,
    required this.worstMs,
    required this.jitterMs,
    required this.lastAtMs,
  });

  final Profile profile;
  final int tests;

  /// 0..1 over conclusive outcomes; null when none.
  final double? successRate;
  final int? meanMs;
  final int? bestMs;
  final int? worstMs;
  final int? jitterMs;
  final int lastAtMs;
}

OutboundQuality outboundQuality(Profile profile, List<DelayOutcome> outcomes) {
  final sorted = [...outcomes]..sort((a, b) => a.atMs.compareTo(b.atMs));
  final successes = [
    for (final o in sorted)
      if (o.isSuccess) o.delayMs,
  ];
  final conclusive = sorted.where((o) => !o.isInconclusive).length;
  int? jitter;
  if (successes.length >= 2) {
    var steps = 0;
    for (var i = 1; i < successes.length; i++) {
      steps += (successes[i] - successes[i - 1]).abs();
    }
    jitter = steps ~/ (successes.length - 1);
  }
  return OutboundQuality(
    profile: profile,
    tests: sorted.length,
    successRate: conclusive == 0 ? null : successes.length / conclusive,
    meanMs: successes.isEmpty
        ? null
        : successes.fold<int>(0, (a, b) => a + b) ~/ successes.length,
    bestMs: successes.isEmpty
        ? null
        : successes.reduce((a, b) => a < b ? a : b),
    worstMs: successes.isEmpty
        ? null
        : successes.reduce((a, b) => a > b ? a : b),
    jitterMs: jitter,
    lastAtMs: sorted.isEmpty ? 0 : sorted.last.atMs,
  );
}

/// Every profile with recorded outcomes, best quality
/// first (success rate, then mean delay). Profiles with
/// no outcomes are omitted.
List<OutboundQuality> outboundQualityRanking(
  List<Profile> profiles,
  Map<String, List<DelayOutcome>> outcomesByProfileId,
) {
  final rows = <OutboundQuality>[];
  for (final p in profiles) {
    final outcomes = outcomesByProfileId[p.id];
    if (outcomes == null || outcomes.isEmpty) continue;
    rows.add(outboundQuality(p, outcomes));
  }
  rows.sort((a, b) {
    final byRate = (b.successRate ?? -1).compareTo(a.successRate ?? -1);
    if (byRate != 0) return byRate;
    return (a.meanMs ?? 1 << 30).compareTo(b.meanMs ?? 1 << 30);
  });
  return rows;
}

// ------------------------------------------------------------------
// #11 — smart resolver pool for DNS tunnels
// ------------------------------------------------------------------

/// The pool candidates: the user's pool entries plus the
/// single configured resolver (always a candidate, so an
/// empty pool behaves exactly as before), deduped,
/// order-stable.
List<String> resolverPoolCandidates(XraySettings s) {
  final seen = <String>{};
  return [
    for (final r in [...s.dnsttResolverPool, s.dnsttResolver])
      if (r.trim().isNotEmpty && seen.add(r.trim())) r.trim(),
  ];
}

/// The resolver the pool picks: highest persisted score,
/// ties broken by pool order (the user's own ordering is
/// the prior). Null when no candidate exists.
String? pickPoolResolver(XraySettings s) {
  final candidates = resolverPoolCandidates(s);
  if (candidates.isEmpty) return null;
  var best = candidates.first;
  var bestScore = s.dnsttResolverScores[best] ?? 0;
  for (final c in candidates.skip(1)) {
    final score = s.dnsttResolverScores[c] ?? 0;
    if (score > bestScore) {
      best = c;
      bestScore = score;
    }
  }
  return best;
}

/// One connect outcome folded into a resolver's score:
/// success +1, failure −2 (a resolver that just failed
/// should yield to an untried one), clamped so ancient
/// history cannot outweigh recent behaviour forever.
int resolverScoreAfter(int score, {required bool success}) {
  final next = score + (success ? 1 : -2);
  return next.clamp(-10, 10);
}

// ------------------------------------------------------------------
// #15 — routing-data update skips unchanged files
// ------------------------------------------------------------------

enum GeoFileAction { alreadyUpToDate, install }

/// Whether the installed geo file must be (re)written:
/// with the hash check on, identical SHA-256 means
/// already up to date — the rewrite (megabytes) is
/// skipped, and a same-length-but-different installed
/// file (which the old length-only check passed
/// forever) is caught and replaced. With the check off,
/// the pre-2196 length rule decides.
GeoFileAction geoFileAction({
  required bool hashCheckEnabled,
  required List<int>? installedBytes,
  required List<int> bundledBytes,
}) {
  if (installedBytes == null) return GeoFileAction.install;
  if (!hashCheckEnabled) {
    return installedBytes.length == bundledBytes.length
        ? GeoFileAction.alreadyUpToDate
        : GeoFileAction.install;
  }
  return sha256Hex(installedBytes) == sha256Hex(bundledBytes)
      ? GeoFileAction.alreadyUpToDate
      : GeoFileAction.install;
}
