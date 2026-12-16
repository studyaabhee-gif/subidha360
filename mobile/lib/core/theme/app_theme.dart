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

  /// Titles and headings: Miranda Sans, calm and clearly set apart from the
  /// body text.
  static const titleFontFamily = 'MirandaSans';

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

  /// The main call-to-action colour, taken from marigold garlands.
  static const marigold = Color(0xFFFFB81C);
  static const onMarigold = Color(0xFF3A2400);

  // One gradient, folded at its indigo seam. Light mode ("Glacier") is the
  // right half, indigo to teal: an aqua-mist page, petrol-blue actions and a
  // glacier-teal accent. Dark mode ("Dusk") is the left half, plum to
  // indigo: a plum-ink night, lavender actions and an orchid accent. Marigold
  // is the one warm note both share. Status colours keep their meaning.
  static const _lightPalette = AppPalette(
    page: Color(0xFFE8F2F4),
    line: Color(0xFFD3E3E7),
    muted: Color(0xFF435861),
    heroStart: Color(0xFF173773),
    heroMid: Color(0xFF0D647F),
    heroEnd: Color(0xFF026F6B),
    skeleton: Color(0xFFDCE9EC),
    bubbleStart: Color(0xFF173773),
    bubbleEnd: Color(0xFF0F5A7C),
    snackbar: Color(0xFF10212B),
    photoTint: Color(0xD9173773),
    tones: {
      Tone.neutral: ToneColors(Color(0xFFE1EBED), Color(0xFF34454E)),
      Tone.brand: ToneColors(Color(0xFFD6ECF1), Color(0xFF0A4867)),
      Tone.success: ToneColors(Color(0xFFDDF3E5), Color(0xFF0B6B3A)),
      Tone.warning: ToneColors(Color(0xFFFFF0CF), Color(0xFF7A4800)),
      Tone.danger: ToneColors(Color(0xFFFCE6E9), Color(0xFFA8122E)),
      // Indigo, so information never reads as the brand teal.
      Tone.info: ToneColors(Color(0xFFE2E7F6), Color(0xFF22408C)),
    },
  );

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0E5A79),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFBCDDE6),
    onPrimaryContainer: Color(0xFF083A55),
    secondary: Color(0xFF03706C),
    onSecondary: Colors.white,
    // Material uses this for selected chips, tabs and segments: keep them
    // in the primary family rather than a second accent.
    secondaryContainer: Color(0xFFBCDDE6),
    onSecondaryContainer: Color(0xFF083A55),
    tertiary: Color(0xFF22408C),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFE2E7F6),
    onTertiaryContainer: Color(0xFF172E66),
    error: Color(0xFFB3261E),
    onError: Colors.white,
    surface: Colors.white,
    onSurface: Color(0xFF0D1A24),
    onSurfaceVariant: Color(0xFF435861),
    outline: Color(0xFF768A93),
    outlineVariant: Color(0xFFD3E3E7),
  );

  static ThemeData light() => _build(_lightScheme, _lightPalette);

  static const _darkPalette = AppPalette(
    page: Color(0xFF120E1D),
    line: Color(0xFF2F2944),
    muted: Color(0xFFADA8C8),
    heroStart: Color(0xFF7C285B),
    heroMid: Color(0xFF4B2F66),
    heroEnd: Color(0xFF173773),
    skeleton: Color(0xFF272137),
    bubbleStart: Color(0xFFC9BEF7),
    bubbleEnd: Color(0xFFEDB8DE),
    snackbar: Color(0xFF2C2540),
    photoTint: Color(0xD93A1F4E),
    tones: {
      Tone.neutral: ToneColors(Color(0xFF25202F), Color(0xFFD7D2E3)),
      Tone.brand: ToneColors(Color(0xFF3B2C5E), Color(0xFFDCD0FF)),
      Tone.success: ToneColors(Color(0xFF11321F), Color(0xFF8EDCAF)),
      Tone.warning: ToneColors(Color(0xFF3A2A09), Color(0xFFFFD27A)),
      // Coral rather than pink, so errors never read as the orchid accent.
      Tone.danger: ToneColors(Color(0xFF4D1813), Color(0xFFFFAD9E)),
      Tone.info: ToneColors(Color(0xFF1B2A4E), Color(0xFFAEC3FF)),
    },
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFC2B7F5),
    onPrimary: Color(0xFF251A4C),
    primaryContainer: Color(0xFF4E3C7E),
    onPrimaryContainer: Color(0xFFEEE8FF),
    secondary: Color(0xFFEBA6D6),
    onSecondary: Color(0xFF4A1239),
    secondaryContainer: Color(0xFF4E3C7E),
    onSecondaryContainer: Color(0xFFEEE8FF),
    tertiary: Color(0xFFA3B6F4),
    onTertiary: Color(0xFF10224F),
    tertiaryContainer: Color(0xFF1F2C59),
    onTertiaryContainer: Color(0xFFDCE4FF),
    error: Color(0xFFFF9E8F),
    onError: Color(0xFF4D0B04),
    surface: Color(0xFF1D1829),
    onSurface: Color(0xFFEFEBF5),
    onSurfaceVariant: Color(0xFFADA8C8),
    outline: Color(0xFF7A7392),
    outlineVariant: Color(0xFF2F2944),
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
      displaySmall: style(32, FontWeight.w700, 1.15, title: true),
      headlineLarge: style(28, FontWeight.w700, 1.2, title: true),
      headlineMedium: style(24, FontWeight.w700, 1.22, title: true),
      headlineSmall: style(20, FontWeight.w700, 1.25, title: true),
      titleLarge: style(18, FontWeight.w700, 1.3, title: true),
      titleMedium: style(15.5, FontWeight.w600, 1.35, title: true),
      titleSmall: style(14, FontWeight.w600, 1.35, title: true),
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
