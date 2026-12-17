/// Build 2208 round 4 (rescan LB8R3-2): the startup
/// scrub for legacy raw-SSID network keys.
///
/// Round 3 (LB8R2-2) made each per-network store hash
/// its legacy `wifi:<SSID>` keys when it LOADS — but
/// the WARP learning book, the cfnet strategy store and
/// the WG endpoint memory all load lazily (a WARP/WG
/// connect, a user-started Doctor run), so a user who
/// never touches that feature again kept the plaintext
/// SSID on disk indefinitely, and a damaged file
/// quarantined to `.corrupt` / `.corrupt.1` (or a stale
/// cfnet `.bak`, or a `.tmp` left by a killed write)
/// kept it forever: nothing ever loaded those again.
///
/// This scrub runs once at Android startup, awaited
/// before any controller or feature load can race it,
/// over every store known to carry a per-network key —
/// the three lazy stores above plus the Xray store,
/// its stats sidecar and the Psiphon store (whose load
/// paths already migrate their main files, but whose
/// quarantine/backup siblings nothing re-reads) — and
/// each store's `.bak` / `.corrupt` / `.corrupt.1` /
/// `.tmp` siblings. The app-settings document rides
/// along for its siblings: a quarantined copy's legacy
/// plaintext `trusted_ssids` list is cleared there
/// (the main document's list is left exactly as found
/// — AppSettings.load migrates it into the vault, and
/// deleting it first would lose it if the vault write
/// then failed).
///
/// Shape rules, per file:
///  - A clean file (no raw `wifi:` token — hashed keys
///    do not count) is not decoded and not rewritten:
///    a byte precheck only, so the multi-MB Xray store
///    costs one read and no re-encode on a normal start.
///  - A parseable document is scrubbed structurally:
///    every map key that is a raw SSID key hashes, and
///    a `networkKey` string value hashes; every other
///    field — including a foreign/newer version — is
///    preserved. A raw key colliding with its hashed
///    twin merges (maps merge leaf-wise, the later
///    entry wins a shared leaf), the round-3 load
///    doctrine, so no learned record is dropped.
///  - An unparseable (damaged/truncated) file is
///    scrubbed textually, string-aware: complete JSON
///    string tokens of the exact `"wifi:<SSID>"` shape
///    hash in place and every other byte is preserved
///    exactly (the evidence shape of a quarantined
///    file survives; only the SSID leaves). Round 5
///    (LB8R4-1b/c) closed the two textual residuals: a
///    token truncated mid-string (SSID fully present,
///    closing quote gone) hashes too, and a trusted
///    SSID containing `]` no longer ends the list
///    early — the list scan tracks strings and depth
///    instead of stopping at the first `]`.
///  - A rewrite is atomic (tmp + flush + rename, the
///    AtomicJsonStore write) and restores the file's
///    mtime, so freshness judgements that compare store
///    mtimes (the stats-sidecar overlay) judge the
///    scrubbed file exactly as they judged the original.
///  - Best-effort throughout and never throws: an
///    unreadable file is left for the next startup, and
///    the round-3 load-path migration remains the
///    backstop for anything this pass cannot reach.
///    Nothing is logged — the scrub must not become a
///    place an SSID is recorded.
///
/// Round 5 (rescan r4 lane D I2): a stat latch. The
/// round-4 shape re-read and byte-scanned all 35 paths
/// on every cold start forever, and an unchangeable
/// `"wifi:` token (a server remark literally named
/// `wifi:home`, a value in a field that is neither a
/// map key nor `networkKey`) repeated a full
/// decode+walk of a multi-MB store pre-first-frame on
/// every start. Now a file proven clean, scrubbed or
/// unchangeable is latched on (size, mtime) in
/// `.ssid-scrub-latch.json` beside app-settings (paths
/// and stats only — no SSID, no content), and a later
/// start whose stat still matches skips the read
/// entirely. The security property survives: a new or
/// changed sibling — any app write, restore or fresh
/// quarantine — changes size or mtime and is visited
/// again; only a replacement preserving BOTH size and
/// mtime to the millisecond would be skipped, and no
/// app path writes these stores that way (the scrub's
/// own mtime restore is latched AFTER the rewrite, on
/// the scrubbed bytes). A failed file is never
/// latched, so it retries next startup. The
/// app-settings main document latching does not stall
/// its vault migration: AppSettings.load reads that
/// file itself on every start regardless.
library;

import 'dart:convert';
import 'dart:io';

import '../atomic_json_store.dart';
import 'network_key.dart';

/// The sibling suffixes a store file can leave behind:
/// the cfnet donor `.bak`, AtomicJsonStore's quarantine
/// pair, and the atomic-write `.tmp` a killed process
/// can strand.
const _siblingSuffixes = ['.bak', '.corrupt', '.corrupt.1', '.tmp'];

/// Every file the startup scrub visits for the Android
/// [dataDir] (AndroidCore.dataDir — the core's folder;
/// the engine stores live in its parent, filesDir, the
/// shape every store's own path builder uses).
/// Exposed for tests.
List<File> legacySsidScrubTargets(String dataDir) {
  if (dataDir.isEmpty) return const [];
  final filesDir = File(dataDir).parent.path;
  final bases = [
    // The three lazy stores (LB8R3-2's named harm).
    '$filesDir/warp/learning.json',
    '$filesDir/cfnet/strategy_store.json',
    '$filesDir/wg_endpoint_memory.json',
    // Eager-load stores: their mains migrate on load,
    // their siblings never re-load.
    '$filesDir/xray/state.json',
    '$filesDir/xray/stats.json',
    '$filesDir/psiphon/state.json',
    // App settings: siblings carry the legacy trusted
    // list; the main document is visited for wifi keys
    // only (see the library doc).
    '$dataDir/app-settings.json',
  ];
  return [
    for (final base in bases) ...[
      File(base),
      for (final suffix in _siblingSuffixes) File('$base$suffix'),
    ],
  ];
}

/// Runs the startup scrub over [legacySsidScrubTargets]
/// and returns how many files were rewritten. Never
/// throws. Files latched clean/unchangeable on
/// (size, mtime) by a previous start are stat-only
/// (I2, see the library doc).
Future<int> scrubLegacySsidStoresAtStartup(String dataDir) async {
  if (dataDir.isEmpty) return 0;
  final filesDir = File(dataDir).parent.path;
  final latchFile = File('$dataDir/.ssid-scrub-latch.json');
  final latch = await _readLatch(latchFile);
  var latchChanged = false;
  var scrubbed = 0;
  for (final file in legacySsidScrubTargets(dataDir)) {
    final key = _latchKey(file, filesDir);
    final FileStat stat;
    try {
      stat = await file.stat();
    } catch (_) {
      continue;
    }
    if (stat.type == FileSystemEntityType.notFound) {
      if (latch.remove(key) != null) latchChanged = true;
      continue;
    }
    final latched = latch[key];
    if (latched != null &&
        latched[0] == stat.size &&
        latched[1] == stat.modified.millisecondsSinceEpoch) {
      continue; // proven clean/unchangeable, unchanged
    }
    final outcome = await _scrubFile(file);
    if (outcome == _ScrubOutcome.failed) continue;
    if (outcome == _ScrubOutcome.rewritten) scrubbed++;
    // Latch the POST-scrub stat (a rewrite restores the
    // original mtime, so this records the scrubbed
    // bytes under that mtime). Nothing writes these
    // stores between the scrub and this stat — the
    // pass runs before controllers load.
    try {
      final post = await file.stat();
      if (post.type == FileSystemEntityType.notFound) {
        if (latch.remove(key) != null) latchChanged = true;
      } else {
        latch[key] = [post.size, post.modified.millisecondsSinceEpoch];
        latchChanged = true;
      }
    } catch (_) {}
  }
  if (latchChanged) {
    try {
      await AtomicJsonStore.writeBytes(
        latchFile,
        utf8.encode(jsonEncode({'v': 1, 'files': latch})),
      );
    } catch (_) {
      // A lost latch costs one full rescan next start.
    }
  }
  return scrubbed;
}

/// Latch key: the target path relative to filesDir
/// (stable across installs), absolute as a fallback
/// when a target sits outside it.
String _latchKey(File file, String filesDir) {
  final prefix = '$filesDir/';
  return file.path.startsWith(prefix)
      ? file.path.substring(prefix.length)
      : file.path;
}

/// Reads the latch; any damage reads as empty (one
/// full rescan, then it is rewritten).
Future<Map<String, List<int>>> _readLatch(File latchFile) async {
  try {
    final doc = jsonDecode(await latchFile.readAsString());
    if (doc is! Map) return {};
    final files = doc['files'];
    if (files is! Map) return {};
    return {
      for (final e in files.entries)
        if (e.value is List &&
            (e.value as List).length == 2 &&
            (e.value as List).every((v) => v is num))
          e.key.toString(): [
            ((e.value as List)[0] as num).toInt(),
            ((e.value as List)[1] as num).toInt(),
          ],
    };
  } catch (_) {
    return {};
  }
}

enum _ScrubOutcome { rewritten, clean, failed }

/// Scrubs one store file (or sibling) in place; true
/// when the file was rewritten. Never throws. A direct
/// call always visits the file — the latch belongs to
/// the startup pass only.
Future<bool> scrubLegacySsidFile(File file) async =>
    await _scrubFile(file) == _ScrubOutcome.rewritten;

Future<_ScrubOutcome> _scrubFile(File file) async {
  try {
    final type = await FileSystemEntity.type(file.path);
    if (type == FileSystemEntityType.notFound) {
      return _ScrubOutcome.clean;
    }
    // A directory (or other non-file) where a store
    // belongs is unreadable, not clean: never latched,
    // retried next startup.
    if (type != FileSystemEntityType.file) return _ScrubOutcome.failed;
    final bytes = await file.readAsBytes();
    // The app-settings main document keeps its legacy
    // trusted list for the vault migration; every
    // sibling of it is evidence nobody loads, so the
    // list is cleared there.
    final clearTrustedSsids =
        file.path.contains('app-settings.json') &&
        !file.path.endsWith('app-settings.json');
    if (!_mayContainLegacySsid(bytes, clearTrustedSsids)) {
      return _ScrubOutcome.clean;
    }
    final modified = (await file.stat()).modified;

    List<int>? rewritten;
    try {
      final doc = jsonDecode(utf8.decode(bytes));
      final (scrubbed, changed) = _scrubValue(doc);
      var docChanged = changed;
      if (clearTrustedSsids && scrubbed is Map) {
        final trusted = scrubbed['trusted_ssids'];
        if ((trusted is List && trusted.isNotEmpty) ||
            (trusted is String && trusted.isNotEmpty)) {
          scrubbed['trusted_ssids'] = const <String>[];
          docChanged = true;
        }
      }
      if (docChanged) rewritten = utf8.encode(jsonEncode(scrubbed));
    } catch (_) {
      // Damaged/truncated: the textual token scrub.
      rewritten = _scrubDamagedBytes(bytes, clearTrustedSsids);
    }
    // Unchangeable (false-positive token): clean for
    // latch purposes — the I2 repeat-decode shape.
    if (rewritten == null) return _ScrubOutcome.clean;
    await AtomicJsonStore.writeBytes(file, rewritten);
    try {
      await file.setLastModified(modified);
    } catch (_) {
      // Freshness is judged on mtime only for the stats
      // sidecar; a failed restore there costs one stale
      // judgement, never data.
    }
    return _ScrubOutcome.rewritten;
  } catch (_) {
    // Unreadable / unwritable: left exactly as found,
    // retried next startup (never latched); the
    // load-path migration is the backstop.
    return _ScrubOutcome.failed;
  }
}

/// Byte precheck: is there a `"wifi:` token that is not
/// already the hashed shape, or (siblings only) a
/// `trusted_ssids` field? Pure byte scan — no decode
/// of a clean multi-MB store.
bool _mayContainLegacySsid(List<int> bytes, bool clearTrustedSsids) {
  const needle = '"wifi:';
  for (var i = 0; i + needle.length <= bytes.length; i++) {
    if (bytes[i] != 0x22) continue; // "
    var match = true;
    for (var j = 1; j < needle.length; j++) {
      if (bytes[i + j] != needle.codeUnitAt(j)) {
        match = false;
        break;
      }
    }
    if (!match) continue;
    // Already hashed: "wifi:h:<64 lowercase hex>"
    final rest = i + needle.length;
    if (rest + 67 <= bytes.length &&
        bytes[rest] == 0x68 && // h
        bytes[rest + 1] == 0x3A && // :
        bytes[rest + 66] == 0x22) {
      var hex = true;
      for (var k = rest + 2; k < rest + 66; k++) {
        final c = bytes[k];
        if (!((c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x66))) {
          hex = false;
          break;
        }
      }
      if (hex) continue;
    }
    // "wifi:" alone (the coarse key) names no place.
    if (rest < bytes.length && bytes[rest] == 0x22) continue;
    return true;
  }
  if (clearTrustedSsids) {
    // Only a NON-EMPTY trusted value counts: an empty
    // list (the already-cleared shape) must not trigger
    // a decode — round 4 rewrote it content-identically
    // on every startup (rescan r4 lane B minor / I2).
    const trusted = '"trusted_ssids"';
    outer:
    for (var i = 0; i + trusted.length <= bytes.length; i++) {
      for (var j = 0; j < trusted.length; j++) {
        if (bytes[i + j] != trusted.codeUnitAt(j)) continue outer;
      }
      var k = i + trusted.length;
      while (k < bytes.length && _isJsonWs(bytes[k])) {
        k++;
      }
      if (k >= bytes.length || bytes[k] != 0x3A) continue; // :
      k++;
      while (k < bytes.length && _isJsonWs(bytes[k])) {
        k++;
      }
      if (k >= bytes.length) continue;
      if (bytes[k] == 0x5B) {
        // '[' — empty when the next non-ws byte is ']'.
        var m = k + 1;
        while (m < bytes.length && _isJsonWs(bytes[m])) {
          m++;
        }
        if (m < bytes.length && bytes[m] != 0x5D) return true;
      } else if (bytes[k] == 0x22) {
        // A string value: non-empty when not `""`.
        if (k + 1 < bytes.length && bytes[k + 1] != 0x22) return true;
      }
    }
  }
  return false;
}

bool _isJsonWs(int b) => b == 0x20 || b == 0x09 || b == 0x0A || b == 0x0D;

/// Allocation-free need check for [_scrubValue]: any
/// raw SSID map key or `networkKey` value anywhere.
bool _needsScrub(Object? value, {String? field}) {
  if (value is Map) {
    for (final entry in value.entries) {
      final key = entry.key.toString();
      if (isPlaintextSsidNetworkKey(key)) return true;
      if (_needsScrub(entry.value, field: key)) return true;
    }
    return false;
  }
  if (value is List) {
    for (final item in value) {
      if (_needsScrub(item)) return true;
    }
    return false;
  }
  return value is String &&
      field == 'networkKey' &&
      isPlaintextSsidNetworkKey(value);
}

/// Structural scrub of a decoded document: raw SSID map
/// keys hash (collisions merge), `networkKey` string
/// values hash, everything else preserved. Returns the
/// scrubbed value and whether anything changed.
(Object?, bool) _scrubValue(Object? value, {String? field}) {
  // I2: the false-positive shape (a `"wifi:` token the
  // scrub cannot change) used to allocate a fresh
  // map/list copy of the whole document before finding
  // nothing to do. Prove need first, allocation-free;
  // an unchanged document returns as-is. A changed one
  // walks twice — a one-time migration cost.
  if (!_needsScrub(value, field: field)) return (value, false);
  if (value is Map) {
    var changed = false;
    final out = <String, Object?>{};
    for (final entry in value.entries) {
      final rawKey = entry.key.toString();
      final key = isPlaintextSsidNetworkKey(rawKey)
          ? persistedNetworkKey(rawKey)
          : rawKey;
      if (key != rawKey) changed = true;
      final (scrubbed, entryChanged) = _scrubValue(entry.value, field: rawKey);
      if (entryChanged) changed = true;
      final existing = out[key];
      if (existing == null && !out.containsKey(key)) {
        out[key] = scrubbed;
      } else {
        // Raw key and hashed twin both present (or a
        // duplicate): merge maps leaf-wise, later wins.
        out[key] = _merge(existing, scrubbed);
        changed = true;
      }
    }
    return (out, changed);
  }
  if (value is List) {
    var changed = false;
    final out = <Object?>[];
    for (final item in value) {
      final (scrubbed, itemChanged) = _scrubValue(item);
      if (itemChanged) changed = true;
      out.add(scrubbed);
    }
    return (out, changed);
  }
  if (value is String &&
      field == 'networkKey' &&
      isPlaintextSsidNetworkKey(value)) {
    return (persistedNetworkKey(value), true);
  }
  return (value, false);
}

/// Collision merge for [_scrubValue]: maps merge
/// recursively (the later entry wins a shared leaf,
/// the round-3 cfnet doctrine); anything else, the
/// later value wins whole.
Object? _merge(Object? earlier, Object? later) {
  if (earlier is Map && later is Map) {
    final out = <String, Object?>{
      for (final e in earlier.entries) e.key.toString(): e.value,
    };
    for (final e in later.entries) {
      final key = e.key.toString();
      out[key] = out.containsKey(key) ? _merge(out[key], e.value) : e.value;
    }
    return out;
  }
  return later;
}

/// Textual scrub of a damaged file, string-aware
/// (LB8R4-1b/c): `"wifi:<SSID>"` JSON string tokens —
/// complete or truncated mid-token — hash in place, a
/// sibling's `trusted_ssids` value clears even when an
/// SSID contains `]` or the list itself is truncated,
/// and every other byte is preserved. Works on the
/// latin1 view of the bytes so non-UTF8 damage
/// round-trips exactly; a token's own bytes are
/// UTF-8-decoded and JSON-decoded to recover the SSID
/// (escapes included) before hashing. Null when
/// nothing changed.
List<int>? _scrubDamagedBytes(List<int> bytes, bool clearTrustedSsids) {
  var text = latin1.decode(bytes);
  var changed = false;
  if (clearTrustedSsids) {
    final (cleared, didClear) = _clearTrustedSsidsText(text);
    text = cleared;
    changed = didClear;
  }
  final (hashed, didHash) = _hashWifiTokensText(text);
  text = hashed;
  changed = changed || didHash;
  return changed ? latin1.encode(text) : null;
}

/// End of the JSON string token starting at [start]
/// (a `"`), as (endExclusive, terminated). Escapes are
/// skipped; an unescaped control character or EOF
/// before the closing quote is the truncation shape
/// (LB8R4-1b) and ends the token unterminated there.
(int, bool) _stringTokenEnd(String text, int start) {
  var i = start + 1;
  while (i < text.length) {
    final c = text.codeUnitAt(i);
    if (c == 0x5C) {
      i += 2; // escape: skip the escaped unit
      continue;
    }
    if (c == 0x22) return (i + 1, true);
    if (c < 0x20) return (i, false);
    i++;
  }
  return (text.length, false);
}

/// Hashes every `"wifi:<SSID>"` token in [text],
/// complete or truncated. A truncated token recovers
/// its SSID by closing the string (trimming a partial
/// escape the damage cut through); a token that still
/// does not decode hashes its raw body — the file is
/// damaged evidence nobody loads, and removing the
/// plaintext is the point. Already-hashed (even a
/// truncated hash prefix) and coarse `wifi:` tokens
/// are left exactly as found.
(String, bool) _hashWifiTokensText(String text) {
  const needle = '"wifi:';
  final out = StringBuffer();
  var changed = false;
  var cursor = 0;
  while (true) {
    final start = text.indexOf(needle, cursor);
    if (start < 0) break;
    final (end, terminated) = _stringTokenEnd(text, start);
    final token = text.substring(start, end);
    final replacement = _hashedWifiToken(token, terminated);
    out.write(text.substring(cursor, start));
    if (replacement == null) {
      out.write(token);
    } else {
      out.write(replacement);
      changed = true;
    }
    cursor = end;
  }
  out.write(text.substring(cursor));
  return (out.toString(), changed);
}

/// The hashed replacement for one `"wifi:…` token, or
/// null to leave it as found.
String? _hashedWifiToken(String token, bool terminated) {
  // A truncated hashed key (`"wifi:h:<hex…`) carries
  // no SSID; neither does the coarse `"wifi:"`.
  final body = token.substring(1); // wifi:…
  final rest = body.substring('wifi:'.length);
  if (rest.isEmpty) return null;
  if (rest.startsWith('h:') &&
      RegExp(r'^[0-9a-f]*$').hasMatch(rest.substring(2))) {
    return null;
  }
  // Recover the decoded key: complete tokens decode
  // as-is; truncated ones get their closing quote
  // back, trimming up to a partial `\uXXXX` escape
  // (6 units) the damage may have cut through.
  final maxTrim = terminated ? 0 : 6;
  for (var trim = 0; trim <= maxTrim && trim < token.length; trim++) {
    final candidate = terminated
        ? token
        : '${token.substring(0, token.length - trim)}"';
    try {
      final decoded = jsonDecode(
        utf8.decode(latin1.encode(candidate), allowMalformed: !terminated),
      );
      if (decoded is String) {
        return isPlaintextSsidNetworkKey(decoded)
            ? jsonEncode(persistedNetworkKey(decoded))
            : null;
      }
    } catch (_) {
      // Try a shorter tail / fall through to raw.
    }
  }
  // Undecodable (invalid escape, broken UTF-8 in a
  // complete token): hash the raw body so the SSID
  // bytes leave anyway. The hash will not match the
  // true key's — a damaged file is never loaded, so
  // nothing keys on it.
  final raw = terminated && body.endsWith('"')
      ? body.substring(0, body.length - 1)
      : body;
  return isPlaintextSsidNetworkKey(raw)
      ? jsonEncode(persistedNetworkKey(raw))
      : null;
}

/// Clears every `"trusted_ssids"` list/string value in
/// [text], string-aware: `]` or `[` inside an SSID
/// string does not end/start structure (LB8R4-1c), a
/// list truncated by the damage clears to EOF, and an
/// already-empty list is left byte-identical (no
/// rewrite-every-start shape).
(String, bool) _clearTrustedSsidsText(String text) {
  const needle = '"trusted_ssids"';
  final out = StringBuffer();
  var changed = false;
  var cursor = 0;
  while (true) {
    final start = text.indexOf(needle, cursor);
    if (start < 0) break;
    var k = start + needle.length;
    while (k < text.length && _isJsonWs(text.codeUnitAt(k))) {
      k++;
    }
    if (k >= text.length || text[k] != ':') {
      // Not a field (a mention inside a string): copy
      // through the needle and keep scanning.
      out.write(text.substring(cursor, start + needle.length));
      cursor = start + needle.length;
      continue;
    }
    k++;
    while (k < text.length && _isJsonWs(text.codeUnitAt(k))) {
      k++;
    }
    if (k < text.length && text[k] == '[') {
      // Scan the list tracking strings and depth.
      var depth = 0;
      var i = k;
      var end = -1;
      while (i < text.length) {
        final c = text[i];
        if (c == '"') {
          i = _stringTokenEnd(text, i).$1;
          continue;
        }
        if (c == '[' || c == '{') depth++;
        if (c == ']' || c == '}') {
          depth--;
          if (depth == 0) {
            end = i + 1;
            break;
          }
        }
        i++;
      }
      final listEnd = end < 0 ? text.length : end;
      final inner = text.substring(k + 1, end < 0 ? text.length : end - 1);
      out.write(text.substring(cursor, k));
      if (inner.trim().isEmpty) {
        out.write(text.substring(k, listEnd));
      } else {
        out.write('[]');
        changed = true;
      }
      cursor = listEnd;
    } else if (k < text.length && text[k] == '"') {
      final (end, _) = _stringTokenEnd(text, k);
      final inner = text.substring(
        k + 1,
        end > k + 1 && text[end - 1] == '"' ? end - 1 : end,
      );
      out.write(text.substring(cursor, k));
      if (inner.isEmpty) {
        out.write(text.substring(k, end));
      } else {
        out.write('""');
        changed = true;
      }
      cursor = end;
    } else {
      out.write(text.substring(cursor, start + needle.length));
      cursor = start + needle.length;
    }
  }
  out.write(text.substring(cursor));
  return (out.toString(), changed);
}
