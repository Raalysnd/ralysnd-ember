/// Build 2254 perf quick wins (bounded, no engine
/// change): startup loadMode overlaps disk work and its
/// two channel reads run in parallel; image cache bound
/// by count as well as bytes; server-list filter
/// lower-cases the query once per build, not per profile.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src(String p) => File(p).readAsStringSync();

void main() {
  test('2254 perf pins', () {
    final main = _src('lib/main.dart');
    expect(main, contains('imageCache.maximumSize = 256'));
    expect(main, contains('final loadModeFuture = AndroidCore.loadMode();'));
    expect(main, contains('await loadModeFuture;'));
    // loadMode starts before the scrub, awaited after.
    expect(
      main.indexOf('loadModeFuture ='),
      lessThan(main.indexOf('scrubLegacySsidStoresAtStartup(dataDir);\n  final settings')),
    );
    final core = _src('lib/core/android_core.dart');
    expect(core, contains('Future.wait<Object?>'));
    final servers = _src('lib/ui/ember/ember_servers.dart');
    final shown = servers.substring(servers.indexOf('List<Profile> _shown'));
    expect(
      shown.indexOf('final q = _query.toLowerCase();'),
      lessThan(shown.indexOf('return all.where')),
    );
  });
}
