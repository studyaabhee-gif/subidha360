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
    required this.heroMid,
    required this.heroEnd,
    required this.skeleton,
  });

  final Color page;
  final Color line;
  final Color muted;
  final Map<Tone, ToneColors> tones;
  final Color heroStart;
  final Color heroMid;
  final Color heroEnd;
  final Color skeleton;

  ToneColors tone(Tone tone) => tones[tone]!;

  /// The brand sweep: Himalayan dusk plum, through night indigo, to glacier
  /// teal. White text reads on every part of it.
  LinearGradient get hero => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [heroStart, heroMid, heroEnd],
  );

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

  /// Laid over a photo so white text stays readable at 4.5:1 or better:
  /// the night indigo from the middle of the brand sweep.
  static const heroTint = Color(0xD9182F6B);

  // The brand comes from a Himalayan evening: dusk plum, night indigo and
  // glacier teal. Indigo does the work (buttons, links, selection); plum and
  // teal are accents. Status colours stay green, amber and red for meaning.
  static const _lightPalette = AppPalette(
    page: Color(0xFFF5F4FA),
    line: Color(0xFFE5E3EE),
    muted: Color(0xFF5C5A72),
    heroStart: Color(0xFF7A2A5E),
    heroMid: Color(0xFF17366F),
    heroEnd: Color(0xFF08807A),
    skeleton: Color(0xFFE9E7F1),
    tones: {
      Tone.neutral: ToneColors(Color(0xFFF0EFF5), Color(0xFF3C3A52)),
      Tone.brand: ToneColors(Color(0xFFE7E8F7), Color(0xFF213887)),
      Tone.success: ToneColors(Color(0xFFE3F4EA), Color(0xFF0B6B3A)),
      Tone.warning: ToneColors(Color(0xFFFFF3D6), Color(0xFF7A4A00)),
      Tone.danger: ToneColors(Color(0xFFFCE8EC), Color(0xFFA8122E)),
      Tone.info: ToneColors(Color(0xFFDDF3F1), Color(0xFF065E59)),
    },
  );

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF283F94),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFE7E8F7),
    onPrimaryContainer: Color(0xFF1C2C70),
    secondary: Color(0xFF8C2A63),
    onSecondary: Colors.white,
    // Material uses this for selected chips, tabs and segments: keep them
    // in the brand indigo rather than a second accent.
    secondaryContainer: Color(0xFFE7E8F7),
    onSecondaryContainer: Color(0xFF1C2C70),
    tertiary: Color(0xFF087A74),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFD6F2EF),
    onTertiaryContainer: Color(0xFF04504C),
    error: Color(0xFFB3261E),
    onError: Colors.white,
    surface: Colors.white,
    onSurface: Color(0xFF16152B),
    onSurfaceVariant: Color(0xFF5C5A72),
    outline: Color(0xFFCFCCDD),
    outlineVariant: Color(0xFFE5E3EE),
  );

  static ThemeData light() => _build(_lightScheme, _lightPalette);

  // A deep ink with a hint of indigo rather than pure black, and soft
  // lavender for the brand: it glows on the dark page without glaring.
  static const _darkPalette = AppPalette(
    page: Color(0xFF111220),
    line: Color(0xFF2A2C42),
    muted: Color(0xFFA3A1BE),
    heroStart: Color(0xFF6E2556),
    heroMid: Color(0xFF17366F),
    heroEnd: Color(0xFF077770),
    skeleton: Color(0xFF23253A),
    tones: {
      Tone.neutral: ToneColors(Color(0xFF22233A), Color(0xFFD0CEE4)),
      Tone.brand: ToneColors(Color(0xFF2B2D66), Color(0xFFCBC5FF)),
      Tone.success: ToneColors(Color(0xFF0F3A26), Color(0xFF8FE0B4)),
      Tone.warning: ToneColors(Color(0xFF3D2C07), Color(0xFFFFD27A)),
      Tone.danger: ToneColors(Color(0xFF451520), Color(0xFFFFA9B5)),
      Tone.info: ToneColors(Color(0xFF0E3A38), Color(0xFF8FE3D9)),
    },
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFB7B0F2),
    onPrimary: Color(0xFF221C5A),
    primaryContainer: Color(0xFF2B2D66),
    onPrimaryContainer: Color(0xFFE4E0FF),
    secondary: Color(0xFFF291C6),
    onSecondary: Color(0xFF4A0A30),
    secondaryContainer: Color(0xFF2B2D66),
    onSecondaryContainer: Color(0xFFE4E0FF),
    tertiary: Color(0xFF55D3C6),
    onTertiary: Color(0xFF00332F),
    tertiaryContainer: Color(0xFF0E4642),
    onTertiaryContainer: Color(0xFFA9F1E9),
    error: Color(0xFFFF8A80),
    onError: Color(0xFF3D0000),
    surface: Color(0xFF1A1B2C),
    onSurface: Color(0xFFECEAF6),
    onSurfaceVariant: Color(0xFFA3A1BE),
    outline: Color(0xFF3A3C57),
    outlineVariant: Color(0xFF2A2C42),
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
        textStyle: text.labelSmall!.copyWith(color: scheme.onSecondary),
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
