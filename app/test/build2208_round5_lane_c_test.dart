/// Build 2208 round 5, lane C — rescan 2208r4 LG-1.
/// Three label producers had no engineText template, so
/// their English rode through inside Persian templates
/// (and one direct wrap): the DPI Lab network label, the
/// Senpai stage token, and the SNI-spoof 'Empty rule' row.
/// Templates engineText0989..1000 (en canonical, fa
/// Persian) + localize-before-argument at the DPI/Senpai
/// sites. English stays byte-identical everywhere.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/engine_message_localizer.dart';
import 'package:firefox_vpn/xray/dpi_lab.dart';
import 'package:firefox_vpn/xray/sni_spoof.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = lookupAppLocalizations(const ui.Locale('en'));
  final fa = lookupAppLocalizations(const ui.Locale('fa'));
  final persian = RegExp(r'[\u0600-\u06FF]');

  // LG-1 canonical labels -> expected fa rendering.
  const labels = <String, String>{
    'Unknown network': 'شبکهٔ ناشناخته',
    'Mobile': 'موبایل',
    'Ethernet': 'اترنت',
    'idle': 'بیکار',
    'starting': 'در حال شروع',
    'running': 'در حال اجرا',
    'done': 'تمام شد',
    'error': 'خطا',
    'Empty rule': 'قاعدهٔ خالی',
    // Suffixed network forms keep the fingerprint hash.
    'Mobile · abcd1234': 'موبایل · abcd1234',
    'Ethernet · abcd1234': 'اترنت · abcd1234',
    'Network · abcd1234': 'شبکه · abcd1234',
  };

  test('LG-1: en byte-identical, fa Persian for every label', () {
    labels.forEach((canonical, expectedFa) {
      expect(
        localizeEngineMessage(en, canonical),
        canonical,
        reason: canonical,
      );
      expect(
        localizeEngineMessage(fa, canonical),
        expectedFa,
        reason: canonical,
      );
    });
    // 'Wi-Fi' is a proper noun and 'Network' already had a
    // template (engineText0221) — both unchanged in shape.
    expect(localizeEngineMessage(fa, 'Wi-Fi'), 'Wi-Fi');
    expect(localizeEngineMessage(fa, 'Wi-Fi · abcd1234'), 'Wi-Fi · abcd1234');
    expect(localizeEngineMessage(en, 'Network'), 'Network');
    expect(persian.hasMatch(localizeEngineMessage(fa, 'Network')), isTrue);
  });

  test('LG-1: producers feed the localizer (DPI label, SNI rule)', () {
    // Every dpiLabNetworkLabel shape localizes; en is the
    // canonical label itself.
    for (final fp in [
      '',
      'wifi',
      'wifi:abcd1234',
      'cellular',
      'cellular:abcd1234',
      'ethernet',
      'ethernet:abcd1234',
      'vpn:abcd1234',
      'vpn',
    ]) {
      final label = dpiLabNetworkLabel(fp);
      expect(localizeEngineMessage(en, label), label, reason: fp);
      final out = localizeEngineMessage(fa, label);
      expect(out.contains('Unknown'), isFalse, reason: '$fp -> $out');
      expect(out.contains('Mobile'), isFalse, reason: '$fp -> $out');
      expect(out.contains('Ethernet'), isFalse, reason: '$fp -> $out');
      expect(out.contains('Network'), isFalse, reason: '$fp -> $out');
      if (fp.contains(':')) expect(out, contains('abcd1234'), reason: fp);
    }
    expect(localizeEngineMessage(fa, dpiLabNetworkLabel('')), 'شبکهٔ ناشناخته');
    // SNI-spoof empty row (direct wrap on the page).
    final rule = SniSpoofRule(id: 'r1');
    expect(rule.label, 'Empty rule');
    expect(localizeEngineMessage(en, rule.label), 'Empty rule');
    expect(localizeEngineMessage(fa, rule.label), 'قاعدهٔ خالی');
    // A filled rule is user content — untouched.
    final filled = SniSpoofRule(id: 'r2', domain: 'a.com', spoof: 'b.com');
    expect(localizeEngineMessage(fa, filled.label), filled.label);
  });

  test('LG-1: argument localized before the Persian template', () {
    // DPI Lab network headline: «شبکه: Unknown network» is gone.
    final headline = fa.emberDpiLabPageNetwork(
      localizeEngineMessage(fa, dpiLabNetworkLabel('')),
    );
    expect(headline, 'شبکه: شبکهٔ ناشناخته');
    expect(
      en.emberDpiLabPageNetwork(
        localizeEngineMessage(en, dpiLabNetworkLabel('')),
      ),
      en.emberDpiLabPageNetwork('Unknown network'),
    );
    // Remembered-for (stored canonical filedLabel) + the
    // forget-network semantics label.
    final remembered = fa.emberDpiLabPageRememberedForConnectsOn(
      localizeEngineMessage(fa, dpiLabNetworkLabel('cellular:abcd1234')),
    );
    expect(remembered.contains('Mobile'), isFalse, reason: remembered);
    expect(remembered, contains('موبایل · abcd1234'));
    final forget = fa.dpiForgetNetwork(
      localizeEngineMessage(fa, dpiLabNetworkLabel('cellular')),
    );
    expect(forget, 'فراموش کردن موبایل');
    // Saved-candidate line suffix.
    final saved = fa.emberDpiLabPageSaved(
      '1h',
      ' · ${localizeEngineMessage(fa, dpiLabNetworkLabel('ethernet:abcd1234'))}',
    );
    expect(saved.contains('Ethernet'), isFalse, reason: saved);
    expect(saved, contains('اترنت · abcd1234'));
    // Senpai stage token inside the status template: every
    // native stage value renders Persian, en byte-identical.
    for (final stage in ['idle', 'starting', 'running', 'done', 'error']) {
      final faLine = fa.emberSenpaiPageStageTestedHealthyResults(
        localizeEngineMessage(fa, stage),
        '',
        '1',
        '2',
        '3',
        '4',
        '',
        '',
      );
      expect(faLine.contains(stage), isFalse, reason: '$stage -> $faLine');
      expect(persian.hasMatch(faLine), isTrue, reason: faLine);
      expect(
        en.emberSenpaiPageStageTestedHealthyResults(
          localizeEngineMessage(en, stage),
          '',
          '1',
          '2',
          '3',
          '4',
          '',
          '',
        ),
        en.emberSenpaiPageStageTestedHealthyResults(
          stage,
          '',
          '1',
          '2',
          '3',
          '4',
          '',
          '',
        ),
      );
    }
  });

  test('LG-1 source pins: no raw label argument left', () {
    String read(String p) => File(p).readAsStringSync();
    final dpi = read('lib/ui/ember/dpi_lab_page.dart');
    expect(dpi.contains('(dpiLabNetworkLabel(xray.networkFp))\n'), isFalse);
    expect(dpi.contains('(filedLabel).toString()'), isFalse);
    expect(dpi.contains(r'${dpiLabNetworkLabel(saved.networkFp)}'), isFalse);
    expect(
      read('lib/ui/ember/senpai_page.dart').contains('(s.stage).toString()'),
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
    // Every engineText key is wired in the localizer
    // exactly once, and vice versa (no orphan template,
    // no dangling reference).
    final engineKeys = enKeys.where((k) => k.startsWith('engineText')).toSet();
    expect(engineKeys.length, greaterThanOrEqualTo(1000));
    final refs = RegExp(r'engineText\d{4}')
        .allMatches(readLocalizer())
        .map((m) => m.group(0)!)
        .toList();
    expect(refs.toSet(), engineKeys);
    expect(refs.length, engineKeys.length);
    // All 12 LG-1 keys are actually translated.
    for (var i = 989; i <= 1000; i++) {
      final k = 'engineText${i.toString().padLeft(4, '0')}';
      expect(faArb[k], isNot(enArb[k]), reason: k);
    }
  });
}

String readLocalizer() =>
    File('lib/l10n/engine_message_localizer.dart').readAsStringSync();
