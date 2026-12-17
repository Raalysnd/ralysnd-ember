// Build 2208 round 3 (lane C, LE-1..LE-5): the UI-boundary
// localizer for engine/controller/catalog text.
//
// The engines build their notices, errors, diagnostics and
// catalog labels as canonical English strings outside
// lib/ui (the journal/data shape, pinned byte-identical by
// tests). This file is the structured rendering boundary:
// every such template has an engineTextNNNN key in
// app_en.arb/app_fa.arb (en = the canonical template, fa =
// its Persian rendering, placeholders are the interpolated
// values), and [localizeEngineMessage] maps a canonical
// message to its localized rendering at the display site.
//
// English (and every non-fa locale, which falls back to
// English for these keys) returns the message byte-
// identical. Persian renders the template; interpolated
// values that are themselves canonical messages are
// rendered recursively, and multi-line / multi-sentence
// messages are rendered segment by segment. A message with
// no template (user content, server text, raw OS errors)
// passes through unchanged in every locale.
import 'package:flutter/foundation.dart' show visibleForTesting;

import 'app_localizations.dart';

typedef _Render = String Function(AppLocalizations l, List<String> args);

class _Pattern {
  const _Pattern(this.regex, this.render);
  final RegExp regex;
  final _Render render;
}

/// Build 2208 round 4 (rescan r3 lane D H1): this runs in
/// `build` at ~1,195 sites, so the same unchanged string
/// was re-scanned (55–103 regexes) on every rebuild. The
/// fa rendering of a message is deterministic (the fa
/// table is static), so results are memoized in a bounded
/// LRU keyed by the message itself. Bounded both ways —
/// entry count and key length — so unique log lines
/// scrolling past cannot grow it without limit or retain
/// huge dumps; eviction is least-recently-used (a hit
/// refreshes recency, so the strings Home re-renders
/// every 2 s stay resident while one-off rows age out).
const int _cacheMaxEntries = 512;
const int _cacheMaxKeyLength = 1024;
final Map<String, String> _faCache = {};

@visibleForTesting
int get debugLocalizerCacheSize => _faCache.length;

@visibleForTesting
void debugClearLocalizerCache() => _faCache.clear();

/// Every exact key and every pattern literal contains an
/// ASCII letter (verified over the tables), so a message
/// with none — already-localized Persian, a fa city name,
/// digits/punctuation — cannot match anything and must
/// not pay the pattern scan (H1's double-scan shape was
/// exactly these strings).
bool _hasAsciiLetter(String s) {
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if ((c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A)) return true;
  }
  return false;
}

/// Localizes one canonical engine message for display.
String localizeEngineMessage(AppLocalizations l, String message) {
  if (l.localeName != 'fa' || message.isEmpty) return message;
  if (!_hasAsciiLetter(message)) return message;
  final hit = _faCache.remove(message);
  if (hit != null) {
    _faCache[message] = hit; // refresh LRU recency
    return hit;
  }
  final rendered = _localize(l, message, 0);
  if (message.length <= _cacheMaxKeyLength) {
    _faCache[message] = rendered;
    if (_faCache.length > _cacheMaxEntries) {
      _faCache.remove(_faCache.keys.first);
    }
  }
  return rendered;
}

/// Nullable variant for `errorText:`/`helperText:`-style slots:
/// null stays null (no error shown), never an empty string.
String? localizeEngineMessageOrNull(AppLocalizations l, String? message) =>
    message == null ? null : localizeEngineMessage(l, message);

/// Build 2208 round 4 (rescan r3 lane C LF-1): a LIST of
/// canonical messages (restore notes, import errors,
/// quick-start notes) renders item by item BEFORE joining.
/// Joining first and localizing the joined string cannot
/// match any template once a localized headline or a
/// non-sentence separator (' · ') is in the string, so the
/// English items rode through inside the Persian surface.
String localizeEngineMessages(
  AppLocalizations l,
  Iterable<String> messages,
  String separator,
) => messages.map((m) => localizeEngineMessage(l, m)).join(separator);

/// Build 2208 round 4 (LF-1): localize FIRST, truncate the
/// rendered text. Truncating the canonical English first
/// (the old SnackBar shape) cut long messages mid-template
/// so no pattern could match and the Persian UI showed the
/// English head. English is byte-identical to the old
/// truncate-then-render shape (rendering is identity).
String localizeEngineMessageTruncated(
  AppLocalizations l,
  String message,
  int maxLength,
) {
  final rendered = localizeEngineMessage(l, message);
  return rendered.length > maxLength
      ? '${rendered.substring(0, maxLength)}…'
      : rendered;
}

String _localize(AppLocalizations l, String message, int depth) {
  // Code prefixes that must never reach the Persian UI raw.
  for (final prefix in const [
    'IDENTITY_BLOCKED|',
    'Bad state: ',
    'FormatException: ',
    'StateError: ',
    'Exception: ',
  ]) {
    if (message.startsWith(prefix)) {
      return _localize(l, message.substring(prefix.length), depth);
    }
  }
  if (message.startsWith('CloudflareApiException(')) {
    final cf = _cfPrefix.firstMatch(message);
    if (cf != null) {
      return _localize(l, message.substring(cf.end), depth);
    }
  }
  final whole = _match(l, message, depth);
  if (whole != null) return whole;
  // Preserve surrounding whitespace around a matched core.
  final trimmed = message.trim();
  if (trimmed != message) {
    final core = _match(l, trimmed, depth);
    if (core != null) {
      final lead = message.substring(0, message.indexOf(trimmed));
      final trail = message.substring(
        message.indexOf(trimmed) + trimmed.length,
      );
      return '$lead$core$trail';
    }
  }
  if (message.contains('\n')) {
    final lines = message.split('\n');
    var changed = false;
    final out = [
      for (final line in lines)
        () {
          final r = _localize(l, line, depth);
          if (r != line) changed = true;
          return r;
        }(),
    ];
    if (changed) return out.join('\n');
  }
  // Sentence segments (headline + remedy shapes).
  if (message.contains('. ')) {
    final parts = message.split('. ');
    var changed = false;
    final out = <String>[];
    for (var i = 0; i < parts.length; i++) {
      final seg = i < parts.length - 1 ? '${parts[i]}.' : parts[i];
      final r = _match(l, seg, depth) ?? seg;
      if (r != seg) changed = true;
      out.add(
        i < parts.length - 1 && r.endsWith('.')
            ? r.substring(0, r.length - 1)
            : r,
      );
    }
    if (changed) return out.join('. ');
  }
  return message;
}

final RegExp _cfPrefix = RegExp(r'^CloudflareApiException\(([^)]*)\): ');

/// A pattern plus the longest literal run its regex
/// REQUIRES, used as a cheap `contains` prefilter before
/// the dotAll regex scan (H1: first-seen strings — log
/// rows especially — paid 55–103 regex scans; a substring
/// check rejects almost every pattern). Null when no run
/// is provably required, in which case the regex always
/// runs, exactly as before.
class _IndexedPattern {
  const _IndexedPattern(this.pattern, this.requiredLiteral);
  final _Pattern pattern;
  final String? requiredLiteral;
}

/// Buckets are indexed lazily on first use, so the
/// first fa frame does not also pay to index all 311
/// patterns on top of compiling them.
final Map<String, List<_IndexedPattern>> _indexedBuckets = {};

List<_IndexedPattern> _bucket(String key) =>
    _indexedBuckets.putIfAbsent(key, () {
      final bucket = _patterns[key];
      if (bucket == null) return const [];
      return [
        for (final p in bucket)
          _IndexedPattern(p, requiredLiteralOf(p.regex.pattern)),
      ];
    });

/// The longest literal substring [source] provably
/// requires, or null. Conservative by construction: the
/// template shapes here are `^literal(.+?)literal…$`
/// with escaped punctuation; any other regex construct
/// (alternation, class, quantifier, wildcard outside a
/// capture) returns null and the caller falls back to
/// the plain regex scan. A run is only used at length
/// ≥ 4, where `contains` beats the regex it replaces.
@visibleForTesting
String? requiredLiteralOf(String source) {
  var best = '';
  var run = StringBuffer();
  void flush() {
    if (run.length > best.length) best = run.toString();
    run = StringBuffer();
  }

  var i = 0;
  while (i < source.length) {
    final c = source[i];
    if (c == r'\') {
      if (i + 1 >= source.length) return null;
      final next = source[i + 1];
      // \d \w \s \b … are classes/boundaries, not literals.
      if (_hasAsciiLetter(next)) return null;
      run.write(next);
      i += 2;
    } else if (c == '(') {
      // Only the lazy capture shape is a known template part.
      if (!source.startsWith('(.+?)', i)) return null;
      flush();
      i += 5;
    } else if (c == '^' || c == r'$') {
      flush();
      i++;
    } else if ('|[]*+?{}.'.contains(c)) {
      return null;
    } else {
      run.write(c);
      i++;
    }
  }
  flush();
  return best.length >= 4 ? best : null;
}

String? _match(AppLocalizations l, String message, int depth) {
  final exact = _exact[message];
  if (exact != null) return exact(l, const []);
  // First ASCII-letter run (the bucket key), scanned
  // directly instead of allocating a RegExp per call.
  var end = 0;
  while (end < message.length) {
    final c = message.codeUnitAt(end);
    if (!((c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A))) break;
    end++;
  }
  final firstWord = end == 0 ? '' : message.substring(0, end);
  // H1: a non-ASCII-letter start has firstWord '' — the
  // catch-all bucket must be scanned ONCE, not twice.
  final buckets = firstWord.isEmpty
      ? [_bucket('')]
      : [_bucket(firstWord), _bucket('')];
  for (final bucket in buckets) {
    for (final indexed in bucket) {
      final literal = indexed.requiredLiteral;
      if (literal != null && !message.contains(literal)) continue;
      final p = indexed.pattern;
      final m = p.regex.firstMatch(message);
      if (m == null) continue;
      final args = [
        for (var i = 1; i <= m.groupCount; i++)
          depth < 2 ? _localizeArg(l, m.group(i)!, depth) : m.group(i)!,
      ];
      return p.render(l, args);
    }
  }
  return null;
}

/// An interpolated value: itself a canonical message (or a
/// joined list of them) renders localized; anything else
/// (names, addresses, numbers, server text) is untouched.
String _localizeArg(AppLocalizations l, String arg, int depth) {
  final whole = _match(l, arg, depth + 1);
  if (whole != null) return whole;
  for (final sep in const ['; ', ', ']) {
    if (!arg.contains(sep)) continue;
    final parts = arg.split(sep);
    var changed = false;
    final out = [
      for (final part in parts)
        () {
          final r = _match(l, part, depth + 1) ?? part;
          if (r != part) changed = true;
          return r;
        }(),
    ];
    if (changed) return out.join(sep);
  }
  return arg;
}

final Map<String, _Render> _exact = {
  'Another engine did not stop, so this engine was not started. Disconnect it first, then connect again.':
      (l, _) => l.engineText0002,
  'all WARP protocols were recently blocked on this network; try again later': (
    l,
    _,
  ) => l.engineText0003,
  'a WARP identity could not be made on this network': (l, _) =>
      l.engineText0004,
  'the engine did not connect in time': (l, _) => l.engineText0005,
  'the engine could not start': (l, _) => l.engineText0006,
  'the engine said this tunnel was validated, but no data passed this app\'s own check and the exit check never answered — the connection was not started':
      (l, _) => l.engineText0007,
  'the VPN tunnel did not come up': (l, _) => l.engineText0008,
  'the engine exited before connecting': (l, _) => l.engineText0011,
  'the tunnel answered, but not through WARP (warp=off)': (l, _) =>
      l.engineText0012,
  'the engine exited before its data could be proven': (l, _) =>
      l.engineText0013,
  'Disconnect did not finish — the session may still be running. Try Disconnect again.':
      (l, _) => l.engineText0016,
  'disconnect before scanning': (l, _) => l.engineText0017,
  'aether state unavailable': (l, _) => l.engineText0018,
  'The settings file could not be read, so the restore was not applied.': (
    l,
    _,
  ) => l.engineText0021,
  'settings file unreadable — saves are paused so the original is not overwritten':
      (l, _) => l.engineText0022,
  'Installing…': (l, _) => l.engineText0026,
  'Getting configs…': (l, _) => l.engineText0027,
  'Retrying…': (l, _) => l.engineText0028,
  'Config fetch failed.': (l, _) => l.engineText0029,
  'No config answered on the clean IP; everyone races on their own address.': (
    l,
    _,
  ) => l.engineText0031,
  'Finding a clean IP…': (l, _) => l.engineText0032,
  'Choosing a test config…': (l, _) => l.engineText0033,
  'No clean IP held steady; each panel races on its own address.': (l, _) =>
      l.engineText0034,
  'Qualifying…': (l, _) => l.engineText0035,
  'Could not be installed': (l, _) => l.engineText0036,
  'Gave no config': (l, _) => l.engineText0037,
  'Invalid configuration': (l, _) => l.engineText0038,
  'Server unreachable': (l, _) => l.engineText0039,
  'TLS handshake refused': (l, _) => l.engineText0040,
  'No response through the tunnel': (l, _) => l.engineText0041,
  'Not testable in this build': (l, _) => l.engineText0042,
  'Best overall': (l, _) => l.engineText0043,
  'Lowest latency': (l, _) => l.engineText0044,
  'Most stable': (l, _) => l.engineText0045,
  'Best reach': (l, _) => l.engineText0046,
  'No answer from the race plugin.': (l, _) => l.engineText0047,
  'Deploy failed.': (l, _) => l.engineText0048,
  'No MLM worker on this account — deploy MLM first.': (l, _) =>
      l.engineText0049,
  'MLM is not deployed as a full panel on this account.': (l, _) =>
      l.engineText0050,
  'The MLM panel did not answer.': (l, _) => l.engineText0051,
  'Config Studio is not set up on this account.': (l, _) => l.engineText0052,
  'Config Studio: not_configured — no API key on this account.': (l, _) =>
      l.engineText0053,
  'Config Studio: malformed_response.': (l, _) => l.engineText0054,
  'Config Studio: no config made for the arena user.': (l, _) =>
      l.engineText0055,
  'Config Studio: the arena user’s subscription had no config.': (l, _) =>
      l.engineText0056,
  'Config Studio: network — the worker did not answer.': (l, _) =>
      l.engineText0058,
  'The MLM panel refused the arena user.': (l, _) => l.engineText0060,
  'The MLM panel gave the arena user no config.': (l, _) => l.engineText0061,
  'Unknown panel.': (l, _) => l.engineText0062,
  'No BPB worker or subscription path on this account.': (l, _) =>
      l.engineText0064,
  'Subscription fetch failed.': (l, _) => l.engineText0066,
  'No Edge worker or UUID on this account.': (l, _) => l.engineText0067,
  'No Nahan worker on this account.': (l, _) => l.engineText0068,
  'No Netra worker or subscription path on this account.': (l, _) =>
      l.engineText0069,
  'the name resolves': (l, _) => l.engineText0074,
  'the name does not resolve': (l, _) => l.engineText0075,
  'the TLS handshake completes': (l, _) => l.engineText0078,
  'the TLS handshake fails': (l, _) => l.engineText0079,
  'no HTTP response arrives': (l, _) => l.engineText0081,
  'Could not save to disk — changes are kept only until the app closes.': (
    l,
    _,
  ) => l.engineText0084,
  'The saved data was damaged and could not be read, so this section started fresh. The damaged file was kept aside.':
      (l, _) => l.engineText0085,
  'The saved data could not be read, so changes are kept in memory only — the original file is not overwritten.':
      (l, _) => l.engineText0086,
  'The device vault could not store your credentials, so changes are not being saved to disk (no unencrypted fallback). Saving again will retry the vault.':
      (l, _) => l.engineText0087,
  'bad DNS name': (l, _) => l.engineText0090,
  'bad DNS pointer': (l, _) => l.engineText0091,
  'bad DNS label': (l, _) => l.engineText0092,
  'No connectivity at all on this network — check the line before Cloudflare.':
      (l, _) => l.engineText0093,
  'DNS answers look poisoned here — a clean resolver or a proven edge may help.':
      (l, _) => l.engineText0094,
  'The server name is filtered — split ClientHello / fragment routes are the ones to try.':
      (l, _) => l.engineText0095,
  'Cloudflare addresses do not answer from here — try a tunnel first, then the panel deploy.':
      (l, _) => l.engineText0096,
  'The Cloudflare credential was rejected — check the token in the Cloud tab.':
      (l, _) => l.engineText0097,
  'Cloudflare is reachable but something on the path fails — see the stage verdicts.':
      (l, _) => l.engineText0098,
  'Cloudflare mostly works here; the degraded stages name what is flaky.': (
    l,
    _,
  ) => l.engineText0099,
  'Cloudflare looks fine from here.': (l, _) => l.engineText0100,
  'account gone': (l, _) => l.engineText0101,
  'CONTROL strategy must carry a RouteSpec and nothing else': (l, _) =>
      l.engineText0102,
  'DATA strategy must carry a ShapeSpec and nothing else': (l, _) =>
      l.engineText0103,
  'a result is ok iff it has no failure class': (l, _) => l.engineText0104,
  'no account added': (l, _) => l.engineText0105,
  'no workers.dev subdomain': (l, _) => l.engineText0106,
  'config is not an object': (l, _) => l.engineText0107,
  'config does not parse': (l, _) => l.engineText0108,
  'DATA stages need a core measure, not a CONTROL validator': (l, _) =>
      l.engineText0109,
  'no DATA measure wired': (l, _) => l.engineText0110,
  'CFNet is off (build 2176: diagnosis only, DEFAULT OFF)': (l, _) =>
      l.engineText0111,
  'This account has no workers.dev subdomain yet.': (l, _) => l.engineText0113,
  'Could not create a workers.dev subdomain. Create one in the Cloudflare dashboard.':
      (l, _) => l.engineText0114,
  'Token is empty': (l, _) => l.engineText0121,
  'Cloudflare could not be reached reliably. This network may be blocked or slow.':
      (l, _) => l.engineText0122,
  'The credentials were rejected. If you entered a Global API Key, add the account email too.':
      (l, _) => l.engineText0123,
  'The credentials were rejected. Check the token and try again.': (l, _) =>
      l.engineText0124,
  'No Cloudflare account was found for these credentials.': (l, _) =>
      l.engineText0125,
  'This Cloudflare account is already added.': (l, _) => l.engineText0126,
  'Secure device storage is unavailable.': (l, _) => l.engineText0127,
  'This MLM panel is managed by Config Studio; deploy it from Studio, not here.':
      (l, _) => l.engineText0135,
  'The code received is not Spider\'s Worker.': (l, _) => l.engineText0137,
  'The code received is not Nova.': (l, _) => l.engineText0138,
  'Nova\'s code does not match the developer\'s own SHA-256; not installed.': (
    l,
    _,
  ) => l.engineText0139,
  'The code received is not Netra.': (l, _) => l.engineText0141,
  'The code received is not Gozargah.': (l, _) => l.engineText0142,
  'Could not upload the Gemini exit worker.': (l, _) => l.engineText0145,
  'The gateway id is not valid.': (l, _) => l.engineText0147,
  'The Worker address is not valid.': (l, _) => l.engineText0148,
  'The tunnel path is not valid.': (l, _) => l.engineText0149,
  'The port is not valid.': (l, _) => l.engineText0150,
  'The gateway is not installed on this account.': (l, _) => l.engineText0151,
  'Zeus has no deployer in Ember, so there is no install to fetch configs from.':
      (l, _) => l.engineText0152,
  'No configs came back.': (l, _) => l.engineText0155,
  'The Netra panel is not installed on this account.': (l, _) =>
      l.engineText0156,
  'Netra\'s subscription was empty.': (l, _) => l.engineText0157,
  'Gozargah returned no session cookie.': (l, _) => l.engineText0158,
  'The Gozargah panel is not installed on this account.': (l, _) =>
      l.engineText0159,
  'The arena user could not be made in Gozargah.': (l, _) => l.engineText0160,
  'Gozargah gave no subscription token.': (l, _) => l.engineText0161,
  'Gozargah\'s subscription was empty.': (l, _) => l.engineText0162,
  'The Nova panel is not installed on this account.': (l, _) =>
      l.engineText0164,
  'Nova\'s subscription was empty.': (l, _) => l.engineText0165,
  'The Spider panel is not installed on this account.': (l, _) =>
      l.engineText0166,
  'Could not create the panel registry namespace.': (l, _) => l.engineText0168,
  'Checking the subdomain…': (l, _) => l.engineText0171,
  'Uploading the worker…': (l, _) => l.engineText0172,
  'Enabling the address…': (l, _) => l.engineText0174,
  'Ready. From now on the WireGuard, WARP-in-WARP and MASQUE identity is made through your own worker.':
      (l, _) => l.engineText0176,
  'Worker setup failed.': (l, _) => l.engineText0178,
  'Bad answer from the WARP API': (l, _) => l.engineText0179,
  'no device id in the answer': (l, _) => l.engineText0180,
  'no token in the answer': (l, _) => l.engineText0181,
  'no config in the answer': (l, _) => l.engineText0182,
  'no peer in the answer': (l, _) => l.engineText0183,
  'Cloudflare rate-limits WARP registration through Workers (error 1015), and the direct route is filtered here':
      (l, _) => l.engineText0184,
  'the core did not start': (l, _) => l.engineText0185,
  'settings without config': (l, _) => l.engineText0186,
  'no sign-in link': (l, _) => l.engineText0187,
  'the TUN mode is not available here': (l, _) => l.engineText0188,
  'Mozilla could not connect.': (l, _) => l.engineText0189,
  'connection test did not answer': (l, _) => l.engineText0192,
  'Lantern did not connect in four minutes. Try again a little later — the first server list is needed only once, and later connects take seconds.':
      (l, _) => l.engineText0196,
  'Your private server was not confirmed by the Lantern core — check the key and try again.':
      (l, _) => l.engineText0201,
  'Another engine did not stop, so Lantern was not started. Disconnect it first, then connect again.':
      (l, _) => l.engineText0202,
  'Lantern connected, but no traffic has moved yet — the session is unproven.':
      (l, _) => l.engineText0203,
  'Lantern did not stop — the session may still be running. Try Disconnect again.':
      (l, _) => l.engineText0205,
  'Starting the core…': (l, _) => l.engineText0206,
  'Tunnel up — traffic not proven': (l, _) => l.engineText0207,
  'lantern state unavailable': (l, _) => l.engineText0208,
  'Domain': (l, _) => l.engineText0212,
  'Inbound tag': (l, _) => l.engineText0216,
  'Installed': (l, _) => l.engineText0217,
  'Making a WARP identity is filtered on this network — the WARP identity could not be made directly or through the worker':
      (l, _) => l.engineText0218,
  'Making a WARP identity is filtered on this network.': (l, _) =>
      l.engineText0220,
  'Network': (l, _) => l.engineText0221,
  'Port': (l, _) => l.engineText0222,
  'Protocol': (l, _) => l.engineText0223,
  'The WARP identity could not be made': (l, _) => l.engineText0228,
  'The Warp ping identity could not be made — Ping-all needs one before it can measure. Check the connection and try again.':
      (l, _) => l.engineText0231,
  'core-rejected:validator-unavailable': (l, _) => l.engineText0243,
  'its previous server': (l, _) => l.engineText0245,
  'the core did not answer the start request in time': (l, _) =>
      l.engineText0251,
  'the core did not answer the stop request in time': (l, _) =>
      l.engineText0252,
  'the engine answered, but real data did not pass through it — the connection was not started':
      (l, _) => l.engineText0254,
  'Proxy and hosting flags are not reported by this source': (l, _) =>
      l.engineText0272,
  'Flagged as a proxy': (l, _) => l.engineText0273,
  'Datacenter / hosting address': (l, _) => l.engineText0274,
  'Mobile carrier address': (l, _) => l.engineText0275,
  'No proxy or hosting flags': (l, _) => l.engineText0276,
  'checked just now': (l, _) => l.engineText0277,
  'The check did not run.': (l, _) => l.engineText0280,
  'No service answered — the node may be dead, or its exit blocks these sites.':
      (l, _) => l.engineText0282,
  'Could not save the OpenVPN profile securely (device vault unavailable) — nothing was written unencrypted.':
      (l, _) => l.engineText0284,
  'Imported profile': (l, _) => l.engineText0285,
  'Another engine did not stop, so OpenVPN was not started. Disconnect it first, then connect again.':
      (l, _) => l.engineText0286,
  'OpenVPN did not stop — the session may still be running. Try Disconnect again.':
      (l, _) => l.engineText0288,
  'Verifying the tunnel…': (l, _) => l.engineText0291,
  'openvpn state unavailable': (l, _) => l.engineText0292,
  'No CDN edge answered — every candidate failed its TLS handshake.': (l, _) =>
      l.engineText0294,
  'No CDN edge answered within the scan time budget.': (l, _) =>
      l.engineText0296,
  'No CDN edges are configured to scan.': (l, _) => l.engineText0298,
  'TLS Obfuscated SSH': (l, _) => l.engineText0299,
  'Meek (fronted HTTP)': (l, _) => l.engineText0300,
  'Meek (fronted QUIC)': (l, _) => l.engineText0301,
  'Meek (unfronted HTTPS)': (l, _) => l.engineText0302,
  'Meek (unfronted, session ticket)': (l, _) => l.engineText0303,
  'Your saved data was written by a newer build of Ember — this build will not overwrite it.':
      (l, _) => l.engineText0304,
  'Another engine did not stop, so Psiphon was not started. Disconnect it first, then connect again.':
      (l, _) => l.engineText0305,
  'The previous Psiphon session did not stop, so the new one was not started.':
      (l, _) => l.engineText0306,
  'Clean IP needs CDN fronting on — enable it in Psiphon settings, then run CDN edges → Test all.':
      (l, _) => l.engineText0307,
  'Clean IP needs at least one reachable CDN edge — open Psiphon settings → CDN edges and run Test all.':
      (l, _) => l.engineText0308,
  'Proxy server method needs an upstream proxy address.': (l, _) =>
      l.engineText0309,
  'Psiphon reported connected, but no traffic passed through it — the connection was not started.':
      (l, _) => l.engineText0311,
  'Psiphon did not stop — the session may still be running. Try Disconnect again.':
      (l, _) => l.engineText0312,
  'Psiphon got stuck while starting and its process was restarted. Tap Connect to try again.':
      (l, _) => l.engineText0313,
  '(the session log wrote nothing)': (l, _) => l.engineText0315,
  'psiphon state unavailable': (l, _) => l.engineText0316,
  'Direct (all protocols)': (l, _) => l.engineText0317,
  'Conduit (via other users)': (l, _) => l.engineText0318,
  'Panel unreachable — check the server and the panel URL.': (l, _) =>
      l.engineText0319,
  'Panel not found at this address — paste the full panel URL, including its path.':
      (l, _) => l.engineText0320,
  'Panel login failed — check the password.': (l, _) => l.engineText0321,
  'Too many failed logins — the panel locks for 5 minutes. Wait, then try once.':
      (l, _) => l.engineText0322,
  'The panel answered in an unexpected way.': (l, _) => l.engineText0323,
  'status payload is not a list': (l, _) => l.engineText0324,
  'status row is not an object': (l, _) => l.engineText0325,
  'status row name is not a panel name': (l, _) => l.engineText0326,
  'probe payload is not an object': (l, _) => l.engineText0327,
  'URnetwork did not connect in four minutes. Try again a little later.': (
    l,
    _,
  ) => l.engineText0329,
  'The location list could not be loaded.': (l, _) => l.engineText0330,
  'This account has no saved key — remove the account and add it again.': (
    l,
    _,
  ) => l.engineText0331,
  'The device session could not be saved to the vault.': (l, _) =>
      l.engineText0332,
  'Add a URnetwork account first — Settings → URnetwork holds the accounts this engine connects with.':
      (l, _) => l.engineText0333,
  'Another engine did not stop, so URnetwork was not started. Disconnect it first, then connect again.':
      (l, _) => l.engineText0334,
  'The previous URnetwork session did not stop, so the new one was not started. Try Disconnect, then connect again.':
      (l, _) => l.engineText0335,
  'URnetwork could not be started.': (l, _) => l.engineText0336,
  'URnetwork connected, but no traffic has moved yet — the session is unproven.':
      (l, _) => l.engineText0337,
  'URnetwork did not stop — the session is still running. Try Disconnect again.':
      (l, _) => l.engineText0338,
  'ur state unavailable': (l, _) => l.engineText0339,
  'URnetwork refused the API key — check the key for this account.': (l, _) =>
      l.engineText0340,
  'URnetwork is unreachable — check the connection and try again.': (l, _) =>
      l.engineText0341,
  'URnetwork answered in an unexpected way.': (l, _) => l.engineText0342,
  'balance is not an object': (l, _) => l.engineText0343,
  'proxies payload is not an object': (l, _) => l.engineText0344,
  'locations payload is not an object': (l, _) => l.engineText0345,
  'createProxy needs a country or bestAvailable': (l, _) => l.engineText0349,
  'The normal search connected — no deep search needed.': (l, _) =>
      l.engineText0350,
  'A deep search already ran for this attempt.': (l, _) => l.engineText0351,
  'The normal search found candidates but none connected — a longer search would find the same candidates.':
      (l, _) => l.engineText0352,
  'The normal search found nothing — a deep search (up to 3 minutes) scans more endpoints.':
      (l, _) => l.engineText0353,
  'Cloudflare did not enable WARP for this account.': (l, _) =>
      l.engineText0355,
  'Cloudflare answered without a usable identity.': (l, _) => l.engineText0356,
  'Mirage · ClientHello split': (l, _) => l.engineText0357,
  'F1 · First byte alone': (l, _) => l.engineText0358,
  'F2 · Split after 5 bytes': (l, _) => l.engineText0359,
  'F3 · Split at 5, then 1-byte records': (l, _) => l.engineText0360,
  'F6 · 16-byte records, 10 ms apart': (l, _) => l.engineText0361,
  'F7 · 32-byte records, 50 ms apart': (l, _) => l.engineText0362,
  'F8 · Two records, split in the middle': (l, _) => l.engineText0363,
  'F9 · 300-byte record, then 32-byte records': (l, _) => l.engineText0364,
  'F12 · 75-byte records, 15 ms apart': (l, _) => l.engineText0365,
  'F13 · 150-byte records, 15 ms apart': (l, _) => l.engineText0366,
  'F14 · 1-byte records, 1 ms apart': (l, _) => l.engineText0367,
  'F15 · Split at 5, then 1-byte records, 1 ms apart': (l, _) =>
      l.engineText0368,
  'Z1 · Zapret multisplit (2 / 5 / 10 / 18)': (l, _) => l.engineText0369,
  'Z1R · Zapret multisplit, randomized band': (l, _) => l.engineText0370,
  'Z2 · Zapret split, fine records (1 / 3 / 7)': (l, _) => l.engineText0371,
  'Z3 · Zapret feint, then splits': (l, _) => l.engineText0372,
  'Z4 · Zapret multisplit, delayed segments': (l, _) => l.engineText0373,
  'Z5 · Zapret multisplit, dense cuts': (l, _) => l.engineText0374,
  'Cipher suites are set, but the core only honours them with the "unsafe" fingerprint. Set the fingerprint to unsafe, or clear the cipher suites.':
      (l, _) => l.engineText0375,
  'Fingerprint looks like a certificate pin (64 hex characters) — put it in the Certificate pin field instead.':
      (l, _) => l.engineText0377,
  'node quarantined': (l, _) => l.engineText0380,
  'balancer needs at least two servable members': (l, _) => l.engineText0381,
  'bridgeState state unavailable': (l, _) => l.engineText0390,
  'invalid IPv4 address': (l, _) => l.engineText0391,
  'the profile has no server address': (l, _) => l.engineText0393,
  'the profile has no valid server port': (l, _) => l.engineText0394,
  'the profile carries a finalMask Concord cannot apply': (l, _) =>
      l.engineText0395,
  'the profile carries a dial mode Concord cannot apply': (l, _) =>
      l.engineText0396,
  'the profile carries VLESS encryption Concord cannot apply': (l, _) =>
      l.engineText0397,
  'the profile carries a TLS certificate pin Concord cannot apply': (l, _) =>
      l.engineText0398,
  'the profile carries TLS certificate pins Concord cannot apply': (l, _) =>
      l.engineText0399,
  'the profile carries REALITY PQ verification Concord cannot apply': (l, _) =>
      l.engineText0400,
  'the profile carries an XDNS/XICMP mask Concord cannot apply': (l, _) =>
      l.engineText0401,
  'the profile dials the network gateway, which Concord cannot resolve': (
    l,
    _,
  ) => l.engineText0402,
  'the profile carries anti-filter shaping Concord cannot apply': (l, _) =>
      l.engineText0403,
  'the profile is dialed through a desync hop Concord cannot apply': (l, _) =>
      l.engineText0404,
  'the profile forces mux, which Concord cannot apply': (l, _) =>
      l.engineText0405,
  'the profile carries TLS cipher suites Concord cannot apply': (l, _) =>
      l.engineText0406,
  'the profile carries a REALITY spiderX Concord cannot apply': (l, _) =>
      l.engineText0407,
  'the profile carries a gRPC authority Concord cannot apply': (l, _) =>
      l.engineText0408,
  'the profile carries ECH settings Concord cannot apply': (l, _) =>
      l.engineText0409,
  'the profile carries a TLS fingerprint Concord cannot apply': (l, _) =>
      l.engineText0410,
  'the profile carries ALPN settings Concord cannot apply': (l, _) =>
      l.engineText0411,
  'a REALITY profile needs its public key': (l, _) => l.engineText0414,
  'the REALITY public key is not one Concord can apply': (l, _) =>
      l.engineText0415,
  'the REALITY short ID is not one Concord can apply': (l, _) =>
      l.engineText0416,
  'the profile carries an h2 transport without TLS Concord cannot apply': (
    l,
    _,
  ) => l.engineText0421,
  'the profile carries a header camouflage type Concord cannot apply': (l, _) =>
      l.engineText0422,
  'the profile carries transport headers Concord cannot apply': (l, _) =>
      l.engineText0423,
  'the profile carries WebSocket early data Concord cannot apply': (l, _) =>
      l.engineText0424,
  'the profile carries XHTTP extra settings Concord cannot apply': (l, _) =>
      l.engineText0425,
  'the profile carries an XHTTP mode Concord cannot apply': (l, _) =>
      l.engineText0427,
  'the profile carries a gRPC mode Concord cannot apply': (l, _) =>
      l.engineText0428,
  'the profile carries a gRPC service name Concord cannot apply': (l, _) =>
      l.engineText0429,
  'the profile carries a transport mode Concord cannot apply': (l, _) =>
      l.engineText0430,
  'the profile carries a flow Concord cannot apply': (l, _) => l.engineText0433,
  'the profile carries a vision flow without TLS Concord cannot apply': (
    l,
    _,
  ) => l.engineText0434,
  'the profile has no UUID': (l, _) => l.engineText0436,
  'the profile UUID is not one Concord can apply': (l, _) => l.engineText0437,
  'the profile carries a VMess cipher Concord cannot apply': (l, _) =>
      l.engineText0438,
  'the profile has no password': (l, _) => l.engineText0439,
  'the profile has no TUIC password': (l, _) => l.engineText0440,
  'the profile carries a TUIC congestion choice Concord cannot apply': (l, _) =>
      l.engineText0441,
  'the profile carries a TUIC UDP relay mode Concord cannot apply': (l, _) =>
      l.engineText0442,
  'the profile carries a TUIC heartbeat Concord cannot apply': (l, _) =>
      l.engineText0443,
  'the profile has no Shadowsocks method': (l, _) => l.engineText0444,
  'the WireGuard profile has no key pair': (l, _) => l.engineText0446,
  'the WireGuard keys are not ones Concord can apply': (l, _) =>
      l.engineText0447,
  'the SSH profile has no password or private key': (l, _) => l.engineText0448,
  'the profile has no username': (l, _) => l.engineText0449,
  'the profile carries Hysteria2 obfs without a password Concord cannot apply':
      (l, _) => l.engineText0451,
  'the profile carries gecko packet sizes Concord cannot apply': (l, _) =>
      l.engineText0452,
  'the profile carries a Hysteria2 congestion choice Concord cannot apply': (
    l,
    _,
  ) => l.engineText0453,
  'the profile carries a Hysteria2 port range Concord cannot apply': (l, _) =>
      l.engineText0454,
  'the profile carries NaiveProxy options (insecure_concurrency) Concord cannot apply':
      (l, _) => l.engineText0457,
  'the Shadowsocks shadow-tls plugin has no host or password Concord can apply':
      (l, _) => l.engineText0459,
  'the profile carries WireGuard fallback endpoints the plain-WireGuard walk dials and Concord cannot':
      (l, _) => l.engineText0464,
  'the profile carries WireGuard interface extras Concord cannot apply': (
    l,
    _,
  ) => l.engineText0465,
  'the WireGuard local address is not one Concord can apply': (l, _) =>
      l.engineText0466,
  'the profile carries WireGuard local addresses Concord cannot apply': (
    l,
    _,
  ) => l.engineText0467,
  'the WireGuard allowed IPs are not ones Concord can apply': (l, _) =>
      l.engineText0468,
  'the WireGuard reserved bytes are not ones Concord can apply': (l, _) =>
      l.engineText0469,
  'the profile carries AmneziaWG parameters Concord cannot apply': (l, _) =>
      l.engineText0470,
  'Another VPN is active right now and holds the tunnel — Ember cannot connect until it is disconnected.':
      (l, _) => l.engineText0475,
  'An always-on VPN with lockdown is set in the system settings: the system blocks all traffic outside that VPN and will keep reclaiming the tunnel from Ember.':
      (l, _) => l.engineText0476,
  'An always-on VPN is set in the system settings: the system may reclaim the tunnel from Ember whenever that VPN restarts.':
      (l, _) => l.engineText0477,
  'The STUN test itself could not run, so the NAT type is unknown — this says nothing about whether UDP is blocked on this path.':
      (l, _) => l.engineText0479,
  'No STUN server answered over UDP — UDP appears blocked or filtered on this path.':
      (l, _) => l.engineText0482,
  'Server answers a plain connection': (l, _) => l.engineText0484,
  'TLS handshake answers': (l, _) => l.engineText0486,
  'The server completed a TLS handshake with this profile\'s name.': (l, _) =>
      l.engineText0487,
  'The TLS handshake was reset or timed out — on a filtered network this is the classic sign the server\'s name is being blocked. A fragment or ECH shape may get through.':
      (l, _) => l.engineText0488,
  'A real request crosses': (l, _) => l.engineText0489,
  'The entry point may answer, but no real request came back through the profile. The server may be full or dead, or the session is being frozen after the handshake.':
      (l, _) => l.engineText0491,
  'NAT type (STUN)': (l, _) => l.engineText0492,
  'L3 bridge': (l, _) => l.engineText0493,
  'L3 bridge session is up': (l, _) => l.engineText0494,
  'Traffic crosses inside the tunnel': (l, _) => l.engineText0496,
  'The bridge has reported traffic flowing through the tunnel — the data plane is proven.':
      (l, _) => l.engineText0497,
  'The bridge is up but no traffic has proven through it yet, so names and data inside the tunnel are not verified.':
      (l, _) => l.engineText0498,
  'Local proxy port is open': (l, _) => l.engineText0499,
  'Names resolve and data crosses inside the tunnel': (l, _) =>
      l.engineText0502,
  'The port is open but a request by name did not come back: either DNS inside the tunnel is failing or the data path is frozen.':
      (l, _) => l.engineText0504,
  'Exit identity': (l, _) => l.engineText0505,
  'Control D': (l, _) => l.engineText0506,
  'dnsttState state unavailable': (l, _) => l.engineText0507,
  'Stock': (l, _) => l.engineText0508,
  'The config exactly as stored — the baseline a connect dials today.': (
    l,
    _,
  ) => l.engineText0509,
  'TLS fragment (F12)': (l, _) => l.engineText0510,
  'The ClientHello in 75-byte records, 15 ms apart.': (l, _) =>
      l.engineText0511,
  'Unsafe fingerprint + cipher suites': (l, _) => l.engineText0512,
  'The unfilter cipher-suite order with the unsafe fingerprint. The fingerprint half does nothing on KCP transports.':
      (l, _) => l.engineText0513,
  'dialMode urgent byte (oob.0)': (l, _) => l.engineText0514,
  'An urgent byte appended to the first write.': (l, _) => l.engineText0515,
  'Mirage ClientHello split': (l, _) => l.engineText0516,
  'A zero-length record, a 104-byte record, then 1-byte records.': (l, _) =>
      l.engineText0517,
  'Fragment: first byte alone': (l, _) => l.engineText0518,
  'The first ClientHello byte travels in its own record.': (l, _) =>
      l.engineText0519,
  'Fragment F2: first two bytes, then rest': (l, _) => l.engineText0520,
  'The first two ClientHello bytes each travel in their own record, then the rest goes whole.':
      (l, _) => l.engineText0521,
  'Fragment F3: small head, big tail': (l, _) => l.engineText0522,
  'A 5-byte first record, then the remainder in one large record.': (l, _) =>
      l.engineText0523,
  'Fragment F6: many medium cuts': (l, _) => l.engineText0524,
  'The ClientHello cut into a run of 64-byte records.': (l, _) =>
      l.engineText0525,
  'Fragment F7: progressive cuts': (l, _) => l.engineText0526,
  'Records grow as they go — 10, 50, 100, then 200 bytes each.': (l, _) =>
      l.engineText0527,
  'Fragment F8: record-pair chop': (l, _) => l.engineText0528,
  'The head of the ClientHello cut two bytes at a time.': (l, _) =>
      l.engineText0529,
  'Fragment F9: SNI-length probe': (l, _) => l.engineText0530,
  'Even 24-byte records across the name region.': (l, _) => l.engineText0531,
  'Fragment F13: slow drip': (l, _) => l.engineText0532,
  '8-byte records sent 50 ms apart, so the hello arrives as a slow drip.': (
    l,
    _,
  ) => l.engineText0533,
  'Fragment F14: big first record': (l, _) => l.engineText0534,
  'A 512-byte first record, then a 64-byte one.': (l, _) => l.engineText0535,
  'Fragment F15: two-record split': (l, _) => l.engineText0536,
  'The hello split into two 100-byte records.': (l, _) => l.engineText0537,
  'Zapret multisplit': (l, _) => l.engineText0538,
  'Zapret-style desync: the ClientHello cut at 2, 5, 10 and 18 bytes, so no single record boundary reveals the whole name.':
      (l, _) => l.engineText0539,
  'Zapret multisplit, randomized': (l, _) => l.engineText0540,
  'Zapret-style desync with per-connection random cut positions around the multisplit geometry — the pattern changes every time it connects.':
      (l, _) => l.engineText0541,
  'Zapret split, fine records': (l, _) => l.engineText0542,
  'Zapret-style desync: cuts at 1, 3 and 7 bytes, then the rest travels whole.':
      (l, _) => l.engineText0543,
  'Zapret feint, then splits': (l, _) => l.engineText0544,
  'A zero-length first record — the fragmenter\'s stand-in for Zapret\'s fake first packet — then splits at 2 and 104 bytes.':
      (l, _) => l.engineText0545,
  'Zapret multisplit, delayed': (l, _) => l.engineText0546,
  'Zapret-style desync: the multisplit cuts at 2, 5, 10 and 18 bytes, with a 10 ms pause between segments so each cut leaves as its own TCP segment instead of merging into one write.':
      (l, _) => l.engineText0547,
  'Zapret multisplit, dense cuts': (l, _) => l.engineText0548,
  'Zapret-style desync: cuts repeated across the whole name — at 1, 3, 6, 10, 15, 21, 28 and 36 bytes — so no small reassembly window holds the whole SNI.':
      (l, _) => l.engineText0549,
  'Zapret engine: SNI multisplit': (l, _) => l.engineText0550,
  'The Zapret desync engine (ciadpi) as a local proxy: the server dial crosses it, and it cuts the ClientHello into segments at SNI+2 and SNI+5.':
      (l, _) => l.engineText0551,
  'Zapret engine: TLS record split': (l, _) => l.engineText0552,
  'The Zapret engine splits the ClientHello into separate TLS records inside the SNI (at SNI+3) — valid TLS layering the filter cannot join.':
      (l, _) => l.engineText0553,
  'Zapret engine: fake first packet': (l, _) => l.engineText0554,
  'The Zapret engine sends a fake first segment carrying a decoy name (www.google.com) with a dying TTL, then the real handshake — the filter reads the decoy, the segment never arrives.':
      (l, _) => l.engineText0555,
  'Zapret engine: disorder': (l, _) => l.engineText0556,
  'The Zapret engine sends the segment under the SNI cut last; the stack restores the order, the filter\'s window closes first.':
      (l, _) => l.engineText0557,
  'Zapret engine: out-of-band byte': (l, _) => l.engineText0558,
  'The Zapret engine sends one byte at the SNI cut as TCP urgent (out-of-band) data, which stream reassemblers on the path drop.':
      (l, _) => l.engineText0559,
  'Zapret engine: disorder + OOB': (l, _) => l.engineText0560,
  'The Zapret engine combines disorder with the out-of-band byte at the SNI cut.':
      (l, _) => l.engineText0561,
  'Mixed-case SNI': (l, _) => l.engineText0562,
  'The server name sent in MiXeD case, which byte-exact filters miss.': (
    l,
    _,
  ) => l.engineText0563,
  'Encrypted ClientHello, using Cloudflare\'s public ECH keys.': (l, _) =>
      l.engineText0564,
  'Unfilter shape': (l, _) => l.engineText0565,
  'The unfilter fingerprint, cipher order and hello mask together.': (l, _) =>
      l.engineText0566,
  'TCP noise': (l, _) => l.engineText0567,
  'Freedom noise packets ahead of UDP traffic — in this core they are sent only for UDP destinations, so a TCP profile sees no change from this strategy.':
      (l, _) => l.engineText0568,
  'The strategy feed is too large to accept safely.': (l, _) =>
      l.engineText0570,
  'Could not reach the strategy feed — check your connection and try again.': (
    l,
    _,
  ) => l.engineText0571,
  'The strategy feed is not valid JSON.': (l, _) => l.engineText0572,
  'The strategy feed is not a strategy document.': (l, _) => l.engineText0573,
  'The strategy feed is missing its strategy list.': (l, _) => l.engineText0575,
  'No profiles to choose from.': (l, _) => l.engineText0576,
  'No delay-test results on this network yet — run a delay test first.': (
    l,
    _,
  ) => l.engineText0577,
  'Every tested profile failed its last delay tests on this network — no safe pick.':
      (l, _) => l.engineText0578,
  'builder output': (l, _) => l.engineText0580,
  'stream-settings completion': (l, _) => l.engineText0581,
  'DNS injection': (l, _) => l.engineText0582,
  'mux application': (l, _) => l.engineText0583,
  'fragment application': (l, _) => l.engineText0584,
  'balancer wrap': (l, _) => l.engineText0585,
  'underlay/dialerProxy chaining': (l, _) => l.engineText0586,
  'stats section': (l, _) => l.engineText0587,
  'server-name resolve stamp': (l, _) => l.engineText0588,
  '(effective config unavailable)': (l, _) => l.engineText0589,
  '(effective config has no dns/routing/sniffing sections)': (l, _) =>
      l.engineText0590,
  'Default source 1': (l, _) => l.engineText0593,
  'Default source 2': (l, _) => l.engineText0594,
  'DNS does not resolve — try the managed DNS-over-TCP / DNSCrypt shapes in Settings, or the DPI Lab.':
      (l, _) => l.engineText0598,
  'TCP never connects — the endpoint is unreachable or reset; try another config, or the SNI scan for a whitelisted front.':
      (l, _) => l.engineText0599,
  'TLS is reset mid-handshake — the classic SNI filter signature; run the DPI Lab or enable a scanned SNI front.':
      (l, _) => l.engineText0600,
  'Handshake answers, then freezes — the carrier handshake-then-freeze signature; run the DPI Lab and try its winning shape, or lower the tunnel MTU.':
      (l, _) => l.engineText0601,
  'Small requests pass but bulk stalls — likely MTU black-holing; enable Auto MTU discovery or set 1400/1280.':
      (l, _) => l.engineText0602,
  'No specific signature matched — see the session journal.': (l, _) =>
      l.engineText0603,
  'the connect-config answer is too large to import safely': (l, _) =>
      l.engineText0604,
  'The Lantern server returned a response that was not valid JSON; no config was imported.':
      (l, _) => l.engineText0610,
  'The Lantern server returned an unexpected response; no config was imported.':
      (l, _) => l.engineText0611,
  'The Lantern server response has no outbounds; no config was imported.': (
    l,
    _,
  ) => l.engineText0612,
  'The Shadowsocks config from this Lantern server is incomplete (missing server, method or password); nothing was imported.':
      (l, _) => l.engineText0613,
  'This Lantern server did not return a Shadowsocks config, so it cannot be imported into the V2Ray engine.':
      (l, _) => l.engineText0614,
  'Not a Mieru config.': (l, _) => l.engineText0616,
  'This Mieru config has no server.': (l, _) => l.engineText0617,
  'This Mieru config has no valid server port.': (l, _) => l.engineText0618,
  'This Mieru config has no username.': (l, _) => l.engineText0620,
  'This Mieru config has no password.': (l, _) => l.engineText0621,
  'olcrtcState state unavailable': (l, _) => l.engineText0622,
  'provider DNS answer too large': (l, _) => l.engineText0624,
  'Kill switch on — traffic is blocked. Reconnecting in ': (l, _) =>
      l.engineText0625,
  'Connection dropped — reconnecting in ': (l, _) => l.engineText0626,
  ' Traffic stays blocked until you disconnect.': (l, _) => l.engineText0629,
  'Xray path: per-rule HTTPS/SVCB blocking is not expressible — the vendored XTLS v26.11.1 DNS server entries carry no query-type field (config_builder.dart _dnsSection) and the only qtype knob, the dns outbound nonIPQuery, is global. The flag compiles on the sing-box DNS path only.':
      (l, _) => l.engineText0630,
  'A condition group nested deeper than one level was dropped — the builder nests one level only.':
      (l, _) => l.engineText0635,
  'A NOT network condition covering both tcp and udp matches nothing.': (
    l,
    _,
  ) => l.engineText0637,
  'A NOT protocol condition covering every sniffed protocol matches nothing.': (
    l,
    _,
  ) => l.engineText0638,
  'the document holds no rule list (expected a JSON array, or an object with a "rules" list)':
      (l, _) => l.engineText0642,
  'the entry is not a JSON object': (l, _) => l.engineText0643,
  'balancer rules have no Ember equivalent': (l, _) => l.engineText0645,
  'the rule names no outboundTag': (l, _) => l.engineText0646,
  'the rule carries no domains or IPs': (l, _) => l.engineText0648,
  'the rule mixes domains and IPs in one entry; Ember keeps them in separate lists — split it in the source and import again':
      (l, _) => l.engineText0649,
  'IP rules can only target direct in Ember (there is no proxy/block IP list)':
      (l, _) => l.engineText0650,
  'That rule-set is not valid JSON — check the link or the pasted text.': (
    l,
    _,
  ) => l.engineText0651,
  'That rule-set is too large — a routing rule-set is a small JSON document, so this answer was refused instead of being read into memory.':
      (l, _) => l.engineText0652,
  'Sandbox test passed': (l, _) => l.engineText0653,
  'Sandbox test failed': (l, _) => l.engineText0654,
  'The config did not answer.': (l, _) => l.engineText0655,
  'The config answered, but the connection did not hold for 5 seconds — it may drop under filtering.':
      (l, _) => l.engineText0656,
  'Delay, hold and exit all checked out in the isolated test.': (l, _) =>
      l.engineText0657,
  'This scan connects directly, outside the tunnel: your network can see the server addresses and names being tested.':
      (l, _) => l.engineText0658,
  'Google Play': (l, _) => l.engineText0659,
  'Store pages, app downloads and Play services.': (l, _) => l.engineText0660,
  'Video pages and thumbnails.': (l, _) => l.engineText0661,
  'The Instagram web and app endpoints named in-tree.': (l, _) =>
      l.engineText0662,
  'Telegram web domains. The apps mostly use IP endpoints, which a domain rule cannot cover.':
      (l, _) => l.engineText0663,
  'Google search and the main Google site.': (l, _) => l.engineText0664,
  'GitHub web and its main host.': (l, _) => l.engineText0665,
  'The X web endpoint named in-tree.': (l, _) => l.engineText0666,
  'unsafe fingerprint + cipher suites': (l, _) => l.engineText0669,
  'This TUIC config has no UUID.': (l, _) => l.engineText0672,
  'This TUIC config has no server.': (l, _) => l.engineText0673,
  'This AnyTLS config has no password.': (l, _) => l.engineText0674,
  'This AnyTLS config has no server.': (l, _) => l.engineText0675,
  'This Snell config has no key (PSK).': (l, _) => l.engineText0676,
  'This Snell config has no server.': (l, _) => l.engineText0677,
  'This Snell config has an obfs host but no obfs mode.': (l, _) =>
      l.engineText0680,
  'This NaiveProxy config has no server.': (l, _) => l.engineText0681,
  'This Shadowsocks config has no ShadowTLS plugin.': (l, _) =>
      l.engineText0682,
  'This Shadowsocks config has no server.': (l, _) => l.engineText0683,
  'This Shadowsocks config has no method.': (l, _) => l.engineText0684,
  'This ShadowTLS config has no handshake host (the plugin\'s host= value).': (
    l,
    _,
  ) => l.engineText0685,
  'This ShadowTLS config has no password (the plugin\'s password= value).': (
    l,
    _,
  ) => l.engineText0686,
  'This Hysteria2 config has no server.': (l, _) => l.engineText0687,
  'This Tailscale config has no auth key. Add one in the editor.': (l, _) =>
      l.engineText0688,
  'This OpenConnect config has no server.': (l, _) => l.engineText0689,
  'This OpenConnect config has no username.': (l, _) => l.engineText0690,
  'This SSH config has no server.': (l, _) => l.engineText0691,
  'This SSH config has no credential. Add a password or a private key in the editor.':
      (l, _) => l.engineText0692,
  'ech (query form; the engine takes a base64 list)': (l, _) =>
      l.engineText0695,
  'The subscription address could not be found — this network may be blocking name lookups.':
      (l, _) => l.engineText0699,
  'Check the link for typos, or try again after connecting. If it keeps failing, pin the host under Settings → Custom DNS hosts.':
      (l, _) => l.engineText0700,
  'The subscription server’s certificate is not trusted — it may be self-signed, expired, or issued for another name.':
      (l, _) => l.engineText0701,
  'If you trust this panel, use “trust this certificate” on the add sheet to pin it for this subscription only, then refresh again.':
      (l, _) => l.engineText0702,
  'The subscription server took too long to answer.': (l, _) =>
      l.engineText0703,
  'The network may be slow or blocking the connection. Try again after connecting, or enable the resilient download so the refresh can ride the running tunnel.':
      (l, _) => l.engineText0704,
  'Wait a little and refresh again.': (l, _) => l.engineText0706,
  'Copy a fresh subscription link from your panel and update the stored one, then refresh.':
      (l, _) => l.engineText0708,
  'The server answered, but what came back was not a readable subscription.': (
    l,
    _,
  ) => l.engineText0709,
  'Use the panel’s subscription (/sub/) link rather than a Clash or sing-box link, then refresh again.':
      (l, _) => l.engineText0710,
  'That is not a subscription link.': (l, _) => l.engineText0711,
  'The subscription server could not be reached — the network may be blocking it.':
      (l, _) => l.engineText0712,
  'Try again after connecting, or enable the resilient download so the refresh can ride the running tunnel.':
      (l, _) => l.engineText0713,
  'No tunnel is running, so the resilient download has no tunnel to ride.': (
    l,
    _,
  ) => l.engineText0714,
  'fetchSubscriptionResilient needs a transport': (l, _) => l.engineText0715,
  'The subscription server answered with an empty body.': (l, _) =>
      l.engineText0716,
  'The server returned a web page, not a subscription — the link may be expired or need a sign-in. Check the link.':
      (l, _) => l.engineText0717,
  'The server returned a Clash config. Ember reads link subscriptions — use the panel’s subscription (/sub/) link instead of the Clash one.':
      (l, _) => l.engineText0718,
  'The server returned a sing-box config. Ember reads link subscriptions — use the panel’s subscription (/sub/) link instead of the sing-box one.':
      (l, _) => l.engineText0719,
  'The server returned JSON Ember cannot read as a subscription — use the panel’s subscription (/sub/) link.':
      (l, _) => l.engineText0720,
  'The subscription held no configs Ember can read.': (l, _) =>
      l.engineText0721,
  'At most 10 extra headers — remove some lines.': (l, _) => l.engineText0732,
  'v2go — All verified': (l, _) => l.engineText0733,
  'Every config that passed the publisher’s last hourly live test.': (l, _) =>
      l.engineText0734,
  'v2go — Cloudflare only': (l, _) => l.engineText0735,
  'Only configs whose endpoint is a Cloudflare address.': (l, _) =>
      l.engineText0736,
  'v2go — VLESS only': (l, _) => l.engineText0737,
  'The verified pool, VLESS configs only.': (l, _) => l.engineText0738,
  'v2go — VMess only': (l, _) => l.engineText0739,
  'The verified pool, VMess configs only.': (l, _) => l.engineText0740,
  'v2go — Trojan only': (l, _) => l.engineText0741,
  'The verified pool, Trojan configs only.': (l, _) => l.engineText0742,
  'v2go — Shadowsocks only': (l, _) => l.engineText0743,
  'The verified pool, Shadowsocks configs only.': (l, _) => l.engineText0744,
  'v2go — Hysteria2 only': (l, _) => l.engineText0745,
  'The verified pool, Hysteria2 configs only.': (l, _) => l.engineText0746,
  'That address is plain http and was not confirmed for cleartext — the fetch was refused before any request was sent.':
      (l, _) => l.engineText0747,
  'The server redirected too many times — the link may be wrong or expired.': (
    l,
    _,
  ) => l.engineText0749,
  'That subscription is too large to import safely (over 16 MB of configs).': (
    l,
    _,
  ) => l.engineText0751,
  'not a Sudoku profile': (l, _) => l.engineText0755,
  'A Sudoku profile needs a server address.': (l, _) => l.engineText0756,
  'A Sudoku profile needs a valid server port.': (l, _) => l.engineText0757,
  'A Sudoku profile needs its key (a password or a keypair).': (l, _) =>
      l.engineText0758,
  'Sudoku padding minimum is above its maximum.': (l, _) => l.engineText0761,
  'not a TrustTunnel profile': (l, _) => l.engineText0762,
  'A TrustTunnel profile needs a server address.': (l, _) => l.engineText0763,
  'A TrustTunnel profile needs a valid server port.': (l, _) =>
      l.engineText0764,
  'A TrustTunnel profile needs a username.': (l, _) => l.engineText0765,
  'A TrustTunnel profile needs a password.': (l, _) => l.engineText0766,
  'A TrustTunnel profile addressed by IP needs a server name (SNI) — the endpoint routes by it.':
      (l, _) => l.engineText0767,
  'subscription_url (not fetched)': (l, _) => l.engineText0769,
  'anti_dpi (no effect on HTTP/3)': (l, _) => l.engineText0770,
  'quic_congestion_control (HTTP/2 session)': (l, _) => l.engineText0771,
  'skip_verification + certificate both set (contradictory)': (l, _) =>
      l.engineText0772,
  'fingerprint (no uTLS on HTTP/3)': (l, _) => l.engineText0773,
  'warpState state unavailable': (l, _) => l.engineText0775,
  'WireGuard leg: no endpoint answered': (l, _) => l.engineText0782,
  'WireGuard leg: the scan could not run': (l, _) => l.engineText0783,
  'no [Interface] section': (l, _) => l.engineText0784,
  'the [Interface] section has no PrivateKey': (l, _) => l.engineText0785,
  'no [Peer] section': (l, _) => l.engineText0786,
  'no usable [Peer] (each needs PublicKey and Endpoint)': (l, _) =>
      l.engineText0787,
  'empty signature value': (l, _) => l.engineText0788,
  'expected a <tag>': (l, _) => l.engineText0789,
  'unterminated tag': (l, _) => l.engineText0790,
  '<b> needs a 0x hex value': (l, _) => l.engineText0791,
  '<b> value is not hex': (l, _) => l.engineText0792,
  '<r> needs a size up to 1000': (l, _) => l.engineText0793,
  '<t> takes no parameter': (l, _) => l.engineText0794,
  '<c> takes no parameter': (l, _) => l.engineText0795,
  '<wt> needs up to 5000 ms': (l, _) => l.engineText0796,
  'not a WireGuard key': (l, _) => l.engineText0798,
  'a WireGuard key is 32 bytes': (l, _) => l.engineText0799,
  'wstunnelState state unavailable': (l, _) => l.engineText0800,
  'cannot grow a Profile list by length': (l, _) => l.engineText0801,
  'server name lookup': (l, _) => l.engineText0806,
  'the on-device lookup failed twice': (l, _) => l.engineText0807,
  'The saved data was damaged and could not be read, so this section started fresh.':
      (l, _) => l.engineText0808,
  'Your saved data was written by a newer build of Ember. This build will not overwrite it — update the app to use it.':
      (l, _) => l.engineText0809,
  'The saved data was not in the expected format, so this section started fresh. The original file was left untouched.':
      (l, _) => l.engineText0810,
  'the previous session ended without a clean disconnect': (l, _) =>
      l.engineText0811,
  'no usable config in the pasted text': (l, _) => l.engineText0812,
  'That rule-set link is not a valid URL.': (l, _) => l.engineText0813,
  'That text looks like a WireGuard config, but it is not valid — nothing was imported':
      (l, _) => l.engineText0816,
  'A subscription link was skipped: it uses unencrypted http. Add it from the Subscriptions tab if you want to confirm it there.':
      (l, _) => l.engineText0818,
  'the subscription server': (l, _) => l.engineText0819,
  'A subscription link could not be fetched.': (l, _) => l.engineText0820,
  '1 duplicate was skipped (already in the list)': (l, _) => l.engineText0821,
  'A connection is starting from this subscription — wait for it to finish, then refresh.':
      (l, _) => l.engineText0826,
  'a subscription': (l, _) => l.engineText0827,
  'Paste the account’s API key first.': (l, _) => l.engineText0828,
  'The API key could not be stored in the device vault.': (l, _) =>
      l.engineText0829,
  'the account removal': (l, _) => l.engineText0830,
  'No API key is stored for this account — remove it and add it again with its key.':
      (l, _) => l.engineText0831,
  'A connection is starting from this account — wait for it to finish, then refresh.':
      (l, _) => l.engineText0832,
  'the proxy deletion': (l, _) => l.engineText0833,
  'the subscription deletion': (l, _) => l.engineText0834,
  'the profile deletion': (l, _) => l.engineText0835,
  'state read timed out': (l, _) => l.engineText0840,
  'DNSCrypt proxy': (l, _) => l.engineText0841,
  'Zapret desync proxy': (l, _) => l.engineText0842,
  'Adaptive failover gave up after 3 switches — the tunnel is still not answering.':
      (l, _) => l.engineText0843,
  'Fallback group: the tunnel stopped answering and no profile is available to switch to.':
      (l, _) => l.engineText0844,
  'Fallback group: the tunnel stopped answering and no other member in its group — or anywhere else — is available to switch to.':
      (l, _) => l.engineText0845,
  'The previous engine did not stop, so the new connection was not started. Disconnect it first, then connect again.':
      (l, _) => l.engineText0847,
  'The tunnel did not stop, so the lowered-MTU retry was not started.': (
    l,
    _,
  ) => l.engineText0848,
  'No direct baseline yet — the leak check cannot compare this session. It is captured when no session runs.':
      (l, _) => l.engineText0850,
  'the session exit equals the direct address': (l, _) => l.engineText0852,
  'the TLS handshake was reset or timed out': (l, _) => l.engineText0853,
  'Underlay set to Psiphon: the next V2Ray session will run over a Psiphon tunnel.':
      (l, _) => l.engineText0854,
  'Underlay set to Warp: the next V2Ray session will run over the EmberWarp core.':
      (l, _) => l.engineText0855,
  'Underlay set to DNSTT: the next V2Ray session will run over the DNS tunnel.':
      (l, _) => l.engineText0856,
  'Underlay set to OLCRTC: the next V2Ray session will run over a WebRTC video-call tunnel.':
      (l, _) => l.engineText0857,
  'Underlay off: the next V2Ray session connects directly.': (l, _) =>
      l.engineText0858,
  'A switch is already in progress.': (l, _) => l.engineText0861,
  'The session is served by the sing-box sidecar — switching needs a full reconnect.':
      (l, _) => l.engineText0863,
  'The live session runs on the L3 bridge — switching needs a full reconnect.':
      (l, _) => l.engineText0864,
  'There is no live session to switch.': (l, _) => l.engineText0865,
  'The tunnel is not running — a switch needs a live session.': (l, _) =>
      l.engineText0867,
  'The session is a standalone WARP session — switching needs a full reconnect.':
      (l, _) => l.engineText0868,
  'The switch needs a different ByeDPI hop — a full reconnect restarts it.': (
    l,
    _,
  ) => l.engineText0870,
  'A DPI Lab run is active — the automatic switch stands down until it finishes.':
      (l, _) => l.engineText0871,
  'froze in confirmation': (l, _) => l.engineText0884,
  'failed the real check': (l, _) => l.engineText0885,
  'its real check could not run': (l, _) => l.engineText0886,
  'its confirmation could not run': (l, _) => l.engineText0887,
  'Strategy updates wait until the Lab run finishes.': (l, _) =>
      l.engineText0888,
  'The feed validated but carries no strategies yet.': (l, _) =>
      l.engineText0890,
  'The strategy update failed — try again later.': (l, _) => l.engineText0891,
  'the sidecar did not open its listener in time': (l, _) => l.engineText0896,
  'The Concord engine could not start.': (l, _) => l.engineText0898,
  'The Sudoku engine could not start.': (l, _) => l.engineText0899,
  'The TrustTunnel engine could not start.': (l, _) => l.engineText0900,
  'The Mieru client could not start.': (l, _) => l.engineText0901,
  'The sing-box engine could not start.': (l, _) => l.engineText0902,
  'the chained underlay never became ready': (l, _) => l.engineText0904,
  'the connect attempt failed': (l, _) => l.engineText0905,
  'The tunnel did not stop — it may still be running. Try Disconnect again.': (
    l,
    _,
  ) => l.engineText0907,
  'A helper engine did not stop — it may still be running. Try Disconnect again.':
      (l, _) => l.engineText0908,
  'no engine in the app serves this protocol yet': (l, _) => l.engineText0909,
  'the sandbox test did not answer': (l, _) => l.engineText0910,
  'the service check did not answer': (l, _) => l.engineText0911,
  'V2Ray profile': (l, _) => l.engineText0912,
  '(no profile connected or selected)': (l, _) => l.engineText0913,
  'live domain probe': (l, _) => l.engineText0914,
  'the live tunnel answers some services but not others': (l, _) =>
      l.engineText0915,
  '(none yet)': (l, _) => l.engineText0916,
  'an HTTP proxy with no encryption': (l, _) => l.engineText0917,
  'a SOCKS proxy with no encryption': (l, _) => l.engineText0918,
  'Shadowsocks with the "none" method — no encryption': (l, _) =>
      l.engineText0919,
  'SOCKS port must be between 1 and 65535.': (l, _) => l.engineText0920,
  'HTTP port must be between 1 and 65535.': (l, _) => l.engineText0921,
  'SOCKS and HTTP ports must be different.': (l, _) => l.engineText0922,
  'SOCKS port must be 60535 or below — the stats port is SOCKS + 5000 and must stay below 65536.':
      (l, _) => l.engineText0923,
  'This tunnel carries no IPv6 — the "IPv6 route" setting is off (the v2rayNG default), so IPv6 is captured and dropped inside the tunnel (never sent direct) and apps fall back to IPv4 through it. Turn the setting on to carry IPv6.':
      (l, _) => l.engineText0927,
  'Could not read that file': (l, _) => l.engineText0928,
  'xray state unavailable': (l, _) => l.engineText0929,
  'Unstable connection': (l, _) => l.engineText0937,
  'session age unknown': (l, _) => l.engineText0938,
  'the pass is already past its expiry': (l, _) => l.engineText0940,
  'The tunnel carried the request, but the exit did not identify itself.': (
    l,
    _,
  ) => l.engineText0944,
  'The server tried to redirect this fetch to an address that is not http(s) — it was refused.':
      (l, _) => l.engineText0948,
  'already up to date': (l, _) => l.engineText0952,
  'Update pipeline failed — nothing deleted.': (l, _) => l.engineText0953,
  'Update pipeline failed while applying results.': (l, _) => l.engineText0954,
  'The L3 bridge would not start': (l, _) => l.engineText0955,
  'The L3 bridge started but no traffic proved through it within 30 s — the session runs on the normal path instead.':
      (l, _) => l.engineText0957,
  'The session is AmneziaWG — switching needs a full reconnect.': (l, _) =>
      l.engineText0958,
  'The session rides a wstunnel forwarder bound to the current peer — switching needs a full reconnect.':
      (l, _) => l.engineText0959,
  'Could not create the KV namespace': (l, _) => l.engineText0963,
  'Could not create the D1 database': (l, _) => l.engineText0964,
  'The Lantern core did not take the smart-routing change.': (l, _) =>
      l.engineText0966,
  'EmberWarp (no V2Ray profile)': (l, _) => l.engineText0969,
  'DPI Lab run cancelled: another engine connected while the run was measuring, so the network changed under the run.':
      (l, _) => l.engineText0970,
  'DPI Lab run cancelled: another app\'s VPN connected while the run was measuring, so the network changed under the run.':
      (l, _) => l.engineText0971,
  'DPI Lab run cancelled: the session that was connected when the run started is gone or could not be read, so the network changed under the run.':
      (l, _) => l.engineText0972,
  // Build 2208 round 4 (rescan r3 lane C LF-2): producers
  // with no template at all — Psiphon Personal Conduit,
  // Arena winner parse, the three literal Licences
  // entries (+ its Source link), exit-quality labels.
  'Personal Conduit needs a pairing — paste a psiphon://pair/ link in Psiphon settings first.':
      (l, _) => l.engineText0973,
  'The winner config did not parse.': (l, _) => l.engineText0975,
  'Warp country list and per-country ping': (l, _) => l.engineText0976,
  'Warp country list and per-country ping, ported from Ralysnd (MLM), GPL-3.0.':
      (l, _) => l.engineText0977,
  'Cloudflare components (Warp relay, deployers, CFNet/Doctor)': (l, _) =>
      l.engineText0978,
  'Warp identity relay, Warp ladder, Cloudflare panel/worker deployers, GST relay, CFNet + CFDoctor (diagnosis only), panel config fetch, Cloud groups, clean-IP combine, Arena panel race, Config Studio client, usage failure breakdown, panel error surfacing + redeploy, IPv6 clean-IP pool, registry enumeration + install-as-prep, ported from Ralysnd (MLM), GPL-3.0.':
      (l, _) => l.engineText0979,
  'Concord core (concord-net)': (l, _) => l.engineText0980,
  'The optional Concord engine is the Rust core by concord-net, built from source and driven over its C ABI. It dials V2Ray profiles only while its Settings switch is on.':
      (l, _) => l.engineText0981,
  'Source: concord-net/concord': (l, _) => l.engineText0982,
  'Unrated': (l, _) => l.engineText0983,
  'Clean': (l, _) => l.engineText0984,
  'Datacenter': (l, _) => l.engineText0985,
  'Flagged': (l, _) => l.engineText0986,
  'unknown error': (l, _) => l.engineText0987,
  'socket error': (l, _) => l.engineText0988,
};

final Map<String, List<_Pattern>> _patterns = {
  '': [
    _Pattern(
      RegExp(
        '^(.+?)\\ imported\\ config\\(s\\)\\ disable\\ TLS\\ certificate\\ verification\\ \\(allowInsecure\\)\\ —\\ anyone\\ on\\ the\\ path\\ could\\ impersonate\\ those\\ servers\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0615(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ \\((.+?)/(.+?)\\)\\ is\\ the\\ best\\ available\\ on\\ this\\ network\\ —\\ about\\ (.+?)\\ ms\\ across\\ (.+?)\\ good\\ test\\(s\\),\\ with\\ (.+?)\\ failed\\ test\\(s\\)\\ counted\\ against\\ it\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0946(a[0], a[1], a[2], a[3], a[4], a[5]),
    ),
    _Pattern(
      RegExp(
        '^(.+?):\\ confirmed\\ —\\ the\\ real\\ check\\ loaded\\ YouTube\\ through\\ the\\ strategy\\ in\\ (.+?)\\ ms\\ \\(quick\\ test\\ (.+?)\\ ms,\\ probes\\ (.+?)\\ /\\ (.+?)\\ /\\ (.+?)\\ ms\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0879(a[0], a[1], a[2], a[3], a[4], a[5]),
    ),
    _Pattern(
      RegExp(
        '^(.+?):\\ answered\\ the\\ quick\\ test\\ \\((.+?)\\ ms\\)\\ but\\ the\\ real\\ check\\ could\\ not\\ run\\ —\\ nothing\\ is\\ proven\\ about\\ this\\ strategy\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0880(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^(.+?):\\ answered\\ in\\ (.+?)\\ ms\\ but\\ the\\ confirmation\\ round\\ could\\ not\\ run\\ —\\ nothing\\ is\\ proven\\ about\\ this\\ strategy\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0882(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ —\\ the\\ saved\\ identity\\ was\\ refused;\\ use\\ Reset\\ identity\\ on\\ this\\ page\\ to\\ register\\ a\\ fresh\\ one\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0009(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ runs\\ on\\ its\\ sidecar\\ engine,\\ so\\ this\\ session\\ does\\ not\\ chain\\ through\\ the\\ (.+?)\\ underlay\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0903(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^(.+?):\\ endpoint\\ (.+?)\\ is\\ a\\ public\\ DNS\\ resolver\\ address\\ —\\ a\\ known\\ DNS\\-carriage\\ trap\\ shape\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0596(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ \\((.+?)/(.+?)\\)\\ is\\ the\\ best\\ available\\ on\\ this\\ network\\ —\\ about\\ (.+?)\\ ms\\ across\\ (.+?)\\ good\\ test\\(s\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0945(a[0], a[1], a[2], a[3], a[4]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ configs\\ have\\ a\\ protocol\\ this\\ build\\ does\\ not\\ know\\ and\\ was\\ read\\ as\\ VLESS\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0262(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ config\\ has\\ a\\ protocol\\ this\\ build\\ does\\ not\\ know\\ and\\ was\\ read\\ as\\ VLESS\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0260(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?):\\ endpoint\\ (.+?)\\ is\\ a\\ local/private\\ address\\ —\\ it\\ cannot\\ be\\ a\\ public\\ server\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0595(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ \\((.+?)/(.+?)\\)\\ is\\ the\\ fastest\\ stable\\ on\\ this\\ network\\ —\\ (.+?)\\ good\\ tests,\\ about\\ (.+?)\\ ms\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0579(a[0], a[1], a[2], a[3], a[4]),
    ),
    _Pattern(
      RegExp(
        '^(.+?):\\ the\\ scan\\ was\\ interrupted,\\ so\\ its\\ previous\\ result\\ was\\ not\\ pinned\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0778(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ duplicate\\ WireGuard\\ configs\\ were\\ skipped\\ \\(already\\ in\\ the\\ list\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0265(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ duplicate\\ WireGuard\\ config\\ was\\ skipped\\ \\(already\\ in\\ the\\ list\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0264(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ from\\ the\\ start\\ of\\ the\\ run\\ were\\ no\\ longer\\ in\\ the\\ subscription\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0267(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ from\\ the\\ start\\ of\\ the\\ run\\ was\\ no\\ longer\\ in\\ the\\ subscription\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0266(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?):\\ answered\\ in\\ (.+?)\\ ms\\ but\\ the\\ session\\ froze\\ \\(probes\\ (.+?)\\ /\\ (.+?)\\ /\\ (.+?)\\ ms\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0881(a[0], a[1], a[2], a[3], a[4]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ configs\\ quarantined\\ —\\ the\\ core\\ cannot\\ run\\ them\\ as\\ fetched\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0263(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ Clash\\ entries\\ were\\ skipped\\ \\(a\\ type\\ Ember\\ does\\ not\\ serve\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0256(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?):\\ preparing\\ its\\ identity\\ failed;\\ its\\ scan\\ was\\ still\\ tried\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0776(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ config\\ quarantined\\ —\\ the\\ core\\ cannot\\ run\\ it\\ as\\ fetched\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0261(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ Clash\\ entry\\ was\\ skipped\\ \\(a\\ type\\ Ember\\ does\\ not\\ serve\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0257(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ is\\ reachable:\\ DNS,\\ TCP,\\ TLS\\ and\\ HTTP\\ all\\ passed\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0070(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ arrived\\ during\\ the\\ run\\ and\\ were\\ left\\ untouched\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0259(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ arrived\\ during\\ the\\ run\\ and\\ was\\ left\\ untouched\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0258(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ duplicates\\ were\\ skipped\\ \\(already\\ in\\ the\\ list\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0822(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ unsupported\\ protocol\\ schemes\\ set\\ aside\\ \\((.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0271(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ unsupported\\ protocol\\ scheme\\ set\\ aside\\ \\((.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0270(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ of\\ (.+?)\\ services\\ answered\\ through\\ this\\ node\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0283(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ unreadable\\ config\\ lines\\ set\\ aside\\ \\((.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0269(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ unreadable\\ config\\ line\\ set\\ aside\\ \\((.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0268(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ lines\\ could\\ not\\ be\\ read\\ \\(first:\\ (.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0824(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ community\\ strategies\\ installed\\.\$', dotAll: true),
      (l, a) => l.engineText0962(a[0]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ community\\ strategy\\ installed\\.\$', dotAll: true),
      (l, a) => l.engineText0961(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ is\\ not\\ a\\ sing\\-box\\ protocol\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0693(a[0]),
    ),
    _Pattern(
      RegExp('^(.+?):\\ the\\ scan\\ found\\ no\\ endpoint\$', dotAll: true),
      (l, a) => l.engineText0779(a[0]),
    ),
    _Pattern(
      RegExp('^1\\ line\\ could\\ not\\ be\\ read:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0823(a[0]),
    ),
    _Pattern(
      RegExp('^(.+?):\\ the\\ scan\\ could\\ not\\ run\$', dotAll: true),
      (l, a) => l.engineText0780(a[0]),
    ),
    _Pattern(
      RegExp(
        '^(.+?)\\ failed\\ at\\ the\\ (.+?)\\ stage:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0071(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp('^(.+?):(.+?)\\ answered\\ in\\ (.+?)\\ ms\\.\$', dotAll: true),
      (l, a) => l.engineText0485(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ state\\ unavailable\$', dotAll: true),
      (l, a) => l.engineText0670(a[0]),
    ),
    _Pattern(
      RegExp('^(.+?)s\\ \\(attempt\\ (.+?)\\ of\\ (.+?)\\)\\.\$', dotAll: true),
      (l, a) => l.engineText0627(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ cannot\\ connect\\.\$', dotAll: true),
      (l, a) => l.engineText0862(a[0]),
    ),
    _Pattern(
      RegExp('^(.+?):\\ no\\ answer\\.\$', dotAll: true),
      (l, a) => l.engineText0883(a[0]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ for\\ "(.+?)"\\ \\((.+?)\\)\\.\$', dotAll: true),
      (l, a) => l.engineText0116(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ is\\ missing\$', dotAll: true),
      (l, a) => l.engineText0194(a[0]),
    ),
    _Pattern(
      RegExp('^(.+?):\\ pinned\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0777(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ configs\$', dotAll: true),
      (l, a) => l.engineText0030(a[0]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ for\\ "(.+?)"\\.\$', dotAll: true),
      (l, a) => l.engineText0115(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ file\\ \\((.+?)\\)\$', dotAll: true),
      (l, a) => l.engineText0290(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ ·\\ SOCKS\$', dotAll: true),
      (l, a) => l.engineText0346(a[0]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ ·\\ HTTPS\$', dotAll: true),
      (l, a) => l.engineText0348(a[0]),
    ),
    _Pattern(
      RegExp('^(.+?)\\ ·\\ HTTP\$', dotAll: true),
      (l, a) => l.engineText0347(a[0]),
    ),
  ],
  'A': [
    _Pattern(
      RegExp(
        '^A\\ NOT\\ ip\\ condition\\ over\\ "(.+?)"\\ cannot\\ be\\ expressed\\ —\\ only\\ plain\\ IPv4\\ addresses\\ and\\ CIDRs\\ have\\ a\\ finite\\ complement\\.\\ The\\ branch\\ was\\ dropped\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0640(a[0]),
    ),
    _Pattern(
      RegExp(
        '^A\\ NOT\\ (.+?)\\ condition\\ cannot\\ be\\ expressed\\ —\\ the\\ core\\ rule\\ has\\ no\\ negation\\ and\\ the\\ complement\\ is\\ not\\ a\\ finite\\ list\\.\\ The\\ branch\\ was\\ dropped\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0639(a[0]),
    ),
    _Pattern(
      RegExp(
        '^A\\ link\\ carries\\ a\\ "(.+?)"\\ parameter\\ —\\ a\\ device\\ identifier\\ payload;\\ it\\ was\\ not\\ imported\\ into\\ any\\ field\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0597(a[0]),
    ),
    _Pattern(
      RegExp(
        '^A\\ filtering\\ app\\ \\((.+?)\\)\\ is\\ installed\\ and\\ may\\ fight\\ Ember\\ for\\ the\\ tunnel\\ or\\ filter\\ its\\ traffic\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0943(a[0]),
    ),
    _Pattern(
      RegExp(
        '^A\\ request\\ by\\ name\\ answered\\ through\\ the\\ tunnel\\ in\\ (.+?)\\ ms\\ —\\ DNS\\ inside\\ the\\ tunnel\\ works\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0503(a[0]),
    ),
    _Pattern(
      RegExp(
        '^A\\ request\\ through\\ this\\ profile\\ answered\\ in\\ (.+?)\\ ms,\\ resolved\\ by\\ the\\ core\\ itself\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0490(a[0]),
    ),
  ],
  'Adding': [
    _Pattern(
      RegExp(
        '^Adding\\ your\\ private\\ server\\ failed:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0200(a[0]),
    ),
  ],
  'All': [
    _Pattern(
      RegExp(
        '^All\\ (.+?)\\ services\\ answered\\ through\\ this\\ node\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0281(a[0]),
    ),
  ],
  'Already': [
    _Pattern(
      RegExp('^Already\\ on\\ (.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0866(a[0]),
    ),
  ],
  'Another': [
    _Pattern(
      RegExp(
        '^Another\\ VPN\\ \\((.+?)\\)\\ is\\ active\\ right\\ now\\ and\\ holds\\ the\\ tunnel\\ —\\ Ember\\ cannot\\ connect\\ until\\ it\\ is\\ disconnected\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0474(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Another\\ VPN\\ \\((.+?)\\)\\ is\\ installed\\ and\\ may\\ fight\\ Ember\\ for\\ the\\ tunnel\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0478(a[0]),
    ),
  ],
  'Auto': [
    _Pattern(
      RegExp(
        '^Auto\\-reconnect\\ gave\\ up\\ after\\ (.+?)\\ attempts\\ —\\ tap\\ Connect\\ to\\ try\\ again\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0628(a[0]),
    ),
  ],
  'Cloudflare': [
    _Pattern(
      RegExp(
        '^Cloudflare\\ rate\\-limited\\ this\\ request\\ \\(HTTP\\ (.+?)\\)\\.\\ Try\\ again\\ in\\ a\\ minute\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0177(a[0]),
    ),
    _Pattern(
      RegExp('^Cloudflare\\ error\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0128(a[0]),
    ),
  ],
  'Concord': [
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ a\\ vision\\ flow\\ over\\ the\\ "(.+?)"\\ transport\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0435(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ cannot\\ apply\\ the\\ Shadowsocks\\ plugin\\ option\\ "(.+?)"\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0460(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ Shadowsocks\\ plugin\\ mode\\ "(.+?)"\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0462(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ REALITY\\ over\\ the\\ "(.+?)"\\ transport\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0417(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ Shadowsocks\\ obfs\\ mode\\ "(.+?)"\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0463(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ "(.+?)"\\ transport\\ for\\ Trojan\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0420(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ "(.+?)"\\ transport\\ for\\ Mieru\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0431(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ a\\ TLS\\ layer\\ for\\ (.+?)\\ profiles\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0418(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ Shadowsocks\\ cipher\\ "(.+?)"\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0445(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ Shadowsocks\\ plugin\\ "(.+?)"\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0461(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ "(.+?)"\\ security\\ layer\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0412(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ REALITY\\ for\\ (.+?)\\ profiles\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0413(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ "(.+?)"\\ transport\\ for\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0432(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ Hysteria2\\ obfs\\ "(.+?)"\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0450(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ Snell\\ obfs\\ "(.+?)"\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0456(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ the\\ "(.+?)"\\ transport\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0419(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ Snell\\ version\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0455(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Concord\\ does\\ not\\ serve\\ (.+?)\\ profiles\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0392(a[0]),
    ),
  ],
  'Cone': [
    _Pattern(
      RegExp(
        '^Cone\\ NAT\\ —\\ every\\ STUN\\ server\\ saw\\ the\\ same\\ mapped\\ port,\\ so\\ inbound\\ mappings\\ are\\ reusable\\ \\((.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0480(a[0]),
    ),
  ],
  'Config': [
    _Pattern(
      RegExp('^Config\\ Studio:\\ http_(.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0057(a[0]),
    ),
    _Pattern(
      RegExp('^Config\\ Studio:\\ (.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0209(a[0]),
    ),
  ],
  'Connection': [
    _Pattern(
      RegExp(
        '^Connection\\ dropped\\ —\\ reconnecting\\ in\\ (.+?)s\\ \\(attempt\\ (.+?)\\ of\\ (.+?)\\)\\.\\ Traffic\\ stays\\ blocked\\ until\\ you\\ disconnect\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0936(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp(
        '^Connection\\ dropped\\ —\\ reconnecting\\ in\\ (.+?)s\\ \\(attempt\\ (.+?)\\ of\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0935(a[0], a[1], a[2]),
    ),
  ],
  'Could': [
    _Pattern(
      RegExp(
        '^Could\\ not\\ resolve\\ an\\ endpoint\\ for\\ (.+?)\\ —\\ the\\ previous\\ peer\\ is\\ still\\ in\\ force\\.\\ Check\\ the\\ connection\\ and\\ try\\ again\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0354(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ resolve\\ (.+?)\\ on\\ this\\ network\\ —\\ check\\ the\\ address,\\ or\\ pin\\ the\\ host\\ under\\ Settings\\ →\\ Custom\\ DNS\\ hosts\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0724(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ resolve\\ (.+?)\\ —\\ the\\ profile\\ keeps\\ its\\ hostname\\ and\\ resolves\\ at\\ connect\\ time\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0754(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ reach\\ the\\ Lantern\\ server\\ at\\ (.+?):(.+?)\\ \\((.+?)\\)\\.\\ Check\\ your\\ connection\\ and\\ try\\ again\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0210(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ reach\\ the\\ Lantern\\ server\\ at\\ (.+?):(.+?)\\.\\ Check\\ your\\ connection\\ and\\ try\\ again\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0211(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ fetch\\ the\\ config\\ from\\ the\\ Lantern\\ server\\ at\\ (.+?):(.+?):\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0607(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ secure\\ the\\ Gozargah\\ panel\\ \\(HTTP\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0144(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ enable\\ the\\ worker\\ address\\ \\(HTTP\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0175(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ enable\\ the\\ Worker\\ address\\ \\(HTTP\\ (.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0119(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ upload\\ the\\ Gemini\\ exit\\ worker\\ \\((.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0146(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ write\\ the\\ KV\\ value\\ \\(HTTP\\ (.+?)\\):\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0117(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ sign\\ in\\ to\\ Nova\\ \\(HTTP\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0163(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Could\\ not\\ fetch\\ (.+?)\\ \\(HTTP\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0129(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^Could\\ not\\ reach\\ (.+?):\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0725(a[0], a[1]),
    ),
  ],
  'Country': [
    _Pattern(
      RegExp(
        '^Country\\ could\\ not\\ be\\ re\\-applied\\:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0974(a[0]),
    ),
  ],
  'Failed': [
    _Pattern(
      RegExp(
        '^Failed\\ (.+?)\\ times\\ on\\ this\\ network\\ \\(build\\ 2147\\ quarantine\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0802(a[0]),
    ),
  ],
  'Fallback': [
    _Pattern(
      RegExp(
        '^Fallback\\ group:\\ (.+?)\\ failed\\ and\\ no\\ other\\ member\\ in\\ its\\ group\\ connected\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0893(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Fallback\\ group:\\ switched\\ to\\ (.+?)\\ \\(another\\ group\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0213(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Fallback\\ group:\\ switched\\ to\\ (.+?)\\ \\(same\\ group\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0214(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Fallback\\ group:\\ (.+?)\\ failed,\\ connected\\ via\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0892(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Fallback\\ group:\\ switching\\ to\\ (.+?)\\ failed\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0846(a[0]),
    ),
  ],
  'Fetch': [
    _Pattern(
      RegExp('^Fetch\\ from\\ (.+?)\\ failed:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0726(a[0], a[1]),
    ),
  ],
  'Found': [
    _Pattern(
      RegExp('^Found\\ (.+?)\\ reachable\\ edge\\(s\\)\\.\$', dotAll: true),
      (l, a) => l.engineText0293(a[0]),
    ),
  ],
  'Gateway': [
    _Pattern(
      RegExp(
        '^Gateway\\ fetch\\ is\\ blocked:\\ Ember\\ holds\\ no\\ shared\\ gateway\\ record\\ \\(no\\ registry\\ key\\ GW,\\ no\\ wsPath,\\ no\\ connected\\-panel\\ ids\\),\\ so\\ the\\ donor\\ pull\\ that\\ builds\\ (.+?)\\ links\\ has\\ nothing\\ to\\ read\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0154(a[0]),
    ),
  ],
  'Gozargah': [
    _Pattern(
      RegExp(
        '^Gozargah\\ did\\ not\\ answer\\ after\\ the\\ install\\.\\ \\((.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0143(a[0]),
    ),
  ],
  'GraphQL': [
    _Pattern(
      RegExp('^GraphQL:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0112(a[0]),
    ),
  ],
  'HTTP': [
    _Pattern(
      RegExp(
        '^HTTP\\ port\\ (.+?)\\ is\\ already\\ used\\ by\\ another\\ engine\\ —\\ pick\\ a\\ different\\ one\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0925(a[0]),
    ),
    _Pattern(
      RegExp(
        '^HTTP\\ port\\ must\\ not\\ be\\ the\\ stats\\ port\\ \\(SOCKS\\ \\+\\ 5000\\ =\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0926(a[0]),
    ),
    _Pattern(
      RegExp('^HTTP\\ (.+?):\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0120(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^HTTP\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0020(a[0]),
    ),
  ],
  'Import': [
    _Pattern(
      RegExp(
        '^Import\\ warning:\\ (.+?)\\.\\ The\\ rest\\ of\\ the\\ subscription\\ imported\\ normally\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0215(a[0]),
    ),
  ],
  'Invalid': [
    _Pattern(
      RegExp('^Invalid\\ JSON:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0472(a[0]),
    ),
  ],
  'Its': [
    _Pattern(
      RegExp(
        '^Its\\ Shadowsocks\\ plugin\\ \\((.+?)\\)\\ cannot\\ be\\ applied\\ by\\ the\\ bundled\\ core\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0592(a[0]),
    ),
  ],
  'Kill': [
    _Pattern(
      RegExp(
        '^Kill\\ switch\\ on\\ —\\ traffic\\ is\\ blocked\\.\\ Reconnecting\\ in\\ (.+?)s\\ \\(attempt\\ (.+?)\\ of\\ (.+?)\\)\\.\\ Traffic\\ stays\\ blocked\\ until\\ you\\ disconnect\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0934(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp(
        '^Kill\\ switch\\ on\\ —\\ traffic\\ is\\ blocked\\.\\ Reconnecting\\ in\\ (.+?)s\\ \\(attempt\\ (.+?)\\ of\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0933(a[0], a[1], a[2]),
    ),
  ],
  'L': [
    _Pattern(
      RegExp(
        '^L3\\ bridge\\ applies\\ only\\ to\\ WireGuard\\ /\\ Tailscale\\ profiles\\ —\\ (.+?)\\ runs\\ on\\ the\\ normal\\ path\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0382(a[0]),
    ),
  ],
  'Lantern': [
    _Pattern(
      RegExp('^Lantern\\ import\\ failed:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0817(a[0]),
    ),
    _Pattern(
      RegExp('^Lantern\\ did\\ not\\ stop:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0204(a[0]),
    ),
  ],
  'Latency': [
    _Pattern(
      RegExp('^Latency\\ ≤\\ (.+?)\\ ms\$', dotAll: true),
      (l, a) => l.engineText0698(a[0]),
    ),
  ],
  'Line': [
    _Pattern(
      RegExp(
        '^Line\\ (.+?):\\ write\\ headers\\ as\\ "Name:\\ value"\\ —\\ this\\ line\\ has\\ no\\ colon\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0728(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Line\\ (.+?):\\ User\\-Agent\\ is\\ set\\ by\\ the\\ app\\ and\\ cannot\\ be\\ changed\\ here\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0730(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Line\\ (.+?):\\ "(.+?)"\\ has\\ no\\ value\\ after\\ the\\ colon\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0731(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Line\\ (.+?):\\ "(.+?)"\\ is\\ not\\ a\\ valid\\ header\\ name\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0729(a[0], a[1]),
    ),
  ],
  'Making': [
    _Pattern(
      RegExp(
        '^Making\\ a\\ WARP\\ identity\\ is\\ filtered\\ on\\ this\\ network\\ —\\ the\\ WARP\\ identity\\ could\\ not\\ be\\ made\\ directly\\ or\\ through\\ the\\ worker\\ \\((.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0219(a[0]),
    ),
  ],
  'Mozilla': [
    _Pattern(
      RegExp(
        '^Mozilla\\ did\\ not\\ reach\\ a\\ running\\ state\\ \\(phase:\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0190(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Mozilla\\ session\\ running\\ —\\ (.+?);\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0193(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Mozilla\\ pass\\ renewed\\ —\\ (.+?);\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0942(a[0], a[1]),
    ),
  ],
  'Name': [
    _Pattern(
      RegExp('^Name\\ contains\\ “(.+?)”\$', dotAll: true),
      (l, a) => l.engineText0696(a[0]),
    ),
  ],
  'No': [
    _Pattern(
      RegExp(
        '^No\\ engine\\ in\\ Ember\\ serves\\ (.+?)\\ yet\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0591(a[0]),
    ),
    _Pattern(
      RegExp('^No\\ (.+?)\\ worker\\ on\\ this\\ account\\.\$', dotAll: true),
      (l, a) => l.engineText0063(a[0]),
    ),
    _Pattern(
      RegExp('^No\\ config\\ fetch\\ for\\ panel\\ (.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0153(a[0]),
    ),
    _Pattern(
      RegExp('^No\\ commits\\ for\\ (.+?)/(.+?)\\ (.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0131(a[0], a[1], a[2]),
    ),
  ],
  'Nothing': [
    _Pattern(
      RegExp(
        '^Nothing\\ answered\\ at\\ (.+?):(.+?)\\.\\ The\\ address\\ may\\ be\\ blocked\\ on\\ this\\ network,\\ or\\ the\\ server\\ is\\ down\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0932(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Nothing\\ is\\ listening\\ on\\ (.+?):(.+?)\\ —\\ the\\ tunnel\\ core\\ is\\ not\\ running\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0501(a[0], a[1]),
    ),
  ],
  'Nova': [
    _Pattern(
      RegExp(
        '^Nova\\ did\\ not\\ take\\ a\\ password\\ after\\ the\\ install\\ \\((.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0140(a[0]),
    ),
  ],
  'Only': [
    _Pattern(
      RegExp(
        '^Only\\ one\\ STUN\\ server\\ answered\\ \\((.+?)\\)\\ —\\ not\\ enough\\ to\\ tell\\ cone\\ from\\ symmetric\\ NAT\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0483(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Only\\ (.+?)\\ edge\\(s\\)\\ answered\\ before\\ the\\ list\\ ran\\ out\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0295(a[0]),
    ),
  ],
  'OpenVPN': [
    _Pattern(
      RegExp('^OpenVPN\\ did\\ not\\ stop:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0287(a[0]),
    ),
  ],
  'Ping': [
    _Pattern(
      RegExp(
        '^Ping\\ sweep:\\ no\\ answer\\ in\\ (.+?)\\ consecutive\\ sweeps\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0825(a[0]),
    ),
  ],
  'Pinging': [
    _Pattern(
      RegExp('^Pinging\\ (.+?)\\ Cloudflare\\ IPs…\$', dotAll: true),
      (l, a) => l.engineText0023(a[0]),
    ),
  ],
  'Priority': [
    _Pattern(
      RegExp(
        '^Priority\\ failover:\\ recovered\\ to\\ (.+?),\\ earlier\\ in\\ the\\ group\\ list\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0849(a[0]),
    ),
  ],
  'Provider': [
    _Pattern(
      RegExp(
        '^Provider\\ DNS\\ bootstrap\\ target\\ (.+?)\\ stayed\\ silent\\ for\\ its\\ share\\ of\\ the\\ lookup\\ budget;\\ trying\\ the\\ next\\ address\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0623(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Provider\\ DNS\\ did\\ not\\ pin\\ (.+?)\\ —\\ connected\\ through\\ the\\ tunnel\\ DNS\\ instead\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0805(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Provider\\ DNS\\ did\\ not\\ pin\\ (.+?)\\ —\\ the\\ subscription\\ carries\\ no\\ DNS\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0804(a[0]),
    ),
  ],
  'Real': [
    _Pattern(
      RegExp(
        '^Real\\ test\\ of\\ (.+?)\\ IPs\\ with\\ the\\ base\\ config…\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0024(a[0]),
    ),
  ],
  'RegionHop': [
    _Pattern(
      RegExp('^RegionHop\\ ·\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0328(a[0]),
    ),
  ],
  'Registry': [
    _Pattern(
      RegExp(
        '^Registry\\ write\\ failed\\ \\(HTTP\\ (.+?)\\):\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0169(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Registry\\ read\\ failed\\ \\(HTTP\\ (.+?)\\):\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0167(a[0], a[1]),
    ),
  ],
  'Response': [
    _Pattern(
      RegExp(
        '^Response\\ from\\ (.+?)\\ is\\ larger\\ than\\ the\\ (.+?)\\-byte\\ cap\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0130(a[0], a[1]),
    ),
  ],
  'Rule': [
    _Pattern(
      RegExp(
        '^Rule\\-set\\ imported:\\ (.+?)\\ rule\\ value\\(s\\)\\ from\\ (.+?)\\ of\\ (.+?)\\ entries\\ added\\ to\\ the\\ custom\\ routing\\ lists;\\ (.+?)\\ entries\\ were\\ skipped\\ \\((.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0225(a[0], a[1], a[2], a[3], a[4]),
    ),
    _Pattern(
      RegExp(
        '^Rule\\-set\\ imported:\\ (.+?)\\ rule\\ value\\(s\\)\\ from\\ (.+?)\\ of\\ (.+?)\\ entries\\ added\\ to\\ the\\ custom\\ routing\\ lists;\\ (.+?)\\ entry\\ was\\ skipped\\ \\((.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0226(a[0], a[1], a[2], a[3], a[4]),
    ),
    _Pattern(
      RegExp(
        '^Rule\\ "(.+?)":\\ HTTPS/SVCB\\ blocking\\ skips\\ the\\ negated\\ domain\\ "(.+?)"\\ —\\ a\\ negated\\ domain\\ has\\ no\\ finite\\ scope\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0633(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Rule\\-set\\ imported:\\ (.+?)\\ rule\\ value\\(s\\)\\ from\\ (.+?)\\ of\\ (.+?)\\ entries\\ added\\ to\\ the\\ custom\\ routing\\ lists\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0224(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp(
        '^Rule\\ "(.+?)":\\ a\\ branch\\ with\\ no\\ conditions\\ would\\ match\\ everything\\ and\\ was\\ not\\ emitted\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0631(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Rule\\ "(.+?)":\\ HTTPS/SVCB\\ blocking\\ skips\\ "(.+?)"\\ —\\ only\\ plain\\ domains\\ can\\ be\\ scoped\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0634(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^Rule\\-set\\ import\\ failed:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0815(a[0]),
    ),
    _Pattern(
      RegExp('^Rule\\ "(.+?)":\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0632(a[0], a[1]),
    ),
  ],
  'SOCKS': [
    _Pattern(
      RegExp(
        '^SOCKS\\ port\\ (.+?)\\ is\\ already\\ used\\ by\\ another\\ engine\\ —\\ pick\\ a\\ different\\ one\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0924(a[0]),
    ),
  ],
  'Scan': [
    _Pattern(
      RegExp(
        '^Scan\\ time\\ budget\\ ran\\ out\\ with\\ (.+?)\\ reachable\\ edge\\(s\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0297(a[0]),
    ),
  ],
  'Server': [
    _Pattern(
      RegExp('^Server\\ contains\\ “(.+?)”\$', dotAll: true),
      (l, a) => l.engineText0697(a[0]),
    ),
  ],
  'Session': [
    _Pattern(
      RegExp('^Session\\ froze\\ after\\ (.+?)\\ s\$', dotAll: true),
      (l, a) => l.engineText0667(a[0]),
    ),
  ],
  'Small': [
    _Pattern(
      RegExp(
        '^Small\\ traffic\\ passed,\\ then\\ nothing\\ came\\ back\\ —\\ the\\ classic\\ MTU\\ black\\-hole\\ sign\\.\\ Retry\\ with\\ a\\ lowered\\ MTU\\ \\((.+?)\\ instead\\ of\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0668(a[0], a[1]),
    ),
  ],
  'Smart': [
    _Pattern(
      RegExp(
        '^Smart\\ routing\\ could\\ not\\ be\\ changed:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0197(a[0]),
    ),
  ],
  'Speed': [
    _Pattern(
      RegExp('^Speed\\ of\\ the\\ top\\ (.+?)…\$', dotAll: true),
      (l, a) => l.engineText0025(a[0]),
    ),
  ],
  'Spider': [
    _Pattern(
      RegExp(
        '^Spider\'s\\ new\\ code\\ no\\ longer\\ has\\ a\\ place\\ for\\ (.+?)\\ —\\ not\\ installed\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0136(a[0]),
    ),
  ],
  'State': [
    _Pattern(
      RegExp('^State\\ refresh\\ failed:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0001(a[0]),
    ),
  ],
  'Subscription': [
    _Pattern(
      RegExp('^Subscription\\ answered\\ HTTP\\ (.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0065(a[0]),
    ),
    _Pattern(
      RegExp('^Subscription\\ fetch\\ failed:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0727(a[0]),
    ),
  ],
  'Sudoku': [
    _Pattern(
      RegExp(
        '^Sudoku\\ AEAD\\ method\\ "(.+?)"\\ is\\ not\\ one\\ the\\ engine\\ accepts\\ \\(chacha20\\-poly1305,\\ aes\\-128\\-gcm,\\ none\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0759(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Sudoku\\ table\\ type\\ "(.+?)"\\ is\\ not\\ one\\ the\\ engine\\ accepts\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0760(a[0]),
    ),
  ],
  'Switch': [
    _Pattern(
      RegExp(
        '^Switch\\ to\\ (.+?)\\ failed\\ \\((.+?)\\);\\ falling\\ back\\ to\\ a\\ full\\ reconnect\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0877(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Switch\\ to\\ (.+?)\\ failed;\\ the\\ tunnel\\ did\\ not\\ start\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0878(a[0]),
    ),
  ],
  'Switched': [
    _Pattern(
      RegExp(
        '^Switched\\ to\\ (.+?)\\ —\\ not\\ answering\\ yet\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0876(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Switched\\ to\\ (.+?)\\ —\\ connection\\ kept\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0875(a[0]),
    ),
    _Pattern(
      RegExp('^Switched\\ the\\ exit\\ to\\ (.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0082(a[0]),
    ),
  ],
  'Switching': [
    _Pattern(
      RegExp(
        '^Switching\\ the\\ Lantern\\ server\\ was\\ not\\ confirmed\\ —\\ the\\ session\\ is\\ still\\ on\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0227(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Switching\\ the\\ Lantern\\ server\\ failed:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0199(a[0]),
    ),
  ],
  'Symmetric': [
    _Pattern(
      RegExp(
        '^Symmetric\\ NAT\\ —\\ each\\ STUN\\ server\\ saw\\ a\\ different\\ mapped\\ port,\\ so\\ a\\ new\\ mapping\\ is\\ made\\ per\\ destination\\ \\((.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0481(a[0]),
    ),
  ],
  'TLS': [
    _Pattern(
      RegExp(
        '^TLS\\ handshake\\ with\\ the\\ Lantern\\ server\\ at\\ (.+?):(.+?)\\ failed,\\ so\\ the\\ config\\ could\\ not\\ be\\ fetched\\ securely\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0606(a[0], a[1]),
    ),
  ],
  'The': [
    _Pattern(
      RegExp(
        '^The\\ tunnel\\ DNS\\ \\((.+?)\\)\\ is\\ IPv6\\-only,\\ but\\ this\\ session\'s\\ TUN\\ carries\\ no\\ IPv6\\ \\(the\\ IPv6\\ route\\ setting\\ is\\ off\\)\\ —\\ the\\ engine\\ would\\ drop\\ every\\ server\\ and\\ leave\\ the\\ tunnel\\ with\\ no\\ resolver\\ at\\ all\\.\\ Using\\ 1\\.1\\.1\\.1\\ inside\\ the\\ tunnel\\ instead\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0950(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ DNS\\ for\\ (.+?)\\ \\((.+?)\\)\\ does\\ not\\ match\\ this\\ tunnel\'s\\ address\\ families\\ —\\ the\\ engine\\ would\\ drop\\ every\\ server\\ and\\ leave\\ the\\ tunnel\\ with\\ no\\ resolver\\ at\\ all\\.\\ Using\\ (.+?)\\ inside\\ the\\ tunnel\\ instead\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0949(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp(
        '^The\\ server\\ answered\\ a\\ redirect\\ \\(HTTP\\ (.+?)\\)\\ that\\ would\\ turn\\ this\\ (.+?)\\ into\\ a\\ GET\\ —\\ that\\ was\\ refused\\ rather\\ than\\ silently\\ changing\\ the\\ request\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0750(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^The\\ disconnect\\ could\\ not\\ be\\ confirmed,\\ so\\ (.+?)\\ was\\ not\\ done\\ —\\ the\\ session\\ may\\ still\\ be\\ live\\.\\ Disconnect\\ manually,\\ then\\ try\\ again\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0803(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ Warp\\ ping\\ identity\\ could\\ not\\ be\\ made\\ \\((.+?)\\)\\ —\\ Ping\\-all\\ needs\\ one\\ before\\ it\\ can\\ measure\\.\\ Check\\ the\\ connection\\ and\\ try\\ again\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0230(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ AmneziaWG\\ session\\ for\\ (.+?)\\ ended\\ before\\ it\\ carried\\ traffic\\ —\\ this\\ session\\ runs\\ as\\ plain\\ WireGuard,\\ without\\ obfuscation\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0860(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ assistant\\ is\\ not\\ allowed\\ to\\ change\\ Ember\'s\\ connection\\.\\ Turn\\ on\\ "Assistant\\ can\\ switch\\ exits"\\ in\\ Settings\\ to\\ allow\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0073(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ strategy\\ feed\\ uses\\ format\\ version\\ (.+?),\\ which\\ this\\ build\\ cannot\\ read\\ —\\ update\\ the\\ app\\ to\\ receive\\ new\\ strategies\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0574(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ server\\ rejected\\ this\\ link\'s\\ access\\ token\\ \\(HTTP\\ (.+?)\\)\\.\\ These\\ links\\ expire\\ —\\ get\\ a\\ fresh\\ one\\ and\\ try\\ again\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0608(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ assistant\\ is\\ not\\ allowed\\ to\\ read\\ Ember\'s\\ state\\.\\ Turn\\ on\\ "Assistant\\ can\\ check"\\ in\\ Settings\\ to\\ allow\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0072(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ exit\\ address\\ \\((.+?)\\)\\ is\\ the\\ same\\ as\\ your\\ direct\\ connection\\ —\\ traffic\\ may\\ be\\ escaping\\ the\\ tunnel\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0851(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ server\\ answered\\ a\\ redirect\\ \\(HTTP\\ (.+?)\\)\\ with\\ no\\ destination\\ —\\ the\\ link\\ may\\ be\\ wrong\\ or\\ expired\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0748(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ WireGuard\\ profile\\ (.+?)\\ has\\ an\\ invalid\\ AllowedIPs\\ entry\\ \\((.+?)\\),\\ so\\ the\\ L3\\ bridge\\ cannot\\ start\\ it\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0387(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^The\\ certificate\\ of\\ (.+?)\\ is\\ not\\ trusted\\ —\\ it\\ is\\ self\\-signed,\\ expired,\\ or\\ issued\\ for\\ another\\ name\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0722(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ subscription\\ server\\ refused\\ the\\ link\\ \\(HTTP\\ (.+?)\\)\\ —\\ it\\ may\\ be\\ wrong,\\ expired\\ or\\ revoked\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0707(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ live\\ session\\ runs\\ through\\ the\\ (.+?)\\ bridge\\ tunnel;\\ it\\ has\\ no\\ local\\ proxy\\ port\\ to\\ probe\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0495(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ subscription\\ server\\ is\\ having\\ trouble\\ \\(HTTP\\ (.+?)\\)\\ —\\ the\\ link\\ itself\\ is\\ probably\\ fine\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0705(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ Lantern\\ server\\ at\\ (.+?)\\ did\\ not\\ answer\\ in\\ time\\.\\ Check\\ your\\ connection\\ and\\ try\\ again\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0605(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ WireGuard\\ profile\\ (.+?)\\ has\\ no\\ assigned\\ address,\\ so\\ the\\ L3\\ bridge\\ cannot\\ start\\ it\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0384(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ WireGuard\\ profile\\ (.+?)\\ has\\ no\\ valid\\ peer\\ port,\\ so\\ the\\ L3\\ bridge\\ cannot\\ start\\ it\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0386(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ WireGuard\\ profile\\ (.+?)\\ has\\ no\\ private\\ key,\\ so\\ the\\ L3\\ bridge\\ cannot\\ start\\ it\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0383(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ Tailscale\\ profile\\ (.+?)\\ has\\ no\\ auth\\ key,\\ so\\ the\\ L3\\ bridge\\ cannot\\ start\\ it\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0388(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ feed\\ carried\\ no\\ usable\\ strategies\\ —\\ your\\ (.+?)\\ installed\\ ones\\ were\\ kept\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0889(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ server\\ answered\\ HTTP\\ (.+?)\\ \\((.+?)\\)\\ for\\ (.+?)\\ —\\ the\\ link\\ may\\ be\\ wrong\\ or\\ expired\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0232(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp(
        '^The\\ WireGuard\\ profile\\ (.+?)\\ has\\ no\\ peer,\\ so\\ the\\ L3\\ bridge\\ cannot\\ start\\ it\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0385(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ server\\ answered\\ HTTP\\ (.+?)\\ for\\ (.+?)\\ —\\ the\\ link\\ may\\ be\\ wrong\\ or\\ expired\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0233(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^The\\ proxy\\ ports\\ were\\ reset\\ to\\ (.+?)/(.+?)\\ \\(the\\ backup\\ pair\\ was\\ not\\ usable\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0836(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^The\\ session\\ state\\ could\\ not\\ be\\ read\\ while\\ proving\\ the\\ switch\\ to\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0873(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ session\\ is\\ chained\\ under\\ (.+?)\\ —\\ switching\\ needs\\ a\\ full\\ reconnect\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0960(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ network\\ gateway\\ is\\ unavailable\\ —\\ the\\ switch\\ to\\ (.+?)\\ cannot\\ dial\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0869(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ Lantern\\ server\\ answered\\ HTTP\\ (.+?);\\ no\\ config\\ was\\ imported\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0609(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ strategy\\ feed\\ answered\\ HTTP\\ (.+?)\\ —\\ try\\ again\\ later\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0569(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ core\\ stopped\\ while\\ proving\\ the\\ switch\\ to\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0874(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ core\\ did\\ not\\ take\\ the\\ new\\ config\\ for\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0872(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ engine\\ did\\ not\\ accept\\ the\\ switch\\ to\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0083(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ server\\ at\\ (.+?)\\ took\\ too\\ long\\ to\\ answer\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0723(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ (.+?)\\ did\\ not\\ open\\ its\\ listener\\ in\\ time\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0897(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ WARP\\ identity\\ could\\ not\\ be\\ made\\ \\((.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0229(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ rule\\-set\\ server\\ answered\\ HTTP\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0814(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ tunnel\\ core\\ is\\ listening\\ on\\ (.+?):(.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0500(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^The\\ tunnel\\ MTU\\ was\\ clamped\\ to\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0837(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ L3\\ bridge\\ would\\ not\\ start:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0956(a[0]),
    ),
    _Pattern(
      RegExp('^The\\ VPN\\ tunnel\\ did\\ not\\ stop:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0014(a[0]),
    ),
    _Pattern(
      RegExp('^The\\ MLM\\ panel\\ answered\\ HTTP\\ (.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0059(a[0]),
    ),
    _Pattern(
      RegExp(
        '^The\\ latest\\ (.+?)/(.+?)\\ release\\ has\\ no\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0132(a[0], a[1], a[2]),
    ),
    _Pattern(
      RegExp('^The\\ (.+?)\\ stopped\\ while\\ starting\\.\$', dotAll: true),
      (l, a) => l.engineText0895(a[0]),
    ),
    _Pattern(
      RegExp('^The\\ (.+?)\\ start\\ was\\ superseded\\.\$', dotAll: true),
      (l, a) => l.engineText0894(a[0]),
    ),
    _Pattern(
      RegExp('^The\\ engine\\ did\\ not\\ stop:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0015(a[0]),
    ),
  ],
  'This': [
    _Pattern(
      RegExp(
        '^This\\ config\\ points\\ at\\ external\\ files\\ \\((.+?)\\)\\ that\\ are\\ not\\ inside\\ it\\.\\ Re\\-export\\ it\\ with\\ the\\ certificates\\ and\\ keys\\ inlined\\ \\(<ca>,\\ <cert>,\\ <key>\\ blocks\\)\\ and\\ import\\ that\\ file\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0234(a[0]),
    ),
    _Pattern(
      RegExp(
        '^This\\ transport\\ usually\\ needs\\ ALPN\\ http/1\\.1\\ \\(the\\ profile\\ currently\\ offers\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0376(a[0]),
    ),
    _Pattern(
      RegExp(
        '^This\\ Mieru\\ config\\ has\\ transport\\ "(.+?)";\\ the\\ client\\ speaks\\ tcp\\ or\\ udp\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0619(a[0]),
    ),
    _Pattern(
      RegExp(
        '^This\\ Snell\\ config\\ has\\ version\\ (.+?);\\ the\\ engine\\ loads\\ versions\\ 1\\-4\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0678(a[0]),
    ),
    _Pattern(
      RegExp(
        '^This\\ Snell\\ config\\ has\\ obfs\\ "(.+?)";\\ the\\ engine\\ loads\\ http\\ or\\ tls\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0679(a[0]),
    ),
    _Pattern(
      RegExp(
        '^This\\ (.+?)\\ config\\ has\\ no\\ valid\\ server\\ port\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0671(a[0]),
    ),
  ],
  'Top': [
    _Pattern(
      RegExp(
        '^Top\\ level\\ must\\ be\\ a\\ JSON\\ object:\\ \\{"key":\\ \\.\\.\\.\\}\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0473,
    ),
  ],
  'Traffic': [
    _Pattern(
      RegExp(
        '^Traffic\\ leaves\\ through\\ (.+?)\\ \\((.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0235(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^Traffic\\ leaves\\ through\\ (.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0236(a[0]),
    ),
  ],
  'TrustTunnel': [
    _Pattern(
      RegExp(
        '^TrustTunnel\\ QUIC\\ congestion\\ control\\ "(.+?)"\\ is\\ not\\ one\\ the\\ engine\\ accepts\\ \\(bbr,\\ cubic,\\ reno\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0768(a[0]),
    ),
  ],
  'Two': [
    _Pattern(
      RegExp(
        '^Two\\ "(.+?)"\\ conditions\\ in\\ one\\ AND\\ group\\ cannot\\ both\\ be\\ expressed\\ \\(a\\ field\\ list\\ is\\ an\\ OR\\ in\\ the\\ core\\ rule\\);\\ the\\ branch\\ was\\ dropped\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0636(a[0]),
    ),
  ],
  'Unsupported': [
    _Pattern(
      RegExp(
        '^Unsupported\\ protocol\\ schemes\\ skipped:\\ (.+?)\\ —\\ no\\ engine\\ in\\ Ember\\ serves\\ them\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0238(a[0]),
    ),
    _Pattern(
      RegExp(
        '^Unsupported\\ protocol\\ scheme\\ skipped:\\ (.+?)\\ —\\ no\\ engine\\ in\\ Ember\\ serves\\ them\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0237(a[0]),
    ),
  ],
  'Update': [
    _Pattern(
      RegExp(
        '^Update\\ pipeline:\\ (.+?),\\ sorted\\ by\\ delay;\\ (.+?)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0240(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Update\\ pipeline:\\ (.+?),\\ sorted\\ by\\ delay\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0239(a[0]),
    ),
    _Pattern(
      RegExp('^Update\\ pipeline:\\ (.+?);\\ (.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0242(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^Update\\ pipeline:\\ (.+?)\\.\$', dotAll: true),
      (l, a) => l.engineText0241(a[0]),
    ),
  ],
  'Uploading': [
    _Pattern(
      RegExp(
        '^Uploading\\ the\\ Worker\\ failed\\ \\(HTTP\\ (.+?)\\):\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0118(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^Uploading\\ the\\ worker\\ failed\\ \\(HTTP\\ (.+?)\\)\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0173(a[0]),
    ),
  ],
  'VIP': [
    _Pattern(
      RegExp('^VIP\\ ·\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0198(a[0]),
    ),
  ],
  'WireGuard': [
    _Pattern(
      RegExp('^WireGuard\\ leg:\\ pinned\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0781(a[0]),
    ),
  ],
  'Worker': [
    _Pattern(
      RegExp('^Worker\\ setup\\ failed\\ \\((.+?)\\)\\.\$', dotAll: true),
      (l, a) => l.engineText0965(a[0]),
    ),
  ],
  'Your': [
    _Pattern(
      RegExp(
        '^Your\\ Cloudflare\\ account\\ has\\ reached\\ its\\ D1\\ database\\ limit\\ \\(max\\ 10\\ on\\ the\\ Free\\ plan\\),\\ and\\ none\\ of\\ the\\ existing\\ ones\\ belong\\ to\\ (.+?),\\ so\\ a\\ new\\ one\\ can\'t\\ be\\ created\\.\\\n\\\nExisting\\ databases\\ on\\ this\\ account:\\\n(.+?)\\\n\\\nDelete\\ one\\ you\\ don\'t\\ need\\ at\\ dash\\.cloudflare\\.com\\ \\->\\ Workers\\ \\&\\ Pages\\ \\->\\ D1,\\ then\\ try\\ deploying\\ again\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0134(a[0], a[1]),
    ),
  ],
  'a': [
    _Pattern(
      RegExp(
        '^a\\ TCP\\ connection\\ to\\ port\\ (.+?)\\ opens\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0076(a[0]),
    ),
  ],
  'auth': [
    _Pattern(
      RegExp('^auth\\-user\\-pass\\ file\\ \\((.+?)\\)\$', dotAll: true),
      (l, a) => l.engineText0289(a[0]),
    ),
  ],
  'bad': [
    _Pattern(
      RegExp('^bad\\ DNS\\ query:\\ (.+?)/(.+?)\$', dotAll: true),
      (l, a) => l.engineText0088(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^bad\\ DNS\\ label:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0089(a[0]),
    ),
  ],
  'checked': [
    _Pattern(
      RegExp('^checked\\ (.+?)\\ min\\ ago\$', dotAll: true),
      (l, a) => l.engineText0278(a[0]),
    ),
    _Pattern(
      RegExp('^checked\\ (.+?)\\ h\\ ago\$', dotAll: true),
      (l, a) => l.engineText0279(a[0]),
    ),
  ],
  'config': [
    _Pattern(
      RegExp('^config\\ validation\\ unavailable:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0930(a[0]),
    ),
  ],
  'confirmation': [
    _Pattern(
      RegExp('^confirmation\\-retested\\ (.+?)\\ failed\$', dotAll: true),
      (l, a) => l.engineText0752(a[0]),
    ),
  ],
  'connect': [
    _Pattern(
      RegExp(
        '^connect\\-timeout\\ —\\ the\\ Psiphon\\ log\\ tail:\\\n(.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0310(a[0]),
    ),
  ],
  'core': [
    _Pattern(
      RegExp('^core\\-rejected:(.+?)\$', dotAll: true),
      (l, a) => l.engineText0244(a[0]),
    ),
  ],
  'deleted': [
    _Pattern(
      RegExp('^deleted\\ (.+?)\\ dead\$', dotAll: true),
      (l, a) => l.engineText0753(a[0]),
    ),
  ],
  'exit': [
    _Pattern(
      RegExp('^exit\\ code\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0195(a[0]),
    ),
  ],
  'extra': [
    _Pattern(
      RegExp('^extra\\ endpoints\\ \\((.+?)\\ not\\ dialed\\)\$', dotAll: true),
      (l, a) => l.engineText0951(a[0]),
    ),
  ],
  'fingerprint': [
    _Pattern(
      RegExp(
        '^fingerprint\\ "(.+?)"\\ \\(not\\ one\\ the\\ engine\\ accepts;\\ chrome\\ used\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0774(a[0]),
    ),
    _Pattern(
      RegExp(
        '^fingerprint\\ "(.+?)"\\ \\(not\\ one\\ the\\ engine\\ accepts\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0694(a[0]),
    ),
  ],
  'kept': [
    _Pattern(
      RegExp('^kept\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0246(a[0]),
    ),
  ],
  'mozilla': [
    _Pattern(
      RegExp(
        '^mozilla\\ setOn\\(false\\)\\ timed\\ out\\ in\\ phase\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0191(a[0]),
    ),
  ],
  'no': [
    _Pattern(
      RegExp('^no\\ TCP\\ connection\\ to\\ port\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0077(a[0]),
    ),
    _Pattern(
      RegExp('^no\\ asset\\ loader\\ for\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0133(a[0]),
    ),
  ],
  'not': [
    _Pattern(
      RegExp('^not\\ a\\ zap\\ candidate:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0931(a[0]),
    ),
  ],
  'outbound': [
    _Pattern(
      RegExp(
        '^outbound\\ "(.+?)"\\ is\\ not\\ one\\ of\\ Ember’s\\ direct\\ /\\ proxy\\ /\\ block\\ rule\\ targets\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0647(a[0]),
    ),
  ],
  'pass': [
    _Pattern(
      RegExp('^pass\\ expires\\ in\\ (.+?)\\ min\$', dotAll: true),
      (l, a) => l.engineText0941(a[0]),
    ),
  ],
  'pool': [
    _Pattern(
      RegExp(
        '^pool\\ definition\\ names\\ unknown\\ node:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0378(a[0]),
    ),
  ],
  'protocol': [
    _Pattern(
      RegExp(
        '^protocol\\ not\\ supported\\ by\\ the\\ core:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0471(a[0]),
    ),
  ],
  'removed': [
    _Pattern(
      RegExp('^removed\\ (.+?)\\ duplicates\$', dotAll: true),
      (l, a) => l.engineText0248(a[0]),
    ),
    _Pattern(
      RegExp('^removed\\ (.+?)\\ duplicate\$', dotAll: true),
      (l, a) => l.engineText0247(a[0]),
    ),
  ],
  'rule': [
    _Pattern(
      RegExp(
        '^rule\\ type\\ "(.+?)"\\ is\\ not\\ a\\ field\\ rule\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0644(a[0]),
    ),
    _Pattern(
      RegExp('^rule\\ \\#(.+?):\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0641(a[0], a[1]),
    ),
  ],
  'running': [
    _Pattern(
      RegExp(
        '^running\\ past\\ (.+?)s\\ with\\ no\\ tunnel;\\ the\\ session\\ log\\ tail\\ follows\\.\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0314(a[0]),
    ),
  ],
  'session': [
    _Pattern(
      RegExp('^session\\ age\\ (.+?)\\ min\$', dotAll: true),
      (l, a) => l.engineText0939(a[0]),
    ),
  ],
  'start': [
    _Pattern(
      RegExp('^start\\-failed:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0859(a[0]),
    ),
  ],
  'stop': [
    _Pattern(
      RegExp('^stop\\ failed:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0389(a[0]),
    ),
  ],
  'tested': [
    _Pattern(
      RegExp('^tested\\ (.+?)\\ of\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0250(a[0], a[1]),
    ),
    _Pattern(
      RegExp('^tested\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0249(a[0]),
    ),
  ],
  'the': [
    _Pattern(
      RegExp(
        '^the\\ engine\\ answered,\\ but\\ real\\ data\\ did\\ not\\ pass\\ through\\ it\\ \\((.+?)\\)\\ —\\ the\\ connection\\ was\\ not\\ started\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0253(a[0]),
    ),
    _Pattern(
      RegExp(
        '^the\\ rule\\ is\\ conditioned\\ on\\ (.+?),\\ which\\ Ember’s\\ custom\\ rule\\ lists\\ cannot\\ express\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0947(a[0]),
    ),
    _Pattern(
      RegExp(
        '^the\\ session\\ has\\ not\\ answered\\ a\\ proof\\ yet\\ \\(failed\\ at\\ the\\ (.+?)\\ stage,\\ dialer:\\ (.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0839(a[0], a[1]),
    ),
    _Pattern(
      RegExp(
        '^the\\ profile\\ carries\\ XHTTP\\ extra\\ settings\\ \\((.+?)\\)\\ Concord\\ cannot\\ apply\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0426(a[0]),
    ),
    _Pattern(
      RegExp(
        '^the\\ engine\\ did\\ not\\ connect\\ in\\ time\\ —\\ most\\ probes\\ failed\\ with:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0255(a[0]),
    ),
    _Pattern(
      RegExp(
        '^the\\ profile\\ carries\\ NaiveProxy\\ options\\ \\((.+?)\\)\\ Concord\\ cannot\\ apply\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0458(a[0]),
    ),
    _Pattern(
      RegExp(
        '^the\\ session\\ has\\ not\\ answered\\ a\\ proof\\ yet\\ \\(dialer:\\ (.+?)\\)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0838(a[0]),
    ),
    _Pattern(
      RegExp(
        '^the\\ service\\ check\\ did\\ not\\ answer:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0968(a[0]),
    ),
    _Pattern(
      RegExp(
        '^the\\ sandbox\\ test\\ did\\ not\\ answer:\\ (.+?)\$',
        dotAll: true,
      ),
      (l, a) => l.engineText0967(a[0]),
    ),
    _Pattern(
      RegExp('^the\\ connect\\ attempt\\ failed\\ \\((.+?)\\)\$', dotAll: true),
      (l, a) => l.engineText0906(a[0]),
    ),
    _Pattern(
      RegExp('^the\\ server\\ answers\\ HTTP\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0080(a[0]),
    ),
    _Pattern(
      RegExp('^the\\ engine\\ failed\\ \\((.+?)\\)\$', dotAll: true),
      (l, a) => l.engineText0010(a[0]),
    ),
  ],
  'unknown': [
    _Pattern(
      RegExp('^unknown\\ account\\ URL\\ field:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0170(a[0]),
    ),
    _Pattern(
      RegExp('^unknown\\ pool\\ node:\\ (.+?)\$', dotAll: true),
      (l, a) => l.engineText0379(a[0]),
    ),
    _Pattern(
      RegExp('^unknown\\ tag\\ <(.+?)>\$', dotAll: true),
      (l, a) => l.engineText0797(a[0]),
    ),
  ],
  'version': [
    _Pattern(
      RegExp('^version\\ (.+?)\\ is\\ not\\ published\\ yet\$', dotAll: true),
      (l, a) => l.engineText0019(a[0]),
    ),
  ],
};
