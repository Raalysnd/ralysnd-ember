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
library;

import 'package:flutter/material.dart';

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
  builder: (sheetContext) => SafeArea(
    // Scan B M3 (2255 queue): builder, not eager children
    // — a store with thousands of profiles built every
    // row before the sheet could open.
    child: ListView.builder(
      shrinkWrap: true,
      itemCount: profiles.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return ListTile(title: Text(title));
        final p = profiles[i - 1];
        return ListTile(
          title: Text(p.displayName),
          subtitle: Text('${p.protocol.name} • ${p.address}'),
          onTap: () => Navigator.pop(sheetContext, p),
        );
      },
    ),
  ),
);

String _exitLine(XrayController xray) {
  final info = xray.exitInfo;
  if (info == null)
    return 'Exit IP: not proven yet — connect, then check here.';
  return 'Exit: ${info.line}';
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
      'Exit profile (You → WireGuard → this profile)',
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
    final wg = _wg;
    final exit = _profileExit;
    final awg = wg != null && !detourHopEligible(wg);
    return MapSettingsPanel(
      title: 'CHANGE EXIT COUNTRY / IP',
      children: [
        MapSettingRow(
          label: 'Exit through WARP',
          subtitle: wg == null
              ? 'Select a WireGuard profile first. You → WireGuard → WARP (exit).'
              : 'You → ${wg.displayName} → WARP (exit). '
                    'Applies to the next connection.',
          trailing: EmberToggle(
            value: _warpExit,
            onChanged: wg == null || awg ? null : _setWarp,
          ),
        ),
        MapSettingRow(
          label: 'WARP country',
          subtitle: 'Pick the exit country (same picker as the WARP page).',
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => WarpCountryPage(xray: xray),
            ),
          ),
        ),
        MapSettingRow(
          label: 'Exit through a profile',
          subtitle: exit != null
              ? 'You → ${wg?.displayName} → ${exit.displayName} (exit). '
                    'Tap to change; the exit profile becomes selected.'
              : 'Pick a proxy profile as the second exit; '
                    'WireGuard stays the entry hop.',
          trailing: const Icon(Icons.chevron_right),
          onTap: wg == null || awg ? null : _pickExit,
        ),
        if (exit != null)
          MapSettingRow(
            label: 'Remove profile exit',
            subtitle: 'Back to WireGuard alone.',
            trailing: const Icon(Icons.close),
            onTap: _clearProfileExit,
          ),
        MapSettingRow(
          label: _exitLine(xray),
          subtitle: awg
              ? 'This profile carries AmneziaWG parameters — '
                    'chaining needs plain WireGuard in this build, '
                    'so the exit options above are off for it.'
              : 'Shown only from a proven through-tunnel check, '
                    'never guessed from the picker. Mozilla/Lantern '
                    'cannot be a second exit yet (no local exit leg).',
          trailing: const SizedBox.shrink(),
          divider: false,
        ),
      ],
    );
  }
}
