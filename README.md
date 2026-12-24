

https://github.com/user-attachments/assets/0fabcdf9-d054-4e74-ab3c-120bcd6b2402

# Lumen — Trading App

A Flutter trading app with four features: watchlists, a live mock price feed, a buy/sell order ticket, and holdings with live P&L. There is no backend; every price comes from an in-app mock market feed.

## Run

Requires Flutter (stable channel).

```sh
flutter pub get && flutter run
```

Runs on Android, iOS and web (`flutter run -d chrome`). No other setup is needed.

```sh
flutter test      # unit + widget tests
flutter analyze
```

## Features

| Feature | What it does |
| --- | --- |
| Watchlist | Multiple lists: create, rename, delete. Add stocks from a searchable picker, drag to reorder, swipe to remove (with undo). Persisted across restarts. Tap a row to open the ticket. |
| Live prices | Symbol, LTP, change, change % and an intraday sparkline for 20 NSE stocks (the 10 required plus 10 more), with a green/red flash on every tick. Search by symbol or company name; sector index cards summarise the market. |
| Buy/Sell ticket | Live price chart (1D, 1W, 1M, 3M, 1Y; drag to scrub) with open, high, low and volume. Quantity steppers and 25/50/75/Max quick-fill. Market orders at the LTP at the moment of submission. Inline validation for balance, quantity held, and fractional, zero or negative quantities. Confirmation screen and persisted order history grouped by day. |
| Holdings | Qty, average cost, LTP, current value, P&L (rupees and %), all live. Sort by P&L (default, descending), symbol or value. Current value, total P&L, invested, net worth, cash and an allocation bar. |

The wallet starts at Rs 10,00,000.

The 1D chart is the live feed's history for the session. Longer ranges are deterministic simulated closes, since there is no backend.

### Settings

The settings button at the top right of every screen opens:

- **Appearance:** system, light or dark theme (persisted).
- **Feed controls (stress testing):** tick rate from 0.5 to 50 ticks per second per stock, pause/resume and a measured tick counter.
- **Reset portfolio.**

## Architecture

```
lib/
  core/        Money (integer paise), theme and colour tokens, date formatting
  data/        stock universe, key-value persistence
  feed/        MarketFeed interface, MockMarketFeed, Quote, price history
  features/
    watchlist/ portfolio/ ticket/ holdings/ market/ orders/ settings/
  widgets/     live quote cells, sparkline, price chart, shared rows and chrome
  providers.dart, app.dart, main.dart
```

- **State:** Riverpod. Controllers (`WatchlistsController`, `PortfolioController`) own state and persistence; screens only render and dispatch.
- **Single price source:** one `MockMarketFeed` instance for the whole app, behind the `MarketFeed` interface so a real feed can replace it.
- **Realtime under load:** each price cell subscribes to its own symbol's `ValueListenable`, so a tick repaints only that cell. The feed coalesces ticks to at most one notification per stock per frame, so 50 ticks/sec costs no more UI work than 60 fps. Holdings totals and sort order listen to one per-frame batch signal, and the list rebuilds only when the order actually changes.
- **Charts:** sparklines and the price chart listen to a history signal sampled every 2 seconds, not to every tick, so they add no per-tick work.
- **Design system:** the Geist typeface (bundled, OFL) and one `AppColors` theme extension with light and dark palettes; green and red are reserved for gain and loss.
- **Money:** all amounts are integer paise in a `Money` type. No floating point is used for prices, order values, average cost or P&L.
- **Persistence:** JSON in `shared_preferences`. Corrupt or outdated data is dropped rather than crashing startup.

## Tests

Tests cover money arithmetic, the feed (rate, circuit limits, notification coalescing), order validation, portfolio accounting, watchlist persistence, and widget-level flows for each of the spec's scenarios.
