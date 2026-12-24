import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../core/date_format.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../portfolio/portfolio.dart';
import '../portfolio/portfolio_controller.dart';

class OrderConfirmationScreen extends ConsumerWidget {
  const OrderConfirmationScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = context.text;
    final colors = context.colors;
    final balance = ref.watch(portfolioProvider.select((p) => p.balance));
    final isBuy = order.side == OrderSide.buy;
    final realized = order.realizedPnl;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      Gap.gutter,
                      40,
                      Gap.gutter,
                      20,
                    ),
                    children: [
                      Center(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.6, end: 1),
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.easeOutBack,
                          builder: (context, scale, child) =>
                              Transform.scale(scale: scale, child: child),
                          child: Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: colors.soft(colors.up),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.check_rounded,
                              size: 36,
                              color: colors.up,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Order executed',
                        style: text.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${isBuy ? 'Bought' : 'Sold'} '
                        '${formatQuantity(order.quantity)} ${order.symbol} '
                        'at ${order.price.format(symbol: true)}',
                        style: text.bodyLarge!.copyWith(color: colors.muted),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: colors.outline),
                        ),
                        child: Column(
                          children: [
                            _Line(
                              isBuy ? 'Amount debited' : 'Amount credited',
                              order.value.format(symbol: true),
                              emphasized: true,
                            ),
                            if (realized != null)
                              _Line(
                                'Realized P&L',
                                realized.format(symbol: true, sign: true),
                                color: colors.forSign(realized.paise),
                              ),
                            const Divider(height: 18),
                            _Line('Side', order.side.label),
                            _Line('Quantity', formatQuantity(order.quantity)),
                            _Line(
                              'Executed price',
                              order.price.format(symbol: true),
                            ),
                            _Line('Order', '#${order.id}'),
                            _Line('Time', formatDateTime(order.placedAt)),
                            const Divider(height: 18),
                            _Line(
                              'Wallet balance',
                              balance.format(symbol: true),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.gutter,
                    8,
                    Gap.gutter,
                    12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            ref
                                .read(homeTabProvider.notifier)
                                .select(HomeTab.holdings);
                            Navigator.of(context).pop();
                          },
                          child: const Text('View holdings'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          key: const Key('confirmation-done'),
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Done'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.color, this.emphasized = false});

  final String label;
  final String value;
  final Color? color;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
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
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: (emphasized ? text.titleMedium! : text.bodyMedium!)
                  .copyWith(
                    color: color,
                    fontFeatures: tabularFigures,
                    fontWeight: emphasized ? null : FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
