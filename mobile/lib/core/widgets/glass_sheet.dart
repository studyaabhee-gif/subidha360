import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A bottom sheet of frosted glass: the page shows softly through it. Takes
/// the same options as [showModalBottomSheet] that the app uses.
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  BoxConstraints? constraints,
  bool showDragHandle = true,
}) {
  final surface = Theme.of(context).colorScheme.surface;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    constraints: constraints,
    // The handle is drawn inside the glass, so it frosts with the rest.
    showDragHandle: false,
    backgroundColor: surface.withValues(alpha: 0.84),
    clipBehavior: Clip.antiAlias,
    builder: (sheet) => BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showDragHandle)
            Center(
              child: Container(
                margin: const EdgeInsets.only(
                  top: AppTheme.gapMd,
                  bottom: AppTheme.gapSm,
                ),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(sheet).colorScheme.onSurfaceVariant
                      .withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          Flexible(child: builder(sheet)),
        ],
      ),
    ),
  );
}
