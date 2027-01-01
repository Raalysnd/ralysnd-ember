/// Fetches subscription bodies and parses the traffic/expiry headers
/// (port of the Ralysnd client's Kotlin SubFetcher).

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'iran_features_2147.dart';
import 'link_parser.dart';
import 'profile_validation.dart';
import 'sha256.dart';
import 'xray_models.dart';

class SubResult {
  final List<Profile> profiles;
  final int uploadBytes;
  final int downloadBytes;
  final int totalBytes;
  final int expireEpochSec;
  final String? suggestedName;

  /// True when the primary URL failed and the subscription's
  /// fallback URL served the body instead (build 2050).
  final bool usedFallback;

  /// Build 2147 (features #18/#21b): the distinct link
  /// schemes in the body that NO engine in Ember serves —
  /// they were skipped at parse, and the refresh journals
  /// them by name instead of dropping them in silence.
  final List<String> unsupportedSchemes;

  /// Build 2169 (mobile analysis L-5): the schemes of the
  /// body's lines that carry a SUPPORTED scheme yet fail
  /// to parse — one entry per corrupt line, so the refresh
  /// can journal the count and the per-scheme tally beside
  /// [unsupportedSchemes]. The lines themselves are never
  /// carried: they hold credentials. Until 2168 these
  /// lines vanished silently and a subscription's profile
  /// set could shrink with no trace anywhere.
  final List<String> corruptSchemes;
  const SubResult({
    required this.profiles,
    this.uploadBytes = 0,
    this.downloadBytes = 0,
    this.totalBytes = 0,
    this.expireEpochSec = 0,
    this.suggestedName,
    this.usedFallback = false,
    this.unsupportedSchemes = const [],
    this.corruptSchemes = const [],
  });
}

/// Build 2169 (mobile analysis L-5): the schemes of the
/// lines in [body] that carry a SUPPORTED scheme yet fail
/// to parse — the mirror of [unsupportedSchemesInBody]'s
/// scan (the raw lines, then the base64-decoded text when
/// the body is a blob), with [parseLink] as the authority
/// on what actually parses. One entry per corrupt line.
/// Pure string work apart from the parser calls; the
/// fetcher computes it beside the 2147 accounting.
List<String> corruptSupportedSchemesInBody(String body) {
  final found = <String>[];
  void scan(String text) {
    for (final line in text.split(RegExp(r'[\r\n]'))) {
      final scheme = linkSchemeOf(line);
      if (scheme == null || !kSupportedLinkSchemes.contains(scheme)) {
        continue;
      }
      // Build 2169 (adversarial F-4, refined by R2-3):
      // mirror parseLink's own 2097 C-L8 line for http(s)
      // lines. A URL carrying a path beyond the root or a
      // query is a subscription ENDPOINT — parseLink
      // refuses it by design, and counting it here would
      // journal a false damage alarm on aggregate feeds
      // that nest subscription URLs. A BARE-authority
      // http line is a proxy-config candidate: parseLink
      // decides below, and a malformed one is real damage
      // this ledger exists to name.
      if (scheme == 'http' || scheme == 'https') {
        final uri = Uri.tryParse(line.trim());
        if (uri != null &&
            ((uri.path.isNotEmpty && uri.path != '/') || uri.hasQuery)) {
          continue;
        }
      }
      var parses = false;
      try {
        parses = parseLink(line.trim()) != null;
      } catch (_) {
        // A parser throw is a corrupt line too (the same
        // fault isolation parseLinksDetailed applies).
        parses = false;
      }
      if (!parses) found.add(scheme);
    }
  }

  scan(body);
  if (found.isEmpty && !body.contains('://')) {
    final decoded = b64decode(body);
    if (decoded != null && decoded != body) scan(decoded);
  }
  return found;
}

/// Why a subscription fetch failed (build 2050, audit C-2):
/// until now every failure — a 403, a dead DNS name, a
/// self-signed certificate, an unparseable body — collapsed
/// into one generic "Update failed" at all four call sites,
/// and the real exception was discarded unlogged. The kinds
/// below are what the UI now shows, each with its own words.
enum SubFetchErrorKind {
  http,
  certificate,
  dns,
  timeout,
  network,
  format,
  invalidUrl,
}

/// A subscription fetch failure with a user-ready, specific
/// message. [certSha256] carries the SHA-256 of the
/// certificate the server presented when [kind] is
/// [SubFetchErrorKind.certificate], so the add sheet can offer
/// "trust this certificate" and retry with it pinned.
class SubFetchException implements Exception {
  final SubFetchErrorKind kind;
  final String message;
  final int? statusCode;
  final String? certSha256;
  final Object? cause;
  const SubFetchException({
    required this.kind,
    required this.message,
    this.statusCode,
    this.certSha256,
    this.cause,
  });

  @override
  String toString() => message;
}

/// The shape of a body that parsed to zero profiles (build
/// 2050, audit F-H12): panels answer different formats by path
/// and User-Agent, and "no profiles" never told the user WHICH
/// format came back. Detection is pure and unit-tested.
enum SubBodyFormat { empty, html, clash, singBox, jsonUnknown, unknown }

/// Classifies a body [parseSubscription] could not read.
SubBodyFormat detectSubBodyFormat(String body) {
  final t = body.trim();
  if (t.isEmpty) return SubBodyFormat.empty;
  if (t.startsWith('<')) return SubBodyFormat.html;
  // Clash YAML is served bare: a top-level `proxies:` list is
  // its unmistakable marker.
  if (RegExp(r'(^|\n)proxies\s*:').hasMatch(t) || t.contains('mixed-port:')) {
    return SubBodyFormat.clash;
  }
  if (t.startsWith('{') || t.startsWith('[')) {
    try {
      final doc = jsonDecode(t);
      final maps = <Map>[
        if (doc is Map) doc,
        if (doc is List) ...doc.whereType<Map>(),
      ];
      for (final m in maps) {
        final outs = m['outbounds'];
        // sing-box names the kind `type`; Xray JSON uses
        // `protocol` — and Xray JSON never reaches this
        // detector, because the parser reads it first.
        if (outs is List &&
            outs.any(
              (o) =>
                  o is Map &&
                  o.containsKey('type') &&
                  !o.containsKey('protocol'),
            )) {
          return SubBodyFormat.singBox;
        }
      }
    } catch (_) {
      // Not JSON at all; the generic word below covers it.
    }
    return SubBodyFormat.jsonUnknown;
  }
  return SubBodyFormat.unknown;
}

/// The user-facing words for a body that held no readable
/// profiles — naming the format when one is recognizable.
String emptyBodyMessage(SubBodyFormat format) => switch (format) {
  SubBodyFormat.empty => 'The subscription server answered with an empty body.',
  SubBodyFormat.html =>
    'The server returned a web page, not a subscription — '
        'the link may be expired or need a sign-in. Check the link.',
  // Build 2245 (feature 8): Clash and sing-box bodies ARE
  // read now (clash_import.dart / json_import_2245.dart) —
  // reaching this message means the document held no node
  // Ember can import, and the words say that instead of
  // the pre-2245 format refusal.
  SubBodyFormat.clash =>
    'The server returned a Clash config, but it held no '
        'configs Ember can read. Check the link, or use the '
        'panel\u2019s subscription (/sub/) link.',
  SubBodyFormat.singBox =>
    'The server returned a sing-box config, but it held no '
        'configs Ember can read. Check the link, or use the '
        'panel\u2019s subscription (/sub/) link.',
  SubBodyFormat.jsonUnknown =>
    'The server returned JSON Ember cannot read as a '
        'subscription — use the panel\u2019s subscription (/sub/) link.',
  SubBodyFormat.unknown => 'The subscription held no configs Ember can read.',
};

/// Maps a raw fetch failure to a typed, user-ready exception
/// (build 2050, audit C-2). Pure and unit-tested; the fetcher
/// routes every throw through here.
SubFetchException classifyFetchError(
  Object e, {
  required String host,
  String? certSha256,
}) {
  if (e is SubFetchException) return e;
  if (e is HandshakeException ||
      e is CertificateException ||
      e is TlsException) {
    return SubFetchException(
      kind: SubFetchErrorKind.certificate,
      message:
          'The certificate of $host is not trusted — it is '
          'self-signed, expired, or issued for another name.',
      certSha256: certSha256,
      cause: e,
    );
  }
  if (e is TimeoutException) {
    return SubFetchException(
      kind: SubFetchErrorKind.timeout,
      message: 'The server at $host took too long to answer.',
      cause: e,
    );
  }
  if (e is SocketException) {
    final m = e.message.toLowerCase();
    if (m.contains('failed host lookup') ||
        m.contains('name or service not known') ||
        m.contains('nodename nor servname') ||
        m.contains('temporary failure in name resolution') ||
        m.contains('no address associated')) {
      return SubFetchException(
        kind: SubFetchErrorKind.dns,
        message:
            'Could not resolve $host on this network — check '
            'the address, or pin the host under Settings \u2192 '
            'Custom DNS hosts.',
        cause: e,
      );
    }
    return SubFetchException(
      kind: SubFetchErrorKind.network,
      message: 'Could not reach $host: ${e.message}',
      cause: e,
    );
  }
  if (e is HttpException) {
    return SubFetchException(
      kind: SubFetchErrorKind.network,
      message: 'Fetch from $host failed: ${e.message}',
      cause: e,
    );
  }
  return SubFetchException(
    kind: SubFetchErrorKind.network,
    message: 'Subscription fetch failed: $e',
    cause: e,
  );
}

/// The words a call site shows for a failed subscription
/// operation (build 2050, audit C-2): the fetcher's specific
/// message when there is one, [fallback] otherwise.
String subFetchErrorText(Object e, {required String fallback}) =>
    e is SubFetchException ? e.message : fallback;

/// Extra request headers a panel may require, one per line
/// as `Name: value` (build 2051, audit F-H13 remainder — the
/// arbitrary custom-headers map 2050 left out: HWID and the
/// fallback URL shipped then; the map itself had no model
/// field or UI). Pure and unit-tested.
///
/// Rules, enforced so a bad line can never silently change
/// what the fetcher sends: blank lines are skipped; the name
/// must be a valid HTTP token; the value must be non-empty;
/// `User-Agent` is rejected — the app fixes its own UA and
/// the fetcher drops a `user-agent` entry anyway, so
/// accepting it here would be a silent lie; a repeated name
/// (case-insensitive) keeps the LAST value; at most 10
/// headers — a panel needs one or two.
({Map<String, String> headers, String? error}) parseCustomHeaders(String text) {
  final headers = <String, String>{};
  final seenNames = <String>{};
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.isEmpty) continue;
    final colon = line.indexOf(':');
    if (colon <= 0) {
      return (
        headers: const {},
        error:
            'Line ${i + 1}: write headers as "Name: value" — '
            'this line has no colon.',
      );
    }
    final name = line.substring(0, colon).trim();
    final value = line.substring(colon + 1).trim();
    if (!RegExp(r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$").hasMatch(name)) {
      return (
        headers: const {},
        error: 'Line ${i + 1}: "$name" is not a valid header name.',
      );
    }
    if (name.toLowerCase() == 'user-agent') {
      return (
        headers: const {},
        error:
            'Line ${i + 1}: User-Agent is set by the app and '
            'cannot be changed here.',
      );
    }
    if (value.isEmpty) {
      return (
        headers: const {},
        error: 'Line ${i + 1}: "$name" has no value after the colon.',
      );
    }
    if (seenNames.length >= 10 && !seenNames.contains(name.toLowerCase())) {
      return (
        headers: const {},
        error: 'At most 10 extra headers — remove some lines.',
      );
    }
    seenNames.add(name.toLowerCase());
    // A repeated name (any casing) keeps the LAST value and
    // the last spelling — the map holds one entry per header,
    // so the fetcher can never send the same header twice.
    headers.removeWhere((k, _) => k.toLowerCase() == name.toLowerCase());
    headers[name] = value;
  }
  return (headers: headers, error: null);
}

/// The fetch [XrayController] runs for a subscription; a
/// typedef so tests can inject a fake (build 2050, audit
/// F-M20 — the fetcher previously had no seam and no tests).
typedef SubscriptionFetcher = Future<SubResult> Function(
  String url, {
  // Build 2205 (scan 85): the per-subscription cleartext
  // confirm, threaded to fetchSubscription. Build 2207
  // (rescan LB-1): the FALLBACK address carries its own
  // confirm — one bool for two addresses let an edited
  // http fallback ride the primary's confirm.
  bool allowCleartext,
  bool allowCleartextFallback,
  String certPin,
  String hwid,
  Map<String, String> headers,
  String fallbackUrl,
  Map<String, String> hosts,
});

/// A built-in subscription preset (build 2032): a public feed
/// the user may add with one tap. Presets are VISIBLE and
/// opt-in — nothing here is fetched until the user adds it,
/// and it then lives as an ordinary subscription they can
/// delete. (The pool lesson: a hidden fallback pool silently
/// swapping a user's servers is never acceptable.)
class SubPreset {
  const SubPreset(this.name, this.url, this.note);
  final String name;
  final String url;
  final String note;
}

/// The v2go feeds (Danialsamadi/v2go, GPL-3.0): public configs
/// live-tested hourly by the publisher and republished only
/// while they carry traffic. Third-party servers of unknown
/// operators — useful for circumvention, never for trust.
const v2goPresets = <SubPreset>[
  SubPreset(
    'v2go — All verified',
    'https://raw.githubusercontent.com/Danialsamadi/v2go/main/AllConfigsSub.txt',
    'Every config that passed the publisher\u2019s last hourly live test.',
  ),
  SubPreset(
    'v2go — Cloudflare only',
    'https://raw.githubusercontent.com/Danialsamadi/v2go/main/Splitted-By-Protocol/cloudflare.txt',
    'Only configs whose endpoint is a Cloudflare address.',
  ),
  SubPreset(
    'v2go — VLESS only',
    'https://raw.githubusercontent.com/Danialsamadi/v2go/main/Splitted-By-Protocol/vless.txt',
    'The verified pool, VLESS configs only.',
  ),
  SubPreset(
    'v2go — VMess only',
    'https://raw.githubusercontent.com/Danialsamadi/v2go/main/Splitted-By-Protocol/vmess.txt',
    'The verified pool, VMess configs only.',
  ),
  SubPreset(
    'v2go — Trojan only',
    'https://raw.githubusercontent.com/Danialsamadi/v2go/main/Splitted-By-Protocol/trojan.txt',
    'The verified pool, Trojan configs only.',
  ),
  SubPreset(
    'v2go — Shadowsocks only',
    'https://raw.githubusercontent.com/Danialsamadi/v2go/main/Splitted-By-Protocol/ss.txt',
    'The verified pool, Shadowsocks configs only.',
  ),
  SubPreset(
    'v2go — Hysteria2 only',
    'https://raw.githubusercontent.com/Danialsamadi/v2go/main/Splitted-By-Protocol/hy2.txt',
    'The verified pool, Hysteria2 configs only.',
  ),
];

/// Fetches [url] and parses the result.
///
/// Build 2050 (audit C-2/C-3, F-H11/F-H12/F-H13): every failure
/// throws a [SubFetchException] with a specific, user-ready
/// message — never a raw exception for the UI to swallow. The
/// trust knobs are all scoped to THIS subscription:
/// - [certPin]: the SHA-256 of the one certificate to trust
///   for this subscription's host when the system chain rejects
///   it (a self-signed panel cert). Nothing global accepts it.
/// - [hwid]: sent as the `x-hwid` header when non-empty.
/// - [headers]: extra request headers (the fixed User-Agent is
///   the app's and cannot be overridden — panels pick the
///   response format by it).
/// - [hosts]: the user's custom DNS hosts (build 2041) — when
///   the URL's host is pinned there, the connection is made to
///   the pinned address with the name kept for TLS, so a
///   DNS-poisoned name still fetches.
/// - [fallbackUrl]: tried once when the primary fails with a
///   network error, a timeout, a DNS failure, or a 5xx.
/// Build 2147 (feature #1): the active session's local
/// proxy directive for subscription fetches ('SOCKS
/// 127.0.0.1:<port>'), maintained by XrayController while a
/// session is up and the fetchViaTunnel gate is on. '' =
/// direct fetches, as in every earlier build.
String subFetchProxyDirective = '';

/// Build 2205 round 2 (scan 47): the session inbound's
/// login beside [subFetchProxyDirective] — loopback auth
/// is default-on, so every fetch riding the directive
/// must present the pair or the proxy refuses it.
/// Maintained by the same controller sync; '' = no auth.
String subFetchProxyUser = '';
String subFetchProxyPass = '';

/// Build 2230 (#13): strict fetch policy latch, maintained by
/// XrayController beside [subFetchProxyDirective]: while true,
/// subscription fetches refuse to go direct (no tunnel session
/// carries them). Default false = today's behaviour.
bool strictFetchBlock = false;

/// Apply the fetch-via-tunnel directive + credentials to
/// [client] (scan 47): the ONE place the SOCKS directive
/// and its login are wired, shared by the subscription
/// fetcher and both rule-set fetchers.
void applySubFetchProxy(HttpClient client) {
  if (subFetchProxyDirective.isEmpty) return;
  client.findProxy = (_) => subFetchProxyDirective;
  final m = RegExp(r'^(?:SOCKS|PROXY) (.+):(\d+)$')
      .firstMatch(subFetchProxyDirective.trim());
  if (m != null && subFetchProxyUser.isNotEmpty) {
    client.addProxyCredentials(
      m.group(1)!,
      int.parse(m.group(2)!),
      '',
      HttpClientBasicCredentials(subFetchProxyUser, subFetchProxyPass),
    );
  }
}

Future<SubResult> fetchSubscription(
  String url, {
  // Build 2205 (scan 85): a plain-http subscription URL
  // sends its bearer token and receives every credential
  // in clear text. Refused by default (loopback excepted
  // — a local panel never crosses the network); a caller
  // may pass true only after the user explicitly confirms
  // the cleartext risk for that subscription.
  bool allowCleartext = false,
  // Build 2207 (rescan LB-1): [allowCleartext] covers
  // [url] ONLY; the fallback address needs its own
  // explicit confirm, bound to that exact address by
  // the caller. Default false = fail closed.
  bool allowCleartextFallback = false,
  String certPin = '',
  String hwid = '',
  Map<String, String> headers = const {},
  String fallbackUrl = '',
  Map<String, String> hosts = const {},
  Duration responseTimeout = const Duration(seconds: 30),
}) async {
  // Build 2230 (#13): strict fetch policy — fail closed
  // instead of fetching direct while no tunnel carries it.
  if (strictFetchBlock && subFetchProxyDirective.isEmpty) {
    throw const SubFetchException(
      kind: SubFetchErrorKind.network,
      message:
          'Strict fetch policy: subscription fetches only run '
          'through the tunnel — connect first, or turn the '
          'policy off in Settings.',
    );
  }
  final uri = _validateSubUrl(url, allowCleartext: allowCleartext);
  try {
    return await _fetchOnce(
      uri,
      allowCleartext: allowCleartext,
      certPin: certPin,
      hwid: hwid,
      headers: headers,
      hosts: hosts,
      responseTimeout: responseTimeout,
    );
  } on SubFetchException catch (e) {
    final fb = fallbackUrl.trim();
    final worthRetry =
        e.kind == SubFetchErrorKind.network ||
        e.kind == SubFetchErrorKind.timeout ||
        e.kind == SubFetchErrorKind.dns ||
        (e.kind == SubFetchErrorKind.http && (e.statusCode ?? 0) >= 500);
    if (fb.isEmpty || !worthRetry || fb == url) rethrow;
    // One attempt on the fallback; ITS error is the fresher
    // truth when it also fails, so it is what propagates.
    final result = await _fetchOnce(
      // Build 2207 (rescan LB-1): the fallback validates
      // against ITS OWN confirm, never the primary's.
      _validateSubUrl(fb, allowCleartext: allowCleartextFallback),
      allowCleartext: allowCleartextFallback,
      certPin: certPin,
      hwid: hwid,
      headers: headers,
      hosts: hosts,
      responseTimeout: responseTimeout,
    );
    return SubResult(
      profiles: result.profiles,
      uploadBytes: result.uploadBytes,
      downloadBytes: result.downloadBytes,
      totalBytes: result.totalBytes,
      expireEpochSec: result.expireEpochSec,
      suggestedName: result.suggestedName,
      usedFallback: true,
      unsupportedSchemes: result.unsupportedSchemes,
      corruptSchemes: result.corruptSchemes,
    );
  }
}

/// Build 2207 (rescan LB-1): is [url] a plain-http
/// address (any scheme casing — `HTTP://` used to slip
/// the startsWith('http://') confirm guards and fail
/// only deep in the fetcher)? The one predicate every
/// cleartext-confirm guard reads. Pure.
bool isCleartextHttpUrl(String url) =>
    Uri.tryParse(url.trim())?.scheme == 'http';

bool _isLoopbackHost(String host) {
  final h = host.toLowerCase();
  return h == 'localhost' || h == '127.0.0.1' || h == '::1';
}

bool _sameOrigin(Uri a, Uri b) =>
    a.scheme == b.scheme &&
    a.host.toLowerCase() == b.host.toLowerCase() &&
    a.port == b.port;

/// Build 2208 (rescan LB7-1): may a redirect hop land on
/// [next]? dart:io's automatic following re-validated
/// nothing, so an https subscription/ruleset whose server
/// (or an open redirector on it) answered 302 to plain
/// http was fetched cleartext — configs/rules MITM-
/// replaceable, x-hwid/custom headers re-sent unencrypted
/// — bypassing the exact-address cleartext confirm. The
/// updater fixed this class for the APK download
/// (ember_updater.dart _openGetChecked: manual hops,
/// per-hop policy); this is the same shape for the
/// subscription + ruleset fetchers. Pure.
///
/// Policy, re-checked on EVERY hop:
/// - only http/https naming a host;
/// - https never downgrades to http, loopback included —
///   a confirm was never given for the redirect target,
///   and the target was not the address the user saw;
/// - a plain-http hop is allowed only when the ORIGINAL
///   address was itself plain http, the hop stays on that
///   exact origin (the confirmed address's host:port —
///   a redirect to another http host is an unconfirmed
///   cleartext address), and either the cleartext confirm
///   covers the original or the origin is loopback (the
///   standing loopback exemption).
bool redirectHopAllowed({
  required Uri original,
  required Uri current,
  required Uri next,
  required bool allowCleartext,
}) {
  if ((next.scheme != 'http' && next.scheme != 'https') || next.host.isEmpty) {
    return false;
  }
  if (next.scheme == 'https') return true;
  // Plain-http hop: never a downgrade from https, at any
  // point in the chain (http -> https -> http included).
  if (original.scheme == 'https' || current.scheme == 'https') {
    return false;
  }
  if (!_sameOrigin(original, next)) return false;
  return allowCleartext || _isLoopbackHost(next.host);
}

/// Build 2208 (rescan LB7-1): may the sensitive request
/// headers (x-hwid, custom subscription headers) ride a
/// hop to [next]? Only to the original host — a redirect
/// to another host (the CDN shape) must not carry the
/// panel's headers there; dart:io strips Authorization
/// itself but re-sends everything else. An http -> https
/// upgrade on the same host keeps them (encrypted now).
/// Pure.
bool redirectHeadersMayRide({required Uri original, required Uri next}) =>
    original.host.toLowerCase() == next.host.toLowerCase();

/// Build 2208 (rescan LB7-1): a redirect chain the policy
/// refused (downgrade / unconfirmed cleartext / bad
/// target / too many hops / missing Location). Callers
/// map it to their own user-ready error type; the
/// refusal happens BEFORE any socket to the refused hop
/// opens, so no header ever rides it.
class CheckedRedirectRefusal implements Exception {
  final String message;
  final int? statusCode;
  const CheckedRedirectRefusal(this.message, {this.statusCode});
  @override
  String toString() => message;
}

/// Build 2208 round 2 (rescan lane D, F2): the byte budget
/// for a discarded response body (a redirect hop's, an
/// error answer's). The body is never read for content, so
/// draining it to completion only burns data/radio against
/// a server that streams full-rate on every hop; past this
/// budget the subscription is cancelled instead. 64 KiB is
/// far above any real redirect/error page.
const discardedBodyDrainCapBytes = 64 * 1024;

/// Build 2208 round 2 (rescan lane D, F2): discards
/// [response]'s body under BOTH bounds — at most
/// [discardedBodyDrainCapBytes] bytes and at most
/// [timeout] of wall time — then cancels the subscription
/// rather than draining to completion. Never throws: a
/// body that errors, stalls or floods must not hang or
/// fail the fetch that is discarding it (the caller
/// force-closes the client on its own error paths).
Future<void> drainDiscardedBodyBounded(
  HttpClientResponse response, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final done = Completer<void>();
  var bytes = 0;
  late final StreamSubscription<List<int>> sub;
  late final Timer timer;
  void finish() {
    timer.cancel();
    if (!done.isCompleted) done.complete();
  }

  timer = Timer(timeout, () {
    unawaited(sub.cancel());
    finish();
  });
  sub = response.listen(
    (chunk) {
      bytes += chunk.length;
      if (bytes > discardedBodyDrainCapBytes) {
        unawaited(sub.cancel());
        finish();
      }
    },
    onError: (_) => finish(),
    onDone: finish,
    cancelOnError: true,
  );
  await done.future;
}

/// Build 2208 (rescan LB7-1): opens [original] with GET
/// and follows redirects MANUALLY (followRedirects=false
/// on every request), re-validating every hop with
/// [redirectHopAllowed] — the ember_updater shape.
/// [decorate] sets the caller's headers per hop; its
/// `headersMayRide` is [redirectHeadersMayRide] for that
/// hop (true on the first), so sensitive headers are
/// never re-sent to another host and never cleartext.
/// At most 5 redirects are followed, like the updater.
Future<HttpClientResponse> openRedirectCheckedGet(
  HttpClient client,
  Uri original, {
  required bool allowCleartext,
  required Duration responseTimeout,
  required void Function(HttpClientRequest request, bool headersMayRide)
  decorate,
}) => openRedirectCheckedRequest(
  client,
  original,
  method: 'GET',
  allowCleartext: allowCleartext,
  responseTimeout: responseTimeout,
  decorate: (request, headersMayRide, uri, method, hop) =>
      decorate(request, headersMayRide),
);

/// Build 2208 round 3 (rescan LB8R2-1): the same checked
/// manual-redirect shape for the trusted-body transports
/// that are not plain GETs — provider DoH (POST), the
/// panel config fetch and the Cloudflare/deployer HTTP
/// layer (GET/POST/PUT). dart:io's automatic following
/// re-validated nothing, so an https panel/resolver that
/// answered 302 to plain http was fetched cleartext and
/// its body (DNS answers pinned into the config, panel
/// UUIDs/subTokens/subscription links) believed.
///
/// Method handling is the donor OkHttp shape: 307/308
/// preserve method + body; 303 converts to GET (HEAD
/// stays HEAD); 301/302 convert a non-GET/HEAD method
/// to GET and drop the body. Build 2208 round 4
/// (rescan LB8R3-1): a body-bearing 307/308 hop to a
/// DIFFERENT origin is refused — the bodies on these
/// transports are credentials (panel login passwords,
/// Cloudflare/deployer JSON, the multipart worker
/// upload, the DoH query), and dart:io's automatic
/// following never re-sent a body at all, so re-sending
/// one to a host the caller did not name would be a new
/// disclosure path the header stripping below does not
/// cover. Same-origin 307/308 re-send keeps the donor
/// shape; a cross-origin 307/308 with no body is
/// unaffected. A caller whose call must
/// never silently become a GET (a Cloudflare API create,
/// a worker upload, a DoH query whose body IS the
/// question) passes [allowMethodChange] false and a
/// method-changing redirect is refused instead — dart:io
/// never followed those for non-GET methods either, it
/// handed the 3xx back, so refusing keeps the failure
/// visible rather than inventing a success.
///
/// [decorate] runs per hop with the hop's URI, method
/// and index (0 = the original request): headersMayRide
/// is the same-host verdict, and a caller carrying
/// credentials tightens it to same-origin itself.
Future<HttpClientResponse> openRedirectCheckedRequest(
  HttpClient client,
  Uri original, {
  required String method,
  List<int>? bodyBytes,
  bool allowMethodChange = true,
  required bool allowCleartext,
  required Duration responseTimeout,
  required void Function(
    HttpClientRequest request,
    bool headersMayRide,
    Uri uri,
    String method,
    int hop,
  )
  decorate,
}) async {
  var current = original;
  var currentMethod = method.toUpperCase();
  var currentBody = bodyBytes;
  for (var hop = 0; hop <= 5; hop++) {
    if (!redirectHopAllowed(
      original: original,
      current: current,
      next: current,
      allowCleartext: allowCleartext,
    )) {
      throw CheckedRedirectRefusal(
        'That address is plain http and was not confirmed '
        'for cleartext — the fetch was refused before any '
        'request was sent.',
      );
    }
    final request = await client.openUrl(currentMethod, current);
    request.followRedirects = false;
    decorate(
      request,
      redirectHeadersMayRide(original: original, next: current),
      current,
      currentMethod,
      hop,
    );
    if (currentBody != null) request.add(currentBody);
    final response = await request.close().timeout(responseTimeout);
    final status = response.statusCode;
    if (status != 301 &&
        status != 302 &&
        status != 303 &&
        status != 307 &&
        status != 308) {
      return response;
    }
    final location = response.headers.value(HttpHeaders.locationHeader);
    // Build 2208 round 2 (rescan lane D, F2): the redirect
    // body is discarded under a byte cap as well as the
    // time cap — a hostile server streaming full-rate on
    // every hop no longer gets 5 s of radio per hop.
    await drainDiscardedBodyBounded(
      response,
      timeout: responseTimeout < const Duration(seconds: 5)
          ? responseTimeout
          : const Duration(seconds: 5),
    );
    if (location == null || location.trim().isEmpty) {
      throw CheckedRedirectRefusal(
        'The server answered a redirect (HTTP $status) '
        'with no destination — the link may be wrong or '
        'expired.',
        statusCode: status,
      );
    }
    if (hop == 5) {
      throw CheckedRedirectRefusal(
        'The server redirected too many times — the link '
        'may be wrong or expired.',
        statusCode: status,
      );
    }
    final next = current.resolve(location.trim());
    if (!redirectHopAllowed(
      original: original,
      current: current,
      next: next,
      allowCleartext: allowCleartext,
    )) {
      throw CheckedRedirectRefusal(
        next.scheme == 'http'
            ? 'The server tried to redirect this fetch to '
                  'plain http (${next.host}) — that would send '
                  'the request and receive the answer '
                  'unencrypted, so it was refused. Use an '
                  'https:// address that does not downgrade.'
            : 'The server tried to redirect this fetch to '
                  'an address that is not http(s) — it was '
                  'refused.',
        statusCode: status,
      );
    }
    // Build 2208 round 3 (LB8R2-1): the method the next
    // hop would run, per the shape in the doc comment.
    final converts =
        (status == 303 && currentMethod != 'HEAD') ||
        ((status == 301 || status == 302) &&
            currentMethod != 'GET' &&
            currentMethod != 'HEAD');
    if (converts && !allowMethodChange) {
      throw CheckedRedirectRefusal(
        'The server answered a redirect (HTTP $status) that '
        'would turn this $currentMethod into a GET — that '
        'was refused rather than silently changing the '
        'request.',
        statusCode: status,
      );
    }
    if (converts) {
      currentMethod = 'GET';
      currentBody = null;
    }
    // Build 2208 round 4 (rescan LB8R3-1): 307/308 would
    // re-send the body whole. That is only ever done to
    // the origin the body was already sent to — a hop to
    // another origin (scheme/host/port, compared against
    // the CURRENT hop, so a same-origin hop followed by
    // a cross-origin one is caught too) is refused
    // before any socket to it opens, so the password /
    // upload / query body never rides to a host the
    // caller did not name.
    if ((status == 307 || status == 308) &&
        currentBody != null &&
        currentBody.isNotEmpty &&
        !_sameOrigin(current, next)) {
      throw CheckedRedirectRefusal(
        'The server answered a redirect (HTTP $status) to '
        'a different address (${next.host}) that would '
        're-send this request\'s body there — that was '
        'refused rather than handing the body to a host '
        'that was not named.',
        statusCode: status,
      );
    }
    current = next;
  }
  throw const CheckedRedirectRefusal(
    'The server redirected too many times — the link '
    'may be wrong or expired.',
  );
}

/// Build 2208 round 3 (rescan LB8R2-1): sets [headers]
/// on one hop of [openRedirectCheckedRequest]. The
/// original request (hop 0) and same-origin hops carry
/// every header, exactly as the unchecked transport
/// sent them; a hop to another origin carries only
/// Accept/Content-Type — Authorization, Cookie and
/// panel/API token headers never ride to a host the
/// caller did not name (dart:io stripped Authorization
/// cross-origin itself but re-sent everything else).
void setCheckedRedirectHeaders(
  HttpClientRequest request,
  Map<String, String>? headers, {
  required Uri original,
  required Uri uri,
  required int hop,
}) {
  if (headers == null) return;
  final sameOrigin = hop == 0 || _sameOrigin(original, uri);
  headers.forEach((name, value) {
    final lower = name.toLowerCase();
    if (sameOrigin || lower == 'accept' || lower == 'content-type') {
      request.headers.set(name, value);
    }
  });
}

/// Scheme + host validation BEFORE any socket opens (audit
/// C-3: the add path previously passed the raw string straight
/// to `Uri.parse`, so a malformed panel URL failed deep inside
/// the client with an unreadable error).
Uri _validateSubUrl(String url, {bool allowCleartext = false}) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty) {
    throw SubFetchException(
      kind: SubFetchErrorKind.invalidUrl,
      message:
          'That is not a subscription URL — it must start '
          'with http:// or https:// and name a server.',
    );
  }
  // Build 2205 (scan 85): cleartext refusal, fail-closed.
  final host = uri.host.toLowerCase();
  final loopback = host == 'localhost' || host == '127.0.0.1' || host == '::1';
  if (uri.scheme == 'http' && !loopback && !allowCleartext) {
    throw SubFetchException(
      kind: SubFetchErrorKind.invalidUrl,
      message:
          'That subscription URL is plain http — its token '
          'and every config it returns would cross the '
          'network unencrypted, readable and replaceable '
          'by anyone on the path. Use the https:// form, '
          'or confirm the cleartext risk explicitly.',
    );
  }
  return uri;
}

/// True when [text] is a subscription URL rather than a share
/// link (build 2094): an http(s) URL that names a document ON
/// a server — it carries a path (the token usually rides in
/// it) and/or a query. An HTTP-proxy share link
/// (`http://user:pass@host:port`) names the proxy itself and
/// carries neither, so it stays with the link parser, which
/// reads it as a proxy profile. The paste importer routes
/// subscription URLs to the fetcher; before build 2094 they
/// fell through to the link parser and silently added nothing.
bool isSubscriptionUrl(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null || uri.host.isEmpty) return false;
  if (uri.scheme != 'http' && uri.scheme != 'https') return false;
  return uri.hasQuery || uri.pathSegments.any((s) => s.isNotEmpty);
}

Future<SubResult> _fetchOnce(
  Uri uri, {
  required bool allowCleartext,
  required String certPin,
  required String hwid,
  required Map<String, String> headers,
  required Map<String, String> hosts,
  required Duration responseTimeout,
}) async {
  final pin = certPin.replaceAll(':', '').trim().toLowerCase();
  // The fingerprint of the certificate the server presented,
  // captured by the TLS callbacks below — a certificate
  // failure can then offer exactly that cert to trust.
  String? seenCertSha256;

  bool certDecision(X509Certificate cert, String host, int port) {
    final fp = sha256Hex(cert.der);
    seenCertSha256 = fp;
    if (pin.isEmpty) return false;
    // The pin trusts ONE certificate on the subscription's
    // OWN host:port — a redirect elsewhere never inherits it.
    return fp == pin &&
        host.toLowerCase() == uri.host.toLowerCase() &&
        port == uri.port;
  }

  final client = HttpClient();
  // Build 2147 (feature #1): the fetch-via-tunnel seam — the
  // controller sets [subFetchProxyDirective] while a session
  // is up and the gate is on; '' keeps every fetch direct,
  // byte-identical to every earlier build.
  applySubFetchProxy(client);
  client.connectionTimeout = const Duration(seconds: 20);
  client.userAgent = 'v2rayNG/1.9.5 RalysndEmber/2.0';
  client.badCertificateCallback = certDecision;
  final pinnedIp = hosts[uri.host];
  // Build 2262 (scan H1): the pin factory dials the pinned
  // address DIRECTLY and ignores the proxy host/port
  // HttpClient hands it — with a fetch-via-tunnel / strict
  // proxy directive set, installing it would silently dial
  // direct around the tunnel. Skip the factory then: the
  // fetch rides the proxy (which resolves the name), and
  // the custom-DNS pin simply does not apply to that leg.
  if (pinnedIp != null &&
      pinnedIp.isNotEmpty &&
      subFetchProxyDirective.isEmpty) {
    // Build 2041's custom hosts, honoured by the fetcher too
    // (audit F-H11): connect to the pinned address; the name
    // still rides the TLS handshake (SNI + verification), and
    // the certificate pin decision is the same one as above.
    client.connectionFactory = (u, proxyHost, proxyPort) async {
      final target = hosts[u.host] ?? u.host;
      final ip = target == u.host ? u.host : target;
      final socket = await Socket.connect(
        ip,
        u.port,
        timeout: const Duration(seconds: 20),
      );
      if (u.isScheme('https')) {
        final secure = await SecureSocket.secure(
          socket,
          host: u.host,
          onBadCertificate: (cert) => certDecision(cert, u.host, u.port),
        );
        return ConnectionTask.fromSocket(Future.value(secure), () {});
      }
      return ConnectionTask.fromSocket(Future.value(socket), () {});
    };
  }
  try {
    // Build 2094: the wait for the response HEADERS is
    // bounded too — connectionTimeout covers only the socket
    // connect and the 30 s below covers the body, so a server
    // that accepted the connection and then never answered
    // hung the add sheet's spinner forever. A timeout here
    // classifies as the timeout kind, like the others.
    // Build 2208 (rescan LB7-1): redirects are followed
    // manually with every hop re-validated — an https
    // subscription can no longer 302 to plain http and
    // have its hwid/custom headers re-sent cleartext.
    // Sensitive headers ride only hops to the original
    // host (redirectHeadersMayRide).
    final HttpClientResponse response;
    try {
      response = await openRedirectCheckedGet(
        client,
        uri,
        allowCleartext: allowCleartext,
        responseTimeout: responseTimeout,
        decorate: (request, headersMayRide) {
          request.headers.set('accept', '*/*');
          if (!headersMayRide) return;
          if (hwid.isNotEmpty) request.headers.set('x-hwid', hwid);
          for (final entry in headers.entries) {
            if (entry.key.toLowerCase() == 'user-agent') continue;
            request.headers.set(entry.key, entry.value);
          }
        },
      );
    } on CheckedRedirectRefusal catch (e) {
      throw SubFetchException(
        kind: SubFetchErrorKind.invalidUrl,
        message: e.message,
        statusCode: e.statusCode,
        cause: e,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SubFetchException(
        kind: SubFetchErrorKind.http,
        message:
            'The server answered HTTP ${response.statusCode}'
            '${response.reasonPhrase.isEmpty ? '' : ' (${response.reasonPhrase})'} '
            'for ${uri.host} — the link may be wrong or expired.',
        statusCode: response.statusCode,
      );
    }
    final info = _parseUserInfo(
      response.headers.value('subscription-userinfo'),
    );
    final title = response.headers.value('profile-title');
    // Build 2095 (fourth-pass audit 1.1): the body is
    // byte-capped as it arrives — counted AFTER the
    // client's automatic decompression, so a gzip bomb
    // hits the same bound as a plain oversized body. A
    // feed that turns hostile after being added can no
    // longer OOM the app on every auto-refresh.
    final builder = BytesBuilder(copy: false);
    final bodyClock = Stopwatch()..start();
    // The stream timeout bounds an IDLE body (a server
    // that sends headers and then nothing) — the clock
    // below bounds the total; both survived from the
    // pre-2095 join().timeout() semantics (verification
    // loop catch: the first rewrite checked the clock
    // only when a chunk arrived).
    await for (final chunk in response.timeout(const Duration(seconds: 30))) {
      // The pre-2095 total bound survives the rewrite: a
      // slow-drip body gets the same 30 s overall, not a
      // fresh window per chunk.
      if (bodyClock.elapsed > const Duration(seconds: 30)) {
        throw const SubFetchException(
          kind: SubFetchErrorKind.timeout,
          message: 'The subscription server took too long to answer.',
        );
      }
      builder.add(chunk);
      if (builder.length > kMaxSubscriptionBodyBytes) {
        throw const SubFetchException(
          kind: SubFetchErrorKind.format,
          message:
              'That subscription is too large to import '
              'safely (over 16 MB of configs).',
        );
      }
    }
    final body = const SystemEncoding().decode(builder.toBytes());
    final profiles = parseSubscription(body);
    if (profiles.isEmpty) {
      throw SubFetchException(
        kind: SubFetchErrorKind.format,
        message: emptyBodyMessage(detectSubBodyFormat(body)),
      );
    }
    return SubResult(
      profiles: profiles,
      uploadBytes: info.$1,
      downloadBytes: info.$2,
      totalBytes: info.$3,
      expireEpochSec: info.$4,
      suggestedName: _decodeTitle(title),
      unsupportedSchemes: unsupportedSchemesInBody(body),
      corruptSchemes: corruptSupportedSchemesInBody(body),
    );
  } on SubFetchException {
    rethrow;
  } catch (e) {
    throw classifyFetchError(e, host: uri.host, certSha256: seenCertSha256);
  } finally {
    client.close(force: true);
  }
}

/// (upload, download, total, expire) from a subscription-userinfo header.
(int, int, int, int) _parseUserInfo(String? header) {
  if (header == null) return (0, 0, 0, 0);
  int get(String key) {
    for (final part in header.split(';')) {
      final eq = part.indexOf('=');
      if (eq > 0 && part.substring(0, eq).trim() == key) {
        return int.tryParse(part.substring(eq + 1).trim()) ?? 0;
      }
    }
    return 0;
  }

  return (get('upload'), get('download'), get('total'), get('expire'));
}

String? _decodeTitle(String? title) {
  if (title == null || title.isEmpty) return null;
  var value = title.trim();
  if (value.toLowerCase().startsWith('base64:')) {
    value = b64decode(value.substring(7)) ?? value;
  }
  // Build 2095 (fourth-pass audit 1.5): the title becomes
  // a stored subscription name — strip control characters
  // at this entry point like every other name route.
  final clean = sanitizeProfileName(value);
  return clean.isEmpty ? null : clean;
}
