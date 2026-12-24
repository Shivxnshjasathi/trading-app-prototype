import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../widgets/chrome.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/quote_row.dart';
import '../settings/settings_sheet.dart';
import '../ticket/order_ticket_screen.dart';
import 'watchlist.dart';
import 'watchlist_dialogs.dart';
import 'watchlists_controller.dart';

class WatchlistScreen extends ConsumerWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(watchlistsProvider);
    final selected = state.selected;

    return Column(
      children: [
        const ScreenHeader(title: 'Watchlist', actions: [SettingsButton()]),
        if (selected == null)
          Expanded(
            child: EmptyState(
              icon: Icons.star_outline_rounded,
              title: 'No watchlists',
              message: 'Create a watchlist to track the stocks you care about.',
              actionLabel: 'Create watchlist',
              onAction: () => showWatchlistNameDialog(context),
            ),
          )
        else ...[
          _WatchlistTabs(lists: state.lists, selectedId: selected.id),
          _WatchlistToolbar(list: selected),
          Expanded(
            child: selected.symbols.isEmpty
                ? EmptyState(
                    icon: Icons.playlist_add_rounded,
                    title: '${selected.name} is empty',
                    message: 'Add stocks to see their live prices here.',
                    actionLabel: 'Add stocks',
                    onAction: () => showStockPicker(context, selected),
                  )
                : _WatchlistBody(list: selected),
          ),
        ],
      ],
    );
  }
}

/// Underlined text tabs, one per watchlist, with a "+" at the end.
class _WatchlistTabs extends ConsumerWidget {
  const _WatchlistTabs({required this.lists, required this.selectedId});

  final List<Watchlist> lists;
  final String selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outline)),
      ),
      child: SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Gap.gutter - 10),
          children: [
            for (final list in lists)
              _Tab(
                label: list.name,
                selected: list.id == selectedId,
                onTap: () =>
                    ref.read(watchlistsProvider.notifier).select(list.id),
              ),
            Center(
              child: IconButton(
                key: const Key('new-watchlist'),
                tooltip: 'New watchlist',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.add, size: 20, color: colors.muted),
                onPressed: () => showWatchlistNameDialog(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  width: 2,
                  color: selected ? colors.ink : Colors.transparent,
                ),
              ),
            ),
            child: Text(
              label,
              style: context.text.titleSmall!.copyWith(
                color: selected ? colors.text : colors.muted,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WatchlistToolbar extends ConsumerWidget {
  const _WatchlistToolbar({required this.list});

  final Watchlist list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = list.symbols.length;
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.gutter, 6, 8, 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$count ${count == 1 ? 'stock' : 'stocks'}'
              '${count > 1 ? '  ·  Swipe left to remove' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall!.copyWith(color: colors.faint),
            ),
          ),
          WellIconButton(
            key: const Key('add-stocks'),
            tooltip: 'Add stocks',
            icon: Icons.add,
            filled: false,
            onPressed: () => showStockPicker(context, list),
          ),
          PopupMenuButton<String>(
            key: const Key('watchlist-menu'),
            tooltip: 'Watchlist options',
            icon: Icon(Icons.more_horiz, size: 20, color: colors.text),
            onSelected: (action) async {
              if (action == 'rename') {
                await showWatchlistNameDialog(context, existing: list);
              } else if (await confirmDeleteWatchlist(context, list)) {
                ref.read(watchlistsProvider.notifier).delete(list.id);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(
                value: 'delete',
                child: Text('Delete', style: TextStyle(color: colors.down)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WatchlistBody extends ConsumerWidget {
  const _WatchlistBody({required this.list});

  final Watchlist list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(watchlistsProvider.notifier);
    final colors = context.colors;
    return ReorderableListView.builder(
      // A new key per list resets scroll and drag state when switching.
      key: PageStorageKey('watchlist-${list.id}'),
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: list.symbols.length,
      onReorderStart: (_) => HapticFeedback.mediumImpact(),
      onReorderItem: (oldIndex, newIndex) =>
          controller.reorder(list.id, oldIndex, newIndex),
      proxyDecorator: (child, _, _) => Material(
        color: colors.surface,
        elevation: 8,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        child: child,
      ),
      itemBuilder: (context, index) {
        final symbol = list.symbols[index];
        // Rows are keyed by symbol, so after a reorder each row keeps its
        // own state and feed subscription: prices cannot swap between rows.
        return Dismissible(
          key: ValueKey(symbol),
          direction: DismissDirection.endToStart,
          background: Container(
            color: colors.down,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Remove',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(width: 8),
                Icon(Icons.delete_outline, color: Colors.white, size: 20),
              ],
            ),
          ),
          onDismissed: (_) {
            HapticFeedback.lightImpact();
            controller.removeSymbol(list.id, symbol);
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  // Snack bars with an action stay up until dismissed
                  // unless told otherwise. Keep that for screen readers,
                  // whose users need longer to reach Undo.
                  persist: MediaQuery.accessibleNavigationOf(context),
                  duration: const Duration(seconds: 4),
                  content: Text('Removed $symbol from ${list.name}'),
                  action: SnackBarAction(
                    label: 'Undo',
                    onPressed: () =>
                        controller.insertSymbol(list.id, symbol, index),
                  ),
                ),
              );
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.background,
              border: Border(bottom: BorderSide(color: colors.outline)),
            ),
            child: QuoteRow(
              symbol: symbol,
              onTap: () => openOrderTicket(context, symbol),
              trailing: ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 14, 10),
                  child: Icon(
                    Icons.drag_handle,
                    size: 20,
                    color: colors.faint,
                    semanticLabel: 'Reorder $symbol',
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
