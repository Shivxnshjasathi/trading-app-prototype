import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';

void main() {
  test('arithmetic is exact where doubles drift', () {
    // 0.1 + 0.2 != 0.3 in floating point.
    expect(const Money(10) + const Money(20), const Money(30));
    // 3 x 1234.35 = 3703.05 exactly.
    expect(const Money(123435) * 3, const Money(370305));
  });

  test('formats with Indian digit grouping', () {
    expect(const Money(5).format(), '0.05');
    expect(const Money(99999).format(), '999.99');
    expect(const Money(100000).format(), '1,000.00');
    expect(const Money(123456750).format(symbol: true), '₹12,34,567.50');
    expect(const Money(100000000000).format(), '1,00,00,00,000.00');
    expect(const Money(-12345).format(symbol: true), '-₹123.45');
    expect(const Money(12345).format(sign: true), '+123.45');
    expect(Money.zero.format(sign: true), '0.00');
  });

  test('divideRounded rounds half away from zero', () {
    expect(divideRounded(5, 2), 3);
    expect(divideRounded(-5, 2), -3);
    expect(divideRounded(4, 3), 1);
    expect(divideRounded(-4, 3), -1);
  });

  test('basis points and percentage formatting', () {
    expect(const Money(150).basisPointsOf(const Money(10000)), 150);
    expect(const Money(-150).basisPointsOf(const Money(10000)), -150);
    expect(const Money(100).basisPointsOf(Money.zero), 0);
    expect(formatBasisPoints(150), '+1.50%');
    expect(formatBasisPoints(-5), '-0.05%');
    expect(formatBasisPoints(0), '0.00%');
  });

  test('formatQuantity groups digits', () {
    expect(formatQuantity(1234567), '12,34,567');
    expect(formatQuantity(12), '12');
  });
}
