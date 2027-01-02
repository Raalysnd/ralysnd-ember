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
import 'ember_theme.dart';
import 'map_widgets.dart' show OverlayGuard;
import '../../l10n/engine_message_localizer.dart';

/// Build 2264 (B-M6): the themed page shape (the 2260
/// pages' form) — transparent AppBar over EmberBackground
/// instead of the plain off-theme scaffold these pages
/// shipped with. [guarded] adds OverlayGuard/FLAG_SECURE
/// for the BYOK page, whose API-key field is sensitive.
Widget ember2247Page(
  BuildContext context, {
  required String title,
  required Widget body,
  bool guarded = false,
}) {
  final page = Scaffold(
    extendBodyBehindAppBar: true,
    backgroundColor: Ember.bg,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      foregroundColor: Ember.text,
      title: Text(title, style: Ember.heading),
    ),
    body: EmberBackground(
      banded: true,
      child: Padding(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + kToolbarHeight,
        ),
        child: body,
      ),
    ),
  );
  return guarded ? OverlayGuard(child: page) : page;
}

/// Build 2264 (B-M6): blind-relay refusal strings are
/// built in the pure layer as canonical English; render
/// their known shapes through the localized templates.
/// An unknown shape falls back to the engine localizer,
/// never to a guess.
String localizeBlindRefusal(AppLocalizations l, String message) {
  String who(String raw) => raw == 'The foreign config'
      ? l.ember2264RefuseForeignWho
      : l.ember2264RefuseRelayWho(raw.substring('Relay '.length));
  final whoPattern = r'(The foreign config|Relay .+?)';
  var m = RegExp(
    '^$whoPattern'
    r' \((.+)\) cannot ride the detour chain',
  ).firstMatch(message);
  if (m != null) {
    return l.ember2264RefuseDetour(who(m.group(1)!), m.group(2)!);
  }
  m = RegExp('^$whoPattern has no credential stored').firstMatch(message);
  if (m != null) return l.ember2264RefuseNoCredential(who(m.group(1)!));
  m = RegExp(
    '^$whoPattern'
    r' is plain VLESS \(security "([^"]*)"\)',
  ).firstMatch(message);
  if (m != null) {
    return l.ember2264RefusePlainVless(who(m.group(1)!), m.group(2)!);
  }
  m = RegExp(
    '^$whoPattern'
    r' is a plain (\S+) proxy',
  ).firstMatch(message);
  if (m != null) {
    return l.ember2264RefusePlainProxy(who(m.group(1)!), m.group(2)!);
  }
  m = RegExp(
    '^$whoPattern'
    r' \((.+)\) is not a blind-relay leg',
  ).firstMatch(message);
  if (m != null) {
    return l.ember2264RefuseNotLeg(who(m.group(1)!), m.group(2)!);
  }
  m = RegExp(r'^No relay is set for (.+?) —').firstMatch(message);
  if (m != null) return l.ember2264RefuseNoRelay(m.group(1)!);
  m = RegExp(r'^Relay (.+?) shares a credential').firstMatch(message);
  if (m != null) return l.ember2264RefuseSharedKey(m.group(1)!);
  m = RegExp(r'^Relay (.+?) is the same endpoint').firstMatch(message);
  if (m != null) return l.ember2264RefuseSameEndpoint(m.group(1)!);
  return localizeEngineMessage(l, message);
}

/// Build 2264 (B-M6): one FilterProbeReport line
/// ('DNS: answered') with its verdict word localized;
/// the probe name itself is a protocol name.
String localizeProbeLine(AppLocalizations l, String line) {
  final cut = line.lastIndexOf(': ');
  if (cut < 0) return line;
  final word = switch (line.substring(cut + 2)) {
    'answered' => l.ember2264ProbeAnswered,
    'blocked/failed' => l.ember2264ProbeBlocked,
    'inconclusive' => l.ember2264ProbeInconclusive,
    _ => line.substring(cut + 2),
  };
  return '${line.substring(0, cut)}: $word';
}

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
    final profiles = widget.xray.profiles;
    // Build 2264 (B-M3): ListView.builder — the relay
    // pool rows build lazily instead of every profile
    // up front. Index 0 = header, last = apply/footer.
    return ember2247Page(
      context,
      title: l.ember2247BlindOpen,
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: profiles.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.ember2264BlindLimits),
                const SizedBox(height: 12),
                if (!s.blindRelayEnabled) Text(l.ember2264BlindOff),
                Text(
                  inner == null
                      ? l.ember2264NoConfigSelected
                      : l.ember2264BlindForeign(
                          inner.name,
                          inner.protocol.label,
                        ),
                ),
                if (inner != null)
                  Text(l.ember2264BlindPath(detourPathText(inner, byId))),
                const SizedBox(height: 12),
                Text(l.ember2264BlindPool),
              ],
            );
          }
          if (index == profiles.length + 1) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                            setState(
                              () => _status = localizeBlindRefusal(l, problem),
                            );
                            return;
                          }
                          inner.detourProfileId = relayId;
                          await _save();
                          setState(
                            () => _status = l.ember2264BlindApplied(
                              detourPathText(inner, byId),
                            ),
                          );
                        },
                  child: Text(l.ember2264BlindApply),
                ),
                if (_status.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SelectableText(_status),
                ],
              ],
            );
          }
          final p = profiles[index - 1];
          if (inner != null && p.id == inner.id) {
            return const SizedBox.shrink();
          }
          final refusal = blindLegRefusal(p, inner: false);
          return CheckboxListTile(
            title: Text(p.name),
            subtitle: Text(
              refusal != null
                  ? localizeBlindRefusal(l, refusal)
                  : l.ember2264BlindLegOk(p.protocol.label),
            ),
            value: s.blindRelayProfileIds.contains(p.id),
            onChanged: refusal != null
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
          );
        },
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
    final l = AppLocalizations.of(context);
    final xray = widget.xray;
    final p = xray.selected;
    if (p == null) {
      _say(l.ember2264NoConfigSelected);
      return;
    }
    if (!xray.settings.evasionAgentEnabled) {
      _say(l.ember2264EvasionOff);
      return;
    }
    if (!dpiLabEligible(p)) {
      _say(l.ember2264EvasionIneligible(p.name));
      return;
    }
    setState(() {
      _running = true;
      _stop = false;
      _winner = null;
      _log.clear();
    });
    try {
      _say(l.ember2264EvasionProbing(p.name));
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
        _say(localizeProbeLine(l, line));
      }
      final plan = evasionAgentPlan(p, report);
      _say(l.ember2264EvasionTesting('${plan.length}'));
      for (final id in plan) {
        if (_stop) {
          _say(l.ember2264EvasionStopped);
          return;
        }
        final candidate = dpiLabCandidateById(id);
        _say(l.ember2264EvasionTrying(candidate?.label ?? id));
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
                ? localizeEngineMessage(l, xray.dpiLabLastRefusal)
                : l.ember2264EvasionLabNoStart,
          );
          return;
        }
        final result = results.first;
        _say(
          l.ember2264EvasionVerdict(
            candidate?.label ?? id,
            result.verdict.name,
          ),
        );
        if (result.verdict == DpiLabVerdict.works) {
          setState(() => _winner = result);
          _say(l.ember2264EvasionConfirmed(result.candidate.label));
          return;
        }
      }
      _say(l.ember2264EvasionNoWin);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = widget.xray.selected;
    return ember2247Page(
      context,
      title: l.ember2247EvasionOpen,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.ember2264EvasionLimits('$evasionAgentMaxCandidates')),
          const SizedBox(height: 12),
          Text(
            p == null
                ? l.ember2264NoConfigSelected
                : l.ember2264EvasionSelected(p.name),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _running ? null : _run,
                child: Text(l.ember2264EvasionStart),
              ),
              OutlinedButton(
                onPressed: _running ? () => setState(() => _stop = true) : null,
                child: Text(l.ember2264Stop),
              ),
              if (_winner != null && p != null)
                FilledButton(
                  onPressed: () async {
                    await widget.xray.rememberDpiLabWin(p, _winner!);
                    _say(
                      l.ember2264EvasionRemembered(_winner!.candidate.label),
                    );
                    setState(() => _winner = null);
                  },
                  child: Text(l.ember2264EvasionRemember),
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
    final l = AppLocalizations.of(context);
    final message = _messageField.text.trim();
    if (message.isEmpty || _busy) return;
    if (!s.byokAssistantEnabled) {
      setState(() => _status = l.ember2264ByokOff);
      return;
    }
    if (!byokBaseUrlValid(_baseField.text.trim())) {
      setState(() => _status = l.ember2264ByokBaseUrl);
      return;
    }
    final apiKey = await SecretStore.load(byokVaultKey);
    if (apiKey == null || apiKey.isEmpty) {
      setState(() => _status = l.ember2264ByokSaveKeyFirst);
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
            () => _status = l.ember2264ByokHttp('${response.statusCode}'),
          );
          return;
        }
        final reply = byokReplyText(s.byokProvider, body);
        if (reply == null) {
          setState(() => _status = l.ember2264ByokReplyBad);
          return;
        }
        final parsed = parseByokReply(reply);
        setState(() {
          _chat.add(_ChatEntry('assistant', parsed.text, parsed.actions));
          if (parsed.dropped > 0) {
            _status = l.ember2264ByokDropped('${parsed.dropped}');
          }
        });
      } finally {
        client.close(force: true);
      }
    } catch (_) {
      setState(() => _status = l.ember2264ByokFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.ember2264AreYouSure),
        content: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.ember2264Cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.ember2264Apply),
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
          setState(
            () =>
                _status = AppLocalizations.of(context)
                    .ember2264ByokNoConfigNamed(action.profileName),
          );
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
          setState(
            () =>
                _status = AppLocalizations.of(context)
                    .ember2264ByokNoConfigNamed(action.profileName),
          );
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
    // Build 2264 (B-L13): guarded — the API-key field
    // must not land in screenshots/recents.
    return ember2247Page(
      context,
      title: l.ember2247ByokOpen,
      guarded: true,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.ember2264ByokIntro),
          const SizedBox(height: 12),
          if (!s.byokAssistantEnabled) Text(l.ember2264ByokOffSettings),
          SegmentedButton<String>(
            segments: [
              const ButtonSegment(value: 'gemini', label: Text('Gemini')),
              ButtonSegment(
                value: 'openai',
                label: Text(l.ember2264ByokOpenAiCompat),
              ),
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
                  ? l.ember2264ByokKeySavedLabel
                  : l.ember2264ByokKeyLabel,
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
                        ? l.ember2264ByokKeySaved
                        : l.ember2264ByokVaultRefused;
                  });
                },
                child: Text(l.ember2264ByokSaveKey),
              ),
              OutlinedButton(
                onPressed: () async {
                  await SecretStore.delete(byokVaultKey);
                  setState(() {
                    _hasKey = false;
                    _status = l.ember2264ByokKeyDeleted;
                  });
                },
                child: Text(l.ember2264ByokDeleteKey),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _modelField,
            decoration: InputDecoration(
              labelText: l.ember2264ByokModelLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _baseField,
            decoration: InputDecoration(
              labelText: l.ember2264ByokBaseLabel,
              border: const OutlineInputBorder(),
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
                          ? l.ember2264ByokApplied
                          : entry.actions[i].destructive
                          ? l.ember2264ByokDestructive
                          : l.ember2264ByokProposed,
                    ),
                    trailing: entry.applied.contains(i)
                        ? const Icon(Icons.check)
                        : Wrap(
                            spacing: 4,
                            children: [
                              FilledButton(
                                onPressed: () => _apply(entry, i),
                                child: Text(l.ember2264Apply),
                              ),
                              OutlinedButton(
                                onPressed: () =>
                                    setState(() => entry.dismissed.add(i)),
                                child: Text(l.ember2264Dismiss),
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
            decoration: InputDecoration(
              labelText: l.ember2264ByokAskLabel,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _busy ? null : _send,
                child: Text(_busy ? l.ember2264ByokWaiting : l.ember2264Send),
              ),
              OutlinedButton(
                onPressed: _undo.isEmpty
                    ? null
                    : () async {
                        final label = await _undo.undoLast();
                        setState(
                          () => _status = l.ember2264ByokUndid(label ?? ''),
                        );
                      },
                child: Text(l.ember2264ByokUndoLast),
              ),
              OutlinedButton(
                onPressed: _undo.isEmpty
                    ? null
                    : () async {
                        final n = await _undo.undoAll();
                        setState(
                          () => _status = l.ember2264ByokUndidCount('$n'),
                        );
                      },
                child: Text(l.ember2264ByokUndoAll),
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
