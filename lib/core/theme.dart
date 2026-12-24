import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The app's colour tokens. Screens read these through `context.colors`
/// instead of the Material colour scheme, so light and dark stay in step.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.outline,
    required this.text,
    required this.muted,
    required this.faint,
    required this.up,
    required this.down,
    required this.ink,
    required this.onInk,
  });

  final Color background;

  /// Cards and sheets.
  final Color surface;

  /// Wells: inputs, chips, avatars.
  final Color surfaceAlt;
  final Color outline;
  final Color text;

  /// Secondary text.
  final Color muted;

  /// Tertiary text and inactive icons.
  final Color faint;
  final Color up;
  final Color down;

  /// The brand colour is the text colour itself: primary buttons and
  /// selected states are solid ink, leaving green and red to mean
  /// gain and loss only.
  final Color ink;
  final Color onInk;

  /// Solid Buy/Sell fills, dark enough for white labels in both themes.
  static const buyFill = Color(0xFF087F57);
  static const sellFill = Color(0xFFC8323D);

  static const light = AppColors(
    background: Color(0xFFF6F5F2),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEFEEEA),
    outline: Color(0xFFE5E3DD),
    text: Color(0xFF14161A),
    muted: Color(0xFF62676F),
    faint: Color(0xFF9A9EA6),
    up: Color(0xFF0A8F62),
    down: Color(0xFFD63A45),
    ink: Color(0xFF14161A),
    onInk: Color(0xFFFFFFFF),
  );

  static const dark = AppColors(
    background: Color(0xFF0B0C0E),
    surface: Color(0xFF15171A),
    surfaceAlt: Color(0xFF1D2024),
    outline: Color(0xFF262A30),
    text: Color(0xFFEDEEF0),
    muted: Color(0xFF969CA6),
    faint: Color(0xFF5F656E),
    up: Color(0xFF27C48C),
    down: Color(0xFFF2545F),
    ink: Color(0xFFEDEEF0),
    onInk: Color(0xFF0B0C0E),
  );

  /// Green for gains, red for losses, muted for flat.
  Color forSign(int value) => value > 0 ? up : (value < 0 ? down : muted);

  /// A tinted well behind a gain/loss figure.
  Color soft(Color color) => color.withValues(alpha: 0.12);

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceAlt: mix(surfaceAlt, other.surfaceAlt),
      outline: mix(outline, other.outline),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      faint: mix(faint, other.faint),
      up: mix(up, other.up),
      down: mix(down, other.down),
      ink: mix(ink, other.ink),
      onInk: mix(onInk, other.onInk),
    );
  }
}

extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}

/// Fixed-width digits, so a changing price never shifts its neighbours.
const tabularFigures = [FontFeature.tabularFigures()];

/// Spacing scale. Screens use a 20 px gutter.
abstract final class Gap {
  static const double gutter = 20;
}

ThemeData buildAppTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.ink,
    onPrimary: c.onInk,
    secondary: c.ink,
    onSecondary: c.onInk,
    error: c.down,
    onError: Colors.white,
    surface: c.surface,
    onSurface: c.text,
    onSurfaceVariant: c.muted,
    outline: c.outline,
    outlineVariant: c.outline,
    surfaceContainerLowest: c.background,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surface,
    surfaceContainerHighest: c.surfaceAlt,
    surfaceTint: Colors.transparent,
  );

  TextStyle style(double size, FontWeight weight, double height, double track) {
    return TextStyle(
      fontFamily: 'Geist',
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: track,
      color: c.text,
    );
  }

  final textTheme = TextTheme(
    displaySmall: style(34, FontWeight.w600, 1.1, -1.0),
    headlineMedium: style(28, FontWeight.w600, 1.15, -0.7),
    headlineSmall: style(22, FontWeight.w600, 1.2, -0.4),
    titleLarge: style(18, FontWeight.w600, 1.25, -0.2),
    titleMedium: style(16, FontWeight.w600, 1.3, -0.1),
    titleSmall: style(15, FontWeight.w600, 1.3, -0.1),
    bodyLarge: style(16, FontWeight.w400, 1.4, 0),
    bodyMedium: style(14, FontWeight.w400, 1.4, 0),
    bodySmall: style(13, FontWeight.w400, 1.35, 0),
    labelLarge: style(15, FontWeight.w600, 1.2, 0),
    labelMedium: style(13, FontWeight.w500, 1.2, 0),
    labelSmall: style(11, FontWeight.w600, 1.2, 0.6),
  );

  final overlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: brightness,
    statusBarIconBrightness: brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark,
    systemNavigationBarColor: c.background,
    systemNavigationBarIconBrightness: brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark,
  );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [c],
    fontFamily: 'Geist',
    textTheme: textTheme,
    scaffoldBackgroundColor: c.background,
    splashFactory: InkSparkle.splashFactory,
    highlightColor: c.text.withValues(alpha: 0.04),
    splashColor: c.text.withValues(alpha: 0.06),
    dividerTheme: DividerThemeData(color: c.outline, space: 1, thickness: 1),
    iconTheme: IconThemeData(color: c.text, size: 22),
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      foregroundColor: c.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: textTheme.titleMedium,
      systemOverlayStyle: overlay,
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.outline),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: buttonShape,
        textStyle: textTheme.labelLarge,
        disabledBackgroundColor: c.surfaceAlt,
        disabledForegroundColor: c.faint,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: buttonShape,
        side: BorderSide(color: c.outline),
        foregroundColor: c.text,
        textStyle: textTheme.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.text,
        textStyle: textTheme.labelLarge,
        shape: buttonShape,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.surfaceAlt,
      hintStyle: textTheme.bodyLarge!.copyWith(color: c.faint),
      labelStyle: textTheme.bodyMedium!.copyWith(color: c.muted),
      errorStyle: textTheme.bodySmall!.copyWith(color: c.down),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.ink, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.down, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.down, width: 1.5),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: c.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: textTheme.titleLarge,
      contentTextStyle: textTheme.bodyMedium!.copyWith(color: c.muted),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      textStyle: textTheme.bodyMedium,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.outline),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      contentTextStyle: textTheme.bodyMedium!.copyWith(color: c.onInk),
      actionTextColor: c.onInk,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.ink,
      inactiveTrackColor: c.surfaceAlt,
      thumbColor: c.ink,
      overlayColor: c.ink.withValues(alpha: 0.08),
      trackHeight: 4,
    ),
  );
}
