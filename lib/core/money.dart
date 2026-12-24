import 'package:flutter/foundation.dart';

/// A rupee amount stored as an integer number of paise.
///
/// Prices, order values, balances and P&L are all [Money], so every sum and
/// product in the app is integer arithmetic and never drifts the way `double`
/// does (0.1 + 0.2 != 0.3).
@immutable
class Money implements Comparable<Money> {
  const Money(this.paise);

  const Money.rupees(int rupees) : paise = rupees * 100;

  static const zero = Money(0);

  final int paise;

  bool get isNegative => paise < 0;
  bool get isZero => paise == 0;

  Money operator +(Money other) => Money(paise + other.paise);
  Money operator -(Money other) => Money(paise - other.paise);
  Money operator -() => Money(-paise);

  /// Multiplies by a whole quantity (shares are never fractional).
  Money operator *(int quantity) => Money(paise * quantity);

  bool operator >(Money other) => paise > other.paise;
  bool operator <(Money other) => paise < other.paise;
  bool operator >=(Money other) => paise >= other.paise;
  bool operator <=(Money other) => paise <= other.paise;

  /// `this * numerator / denominator`, rounded half away from zero.
  Money scale(int numerator, int denominator) =>
      Money(divideRounded(paise * numerator, denominator));

  /// This amount as a share of [base], in basis points (1% = 100 bps).
  /// Returns 0 when [base] is zero.
  int basisPointsOf(Money base) =>
      base.paise == 0 ? 0 : divideRounded(paise * 10000, base.paise.abs());

  /// `1234567.50` -> `12,34,567.50` (Indian digit grouping).
  String format({bool symbol = false, bool sign = false}) {
    final abs = paise.abs();
    final whole = _groupIndian(abs ~/ 100);
    final frac = (abs % 100).toString().padLeft(2, '0');
    final prefix = paise < 0 ? '-' : (sign && paise > 0 ? '+' : '');
    return '$prefix${symbol ? '₹' : ''}$whole.$frac';
  }

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  @override
  String toString() => format(symbol: true);
}

/// Integer division rounded half away from zero.
int divideRounded(int numerator, int denominator) {
  assert(denominator != 0);
  if (denominator < 0) {
    numerator = -numerator;
    denominator = -denominator;
  }
  final half = denominator ~/ 2;
  return numerator >= 0
      ? (numerator + half) ~/ denominator
      : -((-numerator + half) ~/ denominator);
}

/// Formats basis points as a percentage: `123` -> `1.23%`.
String formatBasisPoints(int bps, {bool sign = true}) {
  final abs = bps.abs();
  final prefix = bps < 0 ? '-' : (sign && bps > 0 ? '+' : '');
  return '$prefix${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}%';
}

/// `1234567` -> `12,34,567`.
String formatQuantity(int quantity) =>
    '${quantity < 0 ? '-' : ''}${_groupIndian(quantity.abs())}';

String _groupIndian(int value) {
  final digits = value.toString();
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '${groups.join(',')},$last3';
}
