/// Build 2230 — owner pick 2026-12-22 (13 of top-15), batch 1:
/// #1 fail-closed profile apply (FlClash v0.9.7), #2 exit-never-
/// dialed-direct entry mode (WayOut v0.9.19-beta), #13 strict
/// Android DNS interception (ArcadiaPlus v1.1.3). Pure half:
/// config post-processing + policy decisions. Every gate is
/// DEFAULT OFF in XraySettings; off = byte-identical config.
library;

/// #1: retarget every routing rule whose outboundTag names no
/// emitted outbound to the blackhole 'block' outbound, and make
/// sure 'block' exists. Returns the retargeted tags (for the
/// journal; names only, never credentials). Mutates [config]
/// (a fresh builder map) in place.
List<String> failClosedRetarget(Map<String, dynamic> config) {
  final outbounds = config['outbounds'];
  if (outbounds is! List) return const [];
  final tags = <String>{
    for (final o in outbounds)
      if (o is Map && o['tag'] is String) o['tag'] as String,
  };
  final routing = config['routing'];
  if (routing is! Map) return const [];
  final rules = routing['rules'];
  if (rules is! List) return const [];
  final retargeted = <String>[];
  for (final r in rules) {
    if (r is! Map) continue;
    final tag = r['outboundTag'];
    if (tag is String && tag.isNotEmpty && !tags.contains(tag)) {
      r['outboundTag'] = 'block';
      retargeted.add(tag);
    }
  }
  if (retargeted.isNotEmpty && !tags.contains('block')) {
    outbounds.add({
      'tag': 'block',
      'protocol': 'blackhole',
      'settings': {
        'response': {'type': 'http'},
      },
    });
  }
  return retargeted;
}

/// #13: DNS interception modes (ArcadiaPlus shape): 'auto' =
/// today's behaviour exactly, 'hijack' = every port-53 flow in
/// the tunnel is redirected to the core DNS module (dns-out),
/// 'disabled' = no port-53 redirect even when fakeDNS is on.
/// 'native' in the reference means the platform resolver; on
/// Android Ember cannot set the system Private DNS, so the
/// honest mapping is 'auto' and no fake native mode is offered.
const dnsInterceptModes = <String>['auto', 'hijack', 'disabled'];

String normalizeDnsInterceptMode(String v) =>
    dnsInterceptModes.contains(v) ? v : 'auto';

/// Apply [mode] to a built tunnel [config] in place. Hijack adds
/// the dns-out outbound (if absent) and a port-53 rule ahead of
/// user rules but behind the api rule; disabled removes any
/// port-53 -> dns-out rule the builder emitted. Auto: no-op.
void applyDnsInterceptMode(Map<String, dynamic> config, String mode) {
  final m = normalizeDnsInterceptMode(mode);
  if (m == 'auto') return;
  final routing = config['routing'];
  if (routing is! Map) return;
  final rules = routing['rules'];
  if (rules is! List) return;
  bool isDnsRedirect(Object? r) =>
      r is Map && r['outboundTag'] == 'dns-out' && '${r['port']}' == '53';
  if (m == 'disabled') {
    rules.removeWhere(isDnsRedirect);
    return;
  }
  // hijack
  final outbounds = config['outbounds'];
  if (outbounds is List &&
      !outbounds.any((o) => o is Map && o['tag'] == 'dns-out')) {
    outbounds.add({
      'tag': 'dns-out',
      'protocol': 'dns',
      'settings': {'nonIPQuery': 'skip'},
    });
  }
  if (!rules.any(isDnsRedirect)) {
    final apiIdx = rules.indexWhere(
      (r) => r is Map && r['outboundTag'] == 'api',
    );
    final inbounds = config['inbounds'];
    final hasBrowser =
        inbounds is List &&
        inbounds.any((i) => i is Map && i['tag'] == 'browser');
    rules.insert(apiIdx >= 0 ? apiIdx + 1 : 0, {
      'type': 'field',
      'inboundTag': ['socks', 'http', if (hasBrowser) 'browser'],
      'port': '53',
      'network': 'tcp,udp',
      'outboundTag': 'dns-out',
    });
  }
}

/// #2: the entry-first decision. When the gate is on, a session
/// may only dial its exit through the WARP entry; a sidecar-
/// served profile (whose dialer is the sidecar, unchainable)
/// is refused instead of dialed direct.
enum ExitEntryDecision { direct, viaWarpEntry, refuseSidecar }

ExitEntryDecision exitEntryDecision({
  required bool gateOn,
  required bool sidecarServed,
}) {
  if (!gateOn) return ExitEntryDecision.direct;
  if (sidecarServed) return ExitEntryDecision.refuseSidecar;
  return ExitEntryDecision.viaWarpEntry;
}
