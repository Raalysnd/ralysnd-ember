/// Build 2247 pages: blind relay setup (#2), evasion
/// discovery agent (#5), BYOK AI assistant (#4). Plain
/// scaffolds over the real controller seams; every gate
/// is default OFF and each page says so when its gate is
/// off instead of pretending to work.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../assistant/byok_assistant.dart';
import '../../core/android_core.dart';
import '../../l10n/app_localizations.dart';
import '../../net/probe.dart' as probe;
import '../../xray/detour.dart';
import '../../xray/dpi_lab.dart';
import '../../xray/features_2247.dart';
import '../../xray/xray_controller.dart';
import '../../xray/xray_models.dart';

// ------------------------------------------------------------------
// #2 Blind relay setup
// ------------------------------------------------------------------

class BlindRelayPage extends StatefulWidget {
  const BlindRelayPage({super.key, required this.xray});
  final XrayController xray;
  @override
  State<BlindRelayPage> createState() => _BlindRelayPageState();
}

class _BlindRelayPageState extends State<BlindRelayPage> {
  String _status = '';

  XraySettings get s => widget.xray.settings;

  Future<void> _save() async {
    // Build 2248: notify BEFORE the whole-store write so the
    // tapped control rebuilds in the tap frame, not after
    // vault+encode+fsync. The value is already mutated.
    widget.xray.notifySettingsChanged();
    // Build 2248: this page has no settings listener, so
    // repaint in the tap frame, not after the store write.
    if (mounted) setState(() {});
    await widget.xray.save();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final inner = widget.xray.selected;
    final byId = {for (final p in widget.xray.profiles) p.id: p};
    return Scaffold(
      appBar: AppBar(title: Text(l.ember2247BlindOpen)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(blindRelayLimits),
          const SizedBox(height: 12),
          if (!s.blindRelayEnabled)
            const Text(
              'Blind relay is OFF — turn it on in Settings '
              '(New features 2247) first.',
            ),
          Text(
            inner == null
                ? 'No config selected.'
                : 'Foreign config: ${inner.name} '
                      '(${inner.protocol.label})',
          ),
          if (inner != null) Text('Path: ${detourPathText(inner, byId)}'),
          const SizedBox(height: 12),
          const Text(
            'Relay pool (in-country configs, in order). '
            'Tick the relays; the first ticked relay is '
            'applied to the selected config.',
          ),
          for (final p in widget.xray.profiles)
            if (inner == null || p.id != inner.id)
              CheckboxListTile(
                title: Text(p.name),
                subtitle: Text(
                  blindLegRefusal(p, inner: false) ??
                      '${p.protocol.label} · encrypted leg OK',
                ),
                value: s.blindRelayProfileIds.contains(p.id),
                onChanged: blindLegRefusal(p, inner: false) != null
                    ? null
                    : (v) async {
                        if (v == true) {
                          s.blindRelayProfileIds = [
                            ...s.blindRelayProfileIds,
                            p.id,
                          ];
                        } else {
                          s.blindRelayProfileIds = [
                            for (final id in s.blindRelayProfileIds)
                              if (id != p.id) id,
                          ];
                        }
                        await _save();
                      },
              ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: inner == null || s.blindRelayProfileIds.isEmpty
                ? null
                : () async {
                    final relayId = s.blindRelayProfileIds.first;
                    final relay = byId[relayId];
                    if (relay == null) return;
                    final problem = blindRelayRefusal(inner, [relay]);
                    if (problem != null) {
                      setState(() => _status = problem);
                      return;
                    }
                    inner.detourProfileId = relayId;
                    await _save();
                    setState(
                      () => _status =
                          'Blind relay applied: ${detourPathText(inner, byId)}. '
                          'The relay carries only the foreign '
                          'config\'s ciphertext.',
                    );
                  },
            child: const Text('Apply first relay to selected config'),
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 12),
            SelectableText(_status),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------
// #5 Evasion discovery agent
// ------------------------------------------------------------------

class EvasionAgentPage extends StatefulWidget {
  const EvasionAgentPage({super.key, required this.xray});
  final XrayController xray;
  @override
  State<EvasionAgentPage> createState() => _EvasionAgentPageState();
}

class _EvasionAgentPageState extends State<EvasionAgentPage> {
  final List<String> _log = [];
  bool _running = false;
  bool _stop = false;
  DpiLabResult? _winner;

  void _say(String line) {
    if (mounted) setState(() => _log.add(line));
  }

  /// UDP/443 reachability: one datagram, any answer (or
  /// an ICMP-driven socket error) counts as answered; a
  /// timeout is inconclusive, never "blocked".
  Future<bool?> _udp443(String address) async {
    final ip = await probe.resolveFirstIp(address);
    if (ip == null) return null;
    RawDatagramSocket? sock;
    try {
      sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      // 1200 bytes: a QUIC Initial's minimum size. This is
      // reachability only — no QUIC handshake is claimed.
      sock.send(Uint8List(1200), InternetAddress(ip), 443);
      await for (final event in sock.timeout(const Duration(seconds: 3))) {
        if (event == RawSocketEvent.read) {
          if (sock.receive() != null) return true;
        }
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      sock?.close();
    }
  }

  Future<bool?> _http(String address) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await client
          .getUrl(Uri.http(address, '/'))
          .timeout(const Duration(seconds: 5));
      final resp = await req.close().timeout(const Duration(seconds: 5));
      await resp.drain<void>().timeout(const Duration(seconds: 5));
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _run() async {
    final xray = widget.xray;
    final p = xray.selected;
    if (p == null) {
      _say('No config selected.');
      return;
    }
    if (!xray.settings.evasionAgentEnabled) {
      _say('The agent is OFF — turn it on in Settings first.');
      return;
    }
    if (!dpiLabEligible(p)) {
      _say(
        '${p.name} cannot be graded by the DPI Lab '
        '(sidecar/UDP/gateway profile) — pick a TCP '
        'Xray-core config.',
      );
      return;
    }
    setState(() {
      _running = true;
      _stop = false;
      _winner = null;
      _log.clear();
    });
    try {
      _say('Probing the filter around ${p.name} (bounded)…');
      final dnsIp = await probe.resolveFirstIp(p.address);
      final tcp = await probe.tcpProbe(p.address, p.port);
      final tls = await probe.tlsProbe(
        p.address,
        p.sni.isEmpty ? p.address : p.sni,
      );
      final http = await _http(p.address);
      final udp = await _udp443(p.address);
      final report = FilterProbeReport(
        dns: dnsIp != null,
        tcp: tcp.ok,
        tls: tls.ok,
        http: http,
        udp443: udp,
      );
      for (final line in report.lines) {
        _say(line);
      }
      final plan = evasionAgentPlan(p, report);
      _say(
        'Testing ${plan.length} strategies in adaptive '
        'order, stopping at the first confirmed win…',
      );
      for (final id in plan) {
        if (_stop) {
          _say('Stopped by you.');
          return;
        }
        final candidate = dpiLabCandidateById(id);
        _say('Trying ${candidate?.label ?? id}…');
        final results = await xray.runDpiLab(
          p,
          soloCandidateId: id,
          viaEvasionAgent: true,
          isCancelled: () => _stop,
        );
        if (results.isEmpty) {
          // Build 2263: Concord no longer blocks the Lab
          // (suppressed for the run); name the real
          // refusal the controller recorded.
          _say(
            xray.dpiLabLastRefusal.isNotEmpty
                ? xray.dpiLabLastRefusal
                : 'The Lab run did not start.',
          );
          return;
        }
        final result = results.first;
        _say('${candidate?.label ?? id}: ${result.verdict.name}');
        if (result.verdict == DpiLabVerdict.works) {
          setState(() => _winner = result);
          _say(
            'Confirmed: ${result.candidate.label} carries '
            'traffic on this network.',
          );
          return;
        }
      }
      _say('No tested strategy carried traffic on this network.');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = widget.xray.selected;
    return Scaffold(
      appBar: AppBar(title: Text(l.ember2247EvasionOpen)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(evasionAgentLimits),
          const SizedBox(height: 12),
          Text(
            p == null ? 'No config selected.' : 'Selected config: ${p.name}',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _running ? null : _run,
                child: const Text('Start discovery'),
              ),
              OutlinedButton(
                onPressed: _running ? () => setState(() => _stop = true) : null,
                child: const Text('Stop'),
              ),
              if (_winner != null && p != null)
                FilledButton(
                  onPressed: () async {
                    await widget.xray.rememberDpiLabWin(p, _winner!);
                    _say(
                      'Remembered ${_winner!.candidate.label} '
                      'for this network.',
                    );
                    setState(() => _winner = null);
                  },
                  child: const Text('Remember winner'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final line in _log) SelectableText(line),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------
// #4 BYOK AI assistant
// ------------------------------------------------------------------

class ByokAssistantPage extends StatefulWidget {
  const ByokAssistantPage({super.key, required this.xray});
  final XrayController xray;
  @override
  State<ByokAssistantPage> createState() => _ByokAssistantPageState();
}

class _ChatEntry {
  _ChatEntry(this.role, this.text, [this.actions = const []]);
  final String role;
  final String text;
  final List<ByokAction> actions;
  final Set<int> applied = {};
  final Set<int> dismissed = {};
}

class _ByokAssistantPageState extends State<ByokAssistantPage> {
  final _keyField = TextEditingController();
  final _modelField = TextEditingController();
  final _baseField = TextEditingController();
  final _messageField = TextEditingController();
  final List<_ChatEntry> _chat = [];
  final ByokUndoStack _undo = ByokUndoStack();
  bool _busy = false;
  bool _hasKey = false;
  String _status = '';

  XraySettings get s => widget.xray.settings;

  @override
  void initState() {
    super.initState();
    _modelField.text = s.byokModel;
    _baseField.text = s.byokBaseUrl;
    unawaited(
      SecretStore.load(byokVaultKey).then((v) {
        if (mounted) setState(() => _hasKey = v != null && v.isNotEmpty);
      }),
    );
  }

  @override
  void dispose() {
    _keyField.dispose();
    _modelField.dispose();
    _baseField.dispose();
    _messageField.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    s.byokModel = _modelField.text.trim();
    s.byokBaseUrl = _baseField.text.trim();
    // Build 2248: notify BEFORE the whole-store write so the
    // tapped control rebuilds in the tap frame, not after
    // vault+encode+fsync. The value is already mutated.
    widget.xray.notifySettingsChanged();
    await widget.xray.save();
  }

  Future<void> _send() async {
    final message = _messageField.text.trim();
    if (message.isEmpty || _busy) return;
    if (!s.byokAssistantEnabled) {
      setState(
        () =>
            _status = 'The AI assistant is OFF — turn it on in Settings first.',
      );
      return;
    }
    if (!byokBaseUrlValid(_baseField.text.trim())) {
      setState(() => _status = 'Base URL must be https (or empty).');
      return;
    }
    final apiKey = await SecretStore.load(byokVaultKey);
    if (apiKey == null || apiKey.isEmpty) {
      setState(() => _status = 'Save your API key first (vault only).');
      return;
    }
    await _saveSettings();
    setState(() {
      _busy = true;
      _status = '';
      _chat.add(_ChatEntry('user', message));
      _messageField.clear();
    });
    try {
      // Scrubbed context: allowlisted settings + journal
      // tail + config names/protocols (never credentials).
      final context = StringBuffer()
        ..writeln('Settings: ${jsonEncode(byokSettingsContext(s.toJson()))}')
        ..writeln(
          'Configs: ${[for (final p in widget.xray.profiles) '${p.name} (${p.protocol.label})'
                '${widget.xray.selected?.id == p.id ? ' [selected]' : ''}'].join(', ')}',
        )
        ..writeln('Journal (recent):');
      final entries = widget.xray.diagnostics.entries;
      for (final e in entries.skip(
        entries.length > 40 ? entries.length - 40 : 0,
      )) {
        context.writeln('- ${e.source}: ${e.text}');
      }
      final turns = <({String role, String text})>[
        (
          role: 'user',
          text:
              '${scrubSecrets(context.toString(), knownSecrets: [apiKey])}\n'
              'User: ${scrubSecrets(message, knownSecrets: [apiKey])}',
        ),
      ];
      final req = byokRequest(
        provider: s.byokProvider,
        model: s.byokModel,
        baseUrl: s.byokBaseUrl,
        apiKey: apiKey,
        systemPrompt: byokSystemPrompt(),
        turns: turns,
      );
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 20);
      try {
        final request = await client
            .postUrl(req.url)
            .timeout(const Duration(seconds: 20));
        req.headers.forEach(request.headers.set);
        request.write(req.body);
        final response = await request.close().timeout(
          const Duration(seconds: 60),
        );
        final body = await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 60));
        if (response.statusCode != 200) {
          // Status only: error bodies can echo details.
          setState(
            () => _status =
                'Provider answered HTTP ${response.statusCode}. '
                'Check the key, model and base URL.',
          );
          return;
        }
        final reply = byokReplyText(s.byokProvider, body);
        if (reply == null) {
          setState(() => _status = 'The provider reply was not understood.');
          return;
        }
        final parsed = parseByokReply(reply);
        setState(() {
          _chat.add(_ChatEntry('assistant', parsed.text, parsed.actions));
          if (parsed.dropped > 0) {
            _status =
                '${parsed.dropped} proposed action(s) were '
                'outside what the app allows and were dropped.';
          }
        });
      } finally {
        client.close(force: true);
      }
    } catch (_) {
      setState(() => _status = 'The request failed (network or timeout).');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Are you sure?'),
        content: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _apply(_ChatEntry entry, int index) async {
    final action = entry.actions[index];
    final xray = widget.xray;
    if (action.destructive && !await _confirm(action.title)) return;
    switch (action.kind) {
      case 'toggle':
        final before = xray.byokToggleValue(action.settingKey);
        if (before == null) return;
        if (!await xray.setByokToggle(action.settingKey, action.value)) {
          return;
        }
        _undo.push(
          ByokUndoEntry(action.title, () async {
            await xray.setByokToggle(action.settingKey, before);
          }),
        );
      case 'selectProfile':
        final target = xray.profiles
            .where((p) => p.name == action.profileName)
            .firstOrNull;
        if (target == null) {
          setState(() => _status = 'No config named ${action.profileName}.');
          return;
        }
        final beforeId = xray.selectedProfileId;
        xray.select(target);
        _undo.push(
          ByokUndoEntry(action.title, () async {
            final before = xray.profiles
                .where((p) => p.id == beforeId)
                .firstOrNull;
            if (before != null) xray.select(before);
          }),
        );
      case 'deleteProfile':
        final target = xray.profiles
            .where((p) => p.name == action.profileName)
            .firstOrNull;
        if (target == null) {
          setState(() => _status = 'No config named ${action.profileName}.');
          return;
        }
        // Snapshot for undo (memory only; the recycle bin
        // also retains subscription profiles).
        final snapshot = Profile.fromJson(target.toJson());
        await xray.deleteProfile(target);
        _undo.push(
          ByokUndoEntry(action.title, () async {
            if (!xray.profiles.any((p) => p.id == snapshot.id)) {
              xray.profiles = [...xray.profiles, snapshot];
              // Build 2248: notify BEFORE the whole-store write so the
              // tapped control rebuilds in the tap frame, not after
              // vault+encode+fsync. The value is already mutated.
              xray.notifySettingsChanged();
              await xray.save();
            }
          }),
        );
      case 'disconnect':
        await xray.disconnect();
        _undo.push(
          ByokUndoEntry(action.title, () async {
            await xray.connect();
          }),
        );
      default:
        return;
    }
    setState(() => entry.applied.add(index));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.ember2247ByokOpen)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Your key stays in the vault and is sent only '
            'to your provider. Settings context is an '
            'allowlist; journal and your message are '
            'scrubbed of secrets before sending. Proposed '
            'changes appear as cards — nothing applies '
            'without your tap, destructive cards ask again.',
          ),
          const SizedBox(height: 12),
          if (!s.byokAssistantEnabled)
            const Text(
              'The AI assistant is OFF — turn it on in '
              'Settings (New features 2247) first.',
            ),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'gemini', label: Text('Gemini')),
              ButtonSegment(value: 'openai', label: Text('OpenAI-compatible')),
            ],
            selected: {s.byokProvider},
            onSelectionChanged: (v) async {
              // Build 2257 (B-L1): flip in the tap frame,
              // roll back if the save fails.
              final previous = s.byokProvider;
              setState(() => s.byokProvider = v.first);
              try {
                await _saveSettings();
              } catch (_) {
                if (mounted) setState(() => s.byokProvider = previous);
              }
            },
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _keyField,
            obscureText: true,
            decoration: InputDecoration(
              labelText: _hasKey
                  ? 'API key (saved in vault — enter to replace)'
                  : 'API key (stored in vault only)',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: () async {
                  final key = _keyField.text.trim();
                  if (key.isEmpty) return;
                  final ok = await SecretStore.store(byokVaultKey, key);
                  _keyField.clear();
                  setState(() {
                    _hasKey = ok;
                    _status = ok
                        ? 'Key saved in the vault.'
                        : 'The vault refused the key.';
                  });
                },
                child: const Text('Save key'),
              ),
              OutlinedButton(
                onPressed: () async {
                  await SecretStore.delete(byokVaultKey);
                  setState(() {
                    _hasKey = false;
                    _status = 'Key deleted from the vault.';
                  });
                },
                child: const Text('Delete key'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _modelField,
            decoration: const InputDecoration(
              labelText: 'Model (empty = provider default)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _baseField,
            decoration: const InputDecoration(
              labelText: 'Base URL (https, empty = provider default)',
              border: OutlineInputBorder(),
            ),
          ),
          const Divider(height: 32),
          for (final entry in _chat) ...[
            Align(
              alignment: entry.role == 'user'
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: SelectableText(entry.text),
                ),
              ),
            ),
            for (var i = 0; i < entry.actions.length; i++)
              if (!entry.dismissed.contains(i))
                Card(
                  child: ListTile(
                    title: Text(entry.actions[i].title),
                    subtitle: Text(
                      entry.applied.contains(i)
                          ? 'Applied — Undo is available below.'
                          : entry.actions[i].destructive
                          ? 'Destructive — will ask again.'
                          : 'Proposed change — not applied yet.',
                    ),
                    trailing: entry.applied.contains(i)
                        ? const Icon(Icons.check)
                        : Wrap(
                            spacing: 4,
                            children: [
                              FilledButton(
                                onPressed: () => _apply(entry, i),
                                child: const Text('Apply'),
                              ),
                              OutlinedButton(
                                onPressed: () =>
                                    setState(() => entry.dismissed.add(i)),
                                child: const Text('Dismiss'),
                              ),
                            ],
                          ),
                  ),
                ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _messageField,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Ask about your settings or connection…',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _busy ? null : _send,
                child: Text(_busy ? 'Waiting…' : 'Send'),
              ),
              OutlinedButton(
                onPressed: _undo.isEmpty
                    ? null
                    : () async {
                        final label = await _undo.undoLast();
                        setState(() => _status = 'Undid: $label');
                      },
                child: const Text('Undo last'),
              ),
              OutlinedButton(
                onPressed: _undo.isEmpty
                    ? null
                    : () async {
                        final n = await _undo.undoAll();
                        setState(() => _status = 'Undid $n change(s).');
                      },
                child: const Text('Undo all'),
              ),
            ],
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 12),
            SelectableText(_status),
          ],
        ],
      ),
    );
  }
}
