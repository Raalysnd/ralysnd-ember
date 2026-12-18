/// Build 2208 round 4, lane C — rescan 2208r3 LF-1/LF-2.
/// LF-1: canonical English must be localized BEFORE it
/// becomes an argument of an already-Persian template, a
/// joined list item, or a truncated SnackBar head — the
/// outer wrap on the composed Persian string is a no-op.
/// LF-2: producers that had no template at all now have
/// engineText0973..0987 (en canonical, fa Persian).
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

  // LF-2 canonical producers (exact templates).
  const lf2Exact = <String>[
    'Personal Conduit needs a pairing — paste a psiphon://pair/ link '
        'in Psiphon settings first.',
    'The winner config did not parse.',
    'Warp country list and per-country ping',
    'Warp country list and per-country ping, ported from Ralysnd '
        '(MLM), GPL-3.0.',
    'Cloudflare components (Warp relay, deployers, CFNet/Doctor)',
    'Warp identity relay, Warp ladder, Cloudflare panel/worker '
        'deployers, GST relay, CFNet + CFDoctor (diagnosis only), '
        'panel config fetch, Cloud groups, clean-IP combine, Arena '
        'panel race, Config Studio client, usage failure breakdown, '
        'panel error surfacing + redeploy, IPv6 clean-IP pool, '
        'registry enumeration + install-as-prep, ported from '
        'Ralysnd (MLM), GPL-3.0.',
    'Concord core (concord-net)',
    // 2209: Concord on by default — producer wording
    // updated in licenses_page + engineText0981.
    'The Concord engine is the Rust core by concord-net, '
        'built from source and driven over its C ABI. It is on '
        'by default and dials V2Ray profiles while its Settings '
        'switch is on, falling back to the normal engine if it '
        'cannot start or carry traffic.',
    'Source: concord-net/concord',
    'Unrated',
    'Clean',
    'Datacenter',
    'Flagged',
    'unknown error',
  ];

  test('LF-2: en byte-identical, fa Persian for every new template', () {
    for (final s in lf2Exact) {
      expect(localizeEngineMessage(en, s), s, reason: s);
      final out = localizeEngineMessage(fa, s);
      expect(out, isNot(s), reason: s);
      expect(persian.hasMatch(out), isTrue, reason: '$s -> $out');
    }
    // The pattern producer keeps its interpolated error.
    const country = 'Country could not be re-applied: boom';
    expect(localizeEngineMessage(en, country), country);
    final out = localizeEngineMessage(fa, country);
    expect(persian.hasMatch(out), isTrue, reason: out);
    expect(out, contains('boom'));
    expect(out.contains('Country could'), isFalse);
    // Psiphon reaches the UI as 'Bad state: …' — prefix stripped.
    final psiphon = localizeEngineMessage(fa, 'Bad state: ${lf2Exact[0]}');
    expect(psiphon.contains('Bad state'), isFalse);
    expect(persian.hasMatch(psiphon), isTrue, reason: psiphon);
  });

  test('LF-1: argument localized before the Persian template', () {
    const leak =
        'The exit address (1.2.3.4) is the same as your direct '
        'connection — traffic may be escaping the tunnel.';
    final faLeak = fa.emberHomeLeakWarning(localizeEngineMessage(fa, leak));
    expect(faLeak.contains('The exit address'), isFalse, reason: faLeak);
    expect(faLeak, contains('1.2.3.4'));
    expect(persian.hasMatch(faLeak), isTrue);
    // English composition is byte-identical to the old shape.
    expect(
      en.emberHomeLeakWarning(localizeEngineMessage(en, leak)),
      en.emberHomeLeakWarning(leak),
    );

    const remedy =
        'DNS does not resolve — try the managed DNS-over-TCP / '
        'DNSCrypt shapes in Settings, or the DPI Lab.';
    final faRemedy = fa.emberIranPages2147Remedy(
      localizeEngineMessage(fa, remedy),
    );
    expect(faRemedy.contains('DNS does not resolve'), isFalse);
    expect(persian.hasMatch(faRemedy), isTrue, reason: faRemedy);

    const reason = 'an HTTP proxy with no encryption';
    final faReason = fa.emberProfileRowNotSecureThisIs(
      localizeEngineMessage(fa, reason),
    );
    expect(faReason.contains('an HTTP proxy'), isFalse, reason: faReason);
    expect(persian.hasMatch(faReason), isTrue);
  });

  test('LF-1: joined lists localize item by item', () {
    const notes = [
      'The tunnel MTU was clamped to 1280.',
      'The proxy ports were reset to 10808/10809 '
          '(the backup pair was not usable).',
    ];
    final faNotes = localizeEngineMessages(fa, notes, ' ');
    expect(faNotes.contains('The tunnel MTU'), isFalse, reason: faNotes);
    expect(faNotes.contains('The proxy ports'), isFalse, reason: faNotes);
    expect(faNotes, contains('1280'));
    expect(localizeEngineMessages(en, notes, ' '), notes.join(' '));

    // Quick-start shape: ' · ' separator, headline-less list.
    final faQuick = localizeEngineMessages(fa, const [
      'Country could not be re-applied: boom',
      'The winner config did not parse.',
    ], ' · ');
    expect(faQuick.contains('Country could'), isFalse, reason: faQuick);
    expect(faQuick.contains('The winner'), isFalse, reason: faQuick);
    expect(faQuick, contains(' · '));
  });

  test('LF-1: truncation happens after localization', () {
    final long = 'State refresh failed: ${'x' * 200}';
    final faOut = localizeEngineMessageTruncated(fa, long, 160);
    expect(faOut.length, 161);
    expect(faOut.endsWith('…'), isTrue);
    expect(persian.hasMatch(faOut), isTrue, reason: faOut);
    expect(faOut.contains('State refresh failed'), isFalse);
    // English is byte-identical to the old truncate-first shape.
    expect(
      localizeEngineMessageTruncated(en, long, 160),
      '${long.substring(0, 160)}…',
    );
    // Short messages pass through untouched in both locales.
    expect(
      localizeEngineMessageTruncated(en, 'Subscription fetch failed.', 160),
      'Subscription fetch failed.',
    );
    expect(
      persian.hasMatch(
        localizeEngineMessageTruncated(fa, 'Subscription fetch failed.', 160),
      ),
      isTrue,
    );
  });

  test('LF-1 source pins: no raw join/truncate-before-localize left', () {
    String read(String p) => File(p).readAsStringSync();
    final shell = read('lib/ui/ember/ember_shell.dart');
    expect(shell.contains('message.substring(0, 160)'), isFalse);
    expect(
      'localizeEngineMessageTruncated'.allMatches(shell).length,
      greaterThanOrEqualTo(5),
    );
    expect(
      read('lib/ui/ember/ember_accounts.dart').contains('text.substring(0,'),
      isFalse,
    );
    expect(
      read('lib/ui/ember/ember_servers.dart').contains('text.substring(0,'),
      isFalse,
    );
    expect(
      read('lib/ui/ember/ember_settings.dart').contains('text.substring(0,'),
      isFalse,
    );
    expect(
      read('lib/ui/ember/ember_settings.dart').contains('result.notes.join'),
      isFalse,
    );
    expect(
      read('lib/ui/ember/pairing.dart').contains('result.notes.join'),
      isFalse,
    );
    expect(
      read('lib/ui/ember/qr_pages.dart').contains('result.errors.join'),
      isFalse,
    );
    expect(
      read('lib/ui/ember/aether_pages.dart').contains("notes.join(' · ')"),
      isFalse,
    );
    // The enumerated raw-argument shapes are gone.
    expect(
      read('lib/ui/ember/ember_home.dart')
          .contains('emberHomeLeakWarning((xray.leakWarning)'),
      isFalse,
    );
    expect(
      read('lib/ui/ember/iran_pages_2147.dart')
          .contains('emberIranPages2147Remedy((rung.remedy)'),
      isFalse,
    );
    expect(
      read('lib/ui/ember/profile_row.dart')
          .contains('(profile.insecureProxyReason).toString()'),
      isFalse,
    );
    expect(
      read('lib/ui/ember/dpi_lab_page.dart')
          .contains('(winner.candidate.detail).toString()'),
      isFalse,
    );
    expect(
      read('lib/ui/ember/regionhop_page.dart')
          .contains("(error ?? 'unknown error').toString()"),
      isFalse,
    );
  });

  test('fa parity: full en/fa key sets and placeholders equal', () {
    Map<String, dynamic> arb(String path) =>
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final enArb = arb('lib/l10n/app_en.arb');
    final faArb = arb('lib/l10n/app_fa.arb');
    final enKeys = enArb.keys.where((k) => !k.startsWith('@')).toSet();
    final faKeys = faArb.keys.where((k) => !k.startsWith('@')).toSet();
    expect(faKeys, enKeys);
    final placeholder = RegExp(r'\{[a-zA-Z][a-zA-Z0-9]*\}');
    for (final k in enKeys) {
      expect((faArb[k] as String).trim(), isNotEmpty, reason: k);
      expect(
        placeholder
            .allMatches(faArb[k] as String)
            .map((m) => m.group(0))
            .toSet(),
        placeholder
            .allMatches(enArb[k] as String)
            .map((m) => m.group(0))
            .toSet(),
        reason: k,
      );
    }
    final engineKeys = enKeys.where((k) => k.startsWith('engineText')).length;
    expect(engineKeys, greaterThanOrEqualTo(987));
  });
}
