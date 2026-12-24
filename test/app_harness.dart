import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trading_app/app.dart';
import 'package:trading_app/data/key_value_store.dart';
import 'package:trading_app/feed/market_feed.dart';
import 'package:trading_app/providers.dart';

/// Pumps the whole app over [store] with a feed that only moves when the
/// test calls `feed.setPrice`. Pumping again over the same store simulates
/// an app restart.
Future<MockMarketFeed> pumpApp(WidgetTester tester, KeyValueStore store) async {
  // A tall phone, so every row of the lists under test is laid out.
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);

  final feed = MockMarketFeed();
  addTearDown(feed.dispose);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        marketFeedProvider.overrideWithValue(feed),
      ],
      child: const TradingApp(),
    ),
  );
  await tester.pumpAndSettle();
  return feed;
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

/// Places an order through the UI, starting from a screen with a row for
/// [symbol], and returns to that screen.
Future<void> placeOrder(
  WidgetTester tester,
  String symbol,
  int quantity, {
  bool sell = false,
}) async {
  await tester.tap(find.text(symbol).first);
  await tester.pumpAndSettle();
  if (sell) {
    await tester.tap(find.text('Sell').first);
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byKey(const Key('quantity-field')), '$quantity');
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('submit-order')));
  await tester.pumpAndSettle();
  expect(find.text('Order executed'), findsOneWidget);
  await tester.tap(find.byKey(const Key('confirmation-done')));
  await tester.pumpAndSettle();
}
