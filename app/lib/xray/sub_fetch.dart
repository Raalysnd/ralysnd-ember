/// Build 2159 (B3): subscription download resilience +
/// plain-language failure reasons.
///
/// NEW FILE — nothing in sub_fetcher.dart changes. This
/// module layers on the build-2050 fetcher
/// (lib/xray/sub_fetcher.dart):
///
/// 1. [explainSubFailure] turns the fetcher's typed
///    [SubFetchException] (or a raw error chain) into a
///    plain-language reason + what to try next — the words
///    a non-technical user can act on, distinct from the
///    fetcher's own diagnostic message (which stays the
///    journal/log text).
///
/// 2. [fetchSubscriptionResilient] tries injectable
///    transports in order and returns the first success,
///    with a per-attempt log. Transport A is the current
///    fetcher ([directSubTransport]). Transport B is the
///    strongest resilient route that EXISTS in-tree:
///
///    CHROME-TLS RECON VERDICT (build 2159): there is NO
///    Chrome-TLS / uTLS *fetch* capability in this tree.
///    Evidence: pubspec.yaml carries no http/dio/cronet
///    dependency (only flutter, flutter_svg, intl,
///    qr_flutter, mobile_scanner, pointycastle,
///    webview_flutter, yaml); no file under lib/ references
///    cronet or a TLS-fingerprinting HTTP client; the only
///    uTLS in the tree is the Xray CORE's outbound
///    fingerprint (Profile.fingerprint, e.g.
///    xray_models.dart's fingerprint rotation, build 2065),
///    which shapes proxy handshakes, not Dart HTTP fetches.
///    So transport B is NOT a fake Chrome fingerprint.
///
///    Transport B is the in-tree fetch-via-tunnel route
///    (build 2147, feature #1): while a session is up, the
///    controller points [subFetchProxyDirective] at the
///    session's local SOCKS inbound
///    (xray_controller.dart `_syncFetchDirectives2147`) and
///    sub_fetcher.dart's `_fetchOnce` honours it via
///    HttpClient.findProxy. [viaTunnelSubTransport] wraps
///    exactly that mechanism. When no tunnel is up it fails
///    fast with a named reason instead of pretending.
///
/// DEFAULT OFF: nothing here runs until the wiring spec's
/// `subResilientDownload` settings gate (default false)
/// routes refreshes through [fetchSubscriptionResilient].
library;

import 'dart:async';
import 'dart:io';

import 'sub_fetcher.dart';

/// Build 2159 (B3): the plain-language reason class for a
/// failed subscription download.
enum SubFailReason {
  /// The name could not be resolved (DNS blocked/poisoned
  /// or the address is wrong).
  dns,

  /// The server's certificate is not trusted.
  certificate,

  /// The server took too long to answer.
  timeout,

  /// The server could not be reached at all (socket /
  /// network failure) — the classic blocked-network shape.
  unreachable,

  /// The server answered with a 4xx — the link itself is
  /// wrong, expired or revoked.
  httpClientError,

  /// The server answered with a 5xx — the panel is having
  /// trouble; the link is probably fine.
  httpServerError,

  /// The server answered, but the body held no readable
  /// configs (empty, a web page, a Clash/sing-box doc…).
  unreadableBody,

  /// The stored URL is not a subscription URL at all.
  invalidUrl,

  /// Anything else.
  unknown,
}

/// Build 2159 (B3): a user-ready explanation of a
/// subscription failure: what happened in plain language
/// ([headline]), what to try ([advice]), and the machine
/// [reason] class for tests/analytics.
class SubFailureExplanation {
  const SubFailureExplanation({
    required this.reason,
    required this.headline,
    required this.advice,
    required this.technical,
  });

  final SubFailReason reason;
  final String headline;
  final String advice;

  /// The fetcher's own specific message (build 2050) —
  /// kept for the diagnostics journal, not the headline.
  final String technical;

  @override
  String toString() => headline;
}

/// Build 2159 (B3): classifies a subscription fetch failure
/// into plain language. Accepts the typed
/// [SubFetchException] the current fetcher throws, or any
/// raw error chain (socket/DNS/TLS/timeout/HTTP/parse),
/// which is first routed through sub_fetcher.dart's
/// build-2050 [classifyFetchError] so both classifiers can
/// never disagree about the underlying kind.
SubFailureExplanation explainSubFailure(
  Object error, {
  String host = 'the subscription server',
}) {
  final typed = error is SubFetchException
      ? error
      : classifyFetchError(error, host: host);
  final technical = typed.message;
  switch (typed.kind) {
    case SubFetchErrorKind.dns:
      return SubFailureExplanation(
        reason: SubFailReason.dns,
        headline:
            'The subscription address could not be found — '
            'this network may be blocking name lookups.',
        advice:
            'Check the link for typos, or try again after '
            'connecting. If it keeps failing, pin the host '
            'under Settings → Custom DNS hosts.',
        technical: technical,
      );
    case SubFetchErrorKind.certificate:
      return SubFailureExplanation(
        reason: SubFailReason.certificate,
        headline:
            'The subscription server\u2019s certificate is '
            'not trusted — it may be self-signed, expired, '
            'or issued for another name.',
        advice:
            'If you trust this panel, use “trust this '
            'certificate” on the add sheet to pin it for '
            'this subscription only, then refresh again.',
        technical: technical,
      );
    case SubFetchErrorKind.timeout:
      return SubFailureExplanation(
        reason: SubFailReason.timeout,
        headline: 'The subscription server took too long to answer.',
        advice:
            'The network may be slow or blocking the '
            'connection. Try again after connecting, or '
            'enable the resilient download so the refresh '
            'can ride the running tunnel.',
        technical: technical,
      );
    case SubFetchErrorKind.http:
      final code = typed.statusCode ?? 0;
      if (code >= 500) {
        return SubFailureExplanation(
          reason: SubFailReason.httpServerError,
          headline:
              'The subscription server is having trouble '
              '(HTTP $code) — the link itself is probably fine.',
          advice: 'Wait a little and refresh again.',
          technical: technical,
        );
      }
      return SubFailureExplanation(
        reason: SubFailReason.httpClientError,
        headline:
            'The subscription server refused the link '
            '(HTTP $code) — it may be wrong, expired or revoked.',
        advice:
            'Copy a fresh subscription link from your panel '
            'and update the stored one, then refresh.',
        technical: technical,
      );
    case SubFetchErrorKind.format:
      return SubFailureExplanation(
        reason: SubFailReason.unreadableBody,
        headline:
            'The server answered, but what came back was '
            'not a readable subscription.',
        advice:
            'Use the panel\u2019s subscription (/sub/) link '
            'rather than a Clash or sing-box link, then '
            'refresh again.',
        technical: technical,
      );
    case SubFetchErrorKind.invalidUrl:
      return SubFailureExplanation(
        reason: SubFailReason.invalidUrl,
        headline: 'That is not a subscription link.',
        advice:
            'Paste the full http:// or https:// '
            'subscription link from your panel.',
        technical: technical,
      );
    case SubFetchErrorKind.network:
      return SubFailureExplanation(
        reason: SubFailReason.unreachable,
        headline:
            'The subscription server could not be reached — '
            'the network may be blocking it.',
        advice:
            'Try again after connecting, or enable the '
            'resilient download so the refresh can ride '
            'the running tunnel.',
        technical: technical,
      );
  }
}

/// Build 2159 (B3): one named subscription transport — a
/// [SubscriptionFetcher] (sub_fetcher.dart's typedef, the
/// seam XrayController already injects) plus the name the
/// attempt log and diagnostics use.
class SubFetchTransport {
  const SubFetchTransport({required this.name, required this.fetcher});

  final String name;
  final SubscriptionFetcher fetcher;
}

/// Build 2159 (B3): transport A — the current fetcher.
/// Build 2245 (feature 11): the direct leg is now REALLY
/// direct. With fetch-via-tunnel on, the global
/// [subFetchProxyDirective] pointed this leg at the
/// session proxy too, so a "direct, then via tunnel"
/// retry dialed the same proxy twice and the fallback
/// order was a lie. The directive (and its login) is
/// cleared for this leg and compare-restored after, the
/// via-tunnel wrapper's discipline. Under the strict
/// fetch policy the controller does not offer this leg
/// at all (directAllowed false in
/// [defaultResilientTransports]) — strict means no
/// silent direct fetch, ever.
SubFetchTransport directSubTransport({
  SubscriptionFetcher fetcher = fetchSubscription,
}) => SubFetchTransport(
  name: 'direct',
  fetcher:
      (
        String url, {
        bool allowCleartext = false,
        bool allowCleartextFallback = false,
        String certPin = '',
        String hwid = '',
        Map<String, String> headers = const {},
        String fallbackUrl = '',
        Map<String, String> hosts = const {},
      }) async {
        final previous = subFetchProxyDirective;
        final prevUser = subFetchProxyUser;
        final prevPass = subFetchProxyPass;
        subFetchProxyDirective = '';
        subFetchProxyUser = '';
        subFetchProxyPass = '';
        try {
          return await fetcher(
            url,
            allowCleartext: allowCleartext,
            allowCleartextFallback: allowCleartextFallback,
            certPin: certPin,
            hwid: hwid,
            headers: headers,
            fallbackUrl: fallbackUrl,
            hosts: hosts,
          );
        } finally {
          // Compare-and-restore, like the via-tunnel leg:
          // only hand the snapshot back when the directive
          // still holds this leg's cleared value.
          if (subFetchProxyDirective.isEmpty) {
            subFetchProxyDirective = previous;
            subFetchProxyUser = prevUser;
            subFetchProxyPass = prevPass;
          }
        }
      },
);

/// Build 2245 (feature 11): the via-tunnel leg's
/// fail-fast message when the local proxy does not
/// answer its SOCKS greeting — a precondition failure
/// like [noTunnelPreconditionMessage], never masking the
/// direct leg's real error.
const localProxyUnreachableMessage =
    'The local proxy did not answer, so the subscription '
    'download was not retried through it.';

/// Build 2245 (feature 11): does the session's local
/// SOCKS proxy actually work? A real SOCKS5 greeting
/// (plus the username/password sub-negotiation when the
/// inbound carries a login), bounded by [timeout]. The
/// retry through the proxy only runs when this answers —
/// "if direct fails and the local proxy works, retry
/// once through it" — instead of spending a full fetch
/// timeout on a dead loopback port.
Future<bool> probeLocalSocksProxy(
  int port, {
  String user = '',
  String pass = '',
  Duration timeout = const Duration(seconds: 2),
}) async {
  Socket? socket;
  try {
    socket = await Socket.connect('127.0.0.1', port, timeout: timeout);
    final replies = StreamIterator(socket);
    Future<List<int>?> readN(int n) async {
      final buf = <int>[];
      while (buf.length < n) {
        final has = await replies.moveNext().timeout(timeout);
        if (!has) return null;
        buf.addAll(replies.current);
      }
      return buf;
    }

    final methods = user.isEmpty ? [0x00] : [0x00, 0x02];
    socket.add([0x05, methods.length, ...methods]);
    await socket.flush();
    final greeting = await readN(2);
    if (greeting == null || greeting[0] != 0x05) return false;
    if (greeting[1] == 0x00) return true;
    if (greeting[1] != 0x02 || user.isEmpty) return false;
    final userBytes = user.codeUnits;
    final passBytes = pass.codeUnits;
    if (userBytes.length > 255 || passBytes.length > 255) return false;
    socket.add([
      0x01,
      userBytes.length,
      ...userBytes,
      passBytes.length,
      ...passBytes,
    ]);
    await socket.flush();
    final auth = await readN(2);
    return auth != null && auth[0] == 0x01 && auth[1] == 0x00;
  } catch (_) {
    return false;
  } finally {
    socket?.destroy();
  }
}

/// Build 2169 (mobile analysis L-3): the via-tunnel
/// transport's fail-fast message when no tunnel is up — a
/// named constant so [fetchSubscriptionResilient] can tell
/// this PRECONDITION failure (no fetch was attempted) from
/// a real fetch failure when it picks the error to surface.
const noTunnelPreconditionMessage =
    'No tunnel is running, so the resilient download has no '
    'tunnel to ride.';

/// Build 2159 (B3): transport B — the fetch-via-tunnel
/// route that exists in-tree (build 2147, feature #1; see
/// the library doc for the Chrome-TLS recon verdict).
///
/// [tunnelSocksPort] reports the running session's local
/// SOCKS port, or null when no tunnel is up — in which case
/// this transport fails fast with a typed network error
/// instead of silently fetching direct (a silent direct
/// fetch would make the fallback order a lie). While the
/// fetch runs, [subFetchProxyDirective] points at the
/// session proxy; afterwards the previous value is
/// restored — but only when the directive still holds
/// this wrapper's own value (build 2169, analysis L-4),
/// so the controller's own directive bookkeeping
/// (xray_controller.dart `_syncFetchDirectives2147`) is
/// never left stale, nor clobbered back to stale, by
/// this wrapper.
SubFetchTransport viaTunnelSubTransport({
  required int? Function() tunnelSocksPort,
  // Build 2205 round 2 (scan 47): the session inbound's
  // login (loopback auth default-on).
  ({String user, String pass})? Function()? tunnelSocksCredentials,
  SubscriptionFetcher fetcher = fetchSubscription,
  // Build 2245 (feature 11): the local-proxy probe seam —
  // the retry runs only when the proxy answers. Tests
  // inject a fake; production probes the real greeting.
  Future<bool> Function(int port, String user, String pass)? proxyProbe,
}) {
  return SubFetchTransport(
    name: 'via-tunnel',
    fetcher:
        (
          String url, {
          bool allowCleartext = false,
          bool allowCleartextFallback = false,
          String certPin = '',
          String hwid = '',
          Map<String, String> headers = const {},
          String fallbackUrl = '',
          Map<String, String> hosts = const {},
        }) async {
          final port = tunnelSocksPort();
          if (port == null) {
            throw const SubFetchException(
              kind: SubFetchErrorKind.network,
              message: noTunnelPreconditionMessage,
            );
          }
          // Build 2245 (feature 11): retry once through
          // the local proxy only when it actually works.
          final probeCreds = tunnelSocksCredentials?.call();
          final probe =
              proxyProbe ??
              ((int p, String u, String pw) =>
                  probeLocalSocksProxy(p, user: u, pass: pw));
          if (!await probe(
            port,
            probeCreds?.user ?? '',
            probeCreds?.pass ?? '',
          )) {
            throw const SubFetchException(
              kind: SubFetchErrorKind.network,
              message: localProxyUnreachableMessage,
            );
          }
          final mine = 'SOCKS 127.0.0.1:$port';
          final previous = subFetchProxyDirective;
          final prevUser = subFetchProxyUser;
          final prevPass = subFetchProxyPass;
          subFetchProxyDirective = mine;
          final creds = tunnelSocksCredentials?.call();
          subFetchProxyUser = creds?.user ?? '';
          subFetchProxyPass = creds?.pass ?? '';
          try {
            return await fetcher(
              url,
              allowCleartext: allowCleartext,
              allowCleartextFallback: allowCleartextFallback,
              certPin: certPin,
              hwid: hwid,
              headers: headers,
              fallbackUrl: fallbackUrl,
              hosts: hosts,
            );
          } finally {
            // Build 2169 (mobile analysis L-4):
            // compare-and-restore — hand the previous
            // value back ONLY when the directive still
            // holds this wrapper's own value. While the
            // fetch ran, the controller's session sync
            // (_syncFetchDirectives2147) may have moved
            // the directive to a fresher value (a new
            // session's port, or '' at session end); the
            // old unconditional restore clobbered that
            // with this fetch's stale snapshot, where it
            // stayed until the next sync sample.
            if (subFetchProxyDirective == mine) {
              subFetchProxyDirective = previous;
              subFetchProxyUser = prevUser;
              subFetchProxyPass = prevPass;
            }
          }
        },
  );
}

/// Build 2260 (feature 15, self-healing subscription):
/// the mirror leg — the subscription's fallback address
/// tried as its OWN named transport, so the report can
/// say "the mirror served it" instead of the fallback
/// hiding inside the direct leg. Fails fast with a named
/// precondition when no mirror address is set.
const noMirrorPreconditionMessage =
    'No mirror (fallback) address is set for this subscription.';

SubFetchTransport mirrorSubTransport({
  SubscriptionFetcher fetcher = fetchSubscription,
}) => SubFetchTransport(
  name: 'mirror',
  fetcher:
      (
        String url, {
        bool allowCleartext = false,
        bool allowCleartextFallback = false,
        String certPin = '',
        String hwid = '',
        Map<String, String> headers = const {},
        String fallbackUrl = '',
        Map<String, String> hosts = const {},
      }) async {
        if (fallbackUrl.isEmpty) {
          throw const SubFetchException(
            kind: SubFetchErrorKind.network,
            message: noMirrorPreconditionMessage,
          );
        }
        // The mirror leg is a direct fetch of the fallback
        // address: clear the tunnel directive for this leg
        // (the direct leg's discipline), restore after.
        final previous = subFetchProxyDirective;
        final prevUser = subFetchProxyUser;
        final prevPass = subFetchProxyPass;
        subFetchProxyDirective = '';
        subFetchProxyUser = '';
        subFetchProxyPass = '';
        try {
          return await fetcher(
            fallbackUrl,
            allowCleartext: allowCleartextFallback,
            allowCleartextFallback: false,
            certPin: certPin,
            hwid: hwid,
            headers: headers,
            fallbackUrl: '',
            hosts: hosts,
          );
        } finally {
          if (subFetchProxyDirective.isEmpty) {
            subFetchProxyDirective = previous;
            subFetchProxyUser = prevUser;
            subFetchProxyPass = prevPass;
          }
        }
      },
);

/// Build 2159 (B3): one transport attempt's outcome, for
/// the diagnostics journal.
class SubFetchAttempt {
  const SubFetchAttempt({required this.transport, this.error});

  final String transport;

  /// Null on success.
  final Object? error;

  bool get succeeded => error == null;
}

/// Build 2159 (B3): the resilient fetch result — the
/// [SubResult] plus which transport served it and the full
/// attempt log (failures first, success last).
class ResilientSubResult {
  const ResilientSubResult({
    required this.result,
    required this.transportUsed,
    required this.attempts,
  });

  final SubResult result;
  final String transportUsed;
  final List<SubFetchAttempt> attempts;
}

/// Build 2262 (scan 9): resilient fetches serialize on
/// this chain. The transports mutate the GLOBAL
/// [subFetchProxyDirective] (clear for direct/mirror, set
/// for via-tunnel) around their leg; two concurrent
/// refreshes interleaved those mutations, so a leg could
/// dial with the other refresh's directive — direct when
/// it claimed tunnel, or tunnel when it claimed direct.
Future<void> _resilientFetchChain = Future<void>.value();

/// Build 2159 (B3): tries [transports] in order and
/// returns the first success. A transport is only tried
/// when every earlier one failed. When ALL fail, the LAST
/// transport's error is thrown (the freshest truth — the
/// same rule sub_fetcher.dart's fallback URL follows), so
/// call sites keep handling one [SubFetchException].
/// Build 2169 (analysis L-3): one exception — the
/// via-tunnel transport's no-tunnel PRECONDITION error is
/// not a fetch result, so it never masks a real failure:
/// the last non-precondition error is thrown instead, and
/// the precondition error surfaces only when it is the
/// only kind on record. Build 2262 (scan 9): calls
/// serialize on [_resilientFetchChain] (see there).
Future<ResilientSubResult> fetchSubscriptionResilient(
  String url, {
  required List<SubFetchTransport> transports,
  String certPin = '',
  String hwid = '',
  Map<String, String> headers = const {},
  String fallbackUrl = '',
  Map<String, String> hosts = const {},
  bool allowCleartext = false,
  bool allowCleartextFallback = false,
  void Function(SubFetchAttempt attempt)? onAttempt,
}) {
  final run = _resilientFetchChain.then(
    (_) => _fetchSubscriptionResilientOnce(
      url,
      transports: transports,
      certPin: certPin,
      hwid: hwid,
      headers: headers,
      fallbackUrl: fallbackUrl,
      hosts: hosts,
      allowCleartext: allowCleartext,
      allowCleartextFallback: allowCleartextFallback,
      onAttempt: onAttempt,
    ),
  );
  // The chain itself never carries an error forward.
  _resilientFetchChain = run.then((_) {}, onError: (_) {});
  return run;
}

Future<ResilientSubResult> _fetchSubscriptionResilientOnce(
  String url, {
  required List<SubFetchTransport> transports,
  String certPin = '',
  String hwid = '',
  Map<String, String> headers = const {},
  String fallbackUrl = '',
  Map<String, String> hosts = const {},
  bool allowCleartext = false,
  // Build 2207 (rescan LB-1): the fallback address's own
  // cleartext confirm, threaded like [allowCleartext].
  bool allowCleartextFallback = false,
  void Function(SubFetchAttempt attempt)? onAttempt,
}) async {
  if (transports.isEmpty) {
    throw ArgumentError('fetchSubscriptionResilient needs a transport');
  }
  final attempts = <SubFetchAttempt>[];
  Object? lastError;
  for (final transport in transports) {
    try {
      final result = await transport.fetcher(
        url,
        allowCleartext: allowCleartext,
        allowCleartextFallback: allowCleartextFallback,
        certPin: certPin,
        hwid: hwid,
        headers: headers,
        fallbackUrl: fallbackUrl,
        hosts: hosts,
      );
      final attempt = SubFetchAttempt(transport: transport.name);
      attempts.add(attempt);
      onAttempt?.call(attempt);
      return ResilientSubResult(
        result: result,
        transportUsed: transport.name,
        attempts: List.unmodifiable(attempts),
      );
    } catch (e) {
      lastError = e;
      final attempt = SubFetchAttempt(transport: transport.name, error: e);
      attempts.add(attempt);
      onAttempt?.call(attempt);
    }
  }
  // Build 2169 (mobile analysis L-3): with the default
  // order and no tunnel up, the via-tunnel precondition
  // always lands last and masked the real failure — a
  // revoked link's HTTP 403 read as "no tunnel is
  // running". Throw the last NON-precondition error; the
  // precondition error is the answer only when nothing
  // real was ever attempted.
  Object? reportable;
  for (final attempt in attempts) {
    final e = attempt.error;
    if (e != null && !_isNoTunnelPrecondition(e)) reportable = e;
  }
  throw reportable ?? lastError!;
}

/// Build 2169 (analysis L-3): true when [e] is the
/// via-tunnel transport's no-tunnel precondition failure —
/// a statement about the device, not about the fetch.
bool _isNoTunnelPrecondition(Object e) =>
    e is SubFetchException &&
    (e.message == noTunnelPreconditionMessage ||
        e.message == localProxyUnreachableMessage ||
        // Build 2260: the mirror leg's no-mirror
        // precondition is the same shape — never masks a
        // real fetch failure.
        e.message == noMirrorPreconditionMessage);

/// Build 2159 (B3): the default transport order for the
/// resilient download — direct first (transport A, the
/// current fetcher), via-tunnel second (transport B, the
/// in-tree build-2147 route). [tunnelSocksPort] is the
/// controller seam named in the wiring spec.
List<SubFetchTransport> defaultResilientTransports({
  required int? Function() tunnelSocksPort,
  ({String user, String pass})? Function()? tunnelSocksCredentials,
  SubscriptionFetcher directFetcher = fetchSubscription,
  SubscriptionFetcher tunnelFetcher = fetchSubscription,
  // Build 2245 (feature 11): false under the strict fetch
  // policy — the direct leg is not offered at all, so a
  // subscription download never leaves direct while the
  // policy says tunnel-only.
  bool directAllowed = true,
  Future<bool> Function(int port, String user, String pass)? proxyProbe,
}) => [
  if (directAllowed) directSubTransport(fetcher: directFetcher),
  viaTunnelSubTransport(
    tunnelSocksPort: tunnelSocksPort,
    tunnelSocksCredentials: tunnelSocksCredentials,
    fetcher: tunnelFetcher,
    proxyProbe: proxyProbe,
  ),
];

// Re-exported so call sites that only import this file can
// still name the raw error shapes the classifier covers.
typedef SubRawSocketError = SocketException;
typedef SubRawTimeoutError = TimeoutException;

/// Build 2159 (B3): the user-facing subscription failure
/// line for the UI call sites. With the resilient-download
/// gate ON, the plain-language headline from
/// [explainSubFailure]; OFF, the established technical text
/// from sub_fetcher.dart — byte-identical to before.
String subFailureText2159(
  Object error, {
  required bool resilient,
  required String fallback,
  String host = '',
}) => resilient
    ? explainSubFailure(error, host: host).headline
    : subFetchErrorText(error, fallback: fallback);
