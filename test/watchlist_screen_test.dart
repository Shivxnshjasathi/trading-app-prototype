import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/core/theme.dart';
import 'package:trading_app/data/key_value_store.dart';
import 'package:trading_app/widgets/live_quote.dart';
import 'package:trading_app/widgets/quote_row.dart';

import 'app_harness.dart';

void main() {
  Finder rowOf(String symbol) =>
      find.ancestor(of: find.text(symbol), matching: find.byType(QuoteRow));

  /// Symbols of the visible rows, top to bottom.
  List<String> rowOrder(WidgetTester tester) => tester
      .widgetList<QuoteRow>(find.byType(QuoteRow))
      .toList()
      .map((row) {
        return (row.symbol, tester.getTopLeft(find.byWidget(row)).dy);
      })
      .toList()
      .sortedByY();

  Future<void> createWatchlist(WidgetTester tester, String name) async {
    await tester.tap(find.byKey(const Key('new-watchlist')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('watchlist-name-field')), name);
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
  }

  Future<void> pickStocks(WidgetTester tester, List<String> symbols) async {
    await tester.tap(find.byKey(const Key('add-stocks')));
    await tester.pumpAndSettle();
    for (final symbol in symbols) {
      await tester.ensureVisible(find.text(symbol).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(symbol).last);
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('picker-done')));
    await tester.pumpAndSettle();
  }

  testWidgets('a new watchlist starts with an empty state', (tester) async {
    await pumpApp(tester, InMemoryStore());
    await createWatchlist(tester, 'Banks');

    expect(find.text('Banks is empty'), findsOneWidget);
    expect(find.byType(QuoteRow), findsNothing);
  });

  testWidgets('rejects a duplicate watchlist name inline', (tester) async {
    await pumpApp(tester, InMemoryStore());
    await createWatchlist(tester, 'my watchlist');

    expect(
      find.text('A watchlist with this name already exists'),
      findsOneWidget,
    );
  });

  testWidgets('stocks added from the picker show live prices', (tester) async {
    final feed = await pumpApp(tester, InMemoryStore());
    await createWatchlist(tester, 'Banks');
    await pickStocks(tester, ['SBIN', 'AXISBANK']);
    expect(rowOrder(tester), ['SBIN', 'AXISBANK']);

    feed.setPrice('SBIN', const Money(83000));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: rowOf('SBIN'), matching: find.text('830.00')),
      findsOneWidget,
    );
    // 830.00 against a previous close of 825.10
    expect(
      find.descendant(of: rowOf('SBIN'), matching: find.text('+4.90 (+0.59%)')),
      findsOneWidget,
    );
  });

  testWidgets('the same stock shows the same price in two watchlists', (
    tester,
  ) async {
    final feed = await pumpApp(tester, InMemoryStore());
    await createWatchlist(tester, 'Second');
    await pickStocks(tester, ['TCS']);

    feed.setPrice('TCS', const Money(390000));
    await tester.pumpAndSettle();
    expect(find.text('3,900.00'), findsOneWidget);

    await tester.tap(find.text('My Watchlist'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: rowOf('TCS'), matching: find.text('3,900.00')),
      findsOneWidget,
    );
  });

  testWidgets('after a drag reorder each row still shows its own price', (
    tester,
  ) async {
    final feed = await pumpApp(tester, InMemoryStore());
    expect(rowOrder(tester).take(2), ['RELIANCE', 'TCS']);

    // Drag RELIANCE by its handle to below INFY.
    final handle = find.descendant(
      of: rowOf('RELIANCE'),
      matching: find.byIcon(Icons.drag_handle),
    );
    final rowHeight = tester.getSize(rowOf('RELIANCE')).height;
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, rowHeight * 2.4 / 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(rowOrder(tester).take(3), ['TCS', 'INFY', 'RELIANCE']);

    feed
      ..setPrice('RELIANCE', const Money(300000))
      ..setPrice('TCS', const Money(390000));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: rowOf('RELIANCE'), matching: find.text('3,000.00')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: rowOf('TCS'), matching: find.text('3,900.00')),
      findsOneWidget,
    );
  });

  testWidgets('a swiped-away stock stops listening to the feed', (
    tester,
  ) async {
    final feed = await pumpApp(tester, InMemoryStore());
    bool tcsHasListeners() =>
        // ignore: invalid_use_of_protected_member
        (feed.quoteOf('TCS') as ValueNotifier).hasListeners;
    expect(tcsHasListeners(), isTrue);

    await tester.drag(rowOf('TCS'), const Offset(-600, 0));
    await tester.pumpAndSettle();

    expect(rowOf('TCS'), findsNothing);
    expect(tcsHasListeners(), isFalse);
  });

  testWidgets('lists, order and removals are restored after a restart', (
    tester,
  ) async {
    final store = InMemoryStore();
    await pumpApp(tester, store);
    await tester.drag(rowOf('TCS'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await createWatchlist(tester, 'Banks');
    await pickStocks(tester, ['SBIN', 'AXISBANK']);

    await pumpApp(tester, store);

    // The last selected list is restored, with its stocks.
    expect(rowOrder(tester), ['SBIN', 'AXISBANK']);
    await tester.tap(find.text('My Watchlist'));
    await tester.pumpAndSettle();
    expect(rowOrder(tester), ['RELIANCE', 'INFY', 'HDFCBANK', 'ICICIBANK']);
  });

  testWidgets('tapping a row opens the ticket for that stock', (tester) async {
    await pumpApp(tester, InMemoryStore());
    await tester.tap(find.text('HDFCBANK'));
    await tester.pumpAndSettle();

    expect(find.text('Buy HDFCBANK'), findsWidgets);
    expect(find.byKey(const Key('quantity-field')), findsOneWidget);
  });

  testWidgets('price flashes green on an up tick and red on a down tick', (
    tester,
  ) async {
    final feed = await pumpApp(tester, InMemoryStore());
    Color flashColor() =>
        (tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: find.descendant(
                              of: rowOf('INFY'),
                              matching: find.byType(LivePrice),
                            ),
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration)
            .color!;

    feed.setPrice('INFY', const Money(157000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(flashColor().withValues(alpha: 1), AppColors.light.up);
    expect(flashColor().a, greaterThan(0));

    await tester.pumpAndSettle();
    expect(flashColor().a, 0);

    feed.setPrice('INFY', const Money(156000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(flashColor().withValues(alpha: 1), AppColors.light.down);
    await tester.pumpAndSettle();
  });
}

extension on List<(String, double)> {
  List<String> sortedByY() =>
      (this..sort((a, b) => a.$2.compareTo(b.$2))).map((e) => e.$1).toList();
}
