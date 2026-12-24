import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../feed/market_feed.dart';
import '../../providers.dart';
import '../../widgets/chrome.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/live_quote.dart';
import '../portfolio/portfolio.dart';
import '../portfolio/portfolio_controller.dart';
import '../settings/settings_sheet.dart';
import '../ticket/order_ticket_screen.dart';
import 'holdings_sort.dart';

class HoldingsScreen extends ConsumerStatefulWidget {
  const HoldingsScreen({super.key});

  @override
  ConsumerState<HoldingsScreen> createState() => _HoldingsScreenState();
}

class _HoldingsScreenState extends ConsumerState<HoldingsScreen> {
  var _field = HoldingsSortField.pnl;
  var _descending = true;

  void _onSortTapped(HoldingsSortField field) {
    setState(() {
      if (field == _field) {
        _descending = !_descending;
      } else {
        _field = field;
        _descending = field.defaultDescending;
      }
    });
  }

  static const double _minHeightForPinnedHeader = 620;

  @override
  Widget build(BuildContext context) {
    final portfolio = ref.watch(portfolioProvider);
    final feed = ref.watch(marketFeedProvider);
    const title = ScreenHeader(title: 'Holdings', actions: [SettingsButton()]);

    if (portfolio.holdings.isEmpty) {
      return Column(
        children: [
          title,
          Expanded(
            child: EmptyState(
              icon: Icons.donut_large_outlined,
              title: 'No holdings yet',
              message:
                  'Buy a stock and it will appear here with live P&L.\n'
                  'Wallet balance: ${portfolio.balance.format(symbol: true)}',
              actionLabel: 'Browse market',
              onAction: () =>
                  ref.read(homeTabProvider.notifier).select(HomeTab.market),
            ),
          ),
        ],
      );
    }

    final header = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        title,
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.gutter, 2, Gap.gutter, 18),
          child: _Summary(portfolio: portfolio, feed: feed),
        ),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Gap.gutter),
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    'Sort',
                    style: context.text.labelMedium!.copyWith(
                      color: context.colors.faint,
                    ),
                  ),
                ),
              ),
              for (final field in HoldingsSortField.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: PillChip(
                    key: Key('sort-${field.name}'),
                    label: field.label,
                    selected: field == _field,
                    onTap: () => _onSortTapped(field),
                    icon: field == _field
                        ? (_descending
                              ? Icons.arrow_downward_rounded
                              : Icons.arrow_upward_rounded)
                        : null,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Divider(),
      ],
    );

    // On short screens (phone landscape) a pinned summary would leave no
    // room for rows, so it scrolls away with the list instead.
    return LayoutBuilder(
      builder: (context, constraints) {
        final pinHeader = constraints.maxHeight >= _minHeightForPinnedHeader;
        final list = _SortedHoldingsList(
          holdings: portfolio.holdings,
          feed: feed,
          field: _field,
          descending: _descending,
          header: pinHeader ? null : header,
        );
        if (!pinHeader) return list;
        return Column(
          children: [
            header,
            Expanded(child: list),
          ],
        );
      },
    );
  }
}

/// Totals across all holdings. Listens to the feed's per-pump batch signal
/// and reads the same quotes the rows show, so in every frame the totals
/// equal the sum of the visible rows.
class _Summary extends StatelessWidget {
  const _Summary({required this.portfolio, required this.feed});

  final Portfolio portfolio;
  final MarketFeed feed;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final colors = context.colors;
    final invested = portfolio.totalInvested;
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: feed.batch,
        builder: (context, _) {
          var current = Money.zero;
          final values = <(String, int)>[];
          for (final holding in portfolio.holdings.values) {
            final quote = feed.quote(holding.symbol);
            final value = holding.valueAt(quote.ltp);
            current += value;
            values.add((holding.symbol, value.paise));
          }
          final pnl = current - invested;
          final pnlColor = colors.forSign(pnl.paise);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current value',
                style: text.bodySmall!.copyWith(color: colors.muted),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  current.format(symbol: true),
                  key: const Key('summary-current'),
                  style: text.displaySmall!.copyWith(
                    fontFeatures: tabularFigures,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: colors.soft(pnlColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      pnl.format(symbol: true, sign: true),
                      key: const Key('summary-pnl'),
                      style: text.labelLarge!.copyWith(
                        color: pnlColor,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '(${formatBasisPoints(pnl.basisPointsOf(invested))})',
                      style: text.labelLarge!.copyWith(
                        color: pnlColor,
                        fontWeight: FontWeight.w500,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'total P&L',
                      style: text.bodySmall!.copyWith(color: pnlColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _AllocationBar(values: values),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _Stat(
                      label: 'Invested',
                      value: invested.format(symbol: true),
                    ),
                  ),
                  Expanded(
                    child: _Stat(
                      label: 'Net worth',
                      value: (current + portfolio.balance).format(symbol: true),
                    ),
                  ),
                  Expanded(
                    child: _Stat(
                      label: 'Cash',
                      value: portfolio.balance.format(symbol: true),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One bar split by each holding's share of current value. The three
/// largest are named; the rest are grouped as "Others".
class _AllocationBar extends StatelessWidget {
  const _AllocationBar({required this.values});

  final List<(String, int)> values;

  static const _shades = [1.0, 0.58, 0.32, 0.16];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final sorted = [...values]..sort((a, b) => b.$2.compareTo(a.$2));
    final total = sorted.fold(0, (sum, entry) => sum + entry.$2);
    if (total <= 0) return const SizedBox.shrink();
    final slices = <(String, int)>[
      ...sorted.take(3),
      if (sorted.length > 3)
        ('Others', sorted.skip(3).fold(0, (sum, entry) => sum + entry.$2)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, slice) in slices.indexed) ...[
                  if (index > 0) const SizedBox(width: 2),
                  Expanded(
                    // Never zero, so a tiny holding still shows a sliver.
                    flex: (slice.$2 * 1000 ~/ total).clamp(8, 1000),
                    child: ColoredBox(
                      color: colors.ink.withValues(alpha: _shades[index]),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            for (final (index, slice) in slices.indexed)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors.ink.withValues(alpha: _shades[index]),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${slice.$1} ${(slice.$2 * 100 / total).round()}%',
                    style: context.text.labelSmall!.copyWith(
                      color: colors.muted,
                      letterSpacing: 0,
                      fontWeight: FontWeight.w500,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: text.bodySmall!.copyWith(color: context.colors.muted),
        ),
        const SizedBox(height: 3),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: text.titleSmall!.copyWith(fontFeatures: tabularFigures),
            ),
          ),
        ),
      ],
    );
  }
}

/// Keeps the rows in sort order as prices move.
///
/// The order is recomputed once per feed pump, but the list is rebuilt only
/// when the order actually changes (e.g. one holding's P&L overtakes
/// another's). Between reorders, ticks rebuild just the live cells inside
/// the affected row.
class _SortedHoldingsList extends StatefulWidget {
  const _SortedHoldingsList({
    required this.holdings,
    required this.feed,
    required this.field,
    required this.descending,
    this.header,
  });

  /// Scrolls with the rows as the first item when set.
  final Widget? header;
  final Map<String, Holding> holdings;
  final MarketFeed feed;
  final HoldingsSortField field;
  final bool descending;

  @override
  State<_SortedHoldingsList> createState() => _SortedHoldingsListState();
}

class _SortedHoldingsListState extends State<_SortedHoldingsList> {
  late List<String> _order = _computeOrder();

  @override
  void initState() {
    super.initState();
    widget.feed.batch.addListener(_onPrices);
  }

  @override
  void didUpdateWidget(_SortedHoldingsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.feed != widget.feed) {
      oldWidget.feed.batch.removeListener(_onPrices);
      widget.feed.batch.addListener(_onPrices);
    }
    _order = _computeOrder();
  }

  @override
  void dispose() {
    widget.feed.batch.removeListener(_onPrices);
    super.dispose();
  }

  List<String> _computeOrder() => sortHoldings(
    widget.holdings.values,
    widget.feed,
    field: widget.field,
    descending: widget.descending,
  );

  void _onPrices() {
    // Symbol order cannot change with price.
    if (widget.field == HoldingsSortField.symbol) return;
    final next = _computeOrder();
    if (!listEquals(next, _order)) setState(() => _order = next);
  }

  @override
  Widget build(BuildContext context) {
    final header = widget.header;
    final offset = header == null ? 0 : 1;
    return ListView.separated(
      key: const PageStorageKey('holdings-list'),
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: _order.length + offset,
      separatorBuilder: (_, index) => index < offset
          ? const SizedBox.shrink()
          : const Divider(indent: Gap.gutter, endIndent: Gap.gutter),
      itemBuilder: (context, index) {
        if (index < offset) return header!;
        final holding = widget.holdings[_order[index - offset]]!;
        return _HoldingRow(key: ValueKey(holding.symbol), holding: holding);
      },
    );
  }
}

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({super.key, required this.holding});

  final Holding holding;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final colors = context.colors;
    final muted = text.bodySmall!.copyWith(
      color: colors.muted,
      fontFeatures: tabularFigures,
    );
    final symbol = holding.symbol;
    return RepaintBoundary(
      child: InkWell(
        onTap: () => openOrderTicket(context, symbol),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.gutter, 14, Gap.gutter, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Static until the next order: symbol, quantity, average.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(symbol, style: text.titleSmall),
                    const SizedBox(height: 4),
                    Text(
                      'Qty ${formatQuantity(holding.quantity)}  ·  '
                      'Avg ${holding.averagePrice.format()}',
                      style: muted,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text('LTP', style: muted),
                        LivePrice(
                          symbol: symbol,
                          style: text.bodySmall!.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Live: P&L and current value.
              QuoteBuilder(
                symbol: symbol,
                builder: (context, quote) {
                  final pnl = holding.pnlAt(quote.ltp);
                  final color = colors.forSign(pnl.paise);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        pnl.format(symbol: true, sign: true),
                        style: text.titleSmall!.copyWith(
                          color: color,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatBasisPoints(holding.pnlBasisPointsAt(quote.ltp)),
                        style: muted.copyWith(color: color),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Value ${holding.valueAt(quote.ltp).format(symbol: true)}',
                        style: muted,
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
