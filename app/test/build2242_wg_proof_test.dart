// Owner problem report 2026-12-24 (build 2241):
// Adopted without proof x2 — Trojan ws+tls dns stage,
// WireGuard connect stage, both dialer: xray. Owner:
// WireGuard was OK, now broken again.
//
// Regression: 2238's throwaway-core delay test included
// WireGuard (supportedByCore). A throwaway WG handshake
// steals the peer roaming endpoint from the live
// session. WG is excluded again; dialer label names
// wireguard honestly; WG adoption proof window 30 s.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:firefox_vpn/xray/xray_controller.dart';

void main() {
  test('2242: WG never throwaway-core tests', () {
    expect(
      concordOnlyCoreTest(
        concordServedProfile: true,
        supportedByCore: true,
        servedBySidecar: false,
        shadowTlsServedProfile: false,
        protocolIsWireguard: true,
      ),
      isFalse,
    );
    expect(
      concordOnlyCoreTest(
        concordServedProfile: true,
        supportedByCore: true,
        servedBySidecar: false,
        shadowTlsServedProfile: false,
        protocolIsWireguard: false,
      ),
      isTrue,
    );
  });

  test('2242: dialer label honest', () {
    expect(
      proofDialerKindFor(
        sessionSidecarKind: '',
        protocolIsWireguard: true,
      ),
      'wireguard',
    );
    expect(
      proofDialerKindFor(
        sessionSidecarKind: 'concord',
        protocolIsWireguard: true,
      ),
      'concord',
    );
    expect(
      proofDialerKindFor(
        sessionSidecarKind: '',
        protocolIsWireguard: false,
      ),
      'xray',
    );
  });

  test('2242: WG proof window + test sites wired', () {
    final src = File('lib/xray/xray_controller.dart').readAsStringSync();
    expect(src, contains('? 30000'));
    expect('concordOnlyCoreTest('.allMatches(src).length, greaterThanOrEqualTo(3));
  });
}
