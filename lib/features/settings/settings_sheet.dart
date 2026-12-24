import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../feed/market_feed.dart';
import '../../providers.dart';
import '../../widgets/chrome.dart';
import '../portfolio/portfolio_controller.dart';

Future<void> showFeedSettings(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => const FeedSettingsSheet(),
  );
}

/// Appearance, plus debug controls for the mock feed: tick rate, pause,
/// and demo reset.
class FeedSettingsSheet extends ConsumerStatefulWidget {
  const FeedSettingsSheet({super.key});

  /// Ticks per second, per stock.
  static const rates = <double>[0.5, 1, 2, 5, 10, 20, 50];

  @override
  ConsumerState<FeedSettingsSheet> createState() => _FeedSettingsSheetState();
}

class _FeedSettingsSheetState extends ConsumerState<FeedSettingsSheet> {
  late final MockMarketFeed _feed = ref.read(marketFeedProvider);
  late int _lastTotal = _feed.totalTicks;
  int _measuredPerSecond = 0;
  Timer? _meter;

  @override
  void initState() {
    super.initState();
    _meter = Timer.periodic(const Duration(seconds: 1), (_) {
      final total = _feed.totalTicks;
      setState(() {
        _measuredPerSecond = total - _lastTotal;
        _lastTotal = total;
      });
    });
  }

  @override
  void dispose() {
    _meter?.cancel();
    super.dispose();
  }

  int get _rateIndex {
    const rates = FeedSettingsSheet.rates;
    var best = 0;
    for (var i = 1; i < rates.length; i++) {
      if ((rates[i] - _feed.ticksPerSecond).abs() <
          (rates[best] - _feed.ticksPerSecond).abs()) {
        best = i;
      }
    }
    return best;
  }

  void _setRate(double rate) {
    setState(() => _feed.ticksPerSecond = rate);
    ref.read(keyValueStoreProvider).write(tickRateStorageKey, rate);
  }

  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset portfolio?'),
        content: const Text(
          'This clears all holdings and order history and restores the '
          'starting wallet balance. Watchlists are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    ref.read(portfolioProvider.notifier).reset();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final colors = context.colors;
    const rates = FeedSettingsSheet.rates;
    final rate = rates[_rateIndex];
    final stocks = _feed.symbols.length;
    final themeMode = ref.watch(themeModeProvider);
    String label(double r) => r == r.roundToDouble() ? '${r.round()}' : '$r';
    final muted = text.bodySmall!.copyWith(color: colors.muted);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.gutter, 0, Gap.gutter, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Settings', style: text.headlineSmall),
            const SizedBox(height: 24),
            const SectionLabel('Appearance'),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (mode, name) in const [
                  (ThemeMode.system, 'System'),
                  (ThemeMode.light, 'Light'),
                  (ThemeMode.dark, 'Dark'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PillChip(
                      label: name,
                      selected: mode == themeMode,
                      onTap: () =>
                          ref.read(themeModeProvider.notifier).select(mode),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 28),
            const SectionLabel('Mock market feed'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: Text('Tick rate', style: text.bodyLarge)),
                Text(
                  '${label(rate)} ticks/sec per stock',
                  style: text.titleSmall!.copyWith(
                    fontFeatures: tabularFigures,
                  ),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context)
                  .copyWith(padding: const EdgeInsets.symmetric(vertical: 12)),
              child: Slider(
                key: const Key('tick-rate-slider'),
                min: 0,
                max: rates.length - 1,
                divisions: rates.length - 1,
                value: _rateIndex.toDouble(),
                label: label(rate),
                onChanged: (value) => _setRate(rates[value.round()]),
              ),
            ),
            Text(
              'Target ${(rate * stocks).round()} ticks/sec across $stocks '
              'stocks  ·  measured ${_feed.isRunning ? _measuredPerSecond : 0}'
              '/sec',
              style: muted.copyWith(fontFeatures: tabularFigures),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Feed running', style: text.bodyLarge),
                      const SizedBox(height: 2),
                      Text('Pause to freeze all prices', style: muted),
                    ],
                  ),
                ),
                Switch(
                  value: _feed.isRunning,
                  activeTrackColor: colors.up,
                  onChanged: (running) =>
                      setState(() => running ? _feed.start() : _feed.stop()),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const SectionLabel('Demo data'),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: colors.down),
                onPressed: _confirmReset,
                child: const Text('Reset portfolio'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens [showFeedSettings]; sits in the header of every top-level screen.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    return WellIconButton(
      key: const Key('feed-settings'),
      tooltip: 'Settings',
      icon: Icons.tune_rounded,
      onPressed: () => showFeedSettings(context),
    );
  }
}
