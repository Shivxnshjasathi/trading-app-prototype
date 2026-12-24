import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../data/stocks.dart';
import 'live_quote.dart';
import 'sparkline.dart';

/// Symbol and name on the left, today's sparkline in the middle, live LTP
/// and day change on the right.
///
/// Everything except the live cells is built once; a tick rebuilds only
/// [LivePrice] and [LiveChange] for its own symbol. The [RepaintBoundary]
/// keeps a flashing row from repainting its neighbours.
class QuoteRow extends StatelessWidget {
  const QuoteRow({
    super.key,
    required this.symbol,
    this.onTap,
    this.trailing,
    this.showSparkline = true,
  });

  final String symbol;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool showSparkline;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final colors = context.colors;
    return RepaintBoundary(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            Gap.gutter,
            13,
            trailing == null ? Gap.gutter - 5 : 0,
            13,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      symbol,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      kStocksBySymbol[symbol]?.name ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall!.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
              if (showSparkline) ...[
                const SizedBox(width: 12),
                Sparkline(symbol: symbol),
              ],
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 104),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    LivePrice(symbol: symbol),
                    const SizedBox(height: 3),
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: LiveChange(symbol: symbol),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
