/// Build 2208 round 3, lane C — rescan 2208r2 LE-1..LE-5.
/// Engine/controller/catalog text built as canonical English
/// outside lib/ui is rendered localized at the UI boundary by
/// localizeEngineMessage: English byte-identical, Persian
/// template parity, unknown user/server text unchanged.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/engine_message_localizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = lookupAppLocalizations(const ui.Locale('en'));
  final fa = lookupAppLocalizations(const ui.Locale('fa'));
  final persian = RegExp(r'[\u0600-\u06FF]');

  // Representative canonical messages per LE class.
  const samples = <String>[
    // LE-1 controller notices/errors.
    'Another engine did not stop, so this engine was not started. '
        'Disconnect it first, then connect again.',
    'State refresh failed: boom',
    // LE-2 diagnostics/check surfaces.
    'All 5 services answered through this node.',
    '3 of 5 services answered through this node.',
    // LE-5 subscription/import/config validation.
    'Subscription fetch failed.',
    'Subscription answered HTTP 403.',
    'Top level must be a JSON object: {"key": ...}',
  ];

  test('en rendering is byte-identical to the canonical message', () {
    for (final s in samples) {
      expect(localizeEngineMessage(en, s), s);
    }
  });

  test('fa rendering is Persian and keeps interpolated values', () {
    for (final s in samples) {
      final out = localizeEngineMessage(fa, s);
      expect(out, isNot(s), reason: s);
      expect(persian.hasMatch(out), isTrue, reason: '$s -> $out');
    }
    expect(
      localizeEngineMessage(fa, 'Subscription answered HTTP 403.'),
      contains('403'),
    );
    expect(
      localizeEngineMessage(fa, 'All 5 services answered through this node.'),
      contains('5'),
    );
  });

  test('code prefixes never reach the fa UI raw', () {
    for (final prefix in [
      'IDENTITY_BLOCKED|',
      'Bad state: ',
      'FormatException: ',
      'StateError: ',
      'Exception: ',
      'CloudflareApiException(7): ',
    ]) {
      final out = localizeEngineMessage(fa, '${prefix}Subscription fetch failed.');
      expect(out.contains(prefix.trim()), isFalse, reason: prefix);
      expect(persian.hasMatch(out), isTrue, reason: prefix);
    }
  });

  test('multi-line messages render segment by segment', () {
    final out = localizeEngineMessage(
      fa,
      'Subscription fetch failed.\nAll 5 services answered through this node.',
    );
    expect(out.split('\n'), hasLength(2));
    expect(persian.hasMatch(out), isTrue);
    expect(out.contains('Subscription'), isFalse);
  });

  test('unknown user/server text passes through unchanged', () {
    const userText = 'My own server note from the provider';
    expect(localizeEngineMessage(fa, userText), userText);
    expect(localizeEngineMessage(en, userText), userText);
    expect(localizeEngineMessageOrNull(fa, null), isNull);
    expect(localizeEngineMessageOrNull(fa, ''), '');
  });

  test('engineText + cfDoctor ARB parity en/fa with placeholders', () {
    Map<String, dynamic> arb(String path) =>
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final enArb = arb('lib/l10n/app_en.arb');
    final faArb = arb('lib/l10n/app_fa.arb');
    final keys = enArb.keys
        .where((k) => k.startsWith('engineText') || k.startsWith('cfDoctor'))
        .where((k) => !k.startsWith('@'))
        .toList();
    expect(keys.length, greaterThan(900));
    final placeholder = RegExp(r'\{[a-z]\}');
    for (final k in keys) {
      expect(faArb.containsKey(k), isTrue, reason: k);
      final enPh = placeholder
          .allMatches(enArb[k] as String)
          .map((m) => m.group(0))
          .toSet();
      final faPh = placeholder
          .allMatches(faArb[k] as String)
          .map((m) => m.group(0))
          .toSet();
      expect(faPh, enPh, reason: k);
    }
  });

  test('cfDoctor stage/verdict words: en pinned, fa Persian', () {
    expect(en.cfDoctorStepTriage, 'triage');
    expect(en.cfDoctorVerdictPass, 'PASS');
    expect(en.cfDoctorVerdictSkipped, 'SKIPPED');
    expect(persian.hasMatch(fa.cfDoctorStepTriage), isTrue);
    expect(persian.hasMatch(fa.cfDoctorVerdictPass), isTrue);
  });
}
