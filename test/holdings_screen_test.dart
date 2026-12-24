import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/key_value_store.dart';
import 'package:trading_app/feed/market_feed.dart';

import 'app_harness.dart';

void main() {
  String textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  /// Symbols of the holding rows, top to bottom.
  List<String> rowOrder(WidgetTester tester, List<String> symbols) =>
      [...symbols]..sort(
        (a, b) => tester
            .getTopLeft(find.text(a))
            .dy
            .compareTo(tester.getTopLeft(find.text(b)).dy),
      );

  /// Buys 10 each of TCS, INFY and ITC at round prices.
  Future<MockMarketFeed> seed(WidgetTester tester, InMemoryStore store) async {
    final feed = await pumpApp(tester, store);
    feed
      ..setPrice('TCS', const Money.rupees(4000))
      ..setPrice('INFY', const Money.rupees(1500))
      ..setPrice('ITC', const Money.rupees(400));
    await openTab(tester, 'Market');
    for (final symbol in ['TCS', 'INFY', 'ITC']) {
      await placeOrder(tester, symbol, 10);
    }
    await openTab(tester, 'Holdings');
    return feed;
  }

  testWidgets('shows an empty state with no holdings', (tester) async {
    await pumpApp(tester, InMemoryStore());
    await openTab(tester, 'Holdings');
    expect(find.text('No holdings yet'), findsOneWidget);
  });

  testWidgets('a buy appears as a row; a second buy updates qty and average', (
    tester,
  ) async {
    final feed = await pumpApp(tester, InMemoryStore());
    feed.setPrice('ITC', const Money.rupees(400));
    await openTab(tester, 'Market');
    await placeOrder(tester, 'ITC', 10);
    await openTab(tester, 'Holdings');
    expect(find.text('Qty 10  ·  Avg 400.00'), findsOneWidget);

    feed.setPrice('ITC', const Money.rupees(430));
    await tester.pumpAndSettle();
    // Tapping a holding opens the ticket for that stock.
    await placeOrder(tester, 'ITC', 20);

    // (10 x 400 + 20 x 430) / 30 = 420
    expect(find.text('Qty 30  ·  Avg 420.00'), findsOneWidget);
  });

  testWidgets('rows and summary show live value and P&L', (tester) async {
    final feed = await seed(tester, InMemoryStore());
    expect(find.text('₹59,000.00'), findsNWidgets(2)); // invested = current
    expect(textOf(tester, 'summary-pnl'), '₹0.00');

    feed.setPrice('TCS', const Money(400525)); // +5.25 x 10
    feed.setPrice('ITC', const Money(39880)); // -1.20 x 10
    await tester.pumpAndSettle();

    expect(find.text('+₹52.50'), findsOneWidget);
    expect(find.text('Value ₹40,052.50'), findsOneWidget);
    expect(find.text('-₹12.00'), findsOneWidget);
    expect(find.text('-0.30%'), findsOneWidget);
    // Summary equals the sum of the rows: 52.50 + 0 - 12.00.
    expect(textOf(tester, 'summary-pnl'), '+₹40.50');
    expect(find.text('₹59,040.50'), findsOneWidget);
  });

  testWidgets('P&L sort reorders when a row crosses from loss to gain', (
    tester,
  ) async {
    const symbols = ['TCS', 'INFY', 'ITC'];
    final feed = await seed(tester, InMemoryStore());
    feed
      ..setPrice('TCS', const Money.rupees(4010))
      ..setPrice('INFY', const Money.rupees(1495))
      ..setPrice('ITC', const Money.rupees(401));
    await tester.pumpAndSettle();
    // Default sort: P&L descending.
    expect(rowOrder(tester, symbols), ['TCS', 'ITC', 'INFY']);

    feed.setPrice('INFY', const Money.rupees(1520)); // -50 -> +200
    await tester.pumpAndSettle();

    expect(rowOrder(tester, symbols), ['INFY', 'TCS', 'ITC']);
  });

  testWidgets('sorts by symbol and by current value', (tester) async {
    const symbols = ['TCS', 'INFY', 'ITC'];
    await seed(tester, InMemoryStore());

    await tester.tap(find.byKey(const Key('sort-symbol')));
    await tester.pumpAndSettle();
    expect(rowOrder(tester, symbols), ['INFY', 'ITC', 'TCS']);

    await tester.tap(find.byKey(const Key('sort-symbol')));
    await tester.pumpAndSettle();
    expect(rowOrder(tester, symbols), ['TCS', 'ITC', 'INFY']);

    await tester.tap(find.byKey(const Key('sort-value')));
    await tester.pumpAndSettle();
    expect(rowOrder(tester, symbols), ['TCS', 'INFY', 'ITC']);
  });

  testWidgets('selling the full quantity removes the row', (tester) async {
    await seed(tester, InMemoryStore());
    await placeOrder(tester, 'INFY', 10, sell: true);

    expect(find.text('INFY'), findsNothing);
    expect(find.text('TCS'), findsOneWidget);
  });

  testWidgets('holdings survive a restart', (tester) async {
    final store = InMemoryStore();
    await seed(tester, store);

    await pumpApp(tester, store);
    await openTab(tester, 'Holdings');

    expect(find.text('Qty 10  ·  Avg 4,000.00'), findsOneWidget);
    expect(find.text('Qty 10  ·  Avg 1,500.00'), findsOneWidget);
    expect(find.text('Qty 10  ·  Avg 400.00'), findsOneWidget);
  });

  testWidgets('in landscape the summary scrolls away so rows stay reachable', (
    tester,
  ) async {
    await seed(tester, InMemoryStore());
    tester.view.physicalSize = const Size(2400, 900);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ITC')),
      100,
      // The first is the vertical list; the sort chips scroll sideways.
      scrollable: find
          .descendant(
            of: find.byKey(const PageStorageKey('holdings-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('summary-pnl')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
