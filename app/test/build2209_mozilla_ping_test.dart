// Build 2209 — Mozilla Ping button regression lock.
//
// Owner report 2026-12-18: "Mozilla has no ping test, it
// was removed." Root cause: build 2183 (commit 3e5263f)
// removed the Mozilla locations page's Ping button as
// collateral of the V2Ray no-Ping-All/Test-All order.
// The core endpoint (POST /api/locations/ping) and the
// Dart client (CoreApi.pingLocations) were never removed.
//
// This lock proves the restored button is VISIBLE on the
// Mozilla page, its tap really calls the core measurement
// with every loaded country code, and the returned
// per-country numbers render in the house health colours
// (<=120 green, 121-399 yellow, >=400 red) with a failed
// country reading Failed — and that a failed run shows
// the error honestly instead of fresh-looking numbers.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/core/core_api.dart';
import 'package:firefox_vpn/core/core_controller.dart';
import 'package:firefox_vpn/core/models.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_servers.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';

class _FakeApi extends CoreApi {
  _FakeApi() : super(CoreEndpoint(Uri.parse('http://127.0.0.1:9'), 't'));

  final List<List<String>> pingCalls = [];
  bool failPing = false;

  @override
  Future<CoreStatus> status() async => CoreStatus.fromJson({
    'state': {'phase': 'stopped', 'message': ''},
    'system_proxy_supported': false,
    'selection': '',
    'accounts': {'total': 1, 'ready': 1},
  });

  @override
  Future<AccountList> accounts() async =>
      AccountList.fromJson({'accounts': const []});

  @override
  Future<List<LogEntry>> logs(int after) async => const [];

  @override
  Future<LocationList> locations() async => LocationList.fromJson({
    'locations': [
      {'code': 'NL', 'name': 'Netherlands', 'city': 'Amsterdam'},
      {'code': 'DE', 'name': 'Germany', 'city': 'Frankfurt'},
      {'code': 'JP', 'name': 'Japan', 'city': 'Tokyo'},
      {'code': 'US', 'name': 'United States', 'city': 'New York'},
    ],
  });

  @override
  Future<LocationList> pingLocations(List<String> codes) async {
    pingCalls.add(List.of(codes));
    if (failPing) {
      throw const CoreApiException(409, 'proxy is not running');
    }
    return LocationList.fromJson({
      'locations': [
        {
          'code': 'NL',
          'name': 'Netherlands',
          'city': 'Amsterdam',
          'ping_ms': 80,
        },
        {'code': 'DE', 'name': 'Germany', 'city': 'Frankfurt', 'ping_ms': 250},
        {
          'code': 'US',
          'name': 'United States',
          'city': 'New York',
          'ping_ms': 650,
        },
        {
          'code': 'JP',
          'name': 'Japan',
          'city': 'Tokyo',
          'ping_error': 'timeout',
        },
      ],
    });
  }
}

void main() {
  Future<(_FakeApi, CoreController, XrayController)> pumpPage(
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final api = _FakeApi();
    final core = CoreController(
      () async => api,
      pollInterval: const Duration(hours: 1),
    );
    addTearDown(core.dispose);
    await core.refresh();
    final xray = XrayController();
    addTearDown(xray.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: EmberServers(
            core: core,
            xray: xray,
            v2ray: false,
            onOpenAccounts: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return (api, core, xray);
  }

  testWidgets('Mozilla page shows a visible Ping button; tapping it '
      'measures every country and colours the results', (tester) async {
    final (api, _, _) = await pumpPage(tester);

    // The button the owner reported missing.
    final button = find.byKey(const ValueKey('mozilla-ping-button'));
    expect(button, findsOneWidget);
    expect(find.text('Ping'), findsOneWidget);
    // No numbers before the test runs.
    expect(find.textContaining('80'), findsNothing);

    await tester.tap(button);
    await tester.pump();
    await tester.pump();
    await tester.pump();

    // Real effect: the core measurement ran once, with
    // every loaded country code.
    expect(api.pingCalls, [
      ['NL', 'DE', 'JP', 'US'],
    ]);

    // Per-country results, house thresholds.
    Text pingText(String s) => tester.widget<Text>(find.textContaining(s));
    expect(pingText('80').style?.color, MapUi.pingGreen);
    expect(pingText('250').style?.color, MapUi.pingYellow);
    expect(pingText('650').style?.color, Ember.red);
    expect(find.text('Failed'), findsOneWidget);
    // Honest summary of the run.
    expect(find.text('3 of 4 answered'), findsOneWidget);
  });

  testWidgets('a failed Ping run shows the error, invents no numbers', (
    tester,
  ) async {
    final (api, _, _) = await pumpPage(tester);
    api.failPing = true;

    await tester.tap(find.byKey(const ValueKey('mozilla-ping-button')));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(api.pingCalls, hasLength(1));
    expect(find.textContaining('proxy is not running'), findsOneWidget);
    expect(find.textContaining('80'), findsNothing);
    expect(find.text('Failed'), findsNothing);
  });
}
