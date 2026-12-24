// Build 2209 visual/performance lane regression locks.
//
// Owner order: full appearance optimisation, deep audit of
// every screen/control at his device class (POCO X6 Pro
// 5G, 1220x2712, DPR 2.75), font scale 1.0 and 1.3,
// screenshot-verified (test/build2209_visual_capture_test
// .dart, renders under renders-2209-visual/). These locks
// pin the genuine problems that audit found and fixed:
//
//  * Mozilla accounts quota row overflowed 4 dp at 1.3
//    ('GB REMAINING' clipped at the card edge).
//  * Hero words ellipsised mid-word at 1.3 (OpenVPN
//    'Not conne...', WireGuard 'WarpScout ...', DPI Lab
//    title) — the hero tier's scale is capped at 1.15
//    and the two status heroes scale down whole.
//  * Stock Material buttons measured 40 dp tall
//    (header QR Scan/Add, Pause, pushed-page buttons)
//    and wore the seed scheme's pale peach; the theme
//    floors them at 48x48 in Ember orange.
//  * Flat segmented cells measured 43 dp with no tap
//    feedback (bare GestureDetector).
//  * The profile row's name ellipsised while its
//    protocol segment kept full width.
//  * Hidden Servers/Accounts tabs built their whole
//    subtree on the shell's first frame (Settings was
//    gated in 2207; the gate is now shared).
//  * The list frost blur had no RepaintBoundary, so
//    scrolling re-ran the full-screen filter.
//  * The build-number default was stale (2205 in a
//    2209 tree), so the Info page named the wrong build.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' hide appBuildNumber;
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/app_info.dart';
import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/core/core_api.dart';
import 'package:firefox_vpn/core/core_controller.dart';
import 'package:firefox_vpn/core/models.dart' hide ExitInfo;
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/openvpn/openvpn_controller.dart';
import 'package:firefox_vpn/openvpn/openvpn_models.dart';
import 'package:firefox_vpn/ui/app.dart';
import 'package:firefox_vpn/ui/ember/ember_accounts.dart';
import 'package:firefox_vpn/ui/ember/ember_servers.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/map_widgets.dart';
import 'package:firefox_vpn/ui/ember/openvpn_pages.dart';
import 'package:firefox_vpn/ui/ember/profile_row.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

import 'widget_test.dart' as wt;

/// POCO X6 Pro 5G: 1220x2712 physical at DPR 2.75.
void _device(WidgetTester tester, {double fontScale = 1.0}) {
  tester.view.physicalSize = const Size(1220, 2712);
  tester.view.devicePixelRatio = 2.75;
  tester.platformDispatcher.textScaleFactorTestValue = fontScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Widget _ground(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Ember.bg,
  ),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    backgroundColor: Ember.bg,
    body: EmberBackground(banded: true, child: SafeArea(child: child)),
  ),
);

CoreController _deadCore() {
  final core = CoreController(
    () async => throw const CoreUnavailable(CoreProblem.refused, 'lock'),
  );
  addTearDown(core.dispose);
  return core;
}

void main() {
  testWidgets('hero scaler caps the hero tier at 1.15', (tester) async {
    double? at13;
    double? at10;
    double? at085;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: Builder(
          builder: (context) {
            at13 = Ember.heroScaler(context).scale(100);
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.0)),
        child: Builder(
          builder: (context) {
            at10 = Ember.heroScaler(context).scale(100);
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(0.85)),
        child: Builder(
          builder: (context) {
            at085 = Ember.heroScaler(context).scale(100);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(at13, closeTo(115, 0.001));
    expect(at10, 100);
    // Rescan 2209-final L-1: no 1.0 floor — a system
    // font scale below 1.0 is respected, not enlarged.
    expect(at085, closeTo(85, 0.001));
  });

  testWidgets('EmberTabGate builds nothing while hidden, caches after', (
    tester,
  ) async {
    var builds = 0;
    Widget gate(bool enabled) => MaterialApp(
      home: TickerMode(
        enabled: enabled,
        child: EmberTabGate(
          builder: (context) {
            builds++;
            return const Text('tab body');
          },
        ),
      ),
    );
    await tester.pumpWidget(gate(false));
    expect(find.text('tab body'), findsNothing);
    expect(builds, 0);
    await tester.pumpWidget(gate(true));
    expect(find.text('tab body'), findsOneWidget);
    expect(builds, 1);
    await tester.pumpWidget(gate(false));
    // Cached subtree stays mounted (state preserved),
    // builder does not run again while hidden.
    expect(find.text('tab body'), findsOneWidget);
    expect(builds, 1);
  });

  testWidgets('hidden Servers tab builds nothing on first frame', (
    tester,
  ) async {
    wt.stillMotion(tester);
    _device(tester);
    final xray = XrayController();
    addTearDown(xray.dispose);
    Widget page(bool enabled) => _ground(
      TickerMode(
        enabled: enabled,
        child: EmberServers(
          core: _deadCore(),
          xray: xray,
          v2ray: true,
          onOpenAccounts: () {},
        ),
      ),
    );
    await tester.pumpWidget(page(false));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('V2Ray'), findsNothing);
    await tester.pumpWidget(page(true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('V2Ray'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Mozilla quota row does not overflow at font scale 1.3', (
    tester,
  ) async {
    wt.stillMotion(tester);
    _device(tester, fontScale: 1.3);
    final core = _deadCore();
    core.accounts = AccountList.fromJson({
      'accounts': [
        {
          'id': 'acc1',
          'name': 'Sample Account',
          'email': 'user@example.net',
          'position': 0,
          'enabled': true,
          'active': true,
          'status': 'ready',
          'usage': {
            'unlimited': false,
            'limit_bytes': 50 << 30,
            'remaining_bytes': 32 << 30,
          },
          'used_percent': 36.0,
          'has_password': true,
        },
      ],
      'switch_threshold_percent': 80.0,
    });
    final xray = XrayController();
    addTearDown(xray.dispose);
    await tester.pumpWidget(
      _ground(EmberAccounts(core: core, xray: xray, v2ray: false)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('REMAINING'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('OpenVPN hero word is whole at font scale 1.3', (tester) async {
    wt.stillMotion(tester);
    _device(tester, fontScale: 1.3);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('app/android'),
      (call) async => call.method == 'openVpnState'
          ? {
              'available': true,
              'running': false,
              'connected': false,
              'phase': 'idle',
            }
          : null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        const MethodChannel('app/android'),
        null,
      ),
    );
    final openvpn = OpenVpnController();
    addTearDown(openvpn.dispose);
    openvpn.userProfiles = [
      OvpnProfile.parse(
        id: 'p1',
        name: 'office-gateway.ovpn',
        text: 'client\ndev tun\nremote vpn.example.net 1194\n',
      ),
    ];
    openvpn.selectedId = 'p1';
    await tester.pumpWidget(
      _ground(
        ListenableBuilder(
          listenable: openvpn,
          builder: (context, _) =>
              OpenVpnHomePage(openvpn: openvpn, onOpenServers: () {}),
        ),
      ),
    );
    await tester.runAsync(() => openvpn.refresh());
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    final hero = find.text('Not connected');
    expect(hero, findsOneWidget);
    // The whole word fits the phone width (443.6 logical).
    expect(tester.getRect(hero).width, lessThanOrEqualTo(444));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('stock buttons floor at 48dp in Ember orange', (tester) async {
    wt.stillMotion(tester);
    _device(tester);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('app/android'),
      (call) async => null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        const MethodChannel('app/android'),
        null,
      ),
    );
    final core = CoreController(
      () async => wt.FakeApi(),
      pollInterval: const Duration(hours: 1),
    );
    await tester.pumpWidget(VpnApp(core: core, settings: AppSettings()));
    core.start();
    await tester.pump(const Duration(milliseconds: 500));
    final context = tester.element(find.byType(Scaffold).first);
    final theme = Theme.of(context);
    for (final style in [
      theme.filledButtonTheme.style,
      theme.outlinedButtonTheme.style,
      theme.textButtonTheme.style,
    ]) {
      expect(style?.minimumSize?.resolve({}), const Size(48, 48));
    }
    expect(
      theme.filledButtonTheme.style?.backgroundColor?.resolve({}),
      const Color(0xFFFF7A29),
    );
    await tester.pumpWidget(const SizedBox());
    core.dispose();
  });

  testWidgets('flat segmented cells are 48dp+ with ripple feedback', (
    tester,
  ) async {
    wt.stillMotion(tester);
    _device(tester);
    await tester.pumpWidget(
      _ground(
        EmberSegmented<String>(
          flat: true,
          value: 'AsIs',
          options: const [
            ('IPIfNonMatch', 'If no match', null),
            ('AsIs', 'As is', null),
            ('IPOnDemand', 'On demand', null),
          ],
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pump();
    final cells = find.byType(InkWell);
    expect(cells, findsNWidgets(3));
    for (final element in cells.evaluate()) {
      final size = (element.renderObject! as RenderBox).size;
      expect(size.height, greaterThanOrEqualTo(48));
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('profile row name keeps priority over the segment', (
    tester,
  ) async {
    wt.stillMotion(tester);
    _device(tester);
    final xray = XrayController();
    addTearDown(xray.dispose);
    final profile = Profile(
      id: 'p5',
      name: 'Tokyo · Shadowsocks',
      protocol: Protocol.shadowsocks,
      address: 'jp3.example.net',
      port: 8388,
      method: 'aes-256-gcm',
      delayMs: 318,
    );
    xray.profiles = [profile];
    await tester.pumpWidget(
      _ground(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DenseProfileRow(xray: xray, profile: profile),
        ),
      ),
    );
    await tester.pump();
    final name = tester.getSize(find.text('Tokyo · Shadowsocks'));
    // PIN UPDATED by build 2238 (owner 2026-12-24): the
    // name takes the full width and wraps whole; the
    // segment rides its own line under it — neither
    // ellipsises, so priority is structural now.
    final nameRect = tester.getRect(find.text('Tokyo · Shadowsocks'));
    final segmentRect = tester.getRect(find.text('Shadowsocks · TCP'));
    expect(name.width, greaterThan(0));
    expect(segmentRect.top, greaterThanOrEqualTo(nameRect.bottom));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('list frost blur sits in its own RepaintBoundary', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: MapListFrost(child: SizedBox.expand())),
    );
    expect(
      find.ancestor(
        of: find.byType(BackdropFilter),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
  });

  test('build-number default matches the pubspec versionCode', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*[\d.]+\+(\d+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull);
    expect(appBuildNumber, match!.group(1));
  });
}
