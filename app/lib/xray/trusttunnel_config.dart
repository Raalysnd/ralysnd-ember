import 'singbox_config.dart' show singBoxLogLevel, singBoxUtlsFingerprints;
import 'xray_models.dart';

/// The TrustTunnel engine's local SOCKS port (2026-12-13).
/// 20862 is sing-box's, 20863 Mieru's, 20864 Zapret's,
/// 20865 Sudoku's, 20866 OLCRTC's, 20870 cfwarp's — 20867
/// is free (mirrored in Kotlin: TrustTunnelBoxCore.PORT).
const int trustTunnelListenPort = 20867;

/// TrustTunnel (2026-12-13, owner order): AdGuard's
/// HTTPS-shaped protocol — proxy CONNECT with Basic auth
/// over HTTP/2 (TLS) or HTTP/3 (QUIC), TCP per stream and
/// UDP as _udp2 frames. The official sing-box 1.14.4
/// sidecar has no TrustTunnel outbound; the Hiddify fork
/// binary already bundled for Sudoku (libsudokubox.so)
/// does (option/trusttunnel.go in the vendored source,
/// sing-trusttunnel v0.3.2), so TrustTunnel rides that
/// binary as its own sidecar face — same minimal shape as
/// sudoku_config.dart: one mixed inbound on loopback, one
/// trusttunnel outbound, route final = the outbound. The
/// Xray tunnel owns TUN/routing/DNS/stats; this is only
/// the dialer.
///
/// Grammar (host-proven by `sudokubox check` 2026-12-13,
/// see trusttunnel-delta.md): tls REQUIRED enabled,
/// username+password REQUIRED, quic:true = HTTP/3 (needs
/// the with_quic rebuild), tls.fragment = the deep link's
/// anti_dpi, tls.certificate = PEM list, tls.insecure =
/// skip_verification. The official client sends a
/// Chrome-like ClientHello by default (tls_profile =
/// chrome), so H2 defaults to uTLS chrome; a stored
/// fingerprint overrides it only when sing-box accepts it
/// (the AnyTLS allowlist rule). QUIC never carries uTLS.

/// The first reason [p] cannot run as a TrustTunnel
/// profile, or null when it can. Checked before the
/// sidecar ever starts, so a bad profile fails in plain
/// words instead of a dead tunnel.
String? trustTunnelConfigError(Profile p) {
  if (p.protocol != Protocol.trusttunnel) {
    return 'not a TrustTunnel profile';
  }
  if (p.address.isEmpty) {
    return 'A TrustTunnel profile needs a server address.';
  }
  if (p.port < 1 || p.port > 65535) {
    return 'A TrustTunnel profile needs a valid server port.';
  }
  if (p.username.isEmpty) {
    return 'A TrustTunnel profile needs a username.';
  }
  if (p.uuidOrPassword.isEmpty) {
    return 'A TrustTunnel profile needs a password.';
  }
  if (p.sni.isEmpty && _isIpLiteral(p.address)) {
    return 'A TrustTunnel profile addressed by IP needs a '
        'server name (SNI) — the endpoint routes by it.';
  }
  final cc = p.trustTunnelOpts['quicCongestionControl'];
  if (cc is String &&
      cc.isNotEmpty &&
      cc != 'bbr' &&
      cc != 'cubic' &&
      cc != 'reno') {
    return 'TrustTunnel QUIC congestion control "$cc" is not '
        'one the engine accepts (bbr, cubic, reno).';
  }
  return null;
}

bool _isIpLiteral(String host) =>
    RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host) || host.contains(':');

/// Stored deep-link fields this engine cannot apply
/// (2026-12-13): named so the connect path can journal
/// them instead of dropping them silently. The fork's
/// outbound has no client_random field, Ember never
/// fetches a TrustTunnel subscription, and DNS upstreams
/// / has_ipv6 belong to the official client's own TUN —
/// Ember's tunnel owns DNS and routing here.
List<String> trustTunnelUnappliedFields(Profile p) {
  final o = p.trustTunnelOpts;
  bool has(String k) => o[k] is String && (o[k] as String).isNotEmpty;
  return [
    if (has('clientRandomPrefix')) 'client_random_prefix',
    if (has('clientRandomAuthKey')) 'client_random_auth_key',
    if (has('subscriptionUrl')) 'subscription_url (not fetched)',
    if (o['dnsUpstreams'] is List && (o['dnsUpstreams'] as List).isNotEmpty)
      'dns_upstreams',
    if (o['hasIpv6'] == false) 'has_ipv6=false',
  ];
}

/// The sidecar config for [p]. Callers gate on
/// [trustTunnelConfigError] first.
Map<String, dynamic> buildTrustTunnelConfig(
  Profile p, {
  String logLevel = 'warn',
}) {
  final o = p.trustTunnelOpts;
  final quic = o['quic'] == true;
  final cert = o['certificatePem'];
  final cc = o['quicCongestionControl'];
  final fingerprint = p.fingerprint.trim().toLowerCase();
  final outbound = <String, dynamic>{
    'type': 'trusttunnel',
    'tag': 'proxy',
    'server': p.address,
    'server_port': p.port,
    'username': p.username,
    'password': p.uuidOrPassword,
    if (quic) 'quic': true,
    if (quic && cc is String && cc.isNotEmpty) 'quic_congestion_control': cc,
    'tls': <String, dynamic>{
      'enabled': true,
      'server_name': p.sni.isNotEmpty ? p.sni : p.address,
      'alpn': [quic ? 'h3' : 'h2'],
      if (!quic)
        'utls': {
          'enabled': true,
          'fingerprint': singBoxUtlsFingerprints.contains(fingerprint)
              ? fingerprint
              : 'chrome',
        },
      if (p.allowInsecure) 'insecure': true,
      if (cert is String && cert.trim().isNotEmpty)
        'certificate': [cert.trim()],
      if (o['antiDpi'] == true) 'fragment': true,
    },
  };
  // Privacy law: the fork's outbound logs every
  // destination at info level ("outbound connection to
  // …"), so this sidecar's log is capped at warn whatever
  // the app's log-level setting says — destinations are
  // never written to disk by this engine.
  final level = singBoxLogLevel(logLevel);
  return {
    'log': {
      if (logLevel.trim().toLowerCase() == 'none')
        'disabled': true
      else
        'level': (level == 'debug' || level == 'info') ? 'warn' : level,
      'timestamp': true,
    },
    'inbounds': [
      {
        'type': 'mixed',
        'tag': 'in',
        'listen': '127.0.0.1',
        'listen_port': trustTunnelListenPort,
      },
    ],
    'outbounds': [outbound],
    'route': {'final': 'proxy'},
    // Privacy law: the fork's outbound monitoring probes
    // a generate_204 URL through the outbound every
    // 5 minutes by default and cannot be switched off;
    // a 24h interval silences the periodic probe for any
    // real session (one start-up test still runs, as it
    // does for Sudoku on the same binary today).
    'experimental': {
      'monitoring': {'interval': '24h'},
    },
  };
}
