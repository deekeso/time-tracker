import 'package:flutter_test/flutter_test.dart';

import 'package:time_tracker/ui/widgets/entry_tile.dart';

void main() {
  test('formatMinutes formats minutes-since-midnight as HH:mm', () {
    expect(formatMinutes(0), '00:00');
    expect(formatMinutes(9 * 60 + 5), '09:05');
    expect(formatMinutes(17 * 60 + 30), '17:30');
  });
}
