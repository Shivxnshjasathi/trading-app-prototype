import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/stocks.dart';
import '../../feed/market_feed.dart';
import '../../providers.dart';
import '../../widgets/chrome.dart';
import '../../widgets/live_quote.dart';
import '../../widgets/price_chart.dart';
import '../portfolio/order_validation.dart';
import '../portfolio/portfolio.dart';
import '../portfolio/portfolio_controller.dart';
import 'order_confirmation_screen.dart';

/// Opens the Buy/Sell ticket pre-filled with [symbol].
Future<void> openOrderTicket(
  BuildContext context,
  String symbol, {
  OrderSide side = OrderSide.buy,
}) {
  // A lingering "Undo" from the list must not cover the order button.
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => OrderTicketScreen(symbol: symbol, initialSide: side),
    ),
  );
}

class OrderTicketScreen extends ConsumerStatefulWidget {
  const OrderTicketScreen({
    super.key,
    required this.symbol,
    this.initialSide = OrderSide.buy,
  });

  final String symbol;
  final OrderSide initialSide;

  @override
  ConsumerState<OrderTicketScreen> createState() => _OrderTicketScreenState();
}

class _OrderTicketScreenState extends ConsumerState<OrderTicketScreen> {
  final _quantityController = TextEditingController();
  late OrderSide _side = widget.initialSide;

  /// Rejection from the last submit attempt (e.g. the price ticked up past
  /// the balance between the last frame and the tap).
  String? _submitError;

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  void _submit(int quantity) {
    final result = ref
        .read(portfolioProvider.notifier)
        .placeOrder(symbol: widget.symbol, side: _side, quantity: quantity);
    switch (result) {
      case OrderPlaced(:final order):
        HapticFeedback.mediumImpact();
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => OrderConfirmationScreen(order: order),
          ),
        );
      case OrderRejected(:final reason):
        HapticFeedback.heavyImpact();
        setState(() => _submitError = reason);
    }
  }

  void _setQuantity(int quantity) {
    final text = '${quantity.clamp(0, maxOrderQuantity)}';
    _quantityController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() => _submitError = null);
  }

  @override
  Widget build(BuildContext context) {
    final symbol = widget.symbol;
    final portfolio = ref.watch(portfolioProvider);
    final held = portfolio.quantityHeld(symbol);
    final text = context.text;
    final colors = context.colors;
    final isBuy = _side == OrderSide.buy;
    final sideColor = isBuy ? AppColors.buyFill : AppColors.sellFill;
    final parsed = parseQuantity(_quantityController.text);
    final untouched = _quantityController.text.trim().isEmpty;
    final stock = kStocksBySymbol[symbol];

    // On short viewports (landscape with the keyboard up) a pinned button
    // would leave no room for the quantity, so it scrolls with the form.
    final media = MediaQuery.of(context);
    final compact = media.size.height - media.viewInsets.bottom < 480;
    final submitBar = DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outline)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.gutter, 12, Gap.gutter, 12),
        child: QuoteBuilder(
          symbol: symbol,
          builder: (context, quote) {
            final quantity = parsed.quantity;
            final canSubmit =
                quantity != null &&
                validateOrder(
                      portfolio: portfolio,
                      symbol: symbol,
                      side: _side,
                      quantity: quantity,
                      price: quote.ltp,
                    ) ==
                    null;
            return SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                key: const Key('submit-order'),
                style: FilledButton.styleFrom(
                  backgroundColor: sideColor,
                  foregroundColor: Colors.white,
                  textStyle: text.titleMedium,
                ),
                onPressed: canSubmit ? () => _submit(quantity) : null,
                child: Text(
                  quantity == null
                      ? '${_side.label} $symbol'
                      : '${_side.label} '
                            '${formatQuantity(quantity)} $symbol',
                ),
              ),
            );
          },
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text('${_side.label} $symbol')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      Gap.gutter,
                      4,
                      Gap.gutter,
                      20,
                    ),
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              stock?.name ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium!.copyWith(
                                color: colors.muted,
                              ),
                            ),
                          ),
                          if (stock != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surfaceAlt,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                stock.sector,
                                style: text.labelSmall!.copyWith(
                                  color: colors.muted,
                                  letterSpacing: 0.1,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Pulled left so the digits line up with the gutter
                      // despite the flash padding.
                      Transform.translate(
                        offset: const Offset(-5, 0),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: LivePrice(
                            symbol: symbol,
                            currency: true,
                            style: text.displaySmall,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      PriceChart(symbol: symbol),
                      const SizedBox(height: 14),
                      _DayStats(symbol: symbol),
                      const SizedBox(height: 22),
                      _SideToggle(
                        side: _side,
                        onChanged: (side) => setState(() {
                          _side = side;
                          _submitError = null;
                        }),
                      ),
                      const SizedBox(height: 14),
                      // Everything that depends on the price lives under
                      // this builder, so each tick re-validates and
                      // re-prices the open ticket.
                      QuoteBuilder(
                        symbol: symbol,
                        builder: (context, quote) {
                          final quantity = parsed.quantity;
                          final orderError = quantity == null
                              ? null
                              : validateOrder(
                                  portfolio: portfolio,
                                  symbol: symbol,
                                  side: _side,
                                  quantity: quantity,
                                  price: quote.ltp,
                                );
                          final error = untouched
                              ? null
                              : parsed.error ?? orderError ?? _submitError;
                          final value = quantity == null
                              ? null
                              : quote.ltp * quantity;
                          final maxBuy =
                              portfolio.balance.paise ~/ quote.ltp.paise;
                          final limit = isBuy
                              ? maxBuy.clamp(0, maxOrderQuantity)
                              : held;
                          final valid = quantity != null && orderError == null;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _QuantityInput(
                                controller: _quantityController,
                                hasError: error != null,
                                onChanged: () =>
                                    setState(() => _submitError = null),
                                onStep: (delta) {
                                  // Minus on a blank ticket stays blank.
                                  if (quantity == null && delta < 0) return;
                                  _setQuantity(
                                    ((quantity ?? 0) + delta).clamp(
                                      1,
                                      maxOrderQuantity,
                                    ),
                                  );
                                },
                                onSubmitted: () {
                                  if (valid) _submit(quantity);
                                },
                              ),
                              const SizedBox(height: 8),
                              Text(
                                error ??
                                    (isBuy
                                        ? 'Can buy up to '
                                              '${formatQuantity(maxBuy)} at '
                                              'this price'
                                        : 'Holding ${formatQuantity(held)} '
                                              '${held == 1 ? 'share' : 'shares'}'),
                                textAlign: TextAlign.center,
                                style: text.bodySmall!.copyWith(
                                  color: error != null
                                      ? colors.down
                                      : colors.muted,
                                  fontFeatures: tabularFigures,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  for (final (label, percent) in const [
                                    ('25%', 25),
                                    ('50%', 50),
                                    ('75%', 75),
                                    ('Max', 100),
                                  ]) ...[
                                    if (percent != 25) const SizedBox(width: 8),
                                    Expanded(
                                      child: _QuickFill(
                                        label: label,
                                        onTap: limit == 0
                                            ? null
                                            : () => _setQuantity(
                                                (limit * percent ~/ 100).clamp(
                                                  1,
                                                  limit,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 22),
                              _SummaryLine(
                                key: const Key('order-value'),
                                label: 'Order value',
                                value: value?.format(symbol: true) ?? '—',
                                emphasized: true,
                              ),
                              _SummaryLine(
                                label: 'Available balance',
                                value: portfolio.balance.format(symbol: true),
                              ),
                              if (value != null && valid)
                                _SummaryLine(
                                  label: 'Balance after order',
                                  value:
                                      (isBuy
                                              ? portfolio.balance - value
                                              : portfolio.balance + value)
                                          .format(symbol: true),
                                ),
                              const SizedBox(height: 10),
                              Text(
                                'Market order. Fills in full at the last '
                                'traded price at the moment you submit.',
                                style: text.bodySmall!.copyWith(
                                  color: colors.faint,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      if (compact) ...[const SizedBox(height: 16), submitBar],
                    ],
                  ),
                ),
                if (!compact) submitBar,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Open, high, low and volume for the session, refreshed with the chart.
class _DayStats extends ConsumerWidget {
  const _DayStats({required this.symbol});

  final String symbol;

  static String _compact(int volume) {
    if (volume >= 10000000) {
      return '${(volume / 10000000).toStringAsFixed(2)} Cr';
    }
    if (volume >= 100000) return '${(volume / 100000).toStringAsFixed(2)} L';
    return formatQuantity(volume);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final MarketFeed feed = ref.watch(marketFeedProvider);
    final text = context.text;
    final colors = context.colors;
    return ValueListenableBuilder<int>(
      valueListenable: feed.historyRevision,
      builder: (context, _, _) {
        final stats = feed.statsOf(symbol);
        return Row(
          children: [
            for (final (label, value) in [
              ('Open', stats.open.format()),
              ('High', stats.high.format()),
              ('Low', stats.low.format()),
              ('Volume', _compact(stats.volume)),
            ])
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: text.labelSmall!.copyWith(
                        color: colors.faint,
                        letterSpacing: 0.1,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        style: text.labelMedium!.copyWith(
                          fontFeatures: tabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Two-segment Buy/Sell switch; the thumb takes the side's colour.
class _SideToggle extends StatelessWidget {
  const _SideToggle({required this.side, required this.onChanged});

  final OrderSide side;
  final ValueChanged<OrderSide> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isBuy = side == OrderSide.buy;
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: isBuy ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  color: isBuy ? AppColors.buyFill : AppColors.sellFill,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: Row(
              children: [
                for (final option in OrderSide.values)
                  Expanded(
                    child: Semantics(
                      selected: option == side,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          if (option == side) return;
                          HapticFeedback.selectionClick();
                          onChanged(option);
                        },
                        child: Center(
                          child: Text(
                            option.label,
                            style: context.text.labelLarge!.copyWith(
                              color: option == side
                                  ? Colors.white
                                  : colors.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Large centred quantity with − and + steppers either side.
class _QuantityInput extends StatelessWidget {
  const _QuantityInput({
    required this.controller,
    required this.hasError,
    required this.onChanged,
    required this.onStep,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool hasError;
  final VoidCallback onChanged;
  final ValueChanged<int> onStep;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasError ? colors.down : colors.outline,
          width: hasError ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          WellIconButton(
            icon: Icons.remove,
            tooltip: 'Decrease quantity',
            onPressed: () {
              HapticFeedback.selectionClick();
              onStep(-1);
            },
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 4),
                Text(
                  'Quantity',
                  style: text.labelSmall!.copyWith(
                    color: colors.faint,
                    letterSpacing: 0.1,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                TextField(
                  key: const Key('quantity-field'),
                  controller: controller,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  cursorColor: colors.text,
                  style: text.headlineMedium!.copyWith(
                    fontFeatures: tabularFigures,
                  ),
                  decoration: InputDecoration(
                    hintText: '0',
                    hintStyle: text.headlineMedium!.copyWith(
                      color: colors.faint,
                    ),
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                    border: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                  ),
                  onChanged: (_) => onChanged(),
                  onSubmitted: (_) => onSubmitted(),
                ),
              ],
            ),
          ),
          WellIconButton(
            icon: Icons.add,
            tooltip: 'Increase quantity',
            onPressed: () {
              HapticFeedback.selectionClick();
              onStep(1);
            },
          ),
        ],
      ),
    );
  }
}

class _QuickFill extends StatelessWidget {
  const _QuickFill({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.surfaceAlt,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Center(
            child: Text(
              label,
              style: context.text.labelMedium!.copyWith(
                color: onTap == null ? colors.faint : colors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    super.key,
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final valueStyle = (emphasized ? text.titleMedium! : text.bodyMedium!)
        .copyWith(fontFeatures: tabularFigures);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: text.bodyMedium!.copyWith(
              color: emphasized ? null : context.colors.muted,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value, style: valueStyle, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}
