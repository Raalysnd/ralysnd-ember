/// Build 2260 smart-features page: the recorded data and
/// one-tap actions behind the 15 default-OFF gates in the
/// Smart features panel (V2Ray page). Plain scaffold over
/// the real controller seams, following the 2247 pages'
/// shape; every section says honestly when it has no data
/// yet instead of pretending.
library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../../xray/detour.dart';
import '../../xray/smart_features_2260.dart';
import '../../xray/xray_controller.dart';
import '../../xray/xray_models.dart';
import 'ember_sync.dart' show sealBackup, unsealBackup;
import 'ember_theme.dart' show Ember;
import 'qr_pages.dart' show showProfileQr;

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
  final _vaultPassword = TextEditingController();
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
    _vaultImport.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final store = await widget.xray.ensureSmartStore();
    // Show a pending passport alert once, then acknowledge it.
    _passportAlert = store.data.passportAlert;
    if (store.data.passportAlert.isNotEmpty) {
      store.data.passportAlert = '';
      store.markDirty();
    }
    if (mounted) setState(() => _store = store);
  }

  Future<void> _saveSettings() async {
    widget.xray.notifySettingsChanged();
    if (mounted) setState(() {});
    await widget.xray.save();
  }

  String _pingText(int ms) => ms < 0 ? '—' : '$ms ms';

  String _when(int atMs) {
    if (atMs <= 0) return 'never';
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
    final data = d;
    return Scaffold(
      appBar: AppBar(title: const Text('Smart features (2260)')),
      body: data == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (!s.anySmart2260)
                  const Text(
                    'All smart features are OFF — turn them on in '
                    'the Smart features panel on the V2Ray page. '
                    'Nothing is recorded while they are off.',
                  ),
                if (_status.isNotEmpty) ...[
                  SelectableText(_status),
                  const SizedBox(height: 12),
                ],
                _guardianSection(data),
                _routeMapSection(),
                _timeMachineSection(data),
                _dnaSection(data),
                _batterySection(data),
                _graveyardSection(data),
                _callSafeGameSection(data),
                _ispSection(data),
                _stealthSection(),
                _passportSection(data),
                _rescueQrSection(),
                _vaultSection(),
                _subHealSection(data),
              ],
            ),
    );
  }

  // Feature 3: prepared fallback + one-tap switch.
  Widget _guardianSection(SmartData data) {
    final prepared = widget.xray.profiles
        .where((p) => p.id == data.guardianPreparedId)
        .firstOrNull;
    return _section('Silent guardian', [
      if (!s.smartSilentGuardian)
        _empty('Off.')
      else if (prepared == null)
        _empty(
          'Watching. No fallback prepared — one is prepared '
          'automatically when the session proof degrades.',
        )
      else ...[
        Text(data.guardianReason),
        Text(
          'Prepared fallback: ${prepared.name} '
          '(${_pingText(prepared.delayMs)})',
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () {
            widget.xray.select(prepared);
            setState(
              () => _status =
                  'Switched selection to ${prepared.name}. '
                  'Connect when ready.',
            );
          },
          child: Text('Switch to ${prepared.name}'),
        ),
      ],
    ]);
  }

  // Feature 5: route map from real session state.
  Widget _routeMapSection() {
    final xray = widget.xray;
    final session = xray.sessionProfile;
    final byId = {for (final p in xray.profiles) p.id: p};
    final lines = !s.smartRouteMap
        ? const ['Off.']
        : routeMapLines(
            running: xray.state.running,
            verified: xray.state.verified,
            profileName: session?.name ?? '—',
            protocolLabel: session?.protocol.label ?? '—',
            exitCountry: session?.exitCountryCode ?? '',
            exitIp: session?.exitIp ?? '',
            chainText: session == null ? '—' : detourPathText(session, byId),
          );
    return _section('Route map', [for (final l in lines) Text(l)]);
  }

  // Feature 1: best recorded hour per country.
  Widget _timeMachineSection(SmartData data) {
    if (!s.smartExitTimeMachine) {
      return _section('Exit time machine', [_empty('Off.')]);
    }
    final countries = data.hourBuckets.keys.toList()..sort();
    final rows = <Widget>[];
    for (final cc in countries) {
      final best = bestHourFor(data, cc);
      rows.add(
        Text(
          best == null
              ? '$cc: not enough data yet'
              : '$cc: best hour ${best.hour}:00 '
                    '(${(best.bucket.successRate! * 100).round()}% success, '
                    'mean ${_pingText(best.bucket.meanPingMs ?? -1)}, '
                    '${best.bucket.samples} samples)',
        ),
      );
    }
    return _section('Exit time machine', [
      if (rows.isEmpty)
        _empty(
          'No exit data recorded yet — test configs or '
          'connect, and hours fill in from real outcomes.',
        )
      else
        ...rows,
    ]);
  }

  // Features 2 + 11: DNA scores sorted, weather labels.
  Widget _dnaSection(SmartData data) {
    if (!s.smartConfigDna && !s.smartConfigWeather) {
      return _section('Config DNA & weather', [_empty('Off.')]);
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final scored = <({Profile p, double score})>[];
    for (final p in widget.xray.profiles) {
      final score = dnaScore(data.dna[p.id], nowMs: nowMs);
      if (score != null) scored.add((p: p, score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return _section('Config DNA & weather', [
      if (scored.isEmpty)
        _empty(
          'No history yet — ping tests and connects build '
          'each config\'s DNA.',
        )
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
                  ? ' · weather: ${weatherRisk(dna)}'
                  : '';
              return Text(
                '${e.score.round()} · ${e.p.name} '
                '(${dna?.ok ?? 0} ok / ${dna?.fail ?? 0} fail, '
                'mean ${_pingText(dna?.meanPingMs ?? -1)})$weather',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              );
            },
          ),
        ),
    ]);
  }

  // Feature 4: battery per GB per engine.
  Widget _batterySection(SmartData data) {
    if (!s.smartBatteryPerGb) {
      return _section('Battery per GB', [_empty('Off.')]);
    }
    final rows = <Widget>[
      const Text(
        'Whole-device battery estimate while each engine '
        'was the live session — shared with everything else '
        'the phone was doing.',
      ),
    ];
    final labels = data.batteryGb.keys.toList()..sort();
    for (final label in labels) {
      final agg = data.batteryGb[label]!;
      final perGb = agg.pctPerGb;
      rows.add(
        Text(
          perGb == null
              ? '$label: not enough data yet '
                    '(${(agg.bytes / 1000000).toStringAsFixed(0)} MB '
                    'measured, ${agg.drainedPct.toStringAsFixed(0)}% drain)'
              : '$label: ${perGb.toStringAsFixed(1)}% per GB '
                    '(${(agg.bytes / 1000000000).toStringAsFixed(2)} GB, '
                    '${agg.windows} windows)',
        ),
      );
    }
    if (labels.isEmpty) {
      rows.add(
        _empty('No measured windows yet — stay connected and it fills in.'),
      );
    }
    return _section('Battery per GB', rows);
  }

  // Feature 8: graveyard list + manual revive.
  Widget _graveyardSection(SmartData data) {
    if (!s.smartGraveyard) {
      return _section('Dead-server graveyard', [_empty('Off.')]);
    }
    final buried = widget.xray.profiles
        .where((p) => (data.dna[p.id]?.quarantinedAtMs ?? 0) > 0)
        .toList();
    return _section('Dead-server graveyard', [
      Text(
        'Quarantine after ${s.smartGraveyardThreshold} failed '
        'tests in a row; rechecked every 6 hours, revived '
        'on success. Quarantined configs are excluded from '
        'auto-selection.',
      ),
      if (buried.isEmpty)
        _empty('Nobody is buried right now.')
      else
        for (final p in buried)
          Row(
            children: [
              Expanded(
                child: Text(
                  '${p.name} — buried ${_when(data.dna[p.id]!.quarantinedAtMs)}',
                ),
              ),
              TextButton(
                onPressed: () async {
                  data.dna[p.id]!.quarantinedAtMs = 0;
                  data.dna[p.id]!.failStreak = 0;
                  _store?.markDirty();
                  await widget.xray.restoreFromQuarantine(p.id);
                  if (mounted) {
                    setState(() => _status = '${p.name} revived by hand.');
                  }
                },
                child: const Text('Revive'),
              ),
            ],
          ),
    ]);
  }

  // Features 9 + 10 status.
  Widget _callSafeGameSection(SmartData data) {
    final byId = {for (final p in widget.xray.profiles) p.id: p};
    return _section('Call-safe & game ping lock', [
      Text(
        !s.smartCallSafe
            ? 'Call-safe: off.'
            : data.callSafeId.isEmpty
            ? 'Call-safe: no config has enough ping history '
                  'to measure jitter yet (needs 3+ successful tests).'
            : 'Call-safe pick: ${byId[data.callSafeId]?.name ?? data.callSafeId} '
                  '(jitter ${data.callSafeJitterMs} ms). Scope: this '
                  'selects the steadiest measured config while idle; '
                  'it does not route call traffic separately.',
      ),
      Text(
        !s.smartGamePingLock
            ? 'Game ping lock: off.'
            : data.gameLockId.isEmpty
            ? 'Game ping lock: connect and prove traffic to lock.'
            : 'Game ping lock: ${byId[data.gameLockId]?.name ?? data.gameLockId} '
                  'locked at ${_pingText(data.gameLockPingMs)} '
                  '(${_when(data.gameLockAtMs)}). Re-evaluates only '
                  'on degradation beyond 1.5× + 50 ms.',
      ),
    ]);
  }

  // Feature 7 status.
  Widget _ispSection(SmartData data) {
    return _section('ISP mode', [
      Text(
        !s.smartIspMode
            ? 'Off.'
            : data.ispMemory.isEmpty
            ? 'No network remembered yet — a proven session '
                  'on a network remembers its config for that network.'
            : '${data.ispMemory.length} network(s) remembered. '
                  'Returning to a known network re-selects its '
                  'proven config while idle (a hand-picked config '
                  'is never overridden).',
      ),
    ]);
  }

  // Feature 12: stealth hours editor.
  Widget _stealthSection() {
    if (!s.smartStealthSchedule) {
      return _section('Stealth schedule', [_empty('Off.')]);
    }
    return _section('Stealth schedule', [
      const Text(
        'At each chosen hour, while idle, the selection '
        'rotates to a config of a different protocol. '
        'A live session is never switched.',
      ),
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
  Widget _passportSection(SmartData data) {
    if (!s.smartExitPassport) {
      return _section('Exit passport', [_empty('Off.')]);
    }
    final entries = data.passport.reversed.take(30).toList();
    return _section('Exit passport', [
      if (_passportAlert.isNotEmpty)
        Text(
          '⚠ $_passportAlert',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      const Text(
        'Local only: exit country + time + config name. '
        'The exit IP and destinations are never stored.',
      ),
      if (entries.isEmpty)
        _empty('No exit changes recorded yet.')
      else
        for (final e in entries)
          Text('${_when(e.atMs)} · ${e.country} · ${e.profileName}'),
      if (entries.isNotEmpty)
        TextButton(
          onPressed: () {
            data.passport.clear();
            _store?.markDirty();
            setState(() => _status = 'Passport cleared.');
          },
          child: const Text('Clear passport'),
        ),
    ]);
  }

  // Feature 6: rescue QR with credential warning.
  Widget _rescueQrSection() {
    final selected = widget.xray.selected;
    return _section('Rescue QR', [
      if (!s.smartRescueQr)
        _empty('Off.')
      else if (selected == null)
        _empty('No config selected.')
      else ...[
        Text('Selected: ${selected.name}'),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Rescue QR'),
                content: const Text(
                  'This QR contains the config\'s credentials. '
                  'Anyone who scans it can use the config. '
                  'Show it only to your other phone.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Show QR'),
                  ),
                ],
              ),
            );
            if (ok == true && mounted) {
              await showProfileQr(context, selected);
            }
          },
          child: const Text('Show rescue QR'),
        ),
      ],
    ]);
  }

  // Feature 14: offline vault export/import.
  Widget _vaultSection() {
    if (!s.smartOfflineVault) {
      return _section('Offline vault', [_empty('Off.')]);
    }
    return _section('Offline vault', [
      const Text(
        'Encrypted backup of configs + settings '
        '(AES-256-GCM, password-based — the same seal as '
        'device sync). Export writes a file in the app '
        'folder and shows its path; import reads a pasted '
        'vault text. Works fully offline.',
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _vaultPassword,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'Vault password'),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          FilledButton(
            onPressed: _vaultExport,
            child: const Text('Export vault file'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: _vaultImportRun,
            child: const Text('Import pasted vault'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _vaultImport,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'Paste vault text to import',
        ),
      ),
    ]);
  }

  Future<void> _vaultExport() async {
    final password = _vaultPassword.text;
    if (password.isEmpty) {
      setState(() => _status = 'Type a vault password first.');
      return;
    }
    final backup = await widget.xray.exportBackup();
    if (backup == null) {
      setState(() => _status = 'Nothing to export yet.');
      return;
    }
    final sealed = sealBackup(backup, password);
    final dir = await widget.xray.workDir();
    final file = File(
      '${dir.path}${Platform.pathSeparator}ember-vault-2260.json',
    );
    await file.writeAsString(sealed, flush: true);
    if (mounted) {
      setState(
        () => _status =
            'Vault written to ${file.path} '
            '(${sealed.length} bytes). Keep the password safe — '
            'without it the file cannot be opened. '
            'Copyable vault text:\n$sealed',
      );
    }
  }

  Future<void> _vaultImportRun() async {
    final password = _vaultPassword.text;
    final text = _vaultImport.text.trim();
    if (password.isEmpty || text.isEmpty) {
      setState(() => _status = 'Type the password and paste the vault text.');
      return;
    }
    final plain = unsealBackup(text, password);
    if (plain == null) {
      setState(
        () => _status = 'Could not open the vault — wrong password or damaged text. Nothing changed.',
      );
      return;
    }
    final result = await widget.xray.importBackup(plain);
    if (mounted) {
      setState(
        () => _status = result == null
            ? 'Vault opened but the backup was refused. Nothing changed.'
            : 'Vault imported: ${result.profiles} configs, '
                  '${result.subscriptions} subscriptions.',
      );
    }
  }

  // Feature 15 report.
  Widget _subHealSection(SmartData data) {
    return _section('Self-healing subscription', [
      Text(
        !s.smartSelfHealingSub
            ? 'Off.'
            : data.subHealReport.isEmpty
            ? 'No healed refresh yet. On failure the refresh '
                  'retries via the mirror address, then through '
                  'the running tunnel.'
            : '${data.subHealReport} (${_when(data.subHealAtMs)})',
      ),
    ]);
  }
}
