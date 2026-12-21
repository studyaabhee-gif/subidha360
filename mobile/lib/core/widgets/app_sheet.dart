import 'package:flutter/material.dart';

/// The app's bottom sheet: a plain, opaque surface with a hairline along its
/// top edge. Takes the same options as [showModalBottomSheet] that the app
/// uses.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  BoxConstraints? constraints,
  bool showDragHandle = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    constraints: constraints,
    showDragHandle: showDragHandle,
    clipBehavior: Clip.antiAlias,
    builder: builder,
  );
}
