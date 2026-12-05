// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'metrics.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$TurnMetrics {

 int get words; int get speakingMs; int get spanMs; int get openingLatencyMs; List<int> get pauses; int get vocalFillers; int get lexicalFillers; int get hedges; int get repetitions; List<int> get regionWordCounts; bool? get pointFirst; bool get usedExample;
/// Create a copy of TurnMetrics
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TurnMetricsCopyWith<TurnMetrics> get copyWith => _$TurnMetricsCopyWithImpl<TurnMetrics>(this as TurnMetrics, _$identity);

  /// Serializes this TurnMetrics to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as TurnMetrics;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TurnMetrics&&(identical(other.words, _this.words) || other.words == _this.words)&&(identical(other.speakingMs, _this.speakingMs) || other.speakingMs == _this.speakingMs)&&(identical(other.spanMs, _this.spanMs) || other.spanMs == _this.spanMs)&&(identical(other.openingLatencyMs, _this.openingLatencyMs) || other.openingLatencyMs == _this.openingLatencyMs)&&const DeepCollectionEquality().equals(other.pauses, _this.pauses)&&(identical(other.vocalFillers, _this.vocalFillers) || other.vocalFillers == _this.vocalFillers)&&(identical(other.lexicalFillers, _this.lexicalFillers) || other.lexicalFillers == _this.lexicalFillers)&&(identical(other.hedges, _this.hedges) || other.hedges == _this.hedges)&&(identical(other.repetitions, _this.repetitions) || other.repetitions == _this.repetitions)&&const DeepCollectionEquality().equals(other.regionWordCounts, _this.regionWordCounts)&&(identical(other.pointFirst, _this.pointFirst) || other.pointFirst == _this.pointFirst)&&(identical(other.usedExample, _this.usedExample) || other.usedExample == _this.usedExample));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as TurnMetrics;
  return Object.hash(runtimeType,_this.words,_this.speakingMs,_this.spanMs,_this.openingLatencyMs,const DeepCollectionEquality().hash(_this.pauses),_this.vocalFillers,_this.lexicalFillers,_this.hedges,_this.repetitions,const DeepCollectionEquality().hash(_this.regionWordCounts),_this.pointFirst,_this.usedExample);
}

@override
String toString() {
  final _this = this as TurnMetrics;
  return 'TurnMetrics(words: ${_this.words}, speakingMs: ${_this.speakingMs}, spanMs: ${_this.spanMs}, openingLatencyMs: ${_this.openingLatencyMs}, pauses: ${_this.pauses}, vocalFillers: ${_this.vocalFillers}, lexicalFillers: ${_this.lexicalFillers}, hedges: ${_this.hedges}, repetitions: ${_this.repetitions}, regionWordCounts: ${_this.regionWordCounts}, pointFirst: ${_this.pointFirst}, usedExample: ${_this.usedExample})';
}


}

/// @nodoc
abstract mixin class $TurnMetricsCopyWith<$Res>  {
  factory $TurnMetricsCopyWith(TurnMetrics value, $Res Function(TurnMetrics) _then) = _$TurnMetricsCopyWithImpl;
@useResult
$Res call({
 int words, int speakingMs, int spanMs, int openingLatencyMs, List<int> pauses, int vocalFillers, int lexicalFillers, int hedges, int repetitions, List<int> regionWordCounts, bool? pointFirst, bool usedExample
});




}
/// @nodoc
class _$TurnMetricsCopyWithImpl<$Res>
    implements $TurnMetricsCopyWith<$Res> {
  _$TurnMetricsCopyWithImpl(this._self, this._then);

  final TurnMetrics _self;
  final $Res Function(TurnMetrics) _then;

/// Create a copy of TurnMetrics
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? words = null,Object? speakingMs = null,Object? spanMs = null,Object? openingLatencyMs = null,Object? pauses = null,Object? vocalFillers = null,Object? lexicalFillers = null,Object? hedges = null,Object? repetitions = null,Object? regionWordCounts = null,Object? pointFirst = freezed,Object? usedExample = null,}) {
  return _then(TurnMetrics(
words: null == words ? _self.words : words // ignore: cast_nullable_to_non_nullable
as int,speakingMs: null == speakingMs ? _self.speakingMs : speakingMs // ignore: cast_nullable_to_non_nullable
as int,spanMs: null == spanMs ? _self.spanMs : spanMs // ignore: cast_nullable_to_non_nullable
as int,openingLatencyMs: null == openingLatencyMs ? _self.openingLatencyMs : openingLatencyMs // ignore: cast_nullable_to_non_nullable
as int,pauses: null == pauses ? _self.pauses : pauses // ignore: cast_nullable_to_non_nullable
as List<int>,vocalFillers: null == vocalFillers ? _self.vocalFillers : vocalFillers // ignore: cast_nullable_to_non_nullable
as int,lexicalFillers: null == lexicalFillers ? _self.lexicalFillers : lexicalFillers // ignore: cast_nullable_to_non_nullable
as int,hedges: null == hedges ? _self.hedges : hedges // ignore: cast_nullable_to_non_nullable
as int,repetitions: null == repetitions ? _self.repetitions : repetitions // ignore: cast_nullable_to_non_nullable
as int,regionWordCounts: null == regionWordCounts ? _self.regionWordCounts : regionWordCounts // ignore: cast_nullable_to_non_nullable
as List<int>,pointFirst: freezed == pointFirst ? _self.pointFirst : pointFirst // ignore: cast_nullable_to_non_nullable
as bool?,usedExample: null == usedExample ? _self.usedExample : usedExample // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [TurnMetrics].
extension TurnMetricsPatterns on TurnMetrics {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TurnMetrics value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TurnMetrics() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TurnMetrics value)  $default,){
final _that = this;
switch (_that) {
case _TurnMetrics():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TurnMetrics value)?  $default,){
final _that = this;
switch (_that) {
case _TurnMetrics() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int words,  int speakingMs,  int spanMs,  int openingLatencyMs,  List<int> pauses,  int vocalFillers,  int lexicalFillers,  int hedges,  int repetitions,  List<int> regionWordCounts,  bool? pointFirst,  bool usedExample)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TurnMetrics() when $default != null:
return $default(_that.words,_that.speakingMs,_that.spanMs,_that.openingLatencyMs,_that.pauses,_that.vocalFillers,_that.lexicalFillers,_that.hedges,_that.repetitions,_that.regionWordCounts,_that.pointFirst,_that.usedExample);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int words,  int speakingMs,  int spanMs,  int openingLatencyMs,  List<int> pauses,  int vocalFillers,  int lexicalFillers,  int hedges,  int repetitions,  List<int> regionWordCounts,  bool? pointFirst,  bool usedExample)  $default,) {final _that = this;
switch (_that) {
case _TurnMetrics():
return $default(_that.words,_that.speakingMs,_that.spanMs,_that.openingLatencyMs,_that.pauses,_that.vocalFillers,_that.lexicalFillers,_that.hedges,_that.repetitions,_that.regionWordCounts,_that.pointFirst,_that.usedExample);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int words,  int speakingMs,  int spanMs,  int openingLatencyMs,  List<int> pauses,  int vocalFillers,  int lexicalFillers,  int hedges,  int repetitions,  List<int> regionWordCounts,  bool? pointFirst,  bool usedExample)?  $default,) {final _that = this;
switch (_that) {
case _TurnMetrics() when $default != null:
return $default(_that.words,_that.speakingMs,_that.spanMs,_that.openingLatencyMs,_that.pauses,_that.vocalFillers,_that.lexicalFillers,_that.hedges,_that.repetitions,_that.regionWordCounts,_that.pointFirst,_that.usedExample);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TurnMetrics implements TurnMetrics {
  const _TurnMetrics({required this.words, required this.speakingMs, required this.spanMs, required this.openingLatencyMs, required  List<int> pauses, required this.vocalFillers, required this.lexicalFillers, required this.hedges, required this.repetitions, required  List<int> regionWordCounts, this.pointFirst, required this.usedExample}): _pauses = pauses,_regionWordCounts = regionWordCounts;
  factory _TurnMetrics.fromJson(Map<String, dynamic> json) => _$TurnMetricsFromJson(json);

@override final  int words;
@override final  int speakingMs;
@override final  int spanMs;
@override final  int openingLatencyMs;
 final  List<int> _pauses;
@override List<int> get pauses {
  if (_pauses is EqualUnmodifiableListView) return _pauses;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_pauses);
}

@override final  int vocalFillers;
@override final  int lexicalFillers;
@override final  int hedges;
@override final  int repetitions;
 final  List<int> _regionWordCounts;
@override List<int> get regionWordCounts {
  if (_regionWordCounts is EqualUnmodifiableListView) return _regionWordCounts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_regionWordCounts);
}

@override final  bool? pointFirst;
@override final  bool usedExample;

/// Create a copy of TurnMetrics
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TurnMetricsCopyWith<_TurnMetrics> get copyWith => __$TurnMetricsCopyWithImpl<_TurnMetrics>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TurnMetricsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TurnMetrics&&(identical(other.words, words) || other.words == words)&&(identical(other.speakingMs, speakingMs) || other.speakingMs == speakingMs)&&(identical(other.spanMs, spanMs) || other.spanMs == spanMs)&&(identical(other.openingLatencyMs, openingLatencyMs) || other.openingLatencyMs == openingLatencyMs)&&const DeepCollectionEquality().equals(other.pauses, _pauses)&&(identical(other.vocalFillers, vocalFillers) || other.vocalFillers == vocalFillers)&&(identical(other.lexicalFillers, lexicalFillers) || other.lexicalFillers == lexicalFillers)&&(identical(other.hedges, hedges) || other.hedges == hedges)&&(identical(other.repetitions, repetitions) || other.repetitions == repetitions)&&const DeepCollectionEquality().equals(other.regionWordCounts, _regionWordCounts)&&(identical(other.pointFirst, pointFirst) || other.pointFirst == pointFirst)&&(identical(other.usedExample, usedExample) || other.usedExample == usedExample));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,words,speakingMs,spanMs,openingLatencyMs,const DeepCollectionEquality().hash(_pauses),vocalFillers,lexicalFillers,hedges,repetitions,const DeepCollectionEquality().hash(_regionWordCounts),pointFirst,usedExample);
}

@override
String toString() {
    return 'TurnMetrics(words: $words, speakingMs: $speakingMs, spanMs: $spanMs, openingLatencyMs: $openingLatencyMs, pauses: $pauses, vocalFillers: $vocalFillers, lexicalFillers: $lexicalFillers, hedges: $hedges, repetitions: $repetitions, regionWordCounts: $regionWordCounts, pointFirst: $pointFirst, usedExample: $usedExample)';
}


}

/// @nodoc
abstract mixin class _$TurnMetricsCopyWith<$Res> implements $TurnMetricsCopyWith<$Res> {
  factory _$TurnMetricsCopyWith(_TurnMetrics value, $Res Function(_TurnMetrics) _then) = __$TurnMetricsCopyWithImpl;
@override @useResult
$Res call({
 int words, int speakingMs, int spanMs, int openingLatencyMs, List<int> pauses, int vocalFillers, int lexicalFillers, int hedges, int repetitions, List<int> regionWordCounts, bool? pointFirst, bool usedExample
});




}
/// @nodoc
class __$TurnMetricsCopyWithImpl<$Res>
    implements _$TurnMetricsCopyWith<$Res> {
  __$TurnMetricsCopyWithImpl(this._self, this._then);

  final _TurnMetrics _self;
  final $Res Function(_TurnMetrics) _then;

/// Create a copy of TurnMetrics
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? words = null,Object? speakingMs = null,Object? spanMs = null,Object? openingLatencyMs = null,Object? pauses = null,Object? vocalFillers = null,Object? lexicalFillers = null,Object? hedges = null,Object? repetitions = null,Object? regionWordCounts = null,Object? pointFirst = freezed,Object? usedExample = null,}) {
  return _then(_TurnMetrics(
words: null == words ? _self.words : words // ignore: cast_nullable_to_non_nullable
as int,speakingMs: null == speakingMs ? _self.speakingMs : speakingMs // ignore: cast_nullable_to_non_nullable
as int,spanMs: null == spanMs ? _self.spanMs : spanMs // ignore: cast_nullable_to_non_nullable
as int,openingLatencyMs: null == openingLatencyMs ? _self.openingLatencyMs : openingLatencyMs // ignore: cast_nullable_to_non_nullable
as int,pauses: null == pauses ? _self._pauses : pauses // ignore: cast_nullable_to_non_nullable
as List<int>,vocalFillers: null == vocalFillers ? _self.vocalFillers : vocalFillers // ignore: cast_nullable_to_non_nullable
as int,lexicalFillers: null == lexicalFillers ? _self.lexicalFillers : lexicalFillers // ignore: cast_nullable_to_non_nullable
as int,hedges: null == hedges ? _self.hedges : hedges // ignore: cast_nullable_to_non_nullable
as int,repetitions: null == repetitions ? _self.repetitions : repetitions // ignore: cast_nullable_to_non_nullable
as int,regionWordCounts: null == regionWordCounts ? _self._regionWordCounts : regionWordCounts // ignore: cast_nullable_to_non_nullable
as List<int>,pointFirst: freezed == pointFirst ? _self.pointFirst : pointFirst // ignore: cast_nullable_to_non_nullable
as bool?,usedExample: null == usedExample ? _self.usedExample : usedExample // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$SessionMetrics {

 int get turns; int get words; int get speakingMs; double get wpm; double get pausesPerMin; double get longPausesPerMin; double get fillersPer100; double get hedgesPer100; double get repetitionsPer100; double get meanAnswerSec; int get maxRegionWords; double get leadWithPointRate; double get exampleRate; double get mattr; double get intensifiersPer100; double get talkShare;
/// Create a copy of SessionMetrics
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SessionMetricsCopyWith<SessionMetrics> get copyWith => _$SessionMetricsCopyWithImpl<SessionMetrics>(this as SessionMetrics, _$identity);

  /// Serializes this SessionMetrics to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SessionMetrics;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionMetrics&&(identical(other.turns, _this.turns) || other.turns == _this.turns)&&(identical(other.words, _this.words) || other.words == _this.words)&&(identical(other.speakingMs, _this.speakingMs) || other.speakingMs == _this.speakingMs)&&(identical(other.wpm, _this.wpm) || other.wpm == _this.wpm)&&(identical(other.pausesPerMin, _this.pausesPerMin) || other.pausesPerMin == _this.pausesPerMin)&&(identical(other.longPausesPerMin, _this.longPausesPerMin) || other.longPausesPerMin == _this.longPausesPerMin)&&(identical(other.fillersPer100, _this.fillersPer100) || other.fillersPer100 == _this.fillersPer100)&&(identical(other.hedgesPer100, _this.hedgesPer100) || other.hedgesPer100 == _this.hedgesPer100)&&(identical(other.repetitionsPer100, _this.repetitionsPer100) || other.repetitionsPer100 == _this.repetitionsPer100)&&(identical(other.meanAnswerSec, _this.meanAnswerSec) || other.meanAnswerSec == _this.meanAnswerSec)&&(identical(other.maxRegionWords, _this.maxRegionWords) || other.maxRegionWords == _this.maxRegionWords)&&(identical(other.leadWithPointRate, _this.leadWithPointRate) || other.leadWithPointRate == _this.leadWithPointRate)&&(identical(other.exampleRate, _this.exampleRate) || other.exampleRate == _this.exampleRate)&&(identical(other.mattr, _this.mattr) || other.mattr == _this.mattr)&&(identical(other.intensifiersPer100, _this.intensifiersPer100) || other.intensifiersPer100 == _this.intensifiersPer100)&&(identical(other.talkShare, _this.talkShare) || other.talkShare == _this.talkShare));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SessionMetrics;
  return Object.hash(runtimeType,_this.turns,_this.words,_this.speakingMs,_this.wpm,_this.pausesPerMin,_this.longPausesPerMin,_this.fillersPer100,_this.hedgesPer100,_this.repetitionsPer100,_this.meanAnswerSec,_this.maxRegionWords,_this.leadWithPointRate,_this.exampleRate,_this.mattr,_this.intensifiersPer100,_this.talkShare);
}

@override
String toString() {
  final _this = this as SessionMetrics;
  return 'SessionMetrics(turns: ${_this.turns}, words: ${_this.words}, speakingMs: ${_this.speakingMs}, wpm: ${_this.wpm}, pausesPerMin: ${_this.pausesPerMin}, longPausesPerMin: ${_this.longPausesPerMin}, fillersPer100: ${_this.fillersPer100}, hedgesPer100: ${_this.hedgesPer100}, repetitionsPer100: ${_this.repetitionsPer100}, meanAnswerSec: ${_this.meanAnswerSec}, maxRegionWords: ${_this.maxRegionWords}, leadWithPointRate: ${_this.leadWithPointRate}, exampleRate: ${_this.exampleRate}, mattr: ${_this.mattr}, intensifiersPer100: ${_this.intensifiersPer100}, talkShare: ${_this.talkShare})';
}


}

/// @nodoc
abstract mixin class $SessionMetricsCopyWith<$Res>  {
  factory $SessionMetricsCopyWith(SessionMetrics value, $Res Function(SessionMetrics) _then) = _$SessionMetricsCopyWithImpl;
@useResult
$Res call({
 int turns, int words, int speakingMs, double wpm, double pausesPerMin, double longPausesPerMin, double fillersPer100, double hedgesPer100, double repetitionsPer100, double meanAnswerSec, int maxRegionWords, double leadWithPointRate, double exampleRate, double mattr, double intensifiersPer100, double talkShare
});




}
/// @nodoc
class _$SessionMetricsCopyWithImpl<$Res>
    implements $SessionMetricsCopyWith<$Res> {
  _$SessionMetricsCopyWithImpl(this._self, this._then);

  final SessionMetrics _self;
  final $Res Function(SessionMetrics) _then;

/// Create a copy of SessionMetrics
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? turns = null,Object? words = null,Object? speakingMs = null,Object? wpm = null,Object? pausesPerMin = null,Object? longPausesPerMin = null,Object? fillersPer100 = null,Object? hedgesPer100 = null,Object? repetitionsPer100 = null,Object? meanAnswerSec = null,Object? maxRegionWords = null,Object? leadWithPointRate = null,Object? exampleRate = null,Object? mattr = null,Object? intensifiersPer100 = null,Object? talkShare = null,}) {
  return _then(SessionMetrics(
turns: null == turns ? _self.turns : turns // ignore: cast_nullable_to_non_nullable
as int,words: null == words ? _self.words : words // ignore: cast_nullable_to_non_nullable
as int,speakingMs: null == speakingMs ? _self.speakingMs : speakingMs // ignore: cast_nullable_to_non_nullable
as int,wpm: null == wpm ? _self.wpm : wpm // ignore: cast_nullable_to_non_nullable
as double,pausesPerMin: null == pausesPerMin ? _self.pausesPerMin : pausesPerMin // ignore: cast_nullable_to_non_nullable
as double,longPausesPerMin: null == longPausesPerMin ? _self.longPausesPerMin : longPausesPerMin // ignore: cast_nullable_to_non_nullable
as double,fillersPer100: null == fillersPer100 ? _self.fillersPer100 : fillersPer100 // ignore: cast_nullable_to_non_nullable
as double,hedgesPer100: null == hedgesPer100 ? _self.hedgesPer100 : hedgesPer100 // ignore: cast_nullable_to_non_nullable
as double,repetitionsPer100: null == repetitionsPer100 ? _self.repetitionsPer100 : repetitionsPer100 // ignore: cast_nullable_to_non_nullable
as double,meanAnswerSec: null == meanAnswerSec ? _self.meanAnswerSec : meanAnswerSec // ignore: cast_nullable_to_non_nullable
as double,maxRegionWords: null == maxRegionWords ? _self.maxRegionWords : maxRegionWords // ignore: cast_nullable_to_non_nullable
as int,leadWithPointRate: null == leadWithPointRate ? _self.leadWithPointRate : leadWithPointRate // ignore: cast_nullable_to_non_nullable
as double,exampleRate: null == exampleRate ? _self.exampleRate : exampleRate // ignore: cast_nullable_to_non_nullable
as double,mattr: null == mattr ? _self.mattr : mattr // ignore: cast_nullable_to_non_nullable
as double,intensifiersPer100: null == intensifiersPer100 ? _self.intensifiersPer100 : intensifiersPer100 // ignore: cast_nullable_to_non_nullable
as double,talkShare: null == talkShare ? _self.talkShare : talkShare // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [SessionMetrics].
extension SessionMetricsPatterns on SessionMetrics {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SessionMetrics value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SessionMetrics() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SessionMetrics value)  $default,){
final _that = this;
switch (_that) {
case _SessionMetrics():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SessionMetrics value)?  $default,){
final _that = this;
switch (_that) {
case _SessionMetrics() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int turns,  int words,  int speakingMs,  double wpm,  double pausesPerMin,  double longPausesPerMin,  double fillersPer100,  double hedgesPer100,  double repetitionsPer100,  double meanAnswerSec,  int maxRegionWords,  double leadWithPointRate,  double exampleRate,  double mattr,  double intensifiersPer100,  double talkShare)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SessionMetrics() when $default != null:
return $default(_that.turns,_that.words,_that.speakingMs,_that.wpm,_that.pausesPerMin,_that.longPausesPerMin,_that.fillersPer100,_that.hedgesPer100,_that.repetitionsPer100,_that.meanAnswerSec,_that.maxRegionWords,_that.leadWithPointRate,_that.exampleRate,_that.mattr,_that.intensifiersPer100,_that.talkShare);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int turns,  int words,  int speakingMs,  double wpm,  double pausesPerMin,  double longPausesPerMin,  double fillersPer100,  double hedgesPer100,  double repetitionsPer100,  double meanAnswerSec,  int maxRegionWords,  double leadWithPointRate,  double exampleRate,  double mattr,  double intensifiersPer100,  double talkShare)  $default,) {final _that = this;
switch (_that) {
case _SessionMetrics():
return $default(_that.turns,_that.words,_that.speakingMs,_that.wpm,_that.pausesPerMin,_that.longPausesPerMin,_that.fillersPer100,_that.hedgesPer100,_that.repetitionsPer100,_that.meanAnswerSec,_that.maxRegionWords,_that.leadWithPointRate,_that.exampleRate,_that.mattr,_that.intensifiersPer100,_that.talkShare);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int turns,  int words,  int speakingMs,  double wpm,  double pausesPerMin,  double longPausesPerMin,  double fillersPer100,  double hedgesPer100,  double repetitionsPer100,  double meanAnswerSec,  int maxRegionWords,  double leadWithPointRate,  double exampleRate,  double mattr,  double intensifiersPer100,  double talkShare)?  $default,) {final _that = this;
switch (_that) {
case _SessionMetrics() when $default != null:
return $default(_that.turns,_that.words,_that.speakingMs,_that.wpm,_that.pausesPerMin,_that.longPausesPerMin,_that.fillersPer100,_that.hedgesPer100,_that.repetitionsPer100,_that.meanAnswerSec,_that.maxRegionWords,_that.leadWithPointRate,_that.exampleRate,_that.mattr,_that.intensifiersPer100,_that.talkShare);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SessionMetrics implements SessionMetrics {
  const _SessionMetrics({required this.turns, required this.words, required this.speakingMs, required this.wpm, required this.pausesPerMin, required this.longPausesPerMin, required this.fillersPer100, required this.hedgesPer100, required this.repetitionsPer100, required this.meanAnswerSec, required this.maxRegionWords, required this.leadWithPointRate, required this.exampleRate, required this.mattr, required this.intensifiersPer100, required this.talkShare});
  factory _SessionMetrics.fromJson(Map<String, dynamic> json) => _$SessionMetricsFromJson(json);

@override final  int turns;
@override final  int words;
@override final  int speakingMs;
@override final  double wpm;
@override final  double pausesPerMin;
@override final  double longPausesPerMin;
@override final  double fillersPer100;
@override final  double hedgesPer100;
@override final  double repetitionsPer100;
@override final  double meanAnswerSec;
@override final  int maxRegionWords;
@override final  double leadWithPointRate;
@override final  double exampleRate;
@override final  double mattr;
@override final  double intensifiersPer100;
@override final  double talkShare;

/// Create a copy of SessionMetrics
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SessionMetricsCopyWith<_SessionMetrics> get copyWith => __$SessionMetricsCopyWithImpl<_SessionMetrics>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SessionMetricsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SessionMetrics&&(identical(other.turns, turns) || other.turns == turns)&&(identical(other.words, words) || other.words == words)&&(identical(other.speakingMs, speakingMs) || other.speakingMs == speakingMs)&&(identical(other.wpm, wpm) || other.wpm == wpm)&&(identical(other.pausesPerMin, pausesPerMin) || other.pausesPerMin == pausesPerMin)&&(identical(other.longPausesPerMin, longPausesPerMin) || other.longPausesPerMin == longPausesPerMin)&&(identical(other.fillersPer100, fillersPer100) || other.fillersPer100 == fillersPer100)&&(identical(other.hedgesPer100, hedgesPer100) || other.hedgesPer100 == hedgesPer100)&&(identical(other.repetitionsPer100, repetitionsPer100) || other.repetitionsPer100 == repetitionsPer100)&&(identical(other.meanAnswerSec, meanAnswerSec) || other.meanAnswerSec == meanAnswerSec)&&(identical(other.maxRegionWords, maxRegionWords) || other.maxRegionWords == maxRegionWords)&&(identical(other.leadWithPointRate, leadWithPointRate) || other.leadWithPointRate == leadWithPointRate)&&(identical(other.exampleRate, exampleRate) || other.exampleRate == exampleRate)&&(identical(other.mattr, mattr) || other.mattr == mattr)&&(identical(other.intensifiersPer100, intensifiersPer100) || other.intensifiersPer100 == intensifiersPer100)&&(identical(other.talkShare, talkShare) || other.talkShare == talkShare));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,turns,words,speakingMs,wpm,pausesPerMin,longPausesPerMin,fillersPer100,hedgesPer100,repetitionsPer100,meanAnswerSec,maxRegionWords,leadWithPointRate,exampleRate,mattr,intensifiersPer100,talkShare);
}

@override
String toString() {
    return 'SessionMetrics(turns: $turns, words: $words, speakingMs: $speakingMs, wpm: $wpm, pausesPerMin: $pausesPerMin, longPausesPerMin: $longPausesPerMin, fillersPer100: $fillersPer100, hedgesPer100: $hedgesPer100, repetitionsPer100: $repetitionsPer100, meanAnswerSec: $meanAnswerSec, maxRegionWords: $maxRegionWords, leadWithPointRate: $leadWithPointRate, exampleRate: $exampleRate, mattr: $mattr, intensifiersPer100: $intensifiersPer100, talkShare: $talkShare)';
}


}

/// @nodoc
abstract mixin class _$SessionMetricsCopyWith<$Res> implements $SessionMetricsCopyWith<$Res> {
  factory _$SessionMetricsCopyWith(_SessionMetrics value, $Res Function(_SessionMetrics) _then) = __$SessionMetricsCopyWithImpl;
@override @useResult
$Res call({
 int turns, int words, int speakingMs, double wpm, double pausesPerMin, double longPausesPerMin, double fillersPer100, double hedgesPer100, double repetitionsPer100, double meanAnswerSec, int maxRegionWords, double leadWithPointRate, double exampleRate, double mattr, double intensifiersPer100, double talkShare
});




}
/// @nodoc
class __$SessionMetricsCopyWithImpl<$Res>
    implements _$SessionMetricsCopyWith<$Res> {
  __$SessionMetricsCopyWithImpl(this._self, this._then);

  final _SessionMetrics _self;
  final $Res Function(_SessionMetrics) _then;

/// Create a copy of SessionMetrics
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? turns = null,Object? words = null,Object? speakingMs = null,Object? wpm = null,Object? pausesPerMin = null,Object? longPausesPerMin = null,Object? fillersPer100 = null,Object? hedgesPer100 = null,Object? repetitionsPer100 = null,Object? meanAnswerSec = null,Object? maxRegionWords = null,Object? leadWithPointRate = null,Object? exampleRate = null,Object? mattr = null,Object? intensifiersPer100 = null,Object? talkShare = null,}) {
  return _then(_SessionMetrics(
turns: null == turns ? _self.turns : turns // ignore: cast_nullable_to_non_nullable
as int,words: null == words ? _self.words : words // ignore: cast_nullable_to_non_nullable
as int,speakingMs: null == speakingMs ? _self.speakingMs : speakingMs // ignore: cast_nullable_to_non_nullable
as int,wpm: null == wpm ? _self.wpm : wpm // ignore: cast_nullable_to_non_nullable
as double,pausesPerMin: null == pausesPerMin ? _self.pausesPerMin : pausesPerMin // ignore: cast_nullable_to_non_nullable
as double,longPausesPerMin: null == longPausesPerMin ? _self.longPausesPerMin : longPausesPerMin // ignore: cast_nullable_to_non_nullable
as double,fillersPer100: null == fillersPer100 ? _self.fillersPer100 : fillersPer100 // ignore: cast_nullable_to_non_nullable
as double,hedgesPer100: null == hedgesPer100 ? _self.hedgesPer100 : hedgesPer100 // ignore: cast_nullable_to_non_nullable
as double,repetitionsPer100: null == repetitionsPer100 ? _self.repetitionsPer100 : repetitionsPer100 // ignore: cast_nullable_to_non_nullable
as double,meanAnswerSec: null == meanAnswerSec ? _self.meanAnswerSec : meanAnswerSec // ignore: cast_nullable_to_non_nullable
as double,maxRegionWords: null == maxRegionWords ? _self.maxRegionWords : maxRegionWords // ignore: cast_nullable_to_non_nullable
as int,leadWithPointRate: null == leadWithPointRate ? _self.leadWithPointRate : leadWithPointRate // ignore: cast_nullable_to_non_nullable
as double,exampleRate: null == exampleRate ? _self.exampleRate : exampleRate // ignore: cast_nullable_to_non_nullable
as double,mattr: null == mattr ? _self.mattr : mattr // ignore: cast_nullable_to_non_nullable
as double,intensifiersPer100: null == intensifiersPer100 ? _self.intensifiersPer100 : intensifiersPer100 // ignore: cast_nullable_to_non_nullable
as double,talkShare: null == talkShare ? _self.talkShare : talkShare // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}


/// @nodoc
mixin _$FluencyFlags {

 int get syllables; double? get soundRepetitionsPer100Syll; int? get acousticFillers; bool get shown;
/// Create a copy of FluencyFlags
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FluencyFlagsCopyWith<FluencyFlags> get copyWith => _$FluencyFlagsCopyWithImpl<FluencyFlags>(this as FluencyFlags, _$identity);

  /// Serializes this FluencyFlags to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as FluencyFlags;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FluencyFlags&&(identical(other.syllables, _this.syllables) || other.syllables == _this.syllables)&&(identical(other.soundRepetitionsPer100Syll, _this.soundRepetitionsPer100Syll) || other.soundRepetitionsPer100Syll == _this.soundRepetitionsPer100Syll)&&(identical(other.acousticFillers, _this.acousticFillers) || other.acousticFillers == _this.acousticFillers)&&(identical(other.shown, _this.shown) || other.shown == _this.shown));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as FluencyFlags;
  return Object.hash(runtimeType,_this.syllables,_this.soundRepetitionsPer100Syll,_this.acousticFillers,_this.shown);
}

@override
String toString() {
  final _this = this as FluencyFlags;
  return 'FluencyFlags(syllables: ${_this.syllables}, soundRepetitionsPer100Syll: ${_this.soundRepetitionsPer100Syll}, acousticFillers: ${_this.acousticFillers}, shown: ${_this.shown})';
}


}

/// @nodoc
abstract mixin class $FluencyFlagsCopyWith<$Res>  {
  factory $FluencyFlagsCopyWith(FluencyFlags value, $Res Function(FluencyFlags) _then) = _$FluencyFlagsCopyWithImpl;
@useResult
$Res call({
 int syllables, double? soundRepetitionsPer100Syll, int? acousticFillers, bool shown
});




}
/// @nodoc
class _$FluencyFlagsCopyWithImpl<$Res>
    implements $FluencyFlagsCopyWith<$Res> {
  _$FluencyFlagsCopyWithImpl(this._self, this._then);

  final FluencyFlags _self;
  final $Res Function(FluencyFlags) _then;

/// Create a copy of FluencyFlags
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? syllables = null,Object? soundRepetitionsPer100Syll = freezed,Object? acousticFillers = freezed,Object? shown = null,}) {
  return _then(FluencyFlags(
syllables: null == syllables ? _self.syllables : syllables // ignore: cast_nullable_to_non_nullable
as int,soundRepetitionsPer100Syll: freezed == soundRepetitionsPer100Syll ? _self.soundRepetitionsPer100Syll : soundRepetitionsPer100Syll // ignore: cast_nullable_to_non_nullable
as double?,acousticFillers: freezed == acousticFillers ? _self.acousticFillers : acousticFillers // ignore: cast_nullable_to_non_nullable
as int?,shown: null == shown ? _self.shown : shown // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [FluencyFlags].
extension FluencyFlagsPatterns on FluencyFlags {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FluencyFlags value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FluencyFlags() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FluencyFlags value)  $default,){
final _that = this;
switch (_that) {
case _FluencyFlags():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FluencyFlags value)?  $default,){
final _that = this;
switch (_that) {
case _FluencyFlags() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int syllables,  double? soundRepetitionsPer100Syll,  int? acousticFillers,  bool shown)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FluencyFlags() when $default != null:
return $default(_that.syllables,_that.soundRepetitionsPer100Syll,_that.acousticFillers,_that.shown);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int syllables,  double? soundRepetitionsPer100Syll,  int? acousticFillers,  bool shown)  $default,) {final _that = this;
switch (_that) {
case _FluencyFlags():
return $default(_that.syllables,_that.soundRepetitionsPer100Syll,_that.acousticFillers,_that.shown);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int syllables,  double? soundRepetitionsPer100Syll,  int? acousticFillers,  bool shown)?  $default,) {final _that = this;
switch (_that) {
case _FluencyFlags() when $default != null:
return $default(_that.syllables,_that.soundRepetitionsPer100Syll,_that.acousticFillers,_that.shown);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FluencyFlags implements FluencyFlags {
  const _FluencyFlags({required this.syllables, this.soundRepetitionsPer100Syll, this.acousticFillers, required this.shown});
  factory _FluencyFlags.fromJson(Map<String, dynamic> json) => _$FluencyFlagsFromJson(json);

@override final  int syllables;
@override final  double? soundRepetitionsPer100Syll;
@override final  int? acousticFillers;
@override final  bool shown;

/// Create a copy of FluencyFlags
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FluencyFlagsCopyWith<_FluencyFlags> get copyWith => __$FluencyFlagsCopyWithImpl<_FluencyFlags>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FluencyFlagsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FluencyFlags&&(identical(other.syllables, syllables) || other.syllables == syllables)&&(identical(other.soundRepetitionsPer100Syll, soundRepetitionsPer100Syll) || other.soundRepetitionsPer100Syll == soundRepetitionsPer100Syll)&&(identical(other.acousticFillers, acousticFillers) || other.acousticFillers == acousticFillers)&&(identical(other.shown, shown) || other.shown == shown));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,syllables,soundRepetitionsPer100Syll,acousticFillers,shown);
}

@override
String toString() {
    return 'FluencyFlags(syllables: $syllables, soundRepetitionsPer100Syll: $soundRepetitionsPer100Syll, acousticFillers: $acousticFillers, shown: $shown)';
}


}

/// @nodoc
abstract mixin class _$FluencyFlagsCopyWith<$Res> implements $FluencyFlagsCopyWith<$Res> {
  factory _$FluencyFlagsCopyWith(_FluencyFlags value, $Res Function(_FluencyFlags) _then) = __$FluencyFlagsCopyWithImpl;
@override @useResult
$Res call({
 int syllables, double? soundRepetitionsPer100Syll, int? acousticFillers, bool shown
});




}
/// @nodoc
class __$FluencyFlagsCopyWithImpl<$Res>
    implements _$FluencyFlagsCopyWith<$Res> {
  __$FluencyFlagsCopyWithImpl(this._self, this._then);

  final _FluencyFlags _self;
  final $Res Function(_FluencyFlags) _then;

/// Create a copy of FluencyFlags
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? syllables = null,Object? soundRepetitionsPer100Syll = freezed,Object? acousticFillers = freezed,Object? shown = null,}) {
  return _then(_FluencyFlags(
syllables: null == syllables ? _self.syllables : syllables // ignore: cast_nullable_to_non_nullable
as int,soundRepetitionsPer100Syll: freezed == soundRepetitionsPer100Syll ? _self.soundRepetitionsPer100Syll : soundRepetitionsPer100Syll // ignore: cast_nullable_to_non_nullable
as double?,acousticFillers: freezed == acousticFillers ? _self.acousticFillers : acousticFillers // ignore: cast_nullable_to_non_nullable
as int?,shown: null == shown ? _self.shown : shown // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$Priority {

 MetricId get metric; Band get band; double get value; String get tipId;
/// Create a copy of Priority
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PriorityCopyWith<Priority> get copyWith => _$PriorityCopyWithImpl<Priority>(this as Priority, _$identity);

  /// Serializes this Priority to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Priority;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Priority&&(identical(other.metric, _this.metric) || other.metric == _this.metric)&&(identical(other.band, _this.band) || other.band == _this.band)&&(identical(other.value, _this.value) || other.value == _this.value)&&(identical(other.tipId, _this.tipId) || other.tipId == _this.tipId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Priority;
  return Object.hash(runtimeType,_this.metric,_this.band,_this.value,_this.tipId);
}

@override
String toString() {
  final _this = this as Priority;
  return 'Priority(metric: ${_this.metric}, band: ${_this.band}, value: ${_this.value}, tipId: ${_this.tipId})';
}


}

/// @nodoc
abstract mixin class $PriorityCopyWith<$Res>  {
  factory $PriorityCopyWith(Priority value, $Res Function(Priority) _then) = _$PriorityCopyWithImpl;
@useResult
$Res call({
 MetricId metric, Band band, double value, String tipId
});




}
/// @nodoc
class _$PriorityCopyWithImpl<$Res>
    implements $PriorityCopyWith<$Res> {
  _$PriorityCopyWithImpl(this._self, this._then);

  final Priority _self;
  final $Res Function(Priority) _then;

/// Create a copy of Priority
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? metric = null,Object? band = null,Object? value = null,Object? tipId = null,}) {
  return _then(Priority(
metric: null == metric ? _self.metric : metric // ignore: cast_nullable_to_non_nullable
as MetricId,band: null == band ? _self.band : band // ignore: cast_nullable_to_non_nullable
as Band,value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as double,tipId: null == tipId ? _self.tipId : tipId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [Priority].
extension PriorityPatterns on Priority {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Priority value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Priority() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Priority value)  $default,){
final _that = this;
switch (_that) {
case _Priority():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Priority value)?  $default,){
final _that = this;
switch (_that) {
case _Priority() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( MetricId metric,  Band band,  double value,  String tipId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Priority() when $default != null:
return $default(_that.metric,_that.band,_that.value,_that.tipId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( MetricId metric,  Band band,  double value,  String tipId)  $default,) {final _that = this;
switch (_that) {
case _Priority():
return $default(_that.metric,_that.band,_that.value,_that.tipId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( MetricId metric,  Band band,  double value,  String tipId)?  $default,) {final _that = this;
switch (_that) {
case _Priority() when $default != null:
return $default(_that.metric,_that.band,_that.value,_that.tipId);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Priority implements Priority {
  const _Priority({required this.metric, required this.band, required this.value, required this.tipId});
  factory _Priority.fromJson(Map<String, dynamic> json) => _$PriorityFromJson(json);

@override final  MetricId metric;
@override final  Band band;
@override final  double value;
@override final  String tipId;

/// Create a copy of Priority
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PriorityCopyWith<_Priority> get copyWith => __$PriorityCopyWithImpl<_Priority>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PriorityToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Priority&&(identical(other.metric, metric) || other.metric == metric)&&(identical(other.band, band) || other.band == band)&&(identical(other.value, value) || other.value == value)&&(identical(other.tipId, tipId) || other.tipId == tipId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,metric,band,value,tipId);
}

@override
String toString() {
    return 'Priority(metric: $metric, band: $band, value: $value, tipId: $tipId)';
}


}

/// @nodoc
abstract mixin class _$PriorityCopyWith<$Res> implements $PriorityCopyWith<$Res> {
  factory _$PriorityCopyWith(_Priority value, $Res Function(_Priority) _then) = __$PriorityCopyWithImpl;
@override @useResult
$Res call({
 MetricId metric, Band band, double value, String tipId
});




}
/// @nodoc
class __$PriorityCopyWithImpl<$Res>
    implements _$PriorityCopyWith<$Res> {
  __$PriorityCopyWithImpl(this._self, this._then);

  final _Priority _self;
  final $Res Function(_Priority) _then;

/// Create a copy of Priority
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? metric = null,Object? band = null,Object? value = null,Object? tipId = null,}) {
  return _then(_Priority(
metric: null == metric ? _self.metric : metric // ignore: cast_nullable_to_non_nullable
as MetricId,band: null == band ? _self.band : band // ignore: cast_nullable_to_non_nullable
as Band,value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as double,tipId: null == tipId ? _self.tipId : tipId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
