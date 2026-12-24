import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/features/portfolio/order_validation.dart';
import 'package:trading_app/features/portfolio/portfolio.dart';

void main() {
  group('parseQuantity', () {
    test('accepts whole positive numbers', () {
      expect(parseQuantity('1').quantity, 1);
      expect(parseQuantity(' 250 ').quantity, 250);
      expect(parseQuantity('007').quantity, 7);
      expect(parseQuantity('1000000').quantity, 1000000);
    });

    test('rejects empty, zero, negative, fractional and junk input', () {
      for (final input in [
        '',
        '   ',
        '0',
        '000',
        '-5',
        '-0.5',
        '1.5',
        '2.0',
        '.5',
        '1e3',
        'abc',
        '12a',
        '1,000',
        '1000001',
        '99999999999999999999999999',
      ]) {
        final result = parseQuantity(input);
        expect(result.quantity, isNull, reason: 'input "$input"');
        expect(result.error, isNotNull, reason: 'input "$input"');
      }
    });

    test('explains what is wrong', () {
      expect(parseQuantity('-5').error, contains('negative'));
      expect(parseQuantity('1.5').error, contains('Whole shares'));
      expect(parseQuantity('0').error, contains('at least 1'));
    });
  });

  group('validateOrder', () {
    const portfolio = Portfolio(
      balance: Money.rupees(1000),
      holdings: {
        'TCS': Holding(symbol: 'TCS', quantity: 10, invested: Money(1000000)),
      },
    );

    String? check(
      OrderSide side,
      int quantity,
      Money price, [
      String? symbol,
    ]) => validateOrder(
      portfolio: portfolio,
      symbol: symbol ?? 'TCS',
      side: side,
      quantity: quantity,
      price: price,
    );

    test('buy is allowed up to exactly the available balance', () {
      expect(check(OrderSide.buy, 4, const Money(25000)), isNull);
      expect(
        check(OrderSide.buy, 4, const Money(25005)),
        contains('Insufficient balance'),
      );
    });

    test('sell is allowed up to exactly the quantity held', () {
      expect(check(OrderSide.sell, 10, const Money(100)), isNull);
      expect(check(OrderSide.sell, 11, const Money(100)), contains('only 10'));
      expect(
        check(OrderSide.sell, 1, const Money(100), 'INFY'),
        contains('do not hold'),
      );
    });

    test('non-positive quantities are rejected for both sides', () {
      expect(check(OrderSide.buy, 0, const Money(100)), isNotNull);
      expect(check(OrderSide.sell, -1, const Money(100)), isNotNull);
    });
  });
}
