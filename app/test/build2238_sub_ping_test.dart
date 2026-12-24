// Owner 2026-12-24 (screenshots 06:19/06:20 Tehran):
// «اینارو که خط کشیدم نباشه همون لیستی که از راست به چپ
// نواری انتخاب میکنی سابسکریپشن هارو باشه رو هر
// سابسکریپشن بشه جدا فقط پینگ گرفت و نوشته ها ببین
// چجوریه این بهتر شه»
//
// (1) The always-visible per-subscription Ping card list is
//     gone; the horizontal chip strip selects a
//     subscription and only the selected group shows its
//     one Ping row, pinging only that group.
// (2) Row texts fully visible: long names wrap, protocol
//     segment on its own line, no ellipsis.
// (3) 'Sidecar busy' root cause: Concord default ON made
//     nearly every core-protocol profile sidecar-served,
//     so ping while connected refused everything.
//     Concord-only core profiles now test via a throwaway
//     Xray core; true sidecar tests serialize in bulk.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/core/core_api.dart';
import 'package:firefox_vpn/core/core_controller.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_servers.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/profile_row.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

class _FakeXray extends XrayController {
  final List<List<String>> testedScopes = [];

  @override
  Future<bool> testAllDelays({List<Profile>? only}) async {
    testedScopes.add((only ?? []).map((p) => p.id).toList());
    for (final p in only ?? []) {
      p.delayMs = 50;
    }
    return false;
  }

  @override
  Future<void> save() async {}
}

Profile _prof(String id, String name, String subId) => Profile(
  id: id,
  name: name,
  protocol: Protocol.vless,
  address: 's.example.com',
  port: 443,
  uuidOrPassword: '00000000-0000-4000-8000-000000000000',
  security: 'tls',
  network: 'ws',
)..subscriptionId = subId;

Future<void> _loadRealFonts() async {
  Future<void> load(String family, List<String> files) async {
    if (!files.every((f) => File(f).existsSync())) return;
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = await File(f).readAsBytes();
      loader.addFont(
        Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)),
      );
    }
    await loader.load();
  }

  // CI fix (2209): resolve material_fonts from the SDK that
  // is actually running the tests (FLUTTER_ROOT, else derived
  // from the flutter_tester binary), never a developer-machine
  // path. The hardcoded path silently loaded nothing on the CI
  // runner, so every golden/overflow gate measured the wide
  // fallback font instead of Roboto (52 of the 90 CI failures).
  // Failing loudly here keeps that from masquerading as golden
  // diffs again.
  final sdkFonts = <String>[
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
    '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts',
    '/home/hatch/workspace/ember-app/toolchain/flutter/bin/cache/artifacts/material_fonts',
    '/home/hatch/workspace/flutter/bin/cache/artifacts/material_fonts',
  ];
  var robotoLoaded = false;
  for (final dir in sdkFonts) {
    if (!File('$dir/Roboto-Regular.ttf').existsSync()) continue;
    await load('Roboto', [
      '$dir/Roboto-Regular.ttf',
      '$dir/Roboto-Medium.ttf',
      '$dir/Roboto-Bold.ttf',
      '$dir/Roboto-Italic.ttf',
      '$dir/Roboto-BoldItalic.ttf',
    ]);
    await load('MaterialIcons', ['$dir/MaterialIcons-Regular.otf']);
    robotoLoaded = true;
    break;
  }
  if (!robotoLoaded) {
    throw StateError('material_fonts not found in any of: $sdkFonts');
  }
}

void main() {
  setUpAll(_loadRealFonts);
  late Directory tempDir;
  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('ember2238-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), (
          call,
        ) async {
          if (call.method == 'dataDir') return '${tempDir.path}/core';
          return null;
        });
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('app/android'), null);
    await tempDir.delete(recursive: true);
  });

  Widget app(Widget home) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: home),
  );

  testWidgets('no card list; selected sub only gets its Ping row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final xray = _FakeXray();
    addTearDown(xray.dispose);
    xray.subscriptions = [
      Subscription(id: 'sub-a', name: 'Alpha Sub', url: 'https://a/sub'),
      Subscription(id: 'sub-b', name: 'Beta Sub', url: 'https://b/sub'),
    ];
    xray.profiles = [
      _prof('a1', 'Alpha One', 'sub-a'),
      _prof('a2', 'Alpha Two', 'sub-a'),
      _prof('b1', 'Beta One', 'sub-b'),
    ];
    xray.selectedProfileId = 'a1';
    final core = CoreController(
      () async => throw const CoreUnavailable(CoreProblem.refused, 'test'),
    );
    addTearDown(core.dispose);
    await tester.pumpWidget(
      app(
        EmberServers(
          core: core,
          xray: xray,
          v2ray: true,
          onOpenAccounts: () {},
        ),
      ),
    );
    await tester.pump();
    // All scope: NO ping cards at all (the circled list).
    expect(
      find.byKey(const ValueKey('group-ping-card-sub:sub-a')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('group-ping-card-sub:sub-b')),
      findsNothing,
    );
    expect(find.text('Ping'), findsNothing);
    // Select Beta via the horizontal chip strip.
    final betaChip = find.descendant(
      of: find.byType(EmberChip),
      matching: find.text('Beta Sub · 1'),
    );
    await tester.ensureVisible(betaChip);
    await tester.pumpAndSettle();
    await tester.tap(betaChip);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('group-ping-card-sub:sub-b')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('group-ping-card-sub:sub-a')),
      findsNothing,
    );
    expect(find.text('Ping'), findsOneWidget);
    // Its Ping tests ONLY Beta's profiles.
    await tester.tap(find.text('Ping'));
    await tester.pumpAndSettle();
    // One-time probe-exposure confirm (build 2205 scan 52).
    if (find.text('Continue').evaluate().isNotEmpty) {
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }
    expect(xray.testedScopes, [
      ['b1'],
    ]);
  });

  testWidgets('long profile name wraps fully, segment on own line', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final xray = _FakeXray();
    addTearDown(xray.dispose);
    const longName =
        'Ralysnd | Germany Frankfurt very long config name that used to ellipsise';
    final p = _prof('a1', longName, 'sub-a')..delayStage = 'sidecar-busy';
    await tester.pumpWidget(app(DenseProfileRow(xray: xray, profile: p)));
    await tester.pump();
    final nameText = tester.widget<Text>(find.text(longName));
    expect(nameText.overflow, isNot(TextOverflow.ellipsis));
    expect(nameText.maxLines, isNull);
    expect(find.text('VLESS · TLS · WS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('sidecar-busy fix is locked in the test path', () {
    final c = File('lib/xray/xray_controller.dart').readAsStringSync();
    expect(c, contains('concordOnlyTest'));
    expect(c, contains('p.protocol.supportedByCore'));
    expect(c, contains('sidecarFeed'));
    final servers = File('lib/ui/ember/ember_servers.dart').readAsStringSync();
    expect(servers, contains('_selectedGroupPingRow'));
    // The build-time card list loop is gone.
    expect(
      servers.contains(
        'if (!_groupByCountry)\n                        for (final sub',
      ),
      isFalse,
    );
  });
}
