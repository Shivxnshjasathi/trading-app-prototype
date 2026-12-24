import '../core/money.dart';

class Stock {
  const Stock(this.symbol, this.name, this.openingPrice, this.sector);

  final String symbol;
  final String name;

  /// Previous close; the mock feed starts each session from here.
  final Money openingPrice;
  final String sector;
}

/// The tradable universe. The first ten are the stocks the brief requires;
/// the rest are extra NSE large caps. Trim this list to change the universe:
/// nothing else in the app hard-codes a symbol.
const List<Stock> kStocks = [
  Stock('RELIANCE', 'Reliance Industries', Money(294550), 'Energy'),
  Stock('TCS', 'Tata Consultancy Services', Money(389240), 'IT Services'),
  Stock('INFY', 'Infosys', Money(156875), 'IT Services'),
  Stock('HDFCBANK', 'HDFC Bank', Money(164230), 'Banking'),
  Stock('ICICIBANK', 'ICICI Bank', Money(112465), 'Banking'),
  Stock('SBIN', 'State Bank of India', Money(82510), 'Banking'),
  Stock('ITC', 'ITC Limited', Money(43685), 'Consumer Goods'),
  Stock('LT', 'Larsen & Toubro', Money(356790), 'Construction'),
  Stock('BHARTIARTL', 'Bharti Airtel', Money(142355), 'Telecom'),
  Stock('AXISBANK', 'Axis Bank', Money(117840), 'Banking'),
  Stock('KOTAKBANK', 'Kotak Mahindra Bank', Money(178620), 'Banking'),
  Stock('HINDUNILVR', 'Hindustan Unilever', Money(245310), 'Consumer Goods'),
  Stock('BAJFINANCE', 'Bajaj Finance', Money(712445), 'Financial Services'),
  Stock('MARUTI', 'Maruti Suzuki India', Money(1248900), 'Automobiles'),
  Stock('SUNPHARMA', 'Sun Pharmaceutical', Money(168755), 'Pharmaceuticals'),
  Stock('TATAMOTORS', 'Tata Motors', Money(96420), 'Automobiles'),
  Stock('WIPRO', 'Wipro', Money(52865), 'IT Services'),
  Stock('ASIANPAINT', 'Asian Paints', Money(289015), 'Consumer Goods'),
  Stock('TITAN', 'Titan Company', Money(342680), 'Consumer Goods'),
  Stock('NTPC', 'NTPC', Money(36290), 'Power'),
];

final Map<String, Stock> kStocksBySymbol = {
  for (final stock in kStocks) stock.symbol: stock,
};
