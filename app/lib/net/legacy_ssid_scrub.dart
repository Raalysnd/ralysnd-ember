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
///    scrubbed textually: complete JSON string tokens
///    of the exact `"wifi:<SSID>"` shape hash in place
///    and every other byte is preserved exactly (the
///    evidence shape of a quarantined file survives;
///    only the SSID leaves). A token cut off mid-string
///    by the damage itself cannot be recognised and is
///    the one residual — it is also not a key any load
///    could ever have read back.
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
/// throws.
Future<int> scrubLegacySsidStoresAtStartup(String dataDir) async {
  var scrubbed = 0;
  for (final file in legacySsidScrubTargets(dataDir)) {
    if (await scrubLegacySsidFile(file)) scrubbed++;
  }
  return scrubbed;
}

/// Scrubs one store file (or sibling) in place; true
/// when the file was rewritten. Never throws.
Future<bool> scrubLegacySsidFile(File file) async {
  try {
    if (!await file.exists()) return false;
    final bytes = await file.readAsBytes();
    // The app-settings main document keeps its legacy
    // trusted list for the vault migration; every
    // sibling of it is evidence nobody loads, so the
    // list is cleared there.
    final clearTrustedSsids =
        file.path.contains('app-settings.json') &&
        !file.path.endsWith('app-settings.json');
    if (!_mayContainLegacySsid(bytes, clearTrustedSsids)) return false;
    final modified = (await file.stat()).modified;

    List<int>? rewritten;
    try {
      final doc = jsonDecode(utf8.decode(bytes));
      final (scrubbed, changed) = _scrubValue(doc);
      var docChanged = changed;
      if (clearTrustedSsids && scrubbed is Map) {
        final trusted = scrubbed['trusted_ssids'];
        if (trusted is List && trusted.isNotEmpty) {
          scrubbed['trusted_ssids'] = const <String>[];
          docChanged = true;
        }
      }
      if (docChanged) rewritten = utf8.encode(jsonEncode(scrubbed));
    } catch (_) {
      // Damaged/truncated: the textual token scrub.
      rewritten = _scrubDamagedBytes(bytes, clearTrustedSsids);
    }
    if (rewritten == null) return false;
    await AtomicJsonStore.writeBytes(file, rewritten);
    try {
      await file.setLastModified(modified);
    } catch (_) {
      // Freshness is judged on mtime only for the stats
      // sidecar; a failed restore there costs one stale
      // judgement, never data.
    }
    return true;
  } catch (_) {
    // Unreadable / unwritable: left exactly as found,
    // retried next startup; the load-path migration is
    // the backstop.
    return false;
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
    const trusted = '"trusted_ssids"';
    outer:
    for (var i = 0; i + trusted.length <= bytes.length; i++) {
      for (var j = 0; j < trusted.length; j++) {
        if (bytes[i + j] != trusted.codeUnitAt(j)) continue outer;
      }
      return true;
    }
  }
  return false;
}

/// Structural scrub of a decoded document: raw SSID map
/// keys hash (collisions merge), `networkKey` string
/// values hash, everything else preserved. Returns the
/// scrubbed value and whether anything changed.
(Object?, bool) _scrubValue(Object? value, {String? field}) {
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

final _wifiTokenPattern = RegExp(r'"wifi:(?:\\.|[^"\\])*"');
final _trustedSsidsPattern = RegExp(
  r'("trusted_ssids"\s*:\s*)\[(?:\\.|[^\]\\])*\]',
);

/// Textual scrub of a damaged file: complete
/// `"wifi:<SSID>"` JSON string tokens hash in place,
/// every other byte preserved. Works on the latin1
/// view of the bytes so non-UTF8 damage round-trips
/// exactly; a token's own bytes are UTF-8-decoded and
/// JSON-decoded to recover the SSID (escapes included)
/// before hashing. Null when nothing changed.
List<int>? _scrubDamagedBytes(List<int> bytes, bool clearTrustedSsids) {
  final text = latin1.decode(bytes);
  var changed = false;
  var out = text.replaceAllMapped(_wifiTokenPattern, (match) {
    final token = match.group(0)!;
    try {
      final decoded = jsonDecode(utf8.decode(latin1.encode(token)));
      if (decoded is String && isPlaintextSsidNetworkKey(decoded)) {
        changed = true;
        return jsonEncode(persistedNetworkKey(decoded));
      }
    } catch (_) {
      // A token that does not decode is not a key any
      // load could read; leave the evidence as found.
    }
    return token;
  });
  if (clearTrustedSsids) {
    out = out.replaceAllMapped(_trustedSsidsPattern, (match) {
      changed = true;
      return '${match.group(1)}[]';
    });
  }
  return changed ? latin1.encode(out) : null;
}
