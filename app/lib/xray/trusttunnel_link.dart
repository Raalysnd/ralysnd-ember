/// The official TrustTunnel deep link (2026-12-13):
/// `tt://?<base64url-no-pad payload>` where the payload is
/// binary TLV — tag and length are QUIC varints (RFC 9000
/// §16), unknown tags are ignored (DEEP_LINK.md in
/// TrustTunnel/TrustTunnel; full table in
/// trusttunnel-delta.md). Pure and total: every malformed
/// shape returns null, never throws — a bad link in a
/// subscription must count as skipped, not abort a batch.

import 'dart:convert';
import 'dart:typed_data';

/// One decoded deep link. Empty string / false = absent.
class TrustTunnelDeepLink {
  int version = 0;
  String hostname = '';
  List<String> addresses = [];
  String customSni = '';
  bool? hasIpv6;
  String username = '';
  String password = '';
  bool skipVerification = false;
  Uint8List? certificateDer;
  int upstreamProtocol = 1; // 1 = http2, 2 = http3
  bool antiDpi = false;
  String clientRandomPrefix = '';
  String name = '';
  List<String> dnsUpstreams = [];
  String subscriptionUrl = '';
  String clientRandomAuthKey = '';
}

/// Reads one QUIC varint at [offset]; returns
/// (value, nextOffset) or null when truncated/overflowing
/// a Dart int (8-byte varints carry 62 usable bits, which
/// fits; the length check below rejects absurd lengths).
(int, int)? _varint(Uint8List b, int offset) {
  if (offset >= b.length) return null;
  final first = b[offset];
  final len = 1 << (first >> 6);
  if (offset + len > b.length) return null;
  var value = first & 0x3f;
  for (var i = 1; i < len; i++) {
    value = (value << 8) | b[offset + i];
  }
  return (value, offset + len);
}

String? _utf8(Uint8List b, int start, int end) {
  try {
    return utf8.decode(b.sublist(start, end));
  } catch (_) {
    return null;
  }
}

/// Decodes the payload of a `tt://?…` link (the part after
/// `tt://?`, fragment already stripped by the caller).
/// Null on any malformed shape: bad base64url, truncated
/// varint/TLV, invalid UTF-8 in a string field, a bool
/// that is not one byte, an upstream protocol that is
/// neither http2 nor http3, or a version newer than 2
/// (the spec's MUST-reject rule).
TrustTunnelDeepLink? decodeTrustTunnelDeepLink(String payload) {
  var s = payload.trim();
  if (s.isEmpty || s.length > 65536) return null;
  // Base64url without padding; tolerate padding and the
  // standard alphabet a copy-paste may have produced.
  s = s.replaceAll('-', '+').replaceAll('_', '/');
  while (s.length % 4 != 0) {
    s += '=';
  }
  Uint8List bytes;
  try {
    bytes = base64.decode(s);
  } catch (_) {
    return null;
  }
  if (bytes.isEmpty) return null;
  final out = TrustTunnelDeepLink();
  var offset = 0;
  while (offset < bytes.length) {
    final tagRead = _varint(bytes, offset);
    if (tagRead == null) return null;
    final (tag, afterTag) = tagRead;
    final lenRead = _varint(bytes, afterTag);
    if (lenRead == null) return null;
    final (length, start) = lenRead;
    final end = start + length;
    if (length < 0 || end > bytes.length) return null;
    switch (tag) {
      case 0x00: // version (varint value)
        final v = _varint(bytes, start);
        if (v == null || v.$2 != end) return null;
        out.version = v.$1;
        if (out.version > 2) return null;
      case 0x01:
        final v = _utf8(bytes, start, end);
        if (v == null) return null;
        out.hostname = v;
      case 0x02:
        final v = _utf8(bytes, start, end);
        if (v == null) return null;
        out.addresses.add(v);
      case 0x03:
        final v = _utf8(bytes, start, end);
        if (v == null) return null;
        out.customSni = v;
      case 0x04:
        if (length != 1) return null;
        out.hasIpv6 = bytes[start] != 0;
      case 0x05:
        final v = _utf8(bytes, start, end);
        if (v == null) return null;
        out.username = v;
      case 0x06:
        final v = _utf8(bytes, start, end);
        if (v == null) return null;
        out.password = v;
      case 0x07:
        if (length != 1) return null;
        out.skipVerification = bytes[start] != 0;
      case 0x08:
        out.certificateDer = bytes.sublist(start, end);
      case 0x09:
        final v = _varint(bytes, start);
        if (v == null || v.$2 != end) return null;
        if (v.$1 != 1 && v.$1 != 2) return null;
        out.upstreamProtocol = v.$1;
      case 0x0a:
        if (length != 1) return null;
        out.antiDpi = bytes[start] != 0;
      case 0x0b:
        final v = _utf8(bytes, start, end);
        if (v == null) return null;
        out.clientRandomPrefix = v;
      case 0x0c:
        final v = _utf8(bytes, start, end);
        if (v == null) return null;
        out.name = v;
      case 0x0d:
        // Varint-length-prefixed string array.
        var p = start;
        while (p < end) {
          final l = _varint(bytes, p);
          if (l == null) return null;
          final itemEnd = l.$2 + l.$1;
          if (itemEnd > end) return null;
          final v = _utf8(bytes, l.$2, itemEnd);
          if (v == null) return null;
          out.dnsUpstreams.add(v);
          p = itemEnd;
        }
        if (p != end) return null;
      case 0x0e:
        final v = _utf8(bytes, start, end);
        if (v == null) return null;
        out.subscriptionUrl = v;
      case 0x0f:
        final v = _utf8(bytes, start, end);
        if (v == null) return null;
        out.clientRandomAuthKey = v;
      default:
        // Unknown tag: ignored, per spec (forward compat).
        break;
    }
    offset = end;
  }
  return out;
}

/// Splits a concatenated DER certificate chain into PEM
/// blocks (the form sing-box `tls.certificate` takes).
/// Null when the bytes are not a clean chain of DER
/// SEQUENCEs — a corrupt certificate field must fail the
/// import by name, not reach the engine.
String? derChainToPem(Uint8List der) {
  if (der.isEmpty) return null;
  final blocks = <String>[];
  var offset = 0;
  while (offset < der.length) {
    if (der[offset] != 0x30) return null; // SEQUENCE
    if (offset + 2 > der.length) return null;
    var p = offset + 1;
    final firstLen = der[p++];
    int length;
    if (firstLen < 0x80) {
      length = firstLen;
    } else {
      final count = firstLen & 0x7f;
      if (count == 0 || count > 4 || p + count > der.length) return null;
      length = 0;
      for (var i = 0; i < count; i++) {
        length = (length << 8) | der[p++];
      }
    }
    final end = p + length;
    if (end > der.length) return null;
    final b64 = base64.encode(der.sublist(offset, end));
    final lines = <String>[
      for (var i = 0; i < b64.length; i += 64)
        b64.substring(i, i + 64 > b64.length ? b64.length : i + 64),
    ];
    blocks.add(
      '-----BEGIN CERTIFICATE-----\n${lines.join('\n')}\n'
      '-----END CERTIFICATE-----',
    );
    offset = end;
  }
  return blocks.join('\n');
}
