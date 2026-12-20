import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/token_storage.dart';
import '../domain/user.dart';
import '../../legal/legal_text.dart' show termsVersion;

part 'auth_repository.g.dart';

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) =>
    AuthRepository(ref.watch(dioProvider));

class AuthRepository {
  const AuthRepository(this._dio);

  final Dio _dio;

  Future<void> requestOtp(String phone) => apiCall(() async {
    await _dio.post<void>('/v1/auth/otp/request', data: {'phone': phone});
  });

  /// [linkToken], from a first Google or Apple sign-in, links that account
  /// to this phone number.
  Future<(User, Tokens)> verifyOtp(
    String phone,
    String code, {
    String? linkToken,
  }) => apiCall(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/v1/auth/otp/verify',
          // Logging in agrees to the terms shown on the login screen.
          data: {
            'phone': phone,
            'code': code,
            'terms_version': termsVersion,
            'link_token': ?linkToken,
          },
        );
        final body = response.data!;
        return (
          User.fromJson(body['user'] as Map<String, dynamic>),
          Tokens.fromJson(body['tokens'] as Map<String, dynamic>),
        );
      });

  /// Which of Google and Apple sign-in the server accepts.
  Future<SocialConfig> socialConfig() => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>('/v1/auth/social');
    return SocialConfig.fromJson(response.data!);
  });

  /// Signs in with a Google or Apple ID token.
  Future<SocialOutcome> socialSignIn(String provider, String idToken) =>
      apiCall(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/v1/auth/social',
          data: {'provider': provider, 'id_token': idToken},
        );
        final body = response.data!;
        final user = body['user'];
        return SocialOutcome(
          user: user == null
              ? null
              : User.fromJson(user as Map<String, dynamic>),
          tokens: body['tokens'] == null
              ? null
              : Tokens.fromJson(body['tokens'] as Map<String, dynamic>),
          linkToken: body['link_token'] as String? ?? '',
          email: body['email'] as String? ?? '',
        );
      });

  Future<void> unlinkSocial(String provider) => apiCall(() async {
    await _dio.delete<void>('/v1/me/social/$provider');
  });

  Future<User> me() => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>('/v1/me');
    return User.fromJson(response.data!);
  });

  Future<void> logout(String refreshToken) => apiCall(() async {
    await _dio.post<void>(
      '/v1/auth/logout',
      data: {'refresh_token': refreshToken},
    );
  });

  /// Saves who to text if this person presses SOS.
  Future<EmergencyContact> setEmergencyContact(String name, String phone) =>
      apiCall(() async {
        final response = await _dio.put<Map<String, dynamic>>(
          '/v1/me/emergency-contact',
          data: {'name': name, 'phone': phone},
        );
        return EmergencyContact.fromJson(response.data!);
      });

  Future<void> removeEmergencyContact() => apiCall(() async {
    await _dio.delete<void>('/v1/me/emergency-contact');
  });

  Future<User> updateName(String name) => apiCall(() async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/v1/me',
      data: {'display_name': name},
    );
    return User.fromJson(response.data!);
  });

  /// [radiusMeters] around a fixed point, per the spec's static matching.
  Future<User> saveProviderProfile({
    required List<int> categoryIds,
    required double lat,
    required double lng,
    required double radiusMeters,
    String bio = '',
    int yearsExperience = 0,
  }) => apiCall(() async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/v1/me/provider-profile',
      data: {
        'category_ids': categoryIds,
        'bio': bio,
        'years_experience': yearsExperience,
        'radius': {'lat': lat, 'lng': lng, 'meters': radiusMeters},
      },
    );
    return User.fromJson(response.data!);
  });
}

class SocialConfig {
  const SocialConfig({
    this.google = false,
    this.apple = false,
    this.googleClientId = '',
  });

  factory SocialConfig.fromJson(Map<String, dynamic> j) => SocialConfig(
    google: j['google'] == true,
    apple: j['apple'] == true,
    googleClientId: j['google_client_id'] as String? ?? '',
  );

  final bool google;
  final bool apple;

  /// The web client ID, which the apps ask Google for an ID token with.
  final String googleClientId;
}

/// A signed-in user, or, the first time, a link token to confirm with a
/// phone code.
class SocialOutcome {
  const SocialOutcome({
    this.user,
    this.tokens,
    this.linkToken = '',
    this.email = '',
  });

  final User? user;
  final Tokens? tokens;
  final String linkToken;
  final String email;
}

/// Which of Google and Apple sign-in to offer. Offers neither when the
/// server cannot be asked.
final socialConfigProvider = FutureProvider<SocialConfig>((ref) async {
  try {
    return await ref.watch(authRepositoryProvider).socialConfig();
  } on Object {
    return const SocialConfig();
  }
});
