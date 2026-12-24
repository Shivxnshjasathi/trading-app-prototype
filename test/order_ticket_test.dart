import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/key_value_store.dart';

import 'app_harness.dart';

void main() {
  final quantityField = find.byKey(const Key('quantity-field'));
  final submit = find.byKey(const Key('submit-order'));

  bool submitEnabled(WidgetTester tester) =>
      tester.widget<FilledButton>(submit).onPressed != null;

  String orderValue(WidgetTester tester) => tester
      .widget<Text>(
        find
            .descendant(
              of: find.byKey(const Key('order-value')),
              matching: find.byType(Text),
            )
            .last,
      )
      .data!;

  Future<void> openTicket(WidgetTester tester, String symbol) async {
    await openTab(tester, 'Market');
    await tester.scrollUntilVisible(
      find.text(symbol),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.text(symbol)),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(symbol));
    await tester.pumpAndSettle();
  }

  testWidgets('opens pre-filled with the tapped stock', (tester) async {
    await pumpApp(tester, InMemoryStore());
    await openTicket(tester, 'INFY');

    expect(find.text('Buy INFY'), findsWidgets);
    expect(find.text('Infosys'), findsOneWidget);
    expect(submitEnabled(tester), isFalse);
  });

  testWidgets('price and order value follow the LTP while open', (
    tester,
  ) async {
    final feed = await pumpApp(tester, InMemoryStore());
    feed.setPrice('ITC', const Money(43685));
    await openTicket(tester, 'ITC');
    await tester.enterText(quantityField, '3');
    await tester.pumpAndSettle();
    expect(orderValue(tester), '₹1,310.55');

    feed.setPrice('ITC', const Money(43690));
    await tester.pumpAndSettle();

    expect(find.text('₹436.90'), findsOneWidget);
    expect(orderValue(tester), '₹1,310.70');
  });

  testWidgets('fractional, negative, zero and junk quantities are blocked', (
    tester,
  ) async {
    await pumpApp(tester, InMemoryStore());
    await openTicket(tester, 'TCS');

    for (final (input, message) in [
      ('1.5', 'Whole shares only, no fractions'),
      ('-2', 'Quantity cannot be negative'),
      ('0', 'Quantity must be at least 1'),
      ('abc', 'Enter a valid number'),
    ]) {
      await tester.enterText(quantityField, input);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget, reason: input);
      expect(submitEnabled(tester), isFalse, reason: input);
    }
  });

  testWidgets('a buy above the balance is blocked, and unblocks when the '
      'price falls back within reach', (tester) async {
    final feed = await pumpApp(tester, InMemoryStore());
    // Balance is ₹10,00,000.00: 100 shares at ₹10,000.05 is 5 rupees over.
    feed.setPrice('MARUTI', const Money(1000005));
    await openTicket(tester, 'MARUTI');
    await tester.enterText(quantityField, '100');
    await tester.pumpAndSettle();

    expect(find.textContaining('Insufficient balance'), findsOneWidget);
    expect(submitEnabled(tester), isFalse);

    feed.setPrice('MARUTI', const Money(1000000));
    await tester.pumpAndSettle();

    expect(find.textContaining('Insufficient balance'), findsNothing);
    expect(submitEnabled(tester), isTrue);
  });

  testWidgets('a sell above the quantity held is blocked', (tester) async {
    await pumpApp(tester, InMemoryStore());
    await openTab(tester, 'Market');
    await placeOrder(tester, 'SBIN', 5);

    await tester.tap(find.text('SBIN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sell'));
    await tester.pumpAndSettle();
    expect(find.text('Holding 5 shares'), findsOneWidget);

    await tester.enterText(quantityField, '6');
    await tester.pumpAndSettle();
    expect(find.text('You hold only 5 shares of SBIN'), findsOneWidget);
    expect(submitEnabled(tester), isFalse);

    await tester.enterText(quantityField, '5');
    await tester.pumpAndSettle();
    expect(submitEnabled(tester), isTrue);
  });

  testWidgets('a buy executes at the LTP at submit and shows a confirmation', (
    tester,
  ) async {
    final feed = await pumpApp(tester, InMemoryStore());
    await openTicket(tester, 'RELIANCE');
    await tester.enterText(quantityField, '10');
    await tester.pumpAndSettle();
    // The price moves after the quantity was typed; the fill uses this one.
    feed.setPrice('RELIANCE', const Money(295005));
    await tester.pumpAndSettle();

    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text('Order executed'), findsOneWidget);
    expect(find.text('Bought 10 RELIANCE at ₹2,950.05'), findsOneWidget);
    expect(find.text('₹29,500.50'), findsOneWidget);
    // 10,00,000.00 - 29,500.50
    expect(find.text('₹9,70,499.50'), findsOneWidget);
  });

  testWidgets('balance and order history survive a restart', (tester) async {
    final store = InMemoryStore();
    final feed = await pumpApp(tester, store);
    feed.setPrice('ITC', const Money(40010));
    await openTab(tester, 'Market');
    await placeOrder(tester, 'ITC', 3);

    await pumpApp(tester, store);
    await openTab(tester, 'Orders');

    // 10,00,000.00 - 3 x 400.10
    expect(find.text('₹9,98,799.70'), findsOneWidget);
    expect(find.text('3 × 400.10'), findsOneWidget);
  });
}
