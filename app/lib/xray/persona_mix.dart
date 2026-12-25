/// Build 2247 (#15): anti-profiling persona mix — pure
/// derivation, split from features_2247.dart so
/// config_builder can import it without a cycle through
/// dpi_lab. See features_2247.dart for the honesty rules
/// (soft cap, idle-only lifetime rotation).
library;

import 'xray_models.dart';

// ------------------------------------------------------------------
// #15 — anti-profiling persona mix
// ------------------------------------------------------------------

/// One connection's persona: the disguise mix derived
/// from the install seed + connection sequence. Every
/// field is applied by the config builder (or the
/// lifetime watcher) — no decorative values.
class Persona {
  const Persona({
    required this.fingerprint,
    required this.alpn,
    required this.fragmentLength,
    required this.fragmentInterval,
    required this.muxConcurrencyCap,
    required this.bufferSizeKb,
    required this.bandwidthCapMbps,
    required this.lifetimeMinutes,
  });

  /// uTLS fingerprint worn when the profile carries no
  /// explicit one of its own.
  final String fingerprint;

  /// ALPN order worn when the profile carries none.
  final List<String> alpn;

  /// Fragment geometry for this connection (0 = this
  /// persona does not fragment).
  final int fragmentLength;
  final int fragmentInterval;

  /// Soft bandwidth cap, part 1: mux concurrency ceiling
  /// (only ever lowers the profile/settings value).
  final int muxConcurrencyCap;

  /// Soft bandwidth cap, part 2: policy bufferSize (KB)
  /// per connection — bounds burst buffering, not a hard
  /// rate limit (the core has none; stated on the page).
  final int bufferSizeKb;

  /// The cap the persona aims at, Mbps — real only where
  /// the protocol has one (Hysteria2 brutal); elsewhere
  /// it is realised softly via the two fields above.
  final int bandwidthCapMbps;

  /// Protocol-aware lifetime: after this many minutes an
  /// IDLE session rotates to a fresh persona (busy
  /// sessions are never cut mid-flow).
  final int lifetimeMinutes;

  bool get fragments => fragmentLength > 0;
}

const _personaFingerprints = [
  'chrome',
  'firefox',
  'safari',
  'edge',
  'ios',
  'android',
  '360',
  'qq',
];

/// Deterministic per-install, per-connection persona.
/// Same seed+seq+protocol class = same persona (tests
/// pin this); consecutive seqs differ in the mix, and
/// two installs (different seeds) wear different mixes
/// for the same seq. [protocol] makes the lifetime and
/// cap protocol-aware: UDP/QUIC-class sessions rotate
/// sooner and cap lower than TCP/TLS ones.
Persona personaFor({
  required int seed,
  required int seq,
  required Protocol protocol,
}) {
  // xorshift64* — small, deterministic, no crypto claim:
  // this is disguise variety, not key material.
  var x = (seed ^ (seq * 0x9E3779B97F4A7C15) ^ protocol.index) & _mask64;
  if (x == 0) x = 0x2545F4914F6CDD1D;
  int next(int bound) {
    x ^= (x >> 12) & _mask64;
    x = (x ^ ((x << 25) & _mask64)) & _mask64;
    x ^= (x >> 27) & _mask64;
    final r = (x * 0x2545F4914F6CDD1D) & _mask64;
    return (r >> 32) % bound;
  }

  final udpClass =
      protocol == Protocol.hysteria2 ||
      protocol == Protocol.wireguard ||
      protocol == Protocol.tuic;
  final fingerprint = _personaFingerprints[next(_personaFingerprints.length)];
  final alpn = switch (next(3)) {
    0 => const ['h2', 'http/1.1'],
    1 => const ['http/1.1', 'h2'],
    _ => const ['h2'],
  };
  // ~1 persona in 3 does not fragment: a mix where every
  // connection fragments is itself a fingerprint.
  final fragmentLength = next(3) == 0 ? 0 : 40 + next(161); // 40..200
  final fragmentInterval = fragmentLength == 0 ? 0 : 5 + next(26); // 5..30
  final bandwidthCapMbps = udpClass ? 8 + next(33) : 12 + next(69);
  final muxConcurrencyCap = 2 + next(7); // 2..8
  final bufferSizeKb = 64 * (1 + next(8)); // 64..512
  final lifetimeMinutes = udpClass ? 12 + next(19) : 25 + next(36);
  return Persona(
    fingerprint: fingerprint,
    alpn: alpn,
    fragmentLength: fragmentLength,
    fragmentInterval: fragmentInterval,
    muxConcurrencyCap: muxConcurrencyCap,
    bufferSizeKb: bufferSizeKb,
    bandwidthCapMbps: bandwidthCapMbps,
    lifetimeMinutes: lifetimeMinutes,
  );
}

const _mask64 = 0xFFFFFFFFFFFFFFFF;

/// The persona the builder should wear for [p] under
/// [s], or null when the mix is off / unseeded / the
/// profile is not core-served (sidecar dials are not
/// shaped here and must not claim to be).
Persona? activePersona(XraySettings s, Profile p) {
  if (!s.personaMixEnabled || s.personaSeed == 0) return null;
  if (!p.protocol.supportedByCore) return null;
  return personaFor(
    seed: s.personaSeed,
    seq: s.personaConnectionSeq,
    protocol: p.protocol,
  );
}

const personaLimits =
    'Each connection wears a different mix from this '
    'install\'s seed: fingerprint, ALPN order, fragment '
    'geometry, a soft bandwidth cap and a protocol-'
    'aware lifetime. The cap is soft (mux + buffer; a '
    'real cap only on Hysteria2) — the core has no hard '
    'rate limiter. Lifetime rotation waits for an idle '
    'session; busy flows are never cut.';
