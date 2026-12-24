import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/key_value_store.dart';
import '../../providers.dart';
import 'order_validation.dart';
import 'portfolio.dart';

final portfolioProvider = NotifierProvider<PortfolioController, Portfolio>(
  PortfolioController.new,
);

sealed class OrderResult {
  const OrderResult();
}

class OrderPlaced extends OrderResult {
  const OrderPlaced(this.order);
  final Order order;
}

class OrderRejected extends OrderResult {
  const OrderRejected(this.reason);
  final String reason;
}

class PortfolioController extends Notifier<Portfolio> {
  static const storageKey = 'portfolio.v1';

  KeyValueStore get _store => ref.read(keyValueStoreProvider);

  @override
  Portfolio build() {
    final saved = Portfolio.fromJson(_store.read(storageKey));
    if (saved == null) {
      return const Portfolio(balance: Portfolio.startingBalance);
    }
    // A holding in a stock the feed no longer quotes cannot be priced or
    // sold, so refund it at cost instead of stranding the money.
    final feed = ref.read(marketFeedProvider);
    final orphans = saved.holdings.values.where((h) => !feed.has(h.symbol));
    if (orphans.isEmpty) return saved;
    return Portfolio(
      balance: orphans.fold(saved.balance, (sum, h) => sum + h.invested),
      holdings: {
        for (final holding in saved.holdings.values)
          if (feed.has(holding.symbol)) holding.symbol: holding,
      },
      orders: saved.orders,
    );
  }

  /// Places a market order that fills in full at the feed's LTP right now.
  ///
  /// The price is read here, at submission, rather than passed in from the
  /// form, so the order always executes at the latest tick and is validated
  /// against that same price.
  OrderResult placeOrder({
    required String symbol,
    required OrderSide side,
    required int quantity,
  }) {
    final feed = ref.read(marketFeedProvider);
    if (!feed.has(symbol)) return OrderRejected('$symbol is not tradable');
    final price = feed.quote(symbol).ltp;
    final portfolio = state;

    final error = validateOrder(
      portfolio: portfolio,
      symbol: symbol,
      side: side,
      quantity: quantity,
      price: price,
    );
    if (error != null) return OrderRejected(error);

    final value = price * quantity;
    final holdings = {...portfolio.holdings};
    final existing = holdings[symbol];
    Money balance;
    Money? realizedPnl;

    switch (side) {
      case OrderSide.buy:
        balance = portfolio.balance - value;
        holdings[symbol] = Holding(
          symbol: symbol,
          quantity: (existing?.quantity ?? 0) + quantity,
          invested: (existing?.invested ?? Money.zero) + value,
        );
      case OrderSide.sell:
        // validateOrder guarantees a holding with enough quantity.
        final held = existing!;
        // Cost leaves in proportion to shares sold; average is unchanged.
        final costSold = held.invested.scale(quantity, held.quantity);
        balance = portfolio.balance + value;
        realizedPnl = value - costSold;
        if (quantity == held.quantity) {
          holdings.remove(symbol);
        } else {
          holdings[symbol] = Holding(
            symbol: symbol,
            quantity: held.quantity - quantity,
            invested: held.invested - costSold,
          );
        }
    }

    final order = Order(
      id: (portfolio.orders.isEmpty ? 0 : portfolio.orders.last.id) + 1,
      symbol: symbol,
      side: side,
      quantity: quantity,
      price: price,
      placedAt: DateTime.now(),
      realizedPnl: realizedPnl,
    );
    state = Portfolio(
      balance: balance,
      holdings: holdings,
      orders: [...portfolio.orders, order],
    );
    _store.write(storageKey, state.toJson());
    return OrderPlaced(order);
  }

  /// Restores the starting balance and clears holdings and orders.
  void reset() {
    state = const Portfolio(balance: Portfolio.startingBalance);
    _store.write(storageKey, state.toJson());
  }
}
