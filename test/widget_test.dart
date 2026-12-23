import 'package:flutter_test/flutter_test.dart';

import 'package:audira_mobile/core/format.dart';

void main() {
  test('formatDuration formats minutes and seconds', () {
    expect(formatDuration(const Duration(minutes: 3, seconds: 5)), '3:05');
    expect(
      formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
  });
}
