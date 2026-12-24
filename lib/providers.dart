import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/key_value_store.dart';
import 'feed/market_feed.dart';

/// Overridden in `main` with the real store once it has loaded.
final keyValueStoreProvider = Provider<KeyValueStore>(
  (ref) => throw UnimplementedError('keyValueStoreProvider not overridden'),
);

/// The one feed instance every screen reads prices from. It runs for the
/// lifetime of the app, so prices are current on whichever screen you
/// return to.
final marketFeedProvider = Provider<MockMarketFeed>((ref) {
  final store = ref.watch(keyValueStoreProvider);
  final saved = store.read(tickRateStorageKey);
  final feed = MockMarketFeed(
    ticksPerSecond: saved is num
        ? saved.toDouble()
        : MockMarketFeed.defaultTicksPerSecond,
  )..start();
  ref.onDispose(feed.dispose);
  return feed;
});

const tickRateStorageKey = 'settings.tickRate.v1';

const themeModeStorageKey = 'settings.themeMode.v1';

/// Light, dark, or follow the device. Remembered across restarts.
final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final saved = ref.watch(keyValueStoreProvider).read(themeModeStorageKey);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == saved,
      orElse: () => ThemeMode.system,
    );
  }

  void select(ThemeMode mode) {
    state = mode;
    ref.read(keyValueStoreProvider).write(themeModeStorageKey, mode.name);
  }
}
