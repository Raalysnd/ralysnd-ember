/// The Qeli engine's pages (build 2209, owner pick):
/// home hero, profile list (import qeli:// link / INI
/// text / file, manual form, ping, delete, share), and
/// the status/about view. Connected is shown only when
/// traffic is proven; an up-but-unproven tunnel says so.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/engine_message_localizer.dart';
import '../../qeli/qeli_controller.dart';
import '../../qeli/qeli_link.dart';
import 'ember_dialogs.dart';
import 'ember_format.dart';
import 'ember_theme.dart';
import 'map_widgets.dart' show OverlayGuard, copySensitive;

/// Build 2209 round 2 (L-2209-3): every Qeli error
/// surface renders through the engine-message localizer
/// (fa templates engineText1001+), like the shell toggle
/// already did — raw English no longer rides the fa UI.
String _qeliErrorText(BuildContext context, String message) =>
    localizeEngineMessage(AppLocalizations.of(context), message);

void _qeliSnack(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(_qeliErrorText(context, message))));
}

String _phaseWord(BuildContext context, QeliController qeli) {
  final l = AppLocalizations.of(context);
  final s = qeli.state;
  if (s.killSwitchHeld) return l.qeliKillSwitchHolding;
  return switch (s.phase) {
    'connected' => l.qeliConnected,
    'unproven' || 'verifying' => l.qeliUnproven,
    'connecting' => l.qeliConnecting,
    'error' => l.qeliFailed,
    _ => s.running ? l.qeliConnecting : l.qeliNotConnected,
  };
}

class QeliHomePage extends StatelessWidget {
  const QeliHomePage({super.key, required this.qeli, this.onOpenServers});

  final QeliController qeli;
  final VoidCallback? onOpenServers;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = qeli.state;
    final selected = qeli.selected;
    final error = qeli.lastError;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      children: [
        const SizedBox(height: 48),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('QELI', style: Ember.microLabelOrange),
              const SizedBox(height: 8),
              Text(_phaseWord(context, qeli), style: Ember.heading),
              const SizedBox(height: 6),
              Text(
                selected == null
                    ? l.qeliNoProfile
                    : '${selected.name} · ${selected.summary.endpoint} · '
                          '${selected.summary.modeLabel}',
                style: Ember.caption,
              ),
              if (state.connected && state.exitLine.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(state.exitLine, style: Ember.caption),
              ],
              if (state.running) ...[
                const SizedBox(height: 6),
                Text(
                  '↑ ${fmtRate(qeli.upRate)} · ↓ ${fmtRate(qeli.downRate)}',
                  style: Ember.caption,
                ),
              ],
              if (error != null && error.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  _qeliErrorText(context, error),
                  style: Ember.caption.copyWith(color: Ember.red),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  // Build 2222 (rescan 2221 Low B2): with
                  // no opener wired this was a fake
                  // button (onTap: () {}) — a plain
                  // non-button chip now (EmberChip with
                  // a null onTap renders no button
                  // semantics and eats no tap).
                  EmberChip(label: l.qeliProfiles, onTap: onOpenServers),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class QeliServersView extends StatelessWidget {
  const QeliServersView({super.key, required this.qeli});

  final QeliController qeli;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: qeli,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Row(
              children: [
                Expanded(child: Text(l.qeliProfiles, style: Ember.heading)),
                EmberChip(
                  label: l.qeliImport,
                  onTap: () => unawaited(_importDialog(context)),
                ),
                const SizedBox(width: 8),
                EmberChip(
                  label: l.qeliAddManual,
                  onTap: () => unawaited(_manualDialog(context)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(l.qeliImportHint, style: Ember.caption),
            const SizedBox(height: 14),
            if (qeli.profiles.isEmpty)
              GlassCard(child: Text(l.qeliNoProfile, style: Ember.caption))
            else
              for (final p in qeli.profiles) _profileCard(context, p),
          ],
        );
      },
    );
  }

  Widget _profileCard(BuildContext context, QeliProfile p) {
    final l = AppLocalizations.of(context);
    final s = p.summary;
    final selected = qeli.selected?.id == p.id;
    final ping = qeli.pings[p.id];
    // M-2209-2: a kill-switch-held profile is live.
    final live = qeli.state.heldOrRunning && qeli.state.profileId == p.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  // Build 2215 (B3): selected was orange
                  // text only (the Select chip vanishes) —
                  // TalkBack now hears name + selected.
                  child: Semantics(
                    label: selected ? '${p.name}, ${l.qeliSelected}' : p.name,
                    excludeSemantics: true,
                    child: Text(
                      p.name,
                      style: Ember.heading.copyWith(
                        color: selected ? Ember.orange : Ember.text,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (live) Text(_phaseWord(context, qeli), style: Ember.caption),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${s.endpoint} · ${s.modeLabel} · ${s.user}'
              '${s.hasKey ? ' · ${l.qeliPinnedKey}' : ' · ${l.qeliTofu}'}'
              '${s.fullTunnel ? '' : ' · ${l.qeliSplitTunnel}'}',
              style: Ember.caption,
            ),
            if (ping != null) ...[
              const SizedBox(height: 4),
              Text(
                ping.measured
                    ? '${ping.ms} ms · ${ping.method}'
                    : '${l.qeliPingFailed}: '
                          '${_qeliErrorText(context, ping.error ?? ping.method)}',
                style: Ember.caption.copyWith(
                  // L-2209-3: the house green/yellow/red
                  // thresholds (mapPingColor), not
                  // always-green when measured.
                  color: ping.measured ? mapPingColor(ping.ms) : Ember.red,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // Build 2215 (B3): every per-profile chip
                // names its profile for TalkBack — a list
                // of bare Ping/Delete chips was unusable.
                if (!selected)
                  EmberChip(
                    label: l.qeliSelect,
                    semanticsLabel: '${l.qeliSelect} ${p.name}',
                    onTap: () => unawaited(qeli.select(p.id)),
                  ),
                EmberChip(
                  label: l.qeliPing,
                  semanticsLabel: '${l.qeliPing} ${p.name}',
                  // Build 2225 (Low B5): busy ping
                  // chip disables + dims.
                  enabled: !qeli.isPinging(p.id),
                  onTap: qeli.isPinging(p.id)
                      ? null
                      : () => unawaited(_ping(context, p)),
                ),
                EmberChip(
                  label: l.qeliShareLink,
                  semanticsLabel: '${l.qeliShareLink} ${p.name}',
                  onTap: () => unawaited(_share(context, p)),
                ),
                EmberChip(
                  label: l.qeliDelete,
                  semanticsLabel: '${l.qeliDelete} ${p.name}',
                  onTap: () => unawaited(_delete(context, p)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _ping(BuildContext context, QeliProfile p) async {
    try {
      await qeli.ping(p);
    } catch (e) {
      if (context.mounted) _qeliSnack(context, '$e');
    }
  }

  Future<void> _share(BuildContext context, QeliProfile p) async {
    final l = AppLocalizations.of(context);
    try {
      final link = qeliProfileToLink(p);
      // L-2209-4: fields the link cannot carry are
      // named and confirmed, never silently dropped.
      final lossy = qeliShareLossyFields(p);
      if (lossy.isNotEmpty) {
        final confirmed = await showEmberConfirm(
          context,
          title: l.qeliShareLossyTitle,
          message: l.qeliShareLossyMessage(lossy.join(', ')),
          confirmLabel: l.qeliShareAnyway,
          cancelLabel: l.qeliCancel,
        );
        if (!confirmed || !context.mounted) return;
      }
      // L-2209-1: the credential link rides the
      // self-clearing clipboard (60 s), like every
      // other share path — never a raw Clipboard.setData.
      await copySensitive(link);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.qeliLinkCopied)));
      }
    } on FormatException catch (e) {
      if (context.mounted) _qeliSnack(context, e.message);
    }
  }

  Future<void> _delete(BuildContext context, QeliProfile p) async {
    final l = AppLocalizations.of(context);
    // Build 2214 (rescan 2213 Medium B): one tap deleted
    // with no confirm and no undo — every other engine
    // confirms first, naming the profile. Feedback on
    // success too, not only on the live-profile refusal.
    final confirmed = await showEmberConfirm(
      context,
      title: l.emberProfileRowDeleteProfile,
      message: l.qeliDeleteConfirm(p.name),
      confirmLabel: l.qeliDelete,
      cancelLabel: l.qeliCancel,
    );
    if (!confirmed || !context.mounted) return;
    final ok = await qeli.delete(p.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? l.qeliDeleted : l.qeliDeleteLive)),
    );
  }

  Future<void> _importDialog(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      // Build 2209: no background override — the app
      // dialogTheme owns every dialog (build 2059 gate).
      // 2264 B-L13: FLAG_SECURE while credentials are typed.
      builder: (dialogContext) => OverlayGuard(child: AlertDialog(
        title: Text(l.qeliImport, style: Ember.heading),
        content: TextField(
          controller: controller,
          maxLines: 6,
          style: Ember.body,
          // Build 2214 (B3): a label, not hint-only — the
          // hint vanishes on input and TalkBack had no
          // name for the field.
          decoration: InputDecoration(
            labelText: l.qeliImport,
            hintText: l.qeliImportHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l.qeliCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text(l.qeliImport),
          ),
        ],
      )),
    );
    if (text == null || text.trim().isEmpty || !context.mounted) return;
    try {
      await qeli.importText(text);
    } on FormatException catch (e) {
      if (context.mounted) _qeliSnack(context, e.message);
    }
  }

  Future<void> _manualDialog(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final name = TextEditingController();
    final host = TextEditingController();
    final port = TextEditingController(text: '443');
    final user = TextEditingController();
    final pass = TextEditingController();
    final key = TextEditingController();
    final sni = TextEditingController();
    final obfs = TextEditingController();
    var proto = 'tcp';
    var mode = 'reality-tls';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => OverlayGuard(child: StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: Text(l.qeliAddManual, style: Ember.heading),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(name, l.qeliName),
                _field(host, l.qeliServerHost),
                _field(port, l.qeliPort, keyboard: TextInputType.number),
                _field(user, l.qeliUser),
                _field(pass, l.qeliPassword, obscure: true),
                // L-2209-3: typing a key dismisses the
                // TOFU note at once (it read key.text
                // with no rebuild trigger before).
                _field(key, l.qeliServerKey, onChanged: (_) => setState(() {})),
                _field(sni, 'SNI'),
                _field(obfs, l.qeliObfsKey, obscure: true),
                Row(
                  children: [
                    Expanded(
                      // Build 2214 (B3): accessible name —
                      // TalkBack read only the value.
                      child: Semantics(
                        container: true,
                        label: '${l.fieldProtocol}: $proto',
                        child: DropdownButton<String>(
                          value: proto,
                          isExpanded: true,
                          dropdownColor: Ember.surface,
                          items: const [
                            DropdownMenuItem(value: 'tcp', child: Text('TCP')),
                            DropdownMenuItem(value: 'udp', child: Text('UDP')),
                          ],
                          onChanged: (v) => setState(() => proto = v ?? 'tcp'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Semantics(
                        container: true,
                        label: '${l.fieldMode}: $mode',
                        child: DropdownButton<String>(
                          value: mode,
                          isExpanded: true,
                          dropdownColor: Ember.surface,
                          items: [
                            for (final m in const [
                              'reality-tls',
                              'fake-tls',
                              'obfs',
                              'reality',
                              'plain',
                            ])
                              DropdownMenuItem(value: m, child: Text(m)),
                          ],
                          onChanged: (v) =>
                              setState(() => mode = v ?? 'reality-tls'),
                        ),
                      ),
                    ),
                  ],
                ),
                if (key.text.trim().isEmpty)
                  Text(l.qeliTofuNote, style: Ember.caption),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l.qeliCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l.qeliAddManual),
            ),
          ],
        ),
      )),
    );
    if (ok != true || !context.mounted) return;
    final portNum = int.tryParse(port.text.trim()) ?? 0;
    try {
      await qeli.addManual(
        QeliProfile(
          id: 'qeli-${DateTime.now().millisecondsSinceEpoch}',
          name: name.text.trim().isEmpty
              ? 'Qeli ${host.text.trim()}'
              : name.text.trim(),
          ini: buildQeliIni(
            host: host.text,
            port: portNum,
            user: user.text,
            pass: pass.text,
            proto: proto,
            mode: mode,
            key: key.text,
            sni: sni.text,
            obfsKey: obfs.text,
          ),
        ),
      );
    } on FormatException catch (e) {
      if (context.mounted) _qeliSnack(context, e.message);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool obscure = false,
    TextInputType? keyboard,
    ValueChanged<String>? onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboard,
      onChanged: onChanged,
      style: Ember.body,
      decoration: InputDecoration(labelText: label),
    ),
  );
}

class QeliStatusView extends StatelessWidget {
  const QeliStatusView({super.key, required this.qeli});

  final QeliController qeli;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: qeli,
      builder: (context, _) {
        final s = qeli.state;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('QELI', style: Ember.microLabelOrange),
                  const SizedBox(height: 8),
                  Text(_phaseWord(context, qeli), style: Ember.heading),
                  const SizedBox(height: 6),
                  Text(l.qeliAbout, style: Ember.caption),
                  if (!s.available) ...[
                    const SizedBox(height: 8),
                    Text(
                      l.qeliCoreMissing,
                      style: Ember.caption.copyWith(color: Ember.red),
                    ),
                  ],
                  if (s.exitLine.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(s.exitLine, style: Ember.caption),
                  ],
                  if (s.running) ...[
                    const SizedBox(height: 6),
                    Text(
                      '↑ ${fmtBytes(s.upBytes)} · ↓ ${fmtBytes(s.downBytes)}'
                      '${s.ipv6Captured ? ' · IPv6' : ''}',
                      style: Ember.caption,
                    ),
                  ],
                  if (qeli.lastError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _qeliErrorText(context, qeli.lastError!),
                      style: Ember.caption.copyWith(color: Ember.red),
                    ),
                  ],
                ],
              ),
            ),
            if (s.logTail.isNotEmpty) ...[
              const SizedBox(height: 14),
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.qeliLog, style: Ember.heading),
                    const SizedBox(height: 8),
                    for (final line in s.logTail)
                      Text(line, style: Ember.caption),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
