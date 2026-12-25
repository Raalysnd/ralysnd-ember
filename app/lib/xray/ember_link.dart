/// Build 2245 (owner pick 2026-12-25, feature 6): ember://
/// subscription / node deep links with a preview.
///
/// Canonical forms (the hiddify://install-sub shape, Ember's
/// own scheme):
///
///   `ember://sub?url=...&name=...`
///   `ember://node?link=...&name=...`
///
/// Parsing is pure and offline: nothing is downloaded and
/// nothing is added until the user presses Add on the
/// preview (qr_pages.dart showEmberLinkPreview). The
/// protected-share form ember://share/… (build 2030,
/// shared_link.dart) is NOT claimed here — it keeps its
/// password flow.
library;

import 'link_parser.dart';
import 'xray_models.dart';

enum EmberLinkKind { subscription, node }

/// One parsed ember:// link, ready for the preview dialog.
/// For a subscription, [target] is the subscription URL and
/// [profile] is null (the body is NOT fetched for the
/// preview). For a node, [target] is the inner share link
/// and [profile] is its parsed form (parsed, never stored,
/// until Add).
class EmberLink {
  const EmberLink({
    required this.kind,
    required this.target,
    required this.name,
    this.profile,
  });

  final EmberLinkKind kind;
  final String target;
  final String name;
  final Profile? profile;

  bool get isSubscription => kind == EmberLinkKind.subscription;

  /// The host the preview names: the subscription host, or
  /// the node's server address.
  String get host => isSubscription
      ? (Uri.tryParse(target)?.host ?? '')
      : (profile?.address ?? '');

  /// True when adding would fetch over cleartext http —
  /// the preview warns and the add path still runs the
  /// existing explicit cleartext confirm.
  bool get cleartext =>
      isSubscription && target.trim().toLowerCase().startsWith('http://');
}

/// Why an ember:// text was refused, for the plain-language
/// message. Null from [parseEmberLink] with no reason means
/// the text is not an ember:// sub/node link at all.
enum EmberLinkRefusal { notEmber, unknownKind, missingTarget, badTarget }

/// True when [line] claims to be an ember:// sub/node link
/// (valid or not) — entry points route it to the preview /
/// refusal instead of the generic link parser, which would
/// only drop it silently. ember://share/ is excluded.
bool isEmberLinkLine(String line) {
  final t = line.trim().toLowerCase();
  return t.startsWith('ember://') && !t.startsWith('ember://share/');
}

/// Every ember:// sub/node line in [text], in order.
List<String> emberLinkLines(String text) => [
  for (final line in text.split(RegExp(r'[\r\n]')))
    if (isEmberLinkLine(line)) line.trim(),
];

/// [text] with its ember:// sub/node lines removed — the
/// remainder a paste import may still process normally
/// while each ember link waits for its own preview Add.
String withoutEmberLinkLines(String text) => text
    .split(RegExp(r'[\r\n]'))
    .where((line) => !isEmberLinkLine(line))
    .join('\n');

/// Parses one ember:// sub/node link. Returns the link, or
/// null with [refusal] set through the record's second
/// field when the text claimed the scheme but is unusable.
/// A non-ember text returns (null, notEmber).
(EmberLink?, EmberLinkRefusal?) parseEmberLink(String text) {
  final t = text.trim();
  if (!isEmberLinkLine(t)) return (null, EmberLinkRefusal.notEmber);
  final uri = Uri.tryParse(t);
  if (uri == null) return (null, EmberLinkRefusal.badTarget);
  // Host form is canonical (ember://sub?…); the path form
  // ember:///sub?… and ember://add/sub?… are tolerated so a
  // hand-typed or panel-generated variant still lands.
  var kindWord = uri.host.toLowerCase();
  if (kindWord.isEmpty || kindWord == 'add') {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    kindWord = segments.isEmpty ? '' : segments.last.toLowerCase();
  }
  final kind = switch (kindWord) {
    'sub' || 'subscription' || 'install-sub' => EmberLinkKind.subscription,
    'node' || 'config' || 'install-node' => EmberLinkKind.node,
    _ => null,
  };
  if (kind == null) return (null, EmberLinkRefusal.unknownKind);
  final params = uri.queryParameters;
  final name = (params['name'] ?? '').trim();
  if (kind == EmberLinkKind.subscription) {
    final url = (params['url'] ?? params['link'] ?? '').trim();
    if (url.isEmpty) return (null, EmberLinkRefusal.missingTarget);
    final target = Uri.tryParse(url);
    if (target == null ||
        (target.scheme != 'https' && target.scheme != 'http') ||
        target.host.isEmpty) {
      return (null, EmberLinkRefusal.badTarget);
    }
    return (EmberLink(kind: kind, target: url, name: name), null);
  }
  final link = (params['link'] ?? params['url'] ?? '').trim();
  if (link.isEmpty) return (null, EmberLinkRefusal.missingTarget);
  // A nested ember link is refused, never unwrapped in a
  // loop; the inner link must be a real share link.
  if (isEmberLinkLine(link)) return (null, EmberLinkRefusal.badTarget);
  final profile = parseLink(link);
  if (profile == null) return (null, EmberLinkRefusal.badTarget);
  return (
    EmberLink(
      kind: kind,
      target: link,
      name: name.isNotEmpty ? name : profile.name,
      profile: profile,
    ),
    null,
  );
}

/// The canonical ember:// link for a subscription.
String emberSubscriptionLink(String url, {String name = ''}) => Uri(
  scheme: 'ember',
  host: 'sub',
  queryParameters: {'url': url, if (name.trim().isNotEmpty) 'name': name},
).toString();

/// The canonical ember:// link for one node's share link.
String emberNodeLink(String shareLink, {String name = ''}) => Uri(
  scheme: 'ember',
  host: 'node',
  queryParameters: {
    'link': shareLink,
    if (name.trim().isNotEmpty) 'name': name,
  },
).toString();
