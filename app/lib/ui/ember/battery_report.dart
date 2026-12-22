/// Battery usage report (build 2105): what each engine's
/// sessions cost the battery — as far as Android lets an app
/// know.
///
/// The honest limit, stated on the page itself: Android does
/// not tell an app how much battery IT used (BatteryStats
/// per-uid figures are not exposed to third-party apps without
/// special permissions Ember does not hold). What CAN be
/// measured exactly is the device's battery level when a
/// session started and when it ended. Ember runs one engine
/// at a time, so the drain inside a session's window is
/// attributed to that engine — an estimate: the screen, other
/// apps and the radios share the same window, and the page
/// says so.
///
/// Recording is gated by AppSettings.batteryReportEnabled
/// (default OFF): the shell samples the running engine every
/// few seconds only while the toggle is on, and reads the
/// battery level only at a session's edges. Off, nothing is
/// sampled, read, or stored.
///
/// The level comes from BatteryManager's capacity property
/// through the app/android channel ("batteryStatus" in
/// MainActivity). Where the device does not expose it, the
/// session is still recorded — with unknown levels, shown as
/// such rather than as zero.

import 'dart:convert';

import '../../l10n/app_localizations.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../atomic_json_store.dart';
import '../../core/android_core.dart';
import 'ember_theme.dart';
import '../../l10n/engine_message_localizer.dart';

/// One battery reading: [level] is the charge percent
/// (0–100), or null when the device does not expose it.
class BatteryReading {
  const BatteryReading({
    this.level,
    this.charging,
    this.lastPowerConnectedMs,
    this.powerWatchSinceMs = 0,
    this.powerWatchUntilMs = 0,
  });

  final int? level;

  /// Build 2205 (scan 28): whether the device was charging
  /// at this edge, when the platform reports it (null =
  /// unknown, e.g. an older MainActivity). A charging edge
  /// taints the session for drain purposes: charge gained
  /// and drain spent cancel inside the window, so the
  /// level delta is not a drain measurement.
  final bool? charging;

  /// Round-3 (scan 28): the last power-connected moment
  /// the native watcher recorded (PowerTaintWatch in the
  /// VPN service processes), or null when none/unknown.
  /// This is what makes a plug-in visible even when the
  /// UI process was dead or frozen for the whole plug:
  /// the service process received the broadcast and
  /// wrote the marker; the next sampler tick reads it.
  final int? lastPowerConnectedMs;

  /// The native watch window: [powerWatchSinceMs] is
  /// when the current watch began, [powerWatchUntilMs]
  /// when the last watch ended (before the since =
  /// still watching). A checkpoint gap the watch does
  /// not cover was unobserved — charging inside it
  /// cannot be ruled out.
  final int powerWatchSinceMs;
  final int powerWatchUntilMs;

  /// Whether the native watch covered [fromMs]..now:
  /// it began at or before the gap and has not ended.
  bool powerWatchCovers(int fromMs) =>
      powerWatchSinceMs > 0 &&
      powerWatchSinceMs <= fromMs &&
      powerWatchUntilMs < powerWatchSinceMs;
}

const _channel = MethodChannel('app/android');

/// Reads the current battery level, or a null-level reading
/// when the platform cannot provide one. Never throws.
Future<BatteryReading> readBatteryStatus() async {
  try {
    // Timed: a channel read that never answers must not hold
    // the sampler's tick (and its toggle-off close) hostage
    // for the process lifetime.
    final r = await _channel
        .invokeMapMethod<String, Object?>('batteryStatus')
        .timeout(const Duration(seconds: 4));
    final level = r?['level'];
    final charging = r?['charging'];
    final powerMs = r?['lastPowerConnectedMs'];
    final watchSince = r?['powerWatchSinceMs'];
    final watchUntil = r?['powerWatchUntilMs'];
    return BatteryReading(
      level: level is int && level >= 0 && level <= 100 ? level : null,
      charging: charging is bool ? charging : null,
      lastPowerConnectedMs: powerMs is int && powerMs > 0 ? powerMs : null,
      powerWatchSinceMs: watchSince is int ? watchSince : 0,
      powerWatchUntilMs: watchUntil is int ? watchUntil : 0,
    );
  } catch (_) {
    // Build 2106 (journey audit F-08): catch ALL, not only
    // Exception — a channel Error (codec/type failure)
    // escaped into the shell's unawaited sampler tick as an
    // unhandled async error instead of a skipped sample.
    // The function's contract is "never throws".
    return const BatteryReading();
  }
}

/// Round-3 (scan 28): tells the native side whether
/// the power watchers in the VPN service processes may
/// record plug-in markers. Default OFF records
/// nothing; the marker file is also cleared on OFF so
/// no plug-in history outlives the toggle. Never
/// throws (an older MainActivity just has no watcher).
Future<void> setBatteryReportEnabledNative(bool enabled) async {
  try {
    await _channel.invokeMethod<void>('setBatteryReportEnabled', enabled);
  } catch (_) {}
}

/// One finished session's battery record.
class BatterySessionRecord {
  BatterySessionRecord({
    required this.engine,
    required this.startMs,
    required this.endMs,
    this.startLevel,
    this.endLevel,
    this.startCharging,
    this.endCharging,
    this.chargingSeen = false,
    this.incomplete = false,
    this.sessionId = '',
  });

  /// Canonical, locale-independent engine label (build
  /// 2205, scan 94): stored labels are never localized, so
  /// a language switch cannot split one engine's history
  /// into two rows. 'Concord' is its own label (scan 27).
  final String engine;
  final int startMs;
  final int endMs;
  final int? startLevel;
  final int? endLevel;
  final bool? startCharging;
  final bool? endCharging;

  /// Round-2 (scan 28): charging was observed DURING the
  /// session (power-connected broadcast or a checkpoint
  /// sample), even though neither edge was charging —
  /// plug in mid-session, unplug before the end, and the
  /// net drain still is not a clean measurement.
  final bool chargingSeen;

  /// Build 2205 (scan 65): the app/process stopped before
  /// the session's end was observed; [endMs] is the last
  /// checkpoint, the end level unknown. Counted, never
  /// measured.
  final bool incomplete;

  /// Round-3 (scan 65): identity of the tracker session
  /// that produced this record/checkpoint. A finished
  /// record clears the stored checkpoint only when the
  /// ids match, so one session's close can never erase
  /// another session's checkpoint. Empty on records
  /// written before round-3.
  final String sessionId;

  /// True when charging contaminated the window: a
  /// charging edge, or a level GAIN (charge outran drain
  /// even if neither edge caught the plug). Such sessions
  /// are excluded from drain/rate (scan 28) — a +88%
  /// 'drain' was the device charging, not an engine
  /// generating power.
  bool get chargingTainted =>
      startCharging == true ||
      endCharging == true ||
      chargingSeen ||
      (drained != null && drained! < 0);

  /// A clean drain measurement: both edges known, not
  /// charging-tainted, complete.
  bool get measured => drained != null && !chargingTainted && !incomplete;

  int get durationMs => endMs - startMs;

  /// Percent points drained inside the window, or null when
  /// either edge is unknown. Negative (the device charged
  /// during the session) is kept as measured — the summary
  /// decides how to present it.
  int? get drained {
    final s = startLevel, e = endLevel;
    if (s == null || e == null) return null;
    return s - e;
  }

  Map<String, Object?> toJson() => {
    'engine': engine,
    'startMs': startMs,
    'endMs': endMs,
    'startLevel': ?startLevel,
    'endLevel': ?endLevel,
    'startCharging': ?startCharging,
    'endCharging': ?endCharging,
    'chargingSeen': ?(chargingSeen ? true : null),
    'incomplete': ?(incomplete ? true : null),
    'sessionId': ?(sessionId.isEmpty ? null : sessionId),
  };

  static BatterySessionRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final engine = raw['engine'];
    final start = raw['startMs'];
    final end = raw['endMs'];
    if (engine is! String || engine.isEmpty) return null;
    if (start is! int || end is! int || end < start) return null;
    final s = raw['startLevel'], e = raw['endLevel'];
    return BatterySessionRecord(
      engine: engine,
      startMs: start,
      endMs: end,
      startLevel: s is int && s >= 0 && s <= 100 ? s : null,
      endLevel: e is int && e >= 0 && e <= 100 ? e : null,
      startCharging: raw['startCharging'] is bool
          ? raw['startCharging'] as bool
          : null,
      endCharging: raw['endCharging'] is bool
          ? raw['endCharging'] as bool
          : null,
      chargingSeen: raw['chargingSeen'] == true,
      incomplete: raw['incomplete'] == true,
      sessionId: raw['sessionId'] is String ? raw['sessionId'] as String : '',
    );
  }
}

/// The stored records (battery-log.json in the data dir).
/// Build 2205 (scan 66): history expires — sessions older
/// than 90 days are pruned on load/add and the cap is 200,
/// so the page never averages last season's engine into
/// today's, and every row shows its last session's date.
class BatteryLog {
  static const int maxRecords = 200;
  static const int retentionMs = 90 * 24 * 3600 * 1000;

  /// The open (still running) session checkpoint, persisted
  /// beside the records so a process death mid-session is
  /// recovered as an incomplete record instead of vanishing
  /// (scan 65). Null when no session is open.
  BatterySessionRecord? openSession;

  void _prune(int nowMs) {
    records.removeWhere((r) => nowMs - r.endMs > retentionMs);
    if (records.length > maxRecords) {
      records.removeRange(0, records.length - maxRecords);
    }
  }

  BatteryLog({this.file});

  final File? file;
  AtomicJsonStore? _store;
  final List<BatterySessionRecord> records = [];

  static Future<BatteryLog> load(String dataDir) async {
    final log = BatteryLog(
      file: File('$dataDir${Platform.pathSeparator}battery-log.json'),
    );
    log._store = AtomicJsonStore(log.file!);
    final j = await log._store!.read();
    if (j != null) {
      log.decode(j.cast<String, Object?>());
      // Round-2 (scan 65): recovery is NOT done here.
      // The engine session may still be alive in its
      // service process after an app restart; recovering
      // on load split one live session into an incomplete
      // record plus a fresh session. The shell resolves
      // the checkpoint on its first sampler tick: same
      // engine still running -> the tracker adopts the
      // checkpoint; otherwise recoverOpenSession().
    }
    return log;
  }

  static BatteryLog? _shared;
  static Future<BatteryLog>? _sharedLoading;

  /// The app's ONE log instance: battery-log.json in the files
  /// dir (the core data dir's parent — the same root the xray
  /// store hangs its directory off). Shared between the shell's
  /// sampler and the report page (build 2105, verification
  /// iteration 1): two instances of one file meant a Clear on
  /// the page was silently undone by the shell's next write,
  /// and the page never saw sessions recorded after it opened.
  static Future<BatteryLog> loadDefault() {
    final shared = _shared;
    if (shared != null) return Future.value(shared);
    return _sharedLoading ??= () async {
      try {
        final coreDir = await AndroidCore.dataDir();
        final log = await load(File(coreDir).parent.path);
        _shared = log;
        return log;
      } catch (_) {
        // A failed load is not cached (the traffic-history
        // rule): one transient channel error must not disable
        // the report for the whole process.
        _sharedLoading = null;
        rethrow;
      }
    }();
  }

  void decode(Map<String, Object?> j) {
    final raw = j['sessions'];
    records.clear();
    if (raw is List) {
      records.addAll([
        for (final r in raw)
          if (BatterySessionRecord.fromJson(r) case final rec?) rec,
      ]);
    }
    openSession = BatterySessionRecord.fromJson(j['open']);
    _prune(DateTime.now().millisecondsSinceEpoch);
  }

  /// Build 2205 (scan 65): a checkpointed open session from
  /// a previous process becomes an incomplete record
  /// (end = last checkpoint; the checkpoint carries the
  /// level/charging seen at that moment) exactly once.
  /// Sessions under the 30 s noise floor are dropped,
  /// matching the tracker. Returns true when recovered.
  /// Round-2: called by the shell only after it has
  /// established the session is NOT still running.
  bool recoverOpenSession() {
    final open = openSession;
    if (open == null) return false;
    openSession = null;
    if (open.durationMs >= 30000) {
      records.add(
        BatterySessionRecord(
          engine: open.engine,
          startMs: open.startMs,
          endMs: open.endMs,
          startLevel: open.startLevel,
          // The checkpoint's last sampled level — known,
          // not guessed; still incomplete, never measured.
          endLevel: open.endLevel,
          startCharging: open.startCharging,
          endCharging: open.endCharging,
          chargingSeen: open.chargingSeen,
          incomplete: true,
          sessionId: open.sessionId,
        ),
      );
      _prune(DateTime.now().millisecondsSinceEpoch);
    }
    return true;
  }

  Map<String, Object?> toJson() => {
    'v': 2,
    'sessions': [for (final r in records) r.toJson()],
    'open': ?openSession?.toJson(),
  };

  Future<void> _persist() async {
    final f = file;
    if (f == null) return;
    _store ??= AtomicJsonStore(f);
    await _store!.write(toJson());
  }

  /// Persists (or clears, with null) the open-session
  /// checkpoint. Called on session start, on
  /// backgrounding/power events, and every minute while
  /// open (round-2 scan 65: a foreground process death
  /// used to lose up to 5 minutes of duration) — never
  /// on a 5 s sampler (scan 67).
  Future<void> checkpointOpen(BatterySessionRecord? open) async {
    openSession = open;
    await _persist();
  }

  /// Round-2 (scan 65): synchronous checkpoint for the
  /// shell's dispose — the session may outlive the shell
  /// in its service process, so dispose checkpoints it
  /// for adoption/recovery instead of closing it as a
  /// finished record (which split one live session in
  /// two). Same tmp + flush + rename shape as addSync.
  void checkpointOpenSync(BatterySessionRecord? open) {
    openSession = open;
    final f = file;
    if (f == null) return;
    final tmp = File('${f.path}.tmp');
    tmp.writeAsStringSync(jsonEncode(toJson()), flush: true);
    tmp.renameSync(f.path);
  }

  Future<void> add(BatterySessionRecord record) async {
    records.add(record);
    // The finished session is no longer the open one.
    // Round-3 (scan 65): clear the checkpoint only for
    // THIS session (identity when present, else the
    // legacy start+engine pair).
    if (openSession != null &&
        (record.sessionId.isNotEmpty
            ? openSession!.sessionId == record.sessionId
            : openSession!.startMs == record.startMs &&
                  openSession!.engine == record.engine)) {
      openSession = null;
    }
    _prune(DateTime.now().millisecondsSinceEpoch);
    await _persist();
  }

  /// Build 2116 (B13-3, 2105-R6): the teardown twin of
  /// [add] — the same record, written SYNCHRONOUSLY with
  /// the store's own tmp + flush + rename shape. The
  /// shell's dispose cannot await the async write, and
  /// the final session record was losable whenever the
  /// process died before the rename landed. Only the
  /// dispose path uses this; it is the last writer by
  /// construction (the sampler's timers are already
  /// cancelled when it runs).
  void addSync(BatterySessionRecord record) {
    records.add(record);
    // Round-3 (scan 65): clear the checkpoint only for
    // THIS session (identity when present, else the
    // legacy start+engine pair).
    if (openSession != null &&
        (record.sessionId.isNotEmpty
            ? openSession!.sessionId == record.sessionId
            : openSession!.startMs == record.startMs &&
                  openSession!.engine == record.engine)) {
      openSession = null;
    }
    _prune(DateTime.now().millisecondsSinceEpoch);
    final f = file;
    if (f == null) return;
    final tmp = File('${f.path}.tmp');
    tmp.writeAsStringSync(jsonEncode(toJson()), flush: true);
    tmp.renameSync(f.path);
  }

  Future<void> clear() async {
    records.clear();
    openSession = null;
    await _persist();
  }
}

/// Round-3 (scan 65): how old a checkpoint may be and
/// still be adopted as the live session. The checkpoint
/// cadence is 30 s while a session is open, so 15
/// minutes is ~30 missed checkpoints — past that the
/// checkpoint cannot be told apart from a dead session
/// whose engine was restarted (e.g. from the QS tile)
/// while the app was away, and adopting it would merge
/// two runs into one measured record. Older checkpoints
/// recover as incomplete and the live session starts
/// fresh: a split, never a merge.
const int batteryCheckpointMaxAdoptAgeMs = 15 * 60 * 1000;

/// Whether [open] may be adopted by the live [label]
/// session at [nowMs] (round-3, scan 65): same engine,
/// checkpoint fresh enough, and not from the future.
bool batteryCheckpointAdoptable(
  BatterySessionRecord open, {
  required String? label,
  required int nowMs,
}) =>
    label != null &&
    label == open.engine &&
    open.endMs <= nowMs &&
    nowMs - open.endMs <= batteryCheckpointMaxAdoptAgeMs;

/// The session-edge tracker the shell's sampler drives: feed
/// it the currently-running engine's label (null when none)
/// and the current reading; it emits a finished record through
/// [onSession] when a session ends or hands over to another
/// engine. Pure and synchronous — the sampler owns the clock
/// reads and the channel reads.
class BatterySessionTracker {
  BatterySessionTracker({required this.onSession});

  final void Function(BatterySessionRecord) onSession;

  String? _engine;
  String _sessionId = '';
  static int _sessionSeq = 0;
  int _startMs = 0;
  int? _startLevel;
  bool? _startCharging;
  bool _chargingSeen = false;
  int? _lastLevel;
  bool? _lastCharging;

  /// The open session as a checkpoint record (end = now,
  /// end level = last sampled level), or null when
  /// nothing is open.
  BatterySessionRecord? openSnapshot(int nowMs) {
    final engine = _engine;
    if (engine == null) return null;
    return BatterySessionRecord(
      engine: engine,
      startMs: _startMs,
      endMs: nowMs,
      startLevel: _startLevel,
      endLevel: _lastLevel,
      startCharging: _startCharging,
      endCharging: _lastCharging,
      chargingSeen: _chargingSeen,
      sessionId: _sessionId,
    );
  }

  /// Round-2 (scan 65): adopt a checkpointed session that
  /// is still running after an app restart — same start,
  /// same start level, same charging taint — instead of
  /// closing it as incomplete and starting a second
  /// session for one live run.
  void seedFromCheckpoint(
    BatterySessionRecord open, {
    bool chargingTaint = false,
  }) {
    _engine = open.engine;
    _sessionId = open.sessionId;
    _startMs = open.startMs;
    _startLevel = open.startLevel;
    _startCharging = open.startCharging;
    // Round-3 (scans 28/65): the shell passes the taint
    // it can prove at adoption — a native power marker
    // inside the window, or an unobserved gap the
    // watcher did not cover.
    _chargingSeen = open.chargingSeen || chargingTaint;
    _lastLevel = open.endLevel;
    _lastCharging = open.endCharging;
  }

  bool get hasOpenSession => _engine != null;

  void note({
    required String? engine,
    required int nowMs,
    required BatteryReading reading,
  }) {
    // Round-3 (scan 28): a native power-connected
    // marker inside the open window taints it, however
    // the plug was missed live (UI dead/frozen while
    // the VPN service kept the watch).
    final marker = reading.lastPowerConnectedMs;
    if (_engine != null &&
        marker != null &&
        marker > _startMs &&
        marker <= nowMs) {
      _chargingSeen = true;
    }
    if (engine == _engine) {
      // Same engine still running (or still nothing running).
      // An unknown start level stays unknown: backfilling it
      // from a later mid-session reading would store a guess
      // as a measured edge and understate the session's drain
      // by everything spent before that reading.
      // Round-2 (scan 28): a mid-session reading is NOT
      // ignored any more — charging seen here taints the
      // window, and the level rides the checkpoint.
      if (engine != null) {
        if (reading.charging == true) _chargingSeen = true;
        if (reading.level != null) _lastLevel = reading.level;
        if (reading.charging != null) _lastCharging = reading.charging;
      }
      return;
    }
    _close(nowMs, reading.level, reading.charging);
    if (engine != null) {
      _engine = engine;
      _sessionId = '$nowMs-${++_sessionSeq}';
      _startMs = nowMs;
      _startLevel = reading.level;
      _startCharging = reading.charging;
      _chargingSeen = reading.charging == true;
      _lastLevel = reading.level;
      _lastCharging = reading.charging;
    }
  }

  /// Closes any open session (app teardown): the end level is
  /// unknown rather than guessed.
  void closeOpen(int nowMs) => _close(nowMs, null);

  /// Build 2116 (B13-3): closes any open session and
  /// RETURNS its record instead of emitting it, so the
  /// caller can persist it synchronously (the shell's
  /// dispose path — see BatteryLog.addSync). Returns null
  /// when nothing reportable was open.
  BatterySessionRecord? takeOpen(int nowMs) {
    BatterySessionRecord? taken;
    _captureOverride = (r) => taken = r;
    try {
      _close(nowMs, null);
    } finally {
      _captureOverride = null;
    }
    return taken;
  }

  /// Build 2116 (B13-3): when set, _close delivers the
  /// record here instead of [onSession] (takeOpen's
  /// capture). Null in all normal operation.
  void Function(BatterySessionRecord)? _captureOverride;

  void _close(int nowMs, int? endLevel, [bool? endCharging]) {
    final engine = _engine;
    if (engine == null) return;
    _engine = null;
    // Sessions shorter than 30 s are sampler noise (a toggle
    // bounce, a chain's intermediate step) — not reported.
    if (nowMs - _startMs < 30000) return;
    final record = BatterySessionRecord(
      engine: engine,
      startMs: _startMs,
      endMs: nowMs,
      startLevel: _startLevel,
      endLevel: endLevel,
      startCharging: _startCharging,
      endCharging: endCharging,
      chargingSeen: _chargingSeen,
      sessionId: _sessionId,
    );
    _sessionId = '';
    _startCharging = null;
    _chargingSeen = false;
    _lastLevel = null;
    _lastCharging = null;
    (_captureOverride ?? onSession)(record);
  }
}

/// One engine's aggregated row on the report page.
class BatteryEngineSummary {
  BatteryEngineSummary({
    required this.engine,
    required this.sessions,
    required this.totalMs,
    required this.drainedPct,
    required this.measuredSessions,
    required this.measuredMs,
    this.chargingSessions = 0,
    this.incompleteSessions = 0,
    this.lastEndMs = 0,
  });

  final String engine;
  final int sessions;
  final int totalMs;

  /// Sum of the measured sessions' drain (can be ≤ 0 when the
  /// device mostly charged during them).
  final int drainedPct;

  /// Sessions with both battery edges known.
  final int measuredSessions;

  /// The measured sessions' total duration — the only honest
  /// denominator for a drain rate.
  final int measuredMs;

  /// Sessions excluded from drain because charging
  /// contaminated the window (scan 28).
  final int chargingSessions;

  /// Sessions recovered after the app stopped (scan 65).
  final int incompleteSessions;

  /// Newest session end — the row's date (scan 66).
  final int lastEndMs;

  /// Percent per connected hour over MEASURED time, or null
  /// when nothing was measured. (Dividing measured drain by
  /// time that includes unmeasured sessions understates the
  /// rate by exactly the unmeasured share.)
  /// Build 2205 (scan 29): no rate from a short window —
  /// extrapolating an 11% drop in 12 minutes of video to
  /// 53.9%/h was noise dressed as a measurement (level
  /// granularity alone is ±1% per edge). The rate appears
  /// only over at least 30 minutes of measured sessions.
  static const int minRateMeasuredMs = 30 * 60 * 1000;

  double? get pctPerHour {
    if (measuredSessions == 0 || measuredMs < minRateMeasuredMs) {
      return null;
    }
    return drainedPct / (measuredMs / 3600000);
  }
}

List<BatteryEngineSummary> batteryEngineSummaries(
  List<BatterySessionRecord> records,
) {
  final byEngine = <String, List<BatterySessionRecord>>{};
  for (final r in records) {
    byEngine.putIfAbsent(r.engine, () => []).add(r);
  }
  final out = [
    for (final e in byEngine.entries)
      BatteryEngineSummary(
        engine: e.key,
        sessions: e.value.length,
        totalMs: e.value.fold(0, (sum, r) => sum + r.durationMs),
        // Only clean measurements sum (scan 28): charging
        // windows neither add nor cancel drain.
        drainedPct: e.value.fold(
          0,
          (sum, r) => sum + (r.measured ? r.drained! : 0),
        ),
        measuredSessions: e.value.where((r) => r.measured).length,
        measuredMs: e.value.fold(
          0,
          (sum, r) => sum + (r.measured ? r.durationMs : 0),
        ),
        chargingSessions: e.value.where((r) => r.chargingTainted).length,
        incompleteSessions: e.value.where((r) => r.incomplete).length,
        lastEndMs: e.value.fold(0, (m, r) => r.endMs > m ? r.endMs : m),
      ),
  ];
  out.sort((a, b) => b.totalMs.compareTo(a.totalMs));
  return out;
}

String formatBatteryDuration(int ms, AppLocalizations l) {
  final minutes = ms ~/ 60000;
  if (minutes < 60) return l.emberBatteryReportMin((minutes).toString());
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0
      ? l.emberBatteryReportH((hours).toString())
      : l.emberBatteryReportHMin((hours).toString(), (rest).toString());
}

/// yyyy-mm-dd in Latin digits (the UI digit rule),
/// local time.
String _batteryDate(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

/// The report page: per-engine session counts, connected time
/// and the battery drained inside those windows — with the
/// estimation limit stated at the top, in the product, not
/// buried. Self-loading: it reads the same document the
/// shell's sampler writes.
class BatteryReportPage extends StatefulWidget {
  const BatteryReportPage({super.key});

  @override
  State<BatteryReportPage> createState() => _BatteryReportPageState();
}

class _BatteryReportPageState extends State<BatteryReportPage> {
  BatteryLog? _log;

  @override
  void initState() {
    super.initState();
    BatteryLog.loadDefault().then(
      (log) {
        if (mounted) setState(() => _log = log);
      },
      onError: (_) {
        // An empty log renders the page's no-sessions state
        // instead of Loading forever; the load is retried the
        // next time the page opens (the failure is not cached).
        if (mounted) setState(() => _log = BatteryLog());
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final log = _log;
    final summaries = log == null
        ? const <BatteryEngineSummary>[]
        : batteryEngineSummaries(log.records);
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Ember.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Ember.text,
        title: Text(
          AppLocalizations.of(context).emberBatteryReportBatteryUsage,
          style: Ember.heading,
          // Build 2228: one line at any font scale — the
          // title ellipsises instead of clipping/wrapping
          // inside the fixed-height app bar.
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: EmberBackground(
        child: ListView(
          // Build 2228 (owner screenshot 2026-12-20): the
          // explanatory text ran under the right edge at
          // his font scale. The page extends behind the
          // app bar and previously honoured only the TOP
          // inset — side/bottom device insets (cutout,
          // gesture/floating-panel area) were ignored, so
          // text could sit under them. All four insets
          // now pad the list, on top of the 16 dp margin,
          // and every text on the page wraps explicitly
          // (softWrap) inside that padded width at any
          // font scale.
          // Build 2229 (owner screenshot 2026-12-22): the
          // text STILL clipped at the right edge, partly
          // under his floating overlay panel — that panel
          // is an overlay window and is NOT reported in
          // viewPadding, so the 2228 inset fix could not
          // see it. The right margin now reserves room
          // for the panel handle beyond the inset.
          padding: EdgeInsets.fromLTRB(
            16 + MediaQuery.of(context).viewPadding.left,
            MediaQuery.of(context).padding.top + kToolbarHeight + 8,
            40 + MediaQuery.of(context).viewPadding.right,
            24 + MediaQuery.of(context).viewPadding.bottom,
          ),
          children: [
            Text(
              AppLocalizations.of(context).emberBatteryReportAndroidDoesNotTell,
              style: Ember.body,
              softWrap: true,
            ),
            const SizedBox(height: 6),
            Text(
              AppLocalizations.of(context).emberBatteryReportHistoryWindow,
              style: Ember.caption,
              softWrap: true,
            ),
            const SizedBox(height: 14),
            if (log == null)
              // Build 2116 (AP-17): the shared loading
              // treatment — orange spinner + caption. These
              // were the only two pages with a bare text.
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Center(
                  child: Column(
                    children: [
                      const CircularProgressIndicator(color: Ember.orange),
                      const SizedBox(height: 12),
                      Text(
                        AppLocalizations.of(context).emberBatteryReportLoading,
                        style: Ember.caption,
                        softWrap: true,
                      ),
                    ],
                  ),
                ),
              )
            else if (summaries.isEmpty)
              GlassCard(
                child: Text(
                  localizeEngineMessage(
                    AppLocalizations.of(context),
                    (AppLocalizations.of(context)
                        .emberBatteryReportNoSessionsRecordedYet),
                  ),
                  style: Ember.body,
                  softWrap: true,
                ),
              )
            else ...[
              GlassCard(
                child: Column(
                  children: [
                    for (var i = 0; i < summaries.length; i++) ...[
                      if (i > 0) const Divider(color: Ember.line, height: 18),
                      _row(summaries[i]),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    await log.clear();
                    if (mounted) setState(() {});
                  },
                  child: Text(
                    AppLocalizations.of(context).emberBatteryReportClearHistory,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(BatteryEngineSummary s) {
    final perHour = s.pctPerHour;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.battery_std_rounded, size: 18, color: Ember.dim),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                localizeEngineMessage(AppLocalizations.of(context), (s.engine)),
                style: Ember.heading.copyWith(fontSize: Ember.fontBody),
                softWrap: true,
              ),
              const SizedBox(height: 2),
              Text(
                AppLocalizations.of(context).emberBatteryReportSessionConnected(
                  (s.sessions).toString(),
                  (s.sessions == 1 ? '' : 's').toString(),
                  (formatBatteryDuration(
                    s.totalMs,
                    AppLocalizations.of(context),
                  )).toString(),
                ),
                style: Ember.body,
                softWrap: true,
              ),
              const SizedBox(height: 2),
              Text(
                localizeEngineMessage(
                  AppLocalizations.of(context),
                  (s.measuredSessions == 0
                      ? AppLocalizations.of(context)
                            .emberBatteryReportBatteryLevelWasNot
                      : AppLocalizations.of(context)
                            .emberBatteryReportBatteryDrainedInThese(
                              (s.drainedPct).toString(),
                              (perHour != null
                                      ? AppLocalizations.of(context)
                                            .emberBatteryReportAboutPerHour(
                                              (perHour.toStringAsFixed(1))
                                                  .toString(),
                                            )
                                      : '')
                                  .toString(),
                            )),
                ),
                style: Ember.body,
                softWrap: true,
              ),
              // Build 2205 (scans 28/29/64/66): what share
              // was actually measured, what was excluded
              // and why, and when — the row used to present
              // whole-device drain as the engine's own with
              // the measured share hidden.
              Text(
                localizeEngineMessage(
                  AppLocalizations.of(context),
                  ([
                    AppLocalizations.of(context).emberBatteryReportMeasuredOf(
                      s.measuredSessions.toString(),
                      s.sessions.toString(),
                    ),
                    if (s.chargingSessions > 0)
                      AppLocalizations.of(context)
                          .emberBatteryReportChargingExcluded(
                            s.chargingSessions.toString(),
                          ),
                    if (s.incompleteSessions > 0)
                      AppLocalizations.of(context)
                          .emberBatteryReportIncompleteSessions(
                            s.incompleteSessions.toString(),
                          ),
                    if (s.measuredSessions > 0 && perHour == null)
                      AppLocalizations.of(context)
                          .emberBatteryReportRateNeedsMore,
                    if (s.lastEndMs > 0)
                      AppLocalizations.of(context)
                          .emberBatteryReportLastSession(
                            _batteryDate(s.lastEndMs),
                          ),
                  ].join(' · ')),
                ),
                style: Ember.caption,
                softWrap: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Build 2207 (rescan N3/D3): the canonical battery-row
/// label for an Xray-carrier session, composed from the
/// SESSION's captured markers only — never current
/// settings, so toggling a helper mid-session cannot
/// split the row. The chain underlay (V2Ray over
/// Psiphon/WARP/DNSTT/OLCRTC), the DNSCrypt proxy and
/// the WG-over-wstunnel forwarder used to fold into the
/// plain base row, making helper-vs-plain drain
/// comparison impossible — the exact blindness scans
/// 27/A6/C7 closed for sidecars/Zapret/WARP-overlay,
/// left for these legs. Canonical (never localized)
/// names, like every battery label. An unknown underlay
/// value names nothing rather than splitting rows on
/// junk. Pure.
String xrayBatteryLabel({
  required String base,
  String underlay = '',
  bool zapret = false,
  bool warpOverlay = false,
  bool dnsCrypt = false,
  bool wgWstunnel = false,
}) {
  var label = switch (underlay) {
    'psiphon' => '$base over Psiphon',
    'warp' => '$base over WARP',
    'dnstt' => '$base over DNSTT',
    'olcrtc' => '$base over OLCRTC',
    _ => base,
  };
  if (zapret) label = '$label + Zapret';
  if (warpOverlay) label = '$label + WARP overlay';
  if (dnsCrypt) label = '$label + DNSCrypt';
  if (wgWstunnel) label = '$label + wstunnel';
  return label;
}
