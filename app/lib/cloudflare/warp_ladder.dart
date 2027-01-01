/// Build 2175 (component 3): the WARP ladder — a Dart port of the
/// donor's `WarpLadder` (core/tunnel/WarpLadder.kt, 114 lines).
///
/// The three WARP members (masque / wireguard / gool) as one family,
/// per network. A filter closes them separately, so a member that does
/// not come up within its budget hands the connect to the next member,
/// and the network remembers what it closed: the next tap there goes
/// straight to what works, and the closed one is tried again after
/// [blockTtlMs].
///
/// Ported as Dart (the survey's verdict): the ladder's only consumer
/// in the donor is the tunnel VPN service, whose Ember equivalents are
/// protected — so the real handover lives here, on `warp_learning.dart`
/// (network key) + the public `AetherController` APIs, not as a copied
/// Kotlin file. A hand-entered endpoint (a user-pinned peer) stops the
/// ladder; an exit COUNTRY does not — the member that takes over reads
/// the same choice, so MASQUE handing over to WireGuard keeps the
/// country (the handover changes only the protocol; peer/country are
/// never touched by this file).
///
/// MasqueCarrier is deliberately NOT ported (survey verdict): Ember's
/// 5-rung carrier ladder (AetherCore.kt:488-509, data-proof learning,
/// build 2083) is a superset — porting the donor's log-line version
/// would regress it.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pointycastle/export.dart' show SHA256Digest;

import '../atomic_json_store.dart';
import '../core/android_core.dart';

/// Build 2175 fix C (M4): the ladder's network key from the raw
/// network key. Donor `WarpLadder.network()` (WarpLadder.kt:60-66)
/// is `<hashed profile key>|v6|v4`: the profile key is the SHA-256
/// of the raw network identity, first 16 hex chars (donor
/// `NetworkProfile.hashKey` — "hashed, not SSID"), and the family
/// is the measured IPv6 route — a line that loses or gains IPv6
/// starts with a clean slate. The raw SSID / operator NEVER
/// reaches the store: the persisted `warp/ladder.json` keys are
/// hashes + protocol names.
String warpLadderNetworkKey(String rawKey, {required bool hasIpv6}) {
  final digest = SHA256Digest().process(
    Uint8List.fromList(utf8.encode(rawKey)),
  );
  final hash = digest
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join()
      .substring(0, 16);
  return '$hash|${hasIpv6 ? 'v6' : 'v4'}';
}

/// How long a closed transport is skipped on the network that closed it.
const Duration warpLadderBlockTtl = Duration(hours: 12);

/// How long "every member was closed here" is answered at once,
/// without scanning again.
const Duration warpLadderFailFast = Duration(minutes: 20);

/// The ladder's members.
// Build 2197: the Aether protocol name is 'wg', never
// 'wireguard' — the old member silently turned a MASQUE
// tap into a WireGuard run and blocked MASQUE 12 h.
const Set<String> warpLadderMembers = {'masque', 'wg', 'gool'};

// Build 2198 (audit High 12): the donor's per-member time
// budgets (warpLadderBudget / warpLadderStageGrace) are
// removed — they had no callers, and pre-empting a member
// on a donor clock would cut across this app's proven
// proof budgets (the WG hunt window, the native MASQUE
// carrier ladder). Handover happens on a member's actual
// failure, in AetherController.connect, via [WarpLadder.next].

/// Who takes over when [protocol] is closed. WireGuard and WARP-in-
/// WARP ride the same UDP, so where WireGuard is closed only MASQUE
/// (TCP or QUIC) is left; where WARP-in-WARP's inner hop fails, plain
/// WireGuard may still carry.
List<String> warpLadderSuccessors(String protocol) {
  switch (protocol) {
    case 'masque':
      return ['wg'];
    case 'wg':
      return ['masque'];
    case 'gool':
      return ['wg', 'masque'];
    default:
      return [];
  }
}

/// The persisted per-network block marks. The key is
/// `<network>|<protocol>` — the network part is
/// [warpLadderNetworkKey] (hashed identity + IPv6 family fold),
/// never a raw SSID.
abstract interface class WarpLadderStore {
  Future<Map<String, int>> read();
  Future<void> write(Map<String, int> marks);
}

class FileWarpLadderStore implements WarpLadderStore {
  FileWarpLadderStore({Future<File>? file}) : _file = file;

  final Future<File>? _file;

  /// Build 2205 repair: null when the platform has no data
  /// dir (tests, desktop) — the store must never fall back
  /// to a CWD-relative `warp/ladder.json`, which polluted
  /// the repo and leaked block marks across test runs.
  static Future<File?> _defaultFile() async {
    final dataDir = await AndroidCore.dataDir();
    if (dataDir.isEmpty || !dataDir.startsWith('/')) return null;
    final filesDir = File(dataDir).parent.path;
    return File('$filesDir/warp/ladder.json');
  }

  /// Build 2262 (scan 21): ONE AtomicJsonStore per file
  /// path, shared by every FileWarpLadderStore instance.
  /// A fresh store per operation shared the same `.tmp`
  /// path with no serialization between instances, so
  /// concurrent writes raced the tmp file. Operations
  /// also serialize per path on [_chains].
  static final Map<String, AtomicJsonStore> _stores = {};
  static final Map<String, Future<void>> _chains = {};

  static AtomicJsonStore _storeFor(File f) =>
      _stores.putIfAbsent(f.path, () => AtomicJsonStore(f));

  static Future<T> _serialized<T>(String path, Future<T> Function() op) {
    final previous = _chains[path] ?? Future<void>.value();
    final run = previous.then((_) => op());
    _chains[path] = run.then((_) {}, onError: (_) {});
    return run;
  }

  @override
  Future<Map<String, int>> read() async {
    final f = _file != null ? await _file : await _defaultFile();
    if (f == null) return {};
    return _serialized(f.path, () async {
      final doc = await _storeFor(f).read();
      if (doc == null) return <String, int>{};
      final out = <String, int>{};
      doc.forEach((k, v) {
        if (v is num) out[k] = v.toInt();
      });
      return out;
    });
  }

  @override
  Future<void> write(Map<String, int> marks) async {
    final f = _file != null ? await _file : await _defaultFile();
    if (f == null) return;
    await _serialized(f.path, () => _storeFor(f).write(marks));
  }
}

class MemoryWarpLadderStore implements WarpLadderStore {
  Map<String, int> marks = {};

  @override
  Future<Map<String, int>> read() async => Map.of(marks);

  @override
  Future<void> write(Map<String, int> next) async {
    marks = Map.of(next);
  }
}

/// The ladder. Pure logic over [WarpLadderStore]; the network key is
/// injected so tests can use a fixed one. Callers pass a
/// [warpLadderNetworkKey] (hashed identity + family fold) — never a
/// raw network key: the store must not hold SSIDs in plaintext.
class WarpLadder {
  WarpLadder({
    required this.networkKey,
    WarpLadderStore? store,
    DateTime Function()? now,
  }) : _store = store ?? FileWarpLadderStore(),
       _now = now ?? DateTime.now;

  final String networkKey;
  final WarpLadderStore _store;
  final DateTime Function() _now;

  String _key(String protocol) => '$networkKey|$protocol';

  /// When [protocol] was last found closed on this network, if that
  /// is still fresh.
  Future<DateTime?> blockedSince(String protocol, {DateTime? now}) async {
    final at = (await _store.read())[_key(protocol)];
    if (at == null || at <= 0) return null;
    final when = DateTime.fromMillisecondsSinceEpoch(at);
    final ref = now ?? _now();
    if (ref.difference(when) >= warpLadderBlockTtl) return null;
    return when;
  }

  /// Build 2198 (audit High 12): only a ladder member can
  /// be marked, and the CALLER decides whether the failure
  /// was the protocol's (engine/proof) — registration, TUN
  /// and user-cancel failures must never reach here, or a
  /// local fault blocks the protocol for [warpLadderBlockTtl].
  /// Stale marks are pruned on write so the store cannot
  /// accumulate dead blocks forever.
  Future<void> markBlocked(String protocol) async {
    if (!warpLadderMembers.contains(protocol)) return;
    final marks = await _store.read();
    final cutoff =
        _now().millisecondsSinceEpoch - warpLadderBlockTtl.inMilliseconds;
    marks.removeWhere((_, at) => at <= cutoff);
    marks[_key(protocol)] = _now().millisecondsSinceEpoch;
    await _store.write(marks);
  }

  /// [protocol] carried data here: nothing about it is skipped on
  /// this network any more.
  Future<void> markWorks(String protocol) async {
    if (!warpLadderMembers.contains(protocol)) return;
    final marks = await _store.read();
    marks.remove(_key(protocol));
    await _store.write(marks);
  }

  /// The member to start for a tap on [requested]: itself, unless this
  /// network closed it recently and a successor is not known to be
  /// closed too. [tried] are the members this connect has already
  /// used up.
  Future<String> pick(String requested, {Set<String> tried = const {}}) async {
    if (!warpLadderMembers.contains(requested)) return requested;
    if (await blockedSince(requested) == null) return requested;
    for (final s in warpLadderSuccessors(requested)) {
      if (!tried.contains(s) && await blockedSince(s) == null) return s;
    }
    return requested;
  }

  /// Whether [protocol] and every member that could take over were all
  /// found closed on this network within [warpLadderFailFast]: then a
  /// tap is answered at once instead of with three minutes of scans
  /// that just ended the same way.
  Future<bool> allClosedRecently(String protocol, {DateTime? now}) async {
    if (!warpLadderMembers.contains(protocol)) return false;
    final ref = now ?? _now();
    for (final member in [protocol, ...warpLadderSuccessors(protocol)]) {
      final since = await blockedSince(member, now: ref);
      if (since == null || ref.difference(since) >= warpLadderFailFast) {
        return false;
      }
    }
    return true;
  }

  /// The member to try after [failed] in this connect, or null when
  /// the family is used up.
  Future<String?> next(String failed, Set<String> tried) async {
    for (final s in warpLadderSuccessors(failed)) {
      if (!tried.contains(s) && await blockedSince(s) == null) return s;
    }
    for (final s in warpLadderSuccessors(failed)) {
      if (!tried.contains(s)) return s;
    }
    return null;
  }

  /// Serialise the store for tests/diagnostics (no secrets: keys are
  /// network hashes + protocol names).
  Future<String> dump() async => jsonEncode(await _store.read());
}
