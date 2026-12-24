import 'package:flutter/foundation.dart';

@immutable
class Watchlist {
  const Watchlist({
    required this.id,
    required this.name,
    this.symbols = const [],
  });

  final String id;
  final String name;

  /// Display order; a symbol appears at most once.
  final List<String> symbols;

  Watchlist copyWith({String? name, List<String>? symbols}) => Watchlist(
    id: id,
    name: name ?? this.name,
    symbols: symbols ?? this.symbols,
  );

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'symbols': symbols};

  /// Returns null for malformed entries. Symbols for which [isKnown] is
  /// false (e.g. removed from the universe) and duplicates are dropped.
  static Watchlist? fromJson(Object? json, bool Function(String) isKnown) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    final symbols = json['symbols'];
    if (id is! String || name is! String || symbols is! List) return null;
    final seen = <String>{};
    return Watchlist(
      id: id,
      name: name,
      symbols: [
        for (final symbol in symbols)
          if (symbol is String && isKnown(symbol) && seen.add(symbol)) symbol,
      ],
    );
  }
}

@immutable
class WatchlistsState {
  const WatchlistsState({this.lists = const [], this.selectedId});

  final List<Watchlist> lists;
  final String? selectedId;

  Watchlist? get selected {
    for (final list in lists) {
      if (list.id == selectedId) return list;
    }
    return lists.isEmpty ? null : lists.first;
  }
}
