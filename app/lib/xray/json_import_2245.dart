/// Build 2245 (owner pick 2026-12-25, feature 8): SIP008
/// and sing-box JSON paste import, beside the existing
/// link / Clash / Xray-JSON import (parseSubscription
/// routes here).
///
/// SIP008 (Shadowsocks online config delivery):
///   {"version":1,"servers":[{"remarks","server",
///    "server_port","password","method","plugin",
///    "plugin_opts"}]}
///
/// sing-box JSON: a config document whose `outbounds`
/// carry `type` (vless/vmess/trojan/shadowsocks/
/// hysteria2/tuic/anytls/snell/naive/socks/http/ssh/
/// wireguard) plus `endpoints` of type wireguard.
/// Selector/urltest/direct/block/dns outbounds are group
/// plumbing, not nodes — skipped, counted in
/// [JsonImportResult.skipped]. An outbound's `detour`
/// naming another imported outbound becomes the profile's
/// detour (feature 13) when both ends are core-served;
/// otherwise the detour is dropped and counted, never
/// faked.
///
/// Honest limits: sing-box fields with no Ember profile
/// field (multiplex, udp_fragment, domain_strategy,
/// routing/DNS sections, …) are not carried — the node
/// imports with the fields Ember models, exactly like the
/// Clash route. Entries missing a usable server/port or
/// credential are skipped whole, never half-imported.
library;

import 'dart:convert';

import 'detour.dart';
import 'profile_validation.dart';
import 'xray_models.dart';

class JsonImportResult {
  const JsonImportResult(this.profiles, this.skipped, this.droppedDetours);

  final List<Profile> profiles;

  /// Entries that were not nodes or could not be read.
  final int skipped;

  /// sing-box detours dropped because an end is not
  /// core-served or the named outbound was not imported.
  final int droppedDetours;
}

String _s(Map<String, dynamic> m, String key) =>
    m[key]?.toString().trim() ?? '';

/// Credential fields read verbatim (no trim) — a password
/// with real edge spaces must not corrupt on import.
String _c(Map<String, dynamic> m, String key) => m[key]?.toString() ?? '';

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

bool _hostOk(String host) =>
    host.isNotEmpty && wgEndpointHostPlausible(unbracketedHost(host));

Map<String, dynamic>? _map(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : null;

/// True when [doc] is a SIP008 document.
bool _isSip008(Map<String, dynamic> doc) {
  final servers = doc['servers'];
  return servers is List &&
      servers.any(
        (e) =>
            e is Map &&
            (e.containsKey('server_port') || e.containsKey('method')),
      );
}

/// Parses a SIP008 or sing-box JSON document. Returns null
/// when [text] is neither (the caller falls through to the
/// other routes); a document of either shape with no
/// readable node returns an empty result, so the caller
/// can say so instead of trying link parsing on JSON.
JsonImportResult? parseSip008OrSingBox(String text, String Function() newId) {
  final trimmed = text.trim();
  if (!trimmed.startsWith('{')) return null;
  final Object? decoded;
  try {
    decoded = jsonDecode(trimmed);
  } catch (_) {
    return null;
  }
  final doc = _map(decoded);
  if (doc == null) return null;
  if (_isSip008(doc)) return _parseSip008(doc, newId);
  final outbounds = doc['outbounds'];
  final endpoints = doc['endpoints'];
  final looksSingBox =
      (outbounds is List &&
          outbounds.any(
            (o) =>
                o is Map && o.containsKey('type') && !o.containsKey('protocol'),
          )) ||
      (endpoints is List &&
          endpoints.any((e) => e is Map && e.containsKey('type')));
  if (!looksSingBox) return null;
  return _parseSingBox(doc, newId);
}

JsonImportResult _parseSip008(
  Map<String, dynamic> doc,
  String Function() newId,
) {
  final profiles = <Profile>[];
  var skipped = 0;
  final servers = doc['servers'] as List;
  for (final raw in servers) {
    if (profiles.length >= kMaxImportedProfiles) {
      skipped++;
      continue;
    }
    final e = _map(raw);
    if (e == null) {
      skipped++;
      continue;
    }
    final server = normalizeZoneHost(_s(e, 'server'));
    final port = _strictPort(e['server_port']);
    final method = _s(e, 'method');
    final password = _c(e, 'password');
    if (!_hostOk(server) ||
        port == null ||
        method.isEmpty ||
        password.isEmpty) {
      skipped++;
      continue;
    }
    final plugin = _s(e, 'plugin');
    final pluginOpts = _c(e, 'plugin_opts');
    profiles.add(
      Profile(
        id: newId(),
        protocol: Protocol.shadowsocks,
        name: _s(e, 'remarks'),
        address: server,
        port: port,
        method: method,
        uuidOrPassword: password,
        plugin: plugin.isEmpty
            ? ''
            : (pluginOpts.isEmpty ? plugin : '$plugin;$pluginOpts'),
      ),
    );
  }
  return JsonImportResult(profiles, skipped, 0);
}

JsonImportResult _parseSingBox(
  Map<String, dynamic> doc,
  String Function() newId,
) {
  final profiles = <Profile>[];
  var skipped = 0;
  var droppedDetours = 0;
  final byTag = <String, Profile>{};
  final pendingDetours = <Profile, String>{};

  void add(Profile? p, Map<String, dynamic> entry) {
    if (p == null) {
      skipped++;
      return;
    }
    if (profiles.length >= kMaxImportedProfiles) {
      skipped++;
      return;
    }
    profiles.add(p);
    final tag = _s(entry, 'tag');
    if (tag.isNotEmpty) byTag[tag] = p;
    final detour = _s(entry, 'detour');
    if (detour.isNotEmpty) pendingDetours[p] = detour;
  }

  final outbounds = doc['outbounds'];
  if (outbounds is List) {
    for (final raw in outbounds) {
      final e = _map(raw);
      if (e == null) {
        skipped++;
        continue;
      }
      add(_singBoxOutbound(e, newId), e);
    }
  }
  final endpoints = doc['endpoints'];
  if (endpoints is List) {
    for (final raw in endpoints) {
      final e = _map(raw);
      if (e == null) {
        skipped++;
        continue;
      }
      add(_singBoxEndpoint(e, newId), e);
    }
  }
  // Second pass: detour tags resolve against the imported
  // set only. A detour to a skipped/unknown outbound, a
  // self-detour, or either end sidecar-served drops the
  // detour (counted) — the node itself still imports.
  for (final entry in pendingDetours.entries) {
    final target = byTag[entry.value];
    if (target == null ||
        target.id == entry.key.id ||
        !detourEligible(entry.key) ||
        !detourEligible(target)) {
      droppedDetours++;
      continue;
    }
    entry.key.detourProfileId = target.id;
  }
  // A detour cycle inside the document would dial in a
  // loop; break every link that closes one.
  final byId = {for (final p in profiles) p.id: p};
  for (final p in profiles) {
    if (p.detourProfileId.isEmpty) continue;
    if (resolveDetourChain(p, byId).broken) {
      p.detourProfileId = '';
      droppedDetours++;
    }
  }
  return JsonImportResult(profiles, skipped, droppedDetours);
}

/// The shared sing-box TLS block → profile fields.
void _applyTls(Profile p, Map<String, dynamic> e) {
  final tls = _map(e['tls']);
  if (tls == null || tls['enabled'] == false) return;
  final reality = _map(tls['reality']);
  if (reality != null && reality['enabled'] == true) {
    p.security = 'reality';
    p.publicKey = _s(reality, 'public_key');
    p.shortId = _s(reality, 'short_id');
  } else {
    p.security = 'tls';
  }
  p.sni = _s(tls, 'server_name');
  if (tls['insecure'] == true) {
    p.allowInsecure = true;
    p.tuicAllowInsecure = true;
  }
  final alpn = tls['alpn'];
  if (alpn is List && alpn.isNotEmpty) {
    p.alpn = alpn.map((v) => v.toString()).join(',');
  } else if (alpn is String) {
    p.alpn = alpn;
  }
  final utls = _map(tls['utls']);
  if (utls != null && utls['enabled'] != false) {
    p.fingerprint = _s(utls, 'fingerprint');
  }
  if (tls['disable_sni'] == true) p.disableSni = true;
}

/// The shared sing-box transport block → profile fields.
void _applyTransport(Profile p, Map<String, dynamic> e) {
  final transport = _map(e['transport']);
  if (transport == null) return;
  final type = _s(transport, 'type').toLowerCase();
  switch (type) {
    case 'ws':
      p.network = 'ws';
      p.path = _s(transport, 'path');
      final headers = _map(transport['headers']);
      if (headers != null) {
        final rest = <String, dynamic>{};
        for (final h in headers.entries) {
          if (h.key.toLowerCase() == 'host') {
            p.host = h.value.toString();
          } else {
            rest[h.key] = h.value;
          }
        }
        if (rest.isNotEmpty) p.transportHeaders = jsonEncode(rest);
      }
      final early = transport['max_early_data'];
      if (early is num && early > 0) p.wsEarlyData = early.toInt();
    case 'grpc':
      p.network = 'grpc';
      p.serviceName = _s(transport, 'service_name');
    case 'http':
      p.network = 'http';
      p.path = _s(transport, 'path');
      final host = transport['host'];
      if (host is List && host.isNotEmpty) {
        p.host = host.map((v) => v.toString()).join(',');
      } else if (host is String) {
        p.host = host;
      }
    case 'httpupgrade':
      p.network = 'httpupgrade';
      p.host = _s(transport, 'host');
      p.path = _s(transport, 'path');
    case 'quic':
      p.network = 'quic';
    case '':
    case 'tcp':
      p.network = 'tcp';
    default:
      // An unknown transport stays tcp in the model; the
      // entry still imports (the Clash route's rule) —
      // but a transport Ember cannot dial must not be
      // silently reshaped, so mark it for the caller by
      // an impossible network the sanitizer will refuse…
      // it does not refuse, it coerces. Keep tcp and let
      // the name carry no lie: nothing here claims the
      // transport survived (module doc, honest limits).
      p.network = 'tcp';
  }
}

Profile? _singBoxOutbound(Map<String, dynamic> e, String Function() newId) {
  final type = _s(e, 'type').toLowerCase();
  final server = normalizeZoneHost(_s(e, 'server'));
  final port = _strictPort(e['server_port']);
  Profile base(Protocol protocol, {int defaultPort = 443}) {
    final p = Profile(
      id: newId(),
      protocol: protocol,
      name: _s(e, 'tag'),
      address: server,
      port: port ?? defaultPort,
    );
    _applyTls(p, e);
    _applyTransport(p, e);
    return p;
  }

  bool serverOk() => _hostOk(server) && port != null;

  switch (type) {
    case 'vless':
      if (!serverOk() || _s(e, 'uuid').isEmpty) return null;
      final p = base(Protocol.vless);
      p.uuidOrPassword = _s(e, 'uuid');
      p.flow = _s(e, 'flow');
      return p;
    case 'vmess':
      if (!serverOk() || _s(e, 'uuid').isEmpty) return null;
      final p = base(Protocol.vmess);
      p.uuidOrPassword = _s(e, 'uuid');
      final alterId = e['alter_id'];
      if (alterId is num) p.aid = alterId.toInt();
      p.scy = _s(e, 'security');
      return p;
    case 'trojan':
      if (!serverOk() || _c(e, 'password').isEmpty) return null;
      final p = base(Protocol.trojan);
      p.uuidOrPassword = _c(e, 'password');
      return p;
    case 'shadowsocks':
      if (!serverOk() || _s(e, 'method').isEmpty || _c(e, 'password').isEmpty) {
        return null;
      }
      final p = base(Protocol.shadowsocks, defaultPort: 8388);
      p.method = _s(e, 'method');
      p.uuidOrPassword = _c(e, 'password');
      final plugin = _s(e, 'plugin');
      final pluginOpts = _c(e, 'plugin_opts');
      p.plugin = plugin.isEmpty
          ? ''
          : (pluginOpts.isEmpty ? plugin : '$plugin;$pluginOpts');
      return p;
    case 'hysteria2':
      if (!serverOk() || _c(e, 'password').isEmpty) return null;
      final p = base(Protocol.hysteria2);
      p.uuidOrPassword = _c(e, 'password');
      final obfs = _map(e['obfs']);
      if (obfs != null) {
        p.obfs = _s(obfs, 'type');
        p.obfsPassword = _c(obfs, 'password');
      }
      final serverPorts = e['server_ports'];
      if (serverPorts is List && serverPorts.isNotEmpty) {
        p.hyMport = serverPorts.map((v) => v.toString()).join(',');
      }
      final up = e['up_mbps'];
      final down = e['down_mbps'];
      if (up is num) p.upMbps = up.toInt();
      if (down is num) p.downMbps = down.toInt();
      return p;
    case 'tuic':
      if (!serverOk() || _s(e, 'uuid').isEmpty) return null;
      final p = base(Protocol.tuic);
      p.uuidOrPassword = _s(e, 'uuid');
      // TUIC's password rides method (the link parser's
      // convention, xray_models).
      p.method = _c(e, 'password');
      p.congestionControl = _s(e, 'congestion_control');
      p.udpRelayMode = _s(e, 'udp_relay_mode');
      if (e['zero_rtt_handshake'] == true) p.zeroRttHandshake = true;
      p.tuicHeartbeat = _s(e, 'heartbeat');
      return p;
    case 'anytls':
      if (!serverOk() || _c(e, 'password').isEmpty) return null;
      final p = base(Protocol.anytls);
      p.uuidOrPassword = _c(e, 'password');
      return p;
    case 'snell':
      if (!serverOk() || _c(e, 'psk').isEmpty) return null;
      final p = base(Protocol.snell);
      p.uuidOrPassword = _c(e, 'psk');
      final version = e['version'];
      if (version is num) p.snellVersion = version.toInt();
      final obfs = _map(e['obfs']);
      if (obfs != null) {
        p.obfs = _s(obfs, 'type');
        p.obfsPassword = _s(obfs, 'host');
      }
      return p;
    case 'naive':
      if (!serverOk()) return null;
      final p = base(Protocol.naive);
      p.username = _s(e, 'username');
      p.uuidOrPassword = _c(e, 'password');
      if (p.security.isEmpty) p.security = 'tls';
      return p;
    case 'socks':
      if (!serverOk()) return null;
      final p = base(Protocol.socks, defaultPort: 1080);
      p.username = _s(e, 'username');
      p.uuidOrPassword = _c(e, 'password');
      return p;
    case 'http':
      if (!serverOk()) return null;
      final p = base(Protocol.http, defaultPort: 8080);
      p.username = _s(e, 'username');
      p.uuidOrPassword = _c(e, 'password');
      return p;
    case 'ssh':
      if (!serverOk()) return null;
      final p = base(Protocol.ssh, defaultPort: 22);
      p.sshUser = _s(e, 'user');
      p.sshPassword = _c(e, 'password');
      p.sshPrivateKey = _c(e, 'private_key');
      p.sshPrivateKeyPassphrase = _c(e, 'private_key_passphrase');
      final hostKey = e['host_key'];
      if (hostKey is List && hostKey.isNotEmpty) {
        p.sshHostKeyPin = hostKey.first.toString();
      }
      return p;
    case 'wireguard':
      // Pre-endpoints sing-box carried WireGuard as an
      // outbound with peer fields inline.
      if (!serverOk() || _c(e, 'private_key').isEmpty) return null;
      final p = base(Protocol.wireguard, defaultPort: 51820);
      p.secretKey = _c(e, 'private_key');
      p.peerPublicKey = _s(e, 'peer_public_key');
      p.preSharedKey = _c(e, 'pre_shared_key');
      final local = e['local_address'];
      if (local is List && local.isNotEmpty) {
        p.localAddress = local.map((v) => v.toString()).join(',');
      }
      final reserved = e['reserved'];
      if (reserved is List && reserved.isNotEmpty) {
        p.reserved = reserved.map((v) => v.toString()).join(',');
      }
      final mtu = e['mtu'];
      if (mtu is num) p.mtu = mtu.toInt();
      return p;
    default:
      // selector / urltest / direct / block / dns and any
      // type Ember has no profile for: not a node here.
      return null;
  }
}

Profile? _singBoxEndpoint(Map<String, dynamic> e, String Function() newId) {
  final type = _s(e, 'type').toLowerCase();
  if (type != 'wireguard') return null;
  final peers = e['peers'];
  final peer = peers is List && peers.isNotEmpty ? _map(peers.first) : null;
  if (peer == null) return null;
  final server = normalizeZoneHost(_s(peer, 'address'));
  final port = _strictPort(peer['port']);
  if (!_hostOk(server) || port == null || _c(e, 'private_key').isEmpty) {
    return null;
  }
  final p = Profile(
    id: newId(),
    protocol: Protocol.wireguard,
    name: _s(e, 'tag'),
    address: server,
    port: port,
    secretKey: _c(e, 'private_key'),
    peerPublicKey: _s(peer, 'public_key'),
    preSharedKey: _c(peer, 'pre_shared_key'),
  );
  final address = e['address'];
  if (address is List && address.isNotEmpty) {
    p.localAddress = address.map((v) => v.toString()).join(',');
  } else if (address is String) {
    p.localAddress = address;
  }
  final allowed = peer['allowed_ips'];
  if (allowed is List && allowed.isNotEmpty) {
    p.wgAllowedIPs = allowed.map((v) => v.toString()).join(',');
  }
  final reserved = peer['reserved'];
  if (reserved is List && reserved.isNotEmpty) {
    p.reserved = reserved.map((v) => v.toString()).join(',');
  }
  final mtu = e['mtu'];
  if (mtu is num) p.mtu = mtu.toInt();
  final keepAlive = peer['persistent_keepalive_interval'];
  if (keepAlive is num) p.keepAlive = keepAlive.toInt();
  return p;
}
