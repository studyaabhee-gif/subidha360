import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subidha360/core/motion/motion.dart';
import 'package:subidha360/core/widgets/intro_gate.dart';

void main() {
  testWidgets('the intro survives the app rebuilding with a new language', (
    tester,
  ) async {
    Motion.enabled = true;
    Motion.loops = false;
    addTearDown(() => Motion.enabled = false);

    Widget app(String language) => IntroGate(
      child: MaterialApp(key: ValueKey(language), home: Text(language)),
    );
    await tester.pumpWidget(app('en'));
    expect(find.byType(IntroScreen), findsOneWidget);

    await tester.pumpWidget(app('ne'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(IntroScreen), findsOneWidget);

    // Even if the photo never loads, the app opens.
    await tester.pump(const Duration(seconds: 9));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(IntroScreen), findsNothing);
    expect(find.text('ne'), findsOneWidget);
  });
}
