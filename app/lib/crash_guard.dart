/// Build 2254 (owner: mobile crashes constantly): the
/// pure crash-diagnosis helpers shared by the startup
/// error net (main.dart) and the controller's last-crash
/// surfacing. Everything here is bounded and scrubbed —
/// a crash recorder that grows unbounded, repeats a
/// build-loop error every frame with synchronous IO, or
/// leaks a host/token into a shareable report is itself
/// a crash/OOM cause.
library;

import 'xray/store_secrets.dart'
    show currentDiagnosticKnownSecrets, scrubDiagnosticText;

/// One uncaught-error journal record, bounded: the error
/// truncated, the stack capped at [maxStackLines] frames.
/// The full evidence still lives in crash.log (native)
/// and the diagnostics export tail.
String formatUncaughtRecord(
  String where,
  Object error,
  StackTrace? stack, {
  int maxErrorChars = 500,
  int maxStackLines = 12,
}) {
  var text = scrubDiagnosticText(
    '$error',
    knownSecrets: currentDiagnosticKnownSecrets(),
  );
  if (text.length > maxErrorChars) {
    text = '${text.substring(0, maxErrorChars)}…';
  }
  final frames = (stack?.toString() ?? '')
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .take(maxStackLines)
      .join('\n');
  return '$where: $text${frames.isEmpty ? '' : '\n$frames'}';
}

/// Dedupe key for an uncaught error: same site + same
/// error head. A widget build error repeats every frame;
/// journaling each one with sync IO is a jank/OOM spiral.
String uncaughtKey(String where, Object error) {
  final head = '$error';
  return '$where|${head.length > 160 ? head.substring(0, 160) : head}';
}

/// True when [key] should be journaled now: a new key, or
/// the same key after [window] (a recurring crash still
/// leaves a periodic trace, never a flood).
bool shouldJournalUncaught({
  required String key,
  required String lastKey,
  required DateTime? lastAt,
  required DateTime now,
  Duration window = const Duration(seconds: 10),
}) {
  if (key != lastKey || lastAt == null) return true;
  return now.difference(lastAt) >= window;
}

/// The last native crash record's one-line summary from
/// crash.log text (CrashLog.formatRecord shape), or ''
/// when the text holds no record. Scrubbed + truncated:
/// safe for diagnostics and the problem report.
String lastCrashSummary(String crashLogText, {int maxChars = 240}) {
  const marker = '==== ember crash record ====';
  final at = crashLogText.lastIndexOf(marker);
  if (at < 0) return '';
  final block = crashLogText.substring(at);
  String field(String name) {
    for (final line in block.split('\n').take(8)) {
      if (line.startsWith('$name: ')) {
        return line.substring(name.length + 2).trim();
      }
    }
    return '';
  }

  final time = field('time');
  final where = field('where');
  final throwable = field('throwable');
  if (throwable.isEmpty && where.isEmpty) return '';
  // Where/throwable CLASS are code identifiers (the
  // diagnosis); only the message is scrubbed — the
  // generic scrub redacts dotted class names as hosts.
  final safeWhere = where.replaceAll(RegExp(r'[^A-Za-z0-9_.$]'), '');
  final colon = throwable.indexOf(': ');
  final cls = colon < 0 ? throwable : throwable.substring(0, colon);
  final msg = colon < 0 ? '' : throwable.substring(colon + 2);
  final safeCls = cls.replaceAll(RegExp(r'[^A-Za-z0-9_.$]'), '');
  var summary = [
    if (time.isNotEmpty) time,
    if (safeWhere.isNotEmpty) 'at $safeWhere',
    if (safeCls.isNotEmpty)
      msg.isEmpty
          ? safeCls
          : '$safeCls: ${scrubDiagnosticText(msg, knownSecrets: currentDiagnosticKnownSecrets())}',
  ].join(' · ');
  if (summary.length > maxChars) {
    summary = '${summary.substring(0, maxChars)}…';
  }
  return summary;
}

/// The last breadcrumb tag in crash.log text (the dying
/// step a native abort left behind), or ''.
String lastBreadcrumb(String crashLogText) {
  final lines = crashLogText.split('\n');
  for (var i = lines.length - 1; i >= 0; i--) {
    final line = lines[i];
    final at = line.indexOf('[breadcrumb] ');
    if (at >= 0) {
      final tag = line.substring(at + '[breadcrumb] '.length).trim();
      if (tag.isNotEmpty) {
        return scrubDiagnosticText(
          tag,
          knownSecrets: currentDiagnosticKnownSecrets(),
        );
      }
    }
  }
  return '';
}

/// Scan A (M4): the startup failure screen's text. The raw
/// error can carry a host, path or token (a store/parse
/// failure quoting its input) — the screen is screenshot-
/// shareable, so it shows only the scrubbed, bounded head.
/// The full record stays in the diagnostics journal.
String startupFailureText(Object error) {
  var text = scrubDiagnosticText(
    '$error',
    knownSecrets: currentDiagnosticKnownSecrets(),
  ).trim();
  if (text.length > 240) text = '${text.substring(0, 240)}…';
  if (text.isEmpty) text = 'unknown startup error';
  return 'Ember failed to start.\n\n$text\n\n'
      'The failure was recorded in diagnostics. '
      'Restart the app; if it repeats, send the '
      'diagnostics export.';
}
