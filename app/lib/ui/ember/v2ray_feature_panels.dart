/// Build 2249 (owner order): V2Ray feature panels moved
/// from Settings to the V2Ray engine page — Settings was
/// too crowded; engine-specific gates live with their
/// engine. Same widgets, same defaults (all OFF).
/// Settings, on mockup 4's layout: the flame-headed sections, the
/// connection-mode segmented card, toggle cards, and rows into the
/// deeper pages — with the engine's own section following the mode.
/// The About card (maker credit, license) lives on its own Info
/// page, reached from the «اینفو» row in the general section.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' hide appBuildNumber;

import '../../l10n/app_localizations.dart';
import 'features_2196_pages.dart';
import 'iran_pages_2147.dart';
import '../../xray/xray_controller.dart';
import '../../xray/xray_models.dart';
import 'ember_theme.dart';
import 'map_widgets.dart';
import 'features_2247_pages.dart';
import 'smart_features_2260_pages.dart';
import '../../l10n/engine_message_localizer.dart';

const _navChevron = Icon(
  // Build 2056 (audit Batch 9): the app is English LTR — the
  // forward chevron points right, not left.
  Icons.chevron_right_rounded,
  color: MapUi.faint,
  size: 20,
);

/// Build 2207 (rescan 2206 D4): lazy first build +
/// hidden cache for the Settings tab; see
/// [EmberSettings.build]. While hidden after a first

/// DEFAULT-OFF gate on XraySettings; the panel is the one
/// place they are all reachable from. Saving goes through
/// the controller's public save + notify, like every other
/// section.
class IranFeatures2147Panel extends StatefulWidget {
  const IranFeatures2147Panel({required this.xray});
  final XrayController xray;
  @override
  State<IranFeatures2147Panel> createState() => _IranFeatures2147PanelState();
}

class _IranFeatures2147PanelState extends State<IranFeatures2147Panel> {
  XraySettings get s => widget.xray.settings;

  Future<void> _save() async {
    // Build 2248: notify BEFORE the whole-store write so the
    // tapped control rebuilds in the tap frame, not after
    // vault+encode+fsync. The value is already mutated.
    widget.xray.notifySettingsChanged();
    await widget.xray.save();
    if (mounted) setState(() {});
  }

  Future<void> _editInt(
    String title,
    int current,
    void Function(int) apply,
  ) async {
    final controller = TextEditingController(text: '$current');
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          localizeEngineMessage(AppLocalizations.of(context), (title)),
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context).emberLabelNumber,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).emberSettingsCancel),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(int.tryParse(controller.text.trim())),
            child: Text(AppLocalizations.of(context).emberSettingsSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null) {
      apply(value);
      await _save();
    }
  }

  MapSettingRow _toggle(
    String label,
    String subtitle,
    bool value,
    void Function(bool) apply,
  ) {
    return MapSettingRow(
      label: label,
      subtitle: subtitle,
      trailing: MapToggle(
        value: value,
        onChanged: (v) async {
          apply(v);
          await _save();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final xray = widget.xray;
    return MapSettingsPanel(
      title: AppLocalizations.of(context).emberSettingsIranFeatures2147,
      children: [
        _toggle(
          AppLocalizations.of(context).emberSettingsFetchViaTunnel,
          AppLocalizations.of(context).emberSettingsSubscriptionRefreshesTheApp,
          s.fetchViaTunnel,
          (v) => s.fetchViaTunnel = v,
        ),
        // Build 2159 (B3): resilient subscription download —
        // a failed fetch retries over the other transport
        // and explains the failure in plain words.
        _toggle(
          AppLocalizations.of(context)
              .emberSettingsResilientSubscriptionDownload,
          AppLocalizations.of(context).emberSettingsAFailedSubscriptionFetch,
          s.subResilientDownload,
          (v) => s.subResilientDownload = v,
        ),
        // Build 2159 (B14): subscription domain
        // pre-resolution — after an update lands, the
        // fetched profiles' server names are resolved and
        // the answers kept for the connect.
        _toggle(
          AppLocalizations.of(context)
              .emberSettingsPreResolveSubscriptionServers,
          AppLocalizations.of(context).emberSettingsAfterASubscriptionUpdate,
          s.subPreresolve,
          (v) => s.subPreresolve = v,
        ),
        // Build 2161 (mobile queue, Top 5): core crash
        // auto-recovery — a dead V2Ray core is restarted in
        // place (bounded) instead of ending the session.
        _toggle(
          AppLocalizations.of(context).emberSettingsCoreCrashAutoRecovery,
          AppLocalizations.of(context).emberSettingsIfTheV2rayCore,
          s.coreAutoRestart,
          (v) => s.coreAutoRestart = v,
        ),
        // Build 2161 (mobile queue, Top 5): sidecar fault
        // isolation — a dead sidecar is restarted in place
        // before the session is dropped for recovery.
        _toggle(
          AppLocalizations.of(context).emberSettingsSidecarFaultIsolation,
          AppLocalizations.of(context).emberSettingsIfASidecarEngine,
          s.sidecarInPlaceRestart,
          (v) => s.sidecarInPlaceRestart = v,
        ),
        // Build 2161 (mobile queue, Top 5): leak detection
        // warnings — baseline-vs-exit comparison while a
        // session runs.
        // Build 2183: enabling the gate captures a baseline
        // at once when no session runs (a fresh install or a
        // mid-session enable otherwise has no baseline and
        // the check silently returns); while a session runs
        // the capture no-ops and the Home card says "no
        // baseline yet" until the next disconnect.
        _toggle(
          AppLocalizations.of(context).emberSettingsLeakDetectionWarnings,
          AppLocalizations.of(context).emberSettingsKeepAReadingOf,
          s.leakWarnings,
          (v) {
            s.leakWarnings = v;
            if (v) widget.xray.captureLeakBaselineNow();
          },
        ),
        // Build 2162 (item 2): STUN / NAT-type diagnostic —
        // the guided check gains a STUN stage (cone /
        // symmetric / UDP-blocked only).
        _toggle(
          AppLocalizations.of(context).emberSettingsStunNatTest,
          AppLocalizations.of(context).emberSettingsTheGuidedConnectionCheck,
          s.stunNatTest,
          (v) => s.stunNatTest = v,
        ),
        // Build 2162 (item 3): WARP quick start — the gated
        // button on the WARP page.
        _toggle(
          AppLocalizations.of(context).emberSettingsWarpQuickStart,
          AppLocalizations.of(context).emberSettingsTheWarpPageOffers,
          s.warpQuickStart,
          (v) => s.warpQuickStart = v,
        ),
        // Build 2162 (item 10): diagnostics pull by QR —
        // the gated row on the Logs page.
        _toggle(
          AppLocalizations.of(context).emberSettingsDiagnosticsPullByQr,
          AppLocalizations.of(context).emberSettingsTheLogsPageOffers,
          s.diagnosticsQrPull,
          (v) => s.diagnosticsQrPull = v,
        ),
        // Build 2161 (mobile queue): the warm latency test —
        // a single delay test also records the second round
        // over the already-open connection.
        _toggle(
          AppLocalizations.of(context).emberSettingsWarmLatencyTest,
          AppLocalizations.of(context).emberSettingsASingleDelayTest,
          s.warmDelayTest,
          (v) => s.warmDelayTest = v,
        ),
        // Build 2162 (item 6): parallel method racing — a
        // connect with no proven win for this network races
        // up to four config-only methods first.
        _toggle(
          AppLocalizations.of(context).emberSettingsParallelMethodRacing,
          AppLocalizations.of(context).emberSettingsWhenNothingHasProven,
          s.methodRacing,
          (v) => s.methodRacing = v,
        ),
        // Build 2181 (F4): sniff guard — adaptive
        // first-packet hiding for TLS + QUIC handshakes,
        // learning per path which relays need it. Off by
        // default; the remember-relays sub-switch is off
        // by default too (learning then lives only for
        // the app run).
        _toggle(
          AppLocalizations.of(context).emberSettingsSniffGuard,
          AppLocalizations.of(context).emberSettingsSniffGuardCaption,
          s.sniffGuardEnabled,
          (v) => s.sniffGuardEnabled = v,
        ),
        _toggle(
          AppLocalizations.of(context).emberSettingsSniffGuardRememberRelays,
          AppLocalizations.of(context).emberSettingsSniffGuardRememberCaption,
          s.sniffGuardRememberRelays,
          (v) => s.sniffGuardRememberRelays = v,
        ),
        // Build 2181 FIX (review M3): the masked-SNI-only
        // sub-switch was default-true and invisible — no
        // toggle, no UI text. It is a real toggle now, beside
        // the guard: on (the upstream default), the guard
        // applies only to profiles whose SNI is set and
        // differs from the server address.
        _toggle(
          AppLocalizations.of(context).emberSettingsSniffGuardMaskedSniOnly,
          AppLocalizations.of(context)
              .emberSettingsSniffGuardMaskedSniOnlyCaption,
          s.sniffGuardMaskedSniOnly,
          (v) => s.sniffGuardMaskedSniOnly = v,
        ),
        // Build 2162 (item 1): priority failover, per group —
        // one toggle per subscription, in the same style.
        // The group is tried in list order (not by measured
        // delay) and the session moves back to an earlier
        // member when it answers again.
        for (final sub in xray.subscriptions)
          _toggle(
            AppLocalizations.of(context)
                .emberSettingsPriorityFailover((sub.name).toString()),
            AppLocalizations.of(context).emberSettingsThisGroupConnectsIn,
            s.priorityFailoverGroupIds.contains(sub.id),
            (v) {
              if (v) {
                if (!s.priorityFailoverGroupIds.contains(sub.id)) {
                  s.priorityFailoverGroupIds.add(sub.id);
                }
              } else {
                s.priorityFailoverGroupIds.remove(sub.id);
              }
            },
          ),
        _toggle(
          AppLocalizations.of(context).emberSettingsAutoMtuDiscovery,
          s.autoMtuFound > 0
              ? AppLocalizations.of(
                  context,
                ).emberSettingsProbesThePathBefore2((s.autoMtuFound).toString())
              : AppLocalizations.of(context).emberSettingsProbesThePathBefore,
          s.autoMtu,
          (v) => s.autoMtu = v,
        ),
        _toggle(
          AppLocalizations.of(context).emberSettingsDpiLabRacing,
          AppLocalizations.of(context).emberSettingsProbesLabCandidatesFour,
          s.dpiLabRacing,
          (v) => s.dpiLabRacing = v,
        ),
        _toggle(
          AppLocalizations.of(context).emberSettingsSshEngine,
          AppLocalizations.of(context).emberSettingsServesSshConfigsThrough,
          s.sidecarSshEnabled,
          (v) => s.sidecarSshEnabled = v,
        ),
        _toggle(
          AppLocalizations.of(context).emberSettingsStallFailover,
          AppLocalizations.of(context).emberSettingsWhenTheDownlinkStops,
          s.stallFailover,
          (v) => s.stallFailover = v,
        ),
        MapSettingRow(
          label: AppLocalizations.of(context).emberSettingsStallFailoverWindow,
          subtitle: AppLocalizations.of(context)
              .emberSettingsSecondsWithoutDownlinkBefore(
                (s.stallFailoverSeconds).toString(),
              ),
          trailing: _navChevron,
          onTap: () => _editInt(
            AppLocalizations.of(context)
                .emberSettingsStallFailoverWindowSeconds,
            s.stallFailoverSeconds,
            (v) => s.stallFailoverSeconds = v < 5 ? 5 : v,
          ),
        ),
        _toggle(
          AppLocalizations.of(context).emberSettingsExitMonitor,
          AppLocalizations.of(context).emberSettingsReChecksTheExit,
          s.exitMonitorEnabled,
          (v) => s.exitMonitorEnabled = v,
        ),
        _toggle(
          AppLocalizations.of(context).emberSettingsScheduledTests,
          AppLocalizations.of(context).emberSettingsDelayTestsTheStarred,
          s.scheduledTests,
          (v) => s.scheduledTests = v,
        ),
        MapSettingRow(
          label: AppLocalizations.of(context)
              .emberSettingsScheduledTestInterval,
          subtitle: AppLocalizations.of(
            context,
          ).emberSettingsEveryMinutes((s.scheduledTestIntervalMin).toString()),
          trailing: _navChevron,
          onTap: () => _editInt(
            AppLocalizations.of(context)
                .emberSettingsScheduledTestIntervalMinutes,
            s.scheduledTestIntervalMin,
            (v) => s.scheduledTestIntervalMin = v < 5 ? 5 : v,
          ),
        ),
        _toggle(
          AppLocalizations.of(context).emberSettingsImportSafetyFilter,
          AppLocalizations.of(context).emberSettingsNamesUnsupportedProtocolsAt,
          s.importSafetyFilter,
          (v) => s.importSafetyFilter = v,
        ),
        _toggle(
          AppLocalizations.of(context).emberLabelQuarantine,
          AppLocalizations.of(context).emberSettingsAConfigThatFails,
          s.quarantineEnabled,
          (v) => s.quarantineEnabled = v,
        ),
        MapSettingRow(
          label: AppLocalizations.of(context).emberSettingsQuarantineList,
          subtitle: xray.quarantinedProfiles.isEmpty
              ? AppLocalizations.of(context).emberSettingsNothingQuarantined
              : AppLocalizations.of(context).emberSettingsConfigSCutRestore(
                  (xray.quarantinedProfiles.length).toString(),
                ),
          trailing: _navChevron,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => QuarantinePage2147(xray: xray)),
          ),
        ),
        _toggle(
          AppLocalizations.of(context).emberSettingsPingSweepAutoCut,
          AppLocalizations.of(context).emberSettingsSweepsADelayTest,
          s.pingSweepEnabled,
          (v) => s.pingSweepEnabled = v,
        ),
        MapSettingRow(
          label: AppLocalizations.of(context).emberSettingsSweepCutThreshold,
          subtitle: AppLocalizations.of(context)
              .emberSettingsCutAfterConsecutiveUnanswered(
                (s.pingSweepFailStrikes).toString(),
              ),
          trailing: _navChevron,
          onTap: () => _editInt(
            AppLocalizations.of(context).emberSettingsSweepCutThresholdSweeps,
            s.pingSweepFailStrikes,
            (v) => s.pingSweepFailStrikes = v < 1 ? 1 : v,
          ),
        ),
        // Build 2183 (W-REVIEWFIX M-4): the "Run ping sweep
        // now" row is REMOVED — it was a Ping All by another
        // name (a delay test over every config), and the
        // owner's standing order is no Ping All / Test All
        // anywhere. The 2147 quarantine sweep itself is
        // untouched: the AUTOMATIC sweep still runs from the
        // housekeeping tick (`_housekeepingTick2147`, gated
        // by `pingSweepEnabled`, at most hourly) via
        // `runPingSweep()` — this row was only its manual
        // trigger, never its driver. Per-subscription "Ping
        // this group" and per-row profile ping are the
        // manual paths now.
        _toggle(
          AppLocalizations.of(context).emberSettingsWhitelistSniScan,
          AppLocalizations.of(context).emberSettingsEnablesTheScanPage,
          s.sniScanEnabled,
          (v) => s.sniScanEnabled = v,
        ),
        if (s.sniScanEnabled)
          MapSettingRow(
            label: AppLocalizations.of(context).emberSettingsRunSniScan,
            subtitle: AppLocalizations.of(context)
                .emberSettingsFindsWhichFrontsThis,
            trailing: _navChevron,
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SniScanPage2147())),
          ),
        MapSettingRow(
          label: AppLocalizations.of(context).emberSettingsGuidedDiagnosis,
          subtitle: AppLocalizations.of(context).emberSettingsDnsTcpTlsFirst,
          divider: false,
          trailing: _navChevron,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => DiagnosisPage2147(xray: xray)),
          ),
        ),
      ],
    );
  }
}

/// Build 2196 panel: today's 15 feature-watch items that
/// are implementable in Dart — each toggle DEFAULT OFF
/// and wired to real behaviour (see features_2196.dart);
/// the recorded remainder lives in
/// build2196-features.md, never as a dead toggle here.
class Features2196Panel extends StatefulWidget {
  const Features2196Panel({required this.xray});
  final XrayController xray;
  @override
  State<Features2196Panel> createState() => _Features2196PanelState();
}

class _Features2196PanelState extends State<Features2196Panel> {
  XraySettings get s => widget.xray.settings;

  Future<void> _save() async {
    // Build 2248: notify BEFORE the whole-store write so the
    // tapped control rebuilds in the tap frame, not after
    // vault+encode+fsync. The value is already mutated.
    widget.xray.notifySettingsChanged();
    await widget.xray.save();
    if (mounted) setState(() {});
  }

  MapSettingRow _toggle(
    String label,
    String subtitle,
    bool value,
    void Function(bool) apply,
  ) {
    return MapSettingRow(
      label: label,
      subtitle: subtitle,
      trailing: MapToggle(
        value: value,
        onChanged: (v) async {
          apply(v);
          await _save();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final xray = widget.xray;
    return MapSettingsPanel(
      title: l.ember2196PanelTitle,
      children: [
        _toggle(
          l.ember2196ImportQuarantine,
          l.ember2196ImportQuarantineSub,
          s.importQuarantineEnabled,
          (v) => s.importQuarantineEnabled = v,
        ),
        if (s.importQuarantineEnabled)
          MapSettingRow(
            label: l.ember2196ImportQuarantinePage,
            subtitle: l.ember2196ImportQuarantinePageSub,
            trailing: _navChevron,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ImportQuarantinePage2196(xray: xray),
              ),
            ),
          ),
        _toggle(
          l.ember2196UsageRanking,
          l.ember2196UsageRankingSub,
          s.usageRankingEnabled,
          (v) => s.usageRankingEnabled = v,
        ),
        if (s.usageRankingEnabled)
          MapSettingRow(
            label: l.ember2196UsageRankingPage,
            subtitle: l.ember2196UsageRankingPageSub,
            trailing: _navChevron,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => UsageRankingPage2196(xray: xray),
              ),
            ),
          ),
        _toggle(
          l.ember2196StreamingDelay,
          l.ember2196StreamingDelaySub,
          s.streamingDelayResultsEnabled,
          (v) => s.streamingDelayResultsEnabled = v,
        ),
        _toggle(
          l.ember2196ProtectEdits,
          l.ember2196ProtectEditsSub,
          s.protectLocalEditsEnabled,
          (v) => s.protectLocalEditsEnabled = v,
        ),
        _toggle(
          l.ember2196OutboundQuality,
          l.ember2196OutboundQualitySub,
          s.outboundQualityEnabled,
          (v) => s.outboundQualityEnabled = v,
        ),
        if (s.outboundQualityEnabled)
          MapSettingRow(
            label: l.ember2196OutboundQualityPage,
            subtitle: l.ember2196OutboundQualityPageSub,
            trailing: _navChevron,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => OutboundQualityPage2196(xray: xray),
              ),
            ),
          ),
        _toggle(
          l.emberSettingsEffectiveJsonGate,
          l.emberSettingsEffectiveJsonGateSub,
          s.effectiveJsonEnabled,
          (v) => s.effectiveJsonEnabled = v,
        ),
        _toggle(
          l.ember2196ResolverPool,
          l.ember2196ResolverPoolSub,
          s.smartResolverPoolEnabled,
          (v) => s.smartResolverPoolEnabled = v,
        ),
        _toggle(
          l.ember2196GrpcPath,
          l.ember2196GrpcPathSub,
          s.grpcPathPreservationEnabled,
          (v) => s.grpcPathPreservationEnabled = v,
        ),
        _toggle(
          l.ember2196RoutingHash,
          switch (xray.geoDataState2196) {
            'already up to date' => l.ember2196RoutingHashUpToDate,
            'updated' => l.ember2196RoutingHashUpdated,
            _ => l.ember2196RoutingHashSub,
          },
          s.routingDataHashCheckEnabled,
          (v) => s.routingDataHashCheckEnabled = v,
        ),
      ],
    );
  }
}

/// Build 2230 panel: owner-picked features #1/#2/#13 —
/// each gate DEFAULT OFF and wired to real behaviour
/// (features_2230.dart); no dead toggles.
class Features2230Panel extends StatefulWidget {
  const Features2230Panel({required this.xray});
  final XrayController xray;
  @override
  State<Features2230Panel> createState() => _Features2230PanelState();
}

class _Features2230PanelState extends State<Features2230Panel> {
  XraySettings get s => widget.xray.settings;

  Future<void> _save() async {
    // Build 2248: notify BEFORE the whole-store write so the
    // tapped control rebuilds in the tap frame, not after
    // vault+encode+fsync. The value is already mutated.
    widget.xray.notifySettingsChanged();
    await widget.xray.save();
    if (mounted) setState(() {});
  }

  MapSettingRow _toggle(
    String label,
    String subtitle,
    bool value,
    void Function(bool) apply,
  ) {
    return MapSettingRow(
      label: label,
      subtitle: subtitle,
      trailing: MapToggle(
        value: value,
        onChanged: (v) async {
          apply(v);
          await _save();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return MapSettingsPanel(
      title: l.ember2230PanelTitle,
      children: [
        _toggle(
          l.ember2230FailClosed,
          l.ember2230FailClosedSub,
          s.failClosedProfileApply,
          (v) => s.failClosedProfileApply = v,
        ),
        _toggle(
          l.ember2230ExitNeverDirect,
          l.ember2230ExitNeverDirectSub,
          s.exitNeverDialedDirect,
          (v) => s.exitNeverDialedDirect = v,
        ),
        MapSettingRow(
          label: l.ember2230DnsMode,
          subtitle: '${l.ember2230DnsModeSub} — ${s.dnsInterceptMode}',
          trailing: _navChevron,
          onTap: () async {
            s.dnsInterceptMode = switch (s.dnsInterceptMode) {
              'auto' => 'hijack',
              'hijack' => 'disabled',
              _ => 'auto',
            };
            await _save();
          },
        ),
        _toggle(
          l.ember2230StrictFetch,
          l.ember2230StrictFetchSub,
          s.strictFetchPolicy,
          (v) => s.strictFetchPolicy = v,
        ),
      ],
    );
  }
}

/// Build 2233 panel: owner-picked features #3/#4/#7/#8 —
/// each gate DEFAULT OFF and wired to real behaviour
/// (features_2233.dart); no dead toggles.
class Features2233Panel extends StatefulWidget {
  const Features2233Panel({required this.xray});
  final XrayController xray;
  @override
  State<Features2233Panel> createState() => _Features2233PanelState();
}

class _Features2233PanelState extends State<Features2233Panel> {
  XraySettings get s => widget.xray.settings;

  Future<void> _save() async {
    // Build 2248: notify BEFORE the whole-store write so the
    // tapped control rebuilds in the tap frame, not after
    // vault+encode+fsync. The value is already mutated.
    widget.xray.notifySettingsChanged();
    await widget.xray.save();
    if (mounted) setState(() {});
  }

  MapSettingRow _toggle(
    String label,
    String subtitle,
    bool value,
    void Function(bool) apply,
  ) {
    return MapSettingRow(
      label: label,
      subtitle: subtitle,
      trailing: MapToggle(
        value: value,
        onChanged: (v) async {
          apply(v);
          await _save();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return MapSettingsPanel(
      title: l.ember2233PanelTitle,
      children: [
        _toggle(
          l.ember2233Disorder,
          l.ember2233DisorderSub,
          s.disorderTlsFragmentation,
          (v) => s.disorderTlsFragmentation = v,
        ),
        _toggle(
          l.ember2233Resumption,
          l.ember2233ResumptionSub,
          s.utlsSessionResumption,
          (v) => s.utlsSessionResumption = v,
        ),
        _toggle(
          l.ember2233ZeroRtt,
          l.ember2233ZeroRttSub,
          s.vlessZeroRttRetry,
          (v) => s.vlessZeroRttRetry = v,
        ),
        _toggle(
          l.ember2233FpMemory,
          l.ember2233FpMemorySub,
          s.tlsFingerprintMemory,
          (v) => s.tlsFingerprintMemory = v,
        ),
      ],
    );
  }
}

/// Build 2234 panel: owner-picked features #5/#6/#9/#10 —
/// each gate DEFAULT OFF, wired to real behaviour.
class Features2234Panel extends StatefulWidget {
  const Features2234Panel({required this.xray});
  final XrayController xray;
  @override
  State<Features2234Panel> createState() => _Features2234PanelState();
}

class _Features2234PanelState extends State<Features2234Panel> {
  XraySettings get s => widget.xray.settings;

  Future<void> _save() async {
    // Build 2248: notify BEFORE the whole-store write so the
    // tapped control rebuilds in the tap frame, not after
    // vault+encode+fsync. The value is already mutated.
    widget.xray.notifySettingsChanged();
    await widget.xray.save();
    if (mounted) setState(() {});
  }

  MapSettingRow _toggle(
    String label,
    String subtitle,
    bool value,
    void Function(bool) apply,
  ) {
    return MapSettingRow(
      label: label,
      subtitle: subtitle,
      trailing: MapToggle(
        value: value,
        onChanged: (v) async {
          apply(v);
          await _save();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return MapSettingsPanel(
      title: l.ember2234PanelTitle,
      children: [
        _toggle(
          l.ember2234StallProbe,
          l.ember2234StallProbeSub,
          s.stallProbeSwitch,
          (v) => s.stallProbeSwitch = v,
        ),
        _toggle(
          l.ember2234BridgeFallback,
          l.ember2234BridgeFallbackSub,
          s.bridgeProofFallback,
          (v) => s.bridgeProofFallback = v,
        ),
        _toggle(
          l.ember2234PerNode,
          l.ember2234PerNodeSub,
          s.perNodeEngineBridging,
          (v) => s.perNodeEngineBridging = v,
        ),
        _toggle(
          l.ember2234HotSwap,
          l.ember2234HotSwapSub,
          s.hotSwapOutbounds,
          (v) => s.hotSwapOutbounds = v,
        ),
      ],
    );
  }
}

/// Build 2235 panel: owner-picked features #11/#12 —
/// each gate DEFAULT OFF, wired to real behaviour.
class Features2235Panel extends StatefulWidget {
  const Features2235Panel({required this.xray});
  final XrayController xray;
  @override
  State<Features2235Panel> createState() => _Features2235PanelState();
}

class _Features2235PanelState extends State<Features2235Panel> {
  XraySettings get s => widget.xray.settings;

  Future<void> _save() async {
    // Build 2248: notify BEFORE the whole-store write so the
    // tapped control rebuilds in the tap frame, not after
    // vault+encode+fsync. The value is already mutated.
    widget.xray.notifySettingsChanged();
    await widget.xray.save();
    if (mounted) setState(() {});
  }

  MapSettingRow _toggle(
    String label,
    String subtitle,
    bool value,
    void Function(bool) apply,
  ) {
    return MapSettingRow(
      label: label,
      subtitle: subtitle,
      trailing: MapToggle(
        value: value,
        onChanged: (v) async {
          apply(v);
          await _save();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return MapSettingsPanel(
      title: l.ember2235PanelTitle,
      children: [
        _toggle(
          l.ember2235MultiPort,
          l.ember2235MultiPortSub,
          s.multiPortLossScan,
          (v) => s.multiPortLossScan = v,
        ),
        _toggle(
          l.ember2235PacketSize,
          l.ember2235PacketSizeSub,
          s.packetSizeDiscovery,
          (v) => s.packetSizeDiscovery = v,
        ),
      ],
    );
  }
}

/// Build 2246 panel: owner-picked batch-2 features
/// #7/#10/#14/#3 — each gate DEFAULT OFF, wired to real
/// behaviour (see features_2246.dart).
class Features2246Panel extends StatefulWidget {
  const Features2246Panel({required this.xray});
  final XrayController xray;
  @override
  State<Features2246Panel> createState() => _Features2246PanelState();
}

class _Features2246PanelState extends State<Features2246Panel> {
  XraySettings get s => widget.xray.settings;

  Future<void> _save() async {
    // Build 2248: notify BEFORE the whole-store write so the
    // tapped control rebuilds in the tap frame, not after
    // vault+encode+fsync. The value is already mutated.
    widget.xray.notifySettingsChanged();
    await widget.xray.save();
    if (mounted) setState(() {});
  }

  MapSettingRow _toggle(
    String label,
    String subtitle,
    bool value,
    void Function(bool) apply,
  ) {
    return MapSettingRow(
      label: label,
      subtitle: subtitle,
      trailing: MapToggle(
        value: value,
        onChanged: (v) async {
          apply(v);
          await _save();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return MapSettingsPanel(
      title: l.ember2246PanelTitle,
      children: [
        _toggle(
          l.ember2246ExitBadge,
          l.ember2246ExitBadgeSub,
          s.exitServerBadge,
          (v) => s.exitServerBadge = v,
        ),
        _toggle(
          l.ember2246QuietPeer,
          l.ember2246QuietPeerSub,
          s.quietDeadWgPeer,
          (v) => s.quietDeadWgPeer = v,
        ),
        _toggle(
          l.ember2246AutoPing,
          l.ember2246AutoPingSub,
          s.autoPingSecondPass,
          (v) => s.autoPingSecondPass = v,
        ),
        _toggle(
          l.ember2246Poisoned,
          l.ember2246PoisonedSub,
          s.poisonedConnectionRetirement,
          (v) => s.poisonedConnectionRetirement = v,
        ),
      ],
    );
  }
}

/// Build 2247 panel: owner-picked batch-3 features
/// #2/#15/#5/#4 + battery GOMAXPROCS cap — each gate
/// DEFAULT OFF, wired to real behaviour
/// (features_2247.dart, features_2247_pages.dart).
class Features2247Panel extends StatefulWidget {
  const Features2247Panel({required this.xray});
  final XrayController xray;
  @override
  State<Features2247Panel> createState() => _Features2247PanelState();
}

class _Features2247PanelState extends State<Features2247Panel> {
  XraySettings get s => widget.xray.settings;

  Future<void> _save() async {
    // Build 2248: notify BEFORE the whole-store write so the
    // tapped control rebuilds in the tap frame, not after
    // vault+encode+fsync. The value is already mutated.
    widget.xray.notifySettingsChanged();
    await widget.xray.save();
    if (mounted) setState(() {});
  }

  MapSettingRow _toggle(
    String label,
    String subtitle,
    bool value,
    void Function(bool) apply,
  ) {
    return MapSettingRow(
      label: label,
      subtitle: subtitle,
      trailing: MapToggle(
        value: value,
        onChanged: (v) async {
          apply(v);
          await _save();
        },
      ),
    );
  }

  MapSettingRow _open(String label, String subtitle, Widget page) {
    return MapSettingRow(
      label: label,
      subtitle: subtitle,
      trailing: const Icon(Icons.chevron_right),
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => page)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return MapSettingsPanel(
      title: l.ember2247PanelTitle,
      children: [
        _toggle(
          l.ember2247BlindRelay,
          l.ember2247BlindRelaySub,
          s.blindRelayEnabled,
          (v) => s.blindRelayEnabled = v,
        ),
        _toggle(
          l.ember2247BlindAutoMove,
          l.ember2247BlindAutoMoveSub,
          s.blindRelayAutoMove,
          (v) => s.blindRelayAutoMove = v,
        ),
        _open(
          l.ember2247BlindOpen,
          l.ember2247BlindOpenSub,
          BlindRelayPage(xray: widget.xray),
        ),
        _toggle(
          l.ember2247Persona,
          l.ember2247PersonaSub,
          s.personaMixEnabled,
          (v) {
            s.personaMixEnabled = v;
            // Mint the per-install seed once, on first ON.
            if (v && s.personaSeed == 0) {
              s.personaSeed =
                  DateTime.now().microsecondsSinceEpoch & 0x7FFFFFFFFFFFFFFF;
            }
          },
        ),
        _toggle(
          l.ember2247Evasion,
          l.ember2247EvasionSub,
          s.evasionAgentEnabled,
          (v) => s.evasionAgentEnabled = v,
        ),
        _open(
          l.ember2247EvasionOpen,
          l.ember2247EvasionOpenSub,
          EvasionAgentPage(xray: widget.xray),
        ),
        _toggle(
          l.ember2247Byok,
          l.ember2247ByokSub,
          s.byokAssistantEnabled,
          (v) => s.byokAssistantEnabled = v,
        ),
        _open(
          l.ember2247ByokOpen,
          l.ember2247ByokOpenSub,
          ByokAssistantPage(xray: widget.xray),
        ),
        _toggle(
          l.ember2247Gomaxprocs,
          l.ember2247GomaxprocsSub,
          s.gomaxprocsCap,
          (v) => s.gomaxprocsCap = v,
        ),
      ],
    );
  }
}

/// Build 2260 panel: owner-picked ALL 15 smart features —
/// each gate DEFAULT OFF, wired to real behaviour
/// (smart_features_2260.dart, smart_features_2260_pages.dart).
class SmartFeatures2260Panel extends StatefulWidget {
  const SmartFeatures2260Panel({required this.xray});
  final XrayController xray;
  @override
  State<SmartFeatures2260Panel> createState() => _SmartFeatures2260PanelState();
}

class _SmartFeatures2260PanelState extends State<SmartFeatures2260Panel> {
  XraySettings get s => widget.xray.settings;

  Future<void> _save() async {
    // Build 2248 pattern: notify BEFORE the whole-store
    // write so the tapped control rebuilds in the tap frame.
    widget.xray.notifySettingsChanged();
    await widget.xray.save();
    if (mounted) setState(() {});
  }

  MapSettingRow _toggle(
    String label,
    String subtitle,
    bool value,
    void Function(bool) apply,
  ) {
    return MapSettingRow(
      label: label,
      subtitle: subtitle,
      trailing: MapToggle(
        value: value,
        onChanged: (v) async {
          apply(v);
          await _save();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return MapSettingsPanel(
      title: l.ember2260PanelTitle,
      children: [
        MapSettingRow(
          label: l.ember2260Open,
          subtitle: l.ember2260OpenSub,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SmartFeaturesPage(xray: widget.xray),
            ),
          ),
        ),
        _toggle(
          l.ember2260TimeMachine,
          l.ember2260TimeMachineSub,
          s.smartExitTimeMachine,
          (v) => s.smartExitTimeMachine = v,
        ),
        _toggle(
          l.ember2260Dna,
          l.ember2260DnaSub,
          s.smartConfigDna,
          (v) => s.smartConfigDna = v,
        ),
        _toggle(
          l.ember2260Guardian,
          l.ember2260GuardianSub,
          s.smartSilentGuardian,
          (v) => s.smartSilentGuardian = v,
        ),
        _toggle(
          l.ember2260BatteryGb,
          l.ember2260BatteryGbSub,
          s.smartBatteryPerGb,
          (v) => s.smartBatteryPerGb = v,
        ),
        _toggle(
          l.ember2260RouteMap,
          l.ember2260RouteMapSub,
          s.smartRouteMap,
          (v) => s.smartRouteMap = v,
        ),
        _toggle(
          l.ember2260RescueQr,
          l.ember2260RescueQrSub,
          s.smartRescueQr,
          (v) => s.smartRescueQr = v,
        ),
        _toggle(l.ember2260Isp, l.ember2260IspSub, s.smartIspMode, (v) {
          s.smartIspMode = v;
          // Build 2261 (A-M3): enabling re-arms auto-select.
          if (v) widget.xray.smartAutoSelectGateEnabled('ISP mode');
        }),
        _toggle(
          l.ember2260Graveyard,
          l.ember2260GraveyardSub,
          s.smartGraveyard,
          (v) => s.smartGraveyard = v,
        ),
        _toggle(l.ember2260CallSafe, l.ember2260CallSafeSub, s.smartCallSafe, (
          v,
        ) {
          s.smartCallSafe = v;
          if (v) {
            widget.xray.smartAutoSelectGateEnabled('Call-safe mode');
          }
        }),
        _toggle(
          l.ember2260GameLock,
          l.ember2260GameLockSub,
          s.smartGamePingLock,
          (v) => s.smartGamePingLock = v,
        ),
        _toggle(
          l.ember2260Weather,
          l.ember2260WeatherSub,
          s.smartConfigWeather,
          (v) => s.smartConfigWeather = v,
        ),
        _toggle(
          l.ember2260Stealth,
          l.ember2260StealthSub,
          s.smartStealthSchedule,
          (v) {
            s.smartStealthSchedule = v;
            if (v) {
              widget.xray.smartAutoSelectGateEnabled('Stealth schedule');
            }
          },
        ),
        _toggle(
          l.ember2260Passport,
          l.ember2260PassportSub,
          s.smartExitPassport,
          (v) => s.smartExitPassport = v,
        ),
        _toggle(
          l.ember2260Vault,
          l.ember2260VaultSub,
          s.smartOfflineVault,
          (v) => s.smartOfflineVault = v,
        ),
        _toggle(
          l.ember2260SubHeal,
          l.ember2260SubHealSub,
          s.smartSelfHealingSub,
          (v) => s.smartSelfHealingSub = v,
        ),
      ],
    );
  }
}
