import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../extensions/context_extensions.dart';
import '../extensions/layout_extensions.dart';
import '../motion/effects.dart';
import '../motion/motion.dart';
import '../theme/app_theme.dart';

/// Bundled photographs. Credits are in features/info/domain/photo_credits.dart.
abstract final class Photos {
  static const _base = 'assets/photos';
  static const hero = '$_base/hero_patan.jpg';

  /// Illustrations of Subidha360 providers in uniform, made for this site.
  /// They show the service, and must never stand for a named provider.
  static const homeVisit = '$_base/hero_home.jpg';
  static const team = '$_base/band_team.jpg';
  static const providerPhone = '$_base/auth_provider.jpg';
  static const providerTools = '$_base/provider_tools.jpg';
  static const himalaya = '$_base/band_himalaya.jpg';
  static const kathmandu = '$_base/city_kathmandu.jpg';
  static const lalitpur = '$_base/city_lalitpur.jpg';
  static const bhaktapur = '$_base/city_bhaktapur.jpg';
  static const pokhara = '$_base/city_pokhara.jpg';
  static const plumbing = '$_base/cat_plumbing.jpg';
  static const electrical = '$_base/cat_electrical.jpg';
  static const cleaning = '$_base/cat_cleaning.jpg';
  static const carpentry = '$_base/cat_carpentry.jpg';
  static const painting = '$_base/cat_painting.jpg';
  static const appliances = '$_base/cat_appliances.jpg';
  static const computer = '$_base/cat_computer.jpg';
  static const pest = '$_base/cat_pest.jpg';
}

/// A photo that fades in over a tinted placeholder, so slow connections show a
/// calm block of colour rather than a pop-in.
class AppPhoto extends StatelessWidget {
  const AppPhoto(
    this.asset, {
    this.alt,
    this.alignment = Alignment.center,
    this.cacheWidth,
    super.key,
  });

  final String asset;

  /// Read by screen readers. Leave null for purely decorative photos.
  final String? alt;
  final Alignment alignment;

  /// Decodes small thumbnails at a small size to save memory.
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      asset,
      fit: BoxFit.cover,
      alignment: alignment,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: cacheWidth,
      semanticLabel: alt,
      excludeFromSemantics: alt == null,
      frameBuilder: (context, child, frame, wasSynchronous) {
        if (wasSynchronous || Motion.reduced(context)) return child;
        if (frame == null) return const SizedBox.expand();
        // Arrives soft and blurred, then sharpens into focus.
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 1, end: 0),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          child: child,
          builder: (_, t, child) => Opacity(
            opacity: 1 - t * 0.7,
            child: ImageFiltered(
              enabled: t > 0.01,
              imageFilter: ImageFilter.blur(sigmaX: 14 * t, sigmaY: 14 * t),
              child: child,
            ),
          ),
        );
      },
      errorBuilder: (context, _, _) => const SizedBox.expand(),
    );
    return ColoredBox(color: context.palette.skeleton, child: image);
  }
}

/// Lifts a card slightly under a mouse. Touch screens simply never trigger it.
class HoverLift extends StatefulWidget {
  const HoverLift({required this.child, this.radius, super.key});

  final Widget child;
  final double? radius;

  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  var _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hovering ? -4 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(
            widget.radius ?? AppTheme.radiusLg,
          ),
        ),
        child: widget.child,
      ),
    );
  }
}

/// A photo at full colour with its title on a white strip.
class PhotoTile extends StatelessWidget {
  const PhotoTile({
    required this.photo,
    required this.title,
    this.subtitle,
    this.onTap,
    this.aspectRatio = 4 / 3,
    this.alignment = Alignment.center,
    this.icon,
    this.leading,
    this.oneLineTitle = false,
    super.key,
  });

  final String photo;
  final String title;

  final String? subtitle;
  final VoidCallback? onTap;
  final double aspectRatio;
  final Alignment alignment;
  final IconData? icon;

  /// Drawn before the title in place of [icon], such as a service glyph.
  final Widget? leading;

  /// Shrinks a long title to one line, so tiles in a grid keep equal photos.
  final bool oneLineTitle;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radiusLg);
    return HoverLift(
      child: Semantics(
        button: onTap != null,
        label: subtitle == null ? title : '$title, $subtitle',
        excludeSemantics: true,
        child: ClipRRect(
          borderRadius: radius,
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The label sits below the photo, not over it, so no sliver of
                // photo can show around the rounded corners.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: AppPhoto(
                        photo,
                        alignment: alignment,
                        cacheWidth: 800,
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.colors.surface,
                        border: Border(
                          top: BorderSide(color: context.palette.line),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTheme.gapMd,
                          vertical: AppTheme.gapSm,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (leading != null) ...[
                                  leading!,
                                  const SizedBox(width: 6),
                                ] else if (icon != null) ...[
                                  Icon(
                                    icon,
                                    size: 18,
                                    color: context.colors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Flexible(
                                  child: oneLineTitle
                                      ? FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            title,
                                            maxLines: 1,
                                            style: context.text.titleSmall,
                                          ),
                                        )
                                      : Text(
                                          title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: context.text.titleSmall,
                                        ),
                                ),
                              ],
                            ),
                            if (subtitle != null)
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall!.copyWith(
                                  color: context.palette.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                // A hairline frames the tile, in place of a shadow.
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(color: context.palette.line),
                    ),
                  ),
                ),
                if (onTap != null)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(onTap: onTap),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tall photo with its words set on the photo itself: a badge at the top
/// left and the title at the bottom left. Under a mouse the photo dims and [detail] and [action] open up
/// beneath the title.
class PosterTile extends StatefulWidget {
  const PosterTile({
    required this.photo,
    required this.title,
    required this.action,
    this.subtitle,
    this.detail,
    this.badge,
    this.onTap,
    this.aspectRatio = 0.8,
    this.alignment = Alignment.center,
    super.key,
  });

  final String photo;
  final String title;

  /// What a click does, such as "View services". Shown under a mouse.
  final String action;

  /// A short second line that always shows, such as a landmark.
  final String? subtitle;

  /// A sentence about the tile, shown under a mouse.
  final String? detail;

  /// Drawn in a white square at the top left, such as a service glyph.
  final Widget? badge;
  final VoidCallback? onTap;
  final double aspectRatio;
  final Alignment alignment;

  @override
  State<PosterTile> createState() => _PosterTileState();
}

class _PosterTileState extends State<PosterTile> {
  var _hovering = false;

  @override
  Widget build(BuildContext context) {
    const ink = Colors.white;
    final soft = ink.withValues(alpha: 0.84);
    final radius = BorderRadius.circular(AppTheme.radiusSm);
    final calm = Motion.reduced(context);
    final duration = calm ? Duration.zero : Motion.medium;

    // What opens under the title when a mouse is over the tile.
    final more = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.detail case final detail?) ...[
          const SizedBox(height: AppTheme.gapXs),
          Text(
            detail,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall!.copyWith(color: soft),
          ),
        ],
        const SizedBox(height: AppTheme.gapSm),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                widget.action,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelLarge!.copyWith(color: ink),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.arrow_forward_rounded, size: 18, color: ink),
          ],
        ),
      ],
    );

    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.text.titleLarge!.copyWith(color: ink),
        ),
        if (widget.subtitle case final subtitle?)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall!.copyWith(color: soft),
          ),
        // The title rises as the rest opens beneath it. With reduced motion
        // it simply appears: a zero-length size animation is not allowed.
        if (calm)
          _hovering ? more : const SizedBox.shrink()
        else
          AnimatedSize(
            duration: Motion.medium,
            curve: Motion.curve,
            alignment: Alignment.topLeft,
            child: AnimatedOpacity(
              opacity: _hovering ? 1 : 0,
              duration: Motion.medium,
              child: _hovering ? more : const SizedBox(width: double.infinity),
            ),
          ),
      ],
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: HoverLift(
        radius: AppTheme.radiusSm,
        child: Semantics(
          button: widget.onTap != null,
          label: widget.subtitle == null
              ? widget.title
              : '${widget.title}, ${widget.subtitle}',
          excludeSemantics: true,
          child: ClipRRect(
            borderRadius: radius,
            child: AspectRatio(
              aspectRatio: widget.aspectRatio,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppPhoto(
                    widget.photo,
                    alignment: widget.alignment,
                    cacheWidth: 800,
                  ),
                  // Darkens the foot of the photo, so the title reads on any
                  // picture.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.45, 1],
                        colors: [Color(0x00000000), Color(0xCC000000)],
                      ),
                    ),
                  ),
                  // Under a mouse the whole photo dims.
                  AnimatedOpacity(
                    opacity: _hovering ? 1 : 0,
                    duration: duration,
                    curve: Motion.curve,
                    child: const ColoredBox(color: Color(0x8C000000)),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppTheme.gapLg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.badge case final badge?)
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: ink,
                              borderRadius: BorderRadius.circular(
                                AppTheme.radiusSm,
                              ),
                            ),
                            child: badge,
                          ),
                        const Spacer(),
                        words,
                      ],
                    ),
                  ),
                  if (widget.onTap != null)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(onTap: widget.onTap),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded photo that identifies a job or service at a glance.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb(
    this.photo, {
    this.size = 56,
    this.alignment = Alignment.center,
    super.key,
  });

  final String photo;
  final double size;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: SizedBox.square(
        dimension: size,
        child: AppPhoto(photo, alignment: alignment, cacheWidth: 400),
      ),
    );
  }
}

/// A full-width page header: a photo at full colour with content on top. Put
/// any text inside a [PhotoPanel] so it stays readable on every photo.
class PhotoBanner extends StatelessWidget {
  const PhotoBanner({
    required this.photo,
    required this.child,
    this.alignment = Alignment.center,
    this.minHeight = 260,
    super.key,
  });

  final String photo;
  final Widget child;
  final Alignment alignment;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    // Grows with the window, so a very wide screen never crops the photo to
    // a thin strip that cuts off heads.
    final height = math.max(
      minHeight,
      math.min(context.screenWidth / 3.4, 600.0),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Stack(
        children: [
          // A very slow zoom keeps the header photo alive, and the photo
          // scrolls a little slower than the page, for depth.
          Positioned.fill(
            child: Parallax(
              depth: 0.18,
              child: KenBurns(child: AppPhoto(photo, alignment: alignment)),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Frosted glass for a card that sits on a photo: the photo shows softly
/// through it, blurred enough that text on the card stays readable.
class Glass extends StatelessWidget {
  const Glass({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radiusLg);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.colors.surface.withValues(alpha: 0.72),
            borderRadius: radius,
            // A hairline edge, so the card keeps its shape off the photo.
            border: Border.all(
              color: context.palette.line.withValues(alpha: 0.8),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// A frosted glass card for text that sits on a photo.
class PhotoPanel extends StatelessWidget {
  const PhotoPanel({
    required this.child,
    this.maxWidth = 620,
    this.alignment = Alignment.centerLeft,
    super.key,
  });

  final Widget child;
  final double maxWidth;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Glass(
          child: Padding(
            padding: EdgeInsets.all(
              context.isWide ? AppTheme.gapXxl : AppTheme.gapLg + 4,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
