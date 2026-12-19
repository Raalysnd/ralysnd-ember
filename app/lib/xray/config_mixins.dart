/// Config mixins (build 2043).
///
/// The user's own additions to the final core config, applied at the
/// end of every tunnel-config build — the LxBox "Config Mixins"
/// feature (2026-11-13). A mixin is one JSON object the user types
/// in Settings; it survives subscription refreshes and rebuilds
/// because it lives on [XraySettings.configMixins], not on any
/// profile, and it is merged into the config the builder emits
/// (config_builder.dart) rather than into a profile's outbound.
///
/// The mechanism is the app's own: the tunnel config is a Dart map
/// the builder serialises, so merging a user object into it is the
/// same mechanism, not a new engine — no core change is involved.
///
/// Merge rules, applied by [applyConfigMixins]:
/// - both sides maps → merge recursively (a mixin can add one key
///   deep inside `dns` without touching its siblings);
/// - both sides lists → the mixin's items are APPENDED after the
///   base items (so the api-first routing rule, which must stay
///   first, is never displaced by a mixin rule);
/// - anything else → the mixin's value REPLACES the base value
///   (so `{"log": {"loglevel": "info"}}` turns logging up).
///
/// Safety, enforced wherever a mixin is read or written:
/// - invalid JSON is refused at save time (the dialog stays open
///   and names the error) and skipped silently at build time, so a
///   corrupt store can never break a connect — an old store (no
///   key) reads as "no mixins", exactly the old behaviour;
/// - a mixin that is valid JSON but wrong for the core (a
///   duplicate outbound tag, a bad value) fails the connect the
///   same way a bad profile does — the core refuses the config
///   and the existing error path shows it. Mixins are a power
///   tool, not a guardrail: the text is applied as written.
/// - the delay/speed-test config is deliberately NOT mixed in:
///   it is a throwaway shape for measuring one outbound, and a
///   mixin adding an inbound or outbound there could break
///   Test All. Mixins apply to the tunnel config only.

import 'dart:convert';

/// The result of parsing mixin text: either a JSON object to merge
/// ([mixins], null when the text is empty) or an [error] naming why
/// the text cannot be used. Empty or whitespace-only text is not
/// an error — it means "no mixins".
class ParsedMixins {
  const ParsedMixins({this.mixins, this.error});
  final Map<String, dynamic>? mixins;
  final String? error;
}

/// Parses mixin text. The top level must be one JSON object;
/// anything else (an array, a scalar, malformed JSON) is an error
/// naming the problem, never silently half-applied.
ParsedMixins parseConfigMixins(String raw) {
  if (raw.trim().isEmpty) return const ParsedMixins();
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException catch (e) {
    return ParsedMixins(error: 'Invalid JSON: ${e.message}');
  }
  if (decoded is! Map<String, dynamic>) {
    return const ParsedMixins(
      error: 'Top level must be a JSON object: {"key": ...}',
    );
  }
  return ParsedMixins(mixins: decoded);
}

/// Merges [mixins] into [base] by the rules above and returns
/// [base]. Both maps must be JSON-decoded maps (every nested map
/// a `Map<String, dynamic>`) — the builder deep-copies its config
/// through JSON before calling this, so a literal-built map whose
/// nested maps inferred narrower types can never throw here on
/// assignment.
Map<String, dynamic> applyConfigMixins(
  Map<String, dynamic> base,
  Map<String, dynamic> mixins,
) {
  final normalized = normalizeMixinShapes(mixins) as Map<String, dynamic>;
  for (final entry in normalized.entries) {
    final key = entry.key;
    final mixinValue = entry.value;
    final baseValue = base[key];
    if (baseValue is Map<String, dynamic> &&
        mixinValue is Map<String, dynamic>) {
      applyConfigMixins(baseValue, mixinValue);
    } else if (baseValue is List && mixinValue is List) {
      baseValue.addAll(mixinValue);
    } else {
      base[key] = mixinValue;
    }
  }
  return base;
}

/// The mixin object for stored text, or null when there is none or
/// the stored text is invalid — the build-time gate: an invalid
/// stored value is skipped, never trusted into a config.
Map<String, dynamic>? mixinsFromStoredText(String raw) =>
    parseConfigMixins(raw).mixins;

/// Build 2211: core v26.12.15 removed vnext/servers outbound
/// settings, allowInsecure and geosite:ir. A stored mixin
/// carrying the old shapes is translated at merge time so it
/// cannot reject the whole tunnel config (code 23).
Object? normalizeMixinShapes(Object? value, [String parentKey = '']) {
  if (value is List) {
    return [for (final e in value) normalizeMixinShapes(e, parentKey)];
  }
  if (value is String) {
    return value == 'geosite:ir' &&
            (parentKey == 'domain' || parentKey == 'domains')
        ? 'geosite:category-ir'
        : value;
  }
  if (value is! Map<String, dynamic>) return value;
  final out = <String, dynamic>{};
  for (final e in value.entries) {
    if ((e.key == 'vnext' || (e.key == 'servers' && parentKey == 'settings')) &&
        e.value is List) {
      final list = e.value as List;
      if (list.isNotEmpty && list.first is Map) {
        final first = (list.first as Map).cast<String, dynamic>();
        for (final f in first.entries) {
          if (f.key == 'users' && f.value is List) {
            final users = f.value as List;
            if (users.isNotEmpty && users.first is Map) {
              final u = (users.first as Map).cast<String, dynamic>();
              // vless/vmess user fields flatten; socks/http
              // user/pass keep their names.
              for (final uf in u.entries) {
                out[uf.key] = normalizeMixinShapes(uf.value);
              }
            }
          } else {
            out[f.key] = normalizeMixinShapes(f.value);
          }
        }
      }
      continue;
    }
    if (e.key == 'allowInsecure') {
      if (e.value == true &&
          value['serverName'] is String &&
          value['verifyPeerCertByName'] is! String) {
        out['verifyPeerCertByName'] = value['serverName'];
      }
      continue;
    }
    if (e.key == 'verifyPeerCertByName' && e.value is! String) continue;
    out[e.key] = normalizeMixinShapes(e.value, e.key);
  }
  // 2211 L-2: old transports in a stored mixin.
  final network = out['network'];
  if (network == 'http' ||
      network == 'h2' ||
      network == 'quic' ||
      out.containsKey('httpSettings') ||
      out.containsKey('quicSettings')) {
    if (network == 'http' || network == 'h2' || network == 'quic') {
      out['network'] = 'xhttp';
    }
    final rawHttp = out.remove('httpSettings');
    final rawQuic = out.remove('quicSettings');
    final rawOld = rawHttp is Map<String, dynamic> ? rawHttp : rawQuic;
    final old = rawOld is Map<String, dynamic> ? rawOld : null;
    final existing = out['xhttpSettings'];
    out['xhttpSettings'] = {
      'path': old?['path'] is String ? old!['path'] : '/',
      'mode': 'stream-one',
      if (old?['host'] is String) 'host': old!['host'],
      if (old?['host'] is List && (old!['host'] as List).isNotEmpty)
        'host': (old['host'] as List).first.toString(),
      if (old?['headers'] is Map) 'headers': old!['headers'],
      if (existing is Map<String, dynamic>) ...existing,
    };
  }
  final mux =
      out.containsKey('settings') &&
          (out['protocol'] == 'vless' || out['protocol'] == 'vmess')
      ? out.remove('mux')
      : null;
  if (mux is Map && mux['enabled'] == true) {
    final settings = out['settings'];
    if (settings is Map<String, dynamic> &&
        !settings.containsKey('multiplex')) {
      settings['multiplex'] = {
        if (mux['concurrency'] is num)
          'concurrency': (mux['concurrency'] as num).toInt(),
      };
    }
  }
  final settingsMap = out['settings'];
  if (settingsMap is Map<String, dynamic>) {
    final mp = settingsMap['multiplex'];
    if (mp is Map && mp['enabled'] == false) {
      settingsMap.remove('multiplex');
    }
  }
  final tcp = out['tcpSettings'];
  if (tcp is Map<String, dynamic>) {
    final header = tcp['header'];
    if (header is Map && header['type'] != 'http' && header['type'] != 'none') {
      out.remove('tcpSettings');
    }
  }
  // Build 2212 (rescan 2211 M2): kcpSettings.header /
  // congestion / read+writeBufferSize were removed from
  // core v26.12.15 (silently ignored there — the header
  // camouflage never applied). A stored mixin carrying
  // the old shape is translated to the live finalmask
  // mkcp-legacy mask, like the builder now emits.
  final kcp = out['kcpSettings'];
  if (kcp is Map<String, dynamic>) {
    final header = kcp.remove('header');
    kcp.remove('congestion');
    kcp.remove('readBufferSize');
    kcp.remove('writeBufferSize');
    final rawType = header is Map ? '${header['type'] ?? ''}' : '';
    final kcpHeader = switch (rawType.trim().toLowerCase()) {
      'srtp' ||
      'utp' ||
      'dtls' ||
      'wireguard' ||
      'dns' => rawType.trim().toLowerCase(),
      'wechat-video' || 'wechat' => 'wechat',
      _ => '',
    };
    if (kcpHeader.isNotEmpty) {
      final fm = out['finalmask'];
      final fmMap = fm is Map<String, dynamic> ? fm : <String, dynamic>{};
      final udp = fmMap['udp'];
      final udpList = udp is List ? udp : <dynamic>[];
      if (!udpList.any((m) => m is Map && m['type'] == 'mkcp-legacy')) {
        fmMap['udp'] = [
          {
            'type': 'mkcp-legacy',
            'settings': {'header': kcpHeader},
          },
          ...udpList,
        ];
      }
      out['finalmask'] = fmMap;
    }
  }
  return out;
}
