// Build 2244 — streaming delta apply regression lock
// (owner 2026-12-25 «دلتا هنوزم اررور حجم میده»).
//
// Diagnosis (real v2242 -> v2243 files): applyEmberDelta
// held base ~279 MB + patched ~279 MB + a ~232 MB
// sublist copy of the largest copy chunk in memory at
// once (~893 MB RSS on desktop); on the phone it hit
// the memory ceiling, failed silently, and the whole
// APK download ran. The streaming apply must reproduce
// the target byte-exact through a 1 MiB buffer — here
// with a copy chunk several times the buffer, shifted
// in the base like real zip entries — hash while
// writing, report progress, and refuse tampering.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/delta_apply_io.dart';
import 'package:firefox_vpn/xray/delta_update.dart';
import 'package:firefox_vpn/xray/sha256.dart';

Uint8List _pattern(int length, int seed) {
  final out = Uint8List(length);
  var x = seed;
  for (var i = 0; i < length; i++) {
    x = (x * 1103515245 + 12345) & 0x7fffffff;
    out[i] = (x >> 8) & 0xff;
  }
  return out;
}

/// Hand-built v2 delta: literal head, one huge copy chunk
/// from a shifted base offset, literal tail.
Uint8List _delta({
  required Uint8List target,
  required int copyOffset,
  required int copyLength,
  required int copyBaseOffset,
}) {
  final out = BytesBuilder(copy: false);
  out.add('EMBERDL2'.codeUnits);
  out.add((ByteData(8)..setUint64(0, target.length)).buffer.asUint8List());
  final hex = (Sha256()..add(target)).hex();
  out.add([
    for (var i = 0; i < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ]);
  out.add((ByteData(4)..setUint32(0, 3)).buffer.asUint8List());
  void chunk(int kind, int offset, int length, [int baseOffset = 0]) {
    out.add([kind]);
    out.add((ByteData(8)..setUint64(0, offset)).buffer.asUint8List());
    out.add((ByteData(4)..setUint32(0, length)).buffer.asUint8List());
    if (kind == 1) {
      out.add((ByteData(8)..setUint64(0, baseOffset)).buffer.asUint8List());
    } else {
      out.add(Uint8List.sublistView(target, offset, offset + length));
    }
  }

  chunk(0, 0, copyOffset);
  chunk(1, copyOffset, copyLength, copyBaseOffset);
  final tail = copyOffset + copyLength;
  chunk(0, tail, target.length - tail);
  return out.takeBytes();
}

void main() {
  group('2244 streaming delta apply', () {
    late Directory dir;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('ember2244');
    });
    tearDown(() async {
      await dir.delete(recursive: true);
    });

    test('huge shifted copy chunk streams byte-exact', () async {
      // Base 4 MiB; target = 100 KB literal + 3 MiB copy
      // from base offset 500 KB + 50 KB literal. The copy
      // chunk is 3x the streaming buffer, like the real
      // 232 MB chunk vs the 1 MiB buffer.
      final base = _pattern(4 * 1024 * 1024, 7);
      final target = Uint8List(100 * 1024 + 3 * 1024 * 1024 + 50 * 1024);
      target.setRange(0, 100 * 1024, _pattern(100 * 1024, 11));
      target.setRange(
        100 * 1024,
        100 * 1024 + 3 * 1024 * 1024,
        Uint8List.sublistView(base, 500 * 1024, 500 * 1024 + 3 * 1024 * 1024),
      );
      target.setRange(
        target.length - 50 * 1024,
        target.length,
        _pattern(50 * 1024, 13),
      );
      final delta = _delta(
        target: target,
        copyOffset: 100 * 1024,
        copyLength: 3 * 1024 * 1024,
        copyBaseOffset: 500 * 1024,
      );
      // The in-memory reference agrees on the shape.
      expect(applyEmberDelta(base, delta), target);

      final baseFile = File('${dir.path}/base.apk')
        ..writeAsBytesSync(base);
      final outFile = File('${dir.path}/out.apk');
      final progress = <double>[];
      final hex = await applyEmberDeltaToFile(
        base: baseFile,
        delta: delta,
        output: outFile,
        expectedSize: target.length,
        expectedDigest: (Sha256()..add(target)).hex(),
        onProgress: progress.add,
      );
      expect(hex, (Sha256()..add(target)).hex());
      expect(await outFile.readAsBytes(), target);
      expect(progress, isNotEmpty);
      expect(progress.last, 1);
      for (var i = 1; i < progress.length; i++) {
        expect(progress[i], greaterThanOrEqualTo(progress[i - 1]));
      }
    });

    test('gaps copy the base at the same offset', () async {
      final base = _pattern(300000, 17);
      final target = Uint8List.fromList(base);
      target.setRange(1000, 2000, _pattern(1000, 19));
      final delta = buildEmberDelta(base, target);
      final baseFile = File('${dir.path}/base.apk')
        ..writeAsBytesSync(base);
      final outFile = File('${dir.path}/out.apk');
      final hex = await applyEmberDeltaToFile(
        base: baseFile,
        delta: delta,
        output: outFile,
        expectedSize: target.length,
      );
      expect(hex, isNotNull);
      expect(await outFile.readAsBytes(), target);
    });

    test('tampered delta / wrong digest / cancel refuse', () async {
      final base = _pattern(200000, 23);
      final target = _pattern(200000, 29);
      final delta = buildEmberDelta(base, target);
      final baseFile = File('${dir.path}/base.apk')
        ..writeAsBytesSync(base);

      final tampered = Uint8List.fromList(delta);
      tampered[tampered.length - 1] ^= 0xff;
      expect(
        await applyEmberDeltaToFile(
          base: baseFile,
          delta: tampered,
          output: File('${dir.path}/a.apk'),
        ),
        isNull,
      );
      expect(
        await applyEmberDeltaToFile(
          base: baseFile,
          delta: delta,
          output: File('${dir.path}/b.apk'),
          expectedDigest: '00' * 32,
        ),
        isNull,
      );
      expect(
        await applyEmberDeltaToFile(
          base: baseFile,
          delta: delta,
          output: File('${dir.path}/c.apk'),
          shouldContinue: () => false,
        ),
        isNull,
      );
      // Declared total beyond the ceiling: clean refusal.
      final huge = Uint8List.fromList(delta);
      ByteData.sublistView(huge).setUint64(8, emberDeltaMaxPatchedBytes + 1);
      expect(
        await applyEmberDeltaToFile(
          base: baseFile,
          delta: huge,
          output: File('${dir.path}/d.apk'),
        ),
        isNull,
      );
    });

    test('updater streams, shows fallback, CI ships 3 deltas', () {
      final updater = File(
        'lib/ui/ember/ember_updater.dart',
      ).readAsStringSync();
      expect(updater, contains('applyEmberDeltaToFile'));
      // The whole-base in-memory path is gone.
      expect(updater, isNot(contains('base.readAsBytes()')));
      expect(updater, isNot(contains('applyEmberDelta(\n')));
      expect(updater, contains('progress = 0.3 + fraction * 0.7'));

      final settings = File(
        'lib/ui/ember/ember_settings.dart',
      ).readAsStringSync();
      expect(settings, contains('Delta update unavailable:'));
      expect(settings, contains('u.lastDeltaFallback'));

      final workflow = File(
        '../.github/workflows/android.yml',
      ).readAsStringSync();
      expect(workflow, contains('Delta packages (3 previous releases'));
      expect(workflow, contains('[:3]'));
    });
  });
}
