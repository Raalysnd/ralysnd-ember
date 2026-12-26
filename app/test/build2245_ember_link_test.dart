import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/xray/ember_link.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

void main() {
  group('build 2245 ember:// links', () {
    test('subscription link round-trips without fetching anything', () {
      const url = 'https://subs.example.com/feed?token=dummy';
      final encoded = emberSubscriptionLink(url, name: 'Example feed');
      final (link, refusal) = parseEmberLink(encoded);

      expect(refusal, isNull);
      expect(link, isNotNull);
      expect(link!.kind, EmberLinkKind.subscription);
      expect(link.target, url);
      expect(link.name, 'Example feed');
      expect(link.host, 'subs.example.com');
      expect(link.profile, isNull);
      expect(link.cleartext, isFalse);
    });

    test('cleartext subscription is identified for the warning', () {
      final (link, refusal) = parseEmberLink(
        emberSubscriptionLink('http://subs.example.com/feed'),
      );
      expect(refusal, isNull);
      expect(link!.cleartext, isTrue);
    });

    test('node link round-trips and previews the parsed profile', () {
      const share =
          'trojan://dummy-password@node.example.com:8443'
          '?security=tls#Preview%20node';
      final encoded = emberNodeLink(share, name: 'Chosen name');
      final (link, refusal) = parseEmberLink(encoded);

      expect(refusal, isNull);
      expect(link, isNotNull);
      expect(link!.kind, EmberLinkKind.node);
      expect(link.target, share);
      expect(link.name, 'Chosen name');
      expect(link.host, 'node.example.com');
      expect(link.profile, isNotNull);
      expect(link.profile!.protocol, Protocol.trojan);
      expect(link.profile!.address, 'node.example.com');
      expect(link.profile!.port, 8443);
    });

    test('host aliases and tolerated path forms parse', () {
      final sub = Uri(
        scheme: 'ember',
        host: 'install-sub',
        queryParameters: {'url': 'https://subs.example.com/feed'},
      ).toString();
      final node = Uri(
        scheme: 'ember',
        host: 'install-node',
        queryParameters: {
          'link': 'trojan://dummy@node.example.com:443?security=tls#N',
        },
      ).toString();
      final pathSub =
          'ember:///sub?url=${Uri.encodeQueryComponent('https://subs.example.com/feed')}';
      final addNode =
          'ember://add/node?link=${Uri.encodeQueryComponent('trojan://dummy@node.example.com:443?security=tls#N')}';

      expect(parseEmberLink(sub).$1?.kind, EmberLinkKind.subscription);
      expect(parseEmberLink(node).$1?.kind, EmberLinkKind.node);
      expect(parseEmberLink(pathSub).$1?.kind, EmberLinkKind.subscription);
      expect(parseEmberLink(addNode).$1?.kind, EmberLinkKind.node);
    });

    test('refusals are explicit and nested links are not unwrapped', () {
      expect(
        parseEmberLink('https://example.com').$2,
        EmberLinkRefusal.notEmber,
      );
      expect(
        parseEmberLink('ember://unknown?url=x').$2,
        EmberLinkRefusal.unknownKind,
      );
      expect(parseEmberLink('ember://sub').$2, EmberLinkRefusal.missingTarget);
      expect(parseEmberLink('ember://node').$2, EmberLinkRefusal.missingTarget);
      expect(
        parseEmberLink(
          'ember://sub?url=${Uri.encodeQueryComponent('ftp://example.com/feed')}',
        ).$2,
        EmberLinkRefusal.badTarget,
      );
      expect(
        parseEmberLink(
          'ember://node?link=${Uri.encodeQueryComponent('not-a-share-link')}',
        ).$2,
        EmberLinkRefusal.badTarget,
      );
      final nested = emberNodeLink(
        emberSubscriptionLink('https://subs.example.com/feed'),
      );
      expect(parseEmberLink(nested).$2, EmberLinkRefusal.badTarget);
    });

    test('protected-share links are not claimed by this feature', () {
      const share = 'ember://share/dummy';
      expect(isEmberLinkLine(share), isFalse);
      expect(emberLinkLines(share), isEmpty);
      expect(withoutEmberLinkLines(share), share);
      expect(parseEmberLink(share).$2, EmberLinkRefusal.notEmber);
    });

    test('mixed paste keeps ordinary lines for the existing importer', () {
      final sub = emberSubscriptionLink('https://subs.example.com/feed');
      final node = emberNodeLink(
        'trojan://dummy@node.example.com:443?security=tls#N',
      );
      final text =
          'trojan://dummy@other.example.com:443#Other\n'
          '$sub\n'
          'ember://share/dummy\n'
          '$node';

      expect(emberLinkLines(text), [sub, node]);
      expect(
        withoutEmberLinkLines(text),
        'trojan://dummy@other.example.com:443#Other\nember://share/dummy',
      );
    });

    test('Android intent and native allowlist include ember', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      final activity = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt',
      ).readAsStringSync();

      expect(manifest, contains('<data android:scheme="ember" />'));
      expect(activity, contains('"ember", "ovpn", "openvpn", "qeli"'));
    });

    test('preview source gates add/import behind the Add confirmation', () {
      final source = File('lib/ui/ember/qr_pages.dart').readAsStringSync();
      final previewStart = source.indexOf('Future<bool> showEmberLinkPreview');
      final previewEnd = source.indexOf('Future<String?> previewEmberLinksIn');
      expect(previewStart, greaterThanOrEqualTo(0));
      expect(previewEnd, greaterThan(previewStart));
      final preview = source.substring(previewStart, previewEnd);

      expect(preview, contains('confirmLabel: l.ember2245LinkAdd'));
      expect(
        preview.indexOf('confirmLabel: l.ember2245LinkAdd'),
        lessThan(
          preview.indexOf('_importWithFeedback(context, xray, link.target)'),
        ),
      );
      expect(
        preview.indexOf('confirmLabel: l.ember2245LinkAdd'),
        lessThan(preview.indexOf('xray.addSubscription(link.target')),
      );
      expect(source, contains('if (isEmberLinkLine(code))'));
      expect(source, contains('await previewEmberLinksIn('));
    });

    test('version pins moved to 2245', () {
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('version: 2.2.0+2248'),
      );
      expect(
        File('lib/app_info.dart').readAsStringSync(),
        contains("defaultValue: '2248'"),
      );
    });
  });
}
