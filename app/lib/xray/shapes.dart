/// Connection shapes for the watchdog escalation and the
/// winning-shape cache (build 2029A, after the Alan-RIP-Dpi
/// audit's shape-rotation pattern): three pre-built variants
/// of a profile's outbound, tried in order when a session
/// stalls. Shapes only reshape the TLS layer, so they exist
/// only for TLS profiles; anything else has the stock shape
/// alone and the watchdog falls through to a core restart +
/// the adaptive failover, as before.
///
/// - s0 "stock": the profile exactly as stored (which may
///   itself carry the user's anti-filter options).
/// - s1 "tls-fragment": s0 plus the F12 ClientHello fragment
///   shape (75-byte records, 15 ms apart).
/// - s2 "unsafe-ciphers": s0 with the "unsafe" fingerprint
///   and the unfilter cipher-suite order — the combination
///   stock Xray's cipherSuites support (PR #6450) requires.
/// - s3 "dialmode-oob" (build 2030): s0 with the patched
///   core's dialMode set to PattNG's preset "oob.0" — an
///   urgent byte appended to the first write, desyncing a
///   DPI middlebox's view of the ClientHello. Only the
///   patched core honours the field, so this shape ships
///   with the patched binary and never before it.

import 'anti_filter.dart';
import 'zapret_args.dart';
import 'xray_models.dart';

const shapeStock = 's0';
const shapeFragment = 's1';
const shapeUnsafeCiphers = 's2';
const shapeDialMode = 's3';

/// The fragment shape the s1 escalation uses.
const watchdogFragmentShape = 'f12';

/// The dialMode preset the s3 escalation uses.
const watchdogDialModePreset = 'oob.0';

/// Build 2210: the dialMode field's preset chips, exact
/// text (PattNG's FieldPresets EXACT rule — a pick puts
/// the value in the field as written, never trimmed or
/// folded). Decoy222 first: the SNI-spoofing decoy the
/// owner asked for, on its auto domain; then the urgent
/// byte and the TTL desync; the multi-write oob list the
/// editor offered before stays last. '' (Off) is the
/// default — no chip is ever applied unasked.
const dialModeFieldPresets = <String>[
  'Decoy222.auto.chatgpt.com',
  'oob.0',
  'ttl.10',
  'oob.0,_,12',
];

/// Human label for a shape id (diagnostics + UI).
String shapeLabel(String shapeId) => switch (shapeId) {
  shapeFragment => 'TLS fragment (F12)',
  shapeUnsafeCiphers => 'unsafe fingerprint + cipher suites',
  shapeDialMode => 'dialMode urgent byte (oob.0)',
  _ => 'stock',
};

/// The shapes worth trying for [p], in escalation order.
/// Only a TLS stream the Xray core itself dials has
/// anywhere to escalate to (build 2198, audit High 15):
/// a UDP transport (KCP/QUIC) has no ClientHello stream
/// to reshape, and a sidecar-dialed protocol's outbound
/// is a loopback SOCKS hop the shape never reaches —
/// rotating those burned three core restarts on dead
/// shapes. The controller additionally stands the
/// watchdog down for a live sidecar session (a Concord-
/// diverted TLS profile still reads as TLS here).
List<String> shapesFor(Profile p) {
  final net = p.network.isEmpty ? 'tcp' : p.network;
  const tcpNets = {'tcp', 'ws', 'grpc', 'h2', 'http', 'httpupgrade', 'xhttp'};
  return p.security == 'tls' && tcpNets.contains(net)
      ? const [shapeStock, shapeFragment, shapeUnsafeCiphers, shapeDialMode]
      : const [shapeStock];
}

/// Whether a TCP desync strategy ([candidateId], a zap
/// candidate) can shape [p]'s dial at all (build 2198,
/// audit High 14/19): the dial must be a TCP stream the
/// Xray core itself opens to the server — UDP/WireGuard/
/// Hysteria2/QUIC/KCP dials have no TCP stream to
/// desync, and a sidecar-dialed protocol would desync
/// the loopback hop instead of the server handshake
/// (the controller's sidecar check covers the settings-
/// gated diversions this pure check cannot see). An
/// SNI-anchored strategy additionally needs a TLS/
/// REALITY ClientHello with a server name to anchor to.
bool tcpDesyncApplies(Profile p, String candidateId) {
  // Build 2259 (scan H1): Shadowsocks is NOT a desync
  // candidate — the zapret hop rides dialerProxy, which
  // the core's SS outbound ignores (proven 2256), so the
  // hop would never shape the SS dial.
  const tcpDialProtos = {
    Protocol.vless,
    Protocol.vmess,
    Protocol.trojan,
    Protocol.socks,
    Protocol.http,
  };
  if (!tcpDialProtos.contains(p.protocol)) return false;
  final net = p.network.isEmpty ? 'tcp' : p.network;
  const tcpNets = {'tcp', 'ws', 'grpc', 'h2', 'http', 'httpupgrade', 'xhttp'};
  if (!tcpNets.contains(net)) return false;
  if (zapretAnchorsToSni(candidateId)) {
    final sni = p.sni.isEmpty ? p.address : p.sni;
    if (p.security != 'tls' && p.security != 'reality') return false;
    if (sni.isEmpty) return false;
  }
  return true;
}

/// A copy of [p] reshaped as [shapeId] (s0 returns [p] itself:
/// the stock shape is the stored profile, unmodified). The
/// copy keeps the profile's id — it is the same profile,
/// dialed differently.
Profile profileWithShape(Profile p, String shapeId) {
  switch (shapeId) {
    case shapeFragment:
      return p.copy()..afFragment = watchdogFragmentShape;
    case shapeUnsafeCiphers:
      return p.copy()
        ..fingerprint = 'unsafe'
        ..cipherSuites = afUnfilterCipherSuites;
    case shapeDialMode:
      return p.copy()..dialMode = watchdogDialModePreset;
    default:
      return p;
  }
}
