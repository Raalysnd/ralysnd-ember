/// Build 2260 smart-features page: the recorded data and
/// one-tap actions behind the 15 default-OFF gates in the
/// Smart features panel (V2Ray page). Every section says
/// honestly when it has no data yet instead of pretending.
/// Build 2261 (B-M1): themed like the Info page
/// (EmberBackground + transparent AppBar) and fully
/// localized en+fa via arb keys; layout and controls are
/// the 2260 ones. Stored report sentences (guardian
/// reason, sub-heal report, passport alert) are journal
/// data written by the controller and stay as recorded.
library;

import 'dart:io';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../xray/detour.dart';
import '../../xray/smart_features_2260.dart';
import '../../xray/xray_controller.dart';
import '../../xray/xray_models.dart';
import 'ember_sync.dart' show sealBackup, unsealBackup;
import 'ember_theme.dart' show Ember, EmberBackground;
import 'map_widgets.dart' show OverlayGuard;
import 'qr_pages.dart' show showProfileQr;

/// Build 2261 (B-L1): top-level isolate entry points —
/// sealBackup/unsealBackup are pure (PBKDF2 120k rounds +
/// AES-GCM), so the vault runs them off the UI isolate
/// instead of freezing the page for the derivation.
String _sealVaultIsolate((String, String) args) => sealBackup(args.$1, args.$2);
String? _unsealVaultIsolate((String, String) args) =>
    unsealBackup(args.$1, args.$2);

class SmartFeaturesPage extends StatefulWidget {
  const SmartFeaturesPage({super.key, required this.xray});
  final XrayController xray;
  @override
  State<SmartFeaturesPage> createState() => _SmartFeaturesPageState();
}

class _SmartFeaturesPageState extends State<SmartFeaturesPage> {
  SmartStore? _store;
  String _status = '';
  String _passportAlert = '';

  /// Build 2261 (B-M2): the sealed vault text stays behind
  /// an explicit Show tap instead of landing in the status
  /// line (and every screenshot of it) by default.
  String _sealedText = '';
  bool _showSealed = false;

  /// Build 2262 (cheap Low): a vault export/import is in
  /// flight — both buttons disable and re-entry is refused,
  /// so a double tap cannot seal/import twice.
  bool _vaultBusy = false;

  /// Build 2262 (cheap Low): the initial store load failed
  /// — show an error with Retry instead of a spinner that
  /// never ends (the throw used to escape _load uncaught).
  bool _loadFailed = false;
  final _vaultPassword = TextEditingController();
  final _vaultConfirm = TextEditingController();
  final _vaultImport = TextEditingController();

  XraySettings get s => widget.xray.settings;
  SmartData? get d => _store?.data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _vaultPassword.dispose();
    _vaultConfirm.dispose();
    _vaultImport.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final store = await widget.xray.ensureSmartStore();
      // Show a pending passport alert once, then acknowledge it.
      _passportAlert = store.data.passportAlert;
      if (store.data.passportAlert.isNotEmpty) {
        store.data.passportAlert = '';
        store.markDirty();
      }
      if (mounted) {
        setState(() {
          _store = store;
          _loadFailed = false;
        });
      }
    } catch (_) {
      // Build 2262 (cheap Low): honest error + Retry (see
      // build) instead of an endless spinner.
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  /// Build 2262 (B-M2): action feedback where the tap
  /// happened. The status line at the top of the page is
  /// off-screen for most sections (vault, graveyard and
  /// passport sit far down the list), so every action
  /// result also shows as a SnackBar with the same
  /// localized string; the top line stays as the record.
  void _showStatus(String message) {
    if (!mounted) return;
    setState(() => _status = message);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveSettings() async {
    widget.xray.notifySettingsChanged();
    if (mounted) setState(() {});
    await widget.xray.save();
  }

  String _pingText(int ms) => ms < 0 ? '—' : '$ms ms';

  String _when(AppLocalizations l, int atMs) {
    if (atMs <= 0) return l.ember2260PageNever;
    final t = DateTime.fromMillisecondsSinceEpoch(atMs);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}';
  }

  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          // V-06 type scale: section titles sit on the
          // fontTitle step (15), like Ember.heading.
          style: const TextStyle(
            fontSize: Ember.fontTitle,
            fontWeight: FontWeight.w600,
            color: Ember.text,
          ),
        ),
        const SizedBox(height: 6),
        ...children,
      ],
    ),
  );

  Widget _empty(String text) => Text(text);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final data = d;
    // Build 2261 (B-M1): the Info page's themed shape —
    // transparent AppBar over EmberBackground — instead of
    // the plain off-theme scaffold 2260 shipped.
    // Build 2262 (B-M3): OverlayGuard like the settings and
    // logs pages — this page shows profile names, exit IPs
    // and the sealed vault text, so screenshots/recents are
    // blanked while it is visible.
    return OverlayGuard(
      child: Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Ember.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Ember.text,
        title: Text(l.ember2260PanelTitle, style: Ember.heading),
      ),
      body: EmberBackground(
        banded: true,
        child: data == null
            ? _loadFailed
                  // Build 2262 (cheap Low): load error with
                  // Retry, reusing the existing generic error
                  // + retry strings (en+fa already present).
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(l.emberSyncSomethingWentWrongTry),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () {
                              setState(() => _loadFailed = false);
                              _load();
                            },
                            child: Text(l.retry),
                          ),
                        ],
                      ),
                    )
                  : const Center(child: CircularProgressIndicator())
            : ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  MediaQuery.of(context).padding.top + kToolbarHeight + 14,
                  16,
                  16,
                ),
                children: [
                  if (!s.anySmart2260) Text(l.ember2260PageAllOff),
                  if (_status.isNotEmpty) ...[
                    SelectableText(_status),
                    const SizedBox(height: 12),
                  ],
                  _guardianSection(l, data),
                  _routeMapSection(l),
                  _timeMachineSection(l, data),
                  _dnaSection(l, data),
                  _batterySection(l, data),
                  _graveyardSection(l, data),
                  _callSafeGameSection(l, data),
                  _ispSection(l, data),
                  _stealthSection(l),
                  _passportSection(l, data),
                  _rescueQrSection(l),
                  _vaultSection(l),
                  _subHealSection(l, data),
                ],
              ),
      ),
      ),
    );
  }

  // Feature 3: prepared fallback + one-tap switch.
  Widget _guardianSection(AppLocalizations l, SmartData data) {
    final prepared = widget.xray.profiles
        .where((p) => p.id == data.guardianPreparedId)
        .firstOrNull;
    return _section(l.ember2260Guardian, [
      if (!s.smartSilentGuardian)
        _empty(l.ember2260PageOff)
      else if (prepared == null)
        _empty(l.ember2260PageGuardianWatching)
      else ...[
        Text(data.guardianReason),
        Text(
          l.ember2260PageGuardianPrepared(
            prepared.name,
            _pingText(prepared.delayMs),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () {
            widget.xray.select(prepared);
            _showStatus(l.ember2260PageGuardianSwitched(prepared.name));
          },
          child: Text(l.ember2260PageGuardianSwitch(prepared.name)),
        ),
      ],
    ]);
  }

  // Feature 5: route map from real session state. The
  // localized mirror of routeMapLines (same inputs, same
  // order) so the page speaks the chosen language.
  Widget _routeMapSection(AppLocalizations l) {
    final xray = widget.xray;
    final session = xray.sessionProfile;
    final byId = {for (final p in xray.profiles) p.id: p};
    final List<String> lines;
    if (!s.smartRouteMap) {
      lines = [l.ember2260PageOff];
    } else if (!xray.state.running) {
      lines = [l.ember2260PageRouteNoSession];
    } else {
      lines = [
        l.ember2260PageRouteConfig(
          session?.name ?? '—',
          session?.protocol.label ?? '—',
        ),
        l.ember2260PageRoutePath(
          session == null ? '—' : detourPathText(session, byId),
        ),
        l.ember2260PageRouteExitCountry(
          (session?.exitCountryCode ?? '').isEmpty
              ? l.ember2260PageRouteNotMeasured
              : session!.exitCountryCode,
        ),
        l.ember2260PageRouteExitIp(
          (session?.exitIp ?? '').isEmpty
              ? l.ember2260PageRouteNotMeasured
              : session!.exitIp,
        ),
        xray.state.verified
            ? l.ember2260PageRouteVerified
            : l.ember2260PageRouteNotVerified,
      ];
    }
    return _section(l.ember2260RouteMap, [
      for (final line in lines) Text(line),
    ]);
  }

  // Feature 1: best recorded hour per country.
  Widget _timeMachineSection(AppLocalizations l, SmartData data) {
    if (!s.smartExitTimeMachine) {
      return _section(l.ember2260TimeMachine, [_empty(l.ember2260PageOff)]);
    }
    final countries = data.hourBuckets.keys.toList()..sort();
    final rows = <Widget>[];
    for (final cc in countries) {
      final best = bestHourFor(data, cc);
      rows.add(
        Text(
          best == null
              ? l.ember2260PageTimeNoData(cc)
              : l.ember2260PageTimeBest(
                  cc,
                  '${best.hour}',
                  '${(best.bucket.successRate! * 100).round()}',
                  _pingText(best.bucket.meanPingMs ?? -1),
                  '${best.bucket.samples}',
                ),
        ),
      );
    }
    return _section(l.ember2260TimeMachine, [
      if (rows.isEmpty) _empty(l.ember2260PageTimeEmpty) else ...rows,
    ]);
  }

  String _weatherLabel(AppLocalizations l, String risk) => switch (risk) {
    'stable' => l.ember2260PageWeatherStable,
    'clearing' => l.ember2260PageWeatherClearing,
    'rain' => l.ember2260PageWeatherRain,
    'storm' => l.ember2260PageWeatherStorm,
    _ => l.ember2260PageWeatherUnknown,
  };

  // Features 2 + 11: DNA scores sorted, weather labels.
  Widget _dnaSection(AppLocalizations l, SmartData data) {
    if (!s.smartConfigDna && !s.smartConfigWeather) {
      return _section(l.ember2260PageDnaTitle, [_empty(l.ember2260PageOff)]);
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final scored = <({Profile p, double score})>[];
    for (final p in widget.xray.profiles) {
      final score = dnaScore(data.dna[p.id], nowMs: nowMs);
      if (score != null) scored.add((p: p, score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return _section(l.ember2260PageDnaTitle, [
      if (scored.isEmpty)
        _empty(l.ember2260PageDnaEmpty)
      else
        // Lazy rows (optimization): a 2 000-config store
        // must not build 2 000 rows to show the top.
        SizedBox(
          height: 320,
          child: ListView.builder(
            itemCount: scored.length,
            itemExtent: 32,
            itemBuilder: (context, i) {
              final e = scored[i];
              final dna = data.dna[e.p.id];
              final weather = s.smartConfigWeather
                  ? l.ember2260PageWeatherSuffix(
                      _weatherLabel(l, weatherRisk(dna)),
                    )
                  : '';
              return Text(
                '${l.ember2260PageDnaRow('${e.score.round()}', e.p.name, '${dna?.ok ?? 0}', '${dna?.fail ?? 0}', _pingText(dna?.meanPingMs ?? -1))}$weather',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              );
            },
          ),
        ),
    ]);
  }

  // Feature 4: battery per GB per engine.
  Widget _batterySection(AppLocalizations l, SmartData data) {
    if (!s.smartBatteryPerGb) {
      return _section(l.ember2260BatteryGb, [_empty(l.ember2260PageOff)]);
    }
    final rows = <Widget>[Text(l.ember2260PageBatteryNote)];
    final labels = data.batteryGb.keys.toList()..sort();
    for (final label in labels) {
      final agg = data.batteryGb[label]!;
      final perGb = agg.pctPerGb;
      rows.add(
        Text(
          perGb == null
              ? l.ember2260PageBatteryNoData(
                  label,
                  (agg.bytes / 1000000).toStringAsFixed(0),
                  agg.drainedPct.toStringAsFixed(0),
                )
              : l.ember2260PageBatteryPerGb(
                  label,
                  perGb.toStringAsFixed(1),
                  (agg.bytes / 1000000000).toStringAsFixed(2),
                  '${agg.windows}',
                ),
        ),
      );
    }
    if (labels.isEmpty) {
      rows.add(_empty(l.ember2260PageBatteryEmpty));
    }
    return _section(l.ember2260BatteryGb, rows);
  }

  // Feature 8: graveyard list + manual revive.
  Widget _graveyardSection(AppLocalizations l, SmartData data) {
    if (!s.smartGraveyard) {
      return _section(l.ember2260Graveyard, [_empty(l.ember2260PageOff)]);
    }
    final buried = widget.xray.profiles
        .where((p) => (data.dna[p.id]?.quarantinedAtMs ?? 0) > 0)
        .toList();
    // Build 2261 (B-L2): cap the rendered rows — a mass
    // burial must not build hundreds of rows in the page
    // list; the count of the rest is stated honestly.
    const cap = 30;
    final shown = buried.take(cap).toList();
    return _section(l.ember2260Graveyard, [
      Text(l.ember2260PageGraveyardNote('${s.smartGraveyardThreshold}')),
      if (buried.isEmpty)
        _empty(l.ember2260PageGraveyardEmpty)
      else ...[
        for (final p in shown)
          Row(
            children: [
              Expanded(
                child: Text(
                  l.ember2260PageGraveyardBuried(
                    p.name,
                    _when(l, data.dna[p.id]!.quarantinedAtMs),
                  ),
                ),
              ),
              TextButton(
                onPressed: () async {
                  data.dna[p.id]!.quarantinedAtMs = 0;
                  data.dna[p.id]!.failStreak = 0;
                  _store?.markDirty();
                  await widget.xray.restoreFromQuarantine(p.id);
                  _showStatus(l.ember2260PageRevived(p.name));
                },
                child: Text(l.ember2260PageRevive),
              ),
            ],
          ),
        if (buried.length > cap)
          _empty(l.ember2260PageGraveyardMore('${buried.length - cap}')),
      ],
    ]);
  }

  // Features 9 + 10 status.
  Widget _callSafeGameSection(AppLocalizations l, SmartData data) {
    final byId = {for (final p in widget.xray.profiles) p.id: p};
    return _section(l.ember2260PageCallSafeGameTitle, [
      Text(
        !s.smartCallSafe
            ? l.ember2260PageCallSafeOff
            : data.callSafeId.isEmpty
            ? l.ember2260PageCallSafeNoHistory
            : l.ember2260PageCallSafePick(
                byId[data.callSafeId]?.name ?? data.callSafeId,
                '${data.callSafeJitterMs}',
              ),
      ),
      Text(
        !s.smartGamePingLock
            ? l.ember2260PageGameLockOff
            : data.gameLockId.isEmpty
            ? l.ember2260PageGameLockConnect
            : l.ember2260PageGameLockLocked(
                byId[data.gameLockId]?.name ?? data.gameLockId,
                _pingText(data.gameLockPingMs),
                _when(l, data.gameLockAtMs),
              ),
      ),
    ]);
  }

  // Feature 7 status.
  Widget _ispSection(AppLocalizations l, SmartData data) {
    return _section(l.ember2260Isp, [
      Text(
        !s.smartIspMode
            ? l.ember2260PageOff
            : data.ispMemory.isEmpty
            ? l.ember2260PageIspEmpty
            : l.ember2260PageIspRemembered('${data.ispMemory.length}'),
      ),
    ]);
  }

  // Feature 12: stealth hours editor.
  Widget _stealthSection(AppLocalizations l) {
    if (!s.smartStealthSchedule) {
      return _section(l.ember2260Stealth, [_empty(l.ember2260PageOff)]);
    }
    return _section(l.ember2260Stealth, [
      Text(l.ember2260PageStealthNote),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var h = 0; h < 24; h++)
            FilterChip(
              label: Text('$h:00'),
              selected: s.smartStealthHours.contains(h),
              onSelected: (v) async {
                final hours = [...s.smartStealthHours];
                if (v) {
                  hours.add(h);
                } else {
                  hours.remove(h);
                }
                hours.sort();
                s.smartStealthHours = hours;
                await _saveSettings();
              },
            ),
        ],
      ),
    ]);
  }

  // Feature 13: passport log + clear.
  Widget _passportSection(AppLocalizations l, SmartData data) {
    if (!s.smartExitPassport) {
      return _section(l.ember2260Passport, [_empty(l.ember2260PageOff)]);
    }
    final entries = data.passport.reversed.take(30).toList();
    return _section(l.ember2260Passport, [
      if (_passportAlert.isNotEmpty)
        Text(
          '⚠ $_passportAlert',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      Text(l.ember2260PagePassportNote),
      if (entries.isEmpty)
        _empty(l.ember2260PagePassportEmpty)
      else
        for (final e in entries)
          Text('${_when(l, e.atMs)} · ${e.country} · ${e.profileName}'),
      if (entries.isNotEmpty)
        TextButton(
          onPressed: () {
            data.passport.clear();
            _store?.markDirty();
            _showStatus(l.ember2260PagePassportCleared);
          },
          child: Text(l.ember2260PageClearPassport),
        ),
    ]);
  }

  // Feature 6: rescue QR with credential warning.
  Widget _rescueQrSection(AppLocalizations l) {
    final selected = widget.xray.selected;
    return _section(l.ember2260RescueQr, [
      if (!s.smartRescueQr)
        _empty(l.ember2260PageOff)
      else if (selected == null)
        _empty(l.ember2260PageRescueNoConfig)
      else ...[
        Text(l.ember2260PageRescueSelected(selected.name)),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(l.ember2260RescueQr),
                content: Text(l.ember2260PageRescueDialogBody),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(l.cancel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(l.ember2260PageRescueShowQr),
                  ),
                ],
              ),
            );
            if (ok == true && mounted) {
              await showProfileQr(context, selected);
            }
          },
          child: Text(l.ember2260PageRescueShow),
        ),
      ],
    ]);
  }

  // Feature 14: offline vault export/import.
  Widget _vaultSection(AppLocalizations l) {
    if (!s.smartOfflineVault) {
      return _section(l.ember2260Vault, [_empty(l.ember2260PageOff)]);
    }
    return _section(l.ember2260Vault, [
      Text(l.ember2260PageVaultNote),
      const SizedBox(height: 8),
      TextField(
        controller: _vaultPassword,
        obscureText: true,
        decoration: InputDecoration(labelText: l.ember2260PageVaultPassword),
      ),
      const SizedBox(height: 8),
      // Build 2261 (B-M2): confirm field on export — a
      // typo'd password must not seal the only backup.
      TextField(
        controller: _vaultConfirm,
        obscureText: true,
        decoration: InputDecoration(labelText: l.ember2260PageVaultConfirm),
      ),
      const SizedBox(height: 8),
      // Build 2261 (B-L4): Wrap, not Row — the two buttons
      // overflow narrow screens / large font scales.
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          // Build 2262 (cheap Low): disabled while a vault
          // operation runs (see _vaultBusy).
          FilledButton(
            onPressed: _vaultBusy ? null : () => _vaultExport(l),
            child: Text(l.ember2260PageVaultExport),
          ),
          FilledButton(
            onPressed: _vaultBusy ? null : () => _vaultImportRun(l),
            child: Text(l.ember2260PageVaultImport),
          ),
          if (_sealedText.isNotEmpty)
            TextButton(
              onPressed: () => setState(() => _showSealed = !_showSealed),
              child: Text(
                _showSealed
                    ? l.ember2260PageVaultHideSealed
                    : l.ember2260PageVaultShowSealed,
              ),
            ),
        ],
      ),
      if (_sealedText.isNotEmpty && _showSealed) ...[
        const SizedBox(height: 8),
        SelectableText(_sealedText),
      ],
      const SizedBox(height: 8),
      TextField(
        controller: _vaultImport,
        maxLines: 3,
        decoration: InputDecoration(labelText: l.ember2260PageVaultPaste),
      ),
    ]);
  }

  Future<void> _vaultExport(AppLocalizations l) async {
    if (_vaultBusy) return;
    final password = _vaultPassword.text;
    // Build 2261 (B-M2): minimum length + confirm match.
    final problem = vaultExportPasswordProblem(password, _vaultConfirm.text);
    if (problem != null) {
      _showStatus(
        problem == 'too-short'
            ? l.ember2260PageVaultTooShort
            : l.ember2260PageVaultMismatch,
      );
      return;
    }
    // Build 2261 (B-L3): failures land in the status line,
    // never as an uncaught async error.
    // Build 2262 (cheap Low): busy guard for the whole
    // operation, released in finally on every path.
    setState(() => _vaultBusy = true);
    try {
      final backup = await widget.xray.exportBackup();
      if (backup == null) {
        _showStatus(l.ember2260PageVaultNothing);
        return;
      }
      final sealed = await compute(_sealVaultIsolate, (backup, password));
      final dir = await widget.xray.workDir();
      // Build 2261 (A-L7): a unique timestamped name — an
      // export never silently overwrites the previous vault.
      final t = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final stamp =
          '${t.year}${two(t.month)}${two(t.day)}-'
          '${two(t.hour)}${two(t.minute)}${two(t.second)}';
      var file = File(
        '${dir.path}${Platform.pathSeparator}ember-vault-$stamp.json',
      );
      var suffix = 1;
      while (await file.exists()) {
        file = File(
          '${dir.path}${Platform.pathSeparator}'
          'ember-vault-$stamp-${suffix++}.json',
        );
      }
      await file.writeAsString(sealed, flush: true);
      if (mounted) {
        setState(() {
          _sealedText = sealed;
          _showSealed = false;
        });
        _showStatus(
          l.ember2260PageVaultWritten(file.path, '${sealed.length}'),
        );
      }
    } catch (e) {
      _showStatus(l.ember2260PageVaultExportFailed('$e'));
    } finally {
      if (mounted) setState(() => _vaultBusy = false);
    }
  }

  Future<void> _vaultImportRun(AppLocalizations l) async {
    if (_vaultBusy) return;
    final password = _vaultPassword.text;
    final text = _vaultImport.text.trim();
    if (password.isEmpty || text.isEmpty) {
      _showStatus(l.ember2260PageVaultImportNeed);
      return;
    }
    // Build 2262 (cheap Low): busy guard, as in export.
    setState(() => _vaultBusy = true);
    try {
      final plain = await compute(_unsealVaultIsolate, (text, password));
      if (plain == null) {
        _showStatus(l.ember2260PageVaultOpenFailed);
        return;
      }
      final result = await widget.xray.importBackup(plain);
      _showStatus(
        result == null
            ? l.ember2260PageVaultRefused
            : l.ember2260PageVaultImported(
                '${result.profiles}',
                '${result.subscriptions}',
              ),
      );
    } catch (e) {
      _showStatus(l.ember2260PageVaultImportFailed('$e'));
    } finally {
      if (mounted) setState(() => _vaultBusy = false);
    }
  }

  // Feature 15 report.
  Widget _subHealSection(AppLocalizations l, SmartData data) {
    return _section(l.ember2260SubHeal, [
      Text(
        !s.smartSelfHealingSub
            ? l.ember2260PageOff
            : data.subHealReport.isEmpty
            ? l.ember2260PageSubHealEmpty
            : '${data.subHealReport} (${_when(l, data.subHealAtMs)})',
      ),
    ]);
  }
}
