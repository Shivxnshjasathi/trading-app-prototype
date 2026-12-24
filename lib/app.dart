import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'features/holdings/holdings_screen.dart';
import 'features/market/market_screen.dart';
import 'features/orders/orders_screen.dart';
import 'providers.dart';
import 'features/watchlist/watchlist_screen.dart';

enum HomeTab {
  watchlist('Watchlist', Icons.star_outline_rounded, Icons.star_rounded),
  market('Market', Icons.candlestick_chart_outlined, Icons.candlestick_chart),
  holdings('Holdings', Icons.donut_large_outlined, Icons.donut_large),
  orders('Orders', Icons.receipt_long_outlined, Icons.receipt_long);

  const HomeTab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

final homeTabProvider = NotifierProvider<HomeTabController, HomeTab>(
  HomeTabController.new,
);

class HomeTabController extends Notifier<HomeTab> {
  @override
  HomeTab build() => HomeTab.watchlist;

  void select(HomeTab tab) => state = tab;
}

class TradingApp extends ConsumerWidget {
  const TradingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Lumen',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      // Dense numeric rows stay legible up to 1.3x; beyond that they clip.
      builder: (context, child) =>
          MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(homeTabProvider);
    final colors = context.colors;
    return AnnotatedRegion(
      value: Theme.of(context).appBarTheme.systemOverlayStyle!,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              // Only the active screen is built, so hidden tabs hold no
              // feed subscriptions.
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                switchInCurve: Curves.easeOut,
                child: KeyedSubtree(
                  key: ValueKey(tab),
                  child: switch (tab) {
                    HomeTab.watchlist => const WatchlistScreen(),
                    HomeTab.market => const MarketScreen(),
                    HomeTab.holdings => const HoldingsScreen(),
                    HomeTab.orders => const OrdersScreen(),
                  },
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.outline)),
          ),
          child: NavigationBar(
            selectedIndex: tab.index,
            height: 62,
            backgroundColor: colors.background,
            indicatorColor: Colors.transparent,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => context.text.labelSmall!.copyWith(
                letterSpacing: 0.1,
                color: states.contains(WidgetState.selected)
                    ? colors.text
                    : colors.faint,
              ),
            ),
            onDestinationSelected: (index) {
              if (index == tab.index) return;
              HapticFeedback.selectionClick();
              // An "Undo" for one tab should not linger over another.
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ref.read(homeTabProvider.notifier).select(HomeTab.values[index]);
            },
            destinations: [
              for (final tab in HomeTab.values)
                NavigationDestination(
                  icon: Icon(tab.icon, color: colors.faint),
                  selectedIcon: Icon(tab.selectedIcon, color: colors.text),
                  label: tab.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
