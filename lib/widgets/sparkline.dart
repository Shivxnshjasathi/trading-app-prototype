import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../providers.dart';

/// A small chart of today's price for [symbol], green above the previous
/// close and red below it. Redraws when the feed records a new sample
/// (every couple of seconds), not on every tick.
class Sparkline extends ConsumerWidget {
  const Sparkline({
    super.key,
    required this.symbol,
    this.size = const Size(56, 26),
  });

  final String symbol;
  final Size size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(marketFeedProvider);
    final colors = context.colors;
    return RepaintBoundary(
      child: ValueListenableBuilder<int>(
        valueListenable: feed.historyRevision,
        builder: (context, _, _) {
          final points = feed.historyOf(symbol);
          final base = feed.quote(symbol).previousClose.paise;
          return CustomPaint(
            size: size,
            painter: SeriesPainter(
              points: points,
              baseline: base,
              color: colors.forSign(points.last - base),
              baselineColor: colors.outline,
            ),
          );
        },
      ),
    );
  }
}

/// Draws [points] as a line scaled to fill the canvas, with an optional
/// dashed [baseline] and a soft fill under the line.
class SeriesPainter extends CustomPainter {
  SeriesPainter({
    required this.points,
    required this.color,
    this.baseline,
    this.baselineColor,
    this.fill = false,
    this.strokeWidth = 1.5,
    this.marker,
    this.markerColor,
  });

  final List<int> points;
  final Color color;
  final int? baseline;
  final Color? baselineColor;
  final bool fill;
  final double strokeWidth;

  /// Index of a point to highlight with a crosshair.
  final int? marker;
  final Color? markerColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    var low = points.first;
    var high = points.first;
    for (final point in points) {
      if (point < low) low = point;
      if (point > high) high = point;
    }
    final base = baseline;
    if (base != null) {
      if (base < low) low = base;
      if (base > high) high = base;
    }
    final span = high == low ? 1 : high - low;
    const inset = 2.0;
    final height = size.height - inset * 2;
    double x(int i) => size.width * i / (points.length - 1);
    double y(int value) => inset + height * (1 - (value - low) / span);

    if (base != null && baselineColor != null) {
      final dash = Paint()
        ..color = baselineColor!
        ..strokeWidth = 1;
      final dy = y(base);
      for (var dx = 0.0; dx < size.width; dx += 6) {
        canvas.drawLine(Offset(dx, dy), Offset(dx + 3, dy), dash);
      }
    }

    final line = Path()..moveTo(0, y(points.first));
    for (var i = 1; i < points.length; i++) {
      line.lineTo(x(i), y(points[i]));
    }

    if (fill) {
      final area = Path.from(line)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
            color.withValues(alpha: 0.18),
            color.withValues(alpha: 0),
          ]),
      );
    }

    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    final index = marker;
    if (index != null && index >= 0 && index < points.length) {
      final at = Offset(x(index), y(points[index]));
      canvas.drawLine(
        Offset(at.dx, 0),
        Offset(at.dx, size.height),
        Paint()
          ..color = markerColor ?? color
          ..strokeWidth = 1,
      );
      canvas.drawCircle(at, 5, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawCircle(at, 3, Paint()..color = color);
    } else if (fill) {
      // The live end of the line.
      final end = Offset(size.width, y(points.last));
      canvas.drawCircle(end, 5, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawCircle(end, 2.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(SeriesPainter old) =>
      !identical(old.points, points) ||
      old.color != color ||
      old.baseline != baseline ||
      old.marker != marker ||
      old.baselineColor != baselineColor;
}
