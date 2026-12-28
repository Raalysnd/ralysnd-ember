/// Scan A (L3): bounded log-tail reads. The log viewers
/// used readAsBytes()/readAsString() on the WHOLE file
/// then kept a tail — crash.log in particular grows
/// across every engine and process, so opening Logs (or
/// the load-time last-crash read) could pull megabytes
/// into memory to show 64–128 KB. This seeks to the tail
/// and reads only [maxBytes].
library;

import 'dart:convert';
import 'dart:io';

/// The last [maxBytes] of [file] as text (lenient decode),
/// or null when the file does not exist. Throws only on
/// real IO errors, like the reads it replaces.
Future<String?> readLogTail(File file, {int maxBytes = 128 * 1024}) async {
  if (!await file.exists()) return null;
  final raf = await file.open();
  try {
    final length = await raf.length();
    final start = length > maxBytes ? length - maxBytes : 0;
    await raf.setPosition(start);
    final bytes = await raf.read(length - start);
    return utf8.decode(bytes, allowMalformed: true);
  } finally {
    await raf.close();
  }
}

/// The last [maxLines] lines of [file]'s bounded tail, or
/// null when absent. [maxBytes] bounds the read; a line
/// cut at the tail boundary is dropped when the file was
/// longer than the window.
Future<List<String>?> readLogTailLines(
  File file, {
  int maxLines = 300,
  int maxBytes = 256 * 1024,
}) async {
  final text = await readLogTail(file, maxBytes: maxBytes);
  if (text == null) return null;
  var lines = text.split('\n');
  // A partial first line (window cut mid-line) is not a
  // record; drop it when more lines follow.
  if (lines.length > maxLines + 1) lines = lines.sublist(1);
  return lines.length > maxLines
      ? lines.sublist(lines.length - maxLines)
      : lines;
}
