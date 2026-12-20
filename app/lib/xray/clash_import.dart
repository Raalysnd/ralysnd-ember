/// Clash YAML subscription import (build 2075, feature
/// item 21). Panels and aggregators increasingly serve
/// Clash-format subscriptions (`proxies:` documents); until
/// this build Ember decoded them as a link list and found
/// nothing. The parser uses the real `yaml` package (it was
/// already in the offline pub cache) and maps the common
/// Clash proxy entry types onto profiles with the same
/// field conventions as the link parsers:
///
///   ss / vmess / vless / trojan / hysteria2 / tuic /
///   wireguard / snell / mieru / socks5 / http
///
/// Entries of any other type, and entries missing their
/// server, are counted as skipped — never half-imported.
/// The import is reachable wherever a subscription body is
/// parsed (parseSubscription routes here when the body
/// looks like a Clash document) and from the manual
/// import path.

import 'dart:convert';

import 'package:yaml/yaml.dart';

import 'profile_validation.dart';
import 'tls_cert_pin.dart';
import 'xray_models.dart';

/// Cheap shape test used by parseSubscription: a Clash
/// document carries a top-level `proxies:` list.
bool looksLikeClashYaml(String text) {
  final t = text.trimLeft();
  if (t.startsWith('proxies:')) return true;
  return RegExp(r'^proxies:\s*$', multiLine: true).hasMatch(t) ||
      RegExp(r'^proxies:\s*\n\s*-', multiLine: true).hasMatch(t);
}

class ClashImportResult {
  final List<Profile> profiles;
  final int skipped;
  const ClashImportResult(this.profiles, this.skipped);

  /// Build 2205 (scan 82): entries that arrived with
  /// skip-cert-verify — the import surface warns with
  /// this count (allowInsecureImportWarning in
  /// link_parser.dart) instead of enabling it silently.
  int get insecureCount =>
      profiles.where((p) => p.allowInsecure || p.tuicAllowInsecure).length;
}

/// Build 2095 (fourth-pass audit 1.2): the conversion
/// carries a node budget. package:yaml represents an
/// alias as a SHARED node, and the old conversion
/// deep-copied it at every occurrence — nested anchors
/// expanded exponentially (a few-KB body demanding
/// gigabytes) and a recursive anchor recursed forever.
/// Every visit spends from one budget; past it the
/// conversion aborts and the document imports as empty.
class _PlainBudget {
  int nodes = 200000;
}

dynamic _plain(dynamic v, _PlainBudget budget) {
  if (--budget.nodes < 0) {
    throw StateError('clash-document-too-large');
  }
  if (v is YamlMap) {
    return <String, dynamic>{
      for (final e in v.entries) e.key.toString(): _plain(e.value, budget),
    };
  }
  if (v is YamlList) return [for (final e in v) _plain(e, budget)];
  return v;
}

String _s(Map<String, dynamic> m, String key) =>
    m[key]?.toString().trim() ?? '';

/// Build 2221 (rescan 2220 Low A3): credential fields
/// read VERBATIM — _s() trims, so a quoted YAML
/// password with leading/trailing spaces (every
/// password/psk, the TUIC method password, SSH
/// user/password/key/passphrase, WG keys, usernames)
/// corrupted on import and auth failed with no hint.
String _c(Map<String, dynamic> m, String key) => m[key]?.toString() ?? '';

int _i(Map<String, dynamic> m, String key, [int fallback = 0]) {
  final v = m[key];
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Build 2226 (Low A3): a present port, strictly —
/// fractional 443.5 truncated to 443 before.
int? _strictPort(Object? v) {
  final int? parsed;
  if (v is int) {
    parsed = v;
  } else if (v is num) {
    parsed = v == v.toInt() ? v.toInt() : null;
  } else if (v is String) {
    parsed = int.tryParse(v.trim());
  } else {
    parsed = null;
  }
  return (parsed != null && parsed >= 1 && parsed <= 65535) ? parsed : null;
}

bool _portPresent(Object? v) => v != null && !(v is String && v.trim().isEmpty);

/// Build 2227 (Low A5): a present fractional /
/// non-integer numeric refuses the entry — aid,
/// mtu, hy2 bandwidth, snell version and tuic
/// heartbeat truncated silently before.
bool _fractionalPresent(Object? v) {
  if (v is num) return v != v.toInt();
  if (v is String) {
    // A fractional numeric head ('1.5', '10.5 Mbps')
    // refuses; an absurd integer digit run and a
    // unit suffix ride the existing clamps.
    return RegExp(r'^\s*[+-]?(?:\d+\.\d*|\.\d+)').hasMatch(v);
  }
  return false;
}

bool _validPbk(String v) {
  if (v.isEmpty) return false;
  try {
    return base64Url.decode(base64Url.normalize(v)).length == 32;
  } catch (_) {
    return false;
  }
}

bool _validSid(String v) => RegExp(r'^(?:[0-9a-fA-F]{2}){1,8}$').hasMatch(v);

String _firstValidClash(
  Map<String, dynamic> m,
  List<String> keys,
  bool Function(String) valid,
) {
  var first = '';
  for (final k in keys) {
    final v = _s(m, k);
    if (v.isEmpty) continue;
    if (first.isEmpty) first = v;
    if (valid(v)) return v;
  }
  return first;
}

/// "100 Mbps" / "100" → 100 (Hysteria2 bandwidth fields).
int _mbps(dynamic v) {
  if (v is num) return v.toInt();
  final digits = RegExp(r'\d+').firstMatch(v?.toString() ?? '');
  if (digits == null) return 0;
  final run = digits.group(0)!;
  // Build 2095 (fourth-pass audit 1.3): a digit run past
  // int64 made int.parse throw and the blanket catch
  // emptied the whole import; the value is a bandwidth,
  // so an absurd run reads as the sanitize ceiling.
  if (run.length > 9) return 100000;
  return int.tryParse(run) ?? 0;
}

String _joinList(dynamic v) {
  if (v is List) return v.map((e) => e.toString()).join(',');
  return v?.toString() ?? '';
}

/// Applies the transport options Clash entries share
/// (ws-opts / grpc-opts / h2-opts / http-opts) to [p].
void _applyClashTransport(Profile p, Map<String, dynamic> e) {
  // Build 2217 (Low A1): network/mode fold case like
  // every other route (network: WS, mode: Stream-One).
  final network = _s(e, 'network').toLowerCase();
  if (network.isNotEmpty) p.network = network;
  final ws = e['ws-opts'];
  if (ws is Map) {
    final m = ws.cast<String, dynamic>();
    p.path = _s(m, 'path');
    // Build 2198 (2197 audit, Clash field loss): WS early
    // data and every non-Host header ride too — only the
    // Host was read, so a CDN-fronted entry lost the
    // headers its server requires.
    final ed = _i(m, 'max-early-data');
    if (ed > 0) p.wsEarlyData = ed;
    _splitClashHeaders(p, m['headers']);
  }
  // Build 2198: xhttp-opts (mihomo's xhttp transport).
  final xhttp = e['xhttp-opts'];
  if (xhttp is Map) {
    final m = xhttp.cast<String, dynamic>();
    if (_s(m, 'path').isNotEmpty) p.path = _s(m, 'path');
    if (_s(m, 'host').isNotEmpty) p.host = _s(m, 'host');
    if (_s(m, 'mode').isNotEmpty) p.mode = _s(m, 'mode').toLowerCase();
    final extra = m['extra'];
    if (extra is Map) p.xhttpExtra = jsonEncode(extra);
  }
  final grpc = e['grpc-opts'];
  if (grpc is Map) {
    p.serviceName =
        grpc.cast<String, dynamic>()['grpc-service-name']?.toString() ?? '';
  }
  // Build 2095 (fourth-pass audit 3.3): h2-opts and
  // http-opts ride too — the header comment always
  // claimed h2-opts; without them an h2 profile pointed
  // at the right server with the default path and failed
  // looking like a working import.
  final h2 = e['h2-opts'];
  if (h2 is Map) {
    final m = h2.cast<String, dynamic>();
    if (_s(m, 'path').isNotEmpty) p.path = _s(m, 'path');
    final host = m['host'];
    if (host is List && host.isNotEmpty) {
      p.host = host.first.toString();
    } else if (_s(m, 'host').isNotEmpty) {
      p.host = _s(m, 'host');
    }
  }
  final http = e['http-opts'];
  if (http is Map) {
    final m = http.cast<String, dynamic>();
    if (_s(m, 'path').isNotEmpty) p.path = _s(m, 'path');
    _splitClashHeaders(p, m['headers']);
  }
}

/// Build 2198: a Clash headers map → [Profile.host] plus
/// the remaining headers as transportHeaders JSON (the
/// link/JSON-import shape). Values may be scalars or
/// lists (http-opts); the first list entry wins, as the
/// builder sends one value per header.
void _splitClashHeaders(Profile p, dynamic raw) {
  if (raw is! Map) return;
  final rest = <String, dynamic>{};
  for (final e in raw.cast<String, dynamic>().entries) {
    final v = e.value;
    final value = v is List
        ? (v.isEmpty ? '' : v.first.toString())
        : v.toString();
    if (e.key.toLowerCase() == 'host') {
      if (value.isNotEmpty) p.host = value;
    } else {
      rest[e.key] = value;
    }
  }
  if (rest.isNotEmpty) p.transportHeaders = jsonEncode(rest);
}

/// Build 2198: mihomo's ech-opts ({enable, config}) →
/// the profile's ECH list. A disabled block reads as no
/// ECH, as the entry intends.
String _clashEch(Map<String, dynamic> e) {
  final ech = e['ech-opts'];
  if (ech is Map) {
    final m = ech.cast<String, dynamic>();
    if (m['enable'] == false) return '';
    final config = _s(m, 'config');
    if (config.isNotEmpty && isValidEchShape(config)) return config;
    // Build 2223 (Low A6): an empty config falls
    // through to the flat alias spellings.
  }
  // Build 2227 (Low A2): invalid canonical ech
  // falls back to a valid alias.
  return _firstValidClash(e, ['echConfigList', 'ech'], isValidEchShape);
}

/// Build 2223 (rescan 2222 Low A4): the SNI under
/// either spelling — vless/vmess read only
/// servername, hy2/tuic only sni, so a panel using
/// the other name imported with no SNI.
String _clashSni(Map<String, dynamic> e) {
  // Build 2226 (Low A7): every serverName spelling.
  // Build 2227 (Low A2): an invalid canonical
  // falls back to a valid alias.
  return _firstValidClash(e, [
    'sni',
    'servername',
    'serverName',
    'server-name',
    'peer',
  ], isPlausibleSniHost);
}

/// One Clash proxy entry → a profile, or null when the
/// entry's type is unsupported or it has no server.
Profile? _clashEntryRaw(Map<String, dynamic> e, String id) {
  final type = _s(e, 'type').toLowerCase();
  final server = _s(e, 'server');
  final port = _strictPort(e['port']) ?? 0;
  Profile base(Protocol protocol) => Profile(
    id: id,
    name: _s(e, 'name'),
    protocol: protocol,
    address: server,
    port: port,
  );
  switch (type) {
    case 'ss':
      final p = base(Protocol.shadowsocks);
      p.method = _s(e, 'cipher');
      p.uuidOrPassword = _c(e, 'password');
      // Build 2198 (2197 audit): plugin-opts ride into
      // the SIP002 plugin string — a Clash shadow-tls
      // entry imported as a bare "shadow-tls" plugin with
      // no host/password/version, so the front could
      // never apply and the profile connected unfronted.
      // obfs entries name the plugin "obfs" with
      // mode/host opts; the SIP002 name is obfs-local.
      final plugin = _s(e, 'plugin');
      if (plugin.isNotEmpty) {
        final opts = e['plugin-opts'];
        final parts = <String>[
          plugin.toLowerCase() == 'obfs' ? 'obfs-local' : plugin,
        ];
        if (opts is Map) {
          for (final entry in opts.cast<String, dynamic>().entries) {
            final key = plugin.toLowerCase() == 'obfs'
                ? switch (entry.key) {
                    'mode' => 'obfs',
                    'host' => 'obfs-host',
                    _ => entry.key,
                  }
                : entry.key;
            parts.add('$key=${Uri.encodeComponent(entry.value.toString())}');
          }
        }
        p.plugin = parts.join(';');
      }
      return p;
    case 'vmess':
      final p = base(Protocol.vmess);
      p.uuidOrPassword = _s(e, 'uuid');
      if (_fractionalPresent(e['alterId'])) return null;
      p.aid = _i(e, 'alterId');
      p.scy = _s(e, 'cipher');
      if (e['tls'] == true) p.security = 'tls';
      p.sni = _clashSni(e);
      p.alpn = _joinList(e['alpn']);
      p.echConfigList = _clashEch(e);
      _applyClashTransport(p, e);
      return p;
    case 'vless':
      final p = base(Protocol.vless);
      p.uuidOrPassword = _s(e, 'uuid');
      p.flow = _s(e, 'flow');
      final clashVcn = _firstValidClash(e, [
        'vcn',
        'verifyPeerCertByName',
        'verify-peer-cert-by-name',
      ], isPlausibleSniHost);
      if (clashVcn.isNotEmpty) {
        p.verifyPeerCertByName = clashVcn;
        p.allowInsecure = true;
      }
      final reality = e['reality-opts'];
      if (reality is Map) {
        final m = reality.cast<String, dynamic>();
        p.security = 'reality';
        p.publicKey = _firstValidClash(m, [
          'public-key',
          'publicKey',
          'pbk',
        ], _validPbk);
        p.shortId = _firstValidClash(m, [
          'short-id',
          'shortId',
          'sid',
        ], _validSid);
        final rfp = _firstValidClash(m, [
          'fingerprint',
          'fp',
        ], isValidUtlsFingerprint);
        if (rfp.isNotEmpty) p.fingerprint = rfp;
      } else if (e['tls'] == true) {
        p.security = 'tls';
      }
      p.sni = _clashSni(e);
      p.alpn = _joinList(e['alpn']);
      p.echConfigList = _clashEch(e);
      _applyClashTransport(p, e);
      return p;
    case 'trojan':
      final p = base(Protocol.trojan);
      p.uuidOrPassword = _c(e, 'password');
      p.security = 'tls';
      p.sni = _clashSni(e);
      p.alpn = _joinList(e['alpn']);
      p.echConfigList = _clashEch(e);
      _applyClashTransport(p, e);
      return p;
    case 'hysteria2':
    case 'hy2':
      final p = base(Protocol.hysteria2);
      p.uuidOrPassword = _c(e, 'password');
      p.obfs = _s(e, 'obfs');
      p.obfsPassword = _c(e, 'obfs-password');
      if (_fractionalPresent(e['up']) || _fractionalPresent(e['down'])) {
        return null;
      }
      p.upMbps = _mbps(e['up']);
      p.downMbps = _mbps(e['down']);
      // Build 2095 (audit 3.4): the hopping port list is
      // carried like the link route's mport.
      p.hyMport = _joinList(e['ports']);
      p.sni = _clashSni(e);
      p.alpn = _joinList(e['alpn']);
      // Build 2198: mihomo's fingerprint on a hy2 entry
      // is the certificate pin (SHA-256), not a uTLS
      // fingerprint — it lands in tlsCertPin when valid.
      final hyPin = _firstValidClash(e, [
        'fingerprint',
        'pinSHA256',
        'pinnedPeerCertSha256',
      ], isValidTlsCertPin);
      if (isValidTlsCertPin(hyPin)) p.tlsCertPin = hyPin;
      p.echConfigList = _clashEch(e);
      return p;
    case 'tuic':
      final p = base(Protocol.tuic);
      p.uuidOrPassword = _s(e, 'uuid');
      p.method = _c(e, 'password');
      p.congestionControl = _s(e, 'congestion-controller');
      p.udpRelayMode = _s(e, 'udp-relay-mode');
      p.sni = _clashSni(e);
      p.alpn = _joinList(e['alpn']);
      // Build 2198: the TUIC extras mihomo entries carry.
      p.disableSni = e['disable-sni'] == true;
      p.zeroRttHandshake = e['reduce-rtt'] == true;
      p.udpOverStream = e['udp-over-stream'] == true;
      final heartbeatRaw = _s(e, 'heartbeat-interval');
      final heartbeatNum = heartbeatRaw.endsWith('s')
          ? heartbeatRaw.substring(0, heartbeatRaw.length - 1)
          : heartbeatRaw;
      if (heartbeatNum.isNotEmpty && int.tryParse(heartbeatNum) == null) {
        return null;
      }
      final heartbeat = heartbeatRaw;
      if (heartbeat.isNotEmpty) {
        p.tuicHeartbeat = heartbeat.endsWith('s') ? heartbeat : '${heartbeat}s';
      }
      p.echConfigList = _clashEch(e);
      return p;
    case 'wireguard':
      // Build 2226 (Low A3): a present-invalid TOP
      // port refuses — a valid peer port must not
      // rescue it.
      if (_portPresent(e['port']) && _strictPort(e['port']) == null) {
        return null;
      }
      if (_fractionalPresent(e['mtu'])) return null;
      final p = base(Protocol.wireguard);
      // Build 2227 (Low A3): padded WG keys trim
      // (base64 keys carry no edge spaces).
      p.secretKey = _c(e, 'private-key').trim();
      p.peerPublicKey = _s(e, 'public-key');
      p.preSharedKey = _c(e, 'pre-shared-key').trim();
      // Build 2223 (rescan 2222 Low A5): mihomo's
      // peers[] shape — server/port/public-key/
      // pre-shared-key/allowed-ips/keepalive ride
      // the peer entry, not the top level, so such
      // an entry imported serverless and skipped.
      // The first usable peer is the profile's peer
      // (the model carries one); top-level fields
      // win where both spellings ride.
      Map<String, dynamic>? wgPeer;
      final peersRaw = e['peers'];
      if (peersRaw is List) {
        // Build 2226 (Low A9): first FULLY valid
        // peer wins — an invalid first peer masked
        // a valid later one.
        // Build 2227 (Low A3): COMPLETE means a
        // valid public key too (top-level or the
        // peer's own) — an endpoint-only first peer
        // masked a complete later one. No complete
        // peer: first usable rides.
        Map<String, dynamic>? fallbackPeer;
        for (final raw in peersRaw) {
          if (raw is! Map) continue;
          final m = raw.cast<String, dynamic>();
          final peerServer = normalizeZoneHost(_s(m, 'server'));
          final serverOk = p.address.isNotEmpty
              ? (peerServer.isEmpty || wgEndpointHostPlausible(peerServer))
              : wgEndpointHostPlausible(peerServer);
          final portOk =
              !_portPresent(m['port']) || _strictPort(m['port']) != null;
          if (!serverOk || !portOk) continue;
          fallbackPeer ??= m;
          final peerKey = _s(m, 'public-key').isNotEmpty
              ? _s(m, 'public-key')
              : _s(m, 'publicKey');
          if (isValidWgKey(p.peerPublicKey) || isValidWgKey(peerKey)) {
            wgPeer = m;
            break;
          }
        }
        wgPeer ??= fallbackPeer;
      }
      if (wgPeer != null) {
        if (p.address.isEmpty) p.address = _s(wgPeer, 'server');
        if ((p.port < 1 || p.port > 65535) && _portPresent(wgPeer['port'])) {
          p.port = _strictPort(wgPeer['port']) ?? 0;
        }
        if (p.peerPublicKey.isEmpty) {
          p.peerPublicKey = _s(wgPeer, 'public-key').isNotEmpty
              ? _s(wgPeer, 'public-key')
              : _s(wgPeer, 'publicKey');
        }
        if (p.preSharedKey.isEmpty) {
          p.preSharedKey = _c(wgPeer, 'pre-shared-key').trim();
        }
      }
      final ip = _s(e, 'ip');
      final ipv6 = _s(e, 'ipv6');
      p.localAddress = [ip, ipv6].where((x) => x.isNotEmpty).join(',');
      p.mtu = _i(e, 'mtu', 1420);
      final reserved = e['reserved'];
      if (reserved is List) {
        p.reserved = reserved.map((x) => x.toString()).join(',');
      }
      // Build 2095 (fourth-pass audit 3.2): allowed-ips
      // and dns — without them a split-tunnel entry
      // silently became a FULL tunnel (the empty list
      // maps to 0.0.0.0/0 + ::/0 in the builder).
      p.keepAlive = _i(e, 'persistent-keepalive', _i(e, 'keepalive'));
      if (p.keepAlive == 0 && wgPeer != null) {
        p.keepAlive = _i(
          wgPeer,
          'persistent-keepalive',
          _i(wgPeer, 'keepalive'),
        );
      }
      p.wgAllowedIPs = _joinList(e['allowed-ips']);
      if (p.wgAllowedIPs.isEmpty && wgPeer != null) {
        p.wgAllowedIPs = _joinList(wgPeer['allowed-ips']);
      }
      if (p.reserved.isEmpty && wgPeer != null) {
        final peerReserved = wgPeer['reserved'];
        if (peerReserved is List) {
          p.reserved = peerReserved.map((x) => x.toString()).join(',');
        }
      }
      final dns = e['dns'];
      if (dns is List) {
        p.wgDns = dns.map((x) => x.toString()).join(',');
      } else {
        p.wgDns = _s(e, 'dns');
      }
      return p;
    case 'snell':
      final p = base(Protocol.snell);
      p.uuidOrPassword = _c(e, 'psk');
      if (_fractionalPresent(e['version'])) return null;
      p.snellVersion = _i(e, 'version', 4);
      final obfs = e['obfs-opts'];
      if (obfs is Map) {
        final m = obfs.cast<String, dynamic>();
        p.obfs = _s(m, 'mode');
        p.obfsPassword = _s(m, 'host');
      }
      return p;
    case 'mieru':
      final p = base(Protocol.mieru);
      p.username = _c(e, 'username');
      p.uuidOrPassword = _c(e, 'password');
      // Build 2225 (Low A5): whitespace-only
      // credentials are no credentials (the JSON
      // route's rule); real edge spaces stay.
      if (p.username.trim().isEmpty || p.uuidOrPassword.trim().isEmpty) {
        return null;
      }
      // Build 2225 (Low A5): transport aliases —
      // an empty transport masked protocol=sctp;
      // first non-empty wins, any non-TCP/UDP
      // spelling refuses (2224 A4, all spellings).
      final transports = [
        _s(e, 'transport'),
        _s(e, 'protocol'),
        _s(e, 'network'),
      ].map((v) => v.toLowerCase()).where((v) => v.isNotEmpty);
      // Build 2226 (Low A9): first valid spelling
      // wins; SCTP alone still refuses.
      final validTransports = transports.where((t) => t == 'udp' || t == 'tcp');
      if (transports.isNotEmpty && validTransports.isEmpty) {
        return null;
      }
      if (validTransports.isNotEmpty) p.network = validTransports.first;
      // Build 2198: a port-range entry with no single
      // port dials the range's first port instead of
      // importing port 0 (sanitized to a wrong 443).
      // Build 2225 (Low A5): BOTH range ends
      // validate — an invalid range refuses.
      final range = _s(e, 'port-range').isNotEmpty
          ? _s(e, 'port-range')
          : _s(e, 'portRange');
      if (range.isNotEmpty) {
        final parts = range.split(RegExp(r'[-:]'));
        final first = int.tryParse(parts.first.trim());
        final end = parts.length == 2 ? int.tryParse(parts[1].trim()) : first;
        if (parts.length > 2 ||
            first == null ||
            first < 1 ||
            first > 65535 ||
            end == null ||
            end < first ||
            end > 65535) {
          return null;
        }
        if (p.port < 1 || p.port > 65535) p.port = first;
      }
      return p;
    case 'trusttunnel':
      // TrustTunnel (2026-12-13): mihomo's entry shape —
      // username/password, sni, skip-cert-verify, quic.
      final p = base(Protocol.trusttunnel);
      p.username = _c(e, 'username');
      p.uuidOrPassword = _c(e, 'password');
      p.security = 'tls';
      p.sni = _clashSni(e);
      if (e['skip-cert-verify'] == true) p.allowInsecure = true;
      final opts = <String, dynamic>{
        if (e['quic'] == true) 'quic': true,
        if (e['anti-dpi'] == true || e['anti_dpi'] == true) 'antiDpi': true,
        // Build 2198: certificate / congestion control /
        // client-random fields mihomo entries may carry.
        if (_s(e, 'certificate').isNotEmpty)
          'certificatePem': _s(e, 'certificate'),
        if (_s(e, 'congestion-controller').isNotEmpty)
          'quicCongestionControl': _s(e, 'congestion-controller'),
        // Build 2222 (rescan 2221 Low A5): the prefix
        // is exact text the peer matches — _s trims,
        // so a prefix carrying edge spaces corrupted
        // on import. Verbatim via _c, like the
        // credential fields (2221 A3).
        if (_c(e, 'client-random-prefix').isNotEmpty)
          'clientRandomPrefix': _c(e, 'client-random-prefix'),
      };
      if (opts.isNotEmpty) p.trustTunnelOptions = jsonEncode(opts);
      return p;
    case 'anytls':
      // Build 2198 (2197 audit): anytls entries were
      // skipped whole — the type was never mapped.
      final p = base(Protocol.anytls);
      p.uuidOrPassword = _c(e, 'password');
      p.security = 'tls';
      p.sni = _clashSni(e);
      p.alpn = _joinList(e['alpn']);
      p.echConfigList = _clashEch(e);
      return p;
    case 'naive':
      final p = base(Protocol.naive);
      p.username = _c(e, 'username');
      p.uuidOrPassword = _c(e, 'password');
      p.security = 'tls';
      p.sni = _clashSni(e);
      p.alpn = _joinList(e['alpn']);
      p.echConfigList = _clashEch(e);
      return p;
    case 'ssh':
      final p = base(Protocol.ssh);
      p.sshUser = _c(e, 'username');
      p.sshPassword = _c(e, 'password');
      p.sshPrivateKey = _c(e, 'private-key');
      p.sshPrivateKeyPassphrase = _c(e, 'private-key-passphrase');
      final hostKeys = e['host-key'];
      if (hostKeys is List && hostKeys.isNotEmpty) {
        p.sshHostKeyPin = hostKeys.first.toString().trim();
      } else {
        p.sshHostKeyPin = _s(e, 'host-key');
      }
      return p;
    case 'socks5':
    case 'http':
      // Build 2223 (rescan 2222 Low A4): socks/http
      // read the whole TLS/transport set every other
      // type reads — alpn, ech-opts and the
      // network/ws-opts/grpc-opts transport — a
      // ws-fronted TLS proxy imported as plain tcp
      // with no ALPN/ECH.
      final p = base(type == 'http' ? Protocol.http : Protocol.socks);
      p.username = _c(e, 'username');
      p.uuidOrPassword = _c(e, 'password');
      if (e['tls'] == true) {
        p.security = 'tls';
        // Build 2222 (rescan 2221 Low A5): the
        // servername alias (see _clashSni).
        p.sni = _clashSni(e);
        p.alpn = _joinList(e['alpn']);
        p.echConfigList = _clashEch(e);
      }
      _applyClashTransport(p, e);
      return p;
    default:
      return null;
  }
}

/// One Clash proxy entry → a profile (the public entry:
/// the raw per-type mapping plus the cross-type fields
/// build 2095 restored — fourth-pass audit 3.1).
Profile? clashEntryToProfile(Map<String, dynamic> e, String id) {
  final p = _clashEntryRaw(e, id);
  if (p == null) return null;
  // Build 2223 (rescan 2222 Low A2): an entry whose
  // port is absent/invalid (abc / 0 / 99999) skips —
  // the sanitizer manufactured 443 and the profile
  // dialled a server the document never named. The
  // Mieru port-range first port and the WG peers[]
  // port already landed in p.port above; what is
  // still invalid here has no real port at all.
  // Build 2225 (Low A3): absent and invalid split,
  // like every other route — an ABSENT port takes
  // the protocol default (the link/JSON rule); a
  // PRESENT invalid port still skips.
  // Build 2226 (Low A3): present-invalid (incl.
  // fractional) refuses even when a range/peer
  // filled p.port — except Mieru's range route,
  // where an absent single port is the shape.
  if (_portPresent(e['port']) && _strictPort(e['port']) == null) {
    return null;
  }
  if (p.port < 1 || p.port > 65535) {
    final rawPort = e['port'];
    final absent =
        rawPort == null || (rawPort is String && rawPort.trim().isEmpty);
    if (!absent) return null;
    p.port = switch (p.protocol) {
      Protocol.shadowsocks => 8388,
      Protocol.socks => 1080,
      Protocol.http => 8080,
      Protocol.ssh => 22,
      Protocol.wireguard => 51820,
      _ => 443,
    };
  }
  // Build 2225 (Low A3 + A6): a slash/space server
  // is not a host; a WireGuard server validates
  // like the .conf endpoint (trailing dot, empty
  // zone, host..example refuse).
  // Build 2227 (Low A1): host plausibility on
  // every Clash type, not only WireGuard.
  p.address = normalizeZoneHost(p.address.trim());
  if (p.address.isNotEmpty &&
      !wgEndpointHostPlausible(unbracketedHost(p.address))) {
    return null;
  }
  // client-fingerprint is set by panels for every TLS
  // type; the raw mapping never read it, so every
  // Clash-imported TLS profile fell back to the core
  // default where the panel intended a pinned one.
  // Build 2227 (Low A2): invalid canonical fp
  // falls back to a valid alias.
  final fp = _firstValidClash(e, [
    'client-fingerprint',
    'fp',
    'fingerprint',
  ], (v) => isValidUtlsFingerprint(v) || isValidTlsCertPin(v));
  if (fp.isNotEmpty && !isValidTlsCertPin(fp)) p.fingerprint = fp;
  // Build 2226 (Low A7): pin aliases cross-type.
  if (p.tlsCertPin.isEmpty) {
    final pin = _firstValidClash(e, [
      'pinSHA256',
      'pinnedPeerCertSha256',
    ], isValidTlsCertPin);
    if (isValidTlsCertPin(pin)) p.tlsCertPin = pin;
  }
  // Build 2223 (Low A9): cipher suites cross-type
  // like the fingerprint — a hy2/socks/http entry
  // carrying cs dropped it whole.
  final cs = _firstValidClash(e, [
    'cipher-suites',
    'cipherSuites',
    'cs',
  ], isValidCipherSuites);
  if (cs.isNotEmpty) p.cipherSuites = cs;
  // Build 2210: dialMode exact text (Decoy222.<domain> /
  // oob.0 / ttl.10), under the camelCase name the link
  // and config-JSON routes use and the hyphenated Clash
  // spelling. Read RAW, never through _s: _s trims, and
  // the core reads dialMode as written (PattNG's EXACT
  // rule) — a trimmed value is a different mode. Cross-
  // type like client-fingerprint: every entry type keeps
  // it, not only the stream types.
  // Build 2223 (Low A6): an EMPTY canonical falls
  // through to the alias spelling.
  // Build 2227 (Low A2): invalid canonical
  // dialMode falls back to a valid alias; exact
  // text otherwise (never trimmed).
  String? firstDial;
  for (final rawDialMode in [e['dialMode'], e['dial-mode']]) {
    if (rawDialMode is String && rawDialMode.isNotEmpty) {
      firstDial ??= rawDialMode;
      if (isValidDialModeShape(rawDialMode)) {
        firstDial = rawDialMode;
        break;
      }
    }
  }
  if (firstDial != null) p.dialMode = firstDial;
  // Build 2217 (rescan 2216 Low A2): fm / finalMask /
  // final-mask import cross-type like dialMode — a Clash
  // entry carrying the mask (string JSON, or the map/list
  // YAML shape) dropped it whole, so the imported node
  // dialled unmasked. A map/list re-encodes to the JSON
  // text the model field carries everywhere else.
  // Build 2223 (Low A6): empty fm falls through to
  // finalMask / final-mask (string or YAML shape).
  // Build 2227 (Low A2): invalid canonical fm
  // falls back to a valid alias (map/list YAML
  // shapes are valid by construction).
  String? firstFm;
  for (final rawFm in [e['fm'], e['finalMask'], e['final-mask']]) {
    final String? candidate;
    if (rawFm is String && rawFm.isNotEmpty) {
      candidate = rawFm;
    } else if ((rawFm is Map && rawFm.isNotEmpty) ||
        (rawFm is List && rawFm.isNotEmpty)) {
      candidate = jsonEncode(rawFm);
    } else {
      candidate = null;
    }
    if (candidate == null) continue;
    firstFm ??= candidate;
    if (isValidFinalMaskShape(candidate)) {
      firstFm = candidate;
      break;
    }
  }
  if (firstFm != null) p.finalMask = firstFm;
  // Build 2198 (2197 audit, Clash field loss):
  // skip-cert-verify is set by panels for every TLS
  // type; only the TrustTunnel branch read it, so a
  // self-signed vmess/vless/trojan/hy2/tuic/anytls
  // entry imported with full verification and could
  // never connect. TUIC's flag rides its own field
  // (the sidecar emitter reads tuicAllowInsecure).
  // Build 2227 (Low A2): insecure spellings — an
  // invalid canonical must not mask a valid alias.
  var clashInsecure = false;
  for (final v in [
    e['skip-cert-verify'],
    e['allowInsecure'],
    e['insecure'],
    e['allow_insecure'],
  ]) {
    if (v == true || v == 1 || (v is String && boolFlagValue(v))) {
      clashInsecure = true;
      break;
    }
  }
  if (clashInsecure) {
    p.allowInsecure = true;
    if (p.protocol == Protocol.tuic) p.tuicAllowInsecure = true;
  }
  // reality-opts also rides vmess and trojan entries in
  // mihomo documents; only the vless branch read it, so
  // a REALITY trojan degraded to plain TLS and failed
  // against its server with no hint why.
  final reality = e['reality-opts'];
  if (reality is Map &&
      (p.protocol == Protocol.vmess || p.protocol == Protocol.trojan)) {
    final m = reality.cast<String, dynamic>();
    p.security = 'reality';
    p.publicKey = _firstValidClash(m, [
      'public-key',
      'publicKey',
      'pbk',
    ], _validPbk);
    p.shortId = _firstValidClash(m, ['short-id', 'shortId', 'sid'], _validSid);
  }
  return sanitizeImportedProfile(p);
}

/// Parses a Clash YAML document. A malformed document, or
/// one without a proxies list, yields an empty result —
/// never a throw.
ClashImportResult parseClashYaml(String text, String Function() newId) {
  try {
    final doc = loadYaml(text);
    if (doc is! YamlMap) return const ClashImportResult([], 0);
    // Build 2095 (audit 1.2): only the proxies subtree is
    // materialized — rules/groups and any other keys,
    // however large or alias-laden, never convert.
    final rawProxies = doc['proxies'];
    if (rawProxies == null) return const ClashImportResult([], 0);
    final proxies = _plain(rawProxies, _PlainBudget());
    if (proxies is! List) return const ClashImportResult([], 0);
    final out = <Profile>[];
    var skipped = 0;
    for (final entry in proxies) {
      if (entry is! Map) {
        skipped++;
        continue;
      }
      // Build 2095 (audit 1.3): per-entry — one poisoned
      // entry skips itself, not the whole document.
      Profile? p;
      try {
        p = clashEntryToProfile(entry.cast<String, dynamic>(), newId());
      } catch (_) {
        p = null;
      }
      if (p == null || p.address.isEmpty) {
        skipped++;
        continue;
      }
      // Build 2103 (diagnosis N2): a nameless entry takes
      // the positional name, never its address — the
      // pre-2103 substitution stored the address as the
      // name, the same manufactured value the link route
      // made (see _fallbackName in link_parser.dart).
      if (p.name.isEmpty) p.name = '${p.protocol.label} ${out.length + 1}';
      out.add(p);
      if (out.length >= kMaxImportedProfiles) break;
    }
    return ClashImportResult(out, skipped);
  } catch (_) {
    return const ClashImportResult([], 0);
  }
}
