// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'chat_records.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ChatSessionRecord {

 int? get id; DateTime get startedAt; DateTime get endedAt; String? get topicId; String get topicTitle; Persona get persona; ChatMode get mode; String? get llmModelId; String get asrModelId; String get metricsJson; String? get flagsJson; int get analysisVersion;
/// Create a copy of ChatSessionRecord
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatSessionRecordCopyWith<ChatSessionRecord> get copyWith => _$ChatSessionRecordCopyWithImpl<ChatSessionRecord>(this as ChatSessionRecord, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ChatSessionRecord;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatSessionRecord&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.startedAt, _this.startedAt) || other.startedAt == _this.startedAt)&&(identical(other.endedAt, _this.endedAt) || other.endedAt == _this.endedAt)&&(identical(other.topicId, _this.topicId) || other.topicId == _this.topicId)&&(identical(other.topicTitle, _this.topicTitle) || other.topicTitle == _this.topicTitle)&&(identical(other.persona, _this.persona) || other.persona == _this.persona)&&(identical(other.mode, _this.mode) || other.mode == _this.mode)&&(identical(other.llmModelId, _this.llmModelId) || other.llmModelId == _this.llmModelId)&&(identical(other.asrModelId, _this.asrModelId) || other.asrModelId == _this.asrModelId)&&(identical(other.metricsJson, _this.metricsJson) || other.metricsJson == _this.metricsJson)&&(identical(other.flagsJson, _this.flagsJson) || other.flagsJson == _this.flagsJson)&&(identical(other.analysisVersion, _this.analysisVersion) || other.analysisVersion == _this.analysisVersion));
}


@override
int get hashCode {
  final _this = this as ChatSessionRecord;
  return Object.hash(runtimeType,_this.id,_this.startedAt,_this.endedAt,_this.topicId,_this.topicTitle,_this.persona,_this.mode,_this.llmModelId,_this.asrModelId,_this.metricsJson,_this.flagsJson,_this.analysisVersion);
}

@override
String toString() {
  final _this = this as ChatSessionRecord;
  return 'ChatSessionRecord(id: ${_this.id}, startedAt: ${_this.startedAt}, endedAt: ${_this.endedAt}, topicId: ${_this.topicId}, topicTitle: ${_this.topicTitle}, persona: ${_this.persona}, mode: ${_this.mode}, llmModelId: ${_this.llmModelId}, asrModelId: ${_this.asrModelId}, metricsJson: ${_this.metricsJson}, flagsJson: ${_this.flagsJson}, analysisVersion: ${_this.analysisVersion})';
}


}

/// @nodoc
abstract mixin class $ChatSessionRecordCopyWith<$Res>  {
  factory $ChatSessionRecordCopyWith(ChatSessionRecord value, $Res Function(ChatSessionRecord) _then) = _$ChatSessionRecordCopyWithImpl;
@useResult
$Res call({
 int? id, DateTime startedAt, DateTime endedAt, String? topicId, String topicTitle, Persona persona, ChatMode mode, String? llmModelId, String asrModelId, String metricsJson, String? flagsJson, int analysisVersion
});




}
/// @nodoc
class _$ChatSessionRecordCopyWithImpl<$Res>
    implements $ChatSessionRecordCopyWith<$Res> {
  _$ChatSessionRecordCopyWithImpl(this._self, this._then);

  final ChatSessionRecord _self;
  final $Res Function(ChatSessionRecord) _then;

/// Create a copy of ChatSessionRecord
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? startedAt = null,Object? endedAt = null,Object? topicId = freezed,Object? topicTitle = null,Object? persona = null,Object? mode = null,Object? llmModelId = freezed,Object? asrModelId = null,Object? metricsJson = null,Object? flagsJson = freezed,Object? analysisVersion = null,}) {
  return _then(ChatSessionRecord(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int?,startedAt: null == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime,endedAt: null == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as DateTime,topicId: freezed == topicId ? _self.topicId : topicId // ignore: cast_nullable_to_non_nullable
as String?,topicTitle: null == topicTitle ? _self.topicTitle : topicTitle // ignore: cast_nullable_to_non_nullable
as String,persona: null == persona ? _self.persona : persona // ignore: cast_nullable_to_non_nullable
as Persona,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ChatMode,llmModelId: freezed == llmModelId ? _self.llmModelId : llmModelId // ignore: cast_nullable_to_non_nullable
as String?,asrModelId: null == asrModelId ? _self.asrModelId : asrModelId // ignore: cast_nullable_to_non_nullable
as String,metricsJson: null == metricsJson ? _self.metricsJson : metricsJson // ignore: cast_nullable_to_non_nullable
as String,flagsJson: freezed == flagsJson ? _self.flagsJson : flagsJson // ignore: cast_nullable_to_non_nullable
as String?,analysisVersion: null == analysisVersion ? _self.analysisVersion : analysisVersion // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatSessionRecord].
extension ChatSessionRecordPatterns on ChatSessionRecord {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatSessionRecord value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatSessionRecord() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatSessionRecord value)  $default,){
final _that = this;
switch (_that) {
case _ChatSessionRecord():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatSessionRecord value)?  $default,){
final _that = this;
switch (_that) {
case _ChatSessionRecord() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int? id,  DateTime startedAt,  DateTime endedAt,  String? topicId,  String topicTitle,  Persona persona,  ChatMode mode,  String? llmModelId,  String asrModelId,  String metricsJson,  String? flagsJson,  int analysisVersion)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatSessionRecord() when $default != null:
return $default(_that.id,_that.startedAt,_that.endedAt,_that.topicId,_that.topicTitle,_that.persona,_that.mode,_that.llmModelId,_that.asrModelId,_that.metricsJson,_that.flagsJson,_that.analysisVersion);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int? id,  DateTime startedAt,  DateTime endedAt,  String? topicId,  String topicTitle,  Persona persona,  ChatMode mode,  String? llmModelId,  String asrModelId,  String metricsJson,  String? flagsJson,  int analysisVersion)  $default,) {final _that = this;
switch (_that) {
case _ChatSessionRecord():
return $default(_that.id,_that.startedAt,_that.endedAt,_that.topicId,_that.topicTitle,_that.persona,_that.mode,_that.llmModelId,_that.asrModelId,_that.metricsJson,_that.flagsJson,_that.analysisVersion);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int? id,  DateTime startedAt,  DateTime endedAt,  String? topicId,  String topicTitle,  Persona persona,  ChatMode mode,  String? llmModelId,  String asrModelId,  String metricsJson,  String? flagsJson,  int analysisVersion)?  $default,) {final _that = this;
switch (_that) {
case _ChatSessionRecord() when $default != null:
return $default(_that.id,_that.startedAt,_that.endedAt,_that.topicId,_that.topicTitle,_that.persona,_that.mode,_that.llmModelId,_that.asrModelId,_that.metricsJson,_that.flagsJson,_that.analysisVersion);case _:
  return null;

}
}

}

/// @nodoc


class _ChatSessionRecord implements ChatSessionRecord {
  const _ChatSessionRecord({this.id, required this.startedAt, required this.endedAt, this.topicId, required this.topicTitle, required this.persona, required this.mode, this.llmModelId, required this.asrModelId, required this.metricsJson, this.flagsJson, required this.analysisVersion});
  

@override final  int? id;
@override final  DateTime startedAt;
@override final  DateTime endedAt;
@override final  String? topicId;
@override final  String topicTitle;
@override final  Persona persona;
@override final  ChatMode mode;
@override final  String? llmModelId;
@override final  String asrModelId;
@override final  String metricsJson;
@override final  String? flagsJson;
@override final  int analysisVersion;

/// Create a copy of ChatSessionRecord
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatSessionRecordCopyWith<_ChatSessionRecord> get copyWith => __$ChatSessionRecordCopyWithImpl<_ChatSessionRecord>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatSessionRecord&&(identical(other.id, id) || other.id == id)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.endedAt, endedAt) || other.endedAt == endedAt)&&(identical(other.topicId, topicId) || other.topicId == topicId)&&(identical(other.topicTitle, topicTitle) || other.topicTitle == topicTitle)&&(identical(other.persona, persona) || other.persona == persona)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.llmModelId, llmModelId) || other.llmModelId == llmModelId)&&(identical(other.asrModelId, asrModelId) || other.asrModelId == asrModelId)&&(identical(other.metricsJson, metricsJson) || other.metricsJson == metricsJson)&&(identical(other.flagsJson, flagsJson) || other.flagsJson == flagsJson)&&(identical(other.analysisVersion, analysisVersion) || other.analysisVersion == analysisVersion));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,startedAt,endedAt,topicId,topicTitle,persona,mode,llmModelId,asrModelId,metricsJson,flagsJson,analysisVersion);
}

@override
String toString() {
    return 'ChatSessionRecord(id: $id, startedAt: $startedAt, endedAt: $endedAt, topicId: $topicId, topicTitle: $topicTitle, persona: $persona, mode: $mode, llmModelId: $llmModelId, asrModelId: $asrModelId, metricsJson: $metricsJson, flagsJson: $flagsJson, analysisVersion: $analysisVersion)';
}


}

/// @nodoc
abstract mixin class _$ChatSessionRecordCopyWith<$Res> implements $ChatSessionRecordCopyWith<$Res> {
  factory _$ChatSessionRecordCopyWith(_ChatSessionRecord value, $Res Function(_ChatSessionRecord) _then) = __$ChatSessionRecordCopyWithImpl;
@override @useResult
$Res call({
 int? id, DateTime startedAt, DateTime endedAt, String? topicId, String topicTitle, Persona persona, ChatMode mode, String? llmModelId, String asrModelId, String metricsJson, String? flagsJson, int analysisVersion
});




}
/// @nodoc
class __$ChatSessionRecordCopyWithImpl<$Res>
    implements _$ChatSessionRecordCopyWith<$Res> {
  __$ChatSessionRecordCopyWithImpl(this._self, this._then);

  final _ChatSessionRecord _self;
  final $Res Function(_ChatSessionRecord) _then;

/// Create a copy of ChatSessionRecord
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? startedAt = null,Object? endedAt = null,Object? topicId = freezed,Object? topicTitle = null,Object? persona = null,Object? mode = null,Object? llmModelId = freezed,Object? asrModelId = null,Object? metricsJson = null,Object? flagsJson = freezed,Object? analysisVersion = null,}) {
  return _then(_ChatSessionRecord(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int?,startedAt: null == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime,endedAt: null == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as DateTime,topicId: freezed == topicId ? _self.topicId : topicId // ignore: cast_nullable_to_non_nullable
as String?,topicTitle: null == topicTitle ? _self.topicTitle : topicTitle // ignore: cast_nullable_to_non_nullable
as String,persona: null == persona ? _self.persona : persona // ignore: cast_nullable_to_non_nullable
as Persona,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ChatMode,llmModelId: freezed == llmModelId ? _self.llmModelId : llmModelId // ignore: cast_nullable_to_non_nullable
as String?,asrModelId: null == asrModelId ? _self.asrModelId : asrModelId // ignore: cast_nullable_to_non_nullable
as String,metricsJson: null == metricsJson ? _self.metricsJson : metricsJson // ignore: cast_nullable_to_non_nullable
as String,flagsJson: freezed == flagsJson ? _self.flagsJson : flagsJson // ignore: cast_nullable_to_non_nullable
as String?,analysisVersion: null == analysisVersion ? _self.analysisVersion : analysisVersion // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$ChatTurnRecord {

 ChatRole get role; String get body; int get offsetMs; int get durationMs; String? get regionsJson; String? get metricsJson;
/// Create a copy of ChatTurnRecord
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatTurnRecordCopyWith<ChatTurnRecord> get copyWith => _$ChatTurnRecordCopyWithImpl<ChatTurnRecord>(this as ChatTurnRecord, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ChatTurnRecord;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatTurnRecord&&(identical(other.role, _this.role) || other.role == _this.role)&&(identical(other.body, _this.body) || other.body == _this.body)&&(identical(other.offsetMs, _this.offsetMs) || other.offsetMs == _this.offsetMs)&&(identical(other.durationMs, _this.durationMs) || other.durationMs == _this.durationMs)&&(identical(other.regionsJson, _this.regionsJson) || other.regionsJson == _this.regionsJson)&&(identical(other.metricsJson, _this.metricsJson) || other.metricsJson == _this.metricsJson));
}


@override
int get hashCode {
  final _this = this as ChatTurnRecord;
  return Object.hash(runtimeType,_this.role,_this.body,_this.offsetMs,_this.durationMs,_this.regionsJson,_this.metricsJson);
}

@override
String toString() {
  final _this = this as ChatTurnRecord;
  return 'ChatTurnRecord(role: ${_this.role}, body: ${_this.body}, offsetMs: ${_this.offsetMs}, durationMs: ${_this.durationMs}, regionsJson: ${_this.regionsJson}, metricsJson: ${_this.metricsJson})';
}


}

/// @nodoc
abstract mixin class $ChatTurnRecordCopyWith<$Res>  {
  factory $ChatTurnRecordCopyWith(ChatTurnRecord value, $Res Function(ChatTurnRecord) _then) = _$ChatTurnRecordCopyWithImpl;
@useResult
$Res call({
 ChatRole role, String body, int offsetMs, int durationMs, String? regionsJson, String? metricsJson
});




}
/// @nodoc
class _$ChatTurnRecordCopyWithImpl<$Res>
    implements $ChatTurnRecordCopyWith<$Res> {
  _$ChatTurnRecordCopyWithImpl(this._self, this._then);

  final ChatTurnRecord _self;
  final $Res Function(ChatTurnRecord) _then;

/// Create a copy of ChatTurnRecord
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? role = null,Object? body = null,Object? offsetMs = null,Object? durationMs = null,Object? regionsJson = freezed,Object? metricsJson = freezed,}) {
  return _then(ChatTurnRecord(
role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ChatRole,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,offsetMs: null == offsetMs ? _self.offsetMs : offsetMs // ignore: cast_nullable_to_non_nullable
as int,durationMs: null == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int,regionsJson: freezed == regionsJson ? _self.regionsJson : regionsJson // ignore: cast_nullable_to_non_nullable
as String?,metricsJson: freezed == metricsJson ? _self.metricsJson : metricsJson // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatTurnRecord].
extension ChatTurnRecordPatterns on ChatTurnRecord {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatTurnRecord value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatTurnRecord() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatTurnRecord value)  $default,){
final _that = this;
switch (_that) {
case _ChatTurnRecord():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatTurnRecord value)?  $default,){
final _that = this;
switch (_that) {
case _ChatTurnRecord() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ChatRole role,  String body,  int offsetMs,  int durationMs,  String? regionsJson,  String? metricsJson)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatTurnRecord() when $default != null:
return $default(_that.role,_that.body,_that.offsetMs,_that.durationMs,_that.regionsJson,_that.metricsJson);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ChatRole role,  String body,  int offsetMs,  int durationMs,  String? regionsJson,  String? metricsJson)  $default,) {final _that = this;
switch (_that) {
case _ChatTurnRecord():
return $default(_that.role,_that.body,_that.offsetMs,_that.durationMs,_that.regionsJson,_that.metricsJson);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ChatRole role,  String body,  int offsetMs,  int durationMs,  String? regionsJson,  String? metricsJson)?  $default,) {final _that = this;
switch (_that) {
case _ChatTurnRecord() when $default != null:
return $default(_that.role,_that.body,_that.offsetMs,_that.durationMs,_that.regionsJson,_that.metricsJson);case _:
  return null;

}
}

}

/// @nodoc


class _ChatTurnRecord implements ChatTurnRecord {
  const _ChatTurnRecord({required this.role, required this.body, required this.offsetMs, required this.durationMs, this.regionsJson, this.metricsJson});
  

@override final  ChatRole role;
@override final  String body;
@override final  int offsetMs;
@override final  int durationMs;
@override final  String? regionsJson;
@override final  String? metricsJson;

/// Create a copy of ChatTurnRecord
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatTurnRecordCopyWith<_ChatTurnRecord> get copyWith => __$ChatTurnRecordCopyWithImpl<_ChatTurnRecord>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatTurnRecord&&(identical(other.role, role) || other.role == role)&&(identical(other.body, body) || other.body == body)&&(identical(other.offsetMs, offsetMs) || other.offsetMs == offsetMs)&&(identical(other.durationMs, durationMs) || other.durationMs == durationMs)&&(identical(other.regionsJson, regionsJson) || other.regionsJson == regionsJson)&&(identical(other.metricsJson, metricsJson) || other.metricsJson == metricsJson));
}


@override
int get hashCode {
    return Object.hash(runtimeType,role,body,offsetMs,durationMs,regionsJson,metricsJson);
}

@override
String toString() {
    return 'ChatTurnRecord(role: $role, body: $body, offsetMs: $offsetMs, durationMs: $durationMs, regionsJson: $regionsJson, metricsJson: $metricsJson)';
}


}

/// @nodoc
abstract mixin class _$ChatTurnRecordCopyWith<$Res> implements $ChatTurnRecordCopyWith<$Res> {
  factory _$ChatTurnRecordCopyWith(_ChatTurnRecord value, $Res Function(_ChatTurnRecord) _then) = __$ChatTurnRecordCopyWithImpl;
@override @useResult
$Res call({
 ChatRole role, String body, int offsetMs, int durationMs, String? regionsJson, String? metricsJson
});




}
/// @nodoc
class __$ChatTurnRecordCopyWithImpl<$Res>
    implements _$ChatTurnRecordCopyWith<$Res> {
  __$ChatTurnRecordCopyWithImpl(this._self, this._then);

  final _ChatTurnRecord _self;
  final $Res Function(_ChatTurnRecord) _then;

/// Create a copy of ChatTurnRecord
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? role = null,Object? body = null,Object? offsetMs = null,Object? durationMs = null,Object? regionsJson = freezed,Object? metricsJson = freezed,}) {
  return _then(_ChatTurnRecord(
role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ChatRole,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,offsetMs: null == offsetMs ? _self.offsetMs : offsetMs // ignore: cast_nullable_to_non_nullable
as int,durationMs: null == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int,regionsJson: freezed == regionsJson ? _self.regionsJson : regionsJson // ignore: cast_nullable_to_non_nullable
as String?,metricsJson: freezed == metricsJson ? _self.metricsJson : metricsJson // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
