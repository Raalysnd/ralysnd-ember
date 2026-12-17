/// Localized engine stage words (round-2, scan 63).
///
/// The platform state classes carry English `stageLabel` /
/// `phaseLabel` strings and the Aether native core publishes
/// English stage labels; showing them verbatim left the fa
/// UI with English status words. These helpers map the
/// machine stage (or the known native label) to the
/// localized word. Unknown native detail passes through
/// verbatim — it is diagnostic text, not a status word.
library;

import '../../aether/aether_platform.dart';
import '../../lantern/lantern_platform.dart';
import '../../l10n/app_localizations.dart';
import '../../openvpn/openvpn_platform.dart';
import '../../urnetwork/ur_platform.dart';

String lanternStageLabel(AppLocalizations l, LanternState state) =>
    switch (state.stage) {
      'starting' => l.emberStageStartingCore,
      'up' => l.statusConnected,
      'unproven' => l.emberShellTunnelUpNotProven,
      'error' => l.emberStageFailed,
      _ => state.running ? l.stateConnecting : l.emberShellNotConnected,
    };

String urStageLabel(AppLocalizations l, UrState state) => switch (state.stage) {
  'starting' => l.emberStageStartingCore,
  'up' => l.statusConnected,
  'error' => l.emberStageFailed,
  _ => state.running ? l.stateConnecting : l.emberShellNotConnected,
};

String openVpnPhaseLabel(AppLocalizations l, OpenVpnState state) =>
    switch (state.phase) {
      'connecting' => l.stateConnecting,
      'verifying' => l.emberStageVerifyingTunnel,
      'connected' => l.statusConnected,
      'reconnecting' => l.emberStageReconnecting,
      'error' => l.emberStageFailed,
      _ => state.running ? l.stateConnecting : l.emberShellNotConnected,
    };

/// The Aether native stage labels (AetherStage.label() in
/// AetherCore.kt) mapped to localized words. The exited
/// label carries its exit code.
String aetherStageLabel(AppLocalizations l, AetherState state) {
  final raw = state.stageLabel;
  final exited = RegExp(r'^Engine exited \(code (-?\d+)\)$').firstMatch(raw);
  if (exited != null) return l.emberStageEngineExited(exited.group(1)!);
  return switch (raw) {
    'Off' => l.emberStageOff,
    'Starting the engine' => l.emberStageStartingEngine,
    'Identity' => l.emberStageIdentity,
    'Checking the previous server' => l.emberStageCheckingPreviousServer,
    'Scanning for a server' => l.emberStageScanningForServer,
    'Server selected' => l.emberStageServerSelected,
    'Handshake' => l.emberStageHandshake,
    'Establishing the tunnel' => l.emberStageEstablishingTunnel,
    'Validating data flow' => l.emberStageValidatingDataFlow,
    'Connected' => l.statusConnected,
    'Dropped — reconnecting' => l.emberStageDroppedReconnecting,
    'Stopped' => l.emberStageStopped,
    'Failed' => l.emberStageFailed,
    'Engine crashed' => l.emberStageEngineCrashed,
    _ => raw,
  };
}
