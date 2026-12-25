/// Streaming delta apply (build 2244, owner 2026-12-25
/// «دلتا هنوزم اررور حجم میده»).
///
/// The in-memory applyEmberDelta held the whole base APK
/// (~279 MB), the whole patched APK (~279 MB) and a
/// sublist copy of the largest copy chunk (~232 MB on the
/// real v2242 -> v2243 delta) at once — ~893 MB RSS
/// measured on desktop with the real release files. On
/// the phone that hit the app's memory ceiling, the
/// failure was swallowed, and the updater silently fell
/// back to the whole ~279 MB download: the owner's
/// "size error". This apply streams instead: the base is
/// read through a 1 MiB buffer, the patched file is
/// written sequentially (chunks are in increasing offset
/// order; gaps copy the base at the same offset, exactly
/// the in-memory semantics), and the SHA-256 is folded
/// in as bytes are written — no second hash pass, no
/// whole-file allocation. Peak extra memory is the delta
/// bytes themselves (~8 MB) plus the 1 MiB buffer.
///
/// Returns the patched file's hex SHA-256 when it equals
/// BOTH the delta header's hash and [expectedDigest]
/// (the feed's, when given) and the declared total equals
/// [expectedSize] (when given); null on any malformed
/// delta, out-of-range chunk, trailing bytes, hash
/// mismatch, IO failure, or cancellation. The caller
/// deletes the partial output on null — never an
/// installable file.
library;

import 'dart:io';
import 'dart:typed_data';

import 'delta_update.dart';
import 'sha256.dart';

/// The streaming buffer: copy chunks and gaps move
/// through at most this many bytes at a time.
const int emberDeltaStreamBufferBytes = 1024 * 1024;

typedef _Chunk = ({
  int kind, // 0 literal, 1 copy
  int offset,
  int length,
  int source, // literal: offset in delta; copy: offset in base
});

Future<String?> applyEmberDeltaToFile({
  required File base,
  required Uint8List delta,
  required File output,
  int? expectedSize,
  String expectedDigest = '',
  void Function(double fraction)? onProgress,
  bool Function()? shouldContinue,
}) async {
  RandomAccessFile? baseRaf;
  RandomAccessFile? outRaf;
  try {
    if (delta.length < 52) return null;
    final magic = String.fromCharCodes(delta.sublist(0, 8));
    if (magic != 'EMBERDL1' && magic != 'EMBERDL2') return null;
    final v2 = magic == 'EMBERDL2';
    final view = ByteData.sublistView(delta);
    final total = view.getUint64(8);
    if (total <= 0 || total > emberDeltaMaxPatchedBytes) return null;
    if (expectedSize != null && expectedSize > 0 && total != expectedSize) {
      return null;
    }
    final expectedHashHex = [
      for (final b in delta.sublist(16, 48))
        b.toRadixString(16).padLeft(2, '0'),
    ].join();
    final baseLength = await base.length();
    // Parse + validate every chunk before writing a byte,
    // so a malformed delta never produces a 279 MB part.
    final count = view.getUint32(48);
    var pos = 52;
    final chunks = <_Chunk>[];
    var prevEnd = -1;
    for (var c = 0; c < count; c++) {
      var kind = 0;
      if (v2) {
        if (pos + 13 > delta.length) return null;
        kind = delta[pos];
        pos += 1;
        if (kind != 0 && kind != 1) return null;
      } else if (pos + 12 > delta.length) {
        return null;
      }
      final offset = view.getUint64(pos);
      final length = view.getUint32(pos + 8);
      pos += 12;
      if (offset > total || length > total - offset) return null;
      if (c > 0 && offset <= prevEnd) return null;
      prevEnd = offset + length - 1;
      if (kind == 1) {
        if (pos + 8 > delta.length) return null;
        final baseOffset = view.getUint64(pos);
        pos += 8;
        if (baseOffset > baseLength || length > baseLength - baseOffset) {
          return null;
        }
        chunks.add((
          kind: kind,
          offset: offset,
          length: length,
          source: baseOffset,
        ));
      } else {
        if (pos + length > delta.length) return null;
        chunks.add((kind: kind, offset: offset, length: length, source: pos));
        pos += length;
      }
    }
    if (pos != delta.length) return null; // trailing bytes

    await output.parent.create(recursive: true);
    baseRaf = await base.open();
    outRaf = await output.open(mode: FileMode.write);
    final hasher = Sha256();
    final buffer = Uint8List(emberDeltaStreamBufferBytes);
    final zeros = Uint8List(emberDeltaStreamBufferBytes);
    var written = 0;
    var lastReported = -1.0;

    void report() {
      if (onProgress == null) return;
      final fraction = total == 0 ? 1.0 : written / total;
      if (fraction - lastReported >= 0.01 || fraction >= 1) {
        lastReported = fraction;
        onProgress(fraction.clamp(0, 1));
      }
    }

    Future<bool> emit(Uint8List bytes, int start, int end) async {
      if (shouldContinue != null && !shouldContinue()) return false;
      final viewBytes = Uint8List.sublistView(bytes, start, end);
      hasher.add(viewBytes);
      await outRaf!.writeFrom(viewBytes);
      written += end - start;
      report();
      return true;
    }

    // Copies [length] base bytes starting at [baseOffset]
    // through the 1 MiB buffer; past the base's end the
    // in-memory semantics are zero bytes.
    Future<bool> emitFromBase(int baseOffset, int length) async {
      var done = 0;
      while (done < length) {
        final at = baseOffset + done;
        final step = (length - done).clamp(0, emberDeltaStreamBufferBytes);
        if (at >= baseLength) {
          if (!await emit(zeros, 0, step)) return false;
        } else {
          final readable = step.clamp(0, baseLength - at);
          await baseRaf!.setPosition(at);
          final read = await baseRaf!.readInto(buffer, 0, readable);
          if (read != readable) return false;
          if (!await emit(buffer, 0, read)) return false;
          if (readable < step && !await emit(zeros, 0, step - readable)) {
            return false;
          }
        }
        done += step;
      }
      return true;
    }

    var cursor = 0;
    for (final chunk in chunks) {
      if (chunk.offset > cursor) {
        // Gap: base bytes at the same offset (zeros past
        // the base), exactly applyEmberDelta's pre-fill.
        if (!await emitFromBase(cursor, chunk.offset - cursor)) return null;
        cursor = chunk.offset;
      }
      if (chunk.kind == 1) {
        if (!await emitFromBase(chunk.source, chunk.length)) return null;
      } else {
        var done = 0;
        while (done < chunk.length) {
          final step = (chunk.length - done).clamp(
            0,
            emberDeltaStreamBufferBytes,
          );
          if (!await emit(delta, chunk.source + done, chunk.source + done + step)) {
            return null;
          }
          done += step;
        }
      }
      cursor = chunk.offset + chunk.length;
    }
    if (cursor < total) {
      if (!await emitFromBase(cursor, total - cursor)) return null;
    }
    await outRaf.flush();
    final hex = hasher.hex();
    if (hex != expectedHashHex) return null;
    if (expectedDigest.isNotEmpty &&
        hex != expectedDigest.toLowerCase()) {
      return null;
    }
    report();
    return hex;
  } catch (_) {
    return null;
  } finally {
    try {
      await outRaf?.close();
    } catch (_) {}
    try {
      await baseRaf?.close();
    } catch (_) {}
  }
}
