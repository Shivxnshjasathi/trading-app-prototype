import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/money.dart';
import '../core/theme.dart';
import '../feed/market_feed.dart';
import '../feed/price_history.dart';
import '../providers.dart';
import 'sparkline.dart';

/// Price chart for [symbol] with a range selector. Drag across it to read
/// the price at any point.
///
/// "1D" plots the feed's own samples for today. Longer ranges plot
/// generated closes that end at the previous close, followed by the live
/// price, so every range ends at the same number the rest of the app shows.
class PriceChart extends ConsumerStatefulWidget {
  const PriceChart({super.key, required this.symbol, this.height = 132});

  final String symbol;
  final double height;

  @override
  ConsumerState<PriceChart> createState() => _PriceChartState();
}

class _PriceChartState extends ConsumerState<PriceChart> {
  var _range = ChartRange.day;
  int? _scrub;
  late final MarketFeed _feed = ref.read(marketFeedProvider);
  late final List<int> _closes = simulatedDailyCloses(
    widget.symbol,
    _feed.quote(widget.symbol).previousClose.paise,
  );
  late List<int> _points = _series();

  @override
  void initState() {
    super.initState();
    _feed.historyRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    _feed.historyRevision.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() => _points = _series());

  List<int> _series() {
    final live = _feed.quote(widget.symbol).ltp.paise;
    if (_range == ChartRange.day) {
      return [..._feed.historyOf(widget.symbol), live];
    }
    return [..._closes.sublist(_closes.length - _range.sessions), live];
  }

  void _scrubTo(double dx, double width) {
    final index = ((dx / width) * (_points.length - 1)).round().clamp(
      0,
      _points.length - 1,
    );
    if (index != _scrub) {
      HapticFeedback.selectionClick();
      setState(() => _scrub = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    final points = _points;
    final scrub = _scrub != null && _scrub! < points.length ? _scrub : null;
    final start = _range == ChartRange.day
        ? _feed.quote(widget.symbol).previousClose.paise
        : points.first;
    final shown = points[scrub ?? points.length - 1];
    final move = Money(shown - start);
    final color = colors.forSign(points.last - start);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '${move.format(sign: true)} '
              '(${formatBasisPoints(move.basisPointsOf(Money(start)))})',
              style: text.labelMedium!.copyWith(
                color: colors.forSign(move.paise),
                fontFeatures: tabularFigures,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                scrub == null
                    ? _range.caption
                    : 'at ${Money(shown).format(symbol: true)}',
                style: text.labelMedium!.copyWith(
                  color: colors.muted,
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (d) =>
                _scrubTo(d.localPosition.dx, constraints.maxWidth),
            onHorizontalDragUpdate: (d) =>
                _scrubTo(d.localPosition.dx, constraints.maxWidth),
            onHorizontalDragEnd: (_) => setState(() => _scrub = null),
            onHorizontalDragCancel: () => setState(() => _scrub = null),
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(constraints.maxWidth, widget.height),
                painter: SeriesPainter(
                  points: points,
                  color: color,
                  baseline: _range == ChartRange.day ? start : null,
                  baselineColor: colors.outline,
                  fill: true,
                  strokeWidth: 2,
                  marker: scrub,
                  markerColor: colors.faint,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final range in ChartRange.values)
              Expanded(
                child: _RangeButton(
                  label: range.label,
                  selected: range == _range,
                  onTap: () => setState(() {
                    _range = range;
                    _scrub = null;
                    _points = _series();
                  }),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _RangeButton extends StatelessWidget {
  const _RangeButton({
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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? colors.surfaceAlt : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: context.text.labelMedium!.copyWith(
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
