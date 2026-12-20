/// The Zurvan engine's page (build 2228): status hero +
/// the existing profile list with per-profile expressibility
/// (a profile Zurvan cannot express shows the refusal
/// reason and no Connect action — never a silent drop).
/// Connected is shown only when traffic is proven; an
/// up-but-unproven tunnel says so. The page exists only
/// while the zurvanEnabled Settings switch is on (default
/// OFF); a live session stays stoppable here and from the
/// notification even if the switch goes off mid-session.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/engine_message_localizer.dart';
import '../../xray/xray_models.dart';
import '../../zurvan/zurvan_config.dart';
import '../../zurvan/zurvan_controller.dart';
import 'ember_format.dart';
import 'ember_theme.dart';

Future<void> openZurvan(BuildContext context, ZurvanController zurvan) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ZurvanPage(zurvan: zurvan)));

String _zurvanErrorText(BuildContext context, String message) =>
    localizeEngineMessage(AppLocalizations.of(context), message);

void _zurvanSnack(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(_zurvanErrorText(context, message))));
}

String _phaseWord(BuildContext context, ZurvanController zurvan) {
  final l = AppLocalizations.of(context);
  final s = zurvan.state;
  if (s.killSwitchHeld) return l.zurvanKillSwitchHolding;
  return switch (s.phase) {
    'connected' => l.zurvanConnected,
    'unproven' => l.zurvanUnproven,
    'connecting' => l.zurvanConnecting,
    'error' => l.zurvanFailed,
    _ => s.running ? l.zurvanConnecting : l.zurvanNotConnected,
  };
}

class ZurvanPage extends StatelessWidget {
  const ZurvanPage({super.key, required this.zurvan});

  final ZurvanController zurvan;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Ember.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Ember.text,
        title: Text(l.zurvanTitle, style: Ember.heading),
      ),
      body: EmberBackground(
        child: AnimatedBuilder(
          animation: zurvan,
          builder: (context, _) {
            final state = zurvan.state;
            final profiles = zurvan.profiles;
            final error = zurvan.lastError;
            return ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.of(context).padding.top + kToolbarHeight + 6,
                16,
                24,
              ),
              children: [
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ZURVAN', style: Ember.microLabelOrange),
                      const SizedBox(height: 8),
                      Text(_phaseWord(context, zurvan), style: Ember.heading),
                      const SizedBox(height: 6),
                      Text(l.zurvanAbout, style: Ember.caption),
                      if (state.coreVersion.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Zurvan core ${state.coreVersion} · '
                          'ZethRise / Zurvan-Core · AGPL-3.0',
                          style: Ember.caption,
                        ),
                      ],
                      if (!state.available) ...[
                        const SizedBox(height: 6),
                        Text(
                          l.zurvanCoreMissing,
                          style: Ember.caption.copyWith(color: Ember.red),
                        ),
                      ],
                      if (state.heldOrRunning &&
                          state.profileName.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(state.profileName, style: Ember.caption),
                      ],
                      if (state.connected && state.exitLine.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(state.exitLine, style: Ember.caption),
                      ],
                      if (state.running) ...[
                        const SizedBox(height: 6),
                        Text(
                          '↑ ${fmtRate(zurvan.upRate)} · '
                          '↓ ${fmtRate(zurvan.downRate)}',
                          style: Ember.caption,
                        ),
                      ],
                      if (error != null && error.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          _zurvanErrorText(context, error),
                          style: Ember.caption.copyWith(color: Ember.red),
                        ),
                      ],
                      if (state.heldOrRunning) ...[
                        const SizedBox(height: 12),
                        EmberChip(
                          label: l.zurvanDisconnect,
                          onTap: () => unawaited(_disconnect(context)),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (profiles.isEmpty)
                  GlassCard(
                    child: Text(l.zurvanNoProfiles, style: Ember.caption),
                  )
                else
                  for (final profile in profiles) ...[
                    _profileCard(context, profile),
                    const SizedBox(height: 10),
                  ],
                if (state.logTail.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final line in state.logTail)
                          Text(line, style: Ember.caption),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _disconnect(BuildContext context) async {
    final ok = await zurvan.disconnect();
    if (!ok && context.mounted) {
      _zurvanSnack(
        context,
        zurvan.lastError ?? 'Zurvan stop was not confirmed.',
      );
    }
  }

  Future<void> _connect(BuildContext context, Profile profile) async {
    try {
      await zurvan.connect(profile);
    } catch (e) {
      if (context.mounted) {
        _zurvanSnack(
          context,
          zurvan.lastError ?? (e is StateError ? e.message : '$e'),
        );
      }
    }
  }

  Widget _profileCard(BuildContext context, Profile profile) {
    final l = AppLocalizations.of(context);
    final converted = zurvanConfigForProfile(profile);
    final state = zurvan.state;
    final live = state.heldOrRunning && state.profileId == profile.id;
    final busy = zurvan.connecting && zurvan.connectingId == profile.id;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            profile.name.isEmpty ? profile.protocol.label : profile.name,
            style: Ember.heading.copyWith(fontSize: Ember.fontTitle),
          ),
          const SizedBox(height: 4),
          Text(
            '${profile.protocol.label} · ${profile.address}:${profile.port}'
            '${profile.network.trim().isNotEmpty && profile.network.trim().toLowerCase() != 'tcp' ? ' · ${profile.network.trim()}' : ''}'
            '${profile.security.trim().isNotEmpty ? ' · ${profile.security.trim()}' : ''}',
            style: Ember.caption,
          ),
          if (profile.dialMode.trim().isNotEmpty && converted.ok) ...[
            const SizedBox(height: 4),
            Text(l.zurvanDialModeCarried, style: Ember.caption),
          ],
          if (!converted.ok) ...[
            const SizedBox(height: 6),
            Text(
              _zurvanErrorText(context, converted.error ?? ''),
              style: Ember.caption.copyWith(color: Ember.red),
            ),
          ],
          for (final note in converted.notes) ...[
            const SizedBox(height: 4),
            Text(_zurvanErrorText(context, note), style: Ember.caption),
          ],
          if (converted.ok) ...[
            const SizedBox(height: 10),
            EmberChip(
              label: live
                  ? l.zurvanDisconnect
                  : busy
                  ? l.zurvanConnecting
                  : l.zurvanConnect,
              enabled: state.available && !busy,
              onTap: () => unawaited(
                live ? _disconnect(context) : _connect(context, profile),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
