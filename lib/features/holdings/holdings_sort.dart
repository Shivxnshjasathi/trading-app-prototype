import '../../feed/market_feed.dart';
import '../portfolio/portfolio.dart';

enum HoldingsSortField {
  pnl('P&L'),
  symbol('Symbol'),
  value('Value');

  const HoldingsSortField(this.label);
  final String label;

  /// Direction used when the field is first selected.
  bool get defaultDescending => this != symbol;
}

/// Symbols of [holdings] ordered by [field] at the feed's current prices.
/// Ties fall back to symbol so the order is stable between ticks.
List<String> sortHoldings(
  Iterable<Holding> holdings,
  MarketFeed feed, {
  required HoldingsSortField field,
  required bool descending,
}) {
  int compare(Holding a, Holding b) {
    final result = switch (field) {
      HoldingsSortField.symbol => a.symbol.compareTo(b.symbol),
      HoldingsSortField.pnl =>
        a
            .pnlAt(feed.quote(a.symbol).ltp)
            .compareTo(b.pnlAt(feed.quote(b.symbol).ltp)),
      HoldingsSortField.value =>
        a
            .valueAt(feed.quote(a.symbol).ltp)
            .compareTo(b.valueAt(feed.quote(b.symbol).ltp)),
    };
    if (result != 0) return descending ? -result : result;
    return a.symbol.compareTo(b.symbol);
  }

  return (holdings.toList()..sort(compare)).map((h) => h.symbol).toList();
}
