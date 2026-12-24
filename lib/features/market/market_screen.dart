import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/stocks.dart';
import '../../feed/market_feed.dart';
import '../../providers.dart';
import '../../widgets/chrome.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/quote_row.dart';
import '../settings/settings_sheet.dart';
import '../ticket/order_ticket_screen.dart';

/// Live prices for every stock in the feed.
class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({super.key});

  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends ConsumerState<MarketScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The symbol list is fixed for the feed's lifetime, so this screen
    // never rebuilds on a tick; only the cells inside each row do.
    final feed = ref.watch(marketFeedProvider);
    final symbols = filterSymbols(feed.symbols, _query);
    final colors = context.colors;

    return CustomScrollView(
      key: const PageStorageKey('market-list'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        const SliverToBoxAdapter(
          child: ScreenHeader(title: 'Market', actions: [SettingsButton()]),
        ),
        SliverToBoxAdapter(child: _IndexStrip(feed: feed)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.gutter, 20, Gap.gutter, 6),
            child: TextField(
              key: const Key('market-search'),
              controller: _search,
              textInputAction: TextInputAction.search,
              textCapitalization: TextCapitalization.characters,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Search stocks',
                prefixIcon: Icon(Icons.search, size: 20, color: colors.faint),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: Icon(Icons.close, size: 18, color: colors.muted),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
              ),
            ),
          ),
        ),
        if (symbols.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.search_off,
              title: 'No matches',
              message: 'No stock matches "${_query.trim()}".',
            ),
          )
        else
          SliverList.separated(
            itemCount: symbols.length,
            separatorBuilder: (_, _) =>
                const Divider(indent: Gap.gutter, endIndent: Gap.gutter),
            itemBuilder: (context, index) {
              final symbol = symbols[index];
              return QuoteRow(
                key: ValueKey(symbol),
                symbol: symbol,
                onTap: () => openOrderTicket(context, symbol),
              );
            },
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }
}

/// Symbols whose ticker or company name contains [query].
List<String> filterSymbols(List<String> symbols, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return symbols;
  return [
    for (final symbol in symbols)
      if (symbol.toLowerCase().contains(needle) ||
          (kStocksBySymbol[symbol]?.name.toLowerCase().contains(needle) ??
              false))
        symbol,
  ];
}

/// Equal-weighted indices computed from the same quotes the rows show.
class _IndexStrip extends StatelessWidget {
  const _IndexStrip({required this.feed});

  final MarketFeed feed;

  static const _sectors = ['Banking', 'IT Services', 'Consumer Goods'];

  @override
  Widget build(BuildContext context) {
    final groups = <(String, int, List<String>)>[
      ('All stocks', 1000000, feed.symbols),
      for (final sector in _sectors)
        (
          sector,
          500000,
          [
            for (final symbol in feed.symbols)
              if (kStocksBySymbol[symbol]?.sector == sector) symbol,
          ],
        ),
    ];
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Gap.gutter),
        itemCount: groups.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final (name, base, members) = groups[index];
          return _IndexCard(
            name: name,
            base: base,
            members: members,
            feed: feed,
          );
        },
      ),
    );
  }
}

class _IndexCard extends StatelessWidget {
  const _IndexCard({
    required this.name,
    required this.base,
    required this.members,
    required this.feed,
  });

  final String name;

  /// Index level in paise when every member is at its previous close.
  final int base;
  final List<String> members;
  final MarketFeed feed;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final colors = context.colors;
    return RepaintBoundary(
      child: Container(
        width: 164,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.labelMedium!.copyWith(color: colors.muted),
            ),
            ListenableBuilder(
              listenable: feed.batch,
              builder: (context, _) {
                var sum = 0;
                for (final symbol in members) {
                  sum += feed.quote(symbol).changeBasisPoints;
                }
                final bps = members.isEmpty
                    ? 0
                    : divideRounded(sum, members.length);
                final level = Money(base + divideRounded(base * bps, 10000));
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomLeft,
                        child: Text(
                          level.format(),
                          style: text.titleSmall!.copyWith(
                            fontFeatures: tabularFigures,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      formatBasisPoints(bps),
                      style: text.labelMedium!.copyWith(
                        color: colors.forSign(bps),
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
