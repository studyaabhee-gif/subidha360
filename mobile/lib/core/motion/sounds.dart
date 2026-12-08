import 'package:audioplayers/audioplayers.dart';

import 'motion.dart';

/// Short sounds for moments worth hearing, such as a new bid arriving.
abstract final class Sounds {
  static AudioPlayer? _player;

  /// A soft two-note chime. Silent in tests, and never throws: a browser that
  /// blocks sound before the first tap simply stays quiet.
  static Future<void> chime() async {
    if (!Motion.enabled) return;
    try {
      final player = _player ??= AudioPlayer()
        ..setReleaseMode(ReleaseMode.stop);
      await player.stop();
      await player.play(AssetSource('sounds/chime.wav'), volume: 0.6);
    } catch (_) {}
  }
}
