/// Qeli profile text handling (build 2209, owner pick):
/// the `qeli://` share link and the flat-INI client config,
/// faithful to litvinovtd/qeli's documented contract
/// (docs/eng/manuals/CONFIG.md, "What a qeli:// link
/// carries"; see ~/workspace/ember-app/qeli-delta.md).
///
/// The Rust core is the strict validator at connect time
/// (unknown/duplicate INI keys rejected there); this file
/// only expands a link into the INI the core consumes,
/// summarizes an INI for the UI, and refuses — in plain
/// words, before anything starts — the shapes the link
/// contract itself rejects (duplicate known parameters,
/// malformed numbers, unknown roaming, bare IPv6 + port).
library;

/// One Qeli profile: the INI text is the profile (the
/// core's own format); the summary fields are derived.
class QeliProfile {
  const QeliProfile({required this.id, required this.name, required this.ini});

  final String id;
  final String name;

  /// The full `[qeli]` INI, credentials included, in
  /// memory. On disk the credential values ride the
  /// device vault and the store document carries the
  /// scrubbed INI only (build 2209 round 2, L-2209-1 —
  /// the OpenVPN/Xray vault doctrine, fail-closed).
  final String ini;

  QeliSummary get summary => summarizeQeliIni(ini);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'ini': ini};

  static QeliProfile? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final ini = raw['ini'];
    if (id is! String || id.isEmpty) return null;
    if (ini is! String || ini.isEmpty) return null;
    return QeliProfile(
      id: id,
      name: name is String && name.isNotEmpty ? name : 'Qeli',
      ini: ini,
    );
  }
}

/// The UI-facing summary of one INI.
class QeliSummary {
  const QeliSummary({
    this.server = '',
    this.host = '',
    this.port = 0,
    this.proto = 'tcp',
    this.mode = '',
    this.user = '',
    this.hasKey = false,
    this.bindStatic = true,
    this.killSwitch = false,
    this.fullTunnel = true,
  });

  final String server;
  final String host;
  final int port;

  /// tcp | udp (INI default tcp).
  final String proto;

  /// plain | fake-tls | obfs | reality | reality-tls | ''
  /// (core default for the transport).
  final String mode;
  final String user;

  /// A pinned server identity key is present.
  final bool hasKey;

  /// bind_static (default true): requires [hasKey].
  final bool bindStatic;
  final bool killSwitch;

  /// gateway (default true): full tunnel.
  final bool fullTunnel;

  String get endpoint => server;
  String get modeLabel =>
      mode.isEmpty ? proto.toUpperCase() : '$mode · ${proto.toUpperCase()}';
}

/// Build 2209 round 2 (M-2209-1): a value that will be
/// written into an INI line (or shown as a label) must
/// never carry a control character — a percent-decoded
/// `%0A` in a qeli:// password (or a pasted newline in
/// the manual form) would otherwise inject whole INI
/// lines (`exclude = 0.0.0.0/0`, `gateway = false`, …)
/// and silently change the imported profile's local
/// policy. Rejected, never escaped: the core's INI has
/// no quoting contract Ember can rely on.
bool qeliHasControlChars(String v) => v.contains(RegExp(r'[\x00-\x1f\x7f]'));

void _rejectControl(String what, String v) {
  if (qeliHasControlChars(v)) {
    throw FormatException(
      'The Qeli $what contains control characters — '
      'rejected, it could inject extra config lines.',
    );
  }
}

/// Build 2209 round 2 (L-2209-1): the INI keys whose
/// values are credentials. They ride the device vault
/// (SecretStore), never the store document — the same
/// fail-closed doctrine as OpenVPN/Xray/URnetwork.
/// `key` (the server's pinned identity) is public and
/// stays; `user` is half the credential and is vaulted
/// with the password (the TrustTunnel ruling).
const qeliSecretIniKeys = <String>{
  'user',
  'pass',
  'obfs_key',
  'password_file',
  'password_command',
};

/// The vault key one profile's INI secrets ride under.
String qeliSecretsVaultKey(String profileId) =>
    'qeli_profile_secrets_$profileId';

/// The credential values of [ini], key → value (first
/// occurrence wins; duplicates are rejected upstream).
Map<String, String> extractQeliSecrets(String ini) {
  final pairs = qeliIniPairs(ini);
  return {
    for (final k in qeliSecretIniKeys)
      if ((pairs[k] ?? '').isNotEmpty) k: pairs[k]!,
  };
}

/// [ini] with every credential value blanked — the only
/// shape the store document may carry. Line-based and
/// idempotent; non-secret lines pass through verbatim.
String _qeliQuoteSecret(String secret) =>
    (secret.isNotEmpty &&
            (secret.trimLeft() != secret ||
                secret.trimRight() != secret ||
                (secret.startsWith('"') && secret.endsWith('"'))))
        ? '"$secret"'
        : secret;

String scrubQeliIni(String ini) {
  final out = <String>[];
  for (final raw in ini.split('\n')) {
    final line = raw.trim();
    // Commented credentials (`# pass = ...`) are still
    // plaintext secrets in the store document — redact
    // them too (round-3 L-2209R2-1).
    var uncommented = line;
    var commented = false;
    while (uncommented.startsWith('#') || uncommented.startsWith(';')) {
      commented = true;
      uncommented = uncommented.substring(1).trim();
    }
    final ueq = uncommented.indexOf('=');
    if (ueq > 0 && !uncommented.startsWith('[')) {
      final key = uncommented.substring(0, ueq).trim().toLowerCase();
      if (qeliSecretIniKeys.contains(key)) {
        // Drop commented secret lines entirely: blanking
        // them active would duplicate the real key.
        if (!commented) out.add('$key =');
        continue;
      }
    }
    out.add(raw);
  }
  return out.join('\n');
}

/// The inverse of [scrubQeliIni]: vault values fill only
/// fields the document carries empty (a non-empty
/// document value is a pre-vault store not yet migrated
/// and wins, exactly as in the Xray overlay). A secret
/// with no vault entry stays empty — validation then
/// refuses honestly instead of inventing a credential.
String applyQeliSecrets(String ini, Map<String, String> secrets) {
  if (secrets.isEmpty) return ini;
  final out = <String>[];
  final filled = <String>{};
  for (final raw in ini.split('\n')) {
    final line = raw.trim();
    final eq = line.indexOf('=');
    if (eq > 0 &&
        !line.startsWith('#') &&
        !line.startsWith(';') &&
        !line.startsWith('[')) {
      final key = line.substring(0, eq).trim().toLowerCase();
      final value = line.substring(eq + 1).trim();
      final secret = secrets[key];
      if (qeliSecretIniKeys.contains(key) &&
          value.isEmpty &&
          !filled.contains(key) &&
          secret != null &&
          secret.isNotEmpty) {
        out.add('$key = ${_qeliQuoteSecret(secret)}');
        filled.add(key);
        continue;
      }
      if (qeliSecretIniKeys.contains(key) && value.isNotEmpty) {
        filled.add(key);
      }
    }
    out.add(raw);
  }
  // A scrubbed document always carries the blanked lines,
  // but a hand-trimmed one may not — append any secret
  // that had no line to fill, inside [qeli] at the end
  // (the section is the last/only one the core reads;
  // a missing section is validation's error to name).
  final missing = [
    for (final e in secrets.entries)
      if (!filled.contains(e.key) &&
          qeliSecretIniKeys.contains(e.key) &&
          e.value.isNotEmpty)
        '${e.key} = ${_qeliQuoteSecret(e.value)}',
  ];
  if (missing.isNotEmpty) {
    while (out.isNotEmpty && out.last.trim().isEmpty) {
      out.removeLast();
    }
    out.addAll(missing);
    out.add('');
  }
  return out.join('\n');
}

const qeliModes = {'plain', 'fake-tls', 'obfs', 'reality', 'reality-tls'};

/// Parses the `[qeli]` section's key=value pairs (last
/// section wins per key is NOT upstream behaviour — the
/// core rejects duplicates; here first wins for summary
/// purposes and [qeliIniError] names duplicates).
Map<String, String> qeliIniPairs(String ini) {
  final pairs = <String, String>{};
  var inQeli = false;
  for (final rawLine in ini.split('\n')) {
    final line = rawLine.trim();
    final eq = line.indexOf('=');
    if (line.isEmpty || line.startsWith('#') || line.startsWith(';')) {
      continue;
    }
    if (line.startsWith('[')) {
      inQeli = line.toLowerCase() == '[qeli]';
      continue;
    }
    if (!inQeli) continue;
    if (eq <= 0) continue;
    final key = line.substring(0, eq).trim().toLowerCase();
    var value = line.substring(eq + 1).trim();
    if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) {
      value = value.substring(1, value.length - 1);
    }
    pairs.putIfAbsent(key, () => value);
  }
  return pairs;
}

bool _iniBool(String? v, bool fallback) => switch (v?.trim().toLowerCase()) {
  'true' || '1' || 'yes' || 'on' => true,
  'false' || '0' || 'no' || 'off' => false,
  _ => fallback,
};

QeliSummary summarizeQeliIni(String ini) {
  final p = qeliIniPairs(ini);
  final server = p['server'] ?? '';
  var host = server;
  var port = 0;
  final parsed = _splitHostPort(server);
  if (parsed != null) {
    host = parsed.$1;
    port = parsed.$2;
  }
  return QeliSummary(
    server: server,
    host: host,
    port: port,
    proto: (p['proto'] ?? 'tcp').toLowerCase() == 'udp' ? 'udp' : 'tcp',
    mode: (p['mode'] ?? '').toLowerCase(),
    user: p['user'] ?? '',
    hasKey: (p['key'] ?? '').isNotEmpty,
    bindStatic: _iniBool(p['bind_static'], true),
    killSwitch: _iniBool(p['kill_switch'], false),
    fullTunnel: _iniBool(p['gateway'], true),
  );
}

/// Splits `host:port` / `[v6]:port`; null when malformed
/// (including bare IPv6 plus port, which upstream rejects
/// as ambiguous).
(String, int)? _splitHostPort(String server) {
  final s = server.trim();
  if (s.startsWith('[')) {
    final close = s.indexOf(']');
    if (close <= 1 || close + 1 >= s.length || s[close + 1] != ':') {
      return null;
    }
    final port = int.tryParse(s.substring(close + 2));
    if (port == null || port < 1 || port > 65535) return null;
    return (s.substring(1, close), port);
  }
  final colon = s.lastIndexOf(':');
  if (colon <= 0) return null;
  final host = s.substring(0, colon);
  if (host.contains(':')) return null; // bare IPv6 + port
  final port = int.tryParse(s.substring(colon + 1));
  if (port == null || port < 1 || port > 65535) return null;
  if (host.isEmpty || host.contains(RegExp(r'\s'))) return null;
  return (host, port);
}

/// The first plain-language reason [ini] cannot connect,
/// or null. Mirrors the documented client contract; the
/// core's strict parser remains the final judge.
String? qeliIniError(String ini) {
  if (ini.trim().isEmpty) return 'The Qeli config is empty.';
  // Build 2209 round 2 (M-2209-1): control characters
  // other than the line structure itself never belong
  // in a config value (a NUL/ESC/BEL can only arrive
  // through an injection-shaped paste).
  if (ini.contains(RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]'))) {
    return 'The Qeli config contains control characters.';
  }
  if (ini.length > 4 * 1024 * 1024) { // 2241: match file cap
    return 'The Qeli config is larger than 4 MiB, the '
        'client limit.';
  }
  // Duplicate scalar keys in [qeli] are rejected upstream.
  final seen = <String>{};
  var inQeli = false;
  var sawQeli = false;
  for (final rawLine in ini.split('\n')) {
    final line = rawLine.trim();
    final eq = line.indexOf('=');
    if (line.startsWith('[')) {
      inQeli = line.toLowerCase() == '[qeli]';
      if (inQeli) sawQeli = true;
      continue;
    }
    if (!inQeli ||
        line.isEmpty ||
        line.startsWith('#') ||
        line.startsWith(';')) {
      continue;
    }
    if (eq <= 0) continue;
    final key = line.substring(0, eq).trim().toLowerCase();
    // Repeatable list keys upstream accepts.
    if (key == 'exclude' || key == 'include' || key == 'apps') continue;
    if (!seen.add(key)) {
      return 'The Qeli config repeats "$key" — the client '
          'rejects duplicate keys.';
    }
  }
  if (!sawQeli) return 'The Qeli config has no [qeli] section.';
  final p = qeliIniPairs(ini);
  final server = p['server'] ?? '';
  if (server.isEmpty) return 'The Qeli config has no server.';
  if (_splitHostPort(server) == null) {
    return 'The Qeli server "$server" is not host:port '
        '(bracket an IPv6 address: [addr]:port).';
  }
  final proto = (p['proto'] ?? 'tcp').toLowerCase();
  if (proto != 'tcp' && proto != 'udp') {
    return 'Qeli proto "$proto" is not tcp or udp.';
  }
  final mode = (p['mode'] ?? '').toLowerCase();
  if (mode.isNotEmpty && !qeliModes.contains(mode)) {
    return 'Qeli mode "$mode" is not one the client '
        'speaks (plain, fake-tls, obfs, reality, '
        'reality-tls).';
  }
  if ((p['user'] ?? '').isEmpty) {
    return 'The Qeli config has no user.';
  }
  if ((p['pass'] ?? '').isEmpty &&
      (p['password_file'] ?? '').isEmpty &&
      (p['password_command'] ?? '').isEmpty) {
    return 'The Qeli config has no password.';
  }
  // bind_static defaults true and demands the pinned key;
  // without it the core refuses — say so before starting.
  if (_iniBool(p['bind_static'], true) && (p['key'] ?? '').isEmpty) {
    return 'This Qeli profile pins the server identity '
        '(bind_static) but carries no key. Import the '
        'full qeli:// link from the server panel, or set '
        'bind_static = false to trust on first use.';
  }
  final key = p['key'] ?? '';
  if (key.isNotEmpty &&
      !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(key.replaceAll(':', ''))) {
    return 'The Qeli server key is not 64 hex characters.';
  }
  return null;
}

const _knownLinkParams = {
  'proto', 'mode', 'key', 'sni', 'rsid', 'obfs', 'front',
  'quic', 'awg', 'jc', 'jmin', 'jmax', 'mtu', 'roaming',
  // Legacy Android-issued params (pre-0.7.13): parsed so
  // old links import as intended, per upstream docs.
  'bind_static', 'mtu_probe',
};

/// Expands a `qeli://` link into INI text + label, or
/// throws [FormatException] with a plain reason. Faithful
/// to the documented link table: duplicate known params
/// rejected, unknown params ignored (forward compat),
/// `+` stays a plus, mode aliases expanded.
({String ini, String label}) qeliLinkToIni(String link) {
  var text = link.trim();
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  if (!text.toLowerCase().startsWith('qeli://')) {
    throw const FormatException('Not a qeli:// link.');
  }
  // Control characters (incl. percent-encoded) are
  // rejected upstream before conversion.
  if (text.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
    throw const FormatException(
      'The qeli:// link contains control characters.',
    );
  }
  final uri = Uri.tryParse(text);
  if (uri == null || uri.host.isEmpty) {
    throw const FormatException('The qeli:// link has no server host.');
  }
  final port = uri.hasPort ? uri.port : 443;
  if (port < 1 || port > 65535) {
    throw const FormatException('The qeli:// link port is invalid.');
  }
  // Duplicate known parameters: Uri.queryParameters folds
  // them, so count from the raw query.
  final params = <String, String>{};
  if (uri.query.isNotEmpty) {
    for (final part in uri.query.split('&')) {
      if (part.isEmpty) continue;
      final eq = part.indexOf('=');
      final rawKey = eq < 0 ? part : part.substring(0, eq);
      final rawValue = eq < 0 ? '' : part.substring(eq + 1);
      final key = _pctDecode(rawKey).toLowerCase();
      if (key.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
        throw const FormatException(
          'The qeli:// link contains control characters.',
        );
      }
      final value = _pctDecode(rawValue);
      if (value.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
        throw const FormatException(
          'The qeli:// link contains control characters.',
        );
      }
      if (!_knownLinkParams.contains(key)) continue;
      if (params.containsKey(key)) {
        throw FormatException(
          'The qeli:// link repeats "$key" — rejected, '
          'a second value cannot clear the first.',
        );
      }
      params[key] = value;
    }
  }
  var proto = (params['proto'] ?? '').toLowerCase();
  var mode = (params['mode'] ?? '').toLowerCase();
  var quic = _linkBool(params['quic'], 'quic');
  // Mode aliases (upstream table).
  if (mode == 'udp-quic') {
    proto = 'udp';
    mode = 'fake-tls';
    quic = true;
  } else if (mode == 'udp-obfs') {
    proto = 'udp';
    mode = 'obfs';
  }
  if (proto.isNotEmpty && proto != 'tcp' && proto != 'udp') {
    throw FormatException('Qeli proto "$proto" is not tcp or udp.');
  }
  if (mode.isNotEmpty && !qeliModes.contains(mode)) {
    throw FormatException('Qeli mode "$mode" is not supported.');
  }
  final roaming = (params['roaming'] ?? '').toLowerCase();
  if (roaming.isNotEmpty &&
      roaming != 'auto' &&
      roaming != 'off' &&
      roaming != 'required') {
    throw FormatException(
      'Qeli roaming "$roaming" is not auto, off or required.',
    );
  }
  int? numParam(String key, {int? cap}) {
    final v = params[key];
    if (v == null || v.isEmpty) return null;
    final n = int.tryParse(v);
    if (n == null || n < 0) {
      throw FormatException('Qeli $key "$v" is not a valid number.');
    }
    return cap != null && n > cap ? cap : n;
  }

  final awg = _linkBool(params['awg'], 'awg');
  final jc = numParam('jc', cap: 128);
  var jmin = numParam('jmin', cap: 1400);
  var jmax = numParam('jmax', cap: 1400);
  if (awg) {
    jmin ??= 40;
    jmax ??= 300;
    if (jmin > jmax) jmin = jmax;
  }
  final mtu = numParam('mtu');
  // Build 2209 round 2 (M-2209-1): user/pass/label are
  // percent-decoded AFTER the raw-link control check,
  // so a `%0A` here decoded straight into extra INI
  // lines. Every decoded value that lands in the INI
  // (or the label) is checked now, host included.
  final user = _pctDecode(uri.userInfo.split(':').first);
  final pass = uri.userInfo.contains(':')
      ? _pctDecode(uri.userInfo.substring(uri.userInfo.indexOf(':') + 1))
      : '';
  _rejectControl('user', user);
  _rejectControl('password', pass);
  _rejectControl('server host', uri.host);
  if (uri.host.contains(RegExp(r'\s'))) {
    throw const FormatException('The qeli:// link host is invalid.');
  }
  final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
  final label = uri.fragment.isNotEmpty
      ? _pctDecode(uri.fragment)
      : 'Qeli ${uri.host}';
  _rejectControl('label', label);
  final lines = <String>[
    '[qeli]',
    'server = $host:$port',
    if (user.isNotEmpty) 'user = ${_qeliQuoteSecret(user)}',
    if (pass.isNotEmpty) 'pass = ${_qeliQuoteSecret(pass)}',
    if (proto.isNotEmpty) 'proto = $proto',
    if (mode.isNotEmpty) 'mode = $mode',
    if ((params['key'] ?? '').isNotEmpty) 'key = ${params['key']}',
    if ((params['sni'] ?? '').isNotEmpty) 'sni = ${params['sni']}',
    if ((params['rsid'] ?? '').isNotEmpty) 'reality_sid = ${params['rsid']}',
    if ((params['obfs'] ?? '').isNotEmpty) 'obfs_key = ${_qeliQuoteSecret(params['obfs']!)}',
    if ((params['front'] ?? '').isNotEmpty) 'front = ${params['front']}',
    if (quic) 'quic = true',
    if (awg) ...[
      'awg = true',
      if (jc != null) 'jc = $jc',
      'jmin = $jmin',
      'jmax = $jmax',
    ],
    if (mtu != null && mtu > 0) 'mtu = $mtu',
    if (roaming.isNotEmpty && roaming != 'auto') 'roaming = $roaming',
    if (params.containsKey('bind_static'))
      'bind_static = ${_linkBool(params['bind_static'], 'bind_static')}',
    if (params.containsKey('mtu_probe'))
      'mtu_probe = ${_linkBool(params['mtu_probe'], 'mtu_probe')}',
  ];
  return (ini: '${lines.join('\n')}\n', label: label);
}

bool _linkBool(String? v, String key) {
  if (v == null || v.isEmpty) return false;
  return switch (v.toLowerCase()) {
    'true' || '1' => true,
    'false' || '0' => false,
    _ => throw FormatException('Qeli $key "$v" is not true or false.'),
  };
}

String _pctDecode(String s) {
  try {
    return Uri.decodeComponent(s);
  } catch (_) {
    throw const FormatException(
      'The qeli:// link has invalid percent-encoding.',
    );
  }
}

/// Builds an INI from the manual form. Empty optionals are
/// omitted (core defaults apply); bind_static=false is
/// written explicitly when no key is given so TOFU is a
/// visible choice, never a silent weakening.
String buildQeliIni({
  required String host,
  required int port,
  required String user,
  required String pass,
  String proto = 'tcp',
  String mode = '',
  String key = '',
  String sni = '',
  String obfsKey = '',
}) {
  // Build 2209 round 2 (M-2209-1): a pasted newline in
  // any manual field is the same INI injection as the
  // link's %0A — refuse before a line is built.
  _rejectControl('server host', host);
  _rejectControl('user', user);
  _rejectControl('password', pass);
  _rejectControl('proto', proto);
  _rejectControl('mode', mode);
  _rejectControl('server key', key);
  _rejectControl('SNI', sni);
  _rejectControl('obfs key', obfsKey);
  final h = host.trim();
  final bracketed = h.contains(':') && !h.startsWith('[') ? '[$h]' : h;
  return [
    '[qeli]',
    'server = $bracketed:$port',
    'user = ${_qeliQuoteSecret(user)}',
    'pass = ${_qeliQuoteSecret(pass)}',
    'proto = $proto',
    if (mode.isNotEmpty) 'mode = $mode',
    if (key.trim().isNotEmpty) 'key = ${key.trim()}',
    if (key.trim().isEmpty) 'bind_static = false',
    if (sni.trim().isNotEmpty) 'sni = ${sni.trim()}',
    if (obfsKey.isNotEmpty) 'obfs_key = ${_qeliQuoteSecret(obfsKey)}',
    '',
  ].join('\n');
}

/// INI keys a qeli:// link can carry whole (build 2209
/// round 2, L-2209-4): everything else in a profile —
/// local policy (exclude/include/apps/dns/gateway/…),
/// unknown keys — cannot ride the link, and sharing
/// must say so instead of silently dropping it.
const _qeliLinkCarriedKeys = <String>{
  'server',
  'user',
  'pass',
  'proto',
  'mode',
  'key',
  'sni',
  'reality_sid',
  'obfs_key',
  'front',
  'quic',
  'awg',
  'jc',
  'jmin',
  'jmax',
  'mtu',
  'roaming',
  'bind_static',
  'mtu_probe',
};

/// The profile fields a qeli:// share link would DROP
/// or change (L-2209-4), named for the warning the UI
/// shows before copying. Empty means the link carries
/// the profile whole. A field set to the value the
/// link's own defaults reproduce (gateway on, roaming
/// auto, quic/awg off with no shaping numbers) is not
/// lossy and is not named.
List<String> qeliShareLossyFields(QeliProfile p) {
  final pairs = qeliIniPairs(p.ini);
  final lossy = <String>[];
  for (final key in pairs.keys) {
    if (!_qeliLinkCarriedKeys.contains(key)) lossy.add(key);
  }
  // gateway=false (split tunnel) has no link form; the
  // imported copy would full-tunnel instead.
  if (!_iniBool(pairs['gateway'], true)) {
    if (!lossy.contains('gateway')) lossy.add('gateway');
  } else {
    lossy.remove('gateway');
  }
  // kill_switch off is the link import's own default.
  if (!_iniBool(pairs['kill_switch'], false)) {
    lossy.remove('kill_switch');
  }
  // Shaping numbers without awg are dropped by the
  // link expansion (it only writes them under awg).
  if (!_iniBool(pairs['awg'], false)) {
    for (final k in const ['jc', 'jmin', 'jmax']) {
      if ((pairs[k] ?? '').isNotEmpty) lossy.add(k);
    }
  }
  lossy.sort();
  return lossy;
}

/// The share link for [p] (documented table; defaults
/// omitted). Throws when the INI has no inline password —
/// upstream refuses to export password_file/command
/// profiles, and so does Ember. Build 2209 round 2
/// (L-2209-4): every field the link CAN carry is now
/// written (front/awg/jc/jmin/jmax/mtu/roaming/
/// bind_static/mtu_probe were silently dropped — a
/// bind_static=false TOFU profile shared as a pinned
/// one its own import then refused); what it cannot
/// carry is named by [qeliShareLossyFields] for the
/// UI's warning, never dropped in silence.
String qeliProfileToLink(QeliProfile p) {
  final pairs = qeliIniPairs(p.ini);
  final s = p.summary;
  final pass = pairs['pass'] ?? '';
  if (pass.isEmpty) {
    throw const FormatException(
      'This profile has no inline password, so it cannot '
      'be shared as a qeli:// link.',
    );
  }
  String enc(String v) => Uri.encodeComponent(v);
  final host = s.host.contains(':') ? '[${s.host}]' : s.host;
  final awg = _iniBool(pairs['awg'], false);
  final roaming = (pairs['roaming'] ?? '').toLowerCase();
  final q = <String>[
    if (s.proto == 'udp') 'proto=udp',
    if (s.mode.isNotEmpty) 'mode=${s.mode}',
    if ((pairs['key'] ?? '').isNotEmpty) 'key=${enc(pairs['key']!)}',
    if ((pairs['sni'] ?? '').isNotEmpty) 'sni=${enc(pairs['sni']!)}',
    if ((pairs['reality_sid'] ?? '').isNotEmpty)
      'rsid=${enc(pairs['reality_sid']!)}',
    if ((pairs['obfs_key'] ?? '').isNotEmpty) 'obfs=${enc(pairs['obfs_key']!)}',
    if ((pairs['front'] ?? '').isNotEmpty) 'front=${enc(pairs['front']!)}',
    if (_iniBool(pairs['quic'], false)) 'quic=1',
    if (awg) ...[
      'awg=1',
      if ((pairs['jc'] ?? '').isNotEmpty) 'jc=${enc(pairs['jc']!)}',
      if ((pairs['jmin'] ?? '').isNotEmpty) 'jmin=${enc(pairs['jmin']!)}',
      if ((pairs['jmax'] ?? '').isNotEmpty) 'jmax=${enc(pairs['jmax']!)}',
    ],
    if ((pairs['mtu'] ?? '').isNotEmpty) 'mtu=${enc(pairs['mtu']!)}',
    if (roaming.isNotEmpty && roaming != 'auto') 'roaming=${enc(roaming)}',
    // bind_static rides the legacy link param the
    // importer already honours, so a TOFU profile
    // shares as TOFU (and a pinned one as pinned).
    if (pairs.containsKey('bind_static'))
      'bind_static=${_iniBool(pairs['bind_static'], true) ? 1 : 0}',
    if (pairs.containsKey('mtu_probe'))
      'mtu_probe=${_iniBool(pairs['mtu_probe'], false) ? 1 : 0}',
  ];
  return 'qeli://${enc(s.user)}:${enc(pass)}@$host:${s.port}'
      '${q.isEmpty ? '' : '?${q.join('&')}'}'
      '#${enc(p.name)}';
}
