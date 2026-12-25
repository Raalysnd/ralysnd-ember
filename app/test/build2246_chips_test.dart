/// Build 2246 (owner screenshot 2026-12-25): the V2Ray
/// protocol filter chips wrapped over ~5 rows. They are
/// ONE horizontal scrolling row now, like the subscription
/// chip strip above them — same chips, same selection,
/// same compact style.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final servers = File('lib/ui/ember/ember_servers.dart').readAsStringSync();

  test('protocol chips: one horizontal scroll row, no Wrap', () {
    final start = servers.indexOf('Build 2246 (owner screenshot');
    expect(start, greaterThan(0));
    final strip = servers.substring(
      start,
      servers.indexOf('const SizedBox(height: 10)', start),
    );
    expect(strip, contains('SingleChildScrollView('));
    expect(strip, contains('scrollDirection: Axis.horizontal'));
    expect(strip, contains('child: Row('));
    expect(strip, isNot(contains('Wrap(')));
  });

  test('selection + compact style preserved', () {
    final start = servers.indexOf('Build 2246 (owner screenshot');
    final strip = servers.substring(
      start,
      servers.indexOf('const SizedBox(height: 10)', start),
    );
    // All + every protocol + By-country, same predicates.
    expect(strip, contains('selected: _filter == null'));
    expect(strip, contains('for (final proto in Protocol.values)'));
    expect(strip, contains('selected: _filter == proto'));
    expect(strip, contains('selected: _groupByCountry'));
    expect('compact: true'.allMatches(strip).length, 3);
    // Intrinsic-width chips with the strip's 6px gaps,
    // like the subscription strip above.
    expect(strip, contains('const SizedBox(width: 6)'));
  });
}
