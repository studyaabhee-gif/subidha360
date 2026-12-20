// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'chat_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ChatAttachment {

 String get id; String get type; int get bytes; int get durationMs;
/// Create a copy of ChatAttachment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatAttachmentCopyWith<ChatAttachment> get copyWith => _$ChatAttachmentCopyWithImpl<ChatAttachment>(this as ChatAttachment, _$identity);

  /// Serializes this ChatAttachment to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChatAttachment;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatAttachment&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.bytes, _this.bytes) || other.bytes == _this.bytes)&&(identical(other.durationMs, _this.durationMs) || other.durationMs == _this.durationMs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChatAttachment;
  return Object.hash(runtimeType,_this.id,_this.type,_this.bytes,_this.durationMs);
}

@override
String toString() {
  final _this = this as ChatAttachment;
  return 'ChatAttachment(id: ${_this.id}, type: ${_this.type}, bytes: ${_this.bytes}, durationMs: ${_this.durationMs})';
}


}

/// @nodoc
abstract mixin class $ChatAttachmentCopyWith<$Res>  {
  factory $ChatAttachmentCopyWith(ChatAttachment value, $Res Function(ChatAttachment) _then) = _$ChatAttachmentCopyWithImpl;
@useResult
$Res call({
 String id, String type, int bytes, int durationMs
});




}
/// @nodoc
class _$ChatAttachmentCopyWithImpl<$Res>
    implements $ChatAttachmentCopyWith<$Res> {
  _$ChatAttachmentCopyWithImpl(this._self, this._then);

  final ChatAttachment _self;
  final $Res Function(ChatAttachment) _then;

/// Create a copy of ChatAttachment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? type = null,Object? bytes = null,Object? durationMs = null,}) {
  return _then(ChatAttachment(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,bytes: null == bytes ? _self.bytes : bytes // ignore: cast_nullable_to_non_nullable
as int,durationMs: null == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatAttachment].
extension ChatAttachmentPatterns on ChatAttachment {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatAttachment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatAttachment() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatAttachment value)  $default,){
final _that = this;
switch (_that) {
case _ChatAttachment():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatAttachment value)?  $default,){
final _that = this;
switch (_that) {
case _ChatAttachment() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String type,  int bytes,  int durationMs)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatAttachment() when $default != null:
return $default(_that.id,_that.type,_that.bytes,_that.durationMs);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String type,  int bytes,  int durationMs)  $default,) {final _that = this;
switch (_that) {
case _ChatAttachment():
return $default(_that.id,_that.type,_that.bytes,_that.durationMs);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String type,  int bytes,  int durationMs)?  $default,) {final _that = this;
switch (_that) {
case _ChatAttachment() when $default != null:
return $default(_that.id,_that.type,_that.bytes,_that.durationMs);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatAttachment implements ChatAttachment {
  const _ChatAttachment({required this.id, required this.type, this.bytes = 0, this.durationMs = 0});
  factory _ChatAttachment.fromJson(Map<String, dynamic> json) => _$ChatAttachmentFromJson(json);

@override final  String id;
@override final  String type;
@override@JsonKey() final  int bytes;
@override@JsonKey() final  int durationMs;

/// Create a copy of ChatAttachment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatAttachmentCopyWith<_ChatAttachment> get copyWith => __$ChatAttachmentCopyWithImpl<_ChatAttachment>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatAttachmentToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatAttachment&&(identical(other.id, id) || other.id == id)&&(identical(other.type, type) || other.type == type)&&(identical(other.bytes, bytes) || other.bytes == bytes)&&(identical(other.durationMs, durationMs) || other.durationMs == durationMs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,type,bytes,durationMs);
}

@override
String toString() {
    return 'ChatAttachment(id: $id, type: $type, bytes: $bytes, durationMs: $durationMs)';
}


}

/// @nodoc
abstract mixin class _$ChatAttachmentCopyWith<$Res> implements $ChatAttachmentCopyWith<$Res> {
  factory _$ChatAttachmentCopyWith(_ChatAttachment value, $Res Function(_ChatAttachment) _then) = __$ChatAttachmentCopyWithImpl;
@override @useResult
$Res call({
 String id, String type, int bytes, int durationMs
});




}
/// @nodoc
class __$ChatAttachmentCopyWithImpl<$Res>
    implements _$ChatAttachmentCopyWith<$Res> {
  __$ChatAttachmentCopyWithImpl(this._self, this._then);

  final _ChatAttachment _self;
  final $Res Function(_ChatAttachment) _then;

/// Create a copy of ChatAttachment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? type = null,Object? bytes = null,Object? durationMs = null,}) {
  return _then(_ChatAttachment(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,bytes: null == bytes ? _self.bytes : bytes // ignore: cast_nullable_to_non_nullable
as int,durationMs: null == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$ChatPoint {

 double get lat; double get lng;
/// Create a copy of ChatPoint
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatPointCopyWith<ChatPoint> get copyWith => _$ChatPointCopyWithImpl<ChatPoint>(this as ChatPoint, _$identity);

  /// Serializes this ChatPoint to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChatPoint;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatPoint&&(identical(other.lat, _this.lat) || other.lat == _this.lat)&&(identical(other.lng, _this.lng) || other.lng == _this.lng));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChatPoint;
  return Object.hash(runtimeType,_this.lat,_this.lng);
}

@override
String toString() {
  final _this = this as ChatPoint;
  return 'ChatPoint(lat: ${_this.lat}, lng: ${_this.lng})';
}


}

/// @nodoc
abstract mixin class $ChatPointCopyWith<$Res>  {
  factory $ChatPointCopyWith(ChatPoint value, $Res Function(ChatPoint) _then) = _$ChatPointCopyWithImpl;
@useResult
$Res call({
 double lat, double lng
});




}
/// @nodoc
class _$ChatPointCopyWithImpl<$Res>
    implements $ChatPointCopyWith<$Res> {
  _$ChatPointCopyWithImpl(this._self, this._then);

  final ChatPoint _self;
  final $Res Function(ChatPoint) _then;

/// Create a copy of ChatPoint
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? lat = null,Object? lng = null,}) {
  return _then(ChatPoint(
lat: null == lat ? _self.lat : lat // ignore: cast_nullable_to_non_nullable
as double,lng: null == lng ? _self.lng : lng // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatPoint].
extension ChatPointPatterns on ChatPoint {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatPoint value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatPoint() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatPoint value)  $default,){
final _that = this;
switch (_that) {
case _ChatPoint():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatPoint value)?  $default,){
final _that = this;
switch (_that) {
case _ChatPoint() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( double lat,  double lng)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatPoint() when $default != null:
return $default(_that.lat,_that.lng);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( double lat,  double lng)  $default,) {final _that = this;
switch (_that) {
case _ChatPoint():
return $default(_that.lat,_that.lng);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( double lat,  double lng)?  $default,) {final _that = this;
switch (_that) {
case _ChatPoint() when $default != null:
return $default(_that.lat,_that.lng);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatPoint implements ChatPoint {
  const _ChatPoint({required this.lat, required this.lng});
  factory _ChatPoint.fromJson(Map<String, dynamic> json) => _$ChatPointFromJson(json);

@override final  double lat;
@override final  double lng;

/// Create a copy of ChatPoint
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatPointCopyWith<_ChatPoint> get copyWith => __$ChatPointCopyWithImpl<_ChatPoint>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatPointToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatPoint&&(identical(other.lat, lat) || other.lat == lat)&&(identical(other.lng, lng) || other.lng == lng));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,lat,lng);
}

@override
String toString() {
    return 'ChatPoint(lat: $lat, lng: $lng)';
}


}

/// @nodoc
abstract mixin class _$ChatPointCopyWith<$Res> implements $ChatPointCopyWith<$Res> {
  factory _$ChatPointCopyWith(_ChatPoint value, $Res Function(_ChatPoint) _then) = __$ChatPointCopyWithImpl;
@override @useResult
$Res call({
 double lat, double lng
});




}
/// @nodoc
class __$ChatPointCopyWithImpl<$Res>
    implements _$ChatPointCopyWith<$Res> {
  __$ChatPointCopyWithImpl(this._self, this._then);

  final _ChatPoint _self;
  final $Res Function(_ChatPoint) _then;

/// Create a copy of ChatPoint
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? lat = null,Object? lng = null,}) {
  return _then(_ChatPoint(
lat: null == lat ? _self.lat : lat // ignore: cast_nullable_to_non_nullable
as double,lng: null == lng ? _self.lng : lng // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}


/// @nodoc
mixin _$ChatCall {

 int get durationS; String get outcome;/// A call that started as a video call.
 bool get video;
/// Create a copy of ChatCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatCallCopyWith<ChatCall> get copyWith => _$ChatCallCopyWithImpl<ChatCall>(this as ChatCall, _$identity);

  /// Serializes this ChatCall to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChatCall;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatCall&&(identical(other.durationS, _this.durationS) || other.durationS == _this.durationS)&&(identical(other.outcome, _this.outcome) || other.outcome == _this.outcome)&&(identical(other.video, _this.video) || other.video == _this.video));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChatCall;
  return Object.hash(runtimeType,_this.durationS,_this.outcome,_this.video);
}

@override
String toString() {
  final _this = this as ChatCall;
  return 'ChatCall(durationS: ${_this.durationS}, outcome: ${_this.outcome}, video: ${_this.video})';
}


}

/// @nodoc
abstract mixin class $ChatCallCopyWith<$Res>  {
  factory $ChatCallCopyWith(ChatCall value, $Res Function(ChatCall) _then) = _$ChatCallCopyWithImpl;
@useResult
$Res call({
 int durationS, String outcome, bool video
});




}
/// @nodoc
class _$ChatCallCopyWithImpl<$Res>
    implements $ChatCallCopyWith<$Res> {
  _$ChatCallCopyWithImpl(this._self, this._then);

  final ChatCall _self;
  final $Res Function(ChatCall) _then;

/// Create a copy of ChatCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? durationS = null,Object? outcome = null,Object? video = null,}) {
  return _then(ChatCall(
durationS: null == durationS ? _self.durationS : durationS // ignore: cast_nullable_to_non_nullable
as int,outcome: null == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as String,video: null == video ? _self.video : video // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatCall].
extension ChatCallPatterns on ChatCall {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatCall value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatCall() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatCall value)  $default,){
final _that = this;
switch (_that) {
case _ChatCall():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatCall value)?  $default,){
final _that = this;
switch (_that) {
case _ChatCall() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int durationS,  String outcome,  bool video)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatCall() when $default != null:
return $default(_that.durationS,_that.outcome,_that.video);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int durationS,  String outcome,  bool video)  $default,) {final _that = this;
switch (_that) {
case _ChatCall():
return $default(_that.durationS,_that.outcome,_that.video);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int durationS,  String outcome,  bool video)?  $default,) {final _that = this;
switch (_that) {
case _ChatCall() when $default != null:
return $default(_that.durationS,_that.outcome,_that.video);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatCall extends ChatCall {
  const _ChatCall({this.durationS = 0, this.outcome = 'answered', this.video = false}): super._();
  factory _ChatCall.fromJson(Map<String, dynamic> json) => _$ChatCallFromJson(json);

@override@JsonKey() final  int durationS;
@override@JsonKey() final  String outcome;
/// A call that started as a video call.
@override@JsonKey() final  bool video;

/// Create a copy of ChatCall
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatCallCopyWith<_ChatCall> get copyWith => __$ChatCallCopyWithImpl<_ChatCall>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatCallToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatCall&&(identical(other.durationS, durationS) || other.durationS == durationS)&&(identical(other.outcome, outcome) || other.outcome == outcome)&&(identical(other.video, video) || other.video == video));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,durationS,outcome,video);
}

@override
String toString() {
    return 'ChatCall(durationS: $durationS, outcome: $outcome, video: $video)';
}


}

/// @nodoc
abstract mixin class _$ChatCallCopyWith<$Res> implements $ChatCallCopyWith<$Res> {
  factory _$ChatCallCopyWith(_ChatCall value, $Res Function(_ChatCall) _then) = __$ChatCallCopyWithImpl;
@override @useResult
$Res call({
 int durationS, String outcome, bool video
});




}
/// @nodoc
class __$ChatCallCopyWithImpl<$Res>
    implements _$ChatCallCopyWith<$Res> {
  __$ChatCallCopyWithImpl(this._self, this._then);

  final _ChatCall _self;
  final $Res Function(_ChatCall) _then;

/// Create a copy of ChatCall
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? durationS = null,Object? outcome = null,Object? video = null,}) {
  return _then(_ChatCall(
durationS: null == durationS ? _self.durationS : durationS // ignore: cast_nullable_to_non_nullable
as int,outcome: null == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as String,video: null == video ? _self.video : video // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$ChatQuote {

 String get id; String get senderId; String get kind; String get text; bool get deleted;
/// Create a copy of ChatQuote
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatQuoteCopyWith<ChatQuote> get copyWith => _$ChatQuoteCopyWithImpl<ChatQuote>(this as ChatQuote, _$identity);

  /// Serializes this ChatQuote to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChatQuote;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatQuote&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.senderId, _this.senderId) || other.senderId == _this.senderId)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.deleted, _this.deleted) || other.deleted == _this.deleted));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChatQuote;
  return Object.hash(runtimeType,_this.id,_this.senderId,_this.kind,_this.text,_this.deleted);
}

@override
String toString() {
  final _this = this as ChatQuote;
  return 'ChatQuote(id: ${_this.id}, senderId: ${_this.senderId}, kind: ${_this.kind}, text: ${_this.text}, deleted: ${_this.deleted})';
}


}

/// @nodoc
abstract mixin class $ChatQuoteCopyWith<$Res>  {
  factory $ChatQuoteCopyWith(ChatQuote value, $Res Function(ChatQuote) _then) = _$ChatQuoteCopyWithImpl;
@useResult
$Res call({
 String id, String senderId, String kind, String text, bool deleted
});




}
/// @nodoc
class _$ChatQuoteCopyWithImpl<$Res>
    implements $ChatQuoteCopyWith<$Res> {
  _$ChatQuoteCopyWithImpl(this._self, this._then);

  final ChatQuote _self;
  final $Res Function(ChatQuote) _then;

/// Create a copy of ChatQuote
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? senderId = null,Object? kind = null,Object? text = null,Object? deleted = null,}) {
  return _then(ChatQuote(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,deleted: null == deleted ? _self.deleted : deleted // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatQuote].
extension ChatQuotePatterns on ChatQuote {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatQuote value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatQuote() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatQuote value)  $default,){
final _that = this;
switch (_that) {
case _ChatQuote():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatQuote value)?  $default,){
final _that = this;
switch (_that) {
case _ChatQuote() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String senderId,  String kind,  String text,  bool deleted)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatQuote() when $default != null:
return $default(_that.id,_that.senderId,_that.kind,_that.text,_that.deleted);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String senderId,  String kind,  String text,  bool deleted)  $default,) {final _that = this;
switch (_that) {
case _ChatQuote():
return $default(_that.id,_that.senderId,_that.kind,_that.text,_that.deleted);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String senderId,  String kind,  String text,  bool deleted)?  $default,) {final _that = this;
switch (_that) {
case _ChatQuote() when $default != null:
return $default(_that.id,_that.senderId,_that.kind,_that.text,_that.deleted);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatQuote implements ChatQuote {
  const _ChatQuote({required this.id, this.senderId = '', this.kind = MessageKind.text, this.text = '', this.deleted = false});
  factory _ChatQuote.fromJson(Map<String, dynamic> json) => _$ChatQuoteFromJson(json);

@override final  String id;
@override@JsonKey() final  String senderId;
@override@JsonKey() final  String kind;
@override@JsonKey() final  String text;
@override@JsonKey() final  bool deleted;

/// Create a copy of ChatQuote
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatQuoteCopyWith<_ChatQuote> get copyWith => __$ChatQuoteCopyWithImpl<_ChatQuote>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatQuoteToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatQuote&&(identical(other.id, id) || other.id == id)&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.text, text) || other.text == text)&&(identical(other.deleted, deleted) || other.deleted == deleted));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,senderId,kind,text,deleted);
}

@override
String toString() {
    return 'ChatQuote(id: $id, senderId: $senderId, kind: $kind, text: $text, deleted: $deleted)';
}


}

/// @nodoc
abstract mixin class _$ChatQuoteCopyWith<$Res> implements $ChatQuoteCopyWith<$Res> {
  factory _$ChatQuoteCopyWith(_ChatQuote value, $Res Function(_ChatQuote) _then) = __$ChatQuoteCopyWithImpl;
@override @useResult
$Res call({
 String id, String senderId, String kind, String text, bool deleted
});




}
/// @nodoc
class __$ChatQuoteCopyWithImpl<$Res>
    implements _$ChatQuoteCopyWith<$Res> {
  __$ChatQuoteCopyWithImpl(this._self, this._then);

  final _ChatQuote _self;
  final $Res Function(_ChatQuote) _then;

/// Create a copy of ChatQuote
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? senderId = null,Object? kind = null,Object? text = null,Object? deleted = null,}) {
  return _then(_ChatQuote(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,deleted: null == deleted ? _self.deleted : deleted // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$ChatMessage {

 String get id; String get convId; String get jobId; String get senderId; String get kind; String get body; bool get masked; ChatAttachment? get attachment; ChatPoint? get location;@JsonKey(name: 'call') ChatCall? get callInfo;/// The message this one answers.
 ChatQuote? get replyTo;/// Each person's reaction, by user ID.
 Map<String, String> get reactions; String? get clientId; DateTime? get editedAt; DateTime? get deletedAt; DateTime get createdAt;@JsonKey(includeFromJson: false, includeToJson: false) SendState get state;@JsonKey(includeFromJson: false, includeToJson: false) List<int>? get localBytes;
/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatMessageCopyWith<ChatMessage> get copyWith => _$ChatMessageCopyWithImpl<ChatMessage>(this as ChatMessage, _$identity);

  /// Serializes this ChatMessage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChatMessage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatMessage&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.convId, _this.convId) || other.convId == _this.convId)&&(identical(other.jobId, _this.jobId) || other.jobId == _this.jobId)&&(identical(other.senderId, _this.senderId) || other.senderId == _this.senderId)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.body, _this.body) || other.body == _this.body)&&(identical(other.masked, _this.masked) || other.masked == _this.masked)&&(identical(other.attachment, _this.attachment) || other.attachment == _this.attachment)&&(identical(other.location, _this.location) || other.location == _this.location)&&(identical(other.callInfo, _this.callInfo) || other.callInfo == _this.callInfo)&&(identical(other.replyTo, _this.replyTo) || other.replyTo == _this.replyTo)&&const DeepCollectionEquality().equals(other.reactions, _this.reactions)&&(identical(other.clientId, _this.clientId) || other.clientId == _this.clientId)&&(identical(other.editedAt, _this.editedAt) || other.editedAt == _this.editedAt)&&(identical(other.deletedAt, _this.deletedAt) || other.deletedAt == _this.deletedAt)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.state, _this.state) || other.state == _this.state)&&const DeepCollectionEquality().equals(other.localBytes, _this.localBytes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChatMessage;
  return Object.hash(runtimeType,_this.id,_this.convId,_this.jobId,_this.senderId,_this.kind,_this.body,_this.masked,_this.attachment,_this.location,_this.callInfo,_this.replyTo,const DeepCollectionEquality().hash(_this.reactions),_this.clientId,_this.editedAt,_this.deletedAt,_this.createdAt,_this.state,const DeepCollectionEquality().hash(_this.localBytes));
}

@override
String toString() {
  final _this = this as ChatMessage;
  return 'ChatMessage(id: ${_this.id}, convId: ${_this.convId}, jobId: ${_this.jobId}, senderId: ${_this.senderId}, kind: ${_this.kind}, body: ${_this.body}, masked: ${_this.masked}, attachment: ${_this.attachment}, location: ${_this.location}, callInfo: ${_this.callInfo}, replyTo: ${_this.replyTo}, reactions: ${_this.reactions}, clientId: ${_this.clientId}, editedAt: ${_this.editedAt}, deletedAt: ${_this.deletedAt}, createdAt: ${_this.createdAt}, state: ${_this.state}, localBytes: ${_this.localBytes})';
}


}

/// @nodoc
abstract mixin class $ChatMessageCopyWith<$Res>  {
  factory $ChatMessageCopyWith(ChatMessage value, $Res Function(ChatMessage) _then) = _$ChatMessageCopyWithImpl;
@useResult
$Res call({
 String id, String convId, String jobId, String senderId, String kind, String body, bool masked, ChatAttachment? attachment, ChatPoint? location,@JsonKey(name: 'call') ChatCall? callInfo, ChatQuote? replyTo, Map<String, String> reactions, String? clientId, DateTime? editedAt, DateTime? deletedAt, DateTime createdAt,@JsonKey(includeFromJson: false, includeToJson: false) SendState state,@JsonKey(includeFromJson: false, includeToJson: false) List<int>? localBytes
});


$ChatAttachmentCopyWith<$Res>? get attachment;$ChatPointCopyWith<$Res>? get location;$ChatCallCopyWith<$Res>? get callInfo;$ChatQuoteCopyWith<$Res>? get replyTo;

}
/// @nodoc
class _$ChatMessageCopyWithImpl<$Res>
    implements $ChatMessageCopyWith<$Res> {
  _$ChatMessageCopyWithImpl(this._self, this._then);

  final ChatMessage _self;
  final $Res Function(ChatMessage) _then;

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? convId = null,Object? jobId = null,Object? senderId = null,Object? kind = null,Object? body = null,Object? masked = null,Object? attachment = freezed,Object? location = freezed,Object? callInfo = freezed,Object? replyTo = freezed,Object? reactions = null,Object? clientId = freezed,Object? editedAt = freezed,Object? deletedAt = freezed,Object? createdAt = null,Object? state = null,Object? localBytes = freezed,}) {
  return _then(ChatMessage(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,convId: null == convId ? _self.convId : convId // ignore: cast_nullable_to_non_nullable
as String,jobId: null == jobId ? _self.jobId : jobId // ignore: cast_nullable_to_non_nullable
as String,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,masked: null == masked ? _self.masked : masked // ignore: cast_nullable_to_non_nullable
as bool,attachment: freezed == attachment ? _self.attachment : attachment // ignore: cast_nullable_to_non_nullable
as ChatAttachment?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as ChatPoint?,callInfo: freezed == callInfo ? _self.callInfo : callInfo // ignore: cast_nullable_to_non_nullable
as ChatCall?,replyTo: freezed == replyTo ? _self.replyTo : replyTo // ignore: cast_nullable_to_non_nullable
as ChatQuote?,reactions: null == reactions ? _self.reactions : reactions // ignore: cast_nullable_to_non_nullable
as Map<String, String>,clientId: freezed == clientId ? _self.clientId : clientId // ignore: cast_nullable_to_non_nullable
as String?,editedAt: freezed == editedAt ? _self.editedAt : editedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as SendState,localBytes: freezed == localBytes ? _self.localBytes : localBytes // ignore: cast_nullable_to_non_nullable
as List<int>?,
  ));
}
/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatAttachmentCopyWith<$Res>? get attachment {
    if (_self.attachment == null) {
    return null;
  }

  return $ChatAttachmentCopyWith<$Res>(_self.attachment!, (value) {
    return _then(_self.copyWith(attachment: value));
  });
}/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatPointCopyWith<$Res>? get location {
    if (_self.location == null) {
    return null;
  }

  return $ChatPointCopyWith<$Res>(_self.location!, (value) {
    return _then(_self.copyWith(location: value));
  });
}/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatCallCopyWith<$Res>? get callInfo {
    if (_self.callInfo == null) {
    return null;
  }

  return $ChatCallCopyWith<$Res>(_self.callInfo!, (value) {
    return _then(_self.copyWith(callInfo: value));
  });
}/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatQuoteCopyWith<$Res>? get replyTo {
    if (_self.replyTo == null) {
    return null;
  }

  return $ChatQuoteCopyWith<$Res>(_self.replyTo!, (value) {
    return _then(_self.copyWith(replyTo: value));
  });
}
}


/// Adds pattern-matching-related methods to [ChatMessage].
extension ChatMessagePatterns on ChatMessage {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatMessage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatMessage value)  $default,){
final _that = this;
switch (_that) {
case _ChatMessage():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatMessage value)?  $default,){
final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String convId,  String jobId,  String senderId,  String kind,  String body,  bool masked,  ChatAttachment? attachment,  ChatPoint? location, @JsonKey(name: 'call')  ChatCall? callInfo,  ChatQuote? replyTo,  Map<String, String> reactions,  String? clientId,  DateTime? editedAt,  DateTime? deletedAt,  DateTime createdAt, @JsonKey(includeFromJson: false, includeToJson: false)  SendState state, @JsonKey(includeFromJson: false, includeToJson: false)  List<int>? localBytes)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
return $default(_that.id,_that.convId,_that.jobId,_that.senderId,_that.kind,_that.body,_that.masked,_that.attachment,_that.location,_that.callInfo,_that.replyTo,_that.reactions,_that.clientId,_that.editedAt,_that.deletedAt,_that.createdAt,_that.state,_that.localBytes);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String convId,  String jobId,  String senderId,  String kind,  String body,  bool masked,  ChatAttachment? attachment,  ChatPoint? location, @JsonKey(name: 'call')  ChatCall? callInfo,  ChatQuote? replyTo,  Map<String, String> reactions,  String? clientId,  DateTime? editedAt,  DateTime? deletedAt,  DateTime createdAt, @JsonKey(includeFromJson: false, includeToJson: false)  SendState state, @JsonKey(includeFromJson: false, includeToJson: false)  List<int>? localBytes)  $default,) {final _that = this;
switch (_that) {
case _ChatMessage():
return $default(_that.id,_that.convId,_that.jobId,_that.senderId,_that.kind,_that.body,_that.masked,_that.attachment,_that.location,_that.callInfo,_that.replyTo,_that.reactions,_that.clientId,_that.editedAt,_that.deletedAt,_that.createdAt,_that.state,_that.localBytes);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String convId,  String jobId,  String senderId,  String kind,  String body,  bool masked,  ChatAttachment? attachment,  ChatPoint? location, @JsonKey(name: 'call')  ChatCall? callInfo,  ChatQuote? replyTo,  Map<String, String> reactions,  String? clientId,  DateTime? editedAt,  DateTime? deletedAt,  DateTime createdAt, @JsonKey(includeFromJson: false, includeToJson: false)  SendState state, @JsonKey(includeFromJson: false, includeToJson: false)  List<int>? localBytes)?  $default,) {final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
return $default(_that.id,_that.convId,_that.jobId,_that.senderId,_that.kind,_that.body,_that.masked,_that.attachment,_that.location,_that.callInfo,_that.replyTo,_that.reactions,_that.clientId,_that.editedAt,_that.deletedAt,_that.createdAt,_that.state,_that.localBytes);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatMessage extends ChatMessage {
  const _ChatMessage({required this.id, this.convId = '', this.jobId = '', required this.senderId, this.kind = MessageKind.text, this.body = '', this.masked = false, this.attachment, this.location, @JsonKey(name: 'call') this.callInfo, this.replyTo,  Map<String, String> reactions = const <String, String>{}, this.clientId, this.editedAt, this.deletedAt, required this.createdAt, @JsonKey(includeFromJson: false, includeToJson: false) this.state = SendState.sent, @JsonKey(includeFromJson: false, includeToJson: false)  List<int>? localBytes}): _reactions = reactions,_localBytes = localBytes,super._();
  factory _ChatMessage.fromJson(Map<String, dynamic> json) => _$ChatMessageFromJson(json);

@override final  String id;
@override@JsonKey() final  String convId;
@override@JsonKey() final  String jobId;
@override final  String senderId;
@override@JsonKey() final  String kind;
@override@JsonKey() final  String body;
@override@JsonKey() final  bool masked;
@override final  ChatAttachment? attachment;
@override final  ChatPoint? location;
@override@JsonKey(name: 'call') final  ChatCall? callInfo;
/// The message this one answers.
@override final  ChatQuote? replyTo;
/// Each person's reaction, by user ID.
 final  Map<String, String> _reactions;
/// Each person's reaction, by user ID.
@override@JsonKey() Map<String, String> get reactions {
  if (_reactions is EqualUnmodifiableMapView) return _reactions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_reactions);
}

@override final  String? clientId;
@override final  DateTime? editedAt;
@override final  DateTime? deletedAt;
@override final  DateTime createdAt;
@override@JsonKey(includeFromJson: false, includeToJson: false) final  SendState state;
 final  List<int>? _localBytes;
@override@JsonKey(includeFromJson: false, includeToJson: false) List<int>? get localBytes {
  final value = _localBytes;
  if (value == null) return null;
  if (_localBytes is EqualUnmodifiableListView) return _localBytes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}


/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatMessageCopyWith<_ChatMessage> get copyWith => __$ChatMessageCopyWithImpl<_ChatMessage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatMessageToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatMessage&&(identical(other.id, id) || other.id == id)&&(identical(other.convId, convId) || other.convId == convId)&&(identical(other.jobId, jobId) || other.jobId == jobId)&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.body, body) || other.body == body)&&(identical(other.masked, masked) || other.masked == masked)&&(identical(other.attachment, attachment) || other.attachment == attachment)&&(identical(other.location, location) || other.location == location)&&(identical(other.callInfo, callInfo) || other.callInfo == callInfo)&&(identical(other.replyTo, replyTo) || other.replyTo == replyTo)&&const DeepCollectionEquality().equals(other.reactions, _reactions)&&(identical(other.clientId, clientId) || other.clientId == clientId)&&(identical(other.editedAt, editedAt) || other.editedAt == editedAt)&&(identical(other.deletedAt, deletedAt) || other.deletedAt == deletedAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.state, state) || other.state == state)&&const DeepCollectionEquality().equals(other.localBytes, _localBytes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,convId,jobId,senderId,kind,body,masked,attachment,location,callInfo,replyTo,const DeepCollectionEquality().hash(_reactions),clientId,editedAt,deletedAt,createdAt,state,const DeepCollectionEquality().hash(_localBytes));
}

@override
String toString() {
    return 'ChatMessage(id: $id, convId: $convId, jobId: $jobId, senderId: $senderId, kind: $kind, body: $body, masked: $masked, attachment: $attachment, location: $location, callInfo: $callInfo, replyTo: $replyTo, reactions: $reactions, clientId: $clientId, editedAt: $editedAt, deletedAt: $deletedAt, createdAt: $createdAt, state: $state, localBytes: $localBytes)';
}


}

/// @nodoc
abstract mixin class _$ChatMessageCopyWith<$Res> implements $ChatMessageCopyWith<$Res> {
  factory _$ChatMessageCopyWith(_ChatMessage value, $Res Function(_ChatMessage) _then) = __$ChatMessageCopyWithImpl;
@override @useResult
$Res call({
 String id, String convId, String jobId, String senderId, String kind, String body, bool masked, ChatAttachment? attachment, ChatPoint? location,@JsonKey(name: 'call') ChatCall? callInfo, ChatQuote? replyTo, Map<String, String> reactions, String? clientId, DateTime? editedAt, DateTime? deletedAt, DateTime createdAt,@JsonKey(includeFromJson: false, includeToJson: false) SendState state,@JsonKey(includeFromJson: false, includeToJson: false) List<int>? localBytes
});


@override $ChatAttachmentCopyWith<$Res>? get attachment;@override $ChatPointCopyWith<$Res>? get location;@override $ChatCallCopyWith<$Res>? get callInfo;@override $ChatQuoteCopyWith<$Res>? get replyTo;

}
/// @nodoc
class __$ChatMessageCopyWithImpl<$Res>
    implements _$ChatMessageCopyWith<$Res> {
  __$ChatMessageCopyWithImpl(this._self, this._then);

  final _ChatMessage _self;
  final $Res Function(_ChatMessage) _then;

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? convId = null,Object? jobId = null,Object? senderId = null,Object? kind = null,Object? body = null,Object? masked = null,Object? attachment = freezed,Object? location = freezed,Object? callInfo = freezed,Object? replyTo = freezed,Object? reactions = null,Object? clientId = freezed,Object? editedAt = freezed,Object? deletedAt = freezed,Object? createdAt = null,Object? state = null,Object? localBytes = freezed,}) {
  return _then(_ChatMessage(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,convId: null == convId ? _self.convId : convId // ignore: cast_nullable_to_non_nullable
as String,jobId: null == jobId ? _self.jobId : jobId // ignore: cast_nullable_to_non_nullable
as String,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,masked: null == masked ? _self.masked : masked // ignore: cast_nullable_to_non_nullable
as bool,attachment: freezed == attachment ? _self.attachment : attachment // ignore: cast_nullable_to_non_nullable
as ChatAttachment?,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as ChatPoint?,callInfo: freezed == callInfo ? _self.callInfo : callInfo // ignore: cast_nullable_to_non_nullable
as ChatCall?,replyTo: freezed == replyTo ? _self.replyTo : replyTo // ignore: cast_nullable_to_non_nullable
as ChatQuote?,reactions: null == reactions ? _self._reactions : reactions // ignore: cast_nullable_to_non_nullable
as Map<String, String>,clientId: freezed == clientId ? _self.clientId : clientId // ignore: cast_nullable_to_non_nullable
as String?,editedAt: freezed == editedAt ? _self.editedAt : editedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as SendState,localBytes: freezed == localBytes ? _self._localBytes : localBytes // ignore: cast_nullable_to_non_nullable
as List<int>?,
  ));
}

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatAttachmentCopyWith<$Res>? get attachment {
    if (_self.attachment == null) {
    return null;
  }

  return $ChatAttachmentCopyWith<$Res>(_self.attachment!, (value) {
    return _then(_self.copyWith(attachment: value));
  });
}/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatPointCopyWith<$Res>? get location {
    if (_self.location == null) {
    return null;
  }

  return $ChatPointCopyWith<$Res>(_self.location!, (value) {
    return _then(_self.copyWith(location: value));
  });
}/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatCallCopyWith<$Res>? get callInfo {
    if (_self.callInfo == null) {
    return null;
  }

  return $ChatCallCopyWith<$Res>(_self.callInfo!, (value) {
    return _then(_self.copyWith(callInfo: value));
  });
}/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatQuoteCopyWith<$Res>? get replyTo {
    if (_self.replyTo == null) {
    return null;
  }

  return $ChatQuoteCopyWith<$Res>(_self.replyTo!, (value) {
    return _then(_self.copyWith(replyTo: value));
  });
}
}


/// @nodoc
mixin _$ChatPreview {

 String get senderId; String get kind; String get text; bool get deleted; DateTime get at;
/// Create a copy of ChatPreview
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatPreviewCopyWith<ChatPreview> get copyWith => _$ChatPreviewCopyWithImpl<ChatPreview>(this as ChatPreview, _$identity);

  /// Serializes this ChatPreview to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChatPreview;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatPreview&&(identical(other.senderId, _this.senderId) || other.senderId == _this.senderId)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.deleted, _this.deleted) || other.deleted == _this.deleted)&&(identical(other.at, _this.at) || other.at == _this.at));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChatPreview;
  return Object.hash(runtimeType,_this.senderId,_this.kind,_this.text,_this.deleted,_this.at);
}

@override
String toString() {
  final _this = this as ChatPreview;
  return 'ChatPreview(senderId: ${_this.senderId}, kind: ${_this.kind}, text: ${_this.text}, deleted: ${_this.deleted}, at: ${_this.at})';
}


}

/// @nodoc
abstract mixin class $ChatPreviewCopyWith<$Res>  {
  factory $ChatPreviewCopyWith(ChatPreview value, $Res Function(ChatPreview) _then) = _$ChatPreviewCopyWithImpl;
@useResult
$Res call({
 String senderId, String kind, String text, bool deleted, DateTime at
});




}
/// @nodoc
class _$ChatPreviewCopyWithImpl<$Res>
    implements $ChatPreviewCopyWith<$Res> {
  _$ChatPreviewCopyWithImpl(this._self, this._then);

  final ChatPreview _self;
  final $Res Function(ChatPreview) _then;

/// Create a copy of ChatPreview
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? senderId = null,Object? kind = null,Object? text = null,Object? deleted = null,Object? at = null,}) {
  return _then(ChatPreview(
senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,deleted: null == deleted ? _self.deleted : deleted // ignore: cast_nullable_to_non_nullable
as bool,at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatPreview].
extension ChatPreviewPatterns on ChatPreview {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatPreview value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatPreview() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatPreview value)  $default,){
final _that = this;
switch (_that) {
case _ChatPreview():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatPreview value)?  $default,){
final _that = this;
switch (_that) {
case _ChatPreview() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String senderId,  String kind,  String text,  bool deleted,  DateTime at)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatPreview() when $default != null:
return $default(_that.senderId,_that.kind,_that.text,_that.deleted,_that.at);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String senderId,  String kind,  String text,  bool deleted,  DateTime at)  $default,) {final _that = this;
switch (_that) {
case _ChatPreview():
return $default(_that.senderId,_that.kind,_that.text,_that.deleted,_that.at);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String senderId,  String kind,  String text,  bool deleted,  DateTime at)?  $default,) {final _that = this;
switch (_that) {
case _ChatPreview() when $default != null:
return $default(_that.senderId,_that.kind,_that.text,_that.deleted,_that.at);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatPreview implements ChatPreview {
  const _ChatPreview({required this.senderId, this.kind = MessageKind.text, this.text = '', this.deleted = false, required this.at});
  factory _ChatPreview.fromJson(Map<String, dynamic> json) => _$ChatPreviewFromJson(json);

@override final  String senderId;
@override@JsonKey() final  String kind;
@override@JsonKey() final  String text;
@override@JsonKey() final  bool deleted;
@override final  DateTime at;

/// Create a copy of ChatPreview
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatPreviewCopyWith<_ChatPreview> get copyWith => __$ChatPreviewCopyWithImpl<_ChatPreview>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatPreviewToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatPreview&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.text, text) || other.text == text)&&(identical(other.deleted, deleted) || other.deleted == deleted)&&(identical(other.at, at) || other.at == at));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,senderId,kind,text,deleted,at);
}

@override
String toString() {
    return 'ChatPreview(senderId: $senderId, kind: $kind, text: $text, deleted: $deleted, at: $at)';
}


}

/// @nodoc
abstract mixin class _$ChatPreviewCopyWith<$Res> implements $ChatPreviewCopyWith<$Res> {
  factory _$ChatPreviewCopyWith(_ChatPreview value, $Res Function(_ChatPreview) _then) = __$ChatPreviewCopyWithImpl;
@override @useResult
$Res call({
 String senderId, String kind, String text, bool deleted, DateTime at
});




}
/// @nodoc
class __$ChatPreviewCopyWithImpl<$Res>
    implements _$ChatPreviewCopyWith<$Res> {
  __$ChatPreviewCopyWithImpl(this._self, this._then);

  final _ChatPreview _self;
  final $Res Function(_ChatPreview) _then;

/// Create a copy of ChatPreview
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? senderId = null,Object? kind = null,Object? text = null,Object? deleted = null,Object? at = null,}) {
  return _then(_ChatPreview(
senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,deleted: null == deleted ? _self.deleted : deleted // ignore: cast_nullable_to_non_nullable
as bool,at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$ChatPerson {

 String get id; String get name;
/// Create a copy of ChatPerson
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatPersonCopyWith<ChatPerson> get copyWith => _$ChatPersonCopyWithImpl<ChatPerson>(this as ChatPerson, _$identity);

  /// Serializes this ChatPerson to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChatPerson;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatPerson&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChatPerson;
  return Object.hash(runtimeType,_this.id,_this.name);
}

@override
String toString() {
  final _this = this as ChatPerson;
  return 'ChatPerson(id: ${_this.id}, name: ${_this.name})';
}


}

/// @nodoc
abstract mixin class $ChatPersonCopyWith<$Res>  {
  factory $ChatPersonCopyWith(ChatPerson value, $Res Function(ChatPerson) _then) = _$ChatPersonCopyWithImpl;
@useResult
$Res call({
 String id, String name
});




}
/// @nodoc
class _$ChatPersonCopyWithImpl<$Res>
    implements $ChatPersonCopyWith<$Res> {
  _$ChatPersonCopyWithImpl(this._self, this._then);

  final ChatPerson _self;
  final $Res Function(ChatPerson) _then;

/// Create a copy of ChatPerson
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,}) {
  return _then(ChatPerson(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatPerson].
extension ChatPersonPatterns on ChatPerson {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatPerson value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatPerson() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatPerson value)  $default,){
final _that = this;
switch (_that) {
case _ChatPerson():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatPerson value)?  $default,){
final _that = this;
switch (_that) {
case _ChatPerson() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatPerson() when $default != null:
return $default(_that.id,_that.name);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name)  $default,) {final _that = this;
switch (_that) {
case _ChatPerson():
return $default(_that.id,_that.name);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name)?  $default,) {final _that = this;
switch (_that) {
case _ChatPerson() when $default != null:
return $default(_that.id,_that.name);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatPerson implements ChatPerson {
  const _ChatPerson({required this.id, this.name = ''});
  factory _ChatPerson.fromJson(Map<String, dynamic> json) => _$ChatPersonFromJson(json);

@override final  String id;
@override@JsonKey() final  String name;

/// Create a copy of ChatPerson
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatPersonCopyWith<_ChatPerson> get copyWith => __$ChatPersonCopyWithImpl<_ChatPerson>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatPersonToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatPerson&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name);
}

@override
String toString() {
    return 'ChatPerson(id: $id, name: $name)';
}


}

/// @nodoc
abstract mixin class _$ChatPersonCopyWith<$Res> implements $ChatPersonCopyWith<$Res> {
  factory _$ChatPersonCopyWith(_ChatPerson value, $Res Function(_ChatPerson) _then) = __$ChatPersonCopyWithImpl;
@override @useResult
$Res call({
 String id, String name
});




}
/// @nodoc
class __$ChatPersonCopyWithImpl<$Res>
    implements _$ChatPersonCopyWith<$Res> {
  __$ChatPersonCopyWithImpl(this._self, this._then);

  final _ChatPerson _self;
  final $Res Function(_ChatPerson) _then;

/// Create a copy of ChatPerson
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,}) {
  return _then(_ChatPerson(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$Conversation {

 String get id; String get jobId; bool get direct; int get categoryId; String get serviceId;@JsonKey(unknownEnumValue: JobStatus.unknown) JobStatus get jobStatus; String get role; ChatPerson get other; ChatPreview? get lastMessage; int get unread; DateTime? get otherReadAt; bool get muted; bool get canSend; String get closedReason; bool get blocked;/// The other person has the app open. Only filled in for one chat.
 bool get otherOnline;
/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConversationCopyWith<Conversation> get copyWith => _$ConversationCopyWithImpl<Conversation>(this as Conversation, _$identity);

  /// Serializes this Conversation to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Conversation;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Conversation&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.jobId, _this.jobId) || other.jobId == _this.jobId)&&(identical(other.direct, _this.direct) || other.direct == _this.direct)&&(identical(other.categoryId, _this.categoryId) || other.categoryId == _this.categoryId)&&(identical(other.serviceId, _this.serviceId) || other.serviceId == _this.serviceId)&&(identical(other.jobStatus, _this.jobStatus) || other.jobStatus == _this.jobStatus)&&(identical(other.role, _this.role) || other.role == _this.role)&&(identical(other.other, _this.other) || other.other == _this.other)&&(identical(other.lastMessage, _this.lastMessage) || other.lastMessage == _this.lastMessage)&&(identical(other.unread, _this.unread) || other.unread == _this.unread)&&(identical(other.otherReadAt, _this.otherReadAt) || other.otherReadAt == _this.otherReadAt)&&(identical(other.muted, _this.muted) || other.muted == _this.muted)&&(identical(other.canSend, _this.canSend) || other.canSend == _this.canSend)&&(identical(other.closedReason, _this.closedReason) || other.closedReason == _this.closedReason)&&(identical(other.blocked, _this.blocked) || other.blocked == _this.blocked)&&(identical(other.otherOnline, _this.otherOnline) || other.otherOnline == _this.otherOnline));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Conversation;
  return Object.hash(runtimeType,_this.id,_this.jobId,_this.direct,_this.categoryId,_this.serviceId,_this.jobStatus,_this.role,_this.other,_this.lastMessage,_this.unread,_this.otherReadAt,_this.muted,_this.canSend,_this.closedReason,_this.blocked,_this.otherOnline);
}

@override
String toString() {
  final _this = this as Conversation;
  return 'Conversation(id: ${_this.id}, jobId: ${_this.jobId}, direct: ${_this.direct}, categoryId: ${_this.categoryId}, serviceId: ${_this.serviceId}, jobStatus: ${_this.jobStatus}, role: ${_this.role}, other: ${_this.other}, lastMessage: ${_this.lastMessage}, unread: ${_this.unread}, otherReadAt: ${_this.otherReadAt}, muted: ${_this.muted}, canSend: ${_this.canSend}, closedReason: ${_this.closedReason}, blocked: ${_this.blocked}, otherOnline: ${_this.otherOnline})';
}


}

/// @nodoc
abstract mixin class $ConversationCopyWith<$Res>  {
  factory $ConversationCopyWith(Conversation value, $Res Function(Conversation) _then) = _$ConversationCopyWithImpl;
@useResult
$Res call({
 String id, String jobId, bool direct, int categoryId, String serviceId,@JsonKey(unknownEnumValue: JobStatus.unknown) JobStatus jobStatus, String role, ChatPerson other, ChatPreview? lastMessage, int unread, DateTime? otherReadAt, bool muted, bool canSend, String closedReason, bool blocked, bool otherOnline
});


$ChatPersonCopyWith<$Res> get other;$ChatPreviewCopyWith<$Res>? get lastMessage;

}
/// @nodoc
class _$ConversationCopyWithImpl<$Res>
    implements $ConversationCopyWith<$Res> {
  _$ConversationCopyWithImpl(this._self, this._then);

  final Conversation _self;
  final $Res Function(Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? jobId = null,Object? direct = null,Object? categoryId = null,Object? serviceId = null,Object? jobStatus = null,Object? role = null,Object? other = null,Object? lastMessage = freezed,Object? unread = null,Object? otherReadAt = freezed,Object? muted = null,Object? canSend = null,Object? closedReason = null,Object? blocked = null,Object? otherOnline = null,}) {
  return _then(Conversation(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,jobId: null == jobId ? _self.jobId : jobId // ignore: cast_nullable_to_non_nullable
as String,direct: null == direct ? _self.direct : direct // ignore: cast_nullable_to_non_nullable
as bool,categoryId: null == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as int,serviceId: null == serviceId ? _self.serviceId : serviceId // ignore: cast_nullable_to_non_nullable
as String,jobStatus: null == jobStatus ? _self.jobStatus : jobStatus // ignore: cast_nullable_to_non_nullable
as JobStatus,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,other: null == other ? _self.other : other // ignore: cast_nullable_to_non_nullable
as ChatPerson,lastMessage: freezed == lastMessage ? _self.lastMessage : lastMessage // ignore: cast_nullable_to_non_nullable
as ChatPreview?,unread: null == unread ? _self.unread : unread // ignore: cast_nullable_to_non_nullable
as int,otherReadAt: freezed == otherReadAt ? _self.otherReadAt : otherReadAt // ignore: cast_nullable_to_non_nullable
as DateTime?,muted: null == muted ? _self.muted : muted // ignore: cast_nullable_to_non_nullable
as bool,canSend: null == canSend ? _self.canSend : canSend // ignore: cast_nullable_to_non_nullable
as bool,closedReason: null == closedReason ? _self.closedReason : closedReason // ignore: cast_nullable_to_non_nullable
as String,blocked: null == blocked ? _self.blocked : blocked // ignore: cast_nullable_to_non_nullable
as bool,otherOnline: null == otherOnline ? _self.otherOnline : otherOnline // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatPersonCopyWith<$Res> get other {
  
  return $ChatPersonCopyWith<$Res>(_self.other, (value) {
    return _then(_self.copyWith(other: value));
  });
}/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatPreviewCopyWith<$Res>? get lastMessage {
    if (_self.lastMessage == null) {
    return null;
  }

  return $ChatPreviewCopyWith<$Res>(_self.lastMessage!, (value) {
    return _then(_self.copyWith(lastMessage: value));
  });
}
}


/// Adds pattern-matching-related methods to [Conversation].
extension ConversationPatterns on Conversation {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Conversation value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Conversation value)  $default,){
final _that = this;
switch (_that) {
case _Conversation():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Conversation value)?  $default,){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String jobId,  bool direct,  int categoryId,  String serviceId, @JsonKey(unknownEnumValue: JobStatus.unknown)  JobStatus jobStatus,  String role,  ChatPerson other,  ChatPreview? lastMessage,  int unread,  DateTime? otherReadAt,  bool muted,  bool canSend,  String closedReason,  bool blocked,  bool otherOnline)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.id,_that.jobId,_that.direct,_that.categoryId,_that.serviceId,_that.jobStatus,_that.role,_that.other,_that.lastMessage,_that.unread,_that.otherReadAt,_that.muted,_that.canSend,_that.closedReason,_that.blocked,_that.otherOnline);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String jobId,  bool direct,  int categoryId,  String serviceId, @JsonKey(unknownEnumValue: JobStatus.unknown)  JobStatus jobStatus,  String role,  ChatPerson other,  ChatPreview? lastMessage,  int unread,  DateTime? otherReadAt,  bool muted,  bool canSend,  String closedReason,  bool blocked,  bool otherOnline)  $default,) {final _that = this;
switch (_that) {
case _Conversation():
return $default(_that.id,_that.jobId,_that.direct,_that.categoryId,_that.serviceId,_that.jobStatus,_that.role,_that.other,_that.lastMessage,_that.unread,_that.otherReadAt,_that.muted,_that.canSend,_that.closedReason,_that.blocked,_that.otherOnline);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String jobId,  bool direct,  int categoryId,  String serviceId, @JsonKey(unknownEnumValue: JobStatus.unknown)  JobStatus jobStatus,  String role,  ChatPerson other,  ChatPreview? lastMessage,  int unread,  DateTime? otherReadAt,  bool muted,  bool canSend,  String closedReason,  bool blocked,  bool otherOnline)?  $default,) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.id,_that.jobId,_that.direct,_that.categoryId,_that.serviceId,_that.jobStatus,_that.role,_that.other,_that.lastMessage,_that.unread,_that.otherReadAt,_that.muted,_that.canSend,_that.closedReason,_that.blocked,_that.otherOnline);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Conversation extends Conversation {
  const _Conversation({required this.id, this.jobId = '', this.direct = false, this.categoryId = 0, this.serviceId = '', @JsonKey(unknownEnumValue: JobStatus.unknown) this.jobStatus = JobStatus.unknown, this.role = 'seeker', required this.other, this.lastMessage, this.unread = 0, this.otherReadAt, this.muted = false, this.canSend = false, this.closedReason = '', this.blocked = false, this.otherOnline = false}): super._();
  factory _Conversation.fromJson(Map<String, dynamic> json) => _$ConversationFromJson(json);

@override final  String id;
@override@JsonKey() final  String jobId;
@override@JsonKey() final  bool direct;
@override@JsonKey() final  int categoryId;
@override@JsonKey() final  String serviceId;
@override@JsonKey(unknownEnumValue: JobStatus.unknown) final  JobStatus jobStatus;
@override@JsonKey() final  String role;
@override final  ChatPerson other;
@override final  ChatPreview? lastMessage;
@override@JsonKey() final  int unread;
@override final  DateTime? otherReadAt;
@override@JsonKey() final  bool muted;
@override@JsonKey() final  bool canSend;
@override@JsonKey() final  String closedReason;
@override@JsonKey() final  bool blocked;
/// The other person has the app open. Only filled in for one chat.
@override@JsonKey() final  bool otherOnline;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConversationCopyWith<_Conversation> get copyWith => __$ConversationCopyWithImpl<_Conversation>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConversationToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Conversation&&(identical(other.id, id) || other.id == id)&&(identical(other.jobId, jobId) || other.jobId == jobId)&&(identical(other.direct, direct) || other.direct == direct)&&(identical(other.categoryId, categoryId) || other.categoryId == categoryId)&&(identical(other.serviceId, serviceId) || other.serviceId == serviceId)&&(identical(other.jobStatus, jobStatus) || other.jobStatus == jobStatus)&&(identical(other.role, role) || other.role == role)&&(identical(other.other, this.other) || other.other == this.other)&&(identical(other.lastMessage, lastMessage) || other.lastMessage == lastMessage)&&(identical(other.unread, unread) || other.unread == unread)&&(identical(other.otherReadAt, otherReadAt) || other.otherReadAt == otherReadAt)&&(identical(other.muted, muted) || other.muted == muted)&&(identical(other.canSend, canSend) || other.canSend == canSend)&&(identical(other.closedReason, closedReason) || other.closedReason == closedReason)&&(identical(other.blocked, blocked) || other.blocked == blocked)&&(identical(other.otherOnline, otherOnline) || other.otherOnline == otherOnline));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,jobId,direct,categoryId,serviceId,jobStatus,role,other,lastMessage,unread,otherReadAt,muted,canSend,closedReason,blocked,otherOnline);
}

@override
String toString() {
    return 'Conversation(id: $id, jobId: $jobId, direct: $direct, categoryId: $categoryId, serviceId: $serviceId, jobStatus: $jobStatus, role: $role, other: $other, lastMessage: $lastMessage, unread: $unread, otherReadAt: $otherReadAt, muted: $muted, canSend: $canSend, closedReason: $closedReason, blocked: $blocked, otherOnline: $otherOnline)';
}


}

/// @nodoc
abstract mixin class _$ConversationCopyWith<$Res> implements $ConversationCopyWith<$Res> {
  factory _$ConversationCopyWith(_Conversation value, $Res Function(_Conversation) _then) = __$ConversationCopyWithImpl;
@override @useResult
$Res call({
 String id, String jobId, bool direct, int categoryId, String serviceId,@JsonKey(unknownEnumValue: JobStatus.unknown) JobStatus jobStatus, String role, ChatPerson other, ChatPreview? lastMessage, int unread, DateTime? otherReadAt, bool muted, bool canSend, String closedReason, bool blocked, bool otherOnline
});


@override $ChatPersonCopyWith<$Res> get other;@override $ChatPreviewCopyWith<$Res>? get lastMessage;

}
/// @nodoc
class __$ConversationCopyWithImpl<$Res>
    implements _$ConversationCopyWith<$Res> {
  __$ConversationCopyWithImpl(this._self, this._then);

  final _Conversation _self;
  final $Res Function(_Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? jobId = null,Object? direct = null,Object? categoryId = null,Object? serviceId = null,Object? jobStatus = null,Object? role = null,Object? other = null,Object? lastMessage = freezed,Object? unread = null,Object? otherReadAt = freezed,Object? muted = null,Object? canSend = null,Object? closedReason = null,Object? blocked = null,Object? otherOnline = null,}) {
  return _then(_Conversation(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,jobId: null == jobId ? _self.jobId : jobId // ignore: cast_nullable_to_non_nullable
as String,direct: null == direct ? _self.direct : direct // ignore: cast_nullable_to_non_nullable
as bool,categoryId: null == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as int,serviceId: null == serviceId ? _self.serviceId : serviceId // ignore: cast_nullable_to_non_nullable
as String,jobStatus: null == jobStatus ? _self.jobStatus : jobStatus // ignore: cast_nullable_to_non_nullable
as JobStatus,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,other: null == other ? _self.other : other // ignore: cast_nullable_to_non_nullable
as ChatPerson,lastMessage: freezed == lastMessage ? _self.lastMessage : lastMessage // ignore: cast_nullable_to_non_nullable
as ChatPreview?,unread: null == unread ? _self.unread : unread // ignore: cast_nullable_to_non_nullable
as int,otherReadAt: freezed == otherReadAt ? _self.otherReadAt : otherReadAt // ignore: cast_nullable_to_non_nullable
as DateTime?,muted: null == muted ? _self.muted : muted // ignore: cast_nullable_to_non_nullable
as bool,canSend: null == canSend ? _self.canSend : canSend // ignore: cast_nullable_to_non_nullable
as bool,closedReason: null == closedReason ? _self.closedReason : closedReason // ignore: cast_nullable_to_non_nullable
as String,blocked: null == blocked ? _self.blocked : blocked // ignore: cast_nullable_to_non_nullable
as bool,otherOnline: null == otherOnline ? _self.otherOnline : otherOnline // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatPersonCopyWith<$Res> get other {
  
  return $ChatPersonCopyWith<$Res>(_self.other, (value) {
    return _then(_self.copyWith(other: value));
  });
}/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatPreviewCopyWith<$Res>? get lastMessage {
    if (_self.lastMessage == null) {
    return null;
  }

  return $ChatPreviewCopyWith<$Res>(_self.lastMessage!, (value) {
    return _then(_self.copyWith(lastMessage: value));
  });
}
}


/// @nodoc
mixin _$ChatPage {

 Conversation get conversation; List<ChatMessage> get messages; bool get hasMore;
/// Create a copy of ChatPage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatPageCopyWith<ChatPage> get copyWith => _$ChatPageCopyWithImpl<ChatPage>(this as ChatPage, _$identity);

  /// Serializes this ChatPage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChatPage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatPage&&(identical(other.conversation, _this.conversation) || other.conversation == _this.conversation)&&const DeepCollectionEquality().equals(other.messages, _this.messages)&&(identical(other.hasMore, _this.hasMore) || other.hasMore == _this.hasMore));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChatPage;
  return Object.hash(runtimeType,_this.conversation,const DeepCollectionEquality().hash(_this.messages),_this.hasMore);
}

@override
String toString() {
  final _this = this as ChatPage;
  return 'ChatPage(conversation: ${_this.conversation}, messages: ${_this.messages}, hasMore: ${_this.hasMore})';
}


}

/// @nodoc
abstract mixin class $ChatPageCopyWith<$Res>  {
  factory $ChatPageCopyWith(ChatPage value, $Res Function(ChatPage) _then) = _$ChatPageCopyWithImpl;
@useResult
$Res call({
 Conversation conversation, List<ChatMessage> messages, bool hasMore
});


$ConversationCopyWith<$Res> get conversation;

}
/// @nodoc
class _$ChatPageCopyWithImpl<$Res>
    implements $ChatPageCopyWith<$Res> {
  _$ChatPageCopyWithImpl(this._self, this._then);

  final ChatPage _self;
  final $Res Function(ChatPage) _then;

/// Create a copy of ChatPage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? conversation = null,Object? messages = null,Object? hasMore = null,}) {
  return _then(ChatPage(
conversation: null == conversation ? _self.conversation : conversation // ignore: cast_nullable_to_non_nullable
as Conversation,messages: null == messages ? _self.messages : messages // ignore: cast_nullable_to_non_nullable
as List<ChatMessage>,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of ChatPage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConversationCopyWith<$Res> get conversation {
  
  return $ConversationCopyWith<$Res>(_self.conversation, (value) {
    return _then(_self.copyWith(conversation: value));
  });
}
}


/// Adds pattern-matching-related methods to [ChatPage].
extension ChatPagePatterns on ChatPage {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatPage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatPage() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatPage value)  $default,){
final _that = this;
switch (_that) {
case _ChatPage():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatPage value)?  $default,){
final _that = this;
switch (_that) {
case _ChatPage() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Conversation conversation,  List<ChatMessage> messages,  bool hasMore)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatPage() when $default != null:
return $default(_that.conversation,_that.messages,_that.hasMore);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Conversation conversation,  List<ChatMessage> messages,  bool hasMore)  $default,) {final _that = this;
switch (_that) {
case _ChatPage():
return $default(_that.conversation,_that.messages,_that.hasMore);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Conversation conversation,  List<ChatMessage> messages,  bool hasMore)?  $default,) {final _that = this;
switch (_that) {
case _ChatPage() when $default != null:
return $default(_that.conversation,_that.messages,_that.hasMore);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatPage implements ChatPage {
  const _ChatPage({required this.conversation,  List<ChatMessage> messages = const <ChatMessage>[], this.hasMore = false}): _messages = messages;
  factory _ChatPage.fromJson(Map<String, dynamic> json) => _$ChatPageFromJson(json);

@override final  Conversation conversation;
 final  List<ChatMessage> _messages;
@override@JsonKey() List<ChatMessage> get messages {
  if (_messages is EqualUnmodifiableListView) return _messages;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_messages);
}

@override@JsonKey() final  bool hasMore;

/// Create a copy of ChatPage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatPageCopyWith<_ChatPage> get copyWith => __$ChatPageCopyWithImpl<_ChatPage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatPageToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatPage&&(identical(other.conversation, conversation) || other.conversation == conversation)&&const DeepCollectionEquality().equals(other.messages, _messages)&&(identical(other.hasMore, hasMore) || other.hasMore == hasMore));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,conversation,const DeepCollectionEquality().hash(_messages),hasMore);
}

@override
String toString() {
    return 'ChatPage(conversation: $conversation, messages: $messages, hasMore: $hasMore)';
}


}

/// @nodoc
abstract mixin class _$ChatPageCopyWith<$Res> implements $ChatPageCopyWith<$Res> {
  factory _$ChatPageCopyWith(_ChatPage value, $Res Function(_ChatPage) _then) = __$ChatPageCopyWithImpl;
@override @useResult
$Res call({
 Conversation conversation, List<ChatMessage> messages, bool hasMore
});


@override $ConversationCopyWith<$Res> get conversation;

}
/// @nodoc
class __$ChatPageCopyWithImpl<$Res>
    implements _$ChatPageCopyWith<$Res> {
  __$ChatPageCopyWithImpl(this._self, this._then);

  final _ChatPage _self;
  final $Res Function(_ChatPage) _then;

/// Create a copy of ChatPage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? conversation = null,Object? messages = null,Object? hasMore = null,}) {
  return _then(_ChatPage(
conversation: null == conversation ? _self.conversation : conversation // ignore: cast_nullable_to_non_nullable
as Conversation,messages: null == messages ? _self._messages : messages // ignore: cast_nullable_to_non_nullable
as List<ChatMessage>,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of ChatPage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConversationCopyWith<$Res> get conversation {
  
  return $ConversationCopyWith<$Res>(_self.conversation, (value) {
    return _then(_self.copyWith(conversation: value));
  });
}
}


/// @nodoc
mixin _$IceServer {

 List<String> get urls; String? get username; String? get credential;
/// Create a copy of IceServer
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$IceServerCopyWith<IceServer> get copyWith => _$IceServerCopyWithImpl<IceServer>(this as IceServer, _$identity);

  /// Serializes this IceServer to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as IceServer;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is IceServer&&const DeepCollectionEquality().equals(other.urls, _this.urls)&&(identical(other.username, _this.username) || other.username == _this.username)&&(identical(other.credential, _this.credential) || other.credential == _this.credential));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as IceServer;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.urls),_this.username,_this.credential);
}

@override
String toString() {
  final _this = this as IceServer;
  return 'IceServer(urls: ${_this.urls}, username: ${_this.username}, credential: ${_this.credential})';
}


}

/// @nodoc
abstract mixin class $IceServerCopyWith<$Res>  {
  factory $IceServerCopyWith(IceServer value, $Res Function(IceServer) _then) = _$IceServerCopyWithImpl;
@useResult
$Res call({
 List<String> urls, String? username, String? credential
});




}
/// @nodoc
class _$IceServerCopyWithImpl<$Res>
    implements $IceServerCopyWith<$Res> {
  _$IceServerCopyWithImpl(this._self, this._then);

  final IceServer _self;
  final $Res Function(IceServer) _then;

/// Create a copy of IceServer
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? urls = null,Object? username = freezed,Object? credential = freezed,}) {
  return _then(IceServer(
urls: null == urls ? _self.urls : urls // ignore: cast_nullable_to_non_nullable
as List<String>,username: freezed == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String?,credential: freezed == credential ? _self.credential : credential // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [IceServer].
extension IceServerPatterns on IceServer {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _IceServer value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _IceServer() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _IceServer value)  $default,){
final _that = this;
switch (_that) {
case _IceServer():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _IceServer value)?  $default,){
final _that = this;
switch (_that) {
case _IceServer() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<String> urls,  String? username,  String? credential)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _IceServer() when $default != null:
return $default(_that.urls,_that.username,_that.credential);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<String> urls,  String? username,  String? credential)  $default,) {final _that = this;
switch (_that) {
case _IceServer():
return $default(_that.urls,_that.username,_that.credential);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<String> urls,  String? username,  String? credential)?  $default,) {final _that = this;
switch (_that) {
case _IceServer() when $default != null:
return $default(_that.urls,_that.username,_that.credential);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _IceServer implements IceServer {
  const _IceServer({ List<String> urls = const <String>[], this.username, this.credential}): _urls = urls;
  factory _IceServer.fromJson(Map<String, dynamic> json) => _$IceServerFromJson(json);

 final  List<String> _urls;
@override@JsonKey() List<String> get urls {
  if (_urls is EqualUnmodifiableListView) return _urls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_urls);
}

@override final  String? username;
@override final  String? credential;

/// Create a copy of IceServer
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$IceServerCopyWith<_IceServer> get copyWith => __$IceServerCopyWithImpl<_IceServer>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$IceServerToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _IceServer&&const DeepCollectionEquality().equals(other.urls, _urls)&&(identical(other.username, username) || other.username == username)&&(identical(other.credential, credential) || other.credential == credential));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_urls),username,credential);
}

@override
String toString() {
    return 'IceServer(urls: $urls, username: $username, credential: $credential)';
}


}

/// @nodoc
abstract mixin class _$IceServerCopyWith<$Res> implements $IceServerCopyWith<$Res> {
  factory _$IceServerCopyWith(_IceServer value, $Res Function(_IceServer) _then) = __$IceServerCopyWithImpl;
@override @useResult
$Res call({
 List<String> urls, String? username, String? credential
});




}
/// @nodoc
class __$IceServerCopyWithImpl<$Res>
    implements _$IceServerCopyWith<$Res> {
  __$IceServerCopyWithImpl(this._self, this._then);

  final _IceServer _self;
  final $Res Function(_IceServer) _then;

/// Create a copy of IceServer
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? urls = null,Object? username = freezed,Object? credential = freezed,}) {
  return _then(_IceServer(
urls: null == urls ? _self._urls : urls // ignore: cast_nullable_to_non_nullable
as List<String>,username: freezed == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String?,credential: freezed == credential ? _self.credential : credential // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$ChatSettings {

 bool get translation; List<IceServer> get iceServers;@JsonKey(name: 'edit_window_s') int get editWindowSeconds;@JsonKey(name: 'max_voice_s') int get maxVoiceSeconds; List<String> get reactions;
/// Create a copy of ChatSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatSettingsCopyWith<ChatSettings> get copyWith => _$ChatSettingsCopyWithImpl<ChatSettings>(this as ChatSettings, _$identity);

  /// Serializes this ChatSettings to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChatSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatSettings&&(identical(other.translation, _this.translation) || other.translation == _this.translation)&&const DeepCollectionEquality().equals(other.iceServers, _this.iceServers)&&(identical(other.editWindowSeconds, _this.editWindowSeconds) || other.editWindowSeconds == _this.editWindowSeconds)&&(identical(other.maxVoiceSeconds, _this.maxVoiceSeconds) || other.maxVoiceSeconds == _this.maxVoiceSeconds)&&const DeepCollectionEquality().equals(other.reactions, _this.reactions));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChatSettings;
  return Object.hash(runtimeType,_this.translation,const DeepCollectionEquality().hash(_this.iceServers),_this.editWindowSeconds,_this.maxVoiceSeconds,const DeepCollectionEquality().hash(_this.reactions));
}

@override
String toString() {
  final _this = this as ChatSettings;
  return 'ChatSettings(translation: ${_this.translation}, iceServers: ${_this.iceServers}, editWindowSeconds: ${_this.editWindowSeconds}, maxVoiceSeconds: ${_this.maxVoiceSeconds}, reactions: ${_this.reactions})';
}


}

/// @nodoc
abstract mixin class $ChatSettingsCopyWith<$Res>  {
  factory $ChatSettingsCopyWith(ChatSettings value, $Res Function(ChatSettings) _then) = _$ChatSettingsCopyWithImpl;
@useResult
$Res call({
 bool translation, List<IceServer> iceServers,@JsonKey(name: 'edit_window_s') int editWindowSeconds,@JsonKey(name: 'max_voice_s') int maxVoiceSeconds, List<String> reactions
});




}
/// @nodoc
class _$ChatSettingsCopyWithImpl<$Res>
    implements $ChatSettingsCopyWith<$Res> {
  _$ChatSettingsCopyWithImpl(this._self, this._then);

  final ChatSettings _self;
  final $Res Function(ChatSettings) _then;

/// Create a copy of ChatSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? translation = null,Object? iceServers = null,Object? editWindowSeconds = null,Object? maxVoiceSeconds = null,Object? reactions = null,}) {
  return _then(ChatSettings(
translation: null == translation ? _self.translation : translation // ignore: cast_nullable_to_non_nullable
as bool,iceServers: null == iceServers ? _self.iceServers : iceServers // ignore: cast_nullable_to_non_nullable
as List<IceServer>,editWindowSeconds: null == editWindowSeconds ? _self.editWindowSeconds : editWindowSeconds // ignore: cast_nullable_to_non_nullable
as int,maxVoiceSeconds: null == maxVoiceSeconds ? _self.maxVoiceSeconds : maxVoiceSeconds // ignore: cast_nullable_to_non_nullable
as int,reactions: null == reactions ? _self.reactions : reactions // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatSettings].
extension ChatSettingsPatterns on ChatSettings {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatSettings value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatSettings() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatSettings value)  $default,){
final _that = this;
switch (_that) {
case _ChatSettings():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatSettings value)?  $default,){
final _that = this;
switch (_that) {
case _ChatSettings() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool translation,  List<IceServer> iceServers, @JsonKey(name: 'edit_window_s')  int editWindowSeconds, @JsonKey(name: 'max_voice_s')  int maxVoiceSeconds,  List<String> reactions)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatSettings() when $default != null:
return $default(_that.translation,_that.iceServers,_that.editWindowSeconds,_that.maxVoiceSeconds,_that.reactions);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool translation,  List<IceServer> iceServers, @JsonKey(name: 'edit_window_s')  int editWindowSeconds, @JsonKey(name: 'max_voice_s')  int maxVoiceSeconds,  List<String> reactions)  $default,) {final _that = this;
switch (_that) {
case _ChatSettings():
return $default(_that.translation,_that.iceServers,_that.editWindowSeconds,_that.maxVoiceSeconds,_that.reactions);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool translation,  List<IceServer> iceServers, @JsonKey(name: 'edit_window_s')  int editWindowSeconds, @JsonKey(name: 'max_voice_s')  int maxVoiceSeconds,  List<String> reactions)?  $default,) {final _that = this;
switch (_that) {
case _ChatSettings() when $default != null:
return $default(_that.translation,_that.iceServers,_that.editWindowSeconds,_that.maxVoiceSeconds,_that.reactions);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatSettings implements ChatSettings {
  const _ChatSettings({this.translation = false,  List<IceServer> iceServers = const <IceServer>[], @JsonKey(name: 'edit_window_s') this.editWindowSeconds = 300, @JsonKey(name: 'max_voice_s') this.maxVoiceSeconds = 120,  List<String> reactions = defaultReactions}): _iceServers = iceServers,_reactions = reactions;
  factory _ChatSettings.fromJson(Map<String, dynamic> json) => _$ChatSettingsFromJson(json);

@override@JsonKey() final  bool translation;
 final  List<IceServer> _iceServers;
@override@JsonKey() List<IceServer> get iceServers {
  if (_iceServers is EqualUnmodifiableListView) return _iceServers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_iceServers);
}

@override@JsonKey(name: 'edit_window_s') final  int editWindowSeconds;
@override@JsonKey(name: 'max_voice_s') final  int maxVoiceSeconds;
 final  List<String> _reactions;
@override@JsonKey() List<String> get reactions {
  if (_reactions is EqualUnmodifiableListView) return _reactions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_reactions);
}


/// Create a copy of ChatSettings
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatSettingsCopyWith<_ChatSettings> get copyWith => __$ChatSettingsCopyWithImpl<_ChatSettings>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatSettingsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatSettings&&(identical(other.translation, translation) || other.translation == translation)&&const DeepCollectionEquality().equals(other.iceServers, _iceServers)&&(identical(other.editWindowSeconds, editWindowSeconds) || other.editWindowSeconds == editWindowSeconds)&&(identical(other.maxVoiceSeconds, maxVoiceSeconds) || other.maxVoiceSeconds == maxVoiceSeconds)&&const DeepCollectionEquality().equals(other.reactions, _reactions));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,translation,const DeepCollectionEquality().hash(_iceServers),editWindowSeconds,maxVoiceSeconds,const DeepCollectionEquality().hash(_reactions));
}

@override
String toString() {
    return 'ChatSettings(translation: $translation, iceServers: $iceServers, editWindowSeconds: $editWindowSeconds, maxVoiceSeconds: $maxVoiceSeconds, reactions: $reactions)';
}


}

/// @nodoc
abstract mixin class _$ChatSettingsCopyWith<$Res> implements $ChatSettingsCopyWith<$Res> {
  factory _$ChatSettingsCopyWith(_ChatSettings value, $Res Function(_ChatSettings) _then) = __$ChatSettingsCopyWithImpl;
@override @useResult
$Res call({
 bool translation, List<IceServer> iceServers,@JsonKey(name: 'edit_window_s') int editWindowSeconds,@JsonKey(name: 'max_voice_s') int maxVoiceSeconds, List<String> reactions
});




}
/// @nodoc
class __$ChatSettingsCopyWithImpl<$Res>
    implements _$ChatSettingsCopyWith<$Res> {
  __$ChatSettingsCopyWithImpl(this._self, this._then);

  final _ChatSettings _self;
  final $Res Function(_ChatSettings) _then;

/// Create a copy of ChatSettings
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? translation = null,Object? iceServers = null,Object? editWindowSeconds = null,Object? maxVoiceSeconds = null,Object? reactions = null,}) {
  return _then(_ChatSettings(
translation: null == translation ? _self.translation : translation // ignore: cast_nullable_to_non_nullable
as bool,iceServers: null == iceServers ? _self._iceServers : iceServers // ignore: cast_nullable_to_non_nullable
as List<IceServer>,editWindowSeconds: null == editWindowSeconds ? _self.editWindowSeconds : editWindowSeconds // ignore: cast_nullable_to_non_nullable
as int,maxVoiceSeconds: null == maxVoiceSeconds ? _self.maxVoiceSeconds : maxVoiceSeconds // ignore: cast_nullable_to_non_nullable
as int,reactions: null == reactions ? _self._reactions : reactions // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
