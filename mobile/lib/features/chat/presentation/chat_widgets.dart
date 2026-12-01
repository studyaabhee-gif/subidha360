import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../home/presentation/dashboard_widgets.dart' show initials;

/// Soft colour pairs for avatars, so people are easy to tell apart at a
/// glance. Each name always gets the same pair.
const _avatarColors = [
  (Color(0xFF3B82F6), Color(0xFF1D4ED8)),
  (Color(0xFF14B8A6), Color(0xFF0F766E)),
  (Color(0xFF8B5CF6), Color(0xFF6D28D9)),
  (Color(0xFFF59E0B), Color(0xFFB45309)),
  (Color(0xFFEC4899), Color(0xFFBE185D)),
  (Color(0xFF10B981), Color(0xFF047857)),
  (Color(0xFF6366F1), Color(0xFF4338CA)),
];

/// A round avatar with the person's initials, and a green dot when they are
/// online.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({
    required this.name,
    this.size = 40,
    this.online = false,
    this.badge,
    super.key,
  });

  final String name;
  final double size;
  final bool online;

  /// A small icon in the corner, such as the job's category.
  final IconData? badge;

  @override
  Widget build(BuildContext context) {
    final hash = name.codeUnits.fold(0, (a, b) => (a * 31 + b) & 0x7fffffff);
    final (top, bottom) = _avatarColors[hash % _avatarColors.length];
    final ring = context.colors.surface;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [top, bottom],
              ),
            ),
            child: Text(
              initials(name),
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.36,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
          if (online)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * 0.3,
                height: size * 0.3,
                decoration: BoxDecoration(
                  color: const Color(0xFF22C55E),
                  shape: BoxShape.circle,
                  border: Border.all(color: ring, width: 2),
                ),
              ),
            )
          else if (badge != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: size * 0.42,
                height: size * 0.42,
                decoration: BoxDecoration(
                  color: ring,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.palette.line),
                ),
                child: Icon(
                  badge,
                  size: size * 0.24,
                  color: context.colors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
