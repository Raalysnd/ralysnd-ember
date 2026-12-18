/// 2209 round5: edge/quote passwords survive link,
/// manual and share constructors.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/qeli/qeli_link.dart';

void main() {
  test('link edge password preserved', () {
    final r = qeliLinkToIni('qeli://u:%20pad%20@h.example.com?bind_static=0');
    expect(extractQeliSecrets(r.ini)['pass'], ' pad ');
  });

  test('manual edge and quoted passwords preserved', () {
    for (final pass in [' pad ', '"pad"', '""']) {
      final ini = buildQeliIni(
        host: 'h.example.com',
        port: 443,
        user: 'u',
        pass: pass,
      );
      expect(extractQeliSecrets(ini)['pass'], pass);
    }
  });
}
