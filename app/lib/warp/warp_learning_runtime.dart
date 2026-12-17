/// Build 2159 (B2): the runtime around [WarpLearning] — the
/// file-backed store and the params mappings the wiring uses.
///
/// The store file is 'warp/learning.json' beside the Aether
/// options store: AetherController's options live in the
/// parent of AndroidCore.dataDir() (its _optionsFile), so the
/// learning document lives in that same directory, under
/// warp/. Persistence rides AtomicJsonStore like every other
/// engine store; WarpLearning's own seam speaks one JSON
/// string, so the adapter below encodes/decodes at the edge.
library;

import 'dart:convert';
import 'dart:io';

import '../aether/aether_platform.dart';
import '../atomic_json_store.dart';
import '../core/android_core.dart';
import '../net/network_info.dart';
import '../xray/xray_models.dart';
import 'warp_learning.dart';

/// Build 2159 (B2): WarpLearningStore over an AtomicJsonStore.
class AtomicWarpLearningStore implements WarpLearningStore {
  AtomicWarpLearningStore(this._store);

  final AtomicJsonStore _store;

  @override
  Future<String?> read() async {
    final doc = await _store.read();
    return doc == null ? null : jsonEncode(doc);
  }

  @override
  Future<void> write(String json) async {
    try {
      final doc = jsonDecode(json);
      if (doc is Map<String, dynamic>) await _store.write(doc);
    } catch (_) {
      // A learning write that cannot encode is dropped —
      // learned hints are an optimisation, never state the
      // connect depends on (WarpLearning.load's doctrine).
    }
  }
}

/// Build 2159 (B2): the small runtime the Aether wiring (and
/// any future EmberWarp wiring) talks to. One instance per
/// consumer; [load] is idempotent and cached.
class WarpLearningRuntime {
  WarpLearningRuntime({WarpLearningStore? store}) : _injectedStore = store;

  final WarpLearningStore? _injectedStore;
  WarpLearning? _learning;
  Future<WarpLearning>? _loading;

  /// Build 2159 (B2): the learning file, beside the Aether
  /// options store (see the library doc).
  static Future<File> learningFile() async {
    final filesDir = File(await AndroidCore.dataDir()).parent.path;
    return File('$filesDir/warp/learning.json');
  }

  /// Loads (once) and returns the learning book.
  Future<WarpLearning> load() {
    final existing = _learning;
    if (existing != null) return Future.value(existing);
    return _loading ??= () async {
      final store =
          _injectedStore ??
          AtomicWarpLearningStore(AtomicJsonStore(await learningFile()));
      final learning = WarpLearning(store: store);
      await learning.load();
      _learning = learning;
      return learning;
    }();
  }

  /// This network's key, via the tree's NetworkInfoService,
  /// in its persisted (hashed) form — build 2208 round 2
  /// (LB8-2): every consumer of this key persists it
  /// (learning file, WG endpoint memory, cfnet strategy
  /// store), so the SSID itself never leaves memory.
  Future<String> networkKey() async =>
      persistedNetworkKey((await NetworkInfoService.current()).key);

  /// Build 2159 (B2): AetherOptions → attempt params —
  /// noiseMode←options.noize, ipVersion←options.ip.
  static WarpAttemptParams paramsFromAetherOptions(AetherOptions o) =>
      WarpAttemptParams(
        engine: 'aether',
        noiseMode: o.noize,
        protocol: o.protocol,
        transport: o.transport,
        scan: o.scan,
        ipVersion: o.ip,
      );

  /// Build 2159 (B2): WarpProfile → attempt params —
  /// noiseMode←profile.obfuscation, ipVersion←profile.ipVersion.
  static WarpAttemptParams paramsFromWarpProfile(WarpProfile p) =>
      WarpAttemptParams(
        engine: 'emberwarp',
        noiseMode: p.obfuscation,
        protocol: p.protocol,
        transport: p.transport,
        scan: p.scan,
        ipVersion: p.ipVersion,
      );

  /// The recorded (non-stale) winner's params for [key] in
  /// [engine]'s vocabulary ('aether' | 'emberwarp'), or null.
  /// Build 2198 (audit High 10): the engine must be named —
  /// omitting it returns null rather than the other core's
  /// shape. Callers: AetherController passes 'aether'; the
  /// EmberWarp face in xray_controller must pass 'emberwarp'
  /// (until it does, EmberWarp learning records but never
  /// applies a winner — fail-closed, never cross-poisoned).
  Future<WarpAttemptParams?> winnerFor(
    String key, {
    String engine = '',
  }) async => (await load()).winnerFor(key, engine: engine)?.params;

  /// [candidates] reordered for [key] by the learning policy.
  Future<List<WarpAttemptParams>> orderFor(
    String key,
    List<WarpAttemptParams> candidates,
  ) async => (await load()).orderCandidates(key, candidates);

  /// Records one attempt's outcome for [key].
  Future<void> record(
    String key,
    WarpAttemptParams params, {
    required bool success,
  }) async => (await load()).recordOutcome(key, params, success: success);
}
