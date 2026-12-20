// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_User _$UserFromJson(Map<String, dynamic> json) => _User(
  id: json['id'] as String,
  phoneNumber: json['phone_number'] as String,
  hasProviderProfile: json['has_provider_profile'] as bool,
  displayName: json['display_name'] as String? ?? '',
  isVerified: json['is_verified'] as bool? ?? false,
  isAdmin: json['is_admin'] as bool? ?? false,
  emergencyContact: json['emergency_contact'] == null
      ? null
      : EmergencyContact.fromJson(
          json['emergency_contact'] as Map<String, dynamic>,
        ),
  socialLogins:
      (json['social_logins'] as List<dynamic>?)
          ?.map((e) => SocialLogin.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <SocialLogin>[],
);

Map<String, dynamic> _$UserToJson(_User instance) => <String, dynamic>{
  'id': instance.id,
  'phone_number': instance.phoneNumber,
  'has_provider_profile': instance.hasProviderProfile,
  'display_name': instance.displayName,
  'is_verified': instance.isVerified,
  'is_admin': instance.isAdmin,
  'emergency_contact': instance.emergencyContact?.toJson(),
  'social_logins': instance.socialLogins.map((e) => e.toJson()).toList(),
};

_EmergencyContact _$EmergencyContactFromJson(Map<String, dynamic> json) =>
    _EmergencyContact(
      name: json['name'] as String,
      phone: json['phone'] as String,
    );

Map<String, dynamic> _$EmergencyContactToJson(_EmergencyContact instance) =>
    <String, dynamic>{'name': instance.name, 'phone': instance.phone};

_SocialLogin _$SocialLoginFromJson(Map<String, dynamic> json) => _SocialLogin(
  provider: json['provider'] as String,
  email: json['email'] as String? ?? '',
);

Map<String, dynamic> _$SocialLoginToJson(_SocialLogin instance) =>
    <String, dynamic>{'provider': instance.provider, 'email': instance.email};
