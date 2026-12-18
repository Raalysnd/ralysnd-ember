// Build 2209 visual/performance lane capture harness.
//
// Owner order: visual/appearance scan of the mobile app at
// his device class (POCO X6 Pro 5G, 1220x2712 physical,
// DPR 2.75 -> 443.6x986.2 logical), font scale 1.0 and 1.3,
// every screen/state, fresh filenames under
// ~/workspace/ember-app/renders-2209-visual/.
//
// Capture is opt-in (it writes PNGs outside the repo):
//
//   EMBER_VISUAL_CAPTURE=1 flutter test \
//     test/build2209_visual_capture_test.dart
//
// Without the env flag every capture test skips, so CI and
// the normal suite never write renders. The harness also
// prints, per screen: layout exceptions (overflow/clipping
// evidence) and every tap target under 48dp in either
// dimension (engine chips are owner-held F-18 at 39dp and
// compact rows F-19 — reported, never auto-fixed).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/aether/aether_controller.dart';
import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/core/core_api.dart';
import 'package:firefox_vpn/core/core_controller.dart';
import 'package:firefox_vpn/core/models.dart' hide ExitInfo;
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/lantern/lantern_controller.dart';
import 'package:firefox_vpn/openvpn/openvpn_controller.dart';
import 'package:firefox_vpn/aether/aether_platform.dart';
import 'package:firefox_vpn/openvpn/openvpn_models.dart';
import 'package:firefox_vpn/psiphon/psiphon_platform.dart';
import 'package:firefox_vpn/xray/xray_platform.dart';
import 'package:firefox_vpn/psiphon/psiphon_controller.dart';
import 'package:firefox_vpn/qeli/qeli_controller.dart';
import 'package:firefox_vpn/ui/app.dart';
import 'package:firefox_vpn/ui/ember/aether_pages.dart';
import 'package:firefox_vpn/ui/ember/app_lock.dart';
import 'package:firefox_vpn/ui/ember/arena_page.dart';
import 'package:firefox_vpn/ui/ember/assistant_page.dart';
import 'package:firefox_vpn/ui/ember/cloudflare_page.dart';
import 'package:firefox_vpn/ui/ember/dpi_lab_page.dart';
import 'package:firefox_vpn/ui/ember/ember_accounts.dart';
import 'package:firefox_vpn/ui/ember/ember_info.dart';
import 'package:firefox_vpn/ui/ember/ember_logs_page.dart';
import 'package:firefox_vpn/ui/ember/ember_servers.dart';
import 'package:firefox_vpn/ui/ember/ember_settings.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/ui/ember/lantern_pages.dart';
import 'package:firefox_vpn/ui/ember/leak_test_page.dart';
import 'package:firefox_vpn/ui/ember/map_widgets.dart';
import 'package:firefox_vpn/ui/ember/openvpn_pages.dart';
import 'package:firefox_vpn/ui/ember/psiphon_pages.dart';
import 'package:firefox_vpn/ui/ember/qeli_pages.dart';
import 'package:firefox_vpn/ui/ember/regionhop_page.dart';
import 'package:firefox_vpn/ui/ember/smart_iran_page.dart';
import 'package:firefox_vpn/ui/ember/urnetwork_page.dart';
import 'package:firefox_vpn/ui/ember/warp_country_page.dart';
import 'package:firefox_vpn/ui/ember/wireguard_pages.dart';
import 'package:firefox_vpn/xray/exit_info.dart';
import 'package:firefox_vpn/xray/xray_controller.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

import 'widget_test.dart' as wt;

final bool _capture = Platform.environment['EMBER_VISUAL_CAPTURE'] == '1';
final String _outDir =
    Platform.environment['EMBER_VISUAL_OUT'] ??
    '/home/hatch/workspace/ember-app/renders-2209-visual';
final GlobalKey _shotKey = GlobalKey();

/// POCO X6 Pro 5G: 1220x2712 physical at DPR 2.75.
void _device(WidgetTester tester, double fontScale) {
  tester.view.physicalSize = const Size(1220, 2712);
  tester.view.devicePixelRatio = 2.75;
  tester.platformDispatcher.textScaleFactorTestValue = fontScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Widget _ground(Widget child, {bool banded = true, bool faint = false}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF7A29),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: Ember.bg,
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
            backgroundColor: const Color(0xFFFF7A29),
            foregroundColor: const Color(0xFF1A1206),
            disabledBackgroundColor: const Color(0x1FFFFFFF),
            disabledForegroundColor: const Color(0xFF9A9A9E),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
        ),
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: RepaintBoundary(
        key: _shotKey,
        child: Scaffold(
          backgroundColor: Ember.bg,
          body: Stack(
            fit: StackFit.expand,
            children: [
              MapBackdropVisual(banded: banded, faint: faint),
              SafeArea(child: child),
            ],
          ),
        ),
      ),
    );

Widget _page(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeData(
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFFFF7A29),
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: Ember.bg,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        tapTargetSize: MaterialTapTargetSize.padded,
        backgroundColor: const Color(0xFFFF7A29),
        foregroundColor: const Color(0xFF1A1206),
        disabledBackgroundColor: const Color(0x1FFFFFFF),
        disabledForegroundColor: const Color(0xFF9A9A9E),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
    ),
  ),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: RepaintBoundary(key: _shotKey, child: child),
);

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

  final sdkFonts = [
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
    '/home/hatch/workspace/flutter/bin/cache/artifacts/material_fonts',
    '/home/hatch/workspace/ember-app/toolchain/flutter/bin/cache/artifacts/material_fonts',
  ];
  for (final dir in sdkFonts) {
    await load('Roboto', [
      '$dir/Roboto-Regular.ttf',
      '$dir/Roboto-Medium.ttf',
      '$dir/Roboto-Bold.ttf',
      '$dir/Roboto-Italic.ttf',
      '$dir/Roboto-BoldItalic.ttf',
    ]);
    await load('MaterialIcons', ['$dir/MaterialIcons-Regular.otf']);
  }
  await load('monospace', const [
    '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf',
  ]);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  // Decode the backdrop before capture (batch4/5 shape).
  final providers = <ImageProvider<Object>, BuildContext>{};
  for (final element in find.byType(Image).evaluate()) {
    final image = element.widget as Image;
    providers.putIfAbsent(image.image, () => element);
  }
  if (providers.isNotEmpty) {
    await tester.runAsync(
      () => Future.wait([
        for (final entry in providers.entries)
          precacheImage(entry.key, entry.value),
      ]),
    );
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

CoreController _deadCore() {
  final core = CoreController(
    () async => throw const CoreUnavailable(CoreProblem.refused, 'shots'),
  );
  addTearDown(core.dispose);
  return core;
}

/// Sample state with worst-case long names (real panels ship
/// names like these; clipping shows here first).
XrayController _sampleXray() {
  final xray = XrayController();
  addTearDown(xray.dispose);
  final now = DateTime(2026, 12, 11, 12);
  xray.nowForUi = () => now;
  xray.profiles = [
    Profile(
      id: 'p1',
      name: 'Frankfurt · Reality',
      protocol: Protocol.vless,
      address: 'de1.example.net',
      port: 443,
      security: 'reality',
      network: 'tcp',
      delayMs: 86,
      subscriptionId: 'sub1',
    ),
    Profile(
      id: 'p2',
      name: '🇳🇱 Netherlands Amsterdam XHTTP CDN Optimized Premium Server 04',
      protocol: Protocol.vless,
      address: 'nl2.very-long-hostname.example-provider.net',
      port: 443,
      security: 'tls',
      network: 'xhttp',
      delayMs: 132,
      subscriptionId: 'sub1',
    ),
    Profile(
      id: 'p3',
      name: 'Istanbul · Hysteria2',
      protocol: Protocol.hysteria2,
      address: 'tr1.example.net',
      port: 443,
      delayMs: 64,
      subscriptionId: 'sub1',
    ),
    Profile(
      id: 'p4',
      name: 'London · Trojan',
      protocol: Protocol.trojan,
      address: 'uk1.example.net',
      port: 443,
      security: 'tls',
      delayMs: 210,
      subscriptionId: 'sub2',
    ),
    Profile(
      id: 'p5',
      name: 'Tokyo · Shadowsocks',
      protocol: Protocol.shadowsocks,
      address: 'jp3.example.net',
      port: 8388,
      method: 'aes-256-gcm',
      delayMs: 318,
      subscriptionId: 'sub2',
    ),
    Profile(
      id: 'p6',
      name: 'Warsaw · VMess',
      protocol: Protocol.vmess,
      address: 'pl1.example.net',
      port: 443,
      security: 'tls',
      network: 'ws',
      subscriptionId: 'sub2',
    ),
  ];
  xray.selectedProfileId = 'p1';
  xray.subscriptions = [
    Subscription(
      id: 'sub1',
      name: 'My Panel — Premium Unlimited Subscription',
      url: 'https://panel.example.net/sub/rayan',
      uploadBytes: 12 << 30,
      downloadBytes: 30 << 30,
      totalBytes: 100 << 30,
      expireEpochSec:
          now.add(const Duration(days: 21)).millisecondsSinceEpoch ~/ 1000,
      lastUpdatedMs: DateTime.now()
          .subtract(const Duration(hours: 3))
          .millisecondsSinceEpoch,
      profileCount: 24,
    ),
    Subscription(
      id: 'sub2',
      name: 'Backup Provider',
      url: 'https://backup.example.net/link/token',
      uploadBytes: 9 << 30,
      downloadBytes: 31 << 30,
      totalBytes: 50 << 30,
      expireEpochSec:
          now.add(const Duration(days: 6)).millisecondsSinceEpoch ~/ 1000,
      lastUpdatedMs: DateTime.now()
          .subtract(const Duration(days: 1))
          .millisecondsSinceEpoch,
      profileCount: 9,
    ),
  ];
  return xray;
}

void _mockChannel(Map<String, Object?>? Function(String method) answer) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('app/android'),
    (call) async => answer(call.method),
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(
      const MethodChannel('app/android'),
      null,
    ),
  );
}

Future<void> _shoot(WidgetTester tester, String name) async {
  final boundary =
      _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(_outDir)..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// Print layout exceptions + sub-48dp tap targets.
void _audit(WidgetTester tester, String name) {
  final ex = tester.takeException();
  if (ex != null) {
    // ignore: avoid_print
    print('AUDIT $name EXCEPTION: $ex');
  }
  final small = <String>[];
  void visit(Element el) {
    final w = el.widget;
    final tappable =
        w is InkWell ||
        w is GestureDetector ||
        w is IconButton ||
        w is TextButton ||
        w is ElevatedButton ||
        w is OutlinedButton ||
        w is FilledButton;
    if (tappable) {
      final ro = el.renderObject;
      if (ro is RenderBox && ro.hasSize) {
        final s = ro.size;
        if (s.height < 48 || s.width < 48) {
          var label = '';
          void findText(Element e) {
            if (label.isNotEmpty) return;
            final ew = e.widget;
            if (ew is Text && (ew.data ?? '').isNotEmpty) {
              label = ew.data!;
              return;
            }
            if (ew is Icon) label = 'icon:${ew.icon?.codePoint}';
            e.visitChildren(findText);
          }

          el.visitChildren(findText);
          small.add(
            '${w.runtimeType} ${s.width.toStringAsFixed(0)}x'
            '${s.height.toStringAsFixed(0)} "$label"',
          );
        }
      }
    }
    el.visitChildren(visit);
  }

  tester.binding.rootElement?.visitChildren(visit);
  if (small.isNotEmpty) {
    // ignore: avoid_print
    print('AUDIT $name SMALL-TARGETS(${small.length}): ${small.join(' | ')}');
  } else {
    // ignore: avoid_print
    print('AUDIT $name ok');
  }
}

typedef _Screen = ({
  String name,
  Future<Widget> Function(WidgetTester tester) build,
  Future<void> Function(WidgetTester tester)? act,
});

List<_Screen> _screens() => [
  (
    name: 'home-shell-default',
    build: (tester) async {
      _mockChannel(
        (m) => m == 'xrayState'
            ? {
                'running': false,
                'name': '',
                'sinceMs': 0,
                'up': 0,
                'down': 0,
                'coreRestarts': 0,
                'coreProblem': '',
                'chainUnderlay': false,
                'chainProblem': '',
                'awg': false,
                'awgConfig': '',
                'rotationGen': 0,
              }
            : null,
      );
      final core = CoreController(
        () async => wt.FakeApi(),
        pollInterval: const Duration(hours: 1),
      );
      // Start after pump via act.
      _pendingCore = core;
      return RepaintBoundary(
        key: _shotKey,
        child: VpnApp(core: core, settings: AppSettings()),
      );
    },
    act: (tester) async {
      _pendingCore?.start();
      await _settle(tester);
    },
  ),
  (
    name: 'servers-v2ray',
    build: (tester) async => _ground(
      EmberServers(
        core: _deadCore(),
        xray: _sampleXray(),
        v2ray: true,
        onOpenAccounts: () {},
      ),
    ),
    act: null,
  ),
  (
    name: 'servers-empty',
    build: (tester) async {
      final xray = XrayController();
      addTearDown(xray.dispose);
      return _ground(
        EmberServers(
          core: _deadCore(),
          xray: xray,
          v2ray: true,
          onOpenAccounts: () {},
        ),
      );
    },
    act: null,
  ),
  (
    name: 'subscriptions',
    build: (tester) async =>
        _ground(EmberAccounts(core: _deadCore(), xray: _sampleXray(), v2ray: true)),
    act: null,
  ),
  (
    name: 'mozilla-accounts',
    build: (tester) async {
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
      return _ground(
        EmberAccounts(core: core, xray: _sampleXray(), v2ray: false),
      );
    },
    act: null,
  ),
  (
    name: 'v2ray-page',
    build: (tester) async => _ground(
      V2RayPage(xray: _sampleXray(), onOpenAccounts: () {}),
      banded: false,
      faint: true,
    ),
    act: null,
  ),
  (
    name: 'settings-top',
    build: (tester) async => _settings(),
    act: null,
  ),
  (
    name: 'settings-mid',
    build: (tester) async => _settings(),
    act: (tester) async {
      await tester.drag(find.byType(ListView).first, const Offset(0, -700));
      await tester.pump(const Duration(milliseconds: 400));
    },
  ),
  (
    name: 'settings-bottom',
    build: (tester) async => _settings(),
    act: (tester) async {
      await tester.drag(find.byType(ListView).first, const Offset(0, -1600));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.drag(find.byType(ListView).first, const Offset(0, -1600));
      await tester.pump(const Duration(milliseconds: 400));
    },
  ),
  (
    name: 'lantern-home',
    build: (tester) async {
      final lantern = _sampleLantern();
      return _ground(
        ListenableBuilder(
          listenable: lantern,
          builder: (context, _) => LanternHomePage(lantern: lantern),
        ),
        banded: false,
        faint: true,
      );
    },
    act: null,
  ),
  (
    name: 'lantern-servers',
    build: (tester) async {
      final lantern = _sampleLantern();
      _pendingLantern = lantern;
      return _ground(LanternServersView(lantern: lantern));
    },
    act: (tester) async {
      await tester.runAsync(() => _pendingLantern!.refresh());
      await _settle(tester);
    },
  ),
  (
    name: 'masque-home',
    build: (tester) async {
      _mockChannel(
        (m) => switch (m) {
          'aetherState' => {
            'engine': 'masque',
            'running': true,
            'stage': 'connected',
            'stageLabel': 'Connected',
            'connected': true,
            'server': '162.159.193.5:2408',
            'rtt': '38 ms',
            'identity': true,
            'socksPort': 20810,
          },
          'xrayState' => {
            'running': true,
            'name': 'MASQUE',
            'sinceMs': DateTime.now().millisecondsSinceEpoch - 754000,
            'up': 96 << 20,
            'down': 812 << 20,
          },
          _ => null,
        },
      );
      final masque = AetherController('masque');
      addTearDown(masque.dispose);
      masque.options = const AetherOptions(
        protocol: 'masque',
        transport: 'h3',
        transportExplicit: true,
      );
      _pendingMasque = masque;
      return _ground(MasqueHomePage(masque: masque), faint: true);
    },
    act: (tester) async {
      await tester.runAsync(() => _pendingMasque!.refresh());
      _pendingMasque!.exitTrace = const {
        'ip': '104.28.221.222',
        'loc': 'DE',
        'colo': 'FRA',
        'warp': 'plus',
      };
      await _settle(tester);
    },
  ),
  (
    name: 'wireguard-home',
    build: (tester) async {
      final xray = XrayController();
      addTearDown(xray.dispose);
      xray.profiles = [
        Profile(
          id: 'wg1',
          name: 'WarpScout · DE',
          protocol: Protocol.wireguard,
          address: '162.159.192.1',
          port: 2408,
          wgAllowedIPs: '0.0.0.0/0, ::/0',
          wgDns: '1.1.1.1',
          mtu: 1280,
        ),
      ];
      xray.selectedProfileId = 'wg1';
      xray.state = XrayState(
        running: true,
        name: 'wg1',
        sinceMs: DateTime.now().millisecondsSinceEpoch - 754000,
        upBytes: 96 << 20,
        downBytes: 812 << 20,
        awgHandshakeAgeSec: 41,
      );
      return _ground(
        WireGuardHomePage(xray: xray, onOpenServers: () {}),
        banded: false,
        faint: true,
      );
    },
    act: null,
  ),
  (
    name: 'psiphon-regions',
    build: (tester) async {
      final psiphon = PsiphonController();
      addTearDown(psiphon.dispose);
      psiphon.settings.region = 'FR';
      psiphon.settings.vpnMode = false;
      psiphon.state = const PsiphonState(
        running: true,
        connected: true,
        vpnMode: false,
        sinceMs: 0,
        upBytes: 0,
        downBytes: 0,
        region: 'FR',
        clientAddress: '',
        regions: ['FR', 'US', 'DE', 'NL', 'JP', 'SG'],
      );
      return _ground(PsiphonRegionsView(psiphon: psiphon));
    },
    act: null,
  ),
  (
    name: 'openvpn-home',
    build: (tester) async {
      _mockChannel(
        (m) => m == 'openVpnState'
            ? {
                'available': true,
                'running': false,
                'connected': false,
                'phase': 'idle',
              }
            : null,
      );
      final openvpn = OpenVpnController();
      addTearDown(openvpn.dispose);
      openvpn.userProfiles = [
        OvpnProfile.parse(
          id: 'p1',
          name: 'office-gateway.ovpn',
          text: [
            'client',
            'dev tun',
            'proto udp',
            'remote vpn.example.net 1194',
            'cipher AES-256-GCM',
            'auth-user-pass',
          ].join('\n'),
        ),
      ];
      openvpn.selectedId = 'p1';
      _pendingOpenVpn = openvpn;
      return _ground(
        ListenableBuilder(
          listenable: openvpn,
          builder: (context, _) =>
              OpenVpnHomePage(openvpn: openvpn, onOpenServers: () {}),
        ),
        banded: false,
        faint: true,
      );
    },
    act: (tester) async {
      await tester.runAsync(() => _pendingOpenVpn!.refresh());
      await _settle(tester);
    },
  ),
  (
    name: 'qeli-home',
    build: (tester) async {
      final qeli = QeliController();
      addTearDown(qeli.dispose);
      return _ground(
        ListenableBuilder(
          listenable: qeli,
          builder: (context, _) =>
              QeliHomePage(qeli: qeli, onOpenServers: () {}),
        ),
        banded: false,
        faint: true,
      );
    },
    act: null,
  ),
  (
    name: 'dpi-lab',
    build: (tester) async => _page(DpiLabPage(xray: _sampleXray())),
    act: null,
  ),
  (
    name: 'leak-test',
    build: (tester) async {
      final xray = _sampleXray();
      xray.state = XrayState(
        running: true,
        name: 'p1',
        sinceMs: DateTime.now().millisecondsSinceEpoch - 754000,
        upBytes: 96 << 20,
        downBytes: 812 << 20,
      );
      xray.exitInfo = const ExitInfo(
        ip: '157.245.7.59',
        countryCode: 'US',
        countryEn: 'United States',
      );
      final psiphon = PsiphonController();
      addTearDown(psiphon.dispose);
      final lantern = LanternController();
      addTearDown(lantern.dispose);
      final openvpn = OpenVpnController();
      addTearDown(openvpn.dispose);
      return _page(
        LeakTestPage(
          core: _deadCore(),
          xray: xray,
          psiphon: psiphon,
          lantern: lantern,
          openvpn: openvpn,
        ),
      );
    },
    act: null,
  ),
  (
    name: 'app-lock',
    build: (tester) async => _page(
      AppLockPage(
        settings: AppSettings()..appLockPinHash = 'render-hash',
        onUnlocked: () {},
        biometricAvailable: () async => false,
      ),
    ),
    act: null,
  ),
  (
    name: 'logs',
    build: (tester) async {
      final psiphon = PsiphonController();
      addTearDown(psiphon.dispose);
      final lantern = LanternController();
      addTearDown(lantern.dispose);
      final openvpn = OpenVpnController();
      addTearDown(openvpn.dispose);
      return _page(
        EmberLogsPage(
          core: _deadCore(),
          xray: _sampleXray(),
          psiphon: psiphon,
          lantern: lantern,
          openvpn: openvpn,
        ),
      );
    },
    act: null,
  ),
  (
    name: 'info',
    build: (tester) async => _page(const EmberInfoPage()),
    act: null,
  ),
  (
    name: 'warp-country',
    build: (tester) async => _page(WarpCountryPage(xray: _sampleXray())),
    act: null,
  ),
  (
    name: 'regionhop',
    build: (tester) async => _page(RegionHopPage(xray: _sampleXray())),
    act: null,
  ),
  (
    name: 'urnetwork',
    build: (tester) async => _page(UrNetworkPage(xray: _sampleXray())),
    act: null,
  ),
  (
    name: 'smart-iran',
    build: (tester) async => _page(const SmartIranPage()),
    act: null,
  ),
  (
    name: 'cloudflare',
    build: (tester) async => _page(CloudflarePage(xray: _sampleXray())),
    act: null,
  ),
  (
    name: 'assistant',
    build: (tester) async =>
        _page(AssistantPage(xray: _sampleXray(), settings: AppSettings())),
    act: null,
  ),
  (
    name: 'arena',
    build: (tester) async => _page(ArenaPage(xray: _sampleXray())),
    act: null,
  ),
];

CoreController? _pendingCore;
LanternController? _pendingLantern;
AetherController? _pendingMasque;
OpenVpnController? _pendingOpenVpn;

Widget _settings() {
  final psiphon = PsiphonController();
  addTearDown(psiphon.dispose);
  final lantern = LanternController();
  addTearDown(lantern.dispose);
  final openvpn = OpenVpnController();
  addTearDown(openvpn.dispose);
  return _ground(
    EmberSettings(
      core: _deadCore(),
      xray: _sampleXray(),
      psiphon: psiphon,
      lantern: lantern,
      openvpn: openvpn,
      settings: AppSettings()..emberMode = 1,
    ),
  );
}

LanternController _sampleLantern() {
  final servers = [
    {
      'tag': 'rayan-ohio',
      'city': 'Ohio',
      'country': 'United States',
      'countryCode': 'US',
      'isLantern': false,
    },
    {
      'tag': 'us-free-1',
      'city': 'New York',
      'country': 'United States',
      'countryCode': 'US',
      'isLantern': true,
    },
    {
      'tag': 'de-free-1',
      'city': 'Frankfurt',
      'country': 'Germany',
      'countryCode': 'DE',
      'isLantern': true,
    },
  ];
  _mockChannel(
    (m) => m == 'lanternState'
        ? {
            'available': true,
            'running': false,
            'coreRunning': false,
            'connected': false,
            'stage': 'idle',
            'servers': 3,
            'serversJson': jsonEncode(servers),
            'smartRouting': false,
          }
        : null,
  );
  final lantern = LanternController();
  addTearDown(lantern.dispose);
  lantern.privateMode = true;
  lantern.privateKey = 'lantern://render-sample-key';
  lantern.privateName = 'rayan';
  lantern.privateCountry = 'United States';
  lantern.privateCode = 'US';
  return lantern;
}

void main() {
  setUpAll(_loadRealFonts);
  for (final scale in [1.0, 1.3]) {
    for (final screen in _screens()) {
      testWidgets(
        'capture ${screen.name} fontScale $scale',
        (tester) async {
          wt.stillMotion(tester);
          _device(tester, scale);
          final widget = await screen.build(tester);
          await tester.pumpWidget(widget);
          await _settle(tester);
          if (screen.act != null) await screen.act!(tester);
          final suffix = scale == 1.0 ? '' : '-f13';
          _audit(tester, '${screen.name}$suffix');
          await _shoot(tester, 'v2209c-${screen.name}$suffix');
          await tester.pumpWidget(const SizedBox());
          _pendingCore?.dispose();
          _pendingCore = null;
          await tester.pump(const Duration(milliseconds: 100));
        },
        skip: !_capture,
      );
    }
  }
}
