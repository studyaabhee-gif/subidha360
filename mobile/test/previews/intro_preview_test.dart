import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subidha360/core/motion/motion.dart';
import 'package:subidha360/core/theme/app_theme.dart';
import 'package:subidha360/core/widgets/intro_gate.dart';

import 'screens_preview_test.dart' show loadFonts;

/// The launch intro, part way and at the end of its animation.
/// Run with: $env:PREVIEW='1'; flutter test test/previews --update-goldens
void main() {
  final enabled = Platform.environment['PREVIEW'] == '1';
  setUpAll(loadFonts);

  for (final (name, at) in [('intro_start', 900), ('intro_end', 4000)]) {
    testWidgets(name, (tester) async {
      Motion.loops = false;
      tester.view.physicalSize = const Size(390, 844) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: const IntroScreen(),
        ),
      );
      await tester.runAsync(() async {
        for (final element in find.byType(Image).evaluate()) {
          await precacheImage((element.widget as Image).image, element);
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(Duration(milliseconds: at));
      await tester.pump();
      await expectLater(
        find.byType(IntroScreen),
        matchesGoldenFile('out/phone/$name.png'),
      );
    }, skip: !enabled);
  }
}
