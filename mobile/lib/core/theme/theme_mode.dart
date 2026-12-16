import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/tr.dart';
import '../providers/core_providers.dart';

const _key = 'theme_mode';

/// Light, dark, or following the phone, remembered on this device.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == saved,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> choose(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPreferencesProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

String _label(ThemeMode mode) => switch (mode) {
  ThemeMode.system => tr('Automatic'),
  ThemeMode.light => tr('Light'),
  ThemeMode.dark => tr('Dark'),
};

IconData _icon(ThemeMode mode) => switch (mode) {
  ThemeMode.system => Icons.brightness_auto_rounded,
  ThemeMode.light => Icons.light_mode_rounded,
  ThemeMode.dark => Icons.dark_mode_rounded,
};

/// Picks light, dark or automatic. [compact] shows one icon that flips
/// between light and dark, for tight headers.
class ThemeSwitch extends ConsumerWidget {
  const ThemeSwitch({this.compact = false, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final controller = ref.read(themeModeProvider.notifier);
    if (compact) {
      // Read the chosen mode, not Theme.of: the site header forces a light
      // theme on its white bar, which would always report light here.
      final dark = switch (mode) {
        ThemeMode.dark => true,
        ThemeMode.light => false,
        ThemeMode.system =>
          MediaQuery.platformBrightnessOf(context) == Brightness.dark,
      };
      return IconButton(
        tooltip: dark ? tr('Light') : tr('Dark'),
        onPressed: () =>
            controller.choose(dark ? ThemeMode.light : ThemeMode.dark),
        // The sun and moon turn as they swap.
        icon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          transitionBuilder: (child, animation) => RotationTransition(
            turns: Tween(begin: 0.6, end: 1.0).animate(animation),
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: Icon(
            dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            key: ValueKey(dark),
          ),
        ),
      );
    }
    return PopupMenuButton<ThemeMode>(
      initialValue: mode,
      onSelected: controller.choose,
      itemBuilder: (_) => [
        for (final m in ThemeMode.values)
          PopupMenuItem(
            value: m,
            child: Row(
              children: [
                Icon(_icon(m), size: 20),
                const SizedBox(width: 12),
                Text(_label(m)),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon(mode), size: 18),
            const SizedBox(width: 6),
            Text(_label(mode), style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
      ),
    );
  }
}
