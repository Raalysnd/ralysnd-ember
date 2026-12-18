/// 2209 round4: commented secret beside active line
/// must not duplicate; double comments scrubbed;
/// edge-whitespace round-trips incl append path.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:firefox_vpn/qeli/qeli_link.dart';

void main() {
  test('commented secret beside active does not duplicate', () {
    const ini = '[qeli]\nserver = h:443\nuser = u\n'
        'bind_static = false\npass = real\n# pass = oldsecret\n## user = ghost\n'
        ';; obfs_key = abc\n#; pass = xyz\n';
    final scrubbed = scrubQeliIni(ini);
    for (final s in ['real', 'oldsecret', 'ghost', 'abc', 'xyz']) {
      expect(scrubbed, isNot(contains(s)));
    }
    final applied = applyQeliSecrets(scrubbed, extractQeliSecrets(ini));
    expect('pass ='.allMatches(applied).length, 1);
    expect(extractQeliSecrets(applied)['pass'], 'real');
    expect(qeliIniError(applied), isNull);
  });

  test('edge whitespace round-trips existing and append paths', () {
    const ini = '[qeli]\nserver = h:443\nuser = u\npass = "\tpad\t"\n';
    final secrets = extractQeliSecrets(ini);
    expect(secrets['pass'], '\tpad\t');
    expect(
      extractQeliSecrets(applyQeliSecrets(scrubQeliIni(ini), secrets))['pass'],
      '\tpad\t',
    );
    const bare = '[qeli]\nserver = h:443\n';
    final appended = applyQeliSecrets(bare, {'pass': ' pad '});
    expect(extractQeliSecrets(appended)['pass'], ' pad ');
  });
}
