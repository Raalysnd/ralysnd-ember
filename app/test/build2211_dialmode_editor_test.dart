/// Rescan 2210 L-1/L-2 (build 2211): dialMode editor
/// honesty on sidecar protocols. TUIC/AnyTLS no longer
/// get the patched-core preset chips or the core-checked
/// caption for a value their engine cannot apply; every
/// sidecar protocol (tuic/anytls/naive/snell/mieru/ssh/
/// sudoku/trusttunnel/tailscale/openconnect) shows the
/// field, can clear it (lifting the Concord block where
/// Concord serves the protocol), and names it unapplied
/// from the LIVE field text.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/profile_editor.dart';
import 'package:firefox_vpn/xray/concord_config.dart';
import 'package:firefox_vpn/xray/config_builder.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/singbox_config.dart';
import 'package:firefox_vpn/xray/trusttunnel_config.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

const decoy = 'Decoy222.auto.chatgpt.com';

Profile prof(Protocol protocol, {String dialMode = decoy}) => Profile(
  id: 'p-${protocol.name}',
  name: 'n',
  protocol: protocol,
  address: 'example.com',
  port: 443,
  uuidOrPassword: 'pass',
  dialMode: dialMode,
);

Future<void> pumpEditor(WidgetTester tester, Profile p) async {
  tester.view.physicalSize = const Size(822, 6000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final xray = XrayController();
  addTearDown(xray.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ProfileEditorPage(xray: xray, existing: p),
    ),
  );
  await tester.pump();
}

Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pump();
}

void main() {
  group('editor structure (2211)', () {
    final src = File('lib/ui/ember/profile_editor.dart').readAsStringSync();
    final appliedStart = src.indexOf('if (dialModeAppliedProtocols)');
    final unappliedStart = src.indexOf('if (!dialModeAppliedProtocols)');
    final afterUnapplied = src.indexOf(
      'if (proto == Protocol.hysteria2)',
      unappliedStart,
    );

    test('applied section keeps presets + core caption', () {
      final applied = src.substring(appliedStart, unappliedStart);
      expect(applied, contains('dialModeFieldPresets'));
      expect(applied, contains('emberProfileEditorDialModeAppendsOne'));
    });

    test('unapplied section: field + clear + live naming, no presets', () {
      final unapplied = src.substring(unappliedStart, afterUnapplied);
      expect(
        unapplied,
        contains("_text(\n                          'dialMode'"),
      );
      expect(unapplied, contains('emberSettingsClear'));
      expect(unapplied, contains('profileNotAppliedByEngine'));
      // Named from the live controllers, not the stored
      // profile: typing names it, clearing removes it.
      expect(unapplied, contains('ListenableBuilder'));
      expect(unapplied, contains("_fields['dialMode']?.text"));
      // No invitation to set a value the engine cannot
      // apply, and no core-checked caption.
      expect(unapplied, isNot(contains('dialModeFieldPresets')));
      expect(
        unapplied,
        isNot(contains('emberProfileEditorDialModeAppendsOne')),
      );
      expect(unapplied, isNot(contains('emberProfileEditorMergePreset')));
    });

    test('AnyTLS note no longer names stored dialMode (stale duplicate)', () {
      expect(src, contains("where((f) => !f.startsWith('dialMode'))"));
      expect(src, contains('anyTlsUnappliedNotes.join'));
    });

    test('caption names Decoy222/ttl, not oob only', () {
      final arb = File('lib/l10n/app_en.arb').readAsStringSync();
      final line = arb
          .split('\n')
          .firstWhere(
            (l) => l.contains('emberProfileEditorDialModeAppendsOne'),
          );
      expect(line, contains('Decoy222'));
      expect(line, contains('ttl.'));
      expect(line, contains('oob.'));
    });
  });

  group('unapplied naming at connect (2211)', () {
    test('trusttunnel names dialMode/finalMask, empty names neither', () {
      final p = prof(Protocol.trusttunnel)..finalMask = '{"tcp":[]}';
      final fields = trustTunnelUnappliedFields(p).join(' ');
      expect(fields, contains('dialMode'));
      expect(fields, contains('finalMask'));
      final clean = prof(Protocol.trusttunnel, dialMode: '');
      expect(
        trustTunnelUnappliedFields(clean).join(' '),
        isNot(contains('dialMode')),
      );
    });

    test('anytls still names dialMode for the journal', () {
      expect(
        anyTlsUnappliedFields(prof(Protocol.anytls)).join(' '),
        contains('dialMode'),
      );
    });
  });

  group('Concord block is clearable (2211)', () {
    for (final protocol in [
      Protocol.tuic,
      Protocol.anytls,
      Protocol.naive,
      Protocol.snell,
      Protocol.mieru,
      Protocol.ssh,
    ]) {
      test('${protocol.name}: dialMode blocks, clearing lifts it', () {
        final p = prof(protocol);
        expect(concordConfigError(p), contains('dial mode'));
        p.dialMode = '';
        expect(concordConfigError(p) ?? '', isNot(contains('dial mode')));
      });
    }
  });

  group('PattNG proven shape (2211)', () {
    // PattNG (local source): share link ?dialMode=<exact>,
    // outbound streamSettings.sockopt.dialMode=<exact>,
    // blank = absent (nullIfBlank on emission and export),
    // non-blank verbatim. Core v26.12.15 grammar:
    // Decoy222.[strict.][mode.]<auto|...>.<domain>.
    test('Decoy222 rides sockopt verbatim, no tcpFastOpen/Mptcp', () {
      final out = buildOutbound(
        prof(Protocol.vless)..security = 'tls',
        XraySettings(),
      )!;
      final sock = ((out['streamSettings'] as Map)['sockopt'] as Map)
          .cast<String, dynamic>();
      expect(sock['dialMode'], decoy);
      // The core refuses Decoy222 combined with these.
      expect(sock.containsKey('tcpFastOpen'), isFalse);
      expect(sock.containsKey('tcpMptcp'), isFalse);
    });

    test('whitespace-only dialMode is absent everywhere', () {
      final p = prof(Protocol.vless, dialMode: '  ')..security = 'tls';
      final out = buildOutbound(p, XraySettings())!;
      final sock = ((out['streamSettings'] as Map)['sockopt'] as Map)
          .cast<String, dynamic>();
      expect(sock.containsKey('dialMode'), isFalse);
      expect(profileToLink(p), isNot(contains('dialMode')));
      expect(concordConfigError(p) ?? '', isNot(contains('dial mode')));
      expect(
        anyTlsUnappliedFields(prof(Protocol.anytls, dialMode: ' ')).join(' '),
        isNot(contains('dialMode')),
      );
    });

    test('non-blank value is never trimmed or folded', () {
      final p = prof(Protocol.shadowsocks, dialMode: ' Decoy222.Auto.X.com ')
        ..method = 'aes-256-gcm';
      final out = buildOutbound(p, XraySettings())!;
      final sock = ((out['streamSettings'] as Map)['sockopt'] as Map)
          .cast<String, dynamic>();
      expect(sock['dialMode'], ' Decoy222.Auto.X.com ');
    });
  });

  group('editor widget (2211)', () {
    testWidgets('TUIC: value visible, named unapplied, no preset chips', (
      tester,
    ) async {
      await pumpEditor(tester, prof(Protocol.tuic));
      final note = find.text('Not applied by the engine: dialMode.');
      await scrollTo(tester, note);
      expect(note, findsOneWidget);
      expect(find.text(decoy), findsWidgets); // the field itself
      expect(find.text('oob.0'), findsNothing);
      expect(find.text('ttl.10'), findsNothing);
      expect(find.textContaining('checked by the core'), findsNothing);
    });

    testWidgets('Naive: Clear chip clears value and note at once', (
      tester,
    ) async {
      await pumpEditor(tester, prof(Protocol.naive));
      final note = find.text('Not applied by the engine: dialMode.');
      await scrollTo(tester, note);
      expect(note, findsOneWidget);
      await tester.tap(find.text('Clear').last);
      await tester.pump();
      expect(note, findsNothing);
      expect(find.text(decoy), findsNothing);
    });

    testWidgets('Snell: typing names it live, deleting removes the note', (
      tester,
    ) async {
      await pumpEditor(tester, prof(Protocol.snell, dialMode: ''));
      final field = find.widgetWithText(TextField, 'dialMode').last;
      await scrollTo(tester, field);
      expect(find.text('Not applied by the engine: dialMode.'), findsNothing);
      await tester.enterText(field, decoy);
      await tester.pump();
      expect(find.text('Not applied by the engine: dialMode.'), findsOneWidget);
      await tester.enterText(field, '');
      await tester.pump();
      expect(find.text('Not applied by the engine: dialMode.'), findsNothing);
    });

    testWidgets('VLESS keeps preset chips and the core caption', (
      tester,
    ) async {
      await pumpEditor(tester, prof(Protocol.vless, dialMode: ''));
      await scrollTo(tester, find.text('ttl.10'));
      expect(find.text('oob.0'), findsOneWidget);
      expect(find.text('ttl.10'), findsOneWidget);
      expect(find.textContaining('Decoy222.<domain>'), findsOneWidget);
      expect(find.text('Not applied by the engine: dialMode.'), findsNothing);
    });
  });
}
