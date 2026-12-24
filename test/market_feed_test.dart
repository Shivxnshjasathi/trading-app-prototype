import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/data/stocks.dart';
import 'package:trading_app/feed/market_feed.dart';
import 'package:trading_app/feed/quote.dart';

void main() {
  MockMarketFeed feedAt(double rate) =>
      MockMarketFeed(ticksPerSecond: rate, random: Random(42));

  test('starts every stock at its opening price', () {
    final feed = feedAt(1);
    expect(feed.symbols, kStocks.map((s) => s.symbol));
    for (final stock in kStocks) {
      final quote = feed.quote(stock.symbol);
      expect(quote.ltp, stock.openingPrice);
      expect(quote.change.paise, 0);
      expect(quote.direction, TickDirection.none);
    }
  });

  test('rejects unknown symbols', () {
    final feed = feedAt(1);
    expect(feed.has('NOPE'), isFalse);
    expect(() => feed.quoteOf('NOPE'), throwsArgumentError);
  });

  test('average tick rate matches the configured rate', () {
    final feed = feedAt(5);
    for (var i = 0; i < 60 * 60; i++) {
      feed.advance(const Duration(microseconds: 16667));
    }
    // 60 simulated seconds at 5 ticks/sec per stock.
    final perStockPerSecond = feed.totalTicks / kStocks.length / 60;
    expect(perStockPerSecond, closeTo(5, 0.25));
  });

  test('prices stay on the tick grid and inside circuit limits', () {
    final feed = feedAt(50);
    for (var i = 0; i < 20000; i++) {
      feed.advance(const Duration(milliseconds: 16));
    }
    for (final stock in kStocks) {
      final quote = feed.quote(stock.symbol);
      final close = stock.openingPrice.paise;
      expect(quote.ltp.paise % MockMarketFeed.tickSizePaise, 0);
      expect(quote.ltp.paise, greaterThanOrEqualTo(close * 9 ~/ 10));
      expect(quote.ltp.paise, lessThanOrEqualTo(close * 11 ~/ 10 + 5));
    }
  });

  test('direction reflects the move from the previous published quote', () {
    final feed = feedAt(2);
    final listenable = feed.quoteOf('TCS');
    var last = listenable.value;
    var checked = 0;
    listenable.addListener(() {
      final next = listenable.value;
      expect(next.sequence, last.sequence + 1);
      if (next.ltp > last.ltp) expect(next.direction, TickDirection.up);
      if (next.ltp < last.ltp) expect(next.direction, TickDirection.down);
      last = next;
      checked++;
    });
    for (var i = 0; i < 2000; i++) {
      feed.advance(const Duration(milliseconds: 16));
    }
    expect(checked, greaterThan(20));
  });

  test('coalesces a burst into one notification per stock and one batch', () {
    final feed = feedAt(50);
    var quoteNotifications = 0;
    var batchNotifications = 0;
    feed.quoteOf('ITC').addListener(() => quoteNotifications++);
    feed.batch.addListener(() => batchNotifications++);

    // 200ms at 50 ticks/sec is ~10 ticks for ITC in a single pump.
    feed.advance(const Duration(milliseconds: 200));

    expect(feed.totalTicks, greaterThan(kStocks.length * 5));
    expect(quoteNotifications, 1);
    expect(batchNotifications, 1);
  });

  test('a tick for one stock does not notify listeners of another', () {
    final feed = MockMarketFeed(
      stocks: kStocks.take(2).toList(),
      ticksPerSecond: 1,
      random: Random(7),
    );
    final counts = {for (final s in feed.symbols) s: 0};
    for (final symbol in feed.symbols) {
      feed
          .quoteOf(symbol)
          .addListener(() => counts[symbol] = counts[symbol]! + 1);
    }
    var lastSequences = {for (final s in feed.symbols) s: 0};
    for (var i = 0; i < 500; i++) {
      feed.advance(const Duration(milliseconds: 16));
      for (final symbol in feed.symbols) {
        // Notifications equal sequence bumps: no spurious notifies.
        expect(counts[symbol], feed.quote(symbol).sequence);
      }
      lastSequences = {for (final s in feed.symbols) s: feed.quote(s).sequence};
    }
    expect(lastSequences.values.every((s) => s > 0), isTrue);
  });

  test('rate is clamped to the supported range', () {
    final feed = feedAt(1);
    feed.ticksPerSecond = 1000;
    expect(feed.ticksPerSecond, MockMarketFeed.maxTicksPerSecond);
    feed.ticksPerSecond = 0;
    expect(feed.ticksPerSecond, MockMarketFeed.minTicksPerSecond);
  });
}
