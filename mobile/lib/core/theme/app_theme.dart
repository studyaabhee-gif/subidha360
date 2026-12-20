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
    required this.bubbleStart,
    required this.bubbleEnd,
    required this.snackbar,
    required this.photoTint,
  });

  final Color page;
  final Color line;
  final Color muted;
  final Map<Tone, ToneColors> tones;
  final Color heroStart;
  final Color heroMid;
  final Color heroEnd;
  final Color skeleton;

  /// The gradient of your own chat messages; text on it is onPrimary.
  final Color bubbleStart;
  final Color bubbleEnd;

  /// The floating message bar; text on it is white.
  final Color snackbar;

  /// Laid over a photo so white text on it stays readable.
  final Color photoTint;

  ToneColors tone(Tone tone) => tones[tone]!;

  /// This mode's half of the brand gradient. White text reads on every part
  /// of it, even at 85% strength.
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
  /// Body text, labels and buttons: IBM Plex Sans, neutral and easy to read
  /// in long passages.
  static const fontFamily = 'IBMPlexSans';

  /// Headings, and the name in the logo: Poppins, as the logo kit sets it.
  static const titleFontFamily = 'Poppins';

  /// Neither font has Devanagari, so Nepali falls through to this.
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

  // One colour set, taken from the logo kit: the navy of "Subidha", and the
  // teal and blue the mark runs between. Light mode sits on a cool grey page
  // with navy text and blue actions; dark mode on the kit's ink navy, with
  // the same hues lightened. Status colours keep their meaning.
  static const _lightPalette = AppPalette(
    page: Color(0xFFF3F5F8),
    line: Color(0xFFDCE2EA),
    muted: Color(0xFF4A5667),
    heroStart: Color(0xFF12315D),
    heroMid: Color(0xFF184C84),
    heroEnd: Color(0xFF0C6668),
    skeleton: Color(0xFFE3E8EF),
    bubbleStart: Color(0xFF12315D),
    bubbleEnd: Color(0xFF1C61A6),
    snackbar: Color(0xFF0F1B2D),
    photoTint: Color(0xD912315D),
    tones: {
      Tone.neutral: ToneColors(Color(0xFFE6EAF0), Color(0xFF364252)),
      // Teal, the colour of "360".
      Tone.brand: ToneColors(Color(0xFFDCF0EE), Color(0xFF0B5E5B)),
      Tone.success: ToneColors(Color(0xFFDDF3E5), Color(0xFF0B6B3A)),
      Tone.warning: ToneColors(Color(0xFFFFF0CF), Color(0xFF7A4800)),
      Tone.danger: ToneColors(Color(0xFFFCE6E9), Color(0xFFA8122E)),
      // Indigo, so information never reads as an action.
      Tone.info: ToneColors(Color(0xFFE4E6F7), Color(0xFF2E3A87)),
    },
  );

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF1A5A9C),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFD9E6F5),
    onPrimaryContainer: Color(0xFF0E2F55),
    secondary: Color(0xFF0D7672),
    onSecondary: Colors.white,
    // Material uses this for selected chips, tabs and segments: keep them
    // in the primary family rather than a second accent.
    secondaryContainer: Color(0xFFD9E6F5),
    onSecondaryContainer: Color(0xFF0E2F55),
    tertiary: Color(0xFF12315D),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFE1E7F0),
    onTertiaryContainer: Color(0xFF12315D),
    error: Color(0xFFB3261E),
    onError: Colors.white,
    surface: Colors.white,
    onSurface: Color(0xFF0F1B2D),
    onSurfaceVariant: Color(0xFF4A5667),
    outline: Color(0xFF7B8798),
    outlineVariant: Color(0xFFDCE2EA),
  );

  static ThemeData light() => _build(_lightScheme, _lightPalette);

  static const _darkPalette = AppPalette(
    page: Color(0xFF0F172A),
    line: Color(0xFF263247),
    muted: Color(0xFFA3AEC0),
    heroStart: Color(0xFF0B1324),
    heroMid: Color(0xFF12315D),
    heroEnd: Color(0xFF0B4B57),
    skeleton: Color(0xFF1E293B),
    bubbleStart: Color(0xFF8FB9EE),
    bubbleEnd: Color(0xFF74D3CA),
    snackbar: Color(0xFF233046),
    photoTint: Color(0xD90F172A),
    tones: {
      Tone.neutral: ToneColors(Color(0xFF1E293B), Color(0xFFD3DAE5)),
      Tone.brand: ToneColors(Color(0xFF103B3E), Color(0xFF82DDD3)),
      Tone.success: ToneColors(Color(0xFF11321F), Color(0xFF8EDCAF)),
      Tone.warning: ToneColors(Color(0xFF3A2A09), Color(0xFFFFD27A)),
      Tone.danger: ToneColors(Color(0xFF4D1813), Color(0xFFFFAD9E)),
      Tone.info: ToneColors(Color(0xFF1B2A4E), Color(0xFFAEC3FF)),
    },
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF8FB9EE),
    onPrimary: Color(0xFF0B2545),
    primaryContainer: Color(0xFF1D3B63),
    onPrimaryContainer: Color(0xFFDCE9FA),
    secondary: Color(0xFF6FD0C6),
    onSecondary: Color(0xFF00332F),
    secondaryContainer: Color(0xFF1D3B63),
    onSecondaryContainer: Color(0xFFDCE9FA),
    tertiary: Color(0xFFB8C8E6),
    onTertiary: Color(0xFF12315D),
    tertiaryContainer: Color(0xFF1E2C47),
    onTertiaryContainer: Color(0xFFDCE4F5),
    error: Color(0xFFFF9E8F),
    onError: Color(0xFF4D0B04),
    surface: Color(0xFF162033),
    onSurface: Color(0xFFE8EDF5),
    onSurfaceVariant: Color(0xFFA3AEC0),
    outline: Color(0xFF6E7B90),
    outlineVariant: Color(0xFF263247),
  );

  static ThemeData dark() => _build(_darkScheme, _darkPalette);

  static TextTheme _text(Color color) {
    TextStyle style(
      double size,
      FontWeight weight,
      double height, {
      bool title = false,
    }) => TextStyle(
      fontFamily: title ? titleFontFamily : fontFamily,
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
      displaySmall: style(32, FontWeight.w600, 1.15, title: true),
      headlineLarge: style(28, FontWeight.w600, 1.2, title: true),
      headlineMedium: style(24, FontWeight.w600, 1.25, title: true),
      headlineSmall: style(20, FontWeight.w600, 1.3, title: true),
      titleLarge: style(18, FontWeight.w600, 1.3, title: true),
      // Small titles sit among body text, so they stay in IBM Plex Sans.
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
        // Full strength: at 80% hints drop below 4.5:1 on the light page.
        hintStyle: text.bodyLarge!.copyWith(color: palette.muted),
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
