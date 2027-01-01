/// Build 2245 (owner pick 2026-12-25, feature 13): Add
/// detour — bulk chain mode.
///
/// No detour existed in the app before this build (the
/// chain builder chains an underlay ENGINE under one
/// config; a config could not carry another config). This
/// module is the pure half: chain resolution, cycle and
/// eligibility checks, and the bulk apply with its two
/// modes:
///
///  - replace: the target's detour becomes the picked
///    profile, whatever chain it had before;
///  - addToAll: the picked profile is appended at the END
///    of the target's existing chain (the target keeps its
///    current detour; the picked one becomes the new first
///    hop). A target whose chain tail is shared with a
///    profile outside the selection is skipped — appending
///    there would silently re-route the other profile too.
///
/// Direction (sing-box `detour`): profile P with detour D
/// dials P's server THROUGH D, so traffic runs
/// device → D → … → P → internet. [detourPathText] shows
/// exactly that order.
///
/// Eligibility is honest about the machinery: the detour
/// rides the Xray core's dialerProxy, so both the target
/// and every hop must be core-served profiles. A
/// sidecar-served target or hop is skipped with a named
/// reason, never half-applied.
library;

import 'xray_models.dart';

enum BulkDetourMode { replace, addToAll }

/// Why one target was skipped by a bulk apply.
enum DetourSkip {
  /// Target or a hop is served by a sidecar engine; the
  /// Xray dialerProxy chain cannot carry it.
  sidecarServed,

  /// The apply would close a detour cycle.
  cycle,

  /// addToAll: the chain tail is shared with a profile
  /// outside the selection.
  sharedTail,

  /// The picked detour is the target itself, or already
  /// in its chain.
  alreadyThere,

  /// The target or detour no longer exists.
  missing,
}

class BulkDetourResult {
  const BulkDetourResult({required this.applied, required this.skipped});

  /// Target ids whose chain changed.
  final List<String> applied;

  /// Target id → why it was skipped.
  final Map<String, DetourSkip> skipped;
}

/// The detour chain of [p] in dial order: the first hop
/// first (p.detour, then its detour, …). Stops at a
/// missing profile, a self-reference or a cycle — a
/// corrupt store yields the readable prefix, never a hang.
/// [broken] reports that the stored chain did not end
/// cleanly (missing/cyclic hop), so callers can refuse
/// instead of dialing a shortened chain in silence.
({List<Profile> chain, bool broken}) resolveDetourChain(
  Profile p,
  Map<String, Profile> byId,
) {
  final chain = <Profile>[];
  final seen = {p.id};
  var cursor = p;
  while (cursor.detourProfileId.isNotEmpty) {
    final next = byId[cursor.detourProfileId];
    if (next == null || !seen.add(next.id)) {
      return (chain: chain, broken: true);
    }
    chain.add(next);
    cursor = next;
  }
  return (chain: chain, broken: false);
}

/// True when [p] can ride / carry a detour chain: the Xray
/// core serves it directly (buildOutbound's set, minus the
/// per-profile Hysteria2 sidecar diversion) over TCP.
/// WireGuard and Hysteria2 are UDP dials — the core's
/// dialerProxy is a TCP dialer chain, so a detour under
/// them would be silently unapplied; they are refused
/// here instead of faked. Build 2259 (scan H1):
/// Shadowsocks is refused too — the core's SS outbound
/// ignores dialerProxy (proven 2256), so an SS target
/// would dial direct from Iran while claiming the chain,
/// and an SS hop carrying its own detour would do the
/// same. Plain SS (no detour) is untouched.
bool detourEligible(Profile p) =>
    p.protocol.supportedByCore &&
    !p.servedBySidecar &&
    p.protocol != Protocol.wireguard &&
    p.protocol != Protocol.hysteria2 &&
    p.protocol != Protocol.shadowsocks;

/// Build 2249 (owner: WG exit change): a plain WireGuard
/// profile CAN be the entry hop — the exit profile's TCP
/// dial rides through the WG outbound (the sing-box
/// detour-to-endpoint shape). It still cannot be the
/// TARGET (its own UDP peer dial cannot ride a TCP
/// dialerProxy), and AmneziaWG parameters refuse: the
/// Xray WG outbound has no AWG fields, so chaining an
/// AWG profile would silently dial plain WG.
bool detourHopEligible(Profile p) =>
    detourEligible(p) ||
    (p.protocol == Protocol.wireguard &&
        // Build 2262 (scan 13): WG only as the final stored
        // hop (the entry dial, chain tail). A WG hop with
        // its OWN detour cannot ride it — its UDP peer dial
        // ignores dialerProxy and goes direct, silently
        // skipping the rest of the chain.
        p.detourProfileId.isEmpty &&
        p.awgJc.isEmpty &&
        p.awgJmin.isEmpty &&
        p.awgJmax.isEmpty &&
        p.awgS1.isEmpty &&
        p.awgS2.isEmpty &&
        p.awgH1.isEmpty &&
        p.awgH2.isEmpty &&
        p.awgH3.isEmpty &&
        p.awgH4.isEmpty);

/// The resulting traffic path for [p] as one line:
/// "You → hop → … → P (exit)". With [extraHop] the path
/// shows the would-be chain after appending that hop at
/// the front of the dial (addToAll preview); with
/// [replaceWith] it shows the replace-mode result.
String detourPathText(
  Profile p,
  Map<String, Profile> byId, {
  Profile? extraHop,
  Profile? replaceWith,
  String youLabel = 'You',
  String exitLabel = 'exit',
}) {
  final List<Profile> hops;
  if (replaceWith != null) {
    hops = [
      ...resolveDetourChain(replaceWith, byId).chain.reversed,
      replaceWith,
    ];
  } else {
    hops = [
      if (extraHop != null) ...[
        ...resolveDetourChain(extraHop, byId).chain.reversed,
        extraHop,
      ],
      ...resolveDetourChain(p, byId).chain.reversed,
    ];
  }
  // Dial order is device → first hop → … → p. The stored
  // chain lists p's detour first, which is the LAST hop
  // before p; reversed() above puts the first hop first.
  final names = [
    youLabel,
    for (final h in hops) h.displayName,
    '${p.displayName} ($exitLabel)',
  ];
  return names.join(' → ');
}

/// Applies [detourId] to every target in [targetIds] under
/// [mode], mutating the profiles in [profiles] in place.
/// Pure bookkeeping — persistence is the caller's save.
BulkDetourResult applyBulkDetour({
  required List<Profile> profiles,
  required List<String> targetIds,
  required String detourId,
  required BulkDetourMode mode,
}) {
  final byId = {for (final p in profiles) p.id: p};
  final detour = byId[detourId];
  final applied = <String>[];
  final skipped = <String, DetourSkip>{};
  final selected = targetIds.toSet();
  // Chain snapshot: a shared tail appended for one selected
  // target changes its selected siblings' paths too — they
  // count as applied, not as "already there".
  String chainKey(Profile p) =>
      resolveDetourChain(p, byId).chain.map((h) => h.id).join('/');
  final before = {
    for (final id in targetIds)
      if (byId[id] != null) id: chainKey(byId[id]!),
  };
  for (final id in targetIds) {
    final target = byId[id];
    if (target == null || detour == null) {
      skipped[id] = DetourSkip.missing;
      continue;
    }
    if (id == detourId) {
      skipped[id] = DetourSkip.alreadyThere;
      continue;
    }
    final detourChain = resolveDetourChain(detour, byId);
    if (!detourEligible(target) ||
        !detourHopEligible(detour) ||
        detourChain.chain.any((h) => !detourHopEligible(h))) {
      skipped[id] = DetourSkip.sidecarServed;
      continue;
    }
    // Build 2262 (scan 13): the target's EXISTING chain
    // hops were never eligibility-checked — addToAll
    // preserved (and appended under) a chain whose hops
    // dial direct. Every existing hop must be eligible,
    // and addToAll may not append under a WireGuard tail
    // (that would give WG its own detour, which it
    // cannot ride — see detourHopEligible).
    final existingChain = resolveDetourChain(target, byId);
    if (mode == BulkDetourMode.addToAll &&
        (existingChain.chain.any((h) => !detourHopEligible(h)) ||
            (existingChain.chain.isNotEmpty &&
                existingChain.chain.last.protocol ==
                    Protocol.wireguard))) {
      skipped[id] = DetourSkip.sidecarServed;
      continue;
    }
    // A cycle closes when the target is reachable from the
    // detour (detour → … → target → detour).
    if (detourChain.chain.any((h) => h.id == id)) {
      skipped[id] = DetourSkip.cycle;
      continue;
    }
    final existing = resolveDetourChain(target, byId);
    if (existing.chain.any((h) => h.id == detourId)) {
      skipped[id] = DetourSkip.alreadyThere;
      continue;
    }
    switch (mode) {
      case BulkDetourMode.replace:
        target.detourProfileId = detourId;
        applied.add(id);
      case BulkDetourMode.addToAll:
        // Append at the chain tail: the last hop's detour
        // becomes the picked profile. The tail is the
        // target itself when it has no chain yet.
        final tail = existing.chain.isEmpty ? target : existing.chain.last;
        if (tail.id != target.id) {
          final shared = profiles.any(
            (p) =>
                p.detourProfileId == tail.id &&
                !selected.contains(p.id) &&
                p.id != target.id,
          );
          // Another selected target reaching the same tail
          // is fine — both asked for the same append; the
          // second one then sees the detour already there.
          final sharedBySelected = profiles.any(
            (p) =>
                p.detourProfileId == tail.id &&
                selected.contains(p.id) &&
                p.id != target.id &&
                !applied.contains(p.id),
          );
          if (shared) {
            skipped[id] = DetourSkip.sharedTail;
            continue;
          }
          if (sharedBySelected && tail.detourProfileId.isNotEmpty) {
            skipped[id] = DetourSkip.alreadyThere;
            continue;
          }
        }
        if (tail.detourProfileId == detourId) {
          skipped[id] = DetourSkip.alreadyThere;
          continue;
        }
        tail.detourProfileId = detourId;
        applied.add(id);
    }
  }
  for (final id in targetIds) {
    final p = byId[id];
    if (p != null &&
        before[id] != null &&
        chainKey(p) != before[id] &&
        !applied.contains(id)) {
      applied.add(id);
      skipped.remove(id);
    }
  }
  return BulkDetourResult(applied: applied, skipped: skipped);
}

/// Clears the detour of every target (the sheet's remove
/// action). Returns how many actually carried one.
int clearBulkDetour(List<Profile> profiles, List<String> targetIds) {
  final byId = {for (final p in profiles) p.id: p};
  var cleared = 0;
  for (final id in targetIds) {
    final p = byId[id];
    if (p != null && p.detourProfileId.isNotEmpty) {
      p.detourProfileId = '';
      cleared++;
    }
  }
  return cleared;
}
