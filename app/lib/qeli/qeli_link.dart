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

  /// The full `[qeli]` INI, credentials included. Stored
  /// only in noBackupFilesDir (0600 atomic store).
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
    if (line.isEmpty || line.startsWith('#') || line.startsWith(';')) {
      continue;
    }
    if (line.startsWith('[')) {
      inQeli = line.toLowerCase() == '[qeli]';
      continue;
    }
    if (!inQeli) continue;
    final eq = line.indexOf('=');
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
  if (ini.length > 256 * 1024) {
    return 'The Qeli config is larger than 256 KiB, the '
        'client limit.';
  }
  // Duplicate scalar keys in [qeli] are rejected upstream.
  final seen = <String>{};
  var inQeli = false;
  var sawQeli = false;
  for (final rawLine in ini.split('\n')) {
    final line = rawLine.trim();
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
    final eq = line.indexOf('=');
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
  final user = _pctDecode(uri.userInfo.split(':').first);
  final pass = uri.userInfo.contains(':')
      ? _pctDecode(uri.userInfo.substring(uri.userInfo.indexOf(':') + 1))
      : '';
  final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
  final label = uri.fragment.isNotEmpty
      ? _pctDecode(uri.fragment)
      : 'Qeli ${uri.host}';
  final lines = <String>[
    '[qeli]',
    'server = $host:$port',
    if (user.isNotEmpty) 'user = $user',
    if (pass.isNotEmpty) 'pass = $pass',
    if (proto.isNotEmpty) 'proto = $proto',
    if (mode.isNotEmpty) 'mode = $mode',
    if ((params['key'] ?? '').isNotEmpty) 'key = ${params['key']}',
    if ((params['sni'] ?? '').isNotEmpty) 'sni = ${params['sni']}',
    if ((params['rsid'] ?? '').isNotEmpty) 'reality_sid = ${params['rsid']}',
    if ((params['obfs'] ?? '').isNotEmpty) 'obfs_key = ${params['obfs']}',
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
  final h = host.trim();
  final bracketed = h.contains(':') && !h.startsWith('[') ? '[$h]' : h;
  return [
    '[qeli]',
    'server = $bracketed:$port',
    'user = ${user.trim()}',
    'pass = $pass',
    'proto = $proto',
    if (mode.isNotEmpty) 'mode = $mode',
    if (key.trim().isNotEmpty) 'key = ${key.trim()}',
    if (key.trim().isEmpty) 'bind_static = false',
    if (sni.trim().isNotEmpty) 'sni = ${sni.trim()}',
    if (obfsKey.trim().isNotEmpty) 'obfs_key = ${obfsKey.trim()}',
    '',
  ].join('\n');
}

/// The share link for [p] (documented table; defaults
/// omitted). Throws when the INI has no inline password —
/// upstream refuses to export password_file/command
/// profiles, and so does Ember.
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
  final host = s.host.contains(':') ? '[${s.host}]' : s.host;
  final q = <String>[
    if (s.proto == 'udp') 'proto=udp',
    if (s.mode.isNotEmpty) 'mode=${s.mode}',
    if ((pairs['key'] ?? '').isNotEmpty)
      'key=${Uri.encodeComponent(pairs['key']!)}',
    if ((pairs['sni'] ?? '').isNotEmpty)
      'sni=${Uri.encodeComponent(pairs['sni']!)}',
    if ((pairs['reality_sid'] ?? '').isNotEmpty)
      'rsid=${Uri.encodeComponent(pairs['reality_sid']!)}',
    if ((pairs['obfs_key'] ?? '').isNotEmpty)
      'obfs=${Uri.encodeComponent(pairs['obfs_key']!)}',
    if (_iniBool(pairs['quic'], false)) 'quic=1',
  ];
  return 'qeli://${Uri.encodeComponent(s.user)}:'
      '${Uri.encodeComponent(pass)}@$host:${s.port}'
      '${q.isEmpty ? '' : '?${q.join('&')}'}'
      '#${Uri.encodeComponent(p.name)}';
}
