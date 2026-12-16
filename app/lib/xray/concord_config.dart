import 'dart:convert';
import 'dart:io';

import 'xray_models.dart';

/// The Concord engine's local mixed-inbound port (build
/// 2197). 20862 is sing-box's, 20863 Mieru's, 20864
/// Zapret's, 20865 Sudoku's, 20866 OLCRTC's, 20867
/// TrustTunnel's, 20870 cfwarp's — 20868 is free
/// (mirrored in Kotlin: ConcordCore.PORT).
const int concordListenPort = 20868;

/// Concord (build 2197, owner order 2026-12-16): the Rust
/// core from concord-net/concord (GPL-3.0), built from
/// source in CI as libconcord.so and driven over its C ABI
/// + JSON-RPC control (ConcordCore.kt). It is an OPTIONAL
/// sidecar carrier, default OFF: while the Concord engine
/// setting is on, a profile this converter can express in
/// Clash YAML is dialed by Concord instead of the Xray
/// core / sing-box sidecar, behind one loopback
/// mixed-port inbound; the Xray tunnel's proxy outbound
/// becomes a plain SOCKS outbound aimed at that port —
/// the exact sidecar shape Sudoku/TrustTunnel use. The
/// Xray tunnel still owns TUN/routing/DNS/stats/proof;
/// Concord is only the dialer, so no TUN fd, no
/// VpnService capture and no routing change is involved.
///
/// Grammar: mihomo Clash YAML (Concord's native profile
/// format, verified against concord-net/concord
/// crates/config/tests/golden/proxies_t0.yaml at the
/// pinned commit). MITM is never emitted: no `mitm:`
/// section exists in the generated profile and the apply
/// options carry mitmCapture:false (privacy law).
///
/// A profile the converter cannot express faithfully
/// (patched-core-only fields, transports Concord does
/// not serve, protocols outside its set) is NOT
/// half-converted: [concordConfigError] names the reason
/// and the connect path falls back to the profile's
/// normal engine with a journal line, so enabling
/// Concord can never silently change what a profile
/// does.

/// Protocols Concord serves as Clash outbounds and this
/// converter emits. Sudoku/TrustTunnel/Tailscale/
/// OpenConnect/Mieru stay on their own engines.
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
  Protocol.wireguard ||
  Protocol.socks ||
  Protocol.http ||
  Protocol.ssh => true,
  _ => false,
};

/// The first reason [p] cannot run on Concord, or null
/// when it can. Checked before the engine ever starts.
String? concordConfigError(Profile p) {
  if (!concordProtocolSupported(p.protocol)) {
    return 'Concord does not serve ${p.protocol.label} profiles';
  }
  if (p.address.isEmpty) return 'the profile has no server address';
  if (p.port < 1 || p.port > 65535) {
    return 'the profile has no valid server port';
  }
  // Patched-Xray-only dial shaping Concord cannot apply.
  if (p.finalMask.isNotEmpty) {
    return 'the profile carries a finalMask Concord cannot apply';
  }
  if (p.dialMode.isNotEmpty) {
    return 'the profile carries a dial mode Concord cannot apply';
  }
  if (p.hasVlessEncryption) {
    return 'the profile carries VLESS encryption Concord cannot apply';
  }
  if (p.hasTlsCertPin) {
    return 'the profile carries a TLS certificate pin Concord cannot apply';
  }
  if (p.pqv.isNotEmpty) {
    return 'the profile carries REALITY PQ verification Concord cannot apply';
  }
  if (p.xdnsDomain.isNotEmpty || p.xicmpEnabled) {
    return 'the profile carries an XDNS/XICMP mask Concord cannot apply';
  }
  final net = p.network.isEmpty ? 'tcp' : p.network;
  const nets = {'tcp', 'ws', 'grpc', 'h2', 'http', 'httpupgrade', 'xhttp'};
  if (!nets.contains(net) &&
      p.protocol != Protocol.hysteria2 &&
      p.protocol != Protocol.tuic &&
      p.protocol != Protocol.wireguard) {
    return 'Concord does not serve the "$net" transport';
  }
  if (p.security == 'reality' && p.publicKey.isEmpty) {
    return 'a REALITY profile needs its public key';
  }
  // Build 2198 (audit High 17/18): every field the converter
  // cannot express faithfully refuses BY NAME instead of
  // being silently dropped — the profile then keeps its
  // normal engine, which does apply the field.
  if (p.addressMode == 'gateway') {
    return 'the profile dials the network gateway, which '
        'Concord cannot resolve';
  }
  if (p.xhttpExtra.isNotEmpty) {
    return 'the profile carries XHTTP extra settings Concord '
        'cannot apply';
  }
  if (p.transportHeaders.isNotEmpty) {
    return 'the profile carries transport headers Concord '
        'cannot apply';
  }
  if (p.echConfigList.isNotEmpty) {
    return 'the profile carries ECH settings Concord cannot '
        'apply';
  }
  if (p.wsEarlyData > 0) {
    return 'the profile carries WebSocket early data Concord '
        'cannot apply';
  }
  if (p.grpcAuthority.isNotEmpty) {
    return 'the profile carries a gRPC authority Concord '
        'cannot apply';
  }
  if (p.headerType.isNotEmpty && p.headerType != 'none') {
    return 'the profile carries a header camouflage type '
        'Concord cannot apply';
  }
  if (p.spiderX.isNotEmpty) {
    return 'the profile carries a REALITY spiderX Concord '
        'cannot apply';
  }
  if (p.cipherSuites.isNotEmpty) {
    return 'the profile carries TLS cipher suites Concord '
        'cannot apply';
  }
  if (p.hasShaping) {
    return 'the profile carries anti-filter shaping Concord '
        'cannot apply';
  }
  if (p.zapretStrategy.isNotEmpty) {
    return 'the profile is dialed through a desync hop '
        'Concord cannot apply';
  }
  if (p.muxOverride == 'on') {
    return 'the profile forces mux, which Concord cannot '
        'apply';
  }
  const streamProtos = {
    Protocol.vless,
    Protocol.vmess,
    Protocol.trojan,
    Protocol.anytls,
  };
  if (!streamProtos.contains(p.protocol) &&
      p.protocol != Protocol.hysteria2 &&
      p.protocol != Protocol.tuic &&
      p.protocol != Protocol.wireguard &&
      net != 'tcp') {
    return 'Concord does not serve the "$net" transport for '
        '${p.protocol.label}';
  }
  if (p.security.isNotEmpty && p.security != 'tls' && p.security != 'reality') {
    return 'Concord does not serve the "${p.security}" '
        'security layer';
  }
  if (p.protocol == Protocol.hysteria2 &&
      (p.obfs == 'gecko' ||
          p.geckoMinPacketSize > 0 ||
          p.geckoMaxPacketSize > 0)) {
    return 'the profile carries gecko obfs the sing-box '
        'engine applies and Concord cannot';
  }
  if (p.protocol == Protocol.hysteria2 && p.hyCongestion.isNotEmpty) {
    return 'the profile carries a Hysteria2 congestion '
        'choice Concord cannot apply';
  }
  if (p.protocol == Protocol.tuic && p.udpOverStream) {
    return 'the profile carries TUIC UDP-over-stream '
        'Concord cannot apply';
  }
  if (p.protocol == Protocol.naive) {
    final extraKeys = p.naiveExtras.keys.where((k) => k != 'quic').toList();
    if (extraKeys.isNotEmpty) {
      return 'the profile carries NaiveProxy options '
          '(${extraKeys.join(', ')}) Concord cannot apply';
    }
  }
  switch (p.protocol) {
    case Protocol.vless:
    case Protocol.vmess:
    case Protocol.tuic:
      if (p.uuidOrPassword.isEmpty) return 'the profile has no UUID';
    case Protocol.trojan:
    case Protocol.hysteria2:
    case Protocol.anytls:
    case Protocol.snell:
      if (p.uuidOrPassword.isEmpty) return 'the profile has no password';
    case Protocol.shadowsocks:
      if (p.method.isEmpty) return 'the profile has no Shadowsocks method';
      if (p.uuidOrPassword.isEmpty) return 'the profile has no password';
      final plugin = p.plugin.toLowerCase();
      if (plugin.isNotEmpty && p.shadowTlsPlugin == null) {
        final name = plugin.split(';').first.trim();
        if (name != 'obfs' && name != 'obfs-local' && name != 'v2ray-plugin') {
          return 'Concord does not serve the Shadowsocks '
              'plugin "${p.plugin}"';
        }
        // Only the option keys mihomo's spelling carries;
        // anything else would be dropped silently.
        const knownOpts = {
          'mode',
          'host',
          'path',
          'tls',
          'mux',
          'obfs',
          'obfs-host',
        };
        for (final part in p.plugin.split(';').skip(1)) {
          final key = part.split('=').first.trim().toLowerCase();
          if (key.isNotEmpty && !knownOpts.contains(key)) {
            return 'Concord cannot apply the Shadowsocks '
                'plugin option "$key"';
          }
        }
      }
    case Protocol.wireguard:
      if (p.secretKey.isEmpty || p.peerPublicKey.isEmpty) {
        return 'the WireGuard profile has no key pair';
      }
      if (p.hasAmneziaParams) {
        return 'the profile carries AmneziaWG parameters Concord cannot apply';
      }
    case Protocol.ssh:
      if (p.sshPassword.isEmpty && p.sshPrivateKey.isEmpty) {
        return 'the SSH profile has no password or private key';
      }
    default:
      break;
  }
  if (p.protocol == Protocol.wireguard) {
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
  }
  return null;
}

/// YAML scalar: always double-quoted JSON-style, which is
/// valid YAML and needs no escaping rules of our own.
String _q(String v) => jsonEncode(v);

/// The Clash proxy entry for [p] as YAML lines (2-space
/// indent under `proxies:`). Caller checked
/// [concordConfigError] == null.
List<String> _proxyLines(Profile p, {bool udpEnabled = true}) {
  // Build 2198 (audit High 17): `udp: true` only where the
  // protocol really relays UDP and the user's UDP setting
  // allows it — it used to ride every proxy, including
  // TCP-only shapes (SSH/HTTP/Snell/Naive/AnyTLS).
  const udpProtos = {
    Protocol.vless,
    Protocol.vmess,
    Protocol.trojan,
    Protocol.shadowsocks,
    Protocol.hysteria2,
    Protocol.tuic,
    Protocol.wireguard,
    Protocol.socks,
  };
  final lines = <String>[
    '  - name: ${_q('ember')}',
    '    type: ${_q(switch (p.protocol) {
      Protocol.shadowsocks => 'ss',
      Protocol.socks => 'socks5',
      _ => p.protocol.name,
    })}',
    '    server: ${_q(p.address)}',
    '    port: ${p.port}',
    if (udpEnabled && udpProtos.contains(p.protocol)) '    udp: true',
  ];
  void add(String key, Object? value) {
    if (value == null) return;
    if (value is String && value.isEmpty) return;
    lines.add('    $key: ${value is String ? _q(value) : value}');
  }

  final tls = p.security == 'tls' || p.security == 'reality';
  final sni = p.sni.isNotEmpty ? p.sni : p.host;
  switch (p.protocol) {
    case Protocol.vless:
      add('uuid', p.uuidOrPassword);
      add('flow', p.flow);
      if (tls) add('tls', true);
      add('servername', sni);
      add('client-fingerprint', p.fingerprint);
      if (p.alpn.isNotEmpty) {
        lines.add(
          '    alpn: [${p.alpn.split(',').map((e) => _q(e.trim())).join(', ')}]',
        );
      }
      if (p.allowInsecure) add('skip-cert-verify', true);
      if (p.security == 'reality') {
        lines.add('    reality-opts:');
        lines.add('      public-key: ${_q(p.publicKey)}');
        if (p.shortId.isNotEmpty) {
          lines.add('      short-id: ${_q(p.shortId)}');
        }
      }
    case Protocol.vmess:
      add('uuid', p.uuidOrPassword);
      add('alterId', p.aid);
      add('cipher', p.scy.isEmpty ? 'auto' : p.scy);
      if (tls) add('tls', true);
      add('servername', sni);
      add('client-fingerprint', p.fingerprint);
      if (p.alpn.isNotEmpty) {
        lines.add(
          '    alpn: [${p.alpn.split(',').map((e) => _q(e.trim())).join(', ')}]',
        );
      }
      if (p.allowInsecure) add('skip-cert-verify', true);
      if (p.security == 'reality') {
        lines.add('    reality-opts:');
        lines.add('      public-key: ${_q(p.publicKey)}');
        if (p.shortId.isNotEmpty) {
          lines.add('      short-id: ${_q(p.shortId)}');
        }
      }
    case Protocol.trojan:
      add('password', p.uuidOrPassword);
      add('sni', sni);
      add('client-fingerprint', p.fingerprint);
      if (p.alpn.isNotEmpty) {
        lines.add(
          '    alpn: [${p.alpn.split(',').map((e) => _q(e.trim())).join(', ')}]',
        );
      }
      if (p.allowInsecure) add('skip-cert-verify', true);
      if (p.security == 'reality') {
        lines.add('    reality-opts:');
        lines.add('      public-key: ${_q(p.publicKey)}');
        if (p.shortId.isNotEmpty) {
          lines.add('      short-id: ${_q(p.shortId)}');
        }
      }
    case Protocol.shadowsocks:
      add('cipher', p.method);
      add('password', p.uuidOrPassword);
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
        final parts = p.plugin.split(';');
        // SIP002 spells the obfs plugin 'obfs-local';
        // mihomo's name for it is 'obfs' (audit High 17 —
        // the raw spelling was emitted and never matched).
        final rawName = parts.first.trim().toLowerCase();
        add('plugin', rawName == 'obfs-local' ? 'obfs' : rawName);
        final opts = <String, String>{};
        for (final part in parts.skip(1)) {
          final eq = part.indexOf('=');
          if (eq > 0) {
            // SIP002 obfs keys map to mihomo's spelling.
            final key = switch (part.substring(0, eq).trim().toLowerCase()) {
              'obfs' => 'mode',
              'obfs-host' => 'host',
              final k => k,
            };
            opts[key] = part.substring(eq + 1);
          }
          if (part == 'tls') opts['mode'] = 'tls';
        }
        if (opts.isNotEmpty) {
          lines.add('    plugin-opts:');
          for (final e in opts.entries) {
            lines.add('      ${e.key}: ${_q(e.value)}');
          }
        }
      }
    case Protocol.hysteria2:
      add('password', p.uuidOrPassword);
      add('sni', sni);
      if (p.allowInsecure) add('skip-cert-verify', true);
      if (p.obfs.isNotEmpty) {
        add('obfs', p.obfs);
        add('obfs-password', p.obfsPassword);
      }
      if (p.upMbps > 0) add('up', '${p.upMbps} Mbps');
      if (p.downMbps > 0) add('down', '${p.downMbps} Mbps');
      if (p.hyMport.isNotEmpty) add('ports', p.hyMport);
    case Protocol.tuic:
      add('uuid', p.uuidOrPassword);
      // TUIC password rides [Profile.method] (the
      // sing-box emitter's convention).
      add('password', p.method);
      add('sni', sni);
      add('congestion-controller', p.congestionControl);
      add('udp-relay-mode', p.udpRelayMode);
      if (p.zeroRttHandshake) add('reduce-rtt', true);
      add('heartbeat-interval', p.tuicHeartbeat);
      if (p.disableSni) add('disable-sni', true);
      if (p.allowInsecure || p.tuicAllowInsecure) {
        add('skip-cert-verify', true);
      }
      if (p.alpn.isNotEmpty) {
        lines.add(
          '    alpn: [${p.alpn.split(',').map((e) => _q(e.trim())).join(', ')}]',
        );
      }
    case Protocol.anytls:
      add('password', p.uuidOrPassword);
      add('sni', sni);
      add('client-fingerprint', p.fingerprint);
      if (p.allowInsecure) add('skip-cert-verify', true);
    case Protocol.snell:
      add('psk', p.uuidOrPassword);
      add('version', p.snellVersion == 0 ? 4 : p.snellVersion);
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
      if (p.allowInsecure) add('skip-cert-verify', true);
      final extras = p.naiveExtras;
      if (extras['quic'] == 'true' || extras['quic'] == '1') {
        add('quic', true);
      }
    case Protocol.wireguard:
      add('private-key', p.secretKey);
      add('public-key', p.peerPublicKey);
      add('pre-shared-key', p.preSharedKey);
      // localAddress may carry "10.0.0.2/32, fd00::2/128".
      final addrs = p.localAddress
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      for (final a in addrs) {
        if (a.contains(':')) {
          add('ipv6', a);
        } else {
          add('ip', a);
        }
      }
      if (p.mtu > 0) add('mtu', p.mtu);
      // Build 2198 (audit High 17): the .conf's AllowedIPs,
      // DNS and keepalive ride the proxy instead of being
      // dropped (a split-tunnel conf stays split-tunnel).
      final allowed = p.wgAllowedIPs
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (allowed.isNotEmpty) {
        lines.add('    allowed-ips: [${allowed.map(_q).join(', ')}]');
      }
      final wgDns = p.wgDns
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (wgDns.isNotEmpty) {
        lines.add('    dns: [${wgDns.map(_q).join(', ')}]');
      }
      if (p.keepAlive > 0) add('persistent-keepalive', p.keepAlive);
      if (p.reserved.isNotEmpty) {
        final parts = p.reserved
            .split(',')
            .map((e) => int.tryParse(e.trim()))
            .whereType<int>()
            .toList();
        if (parts.isNotEmpty) {
          lines.add('    reserved: [${parts.join(', ')}]');
        }
      }
    case Protocol.socks:
      add('username', p.username);
      add('password', p.uuidOrPassword);
      if (tls) {
        add('tls', true);
        add('sni', sni);
        if (p.allowInsecure) add('skip-cert-verify', true);
      }
    case Protocol.http:
      add('username', p.username);
      add('password', p.uuidOrPassword);
      if (tls) {
        add('tls', true);
        add('sni', sni);
        if (p.allowInsecure) add('skip-cert-verify', true);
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

  // Transports (stream protocols only).
  final net = p.network.isEmpty ? 'tcp' : p.network;
  const streamProtos = {
    Protocol.vless,
    Protocol.vmess,
    Protocol.trojan,
    Protocol.anytls,
  };
  if (streamProtos.contains(p.protocol) && net != 'tcp') {
    add('network', net == 'httpupgrade' ? 'ws' : net);
    switch (net) {
      case 'ws':
      case 'httpupgrade':
        lines.add('    ws-opts:');
        if (p.path.isNotEmpty) lines.add('      path: ${_q(p.path)}');
        if (p.host.isNotEmpty) {
          lines.add('      headers:');
          lines.add('        Host: ${_q(p.host)}');
        }
        if (net == 'httpupgrade') {
          lines.add('      v2ray-http-upgrade: true');
        }
      case 'grpc':
        lines.add('    grpc-opts:');
        lines.add(
          '      grpc-service-name: ${_q(p.serviceName.isEmpty ? 'GunService' : p.serviceName)}',
        );
      case 'h2':
      case 'http':
        lines.add('    h2-opts:');
        if (p.path.isNotEmpty) lines.add('      path: ${_q(p.path)}');
        if (p.host.isNotEmpty) lines.add('      host: [${_q(p.host)}]');
      case 'xhttp':
        lines.add('    xhttp-opts:');
        if (p.path.isNotEmpty) lines.add('      path: ${_q(p.path)}');
        if (p.host.isNotEmpty) lines.add('      host: ${_q(p.host)}');
        if (p.mode.isNotEmpty) lines.add('      mode: ${_q(p.mode)}');
    }
  }
  return lines;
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
  final host = Uri.tryParse(r)?.host ?? r.split(':').first;
  final isLoopback =
      host == 'localhost' || host == '::1' || host.startsWith('127.');
  return isLoopback ? r : '$r#ember';
}

/// The full Concord profile YAML for [p]: loopback
/// mixed-port inbound, the one proxy, MATCH rule. No
/// TUN, no external controller, no MITM section — ever.
///
/// DNS (build 2198, audit High 16): [dnsServers] is the
/// user's own remote resolver list (the controller
/// passes primaryResolvers(settings), transport-mapped)
/// and every entry is pinned through the proxy, so the
/// names Concord resolves for SOCKS destinations follow
/// the same resolver choice as the tunnel instead of a
/// hard-coded 1.1.1.1/8.8.8.8 pair outside it. Only the
/// bootstrap — resolving the proxy server's own name and
/// the DoH endpoints — uses [localDns] directly, the
/// same exposure every sidecar has, journaled at
/// connect. Empty [dnsServers] falls back to v2rayNG's
/// default DoH, still proxy-pinned.
String buildConcordConfig(
  Profile p, {
  String logLevel = 'warning',
  List<String> dnsServers = const [],
  String localDns = '',
  bool ipv6 = false,
  bool udpEnabled = true,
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
  final bootstrap = InternetAddress.tryParse(localDns.trim()) != null
      ? localDns.trim()
      : '1.1.1.1';
  return [
    '# Generated by Ralysnd Ember for the Concord engine.',
    '# concord-net/concord (GPL-3.0) — see Licenses.',
    'mixed-port: $concordListenPort',
    'allow-lan: false',
    'bind-address: ${_q('127.0.0.1')}',
    'mode: ${_q('rule')}',
    'log-level: ${_q(level)}',
    'ipv6: $ipv6',
    // MITM off, explicitly (privacy law) — never emit a
    // mitm section with content.
    'mitm:',
    '  enable: false',
    'tun:',
    '  enable: false',
    'dns:',
    '  enable: true',
    '  ipv6: $ipv6',
    '  enhanced-mode: ${_q('redir-host')}',
    '  default-nameserver: [${_q(bootstrap)}]',
    '  nameserver:',
    for (final n in nameservers) '    - ${_q(n)}',
    '  proxy-server-nameserver:',
    '    - ${_q(bootstrap)}',
    'proxies:',
    ..._proxyLines(p, udpEnabled: udpEnabled),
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
}) {
  final level = switch (logLevel) {
    'error' => 'error',
    'none' => 'silent',
    _ => 'warning',
  };
  final resolvers = dnsServers.where((e) => e.trim().isNotEmpty).toList();
  final nameservers = resolvers.isEmpty
      ? const ['https://cloudflare-dns.com/dns-query#ember']
      : [for (final r in resolvers) _concordNameserver(r)];
  final bootstrap = InternetAddress.tryParse(localDns.trim()) != null
      ? localDns.trim()
      : '1.1.1.1';
  return {
    'mixed-port': concordListenPort,
    'allow-lan': false,
    'bind-address': '127.0.0.1',
    'mode': 'rule',
    'log-level': level,
    'ipv6': ipv6,
    'mitm': {'enable': false},
    'tun': {'enable': false},
    'dns': {
      'enable': true,
      'ipv6': ipv6,
      'enhanced-mode': 'redir-host',
      'default-nameserver': [bootstrap],
      'nameserver': nameservers,
      'proxy-server-nameserver': [bootstrap],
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
  t = t.replaceAll(
    RegExp(r'\b(?:\d{1,3}\.){3}\d{1,3}(?::\d+)?\b'),
    '<ip>',
  );
  t = t.replaceAll(RegExp(r'\b[0-9a-fA-F]*:[0-9a-fA-F:]+\b'), '<ip>');
  t = t.replaceAll(RegExp(r'\S{33,}'), '<token>');
  t = t.replaceAll(RegExp(r'[^A-Za-z0-9 .,:;()/_<>+\x27"-]'), ' ');
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.length > 120) t = t.substring(0, 120).trim();
  return t;
}
