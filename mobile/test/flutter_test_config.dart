import 'dart:async';

import 'package:subidha360/core/motion/motion.dart';

/// Runs before every test file. Endless animations stay off, because a test
/// that waits for the screen to settle would otherwise wait forever.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Motion.loops = false;
  Motion.enabled = false;
  await testMain();
}
