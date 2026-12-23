import 'package:flutter_test/flutter_test.dart';

import 'package:audira_mobile/core/auth.dart';
import 'package:audira_mobile/core/format.dart';

void main() {
  group('normalizeCookie', () {
    test('keeps a valid cookie header', () {
      final out = normalizeCookie(
        'SAPISID=abc123; SID=xyz; __Secure-3PAPISID=def',
      );
      expect(out, contains('SAPISID=abc123'));
      expect(out, contains('SID=xyz'));
      expect(out, contains('__Secure-3PAPISID=def'));
    });

    test('strips Cookie: prefix and quotes', () {
      final out = normalizeCookie('Cookie: "SAPISID=abc123; SID=xyz"');
      expect(out, 'SAPISID=abc123; SID=xyz');
    });

    test('rejoins line-broken cookie values', () {
      final out = normalizeCookie('SAPISID=abc123;\nSID=xyz');
      expect(out, 'SAPISID=abc123; SID=xyz');
    });

    test('does not invent auth cookies (validation is separate)', () {
      final out = normalizeCookie('SID=xyz; HSID=abc');
      expect(out, 'SID=xyz; HSID=abc');
      expect(hasAuthCookie(out), isFalse);
    });

    test('empty input normalizes to empty', () {
      expect(normalizeCookie('   '), '');
      expect(hasAuthCookie(''), isFalse);
    });
  });

  group('formatPlays', () {
    test('formats common counts', () {
      expect(formatPlays(999), '999 plays');
      expect(formatPlays(1200), '1.2K plays');
      expect(formatPlays(1500000), '1.5M plays');
    });
  });
}
