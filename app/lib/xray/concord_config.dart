import 'dart:convert';
import 'dart:io';

import 'vless_encryption.dart';
import 'xray_models.dart';

/// The Concord engine's local mixed-inbound port (build
/// 2197). 20862 is sing-box's, 20863 Mieru's, 20864
/// Zapret's, 20865 Sudoku's, 20866 OLCRTC's, 20867
/// TrustTunnel's, 20870 cfwarp's — 20868 is free
/// (mirrored in Kotlin: ConcordCore.PORT).
const int concordListenPort = 20868;

/// Concord (build 2197, owner order 2026-12-16; complete
/// audit build 2205): the Rust core from
/// concord-net/concord (GPL-3.0), built from source in CI
/// as libconcord.so at pinned commit 62ba5f98 and driven
/// over its C ABI + JSON-RPC control (ConcordCore.kt). It
/// is an OPTIONAL sidecar carrier, default OFF: while the
/// Concord engine setting is on, a profile this converter
/// can express in Clash YAML is dialed by Concord instead
/// of the Xray core / sing-box sidecar, behind one
/// loopback mixed-port inbound; the Xray tunnel's proxy
/// outbound becomes a plain SOCKS outbound aimed at that
/// port — the exact sidecar shape Sudoku/TrustTunnel use.
/// The Xray tunnel still owns TUN/routing/DNS/stats/proof;
/// Concord is only the dialer, so no TUN fd, no
/// VpnService capture and no routing change is involved.
///
/// Build 2205 (scan 70) — why the data path is three
/// layers (tunlink -> Xray -> Concord) and why none is
/// removable without a feature or safety loss, audited
/// against the connect path as shipped:
/// - tunlink (or hev, the owner's bridge choice) is the
///   only TUN reader; Concord's own TUN stays disabled
///   in the overlay, so capture/kill-switch/per-app
///   rules keep the one proven VpnService shape every
///   engine shares (Lantern/WARP included).
/// - Xray is not a pass-through for a Concord session:
///   its config still carries the routing posture
///   (direct/block/proxy rules, geo, Smart Iran), the
///   DNS section (scoped domestic/remote entries, hosts
///   pins, fakeDNS), sniffing (default ON, destOverride
///   with routeOnly:false), the LAN/local-proxy
///   inbounds, config mixins and the stats API the
///   session supervision, traffic accounting and proof
///   read. Dropping it (TUN -> tunlink -> Concord
///   directly) would silently discard every one of
///   those user settings for Concord sessions only.
/// - Concord is the carrier dial the owner enabled; it
///   replaces the Xray/sing-box outbound dial, it does
///   not add a second dial.
/// The DNS scopes are likewise disjoint, not duplicated
/// queries: app queries go to the TUN-advertised
/// localDns as ordinary UDP through the tunnel; Xray's
/// DNS module resolves for routing decisions and direct
/// outbounds; Concord's nameserver resolves the sniffed
/// domain destinations Xray hands it over SOCKS
/// (sniffing is default-on, so this is the common path,
/// and fakeDNS depends on it) plus, via the bootstrap
/// entries, the proxy server's own hostname — which
/// Xray never sees, its sidecar outbound being a
/// loopback literal. Removing Concord's DNS would push
/// those names to the system resolver on the physical
/// link. What WAS duplicated — the same globals/DNS
/// derivation written twice, once for the profile YAML
/// and once for the apply overlay — is single-sourced
/// in [_concordGlobals] below so the two can never
/// drift into two different DNS configurations.
///
/// Grammar: mihomo Clash YAML (Concord's native profile
/// format), verified field by field against the pinned
/// source: crates/config/src/proxy/parse.rs (+ parse/
/// tls.rs, transport.rs, ss.rs, wireguard.rs, naive.rs),
/// the engine-side builders in crates/proxy/src (vless
/// vision/encryption, hysteria2 obfs, ss ciphers, snell,
/// mieru, wireguard/amnezia, tlsmap reality/fingerprint),
/// crates/config/src/merge.rs (overlay semantics) and
/// docs/compatibility.md. MITM is never emitted: no
/// `mitm:` content exists in the generated profile, the
/// overlay carries mitm.enable:false and the apply
/// options carry mitmCapture:false (privacy law).
///
/// A profile the converter cannot express faithfully
/// (patched-core-only fields, transports Concord does
/// not serve, combinations Concord quarantines at build
/// time — REALITY over ws, vision over a transport stack,
/// an unknown SS cipher) is NOT half-converted:
/// [concordConfigError] names the reason and the connect
/// path falls back to the profile's normal engine with a
/// journal line, so enabling Concord can never silently
/// change what a profile does.

/// Protocols Concord serves as Clash outbounds (pinned
/// parse.rs T0+T1 proxy types) that Ember profiles carry.
/// Sudoku/TrustTunnel/Tailscale are T2 in Concord (set
/// aside there) and OpenConnect has no Concord type; they
/// stay on their own engines.
bool concordProtocolSupported(Protocol p) => switch (p) {
  Protocol.vless ||
  Protocol.vmess ||
  Protocol.trojan ||
  Protocol.shadowsocks ||
  Protocol.hysteria2 ||
  Protocol.tuic ||
  Protocol.anytls ||
  Protocol.snell ||
  Protocol.naive ||
  Protocol.mieru ||
  Protocol.wireguard ||
  Protocol.socks ||
  Protocol.http ||
  Protocol.ssh => true,
  _ => false,
};

/// The transport name Concord sees: case-folded, the
/// Xray aliases `raw` (= tcp) and `splithttp` (= xhttp)
/// mapped to the mihomo spelling.
String _net(Profile p) {
  final n = p.network.trim().toLowerCase();
  return switch (n) {
    '' || 'raw' => 'tcp',
    'splithttp' => 'xhttp',
    _ => n,
  };
}

/// The stream security Concord sees ('none' is no
/// security in the link grammar).
String _sec(Profile p) {
  final s = p.security.trim().toLowerCase();
  return s == 'none' ? '' : s;
}

/// The server address as Concord dials it: an IPv6
/// literal loses its brackets (the bracketed form is URI
/// syntax, not a host — Concord would resolve it as a
/// name and fail).
String _server(Profile p) {
  var a = p.address.trim();
  if (a.startsWith('[') && a.endsWith(']')) {
    a = a.substring(1, a.length - 1);
  }
  return a;
}

const _streamProtos = {Protocol.vless, Protocol.vmess, Protocol.trojan};

/// Protocols whose TLS block Concord reads through
/// tls_fields (alpn / skip-cert-verify / fingerprint pin
/// / client-fingerprint / ech-opts).
const _tlsProtos = {
  Protocol.vless,
  Protocol.vmess,
  Protocol.trojan,
  Protocol.hysteria2,
  Protocol.tuic,
  Protocol.anytls,
  Protocol.naive,
};

/// A SHA-256 certificate pin in the core's format
/// (comma-separated 64-hex entries, colons allowed) —
/// the tls_cert_pin.dart rule, kept local so the
/// converter does not pull the crypto package in.
bool _isPin(String value) {
  var saw = false;
  for (final part in value.split(',')) {
    final v = part.trim();
    if (v.isEmpty) continue;
    final hex = v.replaceAll(':', '');
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(hex)) return false;
    saw = true;
  }
  return saw;
}

/// The effective certificate pin: the typed field, or a
/// legacy pin riding in [Profile.fingerprint] (the
/// config_builder rule). '' when neither carries one.
String _pin(Profile p) {
  if (_isPin(p.tlsCertPin)) return p.tlsCertPin.trim();
  if (_isPin(p.fingerprint)) return p.fingerprint.trim();
  return '';
}

/// Concord's client-fingerprint names (crates/tls
/// fingerprints.rs ALL) plus the deprecated mihomo
/// spellings it maps (config proxy/warn.rs).
const _fingerprints = {
  'chrome',
  'firefox',
  'safari',
  'ios',
  'android',
  'edge',
  '360',
  'qq',
  'random',
  'chrome120',
  'firefox120',
  'safari16',
  'none',
  'randomized',
  'chrome_psk',
  'chrome_psk_shuffle',
  'chrome_padding_psk_shuffle',
  'chrome_pq',
  'chrome_pq_psk',
};

/// The uTLS fingerprint to emit, '' for none (a
/// pin-shaped value is a certificate pin, never a
/// fingerprint — the config_builder rule).
String _clientFingerprint(Profile p) {
  final fp = p.fingerprint.trim().toLowerCase();
  if (fp.isEmpty || _isPin(p.fingerprint)) return '';
  return fp;
}

/// The stored transport headers as a string map, or null
/// when the stored JSON is not an object of scalars.
Map<String, String>? _transportHeaders(Profile p) {
  if (p.transportHeaders.isEmpty) return const {};
  try {
    final decoded = jsonDecode(p.transportHeaders);
    if (decoded is! Map) return null;
    return {
      for (final e in decoded.entries)
        e.key.toString(): e.value is List
            ? (e.value as List).map((v) => v.toString()).join(', ')
            : e.value.toString(),
    };
  } catch (_) {
    return null;
  }
}

/// Build 2215 (rescan 2214 A3): the TCP header
/// camouflage detail's headers map as name → values, or
/// null when the stored JSON is not an object of
/// scalars/lists. Concord's http-opts headers are a
/// list-map, so the stored shape rides whole.
Map<String, List<String>>? _tcpHeaderHeaders(Profile p) {
  if (p.tcpHeaderHeaders.isEmpty) return const {};
  try {
    final decoded = jsonDecode(p.tcpHeaderHeaders);
    if (decoded is! Map) return null;
    final out = <String, List<String>>{};
    for (final e in decoded.entries) {
      final v = e.value;
      if (v is List) {
        out[e.key.toString()] = [for (final x in v) x.toString()];
      } else if (v is String || v is num || v is bool) {
        out[e.key.toString()] = [v.toString()];
      } else {
        return null;
      }
    }
    return out;
  } catch (_) {
    return null;
  }
}

/// The ECH shape Concord takes: a base64 ECHConfigList
/// rides ech-opts.config; the Xray query form
/// ("name+udp://…") rides ech-opts.query-server-name
/// (Concord resolves the list itself through the
/// proxy-server resolver — tlsmap.rs EnvEch). Null when
/// the stored value is neither.
({String config, String queryName})? _ech(Profile p) {
  final v = p.echConfigList.trim();
  if (v.isEmpty) return (config: '', queryName: '');
  if (!v.contains('://') && RegExp(r'^[A-Za-z0-9+/=_-]+$').hasMatch(v)) {
    // Concord base64-decodes with the STANDARD alphabet
    // and quarantines on failure (parse/tls.rs) — a
    // url-safe-only value must refuse here instead.
    try {
      base64Decode(base64.normalize(v));
    } catch (_) {
      return null;
    }
    return (config: v, queryName: '');
  }
  final plus = v.indexOf('+');
  if (plus > 0 && v.substring(plus).contains('://')) {
    return (config: '', queryName: v.substring(0, plus));
  }
  return null;
}

/// XHTTP `extra` keys (Xray camelCase) Concord's
/// xhttp-opts reads (parse/transport.rs xhttp_opts),
/// mapped to the mihomo spelling.
const _xhttpExtraKeys = {
  'noGRPCHeader': 'no-grpc-header',
  'xPaddingBytes': 'x-padding-bytes',
  'xPaddingObfsMode': 'x-padding-obfs-mode',
  'xPaddingKey': 'x-padding-key',
  'xPaddingHeader': 'x-padding-header',
  'xPaddingPlacement': 'x-padding-placement',
  'xPaddingMethod': 'x-padding-method',
  'uplinkHTTPMethod': 'uplink-http-method',
  'sessionPlacement': 'session-placement',
  'sessionKey': 'session-key',
  'sessionTable': 'session-table',
  'sessionLength': 'session-length',
  'seqPlacement': 'seq-placement',
  'seqKey': 'seq-key',
  'uplinkDataPlacement': 'uplink-data-placement',
  'uplinkDataKey': 'uplink-data-key',
  'uplinkChunkSize': 'uplink-chunk-size',
  'scMaxEachPostBytes': 'sc-max-each-post-bytes',
  'scMinPostsIntervalMs': 'sc-min-posts-interval-ms',
};

/// xmux (Xray) → reuse-settings (mihomo) key mapping.
const _xmuxKeys = {
  'maxConcurrency': 'max-concurrency',
  'maxConnections': 'max-connections',
  'cMaxReuseTimes': 'c-max-reuse-times',
  'hMaxRequestTimes': 'h-max-request-times',
  'hMaxReusableSecs': 'h-max-reusable-secs',
  'hKeepAlivePeriod': 'h-keep-alive-period',
};

/// The decoded XHTTP extra object, or null when the
/// stored text is not a JSON object.
Map<String, dynamic>? _xhttpExtra(Profile p) {
  if (p.xhttpExtra.isEmpty) return const {};
  try {
    final decoded = jsonDecode(p.xhttpExtra);
    if (decoded is Map) return decoded.cast<String, dynamic>();
  } catch (_) {
    // Malformed extra: the builder ignores it too.
  }
  return null;
}

/// The first XHTTP-extra key Concord cannot apply, or
/// null. path/host/mode in extra are shadowed by the
/// profile's own fields (the builder's merge order), so
/// they are not losses; headers/xmux/downloadSettings
/// and the mapped scalar keys ride xhttp-opts.
String? _xhttpExtraError(Profile p) {
  final extra = _xhttpExtra(p);
  if (extra == null) return null; // builder ignores it
  for (final key in extra.keys) {
    if (key == 'path' || key == 'host' || key == 'mode') continue;
    if (key == 'headers' || key == 'xmux') continue;
    if (_xhttpExtraKeys.containsKey(key)) continue;
    if (key == 'downloadSettings') {
      final ds = extra[key];
      if (ds is! Map) return 'downloadSettings';
      for (final dk in ds.keys) {
        const known = {
          'path',
          'host',
          'headers',
          'server',
          'port',
          'security',
          'tlsSettings',
          'realitySettings',
          'xmux',
          'alpn',
        };
        if (!known.contains(dk)) return 'downloadSettings.$dk';
        if (dk == 'realitySettings' && ds[dk] is Map) {
          for (final rk in (ds[dk] as Map).keys) {
            const rknown = {
              'publicKey',
              'shortId',
              'serverName',
              'fingerprint',
            };
            if (!rknown.contains(rk)) {
              return 'downloadSettings.realitySettings.$rk';
            }
          }
        }
        if (dk == 'tlsSettings' && ds[dk] is Map) {
          for (final tk in (ds[dk] as Map).keys) {
            const tknown = {
              'serverName',
              'alpn',
              'fingerprint',
              'allowInsecure',
              'pinnedPeerCertSha256',
              'echConfigList',
            };
            if (!tknown.contains(tk)) {
              return 'downloadSettings.tlsSettings.$tk';
            }
          }
        }
      }
      continue;
    }
    return key;
  }
  return null;
}

/// Shadowsocks ciphers Concord builds (proxy/ss/
/// crypto.rs parse_method + the legacy chacha20/
/// xchacha20 path in ss/mod.rs). Anything else is set
/// aside there with a warning — refuse here so the
/// profile keeps its normal engine instead.
const _ssCiphers = {
  'none',
  'aes-128-gcm',
  'aes-256-gcm',
  'aes-128-ccm',
  'aes-256-ccm',
  'aes-128-gcm-siv',
  'aes-256-gcm-siv',
  'chacha20-ietf-poly1305',
  'xchacha20-ietf-poly1305',
  '2022-blake3-aes-128-gcm',
  '2022-blake3-aes-256-gcm',
  '2022-blake3-chacha20-poly1305',
  '2022-blake3-chacha8-poly1305',
  'aes-128-ctr',
  'aes-192-ctr',
  'aes-256-ctr',
  'aes-128-cfb',
  'aes-192-cfb',
  'aes-256-cfb',
  'rc4-md5',
  'chacha20-ietf',
  'chacha20',
  'xchacha20',
};

bool _isUuid(String v) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
  r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
).hasMatch(v.trim());

/// A WireGuard key Concord accepts: standard base64
/// decoding to exactly 32 bytes (wireguard/config.rs).
bool _isWgKey(String v) {
  try {
    return base64Decode(v.trim()).length == 32;
  } catch (_) {
    return false;
  }
}

/// The first reason [p] cannot run on Concord, or null
/// when it can. Checked before the engine ever starts.
String? concordConfigError(Profile p) {
  if (!concordProtocolSupported(p.protocol)) {
    return 'Concord does not serve ${p.protocol.label} profiles';
  }
  if (_server(p).isEmpty) return 'the profile has no server address';
  if (p.port < 1 || p.port > 65535) {
    return 'the profile has no valid server port';
  }
  // Patched-Xray-only dial shaping Concord cannot apply.
  if (p.finalMask.isNotEmpty) {
    return 'the profile carries a finalMask Concord cannot apply';
  }
  if (p.dialMode.trim().isNotEmpty) {
    return 'the profile carries a dial mode Concord cannot apply';
  }
  // Build 2215 (A3): TCP header detail — method/headers
  // emit into http-opts (below); the response object has
  // no http-opts spelling, and detail outside the
  // tcp+http-header shape the builder applies is a loss
  // either way. Both refuse by name, never drop silently.
  if (p.tcpHeaderResponse.isNotEmpty) {
    return 'the profile carries a TCP header response Concord '
        'cannot apply';
  }
  if (p.tcpHeaderMethod.isNotEmpty || p.tcpHeaderHeaders.isNotEmpty) {
    final applies =
        _streamProtos.contains(p.protocol) &&
        _net(p) == 'tcp' &&
        p.headerType == 'http';
    if (!applies || _tcpHeaderHeaders(p) == null) {
      return 'the profile carries TCP header detail Concord '
          'cannot apply';
    }
  }
  if (p.hasVlessEncryption &&
      (p.protocol != Protocol.vless ||
          !isValidVlessEncryption(p.vlessEncryption))) {
    return 'the profile carries VLESS encryption Concord cannot apply';
  }
  if (p.tlsCertPin.isNotEmpty && !_isPin(p.tlsCertPin)) {
    return 'the profile carries a TLS certificate pin Concord cannot apply';
  }
  if (_pin(p).isNotEmpty &&
      !_tlsProtos.contains(p.protocol) &&
      p.protocol != Protocol.socks &&
      p.protocol != Protocol.http) {
    return 'the profile carries a TLS certificate pin Concord cannot apply';
  }
  if (_pin(p).split(',').where((e) => e.trim().isNotEmpty).length > 1) {
    // Concord's fingerprint pin is ONE hash
    // (tls/policy.rs parse_pin); the Xray pin accepts
    // several (leaf + CA). Emitting only the first
    // would narrow what the profile accepts.
    return 'the profile carries TLS certificate pins Concord '
        'cannot apply';
  }
  if (p.pqv.isNotEmpty) {
    return 'the profile carries REALITY PQ verification Concord cannot apply';
  }
  if (p.xdnsDomain.isNotEmpty || p.xicmpEnabled) {
    return 'the profile carries an XDNS/XICMP mask Concord cannot apply';
  }
  if (p.addressMode == 'gateway') {
    return 'the profile dials the network gateway, which '
        'Concord cannot resolve';
  }
  if (p.hasShaping) {
    return 'the profile carries anti-filter shaping Concord '
        'cannot apply';
  }
  if (p.zapretStrategy.isNotEmpty) {
    return 'the profile is dialed through a desync hop '
        'Concord cannot apply';
  }
  if (p.muxOverride == 'on' &&
      (p.protocol == Protocol.vless || p.protocol == Protocol.vmess)) {
    // Xray mux is mux.cool framing; Concord's smux is a
    // different protocol the server would not answer.
    return 'the profile forces mux, which Concord cannot '
        'apply';
  }
  if (p.cipherSuites.isNotEmpty) {
    return 'the profile carries TLS cipher suites Concord '
        'cannot apply';
  }
  if (p.spiderX.isNotEmpty) {
    return 'the profile carries a REALITY spiderX Concord '
        'cannot apply';
  }
  if (p.grpcAuthority.isNotEmpty) {
    return 'the profile carries a gRPC authority Concord '
        'cannot apply';
  }
  if (p.echConfigList.isNotEmpty) {
    if (!_tlsProtos.contains(p.protocol)) {
      return 'the profile carries ECH settings Concord cannot '
          'apply';
    }
    if (_ech(p) == null) {
      return 'the profile carries ECH settings Concord cannot '
          'apply';
    }
  }
  // Fingerprint: an unknown name is ignored by Concord
  // (tlsmap.rs) where the Xray core hard-fails — the
  // profile keeps its normal engine rather than dialing
  // with a silently different hello. NaiveProxy always
  // sends Chrome's hello there, so a stored fingerprint
  // is a loss on Concord too.
  final fp = _clientFingerprint(p);
  if (fp.isNotEmpty) {
    if (!_fingerprints.contains(fp)) {
      return 'the profile carries a TLS fingerprint Concord '
          'cannot apply';
    }
    if (!_tlsProtos.contains(p.protocol) &&
        p.protocol != Protocol.snell &&
        p.protocol != Protocol.shadowsocks) {
      return 'the profile carries a TLS fingerprint Concord '
          'cannot apply';
    }
    if (p.protocol == Protocol.naive) {
      return 'the profile carries a TLS fingerprint Concord '
          'cannot apply';
    }
  }
  if (p.alpn.isNotEmpty && !_tlsProtos.contains(p.protocol)) {
    return 'the profile carries ALPN settings Concord cannot apply';
  }
  if (p.protocol == Protocol.naive && p.alpn.isNotEmpty) {
    // Concord's naive negotiates h2/h3 itself and ignores
    // alpn (parse/naive.rs); sing-box applies it.
    return 'the profile carries ALPN settings Concord cannot apply';
  }

  final net = _net(p);
  final sec = _sec(p);
  if (sec.isNotEmpty && sec != 'tls' && sec != 'reality') {
    return 'Concord does not serve the "${p.security}" '
        'security layer';
  }
  // REALITY rides vmess/vless/trojan only in mihomo
  // (parse/tls.rs tls_without_reality); anywhere else
  // Concord ignores reality-opts and the public key
  // would be silently dropped.
  if (sec == 'reality' && !_streamProtos.contains(p.protocol)) {
    return 'Concord does not serve REALITY for '
        '${p.protocol.label} profiles';
  }
  if (sec == 'reality') {
    if (p.publicKey.trim().isEmpty) {
      return 'a REALITY profile needs its public key';
    }
    // Concord validates the key/short-id at parse and
    // rejects the whole profile on a bad one
    // (parse/tls.rs reality_opts) — refuse here so the
    // fallback is the normal engine, not a dead start.
    var keyOk = false;
    try {
      keyOk =
          base64Url.decode(base64Url.normalize(p.publicKey.trim())).length ==
          32;
    } catch (_) {
      keyOk = false;
    }
    if (!keyOk) {
      return 'the REALITY public key is not one Concord can apply';
    }
    final sid = p.shortId.trim();
    if (sid.length.isOdd ||
        sid.length > 16 ||
        !RegExp(r'^[0-9a-fA-F]*$').hasMatch(sid)) {
      return 'the REALITY short ID is not one Concord can apply';
    }
    // REALITY is refused over ws/httpupgrade at node
    // build (proxy/link.rs check) and the node is set
    // aside — the profile keeps its normal engine.
    if (net == 'ws' || net == 'httpupgrade') {
      return 'Concord does not serve REALITY over the '
          '"$net" transport';
    }
  }
  // A TLS layer on a protocol with no TLS in Concord
  // would be dropped silently (the sanitizer already
  // strips it for ss/socks/http imports; socks/http TLS
  // IS real in Concord and rides plain_tls).
  if (sec == 'tls' &&
      (p.protocol == Protocol.shadowsocks ||
          p.protocol == Protocol.wireguard ||
          p.protocol == Protocol.snell ||
          p.protocol == Protocol.ssh ||
          p.protocol == Protocol.mieru)) {
    return 'Concord does not serve a TLS layer for '
        '${p.protocol.label} profiles';
  }

  // Transports. Stream protocols serve ws/grpc/h2/http/
  // httpupgrade/xhttp (parse/transport.rs); trojan's
  // h2/http collapse to plain TCP there, and anytls has
  // no transport at all — both would silently change
  // the dial, so they refuse by name.
  if (_streamProtos.contains(p.protocol)) {
    const nets = {'tcp', 'ws', 'grpc', 'h2', 'http', 'httpupgrade', 'xhttp'};
    if (!nets.contains(net)) {
      return 'Concord does not serve the "$net" transport';
    }
    if (p.protocol == Protocol.trojan && (net == 'h2' || net == 'http')) {
      return 'Concord does not serve the "$net" transport for '
          'Trojan';
    }
    if (net == 'h2' && sec.isEmpty) {
      // proxy/link.rs: the h2 network requires tls.
      return 'the profile carries an h2 transport without TLS '
          'Concord cannot apply';
    }
    if (p.headerType.isNotEmpty && p.headerType != 'none') {
      // The one camouflage Concord expresses is the TCP
      // HTTP header, as its http-obfs transport.
      if (!(net == 'tcp' && p.headerType == 'http')) {
        return 'the profile carries a header camouflage type '
            'Concord cannot apply';
      }
      // Build 2216 (rescan 2215 Low A2): trojan's
      // http/h2 transports collapse to plain TCP in
      // Concord (above) — the tcp+http-header shape
      // emits network:http, so a Trojan profile dialled
      // WITHOUT its camouflage while claiming it.
      // Refuse by name like the plain http transport.
      if (p.protocol == Protocol.trojan) {
        return 'Concord does not serve the TCP HTTP header '
            'camouflage for Trojan';
      }
      // Build 2216 (Low A3): vision needs a bare TLS
      // connection (below); the http-header camouflage
      // is a transport stack over it — every dial would
      // fail or shed the camouflage. Refuse by name.
      if (p.flow.startsWith('xtls-rprx-vision')) {
        return 'Concord does not serve a vision flow over '
            'the TCP HTTP header camouflage';
      }
    }
    if (p.transportHeaders.isNotEmpty) {
      if (_transportHeaders(p) == null) {
        return 'the profile carries transport headers Concord '
            'cannot apply';
      }
      if (net == 'grpc' || net == 'h2' || net == 'tcp') {
        return 'the profile carries transport headers Concord '
            'cannot apply';
      }
    }
    if (p.wsEarlyData > 0 && net != 'ws' && net != 'httpupgrade') {
      return 'the profile carries WebSocket early data Concord '
          'cannot apply';
    }
    if (net != 'xhttp' && p.xhttpExtra.isNotEmpty) {
      return 'the profile carries XHTTP extra settings Concord '
          'cannot apply';
    }
    if (net == 'xhttp') {
      final bad = _xhttpExtraError(p);
      if (bad != null) {
        return 'the profile carries XHTTP extra settings '
            '($bad) Concord cannot apply';
      }
      if (p.mode.isNotEmpty &&
          !const {
            'auto',
            'packet-up',
            'stream-up',
            'stream-one',
          }.contains(p.mode)) {
        return 'the profile carries an XHTTP mode Concord '
            'cannot apply';
      }
    }
    if (net == 'grpc' && p.mode.isNotEmpty && p.mode != 'gun') {
      // multiMode has no grpc-opts spelling in Concord.
      return 'the profile carries a gRPC mode Concord cannot '
          'apply';
    }
    if (net != 'grpc' && p.serviceName.isNotEmpty) {
      return 'the profile carries a gRPC service name Concord '
          'cannot apply';
    }
    if (net != 'xhttp' && net != 'grpc' && p.mode.isNotEmpty) {
      return 'the profile carries a transport mode Concord '
          'cannot apply';
    }
  } else if (p.protocol == Protocol.mieru) {
    if (net != 'tcp' && net != 'udp') {
      return 'Concord does not serve the "$net" transport for '
          'Mieru';
    }
  } else if (net != 'tcp') {
    return 'Concord does not serve the "$net" transport for '
        '${p.protocol.label}';
  }

  // Vision flow (proxy/vless/mod.rs): only vless, only
  // the xtls-rprx-vision prefix is honoured (any other
  // flow is dropped or quarantined there), and vision
  // needs a bare TLS connection — over any transport
  // stack (ws/grpc/xhttp/…) every dial fails. VLESS
  // encryption carries vision over a transport instead.
  if (p.flow.isNotEmpty) {
    if (p.protocol != Protocol.vless ||
        !p.flow.startsWith('xtls-rprx-vision')) {
      return 'the profile carries a flow Concord cannot apply';
    }
    if (!p.hasVlessEncryption) {
      if (sec.isEmpty) {
        return 'the profile carries a vision flow without TLS '
            'Concord cannot apply';
      }
      if (net != 'tcp') {
        return 'Concord does not serve a vision flow over the '
            '"$net" transport';
      }
    }
  }

  switch (p.protocol) {
    case Protocol.vless:
    case Protocol.vmess:
      if (p.uuidOrPassword.isEmpty) return 'the profile has no UUID';
      if (!_isUuid(p.uuidOrPassword)) {
        return 'the profile UUID is not one Concord can apply';
      }
      if (p.protocol == Protocol.vmess &&
          p.scy.isNotEmpty &&
          !const {
            'auto',
            'aes-128-gcm',
            'chacha20-poly1305',
            'none',
            'zero',
          }.contains(p.scy)) {
        return 'the profile carries a VMess cipher Concord '
            'cannot apply';
      }
    case Protocol.trojan:
    case Protocol.hysteria2:
    case Protocol.anytls:
    case Protocol.snell:
      if (p.uuidOrPassword.isEmpty) return 'the profile has no password';
    case Protocol.tuic:
      if (p.uuidOrPassword.isEmpty) return 'the profile has no UUID';
      if (!_isUuid(p.uuidOrPassword)) {
        return 'the profile UUID is not one Concord can apply';
      }
      // Concord quarantines a TUIC node without both uuid
      // and password (parse_tuic).
      if (p.method.isEmpty) return 'the profile has no TUIC password';
      if (p.congestionControl.isNotEmpty &&
          !const {
            'cubic',
            'new_reno',
            'bbr',
            'bbr_meta_v1',
            'bbr_meta_v2',
          }.contains(p.congestionControl)) {
        return 'the profile carries a TUIC congestion choice '
            'Concord cannot apply';
      }
      if (p.udpRelayMode.isNotEmpty &&
          !const {'native', 'quic'}.contains(p.udpRelayMode)) {
        return 'the profile carries a TUIC UDP relay mode '
            'Concord cannot apply';
      }
      if (p.tuicHeartbeat.isNotEmpty &&
          _heartbeatSeconds(p.tuicHeartbeat) == null) {
        return 'the profile carries a TUIC heartbeat Concord '
            'cannot apply';
      }
    case Protocol.shadowsocks:
      if (p.method.isEmpty) return 'the profile has no Shadowsocks method';
      if (!_ssCiphers.contains(p.method.trim().toLowerCase())) {
        return 'Concord does not serve the Shadowsocks cipher '
            '"${p.method}"';
      }
      if (p.uuidOrPassword.isEmpty) return 'the profile has no password';
      final pluginError = _ssPluginError(p);
      if (pluginError != null) return pluginError;
    case Protocol.wireguard:
      if (p.secretKey.isEmpty || p.peerPublicKey.isEmpty) {
        return 'the WireGuard profile has no key pair';
      }
      if (!_isWgKey(p.secretKey) ||
          !_isWgKey(p.peerPublicKey) ||
          (p.preSharedKey.isNotEmpty && !_isWgKey(p.preSharedKey))) {
        return 'the WireGuard keys are not ones Concord can apply';
      }
      final wgError = _wgError(p);
      if (wgError != null) return wgError;
    case Protocol.ssh:
      if (p.sshPassword.isEmpty && p.sshPrivateKey.isEmpty) {
        return 'the SSH profile has no password or private key';
      }
    case Protocol.mieru:
      if (p.username.isEmpty) return 'the profile has no username';
      if (p.uuidOrPassword.isEmpty) return 'the profile has no password';
    case Protocol.naive:
      // Build 2262 (scan 20): Naive fell through the
      // default arm — empty credentials passed validation
      // and only failed at the handshake.
      if (p.username.isEmpty) return 'the profile has no username';
      if (p.uuidOrPassword.isEmpty) return 'the profile has no password';
    default:
      break;
  }

  if (p.protocol == Protocol.hysteria2) {
    if (p.obfs.isNotEmpty && p.obfs != 'salamander' && p.obfs != 'gecko') {
      return 'Concord does not serve the Hysteria2 obfs '
          '"${p.obfs}"';
    }
    if (p.obfs.isNotEmpty && p.obfsPassword.isEmpty) {
      return 'the profile carries Hysteria2 obfs without a '
          'password Concord cannot apply';
    }
    if (p.obfs != 'gecko' &&
        (p.geckoMinPacketSize > 0 || p.geckoMaxPacketSize > 0)) {
      return 'the profile carries gecko packet sizes Concord '
          'cannot apply';
    }
    // Concord's Hysteria2 congestion is always BBR with
    // a profile (hysteria2/mod.rs initial_controller);
    // reno has no spelling there.
    if (p.hyCongestion.isNotEmpty &&
        !const {
          'bbr-standard',
          'bbr-conservative',
          'bbr-aggressive',
        }.contains(p.hyCongestion)) {
      return 'the profile carries a Hysteria2 congestion '
          'choice Concord cannot apply';
    }
    if (p.hyMport.isNotEmpty && _hyPorts(p.hyMport) == null) {
      return 'the profile carries a Hysteria2 port range '
          'Concord cannot apply';
    }
  }
  if (p.protocol == Protocol.snell) {
    final v = p.snellVersion == 0 ? 4 : p.snellVersion;
    if (v < 1 || v > 6) {
      return 'Concord does not serve Snell version $v';
    }
    if (p.obfs.isNotEmpty && !const {'http', 'tls'}.contains(p.obfs)) {
      return 'Concord does not serve the Snell obfs "${p.obfs}"';
    }
  }
  if (p.protocol == Protocol.naive) {
    for (final e in p.naiveExtras.entries) {
      switch (e.key) {
        case 'quic':
        case 'insecure_concurrency':
          if (e.key == 'insecure_concurrency' &&
              (int.tryParse(e.value) ?? 0) <= 0) {
            return 'the profile carries NaiveProxy options '
                '(insecure_concurrency) Concord cannot apply';
          }
        case 'udp_over_tcp':
        case 'udp-over-tcp':
        case 'quic_congestion_control':
        case 'quic-congestion-control':
          if (e.key.contains('congestion') &&
              !const {'', 'bbr', 'cubic', 'reno'}.contains(e.value)) {
            return 'the profile carries NaiveProxy options '
                '(${e.key}) Concord cannot apply';
          }
        default:
          return 'the profile carries NaiveProxy options '
              '(${e.key}) Concord cannot apply';
      }
    }
  }
  return null;
}

/// TUIC heartbeat ("10s" / "10" / "1m") as whole seconds
/// for Concord's heartbeat-interval (an integer there;
/// the quoted duration string used to reach it and fail
/// the parse). Null when unparseable.
int? _heartbeatSeconds(String v) {
  final m = RegExp(r'^(\d+)(ms|s|m)?$').firstMatch(v.trim());
  if (m == null) return null;
  final n = int.parse(m.group(1)!);
  return switch (m.group(2)) {
    'ms' => (n / 1000).ceil(),
    'm' => n * 60,
    _ => n,
  };
}

/// Hysteria2 port-hopping list in Concord's `ports`
/// spelling ("443,8443,10000-20000"), or null when a
/// token is not a port/range it parses.
String? _hyPorts(String mport) {
  final out = <String>[];
  for (final raw in mport.split(',')) {
    final token = raw.trim();
    if (token.isEmpty) continue;
    final m = RegExp(r'^(\d+)(?:[-:](\d+))?$').firstMatch(token);
    if (m == null) return null;
    final lo = int.parse(m.group(1)!);
    final hi = m.group(2) == null ? lo : int.parse(m.group(2)!);
    if (lo < 1 || hi > 65535 || lo > hi) return null;
    out.add(lo == hi ? '$lo' : '$lo-$hi');
  }
  return out.isEmpty ? null : out.join(',');
}

/// The Shadowsocks plugin refusal, or null. Concord
/// serves obfs / v2ray-plugin / shadow-tls (parse/ss.rs
/// T0+T1 plugins); option keys outside each plugin's
/// grammar would be dropped silently there.
String? _ssPluginError(Profile p) {
  if (p.plugin.isEmpty) return null;
  final st = p.shadowTlsPlugin;
  if (st != null) {
    if (st.host.isEmpty || st.password.isEmpty) {
      return 'the Shadowsocks shadow-tls plugin has no host '
          'or password Concord can apply';
    }
    // Extra option keys beyond host/password/version.
    for (final part in p.plugin.split(';').skip(1)) {
      final key = part.split('=').first.trim().toLowerCase();
      if (key.isNotEmpty &&
          !const {'host', 'password', 'version'}.contains(key)) {
        return 'Concord cannot apply the Shadowsocks plugin '
            'option "$key"';
      }
    }
    return null;
  }
  final parts = p.plugin.split(';');
  final name = parts.first.trim().toLowerCase();
  if (name != 'obfs' && name != 'obfs-local' && name != 'v2ray-plugin') {
    return 'Concord does not serve the Shadowsocks plugin '
        '"${p.plugin}"';
  }
  final knownOpts = name == 'v2ray-plugin'
      ? const {'mode', 'host', 'path', 'tls', 'mux'}
      : const {'mode', 'host', 'obfs', 'obfs-host'};
  final opts = _pluginOpts(p);
  for (final key in opts.keys) {
    if (!knownOpts.contains(key)) {
      return 'Concord cannot apply the Shadowsocks plugin '
          'option "$key"';
    }
  }
  if (name == 'v2ray-plugin') {
    final mode = opts['mode'];
    if (mode != null && mode != 'websocket') {
      return 'Concord does not serve the Shadowsocks plugin '
          'mode "$mode"';
    }
  } else {
    final mode = opts['obfs'] ?? opts['mode'];
    if (mode != 'tls' && mode != 'http') {
      return 'Concord does not serve the Shadowsocks obfs '
          'mode "${mode ?? ''}"';
    }
  }
  return null;
}

/// SIP002 plugin options, percent-decoded, bare flags
/// (v2ray-plugin's `tls`) as 'true'.
Map<String, String> _pluginOpts(Profile p) {
  final opts = <String, String>{};
  for (final part in p.plugin.split(';').skip(1)) {
    final seg = part.trim();
    if (seg.isEmpty) continue;
    final eq = seg.indexOf('=');
    if (eq <= 0) {
      opts[seg.toLowerCase()] = 'true';
      continue;
    }
    var value = seg.substring(eq + 1);
    try {
      value = Uri.decodeComponent(value);
    } catch (_) {
      // A literal % in a value is legal; keep it raw.
    }
    opts[seg.substring(0, eq).trim().toLowerCase()] = value;
  }
  return opts;
}

/// WireGuard refusals beyond the key pair, or null:
/// fallback endpoints and interface scripts/extras have
/// no Concord spelling; AmneziaWG parameters DO
/// (amnezia-wg-option) when they are single numbers /
/// DSL strings Concord's legacy flavour reads.
String? _wgError(Profile p) {
  if (p.wgFallbackEndpoints.isNotEmpty) {
    return 'the profile carries WireGuard fallback '
        'endpoints the plain-WireGuard walk dials and '
        'Concord cannot';
  }
  if (p.wgExtraKeys.isNotEmpty ||
      p.wgPreUp.isNotEmpty ||
      p.wgPostUp.isNotEmpty ||
      p.wgPreDown.isNotEmpty ||
      p.wgPostDown.isNotEmpty) {
    return 'the profile carries WireGuard interface '
        'extras Concord cannot apply';
  }
  // One ip + one ipv6 in Concord's grammar; a second
  // address of either family would be dropped.
  final addrs = p.localAddress
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  var v4 = 0, v6 = 0;
  for (final a in addrs) {
    final host = a.split('/').first;
    final parsed = InternetAddress.tryParse(host);
    if (parsed == null) {
      return 'the WireGuard local address is not one Concord '
          'can apply';
    }
    if (parsed.type == InternetAddressType.IPv6) {
      v6++;
    } else {
      v4++;
    }
  }
  if (v4 > 1 || v6 > 1) {
    return 'the profile carries WireGuard local addresses '
        'Concord cannot apply';
  }
  for (final a in p.wgAllowedIPs.split(',')) {
    final t = a.trim();
    if (t.isEmpty) continue;
    if (InternetAddress.tryParse(t.split('/').first) == null) {
      return 'the WireGuard allowed IPs are not ones Concord '
          'can apply';
    }
  }
  if (p.reserved.isNotEmpty) {
    final parts = p.reserved.split(',').map((e) => e.trim()).toList();
    final ok =
        parts.length == 3 &&
        parts.every((e) {
          final v = int.tryParse(e);
          return v != null && v >= 0 && v <= 255;
        });
    if (!ok) {
      return 'the WireGuard reserved bytes are not ones '
          'Concord can apply';
    }
  }
  // AmneziaWG numeric parameters: Concord's jc/jmin/
  // jmax/s1-s4 are integers — a range value ("5-10")
  // the WG Tunnel backend accepts has no spelling.
  for (final v in [
    p.awgJc,
    p.awgJmin,
    p.awgJmax,
    p.awgS1,
    p.awgS2,
    p.awgS3,
    p.awgS4,
  ]) {
    if (v.isNotEmpty && int.tryParse(v.trim()) == null) {
      return 'the profile carries AmneziaWG parameters Concord '
          'cannot apply';
    }
  }
  return null;
}

/// YAML scalar: always double-quoted JSON-style, which is
/// valid YAML and needs no escaping rules of our own.
String _q(String v) => jsonEncode(v);

String _scalar(Object? v) => switch (v) {
  String s => _q(s),
  bool b => '$b',
  num n => '$n',
  _ => _q('$v'),
};

/// The Clash proxy entry for [p] as YAML lines (2-space
/// indent under `proxies:`). Caller checked
/// [concordConfigError] == null.
List<String> _proxyLines(
  Profile p, {
  bool udpEnabled = true,
  bool preserveGrpcPath = false,
}) {
  // `udp: true` only where the protocol really relays
  // UDP and the user's UDP setting allows it. Snell
  // relays UDP from version 3 (snell/mod.rs); AnyTLS and
  // Mieru carry UDP associations; SSH/HTTP/Naive do not.
  final snellVersion = p.snellVersion == 0 ? 4 : p.snellVersion;
  final udpCapable = switch (p.protocol) {
    Protocol.vless ||
    Protocol.vmess ||
    Protocol.trojan ||
    Protocol.shadowsocks ||
    Protocol.hysteria2 ||
    Protocol.tuic ||
    Protocol.anytls ||
    Protocol.mieru ||
    Protocol.wireguard ||
    Protocol.socks => true,
    Protocol.snell => snellVersion >= 3,
    _ => false,
  };
  final lines = <String>[
    '  - name: ${_q('ember')}',
    '    type: ${_q(switch (p.protocol) {
      Protocol.shadowsocks => 'ss',
      Protocol.socks => 'socks5',
      _ => p.protocol.name,
    })}',
    // WireGuard's endpoint rides its peers entry below.
    if (p.protocol != Protocol.wireguard) ...[
      '    server: ${_q(_server(p))}',
      '    port: ${p.port}',
    ],
    if (udpEnabled && udpCapable) '    udp: true',
  ];
  void add(String key, Object? value) {
    if (value == null) return;
    if (value is String && value.isEmpty) return;
    lines.add('    $key: ${_scalar(value)}');
  }

  final sec = _sec(p);
  final tls = sec == 'tls' || sec == 'reality';
  // SNI is the profile's own sni only: the transport
  // host is a Host header, not a server name (the Xray
  // builder falls back to the address, and so does
  // Concord when servername/sni is absent).
  // Build 2226 (Low A8): padded sni/pbk trim.
  final sni = p.sni.trim();
  final pin = _pin(p);
  final fp = _clientFingerprint(p);

  void addAlpn() {
    final alpn = p.alpn
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (alpn.isNotEmpty) {
      lines.add('    alpn: [${alpn.map(_q).join(', ')}]');
    }
  }

  void addTlsCommon({bool clientFingerprint = true}) {
    if (clientFingerprint) {
      // REALITY needs a uTLS fingerprint in Concord
      // (tlsmap.rs); the Xray builder defaults chrome.
      add(
        'client-fingerprint',
        fp.isNotEmpty ? fp : (sec == 'reality' ? 'chrome' : ''),
      );
    }
    addAlpn();
    if (p.allowInsecure) add('skip-cert-verify', true);
    // The certificate pin rides Concord's `fingerprint`
    // (mihomo's pin field, tls/policy.rs); a multi-pin
    // profile refused in concordConfigError.
    if (pin.isNotEmpty) add('fingerprint', pin);
    final ech = _ech(p);
    if (ech != null && (ech.config.isNotEmpty || ech.queryName.isNotEmpty)) {
      lines.add('    ech-opts:');
      lines.add('      enable: true');
      if (ech.config.isNotEmpty) {
        lines.add('      config: ${_q(ech.config)}');
      }
      if (ech.queryName.isNotEmpty) {
        lines.add('      query-server-name: ${_q(ech.queryName)}');
      }
    }
  }

  void addReality() {
    if (sec != 'reality') return;
    lines.add('    reality-opts:');
    lines.add('      public-key: ${_q(p.publicKey.trim())}');
    if (p.shortId.trim().isNotEmpty) {
      lines.add('      short-id: ${_q(p.shortId.trim())}');
    }
  }

  switch (p.protocol) {
    case Protocol.vless:
      add('uuid', p.uuidOrPassword);
      add('flow', p.flow);
      if (p.hasVlessEncryption) add('encryption', p.vlessEncryption);
      if (tls) add('tls', true);
      add('servername', sni);
      addTlsCommon();
      addReality();
    case Protocol.vmess:
      add('uuid', p.uuidOrPassword);
      add('alterId', p.aid);
      add('cipher', p.scy.isEmpty ? 'auto' : p.scy);
      if (tls) add('tls', true);
      add('servername', sni);
      addTlsCommon();
      addReality();
    case Protocol.trojan:
      add('password', p.uuidOrPassword);
      add('sni', sni);
      addTlsCommon();
      addReality();
    case Protocol.shadowsocks:
      add('cipher', p.method.trim().toLowerCase());
      add('password', p.uuidOrPassword);
      add('client-fingerprint', fp);
      final st = p.shadowTlsPlugin;
      if (st != null) {
        // Concord serves shadow-tls in front of ss
        // (compatibility.md); the mihomo spelling.
        add('plugin', 'shadow-tls');
        lines.add('    plugin-opts:');
        lines.add('      host: ${_q(st.host)}');
        lines.add('      password: ${_q(st.password)}');
        lines.add('      version: ${st.version}');
      } else if (p.plugin.isNotEmpty) {
        final rawName = p.plugin.split(';').first.trim().toLowerCase();
        final isObfs = rawName == 'obfs' || rawName == 'obfs-local';
        add('plugin', isObfs ? 'obfs' : rawName);
        final opts = _pluginOpts(p);
        lines.add('    plugin-opts:');
        if (isObfs) {
          lines.add('      mode: ${_q(opts['obfs'] ?? opts['mode'] ?? '')}');
          final host = opts['obfs-host'] ?? opts['host'];
          if (host != null && host.isNotEmpty) {
            lines.add('      host: ${_q(host)}');
          }
        } else {
          // v2ray-plugin: Concord requires mode websocket
          // explicitly (parse/ss.rs); the SIP002 bare
          // `tls` flag is a boolean there, not a mode.
          lines.add('      mode: ${_q('websocket')}');
          if (opts['host']?.isNotEmpty ?? false) {
            lines.add('      host: ${_q(opts['host']!)}');
          }
          if (opts['path']?.isNotEmpty ?? false) {
            lines.add('      path: ${_q(opts['path']!)}');
          }
          if (opts['tls'] == 'true' || opts['tls'] == '1') {
            lines.add('      tls: true');
          }
          if (opts.containsKey('mux')) {
            lines.add(
              '      mux: ${opts['mux'] == 'true' || opts['mux'] == '1'}',
            );
          }
        }
      }
    case Protocol.hysteria2:
      add('password', p.uuidOrPassword);
      add('sni', sni);
      addTlsCommon();
      if (p.obfs.isNotEmpty) {
        add('obfs', p.obfs);
        add('obfs-password', p.obfsPassword);
        if (p.obfs == 'gecko') {
          if (p.geckoMinPacketSize > 0) {
            add('obfs-min-packet-size', p.geckoMinPacketSize);
          }
          if (p.geckoMaxPacketSize > 0) {
            add('obfs-max-packet-size', p.geckoMaxPacketSize);
          }
        }
      }
      if (p.upMbps > 0) add('up', '${p.upMbps} Mbps');
      if (p.downMbps > 0) add('down', '${p.downMbps} Mbps');
      if (p.hyMport.isNotEmpty) add('ports', _hyPorts(p.hyMport));
      if (p.hyCongestion.isNotEmpty) {
        add('bbr-profile', p.hyCongestion.substring(4));
      }
    case Protocol.tuic:
      add('uuid', p.uuidOrPassword);
      // TUIC password rides [Profile.method] (the
      // sing-box emitter's convention).
      add('password', p.method);
      add('sni', sni);
      add('congestion-controller', p.congestionControl);
      add('udp-relay-mode', p.udpRelayMode);
      if (p.zeroRttHandshake) add('reduce-rtt', true);
      if (p.udpOverStream) add('udp-over-stream', true);
      final heartbeat = _heartbeatSeconds(p.tuicHeartbeat);
      if (heartbeat != null && heartbeat > 0) {
        add('heartbeat-interval', heartbeat);
      }
      if (p.disableSni) add('disable-sni', true);
      if (p.allowInsecure || p.tuicAllowInsecure) {
        // addTlsCommon also emits skip-cert-verify from
        // allowInsecure; emit once here for the TUIC-only
        // flag and let the common block handle the rest.
        if (!p.allowInsecure) add('skip-cert-verify', true);
      }
      addTlsCommon();
    case Protocol.anytls:
      add('password', p.uuidOrPassword);
      add('sni', sni);
      addTlsCommon();
    case Protocol.snell:
      add('psk', p.uuidOrPassword);
      add('version', snellVersion);
      add('client-fingerprint', fp);
      if (p.obfs.isNotEmpty) {
        lines.add('    obfs-opts:');
        lines.add('      mode: ${_q(p.obfs)}');
        if (p.obfsPassword.isNotEmpty) {
          lines.add('      host: ${_q(p.obfsPassword)}');
        }
      }
    case Protocol.naive:
      add('username', p.username);
      add('password', p.uuidOrPassword);
      add('sni', sni);
      // Naive's alpn/fingerprint refuse in
      // concordConfigError; pin/ech/skip ride the TLS
      // block Concord reads for naive.
      if (p.allowInsecure) add('skip-cert-verify', true);
      if (pin.isNotEmpty) {
        add('fingerprint', pin);
      }
      final ech = _ech(p);
      if (ech != null && (ech.config.isNotEmpty || ech.queryName.isNotEmpty)) {
        lines.add('    ech-opts:');
        lines.add('      enable: true');
        if (ech.config.isNotEmpty) {
          lines.add('      config: ${_q(ech.config)}');
        }
        if (ech.queryName.isNotEmpty) {
          lines.add('      query-server-name: ${_q(ech.queryName)}');
        }
      }
      final extras = p.naiveExtras;
      if (extras['quic'] == 'true' || extras['quic'] == '1') {
        add('quic', true);
      }
      final concurrency = int.tryParse(extras['insecure_concurrency'] ?? '');
      if (concurrency != null && concurrency > 0) {
        add('insecure-concurrency', concurrency);
      }
      if (extras['udp_over_tcp'] == 'true' ||
          extras['udp_over_tcp'] == '1' ||
          extras['udp-over-tcp'] == 'true' ||
          extras['udp-over-tcp'] == '1') {
        add('udp-over-tcp', true);
      }
      final congestion =
          extras['quic_congestion_control'] ??
          extras['quic-congestion-control'];
      if (congestion != null && congestion.isNotEmpty) {
        add('quic-congestion-control', congestion);
      }
    case Protocol.mieru:
      add('transport', _net(p) == 'udp' ? 'UDP' : 'TCP');
      add('username', p.username);
      add('password', p.uuidOrPassword);
    case Protocol.wireguard:
      add('private-key', p.secretKey);
      final addrs = p.localAddress
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      var sawV4 = false;
      for (final a in addrs) {
        if (InternetAddress.tryParse(a.split('/').first)?.type ==
            InternetAddressType.IPv6) {
          add('ipv6', a);
        } else {
          add('ip', a);
          sawV4 = true;
        }
      }
      // The Xray builder's default local address when
      // the profile carries none.
      if (!sawV4 && addrs.isEmpty) add('ip', '172.16.0.2/32');
      // MTU clamped to the app's TUN range, as the Xray
      // builder clamps it (build 2125).
      add('mtu', p.mtu.clamp(1280, 1500));
      if (p.keepAlive > 0) add('persistent-keepalive', p.keepAlive);
      // The .conf's DNS is NOT emitted: the tunnel's DNS
      // comes from Settings on every engine (the model
      // note), and Concord's wg dns would resolve
      // destination names inside the WG stack instead.
      if (p.hasAmneziaParams) {
        lines.add('    amnezia-wg-option:');
        final version =
            (p.awgS3.isNotEmpty ||
                p.awgS4.isNotEmpty ||
                p.awgI1.isNotEmpty ||
                p.awgJ1.isNotEmpty)
            ? 2
            : 1;
        lines.add('      version: $version');
        void awgInt(String key, String v) {
          final n = int.tryParse(v.trim());
          if (n != null) lines.add('      $key: $n');
        }

        void awgStr(String key, String v) {
          if (v.isNotEmpty) lines.add('      $key: ${_q(v)}');
        }

        awgInt('jc', p.awgJc);
        awgInt('jmin', p.awgJmin);
        awgInt('jmax', p.awgJmax);
        awgInt('s1', p.awgS1);
        awgInt('s2', p.awgS2);
        awgInt('s3', p.awgS3);
        awgInt('s4', p.awgS4);
        awgStr('h1', p.awgH1);
        awgStr('h2', p.awgH2);
        awgStr('h3', p.awgH3);
        awgStr('h4', p.awgH4);
        awgStr('i1', p.awgI1);
        awgStr('i2', p.awgI2);
        awgStr('i3', p.awgI3);
        awgStr('i4', p.awgI4);
        awgStr('i5', p.awgI5);
        awgStr('j1', p.awgJ1);
        awgStr('j2', p.awgJ2);
        awgStr('j3', p.awgJ3);
      }
      // The peer rides `peers:` — a top-level
      // allowed-ips is ignored by Concord
      // (parse/wireguard.rs), which silently turned a
      // split-tunnel conf full-tunnel.
      final allowed = p.wgAllowedIPs
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      lines.add('    peers:');
      lines.add('      - server: ${_q(_server(p))}');
      lines.add('        port: ${p.port}');
      lines.add('        public-key: ${_q(p.peerPublicKey)}');
      if (p.preSharedKey.isNotEmpty) {
        lines.add('        pre-shared-key: ${_q(p.preSharedKey)}');
      }
      if (p.reserved.isNotEmpty) {
        final parts = p.reserved
            .split(',')
            .map((e) => int.parse(e.trim()))
            .toList();
        lines.add('        reserved: [${parts.join(', ')}]');
      }
      final effectiveAllowed = allowed.isEmpty
          ? const ['0.0.0.0/0', '::/0']
          : allowed;
      lines.add(
        '        allowed-ips: '
        '[${effectiveAllowed.map(_q).join(', ')}]',
      );
    case Protocol.socks:
      add('username', p.username);
      add('password', p.uuidOrPassword);
      if (tls) {
        add('tls', true);
        add('sni', sni);
        if (p.allowInsecure) add('skip-cert-verify', true);
        if (pin.isNotEmpty) {
          add('fingerprint', pin);
        }
      }
    case Protocol.http:
      add('username', p.username);
      add('password', p.uuidOrPassword);
      if (tls) {
        add('tls', true);
        add('sni', sni);
        if (p.allowInsecure) add('skip-cert-verify', true);
        if (pin.isNotEmpty) {
          add('fingerprint', pin);
        }
      }
      final headers = _transportHeaders(p) ?? const {};
      if (headers.isNotEmpty) {
        lines.add('    headers:');
        for (final e in headers.entries) {
          lines.add('      ${_q(e.key)}: ${_q(e.value)}');
        }
      }
    case Protocol.ssh:
      add('username', p.sshUser.isEmpty ? 'root' : p.sshUser);
      add('password', p.sshPassword);
      add('private-key', p.sshPrivateKey);
      add('private-key-passphrase', p.sshPrivateKeyPassphrase);
      if (p.sshHostKeyPin.isNotEmpty) {
        lines.add('    host-key: [${_q(p.sshHostKeyPin)}]');
      }
    default:
      break;
  }

  // Transports (stream protocols only). The TCP HTTP
  // header camouflage rides Concord's http-obfs
  // transport (network: http + http-opts).
  if (_streamProtos.contains(p.protocol)) {
    var net = _net(p);
    if (net == 'tcp' && p.headerType == 'http') net = 'http';
    if (net != 'tcp') {
      add('network', net == 'httpupgrade' ? 'ws' : net);
      final headers = _transportHeaders(p) ?? const {};
      switch (net) {
        case 'ws':
        case 'httpupgrade':
          lines.add('    ws-opts:');
          lines.add('      path: ${_q(p.path.isEmpty ? '/' : p.path)}');
          final wsHeaders = <String, String>{
            ...headers,
            if (p.host.isNotEmpty) 'Host': p.host,
          };
          if (wsHeaders.isNotEmpty) {
            lines.add('      headers:');
            for (final e in wsHeaders.entries) {
              lines.add('        ${_q(e.key)}: ${_q(e.value)}');
            }
          }
          if (p.wsEarlyData > 0) {
            lines.add('      max-early-data: ${p.wsEarlyData}');
            lines.add(
              '      early-data-header-name: '
              '${_q('Sec-WebSocket-Protocol')}',
            );
          }
          if (net == 'httpupgrade') {
            lines.add('      v2ray-http-upgrade: true');
          }
        case 'grpc':
          lines.add('    grpc-opts:');
          // Build 2206 (rescan A5): honour the gRPC
          // path-preservation setting exactly as the
          // Xray builder does (config_builder) — with
          // preservation on and no serviceName, the
          // service path stored in `path` IS the
          // service name. Before, Concord always
          // emitted GunService and dialled the wrong
          // service for a profile that connects on
          // Xray via its path. Off: GunService, as
          // before.
          final grpcService = p.serviceName.isNotEmpty
              ? p.serviceName
              : (preserveGrpcPath && p.path.isNotEmpty ? p.path : 'GunService');
          lines.add('      grpc-service-name: ${_q(grpcService)}');
        case 'h2':
          lines.add('    h2-opts:');
          if (p.path.isNotEmpty) {
            lines.add('      path: ${_q(p.path)}');
          }
          final hosts = p.host
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
          if (hosts.isNotEmpty) {
            lines.add('      host: [${hosts.map(_q).join(', ')}]');
          }
        case 'http':
          // http-opts, not h2-opts: Concord reads method/
          // path-list/headers-list-map here
          // (parse/transport.rs); the old emission put
          // h2-opts under network:http, which it ignores.
          lines.add('    http-opts:');
          // Build 2215 (A3): a tcp+http-header profile's
          // stored method/headers ride http-opts whole
          // (was: hardcoded GET, detail dropped). A plain
          // http transport keeps GET + transportHeaders.
          final tcpDetail = _net(p) == 'tcp' && p.headerType == 'http';
          lines.add(
            '      method: '
            '${_q(tcpDetail && p.tcpHeaderMethod.isNotEmpty ? p.tcpHeaderMethod : 'GET')}',
          );
          lines.add('      path: [${_q(p.path.isEmpty ? '/' : p.path)}]');
          final httpHeaders = <String, List<String>>{
            for (final e in headers.entries) e.key: [e.value],
            if (tcpDetail) ...?_tcpHeaderHeaders(p),
          };
          final hosts = (p.host.isEmpty ? _server(p) : p.host)
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
          if (hosts.isNotEmpty) httpHeaders['Host'] = hosts;
          if (httpHeaders.isNotEmpty) {
            lines.add('      headers:');
            for (final e in httpHeaders.entries) {
              lines.add(
                '        ${_q(e.key)}: '
                '[${e.value.map(_q).join(', ')}]',
              );
            }
          }
        case 'xhttp':
          lines.add('    xhttp-opts:');
          lines.add('      path: ${_q(p.path.isEmpty ? '/' : p.path)}');
          final extra = _xhttpExtra(p) ?? const {};
          final host = p.host.isNotEmpty
              ? p.host
              : (extra['host']?.toString() ?? '');
          if (host.isNotEmpty) lines.add('      host: ${_q(host)}');
          if (p.mode.isNotEmpty) {
            lines.add('      mode: ${_q(p.mode)}');
          }
          final xHeaders = <String, String>{...headers};
          final extraHeaders = extra['headers'];
          if (extraHeaders is Map) {
            for (final e in extraHeaders.entries) {
              xHeaders[e.key.toString()] = e.value.toString();
            }
          }
          if (xHeaders.isNotEmpty) {
            lines.add('      headers:');
            for (final e in xHeaders.entries) {
              lines.add('        ${_q(e.key)}: ${_q(e.value)}');
            }
          }
          for (final e in _xhttpExtraKeys.entries) {
            final v = extra[e.key];
            if (v != null) {
              lines.add('      ${e.value}: ${_scalar(v)}');
            }
          }
          _addReuse(lines, extra['xmux'], '      ');
          final ds = extra['downloadSettings'];
          if (ds is Map) _addXhttpDownload(lines, ds);
      }
    }
  }
  return lines;
}

/// xmux → reuse-settings block at [indent].
void _addReuse(List<String> lines, Object? xmux, String indent) {
  if (xmux is! Map || xmux.isEmpty) return;
  lines.add('${indent}reuse-settings:');
  for (final e in _xmuxKeys.entries) {
    final v = xmux[e.key];
    if (v != null) lines.add('$indent  ${e.value}: ${_scalar(v)}');
  }
}

/// downloadSettings (Xray) → download-settings (mihomo).
void _addXhttpDownload(List<String> lines, Map<dynamic, dynamic> ds) {
  lines.add('      download-settings:');
  void add(String key, Object? v) {
    if (v == null) return;
    if (v is String && v.isEmpty) return;
    lines.add('        $key: ${_scalar(v)}');
  }

  add('path', ds['path']);
  add('host', ds['host']);
  add('server', ds['server']);
  add('port', ds['port']);
  final headers = ds['headers'];
  if (headers is Map && headers.isNotEmpty) {
    lines.add('        headers:');
    for (final e in headers.entries) {
      lines.add('          ${_q(e.key.toString())}: ${_scalar(e.value)}');
    }
  }
  _addReuse(lines, ds['xmux'], '        ');
  final security = ds['security']?.toString() ?? '';
  final tlsSettings = ds['tlsSettings'];
  final realitySettings = ds['realitySettings'];
  if (security == 'tls' || tlsSettings is Map) {
    add('tls', true);
  }
  if (tlsSettings is Map) {
    add('servername', tlsSettings['serverName']);
    final alpn = tlsSettings['alpn'];
    if (alpn is List && alpn.isNotEmpty) {
      lines.add(
        '        alpn: '
        '[${alpn.map((e) => _q(e.toString())).join(', ')}]',
      );
    }
    add('client-fingerprint', tlsSettings['fingerprint']);
    if (tlsSettings['allowInsecure'] == true) {
      add('skip-cert-verify', true);
    }
    final pin = tlsSettings['pinnedPeerCertSha256']?.toString() ?? '';
    if (pin.isNotEmpty) add('fingerprint', pin);
    final ech = tlsSettings['echConfigList']?.toString() ?? '';
    if (ech.isNotEmpty) {
      lines.add('        ech-opts:');
      lines.add('          enable: true');
      if (ech.contains('://')) {
        lines.add(
          '          query-server-name: '
          '${_q(ech.substring(0, ech.indexOf('+')))}',
        );
      } else {
        lines.add('          config: ${_q(ech)}');
      }
    }
  }
  if (realitySettings is Map) {
    add('tls', true);
    add('servername', realitySettings['serverName']);
    add('client-fingerprint', realitySettings['fingerprint']);
    lines.add('        reality-opts:');
    lines.add(
      '          public-key: '
      '${_q(realitySettings['publicKey']?.toString() ?? '')}',
    );
    final sid = realitySettings['shortId']?.toString() ?? '';
    if (sid.isNotEmpty) lines.add('          short-id: ${_q(sid)}');
  }
}

/// One resolver in mihomo nameserver form, queried
/// THROUGH the proxy (the `#ember` suffix is mihomo's
/// per-nameserver proxy pin) so destination names never
/// resolve on the local network (build 2198, audit
/// High 16). Loopback resolvers (the DNSCrypt proxy)
/// stay unpinned — pinning them would dial the device
/// through the tunnel. Xray transport spellings map:
/// `tcp://x` stays, `quic+local://x` becomes `quic://x`.
String _concordNameserver(String resolver) {
  var r = resolver.trim();
  if (r.startsWith('quic+local://')) {
    r = 'quic://${r.substring('quic+local://'.length)}';
  }
  // 2205r2 (N16): a resolver already carrying a fragment
  // gets it REPLACED by the pin, never a second '#'.
  final hash = r.indexOf('#');
  if (hash >= 0) r = r.substring(0, hash);
  // Bare IPv6 literal: bracket it so the pin (and any
  // port parsing) cannot misread the colons.
  final bare = InternetAddress.tryParse(r);
  if (bare != null && bare.type == InternetAddressType.IPv6) {
    r = '[$r]';
  } else {
    // Scheme form with an unbracketed IPv6 host
    // (https://2606:.../dns-query) is not a valid URI;
    // bracket the host run.
    final m = RegExp(
      r'^([a-zA-Z][a-zA-Z0-9+.-]*://)([0-9a-fA-F:]*:[0-9a-fA-F:]+)(.*)$',
    ).firstMatch(r);
    if (m != null &&
        InternetAddress.tryParse(m.group(2)!)?.type ==
            InternetAddressType.IPv6) {
      r = '${m.group(1)}[${m.group(2)}]${m.group(3)}';
    }
  }
  final host = Uri.tryParse(r)?.host ?? r.split(':').first;
  final isLoopback =
      host == 'localhost' || host == '::1' || host.startsWith('127.');
  return isLoopback ? r : '$r#ember';
}

/// The full Concord profile YAML for [p]: loopback
/// mixed-port inbound, the one proxy, MATCH rule. No
/// TUN, no external controller, no MITM section — ever.
///
/// Whether [address] is an IPv6 literal endpoint
/// (bracketed or bare). Build 2205: such an endpoint must
/// dial over IPv6 even when routed IPv6 is off.
bool concordEndpointIsIpv6(String address) {
  var a = address.trim();
  if (a.startsWith('[') && a.endsWith(']')) {
    a = a.substring(1, a.length - 1);
  }
  return InternetAddress.tryParse(a)?.type == InternetAddressType.IPv6;
}

/// Build 2205 (scan 70): the session globals both
/// Concord artefacts carry — log level, IPv6, and the
/// DNS plan — derived ONCE here. The profile YAML and
/// the config.apply overlay each used to re-derive them
/// in parallel code; a fix landing in one (the 2205
/// IPv6-endpoint rule nearly did) would have left the
/// other emitting a different DNS configuration than
/// the one that actually applies. Both builders now
/// read this plan, so YAML and overlay agree by
/// construction.
typedef _ConcordGlobals = ({
  String level,
  bool ipv6,
  List<String> nameservers,
  String bootstrap,
  String proxyServerNameserver,
});

/// Build 2264 (scan M15): well-known bootstrap resolver
/// IPs whose provider also answers DNS-over-HTTPS at an
/// IP-literal endpoint (the same three endpoints the
/// Mozilla core ships as DefaultDNSServers in
/// core/internal/config/config.go, with each provider's
/// secondary address from config_builder's _dnsHostPins
/// mapped to its primary). An IP-literal DoH endpoint
/// needs no bootstrap lookup of its own, so the proxy
/// server's hostname can resolve over encrypted DoH
/// instead of plaintext UDP/53 on the physical link.
const _concordBootstrapDoh = <String, String>{
  '1.1.1.1': 'https://1.1.1.1/dns-query',
  '1.0.0.1': 'https://1.1.1.1/dns-query',
  '8.8.8.8': 'https://8.8.8.8/dns-query',
  '8.8.4.4': 'https://8.8.8.8/dns-query',
  '9.9.9.9': 'https://9.9.9.9/dns-query',
  '149.112.112.112': 'https://9.9.9.9/dns-query',
};

_ConcordGlobals _concordGlobals({
  required String logLevel,
  required List<String> dnsServers,
  required String localDns,
  required bool ipv6,
  required String endpointAddress,
}) {
  // Privacy law (2195 M2 shape): capped at warning for
  // every sidecar — a core's info/debug log writes
  // destinations to disk, so a raised app log level must
  // never raise Concord's.
  final level = switch (logLevel) {
    'error' => 'error',
    'none' => 'silent',
    _ => 'warning',
  };
  final resolvers = dnsServers.where((e) => e.trim().isNotEmpty).toList();
  final nameservers = resolvers.isEmpty
      ? const ['https://cloudflare-dns.com/dns-query#ember']
      : [for (final r in resolvers) _concordNameserver(r)];
  // mihomo's default-nameserver must be plain IPs; a
  // non-IP localDns (a hostname/URL in settings) cannot
  // bootstrap, so it falls back to the v2rayNG local
  // default rather than emitting a config the core
  // rejects.
  final bootstrapAddr = InternetAddress.tryParse(localDns.trim());
  // 2205r2 (N16): an IPv6 bootstrap is bracketed in both
  // artefacts (YAML + overlay share this plan).
  final bootstrap = bootstrapAddr == null
      ? '1.1.1.1'
      : bootstrapAddr.type == InternetAddressType.IPv6
      ? '[${localDns.trim()}]'
      : localDns.trim();
  // Build 2264 (scan M15): proxy-server-nameserver used
  // to be the plain bootstrap IP, so the proxy server's
  // own hostname crossed the physical link as a
  // plaintext UDP/53 query the ISP could read. When the
  // bootstrap is a well-known provider address, the
  // same provider's IP-literal DoH endpoint answers
  // instead — encrypted, and pinned by IP so no
  // plaintext lookup is needed to reach it. The default
  // localDns (1.1.1.1) and the non-IP fallback above
  // both take this path.
  //
  // What cannot be upgraded here, and why it stays
  // plain (documented, not silent): an arbitrary
  // bootstrap IP (a LAN/ISP resolver, a loopback
  // DNSCrypt address, an IPv6 literal) has no known DoH
  // service or certificate at https://<that IP>/ —
  // rewriting it to a DoH URL would break resolution
  // for exactly the users who configured it, and
  // substituting a different provider would override
  // the user's resolver choice. Those keep the plain
  // bootstrap. default-nameserver also stays the plain
  // bootstrap IP: mihomo requires plain IPs there, and
  // with an IP-literal DoH proxy-server-nameserver it
  // now only resolves the (proxy-pinned) nameserver
  // DoH hostnames themselves, never the proxy server's
  // name. Pre-resolving and pinning the server hostname
  // in the app is not possible in this pure builder —
  // it performs no network I/O and the controller (its
  // caller) is outside this change.
  final proxyServerNameserver = _concordBootstrapDoh[bootstrap] ?? bootstrap;
  // Build 2205 (owner report: IPv6 config does not
  // connect, IPv4 fine): ipv6Route governs ROUTED IPv6
  // destinations, not the proxy endpoint dial. With
  // ipv6:false mihomo refuses IPv6 entirely, so an
  // IPv6-literal endpoint could never dial while the
  // IPv6-route toggle (default OFF) stayed off. An
  // IPv6 endpoint forces the core's IPv6 on; routed
  // IPv6 stays governed by the TUN capture-and-drop +
  // core blackhole, so nothing leaks around it.
  final effectiveIpv6 = ipv6 || concordEndpointIsIpv6(endpointAddress);
  return (
    level: level,
    ipv6: effectiveIpv6,
    nameservers: nameservers,
    bootstrap: bootstrap,
    proxyServerNameserver: proxyServerNameserver,
  );
}

/// DNS (build 2198, audit High 16): [dnsServers] is the
/// user's own remote resolver list (the controller
/// passes primaryResolvers(settings), transport-mapped)
/// and every entry is pinned through the proxy, so the
/// names Concord resolves for SOCKS destinations follow
/// the same resolver choice as the tunnel instead of a
/// hard-coded 1.1.1.1/8.8.8.8 pair outside it. Only the
/// bootstrap uses [localDns] directly, journaled at
/// connect; build 2264 (scan M15) upgrades the proxy
/// server's own name to the bootstrap provider's
/// IP-literal DoH endpoint when one is known (see
/// _concordGlobals), so that name no longer crosses the
/// physical link in plaintext on the default path.
/// Empty [dnsServers] falls back to v2rayNG's
/// default DoH, still proxy-pinned.
String buildConcordConfig(
  Profile p, {
  String logLevel = 'warning',
  List<String> dnsServers = const [],
  String localDns = '',
  bool ipv6 = false,
  bool udpEnabled = true,
  bool preserveGrpcPath = false,
}) {
  final g = _concordGlobals(
    logLevel: logLevel,
    dnsServers: dnsServers,
    localDns: localDns,
    ipv6: ipv6,
    endpointAddress: p.address,
  );
  final level = g.level;
  final nameservers = g.nameservers;
  final bootstrap = g.bootstrap;
  final proxyServerNameserver = g.proxyServerNameserver;
  final effectiveIpv6 = g.ipv6;
  return [
    '# Generated by Ralysnd Ember for the Concord engine.',
    '# concord-net/concord (GPL-3.0) — see Licenses.',
    'mixed-port: $concordListenPort',
    'allow-lan: false',
    'bind-address: ${_q('127.0.0.1')}',
    'mode: ${_q('rule')}',
    'log-level: ${_q(level)}',
    'ipv6: $effectiveIpv6',
    // MITM off, explicitly (privacy law) — never emit a
    // mitm section with content.
    'mitm:',
    '  enable: false',
    'tun:',
    '  enable: false',
    'profile:',
    '  store-selected: false',
    '  store-fake-ip: false',
    'dns:',
    '  enable: true',
    '  ipv6: $effectiveIpv6',
    '  enhanced-mode: ${_q('redir-host')}',
    '  default-nameserver: [${_q(bootstrap)}]',
    '  nameserver:',
    for (final n in nameservers) '    - ${_q(n)}',
    '  proxy-server-nameserver:',
    '    - ${_q(proxyServerNameserver)}',
    'proxies:',
    ..._proxyLines(
      p,
      udpEnabled: udpEnabled,
      preserveGrpcPath: preserveGrpcPath,
    ),
    'rules:',
    '  - ${_q('MATCH,ember')}',
    '',
  ].join('\n');
}

/// Build 2203 (owner report 2202): config.apply is NOT
/// whole-profile in Concord — the profile contributes
/// only proxies/proxy-groups/sub-rules/rules and EVERY
/// other key, listeners included, comes from the apply
/// `overlay` (proto types/config.rs; merge.rs starts
/// from the overlay root). Ember sent no overlay, so
/// mixed-port/dns/mitm/tun/log-level in the YAML were
/// silently dropped, mixed_port defaulted to 0, no
/// listener ever opened, and the start read as
/// 'stopped while starting' with an empty error. The
/// overlay carries every non-profile key; it must NOT
/// carry rules (overlay rules are prepended).
Map<String, dynamic> buildConcordOverlay({
  String logLevel = 'warning',
  List<String> dnsServers = const [],
  String localDns = '',
  bool ipv6 = false,
  String endpointAddress = '',
}) {
  final g = _concordGlobals(
    logLevel: logLevel,
    dnsServers: dnsServers,
    localDns: localDns,
    ipv6: ipv6,
    endpointAddress: endpointAddress,
  );
  final level = g.level;
  final nameservers = g.nameservers;
  final bootstrap = g.bootstrap;
  final proxyServerNameserver = g.proxyServerNameserver;
  final effectiveIpv6 = g.ipv6;
  return {
    'mixed-port': concordListenPort,
    'allow-lan': false,
    'bind-address': '127.0.0.1',
    'mode': 'rule',
    'log-level': level,
    'ipv6': effectiveIpv6,
    'mitm': {'enable': false},
    'tun': {'enable': false},
    // No persisted selection / fake-IP state in the
    // Concord home (privacy law; Concord defaults
    // store-selected on).
    'profile': {'store-selected': false, 'store-fake-ip': false},
    'dns': {
      'enable': true,
      'ipv6': effectiveIpv6,
      'enhanced-mode': 'redir-host',
      'default-nameserver': [bootstrap],
      'nameserver': nameservers,
      'proxy-server-nameserver': [proxyServerNameserver],
    },
  };
}

/// Build 2204: a sidecar start error fit for the problem
/// report — Concord's own message, sanitized. Paths,
/// URLs, IPs, quoted values and long tokens (hosts,
/// credentials) are stripped; what remains is the
/// failure class in the core's words (e.g. "config.apply
/// failed: dns.nameserver: invalid DNS server"), capped
/// at 120 chars. Empty when nothing safe remains.
String sanitizeSidecarError(String raw) {
  var t = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  t = t.replaceAll(RegExp(r'"[^"]*"'), '""');
  t = t.replaceAll(RegExp(r"'[^']*'"), "''");
  t = t.replaceAll(RegExp(r'[a-zA-Z][a-zA-Z0-9+.-]*://\S+'), '<url>');
  t = t.replaceAll(RegExp(r'(/\S+)+'), '<path>');
  t = t.replaceAll(RegExp(r'\b(?:\d{1,3}\.){3}\d{1,3}(?::\d+)?\b'), '<ip>');
  t = t.replaceAll(RegExp(r'\b[0-9a-fA-F]*:[0-9a-fA-F:]+\b'), '<ip>');
  t = t.replaceAll(RegExp(r'\S{33,}'), '<token>');
  t = t.replaceAll(RegExp(r'[^A-Za-z0-9 .,:;()/_<>+\x27"-]'), ' ');
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.length > 120) t = t.substring(0, 120).trim();
  return t;
}
