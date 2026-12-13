/// The Proton engine's controller (build 2193, mode 9),
/// URnetwork-shaped: owns sign-in state, the free server list,
/// per-server ping, and connect/disconnect over ONE managed
/// WireGuard profile in the Xray store.
///
/// Decisions (build2193-progress.md):
/// - Exactly one managed `proton-<physicalId>` profile exists
///   at a time, so the WireGuard peer-group walk
///   (`wgGroupKey`) is a singleton: a failed connect NEVER
///   silently walks to another Proton server. The user picks.
/// - Session tokens and the WG seed/certificate live ONLY in
///   the SecretStore vault. The options JSON holds labels and
///   the selected server — no secrets. The password is never
///   persisted and never logged.
/// - Nothing auto-connects. Sign-in, server refresh, ping and
///   connect are all explicit user actions.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../atomic_json_store.dart';
import '../core/android_core.dart';
import '../xray/wg_probe.dart';
import '../xray/xray_controller.dart';
import '../xray/xray_models.dart';
import 'proton_client.dart';
import 'proton_crypto.dart';

const protonSessionVaultKey = 'proton_session_v1';
const protonWgVaultKey = 'proton_wg_v1';
const protonProfilePrefix = 'proton-';
const protonSubscriptionTag = 'proton';

bool isProtonProfileId(String? id) =>
    id != null && id.startsWith(protonProfilePrefix);
bool isProtonProfile(Profile? p) =>
    p != null &&
    (isProtonProfileId(p.id) || p.subscriptionId == protonSubscriptionTag);

/// Builds the managed WireGuard profile for one Proton physical
/// server (pure, tested). Plain WG, obfuscation off.
Profile buildProtonProfile({
  required ProtonLogical logical,
  required ProtonPhysical physical,
  required String endpointIp,
  required String wgPrivateKeyBase64,
  required ProtonCertificate cert,
}) {
  final addresses = <String>[
    if (cert.ipv4.isNotEmpty)
      cert.ipv4.contains('/') ? cert.ipv4 : '${cert.ipv4}/32',
    if (cert.ipv6.isNotEmpty)
      cert.ipv6.contains('/') ? cert.ipv6 : '${cert.ipv6}/128',
  ];
  final label = [
    if (logical.city.isNotEmpty) logical.city,
    logical.exitCountry,
    logical.name,
  ].where((s) => s.isNotEmpty).join(' · ');
  return Profile(
    id: '$protonProfilePrefix${physical.id}',
    name: 'Proton $label',
    protocol: Protocol.wireguard,
    address: endpointIp,
    port: 51820,
    secretKey: wgPrivateKeyBase64,
    peerPublicKey: physical.x25519PublicKey,
    localAddress: addresses.join(','),
    wgAllowedIPs: '0.0.0.0/0,::/0',
    wgDns: cert.dns.join(','),
    keepAlive: 25,
    subscriptionId: protonSubscriptionTag,
  );
}

enum ProtonLoginStage { idle, working, captcha, twoFactor, done, failed }

class ProtonController extends ChangeNotifier {
  ProtonController({ProtonClient Function()? clientFactory})
    : _clientFactory = clientFactory ?? (() => ProtonClient());

  final ProtonClient Function() _clientFactory;
  ProtonClient get _client => _clientFactory();

  /// Set by the shell (the shared Xray carrier).
  XrayController? xray;

  /// Arbitration hook, set by the shell: stop every other
  /// engine before Proton connects.
  Future<void> Function()? stopOtherEngine;

  bool Function() killSwitchEnabled = () => false;

  // Vault seams (tests).
  Future<bool> Function(String key, String value) secretStore =
      SecretStore.store;
  Future<String?> Function(String key) secretLoad = SecretStore.load;
  Future<void> Function(String key) secretDelete = SecretStore.delete;

  /// Options file override (tests); production derives it from
  /// the data dir like the URnetwork controller.
  File? optionsFileOverride;

  bool _foreground = true;
  void setForeground(bool value) => _foreground = value;
  bool get foreground => _foreground;

  // ---- account state ----
  bool signedIn = false;
  String username = '';
  String planName = '';
  int maxTier = 0;
  int maxConnect = 1;
  ProtonSession? _session;

  ProtonLoginStage loginStage = ProtonLoginStage.idle;
  String? lastError;
  String? storeError;

  ProtonPendingLogin? _pending;
  ProtonSession? _twoFactorSession;
  String? get captchaWebUrl => _pending?.captchaWebUrl;
  String? get captchaUid => _pending?.anonUid;

  // ---- servers ----
  List<ProtonLogical> logicals = const [];
  bool serversLoading = false;
  String? serversError;
  String selectedLogicalId = '';
  String selectedPhysicalId = '';
  String selectedLabel = '';
  String selectedCountry = '';

  /// physicalId → handshake ms, -1 = failed.
  final Map<String, int> pings = {};
  final Set<String> pinging = {};

  bool _busy = false;
  bool get busy => _busy;
  bool get connecting => _busy && _connecting;
  bool _connecting = false;

  String _selectionBeforeProton = '';

  /// Bumped by disconnect() so a connect still in its
  /// certificate/resolve window (before the carrier starts)
  /// abandons instead of landing behind another engine.
  int _connectGen = 0;

  /// Bumped on sign-out / force-sign-out / cancel so an
  /// in-flight login or refresh landing afterwards cannot
  /// resurrect a session the user already ended.
  int _sessionEpoch = 0;
  int _loginGen = 0;

  /// Single-flight session refresh: parallel 401s share ONE
  /// refresh (refresh tokens rotate — two parallel refreshes
  /// invalidate each other and force a spurious sign-out).
  Future<ProtonSession>? _refreshInFlight;

  ProtonLogical? get selectedLogical {
    for (final l in logicals) {
      if (l.id == selectedLogicalId) return l;
    }
    return logicals.isEmpty ? null : logicals.first;
  }

  ProtonPhysical? get selectedPhysical {
    final logical = selectedLogical;
    if (logical == null) return null;
    for (final s in logical.onlineServers) {
      if (s.id == selectedPhysicalId) return s;
    }
    final online = logical.onlineServers;
    return online.isEmpty ? null : online.first;
  }

  /// Connected = the Xray carrier runs a Proton profile. The
  /// word keys on the carrier's own proof (the WG walk adopts
  /// only after through-tunnel traffic), never on "connect()
  /// returned".
  bool get connected {
    final x = xray;
    if (x == null) return false;
    return x.state.running && isProtonProfile(x.sessionProfile);
  }

  bool get sessionConnecting {
    final x = xray;
    if (x == null) return _connecting;
    return _connecting || (x.connecting && isProtonProfile(x.sessionProfile));
  }

  String get connectedLabel {
    final x = xray;
    final p = x?.sessionProfile;
    if (connected && p != null) return p.name;
    return selectedLabel;
  }

  Future<AtomicJsonStore> _optionsStore() async {
    final override = optionsFileOverride;
    if (override != null) return AtomicJsonStore(override);
    final filesDir = File(await AndroidCore.dataDir()).parent.path;
    return AtomicJsonStore(File('$filesDir/proton_options.json'));
  }

  Future<void> load() async {
    final epoch = _sessionEpoch;
    try {
      final doc = await (await _optionsStore()).read();
      if (doc != null) {
        username = (doc['username'] as String?) ?? '';
        planName = (doc['planName'] as String?) ?? '';
        maxTier = (doc['maxTier'] as num?)?.toInt() ?? 0;
        maxConnect = (doc['maxConnect'] as num?)?.toInt() ?? 1;
        selectedLogicalId = (doc['selectedLogicalId'] as String?) ?? '';
        selectedPhysicalId = (doc['selectedPhysicalId'] as String?) ?? '';
        selectedLabel = (doc['selectedLabel'] as String?) ?? '';
        selectedCountry = (doc['selectedCountry'] as String?) ?? '';
        _selectionBeforeProton =
            (doc['selectionBeforeProton'] as String?) ?? '';
      }
    } catch (_) {}
    try {
      final raw = await secretLoad(protonSessionVaultKey);
      if (epoch != _sessionEpoch) return; // signed in/out meanwhile
      if (raw != null) {
        _session = ProtonSession.fromJson(jsonDecode(raw));
        signedIn = _session != null;
      }
    } catch (_) {
      _session = null;
      signedIn = false;
    }
    notifyListeners();
  }

  Future<void> _persistOptions() async {
    try {
      final store = await _optionsStore();
      await store.write({
        'username': username,
        'planName': planName,
        'maxTier': maxTier,
        'maxConnect': maxConnect,
        'selectedLogicalId': selectedLogicalId,
        'selectedPhysicalId': selectedPhysicalId,
        'selectedLabel': selectedLabel,
        'selectedCountry': selectedCountry,
        'selectionBeforeProton': _selectionBeforeProton,
      });
      storeError = store.lastWriteError != null
          ? storeSaveFailedMessage
          : (storeError == storeSaveFailedMessage ? null : storeError);
    } catch (_) {}
  }

  Future<bool> _vaultSession(ProtonSession session) async {
    final ok = await secretStore(
      protonSessionVaultKey,
      jsonEncode(session.toJson()),
    );
    if (ok) _session = session;
    return ok;
  }

  // ---- sign-in ----

  /// Starts (or restarts) sign-in. On captcha, [loginStage]
  /// becomes captcha and the UI opens [captchaWebUrl]; the
  /// password stays in the UI's field and is passed again to
  /// [resumeAfterCaptcha] — it is never stored here.
  Future<void> login(String user, String password) async {
    if (_busy) return;
    if (user.trim().isEmpty || password.isEmpty) {
      loginStage = ProtonLoginStage.failed;
      lastError = 'Enter your Proton username and password first.';
      notifyListeners();
      return;
    }
    final gen = ++_loginGen;
    _busy = true;
    loginStage = ProtonLoginStage.working;
    lastError = null;
    notifyListeners();
    try {
      final payload = ProtonClient.challengePayload();
      final pending = ProtonPendingLogin(
        username: user.trim(),
        anonAccessToken: '',
        anonUid: '',
        challengePayload: payload,
      );
      _pending = pending;
      try {
        final anon = await _client.anonSession(payload);
        if (gen != _loginGen) return; // cancelled meanwhile
        _pending = ProtonPendingLogin(
          username: pending.username,
          anonAccessToken: anon.accessToken,
          anonUid: anon.uid,
          challengePayload: payload,
        );
      } on ProtonException catch (e) {
        if (e.isCaptcha) {
          pending.phase = 'sessions';
          pending.captchaWebUrl = e.captchaWebUrl;
          pending.captchaToken = e.captchaToken;
          loginStage = ProtonLoginStage.captcha;
          lastError = e.message;
          return;
        }
        rethrow;
      }
      if (gen != _loginGen) return;
      await _finishLogin(password, gen: gen);
    } on ProtonException catch (e) {
      if (gen == _loginGen) _loginFailed(e);
    } catch (_) {
      if (gen == _loginGen) {
        loginStage = ProtonLoginStage.failed;
        lastError = 'Proton sign-in failed unexpectedly. Try again.';
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _finishLogin(
    String password, {
    String? captchaToken,
    String captchaPhase = 'auth',
    int? gen,
  }) async {
    final pending = _pending!;
    final ProtonLoginOutcome outcome;
    try {
      outcome = await _client.login(
        pending,
        password,
        captchaToken: captchaToken,
        captchaPhase: captchaPhase,
      );
    } on ProtonException catch (e) {
      if (e.isCaptcha) {
        pending.phase = e.captchaPhase ?? 'auth';
        pending.captchaWebUrl = e.captchaWebUrl;
        pending.captchaToken = e.captchaToken;
        loginStage = ProtonLoginStage.captcha;
        lastError = e.message;
        return;
      }
      rethrow;
    }
    if (gen != null && gen != _loginGen) return; // cancelled
    switch (outcome) {
      case ProtonLoginNeeds2fa(:final session):
        _twoFactorSession = session;
        loginStage = ProtonLoginStage.twoFactor;
        lastError = null;
      case ProtonLoginDone(:final session):
        await _adoptSession(session, pending.username);
    }
  }

  /// Resumes after the captcha WebView returns a solved token.
  Future<void> resumeAfterCaptcha(String password, String solvedToken) async {
    final pending = _pending;
    if (_busy || pending == null) return;
    final gen = ++_loginGen;
    _busy = true;
    loginStage = ProtonLoginStage.working;
    lastError = null;
    notifyListeners();
    try {
      if (pending.phase == 'sessions') {
        final anon = await _client.anonSession(
          pending.challengePayload,
          captchaToken: solvedToken,
        );
        _pending = ProtonPendingLogin(
          username: pending.username,
          anonAccessToken: anon.accessToken,
          anonUid: anon.uid,
          challengePayload: pending.challengePayload,
        );
        if (gen != _loginGen) return;
        await _finishLogin(password, gen: gen);
      } else {
        await _finishLogin(
          password,
          captchaToken: solvedToken,
          captchaPhase: pending.phase,
          gen: gen,
        );
      }
    } on ProtonException catch (e) {
      if (e.kind == ProtonErrorKind.captchaExpired) {
        _pending = null;
      }
      _loginFailed(e);
    } catch (_) {
      loginStage = ProtonLoginStage.failed;
      lastError = 'Proton sign-in failed unexpectedly. Try again.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void cancelLogin() {
    _loginGen++;
    _pending = null;
    _twoFactorSession = null;
    loginStage = ProtonLoginStage.idle;
    lastError = null;
    notifyListeners();
  }

  Future<void> submitTwoFactor(String code) async {
    final session = _twoFactorSession;
    if (_busy || session == null) return;
    if (code.trim().isEmpty) {
      lastError = 'Enter the two-factor code from your authenticator app.';
      notifyListeners();
      return;
    }
    final gen = _loginGen;
    _busy = true;
    lastError = null;
    notifyListeners();
    try {
      final promoted = await _client.submit2fa(session, code);
      if (gen != _loginGen) return; // cancelled meanwhile
      _twoFactorSession = null;
      // The pending login's username wins — the persisted
      // label may belong to a PREVIOUS account.
      await _adoptSession(promoted, _pending?.username ?? username);
    } on ProtonException catch (e) {
      lastError = e.kind == ProtonErrorKind.wrongCredentials
          ? 'That two-factor code was rejected. Enter the current '
                'code from your authenticator app.'
          : e.message;
      loginStage = ProtonLoginStage.twoFactor;
    } catch (_) {
      lastError = 'The two-factor check failed unexpectedly. Try again.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void _loginFailed(ProtonException e) {
    if (loginStage == ProtonLoginStage.captcha) return;
    loginStage = ProtonLoginStage.failed;
    lastError = e.message;
  }

  Future<void> _adoptSession(ProtonSession session, String user) async {
    // Vault first, record second: if the vault write fails,
    // nothing is recorded as signed in.
    if (!await _vaultSession(session)) {
      loginStage = ProtonLoginStage.failed;
      lastError =
          'The secure vault refused the Proton session, so the '
          'sign-in was not kept.';
      return;
    }
    _sessionEpoch++;
    signedIn = true;
    username = user;
    _pending = null;
    loginStage = ProtonLoginStage.done;
    lastError = null;
    notifyListeners();
    await _persistOptions();
    await refreshAccountAndServers();
  }

  /// Runs [fn] with the session; on 401 refreshes ONCE and
  /// retries. A failed refresh force-signs-out locally.
  Future<T> _withSession<T>(
    Future<T> Function(ProtonSession session) fn,
  ) async {
    final session = _session;
    if (session == null) {
      throw const ProtonException(
        ProtonErrorKind.unauthorized,
        'Sign in to Proton first.',
      );
    }
    final epoch = _sessionEpoch;
    try {
      return await fn(session);
    } on ProtonException catch (e) {
      if (e.kind != ProtonErrorKind.unauthorized) rethrow;
      final ProtonSession refreshed;
      try {
        // Single-flight: parallel 401s share one refresh.
        refreshed = await (_refreshInFlight ??= _client
            .refresh(session)
            .whenComplete(() => _refreshInFlight = null));
      } on ProtonException {
        if (epoch == _sessionEpoch) await _forceLocalSignOut();
        throw const ProtonException(
          ProtonErrorKind.unauthorized,
          'The Proton session expired. Sign in again.',
        );
      }
      if (epoch != _sessionEpoch) {
        // Signed out while refreshing: never resurrect.
        throw const ProtonException(
          ProtonErrorKind.unauthorized,
          'Sign in to Proton first.',
        );
      }
      if (!await _vaultSession(refreshed)) {
        // Rotated tokens that cannot be vaulted would be
        // lost on restart while the old refresh token is
        // already invalidated server-side — say so honestly
        // instead of looping 401/refresh on every call.
        throw const ProtonException(
          ProtonErrorKind.server,
          'The secure vault refused the refreshed Proton '
          'session. Sign in again.',
        );
      }
      try {
        return await fn(refreshed);
      } on ProtonException catch (e2) {
        if (e2.kind == ProtonErrorKind.unauthorized && epoch == _sessionEpoch) {
          await _forceLocalSignOut();
        }
        rethrow;
      }
    }
  }

  Future<void> refreshAccountAndServers() async {
    if (!signedIn) return;
    serversLoading = true;
    serversError = null;
    notifyListeners();
    try {
      final info = await _withSession((s) => _client.accountInfo(s));
      maxTier = info.maxTier;
      maxConnect = info.maxConnect;
      planName = info.planName;
      logicals = await _withSession(
        (s) => _client.logicals(s, maxTier: maxTier),
      );
      if (logicals.isNotEmpty &&
          !logicals.any((l) => l.id == selectedLogicalId)) {
        // First load, or the selected server vanished from
        // the list: select a real one (the label must never
        // name a server that is no longer offered).
        _applySelection(logicals.first, logicals.first.onlineServers.first);
      }
      await _persistOptions();
    } on ProtonException catch (e) {
      serversError = e.message;
    } catch (_) {
      serversError = 'The Proton server list could not be loaded.';
    } finally {
      serversLoading = false;
      notifyListeners();
    }
  }

  void _applySelection(ProtonLogical logical, ProtonPhysical physical) {
    selectedLogicalId = logical.id;
    selectedPhysicalId = physical.id;
    selectedCountry = logical.exitCountry;
    selectedLabel = [
      if (logical.city.isNotEmpty) logical.city,
      logical.exitCountry,
      logical.name,
    ].where((s) => s.isNotEmpty).join(' · ');
  }

  Future<void> selectServer(
    ProtonLogical logical,
    ProtonPhysical physical,
  ) async {
    _applySelection(logical, physical);
    notifyListeners();
    await _persistOptions();
  }

  // ---- WG key + certificate (vault only) ----

  Future<({Uint8List seed, ProtonCertificate cert})> _ensureKeyAndCert() async {
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    try {
      final raw = await secretLoad(protonWgVaultKey);
      if (raw != null) {
        final m = (jsonDecode(raw) as Map).cast<String, Object?>();
        final seed = base64Decode((m['seed'] as String?) ?? '');
        final cert = ProtonCertificate(
          ipv4: (m['ipv4'] as String?) ?? '',
          ipv6: (m['ipv6'] as String?) ?? '',
          dns: ((m['dns'] as List?) ?? const []).whereType<String>().toList(),
          expirationTime: (m['expirationTime'] as num?)?.toInt() ?? 0,
          refreshTime: (m['refreshTime'] as num?)?.toInt() ?? 0,
        );
        final renewAt = cert.refreshTime > 0
            ? cert.refreshTime
            : cert.expirationTime;
        if (seed.length == 32 &&
            cert.ipv4.isNotEmpty &&
            (renewAt == 0 || nowSec < renewAt)) {
          return (seed: Uint8List.fromList(seed), cert: cert);
        }
      }
    } catch (_) {}
    // Fresh keypair on (re)registration — the reference shape.
    // A live tunnel keeps its old key until reconnect; this is
    // only called from ping/connect, never mid-tunnel renewal.
    final seed = newProtonWgSeed();
    final pem = ed25519PublicKeyPem(ed25519PublicKey(seed));
    final cert = await _withSession((s) => _client.registerCertificate(s, pem));
    if (cert.ipv4.isEmpty && cert.ipv6.isEmpty) {
      throw const ProtonException(
        ProtonErrorKind.malformed,
        'Proton registered the key but sent no tunnel address.',
      );
    }
    final ok = await secretStore(
      protonWgVaultKey,
      jsonEncode({
        'seed': base64Encode(seed),
        'ipv4': cert.ipv4,
        'ipv6': cert.ipv6,
        'dns': cert.dns,
        'expirationTime': cert.expirationTime,
        'refreshTime': cert.refreshTime,
      }),
    );
    if (!ok) {
      throw const ProtonException(
        ProtonErrorKind.server,
        'The secure vault refused the Proton WireGuard key, so '
        'the connection was not started.',
      );
    }
    return (seed: seed, cert: cert);
  }

  Future<String> _resolveEndpoint(ProtonPhysical physical) async {
    // The WireGuard endpoint is the server's ENTRY address —
    // the resolved Domain (delta shape). ExitIP is where
    // traffic leaves, which is not necessarily a WG listener;
    // it is only the fallback when no domain is offered.
    if (physical.domain.isEmpty &&
        RegExp(r'^\d+\.\d+\.\d+\.\d+$').hasMatch(physical.exitIp)) {
      return physical.exitIp;
    }
    final host = physical.domain.isNotEmpty ? physical.domain : physical.exitIp;
    final addresses = await InternetAddress.lookup(host);
    for (final a in addresses) {
      if (a.type == InternetAddressType.IPv4) return a.address;
    }
    if (addresses.isNotEmpty) return addresses.first.address;
    throw const ProtonException(
      ProtonErrorKind.network,
      'The Proton server address could not be resolved.',
    );
  }

  /// Real WireGuard handshake ping for ONE server (no Ping All).
  Future<void> pingServer(
    ProtonLogical logical,
    ProtonPhysical physical,
  ) async {
    if (!signedIn || pinging.contains(physical.id)) return;
    if (connected || sessionConnecting) {
      // A handshake probe from inside the tunnel measures
      // the tunnel, not the server — and cert renewal here
      // would rotate the key under the live session.
      lastError =
          'Disconnect Proton before pinging another server — '
          'a ping from inside the tunnel would not measure it.';
      notifyListeners();
      return;
    }
    pinging.add(physical.id);
    notifyListeners();
    try {
      final key = await _ensureKeyAndCert();
      final ip = await _resolveEndpoint(physical);
      final profile = buildProtonProfile(
        logical: logical,
        physical: physical,
        endpointIp: ip,
        wgPrivateKeyBase64: base64Encode(ed25519ClampedScalar(key.seed)),
        cert: key.cert,
      );
      final scanner = WgEndpointScanner(
        concurrency: 1,
        timeout: const Duration(seconds: 4),
      );
      final results = await scanner.scan(profile, [(ip, 51820)]);
      pings[physical.id] = results.isEmpty ? -1 : results.first.handshakeMs;
    } on ProtonException catch (e) {
      pings[physical.id] = -1;
      lastError = e.message;
    } catch (_) {
      pings[physical.id] = -1;
    } finally {
      pinging.remove(physical.id);
      notifyListeners();
    }
  }

  // ---- connect / disconnect ----

  Future<void> connect() async {
    final x = xray;
    if (_busy || x == null) return;
    if (!signedIn) {
      lastError = 'Sign in to your Proton account first.';
      notifyListeners();
      throw StateError(lastError!);
    }
    var logical = selectedLogical;
    var physical = selectedPhysical;
    if (logical == null || physical == null) {
      await refreshAccountAndServers();
      logical = selectedLogical;
      physical = selectedPhysical;
    }
    if (logical == null || physical == null) {
      lastError =
          serversError ??
          'No Proton server is available for this account yet. '
              'Refresh the server list.';
      notifyListeners();
      throw StateError(lastError!);
    }
    if (connected &&
        x.sessionProfile?.id == '$protonProfilePrefix${physical.id}') {
      return; // already on the selected server
    }
    if (connected || sessionConnecting) {
      // Switching servers is an explicit disconnect first —
      // never delete/replace the LIVE managed profile under
      // its own tunnel.
      await disconnect();
    }
    _busy = true;
    _connecting = true;
    final gen = ++_connectGen;
    lastError = null;
    notifyListeners();
    try {
      final key = await _ensureKeyAndCert();
      if (gen != _connectGen) return;
      final ip = await _resolveEndpoint(physical);
      if (gen != _connectGen) return;
      final profile = buildProtonProfile(
        logical: logical,
        physical: physical,
        endpointIp: ip,
        wgPrivateKeyBase64: base64Encode(ed25519ClampedScalar(key.seed)),
        cert: key.cert,
      );
      // Remember the user's own selection so Proton does not
      // steal it permanently (restored on disconnect).
      final currentSelection = x.selectedProfileId;
      if (!isProtonProfileId(currentSelection) && currentSelection.isNotEmpty) {
        _selectionBeforeProton = currentSelection;
      }
      // One managed profile only (no silent peer-group walk).
      for (final p in x.profiles.where(isProtonProfile).toList()) {
        if (p.id != profile.id) await x.deleteProfile(p);
      }
      if (x.profiles.any((p) => p.id == profile.id)) {
        await x.updateProfile(profile);
      } else {
        await x.addProfile(profile);
      }
      await _persistOptions();
      // Arbitration: every other engine stops first. The Xray
      // carrier's own hook (inside connectWireGuardWithFallback)
      // stops the rest; stopOtherEngine is the shell's belt.
      await stopOtherEngine?.call();
      if (gen != _connectGen) return;
      await x.connectWireGuardWithFallback(profile);
      if (gen != _connectGen) {
        // Disconnect/sign-out landed during the carrier
        // connect: their stop may have raced the landing —
        // make sure no Proton tunnel survives it.
        if (connected || sessionConnecting) await x.disconnect();
        return;
      }
      if (!connected) {
        throw StateError(
          'Proton did not connect to $selectedLabel. The server '
          'may be blocked on this network — pick another server '
          'and try again.',
        );
      }
      x.diagnostics.add('proton', 'Connected via $selectedLabel.');
    } on ProtonException catch (e) {
      lastError = e.message;
      throw StateError(e.message);
    } on StateError catch (e) {
      lastError = e.message == 'wg-all-peers-failed'
          ? 'Proton did not connect to $selectedLabel. The server '
                'may be blocked on this network — pick another '
                'server and try again.'
          : e.message;
      throw StateError(lastError!);
    } finally {
      _busy = false;
      _connecting = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    _connectGen++;
    final x = xray;
    if (x == null) return;
    if (connected || sessionConnecting) {
      await x.disconnect();
    }
    _restoreSelection();
    notifyListeners();
  }

  void _restoreSelection() {
    final x = xray;
    if (x == null) return;
    if (!isProtonProfileId(x.selectedProfileId)) return;
    final prior = _selectionBeforeProton;
    if (prior.isNotEmpty && x.profiles.any((p) => p.id == prior)) {
      x.selectedProfileId = prior;
    }
  }

  Future<void> _forceLocalSignOut() async {
    _sessionEpoch++;
    _loginGen++;
    await disconnect();
    _session = null;
    signedIn = false;
    logicals = const [];
    pings.clear();
    await secretDelete(protonSessionVaultKey);
    await secretDelete(protonWgVaultKey);
    final x = xray;
    if (x != null) {
      for (final p in x.profiles.where(isProtonProfile).toList()) {
        await x.deleteProfile(p);
      }
    }
    notifyListeners();
  }

  /// Sign out: disconnect, best-effort server logout, clear
  /// vault + managed profile. Username label is kept for the
  /// next sign-in form; no credential survives.
  Future<void> signOut() async {
    _sessionEpoch++;
    _loginGen++;
    final session = _session;
    await disconnect();
    if (session != null) {
      try {
        await _client.logout(session);
      } catch (_) {
        // Best effort — local sign-out proceeds regardless.
      }
    }
    await _forceLocalSignOut();
    loginStage = ProtonLoginStage.idle;
    lastError = null;
    notifyListeners();
  }
}
