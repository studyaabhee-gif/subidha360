import 'package:flutter/material.dart';

import '../widgets/glass_sheet.dart';
import '../network/api_exception.dart';
import '../theme/app_theme.dart';
import '../widgets/sheets.dart';

extension ContextHelpers on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;

  /// A short message that slides up from the bottom, with an icon and colour
  /// for what it means. [action] adds a button, such as Open.
  void showMessage(
    String message, {
    Tone tone = Tone.success,
    SnackBarAction? action,
  }) {
    final (icon, accent) = switch (tone) {
      Tone.success => (Icons.check_circle_rounded, const Color(0xFF3DDC84)),
      Tone.danger => (Icons.error_rounded, const Color(0xFFFF6B7D)),
      Tone.warning => (Icons.warning_amber_rounded, const Color(0xFFFFC857)),
      _ => (Icons.info_rounded, const Color(0xFFAEC3FF)),
    };
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: palette.snackbar,
          action: action,
          content: Row(
            children: [
              Icon(icon, color: accent, size: 22),
              const SizedBox(width: AppTheme.gapMd),
              Expanded(
                child: Text(
                  message,
                  style: text.bodyMedium!.copyWith(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
  }

  void showError(Object error) =>
      showMessage(ApiException.from(error).message, tone: Tone.danger);

  /// Asks for required text, such as a cancellation reason. Null if dismissed.
  Future<String?> askForText({
    required String title,
    required String message,
    required String label,
    required String action,
    bool destructive = false,
    String initial = '',
  }) => showGlassSheet<String>(
    context: this,
    isScrollControlled: true,
    builder: (_) => TextSheet(
      title: title,
      message: message,
      label: label,
      action: action,
      destructive: destructive,
      initial: initial,
    ),
  );

  /// Asks before anything that moves money or can't be undone.
  Future<bool> confirm({
    required String title,
    required String message,
    required String action,
    bool destructive = false,
  }) async {
    final result = await showGlassSheet<bool>(
      context: this,
      builder: (_) => ConfirmSheet(
        title: title,
        message: message,
        action: action,
        destructive: destructive,
      ),
    );
    return result ?? false;
  }
}
