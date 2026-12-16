import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/providers/core_providers.dart';
import 'features/chat/ringing.dart';
import 'features/notifications/push.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Clean web addresses (/services) rather than the default /#/services.
  usePathUrlStrategy();
  final (preferences, push) = await (
    SharedPreferences.getInstance(),
    startPush(),
  ).wait;
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        if (push != null) pushClientProvider.overrideWithValue(push),
        if (push != null && defaultTargetPlatform == TargetPlatform.android)
          nativeRingerProvider.overrideWithValue(CallkitRinger()),
      ],
      child: const App(),
    ),
  );
}
