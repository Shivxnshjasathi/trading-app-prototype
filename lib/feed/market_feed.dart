import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/money.dart';
import '../data/stocks.dart';
import 'quote.dart';

/// The single source of price data for the whole app.
///
/// Widgets subscribe per symbol through [quoteOf], so a tick for one stock
/// only notifies the widgets showing that stock. [batch] fires once per pump
/// after all of that pump's quotes are updated, for consumers that need a
/// consistent cross-symbol snapshot (portfolio totals, sort order).
abstract class MarketFeed {
  List<String> get symbols;

  /// Live quote for [symbol]. Throws [ArgumentError] for unknown symbols.
  ValueListenable<Quote> quoteOf(String symbol);

  Quote quote(String symbol) => quoteOf(symbol).value;

  bool has(String symbol);

  Listenable get batch;

  /// Today's sampled prices for [symbol] in paise, oldest first, for charts.
  /// The list is replaced, never mutated, when [historyRevision] changes.
  List<int> historyOf(String symbol);

  /// Bumps each time every symbol's history gains a sample.
  ValueListenable<int> get historyRevision;

  /// Session open, high, low and traded volume for [symbol].
  DayStats statsOf(String symbol);
}

class DayStats {
  const DayStats({
    required this.open,
    required this.high,
    required this.low,
    required this.volume,
  });

  final Money open;
  final Money high;
  final Money low;
  final int volume;
}

/// A random-walk market simulator.
///
/// One timer pumps the feed at roughly display rate. Each stock accumulates
/// "due" ticks at [ticksPerSecond] with jitter so stocks do not tick in
/// lockstep. However many ticks fall due for a stock within one pump, its
/// listeners are notified once with the latest price: at stress rates the UI
/// does at most one rebuild per stock per frame instead of queueing work.
class MockMarketFeed extends MarketFeed {
  MockMarketFeed({
    List<Stock> stocks = kStocks,
    double ticksPerSecond = defaultTicksPerSecond,
    Random? random,
  }) : _random = random ?? Random(),
       _ticksPerSecond = _clampRate(ticksPerSecond) {
    for (final stock in stocks) {
      _instruments[stock.symbol] = _Instrument(
        stock,
        threshold: _random.nextDouble(),
        history: _seedHistory(stock.openingPrice.paise),
      );
    }
  }

  /// Ticks per second, per stock.
  static const double defaultTicksPerSecond = 1;
  static const double minTicksPerSecond = 0.2;
  static const double maxTicksPerSecond = 50;

  /// NSE tick size: prices move in multiples of 5 paise.
  static const int tickSizePaise = 5;

  /// Prices stay within +/-10% of the previous close (circuit limits).
  static const int _circuitPercent = 10;

  /// One chart sample per symbol every this much market time.
  static const Duration historyInterval = Duration(seconds: 2);

  /// Samples kept per symbol (four minutes at [historyInterval]).
  static const int historyLength = 120;

  static const Duration _pumpInterval = Duration(milliseconds: 16);

  /// Longest gap a single pump will simulate; avoids a burst of catch-up
  /// ticks after the app was suspended.
  static const Duration _maxPumpGap = Duration(milliseconds: 250);

  final Random _random;
  final Map<String, _Instrument> _instruments = {};
  final _BatchNotifier _batch = _BatchNotifier();
  final Stopwatch _clock = Stopwatch();
  final ValueNotifier<int> _historyRevision = ValueNotifier(0);
  Duration _sinceSample = Duration.zero;

  Timer? _timer;
  Duration _lastPump = Duration.zero;
  double _ticksPerSecond;
  int _totalTicks = 0;

  @override
  List<String> get symbols => _instruments.keys.toList(growable: false);

  @override
  bool has(String symbol) => _instruments.containsKey(symbol);

  @override
  ValueListenable<Quote> quoteOf(String symbol) {
    final instrument = _instruments[symbol];
    if (instrument == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown symbol');
    }
    return instrument.notifier;
  }

  @override
  Listenable get batch => _batch;

  @override
  ValueListenable<int> get historyRevision => _historyRevision;

  @override
  List<int> historyOf(String symbol) => _instruments[symbol]!.history;

  @override
  DayStats statsOf(String symbol) {
    final instrument = _instruments[symbol]!;
    return DayStats(
      open: instrument.stock.openingPrice,
      high: Money(instrument.high),
      low: Money(instrument.low),
      volume: instrument.volume,
    );
  }

  /// A short pre-open walk that ends exactly at [open], so charts have a
  /// shape from the first frame instead of a flat line.
  List<int> _seedHistory(int open) {
    final walk = <int>[open];
    for (var i = 1; i < historyLength ~/ 2; i++) {
      final step = (_random.nextDouble() - 0.5) * open * 0.004;
      walk.add(_roundToTick(walk.last - step.round(), up: false));
    }
    return walk.reversed.toList(growable: false);
  }

  double get ticksPerSecond => _ticksPerSecond;

  set ticksPerSecond(double value) => _ticksPerSecond = _clampRate(value);

  bool get isRunning => _timer != null;

  /// Ticks generated since the feed was created (before coalescing).
  int get totalTicks => _totalTicks;

  void start() {
    if (_timer != null) return;
    _clock.start();
    _lastPump = _clock.elapsed;
    _timer = Timer.periodic(_pumpInterval, (_) {
      final now = _clock.elapsed;
      final gap = now - _lastPump;
      _lastPump = now;
      advance(gap > _maxPumpGap ? _maxPumpGap : gap);
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
  }

  void dispose() {
    stop();
    for (final instrument in _instruments.values) {
      instrument.notifier.dispose();
    }
    _batch.dispose();
    _historyRevision.dispose();
  }

  /// Simulates [elapsed] of market time. Called by the timer; exposed so
  /// tests can drive the feed deterministically.
  void advance(Duration elapsed) {
    final dueTicks = _ticksPerSecond * elapsed.inMicroseconds / 1e6;
    var anyChanged = false;
    for (final instrument in _instruments.values) {
      instrument.due += dueTicks;
      var ticks = 0;
      while (instrument.due >= instrument.threshold) {
        instrument.due -= instrument.threshold;
        // Mean 1.0, so the average rate matches ticksPerSecond.
        instrument.threshold = 0.5 + _random.nextDouble();
        _step(instrument);
        // Each trade is a small random lot.
        instrument.volume += 1 + _random.nextInt(400);
        ticks++;
      }
      if (ticks > 0) {
        _totalTicks += ticks;
        instrument.publish();
        anyChanged = true;
      }
    }
    if (anyChanged) _batch.fire();

    _sinceSample += elapsed;
    if (_sinceSample >= historyInterval) {
      _sinceSample = Duration.zero;
      for (final instrument in _instruments.values) {
        instrument.sample(historyLength);
      }
      _historyRevision.value++;
    }
  }

  /// Forces [symbol] to [price] and notifies listeners, as a tick would.
  @visibleForTesting
  void setPrice(String symbol, Money price) {
    _instruments[symbol]!
      ..price = price.paise
      ..publish();
    _batch.fire();
  }

  /// Moves [instrument] by one tick of a mean-reverting random walk.
  void _step(_Instrument instrument) {
    final close = instrument.stock.openingPrice.paise;
    final price = instrument.price;

    // Step up to ~0.06% of price, at least one tick size.
    final maxSteps = max(1, price * 6 ~/ 10000 ~/ tickSizePaise);
    var steps = 1 + _random.nextInt(maxSteps);

    // The further price drifts from the close, the likelier it steps back.
    final drift = (price - close) / close;
    final upProbability = (0.5 - drift * 2).clamp(0.2, 0.8);
    if (_random.nextDouble() >= upProbability) steps = -steps;

    final band = close * _circuitPercent ~/ 100;
    final floor = _roundToTick(close - band, up: true);
    final ceiling = _roundToTick(close + band, up: false);
    var next = (price + steps * tickSizePaise).clamp(floor, ceiling);
    if (next == price) {
      // Pinned at a circuit limit: bounce off it so every tick moves.
      next = price - steps.sign * tickSizePaise;
    }
    instrument.price = next;
  }

  static int _roundToTick(int paise, {required bool up}) {
    final remainder = paise % tickSizePaise;
    if (remainder == 0) return paise;
    return up ? paise + tickSizePaise - remainder : paise - remainder;
  }

  static double _clampRate(double rate) =>
      rate.clamp(minTicksPerSecond, maxTicksPerSecond).toDouble();
}

class _Instrument {
  _Instrument(this.stock, {required this.threshold, required this.history})
    : price = stock.openingPrice.paise,
      high = stock.openingPrice.paise,
      low = stock.openingPrice.paise,
      notifier = ValueNotifier(
        Quote(
          symbol: stock.symbol,
          ltp: stock.openingPrice,
          previousClose: stock.openingPrice,
        ),
      );

  final Stock stock;
  final ValueNotifier<Quote> notifier;

  /// Working price in paise; published to [notifier] once per pump.
  int price;

  int high;
  int low;
  int volume = 0;
  List<int> history;

  void sample(int limit) {
    final next = [...history, price];
    history = next.length > limit ? next.sublist(next.length - limit) : next;
  }

  /// Fractional ticks accumulated since the last emitted tick.
  double due = 0;

  /// Accumulated [due] needed to emit the next tick (jittered).
  double threshold;

  void publish() {
    final previous = notifier.value;
    final delta = price - previous.ltp.paise;
    if (price > high) high = price;
    if (price < low) low = price;
    notifier.value = Quote(
      symbol: stock.symbol,
      ltp: Money(price),
      previousClose: stock.openingPrice,
      direction: delta > 0
          ? TickDirection.up
          : delta < 0
          ? TickDirection.down
          : previous.direction,
      sequence: previous.sequence + 1,
    );
  }
}

class _BatchNotifier extends ChangeNotifier {
  void fire() => notifyListeners();
}
