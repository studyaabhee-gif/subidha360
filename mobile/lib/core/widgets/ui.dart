import 'package:flutter/material.dart';

import '../../core/l10n/tr.dart';
import '../extensions/context_extensions.dart';
import '../motion/motion.dart';
import '../theme/app_theme.dart';
import 'illustrations.dart';
import 'photo.dart';

/// The brand's colours, from the web app logo kit (16 December 2026).
abstract final class Brand {
  /// "Subidha" in the name, on light backgrounds.
  static const navy = Color(0xFF12315D);

  /// "360" in the name runs from teal to blue, like the mark.
  static const teal = Color(0xFF11938F);
  static const blue = Color(0xFF1C61A6);

  /// The same, lighter, for dark backgrounds.
  static const tealOnDark = Color(0xFF3CC8C0);
  static const blueOnDark = Color(0xFF5A9CEB);

  /// The name's typeface. Only the name uses it.
  static const nameFont = 'Poppins';
}

/// The app's mark: an S inside a circular arrow, for all-round service. The
/// light version is teal to navy, for light backgrounds; the dark version is
/// lighter and glows, for dark ones. The artwork is assets/brand/logo.png and
/// logo-dark.png, cut from the designer's logo-horizontal.png; the app icons
/// are made from logo.png by tool/make_icons_test.dart.
class BrandMark extends StatelessWidget {
  const BrandMark({this.size = 56, this.onDark, super.key});

  final double size;

  /// Whether the mark sits on a dark background. Defaults to the theme.
  final bool? onDark;

  static const light = 'assets/brand/logo.png';
  static const dark = 'assets/brand/logo-dark.png';

  @override
  Widget build(BuildContext context) {
    final isDark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'Subidha 360',
      image: true,
      child: Image.asset(
        isDark ? dark : light,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

/// "Subidha 360" as the logo kit writes it, in Poppins: "Subidha" in navy
/// (white on dark backgrounds) and "360" in a teal to blue gradient.
class Wordmark extends StatelessWidget {
  const Wordmark({this.style, this.onDark, super.key});

  final TextStyle? style;

  /// Whether the name sits on a dark background. Defaults to the theme.
  final bool? onDark;

  @override
  Widget build(BuildContext context) {
    final isDark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    final text = (style ?? context.text.titleLarge!).copyWith(
      fontFamily: Brand.nameFont,
      fontWeight: FontWeight.w500,
      letterSpacing: 0,
      color: isDark ? Colors.white : Brand.navy,
    );
    final gradient = LinearGradient(
      colors: isDark
          ? const [Brand.tealOnDark, Brand.blueOnDark]
          : const [Brand.teal, Brand.blue],
    );
    return Text.rich(
      TextSpan(
        style: text,
        children: [
          TextSpan(text: '${tr('Subidha')} '),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: gradient.createShader,
              child: Text('360', style: text),
            ),
          ),
        ],
      ),
      semanticsLabel: 'Subidha 360',
    );
  }
}

/// A scrolling form body. Unlike a ListView this keeps every field built, which
/// matters because a Form cannot validate a field that is scrolled off screen.
class FormScroll extends StatelessWidget {
  const FormScroll({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppTheme.gapLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppTheme.gapLg),
    this.selected = false,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  /// Marks the chosen card in a set of options.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radiusLg);
    final card = Material(
      color: selected
          ? Color.alphaBlend(
              context.colors.primary.withValues(alpha: 0.06),
              context.colors.surface,
            )
          : context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: selected
            ? BorderSide(color: context.colors.primary, width: 2)
            : BorderSide(color: context.palette.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
    // Tappable cards rise under a mouse and press in under a finger.
    return onTap == null
        ? card
        : HoverLift(child: PressScale(scale: 0.985, child: card));
  }
}

class Pill extends StatelessWidget {
  const Pill({required this.label, required this.tone, this.icon, super.key});

  final String label;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.palette.tone(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: colors.foreground),
            const SizedBox(width: AppTheme.gapXs),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium!.copyWith(
                color: colors.foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class IconTile extends StatelessWidget {
  const IconTile({
    required this.icon,
    this.tone = Tone.brand,
    this.size = 46,
    super.key,
  });

  final IconData icon;
  final Tone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.palette.tone(tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, color: colors.foreground, size: size * 0.5),
    );
  }
}

class InfoBanner extends StatelessWidget {
  const InfoBanner({
    required this.title,
    required this.message,
    this.tone = Tone.info,
    this.icon = Icons.info_outline_rounded,
    super.key,
  });

  final String title;
  final String message;
  final Tone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.palette.tone(tone);
    return Container(
      padding: const EdgeInsets.all(AppTheme.gapLg),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: colors.foreground),
          const SizedBox(width: AppTheme.gapMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.text.titleSmall!.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: context.text.bodySmall!.copyWith(
                    color: colors.foreground,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {this.trailing, super.key});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapMd),
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.text.titleMedium)),
          if (trailing != null)
            Text(
              trailing!,
              style: context.text.labelMedium!.copyWith(
                color: context.palette.muted,
              ),
            ),
        ],
      ),
    );
  }
}

/// A row of filters that scrolls sideways instead of wrapping onto more lines.
class FilterRow extends StatelessWidget {
  const FilterRow({
    required this.labels,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppTheme.gapSm),
        itemBuilder: (_, i) {
          final on = i == selected;
          return ChoiceChip(
            label: Text(labels[i]),
            selected: on,
            onSelected: (_) => onSelected(i),
            labelStyle: context.text.labelMedium!.copyWith(
              color: on ? context.colors.onPrimaryContainer : null,
            ),
            side: BorderSide(
              color: on ? context.colors.primary : context.palette.line,
            ),
            visualDensity: VisualDensity.compact,
          );
        },
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.scene,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  /// The drawing to show; picked from [icon] when not given.
  final Scene? scene;

  @override
  Widget build(BuildContext context) {
    return Reveal(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.gapXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Illustration(scene ?? sceneFor(icon)),
            const SizedBox(height: AppTheme.gapLg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.text.titleMedium,
            ),
            const SizedBox(height: AppTheme.gapXs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(
                color: context.palette.muted,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: AppTheme.gapLg),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({this.width, this.height = 14, super.key});

  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.palette.skeleton,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      ),
    );
  }
}

/// Placeholder cards, so loading keeps the shape of the page it will become.
class SkeletonCards extends StatelessWidget {
  const SkeletonCards({this.count = 3, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    // The shimmer slides across all the cards together, as one sheet of light.
    return Shimmer(
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppTheme.gapMd),
              child: AppCard(
                child: Row(
                  children: [
                    const SkeletonBox(width: 46, height: 46),
                    const SizedBox(width: AppTheme.gapMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          SkeletonBox(),
                          SizedBox(height: AppTheme.gapSm),
                          SkeletonBox(width: 120, height: 11),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A fixed area for a page's main action, always within thumb reach.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(top: BorderSide(color: context.palette.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.gapLg,
            AppTheme.gapMd,
            AppTheme.gapLg,
            AppTheme.gapMd,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: AppTheme.gapSm),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A button's label that turns into a small spinner while [busy], and a tick
/// when [done], so the button itself shows what is happening.
class BusyLabel extends StatelessWidget {
  const BusyLabel(
    this.label, {
    this.busy = false,
    this.done = false,
    super.key,
  });

  final String label;
  final bool busy;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = DefaultTextStyle.of(context).style.color;
    final Widget child;
    if (done) {
      child = Icon(
        Icons.check_rounded,
        key: const ValueKey('done'),
        color: color,
        semanticLabel: label,
      );
    } else if (busy) {
      child = Row(
        key: const ValueKey('busy'),
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: color),
          ),
          const SizedBox(width: AppTheme.gapSm),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      );
    } else {
      child = Text(label, key: const ValueKey('idle'));
    }
    return AnimatedSwitcher(
      duration: Motion.fast,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: 0.8, end: 1.0).animate(animation),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
