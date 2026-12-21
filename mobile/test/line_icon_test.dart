import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subidha360/core/motion/motion.dart';
import 'package:subidha360/core/widgets/line_icon.dart';

import 'support/line_icons_all.dart';

void main() {
  test('every motion ends on the pose the icon rests in', () {
    for (final icon in allLineIcons) {
      for (final track in icon.tracks) {
        final item = icon.items[track.item];
        final rest = switch (track.prop) {
          0 => item.x,
          1 => item.y,
          2 => item.r,
          3 => item.sx,
          4 => item.sy,
          _ => item.trim![track.prop - 5],
        };
        var end = track.at(icon.frames.toDouble());
        // A whole number of turns looks the same as none.
        if (track.prop == 2) end = rest + (end - rest).remainder(2 * math.pi);
        expect(
          end,
          closeTo(rest, 1e-5),
          reason: '${icon.name}, item ${track.item}, property ${track.prop}',
        );
      }
    }
  });

  test('a key holds, eases or runs straight to the next', () {
    const track = LineTrack(0, 0, [
      ...[0, 0, 0, 0, 0, 1, 1],
      ...[10, 4, 1, 0, 0, 1, 1],
      ...[20, 8, 0, 0, 0, 1, 1],
    ]);
    expect(track.at(5), 0);
    expect(track.at(15), 6);
    expect(track.at(99), 8);
  });

  testWidgets('a tap plays the motion once and returns to rest', (
    tester,
  ) async {
    Motion.enabled = true;
    addTearDown(() => Motion.enabled = false);
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: AppIcon(LineIcons.bell))),
    );
    expect(tester.hasRunningAnimations, isFalse);

    await tester.tap(find.byType(AppIcon));
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('with animations off a tap plays nothing', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: AppIcon(LineIcons.bell))),
    );
    await tester.tap(find.byType(AppIcon));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
