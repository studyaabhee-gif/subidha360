import 'package:freezed_annotation/freezed_annotation.dart';

part 'user.freezed.dart';
part 'user.g.dart';

@freezed
abstract class User with _$User {
  const factory User({
    required String id,
    required String phoneNumber,
    required bool hasProviderProfile,
    @Default('') String displayName,
    @Default(false) bool isVerified,
    @Default(false) bool isAdmin,

    /// Texted if this person presses SOS during a job.
    EmergencyContact? emergencyContact,

    /// Google and Apple accounts that also sign in to this one.
    @Default(<SocialLogin>[]) List<SocialLogin> socialLogins,
  }) = _User;

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
}

@freezed
abstract class EmergencyContact with _$EmergencyContact {
  const factory EmergencyContact({
    required String name,
    required String phone,
  }) = _EmergencyContact;

  factory EmergencyContact.fromJson(Map<String, dynamic> json) =>
      _$EmergencyContactFromJson(json);
}

/// A Google or Apple account linked to the user.
@freezed
abstract class SocialLogin with _$SocialLogin {
  const factory SocialLogin({
    required String provider,
    @Default('') String email,
  }) = _SocialLogin;

  factory SocialLogin.fromJson(Map<String, dynamic> json) =>
      _$SocialLoginFromJson(json);
}
