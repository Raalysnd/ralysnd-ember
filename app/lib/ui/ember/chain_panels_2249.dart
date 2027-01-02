/// Build 2249 (owner orders 2026-12-26): exit-chain panels
/// on their ENGINE pages, not in Settings.
///
/// - WireGuard page: change the exit country/IP — WG is
///   the entry hop, WARP (with its country picker) or a
///   proxy profile is the second exit. WARP rides the
///   existing chainOverlay exit leg; a profile exit rides
///   the existing detour machinery with the WG profile as
///   the hop (detourHopEligible). Default OFF.
/// (Build 2258: the WARP-page Shadowsocks-inside-WARP
/// panel was removed by owner order.)
///
/// Mozilla/Lantern as a second exit are NOT offered: they
/// have no local SOCKS exit leg and own the VPN slot —
/// a dead option would be a fake button. AmneziaWG entry
/// is refused in words: the Xray WG outbound has no AWG
/// fields and the native AWG engine has no outbound to
/// chain through.
///
/// Build 2264 (B-M6): every string here is localized
/// (ember2264Chain* keys) — the panel was hardcoded
/// English inside the Persian UI.
library;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../xray/detour.dart';
import '../../xray/xray_controller.dart';
import '../../xray/xray_models.dart';
import 'ember_theme.dart';
import 'map_widgets.dart';
import 'warp_country_page.dart';

Future<Profile?> _pickProfile(
  BuildContext context,
  String title,
  List<Profile> profiles,
) => showModalBottomSheet<Profile>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Ember.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
  ),
  builder: (sheetContext) => SafeArea(
    // Build 2264 (B-M3): builder in a bounded viewport,
    // no shrinkWrap — a store with thousands of profiles
    // builds only the visible rows.
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(title, style: Ember.heading),
        ),
        SizedBox(
          height: pickerListHeight(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.65,
            count: profiles.length,
            rowHeight: 64,
          ),
          child: ListView.builder(
            itemCount: profiles.length,
            itemBuilder: (context, i) {
              final p = profiles[i];
              return ListTile(
                title: Text(p.displayName),
                subtitle: Text('${p.protocol.name} • ${p.address}'),
                onTap: () => Navigator.pop(sheetContext, p),
              );
            },
          ),
        ),
      ],
    ),
  ),
);

String _exitLine(AppLocalizations l, XrayController xray) {
  final info = xray.exitInfo;
  if (info == null) return l.ember2264ChainExitUnproven;
  return l.ember2264ChainExitLine(info.line);
}

/// WireGuard exit-change card (WG page).
class WgExitChainPanel extends StatefulWidget {
  const WgExitChainPanel({super.key, required this.xray});
  final XrayController xray;
  @override
  State<WgExitChainPanel> createState() => _WgExitChainPanelState();
}

class _WgExitChainPanelState extends State<WgExitChainPanel> {
  XrayController get xray => widget.xray;

  Profile? get _wg {
    final s = xray.selected;
    return s != null && s.protocol == Protocol.wireguard ? s : null;
  }

  bool get _warpExit => xray.settings.chainOverlay == 'warp';

  Profile? get _profileExit {
    final wg = _wg;
    if (wg == null) return null;
    for (final p in xray.profiles) {
      if (p.detourProfileId == wg.id) return p;
    }
    return null;
  }

  Future<void> _setWarp(bool on) async {
    await xray.setChainOverlay(on ? 'warp' : 'none');
    if (mounted) setState(() {});
  }

  Future<void> _pickExit() async {
    final wg = _wg;
    if (wg == null) return;
    final candidates = xray.profiles
        .where((p) => p.id != wg.id && detourEligible(p))
        .toList();
    final picked = await _pickProfile(
      context,
      AppLocalizations.of(context).ember2264ChainPickTitle,
      candidates,
    );
    if (picked == null) return;
    picked.detourProfileId = wg.id;
    xray.select(picked);
    await xray.save();
    xray.notifySettingsChanged();
    if (mounted) setState(() {});
  }

  Future<void> _clearProfileExit() async {
    final exit = _profileExit;
    if (exit == null) return;
    exit.detourProfileId = '';
    await xray.save();
    xray.notifySettingsChanged();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final wg = _wg;
    final exit = _profileExit;
    final awg = wg != null && !detourHopEligible(wg);
    return MapSettingsPanel(
      title: l.ember2264ChainExitTitle,
      children: [
        MapSettingRow(
          label: l.ember2264ChainExitWarp,
          subtitle: wg == null
              ? l.ember2264ChainSelectWgFirst
              : l.ember2264ChainYouWgWarp(wg.displayName),
          trailing: EmberToggle(
            value: _warpExit,
            onChanged: wg == null || awg ? null : _setWarp,
          ),
        ),
        MapSettingRow(
          label: l.ember2264ChainWarpCountry,
          subtitle: l.ember2264ChainWarpCountrySub,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => WarpCountryPage(xray: xray),
            ),
          ),
        ),
        MapSettingRow(
          label: l.ember2264ChainExitProfile,
          subtitle: exit != null
              ? l.ember2264ChainYouWgProfile(
                  wg?.displayName ?? '',
                  exit.displayName,
                )
              : l.ember2264ChainPickProfileSub,
          trailing: const Icon(Icons.chevron_right),
          onTap: wg == null || awg ? null : _pickExit,
        ),
        if (exit != null)
          MapSettingRow(
            label: l.ember2264ChainRemoveExit,
            subtitle: l.ember2264ChainWgAlone,
            trailing: const Icon(Icons.close),
            onTap: _clearProfileExit,
          ),
        MapSettingRow(
          label: _exitLine(l, xray),
          subtitle: awg ? l.ember2264ChainAwgRefusal : l.ember2264ChainExitNote,
          trailing: const SizedBox.shrink(),
          divider: false,
        ),
      ],
    );
  }
}
