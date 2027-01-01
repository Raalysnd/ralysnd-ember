/// Parses share links and subscription bodies (port of the Ralysnd
/// client's Kotlin LinkParser, extended with hysteria2 / wireguard /
/// tuic links and the kcp / quic transports).

import 'dart:convert';

import 'clash_import.dart';
import 'json_import_2245.dart';
import 'tls_cert_pin.dart';
import 'vless_encryption.dart';
import 'profile_validation.dart';
import 'trusttunnel_link.dart';
import 'xray_models.dart';

int _counter = 0;

/// The first JSON object of a list value, or null.
Map<String, dynamic>? _firstMap(dynamic list) {
  if (list is List && list.isNotEmpty && list.first is Map) {
    return (list.first as Map).cast<String, dynamic>();
  }
  return null;
}

String newProfileId() =>
    'p${DateTime.now().millisecondsSinceEpoch}-${_counter++}';

/// Base64 in any flavour the wild uses; null when it will not decode.
String? b64decode(String text) {
  var s = text.trim().replaceAll(RegExp(r'\s+'), '');
  s = s.replaceAll('-', '+').replaceAll('_', '/');
  while (s.length % 4 != 0) {
    s += '=';
  }
  try {
    return utf8.decode(base64.decode(s));
  } catch (_) {
    return null;
  }
}

/// The name a profile parsed without one is stored under:
/// the positional form (protocol label + position). Build
/// 2103 (diagnosis N2): builds ≤2102 returned the server
/// ADDRESS here whenever one existed, and that value was
/// then a real stored name — it persisted, rode share
/// links as their fragment, and re-derived identically on
/// every refresh, which is why the owner's remark-less
/// configs read as named by their server address. A
/// genuinely nameless profile's stored name is positional
/// now; the address identifies the row at render time
/// only (Profile.displayName), never in the stored field.
String _fallbackName(Profile p, int position) {
  if (p.name.isNotEmpty) return p.name;
  return '${p.protocol.label} ${position + 1}';
}

/// Every parseable link in [text], in order; unparseable lines skipped.
List<Profile> parseLinks(String text) => parseLinksDetailed(text).profiles;

/// Build 2095 (V2Ray journey audit #8): [parseLinks] plus the
/// lines it could not read, so an import can tell the user
/// what was skipped instead of dropping it silently.
///
/// Build 2098 (verification, iteration 2): [skippedRaw]
/// carries the same lines UNtrimmed. The body fall-through
/// in the importer re-parses the skipped lines as one
/// document, and for an indented document (a block-style
/// Clash YAML) the per-line trim destroys the structure
/// before that parse ever sees it — the trimmed join reads
/// as stray keys, not as a document. [skipped] stays
/// trimmed: it is the accounting/reporting form.
/// Build 2205 (scan 82): how many of [profiles] arrived
/// with TLS verification disabled by the link/document
/// itself (allowInsecure / skip-cert-verify). Import
/// surfaces must warn with this count instead of enabling
/// it silently; the flag itself is still honoured (a
/// self-signed origin cannot connect otherwise).
int allowInsecureCountOf(List<Profile> profiles) =>
    profiles.where((p) => p.allowInsecure || p.tuicAllowInsecure).length;

/// The one-line import warning for [count] insecure
/// profiles, or null when there are none (scan 82).
String? allowInsecureImportWarning(int count) => count <= 0
    ? null
    : '$count imported config(s) disable TLS certificate '
          'verification (allowInsecure) — anyone on the '
          'path could impersonate those servers.';

({
  List<Profile> profiles,
  List<String> skipped,
  List<String> skippedRaw,
  int insecureCount,
})
parseLinksDetailed(String text) {
  final out = <Profile>[];
  final skipped = <String>[];
  final skippedRaw = <String>[];
  for (final rawPart in text.split(RegExp(r'[\r\n]'))) {
    final part = rawPart.trim();
    if (part.isEmpty) continue;
    // Build 2101 (settings-dns-2099-diagnosis.md, S4/I2): the
    // per-line parse is fault-isolated — one line whose parser
    // throws must count as skipped and let the batch continue,
    // not abort the whole link stage after the lines before it
    // were already added (the owner's "a few added, the rest
    // not" with the sheet stuck busy and no error shown).
    Profile? profile;
    try {
      profile = parseLink(part);
    } catch (_) {
      profile = null;
    }
    if (profile != null) {
      out.add(profile);
    } else {
      skipped.add(part);
      skippedRaw.add(rawPart);
    }
  }
  for (var i = 0; i < out.length; i++) {
    out[i].name = _fallbackName(out[i], i);
  }
  // Build 2095 (fourth-pass audit 4.1/2.1/1.1): every
  // link-route profile passes the import-boundary
  // validation module, and one paste may not grow the
  // store without bound — past the cap the excess lines
  // count as skipped, like unparseable ones.
  // Build 2101 (S4/I2): the sanitize pass is fault-isolated
  // per profile for the same reason — a sanitizer edge on one
  // profile drops THAT profile into the skipped accounting
  // (by name, like the cap excess below), never the batch.
  final sanitized = <Profile>[];
  for (final profile in out) {
    try {
      sanitizeImportedProfile(profile);
      sanitized.add(profile);
    } catch (_) {
      skipped.add(profile.name);
      skippedRaw.add(profile.name);
    }
  }
  out
    ..clear()
    ..addAll(sanitized);
  // Build 2103 (verification iteration 1, L3): the
  // positional fallback runs once more AFTER sanitizing —
  // a remark made only of characters the sanitizer strips
  // (zero-width / control) survived the pre-sanitize
  // fallback as a non-empty name and was then emptied,
  // birthing a blank-named profile. Only empty names are
  // touched; positions are the batch indexes, as above.
  for (var i = 0; i < out.length; i++) {
    if (out[i].name.isEmpty) out[i].name = _fallbackName(out[i], i);
  }
  if (out.length > kMaxImportedProfiles) {
    // The excess profiles' names stand in for their lines
    // in BOTH lists, keeping the two lists index-aligned.
    final excess = out.skip(kMaxImportedProfiles).map((p) => p.name).toList();
    skipped.addAll(excess);
    skippedRaw.addAll(excess);
    out.removeRange(kMaxImportedProfiles, out.length);
  }
  return (
    profiles: out,
    skipped: skipped,
    skippedRaw: skippedRaw,
    insecureCount: allowInsecureCountOf(out),
  );
}

Profile? parseLink(String rawLink) {
  final parsed = _parseLinkRaw(rawLink);
  // Build 2227 (Low A1): host plausibility on
  // EVERY link route — VMess/SSH (and trojan/
  // hy2/tuic/…) imported 'bad..example',
  // 'host_name', '010.0.0.1' and dead IPv6 shapes
  // as endpoints that can never dial; only the WG
  // route checked. The URI zone form decodes
  // first (A6). Tailscale carries no address.
  if (parsed != null && parsed.address.trim().isNotEmpty) {
    parsed.address = normalizeZoneHost(parsed.address.trim());
    if (!wgEndpointHostPlausible(unbracketedHost(parsed.address))) {
      return null;
    }
  }
  // Build 2095 (fourth-pass audit 4.1/2.1): the boundary
  // validation lives HERE, at the single-link choke
  // point, so every route that parses one link — paste,
  // scan, deep link, share — gets the same repairs as
  // the bulk paths.
  return parsed == null ? null : sanitizeImportedProfile(parsed);
}

Profile? _parseLinkRaw(String rawLink) {
  var link = rawLink.trim();
  // Build 2217 (Low A1): the scheme folds case —
  // VLESS:// / Trojan:// links (panels and QR generators
  // emit them) matched no branch and imported as
  // nothing. Only the scheme folds; userinfo, host and
  // query keep their exact text.
  final schemeEnd = link.indexOf('://');
  if (schemeEnd > 0) {
    link =
        '${link.substring(0, schemeEnd).toLowerCase()}'
        '${link.substring(schemeEnd)}';
  }
  if (link.startsWith('vless://')) return _vless(link);
  if (link.startsWith('vmess://')) return _vmess(link);
  if (link.startsWith('trojan://')) return _trojan(link);
  if (link.startsWith('ss://')) return _shadowsocks(link);
  if (link.startsWith('hysteria2://') || link.startsWith('hy2://')) {
    return _hysteria2(link);
  }
  if (link.startsWith('wireguard://') || link.startsWith('wg://')) {
    return _wireguard(link);
  }
  if (link.startsWith('tuic://')) return _tuic(link);
  // The sidecar protocols (build 2075): naive+https is the
  // NaiveProxy project's own link form; snell and mieru
  // links follow the same authority shape.
  if (link.startsWith('naive+https://') || link.startsWith('naive://')) {
    return _naive(link);
  }
  if (link.startsWith('snell://')) return _snell(link);
  if (link.startsWith('mieru://')) return _mieruLink(link);
  if (link.startsWith('tailscale://')) return _tailscale(link);
  if (link.startsWith('openconnect://')) return _openconnect(link);
  if (link.startsWith('sudoku://')) return _sudoku(link);
  // TrustTunnel (2026-12-13): tt:// — the official
  // tt://?<base64url TLV> deep link and the Throne/husi
  // tt://user:pass@host:port form; _trustTunnel tells
  // them apart by the empty authority of the deep link.
  if (link.startsWith('tt://')) return _trustTunnel(link);
  // Build 2147 (feature #6): ssh://user:password@host:port#name
  // — the sing-box sidecar's ssh outbound, behind the
  // sidecarSshEnabled settings gate at connect time.
  if (link.startsWith('ssh://')) return _ssh(link);
  if (link.startsWith('anytls://')) return _anytls(link);
  // Build 2224 (Low A2): socks5h:// (remote-DNS
  // spelling panels emit) is the same SOCKS profile.
  if (link.startsWith('socks://') ||
      link.startsWith('socks5://') ||
      link.startsWith('socks5h://')) {
    return _socks(link);
  }
  if (link.startsWith('http://') || link.startsWith('https://')) {
    // Build 2097 (post-2096 audit C-L8): a subscription
    // URL is not an HTTP proxy link. A URL carrying a path
    // beyond the root or a query string is a subscription
    // endpoint (host:port/path?token=…) — parsing it as a
    // proxy discarded the path and added a dead "proxy"
    // pointing at the subscription host. Proxy links are
    // bare authority URLs (optionally user:pass@host:port,
    // optional #name); anything else returns null here and
    // the caller's subscription handling owns it.
    final uri = Uri.tryParse(link);
    // Build 2210: a bare-authority http proxy link whose
    // ONLY query parameter is dialMode (the patched
    // core's exact-text field, written by profile_codec)
    // is a proxy link, not a subscription endpoint — the
    // 2097 refusal below would drop every Decoy222 http
    // profile on import/refresh. Any other query (a
    // token, a path) still reads as a subscription URL.
    // Build 2215 (Medium 2): fm rides beside dialMode.
    // Build 2221 (Medium A-M1): the TLS-hop query
    // profile_codec writes (security/sni/…) is a proxy
    // link too — refusing it dropped every exported
    // UR HTTPS profile on re-import.
    final dialModeOnlyQuery =
        uri != null &&
        uri.hasQuery &&
        _queryParams(uri.query).keys.every(
          (k) => const {
            'dialMode',
            'fm',
            'security',
            'sni',
            'alpn',
            'fp',
            'ech',
            'pinnedPeerCertSha256',
            'allowInsecure',
            'vcn',
            // Build 2222 (Low A1): cs + the transport
            // set profile_codec now writes.
            'cs',
            // Build 2223 (Low A6): canonical alias
            // spellings are proxy-link parameters too.
            'echConfigList',
            'cipherSuites',
            'dial-mode',
            'finalMask',
            'final-mask',
            'type',
            'host',
            'path',
            'serviceName',
            'headers',
            'mode',
            // Build 2224 (Low A1): alias-folded keys
            // _queryParams now writes beside the
            // canonical spellings.
            'peer',
            'custom_sni',
            'server_name',
            // Build 2225 (Low A7): servername /
            // serverName and the REALITY long names
            // are proxy-link parameters too.
            'servername',
            'serverName',
            'publicKey',
            'shortId',
            'pbk',
            'sid',
            'fingerprint',
            'insecure',
            'allow_insecure',
            'net',
          }.contains(k),
        );
    if (uri != null &&
        ((uri.path.isNotEmpty && uri.path != '/') ||
            (uri.hasQuery && !dialModeOnlyQuery))) {
      return null;
    }
    return _http(link);
  }
  return null;
}

/// Build 2262 (scan 11): the import cap applies to EVERY
/// subscription route. The link route capped in
/// [parseLinksDetailed] and the SIP008/sing-box/Clash
/// importers cap internally, but the Xray-JSON route
/// returned unbounded — one document could grow the
/// store without limit. Applied at every
/// [parseSubscription] return so no route can bypass it.
List<Profile> _cappedImported(List<Profile> profiles) =>
    profiles.length <= kMaxImportedProfiles
    ? profiles
    : profiles.sublist(0, kMaxImportedProfiles);

/// Parses a full subscription body (raw, base64 or a config-JSON array).
/// [skipClash] (build 2098, post-2097 audit L9): the caller
/// already ran the Clash importer over this exact text and
/// it yielded nothing — do not run the same full parse again
/// on the fall-through.
List<Profile> parseSubscription(String body, {bool skipClash = false}) {
  // The subscription may be a JSON config array, a raw link list, or
  // either of those base64-encoded.
  for (final variant in [body, if (b64decode(body) != null) b64decode(body)!]) {
    // Build 2245 (feature 8): SIP008 + sing-box JSON —
    // beside the Xray-JSON route below. A document of
    // either shape with no readable node falls through
    // (empty result), exactly like a Clash document that
    // yields nothing.
    final asJson2245 = parseSip008OrSingBox(variant, newProfileId);
    if (asJson2245 != null && asJson2245.profiles.isNotEmpty) {
      final out = asJson2245.profiles.map(sanitizeImportedProfile).toList();
      for (var i = 0; i < out.length; i++) {
        out[i].name = _fallbackName(out[i], i);
      }
      return _cappedImported(out);
    }
    final asConfig = _parseConfigJson(variant);
    if (asConfig != null) {
      // Build 2103 (diagnosis N1; ordering per verification
      // iteration 1, L3): sanitize FIRST, then the
      // positional fallback — a remarks/tag made only of
      // characters the sanitizer strips would otherwise
      // survive the fallback as a non-empty name and be
      // emptied afterwards, birthing the blank title over
      // the address subtitle N1 exists to eliminate.
      final out = asConfig.map(sanitizeImportedProfile).toList();
      for (var i = 0; i < out.length; i++) {
        out[i].name = _fallbackName(out[i], i);
      }
      return _cappedImported(out);
    }
    // Clash YAML documents (build 2075, feature item 21):
    // a `proxies:` body is not a link list — route it to the
    // Clash importer before the link scan finds nothing.
    if (!skipClash && looksLikeClashYaml(variant)) {
      final clash = parseClashYaml(variant, newProfileId);
      if (clash.profiles.isNotEmpty) return _cappedImported(clash.profiles);
    }
    final links = parseLinks(variant);
    if (links.isNotEmpty) return _cappedImported(links);
    // A fully-encoded body that itself decoded to more base64: one
    // more level, no deeper.
    final inner = b64decode(variant);
    if (inner != null && inner != variant) {
      final links2 = parseLinks(inner);
      if (links2.isNotEmpty) return _cappedImported(links2);
    }
  }
  return const [];
}

/// Xray JSON config exports (an object with outbounds, or an array of
/// such objects): the first proxy outbound of each becomes a profile.
List<Profile>? _parseConfigJson(String body) {
  final trimmed = body.trim();
  if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) return null;
  try {
    final dynamic doc = jsonDecode(trimmed);
    final docs = doc is List ? doc : [doc];
    // Build 2198 (2197 audit, narrow Mieru coverage): the
    // upstream Mieru client exchanges full config JSON
    // ({profiles:[{user,servers:[{ipAddress/domainName,
    // portBindings}]}]}), not links — a pasted client
    // config imports as one profile per server binding
    // instead of the generic format failure.
    if (doc is Map<String, dynamic> && doc['profiles'] is List) {
      final mieru = _mieruConfigProfiles(doc);
      if (mieru.isNotEmpty) return mieru;
    }
    final out = <Profile>[];
    for (final d in docs) {
      if (d is! Map<String, dynamic>) continue;
      // Build 2095 (fourth-pass audit 1.3): per-entry —
      // one mis-typed outbound ("port": "443") skips that
      // entry instead of aborting the whole document
      // behind the generic format message.
      try {
        final profile = _outboundToProfile(d);
        if (profile != null) out.add(profile);
      } catch (_) {
        continue;
      }
    }
    // Build 2103 (diagnosis N1): a profile this route
    // could not name (no remarks, no outbound tag) gets
    // the positional name from parseSubscription, applied
    // after sanitizing (verification iteration 1, L3) —
    // never '' (a blank title over the address subtitle
    // is how the owner's panel configs read as "named by
    // their address").
    return out.isEmpty ? null : out;
  } catch (_) {
    return null;
  }
}

/// Mieru client-config JSON → profiles (build 2198; see
/// the call site). Malformed entries skip themselves.
List<Profile> _mieruConfigProfiles(Map<String, dynamic> doc) {
  final out = <Profile>[];
  final profiles = doc['profiles'];
  if (profiles is! List) return out;
  for (final raw in profiles) {
    if (raw is! Map) continue;
    final entry = raw.cast<String, dynamic>();
    final user = (entry['user'] as Map?)?.cast<String, dynamic>() ?? {};
    final username = user['name']?.toString() ?? '';
    final password = user['password']?.toString() ?? '';
    // Build 2223 (rescan 2222 Low A7): whitespace-
    // only credentials are no credentials — they
    // imported a profile that could never auth.
    // Real edge spaces stay verbatim.
    if (username.trim().isEmpty || password.trim().isEmpty) continue;
    final servers = entry['servers'];
    if (servers is! List) continue;
    for (final rawServer in servers) {
      if (rawServer is! Map) continue;
      final server = rawServer.cast<String, dynamic>();
      // Build 2221 (rescan 2220 Low A5): an EMPTY
      // domainName hid a real ipAddress ('' is not
      // null, so ?? never fell through) and the server
      // was skipped whole.
      // Build 2222 (rescan 2221 Low A4): a WHITESPACE
      // domainName hid the ipAddress the same way the
      // empty one did (2221 A5) — trim before the
      // fallback, and trim the address itself.
      final domain = (server['domainName']?.toString() ?? '').trim();
      final ip = (server['ipAddress']?.toString() ?? '').trim();
      // Build 2226 (Low A9): an INVALID domainName
      // (slash/space) masked a valid ipAddress —
      // the first VALID spelling wins.
      // Build 2227 (Low A1): plausibility, not
      // just slash/space — 'bad..example' as
      // domainName masked a valid ipAddress.
      bool hostOk(String v) =>
          v.isNotEmpty && wgEndpointHostPlausible(unbracketedHost(v));
      final address = hostOk(domain) ? domain : ip;
      if (!hostOk(address)) continue;
      final bindings = server['portBindings'];
      final bindingList = bindings is List && bindings.isNotEmpty
          ? bindings
          : const [
              {'port': 443, 'protocol': 'TCP'},
            ];
      for (final rawBinding in bindingList) {
        if (rawBinding is! Map) continue;
        final binding = rawBinding.cast<String, dynamic>();
        // Build 2224 (Low A4): a portRange binding
        // ("1000-2000") dials its first port, like
        // the Clash port-range route; an SCTP or
        // explicitly-empty protocol is not TCP —
        // the binding is refused, never silently
        // re-shaped (Mieru speaks TCP/UDP only).
        // Build 2225 (Low A3 + A5): absent port
        // defaults 443 like the no-bindings shape;
        // a PRESENT invalid port or portRange
        // (end out of range / before start /
        // unparsable) refuses the binding.
        final range = binding['portRange']?.toString().trim() ?? '';
        int port;
        if (range.isNotEmpty) {
          final parsed = _parsePortRange(range);
          if (parsed == null) continue;
          port = parsed;
        } else if (binding['port'] == null) {
          port = 443;
        } else {
          final parsed = _jsonPortStrict(binding['port']);
          if (parsed == null) continue;
          port = parsed;
        }
        // Build 2226 (Low A9): transport spellings
        // fall back — an SCTP protocol beside a
        // valid transport=tcp imports TCP; SCTP
        // alone still refuses (Mieru is TCP/UDP).
        final spellings =
            [binding['protocol'], binding['transport'], binding['network']]
                .map((v) => (v?.toString() ?? '').trim().toLowerCase())
                .where((v) => v.isNotEmpty)
                .toList();
        final validTransport = spellings.where((t) => t == 'tcp' || t == 'udp');
        final anySpellingPresent = [
          binding['protocol'],
          binding['transport'],
          binding['network'],
        ].any((v) => v != null);
        if (anySpellingPresent && validTransport.isEmpty) continue;
        final p = Profile(
          id: newProfileId(),
          protocol: Protocol.mieru,
          name: entry['profileName']?.toString() ?? '',
          address: address,
          port: port,
          username: username,
          uuidOrPassword: password,
        );
        // Build 2223 (Low A7): ' UDP ' trimmed —
        // untrimmed it read as neither and silently
        // became TCP.
        if (validTransport.isNotEmpty) p.network = validTransport.first;
        out.add(p);
      }
    }
  }
  return out;
}

/// Build 2225 (Low A3): a PRESENT JSON port,
/// strictly — an integral 1–65535 or null. Absent
/// is the caller's default; present-but-invalid
/// (abc / 0 / 99999 / negative / 443.5) refuses,
/// exactly like a malformed link port.
int? _jsonPortStrict(Object? v) {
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

/// Build 2226 (Low A6): alias fallback validity —
/// an INVALID canonical (pbk/sid/pin) must not mask
/// a valid alias spelling.
bool _validRealityPublicKey(String v) {
  final key = v.trim();
  if (key.isEmpty) return false;
  try {
    return base64Url.decode(base64Url.normalize(key)).length == 32;
  } catch (_) {
    return false;
  }
}

bool _validRealityShortId(String v) =>
    RegExp(r'^(?:[0-9a-fA-F]{2}){1,8}$').hasMatch(v.trim());

/// First trimmed non-empty string among [values].
String _firstTrimmed(List<Object?> values) {
  for (final v in values) {
    if (v is String && v.trim().isNotEmpty) return v.trim();
  }
  return '';
}

/// First VALID trimmed value; if none is valid the
/// first non-empty rides (stored for the editor,
/// exactly as an invalid canonical did before).
String _firstValid(List<Object?> values, bool Function(String) valid) {
  var first = '';
  for (final v in values) {
    if (v is String && v.trim().isNotEmpty) {
      if (first.isEmpty) first = v.trim();
      if (valid(v.trim())) return v.trim();
    }
  }
  return first;
}

/// Build 2225 (Low A5): a Mieru portRange's first
/// port, with BOTH ends validated — '1000-99999',
/// '2000-1000' and '1000-abc' dialled 1000 before.
int? _parsePortRange(String range) {
  final parts = range.split(RegExp(r'[-:]'));
  if (parts.length > 2) return null;
  final first = int.tryParse(parts.first.trim());
  if (first == null || first < 1 || first > 65535) return null;
  if (parts.length == 2) {
    final end = int.tryParse(parts[1].trim());
    if (end == null || end < first || end > 65535) return null;
  }
  return first;
}

/// Build 2103 (diagnosis N1): the per-config display name
/// a panel JSON document carries — its top-level `remarks`
/// field — is read here, over the outbound-tag name the
/// inner parse captured. Until 2102 NOTHING in the app
/// read `remarks`, so every profile born on this route
/// had name '' and showed as a blank title over its
/// address subtitle — the owner's "configs are named by
/// their server address", unhealable by refresh because
/// every refresh re-parsed through the same route.
Profile? _outboundToProfile(Map<String, dynamic> config) {
  final profile = _profileFromOutbounds(config);
  if (profile == null) return null;
  // Build 2226 (Low A8): a padded JSON address
  // trims instead of refusing the whole profile.
  profile.address = normalizeZoneHost(profile.address.trim());
  // Build 2225 (Low A3): a slash/space address is
  // not a host on any JSON outbound route.
  // Build 2227 (Low A1): full host plausibility,
  // like every other route.
  if (profile.address.isEmpty ||
      !wgEndpointHostPlausible(unbracketedHost(profile.address))) {
    return null;
  }
  final remarks = config['remarks'];
  if (remarks is String && remarks.trim().isNotEmpty) {
    profile.name = remarks.trim();
  }
  return profile;
}

/// Build 2222 (Low A3): a WireGuard JSON peer
/// endpoint as (host, port), or null when malformed
/// (empty, unclosed bracket, an explicit port that
/// is not 1–65535, a stray tail). No port defaults
/// to 51820 — '[2001:db8::1]', a bare IPv6 and a
/// bare hostname alike (2221 A4).
(String, int)? _wgJsonEndpoint(String endpoint) {
  bool validPort(int? v) => v != null && v >= 1 && v <= 65535;
  // Build 2226 (Low A5): ONE host validator — the
  // duplicate here drifted from the link route's.
  bool plausibleHost(String host) => wgEndpointHostPlausible(host);
  if (endpoint.isEmpty) return null;
  if (endpoint.startsWith('[')) {
    final close = endpoint.indexOf(']');
    if (close <= 1) return null;
    final host = normalizeZoneHost(
      unbracketedHost(endpoint.substring(1, close)),
    );
    if (!plausibleHost(host)) return null;
    final tail = endpoint.substring(close + 1);
    if (tail.isEmpty) return (host, 51820);
    if (!tail.startsWith(':')) return null;
    final port = int.tryParse(tail.substring(1));
    return validPort(port) ? (host, port!) : null;
  }
  if (':'.allMatches(endpoint).length > 1) {
    final host = normalizeZoneHost(endpoint);
    return plausibleHost(host) ? (host, 51820) : null;
  }
  final colon = endpoint.lastIndexOf(':');
  if (colon < 0) {
    return plausibleHost(endpoint) ? (endpoint, 51820) : null;
  }
  if (colon == 0) return null;
  final host = normalizeZoneHost(endpoint.substring(0, colon));
  final port = int.tryParse(endpoint.substring(colon + 1));
  return validPort(port) && plausibleHost(host) ? (host, port!) : null;
}

Profile? _profileFromOutbounds(Map<String, dynamic> config) {
  final outbounds = config['outbounds'];
  if (outbounds is! List) return null;
  for (final o in outbounds) {
    if (o is! Map<String, dynamic>) continue;
    // Build 2220 (rescan 2219 Low A3): protocol case
    // folds like network/security below — "VLESS" /
    // "Shadowsocks" imported zero profiles.
    final protocol = (o['protocol'] as String?)?.trim().toLowerCase();
    final settings = (o['settings'] as Map?)?.cast<String, dynamic>() ?? {};
    final stream = (o['streamSettings'] as Map?)?.cast<String, dynamic>() ?? {};
    Profile base(Protocol p) {
      final profile = Profile(id: newProfileId(), protocol: p);
      // Build 2103 (diagnosis N1): the producing outbound's
      // tag is the profile's name of second resort — the
      // wrapper above overrides it with the config's
      // `remarks` when the document carries one, and
      // parseSubscription applies the positional fallback
      // when neither exists.
      final tag = o['tag'];
      if (tag is String && tag.trim().isNotEmpty) {
        profile.name = tag.trim();
      }
      // Build 2216 (rescan 2215 Low A4): case variants
      // fold — "WS"/"Tcp"/"TLS"/"Reality" bypassed every
      // stream-block guard below (the blocks key on the
      // lowercase names) and stored verbatim, so the
      // builder dialled a transport it does not know.
      profile.network = (stream['network'] as String? ?? 'tcp')
          .trim()
          .toLowerCase();
      profile.security = (stream['security'] as String? ?? '')
          .trim()
          .toLowerCase();
      // Build 2210: streamSettings.sockopt.dialMode, exact
      // text (Decoy222.<domain> / oob.0 / ttl.10) — every
      // outbound shape this route builds (vless/vmess/
      // trojan/ss/socks/http/wireguard/hysteria) read it
      // as absent before, so a config-JSON import silently
      // lost the dial shaping its source carried. A
      // non-string value reads as absent, never a throw.
      final multiplex = settings['multiplex'];
      if (multiplex is Map && (protocol == 'vless' || protocol == 'vmess')) {
        if (multiplex['enabled'] == false) {
          profile.muxOverride = 'off';
        } else {
          profile.muxOverride = 'on';
          final c = multiplex['concurrency'];
          if (c is num && c > 0)
            profile.muxConcurrency = c.toInt().clamp(1, 16);
        }
      }
      final sockopt = (stream['sockopt'] as Map?)?.cast<String, dynamic>();
      // Build 2227 (Low A2): invalid canonical
      // falls back to a valid alias (JSON route).
      final rawDialMode = _firstValid([
        sockopt?['dialMode'],
        sockopt?['dial-mode'],
        stream['dialMode'],
        stream['dial-mode'],
      ], isValidDialModeShape);
      if (rawDialMode.isNotEmpty) profile.dialMode = rawDialMode;
      // Build 2215 (rescan 2214 A1): every stream block
      // applies only on its own network/security — the
      // 2214 kcp/tcp guard extended to ws/httpupgrade/
      // http/xhttp/grpc and tls/reality. A stray block
      // (a ws config carrying grpcSettings, a reality
      // config carrying tlsSettings) clobbered path/
      // host/serviceName/sni/fingerprint whole.
      final tls = (stream['tlsSettings'] as Map?)?.cast<String, dynamic>();
      if (tls != null && profile.security == 'tls') {
        // Build 2226 (Low A7/A8): serverName
        // spellings + padded values trim.
        profile.sni = _firstValid([
          tls['serverName'],
          tls['servername'],
          tls['server-name'],
          tls['sni'],
          tls['peer'],
        ], isPlausibleSniHost);
        profile.alpn = (tls['alpn'] as List?)?.join(',') ?? '';
        // Build 2149 (diagnosis D3): a raw JSON's own
        // allowInsecure is honoured like a link's.
        // Build 2227 (Low A2): insecure spellings —
        // an invalid canonical ('banana') must not
        // mask a valid alias beside it.
        final insecureSpellings = [
          tls['allowInsecure'],
          tls['insecure'],
          tls['allow_insecure'],
        ];
        for (final v in insecureSpellings) {
          if (v == true || (v is String && boolFlagValue(v)) || v == 1) {
            profile.allowInsecure = true;
            break;
          }
        }
        // 2211: verifyPeerCertByName is allowInsecure's
        // successor shape; its presence imports as the flag.
        final vcn = _firstValid([
          tls['verifyPeerCertByName'],
          tls['vcn'],
        ], isPlausibleSniHost);
        if (vcn.isNotEmpty) {
          profile.allowInsecure = true;
          profile.verifyPeerCertByName = vcn;
        }
        profile.fingerprint = _firstValid([
          tls['fingerprint'],
          tls['fp'],
        ], isValidUtlsFingerprint);
        // Build 2222 (rescan 2221 Medium A-M1): the
        // builder emits tlsSettings.echConfigList /
        // cipherSuites (config_builder) but this import
        // never read them back — an Xray-JSON import
        // silently lost ECH + cipher shaping for every
        // protocol riding base(). The link aliases
        // (ech / cs) read too, canonical name first.
        // Build 2223 (Low A6): empty canonical falls
        // through to the alias (see dialMode above).
        profile.echConfigList = _firstValid([
          tls['echConfigList'],
          tls['ech'],
        ], isValidEchShape);
        profile.cipherSuites = _firstValid([
          tls['cipherSuites'],
          tls['cs'],
        ], isValidCipherSuites);
        // TLS certificate pin (build 2047): a raw core JSON
        // carrying a valid pin keeps it; anything else reads as
        // no pin, as before.
        final rawPin = _firstValid([
          tls['pinnedPeerCertSha256'],
          tls['pinSHA256'],
        ], isValidTlsCertPin);
        if (isValidTlsCertPin(rawPin)) profile.tlsCertPin = rawPin;
      }
      final reality = (stream['realitySettings'] as Map?)
          ?.cast<String, dynamic>();
      if (reality != null && profile.security == 'reality') {
        profile.sni = _firstValid([
          reality['serverName'],
          reality['servername'],
          reality['server-name'],
          reality['sni'],
          reality['peer'],
        ], isPlausibleSniHost);
        profile.fingerprint = _firstValid([
          reality['fingerprint'],
          reality['fp'],
        ], isValidUtlsFingerprint);
        profile.publicKey = _firstValid([
          reality['publicKey'],
          reality['pbk'],
          reality['public-key'],
        ], _validRealityPublicKey);
        profile.shortId = _firstValid([
          reality['shortId'],
          reality['sid'],
          reality['short-id'],
        ], _validRealityShortId);
        profile.spiderX = reality['spiderX'] as String? ?? '';
        // REALITY PQ verification (build 2057, audit F-M13).
        profile.pqv = reality['mldsa65Verify'] as String? ?? '';
      }
      // Splits a stream-settings headers map (build 2116,
      // audit G-17): Host lands in [Profile.host] as before;
      // every other entry is kept as JSON in
      // [Profile.transportHeaders] — builds ≤2115 dropped
      // them whole, so a CDN-fronted profile lost the extra
      // headers its server requires.
      void splitHeaders(dynamic raw) {
        if (raw is! Map) return;
        final rest = <String, dynamic>{};
        for (final e in raw.entries) {
          final key = e.key.toString();
          if (key.toLowerCase() == 'host') {
            final v = e.value;
            profile.host = v is List
                ? (v.isEmpty ? '' : v.first.toString())
                : (v?.toString() ?? '');
          } else {
            rest[key] = e.value;
          }
        }
        if (rest.isNotEmpty) profile.transportHeaders = jsonEncode(rest);
      }

      final ws = (stream['wsSettings'] as Map?)?.cast<String, dynamic>();
      if (ws != null && profile.network == 'ws') {
        profile.path = ws['path'] as String? ?? '';
        splitHeaders(ws['headers']);
        // WS early data (build 2116, audit G-03).
        final ed = ws['maxEarlyData'];
        if (ed is num && ed > 0) profile.wsEarlyData = ed.toInt();
      }
      final httpupgrade = (stream['httpupgradeSettings'] as Map?)
          ?.cast<String, dynamic>();
      if (httpupgrade != null && profile.network == 'httpupgrade') {
        profile.host = httpupgrade['host'] as String? ?? profile.host;
        profile.path = httpupgrade['path'] as String? ?? profile.path;
        splitHeaders(httpupgrade['headers']);
      }
      final http = (stream['httpSettings'] as Map?)?.cast<String, dynamic>();
      if (http != null &&
          (profile.network == 'http' || profile.network == 'h2')) {
        final h = http['host'];
        if (h is List && h.isNotEmpty) {
          profile.host = h.map((e) => e.toString()).join(',');
        } else if (h is String) {
          profile.host = h;
        }
        profile.path = http['path'] as String? ?? profile.path;
        splitHeaders(http['headers']);
      }
      // XHTTP `extra` (build 2116, audit G-02): a raw core
      // JSON carrying the object keeps it, as JSON text —
      // the same field the link route stores.
      final xhttp = (stream['xhttpSettings'] as Map?)?.cast<String, dynamic>();
      if (xhttp != null &&
          (profile.network == 'xhttp' || profile.network == 'splithttp')) {
        profile.host = xhttp['host'] as String? ?? profile.host;
        profile.path = xhttp['path'] as String? ?? profile.path;
        profile.mode = xhttp['mode'] as String? ?? profile.mode;
        final extraRaw = xhttp['extra'];
        if (extraRaw is Map) {
          profile.xhttpExtra = jsonEncode(extraRaw);
        } else if (extraRaw is String && extraRaw.isNotEmpty) {
          profile.xhttpExtra = extraRaw;
        }
      }
      final grpc = (stream['grpcSettings'] as Map?)?.cast<String, dynamic>();
      if (grpc != null && profile.network == 'grpc') {
        profile.serviceName = grpc['serviceName'] as String? ?? '';
        profile.mode = (grpc['multiMode'] as bool? ?? false) ? 'multi' : 'gun';
        // gRPC authority (build 2057, audit §6 codec drop).
        profile.grpcAuthority = grpc['authority'] as String? ?? '';
      }
      // QUIC transport (build 2057, audit §6 codec drop): the
      // core's quicSettings security/key land in host/path,
      // where the builder reads them from.
      final quic = (stream['quicSettings'] as Map?)?.cast<String, dynamic>();
      if (quic != null && profile.network == 'quic') {
        profile.host = quic['security'] as String? ?? profile.host;
        profile.path = quic['key'] as String? ?? profile.path;
      }
      // Build 2213 (rescan 2212 A3): the raw-JSON route
      // dropped three stream shapes whole — a config
      // import silently lost its KCP seed/header, its
      // finalmask and its TCP header camouflage.
      // KCP: seed rides Profile.path (the builder emits
      // kcpSettings.seed from it, 2212 M2); header.type
      // rides headerType (the builder migrates it to the
      // finalmask mkcp-legacy mask). A header carried as
      // a bare string is tolerated like the map shape.
      // Build 2214 (rescan 2213 A1): the kcp/tcp blocks
      // applied whatever the transport — a ws config
      // carrying a stray kcpSettings had its path
      // overwritten by the KCP seed, a kcp config's
      // tcpSettings overwrote path/host/headerType. Each
      // block now applies only on its own network
      // (tcp's alias 'raw' included).
      final kcp = (stream['kcpSettings'] as Map?)?.cast<String, dynamic>();
      if (kcp != null && profile.network == 'kcp') {
        final seed = kcp['seed'];
        if (seed is String && seed.isNotEmpty) profile.path = seed;
        // Build 2214 (A3): tuning round-trips; absent or
        // non-positive keeps the builder-constant default.
        int kcpInt(String key, int fallback) {
          final v = kcp[key];
          return v is num && v > 0 ? v.toInt() : fallback;
        }

        profile.kcpMtu = kcpInt('mtu', profile.kcpMtu);
        profile.kcpTti = kcpInt('tti', profile.kcpTti);
        profile.kcpUplinkCapacity = kcpInt(
          'uplinkCapacity',
          profile.kcpUplinkCapacity,
        );
        profile.kcpDownlinkCapacity = kcpInt(
          'downlinkCapacity',
          profile.kcpDownlinkCapacity,
        );
        final header = kcp['header'];
        final headerType = header is Map
            ? header['type']
            : header is String
            ? header
            : null;
        if (headerType is String &&
            headerType.isNotEmpty &&
            headerType != 'none') {
          profile.headerType = headerType;
        }
      }
      // TCP header camouflage: type http carries the
      // request path + Host list the builder re-emits
      // from path/host; any other non-none type is kept
      // in headerType verbatim (never silently dropped).
      final tcp = (stream['tcpSettings'] as Map?)?.cast<String, dynamic>();
      final tcpHeader = tcp?['header'];
      if (tcpHeader is Map &&
          (profile.network == 'tcp' || profile.network == 'raw')) {
        final type = tcpHeader['type'];
        if (type is String && type.isNotEmpty && type != 'none') {
          profile.headerType = type;
          if (type == 'http') {
            final request = (tcpHeader['request'] as Map?)
                ?.cast<String, dynamic>();
            final paths = request?['path'];
            if (paths is List && paths.isNotEmpty) {
              profile.path = paths.first.toString();
            } else if (paths is String && paths.isNotEmpty) {
              profile.path = paths;
            }
            final headers = (request?['headers'] as Map?)
                ?.cast<String, dynamic>();
            final hosts = headers?['Host'] ?? headers?['host'];
            if (hosts is List && hosts.isNotEmpty) {
              profile.host = hosts.map((e) => e.toString()).join(',');
            } else if (hosts is String && hosts.isNotEmpty) {
              profile.host = hosts;
            }
            // Build 2214 (A3): method + whole headers map +
            // response object round-trip through the
            // builder instead of resetting to GET/stock.
            final method = request?['method'];
            if (method is String && method.isNotEmpty) {
              profile.tcpHeaderMethod = method;
            }
            if (headers != null && headers.isNotEmpty) {
              profile.tcpHeaderHeaders = jsonEncode(headers);
            }
            final response = tcpHeader['response'];
            if (response is Map && response.isNotEmpty) {
              profile.tcpHeaderResponse = jsonEncode(response);
            }
          }
        }
      }
      // The stream's finalmask whole, as the profile's
      // stored JSON (the builder merges it per direction
      // and prepends a KCP header mask it would otherwise
      // lose — 2212 M2).
      final finalmask = stream['finalmask'];
      if (finalmask is Map && finalmask.isNotEmpty) {
        profile.finalMask = jsonEncode(finalmask);
      } else {
        // Build 2223 (Low A6): an empty/absent
        // finalmask falls through to fm / finalMask.
        final fm = _firstValid([
          stream['fm'],
          stream['finalMask'],
          stream['final-mask'],
        ], isValidFinalMaskShape);
        if (fm.isNotEmpty) profile.finalMask = fm;
      }
      return profile;
    }

    switch (protocol) {
      case 'vless':
      case 'vmess':
        // Build 2211: flat settings (core v26.12.15) first,
        // legacy vnext tolerated on import.
        final vnext = _firstMap(settings['vnext']) ?? settings;
        final user = _firstMap(vnext['users']) ?? settings;
        final profile = base(
          protocol == 'vless' ? Protocol.vless : Protocol.vmess,
        );
        profile.address = vnext['address'] as String? ?? '';
        final vlessPort = vnext['port'] == null
            ? 443
            : _jsonPortStrict(vnext['port']);
        if (vlessPort == null) continue;
        profile.port = vlessPort;
        profile.uuidOrPassword = user['id'] as String? ?? '';
        profile.flow = user['flow'] as String? ?? '';
        // Build 2227 (Low A5): fractional numerics
        // refuse — alterId 1.5 truncated to 1.
        final rawAid = user['alterId'];
        if (rawAid is num && rawAid != rawAid.toInt()) continue;
        if (rawAid is String &&
            rawAid.trim().isNotEmpty &&
            !RegExp(r'^[+-]?\d+$').hasMatch(rawAid.trim())) {
          continue;
        }
        profile.aid = rawAid is num
            ? rawAid.toInt()
            : int.tryParse('${rawAid ?? ''}') ?? 0;
        profile.scy = user['security'] as String? ?? '';
        // VLESS Encryption (build 2046): a raw core JSON carrying
        // a valid encryption value keeps it; anything else reads
        // as no encryption, as before.
        final rawEncryption = user['encryption'];
        if (rawEncryption is String &&
            rawEncryption != 'none' &&
            isValidVlessEncryption(rawEncryption)) {
          profile.vlessEncryption = rawEncryption;
        }
        return profile;
      case 'trojan':
      case 'shadowsocks':
        final server = _firstMap(settings['servers']) ?? settings;
        final profile = base(
          protocol == 'trojan' ? Protocol.trojan : Protocol.shadowsocks,
        );
        profile.address = server['address'] as String? ?? '';
        // Build 2225 (Low A3): SS defaults 8388 (its
        // own default, not 443); present-invalid
        // refuses like the link route.
        final serverPort = server['port'] == null
            ? (protocol == 'trojan' ? 443 : 8388)
            : _jsonPortStrict(server['port']);
        if (serverPort == null) continue;
        profile.port = serverPort;
        profile.uuidOrPassword = server['password'] as String? ?? '';
        profile.method = server['method'] as String? ?? '';
        return profile;
      case 'socks':
        final server = _firstMap(settings['servers']) ?? settings;
        final profile = base(Protocol.socks);
        profile.address = server['address'] as String? ?? '';
        final socksPort = server['port'] == null
            ? 1080
            : _jsonPortStrict(server['port']);
        if (socksPort == null) continue;
        profile.port = socksPort;
        final user = _firstMap(server['users']) ?? server;
        profile.username = user['user'] as String? ?? '';
        profile.uuidOrPassword = user['pass'] as String? ?? '';
        return profile;
      case 'http':
        // HTTP outbound (build 2057, audit §6 codec drop): the
        // same server/user shape as SOCKS.
        final server = _firstMap(settings['servers']) ?? settings;
        final profile = base(Protocol.http);
        profile.address = server['address'] as String? ?? '';
        final httpPort = server['port'] == null
            ? 8080
            : _jsonPortStrict(server['port']);
        if (httpPort == null) continue;
        profile.port = httpPort;
        final user = _firstMap(server['users']) ?? server;
        profile.username = user['user'] as String? ?? '';
        profile.uuidOrPassword = user['pass'] as String? ?? '';
        return profile;
      case 'wireguard':
        // Build 2095 (fourth-pass audit 3.7): the JSON
        // route gains the WireGuard outbound — full-config
        // exports from other tools carry it, and the
        // generic format message hid a standard document.
        final profile = base(Protocol.wireguard);
        profile.secretKey = (settings['secretKey'] as String? ?? '').trim();
        final addresses = settings['address'];
        if (addresses is List && addresses.isNotEmpty) {
          // Build 2220 (Low A4): keep EVERY local address
          // (the IPv6 local rode second and was dropped).
          profile.localAddress = addresses
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .join(',');
        }
        final rawMtu = settings['mtu'];
        if (rawMtu is num && rawMtu != rawMtu.toInt()) continue;
        if (rawMtu is String &&
            rawMtu.trim().isNotEmpty &&
            !RegExp(r'^[+-]?\d+$').hasMatch(rawMtu.trim())) {
          continue;
        }
        profile.mtu = rawMtu is num
            ? rawMtu.toInt()
            : int.tryParse('${rawMtu ?? ''}') ?? 1420;
        final reservedList = settings['reserved'];
        if (reservedList is List) {
          profile.reserved = reservedList
              .map((e) => (e as num?)?.toInt().toString() ?? '')
              .join(',');
        }
        // Build 2226 (Low A9): a later VALID peer
        // wins over an invalid first peer.
        Map<String, dynamic>? peer;
        (String, int)? parsedEndpoint;
        final peersRaw = settings['peers'];
        if (peersRaw is List) {
          // Build 2227 (Low A3): the first COMPLETE
          // peer wins — a valid endpoint with an
          // empty/invalid public key masked a later
          // complete peer. No complete peer: the
          // first endpoint-valid one rides (editor).
          Map<String, dynamic>? fallbackPeer;
          (String, int)? fallbackEndpoint;
          for (final rawPeer in peersRaw) {
            if (rawPeer is! Map) continue;
            final candidate = rawPeer.cast<String, dynamic>();
            final ep = _wgJsonEndpoint(
              (candidate['endpoint'] as String? ?? '').trim(),
            );
            if (ep == null) continue;
            fallbackPeer ??= candidate;
            fallbackEndpoint ??= ep;
            final key = (candidate['publicKey'] as String? ?? '').trim();
            if (isValidWgKey(key)) {
              peer = candidate;
              parsedEndpoint = ep;
              break;
            }
          }
          peer ??= fallbackPeer;
          parsedEndpoint ??= fallbackEndpoint;
        }
        // Build 2222 (rescan 2221 Low A3): a malformed
        // endpoint SKIPS this outbound — it never
        // manufactures one. Before: 'host:99999' stored
        // address 'host:99999' port 51820, '[v6]:99999'
        // / '[v6]:0' kept the bad port (sanitized to a
        // wrong 443), and '[v6' (no close) kept an
        // empty-address profile. No port at all still
        // defaults (2221 A4); an explicit port must be
        // a real one, exactly like the link authority.
        if (peer == null || parsedEndpoint == null) continue;
        profile.peerPublicKey = (peer['publicKey'] as String? ?? '').trim();
        profile.preSharedKey = (peer['preSharedKey'] as String? ?? '').trim();
        final rawKeepAlive = peer['keepAlive'];
        if (rawKeepAlive is num && rawKeepAlive != rawKeepAlive.toInt()) {
          continue;
        }
        profile.keepAlive = (rawKeepAlive as num?)?.toInt() ?? 0;
        profile.address = parsedEndpoint.$1;
        profile.port = parsedEndpoint.$2;
        final allowed = peer['allowedIPs'];
        if (allowed is List) {
          profile.wgAllowedIPs = allowed.join(',');
        }
        return profile;
      case 'hysteria':
        // Build 2095 (audit 3.7): the hysteria outbound
        // (version 2 in the bundled core's JSON shape).
        final profile = base(Protocol.hysteria2);
        profile.address = settings['address'] as String? ?? '';
        final hyPort = settings['port'] == null
            ? 443
            : _jsonPortStrict(settings['port']);
        if (hyPort == null) continue;
        profile.port = hyPort;
        final hs = (stream['hysteriaSettings'] as Map?)
            ?.cast<String, dynamic>();
        if (hs != null) {
          profile.uuidOrPassword = hs['auth'] as String? ?? '';
        }
        return profile;
    }
  }
  return null;
}

class _Authority {
  final String host;
  final int port;
  final String userInfo;
  final String query;
  final String name;
  const _Authority(this.host, this.port, this.userInfo, this.query, this.name);
}

/// Splits `scheme://userinfo@host:port?query#name` — by hand, because
/// ss SIP002 userinfo carries base64 with characters Uri cannot hold.
///
/// Build 2198 (2197 audit, link authority port defaults):
/// [defaultPort] is the protocol's own default, used only
/// when the link carries NO port at all (vless://uuid@host
/// is 443 in every client that emits it; wireguard:// is
/// 51820). A port that IS present but malformed or out of
/// range rejects the link (null) instead of silently
/// becoming 443 — the old parse dialed a different server
/// than the link named and the failure looked like a dead
/// node. Protocols with no standard default pass null and
/// keep requiring an explicit port.
_Authority? _authority(String link, String scheme, {int? defaultPort}) {
  final rest = link.substring(scheme.length + 3);
  if (rest.isEmpty) return null;
  var fragment = '';
  var main = rest;
  final hash = rest.indexOf('#');
  if (hash >= 0) {
    fragment = rest.substring(hash + 1);
    main = rest.substring(0, hash);
  }
  var query = '';
  final q = main.indexOf('?');
  if (q >= 0) {
    query = main.substring(q + 1);
    main = main.substring(0, q);
  }
  final at = main.lastIndexOf('@');
  if (at < 0) return null;
  final userInfo = main.substring(0, at);
  final hostPort = main.substring(at + 1);
  String host;
  int port;
  int? parsePort(String text) {
    final v = int.tryParse(text);
    return (v != null && v >= 1 && v <= 65535) ? v : null;
  }

  if (hostPort.startsWith('[')) {
    final close = hostPort.indexOf(']');
    if (close < 0) return null;
    host = hostPort.substring(1, close);
    final tail = hostPort.substring(close + 1);
    if (tail.isEmpty || tail.startsWith('/')) {
      if (defaultPort == null) return null;
      port = defaultPort;
    } else if (tail.startsWith(':')) {
      // A path may follow the port (host]:8443/?…) — the
      // port is the digit run up to it (build 2033).
      final parsed = parsePort(tail.substring(1).split('/').first);
      if (parsed == null) return null;
      port = parsed;
    } else {
      return null;
    }
  } else {
    // Strip any path (host:8443/?…): several link families —
    // AnyTLS conventionally, TUIC often — carry one, and the
    // pre-2033 parse read "8443/" as the port and silently
    // fell back to 443.
    final authority = hostPort.split('/').first;
    final colon = authority.lastIndexOf(':');
    if (colon < 0) {
      if (defaultPort == null) return null;
      host = authority;
      port = defaultPort;
    } else {
      host = authority.substring(0, colon);
      final parsed = parsePort(authority.substring(colon + 1));
      if (parsed == null) return null;
      port = parsed;
    }
  }
  if (host.isEmpty) return null;
  return _Authority(
    host,
    port,
    _percentDecode(userInfo),
    query,
    _percentDecode(fragment),
  );
}

String _percentDecode(String s) {
  try {
    return Uri.decodeComponent(s);
  } catch (_) {
    return s;
  }
}

Map<String, String> _queryParams(String query) {
  final out = <String, String>{};
  for (final pair in query.split('&')) {
    if (pair.isEmpty) continue;
    final eq = pair.indexOf('=');
    final key = _percentDecode(eq < 0 ? pair : pair.substring(0, eq));
    final value = eq < 0 ? '' : _percentDecode(pair.substring(eq + 1));
    // Build 2225 (Low A1): a duplicate empty/
    // whitespace value never overwrites a real
    // earlier one (sni=real&sni= lost the SNI);
    // last NON-EMPTY wins otherwise.
    final existing = out[key];
    if (existing != null &&
        existing.trim().isNotEmpty &&
        value.trim().isEmpty) {
      continue;
    }
    out[key] = value;
  }
  // Build 2223 (rescan 2222 Low A6): canonical/alias
  // pairs fold here, once, for every link route —
  // an empty canonical (echConfigList=) hid a real
  // alias (ech=…) and vice versa. The first
  // non-empty spelling wins into BOTH names, so
  // readers of either see the value.
  // Build 2224 (rescan 2223 Low A1 + A6): the same
  // empty-blocks-alias leak on sni/peer, fp/
  // fingerprint (the Hy2 long alias too), the WG
  // key spellings, obfs, insecure and the TUIC
  // snake/camel pairs — sni=&peer=host imported
  // with no SNI at all.
  for (final (canonical, alias) in const [
    ('echConfigList', 'ech'),
    ('cipherSuites', 'cs'),
    ('dialMode', 'dial-mode'),
    ('finalMask', 'fm'),
    ('final-mask', 'fm'),
    ('sni', 'peer'),
    ('sni', 'custom_sni'),
    ('sni', 'server_name'),
    // Build 2225 (Low A7): servername/serverName
    // (TUIC/HTTPS) and the REALITY long names.
    ('sni', 'servername'),
    ('sni', 'serverName'),
    ('fp', 'fingerprint'),
    ('pbk', 'publicKey'),
    ('sid', 'shortId'),
    // Build 2225 (Low A2): an empty pinSHA256 hid
    // a real pinnedPeerCertSha256 on Hy2 links.
    ('pinSHA256', 'pinnedPeerCertSha256'),
    ('publickey', 'publicKey'),
    ('presharedkey', 'preSharedKey'),
    ('allowedips', 'allowedIPs'),
    ('obfs-password', 'obfsPassword'),
    ('obfs-host', 'obfsHost'),
    ('insecure', 'allowInsecure'),
    ('allow_insecure', 'allowInsecure'),
    ('congestion_control', 'congestionControl'),
    ('udp_relay_mode', 'udpRelayMode'),
    ('zero_rtt_handshake', 'zeroRttHandshake'),
    ('udp_over_stream', 'udpOverStream'),
    ('disable_sni', 'disableSni'),
    ('type', 'net'),
    // Build 2227 (Low A2): vcn alias spelling.
    ('vcn', 'verifyPeerCertByName'),
  ]) {
    // Build 2225 (Low A1): whitespace-only is
    // empty for the fold (sni=%20&peer=real kept
    // the spaces and dropped the SNI); sni/fp
    // values store trimmed — a padded SNI/fp
    // dialled nothing. Exact-text fields
    // (dialMode/fm/ech) keep their bytes.
    final trimValue =
        canonical == 'sni' ||
        canonical == 'fp' ||
        canonical == 'pbk' ||
        canonical == 'sid' ||
        canonical == 'pinSHA256';
    var value = (out[canonical] ?? '').trim().isNotEmpty
        ? out[canonical]!
        : (out[alias] ?? '');
    // Build 2226 (Low A6): an invalid canonical
    // falls back to a valid alias (pin/pbk/sid).
    // Build 2227 (Low A2): the invalid-canonical
    // fallback completes — sni/fp/cs/dial/fm/ech/
    // vcn/insecure. An invalid canonical spelling
    // (sni=bad/host, fp=banana, insecure=banana)
    // masked the valid alias beside it.
    final validator = switch (canonical) {
      'pbk' => _validRealityPublicKey,
      'sid' => _validRealityShortId,
      'pinSHA256' => isValidTlsCertPin,
      'sni' || 'vcn' => isPlausibleSniHost,
      'fp' => (String v) => isValidUtlsFingerprint(v) || isValidTlsCertPin(v),
      'cipherSuites' => isValidCipherSuites,
      'dialMode' => isValidDialModeShape,
      'finalMask' || 'final-mask' => isValidFinalMaskShape,
      'echConfigList' => isValidEchShape,
      'insecure' || 'allow_insecure' => isValidBoolFlag,
      _ => null,
    };
    if (validator != null &&
        value.trim().isNotEmpty &&
        !validator(value.trim()) &&
        validator((out[alias] ?? '').trim())) {
      value = out[alias]!;
    }
    if (trimValue) value = value.trim();
    if (value.trim().isNotEmpty) {
      out[canonical] = value;
      out[alias] = value;
    }
  }
  return out;
}

void _applyTransport(Profile p, Map<String, String> q) {
  // Build 2217 (Low A1): fold before the shape checks
  // below (kcp seed, quic security) — type=QUIC read its
  // security parameter as stream security, type=KCP
  // missed its seed. The sanitizer folds again at the
  // boundary; this keeps the parser's own reads honest.
  p.network = (q['type'] ?? q['net'] ?? p.network).trim().toLowerCase();
  p.headerType = (q['headerType'] ?? p.headerType).trim().toLowerCase();
  p.host = q['host'] ?? p.host;
  p.path = q['path'] ?? p.path;
  // Build 2196 (#9): mKCP links in the wild carry the
  // seed as `seed=` as often as `path=`; the builder
  // reads the seed from path, so fold it in here.
  if (p.network == 'kcp' && p.path.isEmpty) {
    p.path = q['seed'] ?? p.path;
  }
  p.serviceName = q['serviceName'] ?? p.serviceName;
  p.mode = (q['mode'] ?? p.mode).trim().toLowerCase();
  // XHTTP `extra` (build 2116, audit G-02): the parameter
  // carries the extra xhttpSettings object as JSON text —
  // stored verbatim; the builder decodes and merges it,
  // ignoring a value that is not a JSON object, so a bad
  // link can never break a connect over it.
  final extra = q['extra'];
  if (extra != null && extra.isNotEmpty) p.xhttpExtra = extra;
  // WebSocket early data (build 2116, audit G-03): the
  // `ed` parameter — the maxEarlyData byte count. A value
  // that does not parse, or is not positive, is ignored.
  final ed = int.tryParse(q['ed'] ?? '');
  if (ed != null && ed > 0) p.wsEarlyData = ed;
  // Build 2198 (2197 audit, import/export field loss):
  // the extra transport headers and the per-profile mux
  // override ride Ember's own parameters (written by
  // profile_codec) so a share round-trip keeps them;
  // other clients ignore the unknown parameters.
  final headers = q['headers'];
  if (headers != null && headers.isNotEmpty) {
    p.transportHeaders = headers;
  }
  final mux = q['mux'];
  if (mux == 'on' || mux == 'off') p.muxOverride = mux!;
  final vcn = q['vcn'];
  if (vcn != null && vcn.isNotEmpty) {
    p.verifyPeerCertByName = vcn;
    p.allowInsecure = true;
  }
  final muxConc = int.tryParse(q['muxConcurrency'] ?? '');
  if (muxConc != null && muxConc > 0) p.muxConcurrency = muxConc.clamp(1, 16);
  // For QUIC transport the `security` parameter is the QUIC
  // security (none / aes-128-gcm / chacha20-poly1305), not the
  // stream security — it is read into host/path below (build
  // 2057, audit §6 codec drop), never into p.security.
  if (p.network != 'quic') {
    p.security = (q['security'] ?? p.security).trim().toLowerCase();
    if (p.security == 'none') p.security = '';
  }
  p.sni = (q['sni'] ?? q['peer'] ?? p.sni).trim();
  // The ECH config list (build 2033), under the parameter
  // name Xray's own link import reads into the TLS settings.
  p.echConfigList = q['ech'] ?? p.echConfigList;
  p.alpn = (q['alpn'] ?? '').replaceAll(r'\,', ',');
  if (p.alpn.isEmpty) p.alpn = q['alpn'] ?? p.alpn;
  p.fingerprint = (q['fp'] ?? p.fingerprint).trim();
  p.cipherSuites = q['cs'] ?? p.cipherSuites;
  // TLS certificate pin (build 2047): the `pinnedPeerCertSha256`
  // link parameter carries the core's own field name. A valid
  // value is kept verbatim; an invalid one is ignored — the
  // profile still imports, exactly as it did before this build —
  // because a bad link must never cost the user the whole profile.
  final pin = q['pinnedPeerCertSha256']?.trim();
  if (pin != null && isValidTlsCertPin(pin)) p.tlsCertPin = pin;
  // Exact-text core fields (build 2030): copied as written —
  // never trimmed or case-folded (PattNG's EXACT preset rule;
  // the core reads them verbatim).
  p.dialMode = q['dialMode'] ?? p.dialMode;
  p.finalMask = q['fm'] ?? p.finalMask;
  // Build 2215 (A2): KCP tuning + TCP header detail read
  // back under profile_codec's parameter names. A tuning
  // value that does not parse or is not positive keeps
  // the profile's current (default) value.
  int tuning(String key, int current) {
    final v = int.tryParse(q[key] ?? '');
    return v != null && v > 0 ? v : current;
  }

  p.kcpMtu = tuning('kcpMtu', p.kcpMtu);
  p.kcpTti = tuning('kcpTti', p.kcpTti);
  p.kcpUplinkCapacity = tuning('kcpUplinkCapacity', p.kcpUplinkCapacity);
  p.kcpDownlinkCapacity = tuning('kcpDownlinkCapacity', p.kcpDownlinkCapacity);
  p.tcpHeaderMethod = q['tcpHeaderMethod'] ?? p.tcpHeaderMethod;
  p.tcpHeaderHeaders = q['tcpHeaderHeaders'] ?? p.tcpHeaderHeaders;
  p.tcpHeaderResponse = q['tcpHeaderResponse'] ?? p.tcpHeaderResponse;
  p.publicKey = (q['pbk'] ?? p.publicKey).trim();
  p.shortId = (q['sid'] ?? p.shortId).trim();
  p.spiderX = q['spx'] ?? p.spiderX;
  // REALITY post-quantum verification (build 2057, audit
  // F-M13): the `pqv` parameter carries the ML-DSA-65 key the
  // core verifies against — stored verbatim, emitted as
  // `mldsa65Verify` by the builder.
  p.pqv = q['pqv'] ?? p.pqv;
  // gRPC authority (build 2057, audit §6 codec drop): the
  // `:authority` for the handshake; '' = the core default.
  p.grpcAuthority = q['authority'] ?? p.grpcAuthority;
  // Anti-filter shaping (build 2057, audit §6 codec drop): the
  // af* options ride Ember's own parameters so a shared profile
  // keeps its shaping — a client that does not know them ignores
  // the unknown parameters.
  if (q['afUnfilter'] == '1') p.afUnfilter = true;
  if (q['afEch'] == '1') p.afEch = true;
  if (q['afMixedSni'] == '1') p.afMixedSni = true;
  if (q['afTcpNoise'] == '1') p.afTcpNoise = true;
  p.afFragment = q['afFragment'] ?? p.afFragment;
  // QUIC transport (build 2057, audit §6 codec drop): the
  // standard link parameters are `security` (the QUIC security:
  // none / aes-128-gcm / chacha20-poly1305) and `key` — NOT the
  // stream security. The old code read them from `host`/`path`
  // via the builder and never from the query, so a standard
  // encrypted-QUIC link built as `security: 'none', key: ''`.
  // They land in host/path here because that is where the
  // builder reads them from; the stream `security` stays ''.
  if (p.network == 'quic') {
    p.host = q['security'] ?? p.host;
    p.path = q['key'] ?? p.path;
  }
  p.flow = q['flow'] ?? p.flow;
  // Build 2149 (diagnosis D3): allowInsecure / insecure are
  // HONOURED again, as v2rayNG honours them — the link's own
  // flag is stored on the profile and the builder emits
  // tlsSettings.allowInsecure only when it is set. Builds
  // 2048–2148 ignored the flag on the claim that the core
  // refuses the key, which left every self-signed-origin
  // link permanently unable to connect; the default stays
  // unset (full verification) for every link that does not
  // carry it.
  final insecureFlag = q['allowInsecure'] ?? q['insecure'];
  if (insecureFlag == '1' || insecureFlag?.toLowerCase() == 'true') {
    p.allowInsecure = true;
  }
}

Profile? _vless(String link) {
  final a = _authority(link, 'vless', defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final p = Profile(
    id: newProfileId(),
    protocol: Protocol.vless,
    name: a.name,
    address: a.host,
    port: a.port,
    uuidOrPassword: a.userInfo,
  );
  _applyTransport(p, _queryParams(a.query));
  final q = _queryParams(a.query);
  // VLESS Encryption (build 2046): the `encryption` link parameter
  // carries the mlkem768 string the bundled core runs. A valid
  // value is kept verbatim; 'none' (or an absent parameter) means
  // no encryption, as before. An invalid value is ignored — the
  // profile still imports and connects unencrypted, exactly as it
  // did before this build — because a bad link must never cost the
  // user the whole profile.
  final encryption = q['encryption'];
  if (encryption != null &&
      encryption != 'none' &&
      isValidVlessEncryption(encryption)) {
    p.vlessEncryption = encryption;
  }
  // Build 2070 (review §4 row 7): NO default fingerprint fill.
  // The parser used to manufacture 'chrome' here for tls/reality
  // profiles whose link carried no fp — which made every imported
  // profile read as user-pinned, so the shipped uTLS rotation
  // (build 2065, which only fills an EMPTY field) could never
  // apply to the bulk of real profiles. An absent fp now stays
  // empty: empty already means core-default to the builder, the
  // same shape a hand-created profile has always had, and it is
  // exactly what rotation fills. Profiles stored by earlier
  // builds are repaired once by the fingerprint migration in
  // XraySettings/XrayController (clearParserDefaultFingerprints).
  return p;
}

Profile? _trojan(String link) {
  final a = _authority(link, 'trojan', defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final p = Profile(
    id: newProfileId(),
    protocol: Protocol.trojan,
    name: a.name,
    address: a.host,
    port: a.port,
    uuidOrPassword: a.userInfo,
    security: 'tls',
  );
  _applyTransport(p, _queryParams(a.query));
  if (p.security.isEmpty) p.security = 'tls';
  return p;
}

Profile? _hysteria2(String link) {
  final scheme = link.startsWith('hy2://') ? 'hy2' : 'hysteria2';
  final a = _authority(link, scheme, defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final q = _queryParams(a.query);
  final p = Profile(
    id: newProfileId(),
    protocol: Protocol.hysteria2,
    name: a.name,
    address: a.host,
    port: a.port,
    uuidOrPassword: a.userInfo,
    security: 'tls',
    sni: (q['sni'] ?? q['peer'] ?? '').trim(),
    // Build 2095 (audit 4b-3): the link's own ALPN wins;
    // 'h3' is only the default when it carries none.
    alpn: q['alpn'] ?? 'h3',
  );
  // Build 2095 (audit 4b-3): fp lands as the fingerprint —
  // or as the pin when the value is one (the legacy
  // overloaded-field rule, mirrored from the writer).
  final hyFp = (q['fp'] ?? '').trim();
  if (hyFp.isNotEmpty) {
    if (isValidTlsCertPin(hyFp)) {
      p.tlsCertPin = hyFp;
    } else {
      p.fingerprint = hyFp;
    }
  }
  p.obfs = q['obfs'] ?? '';
  p.obfsPassword = q['obfs-password'] ?? q['obfsPassword'] ?? '';
  // Build 2095 (fourth-pass audit 3.4): port hopping is
  // carried, not applied — see Profile.hyMport.
  p.hyMport = q['mport'] ?? '';
  // Build 2126 (D1): the gecko packet-size band, under
  // the spellings the link generators use — 3x-ui's
  // camelCase, the hyphenated form, and the plain
  // min/max packet names. Carried always; applied only
  // under the geckoPacketSizes setting (singbox_config).
  // Build 2227 (Low A5): fractional hy2 numerics
  // refuse — up=10.5 truncated/defaulted before.
  for (final key in [
    'up',
    'down',
    'geckoMinPacketSize',
    'gecko-min-packet-size',
    'minPacketSize',
    'geckoMaxPacketSize',
    'gecko-max-packet-size',
    'maxPacketSize',
  ]) {
    final v = (q[key] ?? '').trim();
    if (v.isNotEmpty && !RegExp(r'^[+-]?\d+$').hasMatch(v)) return null;
  }
  int geckoSize(String a, String b, String c) =>
      int.tryParse(q[a] ?? q[b] ?? q[c] ?? '') ?? 0;
  p.geckoMinPacketSize = geckoSize(
    'geckoMinPacketSize',
    'gecko-min-packet-size',
    'minPacketSize',
  );
  p.geckoMaxPacketSize = geckoSize(
    'geckoMaxPacketSize',
    'gecko-max-packet-size',
    'maxPacketSize',
  );
  p.upMbps = int.tryParse(q['up'] ?? '') ?? 0;
  p.downMbps = int.tryParse(q['down'] ?? '') ?? 0;
  // Build 2149 (diagnosis D3): the Hy2 link's own insecure
  // flag is honoured (stored on the profile; the builder
  // emits it in the hysteria tlsSettings).
  final hy2Insecure = q['insecure'] ?? q['allowInsecure'];
  if (hy2Insecure == '1' || hy2Insecure?.toLowerCase() == 'true') {
    p.allowInsecure = true;
  }
  // The certificate pin (build 2053, audit F-H5): the link's
  // `pinSHA256` parameter is the standard Hy2 name, but the
  // core's only pin field is `pinnedPeerCertSha256` — and the
  // profile's canonical pin field is tlsCertPin (build 2047),
  // so the value lands there, validated, exactly like the TLS
  // profiles' own parameter above. A valid value is kept
  // verbatim; an invalid one is ignored (the profile still
  // imports) because a bad link must never cost the user the
  // whole profile. The pre-2053 storage (`fingerprint`) is NOT
  // written anymore — the builder honours a legacy fingerprint
  // pin at emit time, and the editor migrates it on the next
  // edit — so the overloaded field stops growing new pins.
  final hyPin = (q['pinSHA256'] ?? q['pinnedPeerCertSha256'])?.trim();
  if (hyPin != null && isValidTlsCertPin(hyPin)) p.tlsCertPin = hyPin;
  // ECH for the QUIC handshake (build 2033): the parameter
  // carries the echConfigList text itself (a base64 list or a
  // "domain+resolver" query form); stored verbatim and handed
  // to the core's TLS settings by the builder.
  p.echConfigList = q['ech'] ?? '';
  // Build 2223 (rescan 2222 Low A9): cipher suites
  // ride the Hy2 link like every TLS shape — the
  // builder/share dropped cs whole.
  p.cipherSuites = q['cs'] ?? '';
  // Congestion control (build 2036): Ember's own parameter —
  // no standard hy2 link field exists for it — so an export
  // round-trips the choice; other clients ignore the unknown
  // parameter. Only the values the core honours are kept.
  // Build 2219 (rescan 2218 Low A1): case variants
  // (congestion=BBR-Standard) fold before the whitelist
  // — the sanitizer folds hyCongestion too, but this
  // route whitelisted first and dropped the value
  // before the sanitizer ever saw it.
  final cc = (q['congestion'] ?? '').trim().toLowerCase();
  p.hyCongestion = hyCongestionChoices.contains(cc) ? cc : '';
  // Build 2210: dialMode exact text, as _applyTransport
  // reads it for vless/vmess/trojan.
  p.dialMode = q['dialMode'] ?? '';
  p.finalMask = q['fm'] ?? ''; // build 2215, Medium 2
  return p;
}

/// AnyTLS links (build 2033), the sing-box / mihomo shape:
/// anytls://password@host:port/?security=tls&sni=…&fp=…#name.
/// Parsed and stored like TUIC. The bundled Xray core has no
/// AnyTLS outbound (verified in its source), so the profile
/// connects through the sing-box sidecar instead (build
/// 2089 — sing-box 1.14.4's anytls outbound, verified by
/// `sing-box check`). The userinfo is the password; there is
/// no username in the standard form.
Profile? _anytls(String link) {
  final a = _authority(link, 'anytls', defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final q = _queryParams(a.query);
  final p = Profile(
    id: newProfileId(),
    protocol: Protocol.anytls,
    name: a.name,
    address: a.host,
    port: a.port,
    uuidOrPassword: a.userInfo,
    security: 'tls',
  );
  p.sni = q['sni'] ?? q['peer'] ?? '';
  p.alpn = (q['alpn'] ?? '').replaceAll(r'\,', ',');
  p.fingerprint = q['fp'] ?? '';
  // Build 2116 (audit G-19): ECH, as in _tuic.
  p.echConfigList = q['ech'] ?? '';
  // Build 2149 (diagnosis D3): the link's own insecure flag
  // is honoured (the sing-box TLS block emits it).
  final anytlsInsecure = q['insecure'] ?? q['allowInsecure'];
  if (anytlsInsecure == '1' || anytlsInsecure?.toLowerCase() == 'true') {
    p.allowInsecure = true;
  }
  p.dialMode = q['dialMode'] ?? ''; // build 2210, exact text
  p.finalMask = q['fm'] ?? ''; // build 2216, Low A1
  return p;
}

Profile? _wireguard(String link) {
  final scheme = link.startsWith('wg://') ? 'wg' : 'wireguard';
  final a = _authority(link, scheme, defaultPort: 51820);
  // Build 2225 (Low A6): the link host validates
  // like the .conf endpoint — trailing dot, empty
  // zone and host..example dialled nothing.
  // Build 2227 (Low A6): URI zone form decodes.
  if (a == null || !wgEndpointHostPlausible(normalizeZoneHost(a.host))) {
    return null;
  }
  final q = _queryParams(a.query);
  final p = Profile(
    id: newProfileId(),
    protocol: Protocol.wireguard,
    name: a.name,
    address: normalizeZoneHost(a.host),
    port: a.port,
    secretKey: a.userInfo.trim(),
  );
  // Build 2227 (Low A3): padded keys trim.
  p.peerPublicKey = (q['publickey'] ?? q['publicKey'] ?? '').trim();
  p.preSharedKey = (q['presharedkey'] ?? q['preSharedKey'] ?? '').trim();
  p.localAddress = q['address'] ?? '';
  p.reserved = q['reserved'] ?? '';
  // Build 2227 (Low A5): a present fractional /
  // non-integer MTU refuses, never defaults.
  if ((q['mtu'] ?? '').trim().isNotEmpty &&
      !RegExp(r'^[+-]?\d+$').hasMatch(q['mtu']!.trim())) {
    return null;
  }
  p.mtu = int.tryParse(q['mtu'] ?? '') ?? 1420;
  if ((q['keepalive'] ?? '').trim().isNotEmpty &&
      !RegExp(r'^[+-]?\d+$').hasMatch(q['keepalive']!.trim())) {
    return null;
  }
  p.keepAlive = int.tryParse(q['keepalive'] ?? '') ?? 0;
  // The .conf's split-tunnel list and DNS (build 2057, audit §6
  // WG .conf divergences): the codec writes them back under
  // Ember's own parameter names, so a shared WireGuard profile
  // keeps them; the builder applies the AllowedIPs list.
  p.wgAllowedIPs = q['allowedips'] ?? q['allowedIPs'] ?? '';
  p.wgDns = q['dns'] ?? '';
  // Build 2198: the fallback endpoint list round-trips
  // (profile_codec writes it under Ember's own name).
  p.wgFallbackEndpoints = q['fallback'] ?? '';
  // AmneziaWG parameters (build 2033): preserved verbatim so
  // an export writes them back; since build 2040 they are
  // APPLIED by the AmneziaWG engine when the profile connects
  // through the fallback path — the pre-2040 comment claiming
  // otherwise was stale and is corrected here (audit §7
  // comment-claims class, build 2057).
  p.awgJc = q['jc'] ?? '';
  p.awgJmin = q['jmin'] ?? '';
  p.awgJmax = q['jmax'] ?? '';
  p.awgS1 = q['s1'] ?? '';
  p.awgS2 = q['s2'] ?? '';
  p.awgS3 = q['s3'] ?? '';
  p.awgS4 = q['s4'] ?? '';
  p.awgH1 = q['h1'] ?? '';
  p.awgH2 = q['h2'] ?? '';
  p.awgH3 = q['h3'] ?? '';
  p.awgH4 = q['h4'] ?? '';
  // Build 2098 (Item A): the signature family, read back
  // the same way the codec writes it.
  p.awgI1 = q['i1'] ?? '';
  p.awgI2 = q['i2'] ?? '';
  p.awgI3 = q['i3'] ?? '';
  p.awgI4 = q['i4'] ?? '';
  p.awgI5 = q['i5'] ?? '';
  p.awgJ1 = q['j1'] ?? '';
  p.awgJ2 = q['j2'] ?? '';
  p.awgJ3 = q['j3'] ?? '';
  p.dialMode = q['dialMode'] ?? ''; // build 2210, exact text
  p.finalMask = q['fm'] ?? ''; // build 2215, Medium 2
  return p;
}

Profile? _tuic(String link) {
  final a = _authority(link, 'tuic', defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final cred = a.userInfo;
  final colon = cred.indexOf(':');
  final p = Profile(
    id: newProfileId(),
    protocol: Protocol.tuic,
    name: a.name,
    address: a.host,
    port: a.port,
    uuidOrPassword: colon >= 0 ? cred.substring(0, colon) : cred,
    security: 'tls',
  );
  if (colon >= 0) p.method = cred.substring(colon + 1); // password
  final q = _queryParams(a.query);
  p.congestionControl = q['congestion_control'] ?? '';
  p.udpRelayMode = q['udp_relay_mode'] ?? '';
  p.sni = (q['sni'] ?? '').trim();
  p.alpn = (q['alpn'] ?? '').replaceAll(r'\,', ',');
  // Build 2116 (audit G-19): the ECH parameter, stored
  // verbatim like the other parsers'; the sidecar TLS
  // block emits the base64 form (singbox_config).
  p.echConfigList = q['ech'] ?? '';
  // Build 2116 (audit G-21): the TUIC extras panels
  // publish — carried into the sing-box outbound, the
  // only engine that serves TUIC.
  bool truthy(String? v) =>
      v == '1' || v?.toLowerCase() == 'true' || v?.toLowerCase() == 'yes';
  p.zeroRttHandshake = truthy(q['zero_rtt_handshake'] ?? q['zeroRttHandshake']);
  // Build 2227 (Low A5): a fractional heartbeat
  // refuses (heartbeat is whole seconds).
  final rawHeartbeat = (q['heartbeat'] ?? '').trim();
  final heartbeatNum = rawHeartbeat.endsWith('s')
      ? rawHeartbeat.substring(0, rawHeartbeat.length - 1)
      : rawHeartbeat;
  if (heartbeatNum.isNotEmpty &&
      !RegExp(r'^[+-]?\d+$').hasMatch(heartbeatNum)) {
    return null;
  }
  p.tuicHeartbeat = q['heartbeat'] ?? '';
  p.udpOverStream = truthy(q['udp_over_stream'] ?? q['udpOverStream']);
  p.disableSni = truthy(q['disable_sni'] ?? q['disableSni']);
  // Build 2116 (audit S-01): allow_insecure stays ignored
  // for the Xray core (build 2048 removed it there), but
  // TUIC is served by sing-box, which honours the flag —
  // dropping it silently broke links that depend on it.
  // Only the link's own flag is carried, never a default.
  p.tuicAllowInsecure = truthy(
    q['allow_insecure'] ?? q['allowInsecure'] ?? q['insecure'],
  );
  p.dialMode = q['dialMode'] ?? ''; // build 2210, exact text
  p.finalMask = q['fm'] ?? ''; // build 2216, Low A1
  return p;
}

/// NaiveProxy links (build 2075):
///   naive+https://user:pass@host:port#name
/// The project's own share form. Extra query parameters
/// (padding etc.) ride [Profile.naiveExtraParams] since
/// build 2116 (audit S-02): the sing-box emitter applies
/// the subset it supports and the rest is journaled at
/// connect, instead of being dropped silently at import.
Profile? _naive(String link) {
  final a = link.startsWith('naive+https://')
      ? _authority(link, 'naive+https', defaultPort: 443)
      : _authority(link, 'naive', defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final cred = a.userInfo;
  final colon = cred.indexOf(':');
  final p = Profile(
    id: newProfileId(),
    protocol: Protocol.naive,
    name: a.name,
    address: a.host,
    port: a.port,
    username: colon >= 0 ? cred.substring(0, colon) : cred,
    uuidOrPassword: colon >= 0 ? cred.substring(colon + 1) : '',
    security: 'tls',
  );
  final q = _queryParams(a.query);
  p.sni = q['sni'] ?? q['peer'] ?? '';
  // Build 2198 (2197 audit): the TLS fields a naive link
  // carries are consumed into the profile fields the
  // sing-box emitter reads — they used to land in the
  // extras blob, where nothing applied them, so an
  // alpn/fp/ech/insecure naive link ran core-default TLS.
  p.alpn = (q['alpn'] ?? '').replaceAll(r'\,', ',');
  p.fingerprint = q['fp'] ?? q['fingerprint'] ?? '';
  p.echConfigList = q['ech'] ?? '';
  final naiveInsecure = q['insecure'] ?? q['allowInsecure'];
  if (naiveInsecure == '1' || naiveInsecure?.toLowerCase() == 'true') {
    p.allowInsecure = true;
  }
  // Build 2210: dialMode is a model field, not an extra —
  // in the extras blob it re-exported but never showed in
  // the editor or reached any builder.
  p.dialMode = q['dialMode'] ?? '';
  p.finalMask = q['fm'] ?? ''; // build 2216, Low A1
  // Build 2116 (audit S-02): every parameter the model
  // does not consume is stored verbatim (see the header).
  const consumed = {
    'sni',
    'peer',
    'alpn',
    'fp',
    'fingerprint',
    'ech',
    'insecure',
    'allowInsecure',
    'dialMode',
    'fm', // build 2216, Low A1: a model field, not an extra
  };
  final extras = {
    for (final e in q.entries)
      if (!consumed.contains(e.key)) e.key: e.value,
  };
  if (extras.isNotEmpty) p.naiveExtraParams = jsonEncode(extras);
  return p;
}

/// Snell links (build 2075), the panel form:
///   snell://psk@host:port?version=4&obfs=http&obfs-host=h#name
Profile? _snell(String link) {
  final a = _authority(link, 'snell', defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final p = Profile(
    id: newProfileId(),
    protocol: Protocol.snell,
    name: a.name,
    address: a.host,
    port: a.port,
    uuidOrPassword: a.userInfo,
  );
  final q = _queryParams(a.query);
  // Build 2227 (Low A5): version=4.5 refuses.
  if ((q['version'] ?? '').trim().isNotEmpty &&
      !RegExp(r'^[+-]?\d+$').hasMatch(q['version']!.trim())) {
    return null;
  }
  p.snellVersion = int.tryParse(q['version'] ?? '') ?? 4;
  p.obfs = q['obfs'] ?? '';
  p.obfsPassword = q['obfs-host'] ?? q['obfs_host'] ?? q['obfsHost'] ?? '';
  p.dialMode = q['dialMode'] ?? ''; // build 2210, exact text
  p.finalMask = q['fm'] ?? ''; // build 2216, Low A1
  return p;
}

/// Mieru links (build 2075), the panel form:
///   mieru://user:pass@host:port?transport=tcp#name
/// The upstream app itself exchanges full config JSON;
/// this covers the URI form panels emit.
Profile? _mieruLink(String link) {
  // Build 2224 (Low A2): absent port defaults like
  // every other route (443, the config-binding
  // default) instead of refusing the link.
  final a = _authority(link, 'mieru', defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final cred = a.userInfo;
  final colon = cred.indexOf(':');
  // Build 2224 (Low A4): whitespace-only link
  // credentials are no credentials (the config
  // route's 2223 A7 rule, on the link route too).
  final linkUser = colon >= 0 ? cred.substring(0, colon) : cred;
  final linkPass = colon >= 0 ? cred.substring(colon + 1) : '';
  if (linkUser.trim().isEmpty || linkPass.trim().isEmpty) return null;
  final p = Profile(
    id: newProfileId(),
    protocol: Protocol.mieru,
    name: a.name,
    address: a.host,
    port: a.port,
    username: colon >= 0 ? cred.substring(0, colon) : cred,
    uuidOrPassword: colon >= 0 ? cred.substring(colon + 1) : '',
  );
  final q = _queryParams(a.query);
  // Build 2198 (2197 audit, narrow Mieru link coverage):
  // panels spell the transport three ways; all read.
  // Build 2224 (Low A4): transport trims; an SCTP
  // (or other non-TCP/UDP) transport refuses the
  // link instead of silently becoming TCP.
  // Build 2225 (Low A5): an empty transport=
  // masked protocol=sctp ('' is not null); the
  // first NON-EMPTY spelling wins and ANY
  // non-TCP/UDP spelling refuses.
  final transports = [
    q['transport'],
    q['protocol'],
    q['network'],
  ].map((v) => (v ?? '').trim().toLowerCase()).where((v) => v.isNotEmpty);
  // Build 2226 (Low A9): first valid spelling
  // wins; SCTP alone still refuses.
  final validTransports = transports.where((t) => t == 'udp' || t == 'tcp');
  if (transports.isNotEmpty && validTransports.isEmpty) return null;
  final transport = validTransports.isEmpty ? '' : validTransports.first;
  if (transport == 'udp' || transport == 'tcp') p.network = transport;
  p.dialMode = q['dialMode'] ?? ''; // build 2210, exact text
  p.finalMask = q['fm'] ?? ''; // build 2216, Low A1
  return p;
}

/// Tailscale links (build 2075): Ember's own round-trip
/// form — `tailscale://<auth-key>@tailnet#name`. The endpoint
/// needs no server address; the auth key is the credential.
/// Parsed by hand: _authority insists on a host:port, and a
/// tailnet endpoint has neither.
Profile? _tailscale(String link) {
  var rest = link.substring('tailscale://'.length);
  var name = '';
  final hash = rest.indexOf('#');
  if (hash >= 0) {
    name = _percentDecode(rest.substring(hash + 1));
    rest = rest.substring(0, hash);
  }
  // Build 2210: the round-trip form's only query
  // parameter is dialMode (profile_codec writes it);
  // build 2216 (Low A1) adds fm beside it.
  var dialMode = '';
  var finalMask = '';
  final qMark = rest.indexOf('?');
  if (qMark >= 0) {
    final params = _queryParams(rest.substring(qMark + 1));
    dialMode = params['dialMode'] ?? '';
    finalMask = params['fm'] ?? '';
    rest = rest.substring(0, qMark);
  }
  final at = rest.lastIndexOf('@');
  if (at < 0) return null;
  final key = _percentDecode(rest.substring(0, at));
  if (key.isEmpty) return null;
  return Profile(
    id: newProfileId(),
    protocol: Protocol.tailscale,
    name: name,
    tailscaleAuthKey: key,
    dialMode: dialMode,
    finalMask: finalMask,
  );
}

/// Sudoku links (build 2127, H2): Ember's own round-trip
/// form — `sudoku://<key>@host:port?aead_method=…#name`,
/// the option query keys mirroring the core's own option
/// names (option/h_sudoku.go). No cross-app link standard
/// for Sudoku exists; the profile editor is the primary
/// entry, this form exists so a Sudoku profile can be
/// shared and re-imported without losing its tuning.
Profile? _sudoku(String link) {
  final a = _authority(link, 'sudoku', defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final q = _queryParams(a.query);
  final opts = <String, dynamic>{};
  final aead = q['aead_method'] ?? '';
  if (aead.isNotEmpty) opts['aeadMethod'] = aead;
  final padMin = int.tryParse(q['padding_min'] ?? '');
  if (padMin != null) opts['paddingMin'] = padMin;
  final padMax = int.tryParse(q['padding_max'] ?? '');
  if (padMax != null) opts['paddingMax'] = padMax;
  final table = q['table_type'] ?? '';
  if (table.isNotEmpty) opts['tableType'] = table;
  final pure = q['pure_downlink'];
  if (pure == '1' || pure == 'true') opts['pureDownlink'] = true;
  if (pure == '0' || pure == 'false') opts['pureDownlink'] = false;
  final customTable = q['custom_table'] ?? '';
  if (customTable.isNotEmpty) opts['customTable'] = customTable;
  if (q['http_mask'] == '1' || q['http_mask'] == 'true') {
    opts['httpMask'] = true;
    final mode = q['http_mask_mode'] ?? '';
    if (mode.isNotEmpty) opts['httpMaskMode'] = mode;
    final host = q['http_mask_host'] ?? '';
    if (host.isNotEmpty) opts['httpMaskHost'] = host;
    final path = q['http_mask_path'] ?? '';
    if (path.isNotEmpty) opts['httpMaskPathRoot'] = path;
  }
  return Profile(
    id: newProfileId(),
    protocol: Protocol.sudoku,
    name: a.name,
    address: a.host,
    port: a.port,
    uuidOrPassword: a.userInfo,
    sudokuOptions: opts.isEmpty ? '' : jsonEncode(opts),
    dialMode: q['dialMode'] ?? '', // build 2210, exact text
    finalMask: q['fm'] ?? '', // build 2216, Low A1
  );
}

/// TrustTunnel links (2026-12-13), both shapes in the
/// wild:
///   tt://?<base64url TLV>          — the official deep
///     link endpoints hand out (DEEP_LINK.md; decoded by
///     trusttunnel_link.dart). hostname/custom_sni → SNI,
///     first addresses entry → server (one profile, one
///     server — the Throne choice), upstream http3 → quic,
///     anti_dpi, skip_verification, DER certificate → PEM.
///     A subscription-only link (no static fields) is
///     refused: Ember does not fetch TrustTunnel
///     subscriptions, and a profile with no server would
///     be a dead row.
///   tt://user:pass@host:port?…#name — the Throne/husi
///     form. Query: sni/custom_sni/server_name, quic/
///     http3/upstream_protocol, insecure/
///     skip_verification/allowInsecure, anti_dpi, fp,
///     certificate (PEM).
Profile? _trustTunnel(String link) {
  final rest = link.substring('tt://'.length);
  if (rest.startsWith('?')) {
    var payload = rest.substring(1);
    var fragmentName = '';
    final hash = payload.indexOf('#');
    if (hash >= 0) {
      fragmentName = _percentDecode(payload.substring(hash + 1));
      payload = payload.substring(0, hash);
    }
    final d = decodeTrustTunnelDeepLink(payload);
    if (d == null) return null;
    if (d.addresses.isEmpty ||
        d.username.isEmpty ||
        d.password.isEmpty ||
        (d.hostname.isEmpty && d.customSni.isEmpty)) {
      return null;
    }
    final addr = _splitHostPort(d.addresses.first);
    if (addr == null) return null;
    String? certPem;
    if (d.certificateDer != null && d.certificateDer!.isNotEmpty) {
      certPem = derChainToPem(d.certificateDer!);
      if (certPem == null) return null;
    }
    final opts = <String, dynamic>{
      if (d.upstreamProtocol == 2) 'quic': true,
      if (d.antiDpi) 'antiDpi': true,
      if (certPem != null) 'certificatePem': certPem,
      if (d.clientRandomPrefix.isNotEmpty)
        'clientRandomPrefix': d.clientRandomPrefix,
      if (d.clientRandomAuthKey.isNotEmpty)
        'clientRandomAuthKey': d.clientRandomAuthKey,
      if (d.subscriptionUrl.isNotEmpty) 'subscriptionUrl': d.subscriptionUrl,
      if (d.dnsUpstreams.isNotEmpty) 'dnsUpstreams': d.dnsUpstreams,
      if (d.hasIpv6 != null) 'hasIpv6': d.hasIpv6,
      // Build 2198 (2197 audit): endpoints past the first
      // are STORED, not dropped — the engine dials the
      // first and journals the rest (trustTunnelUnapplied
      // Fields), and the share codec carries them back.
      if (d.addresses.length > 1)
        'extraAddresses': d.addresses.skip(1).toList(),
    };
    return Profile(
      id: newProfileId(),
      protocol: Protocol.trusttunnel,
      name: d.name.isNotEmpty ? d.name : fragmentName,
      address: addr.$1,
      port: addr.$2,
      username: d.username,
      uuidOrPassword: d.password,
      security: 'tls',
      sni: d.customSni.isNotEmpty ? d.customSni : d.hostname,
      allowInsecure: d.skipVerification,
      trustTunnelOptions: opts.isEmpty ? '' : jsonEncode(opts),
    );
  }
  final a = _authority(link, 'tt', defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final cred = a.userInfo;
  final colon = cred.indexOf(':');
  if (colon <= 0 || colon == cred.length - 1) return null;
  final q = _queryParams(a.query);
  bool truthy(String? v) =>
      v == '1' || v?.toLowerCase() == 'true' || v?.toLowerCase() == 'yes';
  final opts = <String, dynamic>{
    if (truthy(q['quic']) ||
        truthy(q['http3']) ||
        q['upstream_protocol'] == 'http3')
      'quic': true,
    if (truthy(q['anti_dpi']) || truthy(q['antiDpi'])) 'antiDpi': true,
    if ((q['certificate'] ?? '').trim().isNotEmpty)
      'certificatePem': q['certificate']!.trim(),
    if ((q['client_random_prefix'] ?? '').isNotEmpty)
      'clientRandomPrefix': q['client_random_prefix'],
    if ((q['client_random_auth_key'] ?? '').isNotEmpty)
      'clientRandomAuthKey': q['client_random_auth_key'],
    // Build 2198: the fields the share codec now writes
    // (and deep links store) read back here, so a share
    // round-trip is lossless for everything except the
    // subscription URL, which is never shared.
    if ((q['quic_congestion_control'] ?? '').isNotEmpty)
      'quicCongestionControl': q['quic_congestion_control'],
    if ((q['dns_upstreams'] ?? '').isNotEmpty)
      'dnsUpstreams': q['dns_upstreams']!.split(','),
    if (q['has_ipv6'] == '0') 'hasIpv6': false,
    if (q['has_ipv6'] == '1') 'hasIpv6': true,
    if ((q['extra_addresses'] ?? '').isNotEmpty)
      'extraAddresses': q['extra_addresses']!.split(','),
  };
  final p = Profile(
    id: newProfileId(),
    protocol: Protocol.trusttunnel,
    name: a.name,
    address: a.host,
    port: a.port,
    username: cred.substring(0, colon),
    uuidOrPassword: cred.substring(colon + 1),
    security: 'tls',
    trustTunnelOptions: opts.isEmpty ? '' : jsonEncode(opts),
  );
  p.sni = q['sni'] ?? q['custom_sni'] ?? q['server_name'] ?? '';
  p.fingerprint = q['fp'] ?? q['fingerprint'] ?? '';
  if (truthy(q['insecure']) ||
      truthy(q['skip_verification']) ||
      truthy(q['allowInsecure'])) {
    p.allowInsecure = true;
  }
  p.dialMode = q['dialMode'] ?? ''; // build 2210, exact text
  p.finalMask = q['fm'] ?? ''; // build 2216, Low A1
  return p;
}

/// `host:port` / `[ipv6]:port` / bare host (port 443) —
/// the deep link's addresses entries. Null on a shape
/// with no host or an out-of-range port.
(String, int)? _splitHostPort(String value) {
  final v = value.trim();
  if (v.isEmpty) return null;
  if (v.startsWith('[')) {
    final close = v.indexOf(']');
    if (close < 0) return null;
    final host = v.substring(1, close);
    if (host.isEmpty) return null;
    if (close + 1 == v.length) return (host, 443);
    if (v[close + 1] != ':') return null;
    final port = int.tryParse(v.substring(close + 2));
    if (port == null || port < 1 || port > 65535) return null;
    return (host, port);
  }
  final colon = v.lastIndexOf(':');
  if (colon < 0) return (v, 443);
  // A bare IPv6 literal has several colons and no port.
  if (v.indexOf(':') != colon) return (v, 443);
  final host = v.substring(0, colon);
  final port = int.tryParse(v.substring(colon + 1));
  if (host.isEmpty || port == null || port < 1 || port > 65535) {
    return null;
  }
  return (host, port);
}

/// OpenConnect links (build 2075):
///   openconnect://user:pass@host:port#name
Profile? _openconnect(String link) {
  final a = _authority(link, 'openconnect', defaultPort: 443);
  if (a == null || a.host.isEmpty) return null;
  final cred = a.userInfo;
  final colon = cred.indexOf(':');
  return Profile(
    id: newProfileId(),
    protocol: Protocol.openconnect,
    name: a.name,
    address: a.host,
    port: a.port,
    username: colon >= 0 ? cred.substring(0, colon) : cred,
    uuidOrPassword: colon >= 0 ? cred.substring(colon + 1) : '',
    dialMode: _queryParams(a.query)['dialMode'] ?? '',
    finalMask: _queryParams(a.query)['fm'] ?? '', // build 2216, Low A1
  );
}

/// HTTP proxy links (build 2057, audit §6 codec drop):
///   http://user:pass@host:port#name
///   http://host:port#name
/// A plain HTTP proxy — the form panels and subscription lists
/// actually serve. Build 2223 (rescan 2222 Medium A):
/// `https://` names a TLS hop TO the proxy — it used
/// to import as plaintext, silently downgrading the
/// encryption the link promised (credentials in
/// clear). It now lands as an http profile with
/// security=tls and SNI=host; `http://` stays plain.
/// Parsed by hand like [_socks]: the no-auth form has no
/// userinfo, which [_authority] insists on.
Profile? _http(String link) {
  final scheme = link.startsWith('https://') ? 'https' : 'http';
  var main = link.substring(scheme.length + 3);
  var name = '';
  final hash = main.indexOf('#');
  if (hash >= 0) {
    name = _percentDecode(main.substring(hash + 1));
    main = main.substring(0, hash);
  }
  // Build 2210: the query is read, not discarded —
  // dialMode rides it (the only parameter the gate in
  // _parseLinkRaw lets through on an http link).
  var dialMode = '';
  var finalMask = '';
  var query = const <String, String>{};
  final q = main.indexOf('?');
  if (q >= 0) {
    final params = _queryParams(main.substring(q + 1));
    query = params;
    dialMode = params['dialMode'] ?? '';
    finalMask = params['fm'] ?? ''; // build 2215, Medium 2
    main = main.substring(0, q);
  }
  if (main.endsWith('/')) main = main.substring(0, main.length - 1);
  if (main.isEmpty) return null;

  var user = '';
  var pass = '';
  var hostPort = main;
  final at = main.lastIndexOf('@');
  if (at >= 0) {
    final cred = _percentDecode(main.substring(0, at));
    hostPort = main.substring(at + 1);
    final colon = cred.indexOf(':');
    if (colon >= 0) {
      user = cred.substring(0, colon);
      pass = cred.substring(colon + 1);
    } else {
      user = cred;
    }
  }

  String host;
  int port;
  if (hostPort.startsWith('[')) {
    final close = hostPort.indexOf(']');
    if (close < 0) return null;
    host = hostPort.substring(1, close);
    // Build 2224 (Low A2): an ABSENT port takes the
    // scheme default (https 443 / http 80), like
    // every other route; a present-but-invalid port
    // still skips (2223 A2). A path/query URL stays
    // refused by the gate in _parseLinkRaw.
    if (hostPort.length <= close + 1) {
      port = scheme == 'https' ? 443 : 80;
      return _httpProfile(
        scheme: scheme,
        name: name,
        host: host,
        port: port,
        user: user,
        pass: pass,
        dialMode: dialMode,
        finalMask: finalMask,
        query: query,
      );
    }
    if (!hostPort.substring(close + 1).startsWith(':')) {
      return null;
    }
    // Build 2223 (Low A2): a present-but-invalid
    // port (abc / 0 / 99999) skips the link — it
    // manufactured 8080, or 443 at the sanitizer,
    // dialling a server the link never named.
    final parsed = int.tryParse(hostPort.substring(close + 2).split('/').first);
    if (parsed == null || parsed < 1 || parsed > 65535) return null;
    port = parsed;
  } else {
    final colon = hostPort.lastIndexOf(':');
    if (colon < 0) {
      host = hostPort;
      port = scheme == 'https' ? 443 : 80;
    } else {
      host = hostPort.substring(0, colon);
      final parsed = int.tryParse(
        hostPort.substring(colon + 1).split('/').first,
      );
      if (parsed == null || parsed < 1 || parsed > 65535) return null;
      port = parsed;
    }
  }
  if (host.isEmpty) return null;
  return _httpProfile(
    scheme: scheme,
    name: name,
    host: host,
    port: port,
    user: user,
    pass: pass,
    dialMode: dialMode,
    finalMask: finalMask,
    query: query,
  );
}

Profile _httpProfile({
  required String scheme,
  required String name,
  required String host,
  required int port,
  required String user,
  required String pass,
  required String dialMode,
  required String finalMask,
  required Map<String, String> query,
}) {
  final profile = Profile(
    id: newProfileId(),
    protocol: Protocol.http,
    name: name,
    address: host,
    port: port,
    username: user,
    uuidOrPassword: pass,
    dialMode: dialMode,
    finalMask: finalMask,
  );
  _applyProxyTlsQuery(profile, query, forceTls: scheme == 'https');
  // Build 2223 (Medium A): the https scheme itself
  // is the TLS hop — explicit query shaping above
  // (sni/cs/…) stands, the scheme fills security
  // and the SNI default.
  if (scheme == 'https') {
    profile.security = 'tls';
    if (profile.sni.isEmpty) profile.sni = unbracketedHost(host);
  }
  return profile;
}

/// Build 2221 (Medium A-M1): the SOCKS/HTTP share
/// link's TLS hop (profile_codec's _proxyTlsQuery) —
/// security=tls + SNI and the TLS shaping set read
/// back, so export→import keeps the encryption. A
/// link without the parameters is plain, as before
/// (build 2223: an https:// scheme alone now names
/// the TLS hop itself — see [_http]).
void _applyProxyTlsQuery(
  Profile p,
  Map<String, String> q, {
  bool forceTls = false,
}) {
  // Build 2222 (rescan 2221 Low A1): the non-TCP
  // transport set rides the share link too (codec
  // _proxyTlsQuery) — type/host/path/serviceName/
  // headers/mode read back whether or not the TLS
  // hop is on; before, a ws/grpc SOCKS/HTTP profile
  // re-imported as plain tcp.
  final type = (q['type'] ?? '').trim().toLowerCase();
  if (type.isNotEmpty) p.network = type;
  if ((q['host'] ?? '').isNotEmpty) p.host = q['host']!;
  if ((q['path'] ?? '').isNotEmpty) p.path = q['path']!;
  if ((q['serviceName'] ?? '').isNotEmpty) {
    p.serviceName = q['serviceName']!;
  }
  if ((q['headers'] ?? '').isNotEmpty) {
    p.transportHeaders = q['headers']!;
  }
  if ((q['mode'] ?? '').isNotEmpty) {
    p.mode = q['mode']!.trim().toLowerCase();
  }
  // Build 2223 (Medium A): forceTls (the https
  // scheme) applies the TLS shaping set even when
  // the query carries no security= of its own.
  if (!forceTls && (q['security'] ?? '').trim().toLowerCase() != 'tls') {
    return;
  }
  p.security = 'tls';
  p.sni = q['sni'] ?? '';
  p.alpn = q['alpn'] ?? '';
  p.fingerprint = q['fp'] ?? '';
  p.echConfigList = q['ech'] ?? '';
  // Build 2222 (Low A1): cipher suites (cs), like
  // every other TLS link shape.
  p.cipherSuites = q['cs'] ?? '';
  final pin = q['pinnedPeerCertSha256'] ?? '';
  if (isValidTlsCertPin(pin)) p.tlsCertPin = pin;
  if (q['allowInsecure'] == '1' ||
      (q['allowInsecure'] ?? '').toLowerCase() == 'true') {
    p.allowInsecure = true;
  }
  p.verifyPeerCertByName = q['vcn'] ?? '';
}

/// SOCKS share links, in the forms the wild uses:
///   socks://base64(user:pass)@host:port#name   (v2rayNG SIP002-style)
///   socks://user:pass@host:port#name
///   socks://host:port#name                     (no auth)
/// Parsed by hand like ss:// — _authority insists on a userinfo part,
/// which the no-auth form does not have.
/// Build 2147 (feature #6): an ssh:// link — userinfo is
/// user[:password]; the port defaults to 22 when the link
/// carries none (the shared _authority parser requires an
/// explicit port, so the no-port shape is retried with the
/// default appended). A private key cannot ride a link; it
/// is added in the editor.
Profile? _ssh(String link) {
  // Build 2226 (Low A4): absent port is 22 on
  // every shape — bracketed IPv6 included
  // (ssh://user@[2001:db8::1] refused before).
  var a = _authority(link, 'ssh', defaultPort: 22);
  if (a == null) {
    // No userinfo: rebuild with an empty one.
    final rest = link.substring('ssh://'.length);
    if (!rest.contains('@')) {
      a = _authority('ssh://@$rest', 'ssh', defaultPort: 22);
    }
  }
  if (a == null || a.host.isEmpty) return null;
  final ui = a.userInfo;
  final cut = ui.indexOf(':');
  return Profile(
    id: newProfileId(),
    name: a.name,
    protocol: Protocol.ssh,
    address: a.host,
    port: a.port,
    sshUser: cut >= 0 ? ui.substring(0, cut) : ui,
    sshPassword: cut >= 0 ? ui.substring(cut + 1) : '',
    // Build 2227 (Low A4): pin aliases + trim.
    sshHostKeyPin: _firstTrimmed([
      _queryParams(a.query)['host_key'],
      _queryParams(a.query)['hostKey'],
      _queryParams(a.query)['host-key'],
      _queryParams(a.query)['sshHostKeyPin'],
      _queryParams(a.query)['hostKeyPin'],
    ]),
    dialMode: _queryParams(a.query)['dialMode'] ?? '',
    finalMask: _queryParams(a.query)['fm'] ?? '',
  );
}

Profile? _socks(String link) {
  final scheme = link.startsWith('socks5h://')
      ? 'socks5h'
      : link.startsWith('socks5://')
      ? 'socks5'
      : 'socks';
  var main = link.substring(scheme.length + 3);
  var name = '';
  final hash = main.indexOf('#');
  if (hash >= 0) {
    name = _percentDecode(main.substring(hash + 1));
    main = main.substring(0, hash);
  }
  // Build 2210: dialMode rides the query, exact text.
  var dialMode = '';
  var finalMask = '';
  var query = const <String, String>{};
  final q = main.indexOf('?');
  if (q >= 0) {
    final params = _queryParams(main.substring(q + 1));
    query = params;
    dialMode = params['dialMode'] ?? '';
    finalMask = params['fm'] ?? ''; // build 2215, Medium 2
    main = main.substring(0, q);
  }
  if (main.endsWith('/')) main = main.substring(0, main.length - 1);
  if (main.isEmpty) return null;

  var user = '';
  var pass = '';
  var hostPort = main;
  final at = main.lastIndexOf('@');
  if (at >= 0) {
    final rawInfo = main.substring(0, at);
    hostPort = main.substring(at + 1);
    // SIP002-style userinfo is base64(user:pass); when the userinfo
    // decodes to a credential pair use the decoding, otherwise the
    // plain percent-decoded text (user:pass or a bare username).
    final decoded = b64decode(rawInfo);
    final cred = (decoded != null && decoded.contains(':'))
        ? decoded
        : _percentDecode(rawInfo);
    final colon = cred.indexOf(':');
    if (colon >= 0) {
      user = cred.substring(0, colon);
      pass = cred.substring(colon + 1);
    } else {
      user = cred;
    }
  }

  String host;
  int port;
  // Build 2223 (rescan 2222 Low A2): a present-but-
  // invalid port skips the link — 'abc' manufactured
  // 1080, 0/99999 became 443 at the sanitizer, and
  // '[v6]x1080' (no colon) read its tail as a port.
  // Only an ABSENT port takes the 1080 default.
  if (hostPort.startsWith('[')) {
    final close = hostPort.indexOf(']');
    if (close < 0) return null;
    host = hostPort.substring(1, close);
    final tail = hostPort.substring(close + 1);
    if (tail.isEmpty) {
      port = 1080;
    } else if (tail.startsWith(':')) {
      final parsed = int.tryParse(tail.substring(1).split('/').first);
      if (parsed == null || parsed < 1 || parsed > 65535) return null;
      port = parsed;
    } else {
      return null;
    }
  } else {
    final colon = hostPort.lastIndexOf(':');
    host = colon >= 0 ? hostPort.substring(0, colon) : hostPort;
    if (colon < 0) {
      port = 1080;
    } else {
      final parsed = int.tryParse(
        hostPort.substring(colon + 1).split('/').first,
      );
      if (parsed == null || parsed < 1 || parsed > 65535) return null;
      port = parsed;
    }
  }
  if (host.isEmpty) return null;
  final profile = Profile(
    id: newProfileId(),
    protocol: Protocol.socks,
    name: name,
    address: host,
    port: port,
    uuidOrPassword: pass,
    username: user,
    dialMode: dialMode,
    finalMask: finalMask,
  );
  _applyProxyTlsQuery(profile, query);
  return profile;
}

Profile? _vmess(String link) {
  final body = link.substring('vmess://'.length);
  final decoded = b64decode(body);
  if (decoded == null) {
    // Some panels serve vmess as a plain link with a query string.
    final a = _authority(link, 'vmess', defaultPort: 443);
    if (a == null || a.host.isEmpty) return null;
    final p = Profile(
      id: newProfileId(),
      protocol: Protocol.vmess,
      name: a.name,
      address: a.host,
      port: a.port,
      uuidOrPassword: a.userInfo,
    );
    _applyTransport(p, _queryParams(a.query));
    return p;
  }
  try {
    final j = (jsonDecode(decoded) as Map).cast<String, dynamic>();
    // Build 2226 (Low A1): a present-invalid port
    // refuses (abc/0/99999/443.5 manufactured 443);
    // a slash/space address is not a host. Absent
    // port still defaults 443.
    final vmessAddress = (j['add'] as String? ?? '').trim();
    if (vmessAddress.isEmpty ||
        vmessAddress.contains('/') ||
        vmessAddress.contains(RegExp(r'\s'))) {
      return null;
    }
    final rawVmessPort = j['port'];
    final vmessPort =
        (rawVmessPort == null ||
            (rawVmessPort is String && rawVmessPort.trim().isEmpty))
        ? 443
        : _jsonPortStrict(rawVmessPort);
    if (vmessPort == null) return null;
    // Build 2227 (Low A5): fractional aid refuses.
    final rawAid = j['aid'];
    if (rawAid is num && rawAid != rawAid.toInt()) return null;
    if (rawAid is String &&
        rawAid.trim().isNotEmpty &&
        !RegExp(r'^[+-]?\d+$').hasMatch(rawAid.trim())) {
      return null;
    }
    final p = Profile(
      id: newProfileId(),
      protocol: Protocol.vmess,
      name: j['ps'] as String? ?? '',
      address: vmessAddress,
      port: vmessPort,
      uuidOrPassword: j['id'] as String? ?? '',
      // Build 2217 (Low A1): VMess net/type/tls fold —
      // net=GRPC missed the serviceName split below and
      // tls=TLS coerced at the sanitizer.
      network: (j['net'] as String? ?? 'tcp').trim().toLowerCase(),
      headerType: (j['type'] as String? ?? '').trim().toLowerCase(),
      host: j['host'] as String? ?? '',
      path: j['path'] as String? ?? '',
      security: (j['tls'] as String? ?? '').trim().toLowerCase(),
      // Build 2226 (Low A2): alias spellings +
      // whitespace trim (sni/fp/pin padded stored).
      // Build 2227 (Low A2): invalid canonical
      // falls back to a valid alias (VMess route).
      sni: _firstValid([
        j['sni'],
        j['peer'],
        j['servername'],
        j['serverName'],
        j['server_name'],
        j['custom_sni'],
      ], isPlausibleSniHost),
      alpn: j['alpn'] as String? ?? '',
      fingerprint: _firstValid([
        j['fp'],
        j['fingerprint'],
      ], isValidUtlsFingerprint),
      cipherSuites: _firstValid([
        j['cipherSuites'],
        j['cs'],
      ], isValidCipherSuites),
      dialMode: _firstValid([
        j['dialMode'],
        j['dial-mode'],
      ], isValidDialModeShape),
      finalMask: _firstValid([
        j['finalMask'],
        j['fm'],
        j['final-mask'],
      ], isValidFinalMaskShape),
      // VMess aid/scy/ech (build 2057, audit §6 codec drops):
      // the JSON's own fields — `aid` may be a number or a
      // string in the wild, and an absent one is 0, NOT the
      // port default `_vmessInt` carries. `scy` defaults to
      // 'auto' at build time, so an absent value reads as ''
      // here.
      aid: j['aid'] is num
          ? (j['aid'] as num).toInt()
          : int.tryParse('${j['aid'] ?? ''}') ?? 0,
      scy: j['scy'] as String? ?? '',
      echConfigList: _firstValid([
        j['echConfigList'],
        j['ech'],
      ], isValidEchShape),
    );
    if (p.network == 'grpc') {
      p.serviceName = p.path;
    }
    // Build 2095 (audit 4b-2): mode reads unconditionally,
    // and the JSON's authority/REALITY/flow fields land —
    // the writer has carried some of these for other
    // protocols; the VMess JSON reader dropped them all.
    p.mode = (j['mode'] as String? ?? '').trim().toLowerCase();
    p.grpcAuthority = j['authority'] as String? ?? '';
    p.publicKey = _firstValid([
      j['pbk'],
      j['publicKey'],
    ], _validRealityPublicKey);
    p.shortId = _firstValid([j['sid'], j['shortId']], _validRealityShortId);
    p.spiderX = j['spx'] as String? ?? '';
    p.pqv = j['pqv'] as String? ?? '';
    p.flow = j['flow'] as String? ?? '';
    // Build 2149 (diagnosis D3): the vmess JSON's own
    // allowInsecure / insecure are honoured like a link's.
    // Build 2227 (Low A2): an invalid canonical
    // insecure spelling must not mask the alias.
    for (final v in [j['allowInsecure'], j['insecure'], j['allow_insecure']]) {
      if (v == true || v == 1 || (v is String && boolFlagValue(v))) {
        p.allowInsecure = true;
        break;
      }
    }
    // TLS certificate pin (build 2047): the vmess JSON carries
    // the core's own field name; a valid value is kept, anything
    // else reads as no pin, as before.
    final rawPin = _firstValid([
      j['pinSHA256'],
      j['pinnedPeerCertSha256'],
    ], isValidTlsCertPin);
    if (isValidTlsCertPin(rawPin)) p.tlsCertPin = rawPin;
    // Anti-filter shaping (build 2057, audit §6 codec drop):
    // the codec writes the af* options into this same JSON, so
    // a shared VMess profile keeps them.
    p.afUnfilter = j['afUnfilter'] == true;
    p.afEch = j['afEch'] == true;
    p.afMixedSni = j['afMixedSni'] == true;
    p.afTcpNoise = j['afTcpNoise'] == true;
    p.afFragment = j['afFragment'] as String? ?? '';
    // Build 2198: the fields profile_codec now writes
    // into the VMess JSON read back here.
    if (j['extra'] is String) p.xhttpExtra = j['extra'] as String;
    final vmessEd = j['ed'];
    if (vmessEd is num && vmessEd != vmessEd.toInt()) return null;
    if (vmessEd is num && vmessEd > 0) p.wsEarlyData = vmessEd.toInt();
    if (j['headers'] is String) {
      p.transportHeaders = j['headers'] as String;
    }
    final vmessMux = j['mux'];
    if (vmessMux == 'on' || vmessMux == 'off') p.muxOverride = vmessMux;
    final vmessVcn = _firstValid([
      j['vcn'],
      j['verifyPeerCertByName'],
    ], isPlausibleSniHost);
    if (vmessVcn.isNotEmpty) {
      p.verifyPeerCertByName = vmessVcn;
      p.allowInsecure = true;
    }
    final vmessMuxConc = j['muxConcurrency'];
    if (vmessMuxConc is num && vmessMuxConc != vmessMuxConc.toInt()) {
      return null;
    }
    if (vmessMuxConc is num && vmessMuxConc > 0) {
      p.muxConcurrency = vmessMuxConc.toInt().clamp(1, 16);
    }
    // Build 2215 (A2): KCP tuning + TCP header detail.
    int vmessTuning(String key, int current) {
      final v = j[key];
      final n = v is num ? v.toInt() : int.tryParse('${v ?? ''}');
      return n != null && n > 0 ? n : current;
    }

    p.kcpMtu = vmessTuning('kcpMtu', p.kcpMtu);
    p.kcpTti = vmessTuning('kcpTti', p.kcpTti);
    p.kcpUplinkCapacity = vmessTuning('kcpUplinkCapacity', p.kcpUplinkCapacity);
    p.kcpDownlinkCapacity = vmessTuning(
      'kcpDownlinkCapacity',
      p.kcpDownlinkCapacity,
    );
    if (j['tcpHeaderMethod'] is String) {
      p.tcpHeaderMethod = j['tcpHeaderMethod'] as String;
    }
    if (j['tcpHeaderHeaders'] is String) {
      p.tcpHeaderHeaders = j['tcpHeaderHeaders'] as String;
    }
    if (j['tcpHeaderResponse'] is String) {
      p.tcpHeaderResponse = j['tcpHeaderResponse'] as String;
    }
    return p.address.isEmpty ? null : p;
  } catch (_) {
    return null;
  }
}

Profile? _shadowsocks(String link) {
  final rest = link.substring('ss://'.length);
  var main = rest;
  var name = '';
  final hash = rest.indexOf('#');
  if (hash >= 0) {
    name = _percentDecode(rest.substring(hash + 1));
    main = rest.substring(0, hash);
  }
  var plugin = '';
  var dialMode = '';
  var finalMask = '';
  final q = main.indexOf('?');
  if (q >= 0) {
    final params = _queryParams(main.substring(q + 1));
    plugin = params['plugin'] ?? '';
    // Build 2210: dialMode exact text beside plugin.
    dialMode = params['dialMode'] ?? '';
    finalMask = params['fm'] ?? ''; // build 2215, Medium 2
    main = main.substring(0, q);
  }
  String? method;
  String? password;
  String? host;
  int? port;

  bool splitAuthority(String s) {
    final at = s.lastIndexOf('@');
    if (at < 0) return false;
    final cred = s.substring(0, at);
    final hostPort = s.substring(at + 1);
    final credColon = cred.indexOf(':');
    if (credColon < 0) return false;
    // Build 2224 (Low A2): an absent SS port takes
    // the protocol default 8388; bracketed IPv6
    // without a port is a host, not a port split.
    // Build 2225 (Low A3): a path after the host
    // (host.example/extra, [v6]/path) is a path,
    // not part of the host — it imported whole
    // as the address before.
    if (hostPort.startsWith('[')) {
      final close = hostPort.indexOf(']');
      if (close < 0) return false;
      final tail = hostPort.substring(close + 1);
      if (tail.isNotEmpty && !tail.startsWith(':') && !tail.startsWith('/')) {
        return false;
      }
      method = cred.substring(0, credColon);
      password = cred.substring(credColon + 1);
      host = hostPort.substring(1, close);
      port = (tail.isEmpty || tail.startsWith('/'))
          ? 8388
          : int.tryParse(tail.substring(1).split('/').first);
      return true;
    }
    final authority = hostPort.split('/').first;
    final colon = authority.lastIndexOf(':');
    method = cred.substring(0, credColon);
    password = cred.substring(credColon + 1);
    if (colon < 0) {
      host = authority;
      port = 8388;
    } else {
      host = authority.substring(0, colon).removeSurroundingBrackets();
      port = int.tryParse(authority.substring(colon + 1));
    }
    return true;
  }

  bool parsed = false;
  // SIP002: ss://base64(method:password)@host:port — decode userinfo only.
  if (main.contains('@')) {
    final at = main.lastIndexOf('@');
    final userInfo = main.substring(0, at);
    final decoded = b64decode(userInfo);
    if (decoded != null && decoded.contains(':')) {
      parsed = splitAuthority('$decoded@${main.substring(at + 1)}');
    }
    if (!parsed) parsed = splitAuthority(main);
  }
  // Legacy: the whole authority is base64.
  if (!parsed) {
    final decoded = b64decode(main);
    if (decoded != null) parsed = splitAuthority(decoded);
  }
  final m = method;
  final pw = password;
  final h = host;
  final pt = port;
  if (!parsed ||
      m == null ||
      pw == null ||
      h == null ||
      h.isEmpty ||
      pt == null ||
      pt < 1 ||
      pt > 65535) {
    return null;
  }
  return Profile(
    id: newProfileId(),
    protocol: Protocol.shadowsocks,
    name: name,
    address: h,
    port: pt,
    uuidOrPassword: pw,
    method: m,
    plugin: plugin,
    dialMode: dialMode,
    finalMask: finalMask,
  );
}

extension on String {
  String removeSurroundingBrackets() =>
      startsWith('[') && endsWith(']') ? substring(1, length - 1) : this;
}
