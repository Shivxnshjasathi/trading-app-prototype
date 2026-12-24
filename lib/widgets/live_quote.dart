import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/money.dart';
import '../core/theme.dart';
import '../feed/quote.dart';
import '../providers.dart';

/// Rebuilds [builder] whenever [symbol] ticks, and only then.
class QuoteBuilder extends ConsumerWidget {
  const QuoteBuilder({super.key, required this.symbol, required this.builder});

  final String symbol;
  final Widget Function(BuildContext context, Quote quote) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ValueListenableBuilder<Quote>(
      valueListenable: ref.watch(marketFeedProvider).quoteOf(symbol),
      builder: (context, quote, _) => builder(context, quote),
    );
  }
}

/// The last traded price of [symbol], with a brief green or red wash
/// behind it each time the price moves.
class LivePrice extends ConsumerStatefulWidget {
  const LivePrice({
    super.key,
    required this.symbol,
    this.style,
    this.currency = false,
  });

  final String symbol;
  final TextStyle? style;

  /// Prefix the price with the rupee sign.
  final bool currency;

  @override
  ConsumerState<LivePrice> createState() => _LivePriceState();
}

class _LivePriceState extends ConsumerState<LivePrice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
    value: 1,
  );
  late ValueListenable<Quote> _source;
  late Quote _quote;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(LivePrice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.symbol != widget.symbol) {
      _source.removeListener(_onTick);
      _flash.value = 1;
      _bind();
    }
  }

  void _bind() {
    _source = ref.read(marketFeedProvider).quoteOf(widget.symbol);
    _quote = _source.value;
    _source.addListener(_onTick);
  }

  void _onTick() {
    final next = _source.value;
    final moved = next.ltp != _quote.ltp;
    setState(() => _quote = next);
    if (moved) _flash.forward(from: 0);
  }

  @override
  void dispose() {
    _source.removeListener(_onTick);
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = switch (_quote.direction) {
      TickDirection.up => colors.up,
      TickDirection.down => colors.down,
      TickDirection.none => Colors.transparent,
    };
    final style = (widget.style ?? context.text.titleSmall!).copyWith(
      fontFeatures: tabularFigures,
    );
    return AnimatedBuilder(
      animation: _flash,
      builder: (context, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(
            alpha: 0.3 * (1 - Curves.easeOut.transform(_flash.value)),
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: child,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        child: Text(
          _quote.ltp.format(symbol: widget.currency),
          style: style,
          semanticsLabel:
              '${_quote.ltp.format(symbol: true)}, ${_quote.direction.name}',
        ),
      ),
    );
  }
}

/// Day change of [symbol] as `+4.90 (+0.59%)`, coloured by sign.
class LiveChange extends StatelessWidget {
  const LiveChange({super.key, required this.symbol, this.style});

  final String symbol;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? context.text.bodySmall!;
    return QuoteBuilder(
      symbol: symbol,
      builder: (context, quote) => Text(
        '${quote.change.format(sign: true)} '
        '(${formatBasisPoints(quote.changeBasisPoints)})',
        style: base.copyWith(
          color: context.colors.forSign(quote.change.paise),
          fontFeatures: tabularFigures,
        ),
      ),
    );
  }
}
