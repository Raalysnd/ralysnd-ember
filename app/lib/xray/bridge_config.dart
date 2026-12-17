/// The build-2181 (F9) L3 bridge config: sing-box as a libbox
/// library (not the loopback-SOCKS sidecar) carrying a WireGuard
/// or Tailscale profile at L3 — TUN inbound fed by the
/// VpnService fd, pre-match `route` straight to the
/// WireGuard/Tailscale endpoint, no SOCKS hop, no L3→L4
/// translation, no `bridge` outbound (root-only on Android,
/// design §5 — never emitted here).
///
/// Every shape here was validated against the real sing-box
/// 1.14.4 binary during design (`sing-box check`, design
/// §3: shapes A/B/F/I/J pass): the TUN inbound + WireGuard
/// endpoint + DNS-via-endpoint + pre-match route. The one
/// deliberate deviation from design §3.3's shape I is the
/// TUN stack: design §1.7 directs the implementer to emit
/// `system` (verified on device; `gvisor` is the fallback),
/// and shape J (I with `stack: system`) passes `check` too.
///
/// Bridge mode has no Xray core, so its DNS is sing-box's
/// own `dns` block routed THROUGH the WireGuard/Tailscale
/// endpoint (design §1.7) — this is a new path's DNS, not a
/// change to v2rayNG's DNS on the Xray path, which this file
/// never touches. Since build 2196 the block dials the
/// user's configured resolver ([bridgeDnsServerFor]) instead
/// of a hardcoded one, falling back to the design constant
/// when the configured value names none. The WG private key travels the in-memory
/// Profile (vault-overlaid by the controller, store_secrets
/// S-1) — this file writes no secret anywhere; the emitted
/// map is handed to the bridge service over the platform
/// channel only, never to disk.
///
/// Default-off law: nothing here runs unless the controller's
/// bridge dispatch (XraySettings.l3BridgeEnabled) routes a
/// WireGuard/Tailscale connect through it; gate OFF = the
/// Xray pipeline byte-identical to 2180.

import 'dart:io' show InternetAddress;

import '../smart_iran/smart_iran.dart';
import 'xray_models.dart';

/// The TUN interface the bridge service establishes — the
/// same constants CoreService.startTunnel uses, so the two
/// paths present one interface to the system.
const bridgeTunAddressV4 = '172.19.0.1/30';
const bridgeTunAddressV6 = 'fdfe:dcba:9876::1/126';
const bridgeTunDnsAddress = '172.19.0.2';

/// The bridge-mode DNS server, reached through the endpoint
/// (design §3.3 shape F/I). Build 2196: this is the
/// FALLBACK — the user's configured resolver rides instead
/// whenever it names one (see [bridgeDnsServerFor]).
const bridgeDnsServer = '8.8.8.8';

/// Build 2196: well-known resolver hostnames → the plain-DNS
/// address of the same provider (the config builder's
/// `_dnsHostPins` / `_tcpResolverIpOverride` values, projected
/// to the one address the bridge's UDP server field takes).
/// A configured DoH/DoQ hostname is not itself a plain-DNS
/// server the validated sing-box shape can dial (a domain
/// `server` would need a domain resolver the shape does not
/// carry), so the provider's own resolver address stands in
/// — same provider, reached through the endpoint.
const _bridgeDnsHostIps = <String, String>{
  'cloudflare-dns.com': '1.1.1.1',
  'one.one.one.one': '1.1.1.1',
  'dns.google': '8.8.8.8',
  'dns.quad9.net': '9.9.9.9',
  'dns.adguard-dns.com': '94.140.14.14',
  'doh.pub': '1.12.12.12',
  'dot.pub': '1.12.12.12',
  'dns.sb': '45.11.45.11',
  'common.dot.dns.yandex.net': '77.88.8.8',
};

/// Build 2196: the bridge-mode DNS server for the user's
/// configured resolver [configured] — the WireGuard
/// profile's own DNS when it carries one, else the stored
/// remote resolver under its transport
/// (`primaryResolvers(settings).first`, so the ad-block
/// preset and the DoH/DoQ/TCP choice are already applied;
/// the controller passes it at the call site). The bridge
/// has no Xray core, so this only picks WHICH resolver the
/// sing-box `dns` block dials through the endpoint; the
/// Xray path's DNS (v2rayNG's) is untouched.
///
/// Accepted shapes (first entry of a comma list wins, as in
/// v2rayNG's stored list): a bare IP, `IP:port`,
/// `tcp://`/`udp://`/`tls://` IP-or-known-host, a DoH URL or
/// `quic+local://` host naming a well-known provider (mapped
/// to that provider's resolver address). Everything else —
/// unset, empty, `fakedns`, `localhost`, a loopback or
/// unspecified address (the DNSCrypt sidecar's
/// `127.0.0.1:20530` cannot ride the endpoint detour), an
/// unknown hostname, garbage — falls back to
/// [bridgeDnsServer] on port 53, exactly the pre-2196
/// behaviour.
({String server, int port}) bridgeDnsServerFor(String? configured) {
  const fallback = (server: bridgeDnsServer, port: 53);
  if (configured == null) return fallback;
  var entry = '';
  for (final raw in configured.split(',')) {
    if (raw.trim().isNotEmpty) {
      entry = raw.trim();
      break;
    }
  }
  if (entry.isEmpty) return fallback;
  // A URL form (https://host/path, tcp://host, quic+local://
  // host): the host is the resolver's identity.
  var host = entry;
  var port = 53;
  if (entry.contains('://')) {
    final uri = Uri.tryParse(entry);
    if (uri == null || uri.host.isEmpty) return fallback;
    host = uri.host;
    if (uri.hasPort && uri.port >= 1 && uri.port <= 65535) {
      // A DoH URL's 443 is the HTTPS port, not a DNS port —
      // only the plain-DNS schemes carry a usable port.
      if (uri.scheme == 'tcp' || uri.scheme == 'udp') port = uri.port;
    }
  } else {
    // Bare `IP:port` (IPv4 only — a bare IPv6 literal's
    // colons are the address itself).
    final colon = entry.lastIndexOf(':');
    if (colon > 0 && entry.indexOf(':') == colon) {
      final maybePort = int.tryParse(entry.substring(colon + 1));
      final maybeIp = entry.substring(0, colon);
      if (maybePort != null &&
          maybePort >= 1 &&
          maybePort <= 65535 &&
          InternetAddress.tryParse(maybeIp) != null) {
        host = maybeIp;
        port = maybePort;
      }
    }
  }
  final ip = InternetAddress.tryParse(host);
  if (ip != null) {
    if (ip.isLoopback || host == '0.0.0.0' || host == '::') {
      return fallback;
    }
    return (server: host, port: port);
  }
  final mapped = _bridgeDnsHostIps[host.toLowerCase()];
  if (mapped != null) return (server: mapped, port: 53);
  return fallback;
}

/// 2205r2 (N10): the sing-box `dns.servers` list for the
/// configured resolver, preserving its TRANSPORT — a
/// configured DoH/DoT/DoQ resolver used to be silently
/// downgraded to plain UDP/53 through the endpoint. A
/// hostname server carries a plain-UDP bootstrap as its
/// `domain_resolver` (the provider's own address when
/// known, else [bridgeDnsServer]), itself detoured
/// through the endpoint so no query leaves direct.
List<Map<String, dynamic>> bridgeDnsServersFor(
  String? configured,
  String detour,
) {
  Map<String, dynamic> udp(String server, int port, String tag) => {
    'type': 'udp',
    'tag': tag,
    'server': server,
    'server_port': port,
    'detour': detour,
  };
  final fallback = [udp(bridgeDnsServer, 53, 'dns-remote')];
  if (configured == null) return fallback;
  var entry = '';
  for (final raw in configured.split(',')) {
    if (raw.trim().isNotEmpty) {
      entry = raw.trim();
      break;
    }
  }
  if (entry.isEmpty || entry == 'fakedns' || entry == 'localhost') {
    return fallback;
  }
  if (!entry.contains('://')) {
    final plain = bridgeDnsServerFor(entry);
    return [udp(plain.server, plain.port, 'dns-remote')];
  }
  final uri = Uri.tryParse(entry);
  if (uri == null || uri.host.isEmpty) return fallback;
  final host = uri.host;
  final ip = InternetAddress.tryParse(host);
  if (ip != null && (ip.isLoopback || host == '0.0.0.0' || host == '::')) {
    return fallback;
  }
  final type = switch (uri.scheme) {
    'https' => 'https',
    'tls' => 'tls',
    'quic' || 'quic+local' => 'quic',
    'tcp' => 'tcp',
    'udp' => 'udp',
    _ => null,
  };
  if (type == null) return fallback;
  if (type == 'udp' || type == 'tcp') {
    final plain = bridgeDnsServerFor(entry);
    return [
      {
        'type': type,
        'tag': 'dns-remote',
        'server': plain.server,
        'server_port': plain.port,
        'detour': detour,
      },
    ];
  }
  final defaultPort = type == 'https' ? 443 : 853;
  final server = <String, dynamic>{
    'type': type,
    'tag': 'dns-remote',
    'server': host,
    'server_port': uri.hasPort ? uri.port : defaultPort,
    if (type == 'https') 'path': uri.path.isEmpty ? '/dns-query' : uri.path,
    'detour': detour,
  };
  if (ip == null) {
    // Hostname: bootstrap through the endpoint.
    server['domain_resolver'] = 'dns-bootstrap';
    return [
      server,
      udp(
        _bridgeDnsHostIps[host.toLowerCase()] ?? bridgeDnsServer,
        53,
        'dns-bootstrap',
      ),
    ];
  }
  return [server];
}

/// The WireGuard endpoint's MTU (design §3.3 — the profile
/// MTU feeds the TUN inbound instead, clamped 1280..1500).
const bridgeWireGuardEndpointMtu = 1408;

/// True when this profile can run the bridge path at all:
/// WireGuard or Tailscale only. Every other protocol runs
/// the normal Xray path with the gate on (inert + honest —
/// the controller journals the reason; see
/// [bridgeConfigError] for the unservable cases within the
/// two bridgeable protocols).
bool isBridgeProfile(Profile p) =>
    p.protocol == Protocol.wireguard || p.protocol == Protocol.tailscale;

/// The libbox endpoint tag this profile bridges through.
String bridgeEndpointTag(Profile p) =>
    p.protocol == Protocol.tailscale ? 'ts-ep' : 'wg-ep';

/// 2205r3 (R2-9): strict CIDR (address/prefix, prefix in
/// family range). A bare address is not a CIDR here —
/// WireGuard AllowedIPs entries carry prefixes.
bool isValidCidr(String v) {
  final parts = v.split('/');
  if (parts.length != 2) return false;
  final prefix = int.tryParse(parts[1]);
  if (prefix == null || parts[1] != '$prefix') return false;
  if (isValidIpv4Literal(parts[0])) return prefix >= 0 && prefix <= 32;
  if (isValidIpv6Literal(parts[0])) return prefix >= 0 && prefix <= 128;
  return false;
}

/// Plain-language reason this profile cannot be served by
/// the L3 bridge, or null when the config can be built.
/// Checked before any service starts, so the user hears the
/// real reason instead of a dead tunnel — the
/// `singBoxConfigError()` pattern (singbox_config.dart:79).
String? bridgeConfigError(Profile p) {
  if (!isBridgeProfile(p)) {
    return 'L3 bridge applies only to WireGuard / Tailscale '
        'profiles — ${p.name} runs on the normal path.';
  }
  if (p.protocol == Protocol.wireguard) {
    if (p.secretKey.isEmpty) {
      return 'The WireGuard profile ${p.name} has no private '
          'key, so the L3 bridge cannot start it.';
    }
    if (p.localAddress.trim().isEmpty) {
      return 'The WireGuard profile ${p.name} has no assigned '
          'address, so the L3 bridge cannot start it.';
    }
    if (p.address.trim().isEmpty || p.peerPublicKey.isEmpty) {
      return 'The WireGuard profile ${p.name} has no peer, so '
          'the L3 bridge cannot start it.';
    }
    if (p.port < 1 || p.port > 65535) {
      return 'The WireGuard profile ${p.name} has no valid peer '
          'port, so the L3 bridge cannot start it.';
    }
    // 2205r3 (R2-9): allowedIPs entries are validated —
    // junk used to ride raw into route_address/allowed_ips
    // and kill (or widen) the tunnel at sing-box start.
    final badAllowed = p.wgAllowedIPs
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && !isValidCidr(e));
    if (badAllowed.isNotEmpty) {
      return 'The WireGuard profile ${p.name} has an invalid '
          'AllowedIPs entry (${badAllowed.first}), so the '
          'L3 bridge cannot start it.';
    }
  } else {
    if (p.tailscaleAuthKey.isEmpty) {
      return 'The Tailscale profile ${p.name} has no auth key, '
          'so the L3 bridge cannot start it.';
    }
  }
  return null;
}

/// The TUN inbound's per-app lists, resolved from the
/// stored routing choice with CoreService.applyApps'
/// semantics (the same store, the same fall-through): only
/// mode with a non-empty Only set → include_package; only
/// mode with an empty Only set → all apps (the Builder
/// fall-through, journaled natively — never an empty allow
/// list, which would loop the app into its own VPN);
/// exclude mode → exclude_package = this app + the Bypass
/// set. Exactly one of the two lists is ever populated.
({List<String> include, List<String> exclude}) bridgePackageLists({
  required bool onlyChosen,
  required Set<String> only,
  required Set<String> bypass,
  String ownPackage = 'com.ralysnd.ember',
}) {
  if (onlyChosen) {
    final included = only.where((p) => p.isNotEmpty && p != ownPackage).toList()
      ..sort();
    if (included.isNotEmpty) {
      return (include: included, exclude: const []);
    }
    // Empty Only set: fall through to all apps, like
    // CoreService.applyApps — the exclude list still
    // keeps this app out of its own tunnel.
    return (include: const [], exclude: [ownPackage]);
  }
  final excluded = {ownPackage, ...bypass.where((p) => p.isNotEmpty)}.toList()
    ..sort();
  return (include: const [], exclude: excluded);
}

/// Build 2185 (M-A): the Smart Iran per-app merge on the
/// bridge connect path, as a pure function so the exact
/// composition the controller ships is regression-tested by
/// effect. [lists] is [bridgePackageLists]' output for the
/// stored routing, [bypass] the stored Bypass set, [outside]
/// the installed outside apps for this attempt.
///
/// OFF (or no outside apps): [lists] unchanged — the stored
/// routing rides exactly as before Smart Iran existed.
/// Exclude mode: outside apps join the exclude list.
/// Include mode: outside apps are filtered out of the
/// include list — and when that filtering empties it (the
/// Only set was solely outside apps), the merge falls
/// through to exclude mode with own + Bypass + outside,
/// mirroring CoreService/XrayVpnService `applyApps` (whose
/// effective exclude set is bypass + outside, own package
/// always disallowed). Before 2185 this case produced
/// `(include: [], exclude: [])` — an all-apps TUN that
/// tunnelled the very Iranian apps Smart Iran keeps out.
({List<String> include, List<String> exclude}) bridgeSmartIranPackageLists({
  required ({List<String> include, List<String> exclude}) lists,
  required Set<String> bypass,
  required List<String> outside,
  required SmartIranPrefs prefs,
  String ownPackage = 'com.ralysnd.ember',
}) {
  if (!prefs.enabled || outside.isEmpty) return lists;
  if (lists.include.isNotEmpty) {
    final filtered = prefs.allowedFilter(lists.include);
    if (filtered.isNotEmpty) {
      return (include: filtered, exclude: lists.exclude);
    }
    // M-A fall-through: never an empty include AND empty
    // exclude (all-apps TUN). Mirror the native paths.
    final excluded = {
      ownPackage,
      ...bypass.where((p) => p.isNotEmpty),
      ...outside.where((p) => p.isNotEmpty),
    }.toList()..sort();
    return (include: const [], exclude: excluded);
  }
  final excluded = {
    ...lists.exclude,
    ...bypass.where((p) => p.isNotEmpty),
    ...outside.where((p) => p.isNotEmpty),
  }.toList()..sort();
  return (include: lists.include, exclude: excluded);
}

/// Builds the bridge-mode sing-box config (design §3.3
/// shape I, Tailscale variant = shape B with the endpoint
/// swapped and the same TUN/route/DNS blocks). Throws
/// [StateError] with [bridgeConfigError]'s message for an
/// unservable profile — callers check [bridgeConfigError]
/// first and surface the reason instead.
Map<String, dynamic> buildBridgeConfig(
  Profile p, {
  int mtu = 1500,
  List<String> includePackages = const [],
  List<String> excludePackages = const [],
  // Build 2183 (Smart Iran wiring): the saved switch
  // (default false — OFF, the config is byte-identical to
  // 2182's). ON, the transport's own direct list —
  // [smartIranTransportDirect] — rides the sing-box route
  // rules as a domain_suffix rule to a direct outbound.
  bool smartIranEnabled = false,
  // Build 2196: the user's configured resolver (profile DNS
  // or the stored remote resolver — see [bridgeDnsServerFor]).
  // Null/unset/invalid keeps the pre-2196 constant, so a
  // caller that passes nothing emits the identical config.
  String? dnsServer,
  // 2205r2 (N10): the stored IPv6-route choice (default
  // OFF, like XraySettings) and the profile's allowedIPs
  // shape the TUN routes — ::/0 used to ride always.
  bool ipv6Route = false,
}) {
  final error = bridgeConfigError(p);
  if (error != null) throw StateError(error);
  final tunMtu = XraySettings.clampTunnelMtu(mtu);
  final endpointTag = bridgeEndpointTag(p);
  // Build 2183 (Smart Iran wiring): '*.ir' becomes the
  // domain_suffix 'ir' — the bare-domain form the other
  // sing-box emitters in this codebase use
  // (singbox_config.dart, rule_builder_model.dart); sing-box
  // suffix matching covers *.ir (and the bare TLD).
  final smartIranDirect = smartIranTransportDirect(enabled: smartIranEnabled);
  final smartIranSuffixes = smartIranDirect
      .map((d) => d.startsWith('*.') ? d.substring(2) : d)
      .toList();
  // Build 2196: the configured resolver, or the constant
  // fallback — resolved once, here, so the dns block below
  // stays the validated shape with only the server value
  // (and a plain-DNS port, when configured) changed.
  final dnsServers = bridgeDnsServersFor(dnsServer, endpointTag);
  // 2205r2 (N10): TUN routes from allowedIPs. Split-tunnel
  // allowedIPs route only those subnets into the TUN;
  // IPv6 is captured-and-rejected when ipv6Route is off or
  // no v6 subnet is allowed (never leaked direct, never
  // sent to a peer that does not allow it).
  final allowed = p.protocol == Protocol.wireguard
      ? p.wgAllowedIPs
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList()
      : const <String>[];
  final allowedV4 = allowed.where((a) => !a.contains(':')).toList();
  final allowedV6 = allowed.where((a) => a.contains(':')).toList();
  // 2205r3 (R2-9): an allowedIPs list with ONLY v6
  // entries routes NO v4 into the TUN — the old
  // allowedV4.isEmpty test turned a v6-only split
  // tunnel into a full v4 tunnel. Only an ABSENT
  // allowedIPs (full-tunnel default) routes 0.0.0.0/0.
  final routeAddress = <String>[
    if (allowed.isEmpty) '0.0.0.0/0' else ...allowedV4,
    if (ipv6Route && allowedV6.isNotEmpty)
      ...allowedV6
    else
      '::/0', // capture; rejected below when not routed
  ];
  final rejectV6 = !ipv6Route || (allowed.isNotEmpty && allowedV6.isEmpty);
  // The include/exclude lists arrive already resolved by the
  // caller through [bridgePackageLists] (from
  // AndroidCore.appRouting()); exactly one is populated.
  final inbound = <String, dynamic>{
    'type': 'tun',
    'tag': 'tun-in',
    'interface_name': 'tun0',
    'mtu': tunMtu,
    'address': [bridgeTunAddressV4, bridgeTunAddressV6],
    'route_address': routeAddress,
    if (includePackages.isNotEmpty) 'include_package': includePackages,
    if (includePackages.isEmpty) 'exclude_package': excludePackages,
    'dns_mode': 'hijack',
    'dns_address': [bridgeTunDnsAddress],
    'auto_route': false,
    'strict_route': true,
    // Design §1.7: the system stack is the default (shape
    // J passes `sing-box check`); gvisor is the fallback.
    'stack': 'system',
  };
  final endpoint = p.protocol == Protocol.tailscale
      ? <String, dynamic>{
          'type': 'tailscale',
          'tag': endpointTag,
          'auth_key': p.tailscaleAuthKey,
        }
      : _wireGuardEndpoint(p);
  return {
    'log': {'level': 'warn', 'timestamp': true},
    'inbounds': [inbound],
    'endpoints': [endpoint],
    'dns': {
      'servers': dnsServers,
      'rules': [
        {'action': 'route', 'server': 'dns-remote'},
      ],
      'final': 'dns-remote',
    },
    'route': {
      'rules': [
        // 2205r2 (N10): captured IPv6 that must not reach
        // the peer dies here, not direct.
        if (rejectV6) {'action': 'reject', 'ip_version': 6},
        // Build 2183 (Smart Iran wiring): the .ir rule rides
        // before the catch-all, so Iranian names leave
        // through the direct outbound instead of the endpoint.
        if (smartIranSuffixes.isNotEmpty)
          {
            'action': 'route',
            'domain_suffix': smartIranSuffixes,
            'outbound': 'direct',
          },
        {'action': 'route', 'outbound': endpointTag},
      ],
      'final': endpointTag,
    },
    // Build 2183 (Smart Iran wiring): the direct outbound the
    // rule above names — it must exist in the outbounds array
    // or sing-box fails the config at startup. OFF, the key
    // is absent entirely.
    if (smartIranSuffixes.isNotEmpty)
      'outbounds': [
        {'type': 'direct', 'tag': 'direct'},
      ],
  };
}

/// The WireGuard endpoint (design §3.3 shape I): userspace
/// (`system: false` pinned — the kernel interface needs
/// privilege; the userspace wireguard-go endpoint does
/// not), the profile's assigned address, its vaulted
/// private key, and the one peer. Field names are
/// sing-box 1.14.4's own (option/wireguard.go:
/// WireGuardEndpointOptions / WireGuardPeer) — `address` +
/// `port` separate (never Xray's combined `endpoint`
/// string), `pre_shared_key`, `persistent_keepalive_interval`,
/// `reserved` as three bytes.
Map<String, dynamic> _wireGuardEndpoint(Profile p) {
  final addresses = p.localAddress
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  final allowed = p.wgAllowedIPs
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  final reserved = p.reserved
      .split(',')
      .map((e) => int.tryParse(e.trim()))
      .whereType<int>()
      .toList();
  final peer = <String, dynamic>{
    'address': p.address,
    'port': p.port,
    'public_key': p.peerPublicKey,
    if (p.preSharedKey.isNotEmpty) 'pre_shared_key': p.preSharedKey,
    'allowed_ips': allowed.isEmpty ? ['0.0.0.0/0', '::/0'] : allowed,
    if (p.keepAlive > 0) 'persistent_keepalive_interval': p.keepAlive,
    if (reserved.length == 3) 'reserved': reserved,
  };
  return {
    'type': 'wireguard',
    'tag': 'wg-ep',
    'system': false,
    'mtu': bridgeWireGuardEndpointMtu,
    'address': addresses,
    'private_key': p.secretKey,
    'peers': [peer],
    'workers': 1,
  };
}
