import 'package:flutter/foundation.dart';

import '../core/money.dart';

enum TickDirection { up, down, none }

/// An immutable snapshot of one stock's price.
@immutable
class Quote {
  const Quote({
    required this.symbol,
    required this.ltp,
    required this.previousClose,
    this.direction = TickDirection.none,
    this.sequence = 0,
  });

  final String symbol;

  /// Last traded price.
  final Money ltp;
  final Money previousClose;

  /// Direction of the most recent tick relative to the one before it.
  final TickDirection direction;

  /// Increments on every tick, so listeners can tell ticks apart even when
  /// the price returns to an earlier value.
  final int sequence;

  Money get change => ltp - previousClose;

  int get changeBasisPoints => change.basisPointsOf(previousClose);
}
