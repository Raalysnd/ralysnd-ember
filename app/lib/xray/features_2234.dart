/// Build 2234 — owner pick 2026-12-22, batch 3: #5
/// stall-triggered server switch (Kova), #6 bridge
/// traffic-proof fallback (NymVPN), #9 per-node automatic
/// engine bridging (Kova/Noctis), #10 hot-swap outbounds
/// while the core runs (podkop-engine). Pure half. Every
/// gate DEFAULT OFF; off = today's behaviour exactly.
library;

import 'singbox_config.dart';
import 'xray_models.dart';
import 'zapret_args.dart';

/// #5: active-probe stall decision. The passive stall
/// failover (feature #12) watches counters; this one probes
/// through the tunnel on a cadence and switches only after
/// [stallProbeFailLimit] consecutive failed probes, so a
/// single slow answer never moves a session.
const stallProbeIntervalMs = 60000;
const stallProbeFailLimit = 2;

bool stallProbeDue({
  required bool gateOn,
  required bool running,
  required bool foreground,
  required bool proven,
  required int nowMs,
  required int lastProbeMs,
}) =>
    gateOn &&
    running &&
    foreground &&
    proven &&
    nowMs - lastProbeMs >= stallProbeIntervalMs;

/// #6: the bridge transports tried in order when a session
/// connects but carries no traffic — the proven ciadpi
/// desync strategies (build 2127). Returns the next strategy
/// after [current] ('' = none tried yet), or '' when the
/// sequence is exhausted (the session then stays up
/// unproven, exactly as today — never torn down).
String nextBridgeTransport(String current) {
  if (current.isEmpty) return zapretCandidateIds.first;
  final i = zapretCandidateIds.indexOf(current);
  if (i < 0 || i + 1 >= zapretCandidateIds.length) return '';
  return zapretCandidateIds[i + 1];
}

/// #9: split a mixed balancer group into core-served members
/// and sing-box-served members that need bridging. Only
/// protocols the sing-box sidecar serves are bridged; other
/// sidecar engines (Mieru/Sudoku/TrustTunnel/Concord) keep
/// their own session path and are reported, not bridged.
({List<Profile> core, List<Profile> bridged, List<Profile> unbridged})
splitBalancerMembers(List<Profile> members) {
  final core = <Profile>[];
  final bridged = <Profile>[];
  final unbridged = <Profile>[];
  for (final m in members) {
    if (m.protocol.servedBySingBox) {
      bridged.add(m);
    } else if (m.protocol.supportedByCore) {
      core.add(m);
    } else {
      unbridged.add(m);
    }
  }
  return (core: core, bridged: bridged, unbridged: unbridged);
}

/// #9: one sing-box config carrying every bridged member as
/// its own outbound under a urltest group — the front core
/// (Xray balancer) sees one SOCKS outbound aimed at this
/// sidecar, and sing-box picks the answering node. Each
/// member's outbound is the exact shape buildSingBoxConfig
/// emits for a solo session, retagged. Members whose solo
/// config carries extra outbounds (ShadowTLS front) are
/// skipped and counted in [skipped].
({Map<String, dynamic>? config, int skipped}) buildBridgedSingBoxConfig(
  List<Profile> members, {
  String logLevel = 'warning',
  String inboundUser = '',
  String inboundPass = '',
}) {
  final outbounds = <Map<String, dynamic>>[];
  Map<String, dynamic>? base;
  var skipped = 0;
  for (final m in members) {
    final solo = buildSingBoxConfig(
      m,
      logLevel: logLevel,
      inboundUser: inboundUser,
      inboundPass: inboundPass,
    );
    final soloOutbounds = solo['outbounds'];
    if (soloOutbounds is! List || soloOutbounds.length != 1) {
      skipped++;
      continue;
    }
    base ??= solo;
    final outbound = Map<String, dynamic>.from(soloOutbounds.first as Map);
    outbound['tag'] = 'node-${outbounds.length}';
    outbounds.add(outbound);
  }
  if (outbounds.isEmpty || base == null) {
    return (config: null, skipped: skipped);
  }
  final config = Map<String, dynamic>.from(base);
  config['outbounds'] = [
    {
      'type': 'urltest',
      'tag': 'proxy',
      'outbounds': [for (final o in outbounds) o['tag']],
      'url': 'https://www.gstatic.com/generate_204',
      'interval': '3m',
      'tolerance': 50,
    },
    ...outbounds,
  ];
  config['route'] = {'final': 'proxy'};
  return (config: config, skipped: skipped);
}

/// #10: hot-swap eligibility after a subscription refresh —
/// the live session belongs to the refreshed subscription
/// and the core (not a sidecar/bridge/WARP session) carries
/// it, so replacing its outbounds in place is meaningful.
bool hotSwapDue({
  required bool gateOn,
  required bool running,
  required bool connecting,
  required String sessionSubscriptionId,
  required String refreshedSubscriptionId,
  required bool sidecarSession,
}) =>
    gateOn &&
    running &&
    !connecting &&
    !sidecarSession &&
    sessionSubscriptionId.isNotEmpty &&
    sessionSubscriptionId == refreshedSubscriptionId;
