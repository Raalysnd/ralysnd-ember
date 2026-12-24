/// Build 2233 — owner pick 2026-12-22, batch 2: #3 Disorder
/// TLS fragmentation (sing-box 1.15.0-beta.2), #4 TLS
/// fingerprint fallback with memory (podkop-engine), #7 uTLS
/// session resumption honoring enableSessionResumption
/// (Xray-core issue #7689), #8 VLESS Encryption 0-RTT ticket
/// retry (Xray-core PR #7693). Pure half: decisions + config
/// post-processing. Every gate is DEFAULT OFF in
/// XraySettings; off = byte-identical config and behaviour.
///
/// Disorder honesty note: sing-box's `disorder` method landed
/// in 1.15.0-beta.2 (`tls_fragment: "disorder"`); the vendored
/// sidecar is sing-box 1.14.4, whose binary has no disorder
/// method (verified in its strings). Ember already ships a
/// proven disorder engine — ciadpi/ByeDPI (build 2127,
/// zap-disorder: the segment under the split is delivered
/// last, out of order, with ordinary socket calls). The gate
/// therefore forces that proven hop; it does not upgrade the
/// sidecar core to a beta and does not claim sing-box's
/// method.
library;

/// #3: the effective ByeDPI hop for a dial. The Disorder gate
/// forces the proven zap-disorder strategy; an explicit
/// hand-picked hop (byedpiHop, build 2157) is overridden only
/// while the gate is on, and the journal names it.
String effectiveDesyncHop({
  required bool disorderGateOn,
  required String handPickedHop,
}) => disorderGateOn ? 'zap-disorder' : handPickedHop;

/// #7: stamp enableSessionResumption on every tlsSettings in
/// a built [config] (outbounds, recursively — chained/dialer
/// outbounds carry their own streamSettings). The vendored
/// core parses the field (libxray.so carries
/// enableSessionResumption); standard TLS and QUIC/Hysteria2
/// paths honour it. Upstream issue #7689 records that the
/// uTLS path ignores it until the honoring PR merges — the
/// Settings copy says so; nothing here fakes the core half.
void applySessionResumption(Map<String, dynamic> config) {
  void walk(Object? node) {
    if (node is Map) {
      final tls = node['tlsSettings'];
      if (tls is Map) {
        try {
          tls['enableSessionResumption'] = true;
        } on TypeError {
          // Narrow-typed builder literal: replace with a
          // dynamic copy carrying the stamp.
          node['tlsSettings'] = <String, dynamic>{
            for (final e in tls.entries) '${e.key}': e.value,
            'enableSessionResumption': true,
          };
        }
      }
      for (final v in node.values) {
        walk(v);
      }
    } else if (node is List) {
      for (final v in node) {
        walk(v);
      }
    }
  }

  walk(config);
}

/// #8: true when a VLESS Encryption string selects 0-RTT
/// ticket resumption (third dot-block == '0rtt').
bool vlessEncryptionIsZeroRtt(String encryption) {
  final parts = encryption.trim().split('.');
  return parts.length >= 4 && parts[2] == '0rtt';
}

/// #8: the same encryption string forced to a full 1-RTT
/// handshake — the retry shape when the server forgot or
/// expired the 0-RTT ticket (PR #7693 resends the first
/// payload once on a full handshake inside the core; the app
/// owns the same retry at session level until the vendored
/// core carries the PR). Returns '' when not applicable.
String vlessEncryptionForceOneRtt(String encryption) {
  if (!vlessEncryptionIsZeroRtt(encryption)) return '';
  final parts = encryption.trim().split('.');
  parts[2] = '1rtt';
  return parts.join('.');
}

/// #4: the fingerprint a dial should use under the memory
/// gate. A profile's own fingerprint always wins (never
/// replaced); otherwise the remembered winner for this
/// profile; otherwise '' (core default / rotation, exactly
/// as today). Memory is keyed by profile id only — no
/// network name, SSID, address or destination is stored
/// (privacy law).
String rememberedFingerprint({
  required bool gateOn,
  required String profileFingerprint,
  required String profileId,
  required Map<String, String> memory,
}) {
  if (!gateOn || profileFingerprint.isNotEmpty) return '';
  return memory[profileId] ?? '';
}

/// #4: the next fingerprint to try after a session with
/// [current] failed its traffic proof — the rotation set in
/// order, wrapping; '' when [current] is not in the set
/// (a profile-pinned value is never cycled away from).
String nextFingerprintToTry(String current, List<String> rotationSet) {
  final i = rotationSet.indexOf(current);
  if (i < 0 || rotationSet.length < 2) return '';
  return rotationSet[(i + 1) % rotationSet.length];
}
