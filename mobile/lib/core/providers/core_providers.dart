import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../network/auth_interceptor.dart';
import '../storage/install_id.dart';
import '../storage/token_storage.dart';

part 'core_providers.g.dart';

/// Overridden in main() once preferences have loaded.
@Riverpod(keepAlive: true)
SharedPreferences sharedPreferences(Ref ref) => throw UnimplementedError();

@Riverpod(keepAlive: true)
TokenStorage tokenStorage(Ref ref) => const SecureTokenStorage();

/// Fires when the server refuses to renew a session. A signal rather than a
/// direct call, because the auth controller itself depends on [dio].
@Riverpod(keepAlive: true)
ValueNotifier<int> sessionExpiredSignal(Ref ref) {
  final signal = ValueNotifier(0);
  ref.onDispose(signal.dispose);
  return signal;
}

/// How the app reaches the API. Also used by code that runs while the app is
/// closed, which has no providers.
BaseOptions apiOptions() => BaseOptions(
  baseUrl: AppConfig.apiBaseUrl,
  connectTimeout: const Duration(seconds: 15),
  receiveTimeout: const Duration(seconds: 20),
  contentType: Headers.jsonContentType,
);

@Riverpod(keepAlive: true)
Dio dio(Ref ref) {
  final signal = ref.watch(sessionExpiredSignalProvider);
  final device = _installHeader(ref);
  BaseOptions options() => apiOptions()..headers.addAll(device);
  return Dio(options())
    ..interceptors.add(
      AuthInterceptor(
        storage: ref.watch(tokenStorageProvider),
        plainDio: Dio(options()),
        onSessionExpired: () => signal.value++,
      ),
    );
}

/// The X-Device-ID header, or none where preferences are not set up, as in
/// some tests.
Map<String, String> _installHeader(Ref ref) {
  try {
    return {'X-Device-ID': installId(ref.watch(sharedPreferencesProvider))};
  } catch (_) {
    return const {};
  }
}
