// Build 2209 visual/performance lane probe (opt-in print):
//   EMBER_PERF_PROBE=1 flutter test test/build2209_perf_probe_test.dart
// Measures first-frame element counts + CPU ms for the shell,
// Settings, and a 600-profile Servers page (build, scroll,
// poll-tick rebuild). Numbers are host-relative; element
// counts are the stable metric.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/core/core_api.dart';
import 'package:firefox_vpn/core/core_controller.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';
import 'package:firefox_vpn/openvpn/openvpn_controller.dart';
import 'package:firefox_vpn/psiphon/psiphon_controller.dart';
import 'package:firefox_vpn/ui/app.dart';
import 'package:firefox_vpn/ui/ember/ember_servers.dart';
import 'package:firefox_vpn/ui/ember/ember_settings.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/map_widgets.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

import 'widget_test.dart' as wt;

final bool _probe = Platform.environment['EMBER_PERF_PROBE'] == '1';

int _elements(WidgetTester tester) {
  var n = 0;
  void visit(Element e) {
    n++;
    e.visitChildren(visit);
  }

  tester.binding.rootElement?.visitChildren(visit);
  return n;
}

void _device(WidgetTester tester) {
  tester.view.physicalSize = const Size(1220, 2712);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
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
    body: Stack(
      fit: StackFit.expand,
      children: [
        const MapBackdropVisual(banded: true),
        SafeArea(child: child),
      ],
    ),
  ),
);

CoreController _deadCore() {
  final core = CoreController(
    () async => throw const CoreUnavailable(CoreProblem.refused, 'probe'),
  );
  addTearDown(core.dispose);
  return core;
}

XrayController _bigXray(int count) {
  final xray = XrayController();
  addTearDown(xray.dispose);
  xray.profiles = [
    for (var i = 0; i < count; i++)
      Profile(
        id: 'p$i',
        name: 'Server $i · City ${i % 40}',
        protocol: Protocol.vless,
        address: 'host$i.example.net',
        port: 443,
        security: 'tls',
        network: 'tcp',
        delayMs: 50 + (i % 300),
        subscriptionId: 'sub${i % 4}',
      ),
  ];
  xray.selectedProfileId = 'p0';
  xray.subscriptions = [
    for (var s = 0; s < 4; s++)
      Subscription(
        id: 'sub$s',
        name: 'Panel $s',
        url: 'https://example.net/sub$s',
        profileCount: count ~/ 4,
      ),
  ];
  return xray;
}

void main() {
  testWidgets('probe: shell first frame', (tester) async {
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
    final sw = Stopwatch()..start();
    await tester.pumpWidget(VpnApp(core: core, settings: AppSettings()));
    core.start();
    await tester.pump();
    sw.stop();
    // ignore: avoid_print
    print(
      'PERF shell-first-frame elements=${_elements(tester)} '
      'ms=${sw.elapsedMilliseconds}',
    );
    // Poll-tick rebuild cost: notify core, one pump.
    final sw2 = Stopwatch()..start();
    for (var i = 0; i < 20; i++) {
      core.notifyListeners();
      await tester.pump();
    }
    sw2.stop();
    // ignore: avoid_print
    print('PERF shell-core-notify x20 ms=${sw2.elapsedMilliseconds}');
    // Flush the shell's 300 ms defaults timer.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpWidget(const SizedBox());
    core.dispose();
  }, skip: !_probe);

  testWidgets('probe: settings build', (tester) async {
    wt.stillMotion(tester);
    _device(tester);
    final psiphon = PsiphonController();
    addTearDown(psiphon.dispose);
    final lantern = LanternController();
    addTearDown(lantern.dispose);
    final openvpn = OpenVpnController();
    addTearDown(openvpn.dispose);
    final sw = Stopwatch()..start();
    await tester.pumpWidget(
      _ground(
        EmberSettings(
          core: _deadCore(),
          xray: _bigXray(6),
          psiphon: psiphon,
          lantern: lantern,
          openvpn: openvpn,
          settings: AppSettings()..emberMode = 1,
        ),
      ),
    );
    await tester.pump();
    sw.stop();
    // ignore: avoid_print
    print(
      'PERF settings-build elements=${_elements(tester)} '
      'ms=${sw.elapsedMilliseconds}',
    );
    // Scroll cost: 20 drags.
    final sw2 = Stopwatch()..start();
    for (var i = 0; i < 20; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -400));
      await tester.pump();
    }
    sw2.stop();
    // ignore: avoid_print
    print('PERF settings-scroll x20 ms=${sw2.elapsedMilliseconds}');
    await tester.pumpWidget(const SizedBox());
  }, skip: !_probe);

  testWidgets('probe: servers 600 profiles', (tester) async {
    wt.stillMotion(tester);
    _device(tester);
    final xray = _bigXray(600);
    final sw = Stopwatch()..start();
    await tester.pumpWidget(
      _ground(
        EmberServers(
          core: _deadCore(),
          xray: xray,
          v2ray: true,
          onOpenAccounts: () {},
        ),
      ),
    );
    await tester.pump();
    sw.stop();
    // ignore: avoid_print
    print(
      'PERF servers600-build elements=${_elements(tester)} '
      'ms=${sw.elapsedMilliseconds}',
    );
    final sw2 = Stopwatch()..start();
    for (var i = 0; i < 20; i++) {
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -500),
      );
      await tester.pump();
    }
    sw2.stop();
    // ignore: avoid_print
    print(
      'PERF servers600-scroll x20 ms=${sw2.elapsedMilliseconds} '
      'elements=${_elements(tester)}',
    );
    // Poll-tick rebuild: xray notify (2 s stats poll shape).
    final sw3 = Stopwatch()..start();
    for (var i = 0; i < 20; i++) {
      xray.notifyListeners();
      await tester.pump();
    }
    sw3.stop();
    // ignore: avoid_print
    print('PERF servers600-notify x20 ms=${sw3.elapsedMilliseconds}');
    await tester.pumpWidget(const SizedBox());
  }, skip: !_probe);
}
