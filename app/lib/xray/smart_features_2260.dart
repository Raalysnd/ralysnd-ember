/// Build 2260 — owner-picked ALL 15 smart features.
///
/// Every gate is DEFAULT OFF (XraySettings.smart*2260 fields);
/// off = 2259 behaviour exactly. This file is the pure half:
/// the recorded-data model, its tolerant JSON codec, the
/// scoring/decision logic for every feature, and the
/// debounced local store. The controller owns only three
/// read-only hooks (ping outcome, exit-country stamp, poll
/// tick snapshot) — no engine connect path is touched.
///
/// Privacy law: everything recorded here is a local
/// aggregate. No destinations, no DNS names, no exit IP is
/// ever persisted (exit identity stays vault-only, LB8-3);
/// the passport stores country + time + profile name only,
/// is clearable, and never leaves the device. Network keys
/// arrive already hashed (persistedNetworkKey, LB8-2).
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../atomic_json_store.dart';

/// Feature 4's battery level read: the same app/android
/// `batteryStatus` channel the battery report uses
/// (battery_report.dart), read here so the controller hook
/// needs no UI-layer import. Null when the platform cannot
/// provide a level or the device is charging (a charging
/// window is not a drain measurement). Never throws.
Future<int?> smartBatteryLevel() async {
  try {
    final r = await const MethodChannel('app/android')
        .invokeMapMethod<String, Object?>('batteryStatus')
        .timeout(const Duration(seconds: 4));
    if (r?['charging'] == true) return null;
    final level = r?['level'];
    return level is int && level >= 0 && level <= 100 ? level : null;
  } catch (_) {
    return null;
  }
}

// ------------------------------------------------------------------
// Recorded data
// ------------------------------------------------------------------

/// One hour bucket of exit evidence for one country
/// (feature 1, exit time machine).
class HourBucket {
  HourBucket({
    this.ok = 0,
    this.fail = 0,
    this.pingSum = 0,
    this.pingCount = 0,
  });
  int ok;
  int fail;
  int pingSum;
  int pingCount;

  int get samples => ok + fail;
  double? get successRate => samples == 0 ? null : ok / samples;
  int? get meanPingMs => pingCount == 0 ? null : pingSum ~/ pingCount;

  Map<String, Object?> toJson() => {
    'ok': ok,
    'fail': fail,
    'ps': pingSum,
    'pc': pingCount,
  };

  static HourBucket fromJson(Object? raw) {
    if (raw is! Map) return HourBucket();
    int v(String k) => raw[k] is num ? (raw[k] as num).toInt() : 0;
    return HourBucket(
      ok: math.max(0, v('ok')),
      fail: math.max(0, v('fail')),
      pingSum: math.max(0, v('ps')),
      pingCount: math.max(0, v('pc')),
    );
  }
}

/// One recent outcome in a profile's DNA trail.
class DnaEvent {
  const DnaEvent({required this.atMs, required this.ok, this.pingMs = -1});
  final int atMs;
  final bool ok;
  final int pingMs;

  Map<String, Object?> toJson() => {'at': atMs, 'ok': ok, 'p': pingMs};

  static DnaEvent? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final at = raw['at'];
    if (at is! num) return null;
    return DnaEvent(
      atMs: at.toInt(),
      ok: raw['ok'] == true,
      pingMs: raw['p'] is num ? (raw['p'] as num).toInt() : -1,
    );
  }
}

/// Per-profile survival record (features 2 DNA, 11 weather,
/// 8 graveyard streak, 9 call-safe jitter).
class ProfileDna {
  ProfileDna({
    this.ok = 0,
    this.fail = 0,
    this.pingSum = 0,
    this.pingCount = 0,
    this.lastOkMs = 0,
    this.lastFailMs = 0,
    this.failStreak = 0,
    this.quarantinedAtMs = 0,
    this.lastRecheckMs = 0,
    List<DnaEvent>? recent,
  }) : recent = recent ?? [];

  int ok;
  int fail;
  int pingSum;
  int pingCount;
  int lastOkMs;
  int lastFailMs;

  /// Consecutive failures since the last success (graveyard).
  int failStreak;

  /// When the graveyard quarantined this profile (0 = not
  /// quarantined by the graveyard).
  int quarantinedAtMs;

  /// Last graveyard auto-recheck attempt.
  int lastRecheckMs;

  /// Newest last, capped at [dnaRecentCap].
  final List<DnaEvent> recent;

  static const dnaRecentCap = 40;

  int get samples => ok + fail;
  double? get successRate => samples == 0 ? null : ok / samples;
  int? get meanPingMs => pingCount == 0 ? null : pingSum ~/ pingCount;

  void record({required bool ok, required int pingMs, required int atMs}) {
    if (ok) {
      this.ok++;
      lastOkMs = atMs;
      failStreak = 0;
      if (pingMs >= 0) {
        pingSum += pingMs;
        pingCount++;
      }
    } else {
      fail++;
      lastFailMs = atMs;
      failStreak++;
    }
    recent.add(DnaEvent(atMs: atMs, ok: ok, pingMs: ok ? pingMs : -1));
    if (recent.length > dnaRecentCap) {
      recent.removeRange(0, recent.length - dnaRecentCap);
    }
  }

  Map<String, Object?> toJson() => {
    'ok': ok,
    'fail': fail,
    'ps': pingSum,
    'pc': pingCount,
    'lo': lastOkMs,
    'lf': lastFailMs,
    'streak': failStreak,
    'qa': quarantinedAtMs,
    'rc': lastRecheckMs,
    'recent': [for (final e in recent) e.toJson()],
  };

  static ProfileDna fromJson(Object? raw) {
    if (raw is! Map) return ProfileDna();
    int v(String k) => raw[k] is num ? (raw[k] as num).toInt() : 0;
    final recent = <DnaEvent>[];
    final rawRecent = raw['recent'];
    if (rawRecent is List) {
      for (final e in rawRecent) {
        final ev = DnaEvent.fromJson(e);
        if (ev != null) recent.add(ev);
      }
    }
    return ProfileDna(
      ok: math.max(0, v('ok')),
      fail: math.max(0, v('fail')),
      pingSum: math.max(0, v('ps')),
      pingCount: math.max(0, v('pc')),
      lastOkMs: v('lo'),
      lastFailMs: v('lf'),
      failStreak: math.max(0, v('streak')),
      quarantinedAtMs: v('qa'),
      lastRecheckMs: v('rc'),
      recent: recent.length > dnaRecentCap
          ? recent.sublist(recent.length - dnaRecentCap)
          : recent,
    );
  }
}

/// One exit-passport entry (feature 13). Country + time +
/// profile name only — the exit IP is never stored.
class PassportEntry {
  const PassportEntry({
    required this.atMs,
    required this.country,
    required this.profileName,
  });
  final int atMs;
  final String country;
  final String profileName;

  Map<String, Object?> toJson() => {
    'at': atMs,
    'cc': country,
    'name': profileName,
  };

  static PassportEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final at = raw['at'];
    final cc = raw['cc'];
    if (at is! num || cc is! String || cc.isEmpty) return null;
    return PassportEntry(
      atMs: at.toInt(),
      country: cc.toUpperCase(),
      profileName: raw['name'] is String ? raw['name'] as String : '',
    );
  }
}

/// Battery-vs-traffic aggregate for one engine label
/// (feature 4). [drainedPct] is whole-device battery
/// percent points drained while that engine's session was
/// the live one; [bytes] is the traffic that moved in the
/// same windows. Honest scope: the device battery is
/// shared, so this is an estimate, labelled as such.
class BatteryGb {
  BatteryGb({this.drainedPct = 0, this.bytes = 0, this.windows = 0});
  double drainedPct;
  int bytes;
  int windows;

  /// Percent per gigabyte, or null until at least
  /// [batteryGbMinBytes] moved and a real drain was seen.
  double? get pctPerGb {
    if (bytes < batteryGbMinBytes || drainedPct <= 0) return null;
    return drainedPct / (bytes / 1000000000.0);
  }

  static const batteryGbMinBytes = 50 * 1000 * 1000;

  Map<String, Object?> toJson() => {
    'pct': drainedPct,
    'bytes': bytes,
    'w': windows,
  };

  static BatteryGb fromJson(Object? raw) {
    if (raw is! Map) return BatteryGb();
    return BatteryGb(
      drainedPct: raw['pct'] is num
          ? math.max(0.0, (raw['pct'] as num).toDouble())
          : 0,
      bytes: raw['bytes'] is num
          ? math.max(0, (raw['bytes'] as num).toInt())
          : 0,
      windows: raw['w'] is num ? math.max(0, (raw['w'] as num).toInt()) : 0,
    );
  }
}

/// The whole recorded smart-features document.
class SmartData {
  SmartData();

  /// country → 24 hour buckets (feature 1).
  final Map<String, List<HourBucket>> hourBuckets = {};

  /// profileId → DNA (features 2/8/9/11).
  final Map<String, ProfileDna> dna = {};

  /// Newest last, capped (feature 13).
  final List<PassportEntry> passport = [];
  static const passportCap = 200;

  /// engine label → battery aggregate (feature 4).
  final Map<String, BatteryGb> batteryGb = {};

  /// hashed network key → profileId proven on it (feature 7).
  final Map<String, String> ispMemory = {};

  /// Feature 3: the prepared fallback, '' = none.
  String guardianPreparedId = '';
  int guardianPreparedAtMs = 0;
  String guardianReason = '';

  /// Feature 10: the locked profile + its ping at lock time.
  String gameLockId = '';
  int gameLockPingMs = -1;
  int gameLockAtMs = 0;

  /// Feature 9: the chosen call-safe profile + its jitter.
  String callSafeId = '';
  int callSafeJitterMs = -1;
  int callSafeAtMs = 0;

  /// Feature 12: last stealth rotation, 'yyyy-mm-dd-hh'.
  String stealthLastRotationKey = '';

  /// Feature 15: last self-healing subscription report.
  String subHealReport = '';
  int subHealAtMs = 0;

  /// Feature 13 alert: set when the exit country changed
  /// unexpectedly; cleared when the user opens the page.
  String passportAlert = '';

  Map<String, Object?> toJson() => {
    'v': 1,
    'hours': {
      for (final e in hourBuckets.entries)
        e.key: [for (final b in e.value) b.toJson()],
    },
    'dna': {for (final e in dna.entries) e.key: e.value.toJson()},
    'passport': [for (final p in passport) p.toJson()],
    'batteryGb': {for (final e in batteryGb.entries) e.key: e.value.toJson()},
    'isp': ispMemory,
    'guardianId': guardianPreparedId,
    'guardianAt': guardianPreparedAtMs,
    'guardianReason': guardianReason,
    'gameLockId': gameLockId,
    'gameLockPing': gameLockPingMs,
    'gameLockAt': gameLockAtMs,
    'callSafeId': callSafeId,
    'callSafeJitter': callSafeJitterMs,
    'callSafeAt': callSafeAtMs,
    'stealthKey': stealthLastRotationKey,
    'subHealReport': subHealReport,
    'subHealAt': subHealAtMs,
    'passportAlert': passportAlert,
  };

  static SmartData fromJson(Map<String, dynamic>? raw) {
    final d = SmartData();
    if (raw == null) return d;
    final hours = raw['hours'];
    if (hours is Map) {
      hours.forEach((k, v) {
        if (k is! String || v is! List) return;
        final buckets = List<HourBucket>.generate(
          24,
          (i) => i < v.length ? HourBucket.fromJson(v[i]) : HourBucket(),
        );
        d.hourBuckets[k.toUpperCase()] = buckets;
      });
    }
    final dna = raw['dna'];
    if (dna is Map) {
      dna.forEach((k, v) {
        if (k is String && k.isNotEmpty) d.dna[k] = ProfileDna.fromJson(v);
      });
    }
    final passport = raw['passport'];
    if (passport is List) {
      for (final e in passport) {
        final p = PassportEntry.fromJson(e);
        if (p != null) d.passport.add(p);
      }
      if (d.passport.length > passportCap) {
        d.passport.removeRange(0, d.passport.length - passportCap);
      }
    }
    final bg = raw['batteryGb'];
    if (bg is Map) {
      bg.forEach((k, v) {
        if (k is String && k.isNotEmpty) d.batteryGb[k] = BatteryGb.fromJson(v);
      });
    }
    final isp = raw['isp'];
    if (isp is Map) {
      isp.forEach((k, v) {
        if (k is String && v is String && v.isNotEmpty) d.ispMemory[k] = v;
      });
    }
    String s(String k) => raw[k] is String ? raw[k] as String : '';
    int n(String k) => raw[k] is num ? (raw[k] as num).toInt() : 0;
    d.guardianPreparedId = s('guardianId');
    d.guardianPreparedAtMs = n('guardianAt');
    d.guardianReason = s('guardianReason');
    d.gameLockId = s('gameLockId');
    d.gameLockPingMs = raw['gameLockPing'] is num ? n('gameLockPing') : -1;
    d.gameLockAtMs = n('gameLockAt');
    d.callSafeId = s('callSafeId');
    d.callSafeJitterMs = raw['callSafeJitter'] is num
        ? n('callSafeJitter')
        : -1;
    d.callSafeAtMs = n('callSafeAt');
    d.stealthLastRotationKey = s('stealthKey');
    d.subHealReport = s('subHealReport');
    d.subHealAtMs = n('subHealAt');
    d.passportAlert = s('passportAlert');
    return d;
  }

  /// Drops records for profiles that no longer exist, so
  /// the file cannot grow without bound across refreshes.
  void pruneToProfiles(Set<String> liveIds) {
    dna.removeWhere((id, _) => !liveIds.contains(id));
    ispMemory.removeWhere((_, id) => !liveIds.contains(id));
    if (!liveIds.contains(guardianPreparedId)) guardianPreparedId = '';
    if (!liveIds.contains(gameLockId)) gameLockId = '';
    if (!liveIds.contains(callSafeId)) callSafeId = '';
  }
}

// ------------------------------------------------------------------
// Feature logic (pure)
// ------------------------------------------------------------------

/// Feature 1: the best recorded hour for [country] — the
/// hour bucket with the highest success rate among buckets
/// with at least [minSamples], ties broken by lower mean
/// ping, then by more samples. Null = not enough data yet.
({int hour, HourBucket bucket})? bestHourFor(
  SmartData data,
  String country, {
  int minSamples = 3,
}) {
  final buckets = data.hourBuckets[country.toUpperCase()];
  if (buckets == null) return null;
  ({int hour, HourBucket bucket})? best;
  for (var h = 0; h < 24; h++) {
    final b = buckets[h];
    if (b.samples < minSamples) continue;
    if (best == null) {
      best = (hour: h, bucket: b);
      continue;
    }
    final cur = best.bucket;
    final rateB = b.successRate ?? 0;
    final rateCur = cur.successRate ?? 0;
    final better =
        rateB > rateCur ||
        (rateB == rateCur &&
            (b.meanPingMs ?? 1 << 30) < (cur.meanPingMs ?? 1 << 30)) ||
        (rateB == rateCur &&
            b.meanPingMs == cur.meanPingMs &&
            b.samples > cur.samples);
    if (better) best = (hour: h, bucket: b);
  }
  return best;
}

/// Feature 2: survival score 0..100, or null with no data.
/// Success rate dominates; mean ping and recency adjust.
/// A profile with 1 lucky success must not outrank one
/// with 100: the rate is shrunk toward 0.5 by sample size
/// (Bayesian prior of 4 pseudo-samples).
double? dnaScore(ProfileDna? dna, {required int nowMs}) {
  if (dna == null || dna.samples == 0) return null;
  final shrunkRate = (dna.ok + 2) / (dna.samples + 4);
  var score = shrunkRate * 80;
  final ping = dna.meanPingMs;
  if (ping != null) {
    // 0 ms → +20, 200 ms → +10, 400+ ms → +0.
    score += math.max(0.0, 20 - ping / 20.0);
  } else {
    score += 5;
  }
  // A long-dead profile (no success in 7 days with
  // failures since, or no success at all in 30 days) is
  // not surviving, whatever its history says.
  if (dna.lastOkMs > 0 &&
      ((nowMs - dna.lastOkMs > 7 * 24 * 3600 * 1000 &&
              dna.lastFailMs > dna.lastOkMs) ||
          nowMs - dna.lastOkMs > 30 * 24 * 3600 * 1000)) {
    score *= 0.5;
  }
  return score.clamp(0, 100).toDouble();
}

/// Feature 9: jitter = mean absolute difference between
/// consecutive successful pings in the recent trail.
/// Null with fewer than 3 successful pings.
int? jitterOf(ProfileDna? dna) {
  if (dna == null) return null;
  final pings = [
    for (final e in dna.recent)
      if (e.ok && e.pingMs >= 0) e.pingMs,
  ];
  if (pings.length < 3) return null;
  var sum = 0;
  for (var i = 1; i < pings.length; i++) {
    sum += (pings[i] - pings[i - 1]).abs();
  }
  return sum ~/ (pings.length - 1);
}

/// Feature 11: weather risk label from the recent trail's
/// trend. Compares the newer half against the older half:
/// success-rate slope and ping slope. 'unknown' until at
/// least 6 events are recorded.
String weatherRisk(ProfileDna? dna) {
  if (dna == null || dna.recent.length < 6) return 'unknown';
  final half = dna.recent.length ~/ 2;
  final older = dna.recent.sublist(0, half);
  final newer = dna.recent.sublist(half);
  double rate(List<DnaEvent> es) =>
      es.isEmpty ? 0 : es.where((e) => e.ok).length / es.length;
  double? meanPing(List<DnaEvent> es) {
    final ps = [
      for (final e in es)
        if (e.ok && e.pingMs >= 0) e.pingMs,
    ];
    if (ps.isEmpty) return null;
    return ps.reduce((a, b) => a + b) / ps.length;
  }

  final rateSlope = rate(newer) - rate(older);
  final pingOld = meanPing(older);
  final pingNew = meanPing(newer);
  final pingWorse =
      pingOld != null && pingNew != null && pingNew > pingOld * 1.5 + 30;
  if (rate(newer) < 0.34 || rateSlope < -0.34) return 'storm';
  if (rateSlope < -0.15 || pingWorse) return 'rain';
  if (rateSlope > 0.15 && !pingWorse) return 'clearing';
  return 'stable';
}

/// Feature 8: should the graveyard quarantine this profile
/// now? [threshold] consecutive failures, and it is not
/// already quarantined by the graveyard.
bool graveyardShouldQuarantine(ProfileDna dna, {required int threshold}) =>
    dna.failStreak >= math.max(1, threshold) && dna.quarantinedAtMs == 0;

/// Feature 8: is a quarantined profile due its periodic
/// recheck? Bounded: at most once per [intervalMs].
bool graveyardRecheckDue(
  ProfileDna dna, {
  required int nowMs,
  int intervalMs = 6 * 3600 * 1000,
}) {
  if (dna.quarantinedAtMs <= 0) return false;
  // Build 2261 (A-L1): due is measured from the LATER of
  // quarantine and the last conclusive recheck — a fresh
  // burial (lastRecheckMs still 0) is not instantly due.
  final since = math.max(dna.quarantinedAtMs, dna.lastRecheckMs);
  return nowMs - since >= intervalMs;
}

/// Feature 3/9/10 shared pick: the best fallback candidate
/// by DNA score among [candidateIds] (excluding [excludeId]
/// and quarantined profiles), falling back to lowest known
/// delay when no DNA exists yet. [delayOf] returns -1 for
/// untested. Null when nothing qualifies.
String? bestFallbackId({
  required SmartData data,
  required Iterable<String> candidateIds,
  required String excludeId,
  required Set<String> quarantinedIds,
  required int Function(String id) delayOf,
  required int nowMs,
}) {
  String? best;
  var bestScore = -1.0;
  String? bestByDelay;
  var bestDelay = 1 << 30;
  for (final id in candidateIds) {
    if (id == excludeId || quarantinedIds.contains(id)) continue;
    final score = dnaScore(data.dna[id], nowMs: nowMs);
    if (score != null && score > bestScore) {
      bestScore = score;
      best = id;
    }
    final delay = delayOf(id);
    if (delay >= 0 && delay < bestDelay) {
      bestDelay = delay;
      bestByDelay = id;
    }
  }
  return best ?? bestByDelay;
}

/// Feature 9: the call-safe pick — lowest jitter among
/// profiles with a measured jitter, mean ping as tiebreak.
/// Null when no profile has enough ping history.
({String id, int jitterMs})? callSafePick({
  required SmartData data,
  required Iterable<String> candidateIds,
  required Set<String> quarantinedIds,
}) {
  ({String id, int jitterMs})? best;
  var bestPing = 1 << 30;
  for (final id in candidateIds) {
    if (quarantinedIds.contains(id)) continue;
    final dna = data.dna[id];
    final jitter = jitterOf(dna);
    if (jitter == null) continue;
    final ping = dna?.meanPingMs ?? 1 << 30;
    if (best == null ||
        jitter < best.jitterMs ||
        (jitter == best.jitterMs && ping < bestPing)) {
      best = (id: id, jitterMs: jitter);
      bestPing = ping;
    }
  }
  return best;
}

/// Feature 10: has the locked profile degraded beyond the
/// re-evaluation threshold? Degraded = current ping is
/// more than 1.5× the locked ping + 50 ms, or the lock's
/// profile is failing (streak ≥ 2).
bool gameLockDegraded({
  required int lockedPingMs,
  required int currentPingMs,
  required int failStreak,
}) {
  if (failStreak >= 2) return true;
  if (lockedPingMs < 0 || currentPingMs < 0) return false;
  return currentPingMs > lockedPingMs * 1.5 + 50;
}

/// Feature 12: is a stealth rotation due at [now]? Due
/// when the current hour is in [hours] and no rotation was
/// recorded for this exact date+hour yet.
bool stealthRotationDue({
  required List<int> hours,
  required DateTime now,
  required String lastRotationKey,
}) {
  if (hours.isEmpty || !hours.contains(now.hour)) return false;
  return stealthRotationKey(now) != lastRotationKey;
}

String stealthRotationKey(DateTime t) =>
    '${t.year}-${t.month}-${t.day}-${t.hour}';

/// Feature 12: the next stealth profile — the first
/// candidate (by DNA score) whose protocol differs from
/// [currentProtocol], so the visible protocol preference
/// actually rotates. Falls back to the best other profile.
String? stealthNextId({
  required SmartData data,
  required List<({String id, String protocol})> candidates,
  required String currentId,
  required String currentProtocol,
  required Set<String> quarantinedIds,
  required int nowMs,
}) {
  final others = [
    for (final c in candidates)
      if (c.id != currentId && !quarantinedIds.contains(c.id)) c,
  ];
  if (others.isEmpty) return null;
  final different = [
    for (final c in others)
      if (c.protocol != currentProtocol) c,
  ];
  final pool = different.isNotEmpty ? different : others;
  pool.sort((a, b) {
    final sa = dnaScore(data.dna[a.id], nowMs: nowMs) ?? -1;
    final sb = dnaScore(data.dna[b.id], nowMs: nowMs) ?? -1;
    return sb.compareTo(sa);
  });
  return pool.first.id;
}

/// Feature 13: record an exit-country observation.
/// Returns an alert sentence when the country changed
/// suddenly (different country within [suddenWindowMs] of
/// the previous entry, same profile name), else null.
/// Consecutive entries with the same country collapse.
String? passportRecord(
  SmartData data, {
  required String country,
  required String profileName,
  required int atMs,
  int suddenWindowMs = 3600 * 1000,
}) {
  final cc = country.toUpperCase();
  if (cc.isEmpty) return null;
  final last = data.passport.isEmpty ? null : data.passport.last;
  if (last != null && last.country == cc && last.profileName == profileName) {
    return null;
  }
  data.passport.add(
    PassportEntry(atMs: atMs, country: cc, profileName: profileName),
  );
  if (data.passport.length > SmartData.passportCap) {
    data.passport.removeRange(0, data.passport.length - SmartData.passportCap);
  }
  if (last != null &&
      last.country != cc &&
      last.profileName == profileName &&
      atMs - last.atMs <= suddenWindowMs) {
    return 'Exit country changed suddenly: ${last.country} → $cc '
        'on the same config ($profileName).';
  }
  return null;
}

/// Feature 5: route-map lines from real session state.
/// Pure formatting so the page and tests share it.
List<String> routeMapLines({
  required bool running,
  required bool verified,
  required String profileName,
  required String protocolLabel,
  required String exitCountry,
  required String exitIp,
  required String chainText,
}) {
  if (!running) {
    return const [
      'No session is running — connect first, then the route shows here.',
    ];
  }
  return [
    'Config: $profileName ($protocolLabel)',
    'Path: $chainText',
    'Exit country: ${exitCountry.isEmpty ? 'not measured yet' : exitCountry}',
    'Exit IP: ${exitIp.isEmpty ? 'not measured yet' : exitIp}',
    verified
        ? 'Traffic proof: verified through the tunnel'
        : 'Traffic proof: not verified yet',
  ];
}

/// Feature 15: the plain-words report of which path served
/// a subscription refresh.
String subHealReportText({
  required String subName,
  required String transportUsed,
  required List<String> failedTransports,
  // Build 2261 (A-M1): true when a mirror address exists
  // but the strict fetch policy kept the mirror leg out —
  // the report says so instead of implying it was tried.
  bool mirrorSkippedStrict = false,
}) {
  final via = switch (transportUsed) {
    'direct' => 'direct connection',
    'mirror' => 'the mirror (fallback) address',
    'via-tunnel' => 'the running tunnel',
    _ => transportUsed,
  };
  final failed = failedTransports.isEmpty
      ? ''
      : ' Failed first: ${failedTransports.join(', ')}.';
  final skipped = mirrorSkippedStrict
      ? ' The mirror address was not tried: the strict '
            'fetch policy allows tunnel-only downloads.'
      : '';
  return '$subName refreshed via $via.$failed$skipped';
}

/// Build 2261 (B-M2): vault export password rules, pure so
/// the page and tests share them. Returns a problem code
/// ('too-short' / 'mismatch') or null when acceptable.
/// Import is unchanged (any password may be tried there).
String? vaultExportPasswordProblem(String password, String confirm) {
  if (password.length < 8) return 'too-short';
  if (password != confirm) return 'mismatch';
  return null;
}

// ------------------------------------------------------------------
// Store (debounced, lazy)
// ------------------------------------------------------------------

/// Owns [SmartData] + its file. Loaded lazily on first
/// use (only when a smart gate is on, so a default install
/// never reads or writes this file); writes are debounced
/// and coalesced — a ping sweep recording 200 outcomes
/// causes ONE write, not 200 (optimization, build 2260).
class SmartStore {
  SmartStore({required this.file});

  final File file;
  SmartData data = SmartData();
  bool _loaded = false;
  bool _dirty = false;
  Timer? _flushTimer;
  AtomicJsonStore? _atomic;

  /// Build 2261 (A-M2): the in-flight load, memoized — every
  /// concurrent caller awaits the SAME load instead of a
  /// second read racing in and overwriting mutations the
  /// first caller already made on the loaded document.
  Future<void>? _loadFuture;

  /// Write count, for tests/measurements.
  int writeCount = 0;

  /// Build 2261 (A-M4): document encodes performed by
  /// [flush], for tests/measurements — a flush with
  /// nothing dirty must not encode at all.
  int encodeCount = 0;

  bool get loaded => _loaded;

  Future<void> ensureLoaded() => _loadFuture ??= _load();

  Future<void> _load() async {
    _atomic = AtomicJsonStore(file);
    try {
      final doc = await _atomic!.read();
      data = SmartData.fromJson(doc);
    } catch (_) {
      // A damaged smart file must never take the app down;
      // AtomicJsonStore already quarantined the bytes.
      data = SmartData();
    }
    _loaded = true;
    // Anything dirtied while the load was in flight is
    // flushed now that the real document is in place —
    // never written over the file before the load landed.
    if (_dirty) markDirty();
  }

  /// Build 2262 (scan 12): bumped by every [markDirty], so
  /// a flush only clears the dirty flag for the snapshot
  /// it actually wrote — a mutation landing during the
  /// write stays dirty for the next flush.
  int _dirtyGen = 0;

  /// Build 2262 (scan 12): the in-flight flush, coalesced —
  /// concurrent flush calls share one write instead of
  /// racing two encodes/writes of the same document.
  Future<void>? _flushFuture;

  /// Marks the document dirty and arms the debounce.
  void markDirty() {
    _dirty = true;
    _dirtyGen++;
    _flushTimer ??= Timer(const Duration(seconds: 2), () {
      _flushTimer = null;
      unawaited(flush());
    });
  }

  Future<void> flush() {
    final inFlight = _flushFuture;
    if (inFlight != null) return inFlight;
    final future = _flushOnce();
    _flushFuture = future;
    future.then(
      (_) {
        if (identical(_flushFuture, future)) _flushFuture = null;
      },
      onError: (_) {
        if (identical(_flushFuture, future)) _flushFuture = null;
      },
    );
    return future;
  }

  Future<void> _flushOnce() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    // Build 2261 (A-M2): a flush racing the load waits for
    // it — the pre-load empty document must never overwrite
    // the file. With no load ever started, flush is a no-op
    // and the dirty flag stands for after the load.
    final loading = _loadFuture;
    if (loading != null && !_loaded) await loading;
    if (!_dirty || !_loaded) return;
    final gen = _dirtyGen;
    _atomic ??= AtomicJsonStore(file);
    writeCount++;
    encodeCount++;
    try {
      await _atomic!.write(data.toJson().cast<String, dynamic>());
    } catch (_) {
      // Build 2262 (scan 12): a failed write keeps the
      // dirty flag (the next markDirty/flush retries) and
      // never escapes as an unhandled error from the
      // debounce timer's unawaited flush.
      return;
    }
    // Clear dirty ONLY after a confirmed write of this
    // snapshot: AtomicJsonStore reports failure via
    // lastWriteError instead of throwing, and a mutation
    // during the write (gen moved) is not yet persisted.
    if (_atomic!.lastWriteError == null && gen == _dirtyGen) {
      _dirty = false;
    }
  }

  void dispose() {
    _flushTimer?.cancel();
    _flushTimer = null;
  }
}
