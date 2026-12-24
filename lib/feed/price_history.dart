import 'dart:math';

/// Chart ranges beyond today. The mock feed has no past, so these series
/// are generated: deterministic per symbol, and always ending at the
/// previous close so they join up with today's live prices.
enum ChartRange {
  day('1D', 0, 'today'),
  week('1W', 5, 'past week'),
  month('1M', 22, 'past month'),
  quarter('3M', 66, 'past 3 months'),
  year('1Y', 250, 'past year');

  const ChartRange(this.label, this.sessions, this.caption);

  final String label;
  final String caption;

  /// Trading sessions covered; zero means today's live samples.
  final int sessions;
}

/// Daily closes in paise for the last year, oldest first, ending at
/// [previousClose].
List<int> simulatedDailyCloses(String symbol, int previousClose) {
  var seed = 17;
  for (final unit in symbol.codeUnits) {
    seed = (seed * 31 + unit) & 0x3fffffff;
  }
  final random = Random(seed);
  // Walk backwards from the close with a per-stock drift, so different
  // stocks have visibly different years.
  final drift = (random.nextDouble() - 0.35) * 0.0012;
  final closes = <int>[previousClose];
  var price = previousClose.toDouble();
  for (var i = 1; i < ChartRange.year.sessions; i++) {
    final shock = (random.nextDouble() + random.nextDouble() - 1) * 0.019;
    price = price / (1 + drift + shock);
    closes.add((price / 5).round() * 5);
  }
  return closes.reversed.toList(growable: false);
}
