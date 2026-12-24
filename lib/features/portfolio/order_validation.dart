import '../../core/money.dart';
import 'portfolio.dart';

/// Largest quantity accepted on one order. Keeps `quantity x price` far
/// inside the 2^53 integer range that is exact on every platform (web
/// included).
const int maxOrderQuantity = 1000000;

/// Parses the quantity field. Returns the quantity, or an error message.
({int? quantity, String? error}) parseQuantity(String input) {
  final text = input.trim();
  if (text.isEmpty) return (quantity: null, error: 'Enter a quantity');
  if (!RegExp(r'^\d+$').hasMatch(text)) {
    final number = num.tryParse(text);
    if (number == null) return (quantity: null, error: 'Enter a valid number');
    if (number < 0) {
      return (quantity: null, error: 'Quantity cannot be negative');
    }
    return (quantity: null, error: 'Whole shares only, no fractions');
  }
  // tryParse is null only when the digits overflow an int.
  final quantity = int.tryParse(text);
  if (quantity == null || quantity > maxOrderQuantity) {
    return (
      quantity: null,
      error: 'Maximum ${formatQuantity(maxOrderQuantity)} shares per order',
    );
  }
  if (quantity == 0) {
    return (quantity: null, error: 'Quantity must be at least 1');
  }
  return (quantity: quantity, error: null);
}

/// Checks an order against the wallet and holdings at [price]. Returns an
/// error message, or null when the order can be placed.
String? validateOrder({
  required Portfolio portfolio,
  required String symbol,
  required OrderSide side,
  required int quantity,
  required Money price,
}) {
  if (quantity <= 0) return 'Quantity must be at least 1';
  if (quantity > maxOrderQuantity) {
    return 'Maximum ${formatQuantity(maxOrderQuantity)} shares per order';
  }
  switch (side) {
    case OrderSide.buy:
      final value = price * quantity;
      if (value > portfolio.balance) {
        return 'Insufficient balance: order needs '
            '${value.format(symbol: true)}, available '
            '${portfolio.balance.format(symbol: true)}';
      }
    case OrderSide.sell:
      final held = portfolio.quantityHeld(symbol);
      if (held == 0) return 'You do not hold any $symbol';
      if (quantity > held) {
        return 'You hold only ${formatQuantity(held)} '
            '${held == 1 ? 'share' : 'shares'} of $symbol';
      }
  }
  return null;
}
