/// Build 2247 — owner pick 2026-12-25, batch 3 (non-WARP
/// remainder): #2 blind in-country relay, #15
/// anti-profiling persona mix, #5 automated
/// evasion-strategy discovery agent. Pure half; every
/// gate DEFAULT OFF, off = 2246 behaviour exactly.
///
/// Honesty rules baked into this file:
/// - #2 is NOT a new cryptographic protocol. It is the
///   2245 detour chain with a fail-closed encryption
///   audit: the inner (foreign) profile's own protocol
///   encryption is what makes the relay blind, so a
///   plain inner profile is REFUSED, never dressed up.
///   The relay still sees: the device's address, the
///   foreign server's address, timing and byte counts.
///   It does not see destinations, DNS names or content
///   inside the inner profile's encryption — exactly as
///   far as that protocol's encryption goes, no further.
/// - #15's bandwidth cap is a SOFT cap (mux concurrency
///   + policy buffer, Hysteria2 brutal where the core
///   has a real one): the Xray core has no hard
///   per-connection rate limiter and none is claimed.
/// - #5 only PLANS here. Probes run user-started in the
///   page/controller, bounded, and a strategy is a win
///   only when the DPI Lab confirms it carries traffic.
library;

import 'detour.dart';
import 'dpi_lab.dart';
import 'xray_models.dart';

export 'persona_mix.dart';

// ------------------------------------------------------------------
// #2 — blind in-country relay
// ------------------------------------------------------------------

/// Why a profile cannot be one leg of a blind relay, or
/// null when it can. [inner] judges the foreign profile
/// (its encryption is the blindness); a relay hop must
/// itself be encrypted so the device→relay leg is not
/// readable on the local network either.
String? blindLegRefusal(Profile p, {required bool inner}) {
  final who = inner ? 'The foreign config' : 'Relay ${p.name}';
  if (!detourEligible(p)) {
    return '$who (${p.protocol.label}) cannot ride the '
        'detour chain — blind relay needs TCP configs the '
        'Xray core serves.';
  }
  switch (p.protocol) {
    case Protocol.vmess:
    case Protocol.trojan:
    case Protocol.shadowsocks:
      // Protocol-level encryption regardless of transport
      // security: the relay forwards ciphertext only.
      if (p.uuidOrPassword.isEmpty) {
        return '$who has no credential stored — its '
            'encryption key is missing.';
      }
      return null;
    case Protocol.vless:
      if (p.hasVlessEncryption) return null;
      if (p.security == 'tls' || p.security == 'reality') {
        return null;
      }
      return '$who is plain VLESS (security '
          '"${p.security.isEmpty ? 'none' : p.security}") — '
          'the relay would read destinations and content. '
          'Pick a TLS, REALITY or VLESS-encryption config.';
    case Protocol.socks:
    case Protocol.http:
      return '$who is a plain ${p.protocol.label} proxy — '
          'it forwards destinations in the clear, so the '
          'relay would see them. Pick an encrypted config.';
    default:
      return '$who (${p.protocol.label}) is not a blind-'
          'relay leg this build can audit.';
  }
}

/// The credential identity of a leg, for the per-relay
/// key check: two legs sharing one credential means one
/// key opens both, so the relay operator holding its key
/// could also open the inner leg. Compared in memory
/// only; never logged, never persisted by this check.
String _legCredential(Profile p) =>
    '${p.protocol.name}:${p.uuidOrPassword}:${p.method}';

/// Full blind-relay audit for [inner] dialing through
/// [chain] (dial order: chain[0] is the first relay the
/// device reaches). Returns the plain refusal, or null
/// when the relay is blind within the stated limits.
String? blindRelayRefusal(Profile inner, List<Profile> chain) {
  if (chain.isEmpty) {
    return 'No relay is set for ${inner.name} — pick an '
        'in-country relay first; a blind session never '
        'dials direct.';
  }
  final innerProblem = blindLegRefusal(inner, inner: true);
  if (innerProblem != null) return innerProblem;
  final seen = <String>{_legCredential(inner)};
  for (final hop in chain) {
    final problem = blindLegRefusal(hop, inner: false);
    if (problem != null) return problem;
    if (!seen.add(_legCredential(hop))) {
      return 'Relay ${hop.name} shares a credential with '
          'another leg — per-relay keys must be distinct, '
          'or one key opens the whole chain.';
    }
    if (hop.address == inner.address && hop.port == inner.port) {
      return 'Relay ${hop.name} is the same endpoint as '
          'the foreign config — that is not a relay.';
    }
  }
  return null;
}

/// #2 auto-move planner: the next relay to try when
/// [currentId] stopped answering, walking [poolIds] in
/// order and skipping ids that no longer exist or equal
/// the inner profile. Null when the pool is exhausted —
/// the session then fails plainly, never direct.
String? nextBlindRelay({
  required List<String> poolIds,
  required String currentId,
  required Set<String> existingIds,
  required String innerId,
}) {
  if (poolIds.isEmpty) return null;
  final start = poolIds.indexOf(currentId);
  for (var step = 1; step <= poolIds.length; step++) {
    final candidate = poolIds[(start + step) % poolIds.length];
    if (candidate == currentId || candidate == innerId) continue;
    if (!existingIds.contains(candidate)) continue;
    return candidate;
  }
  return null;
}

/// The stated limits, shown verbatim on the relay page
/// so the claim never outruns the code.
const blindRelayLimits =
    'The relay sees your address, the foreign server '
    'address, timing and byte counts. It does not see '
    'destinations, DNS names or content — those ride '
    'inside the foreign config\'s own encryption. This '
    'is the detour chain with an encryption audit, not '
    'a new protocol: a plain foreign config is refused.';

// ------------------------------------------------------------------
// #5 — automated evasion-strategy discovery agent
// ------------------------------------------------------------------

/// What the bounded filter probes measured. Each field
/// is true (answered), false (blocked/failed) or null
/// (inconclusive — a timeout proves nothing and the
/// planner must not treat it as a block).
class FilterProbeReport {
  const FilterProbeReport({
    this.dns,
    this.tcp,
    this.tls,
    this.http,
    this.udp443,
  });

  /// System DNS answered (and was not obviously poisoned
  /// — the page compares against DoH where it can).
  final bool? dns;

  /// Plain TCP to the profile server connected.
  final bool? tcp;

  /// A TLS handshake to the profile server completed.
  final bool? tls;

  /// Plain HTTP fetched something.
  final bool? http;

  /// UDP/443 (QUIC's port) answered anything at all.
  /// This is reachability only — no QUIC handshake is
  /// claimed or attempted.
  final bool? udp443;

  /// Plain-words summary lines for the agent page.
  List<String> get lines => [
    'DNS: ${_word(dns)}',
    'TCP: ${_word(tcp)}',
    'TLS: ${_word(tls)}',
    'HTTP: ${_word(http)}',
    'UDP/443 (QUIC port): ${_word(udp443)}',
  ];

  static String _word(bool? v) =>
      v == null ? 'inconclusive' : (v ? 'answered' : 'blocked/failed');
}

/// The agent's hard bound: at most this many DPI Lab
/// candidates are tested per user-started run, however
/// the planner orders them.
const evasionAgentMaxCandidates = 12;

/// Adaptive candidate order for the agent, from the
/// probe report + the candidates [p] actually offers
/// (dpiLabCandidatesFor — applicability is the Lab's
/// own ruling, never re-invented here):
///
/// - TLS blocked but TCP open → fragment/desync shapes
///   first (the SNI is being read), ECH/mixed-SNI after;
/// - DNS blocked → ECH and mixed-SNI first (name hiding),
///   then fragments;
/// - everything answered → baseline first (maybe nothing
///   is filtered; the cheapest win is stock);
/// - TCP blocked → zapret byte-level shapes first (the
///   stream itself is being cut), then fragments.
///
/// Bounded to [evasionAgentMaxCandidates], deduplicated,
/// and only ids the Lab offers for this profile.
List<String> evasionAgentPlan(Profile p, FilterProbeReport report) {
  final offered = dpiLabCandidatesFor(p).map((c) => c.id).toSet();
  bool isFragment(String id) =>
      id.startsWith('af-f') ||
      id.startsWith('af-z') ||
      id == 's1' ||
      id == 'af-mirage';
  bool isZapret(String id) => id.startsWith('zap-');
  bool isNameHiding(String id) =>
      id == 'af-ech' || id == 'af-mixed-sni' || id == 'af-unfilter';
  final all = dpiLabCandidatesFor(p).map((c) => c.id).toList();
  final List<String> ranked;
  if (report.tcp == false) {
    ranked = [
      ...all.where(isZapret),
      ...all.where(isFragment),
      ...all.where(isNameHiding),
      ...all,
    ];
  } else if (report.tls == false) {
    ranked = [
      ...all.where(isFragment),
      ...all.where(isZapret),
      ...all.where(isNameHiding),
      ...all,
    ];
  } else if (report.dns == false) {
    ranked = [...all.where(isNameHiding), ...all.where(isFragment), ...all];
  } else {
    ranked = all; // baseline (s0) first, Lab order after
  }
  final seen = <String>{};
  return [
    for (final id in ranked)
      if (offered.contains(id) && seen.add(id)) id,
  ].take(evasionAgentMaxCandidates).toList();
}

const evasionAgentLimits =
    'The agent probes only when you start it: DNS, TCP, '
    'TLS, HTTP and UDP/443 reachability to the selected '
    'config\'s server, then at most '
    '$evasionAgentMaxCandidates DPI Lab strategies, '
    'stopping at the first one the Lab confirms carries '
    'traffic. UDP/443 is reachability only, not a QUIC '
    'handshake. Nothing is applied until you tap '
    '"Remember winner".';
