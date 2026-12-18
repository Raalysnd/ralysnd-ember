/// Build 2209, lane C — rescan 2208 (2026-12-18) LH-1/LH-2.
/// LH-1: the URnetwork balance ' of X' suffix and the export
/// SnackBar config/configs noun were English fragments fed
/// into Persian templates. LH-2: the usage-ranking up/down
/// line and the Arena Lat/Reach/Up lane labels were joined
/// English lines with no template. All seven now go through
/// arb templates (the noun is plural-aware: singular/
/// plural getters selected by count, Persian taking the
/// singular after a numeral); English
/// rendering is byte-identical at every site.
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

  test('LH-1: URnetwork of-total suffix localized, en identical', () {
    String line(AppLocalizations l, String suffix) =>
        l.emberUrnetworkPageLeft('Data', '5 GB', suffix);
    expect(
      line(en, en.emberUrnetworkPageOfTotal('10 GB')),
      'Data · 5 GB left of 10 GB',
    );
    final faLine = line(fa, fa.emberUrnetworkPageOfTotal('10 GB'));
    expect(faLine, 'Data · 5 GB باقی‌مانده از 10 GB');
    expect(faLine.contains(' of '), isFalse, reason: faLine);
    // The balance-line display wrap leaves both untouched.
    expect(
      localizeEngineMessage(
        en,
        line(en, en.emberUrnetworkPageOfTotal('10 GB')),
      ),
      'Data · 5 GB left of 10 GB',
    );
    expect(localizeEngineMessage(fa, faLine), faLine);
    // No startBytes: empty suffix, unchanged shape.
    expect(line(en, ''), 'Data · 5 GB left');
    expect(line(fa, ''), 'Data · 5 GB باقی‌مانده');
  });

  test('LH-1: export config noun plural-aware, en identical', () {
    String noun(AppLocalizations l, int count) => count == 1
        ? l.emberAccountsExportedConfig
        : l.emberAccountsExportedConfigs;
    expect(noun(en, 1), 'config');
    expect(noun(en, 0), 'configs');
    expect(noun(en, 3), 'configs');
    expect(
      en.emberAccountsExportedToTheClipboard('1', noun(en, 1)),
      'Exported 1 config to the clipboard',
    );
    expect(
      en.emberAccountsExportedToTheClipboard('3', noun(en, 3)),
      'Exported 3 configs to the clipboard',
    );
    // Persian takes the singular noun after a numeral.
    expect(noun(fa, 1), 'کانفیگ');
    expect(noun(fa, 3), 'کانفیگ');
    final faLine = fa.emberAccountsExportedToTheClipboard('3', noun(fa, 3));
    expect(faLine, '3 کانفیگ به کلیپ‌بورد خروجی گرفته شد');
    expect(faLine.contains('config'), isFalse, reason: faLine);
  });

  test('LH-2: usage-ranking traffic line via template', () {
    expect(
      en.ember2196UsageRankingTraffic('12 MB', '3 MB', '9 MB'),
      '12 MB · up 3 MB · down 9 MB',
    );
    final faLine = fa.ember2196UsageRankingTraffic('12 MB', '3 MB', '9 MB');
    expect(faLine, '12 MB · آپلود 3 MB · دانلود 9 MB');
    expect(faLine.contains(' up '), isFalse, reason: faLine);
    expect(faLine.contains(' down '), isFalse, reason: faLine);
    // MapSettingRow's subtitle wrap leaves both untouched.
    expect(
      localizeEngineMessage(
        en,
        en.ember2196UsageRankingTraffic('12 MB', '3 MB', '9 MB'),
      ),
      '12 MB · up 3 MB · down 9 MB',
    );
    expect(localizeEngineMessage(fa, faLine), faLine);
  });

  test('LH-2: Arena Lat/Reach/Up labels via templates', () {
    String joined(AppLocalizations l) => [
      'Q 12ms',
      l.arenaLaneLatency('34'),
      l.arenaLaneReach('56'),
      '7.8 Mbit/s',
      l.arenaLaneUp('90'),
    ].join(' · ');
    expect(joined(en), 'Q 12ms · Lat 34ms · Reach 56ms · 7.8 Mbit/s · Up 90%');
    final faLine = joined(fa);
    expect(
      faLine,
      'Q 12ms · تأخیر 34ms · دسترسی 56ms · 7.8 Mbit/s · پایداری 90%',
    );
    expect(faLine.contains('Lat '), isFalse, reason: faLine);
    expect(faLine.contains('Reach '), isFalse, reason: faLine);
    expect(faLine.contains(' Up '), isFalse, reason: faLine);
    // The lane-numbers display wrap leaves both untouched.
    expect(localizeEngineMessage(en, joined(en)), joined(en));
    expect(localizeEngineMessage(fa, faLine), faLine);
  });

  test('LH-1/LH-2 source pins: no raw English fragment left', () {
    String read(String p) => File(p).readAsStringSync();
    final ur = read('lib/ui/ember/urnetwork_page.dart');
    expect(ur.contains(r"' of ${"), isFalse);
    expect(ur.contains('emberUrnetworkPageOfTotal'), isTrue);
    final accounts = read('lib/ui/ember/ember_accounts.dart');
    expect(accounts.contains("'config' : 'configs'"), isFalse);
    expect(accounts.contains('emberAccountsExportedConfig'), isTrue);
    expect(accounts.contains('emberAccountsExportedConfigs'), isTrue);
    final features = read('lib/ui/ember/features_2196_pages.dart');
    expect(features.contains(r"'up ${"), isFalse);
    expect(features.contains(r"'down ${"), isFalse);
    expect(features.contains('ember2196UsageRankingTraffic'), isTrue);
    final arena = read('lib/ui/ember/arena_page.dart');
    expect(arena.contains(r"'Lat ${"), isFalse);
    expect(arena.contains(r"'Reach ${"), isFalse);
    expect(arena.contains(r"'Up ${"), isFalse);
    expect(arena.contains('arenaLaneLatency'), isTrue);
    expect(arena.contains('arenaLaneReach'), isTrue);
    expect(arena.contains('arenaLaneUp'), isTrue);
  });

  test('fa parity: full en/fa key sets and placeholders equal', () {
    Map<String, dynamic> arb(String path) =>
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final enArb = arb('lib/l10n/app_en.arb');
    final faArb = arb('lib/l10n/app_fa.arb');
    final enKeys = enArb.keys.where((k) => !k.startsWith('@')).toSet();
    final faKeys = faArb.keys.where((k) => !k.startsWith('@')).toSet();
    expect(faKeys, enKeys);
    expect(enKeys.length, greaterThanOrEqualTo(4139));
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
    // All seven LH-1/LH-2 keys are actually translated.
    for (final k in [
      'emberUrnetworkPageOfTotal',
      'emberAccountsExportedConfig',
      'emberAccountsExportedConfigs',
      'ember2196UsageRankingTraffic',
      'arenaLaneLatency',
      'arenaLaneReach',
      'arenaLaneUp',
    ]) {
      expect(faArb[k], isNot(enArb[k]), reason: k);
    }
  });
}
