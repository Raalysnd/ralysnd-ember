import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('2253 chained underlay waits for supervisor revival', () {
    final dart = File('lib/xray/xray_controller.dart').readAsStringSync();
    expect(dart, contains('chainRetry: true'));
    expect(dart, contains('Duration(seconds: 185)'));
    expect(dart, contains('waiting for the supervisor revival'));
    expect(dart, contains('no WARP-only exit was left standing'));
    final kt = File(
      'android/app/src/main/kotlin/com/ralysnd/ember/EmberWarpCore.kt',
    ).readAsStringSync();
    expect(kt, contains('greetingSuccessMs + 30_000L'));
    expect(kt, contains('retry rounds until the deadline'));
  });
}
