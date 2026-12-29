import 'package:flutter_test/flutter_test.dart';
import 'package:kharcha/features/bills/draft.dart';

void main() {
  test('stable equal shares and smallest bill', () {
    const weights = {'c': 1, 'a': 1, 'b': 1};
    expect(allocate(10000, weights, true), {'a': 3334, 'b': 3333, 'c': 3333});
    expect(allocate(1, weights, true), {'a': 1, 'b': 0, 'c': 0});
  });
  test('largest percentage remainder and invalid entries', () {
    expect(allocate(101, {'b': 7500, 'a': 2500}, false), {'a': 25, 'b': 76});
    expect(() => allocate(1, {'a': 9999}, false), throwsFormatException);
    expect(() => allocate(0, {'a': 1}, true), throwsFormatException);
    for (final raw in ['1.000', '-1', '1e3', 'NaN', '']) {
      expect(hundredths(raw), isNull);
    }
    expect(hundredths('100.01'), 10001);
  });
}
