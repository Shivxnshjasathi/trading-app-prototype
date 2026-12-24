import 'package:flutter/foundation.dart';

import '../../core/money.dart';

enum OrderSide {
  buy,
  sell;

  String get label => this == buy ? 'Buy' : 'Sell';
}

@immutable
class Holding {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.invested,
  });

  final String symbol;
  final int quantity;

  /// Total cost of the shares still held. Stored as a total rather than a
  /// per-share average so repeated buys never accumulate rounding error;
  /// the average is derived for display only.
  final Money invested;

  Money get averagePrice => invested.scale(1, quantity);

  Money valueAt(Money ltp) => ltp * quantity;

  Money pnlAt(Money ltp) => valueAt(ltp) - invested;

  int pnlBasisPointsAt(Money ltp) => pnlAt(ltp).basisPointsOf(invested);

  Map<String, Object?> toJson() => {
    'symbol': symbol,
    'quantity': quantity,
    'invested': invested.paise,
  };

  static Holding? fromJson(Object? json) {
    if (json is! Map) return null;
    final symbol = json['symbol'];
    final quantity = json['quantity'];
    final invested = json['invested'];
    if (symbol is! String || quantity is! int || invested is! int) return null;
    if (quantity <= 0 || invested < 0) return null;
    return Holding(
      symbol: symbol,
      quantity: quantity,
      invested: Money(invested),
    );
  }
}

@immutable
class Order {
  const Order({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.price,
    required this.placedAt,
    this.realizedPnl,
  });

  final int id;
  final String symbol;
  final OrderSide side;
  final int quantity;

  /// LTP at the moment of submission.
  final Money price;
  final DateTime placedAt;

  /// Profit booked by a sell against its average cost; null for buys.
  final Money? realizedPnl;

  Money get value => price * quantity;

  Map<String, Object?> toJson() => {
    'id': id,
    'symbol': symbol,
    'side': side.name,
    'quantity': quantity,
    'price': price.paise,
    'placedAt': placedAt.millisecondsSinceEpoch,
    'realizedPnl': realizedPnl?.paise,
  };

  static Order? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final symbol = json['symbol'];
    final side = json['side'];
    final quantity = json['quantity'];
    final price = json['price'];
    final placedAt = json['placedAt'];
    final realizedPnl = json['realizedPnl'];
    if (id is! int ||
        symbol is! String ||
        quantity is! int ||
        price is! int ||
        placedAt is! int ||
        (side != 'buy' && side != 'sell')) {
      return null;
    }
    return Order(
      id: id,
      symbol: symbol,
      side: side == 'buy' ? OrderSide.buy : OrderSide.sell,
      quantity: quantity,
      price: Money(price),
      placedAt: DateTime.fromMillisecondsSinceEpoch(placedAt),
      realizedPnl: realizedPnl is int ? Money(realizedPnl) : null,
    );
  }
}

/// Wallet, holdings and order history. Kept and persisted as one value so
/// an order can never be half-applied (e.g. balance debited, no holding).
@immutable
class Portfolio {
  const Portfolio({
    required this.balance,
    this.holdings = const {},
    this.orders = const [],
  });

  static const startingBalance = Money.rupees(1000000);

  final Money balance;

  /// Keyed by symbol.
  final Map<String, Holding> holdings;

  /// Oldest first.
  final List<Order> orders;

  int quantityHeld(String symbol) => holdings[symbol]?.quantity ?? 0;

  Money get totalInvested =>
      holdings.values.fold(Money.zero, (sum, h) => sum + h.invested);

  Map<String, Object?> toJson() => {
    'balance': balance.paise,
    'holdings': [for (final holding in holdings.values) holding.toJson()],
    'orders': [for (final order in orders) order.toJson()],
  };

  static Portfolio? fromJson(Object? json) {
    if (json is! Map) return null;
    final balance = json['balance'];
    final holdings = json['holdings'];
    final orders = json['orders'];
    if (balance is! int || balance < 0 || holdings is! List) return null;
    return Portfolio(
      balance: Money(balance),
      holdings: {
        for (final holding in holdings.map(Holding.fromJson).nonNulls)
          holding.symbol: holding,
      },
      orders: [
        if (orders is List)
          for (final entry in orders) ?Order.fromJson(entry),
      ],
    );
  }
}
