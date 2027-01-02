import 'singbox_config.dart'
    show
        singBoxLogLevel,
        singBoxSidecarDnsSection,
        singBoxSidecarDomainResolver,
        singBoxUtlsFingerprints;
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
  final quic = o['quic'] == true;
  bool has(String k) => o[k] is String && (o[k] as String).isNotEmpty;
  final cert = o['certificatePem'];
  final hasCert = cert is String && cert.trim().isNotEmpty;
  final fingerprint = p.fingerprint.trim().toLowerCase();
  return [
    if (has('clientRandomPrefix')) 'client_random_prefix',
    if (has('clientRandomAuthKey')) 'client_random_auth_key',
    if (has('subscriptionUrl')) 'subscription_url (not fetched)',
    if (o['dnsUpstreams'] is List && (o['dnsUpstreams'] as List).isNotEmpty)
      'dns_upstreams',
    if (o['hasIpv6'] == false) 'has_ipv6=false',
    // Build 2198 (2197 audit, TrustTunnel): the deep
    // link's extra endpoints are stored (link_parser) but
    // this engine dials one endpoint — named, not dropped.
    if (o['extraAddresses'] is List && (o['extraAddresses'] as List).isNotEmpty)
      'extra endpoints (${(o['extraAddresses'] as List).length} not dialed)',
    // TLS ClientHello fragmentation is a TCP/TLS concept;
    // on HTTP/3 (QUIC/UDP) there is no ClientHello record
    // to fragment, so anti_dpi cannot apply there.
    if (quic && o['antiDpi'] == true) 'anti_dpi (no effect on HTTP/3)',
    if (!quic && has('quicCongestionControl'))
      'quic_congestion_control (HTTP/2 session)',
    // Both set is contradictory (pin vs no verification).
    // DEFERRED (owner 2026-12-16, do not risk working
    // paths): precedence is NOT changed here — a profile
    // that connects today with both keeps connecting;
    // the contradiction is named for the journal instead
    // of silently emitted.
    if (hasCert && p.allowInsecure)
      'skip_verification + certificate both set (contradictory)',
    // uTLS shaping is HTTP/2-only, and only the allowlisted
    // fingerprints reach the core — anything else stored
    // falls back to chrome and is named.
    if (fingerprint.isNotEmpty && quic) 'fingerprint (no uTLS on HTTP/3)',
    if (fingerprint.isNotEmpty &&
        !quic &&
        !singBoxUtlsFingerprints.contains(fingerprint))
      'fingerprint "$fingerprint" (not one the engine accepts; chrome used)',
    // Rescan 2210 L-2: dialMode/finalMask are preserved
    // on import/export like every protocol, but this
    // engine has no dial shaping — named for the journal
    // (the editor shows/clears them as unapplied).
    if (p.dialMode.trim().isNotEmpty)
      'dialMode (the sidecar engine has no dial shaping)',
    if (p.finalMask.isNotEmpty)
      'finalMask (the sidecar engine has no dial shaping)',
  ];
}

// Build 2198 (2197 audit): the fork binary's outbound
// monitoring cannot be switched off — one generate_204
// probe runs at start-up through the outbound (the
// periodic repeat is silenced to 24h in the config
// below). The disclosure shown in the profile editor is
// the localized profileTrustTunnelProbeNote (build 2208
// LC-4; it was a hardcoded English const here).

/// The sidecar config for [p]. Callers gate on
/// [trustTunnelConfigError] first.
Map<String, dynamic> buildTrustTunnelConfig(
  Profile p, {
  String logLevel = 'warn',
  // Build 2198 (2197 audit): the global sidecar TLS
  // fragment setting (XraySettings.sidecarTlsFragment)
  // reaches TrustTunnel's HTTP/2 dial the same way it
  // reaches the sing-box sidecar's — the caller passes
  // the setting; default off = the profile's own
  // anti_dpi alone, byte-identical to before.
  bool sidecarTlsFragment = false,
  // Build 2205 round 3 (rescan R2-1 audit): loopback
  // login for the mixed inbound, as buildSingBoxConfig.
  String inboundUser = '',
  String inboundPass = '',
  String dnsResolver = '',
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
      // Fragmentation only on the HTTP/2 (TCP/TLS) dial:
      // on HTTP/3 there is no TLS record to split, and
      // emitting it claimed an anti-DPI effect that
      // cannot happen. The profile's anti_dpi and the
      // global sidecar fragment setting both land here.
      if (!quic && (o['antiDpi'] == true || sidecarTlsFragment))
        'fragment': true,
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
        if (inboundUser.isNotEmpty && inboundPass.isNotEmpty)
          'users': [
            {'username': inboundUser, 'password': inboundPass},
          ],
      },
    ],
    'outbounds': [outbound],
    // Build 2264 (scan H6): destination resolution rides
    // the proxy outbound; the server's own hostname
    // bootstraps locally. See singBoxSidecarDnsSection.
    'dns': singBoxSidecarDnsSection(configuredResolver: dnsResolver),
    'route': {
      'final': 'proxy',
      'default_domain_resolver': singBoxSidecarDomainResolver(),
    },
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
