/// Build 2208 round 5, lanes B+D — rescan r4 findings
/// LB8R4-1 (legacy SSID plaintext residuals: sealed +
/// legacy trusted list coexisting, truncated wifi
/// token, `]`-bearing trusted SSID) and lane D I1/I2
/// (localizer first-fa compile spike, SSID scrub
/// re-reading every store on every cold start).
/// Behavioural: on-disk trees, mocked vault channel,
/// compiled-pattern counter. Device/CI NOT claimed.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firefox_vpn/app_settings.dart';
import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/l10n/engine_message_localizer.dart';
import 'package:firefox_vpn/net/legacy_ssid_scrub.dart';
import 'package:firefox_vpn/net/network_key.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _ssid = 'HomeNetSentinel2208r5';
const _rawKey = 'wifi:$_ssid';
String get _hashedKey => persistedNetworkKey(_rawKey);

Future<Directory> _tree() => Directory.systemTemp.createTemp('ember2208r5bd-');

Future<File> _put(Directory root, String rel, String text) async {
  final f = File('${root.path}/$rel');
  await f.parent.create(recursive: true);
  await f.writeAsString(text);
  return f;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final en = lookupAppLocalizations(const ui.Locale('en'));
  final fa = lookupAppLocalizations(const ui.Locale('fa'));
  final persian = RegExp(r'[\u0600-\u06FF]');

  // I1 first: the compiled-pattern counter is
  // process-wide, so this group must run before any
  // other fa pattern render in the file.
  group('I1: patterns compile per-candidate, not as a table', () {
    test('exact, miss and matched renders compile ~nothing', () {
      // Exact hit: the pattern table is not touched.
      final exact = localizeEngineMessage(fa, 'unknown error');
      expect(persian.hasMatch(exact), isTrue);
      expect(debugCompiledPatternCount, 0);

      // A miss scans its first-word bucket (none) plus
      // the 55-pattern catch-all bucket — the literal
      // prefilter rejects them from SOURCE, so ~none
      // compile (pre-fix: all 312 compiled here).
      const unknown = 'My own server note from the provider';
      expect(localizeEngineMessage(fa, unknown), unknown);
      expect(debugCompiledPatternCount, lessThan(5));

      // A matched pattern compiles its candidate only.
      final matched = localizeEngineMessage(
        fa,
        'Subscription answered HTTP 403.',
      );
      expect(persian.hasMatch(matched), isTrue);
      expect(matched, contains('403'));
      expect(debugCompiledPatternCount, lessThan(8));

      // Catch-all (digit-start) template still matches.
      final digit = localizeEngineMessage(
        fa,
        '3 of 5 services answered through this node.',
      );
      expect(persian.hasMatch(digit), isTrue);
      expect(debugCompiledPatternCount, lessThan(12));

      // English never touches the table.
      expect(
        localizeEngineMessage(en, 'Subscription fetch failed.'),
        'Subscription fetch failed.',
      );
    });

    test('source lock: table carries sources, one compile site', () {
      final src = File('lib/l10n/engine_message_localizer.dart')
          .readAsStringSync();
      final table = src.substring(
        src.indexOf('final Map<String, List<_Pattern>> _patterns'),
      );
      expect(table.contains('RegExp('), isFalse);
      // _cfPrefix + the lazy getter are the only compiles.
      expect('RegExp('.allMatches(src).length, 2);
    });
  });

  group('LB8R4-1a: sealed + legacy trusted_ssids', () {
    late Directory root;
    late Map<String, String> vault;

    setUp(() async {
      root = await _tree();
      vault = {};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), (
            call,
          ) async {
            final args = call.arguments as Map?;
            switch (call.method) {
              case 'secretStore':
                vault[args!['key'] as String] = args['value'] as String;
                return true;
              case 'secretLoad':
                return vault[args!['key'] as String];
              case 'secretDelete':
                vault.remove(args!['key'] as String);
                return null;
              default:
                return null;
            }
          });
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app/android'), null);
      await root.delete(recursive: true);
    });

    Future<File> settingsDoc(List<String> legacy) => _put(
      root,
      'core/app-settings.json',
      jsonEncode({
        'language': 'en',
        'ember_en_default': true,
        if (legacy.isNotEmpty) 'trusted_ssids': legacy,
      }),
    );

    test('sealed copy wins and the plaintext list is rewritten out', () async {
      vault['trusted_ssids'] = jsonEncode(['VaultNet']);
      final f = await settingsDoc([_ssid]);
      final s = await AppSettings.load('${root.path}/core');
      expect(s.trustedSsids, ['VaultNet']);
      final text = await f.readAsString();
      expect(text.contains(_ssid), isFalse);
      expect(text.contains('trusted_ssids'), isFalse);
    });

    test('sealed empty list + legacy: plaintext still rewritten out', () async {
      vault['trusted_ssids'] = '[]';
      final f = await settingsDoc([_ssid]);
      final s = await AppSettings.load('${root.path}/core');
      expect(s.trustedSsids, isEmpty);
      expect((await f.readAsString()).contains(_ssid), isFalse);
    });

    test('unreadable sealed value keeps the only readable copy', () async {
      vault['trusted_ssids'] = 'not-json{';
      final f = await settingsDoc([_ssid]);
      final s = await AppSettings.load('${root.path}/core');
      expect(s.trustedSsids, [_ssid]);
      expect((await f.readAsString()).contains(_ssid), isTrue);
    });

    test('sealed only, no legacy: document untouched', () async {
      vault['trusted_ssids'] = jsonEncode(['VaultNet']);
      final f = await settingsDoc(const []);
      final before = await f.readAsString();
      final s = await AppSettings.load('${root.path}/core');
      expect(s.trustedSsids, ['VaultNet']);
      expect(await f.readAsString(), before);
    });
  });

  group('LB8R4-1b/c: damaged-file textual scrub', () {
    test('truncated mid-token wifi key hashes (SSID fully present)', () async {
      final root = await _tree();
      addTearDown(() => root.delete(recursive: true));
      final f = await _put(
        root,
        'warp/learning.json.corrupt',
        '{"version":1,"networks":[{"networkKey":"$_rawKey',
      );
      expect(await scrubLegacySsidFile(f), isTrue);
      final text = await f.readAsString();
      expect(text.contains(_ssid), isFalse);
      expect(text, contains(_hashedKey));
      expect(text, startsWith('{"version":1,"networks":[{"networkKey":'));
    });

    test('truncated through a partial escape; newline-cut token', () async {
      final root = await _tree();
      addTearDown(() => root.delete(recursive: true));
      // Damage cut through a \uXXXX escape of the SSID.
      final partial = await _put(
        root,
        'a.json.corrupt',
        '{"k":"wifi:Home\\u00',
      );
      expect(await scrubLegacySsidFile(partial), isTrue);
      final partialText = await partial.readAsString();
      expect(partialText.contains('Home'), isFalse);
      expect(partialText, contains('wifi:h:'));

      // Token cut by a newline, later bytes preserved.
      final cut = await _put(
        root,
        'b.json.corrupt',
        '{"k":"$_rawKey\n,"other":1}',
      );
      expect(await scrubLegacySsidFile(cut), isTrue);
      final cutText = await cut.readAsString();
      expect(cutText.contains(_ssid), isFalse);
      expect(cutText, contains(_hashedKey));
      expect(cutText, endsWith('\n,"other":1}'));
    });

    test('truncated hashed prefix and coarse key left as found', () async {
      final root = await _tree();
      addTearDown(() => root.delete(recursive: true));
      const text = '{"a":"wifi:h:0123abcd';
      final f = await _put(root, 'a.json.corrupt', text);
      expect(await scrubLegacySsidFile(f), isFalse);
      expect(await f.readAsString(), text);
    });

    test(
      'trusted SSID containing ] clears whole list (damaged sibling)',
      () async {
        final root = await _tree();
        addTearDown(() => root.delete(recursive: true));
        final f = await _put(
          root,
          'core/app-settings.json.corrupt',
          '{"trusted_ssids":["Home]$_ssid","Other[Net"],"language":"en",',
        );
        expect(await scrubLegacySsidFile(f), isTrue);
        final text = await f.readAsString();
        expect(text.contains(_ssid), isFalse);
        expect(text.contains('Other[Net'), isFalse);
        expect(text, contains('"trusted_ssids":[]'));
        expect(text, contains('"language":"en"'));
      },
    );

    test(
      'truncated trusted list clears to EOF; empty list untouched',
      () async {
        final root = await _tree();
        addTearDown(() => root.delete(recursive: true));
        final truncated = await _put(
          root,
          'core/app-settings.json.bak',
          '{"language":"en","trusted_ssids":["$_ssid',
        );
        expect(await scrubLegacySsidFile(truncated), isTrue);
        final text = await truncated.readAsString();
        expect(text.contains(_ssid), isFalse);
        expect(text, endsWith('"trusted_ssids":[]'));

        // Already-empty list in a damaged sibling: no
        // rewrite (round-4 minor / I2 miniature).
        const emptyText = '{"trusted_ssids":[],"language":';
        final empty = await _put(root, 'core/app-settings.json.tmp', emptyText);
        expect(await scrubLegacySsidFile(empty), isFalse);
        expect(await empty.readAsString(), emptyText);
      },
    );

    test('structural sibling: string-form trusted value clears', () async {
      final root = await _tree();
      addTearDown(() => root.delete(recursive: true));
      final f = await _put(
        root,
        'core/app-settings.json.corrupt.1',
        jsonEncode({'trusted_ssids': _ssid, 'language': 'en'}),
      );
      expect(await scrubLegacySsidFile(f), isTrue);
      final doc = jsonDecode(await f.readAsString()) as Map;
      expect(doc['trusted_ssids'], isEmpty);
      expect(doc['language'], 'en');
    });
  });

  group('I2: stat latch over the startup scrub', () {
    test(
      'unchangeable token: latched, skipped, re-visited on change',
      () async {
        final root = await _tree();
        addTearDown(() => root.delete(recursive: true));
        final dataDir = '${root.path}/core';
        await Directory(dataDir).create(recursive: true);
        // False-positive shape: a remark value named
        // wifi:… — precheck hits, scrub cannot change it.
        final legacy = '{"$_rawKey":1}';
        final remark = '{"name":"wifi:x"}'.padRight(legacy.length);
        final store = await _put(root, 'xray/state.json', remark);
        final mtime = DateTime(2026, 1, 2, 3, 4, 5);
        await store.setLastModified(mtime);

        expect(await scrubLegacySsidStoresAtStartup(dataDir), 0);
        final latchFile = File('$dataDir/.ssid-scrub-latch.json');
        expect(await latchFile.exists(), isTrue);
        final latchText = await latchFile.readAsString();
        expect(latchText.contains('xray/state.json'), isTrue);
        expect(latchText.contains(_ssid), isFalse);

        // Same size + same mtime replacement is skipped
        // (the documented latch bound — proves no read).
        await store.writeAsString(legacy);
        await store.setLastModified(mtime);
        expect(await scrubLegacySsidStoresAtStartup(dataDir), 0);
        expect(await store.readAsString(), legacy);
        // The latch itself is not rewritten on a skip run.
        expect(await latchFile.readAsString(), latchText);

        // Any mtime change re-visits and scrubs it.
        await store.setLastModified(mtime.add(const Duration(days: 1)));
        expect(await scrubLegacySsidStoresAtStartup(dataDir), 1);
        final scrubbedText = await store.readAsString();
        expect(scrubbedText.contains(_ssid), isFalse);
        expect(scrubbedText, contains(_hashedKey));

        // And the scrubbed shape latches in turn.
        expect(await scrubLegacySsidStoresAtStartup(dataDir), 0);
      },
    );

    test(
      'new sibling after latch is visited; failed file not latched',
      () async {
        final root = await _tree();
        addTearDown(() => root.delete(recursive: true));
        final dataDir = '${root.path}/core';
        await Directory(dataDir).create(recursive: true);
        await _put(root, 'xray/state.json', '{"profiles":[]}');
        // A directory where a store belongs: unreadable,
        // must retry next start rather than latch.
        await Directory('${root.path}/warp/learning.json')
            .create(recursive: true);

        expect(await scrubLegacySsidStoresAtStartup(dataDir), 0);
        final latch = jsonDecode(
          await File('$dataDir/.ssid-scrub-latch.json').readAsString(),
        ) as Map;
        final files = (latch['files'] as Map).keys.cast<String>();
        expect(files, contains('xray/state.json'));
        expect(files, isNot(contains('warp/learning.json')));

        // Fresh quarantine sibling + the store now a real
        // legacy file: both visited on the next start.
        await Directory('${root.path}/warp/learning.json').delete();
        await _put(root, 'warp/learning.json', '{"$_rawKey":{}}');
        await _put(root, 'xray/state.json.corrupt', '{"$_rawKey":{}}');
        expect(await scrubLegacySsidStoresAtStartup(dataDir), 2);
        expect(
          (await File(
            '${root.path}/warp/learning.json',
          ).readAsString()).contains(_ssid),
          isFalse,
        );
        expect(
          (await File(
            '${root.path}/xray/state.json.corrupt',
          ).readAsString()).contains(_ssid),
          isFalse,
        );
      },
    );

    test('damaged latch reads as empty and is rewritten', () async {
      final root = await _tree();
      addTearDown(() => root.delete(recursive: true));
      final dataDir = '${root.path}/core';
      await _put(root, 'core/.ssid-scrub-latch.json', 'garbage{');
      await _put(root, 'xray/state.json', '{"$_rawKey":{}}');
      expect(await scrubLegacySsidStoresAtStartup(dataDir), 1);
      final latch = jsonDecode(
        await File('$dataDir/.ssid-scrub-latch.json').readAsString(),
      ) as Map;
      expect((latch['files'] as Map).keys, contains('xray/state.json'));
      expect(await scrubLegacySsidStoresAtStartup(dataDir), 0);
    });
  });
}
