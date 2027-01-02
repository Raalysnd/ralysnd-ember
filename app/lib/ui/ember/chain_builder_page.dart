/// Build 2095 (feature 4 — custom multi-hop chain builder):
/// hop 1 is an underlay engine, hop 2 is one of the user's
/// configs, saved as a reusable [ChainEntry]. The chain
/// machinery (build 2065) supports exactly the underlay
/// engines in [chainUnderlays] (OLCRTC added in build
/// 2134); a config can NOT be an underlay — the builder
/// refuses that shape instead of silently degrading it.

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

import '../../app_settings.dart';
import '../../xray/wstunnel_args.dart';
import '../../xray/xray_controller.dart';
import '../../xray/xray_models.dart';
import 'ember_theme.dart';
import 'map_widgets.dart';
import '../../l10n/engine_message_localizer.dart';

/// The underlay engines the chain machinery supports.
const chainUnderlays = ['warp', 'psiphon', 'dnstt', 'olcrtc'];

String chainUnderlayLabel(String key, [AppLocalizations? l]) => switch (key) {
  'warp' => l?.emberChainBuilderPageEmberwarpWarp ?? 'EmberWarp (WARP)',
  'psiphon' => l?.emberPsiphonPagesPsiphon ?? 'Psiphon',
  'dnstt' => l?.emberChainBuilderPageDnsttDnsTunnel ?? 'DNSTT (DNS tunnel)',
  'olcrtc' =>
    l?.emberChainBuilderPageOlcrtcVideoCallTunnel ??
        'OLCRTC (video-call tunnel)',
  _ => key,
};

/// Validates a would-be chain entry against the profile
/// pool. Returns a plain refusal sentence, or null when
/// the combination is one the cores actually support.
String? validateChainEntry({
  required String name,
  required String underlay,
  required String profileId,
  required List<Profile> profiles,
  bool wgWstunnelEnabled = false,
  String wgWstunnelUrl = '',
  bool shadowTlsFronting = false,
  AppLocalizations? l,
}) {
  if (name.trim().isEmpty)
    return (l?.emberChainBuilderPageGiveTheChainA ?? 'Give the chain a name.');
  if (!chainUnderlays.contains(underlay)) {
    return (l?.emberChainBuilderPageTheFirstHopMust ??
        'The first hop must be an engine (EmberWarp, Psiphon, DNSTT or OLCRTC) — a config cannot carry another config in this machinery.');
  }
  final exit = profiles.where((p) => p.id == profileId).firstOrNull;
  if (exit == null)
    return (l?.emberChainBuilderPagePickTheExitConfig ??
        'Pick the exit config.');
  // Build 2096 (post-2095 audit M18): a sidecar-served
  // exit (TUIC, Snell, Naive, Mieru, Hysteria…) cannot
  // ride the chain — at connect the underlay is skipped
  // for sidecar profiles and the session runs un-chained
  // while the UI said "Chain applied". Refuse it here,
  // at save time and at apply time.
  // Build 2126: a ShadowTLS-diverted Shadowsocks exit (a
  // shadow-tls plugin + the fronting setting on) is
  // sidecar-served too — the same refusal, for the same
  // reason.
  if (exit.servedBySidecar ||
      (shadowTlsFronting && exit.shadowTlsPlugin != null)) {
    return (l?.emberChainBuilderPageThatConfigIsServed ??
        'That config is served by the sidecar core — a chain underlay cannot carry it. Pick a config the Xray core serves directly.');
  }
  // Build 2258: SS-inside-WARP removed — a saved or new
  // warp-underlay chain with an SS exit is refused at
  // save AND apply (SS ignores dialerProxy; it would
  // dial direct while claiming a chain).
  // Build 2259 (scan H1): the same dialerProxy fact
  // refuses an SS exit under EVERY underlay
  // (Psiphon/DNSTT/OLCRTC/WARP), not only WARP.
  if (underlay != 'none' &&
      underlay.isNotEmpty &&
      exit.protocol == Protocol.shadowsocks) {
    return underlay == 'warp'
        ? 'Shadowsocks inside WARP was removed — a '
              'Shadowsocks exit cannot ride the WARP '
              'underlay. Pick another exit or another '
              'first hop.'
        : 'A Shadowsocks exit cannot ride the $underlay '
              'underlay — the core dials Shadowsocks '
              'direct and would skip the chain. Pick '
              'another exit or another first hop.';
  }
  // Build 2123 (C-4(i), psiphon-chain-fix-plan §4): the
  // Psiphon underlay's stock SOCKS proxy cannot carry UDP
  // for the core — BPB had to write its own udpgw SOCKS
  // server for exactly this — so a UDP-dependent exit
  // chained over Psiphon would connect and then silently
  // drop its traffic. Refuse the shapes that cannot work
  // at all: a WireGuard exit (a UDP-only protocol) and
  // QUIC / KCP transports (UDP carriers). TCP-carrying
  // profiles are unaffected — including Shadowsocks,
  // whose UDP relay is optional.
  if (underlay == 'psiphon' &&
      (exit.protocol == Protocol.wireguard ||
          exit.network == 'quic' ||
          exit.network == 'kcp')) {
    return (l?.emberChainBuilderPageThatConfigDependsOn ??
        'That config depends on UDP (WireGuard / QUIC / KCP) — the Psiphon hop cannot carry UDP, so the chain would connect and then silently drop its traffic.');
  }
  // Build 2096 (post-2095 audit L5): the wstunnel gate
  // turns on THIS config actually being a wstunnel
  // endpoint (a ws/wss address) with the feature on —
  // build 2095 refused every WireGuard exit whenever a
  // wstunnel URL was merely configured.
  // Build 2097 (post-2096 audit L5-residual): the operand
  // is the SETTINGS URL, not the exit's address — at
  // connect, the wstunnel stacking is driven by
  // settings.wgWstunnel + settings.wgWstunnelUrl for ANY
  // WireGuard exit (xray_controller's wgWstunnelOn), so
  // the 2096 gate both refused exits connect would never
  // stack (a wss-addressed exit with no wstunnel URL
  // configured) and allowed exits connect WOULD stack
  // (a plain endpoint with a wstunnel URL configured).
  if (exit.protocol == Protocol.wireguard &&
      wgWstunnelEnabled &&
      isWstunnelUrl(wgWstunnelUrl)) {
    return (l?.emberChainBuilderPageThatWireguardConfigAlready ??
        'That WireGuard config already tunnels over a websocket (wstunnel) — stacking the underlay under it is not supported.');
  }
  return null;
}

class ChainBuilderPage extends StatefulWidget {
  const ChainBuilderPage({
    super.key,
    required this.xray,
    required this.settings,
  });

  final XrayController xray;
  final AppSettings settings;

  @override
  State<ChainBuilderPage> createState() => _ChainBuilderPageState();
}

class _ChainBuilderPageState extends State<ChainBuilderPage> {
  final _name = TextEditingController();
  String _underlay = 'warp';
  String? _profileId;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          localizeEngineMessage(AppLocalizations.of(context), (text)),
        ),
      ),
    );
  }

  void _save() {
    final refusal = validateChainEntry(
      l: AppLocalizations.of(context),
      name: _name.text,
      underlay: _underlay,
      profileId: _profileId ?? '',
      profiles: widget.xray.profiles,
      wgWstunnelEnabled: widget.xray.settings.wgWstunnel,
      wgWstunnelUrl: widget.xray.settings.wgWstunnelUrl,
      shadowTlsFronting: widget.xray.settings.shadowTlsFronting,
    );
    if (refusal != null) {
      _snack(refusal);
      return;
    }
    widget.settings.update(
      chains: [
        ...widget.settings.chains,
        ChainEntry(
          name: _name.text.trim(),
          underlay: _underlay,
          profileId: _profileId!,
        ),
      ],
    );
    _name.clear();
    setState(() {});
    _snack(AppLocalizations.of(context).emberChainBuilderPageChainSaved);
  }

  Future<void> _apply(ChainEntry c) async {
    final exit = widget.xray.profiles
        .where((p) => p.id == c.profileId)
        .firstOrNull;
    if (exit == null) {
      _snack(AppLocalizations.of(context).emberChainBuilderPageTheExitConfigNo);
      return;
    }
    // Build 2096 (post-2095 audit L5/M18): Apply
    // re-validates — a chain saved before a rule existed
    // (or whose exit changed kind since) is refused
    // here too, not silently applied.
    final refusal = validateChainEntry(
      l: AppLocalizations.of(context),
      name: c.name,
      underlay: c.underlay,
      profileId: c.profileId,
      profiles: widget.xray.profiles,
      wgWstunnelEnabled: widget.xray.settings.wgWstunnel,
      wgWstunnelUrl: widget.xray.settings.wgWstunnelUrl,
      shadowTlsFronting: widget.xray.settings.shadowTlsFronting,
    );
    if (refusal != null) {
      _snack(refusal);
      return;
    }
    // 2207 (N1): an adopted Bridge session defers the
    // chain exit like any live session — select() here
    // would switch away from it at once.
    final live = widget.xray.sessionUp;
    await widget.xray.setUnderlay(c.underlay);
    // Build 2097 (post-2096 audit N3): on a live session
    // the exit selection is DEFERRED to the session's end
    // (the controller consumes pendingChainExitId in
    // disconnect()) — build 2096 selected immediately,
    // which re-pointed the selection under the running
    // session while the message below claimed the session
    // was untouched.
    if (live) {
      widget.xray.pendingChainExitId = exit.id;
    } else {
      widget.xray.select(exit);
    }
    if (mounted) {
      // Build 2096 (post-2095 audit L6): the underlay
      // shapes the NEXT session — on a live session the
      // message says so instead of implying the running
      // tunnel is now chained.
      _snack(
        live
            ? AppLocalizations.of(context)
                  .emberChainBuilderPageChainAppliedForThe
            : AppLocalizations.of(
                context,
              ).emberChainBuilderPageChainAppliedUnderConnect(
                chainUnderlayLabel(c.underlay, AppLocalizations.of(context)),
                (exit.name).toString(),
              ),
      );
    }
  }

  void _delete(ChainEntry c) {
    widget.settings.update(
      chains: widget.settings.chains.where((e) => e != c).toList(),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final profiles = widget.xray.profiles.toList();
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Ember.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Ember.text,
        title: Text(
          AppLocalizations.of(context).emberSettingsCustomChains,
          style: Ember.heading,
        ),
      ),
      body: EmberBackground(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.of(context).padding.top + kToolbarHeight + 8,
            16,
            24,
          ),
          children: [
            Text(
              AppLocalizations.of(context).emberChainBuilderPageAChainSendsYour,
              style: Ember.body,
            ),
            const SizedBox(height: 14),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).emberChainBuilderPageNewChain,
                    style: Ember.heading.copyWith(fontSize: Ember.fontTitle),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _name,
                    style: Ember.body,
                    // Build 2116 (AP-08): the shared field.
                    decoration: emberField(
                      context,
                      AppLocalizations.of(context)
                          .emberChainBuilderPageChainName,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    localizeEngineMessage(
                      AppLocalizations.of(context),
                      (AppLocalizations.of(context)
                          .emberChainBuilderPageFirstHopUnderlayEngine),
                    ),
                    style: Ember.caption,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final u in chainUnderlays)
                        EmberChip(
                          label: localizeEngineMessage(
                            AppLocalizations.of(context),
                            (chainUnderlayLabel(
                              u,
                              AppLocalizations.of(context),
                            )),
                          ),
                          selected: _underlay == u,
                          onTap: () => setState(() => _underlay = u),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    localizeEngineMessage(
                      AppLocalizations.of(context),
                      (AppLocalizations.of(context)
                          .emberChainBuilderPageExitConfig),
                    ),
                    style: Ember.caption,
                  ),
                  const SizedBox(height: 6),
                  // Build 2206 (rescan C8): was a
                  // DropdownButton building one
                  // DropdownMenuItem per profile on every
                  // build — thousands of widgets with a big
                  // subscription. The closed field keeps the
                  // dropdown's exact look; the picker sheet
                  // builds rows lazily (ListView.builder).
                  ChainExitProfileField(
                    profiles: profiles,
                    selectedId: _profileId,
                    label: AppLocalizations.of(context)
                        .emberChainBuilderPageExitConfig,
                    hint: AppLocalizations.of(context)
                        .emberChainBuilderPagePickAConfig,
                    onPicked: (v) => setState(() => _profileId = v),
                  ),
                  const SizedBox(height: 12),
                  EmberButton(
                    label: AppLocalizations.of(context)
                        .emberChainBuilderPageSaveChain,
                    onTap: _save,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (widget.settings.chains.isEmpty)
              // Build 2116 (AP-19): the shared empty state.
              EmberEmpty(
                icon: Icons.link_outlined,
                text: AppLocalizations.of(context)
                    .emberChainBuilderPageNoSavedChainsYet,
              )
            else
              for (final c in widget.settings.chains) ...[
                GlassCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              localizeEngineMessage(
                                AppLocalizations.of(context),
                                (c.name),
                              ),
                              style: Ember.heading.copyWith(
                                fontSize: Ember.fontBody,
                              ),
                            ),
                            Text(
                              localizeEngineMessage(
                                AppLocalizations.of(context),
                                ('${chainUnderlayLabel(c.underlay, AppLocalizations.of(context))} → '
                                    '${profiles.where((p) => p.id == c.profileId).firstOrNull?.name ?? AppLocalizations.of(context).emberChainBuilderPageConfigGone}'),
                              ),
                              style: Ember.caption,
                            ),
                          ],
                        ),
                      ),
                      MapActionPill(
                        label: AppLocalizations.of(context).emberLabelApply,
                        icon: Icons.play_arrow_rounded,
                        onTap: () => _apply(c),
                      ),
                      const SizedBox(width: 6),
                      Semantics(
                        button: true,
                        label: localizeEngineMessage(
                          AppLocalizations.of(context),
                          (AppLocalizations.of(context)
                              .emberChainBuilderPageDeleteChain),
                        ),
                        onTap: () => _delete(c),
                        excludeSemantics: true,
                        child: IconButton(
                          tooltip: AppLocalizations.of(context)
                              .emberChainBuilderPageDeleteChain,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: Ember.red,
                            size: 20,
                          ),
                          onPressed: () => _delete(c),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

/// Build 2206 (rescan C8): the chain exit-config field.
/// Visually the DropdownButton it replaces (48 dp row,
/// body text ellipsised, arrow_drop_down, hairline
/// underline), but no per-profile item widgets are built
/// until the picker sheet opens — and there they build
/// lazily. A selected id whose profile is gone shows the
/// hint instead of asserting, as DropdownButton did.
class ChainExitProfileField extends StatelessWidget {
  const ChainExitProfileField({
    super.key,
    required this.profiles,
    required this.selectedId,
    required this.label,
    required this.hint,
    required this.onPicked,
  });

  final List<Profile> profiles;
  final String? selectedId;

  /// The field's name ("Exit config"), for semantics and
  /// the sheet title.
  final String label;
  final String hint;
  final ValueChanged<String> onPicked;

  @override
  Widget build(BuildContext context) {
    Profile? selected;
    for (final p in profiles) {
      if (p.id == selectedId) {
        selected = p;
        break;
      }
    }
    final enabled = profiles.isNotEmpty;
    final shown = selected?.name ?? hint;
    Future<void> pick() async {
      final picked = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Ember.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        builder: (sheetContext) => ChainExitProfileSheet(
          profiles: profiles,
          selectedId: selectedId,
          title: label,
        ),
      );
      if (picked != null) onPicked(picked);
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: localizeEngineMessage(
        AppLocalizations.of(context),
        ('$label: $shown'),
      ),
      excludeSemantics: true,
      onTap: enabled ? pick : null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? pick : null,
          child: Container(
            height: 48,
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFFBDBDBD), width: 0),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    shown,
                    style: Ember.body,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(
                  Icons.arrow_drop_down,
                  size: 24,
                  // DropdownButton's own icon colours.
                  color: !enabled
                      ? (Theme.brightnessOf(context) == Brightness.dark
                            ? Colors.white10
                            : Colors.grey.shade400)
                      : (Theme.brightnessOf(context) == Brightness.dark
                            ? Colors.white70
                            : Colors.grey.shade700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The exit-config picker sheet: rows build lazily, so a
/// subscription with thousands of profiles opens without
/// building every row (rescan C8). Pops the picked
/// profile id.
class ChainExitProfileSheet extends StatelessWidget {
  const ChainExitProfileSheet({
    super.key,
    required this.profiles,
    required this.selectedId,
    required this.title,
  });

  final List<Profile> profiles;
  final String? selectedId;
  final String title;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                localizeEngineMessage(AppLocalizations.of(context), (title)),
                style: Ember.heading,
              ),
            ),
            // Build 2264 (B-M3): bounded viewport, no
            // shrinkWrap — rows build lazily.
            SizedBox(
              height: pickerListHeight(
                maxHeight: MediaQuery.sizeOf(context).height * 0.65,
                count: profiles.length,
                rowHeight: 52,
              ),
              child: ListView.builder(
                itemCount: profiles.length,
                itemBuilder: (context, i) {
                  final profile = profiles[i];
                  final isSelected = profile.id == selectedId;
                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: localizeEngineMessage(
                      AppLocalizations.of(context),
                      (profile.name),
                    ),
                    excludeSemantics: true,
                    onTap: () => Navigator.of(context).pop(profile.id),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => Navigator.of(context).pop(profile.id),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  localizeEngineMessage(
                                    AppLocalizations.of(context),
                                    (profile.name),
                                  ),
                                  style: Ember.body,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isSelected)
                                const Icon(
                                  Icons.check_rounded,
                                  size: 20,
                                  color: Ember.orange,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
