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
    required this.slab,
    required this.onSlab,
    required this.skeleton,
    required this.snackbar,
    required this.photoTint,
  });

  final Color page;
  final Color line;
  final Color muted;
  final Map<Tone, ToneColors> tones;

  /// One flat, dark block for the few things that must stand apart from the
  /// page: the wallet balance, a provider's earnings. Text on it is [onSlab].
  final Color slab;
  final Color onSlab;

  final Color skeleton;

  /// The floating message bar; text on it is white.
  final Color snackbar;

  /// Laid over a photo so white text on it stays readable.
  final Color photoTint;

  ToneColors tone(Tone tone) => tones[tone]!;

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

  /// Corners are only just rounded: enough to soften, not enough to decorate.
  static const radiusSm = 4.0;
  static const radiusMd = 6.0;
  static const radiusLg = 8.0;

  // Paper, ink and hairlines, with one accent: the teal of the logo. Flat
  // surfaces, no gradients and no shadows; a 1px line separates things.
  // Status colours keep their meaning and are the only other colour.
  static const _lightPalette = AppPalette(
    page: Color(0xFFF6F6F3),
    line: Color(0xFFE1E1DB),
    muted: Color(0xFF5A5E64),
    slab: Color(0xFF16181B),
    onSlab: Colors.white,
    skeleton: Color(0xFFEAEAE5),
    snackbar: Color(0xFF16181B),
    photoTint: Color(0xD916181B),
    tones: {
      Tone.neutral: ToneColors(Color(0xFFEDEDE8), Color(0xFF3A3D42)),
      Tone.brand: ToneColors(Color(0xFFDDEDEB), Color(0xFF07423F)),
      Tone.success: ToneColors(Color(0xFFE0F1E6), Color(0xFF0B6B3A)),
      Tone.warning: ToneColors(Color(0xFFFBEFD3), Color(0xFF7A4800)),
      Tone.danger: ToneColors(Color(0xFFFBE6E6), Color(0xFFA3172B)),
      // Slate, so information reads as a note and not as a second accent.
      Tone.info: ToneColors(Color(0xFFE8ECF1), Color(0xFF2F4560)),
    },
  );

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0B6B66),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFDDEDEB),
    onPrimaryContainer: Color(0xFF07423F),
    // One accent only: the secondary and tertiary slots repeat the primary,
    // so nothing Material draws introduces another colour.
    secondary: Color(0xFF0B6B66),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFDDEDEB),
    onSecondaryContainer: Color(0xFF07423F),
    tertiary: Color(0xFF0B6B66),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFEDEDE8),
    onTertiaryContainer: Color(0xFF16181B),
    error: Color(0xFFB3261E),
    onError: Colors.white,
    surface: Colors.white,
    onSurface: Color(0xFF16181B),
    onSurfaceVariant: Color(0xFF5A5E64),
    outline: Color(0xFF85898F),
    outlineVariant: Color(0xFFE1E1DB),
  );

  static ThemeData light() => _build(_lightScheme, _lightPalette);

  static const _darkPalette = AppPalette(
    page: Color(0xFF0F1011),
    line: Color(0xFF2B2D30),
    muted: Color(0xFFA4A8AE),
    slab: Color(0xFF222427),
    onSlab: Colors.white,
    skeleton: Color(0xFF222427),
    snackbar: Color(0xFF2B2D30),
    photoTint: Color(0xD90F1011),
    tones: {
      Tone.neutral: ToneColors(Color(0xFF232528), Color(0xFFD5D7DA)),
      Tone.brand: ToneColors(Color(0xFF12403D), Color(0xFFC9EEEA)),
      Tone.success: ToneColors(Color(0xFF11321F), Color(0xFF8EDCAF)),
      Tone.warning: ToneColors(Color(0xFF3A2A09), Color(0xFFFFD27A)),
      Tone.danger: ToneColors(Color(0xFF4D1813), Color(0xFFFFAD9E)),
      Tone.info: ToneColors(Color(0xFF1E2733), Color(0xFFB4C4D8)),
    },
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF5CC4BC),
    onPrimary: Color(0xFF04302D),
    primaryContainer: Color(0xFF12403D),
    onPrimaryContainer: Color(0xFFC9EEEA),
    secondary: Color(0xFF5CC4BC),
    onSecondary: Color(0xFF04302D),
    secondaryContainer: Color(0xFF12403D),
    onSecondaryContainer: Color(0xFFC9EEEA),
    tertiary: Color(0xFF5CC4BC),
    onTertiary: Color(0xFF04302D),
    tertiaryContainer: Color(0xFF232528),
    onTertiaryContainer: Color(0xFFECEDEE),
    error: Color(0xFFFF9E8F),
    onError: Color(0xFF4D0B04),
    surface: Color(0xFF17181A),
    onSurface: Color(0xFFECEDEE),
    onSurfaceVariant: Color(0xFFA4A8AE),
    outline: Color(0xFF6E7278),
    outlineVariant: Color(0xFF2B2D30),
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
    const buttonSize = Size(double.infinity, 48);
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
        shape: Border(bottom: BorderSide(color: palette.line)),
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
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: BorderSide(color: palette.line),
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium!.copyWith(color: palette.muted),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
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
      drawerTheme: DrawerThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          elevation: 0,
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
        focusedBorder: border(scheme.primary, 1.5),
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
        elevation: 0,
        modalElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(radiusLg),
          ),
          side: BorderSide(color: palette.line),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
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
