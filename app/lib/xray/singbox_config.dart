/// The sing-box sidecar's config for one profile (build
/// 2075). sing-box serves the protocols the vendored Xray
/// core cannot: TUIC v5, AnyTLS (build 2089), Snell and
/// NaiveProxy as outbounds, Tailscale and OpenConnect as
/// endpoints — and, since build 2116, the Hysteria2
/// profiles the Xray core cannot serve whole (an mport
/// port-hopping range or gecko obfs; see
/// [Profile.hy2SidecarServed]). The generated config is deliberately minimal — one mixed (SOCKS+HTTP)
/// inbound on loopback, one target — because the Xray
/// tunnel owns everything else (TUN, routing, DNS, stats):
/// the tunnel's proxy outbound is a plain SOCKS outbound
/// aimed at [singBoxListenPort], and the sidecar is only
/// the dialer, the DNSTT underlay's role one level up.
///
/// Every shape here was validated against the real
/// sing-box 1.14.4 binary during development (`sing-box
/// check`): TUIC, Snell v4, Naive and the Tailscale
/// endpoint accepted as written; the OpenConnect endpoint
/// takes its port inside the `server` string ("host:443")
/// — a separate server_port field is rejected. AnyTLS
/// (build 2089): the minimal outbound, +alpn and +utls
/// fingerprint all accepted; an unknown fingerprint is
/// rejected at load ("unknown uTLS fingerprint"), so the
/// emitter only passes one from [singBoxUtlsFingerprints]
/// and drops any other stored value instead of breaking
/// the sidecar start.
///
/// Build 2126 (feature pick 3): Shadowsocks joins the
/// sidecar — but only a profile whose stored plugin is
/// `shadow-tls` and only while the ShadowTLS fronting
/// setting is on (the controller diverts it; see
/// XrayController.shadowTlsServed). The emitted pair is a
/// shadowsocks outbound detoured through a shadowtls
/// outbound — the composition sing-box's own source
/// defines (protocol/shadowtls/outbound.go: the shadowtls
/// outbound dials its own server and ignores the requested
/// destination, so the SS outbound dials THROUGH it via
/// `detour`). TLS is REQUIRED on the shadowtls outbound
/// (the core refuses a config without it), version 0 would
/// default to 1 (so the version is always emitted), and
/// the whole shape passed `sing-box check` against the
/// real 1.14.4 binary, classic and 2022 ciphers alike.
/// ShadowTLS is TCP-only in the core (its ListenPacket
/// returns ErrInvalid): a fronted session cannot relay
/// UDP, which the connect path journals.

import 'bridge_config.dart' show bridgeDnsServersFor;
import 'sni_spoof.dart';
import 'xray_models.dart';

/// The sidecar's local mixed-inbound port (mirrored in
/// Kotlin: SingBoxCore.PORT).
const singBoxListenPort = 20862;

/// The tag of the ShadowTLS front outbound (build 2126):
/// a fronted Shadowsocks outbound detours through it.
const shadowTlsOutboundTag = 'shadowtls-out';

/// The uTLS fingerprints sing-box 1.14.4 accepts (build
/// 2089 — each one passed `sing-box check` against the
/// vendored 1.14.4 binary; an unlisted value is rejected
/// at config load, so the emitter allowlists here).
const singBoxUtlsFingerprints = <String>{
  'chrome',
  'firefox',
  'safari',
  'ios',
  'android',
  'edge',
  '360',
  'qq',
  'random',
  'randomized',
};

/// Plain-language reason this profile cannot be served by
/// the sing-box sidecar, or null when the config can be
/// built. Checked before any process starts, so the user
/// hears the real reason instead of a dead tunnel.
String? singBoxConfigError(Profile p) {
  // Build 2149 (audit A43-17): the server port's range is
  // pre-flighted like every other field — a port of 0 or
  // past 65535 used to build a config the core rejected
  // at load with its own opaque error instead of a plain
  // reason here. Tailscale is exempt: its endpoint never
  // reads p.port (the auth key is its credential).
  if (p.protocol != Protocol.tailscale && (p.port < 1 || p.port > 65535)) {
    return 'This ${p.protocol.label} config has no valid server port.';
  }
  switch (p.protocol) {
    case Protocol.tuic:
      if (p.uuidOrPassword.isEmpty) return 'This TUIC config has no UUID.';
      if (p.address.isEmpty) return 'This TUIC config has no server.';
      return null;
    case Protocol.anytls:
      if (p.uuidOrPassword.isEmpty) {
        return 'This AnyTLS config has no password.';
      }
      if (p.address.isEmpty) return 'This AnyTLS config has no server.';
      return null;
    case Protocol.snell:
      if (p.uuidOrPassword.isEmpty)
        return 'This Snell config has no key (PSK).';
      if (p.address.isEmpty) return 'This Snell config has no server.';
      // Build 2198 (2197 audit, Snell low): the version
      // and obfs are judged here in plain words — an
      // out-of-range version (the editor's free text, a
      // stored value past the import clamp) or an obfs
      // mode sing-box does not load used to reach the
      // core and fail the sidecar start opaquely, and an
      // obfs host with no mode was silently dropped by
      // the emitter below.
      if (p.snellVersion < 1 || p.snellVersion > 4) {
        return 'This Snell config has version ${p.snellVersion}; '
            'the engine loads versions 1-4.';
      }
      if (p.obfs.isNotEmpty && p.obfs != 'http' && p.obfs != 'tls') {
        return 'This Snell config has obfs "${p.obfs}"; '
            'the engine loads http or tls.';
      }
      if (p.obfs.isEmpty && p.obfsPassword.isNotEmpty) {
        return 'This Snell config has an obfs host but no obfs mode.';
      }
      return null;
    case Protocol.naive:
      if (p.address.isEmpty) return 'This NaiveProxy config has no server.';
      return null;
    case Protocol.shadowsocks:
      // Build 2126: only a shadow-tls profile is ever
      // diverted here (see the file header); anything else
      // reaching this case is a routing bug, reported like
      // any unservable profile rather than silently built.
      final st = p.shadowTlsPlugin;
      if (st == null) {
        return 'This Shadowsocks config has no ShadowTLS plugin.';
      }
      if (p.address.isEmpty) return 'This Shadowsocks config has no server.';
      if (p.method.isEmpty) return 'This Shadowsocks config has no method.';
      if (st.host.isEmpty) {
        return 'This ShadowTLS config has no handshake host '
            '(the plugin\'s host= value).';
      }
      if (st.version >= 2 && st.password.isEmpty) {
        return 'This ShadowTLS config has no password '
            '(the plugin\'s password= value).';
      }
      return null;
    case Protocol.hysteria2:
      // Build 2116 (audit B2-2/B2-7): only the profiles
      // [Profile.hy2SidecarServed] diverts here (an mport
      // range or gecko obfs — the two shapes the Xray core
      // cannot apply) ever reach this case.
      if (p.address.isEmpty) return 'This Hysteria2 config has no server.';
      return null;
    case Protocol.tailscale:
      if (p.tailscaleAuthKey.isEmpty) {
        return 'This Tailscale config has no auth key. Add one in the editor.';
      }
      return null;
    case Protocol.openconnect:
      if (p.address.isEmpty) return 'This OpenConnect config has no server.';
      if (p.username.isEmpty) {
        return 'This OpenConnect config has no username.';
      }
      return null;
    case Protocol.ssh:
      // Build 2147 (feature #6): the ssh outbound needs a
      // server and SOME credential — a password or a
      // private key (sing-box v1.14.4 option/ssh.go).
      if (p.address.isEmpty) return 'This SSH config has no server.';
      if (p.sshPassword.isEmpty && p.sshPrivateKey.isEmpty) {
        return 'This SSH config has no credential. Add a password '
            'or a private key in the editor.';
      }
      return null;
    default:
      return '${p.protocol.label} is not a sing-box protocol.';
  }
}

/// Whether [value] is a base64 ECHConfigList (the form
/// sing-box's `ech.config` takes) rather than the Xray
/// core's query form ("name+udp://…"), which has no
/// sing-box equivalent and stays Xray-only. The query
/// form always carries a '.' (the server name) and a
/// resolver URL; a base64 list is alphabet-only.
bool _isBase64EchList(String value) =>
    !value.contains('://') &&
    RegExp(r'^[A-Za-z0-9+/=_-]+$').hasMatch(value.trim());

Map<String, dynamic> _tlsBlock(Profile p, {List<String>? defaultAlpn}) {
  final alpn = p.alpn
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  return {
    'enabled': true,
    'server_name': p.sni.isNotEmpty ? p.sni : unbracketedHost(p.address),
    if (alpn.isNotEmpty)
      'alpn': alpn
    else if (defaultAlpn != null)
      'alpn': defaultAlpn,
    // Build 2116 (audit G-19): ECH was fully wired on the
    // Xray path and silently absent here. sing-box takes
    // the base64 ECHConfigList form; the query form stays
    // Xray-only (see _isBase64EchList).
    if (p.echConfigList.isNotEmpty && _isBase64EchList(p.echConfigList))
      'ech': {
        'enabled': true,
        'config': [p.echConfigList.trim()],
      },
    // Build 2116 (audit S-01): the TUIC link's own
    // allow_insecure, honoured by sing-box (the Xray core
    // removed the flag in build 2048 — this block is the
    // sidecar's, and only a TUIC profile can carry it).
    if (p.tuicAllowInsecure) 'insecure': true,
    // Build 2149 (diagnosis D3): the profile's general
    // allowInsecure flag, for the sing-box-served TLS
    // protocols (AnyTLS and friends) whose links carry it.
    if (p.allowInsecure) 'insecure': true,
    // Build 2116 (audit G-21): the TUIC link's disable_sni.
    if (p.disableSni) 'disable_sni': true,
  };
}

/// Normalises a Hysteria2 `mport` value (build 2116,
/// audit B2-2) into sing-box `server_ports` ranges: the
/// link spellings are comma-separated ports and ranges
/// ("443,8443", "10000-20000", "10000:20000"); sing-box
/// wants "low:high" strings. Tokens that do not parse as
/// ports in range are dropped — a partially valid list
/// still hops on the valid ranges.
List<String> singBoxServerPorts(String mport) {
  final out = <String>[];
  for (final raw in mport.split(',')) {
    final token = raw.trim();
    if (token.isEmpty) continue;
    final parts = token.split(RegExp(r'[-:]'));
    if (parts.length == 1) {
      final port = int.tryParse(parts[0].trim());
      if (port != null && port >= 1 && port <= 65535) out.add('$port:$port');
    } else if (parts.length == 2) {
      final lo = int.tryParse(parts[0].trim());
      final hi = int.tryParse(parts[1].trim());
      if (lo != null && hi != null && lo >= 1 && hi <= 65535 && lo <= hi) {
        out.add('$lo:$hi');
      }
    }
  }
  return out;
}

/// The NaiveProxy `insecure_concurrency` extra (build
/// 2116, S-02): a positive int, 0 when absent or invalid.
int _naiveInsecureConcurrency(Profile p) {
  final v = int.tryParse(p.naiveExtras['insecure_concurrency'] ?? '');
  return v != null && v > 0 ? v : 0;
}

bool _naiveTruthy(String? v) =>
    v == '1' || v?.toLowerCase() == 'true' || v?.toLowerCase() == 'yes';

/// Build 2198 (2197 audit): Naive extra link parameters
/// this engine cannot apply, named for the connect
/// journal / editor instead of stored-and-silent. The
/// applied subset is quic + insecure_concurrency (and
/// the TLS fields the parser now consumes into profile
/// fields); everything else the link carried — padding
/// above all — is listed. An invalid
/// insecure_concurrency counts as unapplied too.
List<String> naiveUnappliedExtras(Profile p) {
  if (p.protocol != Protocol.naive) return const [];
  final out = <String>[];
  for (final e in p.naiveExtras.entries) {
    if (e.key == 'quic') continue;
    if (e.key == 'insecure_concurrency' && _naiveInsecureConcurrency(p) > 0) {
      continue;
    }
    out.add(e.key);
  }
  return out;
}

/// Build 2198 (2197 audit): AnyTLS fields stored on the
/// profile that this engine cannot apply as stored —
/// a fingerprint sing-box rejects (dropped to the core
/// default) and an ECH value in the Xray query form
/// (sing-box takes only the base64 list). Named for the
/// connect journal / editor; insecure and a base64 ECH
/// list DO apply and are not listed.
List<String> anyTlsUnappliedFields(Profile p) {
  if (p.protocol != Protocol.anytls) return const [];
  final fp = p.fingerprint.trim().toLowerCase();
  return [
    if (fp.isNotEmpty && !singBoxUtlsFingerprints.contains(fp))
      'fingerprint "$fp" (not one the engine accepts)',
    if (p.echConfigList.isNotEmpty && !_isBase64EchList(p.echConfigList))
      'ech (query form; the engine takes a base64 list)',
    // Build 2210: dialMode is preserved on import/export
    // for AnyTLS like every other protocol, but sing-box
    // has no sockopt.dialMode — named here so the editor
    // never implies the sidecar applies it.
    if (p.dialMode.trim().isNotEmpty)
      'dialMode (the sidecar engine has no dial shaping)',
  ];
}

/// The sing-box log level for the app's log-level setting
/// (build 2116, audit S-06): the setting speaks the Xray
/// vocabulary (debug/info/warning/error/none); sing-box
/// wants warn for warning and a disabled log for none.
/// Anything unrecognised keeps today's behaviour, 'warn'.
// Build 2195 (analysis M2, privacy law): capped at warn
// for EVERY sing-box-family sidecar (sing-box, Sudoku,
// TrustTunnel) — the fork's outbound logs every
// destination at info/debug, so a raised app log level
// or a detailed-logging window must never write
// destinations to a sidecar log on disk. The cap lived
// only in the TrustTunnel emitter; it now lives in the
// shared mapping so no sibling can re-open it.
String singBoxLogLevel(String setting) =>
    switch (setting.trim().toLowerCase()) {
      'error' => 'error',
      _ => 'warn',
    };

/// Build 2264 (scan H6): the DNS section every sing-box-
/// family sidecar config carries. Without one, sing-box
/// resolves whatever it must resolve itself (destination
/// names a protocol cannot hand to its server, UDP
/// destinations) through the system resolver on the
/// physical link — a plaintext leak of destination names
/// outside the tunnel. The shape mirrors the bridge
/// config's DNS block (bridge_config.dart
/// bridgeDnsServersFor / buildBridgeConfig): a remote
/// resolver detoured through the proxy outbound/endpoint
/// (tag 'proxy' in every sidecar config), a catch-all DNS
/// rule and final naming it, so resolution the sidecar
/// performs itself rides the tunnel and fails closed
/// when the proxy cannot carry it instead of leaking
/// direct. The remote server is the bridge fallback
/// resolver (8.8.8.8 UDP/53, an IP literal, so it needs
/// no bootstrap lookup of its own); the sidecar builders
/// receive no configured-resolver parameter from the
/// controller today, so the user's resolver choice is
/// not yet projected here — wiring that through is a
/// controller change, recorded for the integrator.
///
/// The one deliberate deviation from the bridge shape:
/// the bootstrap server is `local`, NOT detoured. In
/// bridge mode the endpoint peer is an IP literal, so a
/// detoured bootstrap can always dial; a sidecar
/// outbound's server is often a hostname, and resolving
/// that name through a resolver detoured via the very
/// outbound that needs the answer is a connect-time
/// loop (the first dial would wait on DNS that can only
/// arrive once the dial exists). The bootstrap therefore
/// stays the system resolver and is named ONLY by
/// [singBoxSidecarDomainResolver] (route.
/// default_domain_resolver, the object form the in-tree
/// psiphonbox config uses) for resolving the proxy
/// server's own hostname — the same unavoidable
/// bootstrap exposure Concord documents — while every
/// destination name resolves through the proxy.
const singBoxDnsRemoteTag = 'dns-remote';
const singBoxDnsBootstrapTag = 'dns-local-bootstrap';

Map<String, dynamic> singBoxSidecarDnsSection({
  String? configuredResolver,
}) => {
  'servers': [
    // 2264 integrator: the user's configured resolver,
    // transport-preserved, via the bridge mapping
    // (fallback 8.8.8.8 detoured when unset/unusable).
    ...bridgeDnsServersFor(configuredResolver, 'proxy'),
    {'type': 'local', 'tag': singBoxDnsBootstrapTag},
  ],
  'rules': [
    {'action': 'route', 'server': singBoxDnsRemoteTag},
  ],
  'final': singBoxDnsRemoteTag,
};

/// Build 2264 (scan H6): route.default_domain_resolver
/// for the sidecar configs — the proxy server's own
/// hostname resolves via the local bootstrap (see
/// [singBoxSidecarDnsSection]), never via the detoured
/// remote resolver, which would loop.
Map<String, dynamic> singBoxSidecarDomainResolver() => {
  'server': singBoxDnsBootstrapTag,
};

/// The full sing-box config JSON for [p] (see the file
/// header). Throws nothing; pair with [singBoxConfigError].
/// [logLevel] is the app's log-level setting (build 2116,
/// S-06): the sidecar's log verbosity follows it, mapped
/// by [singBoxLogLevel]; the default preserves the
/// long-standing hard-coded 'warn'.
Map<String, dynamic> buildSingBoxConfig(
  Profile p, {
  String logLevel = 'warning',
  // Build 2126 (D1): emit the profile's gecko packet-size
  // band into the obfs block (the XraySettings toggle of
  // the same name, passed in by the controller). Default
  // false = the 2125 emission, byte-identical.
  bool geckoPacketSizes = false,
  // Build 2126 (D8): add the catch-all route-options
  // tls_fragment rule (the XraySettings toggle of the
  // same name). Default false = the 2125 route section,
  // byte-identical.
  bool sidecarTlsFragment = false,
  // Build 2205 round 3 (rescan R2-1 audit): the loopback
  // login for the mixed inbound (the mixed inbound's
  // `users` field — HTTPMixedInboundOptions in the
  // vendored binary). Empty = noauth, the deliberate
  // auth-off choice; the Xray sidecar outbound presents
  // the same pair (config_builder.authedSidecarPorts).
  String inboundUser = '',
  String inboundPass = '',
  // Build 2127 (H3): the per-route SNI spoofing rules
  // (the XraySettings list, passed in by the controller
  // only while its toggle is on). Each becomes a
  // route-options rule ahead of the D8 catch-all.
  // Default empty = no spoof rules, byte-identical.
  List<SniSpoofRule> sniSpoofRules = const [],
  String dnsResolver = '',
}) {
  final outbound = switch (p.protocol) {
    Protocol.tuic => <String, dynamic>{
      'type': 'tuic',
      'tag': 'proxy',
      'server': unbracketedHost(p.address),
      'server_port': p.port,
      'uuid': p.uuidOrPassword,
      if (p.method.isNotEmpty) 'password': p.method,
      'congestion_control': p.congestionControl.isNotEmpty
          ? p.congestionControl
          : 'bbr',
      'udp_relay_mode': p.udpRelayMode.isNotEmpty ? p.udpRelayMode : 'native',
      // Build 2116 (audit G-21): the link's TUIC extras,
      // emitted only when the link carried them.
      if (p.zeroRttHandshake) 'zero_rtt_handshake': true,
      if (p.tuicHeartbeat.isNotEmpty) 'heartbeat': p.tuicHeartbeat,
      if (p.udpOverStream) 'udp_over_stream': true,
      'tls': _tlsBlock(p, defaultAlpn: const ['h3']),
    },
    // AnyTLS (build 2089): sing-box 1.14.4's anytls
    // outbound — password from the link's userinfo, the
    // shared TLS block (SNI + ALPN), plus the stored
    // fingerprint as a uTLS fingerprint ONLY when it is
    // one sing-box accepts (see the header): an unknown
    // stored value is dropped, never passed through, so
    // a pasted profile can never break the sidecar start.
    Protocol.anytls => <String, dynamic>{
      'type': 'anytls',
      'tag': 'proxy',
      'server': unbracketedHost(p.address),
      'server_port': p.port,
      'password': p.uuidOrPassword,
      'tls': {
        ..._tlsBlock(p),
        if (singBoxUtlsFingerprints.contains(
          p.fingerprint.trim().toLowerCase(),
        ))
          'utls': {
            'enabled': true,
            'fingerprint': p.fingerprint.trim().toLowerCase(),
          },
      },
    },
    Protocol.snell => <String, dynamic>{
      'type': 'snell',
      'tag': 'proxy',
      'server': unbracketedHost(p.address),
      'server_port': p.port,
      'psk': p.uuidOrPassword,
      'version': p.snellVersion,
      if (p.obfs.isNotEmpty) 'obfs_mode': p.obfs,
      if (p.obfs.isNotEmpty && p.obfsPassword.isNotEmpty)
        'obfs_host': p.obfsPassword,
    },
    // SSH (build 2147, feature #6): sing-box 1.14.4's ssh
    // outbound (option/ssh.go) — TCP-only (the outbound has
    // no ListenPacket), which the editor states. The user
    // defaults to root when the profile names none; the
    // host-key pin rides as the `host_key` list verbatim
    // (an OpenSSH-format key line from the editor).
    Protocol.ssh => <String, dynamic>{
      'type': 'ssh',
      'tag': 'proxy',
      'server': unbracketedHost(p.address),
      'server_port': p.port,
      'user': p.sshUser.isNotEmpty ? p.sshUser : 'root',
      if (p.sshPassword.isNotEmpty) 'password': p.sshPassword,
      if (p.sshPrivateKey.isNotEmpty) 'private_key': [p.sshPrivateKey],
      if (p.sshPrivateKey.isNotEmpty && p.sshPrivateKeyPassphrase.isNotEmpty)
        'private_key_passphrase': p.sshPrivateKeyPassphrase,
      if (p.sshHostKeyPin.isNotEmpty) 'host_key': [p.sshHostKeyPin],
    },
    Protocol.naive => <String, dynamic>{
      'type': 'naive',
      'tag': 'proxy',
      'server': unbracketedHost(p.address),
      'server_port': p.port,
      if (p.username.isNotEmpty) 'username': p.username,
      if (p.uuidOrPassword.isNotEmpty) 'password': p.uuidOrPassword,
      // Build 2116 (audit S-02): the stored extra link
      // parameters sing-box supports (option set verified
      // against the vendored 1.14.4 source). The rest —
      // padding above all — has no sing-box field and is
      // journaled at connect instead (xray_controller).
      if (_naiveInsecureConcurrency(p) > 0)
        'insecure_concurrency': _naiveInsecureConcurrency(p),
      if (_naiveTruthy(p.naiveExtras['quic'])) 'quic': true,
      // Build 2198 (2197 audit): the TLS block appears
      // whenever ANY TLS field is set. It used to appear
      // only when SNI was set and differed from the
      // address, so ALPN / ECH / insecure / fingerprint
      // stored on the profile vanished whenever SNI was
      // empty or equal to the server. A plain naive
      // profile (no TLS fields) emits no block, exactly
      // as before — no working config changes shape.
      if (p.sni.isNotEmpty ||
          p.alpn.isNotEmpty ||
          p.fingerprint.isNotEmpty ||
          p.echConfigList.isNotEmpty ||
          p.allowInsecure)
        'tls': {
          ..._tlsBlock(p),
          if (singBoxUtlsFingerprints.contains(
            p.fingerprint.trim().toLowerCase(),
          ))
            'utls': {
              'enabled': true,
              'fingerprint': p.fingerprint.trim().toLowerCase(),
            },
        },
    },
    // Hysteria2 (build 2116, audit B2-2/B2-7): only the
    // profiles the Xray core cannot serve whole — an
    // mport range (port hopping: sing-box's server_ports)
    // or gecko obfs — are diverted here; plain and
    // salamander Hy2 stay on the Xray core. The obfs
    // block carries whichever type the profile stores
    // (salamander included: an mport+salamander profile
    // lands here for its hopping and keeps its obfs).
    Protocol.hysteria2 => <String, dynamic>{
      'type': 'hysteria2',
      'tag': 'proxy',
      'server': unbracketedHost(p.address),
      'server_port': p.port,
      if (singBoxServerPorts(p.hyMport).isNotEmpty) ...{
        'server_ports': singBoxServerPorts(p.hyMport),
        'hop_interval': '30s',
      },
      if (p.uuidOrPassword.isNotEmpty) 'password': p.uuidOrPassword,
      if (p.upMbps > 0) 'up_mbps': p.upMbps,
      if (p.downMbps > 0) 'down_mbps': p.downMbps,
      if (p.obfs.isNotEmpty)
        'obfs': {
          'type': p.obfs,
          'password': p.obfsPassword,
          // Build 2126 (D1): the gecko packet-size band —
          // sing-box 1.14.4 merges these into the obfs
          // object for type gecko (Hysteria2ObfsGecko);
          // emitted only under the geckoPacketSizes
          // setting, so off = the 2125 block exactly.
          if (geckoPacketSizes && p.obfs == 'gecko' && p.geckoMinPacketSize > 0)
            'min_packet_size': p.geckoMinPacketSize,
          if (geckoPacketSizes && p.obfs == 'gecko' && p.geckoMaxPacketSize > 0)
            'max_packet_size': p.geckoMaxPacketSize,
        },
      'tls': _tlsBlock(p, defaultAlpn: const ['h3']),
    },
    // Shadowsocks + ShadowTLS (build 2126, feature pick 3):
    // only a diverted shadow-tls profile reaches this case
    // (the controller gates the diversion on the fronting
    // setting). The SS outbound keeps the route-final tag
    // and detours through the shadowtls outbound below —
    // the front performs the camouflage TLS handshake with
    // the plugin's host as its server name, then the SS
    // bytes ride inside it.
    Protocol.shadowsocks => <String, dynamic>{
      'type': 'shadowsocks',
      'tag': 'proxy',
      'server': unbracketedHost(p.address),
      'server_port': p.port,
      'method': p.method,
      'password': p.uuidOrPassword,
      // The detour exists only with its target: a profile
      // without a shadow-tls plugin emits a plain SS
      // outbound (never a detour to a missing tag).
      if (p.shadowTlsPlugin != null) 'detour': shadowTlsOutboundTag,
    },
    _ => null,
  };
  // The ShadowTLS front outbound itself (build 2126): the
  // detour target of the shadowsocks case above. Its server
  // is the profile's own endpoint (the front dials it and
  // ignores the requested destination — sing-box source,
  // see the file header); the plugin supplies the version,
  // the ShadowTLS password and the handshake host. TLS must
  // be present and enabled or the core refuses the config,
  // and the version is emitted explicitly because an absent
  // version defaults to 1 in the core, not 3.
  final st = p.protocol == Protocol.shadowsocks ? p.shadowTlsPlugin : null;
  final shadowTlsOutbound = st == null
      ? null
      : <String, dynamic>{
          'type': 'shadowtls',
          'tag': shadowTlsOutboundTag,
          'server': unbracketedHost(p.address),
          'server_port': p.port,
          'version': st.version,
          if (st.password.isNotEmpty) 'password': st.password,
          'tls': {'enabled': true, 'server_name': st.host},
        };
  final endpoint = switch (p.protocol) {
    Protocol.tailscale => <String, dynamic>{
      'type': 'tailscale',
      'tag': 'proxy',
      'auth_key': p.tailscaleAuthKey,
    },
    Protocol.openconnect => <String, dynamic>{
      'type': 'openconnect',
      'tag': 'proxy',
      // Build 2221 (Low A1): the port rides inside the
      // server string, so an IPv6 literal brackets —
      // unbracketed it composed an unparseable
      // host:port; a bracketed stored address doubled.
      'server': '${authorityHost(p.address)}:${p.port}',
      if (p.username.isNotEmpty) 'username': p.username,
      if (p.uuidOrPassword.isNotEmpty) 'password': p.uuidOrPassword,
    },
    _ => null,
  };
  return {
    'log': {
      if (logLevel.trim().toLowerCase() == 'none')
        'disabled': true
      else
        'level': singBoxLogLevel(logLevel),
      'timestamp': true,
    },
    'inbounds': [
      {
        'type': 'mixed',
        'tag': 'in',
        'listen': '127.0.0.1',
        'listen_port': singBoxListenPort,
        if (inboundUser.isNotEmpty && inboundPass.isNotEmpty)
          'users': [
            {'username': inboundUser, 'password': inboundPass},
          ],
      },
    ],
    if (outbound != null) 'outbounds': [outbound, ?shadowTlsOutbound],
    if (endpoint != null) 'endpoints': [endpoint],
    // Build 2264 (scan H6): destination resolution rides
    // the proxy; see singBoxSidecarDnsSection.
    'dns': singBoxSidecarDnsSection(configuredResolver: dnsResolver),
    'route': {
      // Build 2127 (H3) + build 2126 (D8): the route
      // rules, specific before general — one route-options
      // rule per SNI spoofing rule (domain_suffix match;
      // sing-box 1.14.4's RawRouteOptionsActionOptions
      // carries tls_spoof / tls_spoof_method, the
      // grammar read from the vendored binary's own
      // option struct), then the D8 catch-all
      // tls_fragment rule. Both empty/off, the route
      // section is {'final': 'proxy'} exactly as in 2125.
      if (sidecarTlsFragment ||
          sniSpoofRules.any(
            (r) => r.domain.trim().isNotEmpty && r.spoof.trim().isNotEmpty,
          ))
        'rules': [
          for (final r in sniSpoofRules)
            if (r.domain.trim().isNotEmpty && r.spoof.trim().isNotEmpty)
              {
                'action': 'route-options',
                'domain_suffix': [r.domain.trim()],
                'tls_spoof': r.spoof.trim(),
                if (r.method.isNotEmpty) 'tls_spoof_method': r.method,
              },
          if (sidecarTlsFragment)
            {'action': 'route-options', 'tls_fragment': true},
        ],
      'final': 'proxy',
      // Build 2264 (scan H6): the proxy server's own
      // hostname bootstraps locally, not through itself.
      'default_domain_resolver': singBoxSidecarDomainResolver(),
    },
  };
}
