import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/key_value_store.dart';
import '../../data/stocks.dart';
import '../../providers.dart';
import 'watchlist.dart';

final watchlistsProvider =
    NotifierProvider<WatchlistsController, WatchlistsState>(
      WatchlistsController.new,
    );

class WatchlistsController extends Notifier<WatchlistsState> {
  static const storageKey = 'watchlists.v1';
  static const maxNameLength = 24;

  KeyValueStore get _store => ref.read(keyValueStoreProvider);

  @override
  WatchlistsState build() {
    final saved = _store.read(storageKey);
    if (saved is Map && saved['lists'] is List) {
      final lists = [
        for (final entry in saved['lists'] as List)
          ?Watchlist.fromJson(entry, kStocksBySymbol.containsKey),
      ];
      final selectedId = saved['selectedId'];
      return WatchlistsState(
        lists: lists,
        selectedId: selectedId is String ? selectedId : null,
      );
    }
    // First launch: seed one list so the app is not blank.
    return WatchlistsState(
      lists: [
        Watchlist(
          id: _newId(),
          name: 'My Watchlist',
          symbols: kStocks.take(5).map((s) => s.symbol).toList(),
        ),
      ],
    );
  }

  /// Returns an error message when [name] is unusable, otherwise null.
  /// [excludingId] is the list being renamed, which may keep its own name.
  String? validateName(String name, {String? excludingId}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Enter a name';
    // Graphemes, to agree with the text field's own length counter.
    if (trimmed.characters.length > maxNameLength) {
      return 'Keep it under $maxNameLength characters';
    }
    final taken = state.lists.any(
      (list) =>
          list.id != excludingId &&
          list.name.toLowerCase() == trimmed.toLowerCase(),
    );
    return taken ? 'A watchlist with this name already exists' : null;
  }

  void create(String name) {
    if (validateName(name) != null) return;
    final list = Watchlist(id: _newId(), name: name.trim());
    _set(WatchlistsState(lists: [...state.lists, list], selectedId: list.id));
  }

  void rename(String id, String name) {
    if (validateName(name, excludingId: id) != null) return;
    _update(id, (list) => list.copyWith(name: name.trim()));
  }

  void delete(String id) {
    final lists = state.lists.where((list) => list.id != id).toList();
    final selectedId = state.selected?.id == id
        ? (lists.isEmpty ? null : lists.first.id)
        : state.selectedId;
    _set(WatchlistsState(lists: lists, selectedId: selectedId));
  }

  void select(String id) {
    if (state.lists.any((list) => list.id == id)) {
      _set(WatchlistsState(lists: state.lists, selectedId: id));
    }
  }

  /// Replaces the membership of a list with [symbols], keeping the existing
  /// order for stocks that stay and appending newly added ones.
  void setSymbols(String id, Set<String> symbols) {
    _update(id, (list) {
      final kept = list.symbols.where(symbols.contains).toList();
      final added = kStocks
          .map((stock) => stock.symbol)
          .where((s) => symbols.contains(s) && !kept.contains(s));
      return list.copyWith(symbols: [...kept, ...added]);
    });
  }

  void removeSymbol(String id, String symbol) {
    _update(
      id,
      (list) => list.copyWith(
        symbols: list.symbols.where((s) => s != symbol).toList(),
      ),
    );
  }

  /// Re-inserts [symbol] at [index]; used to undo a removal.
  void insertSymbol(String id, String symbol, int index) {
    _update(id, (list) {
      if (list.symbols.contains(symbol)) return list;
      final symbols = [...list.symbols];
      symbols.insert(index.clamp(0, symbols.length), symbol);
      return list.copyWith(symbols: symbols);
    });
  }

  /// Moves the stock at [oldIndex] to [newIndex], where [newIndex] is the
  /// position in the list after the move.
  void reorder(String id, int oldIndex, int newIndex) {
    _update(id, (list) {
      final symbols = [...list.symbols];
      if (oldIndex < 0 || oldIndex >= symbols.length) return list;
      final symbol = symbols.removeAt(oldIndex);
      symbols.insert(newIndex.clamp(0, symbols.length), symbol);
      return list.copyWith(symbols: symbols);
    });
  }

  void _update(String id, Watchlist Function(Watchlist) change) {
    _set(
      WatchlistsState(
        lists: [
          for (final list in state.lists) list.id == id ? change(list) : list,
        ],
        selectedId: state.selectedId,
      ),
    );
  }

  void _set(WatchlistsState next) {
    state = next;
    _store.write(storageKey, {
      'selectedId': next.selectedId,
      'lists': [for (final list in next.lists) list.toJson()],
    });
  }

  String _newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);
}
