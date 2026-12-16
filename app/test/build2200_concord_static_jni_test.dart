// Build 2200 — Concord connect-tap crash (owner verdict
// 2026-12-16 21:10 Tehran: 2199 still crashes tapping
// connect with the Concord toggle ON, nothing new in log).
//
// Root cause, dexdump-proven on the packaged 2199 APK:
// ConcordCore's JNI callbacks are @JvmStatic in a Kotlin
// object, so R8 emits them as STATIC methods
// (access 0x0019). The JNI shim resolved them with
// GetMethodID and called them with Call*Method (instance
// dispatch). ART aborts the process on that mismatch —
// uncatchable from Java/Dart, so the 2199 Throwable nets
// could not help. 2198 masked it (R8 renamed callbacks,
// GetMethodID returned null, graceful -1); 2199's keep
// rule unmasked it.
//
// Fix: shim resolves/calls via GetStaticMethodID +
// CallStatic*Method on a global class ref;
// scripts/check-concord-dex.py asserts the callbacks are
// static in the packaged dex; CrashLog appends fsync so
// breadcrumbs are durable before each native step, and
// ConcordCore breadcrumbs each step's success too.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String rel) => File(rel).readAsStringSync();

const _kt = 'android/app/src/main/kotlin/com/ralysnd/ember';

void main() {
  group('concord JNI static dispatch (2200)', () {
    final shim = _read('android/app/src/main/cpp/concord_jni.c');

    test('callbacks resolved as static methods', () {
      expect('GetStaticMethodID'.allMatches(shim).length, 4);
      expect(shim.contains('GetMethodID(env, cls'), isFalse);
    });

    test('callbacks called as static methods', () {
      for (final call in [
        'CallStaticBooleanMethod',
        'CallStaticIntMethod',
        'CallStaticObjectMethod',
        'CallStaticVoidMethod',
      ]) {
        expect(shim.contains(call), isTrue, reason: call);
      }
      // No instance dispatch remains.
      expect(RegExp(r'Call(Boolean|Int|Object|Void)Method').hasMatch(shim),
          isFalse);
    });

    test('global class ref, not instance ref', () {
      expect(shim.contains('static jclass g_core_cls'), isTrue);
      expect(shim.contains('NewGlobalRef(env, thiz)'), isFalse);
    });

    test('kotlin callbacks stay @JvmStatic (dex static)', () {
      final kt = _read('$_kt/ConcordCore.kt');
      for (final name in [
        'hostProtect',
        'hostResolveUid',
        'hostResolvePackage',
        'onConcordMessage',
      ]) {
        expect(kt.contains('@JvmStatic\n    fun $name'), isTrue,
            reason: name);
      }
    });

    test('dex gate asserts static callbacks', () {
      final gate = _read('../scripts/check-concord-dex.py');
      expect(gate.contains('ACC_STATIC'), isTrue);
      expect(gate.contains('concord_callback_flags'), isTrue);
    });
  });

  group('durable breadcrumbs (2200)', () {
    test('crash log appends fsync', () {
      final kt = _read('$_kt/CrashLog.kt');
      expect(kt.contains('out.fd.sync()'), isTrue);
    });

    test('concord steps breadcrumb before and after', () {
      final kt = _read('$_kt/ConcordCore.kt');
      for (final tag in [
        'concord:loadLibrary"',
        'concord:loadLibrary-ok',
        'concord:nativeStart"',
        'concord:nativeStart-ok',
        'concord:nativeOpen"',
        'concord:nativeOpen-ok',
      ]) {
        expect(kt.contains(tag), isTrue, reason: tag);
      }
    });
  });
}
