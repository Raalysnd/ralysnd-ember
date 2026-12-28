/// Build 2249 (owner orders 2026-12-26): exit-chain panels
/// on their ENGINE pages, not in Settings.
///
/// - WireGuard page: change the exit country/IP — WG is
///   the entry hop, WARP (with its country picker) or a
///   proxy profile is the second exit. WARP rides the
///   existing chainOverlay exit leg; a profile exit rides
///   the existing detour machinery with the WG profile as
///   the hop (detourHopEligible). Default OFF.
/// - WARP page: Shadowsocks inside WARP — the SS profile
///   dials through the WARP underlay, so the exit IP is
///   the SS server's country; optional Iranian-sites-direct
///   routing. Default OFF. The plain WARP connect path is
///   untouched: this panel only arms the existing underlay
///   for the next V2Ray session.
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

/// Build 2250 (owner order): SS profiles for the
/// SS-inside-WARP selector, alive first sorted by ping
/// (delayMs ascending), then untested, then failed —
/// the owner asked for ping-bearing SS configs in the
/// list, so the working ones must be on top.
List<Profile> sortSsByPing(List<Profile> profiles) {
  int rank(Profile p) => p.delayMs >= 0 ? 0 : (p.delayFailed ? 2 : 1);
  final out = [...profiles];
  out.sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    if (r != 0) return r;
    if (a.delayMs >= 0 && b.delayMs >= 0) {
      return a.delayMs.compareTo(b.delayMs);
    }
    return a.displayName.compareTo(b.displayName);
  });
  return out;
}

/// Build 2250: the SS selector sheet — every SS profile
/// with its ping as the plain coloured number+ms (the
/// owner's unchanged ping style, pingColor bands),
/// Failed in red, untested marked, an "only alive"
/// filter, and a per-row ping button. Ping rides the
/// existing testDelay throwaway-core path: SS is not
/// WireGuard, and the existing sidecar-busy guard keeps
/// a live session's slot untouched, so pinging here
/// cannot steal a live WG/WARP session.
Future<Profile?> _pickSsProfile(BuildContext context, XrayController xray) =>
    showModalBottomSheet<Profile>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _SsPickerSheet(xray: xray),
    );

class _SsPickerSheet extends StatefulWidget {
  const _SsPickerSheet({required this.xray});
  final XrayController xray;
  @override
  State<_SsPickerSheet> createState() => _SsPickerSheetState();
}

class _SsPickerSheetState extends State<_SsPickerSheet> {
  bool _onlyAlive = false;
  final Set<String> _pinging = {};

  Future<void> _ping(Profile p) async {
    if (_pinging.contains(p.id)) return;
    setState(() => _pinging.add(p.id));
    try {
      await widget.xray.testDelay(p);
    } catch (_) {
      // testDelay records its own outcome on the profile;
      // the row re-renders with Failed/Unknown below.
    } finally {
      if (mounted) setState(() => _pinging.remove(p.id));
    }
  }

  Widget _pingText(Profile p) {
    if (_pinging.contains(p.id)) {
      return const SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(strokeWidth: 2, color: Ember.orange),
      );
    }
    if (p.delayMs >= 0) {
      // Plain coloured number + ms — style unchanged.
      return Semantics(
        label: 'ping ${p.delayMs} milliseconds, ${pingBandWord(p.delayMs)}',
        excludeSemantics: true,
        child: Text(
          '${p.delayMs} ms',
          style: TextStyle(color: pingColor(p.delayMs)),
        ),
      );
    }
    if (p.delayFailed) {
      return const Text('Failed', style: TextStyle(color: Ember.red));
    }
    return const Text('No ping', style: TextStyle(color: Ember.faint));
  }

  @override
  Widget build(BuildContext context) {
    var profiles = sortSsByPing(
      widget.xray.profiles
          .where((p) => p.protocol == Protocol.shadowsocks)
          .toList(),
    );
    if (_onlyAlive) {
      profiles = profiles.where((p) => p.delayMs >= 0).toList();
    }
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Shadowsocks profile (exit = its country)'),
              subtitle: Text('Alive first, sorted by ping.'),
            ),
            SwitchListTile(
              title: const Text('Only alive (has ping)'),
              value: _onlyAlive,
              onChanged: (v) => setState(() => _onlyAlive = v),
            ),
            if (profiles.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No Shadowsocks profile with a ping yet — '
                  'turn the filter off and ping one.',
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: profiles.length,
                  itemBuilder: (context, i) {
                    final p = profiles[i];
                    return ListTile(
                      title: Text(
                        p.displayName,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${p.protocol.name} \u2022 ${p.address}',
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _pingText(p),
                          Semantics(
                            button: true,
                            label: 'Ping ${p.displayName}',
                            onTap: _pinging.contains(p.id)
                                ? null
                                : () => _ping(p),
                            excludeSemantics: true,
                            child: IconButton(
                              icon: const Icon(Icons.speed_rounded),
                              tooltip: 'Ping ${p.displayName}',
                              onPressed: _pinging.contains(p.id)
                                  ? null
                                  : () => _ping(p),
                            ),
                          ),
                        ],
                      ),
                      onTap: () => Navigator.pop(context, p),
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

/// Shadowsocks-inside-WARP card (WARP page).
class WarpSsChainPanel extends StatefulWidget {
  const WarpSsChainPanel({super.key, required this.xray});
  final XrayController xray;
  @override
  State<WarpSsChainPanel> createState() => _WarpSsChainPanelState();
}

class _WarpSsChainPanelState extends State<WarpSsChainPanel> {
  XrayController get xray => widget.xray;

  bool get _on => xray.settings.underlay == 'warp';
  bool get _iranDirect =>
      xray.settings.routingPreset == RoutingPreset.bypassIran;

  Profile? get _ss {
    final s = xray.selected;
    return s != null && s.protocol == Protocol.shadowsocks ? s : null;
  }

  bool? _onOptimistic;
  Future<void> _setOn(bool on) async {
    // Build 2256: flip in the tap frame; save after.
    setState(() => _onOptimistic = on);
    try {
      await xray.setUnderlay(on ? 'warp' : 'none');
    } finally {
      if (mounted) setState(() => _onOptimistic = null);
    }
  }

  Future<void> _pickSs() async {
    // Build 2250: ping-sorted SS selector (alive first).
    final picked = await _pickSsProfile(context, xray);
    if (picked == null) return;
    xray.select(picked);
    await xray.save();
    xray.notifySettingsChanged();
    if (mounted) setState(() {});
  }

  Future<void> _setIranDirect(bool on) async {
    xray.settings.routingPreset = on
        ? RoutingPreset.bypassIran
        : RoutingPreset.global;
    if (mounted) setState(() {});
    xray.notifySettingsChanged();
    await xray.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ss = _ss;
    return MapSettingsPanel(
      title: 'SHADOWSOCKS INSIDE WARP',
      children: [
        MapSettingRow(
          label: 'SS inside WARP',
          subtitle:
              'You → WARP → Shadowsocks (exit IP = SS country). '
              'While this is on, the WARP connect runs this '
              'chain and proves the SS exit — a WARP-country '
              'exit disconnects with an error.',
          trailing: EmberToggle(value: _onOptimistic ?? _on, onChanged: _setOn),
        ),
        MapSettingRow(
          label: 'Shadowsocks profile',
          subtitle: ss?.displayName ?? 'None selected — tap to pick.',
          trailing: const Icon(Icons.chevron_right),
          onTap: _pickSs,
        ),
        MapSettingRow(
          label: 'WARP country',
          subtitle: 'Entry country for the WARP hop.',
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => WarpCountryPage(xray: xray),
            ),
          ),
        ),
        MapSettingRow(
          label: 'Iranian sites direct',
          subtitle: 'Iranian domains/IPs bypass the chain.',
          trailing: EmberToggle(value: _iranDirect, onChanged: _setIranDirect),
        ),
        // Build 2251 (owner verdict: exit was always the
        // WARP country): the plain WARP connect above is
        // WARP-only, so this card carries its own connect
        // — SS selected + WARP underlay + V2Ray session,
        // the only shape whose exit is the SS server.
        MapSettingRow(
          // Build 2254: chain connected state lives here
          // on the WARP page; the row disconnects both
          // legs (Xray + Aether entry).
          label: xray.ssInWarpSession
              ? 'SS inside WARP — connected'
              : xray.ssInWarpConnecting
              ? 'SS inside WARP — connecting…'
              : 'Connect SS inside WARP',
          subtitle: xray.ssInWarpSession
              ? 'You → WARP → ${ss?.displayName ?? 'Shadowsocks'} '
                    '(exit). Tap to disconnect both legs.'
              : ss == null
              ? 'Pick a Shadowsocks profile first.'
              : 'You → WARP → ${ss.displayName} (exit). '
                    'Entry is this WARP engine itself.',
          trailing: Icon(
            xray.ssInWarpSession
                ? Icons.stop_rounded
                : Icons.play_arrow_rounded,
          ),
          onTap: xray.ssInWarpSession
              ? () async {
                  await xray.disconnect();
                  if (mounted) setState(() {});
                }
              : ss == null || xray.connecting
              ? null
              : () async {
                  // Build 2252: the proof-gated chain
                  // connect — a WARP-country exit now
                  // disconnects with this error instead
                  // of standing as connected.
                  try {
                    await xray.connectSsInWarp();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              e is StateError ? e.message : '$e',
                            ),
                          ),
                        );
                    }
                  }
                  if (mounted) setState(() {});
                },
        ),
        MapSettingRow(
          label: xray.ssChainExitWarning.isNotEmpty
              ? xray.ssChainExitWarning
              : _exitLine(xray),
          subtitle:
              'The exit shown is the proven one; an exit in '
              'the WARP country is flagged, never claimed '
              'as the Shadowsocks exit.',
          trailing: const SizedBox.shrink(),
          divider: false,
        ),
      ],
    );
  }
}
