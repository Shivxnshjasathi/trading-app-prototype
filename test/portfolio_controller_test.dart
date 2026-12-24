import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/key_value_store.dart';
import 'package:trading_app/data/stocks.dart';
import 'package:trading_app/features/portfolio/portfolio.dart';
import 'package:trading_app/features/portfolio/portfolio_controller.dart';
import 'package:trading_app/feed/market_feed.dart';
import 'package:trading_app/providers.dart';

void main() {
  late InMemoryStore store;
  late MockMarketFeed feed;

  /// A fresh container over the same store simulates an app restart.
  /// The feed is never started, so prices only move via [feed.advance].
  ProviderContainer launch() {
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        marketFeedProvider.overrideWithValue(feed),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  void movePrices() => feed.advance(const Duration(seconds: 3));

  setUp(() {
    store = InMemoryStore();
    feed = MockMarketFeed(ticksPerSecond: 5);
    addTearDown(feed.dispose);
  });

  test('starts with the default balance and nothing held', () {
    final portfolio = launch().read(portfolioProvider);
    expect(portfolio.balance, Portfolio.startingBalance);
    expect(portfolio.holdings, isEmpty);
    expect(portfolio.orders, isEmpty);
  });

  test('buy debits qty x LTP at submission and creates a holding', () {
    final container = launch();
    movePrices();
    final ltp = feed.quote('ITC').ltp;

    final result = container
        .read(portfolioProvider.notifier)
        .placeOrder(symbol: 'ITC', side: OrderSide.buy, quantity: 7);

    final order = (result as OrderPlaced).order;
    expect(order.price, ltp);
    expect(order.value, ltp * 7);
    final portfolio = container.read(portfolioProvider);
    expect(portfolio.balance, Portfolio.startingBalance - ltp * 7);
    expect(portfolio.holdings['ITC']!.quantity, 7);
    expect(portfolio.holdings['ITC']!.invested, ltp * 7);
    expect(portfolio.holdings['ITC']!.averagePrice, ltp);
    expect(portfolio.orders.single.id, order.id);
  });

  test('a second buy at a new price updates quantity and average cost', () {
    final container = launch();
    final controller = container.read(portfolioProvider.notifier);
    final first = feed.quote('SBIN').ltp;
    controller.placeOrder(symbol: 'SBIN', side: OrderSide.buy, quantity: 3);
    movePrices();
    final second = feed.quote('SBIN').ltp;
    expect(second, isNot(first));
    controller.placeOrder(symbol: 'SBIN', side: OrderSide.buy, quantity: 2);

    final holding = container.read(portfolioProvider).holdings['SBIN']!;
    final invested = first * 3 + second * 2;
    expect(holding.quantity, 5);
    expect(holding.invested, invested);
    expect(holding.averagePrice, invested.scale(1, 5));
    expect(
      container.read(portfolioProvider).balance,
      Portfolio.startingBalance - invested,
    );
  });

  test('partial sell credits proceeds, keeps average, books realized P&L', () {
    final container = launch();
    final controller = container.read(portfolioProvider.notifier);
    final buyPrice = feed.quote('TCS').ltp;
    controller.placeOrder(symbol: 'TCS', side: OrderSide.buy, quantity: 10);
    movePrices();
    final sellPrice = feed.quote('TCS').ltp;

    final result = controller.placeOrder(
      symbol: 'TCS',
      side: OrderSide.sell,
      quantity: 4,
    );

    final portfolio = container.read(portfolioProvider);
    expect(
      (result as OrderPlaced).order.realizedPnl,
      (sellPrice - buyPrice) * 4,
    );
    expect(portfolio.holdings['TCS']!.quantity, 6);
    expect(portfolio.holdings['TCS']!.averagePrice, buyPrice);
    expect(
      portfolio.balance,
      Portfolio.startingBalance - buyPrice * 10 + sellPrice * 4,
    );
  });

  test('selling the full quantity removes the holding', () {
    final container = launch();
    final controller = container.read(portfolioProvider.notifier);
    controller.placeOrder(symbol: 'LT', side: OrderSide.buy, quantity: 2);
    controller.placeOrder(symbol: 'LT', side: OrderSide.sell, quantity: 2);

    final portfolio = container.read(portfolioProvider);
    expect(portfolio.holdings.containsKey('LT'), isFalse);
    // Bought and sold at the same price: balance is back exactly.
    expect(portfolio.balance, Portfolio.startingBalance);
    expect(portfolio.orders, hasLength(2));
  });

  test('buy beyond the balance is rejected and changes nothing', () {
    final container = launch();
    final result = container
        .read(portfolioProvider.notifier)
        .placeOrder(symbol: 'MARUTI', side: OrderSide.buy, quantity: 100000);

    expect(result, isA<OrderRejected>());
    expect((result as OrderRejected).reason, contains('Insufficient balance'));
    final portfolio = container.read(portfolioProvider);
    expect(portfolio.balance, Portfolio.startingBalance);
    expect(portfolio.holdings, isEmpty);
    expect(portfolio.orders, isEmpty);
  });

  test('sell beyond the quantity held is rejected', () {
    final container = launch();
    final controller = container.read(portfolioProvider.notifier);
    controller.placeOrder(symbol: 'INFY', side: OrderSide.buy, quantity: 5);

    expect(
      controller.placeOrder(symbol: 'INFY', side: OrderSide.sell, quantity: 6),
      isA<OrderRejected>(),
    );
    expect(
      controller.placeOrder(symbol: 'ITC', side: OrderSide.sell, quantity: 1),
      isA<OrderRejected>(),
    );
    expect(container.read(portfolioProvider).holdings['INFY']!.quantity, 5);
  });

  test('zero, negative and unknown-symbol orders are rejected', () {
    final controller = launch().read(portfolioProvider.notifier);
    for (final quantity in [0, -3]) {
      expect(
        controller.placeOrder(
          symbol: 'TCS',
          side: OrderSide.buy,
          quantity: quantity,
        ),
        isA<OrderRejected>(),
      );
    }
    expect(
      controller.placeOrder(symbol: 'NOPE', side: OrderSide.buy, quantity: 1),
      isA<OrderRejected>(),
    );
  });

  test('cash plus cost of holdings is conserved across many trades', () {
    final container = launch();
    final controller = container.read(portfolioProvider.notifier);
    var realized = Money.zero;
    for (var i = 0; i < 200; i++) {
      movePrices();
      final symbol = kStocks[i % 10].symbol;
      final result = controller.placeOrder(
        symbol: symbol,
        side: i % 3 == 2 ? OrderSide.sell : OrderSide.buy,
        quantity: 1 + i % 7,
      );
      if (result case OrderPlaced(:final order)) {
        realized += order.realizedPnl ?? Money.zero;
      }
    }
    final portfolio = container.read(portfolioProvider);
    // No paisa is created or lost to rounding.
    expect(
      portfolio.balance + portfolio.totalInvested,
      Portfolio.startingBalance + realized,
    );
  });

  test('balance, holdings and orders survive a restart', () {
    final first = launch();
    final controller = first.read(portfolioProvider.notifier);
    controller.placeOrder(symbol: 'RELIANCE', side: OrderSide.buy, quantity: 4);
    movePrices();
    controller.placeOrder(
      symbol: 'RELIANCE',
      side: OrderSide.sell,
      quantity: 1,
    );
    final before = first.read(portfolioProvider);

    final restored = launch().read(portfolioProvider);
    expect(restored.balance, before.balance);
    expect(restored.holdings['RELIANCE']!.quantity, 3);
    expect(
      restored.holdings['RELIANCE']!.invested,
      before.holdings['RELIANCE']!.invested,
    );
    expect(restored.orders.map((o) => o.toJson()), [
      for (final order in before.orders) order.toJson(),
    ]);
  });

  test('corrupt saved data falls back to a fresh portfolio', () async {
    await store.write(PortfolioController.storageKey, {'balance': 'lots'});
    expect(launch().read(portfolioProvider).balance, Portfolio.startingBalance);
  });

  test('holdings in delisted stocks are refunded at cost on load', () async {
    await store.write(PortfolioController.storageKey, {
      'balance': 50000,
      'holdings': [
        {'symbol': 'DELISTED', 'quantity': 2, 'invested': 30000},
        {'symbol': 'TCS', 'quantity': 1, 'invested': 389240},
      ],
      'orders': <Object>[],
    });

    final portfolio = launch().read(portfolioProvider);
    expect(portfolio.balance, const Money(80000));
    expect(portfolio.holdings.keys, ['TCS']);
  });

  test('reset restores the starting state', () {
    final container = launch();
    final controller = container.read(portfolioProvider.notifier);
    controller.placeOrder(symbol: 'TCS', side: OrderSide.buy, quantity: 1);
    controller.reset();

    expect(container.read(portfolioProvider).holdings, isEmpty);
    expect(launch().read(portfolioProvider).balance, Portfolio.startingBalance);
  });
}
