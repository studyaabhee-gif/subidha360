import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

const _key = 'install_id';

/// A random ID made once per app install, sent with sign-ins as X-Device-ID
/// so the team can spot one phone running many accounts. It says nothing
/// about the phone itself, and a reinstall or cleared browser makes a new one.
String installId(SharedPreferences prefs) {
  final saved = prefs.getString(_key);
  if (saved != null && saved.length >= 16) return saved;
  final random = Random.secure();
  final id = [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
  prefs.setString(_key, id);
  return id;
}
