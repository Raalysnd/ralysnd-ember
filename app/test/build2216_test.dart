/// Build 2216 regression lock: independent rescan 2215 —
/// Medium A import dedupe fm/kcp/tcpHeader, Medium B
/// TalkBack bypass of IgnorePointer, Medium C1 scrub
/// JSON array/object + suffix-after keys, Medium C2
/// deleted retention refresh/UR/restore + vault orphans
/// + deleteSubscription own identifiers, Lows A1 fm
/// sidecar 10 protocols, A2/A3 Concord trojan/vision
/// tcp http-header, A4 raw-JSON case fold, B1 segmented
/// 48, B2 emergency/chain 48, B3 Mozilla donor pill
/// semantics, B4 use_build_context_synchronously sweep,
/// C1 hwid rehydrate, C2 clipboard, C3 bulk retain
/// batch + scrub cost, C4 clearLogs coherence, C5
/// Mozilla relay copy scrub.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/l10n/app_localizations.dart';
import 'package:firefox_vpn/ui/ember/ember_theme.dart';
import 'package:firefox_vpn/xray/concord_config.dart';
import 'package:firefox_vpn/xray/link_parser.dart';
import 'package:firefox_vpn/xray/profile_codec.dart';
import 'package:firefox_vpn/xray/store_secrets.dart';
import 'package:firefox_vpn/xray/wg_conf.dart';
import 'package:firefox_vpn/xray/xray_models.dart';

String _src(String rel) => File('lib/$rel').readAsStringSync();

const _fm = '{"tcp":[{"type":"merge","settings":{"times":3}}]}';

Profile _p(Protocol protocol) => Profile(
  id: 'p2216-${protocol.name}',
  name: 'n2216',
  protocol: protocol,
  address: '188.114.99.0',
  port: 443,
  uuidOrPassword: 'cred2216',
  username: 'user2216',
  secretKey: 'wgsecret2216',
  peerPublicKey: 'wgpeer2216',
  tailscaleAuthKey: 'tskey2216',
  finalMask: _fm,
);

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  group('Medium A import dedupe key', () {
    test('fm/kcp/tcpHeader variants distinguish', () {
      final base = _p(Protocol.vless)..finalMask = '';
      expect(
        profileImportKey(base),
        isNot(profileImportKey(_p(Protocol.vless))),
      );
      final kcp = _p(Protocol.vless)
        ..finalMask = ''
        ..kcpMtu = 1200;
      expect(profileImportKey(base), isNot(profileImportKey(kcp)));
      final kcp2 = _p(Protocol.vless)
        ..finalMask = ''
        ..kcpDownlinkCapacity = 50;
      expect(profileImportKey(base), isNot(profileImportKey(kcp2)));
      final hdr = _p(Protocol.vless)
        ..finalMask = ''
        ..tcpHeaderMethod = 'PUT'
        ..tcpHeaderHeaders = '{"X-A":"b2216"}';
      expect(profileImportKey(base), isNot(profileImportKey(hdr)));
      final resp = _p(Protocol.vless)
        ..finalMask = ''
        ..tcpHeaderResponse = '{"status":"200"}';
      expect(profileImportKey(base), isNot(profileImportKey(resp)));
      expect(
        profileImportKey(base),
        profileImportKey(_p(Protocol.vless)..finalMask = ''),
      );
    });
  });

  group('Medium B TalkBack bypass', () {
    test('ExcludeSemantics + guards at the four sites', () {
      final settings = _src('ui/ember/ember_settings.dart');
      expect(settings, contains('excluding: _busy || _transport == null'));
      expect(settings, contains('excluding: _busy || _ipVersion == null'));
      expect(settings, contains('if (_busy) return;'));
      final automation = _src('ui/ember/automation_pages.dart');
      expect(
        'excluding: !s.fallbackChainEnabled'.allMatches(automation).length,
        2,
      );
      expect(automation, contains('if (!s.fallbackChainEnabled) return;'));
    });
  });

  group('Medium C1 scrub shapes', () {
    test('JSON array/object values redact whole', () {
      for (final c in [
        '{"password":["hunter2216","second2216"]}',
        '{"token":{"v":"abc2216xyz"}}',
        '{"password":[["nested2216"]]}',
      ]) {
        final out = scrubDiagnosticText(c);
        expect(out, isNot(contains('2216')), reason: c);
        expect(out, contains('<redacted>'), reason: c);
      }
    });

    test('suffix-after keys redact in every shape', () {
      final keys = [
        'private_key_id',
        'apiKeyId',
        'tokenId',
        'secretId',
        'passwordHash',
        'sessionId',
        'cookieValue',
        'pinCode',
        'passcode',
        'psk',
        'userId',
        'keyMaterial',
      ];
      for (final k in keys) {
        expect(
          scrubDiagnosticText('{"$k":"val2216$k"}'),
          isNot(contains('val2216')),
          reason: 'json $k',
        );
        expect(
          scrubDiagnosticText('$k=assign2216$k'),
          isNot(contains('assign2216')),
          reason: 'assign $k',
        );
      }
    });

    test('indexed + headers bracket shapes', () {
      expect(
        scrubDiagnosticText('password[0]=first2216'),
        isNot(contains('first2216')),
      );
      expect(
        scrubDiagnosticText('headers[Authorization]=Token abc2216xyz'),
        isNot(contains('abc2216')),
      );
      expect(
        scrubDiagnosticText('{"headers":{"Authorization":"Bearer abc2216"}}'),
        isNot(contains('abc2216')),
      );
    });

    test('prose survives', () {
      const prose =
          'password reset requested; user connected; '
          'authToken expired; the session ended; cookie policy updated';
      expect(scrubDiagnosticText(prose), prose);
    });

    test('diagnosticSecretValues forces suffix-after leaves', () {
      final values = diagnosticSecretValues({
        'private_key_id': 998877,
        'nested': {'tokenId': 'tid2216'},
        'password': ['arr2216'],
      }).toList();
      expect(values, contains('998877'));
      expect(values, contains('tid2216'));
      expect(values, contains('arr2216'));
    });

    test('Kotlin mirror carries the shapes', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/CrashLog.kt',
      ).readAsStringSync();
      expect(kt, contains('passcode|pwd'));
      expect(kt, contains('secretKeywordIndexed'));
      expect(kt, contains('headers?|vault|box|table|row|column'));
      expect(kt, contains('session|auth|cookie'));
    });
  });

  group('Medium C2 retention + orphans', () {
    test('refresh/UR/restore/deleteSubscription sites (source lock)', () {
      final xc = _src('xray/xray_controller.dart');
      expect(xc, contains('refresh VANISHED'));
      expect(xc, contains('stale UR rows'));
      expect(xc, contains('what the\n    // restore REPLACES'));
      expect(
        xc,
        contains('_retainSubscriptionScrubValues(sub)'),
      );
      expect(xc, contains('_sweepVaultOrphans'));
      // PIN UPDATED by build 2217 (Medium C2): the prefix
      // walk moved to the pure vaultOrphanKeys helper.
      final ss = _src('xray/store_secrets.dart');
      expect(ss, contains("key.startsWith('profile_secrets_')"));
      expect(ss, contains("key.startsWith('subscription_secrets_')"));
      final core = _src('core/android_core.dart');
      expect(core, contains("'secretList'"));
      final main = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/MainActivity.kt',
      ).readAsStringSync();
      expect(main, contains('"secretList"'));
      final vault = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/OpenVpnVault.kt',
      ).readAsStringSync();
      expect(vault, contains('fun listSecretKeys'));
    });
  });

  group('Low A1 fm sidecar protocols', () {
    test('export/import preserve fm for the ten', () {
      for (final protocol in [
        Protocol.anytls,
        Protocol.tuic,
        Protocol.naive,
        Protocol.snell,
        Protocol.mieru,
        Protocol.tailscale,
        Protocol.openconnect,
        Protocol.ssh,
        Protocol.sudoku,
        Protocol.trusttunnel,
      ]) {
        final link = profileToLink(_p(protocol));
        expect(link, contains('fm='), reason: '${protocol.name} export');
        final back = parseLink(link);
        expect(back, isNotNull, reason: '${protocol.name} parse $link');
        expect(back!.finalMask, _fm, reason: '${protocol.name} import');
      }
    });
  });

  group('Low A2/A3 Concord refusals', () {
    Profile tcpHeader(Protocol protocol) => _p(protocol)
      ..uuidOrPassword = '11111111-2222-3333-4444-555555555555'
      ..finalMask = ''
      ..network = 'tcp'
      ..headerType = 'http'
      ..security = 'tls'
      ..sni = 'cam2216.example'
      ..path = '/cam2216'
      ..host = 'cam2216.example';

    test('trojan tcp http-header refuses by name', () {
      expect(
        concordConfigError(tcpHeader(Protocol.trojan)),
        contains('TCP HTTP header camouflage for Trojan'),
      );
      expect(concordConfigError(tcpHeader(Protocol.vless)), isNull);
    });

    test('vision + tcp http-header refuses by name', () {
      final p = tcpHeader(Protocol.vless)..flow = 'xtls-rprx-vision';
      expect(
        concordConfigError(p),
        contains('vision flow over the TCP HTTP header'),
      );
      final bare = tcpHeader(Protocol.vless)
        ..headerType = ''
        ..flow = 'xtls-rprx-vision';
      expect(concordConfigError(bare), isNull);
    });
  });

  group('Low A4 raw JSON case fold', () {
    test('WS/TLS case variants apply their blocks', () {
      final profiles = parseSubscription(
        '{"outbounds":[{"protocol":"vless","settings":{'
        '"address":"188.114.99.0","port":443,'
        '"id":"11111111-2222-3333-4444-555555555555"},'
        '"streamSettings":{"network":"WS","security":"TLS",'
        '"wsSettings":{"path":"/ws2216","headers":{"Host":"h2216.example"}},'
        '"tlsSettings":{"serverName":"sni2216.example"}}}]}',
      );
      expect(profiles, hasLength(1));
      final p = profiles.single;
      expect(p.network, 'ws');
      expect(p.security, 'tls');
      expect(p.path, '/ws2216');
      expect(p.host, 'h2216.example');
      expect(p.sni, 'sni2216.example');
    });
  });

  group('Low B1/B2/B3 size + semantics', () {
    testWidgets('EmberSegmented tray form is 48dp', (tester) async {
      await tester.pumpWidget(
        _app(
          EmberSegmented<String>(
            value: 'a',
            options: const [('a', 'A', null), ('b', 'B', null)],
            onChanged: (_) {},
          ),
        ),
      );
      // Build 2219 (rescan 2218 Low B2): measure the
      // tappable CELL, not the whole widget — the tray
      // padding outside the GestureDetector made a 40dp
      // target measure 48 as a whole.
      final cell = find.descendant(
        of: find.byType(EmberSegmented<String>),
        matching: find.byType(GestureDetector),
      );
      expect(cell, findsWidgets);
      for (final e in cell.evaluate()) {
        expect(
          tester.getSize(find.byWidget(e.widget)).height,
          greaterThanOrEqualTo(48),
        );
      }
    });

    test('emergency/chain floors + donor pill semantics (source lock)', () {
      final shell = _src('ui/ember/ember_shell.dart');
      expect(shell, contains('measured 44dp'));
      expect(shell, contains('chain line'));
      final moz = _src('ui/ember/mozilla_bootstrap.dart');
      expect(moz, contains('selected: on'));
      expect(moz, contains('enabled: !_b.busy'));
      expect(moz, contains('emberA11yBusy'));
    });
  });

  group('Low C1-C5', () {
    test('hwid rehydrates (source lock)', () {
      final xc = _src('xray/xray_controller.dart');
      expect(xc, contains("secrets['hwid'] is String"));
    });

    test('clipboard verdicts (source lock)', () {
      final kt = File(
        'android/app/src/main/kotlin/com/ralysnd/ember/SensitiveClipboard.kt',
      ).readAsStringSync();
      expect(kt, contains('fun copy(context: Context, text: String): Boolean'));
      expect(kt, contains('current.isNullOrEmpty()'));
      final core = _src('core/android_core.dart');
      expect(core, contains('on TimeoutException'));
    });

    test('bulk retain coalesces + scrub one pass (source lock)', () {
      final xc = _src('xray/xray_controller.dart');
      expect(xc, contains('_deletedScrubPersistScheduled'));
      expect(xc, contains('scheduleMicrotask'));
      final ss = _src('xray/store_secrets.dart');
      expect(ss, contains('longSecrets.map(RegExp.escape)'));
    });

    test('clearLogs keeps retained identifiers', () {
      final xc = _src('xray/xray_controller.dart');
      final clear = xc.substring(xc.indexOf('Future<void> clearLogs()'));
      expect(clear, isNot(contains('_deletedScrubValues.clear()')));
      expect(
        clear,
        contains('retained\n    // deleted-profile identifiers STAY'),
      );
    });

    test('Mozilla relay copy scrubs (source lock)', () {
      final moz = _src('ui/ember/mozilla_bootstrap.dart');
      expect(
        moz,
        contains(
          'scrubDiagnosticText(\n                          _testResult!.copyText()',
        ),
      );
      expect(moz, contains('currentDiagnosticKnownSecrets()'));
    });

    test('known-secrets alternation redacts overlaps whole', () {
      final out = scrubDiagnosticText(
        'alpha2216beta and alpha2216 and x9',
        knownSecrets: const ['alpha2216', 'alpha2216beta', 'x9'],
      );
      expect(out, isNot(contains('alpha2216')));
      expect(out, isNot(contains('x9')));
    });
  });

  test('version pins', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: 2.2.0+2226'),
    );
    expect(_src('app_info.dart'), contains("defaultValue: '2226'"));
  });
}
