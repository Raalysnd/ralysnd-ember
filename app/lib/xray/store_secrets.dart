import 'dart:convert';

import 'sha256.dart';

/// Build 2225 (rescan 2224 Medium C3): the scrub was
/// QUADRATIC on a long opaque token (10k chars 2.5 s,
/// 50k > 60 s — a copy/save freeze, a Kotlin crash
/// path). Two bounds make it linear: static patterns
/// compile ONCE (this cache; the scrub rebuilt ~20
/// huge RegExps per call), and any non-whitespace run
/// past [_longRunCap] chars is redacted whole BEFORE
/// the pattern passes — a run that long is a token /
/// URL / blob the final long-token rule redacted
/// anyway, and no pattern ever scans inside it.
/// Over-redaction is the safe direction for a share.
final _rxCache = <String, RegExp>{};
RegExp _rx(String pattern, {bool caseSensitive = true}) => _rxCache.putIfAbsent(
  '$caseSensitive\u0000$pattern',
  () => RegExp(pattern, caseSensitive: caseSensitive),
);

const _longRunCap = 192;
// A quoted run is structured text (one-line JSON):
// the quoted-key patterns own it whole — capping it
// split a multi-word value at its space and leaked
// the tail. Bare token runs cap whole.
String _capLongRuns(String text) =>
    text.replaceAllMapped(_rx(r'\S{' + '${_longRunCap + 1}' + r',}'), (m) {
      final run = m[0]!;
      if (run.contains('"')) return run;
      // Build 2227 (Medium C): a long bracket value
      // ('password=[xxxx… hunter]') capped whole
      // took the keyword+bracket with it, so the
      // bracket scan never saw the value and the
      // tail after the run leaked. Keep a short
      // key+bracket prefix; the scan consumes the
      // rest of the value from there.
      final bracketAt = run.indexOf(RegExp(r'[\[{]'));
      if (bracketAt > 0 && bracketAt <= 128) {
        final head = run.substring(0, bracketAt);
        if (head.contains('=') || head.contains(':')) {
          return '${run.substring(0, bracketAt + 1)}<redacted>';
        }
      }
      return '<redacted>';
    });

/// Build 2226 (rescan 2225 Low C-L8): known-secret
/// redaction in ONE trie scan. The 2225 shape ran
/// `out.contains(secret)` per secret (2000 retained
/// identifiers × a 128 KB log, per copy) and then
/// compiled a giant alternation of the survivors.
/// A trie walk is linear in the text (bounded by the
/// longest secret, itself capped at [_longRunCap]
/// by the caller); the longest secret at each
/// position wins, and a short (<4) secret still
/// needs token boundaries on both sides.
String _redactKnownSecrets(String text, List<String> secrets) {
  if (secrets.isEmpty || text.isEmpty) return text;
  // Build 2227 (rescan 2226 Low C-L9): Aho-Corasick.
  // The 2226 trie walk restarted at every position
  // and walked up to the longest secret (192) from
  // each — secrets sharing a long prefix over a text
  // repeating that prefix ('aaaa…' × 128 KB) made it
  // quadratic again. The automaton scans the text
  // ONCE; per node the longest terminal reachable
  // through failure links (and the <4 terminal
  // length mask) is precomputed, so each position
  // costs O(1) amortized. Redaction is the UNION of
  // the longest-match-ending-at-each-position
  // intervals: every secret occurrence ends somewhere,
  // and the longest match ending there starts at or
  // before it, so the union covers every occurrence
  // (a short <4 match still needs token boundaries,
  // checked per candidate length at its end).
  // Node: [children, fail, terminalLength,
  // longestTerminal, shortMask].
  final nodes = <List<Object?>>[
    [<int, int>{}, 0, 0, 0, 0],
  ];
  for (final secret in secrets) {
    var node = 0;
    for (var i = 0; i < secret.length; i++) {
      final children = nodes[node][0] as Map<int, int>;
      final c = secret.codeUnitAt(i);
      var next = children[c];
      if (next == null) {
        next = nodes.length;
        children[c] = next;
        nodes.add([<int, int>{}, 0, 0, 0, 0]);
      }
      node = next;
    }
    if (secret.length > (nodes[node][2] as int)) {
      nodes[node][2] = secret.length;
    }
  }
  // Failure links, breadth-first; a node's longest /
  // short-mask folds its failure node's (already
  // final: failure targets are shallower).
  final queue = <int>[];
  for (final child in (nodes[0][0] as Map<int, int>).values) {
    nodes[child][1] = 0;
    queue.add(child);
  }
  for (var qi = 0; qi < queue.length; qi++) {
    final node = queue[qi];
    final fail = nodes[node][1] as int;
    final terminal = nodes[node][2] as int;
    final failLongest = nodes[fail][3] as int;
    nodes[node][3] = terminal > failLongest ? terminal : failLongest;
    var mask = nodes[fail][4] as int;
    if (terminal > 0 && terminal < 4) mask |= 1 << terminal;
    nodes[node][4] = mask;
    for (final e in (nodes[node][0] as Map<int, int>).entries) {
      var f = fail;
      while (f != 0 && !(nodes[f][0] as Map<int, int>).containsKey(e.key)) {
        f = nodes[f][1] as int;
      }
      nodes[e.value][1] = (nodes[f][0] as Map<int, int>)[e.key] ?? 0;
      queue.add(e.value);
    }
  }
  bool isAlnum(int c) =>
      (c >= 0x30 && c <= 0x39) ||
      (c >= 0x41 && c <= 0x5A) ||
      (c >= 0x61 && c <= 0x7A);
  final intervals = <(int, int)>[];
  var state = 0;
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    while (state != 0 && !(nodes[state][0] as Map<int, int>).containsKey(c)) {
      state = nodes[state][1] as int;
    }
    state = (nodes[state][0] as Map<int, int>)[c] ?? 0;
    final longest = nodes[state][3] as int;
    if (longest >= 4) {
      intervals.add((i + 1 - longest, i + 1));
    } else if (longest > 0) {
      // Short candidates ending here: each length in
      // the mask, boundary-checked at its own start.
      final mask = nodes[state][4] as int;
      for (var len = 3; len >= 1; len--) {
        if (mask & (1 << len) == 0) continue;
        final start = i + 1 - len;
        if ((start == 0 || !isAlnum(text.codeUnitAt(start - 1))) &&
            (i + 1 >= text.length || !isAlnum(text.codeUnitAt(i + 1)))) {
          intervals.add((start, i + 1));
          break;
        }
      }
    }
  }
  if (intervals.isEmpty) return text;
  intervals.sort((a, b) => a.$1.compareTo(b.$1));
  final out = StringBuffer();
  var cursor = 0;
  for (final (start, end) in intervals) {
    if (end <= cursor) continue;
    if (start > cursor) out.write(text.substring(cursor, start));
    if (start >= cursor) out.write('<redacted>');
    cursor = end;
  }
  if (cursor < text.length) out.write(text.substring(cursor));
  return out.toString();
}

/// Build 2226 (rescan 2225 Medium C2 + Low C-L8):
/// private-key / PuTTY blocks in a LINEAR scan.
/// The regex shape (`BEGIN…[\s\S]*?END…`) rescanned
/// to the end from every BEGIN when the END was
/// absent or invalid (a PUBLIC-key END): 1000
/// repeated BEGIN headers took ~4 s, and the PuTTY
/// shape had the same quadratic on repeated
/// headers with no Private-MAC. Here the first
/// BEGIN owns everything to its END (or to the end
/// of the text — fail closed, the tail is key
/// material either way), so each character is
/// scanned once. Header patterns are bounded
/// ([^-]{0,64}) so a header search cannot wander.
String _redactKeyBlocks(String text) {
  final lower = text.toLowerCase();
  if (!lower.contains('begin') && !lower.contains('putty-user-key-file')) {
    return text;
  }
  final beginRx = _rx(
    r'-{4,}[ \t]*BEGIN[^-]{0,64}?PRIVATE[ \t]+KEY(?:[ \t]+BLOCK)?[ \t]*-{4,}',
    caseSensitive: false,
  );
  final endRx = _rx(
    r'-{4,}[ \t]*END[^-]{0,64}?PRIVATE[ \t]+KEY(?:[ \t]+BLOCK)?[ \t]*-{4,}',
    caseSensitive: false,
  );
  final puttyRx = _rx(r'PuTTY-User-Key-File-\d+:', caseSensitive: false);
  final out = StringBuffer();
  var i = 0;
  while (i < text.length) {
    final begin = beginRx.allMatches(text, i).firstOrNull;
    final putty = puttyRx.allMatches(text, i).firstOrNull;
    // The earlier of the two block starts wins.
    final beginAt = begin == null ? -1 : begin.start;
    final puttyAt = putty == null ? -1 : putty.start;
    if (beginAt < 0 && puttyAt < 0) {
      out.write(text.substring(i));
      break;
    }
    if (puttyAt >= 0 && (beginAt < 0 || puttyAt < beginAt)) {
      out.write(text.substring(i, puttyAt));
      out.write('<redacted-key>');
      // To the Private-MAC line's end when one rides
      // the block; otherwise fail closed to the end
      // (a truncated .ppk's tail is key material).
      final macAt = lower.indexOf('private-mac:', puttyAt);
      if (macAt < 0) break;
      final lineEnd = text.indexOf('\n', macAt);
      i = lineEnd < 0 ? text.length : lineEnd;
      continue;
    }
    out.write(text.substring(i, beginAt));
    out.write('<redacted-key>');
    final afterBegin = begin!.end;
    final end = endRx.allMatches(text, afterBegin).firstOrNull;
    if (end == null) break; // unterminated: to the end
    i = end.end;
  }
  return out.toString();
}

/// Build 2226 (rescan 2225 Medium C1): a bracketed
/// secret value (`password={…}`, `"token": […]`,
/// `headers[X-Api-Key]={…}`) redacted by a LINEAR
/// balanced scan. The bracketValue regex nested
/// quoted-string alternations inside bracket
/// classes — `password={ {"a": x` repeated was
/// EXPONENTIAL (121 bytes, 57 s) and still leaked
/// the tail. Here the keyword prefix is found by
/// the (bounded) keyword pattern, then depth is
/// counted quote-aware to the matching close; an
/// unbalanced value redacts to its line's end
/// (fail closed). Each character is scanned once:
/// a balanced value is skipped whole, an
/// unbalanced one consumes its line.
String _redactBracketValues(String text, RegExp prefix) {
  if (!text.contains('[') && !text.contains('{')) return text;
  final out = StringBuffer();
  var i = 0;
  while (i < text.length) {
    final m = prefix.allMatches(text, i).firstOrNull;
    if (m == null) {
      // Build 2227: mark consumed — the tail write
      // below doubled the whole text when no prefix
      // matched (spaced index shapes leaked their
      // tail past the doubled copy).
      out.write(text.substring(i));
      i = text.length;
      break;
    }
    final valueAt = m.end;
    out.write(text.substring(i, valueAt));
    out.write('<redacted>');
    // Balanced scan from the opening bracket.
    // Build 2227 (rescan 2226 Medium C): NO 8 KB
    // bound and no line-end stop — a multiline
    // unbalanced value and a >8 KB balanced one
    // both leaked everything past the bound. The
    // scan is linear without a bound (each
    // character is consumed once, whole), so an
    // unbalanced value fails closed to the END of
    // the text: its tail is secret-shaped either
    // way. Bracket TYPE must match too — '[}'
    // closing a '[' let the tail stand.
    final stack = <int>[];
    var quote = 0;
    var j = valueAt;
    var closed = false;
    while (j < text.length) {
      final c = text.codeUnitAt(j);
      if (quote != 0) {
        if (c == 0x5C) {
          j += 2;
          continue;
        }
        if (c == quote) quote = 0;
      } else if (c == 0x22 || c == 0x27) {
        quote = c;
      } else if (c == 0x5B || c == 0x7B) {
        stack.add(c);
      } else if (c == 0x5D || c == 0x7D) {
        final open = c == 0x5D ? 0x5B : 0x7B;
        if (stack.isEmpty || stack.last != open) break;
        stack.removeLast();
        if (stack.isEmpty) {
          closed = true;
          j++;
          break;
        }
      }
      j++;
    }
    if (!closed) {
      // Fail closed: nothing past an unbalanced
      // secret bracket rides the share.
      i = text.length;
      break;
    }
    i = j;
    // Build 2227 (Medium C + Low C-L8): an index
    // shape — 'password [0]=hunter', 'token
    // [abc.def]=hunter' — is not a bracket VALUE;
    // the assignment after the index carries the
    // secret. The Dart prefix used to guard this
    // with a negative lookahead scanning to the
    // line's ']' (quadratic on repeated 'password
    // [' with no close, and absent in Kotlin, so
    // Kotlin leaked the value). Now both scans
    // take the index whole and, when [:=] follows,
    // the assigned value with it — bracket,
    // quoted, or bare token, fail closed.
    if (text.codeUnitAt(valueAt) == 0x5B) {
      var k = i;
      while (k < text.length &&
          (text.codeUnitAt(k) == 0x20 || text.codeUnitAt(k) == 0x09)) {
        k++;
      }
      if (k < text.length &&
          (text.codeUnitAt(k) == 0x3A || text.codeUnitAt(k) == 0x3D)) {
        k++;
        while (k < text.length &&
            (text.codeUnitAt(k) == 0x20 || text.codeUnitAt(k) == 0x09)) {
          k++;
        }
        if (k < text.length) {
          final vc = text.codeUnitAt(k);
          if (vc == 0x5B || vc == 0x7B) {
            // A bracket assigned value: balanced-scan
            // it whole (fail closed to the end when
            // unbalanced, like the main scan).
            final stack2 = <int>[];
            var quote2 = 0;
            var e = k;
            var closed2 = false;
            while (e < text.length) {
              final cc = text.codeUnitAt(e);
              if (quote2 != 0) {
                if (cc == 0x5C) {
                  e += 2;
                  continue;
                }
                if (cc == quote2) quote2 = 0;
              } else if (cc == 0x22 || cc == 0x27) {
                quote2 = cc;
              } else if (cc == 0x5B || cc == 0x7B) {
                stack2.add(cc);
              } else if (cc == 0x5D || cc == 0x7D) {
                final open2 = cc == 0x5D ? 0x5B : 0x7B;
                if (stack2.isEmpty || stack2.last != open2) break;
                stack2.removeLast();
                if (stack2.isEmpty) {
                  closed2 = true;
                  e++;
                  break;
                }
              }
              e++;
            }
            out.write(text.substring(i, k));
            out.write('<redacted>');
            i = closed2 ? e : text.length;
            continue;
          }
          if (vc == 0x22 || vc == 0x27) {
            var e = k + 1;
            while (e < text.length && text.codeUnitAt(e) != vc) {
              if (text.codeUnitAt(e) == 0x5C) e++;
              e++;
            }
            out.write(text.substring(i, k));
            out.write('<redacted>');
            i = e < text.length ? e + 1 : text.length;
            continue;
          }
          var e = k;
          while (e < text.length) {
            final cc = text.codeUnitAt(e);
            if (cc == 0x20 ||
                cc == 0x09 ||
                cc == 0x0A ||
                cc == 0x2C ||
                cc == 0x3B ||
                cc == 0x7D ||
                cc == 0x5D) {
              break;
            }
            e++;
          }
          if (e > k) {
            out.write(text.substring(i, k));
            out.write('<redacted>');
            i = e;
            continue;
          }
        }
      }
    }
  }
  if (i < text.length) out.write(text.substring(i));
  return out.toString();
}

/// Build 2159 (S-1): the store document's profile, warp and
/// subscription secrets — pure helpers over JSON maps.
///
/// Up to 2158 the Keystore vaulting of build 2149 (audit
/// A43-03) covered only the XraySettings secrets: every
/// profile credential (a VLESS uuid, a WireGuard private
/// key, an SSH private key…), every subscription URL (a
/// bearer token in path/query form) and its custom headers
/// still landed in state.json in plaintext, and rode every
/// backup export verbatim. This file is the profile /
/// subscription half of the 2149 pattern, kept pure (JSON
/// maps in, JSON maps out, no platform channel) so the
/// persisted and exported shapes are unit-testable exactly
/// like [scrubSettingsSecrets] is: the controller vaults
/// the extracted blobs through SecretStore FIRST, and the
/// document is written scrubbed only when every vault
/// write landed — since build 2205 (scan 44) any vault
/// failure writes NOTHING (fail-closed: the previous
/// document stays, the failure surfaces, the next save
/// retries; see XrayController's _vaultStoreSecrets /
/// _overlayStoreSecrets).
///
/// The vault blob for one owner is a single JSON map of
/// field → value holding only the NON-EMPTY secret fields,
/// stored under [profileSecretsVaultKey] /
/// [warpProfileSecretsVaultKey] /
/// [subscriptionSecretsVaultKey]. The apply side fills
/// only fields the document carries empty — a non-empty
/// document value wins, exactly as in the settings flow:
/// it is a pre-2159 store not yet migrated, or a restored
/// pre-2159 backup, both complete snapshots newer than
/// whatever the vault holds.

/// The Profile JSON fields whose values are SECRETS
/// (build 2159, S-1): the protocol credential slot, the
/// SSH credential trio, the WireGuard private key and
/// pre-shared key, the Hysteria2 obfs password, the
/// Tailscale auth key, the VLESS-encryption user string,
/// and the two verbatim extra-parameter blobs (Sudoku and
/// NaiveProxy) that can carry credentials of their own.
/// The .conf's unmodelled keys ride along too: an
/// AmneziaWG device key in wgExtraKeys is key material,
/// not configuration trivia.
const profileSecretFields = <String>{
  'uuidOrPassword',
  // TrustTunnel (2026-12-13): the username is half the
  // Basic-auth credential — vaulted like the password.
  // (Naive/HTTP/SOCKS usernames ride the same field and
  // are vaulted with it.)
  'username',
  'sshPassword',
  'sshPrivateKey',
  'sshPrivateKeyPassphrase',
  'secretKey',
  'preSharedKey',
  'obfsPassword',
  'tailscaleAuthKey',
  'vlessEncryption',
  'sudokuOptions',
  // TrustTunnel options blob: subscription_url and
  // client_random_auth_key inside are credentials.
  'trustTunnelOptions',
  'naiveExtraParams',
  'wgExtraKeys',
  // Build 2194 (analysis H3): transportHeaders can carry an
  // Authorization header; plugin holds shadow-tls options;
  // wgPreUp/wgPostUp are shell scripts that can embed keys.
  // Build 2198 (2197 audit, Medium): the DOWN scripts are
  // the same class — up to 2197 wgPreDown/wgPostDown rode
  // state.json and every backup in plaintext while their
  // up twins were vaulted.
  'transportHeaders',
  'plugin',
  'wgPreUp',
  'wgPostUp',
  'wgPreDown',
  'wgPostDown',
  // Build 2205 (scan 43): the remaining sensitive profile
  // fields. sshUser is half the SSH credential; xhttpExtra
  // and finalMask are verbatim JSON blobs that can embed
  // headers/keys; spiderX is a REALITY path secret;
  // exitIp/exitCountryCode are observed-exit identifiers
  // that must not ride state.json or a backup.
  'sshUser',
  // Build 2212 (rescan 2211 L6): shortId is half the
  // REALITY credential pair (publicKey + shortId) — it
  // rode state.json/backup in plaintext.
  'shortId',
  'xhttpExtra',
  'finalMask',
  // Build 2215 (rescan 2214 Medium 1): the TCP header
  // camouflage detail — verbatim JSON blobs that can
  // carry an Authorization header / secret path, the
  // transportHeaders/finalMask class. They rode
  // state.json and every backup in plaintext.
  'tcpHeaderHeaders',
  'tcpHeaderResponse',
  'spiderX',
  'exitIp',
  'exitCountryCode',
};

/// The WarpProfile JSON fields whose values are SECRETS
/// (build 2159, S-1): finalMask since build 2205 (scan
/// 43); otherwise none. WarpProfile.toJson
/// (xray_models.dart) carries only shaping choices —
/// protocol, transport, scan, SNI, DNS, exit location, a
/// pinned gateway, obfuscation, ECH, finalmask, dial mode
/// — and no credential: the Warp device keys are created
/// and held natively by the Warp registration path, never
/// in this document. The set (and the extract/scrub/apply
/// machinery below) exists so the warp section runs
/// through the same vault flow as every other section and
/// a future secret field is covered by adding its name
/// here — and so the empty truth is pinned by a test
/// instead of assumed.
const warpProfileSecretFields = <String>{
  // Build 2205 (scan 43): WarpProfile.finalMask is the same
  // verbatim-blob class as Profile.finalMask.
  'finalMask',
};

/// The Subscription JSON fields whose values are SECRETS
/// (build 2159, S-1): both fetch URLs (a subscription URL
/// is a bearer credential — its path/query is the access
/// token) and the custom header map (an Authorization
/// header is the common case). The subscription's
/// deletedProfileData is handled as part of the same blob
/// — see [extractSubscriptionSecrets].
const subscriptionSecretFields = <String>{
  'url',
  'fallbackUrl',
  'customHeaders',
  // Build 2206 (rescan B2): a stable device identifier
  // sent as x-hwid — the same class as the vaulted
  // deviceHwid; it rode state.json and every backup in
  // plaintext.
  'hwid',
};

/// The string-valued subscription secret fields (all of
/// [subscriptionSecretFields] except the header map) —
/// extract/scrub/apply iterate THIS list, so a field
/// added above is vaulted by construction, never by a
/// second hand-kept list (build 2206, rescan B2: hwid
/// was absent from both).
const subscriptionSecretStringFields = <String>{'url', 'fallbackUrl', 'hwid'};

/// The reserved key inside a subscription's vault blob
/// under which the deleted profiles' own secret fields
/// ride (build 2159, S-1): a map of tombstone key →
/// profile-secret map, mirroring the document's
/// deletedProfileData shape.
const deletedProfileDataBlobKey = 'deletedProfileData';

/// Build 2221 (rescan 2220 Low C6): an exotic id
/// ('a/b', 'a:b' — a restored or hand-edited store)
/// sanitizes to the SAME native vault file name as its
/// twin, so the two owners shared one blob and each
/// save overwrote the other's secrets. An id carrying
/// a character outside the vault file alphabet now
/// rides a hash suffix — collision-proof, stable, and
/// itself inside the alphabet. Ordinary ids keep the
/// exact pre-2221 key; the legacy exotic key is read
/// as a migration fallback and deleted after the
/// first write under the new key (xray_controller).
String _vaultKeyFor(String prefix, String id) {
  if (!RegExp(r'[^A-Za-z0-9._-]').hasMatch(id)) return '$prefix$id';
  final sanitized = id.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  final hash = sha256Hex(utf8.encode(id)).substring(0, 16);
  return '$prefix${sanitized}_$hash';
}

/// The pre-2221 vault key (migration fallback only).
String legacyProfileSecretsVaultKey(String profileId) =>
    'profile_secrets_$profileId';

/// The pre-2221 vault key (migration fallback only).
String legacySubscriptionSecretsVaultKey(String subscriptionId) =>
    'subscription_secrets_$subscriptionId';

/// The vault key a profile's secrets ride under.
String profileSecretsVaultKey(String profileId) =>
    _vaultKeyFor('profile_secrets_', profileId);

/// The vault key the warp profile's secrets ride under.
const warpProfileSecretsVaultKey = 'warp_profile_secrets';

/// The vault key a subscription's secrets ride under.
String subscriptionSecretsVaultKey(String subscriptionId) =>
    _vaultKeyFor('subscription_secrets_', subscriptionId);

/// Build 2221 (rescan 2220 Medium C-M2): tombstone keys
/// at rest. The pre-2221 key embedded the credential
/// itself (a WireGuard secretKey/PSK, an SS
/// method|password, SOCKS user|pass, a uuid) and rode
/// state.json and every backup forever — the deep
/// scrub passed the known keys verbatim. The stored
/// key is now `tk2|protocol|sha256-of-legacy-key|
/// address|port`: stable (the same profile
/// always hashes to the same key, so refresh
/// suppression and dedupe semantics are unchanged),
/// non-reversible, and still carrying the endpoint
/// fields the recycle bin lists. Legacy keys migrate
/// through [migrateTombstoneKey] at every boundary
/// (Subscription.fromJson, the deep scrub, the vault
/// fold) — a legacy key and its migration hash the
/// same, so suppression survives the upgrade.
String hashedTombstoneKey(
  String legacyKey, {
  String protocol = '',
  String address = '',
  int port = 0,
}) => 'tk2|$protocol|${sha256Hex(utf8.encode(legacyKey))}|$address|$port';

/// A stored tombstone key in the 2221 hashed shape.
/// Already-hashed keys pass through; a legacy key's
/// protocol/address/port are read from its tail (the
/// tombstone shape's fixed positions, or the identity
/// shape's) so the bin listing survives migration.
String migrateTombstoneKey(String key) {
  if (key.startsWith('tk2|')) return key;
  final parts = key.split('|');
  var protocol = '';
  var address = '';
  var port = 0;
  if (parts.length >= 10) {
    protocol = parts.first;
    address = parts[parts.length - 8];
    port = int.tryParse(parts[parts.length - 7]) ?? 0;
  } else if (parts.length >= 4) {
    protocol = parts.first;
    address = parts[parts.length - 2];
    port = int.tryParse(parts[parts.length - 1]) ?? 0;
  }
  return hashedTombstoneKey(
    key,
    protocol: protocol,
    address: address,
    port: port,
  );
}

/// Every component a tombstone key carries, for the
/// diagnostic retention (build 2221, C-M2): a legacy
/// key's credential/path/host components must stay
/// scrub-known after the key itself is hashed or
/// purged — the logs written before the migration
/// still name them.
List<String> tombstoneKeyComponents(String key) => [
  key,
  migrateTombstoneKey(key),
  ...key.split('|').where((c) => c.isNotEmpty),
];

/// Build 2221 (rescan 2220 Medium C-M1): a TUIC
/// profile's `method` IS its password (link_parser /
/// clash_import / the sidecar builders). It was
/// scrubbed/vaulted only on a DAMAGED entry; a live or
/// tombstoned TUIC profile rode state.json, backups
/// and logs with the password in plaintext. The
/// protocol read trims and case-folds — a damaged
/// ' tuic ' entry leaked past the exact compare.
/// Shadowsocks' method is a cipher name, never a
/// secret, and is untouched everywhere below.
bool isTuicProfileJson(Map<String, dynamic> json) {
  final protocol = json['protocol'];
  return protocol is String && protocol.trim().toLowerCase() == 'tuic';
}

/// The TUIC method password of a profile JSON map, as
/// a diagnostic-known value (empty for every other
/// protocol — SS method included).
List<String> diagnosticTuicMethod(Map<String, dynamic> json) {
  if (!isTuicProfileJson(json)) return const [];
  final method = json['method'];
  return method is String && method.isNotEmpty ? [method] : const [];
}

/// Build 2208 (rescan LB7-2): the vault key the direct-
/// exit baseline IP rides under. It is the user's own
/// direct-connection address (captured only while the
/// opt-in leakWarnings gate is on) — more sensitive than
/// a profile's vaulted exitIp (scan 43), yet it rode
/// state.json plaintext and every backup export. Now:
/// vault-only, scrubbed from the document and backups,
/// device-local on restore (the wgWstunnelUrl pattern).
/// The capture timestamp stays in the document (it names
/// no address) so freshness survives the rehydrate.
const directExitBaselineVaultKey = 'direct_exit_baseline_ip';

bool _nonEmptyString(Object? v) => v is String && v.isNotEmpty;

/// The secret fields of a profile JSON map, as a vault
/// blob: field → value for every secret field the map
/// carries non-empty. An empty result means the profile
/// has no secrets to vault (its vault key is deleted
/// instead, so a cleared credential can never resurrect).
Map<String, Object?> extractProfileSecrets(Map<String, dynamic> profileJson) {
  final out = <String, Object?>{};
  for (final field in profileSecretFields) {
    final v = profileJson[field];
    if (_nonEmptyString(v)) out[field] = v;
  }
  // Build 2221 (Medium C-M1): the TUIC method password
  // vaults with the rest — live and tombstone alike
  // (the subscription fold calls this per tombstone).
  if (isTuicProfileJson(profileJson) &&
      _nonEmptyString(profileJson['method'])) {
    out['method'] = profileJson['method'];
  }
  return out;
}

/// Build 2221 (Low C2): merge two vault blobs without
/// losing a conflicting value — duplicate damaged
/// entries sharing an id used to overwrite each
/// other's secrets field by field. A conflict keeps
/// BOTH values under a `__dup__` list (preservation
/// is the vault's job; the apply side reads the first
/// scalar it finds, see [_firstScalar]).
Map<String, Object?> mergeDamagedVaultBlobs(
  Map<String, Object?> a,
  Map<String, Object?> b,
) {
  final out = Map<String, Object?>.of(a);
  for (final e in b.entries) {
    final existing = out[e.key];
    if (existing == null || existing == e.value) {
      out[e.key] = e.value;
    } else if (existing is Map && e.value is Map) {
      out[e.key] = mergeDamagedVaultBlobs(
        existing.cast<String, Object?>(),
        (e.value as Map).cast<String, Object?>(),
      );
    } else {
      final prior = existing is Map && existing['__dup__'] is List
          ? (existing['__dup__'] as List)
          : [existing];
      final incoming = e.value is Map && (e.value as Map)['__dup__'] is List
          ? ((e.value as Map)['__dup__'] as List)
          : [e.value];
      out[e.key] = {
        '__dup__': [
          ...prior,
          for (final v in incoming)
            if (!prior.contains(v)) v,
        ],
      };
    }
  }
  return out;
}

/// Build 2222 (rescan 2221 Low C5): merge two
/// tombstone profile-data maps that migrated to the
/// SAME hashed key (a legacy key and its tk2 twin
/// both in one document). Last-wins lost the
/// credential whenever the scrubbed copy came
/// second; a non-empty value always beats an empty
/// one, maps merge recursively, and a genuine
/// conflict keeps the first non-empty value.
Map<String, dynamic> mergeTombstoneProfileData(
  Map<String, dynamic> a,
  Map<String, dynamic> b,
) {
  final out = Map<String, dynamic>.of(a);
  for (final e in b.entries) {
    final existing = out[e.key];
    if (existing is Map && e.value is Map) {
      out[e.key] = mergeTombstoneProfileData(
        existing.cast<String, dynamic>(),
        (e.value as Map).cast<String, dynamic>(),
      );
    } else if (e.key == '__nonMapTombstone__' &&
        _deepNonEmpty(existing) &&
        _deepNonEmpty(e.value) &&
        existing != e.value) {
      // Build 2224 (Low C4): two non-Map twins wrapped
      // by fromJson conflict on this key — first-wins
      // lost one whole; both survive (__dup__).
      out[e.key] = mergeTombstoneEntry(existing, e.value);
    } else if (!_deepNonEmpty(existing) && _deepNonEmpty(e.value)) {
      out[e.key] = e.value;
    } else if (!out.containsKey(e.key)) {
      out[e.key] = e.value;
    }
  }
  return out;
}

/// Build 2223 (rescan 2222 Low C5): the tombstone
/// cap — one number for the delete path and the
/// load trim.
const tombstoneCap = 500;

/// Build 2223 (rescan 2222 Low C4): merge two
/// tombstone ENTRIES of any shape. A legacy twin
/// that is not a Map (a string/list tombstone) and
/// its hashed Map twin used to lose one side whole
/// (deep scrub kept the first non-empty, extract
/// kept the second, fromJson skipped the non-Map).
/// Both sides survive: maps merge, a non-Map rides
/// under __nonMapTombstone__, two distinct non-Maps
/// keep both under __dup__.
Object? mergeTombstoneEntry(Object? a, Object? b, {bool vault = false}) {
  if (a == b) return a;
  // Build 2226 (Medium C3): a scrubbed non-Map twin
  // is now a blank leaf — its __nonMapTombstone__
  // slot must survive the merge (blank, fail-closed)
  // so apply can restore the vaulted original.
  if (a is Map && b is String && b.isEmpty) {
    return {...a.cast<String, dynamic>(), '__nonMapTombstone__': ''};
  }
  if (b is Map && a is String && a.isEmpty) {
    return {...b.cast<String, dynamic>(), '__nonMapTombstone__': ''};
  }
  if (!_deepNonEmpty(a)) return b;
  if (!_deepNonEmpty(b)) return a;
  if (a is Map && b is Map) {
    return vault
        ? mergeDamagedVaultBlobs(
            a.cast<String, Object?>(),
            b.cast<String, Object?>(),
          )
        : mergeTombstoneProfileData(
            a.cast<String, dynamic>(),
            b.cast<String, dynamic>(),
          );
  }
  if (a is Map) {
    return {
      ...a.cast<String, dynamic>(),
      '__nonMapTombstone__': mergeTombstoneEntry(
        a['__nonMapTombstone__'],
        b,
        vault: vault,
      ),
    };
  }
  if (b is Map) {
    return {
      ...b.cast<String, dynamic>(),
      '__nonMapTombstone__': mergeTombstoneEntry(
        a,
        b['__nonMapTombstone__'],
        vault: vault,
      ),
    };
  }
  List<Object?> dupOf(Object? v) =>
      v is Map && v['__dup__'] is List ? (v['__dup__'] as List) : [v];
  final prior = dupOf(a);
  return {
    '__dup__': [
      ...prior,
      for (final v in dupOf(b))
        if (!prior.contains(v)) v,
    ],
  };
}

Object? _firstScalar(Object? v) {
  if (v is Map && v['__dup__'] is List) {
    final list = v['__dup__'] as List;
    return list.isEmpty ? null : _firstScalar(list.first);
  }
  return v;
}

/// Build 2220 (rescan 2219 Medium C-M1): deep scrub of
/// profile/subscription JSON. The known-field scrub
/// blanked only profileSecretFields /
/// subscriptionSecretFields, so a DAMAGED entry (kept
/// and re-emitted across saves since 2219) carrying an
/// unknown or nested secret — authToken,
/// extra.password, headers.Authorization, a string
/// tombstone 'password= x' — rode state.json and every
/// backup verbatim, invisible to the diagnostic scrub.
/// The deep scrub recurses maps/lists: secret-named
/// keys (the diagnostic key test, plus the vaulted
/// field sets) blank at any depth, header containers
/// blank every value, unknown-context strings get
/// their secret assignments / JSON blobs / URL userinfo
/// scrubbed, and a non-Map deletedProfileData tombstone
/// is scrubbed as text. Known schema keys keep their
/// values exactly as before (a profile path carrying
/// ?token= is configuration, not an unknown field);
/// public keys and cert pins are identifiers, not
/// secrets, and stay.
const _knownProfileJsonKeys = <String>{
  'id',
  'name',
  'protocol',
  'address',
  'port',
  'addressMode',
  'uuidOrPassword',
  'method',
  'username',
  'network',
  'headerType',
  'kcpMtu',
  'kcpTti',
  'kcpUplinkCapacity',
  'kcpDownlinkCapacity',
  'tcpHeaderMethod',
  'tcpHeaderHeaders',
  'tcpHeaderResponse',
  'host',
  'path',
  'serviceName',
  'mode',
  'xhttpExtra',
  'wsEarlyData',
  'transportHeaders',
  'security',
  'sni',
  'alpn',
  'fingerprint',
  'cipherSuites',
  'dialMode',
  'verifyPeerCertByName',
  'muxConcurrency',
  'finalMask',
  'publicKey',
  'shortId',
  'spiderX',
  'flow',
  'pqv',
  'aid',
  'scy',
  'grpcAuthority',
  'vlessEncryption',
  'tlsCertPin',
  'sshUser',
  'sshPassword',
  'sshPrivateKey',
  'sshPrivateKeyPassphrase',
  'sshHostKeyPin',
  'xdnsDomain',
  'xdnsResolver',
  'xicmpEnabled',
  'xicmpDgram',
  'wgFallbackEndpoints',
  'quarantineStrikes',
  'quarantineNetwork',
  'quarantineReason',
  'quarantined',
  'localEditsProtected',
  'plugin',
  'secretKey',
  'peerPublicKey',
  'preSharedKey',
  'localAddress',
  'reserved',
  'mtu',
  'keepAlive',
  'wgAllowedIPs',
  'wgDns',
  'wgPreUp',
  'wgPostUp',
  'wgPreDown',
  'wgPostDown',
  'wgExtraKeys',
  'obfs',
  'hyMport',
  'geckoMinPacketSize',
  'geckoMaxPacketSize',
  'obfsPassword',
  'upMbps',
  'downMbps',
  'hyCongestion',
  'muxOverride',
  'echConfigList',
  'awgJc',
  'awgJmin',
  'awgJmax',
  'awgS1',
  'awgS2',
  'awgS3',
  'awgS4',
  'awgH1',
  'awgH2',
  'awgH3',
  'awgH4',
  'awgI1',
  'awgI2',
  'awgI3',
  'awgI4',
  'awgI5',
  'awgJ1',
  'awgJ2',
  'awgJ3',
  'congestionControl',
  'udpRelayMode',
  'zeroRttHandshake',
  'tuicHeartbeat',
  'udpOverStream',
  'disableSni',
  'tuicAllowInsecure',
  'allowInsecure',
  'naiveExtraParams',
  'sudokuOptions',
  'trustTunnelOptions',
  'snellVersion',
  'tailscaleAuthKey',
  'tcpPingMs',
  'lastSpeedBps',
  'lastSpeedUpBps',
  'speedTestedAtMs',
  'dnsPingMs',
  'dnsPingAtMs',
  'tcpPingFailed',
  'afUnfilter',
  'afEch',
  'afFragment',
  'afMixedSni',
  'afTcpNoise',
  'subscriptionId',
  'delayMs',
  'warmDelayMs',
  'delayFailed',
  'delayStage',
  'totalDown',
  'totalUp',
  'statsUpdatedMs',
  'exitIp',
  'exitCountryCode',
  'starred',
  'localName',
};

const _knownSubscriptionJsonKeys = <String>{
  'id',
  'name',
  'url',
  'uploadBytes',
  'downloadBytes',
  'totalBytes',
  'expireEpochSec',
  'lastUpdatedMs',
  'lastAttemptMs',
  'failedAttempts',
  'lastPingMs',
  'bestPingName',
  'bestPingMs',
  'lastPipelineReport',
  'lastImportWarning',
  'allowCleartextConfirmed',
  'allowCleartextFallbackConfirmed',
  'profileCount',
  'autoUpdate',
  'certPin',
  'hwid',
  'fallbackUrl',
  'dns',
  'customHeaders',
  'deletedProfileKeys',
  'purgedProfileKeys',
  'deletedProfileData',
};

const _deepScrubExemptKeys = <String>{
  'publickey',
  'peerpublickey',
  'tlscertpin',
  'sshhostkeypin',
  'certpin',
  'pqv',
  'fingerprint',
  'echconfiglist',
};

String _normDeepKey(String key) =>
    key.toLowerCase().replaceAll(RegExp(r'[_-]'), '');

/// Build 2227 (rescan 2226 Low C-L2): tombstone
/// container keys in case/snake/kebab variants —
/// DeletedProfileData / deleted_profile_data /
/// deleted-profile-keys rode past the exact-name
/// checks in scrub, extract and diagnostic alike,
/// bare leaves and all.
bool _isTombstoneDataKey(String key) =>
    _normDeepKey(key) == 'deletedprofiledata';
bool _isTombstoneKeysKey(String key) =>
    _normDeepKey(key) == 'deletedprofilekeys' ||
    _normDeepKey(key) == 'purgedprofilekeys';

/// Build 2227 (Low C-L5): a JWK map in case
/// variants — {'KTY': …, 'D': …} blanked nothing.
bool _isJwkMap(Map<dynamic, dynamic> value) =>
    value.keys.any((k) => _normDeepKey('$k') == 'kty');

/// The tombstone-data entry of [map] under any
/// case/snake variant spelling, as (key, value).
(String, Object?)? _tombstoneDataEntry(Map<dynamic, dynamic> map) {
  for (final e in map.entries) {
    if (_isTombstoneDataKey('${e.key}')) return ('${e.key}', e.value);
  }
  return null;
}

/// Build 2221 (rescan 2220 Medium C-M3): header
/// containers match by SUFFIX — requestHeaders /
/// extraHeaders / customHeader carried credential
/// values past the exact-name set.
bool _isHeaderContainerKey(String key) {
  final n = _normDeepKey(key);
  // Build 2222 (rescan 2221 Low C3): the container
  // family beyond the bare suffix — headersList /
  // headerList / headerMap / headersMap / headers2 /
  // headerx carried credential values past the
  // exact-suffix test (deep scrub, extract and
  // diagnostic all read this one test).
  // Build 2223 (rescan 2222 Low C3): the container
  // family completes — headersArray / headerCollection
  // / headersEntries / headerDict / headersData /
  // headerValues / headersJson carried credentials
  // past the list/map suffix test.
  // Build 2224 (rescan 2223 Low C3): set/bag/object/
  // record/info/blob/raw/text/string/content/payload/
  // fields/params/props/entry/items/pairs/group/block/
  // container/wrapper/store/cache, DOUBLE suffixes
  // (headersListMap) and digit-then-suffix
  // (header2List) carried credentials past the
  // single-suffix test.
  // Build 2225 (Low C-L3): vault/box/table/row/
  // column/x suffixes (headersVault, headerBox,
  // headersListX) and a bare vault container.
  return _rx(
    r'headers?(?:\d+)?(?:list|map|array|collection|entries|dict|data|values|json|set|bag|object|record|info|blob|raw|text|string|content|payload|fields|params|props|entry|items|pairs|group|block|container|wrapper|store|cache|vault|box|table|row|column|x)*(?:\d+|x)?$|^vault(?:list|map|array|collection|entries|dict|data|values|json|set|bag|object|record|info|blob|raw|text|string|content|payload|fields|params|props|entry|items|pairs|group|block|container|wrapper|store|cache|box|table|row|column|x)*(?:\d+|x)?$',
  ).hasMatch(n);
}

bool _isSensitiveDeepKey(String key, Set<String> secretFields) {
  if (secretFields.contains(key)) return true;
  final n = _normDeepKey(key);
  if (_deepScrubExemptKeys.contains(n)) return false;
  if (secretFields.any((f) => _normDeepKey(f) == n)) return true;
  if (const {
    'url',
    'fallbackurl',
    'hwid',
    'authorization',
    'cookie',
    'setcookie',
  }.contains(n)) {
    return true;
  }
  return _diagnosticSecretKey(key);
}

final _secretAssignmentPattern = RegExp(
  r'\b([A-Za-z0-9_-]*(?:password|passwd|passphrase|passcode|pwd|'
  r'private[_-]?key|api[_-]?key|access[_-]?token|refresh[_-]?token|'
  // Build 2221 (Medium C-M3 + Low C1): credential /
  // cred / login / bearer / basic / signature / seed /
  // otp assignments leaked whole.
  // Build 2222 (Medium C-M1): mnemonic / recovery-
  // backup-seed phrase / preshared / authStr /
  // access-security-backup-recovery-oneTime code.
  // Build 2223 (rescan 2222 Medium C1): the next
  // stem family — mnemonicPhrase/Words, seedWords,
  // recoveryWords, authString, credentials,
  // passWords, secretAnswer, mfaCode,
  // twoFactorCode, verificationCode, resetCode,
  // securityAnswer — on every surface (deep/text/
  // extract/diagnostic, Dart+Kotlin). Longer stems
  // first so the short stem cannot eat a prefix
  // and leave the tail standing.
  r'mnemonic[\s_-]?(?:phrase|words)|seed[\s_-]?words|'
  r'recovery[\s_-]?(?:words|seed)|auth[\s_-]?string|credentials|'
  r'backup[\s_-]?words?|wallet[\s_-]?(?:words|seed)|'
  r'secret[\s_-]?(?:phrase|words|question)|'
  r'security[\s_-]?question|hint[\s_-]?answer|'
  r'question[\s_-]?answer|'
  r'pass[\s_-]?words|secret[\s_-]?answer|mfa(?:[\s_-]?code)?|'
  r'two[\s_-]?factor(?:[\s_-]?code)?|2fa(?:[\s_-]?code)?|verification(?:[\s_-]?code)?|'
  r'reset[\s_-]?code|security[\s_-]?answer|'
  r'mnemonic|recovery[\s_-]?phrase|backup[\s_-]?phrase|'
  r'seed[\s_-]?phrase|pre[\s_-]?shared|auth[\s_-]?str|'
  r'access[\s_-]?code|security[\s_-]?code|backup[\s_-]?code|'
  r'recovery[\s_-]?code|one[\s_-]?time[\s_-]?code|'
  r'authenticator(?:[\s_-]?code)?|sms[\s_-]?code|email[\s_-]?code|confirmation[\s_-]?code|confirm[\s_-]?code|activation[\s_-]?code|invite[\s_-]?code|jwt|csrf|xsrf|keystore|challenge[\s_-]?answer|recovery[\s_-]?answer|backup[\s_-]?answer|memorable[\s_-]?words?|passkeys?|one[\s_-]?time(?:[\s_-]?code)?|mac[\s_-]?addr(?:ess)?|hardware[\s_-]?id|advertising[\s_-]?(?:id|identifier)|gaid|idfa|idfv|device[\s_-]?name|serial[\s_-]?number|device[\s_-]?serial|android[\s_-]?serial|imsi|iccid|bluetooth[\s_-]?mac|wifi[\s_-]?mac|ethernet[\s_-]?mac|installation[\s_-]?id|instance[\s_-]?id|vendor[\s_-]?id|identifier[\s_-]?for[\s_-]?vendor|device[\s_-]?id|android[\s_-]?id|imei|serial|mac[\s_-]?address|bssid|ssid|private[\s_-]?exponent|proxy[\s_-]?authorization|jwk|'
  r'credential|cred|login|bearer|basic|signature|seed|otp|'
  r'token|secret|session|auth|cookie|username|user|uuid|pin|psk|'
  r'pass|key)[A-Za-z0-9_-]*\s*[:=：]\s*)'
  '("[^"\\n]*"|\'[^\'\\n]*\'|[^\\s,;}\\]]+)',
  caseSensitive: false,
);

/// Secret assignments inside an unknown-context string
/// (build 2220, C-M1): key=value / key: value shapes,
/// Authorization/Cookie header lines, bearer/basic
/// credentials, URL userinfo, and a JSON blob scrubbed
/// recursively. Prose without an assignment survives.
String _scrubUnknownText(String text) {
  final trimmed = text.trim();
  if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
    try {
      final decoded = jsonDecode(trimmed);
      return jsonEncode(
        _deepScrub(
          decoded,
          secretFields: profileSecretFields,
          unknownContext: true,
        ),
      );
    } catch (_) {
      // Not JSON after all — fall through to text rules.
    }
  }
  // Build 2221 (Medium C-M3): unknown-context text
  // scrubs through the full diagnostic scrubber — the
  // hand pattern set here missed the indexed
  // (password[0]=), dotted (password.value=), quoted
  // and keyword-then (token hunter) shapes the
  // diagnostic patterns already close. Known-schema
  // strings never reach this (unknown context only),
  // and plain prose without a credential shape or a
  // host/token shape survives it.
  return scrubDiagnosticText(text);
}

/// The secret values an unknown-context string carries
/// (build 2221, Medium C-M3): assignment tails plus
/// the indexed/dotted/quoted/keyword-then shapes, so
/// diagnosticDamagedSecrets knows what the scrub
/// above removed.
List<String> _unknownTextSecretTails(String text) {
  // Build 2225 (Medium C3): tails scan the capped
  // text — a 50k token in a damaged note froze the
  // diagnostic collection the same way.
  text = _capLongRuns(text);
  final out = <String>{..._assignmentTails(text)};
  const keyword =
      r'(?:password|passwd|passphrase|passcode|pwd|'
      // Build 2222 (Medium C-M1 + Low C1/C2): the
      // recovery/backup stems join the tail scan,
      // digit-suffixed keys (password2) and the
      // wrapper/separator residuals below mirror
      // the diagnostic scrubber.
      // Build 2223 (Medium C1 + Low C1): new stems
      // (see _secretAssignmentPattern) and the
      // digit tail password_2 / token-2-value.
      r'mnemonic[\s_-]?(?:phrase|words)|seed[\s_-]?words|'
      r'recovery[\s_-]?(?:words|seed)|auth[\s_-]?string|credentials|'
      r'backup[\s_-]?words?|wallet[\s_-]?(?:words|seed)|'
      r'secret[\s_-]?(?:phrase|words|question)|'
      r'security[\s_-]?question|hint[\s_-]?answer|'
      r'question[\s_-]?answer|'
      // passWords camel rides its own case-sensitive
      // pattern below — case-insensitive pass+words
      // also matches the prose plural 'passwords'.
      r'pass[_-]words|secret[\s_-]?answer|mfa(?:[\s_-]?code)?|'
      r'two[\s_-]?factor(?:[\s_-]?code)?|2fa(?:[\s_-]?code)?|verification(?:[\s_-]?code)?|'
      r'reset[\s_-]?code|security[\s_-]?answer|'
      r'mnemonic|recovery[\s_-]?phrase|backup[\s_-]?phrase|'
      r'seed[\s_-]?phrase|pre[\s_-]?shared|auth[\s_-]?str|'
      r'access[\s_-]?code|security[\s_-]?code|backup[\s_-]?code|'
      r'recovery[\s_-]?code|one[\s_-]?time[\s_-]?code|'
      r'authenticator(?:[\s_-]?code)?|sms[\s_-]?code|email[\s_-]?code|confirmation[\s_-]?code|confirm[\s_-]?code|activation[\s_-]?code|invite[\s_-]?code|jwt|csrf|xsrf|keystore|challenge[\s_-]?answer|recovery[\s_-]?answer|backup[\s_-]?answer|memorable[\s_-]?words?|passkeys?|one[\s_-]?time|mac[\s_-]?addr(?:ess)?|hardware[\s_-]?id|advertising[\s_-]?(?:id|identifier)|gaid|idfa|idfv|device[\s_-]?name|serial[\s_-]?number|device[\s_-]?serial|android[\s_-]?serial|imsi|iccid|bluetooth[\s_-]?mac|wifi[\s_-]?mac|ethernet[\s_-]?mac|installation[\s_-]?id|instance[\s_-]?id|vendor[\s_-]?id|identifier[\s_-]?for[\s_-]?vendor|device[\s_-]?id|android[\s_-]?id|imei|serial|mac[\s_-]?address|bssid|ssid|private[\s_-]?exponent|proxy[\s_-]?authorization|jwk|'
      r'credential|cred|login|bearer|basic|signature|seed|otp|'
      r'token|secret|session|proxy[\s_-]?authorization|authorization|auth|cookie|username|user|uuid|pin|'
      r'psk|pass|key)(?:[_./-]{0,2}\d+)?'
      // Build 2226 (Low C-L4): dot tails in the tail
      // scan too — cookie..2 / token.. values.
      r'(?:[_./-]{1,2}(?:phrase|words?|answer|question)|[_./-]{0,2}(?:id|hash|code|value|material|text|string|data|info|content|raw|blob|field|entry|item|list|array))*(?:[_./-]{0,2}\d+)?(?:(?:\s*\.)+\d*)*';
  const index =
      r'(?:\s*\[[^\]]*\]|\s*\.{1,2}\s*(?:value|id|hash|code|material|text|string|data|info|content|raw|blob|field|entry|item|list|array))*';
  const quote =
      "['"
      '"'
      r'`*_<>]?';
  for (final m in _rx(
    '$quote$keyword$index$quote'
    r'\s*[:=：]\s*'
    '$quote'
    r'([^\s,;}\]]+)',
    caseSensitive: false,
  ).allMatches(text)) {
    out.add(m[1]!);
  }
  const prose =
      'is|the|a|an|not|missing|empty|none|failed|error|required|'
      'invalid|expired|mismatch|check|verification|authentication|'
      'connected|disconnected|reset|recovery|change|changed|update|'
      'updated|field|input|prompt|dialog|screen|page|settings|setup|'
      'config|info|information|details|mode|type|token|password|'
      'secret|auth|key|user|username|session|cookie|pin|uuid|pass|'
      'psk|bearer|basic|credential|login|otp|seed|signature|value|values|'
      'mnemonic|phrase|preshared|authstr|accesscode|securitycode|'
      'backupcode|recoverycode|onetimecode|seedphrase|recoveryphrase|number|app|'
      'authenticator|smscode|emailcode|confirmationcode|confirmcode|activationcode|invitecode|jwt|csrf|xsrf|keystore|challengeanswer|recoveryanswer|backupanswer|memorableword|passkey|passkeys|onetime|deviceid|androidid|imei|serial|macaddress|ssid|bssid|privateexponent|proxyauthorization|jwk|macaddr|hardwareid|advertisingid|gaid|idfa|idfv|devicename|serialnumber|imsi|iccid|'
      'backupphrase|mnemonicphrase|mnemonicwords|seedwords|'
      'recoverywords|authstring|credentials|passwords|secretanswer|'
      'mfacode|twofactorcode|verificationcode|resetcode|'
      'securityanswer|words|answer|backupwords|backupword|walletwords|walletseed|secretphrase|secretwords|secretquestion|securityquestion|hintanswer|questionanswer|mfa|twofactor|verification|question|hint|wallet|enabled|disabled';
  for (final m in _rx(
    '$quote$keyword$index$quote'
    // Build 2223 (Low C2): token~x / token+x /
    // token%x / token&x / token^x / token$x /
    // token!x / token?x separators.
    r'(?:\s*[,;/|#@~+%&^$!?\\·・−<>*`•¶§→⇒]\s*|\s*->\s*|\s*(?:::|=>|:=)\s*|\s*[-—–‐‑‒―]\s*|\.\s+|\s*：\s*|'
    r'\s*[\(\[{"'
    "'"
    r']\s*|\s+(?:is\s+)?)'
    '(?!($prose)\\b)$quote'
    r'([A-Za-z0-9._~+/=-]+)',
    caseSensitive: false,
  ).allMatches(text)) {
    out.add(m[2]!);
  }
  // Build 2223 (rescan 2222 Medium C2): a multi-word
  // mnemonic value is MANY words — every word of the
  // rest of the line is a diagnostic-known tail, not
  // only the first (the scrub below redacts the whole
  // rest; the tails must know what it removed).
  for (final m in _rx(
    // Build 2224 (Medium C): the multi-word family
    // completes — secretAnswer/securityAnswer/
    // credentials/mnemonicPhraseValue/seedPhraseValue/
    // bare seed/walletSeed/recoverySeed/
    // mnemonicWordsList/seedWordsArray/
    // recoveryPhraseText/backupWords/walletWords/
    // secretPhrase/Words redact the WHOLE line.
    r'\b[A-Za-z0-9_-]{0,64}?(?:mnemonic(?:[\s_-]?(?:phrase|words))?|seed(?:[\s_-]?(?:phrase|words))?|recovery[\s_-]?(?:phrase|words|seed|answer)|backup[\s_-]?(?:phrase|words?|answer)|wallet[\s_-]?(?:words|seed)|secret[\s_-]?(?:phrase|words|answer)|security[\s_-]?answer|challenge[\s_-]?answer|memorable[\s_-]?words?|credentials?)(?:[_./-]?\d+|[_./-]?(?:value|text|list|array|string|data|info|content|raw|blob|field|entry|item))*\s*(?:[:=：]|[-—–]|\s+(?:is\s+)?)\s*'
    r'(?!required\b|missing\b|empty\b|none\b|failed\b|error\b|'
    r'invalid\b|expired\b|field\b|input\b|prompt\b|dialog\b|'
    r'screen\b|page\b|settings\b|setup\b|check\b|verification\b|'
    r'reset\b|recovery\b|change\b|update\b|phrase\b|words\b)'
    r'([^\n}\]]+)',
    caseSensitive: false,
  ).allMatches(text)) {
    for (final word in m[1]!.split(_rx(r'[^A-Za-z0-9._~+/=-]+'))) {
      if (word.isNotEmpty) out.add(word);
    }
  }
  // Build 2224 (Medium C): passWords tails know
  // every word of the line (case-sensitive stem).
  for (final m in _rx(
    r'\b[A-Za-z0-9_-]{0,64}?passWords(?:[_./-]?\d+|[_./-]?(?:[Vv]alue|[Tt]ext|[Ll]ist|[Aa]rray|[Ss]tring|[Dd]ata|[Ii]nfo|[Cc]ontent|[Rr]aw|[Bb]lob|[Ff]ield|[Ee]ntry|[Ii]tem))*\s*(?:[:=：]|[-—–]|\s+(?:is\s+)?)\s*'
    r'(?!required\b|missing\b|empty\b|none\b|failed\b|error\b|'
    r'invalid\b|expired\b|field\b|input\b|prompt\b|dialog\b|'
    r'screen\b|page\b|settings\b|setup\b|check\b|reset\b|'
    r'recovery\b|change\b|update\b|is\b|the\b)'
    r'([^\n}\]]+)',
  ).allMatches(text)) {
    for (final word in m[1]!.split(_rx(r'[^A-Za-z0-9._~+/=-]+'))) {
      if (word.isNotEmpty) out.add(word);
    }
  }
  // Build 2225 (Low C-L8): destination-keyword
  // tails — the scrub redacts the label after
  // resolver/nameserver/hostname/fqdn/node/
  // exitNode/bootstrap/remoteDns/localDns/
  // dnsServer; the tails must know it too.
  for (final m in _rx(
    r'\b(?:resolver|nameserver|hostname|fqdn|exit[-_]?node|node|bootstrap|remote[-_]?dns|local[-_]?dns|dns[-_]?server)'
    r'(?:\s*(?:=+\s*>\s*|:=\s*|[:=：]\s*|->\s*|→\s*|[-—–]\s*|[/|#@~+%&^$!?]\s*)|\s+)'
    '(?:[\'"`(\\[]\\s*)?'
    r'(?!(?:is|the|a|an|not|no|error|failed|failure|unreachable|timeout|timed|refused|closed|reset|down|up|ok|ready|started|stopped|changed|unknown|missing|empty|none|invalid|check|verification|authentication|tunnel|internet|network|proxy|direct|local|connection|code|settings|config|resolution|lookup|query|leak|over|connected|disconnected|online|offline)\b)'
    r'([a-zA-Z][a-zA-Z0-9_-]*)',
    caseSensitive: false,
  ).allMatches(text)) {
    out.add(m[1]!);
  }
  // Build 2225 (Low C-L3): container tails —
  // headersBox: x / vault[Authorization] x /
  // headersVault hunter values are known tails.
  for (final m in _rx(
    r'\b[A-Za-z0-9_-]{0,64}?(?:headers?|vault|box|table|row|column)'
    r'(?:List|Map|Array|Collection|Entries|Dict|Data|Values|Json|Set|Bag|Object|Record|Info|Blob|Raw|Text|String|Content|Payload|Fields|Params|Props|Entry|Items|Pairs|Group|Block|Container|Wrapper|Store|Cache|Vault|Box|Table|Row|Column|X|\d+)*'
    '(?:\\[\\s*[\'"]?(?:proxy[-_]?authorization|authorization|set-cookie|cookie)[\'"]?\\s*\\]?|\\.\\s*[\'"]?(?:proxy[-_]?authorization|authorization|set-cookie|cookie)[\'"]?)?'
    r'(?:\s*[:=：]\s*|\s+)'
    r'(?!(?:required|missing|empty|none|failed|error|invalid|expired|is|the|a|an|not|check|verification|authentication|connected|disconnected|reset|recovery|change|update|field|input|prompt|dialog|screen|page|settings|setup|config|info|details|mode|type|enabled|disabled|header|headers|authorization|cookie)\b)'
    // Build 2227 (Low C-L7): every word of the
    // headers line is a known tail — repeated
    // entries (headers: [a, b], name/value pairs)
    // left the later values unknown.
    r'([^\n]+)',
    caseSensitive: false,
  ).allMatches(text)) {
    for (final word in m[1]!.split(_rx(r'[^A-Za-z0-9._~+/=-]+'))) {
      if (word.isNotEmpty) out.add(word);
    }
  }
  // Build 2226 (Low C-L5/L7): bare-arrow labels and
  // every word of a cookie/auth keyword-then line
  // are diagnostic-known tails.
  for (final m in _rx(
    r'(?:->+|=>+|→|⇒|⟶|⟹|⟼|➜|➔|➙|➡|⮕|↦|⇨|⇾|⤇|—>|–>)\s*'
    r'(?!(?:is|the|a|an|not|no|error|failed|failure|unreachable|timeout|refused|closed|reset|down|up|ok|ready|unknown|missing|empty|none|invalid|check|tunnel|internet|network|proxy|direct|local|connection|code|settings|config|connected|disconnected|online|offline)\b)'
    r'([a-zA-Z][a-zA-Z0-9_-]*)',
    caseSensitive: false,
  ).allMatches(text)) {
    out.add(m[1]!);
  }
  for (final m in _rx(
    r'\b[A-Za-z0-9_-]{0,64}?(?:proxy[-_]?authorization|authorization|set-cookie|cookie)[A-Za-z0-9_-]{0,32}?(?:[_./-]{0,2}\d+|[_./-]{0,2}(?:value|text|string|data|info|content|raw|blob|field|entry|item|list|array|id|hash|code|material))*(?:(?:\s*\.)+\d*)*s?\s+(?:is\s+)?'
    r'(?!(?:is|the|a|an|not|missing|empty|none|failed|error|required|invalid|expired|check|verification|authentication|header|headers|connected|disconnected|reset|recovery|change|update|field|input|prompt|dialog|screen|page|settings|setup|config|info|details|mode|type|enabled|disabled)\b)'
    r'([^\n}\]]+)',
    caseSensitive: false,
  ).allMatches(text)) {
    for (final word in m[1]!.split(_rx(r'[^A-Za-z0-9._~+/=-]+'))) {
      if (word.isNotEmpty) out.add(word);
    }
  }
  return out.where((t) => t.isNotEmpty).toList();
}

List<String> _assignmentTails(String text) => [
  for (final m in _secretAssignmentPattern.allMatches(text))
    (m[2] ?? '').replaceAll(RegExp('^["\']|["\']\$'), ''),
];

Object? _blankDeep(Object? value) {
  if (value is Map) {
    return {for (final e in value.entries) '${e.key}': _blankDeep(e.value)};
  }
  if (value is List) return [for (final v in value) _blankDeep(v)];
  if (value == null || value is bool) return value;
  return '';
}

/// A non-Map deletedProfileData tombstone (build 2220,
/// C-M1): scrubbed as diagnostic text — it rode
/// state.json/backups verbatim before.
Object? _scrubTombstone(Object? value) {
  // Build 2226 (rescan 2225 Medium C3): a BARE
  // tombstone leaf — deletedProfileData as a bare
  // string, a list, a nested list/map, or a map
  // entry holding a string/list — scrubbed
  // VERBATIM: diagnostic text rules only redact
  // keyword/host/token shapes, so 'hunter2226'
  // rode state.json and every backup whole.
  // Fail closed: every bare leaf blanks (shape
  // kept); extract/vault preserves the original
  // whole, so Restore loses nothing.
  return _blankDeep(value);
}

Object? _deepScrub(
  Object? value, {
  required Set<String> secretFields,
  Set<String> knownKeys = const {},
  bool unknownContext = false,
  bool tombstoneBareBlank = false,
}) {
  if (value is Map) {
    final out = <String, dynamic>{};
    for (final e in value.entries) {
      final key = '${e.key}';
      final v = e.value;
      if (_isTombstoneKeysKey(key) && v is List) {
        // Build 2221 (Medium C-M2): tombstone keys hash
        // at rest/export — a legacy key embedded the
        // credential and rode every backup verbatim.
        out[key] = [
          for (final k in v) k is String ? migrateTombstoneKey(k) : k,
        ];
      } else if (_isTombstoneDataKey(key) && v is Map) {
        // Build 2222 (Low C5): legacy + hashed twins
        // merge instead of last-wins.
        final mergedData = <String, dynamic>{};
        for (final t in v.entries) {
          final mk = migrateTombstoneKey('${t.key}');
          final scrubbed = t.value is Map
              ? scrubProfileJson(
                  (t.value as Map).cast<String, dynamic>(),
                  tombstone: true,
                )
              : _scrubTombstone(t.value);
          final prior = mergedData[mk];
          // Build 2223 (Low C4): non-Map twins merge
          // too — neither side is dropped.
          mergedData[mk] = prior == null
              ? scrubbed
              : mergeTombstoneEntry(prior, scrubbed);
        }
        out[key] = mergedData;
      } else if (_isTombstoneDataKey(key)) {
        out[key] = _scrubTombstone(v);
      } else if (_normDeepKey(key) == 'd' && _isJwkMap(value)) {
        // Build 2225 (Low C-L6): JWK private exponent.
        out[key] = _blankDeep(v);
      } else if (_isHeaderContainerKey(key)) {
        out[key] = _blankDeep(v);
      } else if (_isSensitiveDeepKey(key, secretFields)) {
        // A known vaulted field blanks to '' exactly as
        // before; an unknown sensitive field keeps its
        // shape with every leaf blanked.
        out[key] = secretFields.contains(key) ? '' : _blankDeep(v);
      } else {
        out[key] = _deepScrub(
          v,
          secretFields: secretFields,
          unknownContext: unknownContext || !knownKeys.contains(key),
          tombstoneBareBlank: tombstoneBareBlank,
        );
      }
    }
    return out;
  }
  if (value is List) {
    return [
      for (final v in value)
        _deepScrub(
          v,
          secretFields: secretFields,
          unknownContext: unknownContext,
          tombstoneBareBlank: tombstoneBareBlank,
        ),
    ];
  }
  if (unknownContext && tombstoneBareBlank) {
    // Medium C3: an unknown bare leaf inside a
    // tombstone profile blanks — it is not a known
    // profile field, so nothing legitimate rides it.
    if (value == null || value is bool) return value;
    return '';
  }
  if (value is String && unknownContext) return _scrubUnknownText(value);
  return value;
}

Object? _deepCopyJson(Object? value) {
  if (value is Map) {
    return {for (final e in value.entries) '${e.key}': _deepCopyJson(e.value)};
  }
  if (value is List) return [for (final v in value) _deepCopyJson(v)];
  return value;
}

bool _deepNonEmpty(Object? value) {
  if (value is String) return value.isNotEmpty;
  if (value is Map) return value.values.any(_deepNonEmpty);
  if (value is List) return value.any(_deepNonEmpty);
  return value != null && value is! bool;
}

/// The deep secret leaves of a damaged entry (build
/// 2220, C-M1 + Low C1): what the deep scrub blanks,
/// extracted first so vaulting preserves it instead of
/// the scrub destroying it. Structure mirrors the
/// entry; null when nothing secret rides.
Object? _extractDeepSecrets(
  Object? value, {
  required Set<String> secretFields,
  Set<String> knownKeys = const {},
  bool unknownContext = false,
  bool tombstoneBareBlank = false,
}) {
  if (value is Map) {
    final out = <String, Object?>{};
    for (final e in value.entries) {
      final key = '${e.key}';
      final v = e.value;
      if (_isTombstoneDataKey(key) && v is Map) {
        final folded = <String, Object?>{};
        for (final t in v.entries) {
          // Build 2221 (Medium C-M2): the folded key is
          // the hashed shape the scrubbed document
          // carries, so apply-back finds its entry.
          final foldedKey = migrateTombstoneKey('${t.key}');
          final got = t.value is Map
              ? _extractDeepSecrets(
                  t.value,
                  secretFields: profileSecretFields,
                  knownKeys: _knownProfileJsonKeys,
                  tombstoneBareBlank: true,
                )
              : (_deepNonEmpty(t.value) ? _deepCopyJson(t.value) : null);
          if (got != null) {
            // Build 2222 (Low C5): fold BOTH twins —
            // the vault merge keeps conflicting
            // values instead of last-wins.
            // Build 2223 (Low C4): a non-Map twin
            // folds too, preserved under its key.
            final prior = folded[foldedKey];
            folded[foldedKey] = prior == null
                ? got
                : mergeTombstoneEntry(prior, got, vault: true);
          }
        }
        if (folded.isNotEmpty) out[key] = folded;
      } else if (_normDeepKey(key) == 'd' && _isJwkMap(value)) {
        if (_deepNonEmpty(v)) out[key] = _deepCopyJson(v);
      } else if (_isTombstoneDataKey(key)) {
        // Build 2225 (Low C-L7): a TOP-LEVEL non-Map
        // tombstone (string/list/number) — the scrub
        // redacts it, so extract must preserve it or
        // vaulting loses what the scrub removed.
        if (_deepNonEmpty(v)) out[key] = _deepCopyJson(v);
      } else if (_isHeaderContainerKey(key) ||
          _isSensitiveDeepKey(key, secretFields)) {
        if (_deepNonEmpty(v)) out[key] = _deepCopyJson(v);
      } else {
        final got = _extractDeepSecrets(
          v,
          secretFields: secretFields,
          unknownContext: unknownContext || !knownKeys.contains(key),
          tombstoneBareBlank: tombstoneBareBlank,
        );
        if (got != null) out[key] = got;
      }
    }
    return out.isEmpty ? null : out;
  }
  if (value is List) {
    final out = <Object?>[];
    for (final v in value) {
      final got = _extractDeepSecrets(
        v,
        secretFields: secretFields,
        unknownContext: unknownContext,
        tombstoneBareBlank: tombstoneBareBlank,
      );
      if (got != null) out.add(got);
    }
    return out.isEmpty ? null : out;
  }
  if (unknownContext && tombstoneBareBlank && _deepNonEmpty(value)) {
    // Medium C3: the scrub blanks this bare leaf,
    // so the vault preserves it whole.
    return _deepCopyJson(value);
  }
  if (value is String &&
      unknownContext &&
      value.isNotEmpty &&
      _scrubUnknownText(value) != value) {
    return value;
  }
  return null;
}

void _collectLeafStrings(Object? value, Set<String> out) {
  if (value is Map) {
    for (final v in value.values) {
      _collectLeafStrings(v, out);
    }
  } else if (value is List) {
    for (final v in value) {
      _collectLeafStrings(v, out);
    }
  } else if (value is String && value.isNotEmpty) {
    out.add(value);
    out.addAll(_unknownTextSecretTails(value));
  } else if (value is num) {
    out.add('$value');
  }
}

void _collectDeepDiagnosticSecrets(
  Object? value, {
  required Set<String> secretFields,
  Set<String> knownKeys = const {},
  bool unknownContext = false,
  bool tombstoneBareBlank = false,
  required Set<String> out,
}) {
  if (value is Map) {
    for (final e in value.entries) {
      final key = '${e.key}';
      final v = e.value;
      if (profileIdentifierFields.contains(key) ||
          key == 'name' ||
          key == 'address' ||
          key == 'certPin' ||
          key == 'dns') {
        if (v is String && v.isNotEmpty) out.add(v);
        if (v is num) out.add('$v');
      }
      if (_isTombstoneKeysKey(key) && v is List) {
        // Build 2221 (Medium C-M2): a legacy tombstone
        // key's components stay scrub-known.
        for (final k in v) {
          if (k is String) out.addAll(tombstoneKeyComponents(k));
        }
      } else if (_isTombstoneDataKey(key) && v is Map) {
        for (final t in v.entries) {
          out.addAll(tombstoneKeyComponents('${t.key}'));
          if (t.value is Map) {
            _collectDeepDiagnosticSecrets(
              t.value,
              secretFields: profileSecretFields,
              knownKeys: _knownProfileJsonKeys,
              tombstoneBareBlank: true,
              out: out,
            );
          } else {
            _collectLeafStrings(t.value, out);
          }
        }
      } else if (_normDeepKey(key) == 'd' && _isJwkMap(value)) {
        _collectLeafStrings(v, out);
      } else if (_isTombstoneDataKey(key)) {
        // Build 2225 (Low C-L7): top-level non-Map
        // tombstone leaves are diagnostic-known too.
        _collectLeafStrings(v, out);
      } else if (_isHeaderContainerKey(key)) {
        if (v is Map) {
          for (final h in v.entries) {
            out.add('${h.key}');
            _collectLeafStrings(h.value, out);
          }
        } else {
          _collectLeafStrings(v, out);
        }
      } else if (_isSensitiveDeepKey(key, secretFields)) {
        _collectLeafStrings(v, out);
        out.addAll(diagnosticSecretValues(v));
      } else {
        _collectDeepDiagnosticSecrets(
          v,
          secretFields: secretFields,
          unknownContext: unknownContext || !knownKeys.contains(key),
          tombstoneBareBlank: tombstoneBareBlank,
          out: out,
        );
      }
    }
  } else if (value is List) {
    for (final v in value) {
      _collectDeepDiagnosticSecrets(
        v,
        secretFields: secretFields,
        unknownContext: unknownContext,
        tombstoneBareBlank: tombstoneBareBlank,
        out: out,
      );
    }
  } else if (unknownContext && tombstoneBareBlank) {
    // Medium C3: bare tombstone leaves are
    // diagnostic-known whole.
    _collectLeafStrings(value, out);
  } else if (value is String && unknownContext) {
    // Build 2221 (Medium C-M3): indexed/dotted/quoted/
    // keyword-then tails join the assignment tails.
    out.addAll(_unknownTextSecretTails(value));
    final trimmed = value.trim();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        _collectDeepDiagnosticSecrets(
          jsonDecode(trimmed),
          secretFields: secretFields,
          unknownContext: true,
          out: out,
        );
      } catch (_) {
        // Not JSON — the assignment tails already rode.
      }
    }
  }
}

/// Build 2220 (Medium C-M1): every identifier and
/// secret a damaged entry carries — name/address/id,
/// known secret fields, unknown/nested secret leaves,
/// header names+values, tombstone text — for
/// diagnosticKnownSecrets. Before, damaged entries
/// were invisible to the diagnostic scrub entirely.
List<String> diagnosticDamagedSecrets(
  Map<String, dynamic> entry, {
  bool subscription = false,
}) {
  final out = <String>{};
  _collectDeepDiagnosticSecrets(
    entry,
    secretFields: subscription ? subscriptionSecretFields : profileSecretFields,
    knownKeys: subscription
        ? _knownSubscriptionJsonKeys
        : _knownProfileJsonKeys,
    out: out,
  );
  if (!subscription) {
    out.addAll(diagnosticProfileIdentifiers(entry));
    // Build 2221 (Medium C-M1): a TUIC entry's method
    // is its password — trimmed/case-folded protocol
    // read (' tuic ' leaked past the exact compare).
    out.addAll(diagnosticTuicMethod(entry));
  }
  return out.where((v) => v.isNotEmpty).toList();
}

/// Build 2220 (Medium C-M1 + Low C1): a damaged
/// profile entry's vault blob — the known secret
/// fields plus every deep/unknown secret the deep
/// scrub would blank, so vaulting preserves what the
/// scrub removes (a TUIC method password included).
Map<String, Object?> extractDamagedProfileSecrets(Map<String, dynamic> entry) {
  final blob = extractProfileSecrets(entry);
  final deep = _extractDeepSecrets(
    entry,
    secretFields: profileSecretFields,
    knownKeys: _knownProfileJsonKeys,
  );
  final merged = <String, Object?>{
    if (deep is Map) ...deep.cast<String, Object?>(),
  };
  // Build 2221 (Medium C-M1): trimmed protocol read.
  if (isTuicProfileJson(entry) && _nonEmptyString(entry['method'])) {
    merged['method'] = entry['method'];
  }
  if (merged.isNotEmpty) blob['damagedDeep'] = merged;
  return blob;
}

/// Build 2220 (Medium C-M1 + Low C1): the subscription
/// twin — url/fallback/hwid/headers/tombstone secrets,
/// known and deep alike.
Map<String, Object?> extractDamagedSubscriptionSecrets(
  Map<String, dynamic> entry,
) {
  final blob = extractSubscriptionSecrets(entry);
  final deep = _extractDeepSecrets(
    entry,
    secretFields: subscriptionSecretFields,
    knownKeys: _knownSubscriptionJsonKeys,
  );
  if (deep != null) blob['damagedDeep'] = deep;
  return blob;
}

/// A copy of a profile JSON map with every secret field
/// blanked (build 2159, S-1). Pure, like
/// [scrubSettingsSecrets]: the persisted and exported
/// shapes are unit-testable without a platform channel.
Map<String, dynamic> scrubProfileJson(
  Map<String, dynamic> profileJson, {
  bool tombstone = false,
}) {
  // Build 2220 (Medium C-M1): deep — unknown/nested
  // secret fields blank too, not only the known set.
  final out = _deepScrub(
    profileJson,
    secretFields: profileSecretFields,
    knownKeys: _knownProfileJsonKeys,
    tombstoneBareBlank: tombstone,
  ) as Map<String, dynamic>;
  // Build 2221 (Medium C-M1): a TUIC profile's method
  // is its password — blanked live and tombstoned
  // (the tombstone scrub recurses through here).
  // Shadowsocks' method (a cipher name) stays.
  if (isTuicProfileJson(profileJson) && out.containsKey('method')) {
    out['method'] = '';
  }
  return out;
}

/// Build 2220 (Medium C-M1): a damaged profile entry
/// re-emitted into state.json / a backup — deep-scrubbed
/// like [scrubProfileJson], plus a TUIC entry's method
/// (its password) blanked.
Map<String, dynamic> scrubDamagedProfileJson(Map<String, dynamic> entry) =>
    // Build 2221 (Medium C-M1): scrubProfileJson itself
    // blanks a TUIC method now (trimmed protocol read).
    scrubProfileJson(entry);

/// A copy of a profile JSON map with the vault blob's
/// values filled in — only into fields the map carries
/// empty (a non-empty document value wins; see the file
/// header). The exact inverse of [scrubProfileJson] for a
/// scrubbed map.
Map<String, dynamic> applyProfileSecrets(
  Map<String, dynamic> profileJson,
  Map<String, Object?> secrets,
) {
  final out = Map<String, dynamic>.of(profileJson);
  // Build 2221 (Low C6): damagedDeep is no longer
  // write-only — the deep blob's known fields apply
  // back into empty slots exactly like the top-level
  // blob (a damaged entry that later decodes, or a
  // tombstone restore, recovers its credentials).
  // Unknown deep fields stay vault-only: they have no
  // model slot to land in, and the blob remains the
  // documented recoverable copy.
  final deep = secrets['damagedDeep'];
  final deepMap = deep is Map ? deep.cast<String, Object?>() : const {};
  for (final field in profileSecretFields) {
    final v = _firstScalar(secrets[field] ?? deepMap[field]);
    if (_nonEmptyString(v) && !_nonEmptyString(out[field])) {
      out[field] = v;
    }
  }
  // Medium C3: a damaged profile's top-level
  // non-Map tombstone restores from damagedDeep.
  final deepTomb = _tombstoneDataEntry(deepMap);
  final outTomb = _tombstoneDataEntry(out);
  if (deepTomb != null && !_deepNonEmpty(outTomb?.$2)) {
    out[outTomb?.$1 ?? deepTomb.$1] = _deepCopyJson(deepTomb.$2);
  }
  // Build 2221 (Medium C-M1): the TUIC method
  // password fills back (SS method never touched).
  if (isTuicProfileJson(out)) {
    final v = _firstScalar(secrets['method'] ?? deepMap['method']);
    if (_nonEmptyString(v) && !_nonEmptyString(out['method'])) {
      out['method'] = v;
    }
  }
  return out;
}

/// The secret fields of a warp profile JSON map, as a
/// vault blob. Empty by construction today — see
/// [warpProfileSecretFields].
Map<String, Object?> extractWarpProfileSecrets(Map<String, dynamic> warpJson) {
  final out = <String, Object?>{};
  for (final field in warpProfileSecretFields) {
    final v = warpJson[field];
    if (_nonEmptyString(v)) out[field] = v;
  }
  return out;
}

/// A copy of a warp profile JSON map with every secret
/// field blanked (build 2159, S-1).
Map<String, dynamic> scrubWarpProfileJson(Map<String, dynamic> warpJson) {
  final out = Map<String, dynamic>.of(warpJson);
  for (final field in warpProfileSecretFields) {
    if (out.containsKey(field)) out[field] = '';
  }
  return out;
}

/// A copy of a warp profile JSON map with the vault
/// blob's values filled into empty fields — the inverse
/// of [scrubWarpProfileJson].
Map<String, dynamic> applyWarpProfileSecrets(
  Map<String, dynamic> warpJson,
  Map<String, Object?> secrets,
) {
  final out = Map<String, dynamic>.of(warpJson);
  for (final field in warpProfileSecretFields) {
    final v = secrets[field];
    if (_nonEmptyString(v) && !_nonEmptyString(out[field])) {
      out[field] = v;
    }
  }
  return out;
}

Map<String, String> _stringEntries(Object? v) {
  if (v is! Map) return const {};
  final out = <String, String>{};
  v.forEach((k, value) {
    if (k is String && value is String) out[k] = value;
  });
  return out;
}

/// The secret fields of a subscription JSON map, as a
/// vault blob (build 2159, S-1): the two URLs and the
/// custom header map when non-empty, PLUS the secret
/// fields of every profile retained in the subscription's
/// deletedProfileData, folded in under
/// [deletedProfileDataBlobKey].
///
/// deletedProfileData decision (S-1): the tombstones keep
/// a deleted profile's FULL JSON (build 2149, A43-11) so
/// the recycle bin's Restore can re-add the config itself.
/// Scrubbing those secrets without vaulting them would
/// resurrect credential-less profiles on Restore — the
/// exact loss A43-11 fixed — so they are vaulted as part
/// of the subscription's own blob and scrubbed in the
/// document like every other secret here. Same-device
/// Restore keeps working whole; a cross-device restore
/// gets the tombstone keys (refresh stays blocked) with
/// scrubbed retained data — the established A43-10 trade.
Map<String, Object?> extractSubscriptionSecrets(
  Map<String, dynamic> subscriptionJson,
) {
  final out = <String, Object?>{};
  for (final field in subscriptionSecretStringFields) {
    final v = subscriptionJson[field];
    if (_nonEmptyString(v)) out[field] = v;
  }
  final headers = _stringEntries(subscriptionJson['customHeaders']);
  if (headers.isNotEmpty) out['customHeaders'] = headers;
  final deleted = _tombstoneDataEntry(subscriptionJson)?.$2;
  if (deleted is Map) {
    final folded = <String, Object?>{};
    deleted.forEach((key, entry) {
      if (key is! String) return;
      // Build 2223 (Low C4): a non-Map tombstone
      // folds raw under its key — the scrub redacts
      // it in the document, so the vault is the only
      // whole copy.
      final secrets = entry is Map
          // Medium C3: the damaged-deep extract too —
          // unknown bare leaves the tombstone scrub
          // blanks must vault, not vanish.
          ? extractDamagedProfileSecrets(entry.cast<String, dynamic>())
          : <String, Object?>{
              if (_deepNonEmpty(entry)) '__nonMapTombstone__': entry,
            };
      // Build 2221 (Medium C-M2): folded under the
      // hashed key the document carries.
      if (secrets.isNotEmpty) {
        // Build 2222 (Low C5): legacy + hashed
        // twins both fold (vault merge).
        final mk = migrateTombstoneKey(key);
        final prior = folded[mk];
        folded[mk] = prior == null
            ? secrets
            : mergeTombstoneEntry(prior, secrets, vault: true);
      }
    });
    if (folded.isNotEmpty) out[deletedProfileDataBlobKey] = folded;
  } else if (_deepNonEmpty(deleted)) {
    // Medium C3: a top-level non-Map tombstone
    // vaults whole (the scrub blanks it).
    out[deletedProfileDataBlobKey] = <String, Object?>{
      '__nonMapTombstone__': _deepCopyJson(deleted),
    };
  }
  return out;
}

/// A copy of a subscription JSON map with every secret
/// field blanked (build 2159, S-1): the URLs ride as '',
/// the custom headers as an empty map, and every retained
/// deleted profile is scrubbed by [scrubProfileJson].
Map<String, dynamic> scrubSubscriptionJson(
  Map<String, dynamic> subscriptionJson,
) {
  // Build 2220 (Medium C-M1): deep — unknown/nested
  // secrets and non-Map tombstones scrub too; the
  // header map still rides as an empty map exactly as
  // before.
  final out = _deepScrub(
    subscriptionJson,
    secretFields: subscriptionSecretFields,
    knownKeys: _knownSubscriptionJsonKeys,
  ) as Map<String, dynamic>;
  if (out.containsKey('customHeaders')) {
    out['customHeaders'] = <String, String>{};
  }
  return out;
}

/// Build 2220 (Medium C-M1): a damaged subscription
/// entry re-emitted — the deep scrub above, tombstones
/// included.
Map<String, dynamic> scrubDamagedSubscriptionJson(Map<String, dynamic> entry) =>
    scrubSubscriptionJson(entry);

/// A copy of a subscription JSON map with the vault blob's
/// values filled in — only into fields the map carries
/// empty (a non-empty document value wins; see the file
/// header). The exact inverse of [scrubSubscriptionJson]
/// for a scrubbed map, the retained deleted profiles
/// included.
Map<String, dynamic> applySubscriptionSecrets(
  Map<String, dynamic> subscriptionJson,
  Map<String, Object?> secrets,
) {
  final out = Map<String, dynamic>.of(subscriptionJson);
  for (final field in subscriptionSecretStringFields) {
    final v = secrets[field];
    if (_nonEmptyString(v) && !_nonEmptyString(out[field])) {
      out[field] = v;
    }
  }
  final storedHeaders = _stringEntries(secrets['customHeaders']);
  if (storedHeaders.isNotEmpty &&
      _stringEntries(out['customHeaders']).isEmpty) {
    out['customHeaders'] = storedHeaders;
  }
  // Build 2221 (Low C6): a damaged subscription's
  // deep blob applies back like the profile twin.
  final deep = secrets['damagedDeep'];
  final deepMap = deep is Map ? deep.cast<String, Object?>() : const {};
  for (final field in subscriptionSecretStringFields) {
    final v = _firstScalar(deepMap[field]);
    if (_nonEmptyString(v) && !_nonEmptyString(out[field])) {
      out[field] = v;
    }
  }
  if (_stringEntries(out['customHeaders']).isEmpty &&
      _stringEntries(deepMap['customHeaders']).isNotEmpty) {
    out['customHeaders'] = _stringEntries(deepMap['customHeaders']);
  }
  final folded =
      secrets[deletedProfileDataBlobKey] ?? _tombstoneDataEntry(deepMap)?.$2;
  final deletedEntry = _tombstoneDataEntry(out);
  final deletedKey = deletedEntry?.$1 ?? deletedProfileDataBlobKey;
  final deleted = deletedEntry?.$2;
  if (folded is Map && deleted is Map) {
    final restored = <String, dynamic>{};
    deleted.forEach((key, entry) {
      // Build 2221 (Medium C-M2): the blob folds under
      // the hashed key; a legacy document key migrates
      // to meet it, and the restored map carries the
      // hashed shape.
      final migrated = migrateTombstoneKey('$key');
      final entrySecrets = folded[migrated] ?? folded[key];
      // Build 2223 (Low C4): the vaulted non-Map
      // tombstone restores whole (it rode under
      // __nonMapTombstone__); a Map entry gets it
      // back under the same key.
      Object? restoredEntry;
      if (entry is Map && entrySecrets is Map) {
        restoredEntry = applyProfileSecrets(
          entry.cast<String, dynamic>(),
          entrySecrets.cast<String, Object?>(),
        );
        if (entrySecrets.containsKey('__nonMapTombstone__')) {
          (restoredEntry as Map<String, dynamic>)['__nonMapTombstone__'] =
              entrySecrets['__nonMapTombstone__'];
        }
      } else if (entrySecrets is Map &&
          entrySecrets.containsKey('__nonMapTombstone__')) {
        restoredEntry = entrySecrets['__nonMapTombstone__'];
      } else {
        restoredEntry = entry;
      }
      // Build 2222 (Low C5): duplicate legacy+hashed
      // document keys merge, plaintext wins.
      // Build 2223 (Low C4): non-Map twins merge too.
      final prior = restored[migrated];
      restored[migrated] = prior == null
          ? restoredEntry
          : mergeTombstoneEntry(prior, restoredEntry);
    });
    out[deletedKey] = restored;
  }
  // Medium C3: a top-level non-Map tombstone the
  // scrub blanked restores from the vault fold /
  // damaged-deep blob.
  if (deleted is! Map) {
    final topTomb =
        (folded is Map ? folded['__nonMapTombstone__'] : null) ??
        _tombstoneDataEntry(deepMap)?.$2;
    if (topTomb != null && !_deepNonEmpty(deleted)) {
      out[deletedKey] = _deepCopyJson(topTomb);
    }
  }
  // Tombstone key lists ride hashed (C-M2).
  for (final field in out.keys.where(_isTombstoneKeysKey).toList()) {
    final v = out[field];
    if (v is List) {
      out[field] = [
        for (final k in v) k is String ? migrateTombstoneKey(k) : k,
      ];
    }
  }
  return out;
}

/// Build 2205 (scan 43/44): the XraySettings secret keys,
/// the single list the controller's vault/scrub/overlay
/// must iterate (it previously kept its own copy in
/// xray_controller.dart, which is how configMixins — a
/// verbatim JSON merge that can embed credentials — and
/// olcrtcRoom — the room both peers join, half the
/// olcrtc credential beside olcrtcKey — stayed plaintext).
const settingsSecretFields = <String>{
  'regionHopPanelPassword',
  'regionHopRelays',
  'regionHopPanelUrl',
  'lanSharePass',
  'localProxyPass',
  'deviceHwid',
  // Build 2206 (rescan B2): the user's wstunnel URL —
  // its path can carry a secret prefix, the same class
  // as the vaulted regionHopPanelUrl. NOTE for the
  // controller lane: _overlayVaultSecrets and the
  // backup-import keep-device-local block in
  // xray_controller.dart enumerate fields by hand and
  // must add wgWstunnelUrl, or the vaulted value is
  // scrubbed on save and never restored on load.
  'wgWstunnelUrl',
  'olcrtcKey',
  'olcrtcToken',
  'olcrtcRoom',
  'configMixins',
  // Build 2212 (rescan 2211 L6): the semi-sensitive
  // identifiers — the LAN/local-proxy usernames are half
  // their credential pairs (their passwords were already
  // vaulted), and urNetworkAccounts carries the owner's
  // UR account labels/ids/balances. Overlay + backup
  // keep-device-local in xray_controller.dart enumerate
  // these by hand (see wgWstunnelUrl note above).
  'lanShareUser',
  'localProxyUser',
  'urNetworkAccounts',
};

/// Build 2205 (scan 44): vault-write policy, fail-closed.
/// When any vault write fails the store document must NOT
/// be written with plaintext secrets as a fallback (the
/// pre-2205 behaviour): the previous on-disk document
/// stays, the in-memory state stays authoritative for the
/// session, the failure is surfaced, and the next save
/// retries. Returns true only when the scrubbed document
/// may be persisted.
bool storeDocumentMayPersist({required bool vaultWriteOk}) => vaultWriteOk;

/// Build 2213 (rescan 2212 Medium): leaf values inside a
/// secret blob that are configuration vocabulary, not
/// credentials — redacting them verbatim would shred every
/// log line naming a transport. Anything NOT in this set
/// that rides a secret field is treated as a secret.
const _diagnosticBenignLeaves = <String>{
  'true',
  'false',
  'none',
  'auto',
  'tcp',
  'udp',
  'ws',
  'grpc',
  'xhttp',
  'splithttp',
  'httpupgrade',
  'kcp',
  'quic',
  'tls',
  'reality',
  'vless',
  'vmess',
  'trojan',
  'shadowsocks',
  'socks',
  'http',
  'https',
  'http/1.1',
  'h2',
  'h3',
  'chrome',
  'firefox',
  'safari',
  'edge',
  'ios',
  'android',
  'random',
  'merge',
  'fragment',
  'noise',
  'mkcp-legacy',
  'mkcp',
  'salamander',
  'sudoku',
  'header',
  'settings',
  'tlshello',
  'stream-one',
  'stream-up',
  'packet-up',
  'gun',
  'multi',
  'srtp',
  'utp',
  'dtls',
  'wechat',
  'wechat-video',
  'wireguard',
  'dns',
  'ipv4',
  'ipv6',
  'on',
  'off',
  'yes',
  'no',
  'enabled',
  'disabled',
  // Generic config vocabulary a mixin/relay/account
  // blob carries as leaf values (tags, strategies):
  'proxy',
  'direct',
  'freedom',
  'blackhole',
  'block',
  'outbound',
  'inbound',
  'field',
  'asis',
  'useip',
  'main',
  'default',
  'server',
  'client',
  'user',
  'name',
  'label',
  'account',
  'primary',
  'backup',
};

bool _diagnosticLeafIsSecret(String v) {
  final t = v.trim();
  if (t.length < 3) return false;
  // Pure numbers stay: a leaf '23'/'443' redacted verbatim
  // would eat exit codes and ports (the clock/exit-code
  // preservation rule); a numeric credential still falls
  // to the keyword patterns in scrubDiagnosticText.
  if (RegExp(r'^[0-9]+$').hasMatch(t)) return false;
  return !_diagnosticBenignLeaves.contains(t.toLowerCase());
}

/// Every secret string inside one secret-field [value]
/// (build 2213): the value verbatim, plus — for the
/// verbatim-JSON blobs (trustTunnelOptions, xhttpExtra,
/// finalMask, configMixins, regionHopRelays,
/// urNetworkAccounts, transportHeaders…) — every leaf
/// string of the decoded JSON, and for non-JSON blobs
/// (plugin, naiveExtraParams, wg scripts) every
/// `key=value` tail and separator token. A leaf appearing
/// alone in a log line is exactly how these leaked: the
/// whole blob never appears verbatim there.
/// Build 2214 (rescan 2213 Medium C): a blob key that
/// names a credential — its leaf is a secret at ANY shape
/// (a numeric password leaf, {"password":123456}, rode
/// the bundle whole: numbers were filtered as clock/port
/// lookalikes and the keyword patterns never saw the
/// JSON-quoted key).
bool _diagnosticSecretKey(String key) {
  // Build 2222 (rescan 2221 Low C1): a digit suffix
  // is the same credential — basic2 / key2 / auth2 /
  // pin2 / uuid2 / user2 / pass2 (and the long stems'
  // password2 / token2 / secret2 / credential2)
  // named secrets the endsWith set missed. The test
  // runs on the digit-stripped key.
  // Build 2223 (rescan 2222 Low C1): digits ANYWHERE
  // in the key are decoration — password2value /
  // token_2_hash / secret2id named credentials the
  // trailing-digit strip missed.
  final k = key
      .toLowerCase()
      .replaceAll(RegExp(r'[_-]'), '')
      .replaceAll(RegExp(r'\d+'), '');
  // Build 2215 (rescan 2214 Medium 3): the endsWith
  // set completed — lanSharePass (pass), set-cookie
  // (cookie), Authorization, sshUser (user) and a
  // cert pin (pin) named credentials this test missed.
  // Build 2216 (rescan 2215 Medium C1): suffix-AFTER
  // keys — private_key_id / apiKeyId / tokenId /
  // secretId / passwordHash / sessionId / cookieValue /
  // pinCode / passcode / psk / userId / keyMaterial
  // named credentials the endsWith set missed because
  // the credential word is no longer last. A credential
  // stem anywhere in the key forces the leaf secret.
  // Build 2217 (rescan 2216 Medium C1): the short-stem
  // suffix-after family — authorizationValue / authId /
  // pinId / uuidValue / passValue / usernameValue /
  // keyValue named credentials neither the stems nor the
  // endsWith set caught (auth/pin/uuid/pass/key are too
  // short to stem-match anywhere: 'author' is not a
  // credential), so their exact compounds join the stems.
  // Build 2218 (rescan 2217 Low C2): the short-stem
  // matrix is SYMMETRIC — every base takes every tail.
  // 2217 hand-listed authId/authValue/pinId/... and
  // missed authHash/authCode/authMaterial/pinHash/
  // uuidHash/keyHash/keyCode/usernameHash/passHash, so
  // a blob leaf under those keys ({"authHash":123456})
  // was not forced secret. Generated, not hand-kept,
  // so no cell can be forgotten again.
  final stems = <String>[
    'authorization',
    for (final base in ['auth', 'pin', 'uuid', 'pass', 'username', 'key'])
      for (final tail in ['id', 'hash', 'code', 'value', 'material'])
        '$base$tail',
    'password',
    'passwd',
    'passphrase',
    'passcode',
    'privatekey',
    'apikey',
    'token',
    'secret',
    'session',
    'cookie',
    'psk',
    'userid',
    // Build 2221 (rescan 2220 Medium C-M3): credential
    // / cred / login / bearer / signature / seed / otp
    // named credentials this test missed (a blob leaf
    // {"credential":…} rode shares whole).
    'credential',
    'cred',
    'login',
    'bearer',
    'signature',
    'seed',
    'otp',
    // Build 2222 (rescan 2221 Medium C-M1): the
    // recovery/backup credential family —
    // mnemonic / recoveryPhrase / backupPhrase /
    // seedPhrase / preshared (preShared) / authStr
    // (auth_str) / accessCode / securityCode /
    // backupCode / recoveryCode / oneTimeCode named
    // secrets no surface recognised (deep scrub,
    // extract and diagnostic all read this test).
    'mnemonic',
    'recoveryphrase',
    'backupphrase',
    'seedphrase',
    'preshared',
    'authstr',
    'accesscode',
    'securitycode',
    'backupcode',
    'recoverycode',
    'onetimecode',
    // Build 2223 (rescan 2222 Medium C1): the next
    // stem family (deep/extract/diagnostic read
    // this one test).
    'mnemonicphrase',
    'mnemonicwords',
    'seedwords',
    'recoverywords',
    'authstring',
    'credentials',
    'passwords',
    'secretanswer',
    'mfacode',
    'twofactorcode',
    'verificationcode',
    'resetcode',
    'securityanswer',
    // Build 2224 (Medium C): backupWord(s),
    // walletWords, secretPhrase/Words/Question,
    // securityQuestion, hintAnswer, questionAnswer,
    // walletSeed, recoverySeed, bare mfa / twoFactor /
    // verification (2fa rides the digit-keeping check
    // below — this test strips digits).
    'backupwords',
    'backupword',
    'walletwords',
    'secretphrase',
    'secretwords',
    'secretquestion',
    'securityquestion',
    'hintanswer',
    'questionanswer',
    'walletseed',
    'recoveryseed',
    'mfa',
    'twofactor',
    'verification',
    // Build 2225 (Medium C2 + Low C-L6/L9): the
    // authenticator/code family, jwt/csrf/xsrf,
    // keystore, challenge/recovery/backup answers,
    // memorableWord, passkey(s), oneTime, the
    // device-identifier family, JWK privateExponent
    // and proxyAuthorization — deep/extract/
    // diagnostic read this one test.
    'authenticator',
    'smscode',
    'emailcode',
    'confirmationcode',
    'confirmcode',
    'activationcode',
    'invitecode',
    'jwt',
    'csrf',
    'xsrf',
    'keystore',
    'challengeanswer',
    'recoveryanswer',
    'backupanswer',
    'memorableword',
    'passkey',
    'onetime',
    'deviceid',
    'androidid',
    'imei',
    'serial',
    'macaddress',
    'ssid',
    'bssid',
    'privateexponent',
    'proxyauthorization',
    'jwk',
    // Build 2226 (Low C-L3): device-identifier
    // family completes — macAddr / hardwareId /
    // advertisingId / gaid / idfa / idfv /
    // deviceName / serialNumber and kin named
    // identifiers no surface recognised.
    'macaddr',
    'hardwareid',
    'advertisingid',
    'advertisingidentifier',
    'gaid',
    'imsi',
    'iccid',
    'idfa',
    'idfv',
    'devicename',
    'serialnumber',
    'deviceserial',
    'androidserial',
    'imsi',
    'iccid',
    'bluetoothmac',
    'wifimac',
    'ethernetmac',
    'installationid',
    'instanceid',
    'vendorid',
    'identifierforvendor',
  ];
  if (key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '').contains('2fa')) {
    return true;
  }
  if (stems.any(k.contains)) return true;
  return k.endsWith('password') ||
      k.endsWith('passwd') ||
      k.endsWith('passphrase') ||
      k.endsWith('pass') ||
      k == 'pwd' ||
      k.endsWith('privatekey') ||
      k.endsWith('apikey') ||
      k.endsWith('token') ||
      k.endsWith('secret') ||
      k.endsWith('username') ||
      k.endsWith('user') ||
      k.endsWith('auth') ||
      k.endsWith('authorization') ||
      k.endsWith('cookie') ||
      k.endsWith('pin') ||
      k == 'uuid' ||
      // Build 2222 (Low C1): basic / basic2 — the
      // short stem the digit-strip alone cannot
      // reach (it was never in either set).
      k == 'basic' ||
      k.endsWith('basic') ||
      k.endsWith('key');
}

Iterable<String> diagnosticSecretValues(
  Object? value, {
  bool leaf = false,
  bool force = false,
}) sync* {
  if (value is num) {
    // A numeric credential: direct field or secret-key
    // leaf. A benign numeric leaf (a port) stays filtered.
    if (!leaf || force) {
      yield value is int || value == value.roundToDouble()
          ? value.toInt().toString()
          : value.toString();
    }
  } else if (value is String) {
    if (value.isEmpty) return;
    // A direct field value is a secret at any shape; a
    // leaf inside a blob must clear the benign filter —
    // unless its key names a credential (force).
    if (!leaf || force || _diagnosticLeafIsSecret(value)) yield value;
    final trimmed = value.trim();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        yield* diagnosticSecretValues(jsonDecode(trimmed));
        return;
      } catch (_) {
        // Not JSON after all — fall through to tokenising.
      }
    }
    for (final token in value.split(RegExp(r'[\s;,&|]+'))) {
      final eq = token.indexOf('=');
      final tail = eq >= 0 ? token.substring(eq + 1) : token;
      // password=123456 in a non-JSON blob: the key names
      // a credential, so the numeric tail is a secret
      // even though pure numbers are otherwise filtered.
      final keyed = eq > 0 && _diagnosticSecretKey(token.substring(0, eq));
      if (tail.isNotEmpty && (keyed || _diagnosticLeafIsSecret(tail))) {
        yield tail;
      }
    }
  } else if (value is Map) {
    for (final e in value.entries) {
      yield* diagnosticSecretValues(
        e.value,
        leaf: true,
        force: force || _diagnosticSecretKey(e.key.toString()),
      );
    }
  } else if (value is List) {
    for (final v in value) {
      yield* diagnosticSecretValues(v, leaf: true, force: force);
    }
  }
}

/// The diagnostic known-secrets of one JSON document,
/// derived from its secret-field set (build 2213, rescan
/// 2212 Medium): [fields] is the SAME single source the
/// vaulting iterates (profileSecretFields /
/// settingsSecretFields / subscriptionSecretFields /
/// warpProfileSecretFields), so a field added there is
/// scrubbed by construction — the hand-kept
/// diagnosticKnownSecrets list drifted and omitted
/// sshPassword, obfsPassword, spiderX, the WG keys, the
/// Tailscale auth key, the options blobs, olcrtcToken,
/// regionHopRelays, configMixins, urNetworkAccounts and
/// the subscription customHeaders values.
/// Build 2215 (rescan 2214 Medium 4): a profile's
/// non-secret IDENTIFIERS — the values a journal/log
/// line carries verbatim and a share bundle must scrub.
/// One list for live profiles, tombstone entries and
/// manually deleted profiles alike. pqv / tlsCertPin /
/// sshHostKeyPin / verifyPeerCertByName / xdnsDomain /
/// wgFallbackEndpoints join in 2215 (they rode bundles
/// whole). A trivial path ('/', '/ws') is not an
/// identifier and redacting it would shred every line.
const profileIdentifierFields = <String>[
  'name',
  'localName',
  'id',
  'address',
  'host',
  'sni',
  'path',
  'serviceName',
  'grpcAuthority',
  'echConfigList',
  'reserved',
  'publicKey',
  'peerPublicKey',
  'pqv',
  'tlsCertPin',
  'sshHostKeyPin',
  'verifyPeerCertByName',
  'xdnsDomain',
  'wgFallbackEndpoints',
];

List<String> diagnosticProfileIdentifiers(Map<String, dynamic> json) => [
  for (final field in profileIdentifierFields)
    if (json[field] is String &&
        (json[field] as String).isNotEmpty &&
        (field != 'path' || (json[field] as String).length >= 4))
      json[field] as String,
];

/// Build 2215 (Medium 4): the vault key the deleted
/// profiles' scrub identifiers ride under — retained
/// for the journal's life (7 days, the problem
/// journal's retention) so a profile deleted by hand
/// still scrubs out of the logs it left behind, across
/// a process restart. Vault-only, never state.json or
/// a backup; entries expire and Clear-logs drops them.
const deletedProfileScrubVaultKey = 'deleted_profile_scrub_values';

List<String> diagnosticSecretsFromFields(
  Map<String, dynamic> json,
  Set<String> fields,
) => [
  for (final field in fields)
    if (json.containsKey(field)) ...diagnosticSecretValues(json[field]),
];

/// Build 2213 (rescan 2212 Medium): the accessor the
/// pattern-only copy paths (Lantern/OpenVPN/Psiphon/
/// Aether/CF-Doctor/Mozilla logs) scrub with. Those pages
/// hold no XrayController, so the shell's controller
/// registers its diagnosticKnownSecrets here at
/// construction and every copy path reads the CURRENT
/// values through [currentDiagnosticKnownSecrets] —
/// pattern-only scrubbing let a short/profile secret in a
/// copied engine log survive whole.
List<String> Function()? _diagnosticKnownSecretsProvider;

void registerDiagnosticKnownSecretsProvider(List<String> Function() provider) {
  _diagnosticKnownSecretsProvider = provider;
}

List<String> currentDiagnosticKnownSecrets() {
  try {
    return _diagnosticKnownSecretsProvider?.call() ?? const [];
  } catch (_) {
    return const [];
  }
}

/// Build 2205 (scan 21): scrub a diagnostic/log text for
/// sharing, fail-closed. The raw Xray log names every
/// destination and server the user reached; a share bundle
/// must never carry them. This redacts, in order: known
/// secret values verbatim, private-key blocks, share
/// links and URLs, UUIDs, emails, IPv4/IPv6 literals,
/// hostnames, long hex/base64 tokens, and key=value
/// secret assignments. Anything the patterns cannot
/// classify but that looks like a credential (a long
/// opaque token) is redacted too — over-redaction is the
/// safe direction for a user-shared bundle. Pure.
String scrubDiagnosticText(
  String text, {
  Iterable<String> knownSecrets = const [],
}) {
  var out = text;
  // Build 2225 (Medium C3): a known secret longer
  // than the run cap redacts LITERALLY first (native
  // search), then long runs cap whole — no pattern
  // pass ever scans inside a 50k token again.
  for (final secret in knownSecrets) {
    if (secret.length > _longRunCap && out.contains(secret)) {
      out = out.replaceAll(secret, '<redacted>');
    }
  }
  out = _capLongRuns(out);
  // Build 2212 (rescan 2211 M4): known secrets redact at
  // ANY length — a 3-char password rode the bundle whole
  // under the old >=4 floor. Longest first so a secret
  // that contains another is taken whole; short ones
  // match on token boundaries so a 1-2 char value does
  // not shred every word containing it.
  final secrets = knownSecrets.where((s) => s.isNotEmpty).toSet().toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  // Build 2216 (rescan 2215 Low C3): one alternation
  // pass per class instead of a full-text replaceAll
  // PER secret — with 2000 retained identifiers the
  // old loop rescanned a 128 KB log thousands of times
  // on every copy. Longest-first alternation keeps the
  // whole-secret-wins rule; short secrets keep their
  // token boundaries.
  // Build 2225 (Medium C3): only secrets PRESENT in
  // the text enter the alternation — 2000 retained
  // identifiers compiled a giant pattern per copy
  // even when none rode the log.
  // Build 2226 (Low C-L8): ONE trie scan instead
  // of a contains() per secret plus a compiled
  // alternation (see _redactKnownSecrets).
  out = _redactKnownSecrets(
    out,
    secrets.where((s) => s.length <= _longRunCap).toList(),
  );
  // Build 2223 (rescan 2222 Low C6): lowercase and
  // PGP blocks — '-----begin private key-----' and
  // '-----BEGIN PGP PRIVATE KEY BLOCK-----' rode
  // shares whole (case-sensitive, no BLOCK). An
  // unterminated block redacts to the end: fail
  // closed, the tail is key material either way.
  // Build 2224 (Low C5): double-space / tab header
  // spellings and the 4-dash SSH2 form
  // (---- BEGIN SSH2 ENCRYPTED PRIVATE KEY ----)
  // rode shares whole; PuTTY .ppk blocks too.
  // Build 2225 (Medium C3): pre-filtered — the
  // block patterns scan only when a header rides
  // the text, and the terminated-block pattern
  // only when an END rides it (many BEGINs with no
  // END backtracked quadratically).
  final lowerOut = out.toLowerCase();
  // Build 2225 (Medium C3): trigger pre-filters —
  // a pass whose trigger substrings never ride the
  // text cannot match (earlier passes only write
  // <redacted> placeholders, never new keywords),
  // so a plain 128 KB log skips most of the ~25
  // pattern scans instead of paying all of them.
  bool hasAny(List<String> needles) => needles.any(lowerOut.contains);
  final hasStem = hasAny(const [
    'password',
    'passwd',
    'passphrase',
    'passcode',
    'pwd',
    'private',
    'api',
    'token',
    'secret',
    'session',
    'auth',
    'cookie',
    'credential',
    'cred',
    'login',
    'bearer',
    'basic',
    'signature',
    'seed',
    'otp',
    'username',
    'user',
    'uuid',
    'pin',
    'psk',
    'pass',
    'key',
    'mnemonic',
    'recovery',
    'backup',
    'wallet',
    'security',
    'hint',
    'question',
    'mfa',
    'twofactor',
    'two-factor',
    'two_factor',
    '2fa',
    'verification',
    'reset',
    'preshared',
    'pre-shared',
    // Build 2226 (Low C-L2): pre_shared / pre shared
    // / two factor spellings skipped every stem pass.
    'pre_shared',
    'pre shared',
    'two factor',
    'access',
    'authenticator',
    'sms',
    'email',
    'confirmation',
    'confirm',
    'activation',
    'invite',
    'jwt',
    'csrf',
    'xsrf',
    'keystore',
    'challenge',
    'memorable',
    'passkey',
    'device',
    'hardware',
    'advertising',
    'gaid',
    'idfa',
    'idfv',
    'imsi',
    'iccid',
    'android',
    'imei',
    'serial',
    'mac',
    'bssid',
    'ssid',
    'exponent',
    'jwk',
    'authorization',
    'onetime',
    'one-time',
    'one_time',
    'one time',
    // Build 2227 (Low C-L1): installation/instance/
    // vendor/bluetooth/wifi/ethernet/identifier
    // stems rode no needle — 'installationId:
    // hunter' skipped every stem pass whole.
    'installation',
    'instance',
    'vendor',
    'bluetooth',
    'wifi',
    'ethernet',
    'identifier',
  ]);
  final hasMultiStem = hasAny(const [
    'mnemonic',
    'seed',
    'recovery',
    'backup',
    'wallet',
    'secret',
    'security',
    'challenge',
    'memorable',
    'credential',
  ]);
  final hasContainer = hasAny(const [
    'header',
    'vault',
    'box',
    'table',
    'row',
    'column',
  ]);
  final hasQuote = hasAny(const ['"', "'", '`', '*', '_', '<']);
  final hasDest = hasAny(const [
    'host',
    'server',
    'endpoint',
    'address',
    'sni',
    'domain',
    'dns',
    'dial',
    'connect',
    'accepted',
    'via',
    'gateway',
    'peer',
    'upstream',
    'target',
    'destination',
    'remote',
    'resolver',
    'nameserver',
    'hostname',
    'fqdn',
    'node',
    'bootstrap',
    'relay',
    '->',
    '=>',
    '→',
    '⟶',
    '⟹',
    '➜',
    '➔',
    '➡',
    '⮕',
    '↦',
    '⇨',
  ]);
  // Build 2226 (Medium C2 + Low C-L8): private-key
  // and PuTTY blocks in a linear scan — the regex
  // shapes were quadratic on repeated BEGIN /
  // PuTTY headers with an invalid or absent END.
  out = _redactKeyBlocks(out);
  // Build 2223 (rescan 2222 Medium C2): a multi-word
  // mnemonic value — the WHOLE rest of the line
  // redacts. The assignment patterns below took the
  // first word only and left words 2..12 standing.
  // A quoted/bracket value keeps its shape for the
  // patterns below; prose (required/field/…) stays.
  if (hasMultiStem)
    out = out.replaceAllMapped(
      _rx(
        // Build 2225 (Medium C1): the multi-word stem
        // takes its tail/digit chain — secretAnswerText,
        // credentialsValue, seedValue, backupWords2,
        // backupWords.2, secretPhrase2 leaked words
        // 2..n; credential(s) and the answer family
        // join the whole-line set.
        r'\b([A-Za-z0-9_-]{0,64}?(?:mnemonic(?:[\s_-]?(?:phrase|words))?|seed(?:[\s_-]?(?:phrase|words))?|recovery[\s_-]?(?:phrase|words|seed|answer)|backup[\s_-]?(?:phrase|words?|answer)|wallet[\s_-]?(?:words|seed)|secret[\s_-]?(?:phrase|words|answer)|security[\s_-]?answer|challenge[\s_-]?answer|memorable[\s_-]?words?|credentials?)(?:[_./-]?\d+|[_./-]?(?:value|text|list|array|string|data|info|content|raw|blob|field|entry|item))*)'
        r'(\s*(?:[:=：]|[-—–])\s*|\s+(?:is\s+)?)'
        r'''(?!["'\[{])'''
        r'(?!required\b|missing\b|empty\b|none\b|failed\b|error\b|'
        r'invalid\b|expired\b|field\b|input\b|prompt\b|dialog\b|'
        r'screen\b|page\b|settings\b|setup\b|check\b|verification\b|'
        r'reset\b|recovery\b|change\b|update\b|is\b|the\b|a\b|an\b|phrase\b|words\b)'
        r'[^\n}\]]+',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Build 2224 (Low C2): token::value / token=>value
  // / token:=value — before the IPv6 rule below
  // eats the :: as an address.
  if (hasAny(const ['::', '=>', ':=']))
    out = out.replaceAllMapped(
      _rx(
        r'\b([A-Za-z0-9_-]*?(?:password|passwd|passphrase|passcode|pwd|'
        r'private[_-]?key|api[_-]?key|token|secret|session|auth|cookie|'
        r'credential|cred|login|bearer|basic|signature|seed|otp|pin|'
        r'uuid|psk|pass|key|username|user|mnemonic|mfa|twofactor|'
        // Build 2226 (Low C-L1): the :: / => / :=
        // separator takes the FULL stem family —
        // authenticatorCode::, jwt::, deviceId:: and
        // kin leaked (the IPv6 rule ate the ::).
        r'verification|backupwords|walletwords|secretphrase|'
        r'authenticator(?:[\s_-]?code)?|sms[\s_-]?code|email[\s_-]?code|'
        r'confirmation[\s_-]?code|confirm[\s_-]?code|activation[\s_-]?code|'
        r'invite[\s_-]?code|jwt|csrf|xsrf|keystore|challenge[\s_-]?answer|'
        r'recovery[\s_-]?answer|backup[\s_-]?answer|memorable[\s_-]?words?|'
        r'passkeys?|one[\s_-]?time(?:[\s_-]?code)?|device[\s_-]?id|android[\s_-]?id|imei|'
        r'serial|mac[\s_-]?(?:address|addr)|hardware[\s_-]?id|'
        r'advertising[\s_-]?(?:id|identifier)|gaid|idfa|idfv|'
        r'device[\s_-]?name|serial[\s_-]?number|imsi|iccid|ssid|bssid|'
        r'private[\s_-]?exponent|proxy[\s_-]?authorization|authorization|jwk|'
        // Build 2227 (Low C-L1): the :: family
        // completes — installation/instance/vendor
        // ids, bluetooth/wifi/ethernet mac, bare
        // mac/macId and device/android serial
        // leaked ('authorization::hunter' too: the
        // auth stem never reached the separator).
        r'installation[\s_-]?id|instance[\s_-]?id|vendor[\s_-]?id|'
        r'identifier[\s_-]?for[\s_-]?vendor|bluetooth[\s_-]?mac|'
        r'wifi[\s_-]?mac|ethernet[\s_-]?mac|device[\s_-]?serial|'
        r'android[\s_-]?serial|mac(?:[\s_-]?(?:address|addr|id))?|'
        r'mnemonic[\s_-]?(?:phrase|words)|seed[\s_-]?(?:phrase|words)|'
        r'recovery[\s_-]?(?:phrase|words|seed|code)|backup[\s_-]?(?:phrase|words?|code)|'
        r'wallet[\s_-]?(?:words|seed)|secret[\s_-]?(?:phrase|words|answer|question)|'
        r'security[\s_-]?(?:answer|code|question)|pre[\s_-]?shared|auth[\s_-]?str|'
        r'auth[\s_-]?string|credentials|access[\s_-]?code|reset[\s_-]?code|'
        r'two[\s_-]?factor|pass[_-]words))'
        r'(\s*(?:::|=>|:=)\s*)[^\s,;}\]]+',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Share links / URLs whole (they carry credentials in
  // userinfo, path and query).
  if (lowerOut.contains('://'))
    out = out.replaceAll(
      _rx(r'[a-zA-Z][a-zA-Z0-9+.-]*://[^\s\]"\)]+'),
      '<redacted-url>',
    );
  if (lowerOut.contains('-'))
    out = out.replaceAll(
      _rx(
        r'\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b',
      ),
      '<redacted-uuid>',
    );
  if (lowerOut.contains('@'))
    out = out.replaceAll(
      _rx(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'),
      '<redacted-email>',
    );
  // IPv6 literals (bracketed or bare, at least two colons).
  if (lowerOut.contains('['))
    out = out.replaceAll(
      // Build 2227: a colon is required — '[abc]'
      // is an index, not an IPv6 literal, and
      // redacting it broke the indexed assign
      // pattern behind it ('token[abc]=hunter'
      // leaked the value).
      _rx(r'\[[0-9a-fA-F]*:[0-9a-fA-F:]*\](?::\d+)?'),
      '<redacted-ip>',
    );
  // Build 2205 repair: a bare all-numeric colon triple is
  // a clock time (03:54:02), not an IPv6 literal — require
  // a hex letter, a '::' run, or 5+ groups before redacting.
  if (lowerOut.contains(':'))
    out = out.replaceAllMapped(
      _rx(r'\b(?:[0-9a-fA-F]{0,4}:){2,}[0-9a-fA-F]{0,4}\b'),
      (m) {
        final v = m[0]!;
        final groups = v.split(':').where((g) => g.isNotEmpty).length;
        final isIp =
            v.contains('::') || _rx(r'[a-fA-F]').hasMatch(v) || groups >= 5;
        return isIp ? '<redacted-ip>' : v;
      },
    );
  if (lowerOut.contains('.'))
    out = out.replaceAll(
      _rx(r'\b(?:\d{1,3}\.){3}\d{1,3}(?::\d+)?\b'),
      '<redacted-ip>',
    );
  // Build 2214 (rescan 2213 Medium C): the keyword set
  // grows the variants that leaked — pwd, passphrase,
  // privateKey/private_key, api_key, username/user — and
  // three shapes close: a JSON-QUOTED key
  // ({"password":"hunter2x","api_key":...} — the quote
  // before the colon broke every pattern), a MULTI-WORD
  // quoted value (password: "correct horse battery" —
  // only the first word redacted), and a numeric JSON
  // leaf ({"password":123456}).
  // Build 2215 (rescan 2214 Medium 3): COMPOUND keys —
  // sshPassword / obfsPassword / uuidOrPassword /
  // secretKey / preSharedKey / lanSharePass / olcrtcKey
  // (camel), client_secret / db_password (underscore),
  // x-api-key / set-cookie (hyphen) and Authorization
  // leaked in every shape: the keyword had to stand
  // alone. The key is now any identifier ENDING in a
  // credential suffix — the _diagnosticSecretKey
  // endsWith logic mirrored into the text patterns.
  // Prose survives via the keyword-then stoplist below
  // (password reset, user connected, authToken expired).
  // Build 2216 (Medium C1): suffix-after keys (see
  // _diagnosticSecretKey) — the credential stem may be
  // followed by id/hash/code/value/material, and
  // passcode/psk/session join the stems. An indexed
  // key (password[0]) is the same credential.
  // Build 2217 (rescan 2216 Medium C1 + Low C1): the
  // suffix-after tail REPEATS (passwordHashValue,
  // tokenIdValue — one tail was not enough), authorization
  // takes the same tail (authorizationValue), and an
  // indexed key chains and quotes its indexes
  // (token[0][1], password['x'], password[ 0 ]).
  const secretStem =
      r'(?:passphrase|password|passwd|passcode|pwd|'
      r'private[_-]?key|api[_-]?key|access[_-]?token|'
      r'refresh[_-]?token|'
      // Build 2221 (Medium C-M3 + Low C1): credential /
      // cred / login / bearer / basic / signature /
      // seed / otp join — Bearer:/basic:/credential=
      // assignments leaked whole.
      // Build 2222 (Medium C-M1): mnemonic /
      // recovery-backup-seed phrase / preshared /
      // authStr / access-security-backup-recovery-
      // oneTime code — 'seedPhrase: x' leaked as
      // 'seed <redacted>: x' (phrase eaten as the
      // value, the secret left standing).
      // Build 2223 (Medium C1): new stems, longer
      // first (see _secretAssignmentPattern).
      r'mnemonic[\s_-]?(?:phrase|words)|seed[\s_-]?words|'
      r'recovery[\s_-]?(?:words|seed)|auth[\s_-]?string|credentials|'
      r'backup[\s_-]?words?|wallet[\s_-]?(?:words|seed)|'
      r'secret[\s_-]?(?:phrase|words|question)|'
      r'security[\s_-]?question|hint[\s_-]?answer|'
      r'question[\s_-]?answer|'
      r'pass[_-]words|secret[\s_-]?answer|mfa(?:[\s_-]?code)?|'
      r'two[\s_-]?factor(?:[\s_-]?code)?|2fa(?:[\s_-]?code)?|verification(?:[\s_-]?code)?|'
      r'reset[\s_-]?code|security[\s_-]?answer|'
      r'mnemonic|recovery[\s_-]?phrase|backup[\s_-]?phrase|'
      r'seed[\s_-]?phrase|pre[\s_-]?shared|auth[\s_-]?str|'
      r'access[\s_-]?code|security[\s_-]?code|backup[\s_-]?code|'
      r'recovery[\s_-]?code|one[\s_-]?time[\s_-]?code|'
      r'authenticator(?:[\s_-]?code)?|sms[\s_-]?code|email[\s_-]?code|confirmation[\s_-]?code|confirm[\s_-]?code|activation[\s_-]?code|invite[\s_-]?code|jwt|csrf|xsrf|keystore|challenge[\s_-]?answer|recovery[\s_-]?answer|backup[\s_-]?answer|memorable[\s_-]?words?|passkeys?|one[\s_-]?time|mac[\s_-]?addr(?:ess)?|hardware[\s_-]?id|advertising[\s_-]?(?:id|identifier)|gaid|idfa|idfv|device[\s_-]?name|serial[\s_-]?number|device[\s_-]?serial|android[\s_-]?serial|imsi|iccid|bluetooth[\s_-]?mac|wifi[\s_-]?mac|ethernet[\s_-]?mac|installation[\s_-]?id|instance[\s_-]?id|vendor[\s_-]?id|identifier[\s_-]?for[\s_-]?vendor|device[\s_-]?id|android[\s_-]?id|imei|serial|mac[\s_-]?address|bssid|ssid|private[\s_-]?exponent|proxy[\s_-]?authorization|jwk|'
      r'credential|cred|login|bearer|basic|signature|seed|otp|'
      r'username|user|token|secret|'
      r'session|auth|cookie|pin|uuid|pass|psk|key)';
  const secretTail =
      // Build 2222 (Low C1): a digit suffix is the
      // same credential (password2 / token2 …).
      // Build 2223 (Low C1): the digit tail takes
      // its separator too — password_2 / token-2 /
      // password_2_value leaked whole.
      // Build 2224 (Low C1): digit/dot/slash tails and
      // the wider suffix family — password.2,
      // token/value, secretText, tokenString leaked.
      // Build 2225 (Low C-L4): token..2 double-dot
      // digit tail joins the chain.
      r'(?:[_./-]{0,2}\d+)?(?:[_./-]{1,2}(?:phrase|words?|answer|question)|[_./-]?(?:id|hash|code|value|material|text|string|data|info|content|raw|blob|field|entry|item|list|array))*'
      // Build 2226 (Low C-L4): trailing dot tails —
      // token.. hunter / auth.. hunter / cookie..
      // hunter leaked whole.
      // Build 2227 (Low C-L6): dot tails of any
      // length / dot-digit chains — 'token....
      // hunter', 'token...2:' and 'token.. ..'
      // leaked past the {1,2} cap.
      r'(?:(?:\s*\.)+\d*)*';
  const secretSuffix = '$secretStem$secretTail';
  // Build 2225 (Low C-L4): a PLURAL stem is the same
  // credential in assignment shapes (passwords: x,
  // tokensValue=, secrets.text:) — keyword-then
  // prose ('passwords hunter') keeps the singular
  // pattern, so the plural rides assignment only.
  const secretSuffixAssign = '${secretStem}s?$secretTail';
  // Build 2225 (Low C-L2): proxyAuthorization and
  // authorization dot/digit/text tails
  // (authorization.2) — the branch carried only
  // [_-] digit/id/hash/code/value/material.
  // Build 2225 (Medium C3): the compound prefix is
  // BOUNDED ({1,32} segments, {0,64} tail) — the
  // unbounded lazy prefix backtracked quadratically
  // inside a long token.
  const secretKeyword =
      '(?:(?:proxy[_-]?)?authorization(?:[_./-]{0,2}\\d+)?(?:[_./-]?(?:id|hash|code|value|material|text|string|data|info|content|raw|blob|field|entry|item|list|array))*(?:[_./-]{0,2}\\d+)?|'
      '(?:[A-Za-z0-9]{1,32}[_-]){0,4}[A-Za-z0-9]{0,64}?'
      '$secretSuffix)';
  const secretKeywordAssign =
      '(?:(?:proxy[_-]?)?authorization(?:s)?(?:[_./-]{0,2}\\d+)?(?:[_./-]?(?:id|hash|code|value|material|text|string|data|info|content|raw|blob|field|entry|item|list|array))*(?:[_./-]{0,2}\\d+)?|'
      '(?:[A-Za-z0-9]{1,32}[_-]){0,4}[A-Za-z0-9]{0,64}?'
      '$secretSuffixAssign)';
  // Build 2218 (rescan 2217 Low C1): indexes may be
  // spaced (token[0] [1], password [0]), quote with an
  // escaped quote inside (password['a\'b']), and a dot
  // member may follow or stand alone (token[0].value,
  // password.value) — each leaked whole in 2217.
  // Build 2219 (rescan 2218 Low C2): the dot member
  // may be spaced (token . value, token. value,
  // token .value) — each leaked whole.
  const indexSegment =
      r'(?:\s*\[\s*(?:\d+|'
      r"""'(?:\\.|[^'\\\n])*'"""
      r'|'
      r'''"(?:\\.|[^"\\\n])*"'''
      r'|[A-Za-z0-9_-]+)\s*\]'
      r'|\s*\.{1,2}\s*(?:value|id|hash|code|material|text|string|data|info|content|raw|blob|field|entry|item|list|array)\b'
      // Build 2226: spaced member too — 'token value
      // hunter' redacts hunter, not 'value'.
      r'|\s+(?:value|hash|material|text|string|data|content|raw|blob|field|entry|item|list|array)\b)';
  const secretKeywordIndexed = '(?:$secretKeyword$indexSegment*)';
  const secretKeywordIndexedAssign = '(?:$secretKeywordAssign$indexSegment*)';
  // Build 2220 (rescan 2219 Low C2): keyword-then
  // separators beyond plain space — a wrapper closer
  // ((token[0]) x, [token] x), a comma (token[0], x)
  // and a dash (token[0] - x) all leaked the value.
  // The prose stoplists still guard the value word.
  // Build 2221 (rescan 2220 Low C1): token,x / token;x
  // (no space after the comma), token. x (sentence
  // dot), token (x) (parenthesised value) and token–x
  // (dash attached) leaked whole. The prose stoplists
  // below still guard the value word.
  // Build 2222 (rescan 2221 Low C2): the separator
  // residuals — token/x, token| x, token#x, token@x,
  // token->x and the fullwidth token：x leaked whole;
  // wrapper closers (*token* / _token_ / <token>)
  // join the closer class.
  // Build 2223 (rescan 2222 Low C2): token~x /
  // token+x / token%x / token&x / token^x /
  // token$x / token!x / token?x leaked whole.
  // Build 2224 (Low C2): backslash, attached
  // bracket/quote openers, middle-dot / U+2212
  // minus, and :: / => / := separators.
  // Build 2225 (Low C-L5): < > * backtick, the
  // unicode hyphens (U+2010/2011/2012/2015), arrows
  // (→ ⇒), the fullwidth bullet •, pilcrow ¶ and
  // section § separators — 'token • hunter' and
  // 'token<hunter' leaked whole.
  const keywordThenSep =
      r'(?:[`)\]}*_>]*\s*[,;/|#@~+%&^$!?\\·・−<>*`•¶§→⇒]\s*|[`)\]}*_>]*\s*->\s*|'
      r'[`)\]}*_>]*\s*(?:::|=>|:=)\s*|'
      r'[`)\]}*_>]*\s*[-—–‐‑‒―]\s*|[`)\]}*_>]*\s*：\s*|'
      // Build 2227 (Low C-L6): attached dot tails
      // separate too — 'token....hunter'.
      r'[`)\]}*_>]*\.+\s*|[`)\]}*_>]*\s*(?:[\(\{"'
      "'"
      r']|\[(?![^\]\n]{0,256}\]\s*[:=]))\s*|'
      r'[`)\]}*_>]*\s+(?:is\s+)?)';
  // Build 2225 (Low C-L3): the container family in
  // text completes — vault/box/table/row/column/x
  // suffixes and bare vault/box/table/row/column
  // containers (vault[Authorization]=,
  // headersListX[…]=, headerTable[…]=).
  const headerContainer =
      '(?:[A-Za-z0-9_-]{0,64}?(?:headers?|vault|box|table|row|column)'
      '(?:List|Map|Array|Collection|Entries|Dict|Data|Values|Json|Set|Bag|Object|Record|Info|Blob|Raw|Text|String|Content|Payload|Fields|Params|Props|Entry|Items|Pairs|Group|Block|Container|Wrapper|Store|Cache|Vault|Box|Table|Row|Column|X|\\d+)*'
      '(?:\\.(?:list|map|array|collection|entries|dict|data|values|json|set|bag|object|record|info|blob|raw|text|string|content|payload|fields|params|props|entry|items|pairs|group|block|container|wrapper|store|cache|vault|box|table|row|column|x))*)';
  const quotedSecretKey =
      '(?:\\[\\s*(?:\'|"|`|\\*|_|<)$secretKeyword$indexSegment*(?:\'|"|`|\\*|_|>)\\s*\\]'
      '|(?:\'|"|`|\\*|_|<)$secretKeyword$indexSegment*(?:\'|"|`|\\*|_|>))';
  const quotedSecretKeyAssign =
      '(?:\\[\\s*(?:\'|"|`|\\*|_|<)$secretKeywordAssign$indexSegment*(?:\'|"|`|\\*|_|>)\\s*\\]'
      '|(?:\'|"|`|\\*|_|<)$secretKeywordAssign$indexSegment*(?:\'|"|`|\\*|_|>))';
  // Build 2226 (Medium C1): bracketed secret values
  // redact by a LINEAR balanced scan — the
  // bracketValue regex was exponential on a quoted
  // brace nest (password={ {"a": x repeated) and
  // still leaked its tail.
  // Build 2227 (Medium C + Low C-L7/L8): the
  // index-shape negative lookahead is GONE (it
  // scanned to the line's ']' per candidate —
  // quadratic — and Kotlin never had it); the
  // scan itself takes an index's assigned value.
  // A bare container assignment (headers=[…],
  // headers: [{…},{…}]) is a bracket prefix too —
  // the whole-line container pattern stopped at
  // the first '}' and the repeated entry leaked.
  if (hasStem || hasContainer)
    out = _redactBracketValues(
      out,
      _rx(
        '(?:[\'"]$secretKeywordAssign$indexSegment*[\'"]\\s*:\\s*'
        '|\\b$headerContainer(?:\\[\\s*[\'"]?|\\.\\s*[\'"]?)$secretKeywordAssign[\'"]?\\s*\\]?$indexSegment*\\s*[:=：]\\s*'
        '|\\b$headerContainer\\s*[:=：]\\s*'
        '|$quotedSecretKeyAssign$indexSegment*\\s*[:=：]\\s*'
        '|\\b$secretKeywordIndexedAssign\\s*[:=：]\\s*'
        '|\\b$secretKeywordIndexed\\s+)'
        '(?=[\\[{])',
        caseSensitive: false,
      ),
    );
  // Build 2223 (Medium C1): passWords camelCase —
  // case-sensitive, so 'passwords hunter' prose
  // survives while 'passWords: x' redacts.
  if (out.contains('passWords'))
    out = out.replaceAllMapped(
      _rx(
        // Build 2224 (Medium C): passWords is a
        // multi-word value — the whole rest of the
        // line goes, not the first word.
        // Build 2225 (Medium C1): passWordsText/Value
        // and passWords.2 are the same multi-word value.
        r'\b([A-Za-z0-9_-]{0,64}?passWords(?:[_./-]?\d+|[_./-]?(?:[Vv]alue|[Tt]ext|[Ll]ist|[Aa]rray|[Ss]tring|[Dd]ata|[Ii]nfo|[Cc]ontent|[Rr]aw|[Bb]lob|[Ff]ield|[Ee]ntry|[Ii]tem))*)'
        r'''(\s*["']?\s*[:=：]\s*["']?|\s+(?:is\s+)?)'''
        r'''["']?([^\s,}\]"']+)[^\n}\]]*''',
      ),
      (m) {
        const prose = {
          'required',
          'missing',
          'empty',
          'none',
          'failed',
          'error',
          'invalid',
          'expired',
          'field',
          'input',
          'prompt',
          'dialog',
          'screen',
          'page',
          'settings',
          'setup',
          'check',
          'reset',
          'recovery',
          'change',
          'update',
          'is',
          'the',
        };
        return prose.contains(m[3]!.toLowerCase())
            ? m[0]!
            : '${m[1]}${m[2]}<redacted>';
      },
    );
  // Build 2225 (Low C-L6): a JWK's private exponent
  // rides under the bare key "d" — only in kty
  // context (a lone "d" is ordinary data). Both
  // member orders; privateExponent/jwk stems ride
  // the general patterns above.
  // Build 2226 (Low C-L6): single-quoted (and
  // mixed-quote) JWK members redact too.
  if (lowerOut.contains('kty'))
    out = out.replaceAllMapped(
      _rx(
        // Build 2227 (Low C-L5): unquoted and
        // backtick JWK members — {kty:EC,d:hunter}
        // and {`kty`:`EC`,`d`:`hunter`} leaked.
        '(\\{[^{}]*[\'"`]?kty[\'"`]?\\s*:\\s*[\'"`]?[^\'"`,}]*[\'"`]?[^{}]*?[\'"`]?d[\'"`]?\\s*:\\s*)([\'"`]?)[^\'"`,}]*\\2',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>${m[2]}',
    );
  if (lowerOut.contains('kty'))
    out = out.replaceAllMapped(
      _rx(
        '(\\{[^{}]*?[\'"`]?d[\'"`]?\\s*:\\s*)([\'"`]?)[^\'"`,}]*\\2([^{}]*[\'"`]?kty[\'"`]?\\s*:)',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>${m[2]}${m[3]}',
    );
  // JSON-quoted key: "password": "multi word" / 123456.
  if (hasQuote && hasStem)
    out = out.replaceAllMapped(
      _rx(
        '([\'"])($secretKeywordAssign$indexSegment*)\\1(\\s*:\\s*)'
        // Build 2216 (Medium C1): an array/object value
        // ({"password":["a","b"]}, {"token":{"v":"x"}})
        // leaked whole — the scalar alternation matched
        // nothing after the bracket. One nesting level
        // inside the brackets rides with it.
        '(?:'
        '"(?:\\\\.|[^"\\\\])*"|'
        "'(?:\\\\.|[^'\\\\])*'|-?\\d+(?:\\.\\d+)?|[^\\s,}\\]\"]+)",
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}${m[1]}${m[3]}<redacted>',
    );
  // Build 2215 (Medium 3): Authorization / Cookie /
  // Set-Cookie header values are scheme+credential or
  // a parameter list (Token abc, Digest username=…,
  // session=abc; Path=/) — the single-token patterns
  // below left everything after the first word. The
  // whole header value goes, to the line's end or a
  // closing brace/bracket; a prose value (required /
  // missing / failed…) stays.
  if (hasAny(const ['authorization', 'cookie']))
    out = out.replaceAllMapped(
      _rx(
        // Build 2225 (Low C-L2): proxyAuthorization /
        // Proxy-Authorization and authorization/cookie
        // tails (authorizationValue:, cookie.2:) take
        // the whole header value too.
        // Build 2227 (Low C-L4): compound forms —
        // myCookie / sessionCookie / xAuthorization
        // / cookiePolicy / authCookie took only the
        // first word (or nothing); the whole line
        // is the header value, prose values stay.
        r'\b([A-Za-z0-9_-]{0,64}?(?:proxy[-_]?authorization|authorization|set-cookie|cookie)[A-Za-z0-9_-]{0,32}?(?:[_./-]{0,2}\d+|[_./-]{0,2}(?:value|text|string|data|info|content|raw|blob|field|entry|item|list|array|id|hash|code|material))*(?:(?:\s*\.)+\d*)*s?)(\s*[:=：]\s*)'
        r'(?!\s*(?:required|missing|empty|none|failed|error|'
        r'invalid|expired)\b)'
        r'''(?:"[^"\n]*"|'[^'\n]*'|[^\n}\]]+)''',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Build 2226 (Low C-L7): cookie/auth keyword-then
  // takes the WHOLE rest of the line — 'cookie
  // hunter extra words' and 'authorization Token
  // abc extra' left every word after the first.
  // Prose values stay.
  if (hasAny(const ['authorization', 'cookie']))
    out = out.replaceAllMapped(
      _rx(
        r'\b([A-Za-z0-9_-]{0,64}?(?:proxy[-_]?authorization|authorization|set-cookie|cookie)[A-Za-z0-9_-]{0,32}?(?:[_./-]{0,2}\d+|[_./-]{0,2}(?:value|text|string|data|info|content|raw|blob|field|entry|item|list|array|id|hash|code|material))*(?:(?:\s*\.)+\d*)*s?)(\s+(?:is\s+)?)'
        r'(?!(?:is|the|a|an|not|missing|empty|none|failed|'
        r'error|required|invalid|expired|check|'
        r'verification|authentication|header|headers|'
        r'connected|disconnected|reset|recovery|change|'
        r'update|field|input|prompt|dialog|screen|page|'
        r'settings|setup|config|info|details|mode|type|'
        r'enabled|disabled|policy|updated|accepted|consent|banner|notice|jar|store|management|handling|usage|law|rules|preferences)\b)'
        r'[^\n}\]]+',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Build 2216 (Medium C1): headers[Authorization]=
  // Token abc — the credential hides behind a bracket
  // segment and the value is scheme+credential, so the
  // whole value goes like the plain header shape.
  if (hasContainer)
    out = out.replaceAllMapped(
      _rx(
        // Build 2218 (Low C1): the header name may be
        // quoted (headers['Authorization']) and indexed
        // again (headers[Authorization][0]).
        // Build 2224 (Low C3): full container family
        // in text — double suffixes, prefixed
        // names (myHeaders2), dotted segments
        // (headers.list[…]).
        '\\b($headerContainer(?:\\[\\s*[\'"]?|\\.\\s*[\'"]?)(?:proxy[-_]?authorization|authorization|set-cookie|cookie)[\'"]?\\s*\\]?'
        '$indexSegment*)'
        r'(\s*[:=：]\s*)'
        r'''(?:"[^"\n]*"|'[^'\n]*'|[^\n}\]]+)''',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Build 2217 (Low C1): headers[X-Api-Key]=… (and the
  // dotted form) — a credential header behind the
  // headers container that is not Authorization/Cookie.
  // Single value only: the rest of the line is log prose.
  if (hasContainer)
    out = out.replaceAllMapped(
      _rx(
        // Build 2218 (Low C1): quoted header name and a
        // trailing index (headers['X-Api-Key'],
        // headers[X-Api-Key][0]) — same leak, one bracket
        // further out.
        "\\b($headerContainer(?:\\[\\s*['\"]?|\\.\\s*['\"]?)$secretKeywordAssign['\"]?\\s*\\]?$indexSegment*)"
        '(\\s*[:=：]\\s*)'
        '(?:"[^"\\n]*"|\'[^\'\\n]*\'|[^\\s,}\\]]+)',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Build 2225 (Low C-L3): a bare container
  // assignment (headersBox: Token abc, vault: x)
  // takes the whole value like a header line.
  if (hasContainer)
    out = out.replaceAllMapped(
      _rx(
        '\\b($headerContainer)(\\s*[:=：]\\s*)'
                '(?!\\s*(?:required|missing|empty|none|failed|error|invalid|expired)\\b)'
                '(?:"[^"\\n]*"|' +
            "'" +
            '[^' +
            "'" +
            '\\n]*' +
            "'" +
            '|[^\\n}\\]]+)',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Build 2225 (Low C-L3): container keyword-then —
  // 'headersVault hunter', 'box[Authorization]
  // hunter', 'headers[Proxy-Authorization] hunter'
  // leaked the value (assignment shapes above need
  // [:=]). Prose values stay.
  if (hasContainer)
    out = out.replaceAllMapped(
      _rx(
        '\\b($headerContainer'
        '(?:\\[\\s*[\'"]?(?:proxy[-_]?authorization|authorization|set-cookie|cookie|$secretKeyword)[\'"]?\\s*\\]?$indexSegment*'
        '|\\.\\s*[\'"]?(?:proxy[-_]?authorization|authorization|set-cookie|cookie)[\'"]?)?)'
        '($keywordThenSep)[\'"]?'
        '(?!(?:is|the|a|an|not|missing|empty|none|failed|error|'
        'required|invalid|expired|check|verification|authentication|'
        'connected|disconnected|reset|recovery|change|update|field|'
        'input|prompt|dialog|screen|page|settings|setup|config|info|'
        'details|mode|type|enabled|disabled|header|headers|authorization|cookie)\\b)'
        '[A-Za-z0-9._~+/=-]+[\'"]?',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Build 2218 (Low C1): a quoted key, bare or inside
  // brackets — ['password']=…, "password"[0]=…,
  // x['token'].value: … — the keyword patterns anchor
  // on a word boundary the quote breaks, so these
  // leaked whole. Assignment and keyword-then shapes;
  // the prose stoplist keeps '"password" reset' whole.
  // Build 2219 (Low C2): 'token[0]' hunter — the index
  // inside the quotes leaked whole.
  // Build 2222 (Low C2): markdown/angle wrappers —
  // *token* x, _token_ x, <token> x leaked whole.
  if (hasQuote && hasStem)
    out = out.replaceAllMapped(
      _rx(
        '($quotedSecretKeyAssign$indexSegment*)'
        '(\\s*[:=：]\\s*)'
        '(?:"[^"\\n]*"|\'[^\'\\n]*\'|[^\\s,}\\]]+)',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  if (hasQuote && hasStem)
    out = out.replaceAllMapped(
      _rx(
        '($quotedSecretKey$indexSegment*)'
        '($keywordThenSep)[\'"]?'
        '(?!(?:is|the|a|an|not|missing|empty|none|failed|error|'
        'required|invalid|expired|mismatch|check|verification|'
        'authentication|connected|disconnected|reset|recovery|'
        'change|changed|update|updated|field|input|prompt|'
        'dialog|screen|page|settings|setup|config|info|information|'
        'details|mode|type|token|password|secret|auth|key|user|'
        'username|session|cookie|pin|uuid|pass|psk|bearer|basic|'
        'credential|login|otp|seed|signature|value|values|mnemonic|phrase|preshared|authstr|accesscode|securitycode|backupcode|recoverycode|onetimecode|seedphrase|recoveryphrase|backupphrase|backupwords|backupword|walletwords|walletseed|secretphrase|secretwords|secretquestion|securityquestion|hintanswer|questionanswer|secretanswer|securityanswer|mfa|twofactor|verification|credentials|question|hint|wallet|enabled|disabled|authenticator|smscode|emailcode|confirmationcode|confirmcode|activationcode|invitecode|jwt|csrf|xsrf|keystore|challengeanswer|recoveryanswer|backupanswer|memorableword|passkey|passkeys|onetime|deviceid|androidid|imei|serial|macaddress|ssid|bssid|privateexponent|proxyauthorization|jwk|macaddr|hardwareid|advertisingid|advertisingidentifier|gaid|idfa|idfv|devicename|serialnumber|deviceserial|imsi|iccid|bluetoothmac|wifimac|ethernetmac|installationid|instanceid|vendorid|number|app|code|word|words|answer|id|address|name|redacted)\\b)'
        '[A-Za-z0-9._~+/=-]+[\'"]?(?!\\s*\\]\\s*[:=])',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Multi-word quoted value, assignment shape.
  if (hasQuote && hasStem)
    out = out.replaceAllMapped(
      _rx(
        '\\b(?!(?:authorization|set-cookie|cookie)\\b)'
        '($secretKeywordIndexedAssign)(?![A-Za-z0-9])(\\s*[:=：]\\s*)'
        '(?:"[^"\\n]*"|\'[^\'\\n]*\')',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Multi-word quoted value, keyword-then shape.
  if (hasQuote && hasStem)
    out = out.replaceAllMapped(
      _rx(
        '\\b(?!(?:authorization|set-cookie|cookie)\\b)'
        '($secretKeywordIndexed|bearer|basic)(?![A-Za-z0-9])($keywordThenSep)'
        '(?:"[^"\\n]*"|\'[^\'\\n]*\')(?!\\s*\\]\\s*[:=])',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // key=value / key: value secret assignments. Build
  // 2213 (rescan 2212 Medium): the value may be QUOTED
  // (password: 'hunter2') — the quote goes with it.
  if (hasStem && hasAny(const [':', '=', '：']))
    out = out.replaceAllMapped(
      _rx(
        '\\b(?!(?:authorization|set-cookie|cookie)\\b)'
        '($secretKeywordIndexedAssign)(\\s*[:=：]\\s*)'
        '(?:[\'"]?\\S+)',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Build 2219 (rescan 2218 Low C2): NO word boundary
  // after an indexed keyword — token[0] hunter /
  // password[0] hunter leaked whole because the
  // boundary does not hold between ] and a space.
  // The lookahead still stops tokenize/passwords
  // matching a keyword prefix.
  // Build 2212 (M4): a short secret WITHOUT key= — the
  // keyword-then-value shape ("password hunter2",
  // "token is abc", "Bearer xyz") survived every pattern
  // above. Common prose words after the keyword stay.
  // Build 2213: a QUOTED value (password 'hunter2') is
  // the same shape — the quote used to break the value
  // class and leak it whole.
  if (hasStem)
    out = out.replaceAllMapped(
      _rx(
        // Build 2225 (Low C-L2): cookie/set-cookie/
        // authorization keyword-then values redact
        // too — the exclusion left 'cookie hunter'
        // standing; the prose stoplist still guards.
        '\\b($secretKeywordIndexed|bearer|basic)(?![A-Za-z0-9])($keywordThenSep)[\'"]?'
        '(?!(?:is|the|a|an|not|missing|empty|none|failed|error|'
        'required|invalid|expired|mismatch|check|verification|'
        'authentication|connected|disconnected|clicked|opened|ended|began|started|'
        'closed|was|has|had|can|cannot|must|should|will|would|'
        'entered|typed|provided|supplied|name|agent|interface|'
        'manual|guide|account|rotation|exchange|pair|file|store|'
        'management|policy|reset|recovery|change|changed|update|'
        'updated|field|input|prompt|dialog|screen|page|settings|setup|'
        'config|info|information|details|mode|type|token|password|'
        'secret|auth|key|user|username|session|cookie|pin|uuid|pass|'
        'psk|bearer|basic|credential|login|otp|seed|signature|mnemonic|phrase|preshared|authstr|accesscode|securitycode|backupcode|recoverycode|onetimecode|seedphrase|recoveryphrase|backupphrase|backupwords|backupword|walletwords|walletseed|secretphrase|secretwords|secretquestion|securityquestion|hintanswer|questionanswer|secretanswer|securityanswer|mfa|twofactor|verification|credentials|question|hint|wallet|enabled|disabled|authenticator|smscode|emailcode|confirmationcode|confirmcode|activationcode|invitecode|jwt|csrf|xsrf|keystore|challengeanswer|recoveryanswer|backupanswer|memorableword|passkey|passkeys|onetime|deviceid|androidid|imei|serial|macaddress|ssid|bssid|privateexponent|proxyauthorization|jwk|macaddr|hardwareid|advertisingid|advertisingidentifier|gaid|idfa|idfv|devicename|serialnumber|deviceserial|imsi|iccid|bluetoothmac|wifimac|ethernetmac|installationid|instanceid|vendorid|number|app|code|word|words|answer|id|address|name|value|values|hash|material|text|string|data|content|raw|blob|field|entry|item|list|array|redacted)\\b)'
        '[A-Za-z0-9._~+/=-]+[\'"]?(?!\\s*\\]\\s*[:=])',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted>',
    );
  // Hostnames (any dotted name with a letter TLD). Build
  // 2205 repair: our own bundle section names (xray.log)
  // and other plain file names are not hosts — a file
  // extension is never a TLD here.
  if (lowerOut.contains('.'))
    out = out.replaceAllMapped(
      _rx(r'\b(?:[a-zA-Z0-9-]+\.)+([a-zA-Z]{2,})(?::\d+)?\b'),
      (m) {
        // Build 2218 (Low C1): password.value / token.id
        // is a credential member access, not a hostname —
        // its value already redacted above; eating the
        // key as a host only hid which field leaked.
        final labels = m[0]!.toLowerCase().split('.');
        if (labels.length == 2 && labels[0] == 'headers') {
          return m[0]!;
        }
        if (labels.length == 2 &&
            const {
              'value',
              'id',
              'hash',
              'code',
              'material',
              'text',
              'string',
              'data',
              'info',
              'content',
              'raw',
              'blob',
              'field',
              'entry',
              'item',
              'list',
              'array',
            }.contains(labels[1]) &&
            _rx(
              r'(?:password|passwd|passphrase|passcode|credential|cred|login|bearer|basic|signature|seed|otp|token|secret|session|auth|cookie|pin|uuid|pass|psk|key|username|user|mnemonic|mnemonicphrase|mnemonicwords|seedphrase|seedwords|recoveryphrase|recoverywords|backupphrase|preshared|authstr|authstring|accesscode|securitycode|backupcode|recoverycode|onetimecode|credentials|passwords|secretanswer|mfacode|twofactorcode|verificationcode|resetcode|securityanswer|backupwords|backupword|walletwords|walletseed|secretphrase|secretwords|secretquestion|securityquestion|hintanswer|questionanswer|mfa|twofactor|verification|authenticator|smscode|emailcode|confirmationcode|confirmcode|activationcode|invitecode|jwt|csrf|xsrf|keystore|challengeanswer|recoveryanswer|backupanswer|memorableword|passkey|passkeys|onetime|deviceid|androidid|imei|serial|macaddress|ssid|bssid|privateexponent|proxyauthorization|jwk|macaddr|hardwareid|advertisingid|gaid|idfa|idfv|devicename|serialnumber|imsi|iccid)s?$',
            ).hasMatch(labels[0])) {
          return m[0]!;
        }
        return const {
              'log',
              'txt',
              'json',
              'md',
              'yaml',
              'yml',
              'dat',
              'db',
            }.contains(m[1]!.toLowerCase())
            ? m[0]!
            : '<redacted-host>';
      },
    );
  // Build 2212 (M4): single-label hostnames — no dot, so
  // the dotted pattern above never saw them ("dial tcp
  // myserver:443", "accepted tcp:node1:8443", "host
  // router-1"). Destination contexts only, so ordinary
  // prose keeps its words: a tcp/udp prefix, a host:port
  // shape, or a destination keyword followed by a label.
  // Build 2213 (rescan 2212 Medium): the label need not
  // carry a digit/hyphen — "connected to myserver",
  // "server: myserver", "host myserver" and "via
  // gateway" all leaked under the digit/hyphen demand.
  // Plain labels redact now; the prose stoplist keeps
  // "host unreachable" / "server error" / "via tunnel"
  // readable, and a keyword word itself is never the
  // label ("remote host myserver" redacts myserver).
  if (hasAny(const ['tcp:', 'udp:']))
    out = out.replaceAllMapped(
      _rx(r'\b(tcp|udp):([a-zA-Z][a-zA-Z0-9-]*)(:\d{1,5})?\b'),
      (m) => '${m[1]}:<redacted-host>',
    );
  if (lowerOut.contains(':'))
    out = out.replaceAll(
      _rx(
        r'\b(?!(?:code|error|status|phase|build|version|port|count|level|type|mode|exit|http|https):)[a-zA-Z][a-zA-Z0-9-]*[a-zA-Z0-9]:\d{2,5}\b',
        caseSensitive: false,
      ),
      '<redacted-host>',
    );
  // Build 2217 (Low C3): relay joins the destination
  // keywords — a Mozilla relay named by single label
  // ("relay myrelay", "relay: myrelay") rode shares whole.
  // Build 2226 (Low C-L5): a BARE arrow names its
  // destination — '=> myhost', '->myhost',
  // '→myhost' leaked whole.
  if (hasAny(const [
    '->',
    '=>',
    '→',
    '⇒',
    '⟶',
    '⟹',
    '➜',
    '➔',
    '➡',
    '⮕',
    '↦',
    '⇨',
    '—>',
    '–>',
  ]))
    out = out.replaceAllMapped(
      _rx(
        // Build 2227 (Low C-L3): arrow variants —
        // ⟶ ⟹ ➜ ➔ ➙ ➡ ⮕ ↦ ⇨ ⇾ ⟼ ⤇, ->> and
        // em/en-dash arrows named a destination
        // the four-arrow set never saw.
        r'(->+|=>+|→|⇒|⟶|⟹|⟼|➜|➔|➙|➡|⮕|↦|⇨|⇾|⤇|—>|–>)(\s*)'
        r'(?!(?:is|the|a|an|not|no|error|failed|failure|unreachable|timeout|timed|refused|closed|reset|down|up|ok|ready|started|stopped|changed|unknown|missing|empty|none|invalid|check|verification|authentication|tunnel|internet|network|proxy|direct|local|connection|code|settings|config|resolution|lookup|query|leak|over|connected|disconnected|online|offline)\b)'
        r'([a-zA-Z][a-zA-Z0-9_-]*)',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}<redacted-host>',
    );
  if (hasDest)
    out = out.replaceAllMapped(
      _rx(
        // Build 2218 (rescan 2217 Low C4): relay in its
        // other shapes — plural/digit keyword (relays: x,
        // relay2 x, relay-2 x), parenthesised/bracketed
        // label (relay (x), relay [x]) and arrow forms
        // (relay -> x, relay->x) all leaked the label.
        // The opener/closer ride the capture so the line
        // keeps its shape; the stoplist keeps prose
        // ('relay (failed)') whole.
        // Build 2219 (rescan 2218 Low C3): relay=>x,
        // relay => x, relay ( x), relay [ x] and
        // relay#2 x leaked — the => separator, space
        // after the opener, and the #n suffix join.
        // Build 2221 (Low C1 + C5): relay dash-attached /
        // backtick / 2: / #2-dash / hash-space shapes;
        // dns joins the destination keywords.
        r"""\b(host|server|endpoint|address|sni|domain|dns|dial|connecting to|connected to|accepted|via|gateway|peer|upstream|target|destination|remote|resolver|nameserver|hostname|fqdn|exit[-_]?node|node|bootstrap|remote[-_]?dns|local[-_]?dns|dns[-_]?server|relays?(?:[-_#]?\d+|\s*[\[(]\s*\d+\s*[\])])?|->+|→|⟶|⟹|➜|➔|➡|⮕|↦|⇨)(\s*(?:=+\s*>\s*|:=\s*|[:=：]\s*|->+\s*|→\s*|⟶\s*|⟹\s*|➜\s*|➔\s*|➡\s*|⮕\s*|↦\s*|⇨\s*|[-—–]\s*|[/|#@~+%&^$!?]\s*)|\s*#\s*\d+\s*(?:=+\s*>\s*|:=\s*|[:=：]\s*|->+\s*|→\s*|⟶\s*|⟹\s*|➜\s*|➔\s*|➡\s*|⮕\s*|↦\s*|⇨\s*|[-—–]\s*|[/|#@~+%&^$!?]\s*)?|\s+\d+\s*[:=：]\s*|\s+\d+\s+|\s+)((?:['"`(\[]\s*)?)(?!(?:is|the|a|an|not|no|error|failed|failure|unreachable|timeout|timed|refused|closed|reset|down|up|ok|ready|started|stopped|changed|unknown|missing|empty|none|invalid|check|verification|authentication|tunnel|internet|network|proxy|direct|local|connection|code|tcp|udp|host|server|endpoint|address|sni|domain|dns|peer|node|target|destination|upstream|remote|relays?|settings|config|resolution|lookup|query|leak|over|connected|disconnected|online|offline|resolver|nameserver|hostname|fqdn|bootstrap|exitnode|remotedns|localdns|dnsserver)\b)([a-zA-Z][a-zA-Z0-9_-]*)(['")`\]]?)""",
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}${m[3]}<redacted-host>${m[5]}',
    );
  // Long opaque tokens (hex/base64/base64url, 24+ chars).
  out = out.replaceAll(_rx(r'\b[A-Za-z0-9_+/=-]{24,}\b'), '<redacted>');
  return out;
}

/// Build 2217 (rescan 2216 Medium C2 + Low C2): which
/// vault keys are orphans — profile/subscription secret
/// blobs and URnetwork account keys whose owner no longer
/// exists. The native vault maps a key to a file name by
/// replacing every character outside [A-Za-z0-9._-] with
/// '_' (OpenVpnVault.secretFile), so the enumeration
/// returns the SANITIZED name: a live profile with an
/// exotic id ('a/b', 'a:b' — a restored or hand-edited
/// store) compared raw against its sanitized blob name
/// read as an orphan and the sweep deleted the LIVE
/// blob. Live ids sanitize the same way before compare.
/// A null [liveUrAccountIds] skips the UR keys entirely
/// (the caller could not prove the account list's truth).
List<String> vaultOrphanKeys(
  Iterable<String> keys, {
  required Set<String> liveProfileIds,
  required Set<String> liveSubscriptionIds,
  Set<String>? liveUrAccountIds,
}) {
  String sanitized(String id) => id.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  // Build 2221 (Low C6): a live exotic id owns BOTH
  // its legacy sanitized blob name (migration
  // fallback, deleted after the first new-key write)
  // and its hash-suffixed key.
  final liveProfiles = {
    for (final id in liveProfileIds) ...[
      sanitized(id),
      profileSecretsVaultKey(id).substring(16),
    ],
  };
  final liveSubs = {
    for (final id in liveSubscriptionIds) ...[
      sanitized(id),
      subscriptionSecretsVaultKey(id).substring(21),
    ],
  };
  final liveUr = liveUrAccountIds?.map(sanitized).toSet();
  final orphans = <String>[];
  for (final key in keys) {
    if (key.startsWith('profile_secrets_')) {
      if (!liveProfiles.contains(key.substring(16))) orphans.add(key);
    } else if (key.startsWith('subscription_secrets_')) {
      if (!liveSubs.contains(key.substring(21))) orphans.add(key);
    } else if (liveUr != null && key.startsWith('urnetwork_api_key_')) {
      if (!liveUr.contains(key.substring(18))) orphans.add(key);
    } else if (liveUr != null && key.startsWith('urnetwork_client_jwt_')) {
      if (!liveUr.contains(key.substring(21))) orphans.add(key);
    }
  }
  return orphans;
}
