/// Build 2247 (#4): BYOK AI assistant — the user's own
/// Gemini / OpenAI-compatible key (stored in the vault
/// by the page, never in settings, never logged) answers
/// over a scrubbed snapshot of settings + journal, and
/// proposes changes as visible action cards the user
/// applies or dismisses. Nothing the model returns is
/// executed directly: cards are validated against a
/// small allowlist here, destructive cards ask again in
/// the page, and every applied card pushes an inverse
/// onto the undo stack.
///
/// Privacy contract:
/// - the context is an ALLOWLIST of settings fields
///   (booleans/enums/counts — no addresses, no UUIDs, no
///   subscription URLs, no profile credentials);
/// - journal lines and the user's own message pass
///   [scrubSecrets] before sending;
/// - the key travels only in the provider auth header.
library;

import 'dart:convert';

/// Vault key for the BYOK API key (SecretStore).
const byokVaultKey = 'byok_ai_key';

/// Settings toggles the assistant may propose flipping.
/// Deliberately small and safe: feature gates and
/// behaviour switches, never credentials, ports, DNS
/// servers or anything that could strand the user.
const byokToggleAllowlist = <String>{
  'blindRelayEnabled',
  'blindRelayAutoMove',
  'personaMixEnabled',
  'evasionAgentEnabled',
  'gomaxprocsCap',
  'sniffRouteOnly',
  'exitServerBadge',
  'quietDeadWgPeer',
  'autoPingSecondPass',
  'poisonedConnectionRetirement',
  'dpiLabEnabled',
  'muxEnabled',
  'fragmentEnabled',
  'fakeDns',
  'blockQuic',
};

/// Scrubs secrets out of text bound for the provider:
/// share links, UUIDs, credential assignments, bearer
/// tokens, URL userinfo, private-key blocks and long
/// opaque tokens. [knownSecrets] (the key itself, any
/// credential the caller holds) are removed verbatim
/// first. This is defence in depth over the allowlist
/// context, not a guarantee — the page says so.
String scrubSecrets(String text, {List<String> knownSecrets = const []}) {
  var out = text;
  for (final secret in knownSecrets) {
    if (secret.length >= 6) out = out.replaceAll(secret, '[scrubbed]');
  }
  out = out.replaceAll(
    RegExp(
      r'-----BEGIN [^-]*PRIVATE KEY-----[\s\S]*?-----END [^-]*PRIVATE KEY-----',
    ),
    '[scrubbed-key]',
  );
  // Share links carry credentials in the URI itself.
  out = out.replaceAll(
    RegExp(
      r'\b(?:vless|vmess|trojan|ss|hysteria2|hy2|tuic|wireguard|wg|socks5?|http)://\S+',
    ),
    '[scrubbed-link]',
  );
  // URL userinfo anywhere else.
  out = out.replaceAllMapped(
    RegExp(r'(https?://)[^/@\s]+@'),
    (m) => '${m[1]}[scrubbed]@',
  );
  // UUIDs.
  out = out.replaceAll(
    RegExp(
      r'\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b',
    ),
    '[scrubbed-id]',
  );
  // key=value / "key": "value" credential assignments.
  out = out.replaceAllMapped(
    RegExp(
      r'((?:password|passwd|secret|token|api[_-]?key|private[_-]?key|uuid|credential|auth)[\w-]*["\x27]?\s*[:=]\s*["\x27]?)[^\s",}\x27]+',
      caseSensitive: false,
    ),
    (m) => '${m[1]}[scrubbed]',
  );
  // Bearer tokens.
  out = out.replaceAll(
    RegExp(r'\bBearer\s+\S+', caseSensitive: false),
    'Bearer [scrubbed]',
  );
  // Long opaque tokens (base64-ish, 32+ chars with mixed
  // classes) — profile names and sentences survive.
  out = out.replaceAllMapped(
    RegExp(
      r'\b(?=[A-Za-z0-9+/=_-]{32,}\b)(?=.*[A-Z])(?=.*[a-z])(?=.*[0-9])[A-Za-z0-9+/=_-]+\b',
    ),
    (_) => '[scrubbed-token]',
  );
  return out;
}

/// The allowlisted settings snapshot sent as context.
/// [settingsJson] is XraySettings.toJson(); only the
/// fields named here survive, so a future secret field
/// cannot leak by being added to the store.
Map<String, Object?> byokSettingsContext(Map<String, dynamic> settingsJson) {
  const allowed = <String>{
    ...byokToggleAllowlist,
    'concordEnabled',
    'qeliEnabled',
    'zurvanEnabled',
    'trustTunnelEnabled',
    'sudokuEnabled',
    'underlay',
    'logLevel',
    'domainStrategy',
    'muxConcurrency',
    'fragmentLength',
    'fragmentInterval',
    'ipv6Route',
    'adaptiveFailover',
    'autoFastestGroup',
  };
  return {
    for (final key in allowed)
      if (settingsJson.containsKey(key)) key: settingsJson[key],
  };
}

/// One proposed action card, validated. [kind] is
/// 'toggle' | 'selectProfile' | 'deleteProfile' |
/// 'disconnect'. Destructive kinds ([destructive]) ask
/// again before applying, whatever the model said.
class ByokAction {
  const ByokAction({
    required this.kind,
    required this.title,
    this.settingKey = '',
    this.value = false,
    this.profileName = '',
  });

  final String kind;
  final String title;
  final String settingKey;
  final bool value;
  final String profileName;

  bool get destructive => kind == 'deleteProfile' || kind == 'disconnect';
}

/// Parses the model's reply into (visible text, cards).
/// Cards ride a fenced ```ember-actions JSON array; any
/// entry outside the allowlist is dropped and counted in
/// [dropped] so the page can say the model proposed
/// something the app will not do.
({String text, List<ByokAction> actions, int dropped}) parseByokReply(
  String reply,
) {
  final fence = RegExp(r'```ember-actions\s*([\s\S]*?)```').firstMatch(reply);
  if (fence == null) return (text: reply.trim(), actions: const [], dropped: 0);
  final text = reply.replaceRange(fence.start, fence.end, '').trim();
  final actions = <ByokAction>[];
  var dropped = 0;
  try {
    final decoded = jsonDecode(fence.group(1)!.trim());
    if (decoded is List) {
      for (final entry in decoded) {
        final action = _validateAction(entry);
        if (action == null) {
          dropped++;
        } else {
          actions.add(action);
        }
      }
    }
  } catch (_) {
    dropped++;
  }
  return (text: text, actions: actions, dropped: dropped);
}

ByokAction? _validateAction(Object? entry) {
  if (entry is! Map) return null;
  final kind = entry['kind'];
  final title = (entry['title'] ?? '').toString().trim();
  if (title.isEmpty || title.length > 160) return null;
  switch (kind) {
    case 'toggle':
      final key = entry['setting'];
      final value = entry['value'];
      if (key is! String || !byokToggleAllowlist.contains(key)) return null;
      if (value is! bool) return null;
      return ByokAction(
        kind: 'toggle',
        title: title,
        settingKey: key,
        value: value,
      );
    case 'selectProfile':
    case 'deleteProfile':
      final name = (entry['profile'] ?? '').toString().trim();
      if (name.isEmpty || name.length > 120) return null;
      return ByokAction(kind: kind as String, title: title, profileName: name);
    case 'disconnect':
      return ByokAction(kind: 'disconnect', title: title);
    default:
      return null;
  }
}

/// The system prompt: role, the card grammar, and the
/// rule that changes are proposals, never done deeds.
String byokSystemPrompt() =>
    'You are the assistant inside Ember, a VPN client. '
    'Answer helpfully and briefly. You are given a '
    'scrubbed settings snapshot and recent journal '
    'lines. You cannot change anything yourself: to '
    'propose a change, end your reply with a fenced '
    'block:\n'
    '```ember-actions\n'
    '[{"kind":"toggle","setting":"personaMixEnabled",'
    '"value":true,"title":"Turn on persona mix"}]\n'
    '```\n'
    'Allowed kinds: toggle (setting must be one of '
    '${byokToggleAllowlist.join(', ')}; value true/false), '
    'selectProfile and deleteProfile (with "profile": '
    'the exact config name), disconnect. The user sees '
    'each proposal as a card and decides. Never claim '
    'a change is already done. Never ask for passwords, '
    'keys or config links.';

/// Builds the provider request (url, headers, body) for
/// one chat turn. The key appears ONLY in the auth
/// header. [baseUrl] is validated https by the caller
/// (see [byokBaseUrlValid]); empty means provider default.
({Uri url, Map<String, String> headers, String body}) byokRequest({
  required String provider,
  required String model,
  required String baseUrl,
  required String apiKey,
  required String systemPrompt,
  required List<({String role, String text})> turns,
}) {
  if (provider == 'openai') {
    final base = baseUrl.isEmpty ? 'https://api.openai.com/v1' : baseUrl;
    return (
      url: Uri.parse('$base/chat/completions'),
      headers: {
        'content-type': 'application/json',
        'authorization': 'Bearer $apiKey',
      },
      body: jsonEncode({
        'model': model.isEmpty ? 'gpt-4o-mini' : model,
        'messages': [
          {'role': 'system', 'content': systemPrompt},
          for (final t in turns)
            {
              'role': t.role == 'user' ? 'user' : 'assistant',
              'content': t.text,
            },
        ],
      }),
    );
  }
  // Gemini generateContent.
  final m = model.isEmpty ? 'gemini-2.0-flash' : model;
  final base = baseUrl.isEmpty
      ? 'https://generativelanguage.googleapis.com/v1beta'
      : baseUrl;
  return (
    url: Uri.parse('$base/models/$m:generateContent'),
    headers: {'content-type': 'application/json', 'x-goog-api-key': apiKey},
    body: jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt},
        ],
      },
      'contents': [
        for (final t in turns)
          {
            'role': t.role == 'user' ? 'user' : 'model',
            'parts': [
              {'text': t.text},
            ],
          },
      ],
    }),
  );
}

/// Extracts the reply text from a provider response body,
/// or null when the shape is not recognised (the page
/// then shows the HTTP status, never the raw body —
/// error bodies can echo request details).
String? byokReplyText(String provider, String body) {
  try {
    final j = jsonDecode(body);
    if (j is! Map) return null;
    if (provider == 'openai') {
      final choices = j['choices'];
      if (choices is List && choices.isNotEmpty) {
        final msg = (choices.first as Map?)?['message'];
        final content = (msg as Map?)?['content'];
        if (content is String && content.isNotEmpty) return content;
      }
      return null;
    }
    final candidates = j['candidates'];
    if (candidates is List && candidates.isNotEmpty) {
      final content = (candidates.first as Map?)?['content'];
      final parts = (content as Map?)?['parts'];
      if (parts is List) {
        final text = [
          for (final part in parts)
            if (part is Map && part['text'] is String) part['text'] as String,
        ].join();
        if (text.isNotEmpty) return text;
      }
    }
    return null;
  } catch (_) {
    return null;
  }
}

/// A user-supplied base URL must be https with a host —
/// the key rides to it, so plain http is refused.
bool byokBaseUrlValid(String baseUrl) {
  if (baseUrl.isEmpty) return true;
  final uri = Uri.tryParse(baseUrl);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

/// One applied card's inverse, for Undo last / Undo all.
/// The page fills [undo] with the real reversal (previous
/// toggle value, previous selection, deleted-profile
/// restore); this stack only orders them.
class ByokUndoEntry {
  const ByokUndoEntry(this.label, this.undo);
  final String label;
  final Future<void> Function() undo;
}

class ByokUndoStack {
  final List<ByokUndoEntry> _entries = [];
  bool get isEmpty => _entries.isEmpty;
  int get length => _entries.length;
  List<String> get labels => [for (final e in _entries) e.label];

  void push(ByokUndoEntry entry) => _entries.add(entry);

  Future<String?> undoLast() async {
    if (_entries.isEmpty) return null;
    final entry = _entries.removeLast();
    await entry.undo();
    return entry.label;
  }

  Future<int> undoAll() async {
    var count = 0;
    while (_entries.isNotEmpty) {
      await undoLast();
      count++;
    }
    return count;
  }
}
