import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_format.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../widgets/chrome.dart';
import '../../widgets/empty_state.dart';
import '../portfolio/portfolio.dart';
import '../portfolio/portfolio_controller.dart';
import '../settings/settings_sheet.dart';

/// Wallet balance and order history, newest first, grouped by day.
class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final portfolio = ref.watch(portfolioProvider);
    final orders = portfolio.orders;

    // Flatten into day headings and rows, newest first.
    final now = DateTime.now();
    final items = <Object>[];
    String? currentDay;
    for (final order in orders.reversed) {
      final day = formatDay(order.placedAt, now: now);
      if (day != currentDay) {
        items.add(day);
        currentDay = day;
      }
      items.add(order);
    }

    return Column(
      children: [
        const ScreenHeader(title: 'Orders', actions: [SettingsButton()]),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.gutter, 2, Gap.gutter, 8),
          child: _Wallet(portfolio: portfolio),
        ),
        Expanded(
          child: orders.isEmpty
              ? const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No orders yet',
                  message:
                      'Orders you place from a watchlist, the market '
                      'screen or your holdings show up here.',
                )
              : ListView.builder(
                  key: const PageStorageKey('orders-list'),
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: items.length,
                  itemBuilder: (context, index) => switch (items[index]) {
                    final Order order => _OrderRow(order: order),
                    final day => Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Gap.gutter,
                        18,
                        Gap.gutter,
                        6,
                      ),
                      child: SectionLabel('$day'),
                    ),
                  },
                ),
        ),
      ],
    );
  }
}

class _Wallet extends StatelessWidget {
  const _Wallet({required this.portfolio});

  final Portfolio portfolio;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final colors = context.colors;
    final count = portfolio.orders.length;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Wallet balance',
                  style: text.bodySmall!.copyWith(color: colors.muted),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    portfolio.balance.format(symbol: true),
                    key: const Key('wallet-balance'),
                    style: text.headlineMedium!.copyWith(
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Text(
              '$count ${count == 1 ? 'order' : 'orders'}',
              style: text.bodySmall!.copyWith(color: colors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final colors = context.colors;
    final isBuy = order.side == OrderSide.buy;
    final color = isBuy ? colors.up : colors.down;
    final realized = order.realizedPnl;
    final muted = text.bodySmall!.copyWith(
      color: colors.muted,
      fontFeatures: tabularFigures,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.gutter, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.soft(color),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isBuy ? Icons.south_west_rounded : Icons.north_east_rounded,
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(order.symbol, style: text.titleSmall)),
                    const SizedBox(width: 8),
                    Text(
                      order.side.label,
                      style: text.labelMedium!.copyWith(color: color),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${formatQuantity(order.quantity)} × '
                        '${order.price.format()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted,
                      ),
                    ),
                    Text('  ·  ', style: muted),
                    Text(
                      formatTime(order.placedAt),
                      style: muted,
                      semanticsLabel: formatDateTime(order.placedAt),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                order.value.format(symbol: true),
                style: text.titleSmall!.copyWith(fontFeatures: tabularFigures),
              ),
              if (realized != null) ...[
                const SizedBox(height: 3),
                Text(
                  'P&L ${realized.format(sign: true)}',
                  style: muted.copyWith(color: colors.forSign(realized.paise)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
