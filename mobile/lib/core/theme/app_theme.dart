import 'package:flutter/material.dart';

import '../l10n/tr.dart';

/// The meaning a coloured element carries, so screens never pick raw colours.
enum Tone { neutral, brand, success, warning, danger, info }

class ToneColors {
  const ToneColors(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

/// Colours Material's scheme has no slot for.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.page,
    required this.line,
    required this.muted,
    required this.tones,
    required this.heroStart,
    required this.heroEnd,
    required this.skeleton,
  });

  final Color page;
  final Color line;
  final Color muted;
  final Map<Tone, ToneColors> tones;
  final Color heroStart;
  final Color heroEnd;
  final Color skeleton;

  ToneColors tone(Tone tone) => tones[tone]!;

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}

abstract final class AppTheme {
  static const fontFamily = 'PlusJakartaSans';

  /// Plus Jakarta Sans has no Devanagari, so Nepali falls through to this.
  static const fontFallback = ['NotoSansDevanagari'];

  /// Spacing scale. Screens use these instead of arbitrary numbers.
  static const gapXs = 4.0;
  static const gapSm = 8.0;
  static const gapMd = 12.0;
  static const gapLg = 16.0;
  static const gapXl = 24.0;
  static const gapXxl = 32.0;

  static const radiusSm = 8.0;
  static const radiusMd = 12.0;
  static const radiusLg = 16.0;

  /// The main call-to-action colour, taken from marigold garlands.
  static const marigold = Color(0xFFFFB81C);
  static const onMarigold = Color(0xFF3A2400);

  /// Laid over a photo so white text stays readable at 4.5:1 or better.
  static const heroTint = Color(0xD91257C4);

  // A calm, neutral base with one brand blue. Colour is kept for meaning
  // (status, money in and out), not decoration.
  static const _lightPalette = AppPalette(
    page: Color(0xFFF4F6F9),
    line: Color(0xFFE3E7ED),
    muted: Color(0xFF5B6576),
    heroStart: Color(0xFF1B6FE0),
    heroEnd: Color(0xFF1257C4),
    skeleton: Color(0xFFE7EBF0),
    tones: {
      Tone.neutral: ToneColors(Color(0xFFF0F2F5), Color(0xFF3B4556)),
      Tone.brand: ToneColors(Color(0xFFE6EFFC), Color(0xFF1152B5)),
      Tone.success: ToneColors(Color(0xFFE3F4EA), Color(0xFF0B6B3A)),
      Tone.warning: ToneColors(Color(0xFFFFF3D6), Color(0xFF7A4A00)),
      Tone.danger: ToneColors(Color(0xFFFCE8EA), Color(0xFFA8122E)),
      Tone.info: ToneColors(Color(0xFFE8F2FA), Color(0xFF0B5A8A)),
    },
  );

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF1565D8),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFE6EFFC),
    onPrimaryContainer: Color(0xFF1152B5),
    secondary: Color(0xFFC8102E),
    onSecondary: Colors.white,
    // Material uses this for selected chips, tabs and segments: keep them
    // in the brand blue rather than a second accent.
    secondaryContainer: Color(0xFFE6EFFC),
    onSecondaryContainer: Color(0xFF1152B5),
    error: Color(0xFFB3261E),
    onError: Colors.white,
    surface: Colors.white,
    onSurface: Color(0xFF111827),
    onSurfaceVariant: Color(0xFF5B6576),
    outline: Color(0xFFCDD3DC),
    outlineVariant: Color(0xFFE3E7ED),
  );

  static ThemeData light() => _build(_lightScheme, _lightPalette);

  // Deep navy rather than black: easier on the eyes at night, and the brand
  // blue still reads as the brand.
  static const _darkPalette = AppPalette(
    page: Color(0xFF0D1422),
    line: Color(0xFF243149),
    muted: Color(0xFF9AA7BC),
    heroStart: Color(0xFF2265C9),
    heroEnd: Color(0xFF153F8C),
    skeleton: Color(0xFF1C2740),
    tones: {
      Tone.neutral: ToneColors(Color(0xFF1C2638), Color(0xFFC9D2E0)),
      Tone.brand: ToneColors(Color(0xFF16305C), Color(0xFFAFCBFF)),
      Tone.success: ToneColors(Color(0xFF0F3A26), Color(0xFF8FE0B4)),
      Tone.warning: ToneColors(Color(0xFF3D2C07), Color(0xFFFFD27A)),
      Tone.danger: ToneColors(Color(0xFF451520), Color(0xFFFFA9B5)),
      Tone.info: ToneColors(Color(0xFF0F2F48), Color(0xFF9ED2F5)),
    },
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF6AA6FF),
    onPrimary: Color(0xFF06214D),
    primaryContainer: Color(0xFF16305C),
    onPrimaryContainer: Color(0xFFCFE0FF),
    secondary: Color(0xFFFF6B7D),
    onSecondary: Color(0xFF3D0010),
    secondaryContainer: Color(0xFF16305C),
    onSecondaryContainer: Color(0xFFCFE0FF),
    error: Color(0xFFFF8A80),
    onError: Color(0xFF3D0000),
    surface: Color(0xFF151F33),
    onSurface: Color(0xFFE7ECF4),
    onSurfaceVariant: Color(0xFF9AA7BC),
    outline: Color(0xFF34435F),
    outlineVariant: Color(0xFF243149),
  );

  static ThemeData dark() => _build(_darkScheme, _darkPalette);

  static TextTheme _text(Color color) {
    TextStyle style(double size, FontWeight weight, double height) => TextStyle(
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      fontSize: size,
      fontWeight: weight,
      height: height,
      color: color,
      // Tight spacing suits Latin letters, but crowds Devanagari.
      letterSpacing: size >= 18 && appLanguage == AppLanguage.english
          ? -0.2
          : 0,
    );
    return TextTheme(
      displaySmall: style(32, FontWeight.w700, 1.15),
      headlineLarge: style(28, FontWeight.w700, 1.2),
      headlineMedium: style(24, FontWeight.w700, 1.22),
      headlineSmall: style(20, FontWeight.w700, 1.25),
      titleLarge: style(18, FontWeight.w700, 1.3),
      titleMedium: style(15.5, FontWeight.w600, 1.35),
      titleSmall: style(14, FontWeight.w600, 1.35),
      bodyLarge: style(15, FontWeight.w400, 1.5),
      bodyMedium: style(14, FontWeight.w400, 1.45),
      bodySmall: style(12.5, FontWeight.w400, 1.4),
      labelLarge: style(14.5, FontWeight.w600, 1.2),
      labelMedium: style(12.5, FontWeight.w600, 1.3),
      labelSmall: style(11, FontWeight.w600, 1.3),
    );
  }

  static ThemeData _build(ColorScheme scheme, AppPalette palette) {
    final text = _text(scheme.onSurface);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusMd),
    );
    const buttonSize = Size(double.infinity, 50);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      textTheme: text,
      scaffoldBackgroundColor: palette.page,
      extensions: [palette],
      splashFactory: InkSparkle.splashFactory,
      // Pages fade and slide into each other on every platform, including
      // the web, which otherwise swaps pages with no motion at all.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.page,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        foregroundColor: scheme.onSurface,
        actionsIconTheme: IconThemeData(color: scheme.onSurface, size: 24),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        selectedColor: scheme.primaryContainer,
        checkmarkColor: scheme.onPrimaryContainer,
        side: BorderSide(color: palette.line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
        ),
        labelStyle: text.labelMedium!.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: text.labelMedium!.copyWith(
          color: scheme.onPrimaryContainer,
        ),
        padding: const EdgeInsets.symmetric(horizontal: gapXs, vertical: 2),
        showCheckmark: false,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: BorderSide(color: palette.line),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: palette.muted,
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodySmall!.copyWith(color: palette.muted),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium!.copyWith(color: palette.muted),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: BorderSide(color: palette.line),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primaryContainer,
          selectedForegroundColor: scheme.onPrimaryContainer,
          side: BorderSide(color: palette.line),
          textStyle: text.labelMedium,
        ),
      ),
      // Everything clickable shows a soft brand tint under a mouse, and a
      // clear ring when reached with the keyboard.
      hoverColor: scheme.primary.withValues(alpha: 0.06),
      focusColor: scheme.primary.withValues(alpha: 0.12),
      badgeTheme: BadgeThemeData(
        backgroundColor: scheme.secondary,
        textStyle: text.labelSmall!.copyWith(color: Colors.white),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          shape: shape,
          textStyle: text.labelLarge,
          foregroundBuilder: _dip,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: shape,
          side: BorderSide(color: scheme.outline),
          textStyle: text.labelLarge,
          foregroundBuilder: _dip,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
          textStyle: text.labelLarge,
          foregroundBuilder: _dip,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: gapLg,
          vertical: 14,
        ),
        border: border(palette.line),
        enabledBorder: border(palette.line),
        focusedBorder: border(scheme.primary, 1.6),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, 1.6),
        hintStyle: text.bodyLarge!.copyWith(
          color: palette.muted.withValues(alpha: 0.8),
        ),
        labelStyle: text.bodyMedium!.copyWith(color: palette.muted),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        height: 64,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : palette.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelSmall!.copyWith(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : palette.muted,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusLg)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
        ),
      ),
      dividerTheme: DividerThemeData(color: palette.line, space: 1),
      sliderTheme: SliderThemeData(
        inactiveTrackColor: palette.line,
        trackHeight: 5,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    );
  }
}

/// Button contents sink a little while pressed, so a tap feels physical.
/// Still for people who ask their device for less motion.
Widget _dip(BuildContext context, Set<WidgetState> states, Widget? child) {
  final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return AnimatedScale(
    scale: states.contains(WidgetState.pressed) && !calm ? 0.94 : 1,
    duration: const Duration(milliseconds: 110),
    curve: Curves.easeOut,
    child: child,
  );
}
