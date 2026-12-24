import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/data/key_value_store.dart';
import 'package:trading_app/features/watchlist/watchlists_controller.dart';
import 'package:trading_app/providers.dart';

void main() {
  late InMemoryStore store;

  /// A fresh container over the same store simulates an app restart.
  ProviderContainer launch() {
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() => store = InMemoryStore());

  test('seeds a default watchlist on first launch', () {
    final state = launch().read(watchlistsProvider);
    expect(state.lists, hasLength(1));
    expect(state.selected!.symbols, isNotEmpty);
  });

  test('create, rename and delete', () {
    final container = launch();
    final controller = container.read(watchlistsProvider.notifier);

    controller.create('  Banks ');
    var state = container.read(watchlistsProvider);
    expect(state.lists.map((l) => l.name), ['My Watchlist', 'Banks']);
    expect(state.selected!.name, 'Banks');
    expect(state.selected!.symbols, isEmpty);

    controller.rename(state.selected!.id, 'Lenders');
    expect(container.read(watchlistsProvider).selected!.name, 'Lenders');

    controller.delete(state.selected!.id);
    state = container.read(watchlistsProvider);
    expect(state.lists.map((l) => l.name), ['My Watchlist']);
    expect(state.selected!.name, 'My Watchlist');
  });

  test('rejects blank, overlong and duplicate names', () {
    final container = launch();
    final controller = container.read(watchlistsProvider.notifier);
    final id = container.read(watchlistsProvider).selected!.id;

    expect(controller.validateName('   '), isNotNull);
    expect(controller.validateName('x' * 25), isNotNull);
    expect(controller.validateName('my watchlist'), isNotNull);
    // Length is counted in visible characters, not UTF-16 units.
    expect(controller.validateName('📈' * 13), isNull);
    expect(controller.validateName('📈' * 25), isNotNull);
    // Renaming a list to its own name is fine.
    expect(controller.validateName('My Watchlist', excludingId: id), isNull);

    controller.create('my watchlist');
    expect(container.read(watchlistsProvider).lists, hasLength(1));
  });

  test('reorder and remove keep the remaining symbols intact', () {
    final container = launch();
    final controller = container.read(watchlistsProvider.notifier);
    final id = container.read(watchlistsProvider).selected!.id;
    controller.setSymbols(id, {'RELIANCE', 'TCS', 'INFY'});

    controller.reorder(id, 0, 2);
    expect(container.read(watchlistsProvider).selected!.symbols, [
      'TCS',
      'INFY',
      'RELIANCE',
    ]);

    controller.removeSymbol(id, 'INFY');
    expect(container.read(watchlistsProvider).selected!.symbols, [
      'TCS',
      'RELIANCE',
    ]);

    controller.insertSymbol(id, 'INFY', 1);
    expect(container.read(watchlistsProvider).selected!.symbols, [
      'TCS',
      'INFY',
      'RELIANCE',
    ]);
  });

  test('setSymbols preserves the order of stocks that stay', () {
    final container = launch();
    final controller = container.read(watchlistsProvider.notifier);
    final id = container.read(watchlistsProvider).selected!.id;
    controller.setSymbols(id, {'RELIANCE', 'TCS', 'INFY'});
    controller.reorder(id, 2, 0);

    controller.setSymbols(id, {'INFY', 'TCS', 'SBIN'});

    expect(container.read(watchlistsProvider).selected!.symbols, [
      'INFY',
      'TCS',
      'SBIN',
    ]);
  });

  test('lists, order, removals and selection survive a restart', () {
    final first = launch();
    final controller = first.read(watchlistsProvider.notifier);
    controller.create('Banks');
    final banksId = first.read(watchlistsProvider).selected!.id;
    controller.setSymbols(banksId, {'HDFCBANK', 'ICICIBANK', 'SBIN'});
    controller.reorder(banksId, 2, 0);
    controller.removeSymbol(banksId, 'ICICIBANK');

    final restored = launch().read(watchlistsProvider);
    expect(restored.lists.map((l) => l.name), ['My Watchlist', 'Banks']);
    expect(restored.selected!.name, 'Banks');
    expect(restored.selected!.symbols, ['SBIN', 'HDFCBANK']);
  });

  test('deleting every watchlist persists as empty, not re-seeded', () {
    final first = launch();
    final id = first.read(watchlistsProvider).selected!.id;
    first.read(watchlistsProvider.notifier).delete(id);

    final restored = launch().read(watchlistsProvider);
    expect(restored.lists, isEmpty);
    expect(restored.selected, isNull);
  });

  test('corrupt or unknown saved data is dropped, not fatal', () async {
    await store.write(WatchlistsController.storageKey, {
      'selectedId': 42,
      'lists': [
        'garbage',
        {
          'id': 'a',
          'name': 'Ok',
          'symbols': ['TCS', 'DELISTED', 'TCS', 7],
        },
        {'id': 'b'},
      ],
    });

    final state = launch().read(watchlistsProvider);
    expect(state.lists, hasLength(1));
    expect(state.selected!.symbols, ['TCS']);
  });
}
