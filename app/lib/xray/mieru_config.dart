/// The Mieru client's config for one profile (build 2075).
/// sing-box has no Mieru outbound (verified against
/// sing-box 1.14.4 by config check: "unknown outbound type:
/// mieru"), so Mieru rides its own upstream client binary
/// (libmieru.so, MieruCore.kt). The JSON below follows the
/// upstream client-config protobuf schema
/// (pkg/appctl/proto/clientcfg.proto) and was validated
/// against the real v3.39.0 binary during development:
/// `replace config` accepted it, the daemon started, and
/// its SOCKS port opened.
///
/// The management RPC port is pinned high (28964) so it
/// cannot collide with a separately installed Mieru app's
/// default, and the client's self update check is off.

import 'xray_models.dart';

/// The client daemon's local SOCKS5 port (mirrored in
/// Kotlin: MieruCore.PORT).
const mieruListenPort = 20863;

/// The management RPC port written into the config.
const mieruRpcPort = 28964;

/// Plain-language reason this profile cannot be served by
/// the Mieru client, or null when the config can be built.
String? mieruConfigError(Profile p) {
  if (p.protocol != Protocol.mieru) return 'Not a Mieru config.';
  if (p.address.isEmpty) return 'This Mieru config has no server.';
  // Build 2198 (2197 audit, Mieru): the port and
  // transport are judged here — a port outside 1-65535
  // reached `replace config` and failed with the
  // client's own opaque words, and a stored transport
  // that is neither tcp nor udp silently became TCP in
  // the builder below, dialing a protocol the server
  // may not listen on.
  if (p.port < 1 || p.port > 65535) {
    return 'This Mieru config has no valid server port.';
  }
  final transport = p.network.trim().toLowerCase();
  if (transport.isNotEmpty && transport != 'tcp' && transport != 'udp') {
    return 'This Mieru config has transport "${p.network}"; '
        'the client speaks tcp or udp.';
  }
  // Build 2223 (Low A7): whitespace-only is empty.
  if (p.username.trim().isEmpty) {
    return 'This Mieru config has no username.';
  }
  if (p.uuidOrPassword.trim().isEmpty) {
    return 'This Mieru config has no password.';
  }
  return null;
}

/// The Mieru logging level for the app's log-level
/// setting (build 2119, audit F-08): the setting speaks
/// the Xray vocabulary (debug/info/warning/error/none);
/// Mieru wants upper-case names and has no off switch —
/// 'none' maps to its quietest, ERROR. Anything
/// unrecognised keeps the long-standing behaviour, INFO.
/// Mirrors singBoxLogLevel's contract for sing-box.
// Build 2195 (analysis M2, privacy law): capped at WARN
// like the sing-box family — Mieru's INFO/DEBUG log
// records connection destinations, and neither a raised
// app log level nor a detailed-logging window may write
// them to disk. Unknown settings read WARN, not INFO.
String mieruLogLevel(String setting) => switch (setting.trim().toLowerCase()) {
  'error' || 'none' => 'ERROR',
  _ => 'WARN',
};

/// The full client config JSON for [p] (see the file
/// header). The server address goes to domainName when it
/// is not an IP literal (the schema ignores ipAddress when
/// a domain is set, and resolves the domain itself).
/// [logLevel] is the app's log-level setting (build 2119,
/// F-08): the client's log verbosity follows it, mapped by
/// [mieruLogLevel]; the default preserves the hard-coded
/// 'INFO' this builder shipped with up to 2118.
Map<String, dynamic> buildMieruConfig(
  Profile p, {
  String logLevel = 'warning',
}) {
  // Build 2221 (Low A1): ipAddress carries the
  // unbracketed literal; a bracketed stored address
  // rode verbatim and the client could not dial it.
  final address = unbracketedHost(p.address);
  final isIp =
      RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(address) ||
      address.contains(':');
  // Build 2223 (Low A7): ' UDP ' trims before the
  // fold — untrimmed it silently became TCP.
  final transport = p.network.trim().toLowerCase() == 'udp' ? 'UDP' : 'TCP';
  return {
    'profiles': [
      {
        'profileName': 'default',
        'user': {'name': p.username, 'password': p.uuidOrPassword},
        'servers': [
          {
            if (isIp) 'ipAddress': address else 'domainName': address,
            'portBindings': [
              {'port': p.port, 'protocol': transport},
            ],
          },
        ],
        // No 'mtu' key: the Profile model's mtu defaults to
        // 1420 (a WireGuard-shaped default), which is not a
        // Mieru choice the user made — the client keeps its
        // own default instead of inheriting ours.
      },
    ],
    'activeProfile': 'default',
    'rpcPort': mieruRpcPort,
    'socks5Port': mieruListenPort,
    'loggingLevel': mieruLogLevel(logLevel),
    'advancedSettings': {'noCheckUpdate': true},
  };
}
