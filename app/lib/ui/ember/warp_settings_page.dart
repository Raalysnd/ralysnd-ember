/// The EmberWarp profile form (build 2030): the one WARP
/// profile the standalone card and the Warp underlay share —
/// protocol, transport, scan, the MASQUE fields, the chain
/// mode's exit shaping, and the identity actions (Renew /
/// Reset). The engine core is patterniha/Aether's design
/// (AGPL-3.0; license + source in Settings → Info).

import '../../xray/store_secrets.dart' show scrubDiagnosticText; // scan N2

import 'dart:async';

import '../../l10n/app_localizations.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../aether/aether_controller.dart';
import '../../xray/warp_args.dart';
import '../../xray/xray_controller.dart';
import '../../xray/xray_models.dart';
import 'ember_dialogs.dart';
import 'ember_theme.dart';
import 'cloudflare_page.dart';
import 'map_widgets.dart';
import 'warp_country_page.dart';
import '../../l10n/engine_message_localizer.dart';

Future<void> openWarpSettings(
  BuildContext context,
  XrayController xray, {
  AetherController? cfwarp,
  AetherController? masque,
}) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) =>
        WarpSettingsPage(xray: xray, cfwarp: cfwarp, masque: masque),
  ),
);

class WarpSettingsPage extends StatefulWidget {
  const WarpSettingsPage({
    super.key,
    required this.xray,
    this.cfwarp,
    this.masque,
  });
  final XrayController xray;

  /// The shell's live slot controllers when the caller has them
  /// (build 2175): forwarded to the Warp country page so a picked
  /// country applies to the live instances. Null when the caller
  /// has none — the country page falls back to local instances.
  final AetherController? cfwarp;
  final AetherController? masque;

  @override
  State<WarpSettingsPage> createState() => _WarpSettingsPageState();
}

class _WarpSettingsPageState extends State<WarpSettingsPage> {
  // Build 2095 (whole-app journey audit #21): the page
  // edits a COPY — the old alias mutated the live profile
  // with every toggle, so leaving without Save still
  // changed the engine's settings. _persist commits.
  late final WarpProfile _w = widget.xray.warpProfile.copy();
  final Map<String, TextEditingController> _fields = {};
  bool _renewing = false;

  /// Build 2092 (item 8): Save shows its busy state and
  /// cannot stack; Reset identity likewise.
  bool _saving = false;
  bool _resetting = false;

  /// Build 2223 (rescan 2222 Low B3): Save / Renew /
  /// Reset exclude each other — each guarded only
  /// itself, so Save popped+persisted mid-renew and
  /// Reset deleted the identity Renew was minting.
  bool get _busy => _saving || _renewing || _resetting;
  bool _logExpanded = false;

  /// The last renewal's outcome, shown inline under the
  /// identity actions (build 2056): Renew used to call
  /// [_save], which pops the page, so tapping it ejected the
  /// user from the whole settings page.
  String? _renewNote;

  @override
  void initState() {
    super.initState();
    _field('masqueSni', _w.masqueSni);
    _field('dns', _w.dns);
    _field('exitLoc', _w.exitLoc);
    _field('peer', _w.peer);
    _field('echDns', _w.echDns);
    _field('finalMask', _w.finalMask);
    _field('dialMode', _w.dialMode);
    unawaited(widget.xray.refreshWarpState());
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _field(String key, String initial) =>
      _fields.putIfAbsent(key, () => TextEditingController(text: initial));

  String _v(String key) => _fields[key]?.text.trim() ?? '';

  /// Reads the form back into the profile and persists it —
  /// without leaving the page. The Save actions add the pop;
  /// Renew must not (build 2056, audit §5 Editors).
  Future<void> _persist() async {
    _w
      // Build 2198 (audit High 11): clearing the SNI field
      // used to write the filtered www.cloudflare.com.
      // Empty/invalid/legacy all land on the tested
      // default (warpEffectiveMasqueSni, warp_args.dart).
      ..masqueSni = warpEffectiveMasqueSni(_v('masqueSni'))
      ..dns = _v('dns')
      ..exitLoc = _v('exitLoc')
      // Port validation: an invalid host:port never persists.
      ..peer = warpValidPeer(_v('peer')) ? _v('peer') : ''
      // The ECH resolver is https-only (encrypted).
      ..echDns = _v('echDns').startsWith('https://') ? _v('echDns') : ''
      // Exact text, like the profile editor's fields.
      ..finalMask = _fields['finalMask']?.text ?? ''
      ..dialMode = _fields['dialMode']?.text ?? '';
    // Build 2095 (audit #21): commit the copy to the live
    // profile — this is the only door edits leave through.
    widget.xray.warpProfile.absorb(_w);
    await widget.xray.saveWarpProfile();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _saving = true);
    try {
      await _persist();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _text(String key, String label, {String? hint}) => Padding(
    padding: const EdgeInsets.only(bottom: 11),
    child: TextField(
      controller: _fields[key],
      style: Ember.body,
      textDirection: TextDirection.ltr,
      decoration: emberField(context, hint ?? label).copyWith(
        labelText: label,
        labelStyle: const TextStyle(
          color: Ember.faint,
          fontSize: Ember.fontBody,
        ),
        floatingLabelStyle: const TextStyle(color: Ember.orange),
      ),
    ),
  );

  Widget _dropdown(
    String label,
    String value,
    List<(String, String)> options,
    ValueChanged<String> onChanged,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 11),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: Ember.field,
        // Build 2144: the dropdown shell takes the shared
        // control radius and the hairline line token.
        borderRadius: BorderRadius.circular(Ember.radiusControl),
        border: Border.all(color: MapUi.line),
      ),
      child: Row(
        children: [
          // Build 2074 (audit item 16): the label is bounded and
          // the dropdown flexes — long value names ("Gool (WG
          // over MASQUE)") ellipsize inside the dropdown instead
          // of overflowing the row at 320–360dp widths.
          Expanded(
            child: Text(
              localizeEngineMessage(AppLocalizations.of(context), (label)),
              style: Ember.dimStyle,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              dropdownColor: Ember.card,
              underline: const SizedBox.shrink(),
              style: Ember.body,
              items: [
                for (final (v, name) in options)
                  DropdownMenuItem(
                    value: v,
                    child: Text(
                      localizeEngineMessage(
                        AppLocalizations.of(context),
                        (name),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget _toggleRow(String label, bool value, ValueChanged<bool> onChanged) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 11),
        child: Row(
          children: [
            Expanded(
              child: Text(
                localizeEngineMessage(AppLocalizations.of(context), (label)),
                style: Ember.body,
              ),
            ),
            EmberToggle(
              label: label,
              value: value,
              onChanged: (v) => setState(() => onChanged(v)),
            ),
          ],
        ),
      );

  // Build 2145 (composition rebuild, pro6-settings): sections
  // are hairline GROUPS, not glass — the tracked orange
  // section label over the form rows, closed by a hairline,
  // matching the shared MapSettingsPanel language (build
  // 2145, coordinator decision 6). The form fields keep
  // their own control chrome; no hero elements are invented
  // for a profile form. Section titles keep their exact
  // existing text (finders pin them).
  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Build 2144 (reskin): section titles are the
        // samples' tracked orange micro-labels.
        Text(
          localizeEngineMessage(AppLocalizations.of(context), (title)),
          style: Ember.microLabelOrange,
        ),
        const SizedBox(height: 13),
        ...children,
        const Divider(color: MapUi.line, height: 1, thickness: 1),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final masqueFamily =
        _w.protocol == 'masque' ||
        _w.protocol == 'gool' ||
        _w.protocol == 'mim';
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Ember.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Ember.text,
        title: Text(
          AppLocalizations.of(context).emberWarpSettingsPageEmberwarpSettings,
          // Build 2144: the page title in the samples' light
          // display type (hero style at the display step).
          style: Ember.hero.copyWith(fontSize: Ember.fontDisplay),
          textScaler: Ember.heroScaler(context),
        ),
        actions: [
          Semantics(
            button: true,
            enabled: !_busy,
            label: AppLocalizations.of(context).save,
            onTap: _busy ? null : () => unawaited(_save()),
            excludeSemantics: true,
            child: IconButton(
              onPressed: _busy ? null : () => unawaited(_save()),
              icon: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Ember.orange,
                      ),
                    )
                  // Build 2224 (Low B1): busy check dims.
                  : Icon(
                      Icons.check_rounded,
                      color: _busy
                          ? Ember.orange.withValues(alpha: 0.45)
                          : Ember.orange,
                    ),
              tooltip: AppLocalizations.of(context).save,
            ),
          ),
        ],
      ),
      body: EmberBackground(
        banded: true,
        // Build 2074 (audit item 20): the body listens to the
        // controller, like the sibling pages — the Identity
        // section used to keep its first-render text until an
        // unrelated setState. warpState is read inside the
        // builder so a controller notice re-reads it.
        child: ListenableBuilder(
          listenable: widget.xray,
          builder: (context, _) {
            final ws = widget.xray.warpState;
            return ListView(
              padding: EdgeInsets.fromLTRB(
                18,
                MediaQuery.of(context).padding.top + kToolbarHeight + 6,
                18,
                24,
              ),
              children: [
                _section(AppLocalizations.of(context).sectionConnection, [
                  _dropdown(
                    AppLocalizations.of(context).transport,
                    _w.protocol,
                    [
                      ('masque', 'MASQUE'),
                      (
                        'wg',
                        AppLocalizations.of(context)
                            .emberWireguardPagesWireguard,
                      ),
                      (
                        'gool',
                        AppLocalizations.of(context)
                            .emberWarpSettingsPageGoolWgOverMasque,
                      ),
                      (
                        'mim',
                        AppLocalizations.of(context)
                            .emberWarpSettingsPageMimMasqueOverMasque,
                      ),
                    ],
                    (v) => setState(() {
                      _w.protocol = v;
                      // Build 2198: a known WireGuard gateway
                      // pin does not follow the profile into a
                      // MASQUE-family protocol.
                      if (v != 'wg' &&
                          kKnownWarpEndpoints.contains(_v('peer'))) {
                        _fields['peer']?.text = '';
                      }
                    }),
                  ),
                  if (masqueFamily) ...[
                    _dropdown(
                      AppLocalizations.of(context).fieldNetwork,
                      _w.transport,
                      [
                        (
                          'h2',
                          AppLocalizations.of(context)
                              .emberWarpSettingsPageHttp2Tcp,
                        ),
                        (
                          'h3',
                          AppLocalizations.of(context)
                              .emberWarpSettingsPageQuicH3,
                        ),
                      ],
                      (v) => setState(() => _w.transport = v),
                    ),
                    if (_w.transport == 'h2')
                      _toggleRow(
                        AppLocalizations.of(context)
                            .emberWarpSettingsPageFragmentTheFirstFlight,
                        _w.fragment,
                        (v) => _w.fragment = v,
                      ),
                    _text(
                      'masqueSni',
                      AppLocalizations.of(context)
                          .emberWarpSettingsPageMasqueSni,
                    ),
                    _dropdown(
                      AppLocalizations.of(context).emberLabelObfuscation,
                      _w.obfuscation,
                      [
                        ('auto', AppLocalizations.of(context).emberLabelAuto),
                        (
                          'off',
                          AppLocalizations.of(context).emberMozillaBootstrapOff,
                        ),
                        ('quic', 'QUIC'),
                        ('http', 'HTTP'),
                      ],
                      (v) => setState(() => _w.obfuscation = v),
                    ),
                  ],
                  _dropdown(
                    AppLocalizations.of(context)
                        .emberWarpSettingsPageGatewayScan,
                    _w.scan,
                    [
                      (
                        'balanced',
                        AppLocalizations.of(context).emberLabelBalanced,
                      ),
                      (
                        'performance',
                        AppLocalizations.of(context).emberLabelPerformance,
                      ),
                      ('random', AppLocalizations.of(context).emberLabelRandom),
                    ],
                    (v) => setState(() => _w.scan = v),
                  ),
                  _dropdown(
                    AppLocalizations.of(context).emberWarpSettingsPageIpVersion,
                    _w.ipVersion,
                    [
                      ('v4', 'IPv4'),
                      ('v6', 'IPv6'),
                      ('dual', AppLocalizations.of(context).emberLabelDual),
                    ],
                    (v) => setState(() => _w.ipVersion = v),
                  ),
                  _text(
                    'peer',
                    AppLocalizations.of(context)
                        .emberWarpSettingsPagePinnedGatewayHostPort,
                  ),
                  // Build 2065 (item 10): the known WARP endpoints as
                  // one-tap pins. Unpinned (empty peer) the core scans
                  // for a gateway itself — that scan IS the endpoint
                  // search; the app cannot probe WireGuard handshakes
                  // outside the core, so no fake latency is shown here.
                  // Port racing is not offered: neither bundled core
                  // exposes a racing control (parked, see BUILD-LOG).
                  // Build 2198 (audit Medium): the known
                  // endpoints are WireGuard gateways — offer
                  // them only for the WG protocol, never as
                  // MASQUE pins.
                  if (_w.protocol == 'wg') ...[
                    Text(
                      localizeEngineMessage(
                        AppLocalizations.of(context),
                        (AppLocalizations.of(context)
                            .emberWarpSettingsPageKnownEndpoints),
                      ),
                      style: Ember.body,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // Build 2074 (audit item 15): EmberChip, not a
                        // stock Material ChoiceChip — palette colours
                        // and the shared ≥48dp tappable-chip hit area.
                        for (final ep in kKnownWarpEndpoints)
                          EmberChip(
                            label: localizeEngineMessage(
                              AppLocalizations.of(context),
                              (ep),
                            ),
                            selected: _v('peer') == ep,
                            onTap: () {
                              _fields['peer']?.text = _v('peer') == ep
                                  ? ''
                                  : ep;
                              setState(() {});
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      localizeEngineMessage(
                        AppLocalizations.of(context),
                        (AppLocalizations.of(context)
                            .emberWarpSettingsPagePinningSetsTheGateway),
                      ),
                      style: Ember.caption,
                    ),
                  ],
                  // Build 2175: one row opening the Warp country
                  // picker (navigation only — the country page
                  // owns the selection and the peer application).
                  // The expert peer field above stays as-is.
                  Padding(
                    padding: const EdgeInsets.only(top: 11, bottom: 11),
                    child: InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => WarpCountryPage(
                            xray: widget.xray,
                            cfwarp: widget.cfwarp,
                            masque: widget.masque,
                          ),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(Ember.radiusControl),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Ember.field,
                          borderRadius: BorderRadius.circular(
                            Ember.radiusControl,
                          ),
                          border: Border.all(color: MapUi.line),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.public_rounded,
                              color: Ember.orange,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                AppLocalizations.of(context).warpCountryTitle,
                                style: Ember.body,
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Ember.dim,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _text(
                    'exitLoc',
                    AppLocalizations.of(context)
                        .emberWarpSettingsPageExitLocationEmptyAny,
                  ),
                  // Build 2175: one row opening the Cloudflare
                  // page (account add + WARP identity relay
                  // deploy/status) — the in-app account flow's
                  // only entry point. Navigation only; the page
                  // owns the account and relay state.
                  Padding(
                    padding: const EdgeInsets.only(top: 11, bottom: 11),
                    child: InkWell(
                      onTap: () =>
                          openCloudflarePage(context, xray: widget.xray),
                      borderRadius: BorderRadius.circular(Ember.radiusControl),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Ember.field,
                          borderRadius: BorderRadius.circular(
                            Ember.radiusControl,
                          ),
                          border: Border.all(color: MapUi.line),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.cloud_rounded,
                              color: Ember.orange,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                AppLocalizations.of(context).cloudflareTitle,
                                style: Ember.body,
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Ember.dim,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _text(
                    'dns',
                    AppLocalizations.of(context)
                        .emberWarpSettingsPageInTunnelDnsEmpty,
                  ),
                ]),
                // Build 2198 (audit Medium): ECH is a MASQUE
                // handshake shape — the toggle was shown (and
                // inert) on WireGuard too.
                if (masqueFamily)
                  _section(AppLocalizations.of(context).emberLabelPrivacy, [
                    _toggleRow(
                      AppLocalizations.of(context)
                          .emberProfileEditorEchEncryptedClienthello,
                      _w.ech,
                      (v) => _w.ech = v,
                    ),
                    if (_w.ech)
                      _text(
                        'echDns',
                        AppLocalizations.of(context)
                            .emberWarpSettingsPageEchLookupResolverDoh,
                      ),
                    Text(
                      localizeEngineMessage(
                        AppLocalizations.of(context),
                        (AppLocalizations.of(context)
                            .emberWarpSettingsPageWithEchOnThe),
                      ),
                      style: Ember.caption,
                    ),
                  ]),
                // Build 2095 (whole-app journey audit #58):
                // the underlay choice itself lives here too —
                // it used to exist only on the home card, so
                // from this page the chain could be shaped but
                // never switched on.
                _section(AppLocalizations.of(context).emberHomeUnderlay, [
                  ListenableBuilder(
                    listenable: widget.xray,
                    builder: (context, _) {
                      final underlay = widget.xray.settings.underlay;
                      return Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          EmberChip(
                            label: AppLocalizations.of(context).regionNone,
                            selected: underlay == 'none',
                            onTap: () => widget.xray.setUnderlay('none'),
                          ),
                          EmberChip(
                            label: localizeEngineMessage(
                              AppLocalizations.of(context),
                              (AppLocalizations.of(context)
                                  .emberPsiphonPagesPsiphon),
                            ),
                            selected: underlay == 'psiphon',
                            onTap: () => widget.xray.setUnderlay('psiphon'),
                          ),
                          EmberChip(
                            label: localizeEngineMessage(
                              AppLocalizations.of(context),
                              (AppLocalizations.of(context).emberHomeEmberwarp),
                            ),
                            selected: underlay == 'warp',
                            onTap: () => widget.xray.setUnderlay('warp'),
                          ),
                          EmberChip(
                            label: 'DNSTT',
                            selected: underlay == 'dnstt',
                            onTap: () => widget.xray.setUnderlay('dnstt'),
                          ),
                          EmberChip(
                            label: 'OLCRTC',
                            selected: underlay == 'olcrtc',
                            onTap: () => widget.xray.setUnderlay('olcrtc'),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    localizeEngineMessage(
                      AppLocalizations.of(context),
                      (AppLocalizations.of(context)
                          .emberWarpSettingsPageTheUnderlayEveryV2ray),
                    ),
                    style: Ember.caption,
                  ),
                ]),
                _section(
                  AppLocalizations.of(context)
                      .emberWarpSettingsPageChainExitShaping,
                  [
                    _text(
                      'dialMode',
                      AppLocalizations.of(context)
                          .emberWarpSettingsPageExitDialModeExact,
                    ),
                    _text(
                      'finalMask',
                      AppLocalizations.of(context)
                          .emberWarpSettingsPageExitFinalmaskJson,
                    ),
                    Text(
                      localizeEngineMessage(
                        AppLocalizations.of(context),
                        (AppLocalizations.of(context)
                            .emberWarpSettingsPageTheseTwoShapeThe),
                      ),
                      style: Ember.caption,
                    ),
                  ],
                ),
                _section(AppLocalizations.of(context).emberLabelIdentity, [
                  Text(
                    localizeEngineMessage(
                      AppLocalizations.of(context),
                      (ws.identityPresent
                          ? AppLocalizations.of(context)
                                .emberWarpSettingsPageAWarpIdentityIs
                          : AppLocalizations.of(context)
                                .emberWarpSettingsPageNoIdentityYetThe),
                    ),
                    style: Ember.dimStyle,
                  ),
                  const SizedBox(height: 12),
                  // Build 2074 (audit item 16): a Wrap, not a fixed
                  // Row — the two identity chips wrap instead of
                  // overflowing at 320–360dp widths.
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      EmberChip(
                        label: localizeEngineMessage(
                          AppLocalizations.of(context),
                          (_renewing
                              ? AppLocalizations.of(context).busyRenewing
                              : AppLocalizations.of(context)
                                    .emberHomeRenewWarpKey),
                        ),
                        // Build 2223 (Low B2+B3): disabled
                        // state shows/announces; excluded
                        // while Save/Reset run.
                        enabled: !_busy,
                        onTap: _busy
                            ? null
                            : () async {
                                // Build 2224 (Low B4):
                                // in-handler busy guard —
                                // a second tap before the
                                // rebuild re-entered.
                                if (_busy) return;
                                setState(() {
                                  _renewing = true;
                                  _renewNote = null;
                                });
                                try {
                                  // Build 2056: renew persists the form
                                  // but stays on this page — the old
                                  // call saved through [_save], whose
                                  // pop closed the whole settings page.
                                  await _persist();
                                  final ok = await widget.xray
                                      .renewWarpIdentity();
                                  if (mounted) {
                                    setState(() {
                                      _renewNote = ok
                                          ? AppLocalizations.of(
                                              context,
                                            ).emberWarpSettingsPageAFreshWarpIdentity
                                          : AppLocalizations.of(
                                              context,
                                            ).emberWarpSettingsPageTheRenewalDidNot;
                                    });
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() => _renewing = false);
                                  }
                                }
                              },
                      ),
                      EmberChip(
                        label: localizeEngineMessage(
                          AppLocalizations.of(context),
                          (_resetting
                              ? AppLocalizations.of(context).busyResetting
                              : AppLocalizations.of(context)
                                    .emberWarpSettingsPageResetIdentity),
                        ),
                        // Build 2092 (item 27): the reset
                        // discards the saved identity — it
                        // confirms first and shows busy.
                        enabled: !_busy,
                        onTap: _busy
                            ? null
                            : () async {
                                if (_busy) return; // 2224 B4
                                // Build 2223 (Low B3): claim
                                // the busy slot BEFORE the
                                // dialog so Save/Renew cannot
                                // start under it.
                                setState(() => _resetting = true);
                                try {
                                  final confirmed = await showEmberConfirm(
                                    context,
                                    title: AppLocalizations.of(context)
                                        .emberWarpSettingsPageResetIdentity2,
                                    message: AppLocalizations.of(
                                      context,
                                    ).emberWarpSettingsPageTheSavedWarpIdentity,
                                    confirmLabel: AppLocalizations.of(context)
                                        .emberLabelReset,
                                  );
                                  // Build 2222 (Low B3): the
                                  // page can unmount while
                                  // the confirm dialog is up.
                                  if (!confirmed || !mounted) return;
                                  await widget.xray.resetWarpIdentity();
                                } finally {
                                  if (mounted) {
                                    setState(() => _resetting = false);
                                  }
                                }
                              },
                      ),
                    ],
                  ),
                  if (_renewNote != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      localizeEngineMessage(
                        AppLocalizations.of(context),
                        (_renewNote!),
                      ),
                      style: Ember.caption,
                    ),
                  ],
                  if (ws.logTail.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    // Build 2092 (item 60): the tail is
                    // capped like the DNSTT page's log —
                    // last 14 lines, with Show more and Copy.
                    Builder(
                      builder: (context) {
                        final lines = ws.logTail.split('\n');
                        final clipped = !_logExpanded && lines.length > 14;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    localizeEngineMessage(
                                      AppLocalizations.of(context),
                                      (AppLocalizations.of(context)
                                          .emberWarpSettingsPageCoreLogTail),
                                    ),
                                    style: Ember.caption,
                                  ),
                                ),
                                if (lines.length > 14)
                                  MapActionPill(
                                    icon: _logExpanded
                                        ? Icons.expand_less_rounded
                                        : Icons.expand_more_rounded,
                                    label: _logExpanded
                                        ? AppLocalizations.of(context)
                                              .emberSettingsShowLess
                                        : AppLocalizations.of(context)
                                              .emberSettingsShowMore,
                                    onTap: () => setState(
                                      () => _logExpanded = !_logExpanded,
                                    ),
                                  ),
                                const SizedBox(width: 8),
                                MapActionPill(
                                  icon: Icons.copy_rounded,
                                  label: AppLocalizations.of(context).copyAll,
                                  onTap: () => copySensitive(
                                    scrubDiagnosticText(
                                      ws.logTail,
                                      knownSecrets:
                                          widget.xray.diagnosticKnownSecrets,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            SelectableText(
                              localizeEngineMessage(
                                AppLocalizations.of(context),
                                (clipped
                                    ? lines.skip(lines.length - 14).join('\n')
                                    : ws.logTail),
                              ),
                              style: Ember.caption,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ]),
                EmberButton(
                  label: _saving
                      ? AppLocalizations.of(context).emberLabelSaving
                      : AppLocalizations.of(context).save,
                  icon: Icons.check_rounded,
                  onTap: _busy ? null : () => unawaited(_save()),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
