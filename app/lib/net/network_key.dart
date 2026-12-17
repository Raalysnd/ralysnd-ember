/// Build 2208 round 2 (rescan LB8-2): the persisted form
/// of a per-network memory key. Pure (no platform channel)
/// so every per-network store — Xray winner/history,
/// Psiphon winner, WARP learning — keys on the same
/// hashed shape.
library;

import 'dart:convert';

import '../xray/sha256.dart';

final _hashedWifiKeyPattern = RegExp(r'^wifi:h:[0-9a-f]{64}$');

/// The form of a `NetworkIdentity.key` that may be
/// PERSISTED or EXPORTED. A `wifi:<SSID>` key names a
/// place the user has been — the location-history class
/// the app-settings backup already strips
/// (`trusted_ssids`) — yet it rode state.json, every
/// backup and the stats sidecar as the per-network
/// winner/history key. The SSID now hashes
/// (domain-separated SHA-256, full hex) so the
/// per-network memory keeps working across restarts and
/// restores without carrying the name. Idempotent: an
/// already-hashed key passes through (a real SSID cannot
/// collide with the hashed shape — it would need 66
/// characters, past the 32-octet SSID limit). Coarse keys
/// (`wifi`, `mobile:<operator>`, `any`, …) name no place
/// and pass through unchanged. Pure.
String persistedNetworkKey(String key) {
  if (!key.startsWith('wifi:')) return key;
  final ssid = key.substring('wifi:'.length);
  if (ssid.isEmpty || _hashedWifiKeyPattern.hasMatch(key)) return key;
  final digest = sha256Hex(utf8.encode('ember-net-v1:wifi:$ssid'));
  return 'wifi:h:$digest';
}

/// True when [key] is a raw `wifi:<SSID>` key that must
/// not persist as-is — the migration detector for stores
/// written before the hash.
bool isPlaintextSsidNetworkKey(String key) =>
    key.startsWith('wifi:') &&
    key.length > 'wifi:'.length &&
    !_hashedWifiKeyPattern.hasMatch(key);

/// [map] with every key run through [persistedNetworkKey]
/// — the persisted/exported shape of a per-network string
/// map. On a hash collision with an existing entry the
/// later entry wins, like a re-learn on that network.
/// Pure.
Map<String, String> persistedNetworkKeyMap(Map<String, String> map) => {
  for (final e in map.entries) persistedNetworkKey(e.key): e.value,
};
