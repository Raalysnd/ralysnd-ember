import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../app_settings.dart';
import '../core/core_api.dart';
import '../core/core_controller.dart';
import '../core/models.dart';
import '../l10n/app_localizations.dart';
import 'about_page.dart';
import 'accounts_page.dart';
import 'ember/ember_shell.dart';
import 'ember/ember_theme.dart';
import 'ember/map_widgets.dart';
import 'format.dart';
import 'logs_page.dart';
import 'overview_page.dart';
import 'port_dialog.dart';
import 'servers_page.dart';
import 'settings_page.dart';
import 'welcome_page.dart';
import 'widgets.dart';
import '../l10n/engine_message_localizer.dart';

// Build 2256 (owner: UI slow, buttons barely turn on):
// ThemeData identity is cached per (brightness, language).
// Before, every AppSettings notify (every engine switch,
// every app toggle) rebuilt MaterialApp with a NEW theme
// identity, rebuilding every Theme.of dependent in the
// tree in the tap frame.
final _themeCache = <String, ThemeData>{};
ThemeData _theme(Brightness brightness, Locale locale) {
  final key = '${brightness.name}:${locale.languageCode}';
  return _themeCache.putIfAbsent(key, () => _buildTheme(brightness, locale));
}

ThemeData _buildTheme(Brightness brightness, Locale locale) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFFFF7A29),
    brightness: brightness,
  );
  final dark = brightness == Brightness.dark;
  // Vazirmatn for Persian and Arabic; the system font (Segoe UI)
  // otherwise. Styles set here name it too, or they would fall back to the
  // system font.
  final font = languageFont(locale.languageCode);
  return ThemeData(
    colorScheme: scheme,
    fontFamily: font,
    scaffoldBackgroundColor: dark
        ? const Color(0xFF050607)
        : const Color(0xFFFAF6F0),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF17191E) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
    ),
    // Ember 2: every stock surface (dialogs, sheets, menus, snackbars,
    // sign-in included) wears the same graphite + ember design system.
    // Build 2136 (visual review V-25): the stock chrome moves
    // from the graphite kit ramp to the app's navy ramp, so a
    // dialog/menu/sheet no longer opens as a grey slab over
    // navy-glass pages. Colours only — no layout change.
    // Build 2144 (reskin): the chrome follows the tokens to
    // the samples' near-black neutrals (dialog/menu = card,
    // sheet = surface, snackbar = cardSoft).
    // Build 2150 (engine appearance audit E49-15): the
    // stock AlertDialog family — 24 call sites under
    // lib/ui/ember/ — takes the app's panel language: the
    // hairline border and the panel radius (20; the 24
    // here was rounder than every panel in the app), and
    // unstyled titles/bodies inherit the heading/body
    // tiers instead of the stock Material scale. Dialogs
    // that style their own text keep it. The border and
    // text styles are dark-scoped, like the background.
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? const Color(0xFF101216) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Ember.radiusPanel),
        side: BorderSide(color: dark ? Ember.line : Colors.transparent),
      ),
      titleTextStyle: dark ? Ember.heading : null,
      contentTextStyle: dark ? Ember.body : null,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? const Color(0xFF0C0D10) : null,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: dark ? const Color(0xFF17191E) : null,
      contentTextStyle: TextStyle(
        fontFamily: font,
        color: dark ? const Color(0xFFF5F5F4) : null,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: dark ? const Color(0xFF101216) : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    // Build 2209 (visual lane, owner: optimise the
    // buttons): stock Material buttons default to a
    // 40 dp minimum height — under the 48 dp touch
    // target every custom Ember control already keeps
    // (header QR Scan/Add, Pause, and every dialog /
    // pushed-page Filled/Outlined/Text button measured
    // 40 dp on the owner's phone class). The theme now
    // floors every stock button at 48x48 with padded
    // tap targets; visuals (colour, shape) are the
    // seed scheme's, unchanged.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        tapTargetSize: MaterialTapTargetSize.padded,
        // Build 2209 (visual lane): the seed scheme's
        // pale-peach primary read as a foreign Material
        // button on the Ember pages (Arena, Assistant,
        // Cloudflare). Stock filled buttons wear the
        // app's own orange with dark text, like the
        // DISCONNECT pill; disabled stays legible.
        backgroundColor: dark ? const Color(0xFFFF7A29) : null,
        foregroundColor: dark ? const Color(0xFF1A1206) : null,
        disabledBackgroundColor: dark ? const Color(0x1FFFFFFF) : null,
        disabledForegroundColor: dark ? const Color(0xFF9A9A9E) : null,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(48, 48),
        tapTargetSize: MaterialTapTargetSize.padded,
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
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Color(0xFF1A1206)
            : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Color(0xFFFF7A29)
            : null,
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: dark ? const Color(0xFF131417) : const Color(0xFFF3EDE4),
      // The menu's names semi-bold, the open page's bold.
      selectedLabelTextStyle: TextStyle(
        fontFamily: font,
        fontSize: Ember.fontTitle,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontFamily: font,
        fontSize: Ember.fontTitle,
        fontWeight: FontWeight.w600,
        color: scheme.onSurfaceVariant,
      ),
      selectedIconTheme: IconThemeData(
        size: 24,
        color: scheme.onSecondaryContainer,
      ),
      unselectedIconTheme: IconThemeData(
        size: 24,
        color: scheme.onSurfaceVariant,
      ),
    ),
  );
}

class VpnApp extends StatelessWidget {
  const VpnApp({
    super.key,
    required this.core,
    required this.settings,
    this.navigatorKey,
  });

  final CoreController core;
  final AppSettings settings;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  // Build 2257 (B-M1): only language/theme rebuild
  // MaterialApp; other settings changes rebuild their
  // own surfaces through their own listenables.
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings.appearance,
    builder: (context, _) => MaterialApp(
      navigatorKey: navigatorKey,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      locale: settings.locale,
      // Build 2259 (Lane B Low): only en/fa are real
      // selectable locales (AppSettings.supportedLanguages);
      // the generated list still carries the donor's
      // other ARBs, which stay in tree untouched.
      supportedLocales: const [Locale('en'), Locale('fa')],
      localeListResolutionCallback: (locales, _) =>
          AppSettings.localeOf(AppSettings.languageForList(locales)),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // The theme depends on the resolved language for its font.
      builder: (context, child) {
        final locale = Localizations.localeOf(context);
        // Build 2116 (AP-07): on Android the app IS the
        // Ember shell, whose tokens are dark-only — a Light
        // or System choice made stock surfaces (dialogs,
        // menus, sheets) render white while their Ember
        // content stayed near-white on top, and the shell
        // itself never changed. Android therefore always
        // resolves dark; the desktop shell keeps the
        // user's theme choice (its pages have real light
        // themes).
        final dark = Platform.isAndroid
            ? true
            : switch (settings.themeMode) {
                ThemeMode.dark => true,
                ThemeMode.light => false,
                ThemeMode.system =>
                  MediaQuery.platformBrightnessOf(context) == Brightness.dark,
              };
        // Build 2205 (scan 62): the system text scale is
        // honoured WITHOUT a cap. The 2.0 clamp silently
        // shrank low-vision users' chosen scale, and the
        // shrink-to-fit widgets that compensated clipped
        // descriptions instead. Surfaces scroll or wrap;
        // text the user asked for is the size they get.
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media,
          child: Theme(
            data: _theme(dark ? Brightness.dark : Brightness.light, locale),
            child: child!,
          ),
        );
      },
      home: Shell(core: core, settings: settings),
    ),
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.core, required this.settings});

  final CoreController core;
  final AppSettings settings;

  @override
  State<Shell> createState() => _ShellState();
}

enum _Page { overview, servers, accounts, settings, logs, about }

class _ShellState extends State<Shell> {
  _Page _page = _Page.overview;

  /// The settings section the home page opened (Connection), until another
  /// page is chosen.
  SettingsSection? _settingsOpening;

  @override
  // Build 2257 (B-M1 follow-up): MaterialApp now rebuilds
  // only on appearance, so the Shell — which reads
  // settings itself (firstRun) and hands settings to
  // pages that read them in build without their own
  // listenable (OverviewPage's showPublicIp, the Ember
  // shell's exit-IP cell / sign-in offer) — must listen
  // to settings directly, or those surfaces go stale
  // until an incidental core notify. The Ember pages
  // cache still skips identical page subtrees.
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.core, widget.settings]),
    builder: (context, _) {
      final l = AppLocalizations.of(context);
      final core = widget.core;
      final status = core.status;
      final needsAttention = (core.accounts?.accounts ?? const [])
          .where((a) => a.enabled && a.needsSignIn)
          .length;
      if (widget.settings.firstRun && status != null) {
        return WelcomePage(core: core, settings: widget.settings);
      }
      final pages = [
        _Page.overview,
        _Page.servers,
        _Page.accounts,
        _Page.settings,
        _Page.logs,
        _Page.about,
      ];
      final page = pages.contains(_page) ? _page : _Page.overview;
      Widget accountsIcon(IconData icon) => Badge(
        isLabelVisible: needsAttention > 0,
        label: Text(
          localizeEngineMessage(
            AppLocalizations.of(context),
            (AppLocalizations.of(context)
                .emberAppText((needsAttention).toString())),
          ),
        ),
        child: Icon(icon),
      );
      // Each page's icons and name, for the side menu and the bottom bar.
      final items = [
        for (final page in pages)
          switch (page) {
            _Page.overview => (
              const Icon(Icons.dashboard_outlined),
              const Icon(Icons.dashboard_rounded),
              l.navOverview,
            ),
            _Page.servers => (
              const Icon(Icons.public_outlined),
              const Icon(Icons.public_rounded),
              l.navServers,
            ),
            _Page.accounts => (
              accountsIcon(Icons.people_outline_rounded),
              accountsIcon(Icons.people_rounded),
              l.navAccounts,
            ),
            _Page.settings => (
              const Icon(Icons.settings_outlined),
              const Icon(Icons.settings_rounded),
              l.navSettings,
            ),
            _Page.logs => (
              const Icon(Icons.receipt_long_outlined),
              const Icon(Icons.receipt_long_rounded),
              l.navLogs,
            ),
            _Page.about => (
              const Icon(Icons.info_outline_rounded),
              const Icon(Icons.info_rounded),
              l.navAbout,
            ),
          },
      ];
      final content = Column(
        children: [
          if (core.unavailable != null && status != null) const _LostBanner(),
          Expanded(
            child: status == null
                ? _NoCore(core: core)
                : switch (page) {
                    // Its cards open the pages beside it.
                    _Page.overview => OverviewPage(
                      core: core,
                      settings: widget.settings,
                      onOpenServers: () =>
                          setState(() => _page = _Page.servers),
                      onOpenAccounts: () =>
                          setState(() => _page = _Page.accounts),
                      onOpenConnection: () => setState(() {
                        _page = _Page.settings;
                        _settingsOpening = SettingsSection.connection;
                      }),
                    ),
                    _Page.servers => ServersPage(
                      core: core,
                      settings: widget.settings,
                    ),
                    _Page.accounts => AccountsPage(core: core),
                    _Page.settings => SettingsPage(
                      key: ValueKey(_settingsOpening),
                      core: core,
                      settings: widget.settings,
                      opening: _settingsOpening,
                    ),
                    _Page.logs => LogsPage(
                      core: core,
                      settings: widget.settings,
                    ),
                    _Page.about => AboutPage(core: core),
                  },
          ),
        ],
      );
      void select(int i) => setState(() {
        _page = pages[i];
        _settingsOpening = null;
      });
      // Android (a phone, or a tablet in either orientation) and a narrow
      // window: the phone layout, Home and Settings. The computer layout
      // offers computer-only choices, such as Windows' system proxy.
      if (Platform.isAndroid || MediaQuery.sizeOf(context).width < 640) {
        return EmberShell(
          core: core,
          settings: widget.settings,
          banner: core.unavailable != null && status != null
              ? const _LostBanner()
              : null,
          noCore: status == null ? _NoCore(core: core) : null,
        );
      }
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: pages.indexOf(page),
              onDestinationSelected: select,
              // Icons with their names beside them.
              extended: true,
              minExtendedWidth: 190,
              leading: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Row(
                  children: [
                    const AppLogo(size: 34),
                    const SizedBox(width: 10),
                    Text(
                      l.appTitle,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              destinations: [
                for (final (icon, selected, label) in items)
                  NavigationRailDestination(
                    icon: icon,
                    selectedIcon: selected,
                    label: Text(
                      localizeEngineMessage(
                        AppLocalizations.of(context),
                        (label),
                      ),
                    ),
                  ),
              ],
              // The traffic at the bottom of the menu; in a short window the
              // pages above it scroll rather than run under it.
              trailing: _TrafficPanel(traffic: status?.traffic),
              trailingAtBottom: true,
              scrollable: true,
            ),
            // A maximized window: the pages stay as wide as reads well; the
            // home page, centered by itself, keeps its colors to the edges.
            Expanded(
              child: page == _Page.overview || status == null
                  ? content
                  : Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1000),
                        child: content,
                      ),
                    ),
            ),
          ],
        ),
      );
    },
  );
}

/// The side menu's traffic: the speed now and the total since the core
/// started, through Mozilla, up and down.
class _TrafficPanel extends StatelessWidget {
  const _TrafficPanel({required this.traffic});

  final Traffic? traffic;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = traffic;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      child: SizedBox(
        width: 166,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _TrafficCard(
              title: l.liveTraffic,
              up: formatRate(t?.upRate ?? 0),
              down: formatRate(t?.downRate ?? 0),
            ),
            const SizedBox(height: 8),
            _TrafficCard(
              title: l.totalTraffic,
              up: formatBytes(t?.up ?? 0),
              down: formatBytes(t?.down ?? 0),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrafficCard extends StatelessWidget {
  const _TrafficCard({
    required this.title,
    required this.up,
    required this.down,
  });

  final String title;
  final String up;
  final String down;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = theme.textTheme.bodySmall?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget line(IconData icon, Color color, String text) => Row(
      children: [
        Icon(icon, size: 14, color: color),
        const Spacer(),
        Text(
          localizeEngineMessage(AppLocalizations.of(context), (text)),
          style: value,
        ),
      ],
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            localizeEngineMessage(AppLocalizations.of(context), (title)),
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 4),
          line(Icons.arrow_upward_rounded, StatusColors.good, up),
          line(Icons.arrow_downward_rounded, theme.colorScheme.primary, down),
        ],
      ),
    );
  }
}

class _LostBanner extends StatelessWidget {
  const _LostBanner();

  @override
  Widget build(BuildContext context) {
    // Build 2116 (AP-12): in the Ember shell the banner is
    // a glass strip in the token red at the app's 16dp
    // margin scale — it was a flat square strip in a
    // fourth red (#E5484D at 14%) with 28dp padding, laid
    // over the map. The desktop shell keeps its flat strip.
    final emberHosted =
        Platform.isAndroid || MediaQuery.sizeOf(context).width < 640;
    if (!emberHosted) {
      return Container(
        width: double.infinity,
        color: StatusColors.bad.withValues(alpha: 0.14),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
        child: Row(
          children: [
            const Icon(
              Icons.link_off_rounded,
              size: 18,
              color: StatusColors.bad,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(AppLocalizations.of(context).coreLost)),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: MapGlass(
        // Build 2149 (audit A43-31): explicit — the
        // MapGlass default is now blur:false.
        blur: true,
        radius: 16,
        tint: Ember.red.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.link_off_rounded, size: 18, color: Ember.red),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppLocalizations.of(context).coreLost,
                  style: Ember.body,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoCore extends StatelessWidget {
  const _NoCore({required this.core});

  final CoreController core;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final problem = core.unavailable;
    final portTaken =
        problem != null &&
        (problem.problem == CoreProblem.portInUse ||
            problem.problem == CoreProblem.refused);
    // Build 2116 (AP-11): hosted by the Ember shell this
    // screen wears the Ember treatment (orange spinner,
    // Ember.heading, EmberButtons) like every other Ember
    // error state — it was legacy Material inside an
    // EmberBackground. The desktop shell keeps its
    // Material treatment below.
    final emberHosted =
        Platform.isAndroid || MediaQuery.sizeOf(context).width < 640;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (problem == null || problem.problem == CoreProblem.starting) ...[
              CircularProgressIndicator(
                color: emberHosted ? Ember.orange : null,
              ),
              const SizedBox(height: 16),
              Text(
                l.startingCore,
                style: emberHosted
                    ? Ember.heading
                    : theme.textTheme.titleMedium,
              ),
            ] else ...[
              Icon(
                Icons.power_off_rounded,
                size: 48,
                color: emberHosted
                    ? Ember.dim
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 16),
              Text(
                l.cantReachCore,
                style: emberHosted ? Ember.heading : theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                localizeEngineMessage(
                  AppLocalizations.of(context),
                  (describeProblem(l, problem)),
                ),
                textAlign: TextAlign.center,
                style: emberHosted
                    ? Ember.dimStyle
                    : theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
              ),
              const SizedBox(height: 20),
              if (emberHosted)
                Wrap(
                  spacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    if (portTaken && core.moveStoppedCore != null)
                      EmberButton(
                        label: l.changePort,
                        icon: Icons.settings_ethernet_rounded,
                        onTap: () async {
                          final port = await showPortDialog(
                            context,
                            taken: problem.detail,
                          );
                          if (port != null && context.mounted) {
                            await runShowingErrors(
                              context,
                              () => core.setAppPort(port),
                            );
                          }
                        },
                      ),
                    EmberButton(
                      label: l.retry,
                      icon: Icons.refresh_rounded,
                      onTap: core.retry,
                    ),
                  ],
                )
              else
                Wrap(
                  spacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    if (portTaken && core.moveStoppedCore != null)
                      FilledButton.icon(
                        onPressed: () async {
                          final port = await showPortDialog(
                            context,
                            taken: problem.detail,
                          );
                          if (port != null && context.mounted) {
                            await runShowingErrors(
                              context,
                              () => core.setAppPort(port),
                            );
                          }
                        },
                        icon: const Icon(Icons.settings_ethernet_rounded),
                        label: Text(l.changePort),
                      ),
                    FilledButton.tonalIcon(
                      onPressed: core.retry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(l.retry),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
