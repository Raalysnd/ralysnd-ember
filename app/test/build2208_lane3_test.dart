/// Build 2208 lane 3 — UI/a11y/i18n rescan fixes
/// (rescan 2207 LC-2, LC-3, LC-4). Regression locks:
/// GestureDetector-only controls announce as named buttons
/// (Senpai actions, 9 DPI Lab controls, heroes, chain
/// line); selected/checked state is announced, not
/// icon-only (Psiphon/Lantern/UR/Warp/Mozilla rows, the two
/// PopupMenuItems, DPI picker, _ChoiceRow, OpenVPN row);
/// the named hardcoded English strings are localized with
/// en/fa parity.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/app_localizations_en.dart';
import 'package:firefox_vpn/l10n/app_localizations_fa.dart';
import 'package:firefox_vpn/psiphon/psiphon_controller.dart';
import 'package:firefox_vpn/ui/ember/psiphon_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('LC-3 checked state announced (real widget)', () {
    testWidgets('Psiphon transport rows carry checked + tap', (tester) async {
      final handle = tester.ensureSemantics();
      final psiphon = PsiphonController();
      psiphon.settings.protocols = {'SSH'};
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PsiphonTransportsPage(psiphon: psiphon),
        ),
      );
      await tester.pump();
      final ssh = tester.getSemantics(find.bySemanticsLabel('SSH'));
      expect(ssh.flagsCollection.isChecked, ui.CheckedState.isTrue);
      expect(ssh.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      final ossh = tester.getSemantics(find.bySemanticsLabel('Obfuscated SSH'));
      expect(ossh.flagsCollection.isChecked, ui.CheckedState.isFalse);
      expect(ossh.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });
  });

  group('LC-2 GestureDetector controls are named buttons (source pins)', () {
    test('every GestureDetector in lib/ui sits under Semantics', () {
      // The one exception is PowerRing (ember_theme), which
      // has no production call site — test-only.
      for (final f
          in Directory('lib/ui')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))) {
        final lines = _read(f.path).split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (!lines[i].contains('GestureDetector(')) continue;
          if (lines[i].trim().startsWith('//')) continue;
          final isPowerRing =
              f.path.endsWith('ember_theme.dart') &&
              lines
                  .sublist(0, i)
                  .join('\n')
                  .contains('class _PowerRingState') &&
              !lines.sublist(0, i).join('\n').contains('class _RingPainter');
          if (isPowerRing) continue;
          expect(
            lines[i],
            contains('child: GestureDetector('),
            reason:
                '${f.path}:${i + 1} GestureDetector must be the '
                'child of a Semantics button (LC-2)',
          );
        }
      }
    });

    test('named LC-2 sites carry button + label + onTap', () {
      final senpai = _read('lib/ui/ember/senpai_page.dart');
      expect(senpai, contains('label: label'));
      expect(senpai, contains('enabled: onTap != null'));

      final dpi = _read('lib/ui/ember/dpi_lab_page.dart');
      for (final pin in [
        'emberDpiLabPageChooseAConfig',
        'emberDpiLabPageSelectAll',
        'emberDpiLabPageSelectNone',
        'emberDpiLabPageForgetAll',
        'dpiForgetNetwork(',
        'checked: !excluded',
        'selected: pickedId == candidate.id',
        'emberDpiLabPageUseThis',
        'emberDpiLabPageTestOnlyThis',
      ]) {
        expect(dpi, contains(pin), reason: 'DPI Lab pin $pin');
      }
      // 9 GestureDetector controls, all Semantics-wrapped.
      expect('child: GestureDetector('.allMatches(dpi).length, 9);

      final home = _read('lib/ui/ember/ember_home.dart');
      expect(home, contains('tapToConnectPhone'));
      expect(home, contains('tapToDisconnectPhone'));
      expect(home, contains('emberHomeTheConnectionToFailed'));
      // Selected-config button node carries its tap.
      expect(home, contains('onTap: onOpenServers'));

      final wg = _read('lib/ui/ember/wireguard_pages.dart');
      expect(wg, contains('emberWireguardPagesEngineWireguard'));
      expect(wg, contains('hint: AppLocalizations.of(context).navServers'));

      final shell = _read('lib/ui/ember/ember_shell.dart');
      // 2209: label localized at the site.
      expect(shell, contains('(_chainStatus)'));
      expect(shell, contains('label: localizeEngineMessage('));
    });
  });

  group('LC-3 selected/checked announced (source pins)', () {
    test('rows and menus carry selected/checked', () {
      final pins = <String, List<String>>{
        'lib/ui/ember/psiphon_pages.dart': [
          'selected: on',
          'checked: selected.contains(psiphonTransports[i].value)',
        ],
        'lib/ui/ember/lantern_pages.dart': ['selected: selected'],
        'lib/ui/ember/urnetwork_engine_pages.dart': ['selected: selected'],
        'lib/ui/ember/warp_country_page.dart': [
          'selected: selected',
          'warpPingCountry(title)',
        ],
        'lib/ui/ember/ember_servers.dart': [
          'semanticsLabel',
          'checked: _groupByCountry',
          'selected: false',
        ],
        'lib/ui/ember/ember_accounts.dart': ['checked: sub.autoUpdate'],
        'lib/ui/ember/dpi_lab_page.dart': ['selected: p.id == _profileId'],
        'lib/ui/servers_page.dart': ['selected: selected', 'delayLabel'],
        'lib/ui/ember/openvpn_pages.dart': ['selected: selected'],
        'lib/ui/settings_page.dart': ['selected: widget.added.contains('],
      };
      pins.forEach((path, needles) {
        final src = _read(path);
        for (final n in needles) {
          expect(src, contains(n), reason: '$path must contain $n');
        }
      });
      // The hardcoded Warp ping label is gone.
      expect(
        _read('lib/ui/ember/warp_country_page.dart'),
        isNot(contains("label: 'Ping'")),
      );
    });
  });

  group('LC-4 hardcoded English localized', () {
    const newKeys = [
      'profileShadowTlsUnsupported',
      'profileShadowTlsNoHost',
      'profileShadowTlsNoPassword',
      'profileShadowTlsFrontOn',
      'profileShadowTlsFrontOff',
      'profileEchConfigListBase64',
      'profileSkipCertVerification',
      'profileNotAppliedByEngine',
      'profileNaiveUnapplied',
      'profileTrustTunnelSni',
      'profileTrustTunnelAntiDpi',
      'profileTrustTunnelAntiDpiHttp3',
      'profileTrustTunnelServedNote',
      'profileTrustTunnelProbeNote',
      'aetherEchInvalid',
      'aetherMasqueSniBody',
      'aetherTestedAutomatically',
      'cloudflareNoConfigsCameBack',
      'cloudflareConfigsReceived',
      'cloudflareUsageLine',
      'cloudflareUsageBreakdown',
      'cloudflareErrorsLast24',
      'cloudflareUpdateOnCloudflare',
      'cloudflareInstallOnCloudflare',
      'iranStopCaps',
      'iranRetryLowerMtu',
      'warpPingIdentityError',
      'warpPingCountry',
      'dpiBestCaps',
      'dpiQuickMs',
      'dpiForgetNetwork',
      'appLockBackspace',
      'shellTrustTunnelOff',
    ];

    test('en/fa parity, new keys Persian in fa, placeholders match', () {
      final en = jsonDecode(_read('lib/l10n/app_en.arb')) as Map;
      final fa = jsonDecode(_read('lib/l10n/app_fa.arb')) as Map;
      final enKeys = en.keys.where((k) => !'$k'.startsWith('@')).toSet();
      final faKeys = fa.keys.where((k) => !'$k'.startsWith('@')).toSet();
      expect(enKeys.length, greaterThanOrEqualTo(3059));
      expect(faKeys, enKeys);
      final persian = RegExp(r'[\u0600-\u06FF]');
      Set<String> placeholders(String s) =>
          RegExp(r'\{(\w+)\}').allMatches(s).map((m) => m[1]!).toSet();
      for (final k in newKeys) {
        expect(en[k], isA<String>(), reason: 'en $k');
        expect(fa[k], isA<String>(), reason: 'fa $k');
        expect(
          persian.hasMatch(fa[k] as String),
          isTrue,
          reason: 'fa $k must be Persian, not English fallback',
        );
        expect(
          placeholders(fa[k] as String),
          placeholders(en[k] as String),
          reason: 'placeholders $k',
        );
      }
    });

    test('en wording byte-identical to the old literals', () {
      final en = AppLocalizationsEn();
      expect(en.dpiBestCaps, 'BEST');
      expect(en.dpiQuickMs, 'quick ms');
      expect(en.iranStopCaps, 'STOP');
      expect(en.appLockBackspace, 'Backspace');
      expect(en.aetherTestedAutomatically, 'Tested automatically');
      expect(en.cloudflareNoConfigsCameBack, 'No configs came back.');
      expect(en.cloudflareConfigsReceived('3'), '3 configs received');
      expect(
        en.shellTrustTunnelOff,
        'TrustTunnel is off. Enable the TrustTunnel '
        'engine in Settings to connect this config.',
      );
      expect(
        en.profileTrustTunnelProbeNote,
        'The TrustTunnel engine runs one connectivity probe '
        'through the server when a session starts (its '
        'monitoring cannot be switched off; the periodic '
        'repeat is silenced).',
      );
      final fa = AppLocalizationsFa();
      expect(fa.dpiBestCaps, isNot('BEST'));
      expect(fa.iranStopCaps, isNot('STOP'));
    });

    test('named literals gone from lib/ui, keys consumed', () {
      final literals = [
        "'BEST'",
        "'quick ms'",
        "'Backspace'",
        "'Tested automatically'",
        "'No configs came back.'",
        "'STOP'",
        'Retry with lower MTU',
        'Update on Cloudflare',
        'Install on Cloudflare',
        'ECH config list (base64)',
        'Skip certificate verification (insecure)',
        'Not applied by the engine: ',
        'SNI (server name)',
        'Anti-DPI (TLS fragment)',
        'TrustTunnel is off. Enable',
        'Use empty (default), auto',
        'Empty lets the app test',
        'This ShadowTLS plugin cannot',
        'requests, ',
        'Errors in the last 24 hours: ',
        'The Warp ping identity could not',
      ];
      for (final f
          in Directory('lib/ui')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))) {
        final src = _read(f.path);
        for (final lit in literals) {
          // Comments may still quote the old copy.
          final code = src
              .split('\n')
              .where((l) => !l.trim().startsWith('//'))
              .join('\n');
          expect(
            code,
            isNot(contains(lit)),
            reason: '${f.path} still hardcodes $lit',
          );
        }
      }
      // The probe-note const is gone from the engine layer.
      expect(
        _read('lib/xray/trusttunnel_config.dart'),
        isNot(contains('trustTunnelStartupProbeNote =')),
      );
      // Every new key is consumed somewhere in lib/ui.
      final ui = Directory('lib/ui')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .map((f) => _read(f.path))
          .join('\n');
      for (final k in newKeys) {
        expect(ui, contains(k), reason: 'key $k must be consumed');
      }
    });
  });
}
