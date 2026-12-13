/// Proton VPN API client (build 2193) — account login only.
///
/// Endpoint/header shapes from proton-delta.md (the currently
/// working Android shape on vpn-api.proton.me). Direct to
/// Proton only: no third-party proxies, no x-pm-country
/// spoofing, no telemetry. Credentials and tokens are never
/// logged and never appear in error messages.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'proton_crypto.dart';

/// The spoofed official-app version Proton gates on. This is a
/// treadmill (proton-delta.md): when Proton refuses it the
/// error says to update Ember, never a silent login loop.
const protonAppVersion = 'android-vpn@5.21.57.0-dev+play';
const protonUserAgent = 'ProtonVPN/5.21.57.0 (Android 14; Ember)';
const protonApiBase = 'https://vpn-api.proton.me';

enum ProtonErrorKind {
  captcha,
  captchaExpired,
  rateLimited,
  unauthorized,
  wrongCredentials,
  versionTooOld,
  network,
  server,
  malformed,
}

/// A named, honest Proton failure. [message] is user-facing and
/// carries no credential material.
class ProtonException implements Exception {
  const ProtonException(
    this.kind,
    this.message, {
    this.code,
    this.httpStatus,
    this.captchaWebUrl,
    this.captchaToken,
    this.retryAfter,
    this.captchaPhase,
  });

  final ProtonErrorKind kind;
  final String message;
  final int? code;
  final int? httpStatus;
  final String? captchaWebUrl;
  final String? captchaToken;
  final Duration? retryAfter;

  /// Which login phase a captcha interrupted ('info' | 'auth'),
  /// so the solved token retries exactly that phase.
  final String? captchaPhase;

  bool get isCaptcha => kind == ProtonErrorKind.captcha;

  @override
  String toString() => message;
}

/// Maps one API error body/status to a named error (pure, tested).
ProtonException protonMapError({
  required int httpStatus,
  required Map<String, Object?>? body,
  String? retryAfterHeader,
}) {
  final code = (body?['Code'] as num?)?.toInt();
  final details = body?['Details'];
  final detailMap = details is Map ? details.cast<String, Object?>() : null;
  if (code == 9001 || httpStatus == 422 && detailMap?['WebUrl'] != null) {
    return ProtonException(
      ProtonErrorKind.captcha,
      'Proton asks for a human verification (captcha) before '
      'this sign-in can continue.',
      code: code,
      httpStatus: httpStatus,
      captchaWebUrl: detailMap?['WebUrl'] as String?,
      captchaToken: detailMap?['HumanVerificationToken'] as String?,
    );
  }
  if (code == 12087) {
    return ProtonException(
      ProtonErrorKind.captchaExpired,
      'The verification session expired. Start the sign-in again.',
      code: code,
      httpStatus: httpStatus,
    );
  }
  if (httpStatus == 429 || code == 429) {
    final secs = int.tryParse(retryAfterHeader ?? '');
    return ProtonException(
      ProtonErrorKind.rateLimited,
      'Proton is rate-limiting sign-in attempts. Wait'
      '${secs != null ? ' about $secs seconds' : ' a little'} and try again.',
      code: code,
      httpStatus: httpStatus,
      retryAfter: secs == null ? null : Duration(seconds: secs),
    );
  }
  if (code == 5003) {
    return ProtonException(
      ProtonErrorKind.versionTooOld,
      'Proton refuses this client version. Update Ember and try again.',
      code: code,
      httpStatus: httpStatus,
    );
  }
  if (httpStatus == 401 || code == 401) {
    return ProtonException(
      ProtonErrorKind.unauthorized,
      'The Proton session is no longer valid. Sign in again.',
      code: code,
      httpStatus: httpStatus,
    );
  }
  // SRP proof rejection / bad 2FA code surface as 422/400 with
  // other codes; word them without echoing server text that
  // could carry account detail.
  if (httpStatus == 422 || httpStatus == 400) {
    return ProtonException(
      ProtonErrorKind.wrongCredentials,
      'Proton rejected the sign-in. Check the username, password '
      'and two-factor code, then try again.',
      code: code,
      httpStatus: httpStatus,
    );
  }
  if (httpStatus >= 500) {
    return ProtonException(
      ProtonErrorKind.server,
      'Proton\'s server answered with an error (HTTP $httpStatus). '
      'Try again later.',
      code: code,
      httpStatus: httpStatus,
    );
  }
  return ProtonException(
    ProtonErrorKind.server,
    'Proton answered unexpectedly (HTTP $httpStatus'
    '${code != null ? ', code $code' : ''}).',
    code: code,
    httpStatus: httpStatus,
  );
}

class ProtonSession {
  const ProtonSession({
    required this.accessToken,
    required this.refreshToken,
    required this.uid,
    this.userId = '',
  });
  final String accessToken;
  final String refreshToken;
  final String uid;
  final String userId;

  Map<String, Object?> toJson() => {
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'uid': uid,
    'userId': userId,
  };

  static ProtonSession? fromJson(Object? j) {
    if (j is! Map) return null;
    final m = j.cast<String, Object?>();
    final a = m['accessToken'], r = m['refreshToken'], u = m['uid'];
    if (a is! String || r is! String || u is! String) return null;
    if (a.isEmpty || u.isEmpty) return null;
    return ProtonSession(
      accessToken: a,
      refreshToken: r,
      uid: u,
      userId: (m['userId'] as String?) ?? '',
    );
  }
}

class ProtonAccountInfo {
  const ProtonAccountInfo({
    required this.maxTier,
    required this.maxConnect,
    required this.planName,
  });
  final int maxTier;
  final int maxConnect;
  final String planName;
  bool get isFree => maxTier <= 0;
}

class ProtonPhysical {
  const ProtonPhysical({
    required this.id,
    required this.domain,
    required this.exitIp,
    required this.status,
    required this.x25519PublicKey,
    this.load,
  });
  final String id;
  final String domain;
  final String exitIp;
  final int status;
  final String x25519PublicKey;
  final int? load;
  bool get online =>
      status == 1 &&
      id.isNotEmpty &&
      x25519PublicKey.isNotEmpty &&
      (domain.isNotEmpty || exitIp.isNotEmpty);
}

class ProtonLogical {
  const ProtonLogical({
    required this.id,
    required this.name,
    required this.tier,
    required this.entryCountry,
    required this.exitCountry,
    required this.city,
    required this.servers,
    this.load,
    this.score,
  });
  final String id;
  final String name;
  final int tier;
  final String entryCountry;
  final String exitCountry;
  final String city;
  final List<ProtonPhysical> servers;
  final int? load;
  final double? score;

  List<ProtonPhysical> get onlineServers =>
      servers.where((s) => s.online).toList();
}

/// Parses `vpn/v2/logicals` and keeps only what the account may
/// use: `Tier <= maxTier`, at least one online physical with a
/// WireGuard key. Pure, tested.
List<ProtonLogical> parseProtonLogicals(Object? body, {required int maxTier}) {
  if (body is! Map) return const [];
  final raw = body['LogicalServers'];
  if (raw is! List) return const [];
  final out = <ProtonLogical>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final m = entry.cast<String, Object?>();
    final tier = (m['Tier'] as num?)?.toInt() ?? 0;
    if (tier > maxTier) continue;
    final servers = <ProtonPhysical>[];
    final rawServers = m['Servers'];
    if (rawServers is List) {
      for (final s in rawServers) {
        if (s is! Map) continue;
        final sm = s.cast<String, Object?>();
        servers.add(
          ProtonPhysical(
            id: '${sm['ID'] ?? ''}',
            domain: (sm['Domain'] as String?) ?? '',
            exitIp: (sm['ExitIP'] as String?) ?? '',
            status: (sm['Status'] as num?)?.toInt() ?? 0,
            x25519PublicKey: (sm['X25519PublicKey'] as String?) ?? '',
            load: (sm['Load'] as num?)?.toInt(),
          ),
        );
      }
    }
    final logical = ProtonLogical(
      id: '${m['ID'] ?? ''}',
      name: (m['Name'] as String?) ?? '',
      tier: tier,
      entryCountry: (m['EntryCountry'] as String?) ?? '',
      exitCountry: (m['ExitCountry'] as String?) ?? '',
      city: (m['City'] as String?) ?? '',
      servers: servers,
      load: (m['Load'] as num?)?.toInt(),
      score: (m['Score'] as num?)?.toDouble(),
    );
    if (logical.id.isEmpty || logical.onlineServers.isEmpty) continue;
    out.add(logical);
  }
  out.sort((a, b) {
    final c = a.exitCountry.compareTo(b.exitCountry);
    if (c != 0) return c;
    final city = a.city.compareTo(b.city);
    if (city != 0) return city;
    return a.name.compareTo(b.name);
  });
  return out;
}

/// Ping colour bands (owner spec): ≤120 green, 121–399 yellow,
/// ≥400 red; null/negative = unknown/failed.
enum ProtonPingBand { green, yellow, red, failed }

ProtonPingBand protonPingBand(int? ms) {
  if (ms == null || ms < 0) return ProtonPingBand.failed;
  if (ms <= 120) return ProtonPingBand.green;
  if (ms <= 399) return ProtonPingBand.yellow;
  return ProtonPingBand.red;
}

class ProtonCertificate {
  const ProtonCertificate({
    required this.ipv4,
    required this.ipv6,
    required this.dns,
    required this.expirationTime,
    required this.refreshTime,
  });
  final String ipv4;
  final String ipv6;
  final List<String> dns;
  final int expirationTime;
  final int refreshTime;
}

/// One HTTP exchange, injectable for tests.
typedef ProtonTransport =
    Future<({int status, Map<String, String> headers, String body})> Function(
      String method,
      Uri url,
      Map<String, String> headers,
      String? jsonBody,
    );

Future<({int status, Map<String, String> headers, String body})>
_protonHttpTransport(
  String method,
  Uri url,
  Map<String, String> headers,
  String? jsonBody,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final request = await client.openUrl(method, url);
    // Adversarial fix (2193): never follow redirects — the
    // Authorization / x-pm-uid headers must not ride to a
    // redirect target. Proton's API answers directly.
    request.followRedirects = false;
    headers.forEach(request.headers.set);
    if (jsonBody != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonBody);
    }
    final response = await request.close().timeout(const Duration(seconds: 30));
    // Capped read: a hostile/broken endpoint must not OOM
    // the app with an unbounded body (logicals is the
    // largest legitimate answer, a few MB).
    final chunks = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 30))) {
      chunks.addAll(chunk);
      if (chunks.length > 16 * 1024 * 1024) {
        throw const ProtonException(
          ProtonErrorKind.malformed,
          'Proton sent an oversized answer.',
        );
      }
    }
    final body = utf8.decode(chunks, allowMalformed: true);
    final outHeaders = <String, String>{};
    response.headers.forEach((name, values) {
      outHeaders[name.toLowerCase()] = values.join(',');
    });
    return (status: response.statusCode, headers: outHeaders, body: body);
  } finally {
    client.close(force: true);
  }
}

/// Pending login state kept across a captcha round-trip: the
/// anonymous session and the challenge payload MUST be reused
/// verbatim (rebuilding either invalidates the solved captcha,
/// code 12087). Holds no password.
class ProtonPendingLogin {
  ProtonPendingLogin({
    required this.username,
    required this.anonAccessToken,
    required this.anonUid,
    required this.challengePayload,
  });
  final String username;
  final String anonAccessToken;
  final String anonUid;
  final Map<String, Object?> challengePayload;

  /// Which phase the captcha interrupted: 'sessions' | 'auth'.
  String phase = 'auth';
  String? captchaWebUrl;
  String? captchaToken;
}

/// Result of one login attempt: either a session, a 2FA demand,
/// or a captcha demand (the pending state rides the exception
/// path through the controller).
sealed class ProtonLoginOutcome {}

class ProtonLoginDone extends ProtonLoginOutcome {
  ProtonLoginDone(this.session);
  final ProtonSession session;
}

class ProtonLoginNeeds2fa extends ProtonLoginOutcome {
  ProtonLoginNeeds2fa(this.session);
  final ProtonSession session;
}

class ProtonClient {
  ProtonClient({ProtonTransport? transport, this._base = protonApiBase})
    : _transport = transport ?? _protonHttpTransport;

  final ProtonTransport _transport;
  final String _base;

  Map<String, String> _headers({
    String? accessToken,
    String? uid,
    String? captchaToken,
  }) => {
    'x-pm-appversion': protonAppVersion,
    'x-pm-apiversion': '4',
    'Accept': 'application/vnd.protonmail.v1+json',
    'User-Agent': protonUserAgent,
    if (accessToken != null)
      'Authorization': 'Bearer $accessToken', // ignore: use_null_aware_elements
    'x-pm-uid': ?uid,
    if (captchaToken != null) ...{
      'x-pm-human-verification-token': captchaToken,
      'x-pm-human-verification-token-type': 'captcha',
    },
  };

  Future<Map<String, Object?>> _call(
    String method,
    String path, {
    Map<String, Object?>? json,
    String? accessToken,
    String? uid,
    String? captchaToken,
  }) async {
    final ({int status, Map<String, String> headers, String body}) r;
    try {
      r = await _transport(
        method,
        Uri.parse('$_base/$path'),
        _headers(
          accessToken: accessToken,
          uid: uid,
          captchaToken: captchaToken,
        ),
        json == null ? null : jsonEncode(json),
      );
    } on SocketException {
      throw const ProtonException(
        ProtonErrorKind.network,
        'Proton could not be reached. Check the connection '
        '(the API may be filtered on this network) and try again.',
      );
    } on TimeoutException {
      throw const ProtonException(
        ProtonErrorKind.network,
        'Proton did not answer in time. Try again.',
      );
    } on HandshakeException {
      throw const ProtonException(
        ProtonErrorKind.network,
        'The secure connection to Proton failed (TLS). '
        'The network may be intercepting it; try another network.',
      );
    }
    Map<String, Object?>? body;
    try {
      final decoded = jsonDecode(r.body);
      if (decoded is Map) body = decoded.cast<String, Object?>();
    } catch (_) {}
    final code = (body?['Code'] as num?)?.toInt();
    // Delta rule: success is Code 1000 — HTTP 200 alone is
    // not success (a captive-portal JSON {} must not read
    // as a refreshed session / empty account).
    if (r.status >= 200 && r.status < 300 && code == 1000) {
      if (body == null) {
        throw const ProtonException(
          ProtonErrorKind.malformed,
          'Proton sent an unreadable answer.',
        );
      }
      // Session UID can rotate via header (2FA promotion).
      final headerUid = r.headers['x-pm-session-id'] ?? r.headers['x-pm-uid'];
      if (headerUid != null && headerUid.isNotEmpty) {
        body = {...body, '_headerUid': headerUid};
      }
      return body;
    }
    if (r.status >= 200 && r.status < 300) {
      throw const ProtonException(
        ProtonErrorKind.malformed,
        'Proton sent an unreadable answer.',
      );
    }
    throw protonMapError(
      httpStatus: r.status,
      body: body,
      retryAfterHeader: r.headers['retry-after'],
    );
  }

  /// The device challenge frame. Minimum fields; never logged.
  /// Built once per login attempt and cached across captcha
  /// retries by the caller.
  static Map<String, Object?> challengePayload() {
    final now = DateTime.now();
    return {
      'Payload': {
        'vpn-android-v4-challenge-0': {
          'type': 'Device',
          'v': '5.21.57.0',
          'appLang': 'en',
          'timezone': now.timeZoneName,
          'timezoneOffset': now.timeZoneOffset.inMinutes,
          'isJailbreak': false,
          'isDarkmodeOn': true,
        },
      },
    };
  }

  /// Phase 0: anonymous session. On captcha the exception
  /// carries the WebUrl/token; retry with [captchaToken] and
  /// the SAME [payload].
  Future<({String accessToken, String uid})> anonSession(
    Map<String, Object?> payload, {
    String? captchaToken,
  }) async {
    final body = await _call(
      'POST',
      'auth/v4/sessions',
      json: payload,
      captchaToken: captchaToken,
    );
    final token = body['AccessToken'] as String?;
    final uid = (body['_headerUid'] as String?) ?? body['UID'] as String?;
    if (token == null || uid == null) {
      throw const ProtonException(
        ProtonErrorKind.malformed,
        'Proton sent an unreadable session answer.',
      );
    }
    return (accessToken: token, uid: uid);
  }

  /// Full SRP login. [pending] carries the anonymous session +
  /// challenge payload; [captchaToken] is the solved captcha
  /// token for the auth phase (single use). Throws
  /// [ProtonException] (captcha kind carries the WebUrl).
  Future<ProtonLoginOutcome> login(
    ProtonPendingLogin pending,
    String password, {
    String? captchaToken,
    String captchaPhase = 'auth',
  }) async {
    final Map<String, Object?> info;
    try {
      info = await _call(
        'POST',
        'auth/v4/info',
        json: {'Username': pending.username, 'Intent': 'Auto'},
        accessToken: pending.anonAccessToken,
        uid: pending.anonUid,
        captchaToken: captchaPhase == 'info' ? captchaToken : null,
      );
    } on ProtonException catch (e) {
      if (e.isCaptcha) {
        throw ProtonException(
          e.kind,
          e.message,
          code: e.code,
          httpStatus: e.httpStatus,
          captchaWebUrl: e.captchaWebUrl,
          captchaToken: e.captchaToken,
          captchaPhase: 'info',
        );
      }
      rethrow;
    }
    final version = (info['Version'] as num?)?.toInt() ?? 4;
    if (version < 3) {
      throw ProtonException(
        ProtonErrorKind.wrongCredentials,
        'This account uses an old Proton password format (version '
        '$version) Ember cannot sign in with. Change the Proton '
        'password once on proton.me, then try again.',
      );
    }
    if (version > 4) {
      // A future hashing version must not be silently run
      // through the v3/v4 shape — that burns a wrong-password
      // attempt (captcha/lockout fuel) on a correct password.
      throw ProtonException(
        ProtonErrorKind.versionTooOld,
        'This account uses a newer Proton password format (version '
        '$version) this Ember cannot sign in with. Update Ember '
        'and try again.',
      );
    }
    final Uint8List modulus;
    final Uint8List serverEphemeral;
    final Uint8List salt;
    try {
      modulus = base64Decode(
        extractSignedModulus((info['Modulus'] as String?) ?? ''),
      );
      serverEphemeral = base64Decode(
        (info['ServerEphemeral'] as String?) ?? '',
      );
      salt = base64Decode((info['Salt'] as String?) ?? '');
    } on FormatException {
      throw const ProtonException(
        ProtonErrorKind.malformed,
        'Proton sent unreadable sign-in parameters.',
      );
    }
    if (modulus.length != 256 ||
        serverEphemeral.length != 256 ||
        salt.isEmpty ||
        salt.length > 64) {
      throw const ProtonException(
        ProtonErrorKind.malformed,
        'Proton sent unreadable sign-in parameters.',
      );
    }
    final srpSession = info['SRPSession'] as String?;
    // bcrypt + 2048-bit SRP off the UI isolate.
    final ProtonSrpProofs proofs;
    try {
      proofs = await Isolate.run(
        () => protonSrpProofs(
          password: password,
          salt: salt,
          modulus: modulus,
          serverEphemeral: serverEphemeral,
        ),
      );
    } on FormatException {
      throw const ProtonException(
        ProtonErrorKind.malformed,
        'Proton sent sign-in parameters Ember cannot verify. '
        'The connection may be intercepted; try another network.',
      );
    }
    final Map<String, Object?> body;
    try {
      body = await _call(
        'POST',
        'auth/v4',
        json: {
          'Username': pending.username,
          'ClientEphemeral': base64Encode(proofs.clientEphemeral),
          'ClientProof': base64Encode(proofs.clientProof),
          'SRPSession': srpSession,
          ...pending.challengePayload,
        },
        accessToken: pending.anonAccessToken,
        uid: pending.anonUid,
        captchaToken: captchaPhase == 'auth' ? captchaToken : null,
      );
    } on ProtonException catch (e) {
      if (e.isCaptcha) {
        throw ProtonException(
          e.kind,
          e.message,
          code: e.code,
          httpStatus: e.httpStatus,
          captchaWebUrl: e.captchaWebUrl,
          captchaToken: e.captchaToken,
          captchaPhase: 'auth',
        );
      }
      rethrow;
    }
    // Verify the server proof when Proton sends one: a
    // mismatch means the other end does not know the verifier.
    final serverProof = body['ServerProof'] as String?;
    if (serverProof != null && serverProof.isNotEmpty) {
      List<int> given;
      try {
        given = base64Decode(serverProof);
      } catch (_) {
        given = const [];
      }
      final expected = proofs.expectedServerProof;
      var same = given.length == expected.length;
      if (same) {
        var diff = 0;
        for (var i = 0; i < given.length; i++) {
          diff |= given[i] ^ expected[i];
        }
        same = diff == 0;
      }
      if (!same) {
        throw const ProtonException(
          ProtonErrorKind.server,
          'Proton\'s sign-in proof did not verify. The '
          'connection may be intercepted; try another network.',
        );
      }
    }
    final session = ProtonSession(
      accessToken: (body['AccessToken'] as String?) ?? '',
      refreshToken: (body['RefreshToken'] as String?) ?? '',
      uid: (body['_headerUid'] as String?) ?? (body['UID'] as String?) ?? '',
      userId: (body['UserID'] as String?) ?? '',
    );
    if (session.accessToken.isEmpty || session.uid.isEmpty) {
      throw const ProtonException(
        ProtonErrorKind.malformed,
        'Proton sent an unreadable sign-in answer.',
      );
    }
    final scopes = body['Scopes'];
    if (scopes is List && scopes.contains('twofactor')) {
      return ProtonLoginNeeds2fa(session);
    }
    return ProtonLoginDone(session);
  }

  /// TOTP second factor, then a refresh to promote the
  /// restricted session to full scopes (reference shape).
  Future<ProtonSession> submit2fa(ProtonSession session, String code) async {
    final body = await _call(
      'POST',
      'auth/v4/2fa',
      json: {'TwoFactorCode': code.trim()},
      accessToken: session.accessToken,
      uid: session.uid,
    );
    var promoted = ProtonSession(
      accessToken: (body['AccessToken'] as String?) ?? session.accessToken,
      refreshToken: (body['RefreshToken'] as String?) ?? session.refreshToken,
      uid:
          (body['_headerUid'] as String?) ??
          (body['UID'] as String?) ??
          session.uid,
      userId: session.userId,
    );
    try {
      promoted = await refresh(promoted);
    } on ProtonException {
      // The 2FA tokens may already be full-scope; keep them.
    }
    return promoted;
  }

  Future<ProtonSession> refresh(ProtonSession session) async {
    final body = await _call(
      'POST',
      'auth/v4/refresh',
      json: {
        'UID': session.uid,
        'RefreshToken': session.refreshToken,
        'ResponseType': 'token',
        'GrantType': 'refresh_token',
        'RedirectURI': 'http://protonmail.ch',
      },
    );
    return ProtonSession(
      accessToken: (body['AccessToken'] as String?) ?? session.accessToken,
      refreshToken: (body['RefreshToken'] as String?) ?? session.refreshToken,
      uid:
          (body['_headerUid'] as String?) ??
          (body['UID'] as String?) ??
          session.uid,
      userId: session.userId,
    );
  }

  Future<void> logout(ProtonSession session) async {
    await _call(
      'DELETE',
      'auth/v4',
      accessToken: session.accessToken,
      uid: session.uid,
    );
  }

  Future<ProtonAccountInfo> accountInfo(ProtonSession session) async {
    final body = await _call(
      'GET',
      'vpn/v2',
      accessToken: session.accessToken,
      uid: session.uid,
    );
    final vpn = body['VPN'];
    final m = vpn is Map
        ? vpn.cast<String, Object?>()
        : const <String, Object?>{};
    return ProtonAccountInfo(
      maxTier: (m['MaxTier'] as num?)?.toInt() ?? 0,
      maxConnect: (m['MaxConnect'] as num?)?.toInt() ?? 1,
      planName: (m['PlanName'] as String?) ?? '',
    );
  }

  Future<List<ProtonLogical>> logicals(
    ProtonSession session, {
    required int maxTier,
  }) async {
    final body = await _call(
      'GET',
      'vpn/v2/logicals?WithEntriesForProtocols=wireguard&WithState=true',
      accessToken: session.accessToken,
      uid: session.uid,
    );
    return parseProtonLogicals(body, maxTier: maxTier);
  }

  /// Registers the Ed25519 public key; the response carries the
  /// tunnel addresses/DNS (never hard-coded).
  Future<ProtonCertificate> registerCertificate(
    ProtonSession session,
    String clientPublicKeyPem,
  ) async {
    final body = await _call(
      'POST',
      'vpn/v1/certificate',
      json: {'ClientPublicKey': clientPublicKeyPem},
      accessToken: session.accessToken,
      uid: session.uid,
    );
    final dnsRaw = body['DNS'];
    return ProtonCertificate(
      ipv4: (body['IPv4'] as String?) ?? '',
      ipv6: (body['IPv6'] as String?) ?? '',
      dns: dnsRaw is List
          ? dnsRaw.whereType<String>().toList()
          : const <String>[],
      expirationTime: (body['ExpirationTime'] as num?)?.toInt() ?? 0,
      refreshTime: (body['RefreshTime'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Generates a fresh Ed25519 seed (the WG private key derives
/// from it). Vault-only material.
Uint8List newProtonWgSeed([Random? random]) {
  final rng = random ?? Random.secure();
  return Uint8List.fromList(List.generate(32, (_) => rng.nextInt(256)));
}
