import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../data/stocks.dart';
import '../market/market_screen.dart' show filterSymbols;
import '../../widgets/quote_row.dart';
import 'watchlist.dart';
import 'watchlists_controller.dart';

/// Asks for a watchlist name. Creates a list when [existing] is null,
/// otherwise renames [existing].
Future<void> showWatchlistNameDialog(
  BuildContext context, {
  Watchlist? existing,
}) {
  return showDialog(
    context: context,
    builder: (_) => _NameDialog(existing: existing),
  );
}

class _NameDialog extends ConsumerStatefulWidget {
  const _NameDialog({this.existing});

  final Watchlist? existing;

  @override
  ConsumerState<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends ConsumerState<_NameDialog> {
  late final _controller = TextEditingController(text: widget.existing?.name);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final controller = ref.read(watchlistsProvider.notifier);
    final existing = widget.existing;
    final error = controller.validateName(
      _controller.text,
      excludingId: existing?.id,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    if (existing == null) {
      controller.create(_controller.text);
    } else {
      controller.rename(existing.id, _controller.text);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'New watchlist' : 'Rename watchlist',
      ),
      content: TextField(
        key: const Key('watchlist-name-field'),
        controller: _controller,
        autofocus: true,
        maxLength: WatchlistsController.maxNameLength,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          hintText: 'Name',
          errorText: _error,
          errorMaxLines: 2,
        ),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(widget.existing == null ? 'Create' : 'Save'),
        ),
      ],
    );
  }
}

Future<bool> confirmDeleteWatchlist(
  BuildContext context,
  Watchlist list,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Delete "${list.name}"?'),
      content: const Text('This watchlist and its stocks will be removed.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: context.colors.down,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Picker listing every available stock; ticked ones are in [list].
Future<void> showStockPicker(BuildContext context, Watchlist list) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _StockPicker(list: list),
  );
}

class _StockPicker extends ConsumerStatefulWidget {
  const _StockPicker({required this.list});

  final Watchlist list;

  @override
  ConsumerState<_StockPicker> createState() => _StockPickerState();
}

class _StockPickerState extends ConsumerState<_StockPicker> {
  late final Set<String> _selected = {...widget.list.symbols};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final symbols = filterSymbols([
      for (final stock in kStocks) stock.symbol,
    ], _query);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 1,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.gutter, 0, Gap.gutter, 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Add to ${widget.list.name}',
                    style: context.text.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  key: const Key('picker-done'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  onPressed: () {
                    ref
                        .read(watchlistsProvider.notifier)
                        .setSymbols(widget.list.id, _selected);
                    Navigator.of(context).pop();
                  },
                  child: Text('Done (${_selected.length})'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.gutter, 0, Gap.gutter, 8),
            child: TextField(
              textCapitalization: TextCapitalization.characters,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Search stocks',
                prefixIcon: Icon(Icons.search, size: 20, color: colors.faint),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(
                bottom: max(
                  MediaQuery.viewInsetsOf(context).bottom,
                  MediaQuery.paddingOf(context).bottom,
                ),
              ),
              itemCount: symbols.length,
              itemBuilder: (context, index) {
                final symbol = symbols[index];
                final selected = _selected.contains(symbol);
                return QuoteRow(
                  key: ValueKey(symbol),
                  symbol: symbol,
                  showSparkline: false,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(
                      () => selected
                          ? _selected.remove(symbol)
                          : _selected.add(symbol),
                    );
                  },
                  trailing: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, Gap.gutter, 0),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 140),
                      child: Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.add_circle_outline_rounded,
                        key: ValueKey(selected),
                        color: selected ? colors.up : colors.faint,
                        semanticLabel: selected ? 'Added' : 'Not added',
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
