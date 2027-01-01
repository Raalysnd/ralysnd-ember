/// Ember profile -> Zurvan config conversion (build 2228).
///
/// Zurvan (Zurvan-Core/Zurvan, AGPL-3.0, Rust core v0.1.0,
/// pinned 44a95026384c6056b4799bba3542c1cc136dc688) loads a
/// sing-box-shaped TOML/JSON/YAML config with strict
/// validation (`deny_unknown_fields` in
/// crates/zurvan-config/src/schema.rs), so this builder
/// emits JSON using exactly the schema's field names
/// (snake_case, kebab-case `type` tags) and nothing else.
///
/// Honesty rules, same as the other sidecar conversions:
/// a profile feature Zurvan's schema cannot express is
/// either a refusal naming the feature (when dropping it
/// would change the wire behaviour or weaken security) or
/// a note the UI shows before connecting (when it is
/// cosmetic). Nothing is silently dropped.
///
/// dialMode/Decoy222: present upstream at the pinned
/// commit (crates/zurvan-net/src/dial_mode.rs, OOB/TTL
/// steps; schema `sockopt.dial_mode` on outbounds), so a
/// profile's dialMode is carried verbatim into
/// `sockopt.dial_mode` after grammar validation — never
/// silently dropped, and an inexpressible spec refuses.
///
/// The returned JSON carries credentials: it rides the
/// start intent extra only, is never persisted and never
/// logged (privacy law).
library;

import 'dart:convert';

import '../xray/xray_models.dart';

/// The local mixed (SOCKS+HTTP) inbound the core binds on
/// loopback: the traffic proof probes through it, and it
/// matches upstream's reference config shape.
const zurvanMixedPort = 1080;

class ZurvanConfigResult {
  const ZurvanConfigResult({this.json, this.error, this.notes = const []});

  /// The config JSON, or null when [error] refuses.
  final String? json;

  /// Plain refusal reason naming the inexpressible feature.
  final String? error;

  /// Non-fatal drops the UI must show before connecting.
  final List<String> notes;

  bool get ok => json != null;
}

ZurvanConfigResult _refuse(String reason) => ZurvanConfigResult(error: reason);

String _unbracket(String host) => host.startsWith('[') && host.endsWith(']')
    ? host.substring(1, host.length - 1)
    : host;

/// Validates a dialMode spec against Zurvan's grammar
/// (dial_mode.rs): `;`-separated entries, each
/// `oob`/`ttl` with an optional `4`/`6` family suffix,
/// then a comma list of steps — `_` passthrough or a byte
/// value (oob 0..255, ttl 1..255). Returns the refusal
/// reason, or null when the spec is expressible verbatim.
String? zurvanDialModeError(String spec) {
  final trimmed = spec.trim();
  if (trimmed.isEmpty) return null;
  final seen = <String>{};
  for (final rawEntry in trimmed.split(';')) {
    final entry = rawEntry.trim();
    if (entry.isEmpty) continue;
    // Entry shape: name[family]:step,step,... — the colon
    // separates the option from its step list.
    final colon = entry.indexOf(':');
    if (colon <= 0) {
      return 'dialMode "$spec" is not a shape the Zurvan core '
          'accepts (expected oob:/ttl: step lists), so Zurvan '
          'refuses this profile instead of dropping the desync.';
    }
    var name = entry.substring(0, colon).trim().toLowerCase();
    var family = '';
    if (name.endsWith('4') || name.endsWith('6')) {
      family = name.substring(name.length - 1);
      name = name.substring(0, name.length - 1);
    }
    if (name != 'oob' && name != 'ttl') {
      return 'dialMode option "$name" is not one the Zurvan '
          'core implements (oob/ttl only), so Zurvan refuses '
          'this profile instead of dropping the desync.';
    }
    if (!seen.add('$name$family')) {
      return 'dialMode repeats the $name$family option, which '
          'the Zurvan core rejects, so Zurvan refuses this '
          'profile instead of guessing.';
    }
    final steps = entry.substring(colon + 1).split(',');
    var anyStep = false;
    for (final rawStep in steps) {
      final step = rawStep.trim();
      if (step.isEmpty) continue;
      anyStep = true;
      if (step == '_') continue;
      final value = int.tryParse(step);
      final min = name == 'ttl' ? 1 : 0;
      if (value == null || value < min || value > 255) {
        return 'dialMode step "$step" is outside the '
            '$min..255 range the Zurvan core accepts, so '
            'Zurvan refuses this profile instead of dropping '
            'the desync.';
      }
    }
    if (!anyStep) {
      return 'dialMode option "$name$family" has no steps, '
          'which the Zurvan core rejects, so Zurvan refuses '
          'this profile instead of guessing.';
    }
  }
  return null;
}

/// Converts [p] to a Zurvan config JSON document: one
/// mixed loopback inbound, the profile as the `proxy`
/// outbound, a `direct` outbound, route final = proxy.
/// DNS rides the TUN's resolver address (172.19.0.2, the
/// reference service shape) into the core, which resolves
/// through the proxy outbound — no direct DNS leak.
ZurvanConfigResult zurvanConfigForProfile(Profile p) {
  final notes = <String>[];
  final address = _unbracket(p.address.trim());
  if (address.isEmpty) {
    return _refuse('This profile has no server address.');
  }
  if (p.port < 1 || p.port > 65535) {
    return _refuse('This profile has an invalid port (${p.port}).');
  }
  if (p.addressMode == 'gateway') {
    return _refuse(
      'This profile dials the network gateway address, which '
      'the Zurvan engine does not substitute — connect it on '
      'the V2Ray engine instead.',
    );
  }
  // Security features Zurvan's schema cannot honour:
  // connecting without them would silently weaken the
  // profile, so they refuse by name.
  if (p.tlsCertPin.trim().isNotEmpty) {
    return _refuse(
      'This profile pins the server certificate; the Zurvan '
      'core has no certificate-pin field, so Zurvan refuses '
      'it instead of connecting unpinned.',
    );
  }
  if (p.pqv.trim().isNotEmpty) {
    return _refuse(
      'This profile requires REALITY post-quantum verification '
      '(pqv); the Zurvan core has no pqv field, so Zurvan '
      'refuses it instead of skipping the verification.',
    );
  }
  if (p.finalMask.trim().isNotEmpty) {
    return _refuse(
      'This profile carries a finalmask; Zurvan\'s finalmask '
      'schema is a different shape Ember does not translate '
      'yet, so Zurvan refuses it instead of dropping the mask.',
    );
  }
  if (p.transportHeaders.trim().isNotEmpty &&
      p.transportHeaders.trim() != '{}') {
    return _refuse(
      'This profile carries extra transport headers; the '
      'Zurvan transports have no header map, so Zurvan '
      'refuses it instead of dropping headers the server may '
      'require.',
    );
  }
  final dialError = zurvanDialModeError(p.dialMode);
  if (dialError != null) return _refuse(dialError);

  final outbound = <String, dynamic>{
    'tag': 'proxy',
    'server': address,
    'server_port': p.port,
    if (p.dialMode.trim().isNotEmpty)
      'sockopt': {'dial_mode': p.dialMode.trim()},
  };

  Map<String, dynamic>? tlsBlock({bool force = false}) {
    final security = p.security.trim().toLowerCase();
    if (!force && security != 'tls' && security != 'reality') return null;
    final tls = <String, dynamic>{
      'enabled': true,
      if (p.sni.trim().isNotEmpty) 'server_name': p.sni.trim(),
      if (p.alpn.trim().isNotEmpty)
        'alpn': [
          for (final a in p.alpn.split(','))
            if (a.trim().isNotEmpty) a.trim(),
        ],
      if (p.fingerprint.trim().isNotEmpty) 'fingerprint': p.fingerprint.trim(),
      if (p.allowInsecure || p.tuicAllowInsecure) 'insecure': true,
      if (p.echConfigList.trim().isNotEmpty) 'ech': true,
    };
    if (p.echConfigList.trim().isNotEmpty) {
      // Build 2262 (scan 17): only the ech flag is
      // carried; the profile's ECH config list itself
      // has no Zurvan field — named, never silent.
      notes.add(
        'The ECH config list (echConfigList) is not carried; '
        'Zurvan enables ECH without the pinned list.',
      );
    }
    if (security == 'reality') {
      if (p.publicKey.trim().isEmpty) {
        return null; // caller refuses via _realityRefusal
      }
      tls['reality'] = {
        'enabled': true,
        'public_key': p.publicKey.trim(),
        if (p.shortId.trim().isNotEmpty) 'short_id': p.shortId.trim(),
      };
      if (p.spiderX.trim().isNotEmpty) {
        notes.add(
          'The REALITY spiderX path is not carried (Zurvan has '
          'no spiderX field); the handshake itself is unchanged.',
        );
      }
    }
    if (p.cipherSuites.trim().isNotEmpty) {
      notes.add(
        'The TLS cipher-suites list is not carried (Zurvan has '
        'no cipher-suites field).',
      );
    }
    if (p.verifyPeerCertByName.trim().isNotEmpty &&
        p.verifyPeerCertByName.trim() != p.sni.trim() &&
        p.verifyPeerCertByName.trim() != address) {
      notes.add(
        'Certificate verification uses the SNI name, not the '
        'profile\'s verifyPeerCertByName (Zurvan has no such '
        'field).',
      );
    }
    return tls;
  }

  String? realityRefusal() {
    if (p.security.trim().toLowerCase() == 'reality' &&
        p.publicKey.trim().isEmpty) {
      return 'This profile asks for REALITY without a public '
          'key, so it can never handshake — on any engine.';
    }
    return null;
  }

  /// Transport block for the stream protocols, or a refusal.
  (Map<String, dynamic>?, String?) transport() {
    final network = p.network.trim().toLowerCase();
    final header = p.headerType.trim().toLowerCase();
    switch (network) {
      case '' || 'tcp':
        if (header == 'http') {
          if (p.tcpHeaderMethod.trim().isNotEmpty &&
              p.tcpHeaderMethod.trim().toUpperCase() != 'GET') {
            notes.add(
              'The TCP header camouflage method is not carried '
              '(Zurvan\'s tcp-http transport sends its own '
              'request line).',
            );
          }
          if (p.tcpHeaderHeaders.trim().isNotEmpty &&
              p.tcpHeaderHeaders.trim() != '{}') {
            notes.add(
              'The TCP header camouflage headers are not carried '
              'beyond Host (Zurvan\'s tcp-http transport has no '
              'header map).',
            );
          }
          return (
            {
              'type': 'tcp-http',
              if (p.path.trim().isNotEmpty) 'path': p.path.trim(),
              if (p.host.trim().isNotEmpty) 'host': p.host.trim(),
            },
            null,
          );
        }
        if (header.isNotEmpty && header != 'none') {
          return (
            null,
            'TCP header camouflage "$header" is not a transport '
                'the Zurvan core implements, so Zurvan refuses '
                'this profile instead of dropping the camouflage.',
          );
        }
        return (null, null);
      case 'ws':
        return (
          {
            'type': 'ws',
            if (p.path.trim().isNotEmpty) 'path': p.path.trim(),
            if (p.host.trim().isNotEmpty) 'host': p.host.trim(),
            if (p.wsEarlyData > 0) ...{
              'max_early_data': p.wsEarlyData,
              'early_data_header': 'Sec-WebSocket-Protocol',
            },
          },
          null,
        );
      case 'httpupgrade':
        return (
          {
            'type': 'http-upgrade',
            if (p.path.trim().isNotEmpty) 'path': p.path.trim(),
            if (p.host.trim().isNotEmpty) 'host': p.host.trim(),
          },
          null,
        );
      case 'grpc':
        if (p.grpcAuthority.trim().isNotEmpty &&
            p.grpcAuthority.trim() != p.sni.trim() &&
            p.grpcAuthority.trim() != p.host.trim()) {
          notes.add(
            'The gRPC authority is not carried (Zurvan\'s grpc '
            'transport has no authority field).',
          );
        }
        return (
          {
            'type': 'grpc',
            if (p.serviceName.trim().isNotEmpty)
              'service_name': p.serviceName.trim(),
          },
          null,
        );
      case 'xhttp':
        final xhttp = <String, dynamic>{
          'type': 'xhttp',
          if (p.path.trim().isNotEmpty) 'path': p.path.trim(),
          if (p.host.trim().isNotEmpty) 'host': p.host.trim(),
          if (p.mode.trim().isNotEmpty) 'mode': p.mode.trim(),
        };
        final extraText = p.xhttpExtra.trim();
        if (extraText.isNotEmpty) {
          Object? decoded;
          try {
            decoded = jsonDecode(extraText);
          } catch (_) {
            decoded = null;
          }
          if (decoded is Map) {
            if (decoded.containsKey('downloadSettings')) {
              return (
                null,
                'This profile\'s XHTTP downloadSettings dial a '
                    'separate endpoint; Ember does not translate '
                    'that shape for Zurvan yet, so Zurvan refuses '
                    'it instead of dialing the wrong endpoint.',
              );
            }
            final xmux = decoded['xmux'];
            if (xmux is Map) {
              const keys = {
                'maxConcurrency': 'max_concurrency',
                'maxConnections': 'max_connections',
                'cMaxReuseTimes': 'c_max_reuse_times',
                'hMaxRequestTimes': 'h_max_request_times',
                'hMaxReusableSecs': 'h_max_reusable_secs',
              };
              final mapped = <String, dynamic>{
                for (final e in keys.entries)
                  if (xmux[e.key] is num) e.value: (xmux[e.key] as num).toInt(),
              };
              if (mapped.isNotEmpty) xhttp['xmux'] = mapped;
            }
            final rest = decoded.keys
                .where((k) => k != 'xmux')
                .map((k) => '$k')
                .toList();
            if (rest.isNotEmpty) {
              notes.add(
                'XHTTP extra settings (${rest.join(', ')}) are '
                'not carried; Zurvan\'s xhttp transport does not '
                'take them in this shape.',
              );
            }
          }
        }
        return (xhttp, null);
      case 'kcp':
        if (header.isNotEmpty && header != 'none') {
          return (
            null,
            'mKCP header camouflage "$header" is not a mask the '
                'Zurvan core implements, so Zurvan refuses this '
                'profile instead of dropping the camouflage.',
          );
        }
        return (
          {
            'type': 'mkcp',
            'mtu': p.kcpMtu > 0 ? p.kcpMtu : 1350,
            'tti_ms': p.kcpTti > 0 ? p.kcpTti : 50,
            'uplink_capacity_mbps': p.kcpUplinkCapacity > 0
                ? p.kcpUplinkCapacity
                : 12,
            'downlink_capacity_mbps': p.kcpDownlinkCapacity > 0
                ? p.kcpDownlinkCapacity
                : 100,
            if (p.path.trim().isNotEmpty) 'seed': p.path.trim(),
          },
          null,
        );
      case 'http':
        return (
          null,
          'The HTTP/2 (h2) transport is not one the Zurvan core '
              'implements (its tcp-http is HTTP/1.1 camouflage, '
              'not h2), so Zurvan refuses this profile.',
        );
      case 'quic':
        return (
          null,
          'The QUIC transport is not one the Zurvan core '
              'implements, so Zurvan refuses this profile.',
        );
      default:
        return (
          null,
          'Transport "${p.network}" is not one the Zurvan core '
              'implements, so Zurvan refuses this profile.',
        );
    }
  }

  /// Shared tail for vless/vmess/trojan: tls + transport.
  String? applyStream() {
    final refusal = realityRefusal();
    if (refusal != null) return refusal;
    final (transportBlock, transportError) = transport();
    if (transportError != null) return transportError;
    final tls = tlsBlock();
    if (tls != null) outbound['tls'] = tls;
    if (transportBlock != null) outbound['transport'] = transportBlock;
    if (p.muxConcurrency > 0) {
      notes.add(
        'Mux concurrency is not carried (Zurvan multiplexes '
        'through its own transport settings).',
      );
    }
    return null;
  }

  switch (p.protocol) {
    case Protocol.vless:
      if (p.uuidOrPassword.trim().isEmpty) {
        return _refuse('This VLESS profile has no UUID.');
      }
      outbound['type'] = 'vless';
      outbound['uuid'] = p.uuidOrPassword.trim();
      if (p.flow.trim().isNotEmpty) outbound['flow'] = p.flow.trim();
      if (p.vlessEncryption.trim().isNotEmpty) {
        outbound['encryption'] = p.vlessEncryption.trim();
      }
      final err = applyStream();
      if (err != null) return _refuse(err);
    case Protocol.vmess:
      if (p.uuidOrPassword.trim().isEmpty) {
        return _refuse('This VMess profile has no UUID.');
      }
      if (p.aid != 0) {
        return _refuse(
          'This VMess profile uses alterId ${p.aid}; the Zurvan '
          'core implements AEAD VMess only (alterId 0), so '
          'Zurvan refuses it instead of failing the handshake.',
        );
      }
      outbound['type'] = 'vmess';
      outbound['uuid'] = p.uuidOrPassword.trim();
      if (p.scy.trim().isNotEmpty) outbound['security'] = p.scy.trim();
      final err = applyStream();
      if (err != null) return _refuse(err);
    case Protocol.trojan:
      if (p.uuidOrPassword.isEmpty) {
        return _refuse('This Trojan profile has no password.');
      }
      outbound['type'] = 'trojan';
      outbound['password'] = p.uuidOrPassword;
      final err = applyStream();
      if (err != null) return _refuse(err);
    case Protocol.shadowsocks:
      if (p.method.trim().isEmpty || p.uuidOrPassword.isEmpty) {
        return _refuse(
          'This Shadowsocks profile is missing its method or '
          'password.',
        );
      }
      if (p.plugin.trim().isNotEmpty) {
        // Build 2262 (scan 18): name the plugin TYPE only —
        // the full plugin string carries its options,
        // including the shadow-tls password, and refusals
        // reach logs/reports.
        final pluginType = p.plugin
            .trim()
            .split(';')
            .first
            .trim()
            .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '');
        return _refuse(
          'This Shadowsocks profile needs the '
          '"${pluginType.isEmpty ? 'unknown' : pluginType}" '
          'plugin; Ember does not chain plugins for Zurvan yet, '
          'so Zurvan refuses it instead of connecting without '
          'the plugin.',
        );
      }
      outbound['type'] = 'shadowsocks';
      outbound['method'] = p.method.trim();
      outbound['password'] = p.uuidOrPassword;
    case Protocol.hysteria2:
      if (p.uuidOrPassword.isEmpty) {
        return _refuse('This Hysteria2 profile has no password.');
      }
      outbound['type'] = 'hysteria2';
      outbound['password'] = p.uuidOrPassword;
      if (p.upMbps > 0) outbound['up_mbps'] = p.upMbps;
      if (p.downMbps > 0) outbound['down_mbps'] = p.downMbps;
      if (p.hyMport.trim().isNotEmpty) {
        outbound['ports'] = p.hyMport.trim();
      }
      final obfs = p.obfs.trim().toLowerCase();
      if (obfs.isNotEmpty) {
        if (obfs != 'salamander' && obfs != 'gecko') {
          return _refuse(
            'Hysteria2 obfs "$obfs" is not one the Zurvan core '
            'implements, so Zurvan refuses this profile instead '
            'of connecting without obfuscation.',
          );
        }
        outbound['obfs'] = {'type': obfs, 'password': p.obfsPassword};
        if (p.geckoMinPacketSize > 0 || p.geckoMaxPacketSize > 0) {
          notes.add(
            'The gecko packet-size range is not carried (Zurvan '
            'has no such fields).',
          );
        }
      }
      if (p.hyCongestion.trim().isNotEmpty) {
        notes.add(
          'The Hysteria2 congestion choice is not carried '
          '(Zurvan has no such field).',
        );
      }
      final tls = tlsBlock(force: true);
      if (tls != null) outbound['tls'] = tls;
    case Protocol.tuic:
      if (p.uuidOrPassword.trim().isEmpty) {
        return _refuse('This TUIC profile has no UUID.');
      }
      outbound['type'] = 'tuic';
      outbound['uuid'] = p.uuidOrPassword.trim();
      // TUIC stores its password in `method` (link_parser).
      outbound['password'] = p.method;
      if (p.congestionControl.trim().isNotEmpty) {
        outbound['congestion_control'] = p.congestionControl.trim();
      }
      final dropped = [
        if (p.udpRelayMode.trim().isNotEmpty) 'udp_relay_mode',
        if (p.zeroRttHandshake) 'zero_rtt_handshake',
        if (p.tuicHeartbeat.trim().isNotEmpty) 'heartbeat',
        if (p.udpOverStream) 'udp_over_stream',
        if (p.disableSni) 'disable_sni',
      ];
      if (dropped.isNotEmpty) {
        notes.add(
          'TUIC extras (${dropped.join(', ')}) are not carried; '
          'Zurvan\'s TUIC outbound does not take them.',
        );
      }
      final tls = tlsBlock(force: true);
      if (tls != null) {
        if (p.alpn.trim().isEmpty) tls['alpn'] = ['h3'];
        outbound['tls'] = tls;
      }
    case Protocol.anytls:
      if (p.uuidOrPassword.isEmpty) {
        return _refuse('This AnyTLS profile has no password.');
      }
      outbound['type'] = 'any-tls';
      outbound['password'] = p.uuidOrPassword;
      final tls = tlsBlock(force: true);
      if (tls != null) outbound['tls'] = tls;
    case Protocol.wireguard:
      if (p.hasAmneziaParams) {
        return _refuse(
          'This WireGuard profile carries AmneziaWG parameters; '
          'the Zurvan core implements plain WireGuard, so '
          'Zurvan refuses it instead of dropping the shaping.',
        );
      }
      if (p.secretKey.trim().isEmpty || p.peerPublicKey.trim().isEmpty) {
        return _refuse(
          'This WireGuard profile is missing its private or '
          'peer public key.',
        );
      }
      if (p.reserved.trim().isNotEmpty) {
        return _refuse(
          'This WireGuard profile carries reserved bytes (WARP '
          'style); the Zurvan core has no reserved field, so '
          'Zurvan refuses it instead of failing the handshake.',
        );
      }
      outbound['type'] = 'wire-guard';
      outbound['private_key'] = p.secretKey.trim();
      outbound['peer_public_key'] = p.peerPublicKey.trim();
      if (p.preSharedKey.trim().isNotEmpty) {
        outbound['pre_shared_key'] = p.preSharedKey.trim();
      }
      final locals = [
        for (final raw in p.localAddress.split(','))
          if (raw.trim().isNotEmpty)
            raw.trim().contains('/')
                ? raw.trim()
                : '${raw.trim()}/${raw.trim().contains(':') ? 128 : 32}',
      ];
      if (locals.isNotEmpty) outbound['local_address'] = locals;
      if (p.mtu > 0) outbound['mtu'] = p.mtu;
      if (p.keepAlive > 0) {
        notes.add(
          'The WireGuard keepalive is not carried (Zurvan has '
          'no such field).',
        );
      }
      if (p.wgFallbackEndpoints.trim().isNotEmpty) {
        notes.add(
          'WireGuard fallback endpoints are not carried; only '
          'the profile endpoint is dialed.',
        );
      }
      // Build 2262 (scan 17): wgAllowedIPs was dropped
      // silently — a split-tunnel profile routed
      // everything through Zurvan with no word. The
      // full-tunnel default pair is the one shape that
      // needs no note.
      final allowed = p.wgAllowedIPs
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet();
      if (allowed.isNotEmpty &&
          !(allowed.length == 2 &&
              allowed.contains('0.0.0.0/0') &&
              allowed.contains('::/0'))) {
        notes.add(
          'The WireGuard allowed IPs (wgAllowedIPs) are not '
          'carried; Zurvan routes all traffic through the '
          'profile instead of the split-tunnel ranges.',
        );
      }
    case Protocol.socks:
      // Build 2262 (scan 17): a SOCKS profile asking for
      // TLS had the security dropped silently, sending
      // its credentials in clear. Zurvan's socks outbound
      // has no TLS block in this schema — refuse by name.
      if (p.security.trim().isNotEmpty &&
          p.security.trim().toLowerCase() != 'none') {
        return _refuse(
          'This SOCKS profile asks for ${p.security.trim()} '
          'security; the Zurvan SOCKS outbound has no TLS '
          'shape Ember can emit, so Zurvan refuses it '
          'instead of dialing in clear.',
        );
      }
      outbound['type'] = 'socks';
      if (p.username.isNotEmpty) outbound['username'] = p.username;
      if (p.uuidOrPassword.isNotEmpty) {
        outbound['password'] = p.uuidOrPassword;
      }
    case Protocol.http:
      outbound['type'] = 'http';
      if (p.username.isNotEmpty) outbound['username'] = p.username;
      if (p.uuidOrPassword.isNotEmpty) {
        outbound['password'] = p.uuidOrPassword;
      }
      final tls = tlsBlock();
      if (tls != null) outbound['tls'] = tls;
    case Protocol.ssh:
      outbound['type'] = 'ssh';
      outbound['user'] = p.sshUser.trim().isNotEmpty
          ? p.sshUser.trim()
          : (p.username.trim().isNotEmpty ? p.username.trim() : 'root');
      if (p.sshPassword.isNotEmpty) outbound['password'] = p.sshPassword;
      if (p.sshPrivateKey.trim().isNotEmpty) {
        outbound['private_key'] = p.sshPrivateKey.trim();
      }
      if (p.sshPrivateKeyPassphrase.isNotEmpty) {
        outbound['private_key_passphrase'] = p.sshPrivateKeyPassphrase;
      }
      if (p.sshHostKeyPin.trim().isNotEmpty) {
        outbound['host_key'] = [p.sshHostKeyPin.trim()];
      }
      if (p.sshPassword.isEmpty && p.sshPrivateKey.trim().isEmpty) {
        return _refuse(
          'This SSH profile has neither a password nor a '
          'private key, so it cannot authenticate.',
        );
      }
    case Protocol.naive:
      outbound['type'] = 'naive';
      if (p.username.isNotEmpty) outbound['username'] = p.username;
      if (p.uuidOrPassword.isNotEmpty) {
        outbound['password'] = p.uuidOrPassword;
      }
      if (p.sni.trim().isNotEmpty) outbound['sni'] = p.sni.trim();
      if (p.allowInsecure) outbound['insecure'] = true;
      if (p.naiveExtraParams.trim().isNotEmpty) {
        notes.add(
          'NaiveProxy extra parameters are not carried; Zurvan '
          'takes the plain shape only.',
        );
      }
    case Protocol.mieru:
      if (p.username.isEmpty || p.uuidOrPassword.isEmpty) {
        return _refuse(
          'This Mieru profile is missing its username or '
          'password.',
        );
      }
      outbound['type'] = 'mieru';
      outbound['username'] = p.username;
      outbound['password'] = p.uuidOrPassword;
    case Protocol.snell:
    case Protocol.tailscale:
    case Protocol.openconnect:
    case Protocol.sudoku:
    case Protocol.trusttunnel:
      return _refuse(
        '${p.protocol.label} is not an outbound the Zurvan core '
        'implements, so Zurvan cannot serve this profile — '
        'connect it on its own engine.',
      );
  }

  final config = <String, dynamic>{
    'log': {'level': 'warn'},
    'dns': {
      'servers': [
        {
          'tag': 'remote',
          'address': 'https://1.1.1.1/dns-query',
          'detour': 'proxy',
        },
      ],
      'final': 'remote',
      'strategy': 'prefer_ipv4',
    },
    'inbounds': [
      {
        'tag': 'mixed-in',
        'type': 'mixed',
        'listen': '127.0.0.1',
        'listen_port': zurvanMixedPort,
        'sniff': true,
      },
    ],
    'outbounds': [
      outbound,
      {'tag': 'direct', 'type': 'direct'},
      {'tag': 'block', 'type': 'block'},
    ],
    'route': {'final': 'proxy'},
  };
  return ZurvanConfigResult(json: jsonEncode(config), notes: notes);
}

/// The refusal reason for [p], or null when Zurvan can
/// serve it. Builds the config (cheap, in-memory only).
String? zurvanProfileRefusal(Profile p) => zurvanConfigForProfile(p).error;
