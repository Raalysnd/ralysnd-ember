import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_settings.dart';
import 'crash_guard.dart';
import 'core/android_core.dart';
import 'core/core_api.dart';
import 'core/core_controller.dart';
import 'core/updates.dart';
import 'core/core_process.dart';
import 'core/ports.dart';
import 'core/tun_service.dart';
import 'desktop/desktop_integration.dart';
import 'net/legacy_ssid_scrub.dart';
import 'ui/app.dart';
import 'ui/ember/ember_updater.dart';
import 'ui/logs_page.dart';

/// The desktop app starts the core as its child process (`-app`) and stops
/// it on quit. Arguments: `--data-dir=<path>` (default: see
/// [CoreLocator.dataDir]) and `--core=<path>` (default:
/// [CoreProcess.executableFrom], `core\firefox-vpn-core.exe` beside the app).
Future<void> main(List<String> args) async {
  // Scan A (M4): on Android the binding is ensured INSIDE
  // runAndroid's guarded zone — initializing it here, out
  // of zone, is the zone-mismatch shape and left startup
  // throws before the net existed.
  if (Platform.isAndroid) return runAndroid();
  WidgetsFlutterBinding.ensureInitialized();
  final dataDir = CoreLocator.dataDir(args);
  final settings = await AppSettings.load(dataDir);
  final process = CoreProcess(
    executable: CoreProcess.executableFrom(args),
    dataDir: dataDir,
  );
  final core = CoreController(
    process.connect,
    moveStoppedCore: (port) async {
      final listen = await CoreLocator.dashboardListen(dataDir);
      await CoreLocator.setDashboardListen(dataDir, withPort(listen, port));
      process.retryNow();
    },
    retryStoppedCore: () async => process.retryNow(),
    // The TUN mode's service, beside the core.
    tunService: Platform.isWindows || Platform.isLinux || Platform.isMacOS
        ? TunService.besideCore(process.executable)
        : null,
  )..start();
  // Build 2183 (W-REVIEWFIX M-3): verbose logging left ON
  // by a previous run is reset at app start — the Logs
  // page used to be the only trigger, so a stale ON kept
  // recording destinations until the user opened Logs.
  // Fire-and-forget: bounded retries until the core
  // answers, silent on failure (the Logs page stays the
  // backstop).
  unawaited(LogsPage.scheduleVerboseLogsResetAtStartup(core));
  // Back in front: the core tries again at once, not after a wait.
  AppLifecycleListener(onResume: core.retryNow);
  final navigatorKey = GlobalKey<NavigatorState>();
  // Before the desktop's: a version installed at the start goes first.
  Updates.start(core, settings, args: args);
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    DesktopIntegration(
      core: core,
      settings: settings,
      process: process,
      navigatorKey: navigatorKey,
      // --hidden: a new version that its update started in the tray.
      startHidden: args.contains('--autostart') || args.contains('--hidden'),
      autostarted: args.contains('--autostart'),
      manageAutostart: !args.any((a) => a.startsWith('--data-dir=')),
    ).start();
  }
  runApp(VpnApp(core: core, settings: settings, navigatorKey: navigatorKey));
}

/// Build 2199 (crash-proof connect): where the Android
/// uncaught-error net journals — the diagnostics journal's
/// own file, set once the data dir is known. Null until
/// then (the net still swallows; it just cannot journal).
String? _androidErrorJournalPath;

/// Build 2254: errors before the journal path is known
/// (startup crash class) are buffered, bounded, and
/// flushed once the path lands — up to 2253 they were
/// silently dropped, so a startup crash left no Dart
/// evidence at all.
final List<String> _earlyAndroidErrors = [];
String _lastUncaughtKey = '';
DateTime? _lastUncaughtAt;

/// Build 2199: one uncaught-error journal line, appended
/// synchronously and best-effort. Synchronous because the
/// error may be the last thing this process does; wrapped
/// because the recorder must never become a failure of its
/// own (the CrashLog rule, Dart side).
void _journalAndroidError(String where, Object error, StackTrace? stack) {
  try {
    // Build 2254: dedupe a repeating build-loop error and
    // bound every record — sync IO per frame with a full
    // stack was a jank/OOM spiral of its own.
    final now = DateTime.now();
    final key = uncaughtKey(where, error);
    if (!shouldJournalUncaught(
      key: key,
      lastKey: _lastUncaughtKey,
      lastAt: _lastUncaughtAt,
      now: now,
    )) {
      return;
    }
    _lastUncaughtKey = key;
    _lastUncaughtAt = now;
    final line =
        '${now.toIso8601String()} \u2717 [uncaught] '
        '${formatUncaughtRecord(where, error, stack)}\n';
    final path = _androidErrorJournalPath;
    if (path == null) {
      if (_earlyAndroidErrors.length < 20) _earlyAndroidErrors.add(line);
      return;
    }
    final file = File(path);
    file.parent.createSync(recursive: true);
    // Build 2254: the uncaught net bypasses the
    // diagnostics sink's rotation, so it bounds the file
    // itself — past 512 KB keep the newest 256 KB tail.
    try {
      if (file.existsSync() && file.lengthSync() > 512 * 1024) {
        final bytes = file.readAsBytesSync();
        file.writeAsBytesSync(
          bytes.sublist(bytes.length - 256 * 1024),
          flush: true,
        );
      }
    } catch (_) {}
    file.writeAsStringSync(line, mode: FileMode.append, flush: true);
  } catch (_) {
    // Evidence is best-effort; staying alive is the point.
  }
}

void _flushEarlyAndroidErrors() {
  final path = _androidErrorJournalPath;
  if (path == null || _earlyAndroidErrors.isEmpty) return;
  try {
    final file = File(path);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      _earlyAndroidErrors.join(),
      mode: FileMode.append,
      flush: true,
    );
  } catch (_) {}
  _earlyAndroidErrors.clear();
}

/// Android: the core runs in this app's process, in a foreground service
/// that keeps the proxy up while the UI is closed.
///
/// Build 2199 (crash-proof connect): the whole Android app
/// runs inside a guarded zone with a PlatformDispatcher
/// error handler. An unhandled async error — an unawaited
/// connect future throwing on a row tap, a platform Error
/// surfaced as a throw — used to kill the process (or, in
/// release, take the isolate down with it). Now it is
/// journaled to diagnostics.log and the app stays up: the
/// connect that failed reports through its own surfaces,
/// and the evidence survives for the export. FlutterError
/// (framework/build errors) journals the same way and
/// still presents, so debug behaviour is unchanged.
Future<void> runAndroid() async {
  // No binding init here: the binding is ensured inside
  // the guarded zone (_runAndroidBody), so binding and
  // runApp share the zone — an out-of-zone init is the
  // zone-mismatch shape Flutter asserts on in debug.
  FlutterError.onError = (details) {
    _journalAndroidError('FlutterError', details.exception, details.stack);
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    _journalAndroidError('PlatformDispatcher', error, stack);
    // Handled: journaled, never fatal.
    return true;
  };
  await runZonedGuarded<Future<void>>(() async {
    try {
      await _runAndroidBody();
    } catch (e, st) {
      // Build 2254 (startup crash): a throw before
      // runApp used to leave a black screen / crash
      // loop with the evidence only in the zone net.
      // Journal it and show a plain failure screen —
      // the app must never die silently at birth.
      _journalAndroidError('startup', e, st);
      WidgetsFlutterBinding.ensureInitialized();
      runApp(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  // Scan A (M4): scrubbed + bounded, never
                  // the raw error (host/token leak on a
                  // screenshot-shareable screen).
                  startupFailureText(e),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      );
    }
  }, (error, stack) => _journalAndroidError('zone', error, stack));
}

Future<void> _runAndroidBody() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Edge to edge: the home page's hero colors the status bar.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  final dataDir = await AndroidCore.dataDir();
  // Build 2199: the uncaught-error journal lives beside
  // the diagnostics journal (xray/diagnostics.log under
  // filesDir, the controller's workDir shape).
  _androidErrorJournalPath =
      '${File(dataDir).parent.path}/xray/diagnostics.log';
  _flushEarlyAndroidErrors();
  // Build 2254 (OOM guard): bound the decoded-image
  // cache. Map tiles/avatars at full size on a
  // multi-thousand-profile store is a classic low-memory
  // kill; 64 MB is generous for this UI.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 64 << 20;
  // Build 2254 perf: bound entry count too, not only
  // bytes — thousands of tiny decodes pin element
  // trees long after their bytes are evicted.
  PaintingBinding.instance.imageCache.maximumSize = 256;
  // Build 2208 round 4 (rescan LB8R3-2): scrub legacy
  // raw-SSID network keys from every per-network store
  // and its .bak/.corrupt/.tmp siblings NOW, awaited
  // before settings/controllers/features load — the
  // WARP-learning, cfnet and WG-memory stores load
  // lazily, so their round-3 load-path migration alone
  // left the plaintext on disk indefinitely for a user
  // who never used the feature again. Best-effort and
  // never throws; a clean store costs one byte precheck
  // and no rewrite.
  // Build 2254 perf: loadMode is two independent
  // channel reads; start it now so it overlaps the
  // disk scrub + settings load instead of serializing
  // after them on the startup path. Awaited below,
  // before runApp, so first frame still sees the mode.
  final loadModeFuture = AndroidCore.loadMode();
  await scrubLegacySsidStoresAtStartup(dataDir);
  final settings = await AppSettings.load(dataDir);
  await loadModeFuture;
  final core = CoreController(
    AndroidCore(dataDir).connect,
    turnOn: AndroidCore.setOn,
  )..start();
  // Build 2183 (W-REVIEWFIX M-3): verbose logging left ON
  // by a previous run is reset at app start — see the
  // desktop entry above; same bounded, silent, Logs-page
  // backstop.
  unawaited(LogsPage.scheduleVerboseLogsResetAtStartup(core));
  AppLifecycleListener(onResume: core.retryNow);
  // Build 2071 (review §3.3): the inherited update checker is
  // NOT started on Android. It polls the upstream repo
  // (armanlife/firefox-vpn-client) every 5 days and can surface
  // a foreign "Firefox-VPN" update in this app. Updates.start
  // also refuses Android itself, so no other entry point can
  // revive it on this platform. The desktop entry above keeps
  // its behaviour.
  // Build 2075: Ember now HAS its own feed — the public
  // GitHub Releases of Mojdee12/ralysnd-ember, where every
  // build is published — so Android gets its own updater
  // (EmberUpdater): a silent check once per 24 h plus the
  // Settings "App updates" panel, downloading and installing
  // from inside the app. The upstream checker stays off.
  EmberUpdater.start(settings, dataDir);
  runApp(VpnApp(core: core, settings: settings));
}
