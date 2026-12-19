import 'dart:async';

import 'package:flutter/services.dart';

/// The ralysnd Aether engines (build 2032): the owner's own
/// binary (libaether.so) taken as it is from the ralysnd app,
/// driven by the Kotlin AetherCore shim. Two slots:
///  - cfwarp: standalone WARP (WireGuard protocol), SOCKS 20870;
///  - masque: MASQUE / WireGuard / WARP-in-WARP, SOCKS 20810.
/// Stage names are the binary's own vocabulary, parsed natively
/// (the port of ralysnd's stage parser); nothing here invents
/// state — every field rides from the engine's real output.
class AetherState {
  const AetherState({
    this.engine = '',
    this.running = false,
    this.stage = 'idle',
    this.stageLabel = '',
    this.connected = false,
    this.server = '',
    this.rtt = '',
    this.profile = '',
    this.socksPort = 0,
    this.sinceMs = 0,
    this.error = '',
    this.identity = false,
    this.identityByProtocol = const {},
    this.engineValidated = false,
    this.identityRefused = false,
    this.probeTopReason = '',
    this.traceError = '',
    this.log = '',
  });

  factory AetherState.fromMap(Map<dynamic, dynamic> m) => AetherState(
    engine: (m['engine'] as String?) ?? '',
    running: m['running'] == true,
    stage: (m['stage'] as String?) ?? 'idle',
    stageLabel: (m['stageLabel'] as String?) ?? '',
    connected: m['connected'] == true,
    server: (m['server'] as String?) ?? '',
    rtt: (m['rtt'] as String?) ?? '',
    profile: (m['profile'] as String?) ?? '',
    socksPort: (m['socksPort'] as num?)?.toInt() ?? 0,
    sinceMs: (m['sinceMs'] as num?)?.toInt() ?? 0,
    error: (m['error'] as String?) ?? '',
    identity: m['identity'] == true,
    identityByProtocol: m['identityByProtocol'] is Map
        ? (m['identityByProtocol'] as Map).map(
            (k, v) => MapEntry(k.toString(), v == true),
          )
        : const {},
    engineValidated: m['engineValidated'] == true,
    identityRefused: m['identityRefused'] == true,
    probeTopReason: (m['probeTopReason'] as String?) ?? '',
    traceError: (m['traceError'] as String?) ?? '',
    log: (m['log'] as String?) ?? '',
  );

  final String engine;
  final bool running;

  /// idle | starting | identity | quickcheck | scan | selected |
  /// handshake | tunnel | validate | connected | reconnecting |
  /// stopped | failed | crashed
  final String stage;
  final String stageLabel;

  /// The engine's own word: its data plane validated / its
  /// SOCKS live (stage CONNECTED in ralysnd's semantics).
  final bool connected;

  /// The endpoint the engine selected ("host:port"), when said.
  final String server;

  /// The scan RTT the engine reported for the selection.
  final String rtt;

  /// The obfuscation profile in force, when the engine said.
  final String profile;
  final int socksPort;
  final int sinceMs;
  final String error;
  final bool identity;

  /// Build 2198 (audit High 8): per-protocol identity
  /// validity from the native side — wg needs the WG file,
  /// masque/mim the MASQUE cert pair, gool BOTH the MASQUE
  /// pair and its inner WG file. The old single [identity]
  /// bool was protocol-blind: any file carrying a device_id
  /// skipped registration for every protocol, so a wrong,
  /// corrupt or gool-inner-missing identity failed forever.
  final Map<String, bool> identityByProtocol;

  /// Whether a VALID identity for [protocol] exists. Falls
  /// back to [identity] only when the native side sent no
  /// per-protocol map (test doubles / older native).
  bool identityFor(String protocol) => identityByProtocol.isEmpty
      ? identity
      : identityByProtocol[protocol] == true;

  /// Build 2116 (B5-8): the engine validated this run's
  /// tunnel end-to-end and the validation is still fresh —
  /// the native data probe trusts it over a cold re-probe.
  final bool engineValidated;

  /// Build 2116 (B5-3): the engine refused the stored
  /// identity (cert/key mismatch or deregistration) — the
  /// failure surface names the Reset path when this is set.
  final bool identityRefused;

  /// The most common probe-failure reason from the scan.
  final String probeTopReason;

  /// Build 2115: the last trace fetch's failure, in the
  /// native side's own words ('' when the last trace landed).
  /// Before this build a failed trace was an opaque null.
  final String traceError;
  final String log;

  // Build 2213 (rescan 2212 C1): value equality so the
  // poller can skip notifyListeners on an unchanged tick
  // (the OpenVPN/Qeli/UR/Psiphon 2212 L7 shape — Aether
  // was the one poller left unguarded, rebuilding the
  // shell every tick, WARP slot included).
  @override
  bool operator ==(Object other) =>
      other is AetherState &&
      engine == other.engine &&
      running == other.running &&
      stage == other.stage &&
      stageLabel == other.stageLabel &&
      connected == other.connected &&
      server == other.server &&
      rtt == other.rtt &&
      profile == other.profile &&
      socksPort == other.socksPort &&
      sinceMs == other.sinceMs &&
      error == other.error &&
      identity == other.identity &&
      identityByProtocol.length == other.identityByProtocol.length &&
      identityByProtocol.entries.every(
        (e) => other.identityByProtocol[e.key] == e.value,
      ) &&
      engineValidated == other.engineValidated &&
      identityRefused == other.identityRefused &&
      probeTopReason == other.probeTopReason &&
      traceError == other.traceError &&
      log == other.log;

  @override
  int get hashCode => Object.hash(
    engine,
    running,
    stage,
    connected,
    server,
    sinceMs,
    error,
    identity,
    log,
  );

  bool get failed => stage == 'failed' || stage == 'crashed';
}

/// Build 2198 (audit Medium: noise/ECH/SNI/port validation):
/// the vocabularies the core actually accepts, enforced at
/// every Dart door (fromJson, copyWith) and again in Kotlin
/// buildEnv, so a value learned/typed/stored under one
/// protocol can never reach the core under another.
const aetherProtocols = {'masque', 'wg', 'gool', 'mim'};
const aetherScanModes = {
  'turbo',
  'balanced',
  'thorough',
  'stealth',
  'ironclad',
};
const aetherIpModes = {'v4', 'v6', 'both'};
const aetherTransports = {'auto', 'h3', 'h2'};

/// The noise values [protocol] understands: MASQUE's table
/// knows only 'firewall' ('' = that default); the other
/// protocols read the aethernoize set ('' = balanced).
Set<String> aetherNoizeValues(String protocol) => protocol == 'masque'
    ? const {'', 'firewall'}
    : const {'', 'off', 'light', 'balanced', 'aggressive'};

String aetherValidNoize(String protocol, String noize) =>
    aetherNoizeValues(protocol).contains(noize) ? noize : '';

/// ECH (engine docs): '' (off/default), 'auto', or a base64
/// ECH config. Anything else is dropped, never handed to
/// the core verbatim.
bool aetherValidEch(String ech) {
  if (ech.isEmpty || ech == 'auto') return true;
  if (ech.length < 16 || ech.length % 4 != 0) return false;
  return RegExp(r'^[A-Za-z0-9+/]+={0,2}$').hasMatch(ech);
}

/// A MASQUE SNI must be a plain hostname. '' means the
/// native probe picks. The filtered legacy default is
/// treated as unset everywhere (audit High 11).
bool aetherValidSni(String sni) =>
    sni.isEmpty ||
    (sni != 'www.cloudflare.com' &&
        sni.length <= 253 &&
        RegExp(
          r'^(?=.{1,253}$)([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$',
        ).hasMatch(sni.toLowerCase()));

/// A pinned peer must be host:port with a real port
/// (audit Medium: port validation) — IPv6 in brackets.
bool aetherValidPeer(String? peer) {
  if (peer == null || peer.isEmpty) return true;
  final m = RegExp(r'^(\[[0-9a-fA-F:]+\]|[^:\s]+):(\d{1,5})$')
      .firstMatch(peer.trim());
  if (m == null) return false;
  final port = int.tryParse(m.group(2)!);
  return port != null && port >= 1 && port <= 65535;
}

/// Options for one Aether run — the ralysnd AetherOptions subset
/// Ember's pages expose. Defaults mirror ralysnd's.
class AetherOptions {
  const AetherOptions({
    this.protocol = 'masque',
    this.scan = 'turbo',
    this.scanExplicit = false,
    this.ip = 'v4',
    this.transport = 'auto',
    this.transportExplicit = false,
    this.ech = '',
    this.sni = '',
    this.fragment = false,
    this.noize = '',
    this.keepalive = 25,
    this.peer,
  });

  /// masque | wg | gool | mim (the cfwarp slot always runs wg)
  final String protocol;

  /// turbo | balanced | thorough | stealth | ironclad
  final String scan;

  /// Whether [scan] was picked by the user on the page,
  /// as opposed to shipped as a default (build 2164,
  /// WS-2(a)). The distinction is what the one-time
  /// migration below reads: through build 2163 the shipped
  /// WG-face default was 'turbo', so a stored 'turbo'
  /// without this marker cannot be told apart from the old
  /// default.
  final bool scanExplicit;

  /// v4 | v6 | both
  final String ip;

  /// h3 | h2 | auto — the MASQUE carrier transport. 'auto'
  /// (the default since build 2083) walks the carrier ladder
  /// natively in ONE connect (MasqueRung: H3 → H2 → H2+
  /// fragment → H2+semi-python+fragment → H2+semi-python+
  /// tlshello), each rung proven by real data before the
  /// TUN, and remembers the rung that carried data per
  /// network. An explicit 'h3'/'h2' stays a single-carrier
  /// connect and learns nothing.
  final String transport;

  /// Whether [transport] was picked by the user on the page,
  /// as opposed to shipped as a default (build 2083). The
  /// distinction is what the one-time migration below reads:
  /// through build 2082 the shipped default was 'h3', so a
  /// stored 'h3' without this marker cannot be told apart
  /// from the old default.
  final bool transportExplicit;

  /// The ECH setting handed to the engine (AETHER_ECH):
  /// '' = the engine's own default. Build 2116 (A-02):
  /// the Kotlin side has read this argument all along
  /// (AetherRunOptions.ech → buildEnv) — the Dart options
  /// simply never carried or sent it, so it was always ''.
  final String ech;

  /// The MASQUE TLS server name (build 2197):
  /// AETHER_MASQUE_SNI. '' = the native SNI probe picks
  /// the fastest answering candidate (chatgpt.com
  /// first); a set value is probed first. The old core
  /// default www.cloudflare.com is filtered and never
  /// inherited.
  final String sni;
  final bool fragment;

  /// '' = the engine default (firewall for MASQUE, balanced else)
  final String noize;
  final int keepalive;

  /// A pinned endpoint "host:port" (disables the scan's choice)
  final String? peer;

  /// The channel map, normalized at the door (build 2198):
  /// a directly-constructed options object bypasses
  /// copyWith/fromJson, so the wire values are re-validated
  /// here — invalid noise/ECH/SNI/peer never reach Kotlin.
  Map<String, Object?> toMap(String engine) => {
    'engine': engine,
    'protocol': aetherProtocols.contains(protocol) ? protocol : 'masque',
    'scan': aetherScanModes.contains(scan) ? scan : 'turbo',
    'ip': aetherIpModes.contains(ip) ? ip : 'v4',
    'transport': aetherTransports.contains(transport) ? transport : 'auto',
    'ech': protocol != 'wg' ? ech : '',
    'sni': aetherValidSni(sni.trim().toLowerCase())
        ? sni.trim().toLowerCase()
        : '',
    // Fragment is an H2 first-flight shape; on H3/auto it
    // is inert and must not be sent as if it applied
    // (audit Low).
    'fragment': fragment && transport == 'h2',
    'noize': noize,
    'keepalive': keepalive.clamp(5, 120),
    if (peer != null && peer!.isNotEmpty && aetherValidPeer(peer)) 'peer': peer,
  };

  Map<String, dynamic> toJson() => {
    'protocol': protocol,
    'scan': scan,
    'scanExplicit': scanExplicit,
    'ip': ip,
    'transport': transport,
    'transportExplicit': transportExplicit,
    'ech': ech,
    'sni': sni,
    'fragment': fragment,
    'noize': noize,
    'keepalive': keepalive,
    if (peer != null) 'peer': peer,
  };

  factory AetherOptions.fromJson(Map<String, dynamic> j) {
    String pick(String key, Set<String> allowed, String fallback) {
      final v = j[key];
      return v is String && allowed.contains(v) ? v : fallback;
    }

    final protocol = pick('protocol', aetherProtocols, 'masque');
    final ech = (j['ech'] as String?) ?? '';
    final sni = ((j['sni'] as String?) ?? '').trim().toLowerCase();
    final peer = j['peer'] as String?;
    return AetherOptions(
      protocol: protocol,
      scan: pick('scan', aetherScanModes, 'turbo'),
      scanExplicit: j['scanExplicit'] == true,
      ip: pick('ip', aetherIpModes, 'v4'),
      transport: pick('transport', aetherTransports, 'auto'),
      transportExplicit: j['transportExplicit'] == true,
      // Stored ECH is preserved verbatim (owner guard
      // 2026-12-16: never silently swap a value a working
      // connect may be using); new values are validated in
      // copyWith/the editor. On wg it is simply not sent.
      ech: ech,
      sni: aetherValidSni(sni) ? sni : '',
      fragment: j['fragment'] == true,
      // Stored noise preserved verbatim for the same
      // reason; the pages now DISPLAY the actual value
      // instead of 'Default' (audit Medium), and a protocol
      // switch clears an incompatible pick (copyWith).
      noize: (j['noize'] as String?) ?? '',
      keepalive: ((j['keepalive'] as num?)?.toInt() ?? 25).clamp(5, 120),
      peer: aetherValidPeer(peer) ? peer : null,
    );
  }

  AetherOptions copyWith({
    String? protocol,
    String? scan,
    bool? scanExplicit,
    String? ip,
    String? transport,
    bool? transportExplicit,
    String? ech,
    String? sni,
    bool? fragment,
    String? noize,
    int? keepalive,
    String? peer,
    bool clearPeer = false,
  }) {
    // Build 2198: normalize the RESULTING combination — a
    // protocol switch must not carry the old protocol's
    // noise/ECH vocabulary into the new one (the UI showed
    // 'Default' while the core ran the other value).
    final nextProtocol = aetherProtocols.contains(protocol ?? this.protocol)
        ? (protocol ?? this.protocol)
        : this.protocol;
    final nextEch = ech ?? this.ech;
    final nextSni = (sni ?? this.sni).trim().toLowerCase();
    final nextPeer = clearPeer ? null : (peer ?? this.peer);
    return AetherOptions(
      protocol: nextProtocol,
      scan: aetherScanModes.contains(scan ?? this.scan)
          ? (scan ?? this.scan)
          : this.scan,
      scanExplicit: scanExplicit ?? this.scanExplicit,
      ip: aetherIpModes.contains(ip ?? this.ip) ? (ip ?? this.ip) : this.ip,
      transport: aetherTransports.contains(transport ?? this.transport)
          ? (transport ?? this.transport)
          : this.transport,
      transportExplicit: transportExplicit ?? this.transportExplicit,
      ech: nextProtocol == 'wg'
          ? ''
          : (ech != null && !aetherValidEch(nextEch) ? '' : nextEch),
      sni: aetherValidSni(nextSni) ? nextSni : '',
      fragment: fragment ?? this.fragment,
      // A protocol switch (or a fresh noise pick) must not
      // carry the other protocol's vocabulary; an untouched
      // stored value stands (owner guard).
      noize: (protocol != null && protocol != this.protocol) || noize != null
          ? aetherValidNoize(nextProtocol, noize ?? this.noize)
          : this.noize,
      keepalive: (keepalive ?? this.keepalive).clamp(5, 120),
      peer: aetherValidPeer(nextPeer) ? nextPeer : null,
    );
  }
}

/// Build 2083: the one-time transport migration for stored
/// options (applied by AetherController.load and persisted
/// there). Through build 2082 the shipped MASQUE transport
/// default was 'h3', and the options file cannot tell a
/// stored default from an explicit HTTP/3 pick — so an
/// unmarked 'h3' is read as the old default and lands on
/// 'auto', the new default (whose ladder tries HTTP/3
/// first anyway, and remembers what worked). An unmarked
/// 'h2' can only be an explicit pick — 'h2' was never a
/// default — so it is marked explicit and honored. Anything
/// already marked, and 'auto' itself, stands as stored.
/// Returns the same instance when nothing changes.
AetherOptions migrateMasqueTransport(AetherOptions o) {
  if (o.transportExplicit) return o;
  if (o.transport == 'h3') return o.copyWith(transport: 'auto');
  if (o.transport == 'h2') return o.copyWith(transportExplicit: true);
  return o;
}

/// Build 2164 (WS-2(a)): the one-time WG scan-mode
/// migration for stored options (applied by
/// AetherController.load and setOptions, like
/// [migrateMasqueTransport]). Through build 2163 the
/// shipped WG-face scan default was 'turbo' — a
/// first-handshake-responder race that crowns the fastest
/// handshaker with no ranking and no data check
/// (diagnosis-round2-2163 §B.3). 'ironclad' is the only
/// mode whose crown gate is a per-candidate real
/// through-tunnel transfer, so an UNMARKED stored 'turbo'
/// on a WireGuard-protocol run — indistinguishable from
/// the old shipped default — lands on 'ironclad'. An
/// explicit 'turbo' pick (the pages mark picks with
/// [AetherOptions.scanExplicit]) stands, as does any
/// other mode and any non-WG protocol. Returns the same
/// instance when nothing changes.
AetherOptions migrateWgScanMode(AetherOptions o) {
  if (o.protocol == 'wg' && !o.scanExplicit && o.scan == 'turbo') {
    return o.copyWith(scan: 'ironclad');
  }
  return o;
}

/// Build 2083: the MASQUE carrier ladder's time arithmetic.
/// The native walk has its own bound (AetherSlot's
/// ladderTotalMs, the same numbers); this is the Dart
/// backstop for the platform call — the native side answers
/// first in every expected case, and the backstop only
/// guards a wedged call, after which the connect tears the
/// engine down. A bound, not an expectation: a dead rung
/// ends at its ~45 s scan-cycle signal natively, so a cold
/// first connect on a filtered line normally resolves in a
/// few minutes.
int masqueScanDeadlineMs(String scan) => switch (scan) {
  'turbo' => 45000,
  'balanced' => 120000,
  'thorough' => 300000,
  'stealth' => 180000,
  'ironclad' => 180000,
  _ => 180000,
};

/// Identity/handshake/validation headroom after a scan.
const int masqueRungHeadroomMs = 45000;

/// Trace + data-proof allowance inside one rung's total.
const int masqueProofAllowanceMs = 135000;

/// The rungs the ladder walks (MasqueRung, native side).
const int masqueLadderRungCount = 5;

/// The Dart backstop for one masque-auto connect.
/// Build 2205 (scan 31): the native walk's budget check
/// runs BETWEEN rungs, so a rung started just inside the
/// total can overshoot by its own wait + proofs, and the
/// SNI probe rides before the walk — the old "+60 s
/// slack" timed out first and tore down a ladder that
/// was still inside its native bound (teardown then
/// queued behind it). The backstop now covers the
/// native total + one rung's proof allowance + probe/
/// channel slack, so native always answers first.
Duration masqueAutoConnectTimeout(String scan) => Duration(
  milliseconds:
      masqueLadderRungCount *
          (masqueScanDeadlineMs(scan) +
              masqueRungHeadroomMs +
              masqueProofAllowanceMs) +
      masqueProofAllowanceMs +
      60000,
);

/// Build 2164 (adversarial review M-1): the WG face's
/// engine-connected wait — ONE scan's real bound (the
/// scan deadline + handshake headroom + the same 60 s
/// channel slack the ladder total carries), NOT
/// [masqueAutoConnectTimeout]'s 5-rung ladder total. A WG
/// run walks no rungs: it has exactly one scan (ironclad's
/// core deadline is 180 s), and its proof allowance lives
/// in the 240 s hunt window, not here. For ironclad this
/// is 285 s; the 5-rung formula gave ~31 min for the same
/// wait, which the review rejected.
Duration wgEngineConnectedTimeout(String scan) => Duration(
  milliseconds: masqueScanDeadlineMs(scan) + masqueRungHeadroomMs + 60000,
);

/// The platform-channel surface of the Aether engines
/// (MainActivity's aether* and socksTun* cases).
class AetherPlatform {
  static const _channel = MethodChannel('app/android');

  static const int cfwarpSocksPort = 20870;
  static const int masqueSocksPort = 20810;

  static Future<bool> start(String engine, AetherOptions options) async {
    try {
      return await _channel
              .invokeMethod<bool>('aetherStart', options.toMap(engine))
              .timeout(const Duration(seconds: 60)) ??
          false;
    } on TimeoutException {
      // 2205r3 (R2-2/R2-17): cancel the queued/late start
      // (stop receipt bumps the native generation).
      try {
        await stop(engine);
      } catch (_) {}
      return false;
    }
  }

  /// Build 2083: the MASQUE carrier ladder — ONE native
  /// call that walks the rungs (engine start → CONNECTED →
  /// warp trace → data proof per rung) until one carries
  /// data, remembering the winner per network. On success
  /// the engine is left running and proven; the caller
  /// raises the TUN. Blocking on the platform side for the
  /// whole walk; the caller bounds it with
  /// [masqueAutoConnectTimeout]. Returns the verdict map
  /// ({ok, carrier, label} or {ok: false, error}); null
  /// when the platform call itself failed.
  static Future<Map<String, dynamic>?> connectMasque(
    String engine,
    AetherOptions options,
  ) async {
    // 2205r3 (R2-17): bounded by the ladder backstop
    // formula — native answers first in expected cases.
    final m = await _channel
        .invokeMapMethod<dynamic, dynamic>(
          'aetherConnectMasque',
          options.toMap(engine),
        )
        .timeout(masqueAutoConnectTimeout(options.scan));
    if (m == null) return null;
    return m.map((k, v) => MapEntry(k.toString(), v));
  }

  /// Build 2205 (scan 79): bounded — a hung platform stop
  /// must not hang the disconnect future forever. The
  /// throw is the caller's signal the stop is unproven.
  static Future<void> stop(String engine) => _channel
      .invokeMethod<void>('aetherStop', {'engine': engine})
      .timeout(const Duration(seconds: 15));

  static Future<AetherState> state(String engine) async {
    // Build 2116 (AB-11): a channel throw here used to
    // escape into the controller's refresh() — an
    // unhandled async error and a card frozen on its last
    // state. A state read that cannot be answered reads
    // as stopped, the Warp/Sidecar treatment.
    try {
      return await stateStrict(engine);
    } catch (_) {
      return const AetherState();
    }
  }

  /// 2205r2 (5): stop-confirmation read — throws on a
  /// failed read instead of reading as stopped.
  static Future<AetherState> stateStrict(String engine) async {
    final m = await _channel
        .invokeMapMethod<dynamic, dynamic>('aetherState', {'engine': engine})
        .timeout(const Duration(seconds: 10));
    if (m == null) throw StateError('aether state unavailable');
    return AetherState.fromMap(m);
  }

  /// Blocking on the platform side (the registration ladder):
  /// makes an identity when the slot has none. Returns the
  /// platform's outcome line.
  static Future<String> ensureIdentity(String engine, String protocol) async =>
      await _channel
          .invokeMethod<String>('aetherEnsureIdentity', {
            'engine': engine,
            'protocol': protocol,
          })
          .timeout(const Duration(minutes: 10)) ??
      '';

  static Future<void> resetIdentity(String engine) => _channel
      .invokeMethod<void>('aetherResetIdentity', {'engine': engine})
      .timeout(const Duration(seconds: 30));

  /// One Cloudflare trace through the slot's SOCKS (the cfwarp
  /// connect proof and both pages' exit card). Null on failure.
  static Future<Map<String, String>?> trace(String engine) async {
    // Build 2205 (scan 41): a trace CHANNEL error is a
    // silent trace (null), never a connect-killing throw
    // — the data proof is the gate, the trace advisory.
    try {
      final m = await _channel
          .invokeMapMethod<dynamic, dynamic>('aetherTrace', {'engine': engine})
          .timeout(const Duration(seconds: 30));
      if (m == null) return null;
      return m.map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (_) {
      return null;
    }
  }

  /// Real transfers through the slot's SOCKS (build 2080, the
  /// CfDataProbe port): HTTP 204, HTTPS 204, an exact-byte
  /// download and an echoed upload, all through the tunnel's
  /// own proxy. Returns the native verdict map ({ok, detail,
  /// ms}); null when the platform call itself failed. Blocking
  /// on the platform side (up to ~45 s).
  static Future<Map<String, dynamic>?> dataProbe(String engine) async {
    try {
      final m = await _channel
          .invokeMapMethod<dynamic, dynamic>('aetherDataProbe', {
            'engine': engine,
          })
          .timeout(const Duration(seconds: 60));
      if (m == null) return null;
      return m.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {
      return null;
    }
  }

  /// Raises (or drops) the device TUN against a slot's SOCKS —
  /// the generic XrayVpnService SOCKS mode, VPN consent included.
  static Future<void> setTun({
    required bool on,
    required String name,
    required int socksPort,
    required String engine,
    required int mtu,
    String dns = '1.1.1.1',
    bool ipv6 = true,
    bool killSwitch = false,
  }) => _channel
      .invokeMethod<void>('socksTunSetOn', {
        'on': on,
        'name': name,
        'dns': dns,
        'ipv6': ipv6,
        'mtu': mtu,
        'socksPort': socksPort,
        'engine': engine,
        // Build 2097 (post-2096 audit C7): the native handler
        // has read this argument since build 2063 — the Dart
        // side simply never sent it, so the Settings kill
        // switch silently did nothing for the WARP/MASQUE
        // (Aether) tunnels while its copy promised coverage.
        'killSwitch': killSwitch,
      })
      .timeout(const Duration(minutes: 3)); // consent wait included

  /// The TUN service's session state (shared with the V2Ray
  /// engine's bridge reads: running, name, sinceMs, up, down).
  static Future<Map<String, dynamic>> tunState() async {
    // Build 2205 (scan 40): never throws into the poller.
    try {
      final m = await _channel
          .invokeMapMethod<dynamic, dynamic>('xrayState')
          .timeout(const Duration(seconds: 10));
      if (m == null) return const {};
      return m.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {
      return const {};
    }
  }
}
