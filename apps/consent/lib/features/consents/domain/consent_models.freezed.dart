// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'consent_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ProcedurePlaceholders {

 String? get tooth; String? get area;
/// Create a copy of ProcedurePlaceholders
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProcedurePlaceholdersCopyWith<ProcedurePlaceholders> get copyWith => _$ProcedurePlaceholdersCopyWithImpl<ProcedurePlaceholders>(this as ProcedurePlaceholders, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ProcedurePlaceholders;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProcedurePlaceholders&&(identical(other.tooth, _this.tooth) || other.tooth == _this.tooth)&&(identical(other.area, _this.area) || other.area == _this.area));
}


@override
int get hashCode {
  final _this = this as ProcedurePlaceholders;
  return Object.hash(runtimeType,_this.tooth,_this.area);
}

@override
String toString() {
  final _this = this as ProcedurePlaceholders;
  return 'ProcedurePlaceholders(tooth: ${_this.tooth}, area: ${_this.area})';
}


}

/// @nodoc
abstract mixin class $ProcedurePlaceholdersCopyWith<$Res>  {
  factory $ProcedurePlaceholdersCopyWith(ProcedurePlaceholders value, $Res Function(ProcedurePlaceholders) _then) = _$ProcedurePlaceholdersCopyWithImpl;
@useResult
$Res call({
 String? tooth, String? area
});




}
/// @nodoc
class _$ProcedurePlaceholdersCopyWithImpl<$Res>
    implements $ProcedurePlaceholdersCopyWith<$Res> {
  _$ProcedurePlaceholdersCopyWithImpl(this._self, this._then);

  final ProcedurePlaceholders _self;
  final $Res Function(ProcedurePlaceholders) _then;

/// Create a copy of ProcedurePlaceholders
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? tooth = freezed,Object? area = freezed,}) {
  return _then(ProcedurePlaceholders(
tooth: freezed == tooth ? _self.tooth : tooth // ignore: cast_nullable_to_non_nullable
as String?,area: freezed == area ? _self.area : area // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [ProcedurePlaceholders].
extension ProcedurePlaceholdersPatterns on ProcedurePlaceholders {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProcedurePlaceholders value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProcedurePlaceholders() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProcedurePlaceholders value)  $default,){
final _that = this;
switch (_that) {
case _ProcedurePlaceholders():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProcedurePlaceholders value)?  $default,){
final _that = this;
switch (_that) {
case _ProcedurePlaceholders() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? tooth,  String? area)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProcedurePlaceholders() when $default != null:
return $default(_that.tooth,_that.area);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? tooth,  String? area)  $default,) {final _that = this;
switch (_that) {
case _ProcedurePlaceholders():
return $default(_that.tooth,_that.area);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? tooth,  String? area)?  $default,) {final _that = this;
switch (_that) {
case _ProcedurePlaceholders() when $default != null:
return $default(_that.tooth,_that.area);case _:
  return null;

}
}

}

/// @nodoc


class _ProcedurePlaceholders extends ProcedurePlaceholders {
  const _ProcedurePlaceholders({this.tooth, this.area}): super._();
  

@override final  String? tooth;
@override final  String? area;

/// Create a copy of ProcedurePlaceholders
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProcedurePlaceholdersCopyWith<_ProcedurePlaceholders> get copyWith => __$ProcedurePlaceholdersCopyWithImpl<_ProcedurePlaceholders>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProcedurePlaceholders&&(identical(other.tooth, tooth) || other.tooth == tooth)&&(identical(other.area, area) || other.area == area));
}


@override
int get hashCode {
    return Object.hash(runtimeType,tooth,area);
}

@override
String toString() {
    return 'ProcedurePlaceholders(tooth: $tooth, area: $area)';
}


}

/// @nodoc
abstract mixin class _$ProcedurePlaceholdersCopyWith<$Res> implements $ProcedurePlaceholdersCopyWith<$Res> {
  factory _$ProcedurePlaceholdersCopyWith(_ProcedurePlaceholders value, $Res Function(_ProcedurePlaceholders) _then) = __$ProcedurePlaceholdersCopyWithImpl;
@override @useResult
$Res call({
 String? tooth, String? area
});




}
/// @nodoc
class __$ProcedurePlaceholdersCopyWithImpl<$Res>
    implements _$ProcedurePlaceholdersCopyWith<$Res> {
  __$ProcedurePlaceholdersCopyWithImpl(this._self, this._then);

  final _ProcedurePlaceholders _self;
  final $Res Function(_ProcedurePlaceholders) _then;

/// Create a copy of ProcedurePlaceholders
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? tooth = freezed,Object? area = freezed,}) {
  return _then(_ProcedurePlaceholders(
tooth: freezed == tooth ? _self.tooth : tooth // ignore: cast_nullable_to_non_nullable
as String?,area: freezed == area ? _self.area : area // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$FieldAnswer {

 List<String> get options; bool get otherChosen; String get other; String get text;
/// Create a copy of FieldAnswer
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FieldAnswerCopyWith<FieldAnswer> get copyWith => _$FieldAnswerCopyWithImpl<FieldAnswer>(this as FieldAnswer, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as FieldAnswer;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FieldAnswer&&const DeepCollectionEquality().equals(other.options, _this.options)&&(identical(other.otherChosen, _this.otherChosen) || other.otherChosen == _this.otherChosen)&&(identical(other.other, _this.other) || other.other == _this.other)&&(identical(other.text, _this.text) || other.text == _this.text));
}


@override
int get hashCode {
  final _this = this as FieldAnswer;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.options),_this.otherChosen,_this.other,_this.text);
}

@override
String toString() {
  final _this = this as FieldAnswer;
  return 'FieldAnswer(options: ${_this.options}, otherChosen: ${_this.otherChosen}, other: ${_this.other}, text: ${_this.text})';
}


}

/// @nodoc
abstract mixin class $FieldAnswerCopyWith<$Res>  {
  factory $FieldAnswerCopyWith(FieldAnswer value, $Res Function(FieldAnswer) _then) = _$FieldAnswerCopyWithImpl;
@useResult
$Res call({
 List<String> options, bool otherChosen, String other, String text
});




}
/// @nodoc
class _$FieldAnswerCopyWithImpl<$Res>
    implements $FieldAnswerCopyWith<$Res> {
  _$FieldAnswerCopyWithImpl(this._self, this._then);

  final FieldAnswer _self;
  final $Res Function(FieldAnswer) _then;

/// Create a copy of FieldAnswer
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? options = null,Object? otherChosen = null,Object? other = null,Object? text = null,}) {
  return _then(FieldAnswer(
options: null == options ? _self.options : options // ignore: cast_nullable_to_non_nullable
as List<String>,otherChosen: null == otherChosen ? _self.otherChosen : otherChosen // ignore: cast_nullable_to_non_nullable
as bool,other: null == other ? _self.other : other // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [FieldAnswer].
extension FieldAnswerPatterns on FieldAnswer {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FieldAnswer value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FieldAnswer() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FieldAnswer value)  $default,){
final _that = this;
switch (_that) {
case _FieldAnswer():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FieldAnswer value)?  $default,){
final _that = this;
switch (_that) {
case _FieldAnswer() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<String> options,  bool otherChosen,  String other,  String text)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FieldAnswer() when $default != null:
return $default(_that.options,_that.otherChosen,_that.other,_that.text);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<String> options,  bool otherChosen,  String other,  String text)  $default,) {final _that = this;
switch (_that) {
case _FieldAnswer():
return $default(_that.options,_that.otherChosen,_that.other,_that.text);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<String> options,  bool otherChosen,  String other,  String text)?  $default,) {final _that = this;
switch (_that) {
case _FieldAnswer() when $default != null:
return $default(_that.options,_that.otherChosen,_that.other,_that.text);case _:
  return null;

}
}

}

/// @nodoc


class _FieldAnswer extends FieldAnswer {
  const _FieldAnswer({ List<String> options = const <String>[], this.otherChosen = false, this.other = '', this.text = ''}): _options = options,super._();
  

 final  List<String> _options;
@override@JsonKey() List<String> get options {
  if (_options is EqualUnmodifiableListView) return _options;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_options);
}

@override@JsonKey() final  bool otherChosen;
@override@JsonKey() final  String other;
@override@JsonKey() final  String text;

/// Create a copy of FieldAnswer
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FieldAnswerCopyWith<_FieldAnswer> get copyWith => __$FieldAnswerCopyWithImpl<_FieldAnswer>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FieldAnswer&&const DeepCollectionEquality().equals(other.options, _options)&&(identical(other.otherChosen, otherChosen) || other.otherChosen == otherChosen)&&(identical(other.other, this.other) || other.other == this.other)&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_options),otherChosen,other,text);
}

@override
String toString() {
    return 'FieldAnswer(options: $options, otherChosen: $otherChosen, other: $other, text: $text)';
}


}

/// @nodoc
abstract mixin class _$FieldAnswerCopyWith<$Res> implements $FieldAnswerCopyWith<$Res> {
  factory _$FieldAnswerCopyWith(_FieldAnswer value, $Res Function(_FieldAnswer) _then) = __$FieldAnswerCopyWithImpl;
@override @useResult
$Res call({
 List<String> options, bool otherChosen, String other, String text
});




}
/// @nodoc
class __$FieldAnswerCopyWithImpl<$Res>
    implements _$FieldAnswerCopyWith<$Res> {
  __$FieldAnswerCopyWithImpl(this._self, this._then);

  final _FieldAnswer _self;
  final $Res Function(_FieldAnswer) _then;

/// Create a copy of FieldAnswer
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? options = null,Object? otherChosen = null,Object? other = null,Object? text = null,}) {
  return _then(_FieldAnswer(
options: null == options ? _self._options : options // ignore: cast_nullable_to_non_nullable
as List<String>,otherChosen: null == otherChosen ? _self.otherChosen : otherChosen // ignore: cast_nullable_to_non_nullable
as bool,other: null == other ? _self.other : other // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$NewConsentProcedure {

 String get procedureId; ProcedurePlaceholders get placeholders;/// The answers to the template's fields, already in the request's shape (`{key: answer}`); sent when not empty.
 Map<String, Object?> get fields;
/// Create a copy of NewConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NewConsentProcedureCopyWith<NewConsentProcedure> get copyWith => _$NewConsentProcedureCopyWithImpl<NewConsentProcedure>(this as NewConsentProcedure, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as NewConsentProcedure;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NewConsentProcedure&&(identical(other.procedureId, _this.procedureId) || other.procedureId == _this.procedureId)&&(identical(other.placeholders, _this.placeholders) || other.placeholders == _this.placeholders)&&const DeepCollectionEquality().equals(other.fields, _this.fields));
}


@override
int get hashCode {
  final _this = this as NewConsentProcedure;
  return Object.hash(runtimeType,_this.procedureId,_this.placeholders,const DeepCollectionEquality().hash(_this.fields));
}

@override
String toString() {
  final _this = this as NewConsentProcedure;
  return 'NewConsentProcedure(procedureId: ${_this.procedureId}, placeholders: ${_this.placeholders}, fields: ${_this.fields})';
}


}

/// @nodoc
abstract mixin class $NewConsentProcedureCopyWith<$Res>  {
  factory $NewConsentProcedureCopyWith(NewConsentProcedure value, $Res Function(NewConsentProcedure) _then) = _$NewConsentProcedureCopyWithImpl;
@useResult
$Res call({
 String procedureId, ProcedurePlaceholders placeholders, Map<String, Object?> fields
});


$ProcedurePlaceholdersCopyWith<$Res> get placeholders;

}
/// @nodoc
class _$NewConsentProcedureCopyWithImpl<$Res>
    implements $NewConsentProcedureCopyWith<$Res> {
  _$NewConsentProcedureCopyWithImpl(this._self, this._then);

  final NewConsentProcedure _self;
  final $Res Function(NewConsentProcedure) _then;

/// Create a copy of NewConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? procedureId = null,Object? placeholders = null,Object? fields = null,}) {
  return _then(NewConsentProcedure(
procedureId: null == procedureId ? _self.procedureId : procedureId // ignore: cast_nullable_to_non_nullable
as String,placeholders: null == placeholders ? _self.placeholders : placeholders // ignore: cast_nullable_to_non_nullable
as ProcedurePlaceholders,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of NewConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProcedurePlaceholdersCopyWith<$Res> get placeholders {
  
  return $ProcedurePlaceholdersCopyWith<$Res>(_self.placeholders, (value) {
    return _then(_self.copyWith(placeholders: value));
  });
}
}


/// Adds pattern-matching-related methods to [NewConsentProcedure].
extension NewConsentProcedurePatterns on NewConsentProcedure {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NewConsentProcedure value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NewConsentProcedure() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NewConsentProcedure value)  $default,){
final _that = this;
switch (_that) {
case _NewConsentProcedure():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NewConsentProcedure value)?  $default,){
final _that = this;
switch (_that) {
case _NewConsentProcedure() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String procedureId,  ProcedurePlaceholders placeholders,  Map<String, Object?> fields)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NewConsentProcedure() when $default != null:
return $default(_that.procedureId,_that.placeholders,_that.fields);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String procedureId,  ProcedurePlaceholders placeholders,  Map<String, Object?> fields)  $default,) {final _that = this;
switch (_that) {
case _NewConsentProcedure():
return $default(_that.procedureId,_that.placeholders,_that.fields);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String procedureId,  ProcedurePlaceholders placeholders,  Map<String, Object?> fields)?  $default,) {final _that = this;
switch (_that) {
case _NewConsentProcedure() when $default != null:
return $default(_that.procedureId,_that.placeholders,_that.fields);case _:
  return null;

}
}

}

/// @nodoc


class _NewConsentProcedure extends NewConsentProcedure {
  const _NewConsentProcedure({required this.procedureId, this.placeholders = const ProcedurePlaceholders(),  Map<String, Object?> fields = const <String, Object?>{}}): _fields = fields,super._();
  

@override final  String procedureId;
@override@JsonKey() final  ProcedurePlaceholders placeholders;
/// The answers to the template's fields, already in the request's shape (`{key: answer}`); sent when not empty.
 final  Map<String, Object?> _fields;
/// The answers to the template's fields, already in the request's shape (`{key: answer}`); sent when not empty.
@override@JsonKey() Map<String, Object?> get fields {
  if (_fields is EqualUnmodifiableMapView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_fields);
}


/// Create a copy of NewConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NewConsentProcedureCopyWith<_NewConsentProcedure> get copyWith => __$NewConsentProcedureCopyWithImpl<_NewConsentProcedure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NewConsentProcedure&&(identical(other.procedureId, procedureId) || other.procedureId == procedureId)&&(identical(other.placeholders, placeholders) || other.placeholders == placeholders)&&const DeepCollectionEquality().equals(other.fields, _fields));
}


@override
int get hashCode {
    return Object.hash(runtimeType,procedureId,placeholders,const DeepCollectionEquality().hash(_fields));
}

@override
String toString() {
    return 'NewConsentProcedure(procedureId: $procedureId, placeholders: $placeholders, fields: $fields)';
}


}

/// @nodoc
abstract mixin class _$NewConsentProcedureCopyWith<$Res> implements $NewConsentProcedureCopyWith<$Res> {
  factory _$NewConsentProcedureCopyWith(_NewConsentProcedure value, $Res Function(_NewConsentProcedure) _then) = __$NewConsentProcedureCopyWithImpl;
@override @useResult
$Res call({
 String procedureId, ProcedurePlaceholders placeholders, Map<String, Object?> fields
});


@override $ProcedurePlaceholdersCopyWith<$Res> get placeholders;

}
/// @nodoc
class __$NewConsentProcedureCopyWithImpl<$Res>
    implements _$NewConsentProcedureCopyWith<$Res> {
  __$NewConsentProcedureCopyWithImpl(this._self, this._then);

  final _NewConsentProcedure _self;
  final $Res Function(_NewConsentProcedure) _then;

/// Create a copy of NewConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? procedureId = null,Object? placeholders = null,Object? fields = null,}) {
  return _then(_NewConsentProcedure(
procedureId: null == procedureId ? _self.procedureId : procedureId // ignore: cast_nullable_to_non_nullable
as String,placeholders: null == placeholders ? _self.placeholders : placeholders // ignore: cast_nullable_to_non_nullable
as ProcedurePlaceholders,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}

/// Create a copy of NewConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProcedurePlaceholdersCopyWith<$Res> get placeholders {
  
  return $ProcedurePlaceholdersCopyWith<$Res>(_self.placeholders, (value) {
    return _then(_self.copyWith(placeholders: value));
  });
}
}

/// @nodoc
mixin _$NewConsent {

 String get patientId; ConsentKind get kind; String? get generalTemplateId; List<NewConsentProcedure> get procedures; bool get localAnaesthesia; bool get radiography; bool get gaPlanned; bool get isMinor; LanguageLayout get languageLayout; String get identitySource; String? get ocrJobId;/// «تم التحقق من وثيقة الهوية» was ticked in the patient step (§9.2): sent only when true.
 bool get idDocumentChecked;/// «القسم / الوحدة / Dept.» of the form's header, trimmed; sent only when given.
 String? get department;/// A general consent's answers to its template's fields, in the request's shape (`{key: answer}`); sent when not
/// empty, and only with a general consent.
 Map<String, Object?> get fields;
/// Create a copy of NewConsent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NewConsentCopyWith<NewConsent> get copyWith => _$NewConsentCopyWithImpl<NewConsent>(this as NewConsent, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as NewConsent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NewConsent&&(identical(other.patientId, _this.patientId) || other.patientId == _this.patientId)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.generalTemplateId, _this.generalTemplateId) || other.generalTemplateId == _this.generalTemplateId)&&const DeepCollectionEquality().equals(other.procedures, _this.procedures)&&(identical(other.localAnaesthesia, _this.localAnaesthesia) || other.localAnaesthesia == _this.localAnaesthesia)&&(identical(other.radiography, _this.radiography) || other.radiography == _this.radiography)&&(identical(other.gaPlanned, _this.gaPlanned) || other.gaPlanned == _this.gaPlanned)&&(identical(other.isMinor, _this.isMinor) || other.isMinor == _this.isMinor)&&(identical(other.languageLayout, _this.languageLayout) || other.languageLayout == _this.languageLayout)&&(identical(other.identitySource, _this.identitySource) || other.identitySource == _this.identitySource)&&(identical(other.ocrJobId, _this.ocrJobId) || other.ocrJobId == _this.ocrJobId)&&(identical(other.idDocumentChecked, _this.idDocumentChecked) || other.idDocumentChecked == _this.idDocumentChecked)&&(identical(other.department, _this.department) || other.department == _this.department)&&const DeepCollectionEquality().equals(other.fields, _this.fields));
}


@override
int get hashCode {
  final _this = this as NewConsent;
  return Object.hash(runtimeType,_this.patientId,_this.kind,_this.generalTemplateId,const DeepCollectionEquality().hash(_this.procedures),_this.localAnaesthesia,_this.radiography,_this.gaPlanned,_this.isMinor,_this.languageLayout,_this.identitySource,_this.ocrJobId,_this.idDocumentChecked,_this.department,const DeepCollectionEquality().hash(_this.fields));
}

@override
String toString() {
  final _this = this as NewConsent;
  return 'NewConsent(patientId: ${_this.patientId}, kind: ${_this.kind}, generalTemplateId: ${_this.generalTemplateId}, procedures: ${_this.procedures}, localAnaesthesia: ${_this.localAnaesthesia}, radiography: ${_this.radiography}, gaPlanned: ${_this.gaPlanned}, isMinor: ${_this.isMinor}, languageLayout: ${_this.languageLayout}, identitySource: ${_this.identitySource}, ocrJobId: ${_this.ocrJobId}, idDocumentChecked: ${_this.idDocumentChecked}, department: ${_this.department}, fields: ${_this.fields})';
}


}

/// @nodoc
abstract mixin class $NewConsentCopyWith<$Res>  {
  factory $NewConsentCopyWith(NewConsent value, $Res Function(NewConsent) _then) = _$NewConsentCopyWithImpl;
@useResult
$Res call({
 String patientId, ConsentKind kind, String? generalTemplateId, List<NewConsentProcedure> procedures, bool localAnaesthesia, bool radiography, bool gaPlanned, bool isMinor, LanguageLayout languageLayout, String identitySource, String? ocrJobId, bool idDocumentChecked, String? department, Map<String, Object?> fields
});




}
/// @nodoc
class _$NewConsentCopyWithImpl<$Res>
    implements $NewConsentCopyWith<$Res> {
  _$NewConsentCopyWithImpl(this._self, this._then);

  final NewConsent _self;
  final $Res Function(NewConsent) _then;

/// Create a copy of NewConsent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? patientId = null,Object? kind = null,Object? generalTemplateId = freezed,Object? procedures = null,Object? localAnaesthesia = null,Object? radiography = null,Object? gaPlanned = null,Object? isMinor = null,Object? languageLayout = null,Object? identitySource = null,Object? ocrJobId = freezed,Object? idDocumentChecked = null,Object? department = freezed,Object? fields = null,}) {
  return _then(NewConsent(
patientId: null == patientId ? _self.patientId : patientId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ConsentKind,generalTemplateId: freezed == generalTemplateId ? _self.generalTemplateId : generalTemplateId // ignore: cast_nullable_to_non_nullable
as String?,procedures: null == procedures ? _self.procedures : procedures // ignore: cast_nullable_to_non_nullable
as List<NewConsentProcedure>,localAnaesthesia: null == localAnaesthesia ? _self.localAnaesthesia : localAnaesthesia // ignore: cast_nullable_to_non_nullable
as bool,radiography: null == radiography ? _self.radiography : radiography // ignore: cast_nullable_to_non_nullable
as bool,gaPlanned: null == gaPlanned ? _self.gaPlanned : gaPlanned // ignore: cast_nullable_to_non_nullable
as bool,isMinor: null == isMinor ? _self.isMinor : isMinor // ignore: cast_nullable_to_non_nullable
as bool,languageLayout: null == languageLayout ? _self.languageLayout : languageLayout // ignore: cast_nullable_to_non_nullable
as LanguageLayout,identitySource: null == identitySource ? _self.identitySource : identitySource // ignore: cast_nullable_to_non_nullable
as String,ocrJobId: freezed == ocrJobId ? _self.ocrJobId : ocrJobId // ignore: cast_nullable_to_non_nullable
as String?,idDocumentChecked: null == idDocumentChecked ? _self.idDocumentChecked : idDocumentChecked // ignore: cast_nullable_to_non_nullable
as bool,department: freezed == department ? _self.department : department // ignore: cast_nullable_to_non_nullable
as String?,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}

}


/// Adds pattern-matching-related methods to [NewConsent].
extension NewConsentPatterns on NewConsent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NewConsent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NewConsent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NewConsent value)  $default,){
final _that = this;
switch (_that) {
case _NewConsent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NewConsent value)?  $default,){
final _that = this;
switch (_that) {
case _NewConsent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String patientId,  ConsentKind kind,  String? generalTemplateId,  List<NewConsentProcedure> procedures,  bool localAnaesthesia,  bool radiography,  bool gaPlanned,  bool isMinor,  LanguageLayout languageLayout,  String identitySource,  String? ocrJobId,  bool idDocumentChecked,  String? department,  Map<String, Object?> fields)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NewConsent() when $default != null:
return $default(_that.patientId,_that.kind,_that.generalTemplateId,_that.procedures,_that.localAnaesthesia,_that.radiography,_that.gaPlanned,_that.isMinor,_that.languageLayout,_that.identitySource,_that.ocrJobId,_that.idDocumentChecked,_that.department,_that.fields);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String patientId,  ConsentKind kind,  String? generalTemplateId,  List<NewConsentProcedure> procedures,  bool localAnaesthesia,  bool radiography,  bool gaPlanned,  bool isMinor,  LanguageLayout languageLayout,  String identitySource,  String? ocrJobId,  bool idDocumentChecked,  String? department,  Map<String, Object?> fields)  $default,) {final _that = this;
switch (_that) {
case _NewConsent():
return $default(_that.patientId,_that.kind,_that.generalTemplateId,_that.procedures,_that.localAnaesthesia,_that.radiography,_that.gaPlanned,_that.isMinor,_that.languageLayout,_that.identitySource,_that.ocrJobId,_that.idDocumentChecked,_that.department,_that.fields);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String patientId,  ConsentKind kind,  String? generalTemplateId,  List<NewConsentProcedure> procedures,  bool localAnaesthesia,  bool radiography,  bool gaPlanned,  bool isMinor,  LanguageLayout languageLayout,  String identitySource,  String? ocrJobId,  bool idDocumentChecked,  String? department,  Map<String, Object?> fields)?  $default,) {final _that = this;
switch (_that) {
case _NewConsent() when $default != null:
return $default(_that.patientId,_that.kind,_that.generalTemplateId,_that.procedures,_that.localAnaesthesia,_that.radiography,_that.gaPlanned,_that.isMinor,_that.languageLayout,_that.identitySource,_that.ocrJobId,_that.idDocumentChecked,_that.department,_that.fields);case _:
  return null;

}
}

}

/// @nodoc


class _NewConsent extends NewConsent {
  const _NewConsent({required this.patientId, this.kind = ConsentKind.treatment, this.generalTemplateId,  List<NewConsentProcedure> procedures = const <NewConsentProcedure>[], this.localAnaesthesia = false, this.radiography = false, this.gaPlanned = false, this.isMinor = false, this.languageLayout = LanguageLayout.sideBySide, this.identitySource = 'manual', this.ocrJobId, this.idDocumentChecked = false, this.department,  Map<String, Object?> fields = const <String, Object?>{}}): _procedures = procedures,_fields = fields,super._();
  

@override final  String patientId;
@override@JsonKey() final  ConsentKind kind;
@override final  String? generalTemplateId;
 final  List<NewConsentProcedure> _procedures;
@override@JsonKey() List<NewConsentProcedure> get procedures {
  if (_procedures is EqualUnmodifiableListView) return _procedures;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_procedures);
}

@override@JsonKey() final  bool localAnaesthesia;
@override@JsonKey() final  bool radiography;
@override@JsonKey() final  bool gaPlanned;
@override@JsonKey() final  bool isMinor;
@override@JsonKey() final  LanguageLayout languageLayout;
@override@JsonKey() final  String identitySource;
@override final  String? ocrJobId;
/// «تم التحقق من وثيقة الهوية» was ticked in the patient step (§9.2): sent only when true.
@override@JsonKey() final  bool idDocumentChecked;
/// «القسم / الوحدة / Dept.» of the form's header, trimmed; sent only when given.
@override final  String? department;
/// A general consent's answers to its template's fields, in the request's shape (`{key: answer}`); sent when not
/// empty, and only with a general consent.
 final  Map<String, Object?> _fields;
/// A general consent's answers to its template's fields, in the request's shape (`{key: answer}`); sent when not
/// empty, and only with a general consent.
@override@JsonKey() Map<String, Object?> get fields {
  if (_fields is EqualUnmodifiableMapView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_fields);
}


/// Create a copy of NewConsent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NewConsentCopyWith<_NewConsent> get copyWith => __$NewConsentCopyWithImpl<_NewConsent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NewConsent&&(identical(other.patientId, patientId) || other.patientId == patientId)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.generalTemplateId, generalTemplateId) || other.generalTemplateId == generalTemplateId)&&const DeepCollectionEquality().equals(other.procedures, _procedures)&&(identical(other.localAnaesthesia, localAnaesthesia) || other.localAnaesthesia == localAnaesthesia)&&(identical(other.radiography, radiography) || other.radiography == radiography)&&(identical(other.gaPlanned, gaPlanned) || other.gaPlanned == gaPlanned)&&(identical(other.isMinor, isMinor) || other.isMinor == isMinor)&&(identical(other.languageLayout, languageLayout) || other.languageLayout == languageLayout)&&(identical(other.identitySource, identitySource) || other.identitySource == identitySource)&&(identical(other.ocrJobId, ocrJobId) || other.ocrJobId == ocrJobId)&&(identical(other.idDocumentChecked, idDocumentChecked) || other.idDocumentChecked == idDocumentChecked)&&(identical(other.department, department) || other.department == department)&&const DeepCollectionEquality().equals(other.fields, _fields));
}


@override
int get hashCode {
    return Object.hash(runtimeType,patientId,kind,generalTemplateId,const DeepCollectionEquality().hash(_procedures),localAnaesthesia,radiography,gaPlanned,isMinor,languageLayout,identitySource,ocrJobId,idDocumentChecked,department,const DeepCollectionEquality().hash(_fields));
}

@override
String toString() {
    return 'NewConsent(patientId: $patientId, kind: $kind, generalTemplateId: $generalTemplateId, procedures: $procedures, localAnaesthesia: $localAnaesthesia, radiography: $radiography, gaPlanned: $gaPlanned, isMinor: $isMinor, languageLayout: $languageLayout, identitySource: $identitySource, ocrJobId: $ocrJobId, idDocumentChecked: $idDocumentChecked, department: $department, fields: $fields)';
}


}

/// @nodoc
abstract mixin class _$NewConsentCopyWith<$Res> implements $NewConsentCopyWith<$Res> {
  factory _$NewConsentCopyWith(_NewConsent value, $Res Function(_NewConsent) _then) = __$NewConsentCopyWithImpl;
@override @useResult
$Res call({
 String patientId, ConsentKind kind, String? generalTemplateId, List<NewConsentProcedure> procedures, bool localAnaesthesia, bool radiography, bool gaPlanned, bool isMinor, LanguageLayout languageLayout, String identitySource, String? ocrJobId, bool idDocumentChecked, String? department, Map<String, Object?> fields
});




}
/// @nodoc
class __$NewConsentCopyWithImpl<$Res>
    implements _$NewConsentCopyWith<$Res> {
  __$NewConsentCopyWithImpl(this._self, this._then);

  final _NewConsent _self;
  final $Res Function(_NewConsent) _then;

/// Create a copy of NewConsent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? patientId = null,Object? kind = null,Object? generalTemplateId = freezed,Object? procedures = null,Object? localAnaesthesia = null,Object? radiography = null,Object? gaPlanned = null,Object? isMinor = null,Object? languageLayout = null,Object? identitySource = null,Object? ocrJobId = freezed,Object? idDocumentChecked = null,Object? department = freezed,Object? fields = null,}) {
  return _then(_NewConsent(
patientId: null == patientId ? _self.patientId : patientId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ConsentKind,generalTemplateId: freezed == generalTemplateId ? _self.generalTemplateId : generalTemplateId // ignore: cast_nullable_to_non_nullable
as String?,procedures: null == procedures ? _self._procedures : procedures // ignore: cast_nullable_to_non_nullable
as List<NewConsentProcedure>,localAnaesthesia: null == localAnaesthesia ? _self.localAnaesthesia : localAnaesthesia // ignore: cast_nullable_to_non_nullable
as bool,radiography: null == radiography ? _self.radiography : radiography // ignore: cast_nullable_to_non_nullable
as bool,gaPlanned: null == gaPlanned ? _self.gaPlanned : gaPlanned // ignore: cast_nullable_to_non_nullable
as bool,isMinor: null == isMinor ? _self.isMinor : isMinor // ignore: cast_nullable_to_non_nullable
as bool,languageLayout: null == languageLayout ? _self.languageLayout : languageLayout // ignore: cast_nullable_to_non_nullable
as LanguageLayout,identitySource: null == identitySource ? _self.identitySource : identitySource // ignore: cast_nullable_to_non_nullable
as String,ocrJobId: freezed == ocrJobId ? _self.ocrJobId : ocrJobId // ignore: cast_nullable_to_non_nullable
as String?,idDocumentChecked: null == idDocumentChecked ? _self.idDocumentChecked : idDocumentChecked // ignore: cast_nullable_to_non_nullable
as bool,department: freezed == department ? _self.department : department // ignore: cast_nullable_to_non_nullable
as String?,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}


}

/// @nodoc
mixin _$ConsentSummary {

 String get id; String get number; ConsentKind get kind; ConsentStatus get status; String get patientId; String get patientName; int get proceduresCount; String? get gaConsentId; String? get parentId; DateTime? get createdAt; DateTime? get updatedAt;/// §12.1: set once the doctor finalised the record.
 DateTime? get signedAt;
/// Create a copy of ConsentSummary
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsentSummaryCopyWith<ConsentSummary> get copyWith => _$ConsentSummaryCopyWithImpl<ConsentSummary>(this as ConsentSummary, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ConsentSummary;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsentSummary&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.number, _this.number) || other.number == _this.number)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.patientId, _this.patientId) || other.patientId == _this.patientId)&&(identical(other.patientName, _this.patientName) || other.patientName == _this.patientName)&&(identical(other.proceduresCount, _this.proceduresCount) || other.proceduresCount == _this.proceduresCount)&&(identical(other.gaConsentId, _this.gaConsentId) || other.gaConsentId == _this.gaConsentId)&&(identical(other.parentId, _this.parentId) || other.parentId == _this.parentId)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt)&&(identical(other.signedAt, _this.signedAt) || other.signedAt == _this.signedAt));
}


@override
int get hashCode {
  final _this = this as ConsentSummary;
  return Object.hash(runtimeType,_this.id,_this.number,_this.kind,_this.status,_this.patientId,_this.patientName,_this.proceduresCount,_this.gaConsentId,_this.parentId,_this.createdAt,_this.updatedAt,_this.signedAt);
}

@override
String toString() {
  final _this = this as ConsentSummary;
  return 'ConsentSummary(id: ${_this.id}, number: ${_this.number}, kind: ${_this.kind}, status: ${_this.status}, patientId: ${_this.patientId}, patientName: ${_this.patientName}, proceduresCount: ${_this.proceduresCount}, gaConsentId: ${_this.gaConsentId}, parentId: ${_this.parentId}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt}, signedAt: ${_this.signedAt})';
}


}

/// @nodoc
abstract mixin class $ConsentSummaryCopyWith<$Res>  {
  factory $ConsentSummaryCopyWith(ConsentSummary value, $Res Function(ConsentSummary) _then) = _$ConsentSummaryCopyWithImpl;
@useResult
$Res call({
 String id, String number, ConsentKind kind, ConsentStatus status, String patientId, String patientName, int proceduresCount, String? gaConsentId, String? parentId, DateTime? createdAt, DateTime? updatedAt, DateTime? signedAt
});




}
/// @nodoc
class _$ConsentSummaryCopyWithImpl<$Res>
    implements $ConsentSummaryCopyWith<$Res> {
  _$ConsentSummaryCopyWithImpl(this._self, this._then);

  final ConsentSummary _self;
  final $Res Function(ConsentSummary) _then;

/// Create a copy of ConsentSummary
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? number = null,Object? kind = null,Object? status = null,Object? patientId = null,Object? patientName = null,Object? proceduresCount = null,Object? gaConsentId = freezed,Object? parentId = freezed,Object? createdAt = freezed,Object? updatedAt = freezed,Object? signedAt = freezed,}) {
  return _then(ConsentSummary(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ConsentKind,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ConsentStatus,patientId: null == patientId ? _self.patientId : patientId // ignore: cast_nullable_to_non_nullable
as String,patientName: null == patientName ? _self.patientName : patientName // ignore: cast_nullable_to_non_nullable
as String,proceduresCount: null == proceduresCount ? _self.proceduresCount : proceduresCount // ignore: cast_nullable_to_non_nullable
as int,gaConsentId: freezed == gaConsentId ? _self.gaConsentId : gaConsentId // ignore: cast_nullable_to_non_nullable
as String?,parentId: freezed == parentId ? _self.parentId : parentId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,signedAt: freezed == signedAt ? _self.signedAt : signedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsentSummary].
extension ConsentSummaryPatterns on ConsentSummary {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsentSummary value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsentSummary() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsentSummary value)  $default,){
final _that = this;
switch (_that) {
case _ConsentSummary():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsentSummary value)?  $default,){
final _that = this;
switch (_that) {
case _ConsentSummary() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String number,  ConsentKind kind,  ConsentStatus status,  String patientId,  String patientName,  int proceduresCount,  String? gaConsentId,  String? parentId,  DateTime? createdAt,  DateTime? updatedAt,  DateTime? signedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsentSummary() when $default != null:
return $default(_that.id,_that.number,_that.kind,_that.status,_that.patientId,_that.patientName,_that.proceduresCount,_that.gaConsentId,_that.parentId,_that.createdAt,_that.updatedAt,_that.signedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String number,  ConsentKind kind,  ConsentStatus status,  String patientId,  String patientName,  int proceduresCount,  String? gaConsentId,  String? parentId,  DateTime? createdAt,  DateTime? updatedAt,  DateTime? signedAt)  $default,) {final _that = this;
switch (_that) {
case _ConsentSummary():
return $default(_that.id,_that.number,_that.kind,_that.status,_that.patientId,_that.patientName,_that.proceduresCount,_that.gaConsentId,_that.parentId,_that.createdAt,_that.updatedAt,_that.signedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String number,  ConsentKind kind,  ConsentStatus status,  String patientId,  String patientName,  int proceduresCount,  String? gaConsentId,  String? parentId,  DateTime? createdAt,  DateTime? updatedAt,  DateTime? signedAt)?  $default,) {final _that = this;
switch (_that) {
case _ConsentSummary() when $default != null:
return $default(_that.id,_that.number,_that.kind,_that.status,_that.patientId,_that.patientName,_that.proceduresCount,_that.gaConsentId,_that.parentId,_that.createdAt,_that.updatedAt,_that.signedAt);case _:
  return null;

}
}

}

/// @nodoc


class _ConsentSummary extends ConsentSummary {
  const _ConsentSummary({required this.id, required this.number, this.kind = ConsentKind.treatment, this.status = ConsentStatus.draft, required this.patientId, required this.patientName, this.proceduresCount = 0, this.gaConsentId, this.parentId, this.createdAt, this.updatedAt, this.signedAt}): super._();
  

@override final  String id;
@override final  String number;
@override@JsonKey() final  ConsentKind kind;
@override@JsonKey() final  ConsentStatus status;
@override final  String patientId;
@override final  String patientName;
@override@JsonKey() final  int proceduresCount;
@override final  String? gaConsentId;
@override final  String? parentId;
@override final  DateTime? createdAt;
@override final  DateTime? updatedAt;
/// §12.1: set once the doctor finalised the record.
@override final  DateTime? signedAt;

/// Create a copy of ConsentSummary
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsentSummaryCopyWith<_ConsentSummary> get copyWith => __$ConsentSummaryCopyWithImpl<_ConsentSummary>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsentSummary&&(identical(other.id, id) || other.id == id)&&(identical(other.number, number) || other.number == number)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.status, status) || other.status == status)&&(identical(other.patientId, patientId) || other.patientId == patientId)&&(identical(other.patientName, patientName) || other.patientName == patientName)&&(identical(other.proceduresCount, proceduresCount) || other.proceduresCount == proceduresCount)&&(identical(other.gaConsentId, gaConsentId) || other.gaConsentId == gaConsentId)&&(identical(other.parentId, parentId) || other.parentId == parentId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.signedAt, signedAt) || other.signedAt == signedAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,number,kind,status,patientId,patientName,proceduresCount,gaConsentId,parentId,createdAt,updatedAt,signedAt);
}

@override
String toString() {
    return 'ConsentSummary(id: $id, number: $number, kind: $kind, status: $status, patientId: $patientId, patientName: $patientName, proceduresCount: $proceduresCount, gaConsentId: $gaConsentId, parentId: $parentId, createdAt: $createdAt, updatedAt: $updatedAt, signedAt: $signedAt)';
}


}

/// @nodoc
abstract mixin class _$ConsentSummaryCopyWith<$Res> implements $ConsentSummaryCopyWith<$Res> {
  factory _$ConsentSummaryCopyWith(_ConsentSummary value, $Res Function(_ConsentSummary) _then) = __$ConsentSummaryCopyWithImpl;
@override @useResult
$Res call({
 String id, String number, ConsentKind kind, ConsentStatus status, String patientId, String patientName, int proceduresCount, String? gaConsentId, String? parentId, DateTime? createdAt, DateTime? updatedAt, DateTime? signedAt
});




}
/// @nodoc
class __$ConsentSummaryCopyWithImpl<$Res>
    implements _$ConsentSummaryCopyWith<$Res> {
  __$ConsentSummaryCopyWithImpl(this._self, this._then);

  final _ConsentSummary _self;
  final $Res Function(_ConsentSummary) _then;

/// Create a copy of ConsentSummary
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? number = null,Object? kind = null,Object? status = null,Object? patientId = null,Object? patientName = null,Object? proceduresCount = null,Object? gaConsentId = freezed,Object? parentId = freezed,Object? createdAt = freezed,Object? updatedAt = freezed,Object? signedAt = freezed,}) {
  return _then(_ConsentSummary(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ConsentKind,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ConsentStatus,patientId: null == patientId ? _self.patientId : patientId // ignore: cast_nullable_to_non_nullable
as String,patientName: null == patientName ? _self.patientName : patientName // ignore: cast_nullable_to_non_nullable
as String,proceduresCount: null == proceduresCount ? _self.proceduresCount : proceduresCount // ignore: cast_nullable_to_non_nullable
as int,gaConsentId: freezed == gaConsentId ? _self.gaConsentId : gaConsentId // ignore: cast_nullable_to_non_nullable
as String?,parentId: freezed == parentId ? _self.parentId : parentId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,signedAt: freezed == signedAt ? _self.signedAt : signedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$ConsentProcedure {

 String get procedureId; String get code; String get nameAr; String get nameEn; String? get templateId; String? get templateVersionId; int? get versionNo; bool get isDraft; ProcedurePlaceholders get placeholders;/// The answers to the template's fields as stored (`{key: answer}`), and that version's field definitions.
 Map<String, Object?> get fields; List<TemplateField> get templateFields;
/// Create a copy of ConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsentProcedureCopyWith<ConsentProcedure> get copyWith => _$ConsentProcedureCopyWithImpl<ConsentProcedure>(this as ConsentProcedure, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ConsentProcedure;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsentProcedure&&(identical(other.procedureId, _this.procedureId) || other.procedureId == _this.procedureId)&&(identical(other.code, _this.code) || other.code == _this.code)&&(identical(other.nameAr, _this.nameAr) || other.nameAr == _this.nameAr)&&(identical(other.nameEn, _this.nameEn) || other.nameEn == _this.nameEn)&&(identical(other.templateId, _this.templateId) || other.templateId == _this.templateId)&&(identical(other.templateVersionId, _this.templateVersionId) || other.templateVersionId == _this.templateVersionId)&&(identical(other.versionNo, _this.versionNo) || other.versionNo == _this.versionNo)&&(identical(other.isDraft, _this.isDraft) || other.isDraft == _this.isDraft)&&(identical(other.placeholders, _this.placeholders) || other.placeholders == _this.placeholders)&&const DeepCollectionEquality().equals(other.fields, _this.fields)&&const DeepCollectionEquality().equals(other.templateFields, _this.templateFields));
}


@override
int get hashCode {
  final _this = this as ConsentProcedure;
  return Object.hash(runtimeType,_this.procedureId,_this.code,_this.nameAr,_this.nameEn,_this.templateId,_this.templateVersionId,_this.versionNo,_this.isDraft,_this.placeholders,const DeepCollectionEquality().hash(_this.fields),const DeepCollectionEquality().hash(_this.templateFields));
}

@override
String toString() {
  final _this = this as ConsentProcedure;
  return 'ConsentProcedure(procedureId: ${_this.procedureId}, code: ${_this.code}, nameAr: ${_this.nameAr}, nameEn: ${_this.nameEn}, templateId: ${_this.templateId}, templateVersionId: ${_this.templateVersionId}, versionNo: ${_this.versionNo}, isDraft: ${_this.isDraft}, placeholders: ${_this.placeholders}, fields: ${_this.fields}, templateFields: ${_this.templateFields})';
}


}

/// @nodoc
abstract mixin class $ConsentProcedureCopyWith<$Res>  {
  factory $ConsentProcedureCopyWith(ConsentProcedure value, $Res Function(ConsentProcedure) _then) = _$ConsentProcedureCopyWithImpl;
@useResult
$Res call({
 String procedureId, String code, String nameAr, String nameEn, String? templateId, String? templateVersionId, int? versionNo, bool isDraft, ProcedurePlaceholders placeholders, Map<String, Object?> fields, List<TemplateField> templateFields
});


$ProcedurePlaceholdersCopyWith<$Res> get placeholders;

}
/// @nodoc
class _$ConsentProcedureCopyWithImpl<$Res>
    implements $ConsentProcedureCopyWith<$Res> {
  _$ConsentProcedureCopyWithImpl(this._self, this._then);

  final ConsentProcedure _self;
  final $Res Function(ConsentProcedure) _then;

/// Create a copy of ConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? procedureId = null,Object? code = null,Object? nameAr = null,Object? nameEn = null,Object? templateId = freezed,Object? templateVersionId = freezed,Object? versionNo = freezed,Object? isDraft = null,Object? placeholders = null,Object? fields = null,Object? templateFields = null,}) {
  return _then(ConsentProcedure(
procedureId: null == procedureId ? _self.procedureId : procedureId // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: null == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String,templateId: freezed == templateId ? _self.templateId : templateId // ignore: cast_nullable_to_non_nullable
as String?,templateVersionId: freezed == templateVersionId ? _self.templateVersionId : templateVersionId // ignore: cast_nullable_to_non_nullable
as String?,versionNo: freezed == versionNo ? _self.versionNo : versionNo // ignore: cast_nullable_to_non_nullable
as int?,isDraft: null == isDraft ? _self.isDraft : isDraft // ignore: cast_nullable_to_non_nullable
as bool,placeholders: null == placeholders ? _self.placeholders : placeholders // ignore: cast_nullable_to_non_nullable
as ProcedurePlaceholders,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,templateFields: null == templateFields ? _self.templateFields : templateFields // ignore: cast_nullable_to_non_nullable
as List<TemplateField>,
  ));
}
/// Create a copy of ConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProcedurePlaceholdersCopyWith<$Res> get placeholders {
  
  return $ProcedurePlaceholdersCopyWith<$Res>(_self.placeholders, (value) {
    return _then(_self.copyWith(placeholders: value));
  });
}
}


/// Adds pattern-matching-related methods to [ConsentProcedure].
extension ConsentProcedurePatterns on ConsentProcedure {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsentProcedure value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsentProcedure() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsentProcedure value)  $default,){
final _that = this;
switch (_that) {
case _ConsentProcedure():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsentProcedure value)?  $default,){
final _that = this;
switch (_that) {
case _ConsentProcedure() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String procedureId,  String code,  String nameAr,  String nameEn,  String? templateId,  String? templateVersionId,  int? versionNo,  bool isDraft,  ProcedurePlaceholders placeholders,  Map<String, Object?> fields,  List<TemplateField> templateFields)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsentProcedure() when $default != null:
return $default(_that.procedureId,_that.code,_that.nameAr,_that.nameEn,_that.templateId,_that.templateVersionId,_that.versionNo,_that.isDraft,_that.placeholders,_that.fields,_that.templateFields);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String procedureId,  String code,  String nameAr,  String nameEn,  String? templateId,  String? templateVersionId,  int? versionNo,  bool isDraft,  ProcedurePlaceholders placeholders,  Map<String, Object?> fields,  List<TemplateField> templateFields)  $default,) {final _that = this;
switch (_that) {
case _ConsentProcedure():
return $default(_that.procedureId,_that.code,_that.nameAr,_that.nameEn,_that.templateId,_that.templateVersionId,_that.versionNo,_that.isDraft,_that.placeholders,_that.fields,_that.templateFields);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String procedureId,  String code,  String nameAr,  String nameEn,  String? templateId,  String? templateVersionId,  int? versionNo,  bool isDraft,  ProcedurePlaceholders placeholders,  Map<String, Object?> fields,  List<TemplateField> templateFields)?  $default,) {final _that = this;
switch (_that) {
case _ConsentProcedure() when $default != null:
return $default(_that.procedureId,_that.code,_that.nameAr,_that.nameEn,_that.templateId,_that.templateVersionId,_that.versionNo,_that.isDraft,_that.placeholders,_that.fields,_that.templateFields);case _:
  return null;

}
}

}

/// @nodoc


class _ConsentProcedure extends ConsentProcedure {
  const _ConsentProcedure({required this.procedureId, required this.code, required this.nameAr, required this.nameEn, this.templateId, this.templateVersionId, this.versionNo, this.isDraft = false, this.placeholders = const ProcedurePlaceholders(),  Map<String, Object?> fields = const <String, Object?>{},  List<TemplateField> templateFields = const <TemplateField>[]}): _fields = fields,_templateFields = templateFields,super._();
  

@override final  String procedureId;
@override final  String code;
@override final  String nameAr;
@override final  String nameEn;
@override final  String? templateId;
@override final  String? templateVersionId;
@override final  int? versionNo;
@override@JsonKey() final  bool isDraft;
@override@JsonKey() final  ProcedurePlaceholders placeholders;
/// The answers to the template's fields as stored (`{key: answer}`), and that version's field definitions.
 final  Map<String, Object?> _fields;
/// The answers to the template's fields as stored (`{key: answer}`), and that version's field definitions.
@override@JsonKey() Map<String, Object?> get fields {
  if (_fields is EqualUnmodifiableMapView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_fields);
}

 final  List<TemplateField> _templateFields;
@override@JsonKey() List<TemplateField> get templateFields {
  if (_templateFields is EqualUnmodifiableListView) return _templateFields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_templateFields);
}


/// Create a copy of ConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsentProcedureCopyWith<_ConsentProcedure> get copyWith => __$ConsentProcedureCopyWithImpl<_ConsentProcedure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsentProcedure&&(identical(other.procedureId, procedureId) || other.procedureId == procedureId)&&(identical(other.code, code) || other.code == code)&&(identical(other.nameAr, nameAr) || other.nameAr == nameAr)&&(identical(other.nameEn, nameEn) || other.nameEn == nameEn)&&(identical(other.templateId, templateId) || other.templateId == templateId)&&(identical(other.templateVersionId, templateVersionId) || other.templateVersionId == templateVersionId)&&(identical(other.versionNo, versionNo) || other.versionNo == versionNo)&&(identical(other.isDraft, isDraft) || other.isDraft == isDraft)&&(identical(other.placeholders, placeholders) || other.placeholders == placeholders)&&const DeepCollectionEquality().equals(other.fields, _fields)&&const DeepCollectionEquality().equals(other.templateFields, _templateFields));
}


@override
int get hashCode {
    return Object.hash(runtimeType,procedureId,code,nameAr,nameEn,templateId,templateVersionId,versionNo,isDraft,placeholders,const DeepCollectionEquality().hash(_fields),const DeepCollectionEquality().hash(_templateFields));
}

@override
String toString() {
    return 'ConsentProcedure(procedureId: $procedureId, code: $code, nameAr: $nameAr, nameEn: $nameEn, templateId: $templateId, templateVersionId: $templateVersionId, versionNo: $versionNo, isDraft: $isDraft, placeholders: $placeholders, fields: $fields, templateFields: $templateFields)';
}


}

/// @nodoc
abstract mixin class _$ConsentProcedureCopyWith<$Res> implements $ConsentProcedureCopyWith<$Res> {
  factory _$ConsentProcedureCopyWith(_ConsentProcedure value, $Res Function(_ConsentProcedure) _then) = __$ConsentProcedureCopyWithImpl;
@override @useResult
$Res call({
 String procedureId, String code, String nameAr, String nameEn, String? templateId, String? templateVersionId, int? versionNo, bool isDraft, ProcedurePlaceholders placeholders, Map<String, Object?> fields, List<TemplateField> templateFields
});


@override $ProcedurePlaceholdersCopyWith<$Res> get placeholders;

}
/// @nodoc
class __$ConsentProcedureCopyWithImpl<$Res>
    implements _$ConsentProcedureCopyWith<$Res> {
  __$ConsentProcedureCopyWithImpl(this._self, this._then);

  final _ConsentProcedure _self;
  final $Res Function(_ConsentProcedure) _then;

/// Create a copy of ConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? procedureId = null,Object? code = null,Object? nameAr = null,Object? nameEn = null,Object? templateId = freezed,Object? templateVersionId = freezed,Object? versionNo = freezed,Object? isDraft = null,Object? placeholders = null,Object? fields = null,Object? templateFields = null,}) {
  return _then(_ConsentProcedure(
procedureId: null == procedureId ? _self.procedureId : procedureId // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: null == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String,templateId: freezed == templateId ? _self.templateId : templateId // ignore: cast_nullable_to_non_nullable
as String?,templateVersionId: freezed == templateVersionId ? _self.templateVersionId : templateVersionId // ignore: cast_nullable_to_non_nullable
as String?,versionNo: freezed == versionNo ? _self.versionNo : versionNo // ignore: cast_nullable_to_non_nullable
as int?,isDraft: null == isDraft ? _self.isDraft : isDraft // ignore: cast_nullable_to_non_nullable
as bool,placeholders: null == placeholders ? _self.placeholders : placeholders // ignore: cast_nullable_to_non_nullable
as ProcedurePlaceholders,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,templateFields: null == templateFields ? _self._templateFields : templateFields // ignore: cast_nullable_to_non_nullable
as List<TemplateField>,
  ));
}

/// Create a copy of ConsentProcedure
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProcedurePlaceholdersCopyWith<$Res> get placeholders {
  
  return $ProcedurePlaceholdersCopyWith<$Res>(_self.placeholders, (value) {
    return _then(_self.copyWith(placeholders: value));
  });
}
}

/// @nodoc
mixin _$Consent {

 ConsentSummary get summary; String? get doctorId; String get doctorName; String? get clinicId; String get clinicNameAr; String? get clinicNameEn; List<ConsentProcedure> get procedures;/// A general consent: the template it was made from (`general_template`; null on other records and on servers
/// before it), the answers to its fields as stored (`{key: answer}`) and that version's field definitions.
 TemplateSummary? get generalTemplate; Map<String, Object?> get fields; List<TemplateField> get templateFields; bool get localAnaesthesia; bool get radiography; bool get gaPlanned; bool get isMinor; LanguageLayout get languageLayout;/// «القسم / الوحدة», as given at creation.
 String? get department; String get identitySource; int get currentRevisionNo; bool get usesDraftContent; DateTime? get signedAt;/// `DCV-` and 10 characters, once signed (§12.1).
 String? get verificationCode; String? get pdfSha256;/// The doctor who gave the final approval.
 String? get finalizedById; String? get finalizedByName; DateTime? get withdrawnAt; DateTime? get supersededAt;/// The corrected consent that replaced this one.
 String? get supersededById;/// The signed consent this corrected one replaces (§12.3).
 String? get supersedesId;/// The GA, withdrawal and addendum records hanging off this one.
 List<ConsentChild> get children;/// The optional witnesses (§11.1), in the order they were added.
 List<ConsentWitness> get witnesses;/// IANA name; times are shown in it (§9.6).
 String get clinicTimezone;
/// Create a copy of Consent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsentCopyWith<Consent> get copyWith => _$ConsentCopyWithImpl<Consent>(this as Consent, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Consent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Consent&&(identical(other.summary, _this.summary) || other.summary == _this.summary)&&(identical(other.doctorId, _this.doctorId) || other.doctorId == _this.doctorId)&&(identical(other.doctorName, _this.doctorName) || other.doctorName == _this.doctorName)&&(identical(other.clinicId, _this.clinicId) || other.clinicId == _this.clinicId)&&(identical(other.clinicNameAr, _this.clinicNameAr) || other.clinicNameAr == _this.clinicNameAr)&&(identical(other.clinicNameEn, _this.clinicNameEn) || other.clinicNameEn == _this.clinicNameEn)&&const DeepCollectionEquality().equals(other.procedures, _this.procedures)&&(identical(other.generalTemplate, _this.generalTemplate) || other.generalTemplate == _this.generalTemplate)&&const DeepCollectionEquality().equals(other.fields, _this.fields)&&const DeepCollectionEquality().equals(other.templateFields, _this.templateFields)&&(identical(other.localAnaesthesia, _this.localAnaesthesia) || other.localAnaesthesia == _this.localAnaesthesia)&&(identical(other.radiography, _this.radiography) || other.radiography == _this.radiography)&&(identical(other.gaPlanned, _this.gaPlanned) || other.gaPlanned == _this.gaPlanned)&&(identical(other.isMinor, _this.isMinor) || other.isMinor == _this.isMinor)&&(identical(other.languageLayout, _this.languageLayout) || other.languageLayout == _this.languageLayout)&&(identical(other.department, _this.department) || other.department == _this.department)&&(identical(other.identitySource, _this.identitySource) || other.identitySource == _this.identitySource)&&(identical(other.currentRevisionNo, _this.currentRevisionNo) || other.currentRevisionNo == _this.currentRevisionNo)&&(identical(other.usesDraftContent, _this.usesDraftContent) || other.usesDraftContent == _this.usesDraftContent)&&(identical(other.signedAt, _this.signedAt) || other.signedAt == _this.signedAt)&&(identical(other.verificationCode, _this.verificationCode) || other.verificationCode == _this.verificationCode)&&(identical(other.pdfSha256, _this.pdfSha256) || other.pdfSha256 == _this.pdfSha256)&&(identical(other.finalizedById, _this.finalizedById) || other.finalizedById == _this.finalizedById)&&(identical(other.finalizedByName, _this.finalizedByName) || other.finalizedByName == _this.finalizedByName)&&(identical(other.withdrawnAt, _this.withdrawnAt) || other.withdrawnAt == _this.withdrawnAt)&&(identical(other.supersededAt, _this.supersededAt) || other.supersededAt == _this.supersededAt)&&(identical(other.supersededById, _this.supersededById) || other.supersededById == _this.supersededById)&&(identical(other.supersedesId, _this.supersedesId) || other.supersedesId == _this.supersedesId)&&const DeepCollectionEquality().equals(other.children, _this.children)&&const DeepCollectionEquality().equals(other.witnesses, _this.witnesses)&&(identical(other.clinicTimezone, _this.clinicTimezone) || other.clinicTimezone == _this.clinicTimezone));
}


@override
int get hashCode {
  final _this = this as Consent;
  return Object.hashAll([runtimeType,_this.summary,_this.doctorId,_this.doctorName,_this.clinicId,_this.clinicNameAr,_this.clinicNameEn,const DeepCollectionEquality().hash(_this.procedures),_this.generalTemplate,const DeepCollectionEquality().hash(_this.fields),const DeepCollectionEquality().hash(_this.templateFields),_this.localAnaesthesia,_this.radiography,_this.gaPlanned,_this.isMinor,_this.languageLayout,_this.department,_this.identitySource,_this.currentRevisionNo,_this.usesDraftContent,_this.signedAt,_this.verificationCode,_this.pdfSha256,_this.finalizedById,_this.finalizedByName,_this.withdrawnAt,_this.supersededAt,_this.supersededById,_this.supersedesId,const DeepCollectionEquality().hash(_this.children),const DeepCollectionEquality().hash(_this.witnesses),_this.clinicTimezone]);
}

@override
String toString() {
  final _this = this as Consent;
  return 'Consent(summary: ${_this.summary}, doctorId: ${_this.doctorId}, doctorName: ${_this.doctorName}, clinicId: ${_this.clinicId}, clinicNameAr: ${_this.clinicNameAr}, clinicNameEn: ${_this.clinicNameEn}, procedures: ${_this.procedures}, generalTemplate: ${_this.generalTemplate}, fields: ${_this.fields}, templateFields: ${_this.templateFields}, localAnaesthesia: ${_this.localAnaesthesia}, radiography: ${_this.radiography}, gaPlanned: ${_this.gaPlanned}, isMinor: ${_this.isMinor}, languageLayout: ${_this.languageLayout}, department: ${_this.department}, identitySource: ${_this.identitySource}, currentRevisionNo: ${_this.currentRevisionNo}, usesDraftContent: ${_this.usesDraftContent}, signedAt: ${_this.signedAt}, verificationCode: ${_this.verificationCode}, pdfSha256: ${_this.pdfSha256}, finalizedById: ${_this.finalizedById}, finalizedByName: ${_this.finalizedByName}, withdrawnAt: ${_this.withdrawnAt}, supersededAt: ${_this.supersededAt}, supersededById: ${_this.supersededById}, supersedesId: ${_this.supersedesId}, children: ${_this.children}, witnesses: ${_this.witnesses}, clinicTimezone: ${_this.clinicTimezone})';
}


}

/// @nodoc
abstract mixin class $ConsentCopyWith<$Res>  {
  factory $ConsentCopyWith(Consent value, $Res Function(Consent) _then) = _$ConsentCopyWithImpl;
@useResult
$Res call({
 ConsentSummary summary, String? doctorId, String doctorName, String? clinicId, String clinicNameAr, String? clinicNameEn, List<ConsentProcedure> procedures, TemplateSummary? generalTemplate, Map<String, Object?> fields, List<TemplateField> templateFields, bool localAnaesthesia, bool radiography, bool gaPlanned, bool isMinor, LanguageLayout languageLayout, String? department, String identitySource, int currentRevisionNo, bool usesDraftContent, DateTime? signedAt, String? verificationCode, String? pdfSha256, String? finalizedById, String? finalizedByName, DateTime? withdrawnAt, DateTime? supersededAt, String? supersededById, String? supersedesId, List<ConsentChild> children, List<ConsentWitness> witnesses, String clinicTimezone
});


$ConsentSummaryCopyWith<$Res> get summary;$TemplateSummaryCopyWith<$Res>? get generalTemplate;

}
/// @nodoc
class _$ConsentCopyWithImpl<$Res>
    implements $ConsentCopyWith<$Res> {
  _$ConsentCopyWithImpl(this._self, this._then);

  final Consent _self;
  final $Res Function(Consent) _then;

/// Create a copy of Consent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? summary = null,Object? doctorId = freezed,Object? doctorName = null,Object? clinicId = freezed,Object? clinicNameAr = null,Object? clinicNameEn = freezed,Object? procedures = null,Object? generalTemplate = freezed,Object? fields = null,Object? templateFields = null,Object? localAnaesthesia = null,Object? radiography = null,Object? gaPlanned = null,Object? isMinor = null,Object? languageLayout = null,Object? department = freezed,Object? identitySource = null,Object? currentRevisionNo = null,Object? usesDraftContent = null,Object? signedAt = freezed,Object? verificationCode = freezed,Object? pdfSha256 = freezed,Object? finalizedById = freezed,Object? finalizedByName = freezed,Object? withdrawnAt = freezed,Object? supersededAt = freezed,Object? supersededById = freezed,Object? supersedesId = freezed,Object? children = null,Object? witnesses = null,Object? clinicTimezone = null,}) {
  return _then(Consent(
summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as ConsentSummary,doctorId: freezed == doctorId ? _self.doctorId : doctorId // ignore: cast_nullable_to_non_nullable
as String?,doctorName: null == doctorName ? _self.doctorName : doctorName // ignore: cast_nullable_to_non_nullable
as String,clinicId: freezed == clinicId ? _self.clinicId : clinicId // ignore: cast_nullable_to_non_nullable
as String?,clinicNameAr: null == clinicNameAr ? _self.clinicNameAr : clinicNameAr // ignore: cast_nullable_to_non_nullable
as String,clinicNameEn: freezed == clinicNameEn ? _self.clinicNameEn : clinicNameEn // ignore: cast_nullable_to_non_nullable
as String?,procedures: null == procedures ? _self.procedures : procedures // ignore: cast_nullable_to_non_nullable
as List<ConsentProcedure>,generalTemplate: freezed == generalTemplate ? _self.generalTemplate : generalTemplate // ignore: cast_nullable_to_non_nullable
as TemplateSummary?,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,templateFields: null == templateFields ? _self.templateFields : templateFields // ignore: cast_nullable_to_non_nullable
as List<TemplateField>,localAnaesthesia: null == localAnaesthesia ? _self.localAnaesthesia : localAnaesthesia // ignore: cast_nullable_to_non_nullable
as bool,radiography: null == radiography ? _self.radiography : radiography // ignore: cast_nullable_to_non_nullable
as bool,gaPlanned: null == gaPlanned ? _self.gaPlanned : gaPlanned // ignore: cast_nullable_to_non_nullable
as bool,isMinor: null == isMinor ? _self.isMinor : isMinor // ignore: cast_nullable_to_non_nullable
as bool,languageLayout: null == languageLayout ? _self.languageLayout : languageLayout // ignore: cast_nullable_to_non_nullable
as LanguageLayout,department: freezed == department ? _self.department : department // ignore: cast_nullable_to_non_nullable
as String?,identitySource: null == identitySource ? _self.identitySource : identitySource // ignore: cast_nullable_to_non_nullable
as String,currentRevisionNo: null == currentRevisionNo ? _self.currentRevisionNo : currentRevisionNo // ignore: cast_nullable_to_non_nullable
as int,usesDraftContent: null == usesDraftContent ? _self.usesDraftContent : usesDraftContent // ignore: cast_nullable_to_non_nullable
as bool,signedAt: freezed == signedAt ? _self.signedAt : signedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,verificationCode: freezed == verificationCode ? _self.verificationCode : verificationCode // ignore: cast_nullable_to_non_nullable
as String?,pdfSha256: freezed == pdfSha256 ? _self.pdfSha256 : pdfSha256 // ignore: cast_nullable_to_non_nullable
as String?,finalizedById: freezed == finalizedById ? _self.finalizedById : finalizedById // ignore: cast_nullable_to_non_nullable
as String?,finalizedByName: freezed == finalizedByName ? _self.finalizedByName : finalizedByName // ignore: cast_nullable_to_non_nullable
as String?,withdrawnAt: freezed == withdrawnAt ? _self.withdrawnAt : withdrawnAt // ignore: cast_nullable_to_non_nullable
as DateTime?,supersededAt: freezed == supersededAt ? _self.supersededAt : supersededAt // ignore: cast_nullable_to_non_nullable
as DateTime?,supersededById: freezed == supersededById ? _self.supersededById : supersededById // ignore: cast_nullable_to_non_nullable
as String?,supersedesId: freezed == supersedesId ? _self.supersedesId : supersedesId // ignore: cast_nullable_to_non_nullable
as String?,children: null == children ? _self.children : children // ignore: cast_nullable_to_non_nullable
as List<ConsentChild>,witnesses: null == witnesses ? _self.witnesses : witnesses // ignore: cast_nullable_to_non_nullable
as List<ConsentWitness>,clinicTimezone: null == clinicTimezone ? _self.clinicTimezone : clinicTimezone // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of Consent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConsentSummaryCopyWith<$Res> get summary {
  
  return $ConsentSummaryCopyWith<$Res>(_self.summary, (value) {
    return _then(_self.copyWith(summary: value));
  });
}/// Create a copy of Consent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TemplateSummaryCopyWith<$Res>? get generalTemplate {
    if (_self.generalTemplate == null) {
    return null;
  }

  return $TemplateSummaryCopyWith<$Res>(_self.generalTemplate!, (value) {
    return _then(_self.copyWith(generalTemplate: value));
  });
}
}


/// Adds pattern-matching-related methods to [Consent].
extension ConsentPatterns on Consent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Consent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Consent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Consent value)  $default,){
final _that = this;
switch (_that) {
case _Consent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Consent value)?  $default,){
final _that = this;
switch (_that) {
case _Consent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ConsentSummary summary,  String? doctorId,  String doctorName,  String? clinicId,  String clinicNameAr,  String? clinicNameEn,  List<ConsentProcedure> procedures,  TemplateSummary? generalTemplate,  Map<String, Object?> fields,  List<TemplateField> templateFields,  bool localAnaesthesia,  bool radiography,  bool gaPlanned,  bool isMinor,  LanguageLayout languageLayout,  String? department,  String identitySource,  int currentRevisionNo,  bool usesDraftContent,  DateTime? signedAt,  String? verificationCode,  String? pdfSha256,  String? finalizedById,  String? finalizedByName,  DateTime? withdrawnAt,  DateTime? supersededAt,  String? supersededById,  String? supersedesId,  List<ConsentChild> children,  List<ConsentWitness> witnesses,  String clinicTimezone)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Consent() when $default != null:
return $default(_that.summary,_that.doctorId,_that.doctorName,_that.clinicId,_that.clinicNameAr,_that.clinicNameEn,_that.procedures,_that.generalTemplate,_that.fields,_that.templateFields,_that.localAnaesthesia,_that.radiography,_that.gaPlanned,_that.isMinor,_that.languageLayout,_that.department,_that.identitySource,_that.currentRevisionNo,_that.usesDraftContent,_that.signedAt,_that.verificationCode,_that.pdfSha256,_that.finalizedById,_that.finalizedByName,_that.withdrawnAt,_that.supersededAt,_that.supersededById,_that.supersedesId,_that.children,_that.witnesses,_that.clinicTimezone);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ConsentSummary summary,  String? doctorId,  String doctorName,  String? clinicId,  String clinicNameAr,  String? clinicNameEn,  List<ConsentProcedure> procedures,  TemplateSummary? generalTemplate,  Map<String, Object?> fields,  List<TemplateField> templateFields,  bool localAnaesthesia,  bool radiography,  bool gaPlanned,  bool isMinor,  LanguageLayout languageLayout,  String? department,  String identitySource,  int currentRevisionNo,  bool usesDraftContent,  DateTime? signedAt,  String? verificationCode,  String? pdfSha256,  String? finalizedById,  String? finalizedByName,  DateTime? withdrawnAt,  DateTime? supersededAt,  String? supersededById,  String? supersedesId,  List<ConsentChild> children,  List<ConsentWitness> witnesses,  String clinicTimezone)  $default,) {final _that = this;
switch (_that) {
case _Consent():
return $default(_that.summary,_that.doctorId,_that.doctorName,_that.clinicId,_that.clinicNameAr,_that.clinicNameEn,_that.procedures,_that.generalTemplate,_that.fields,_that.templateFields,_that.localAnaesthesia,_that.radiography,_that.gaPlanned,_that.isMinor,_that.languageLayout,_that.department,_that.identitySource,_that.currentRevisionNo,_that.usesDraftContent,_that.signedAt,_that.verificationCode,_that.pdfSha256,_that.finalizedById,_that.finalizedByName,_that.withdrawnAt,_that.supersededAt,_that.supersededById,_that.supersedesId,_that.children,_that.witnesses,_that.clinicTimezone);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ConsentSummary summary,  String? doctorId,  String doctorName,  String? clinicId,  String clinicNameAr,  String? clinicNameEn,  List<ConsentProcedure> procedures,  TemplateSummary? generalTemplate,  Map<String, Object?> fields,  List<TemplateField> templateFields,  bool localAnaesthesia,  bool radiography,  bool gaPlanned,  bool isMinor,  LanguageLayout languageLayout,  String? department,  String identitySource,  int currentRevisionNo,  bool usesDraftContent,  DateTime? signedAt,  String? verificationCode,  String? pdfSha256,  String? finalizedById,  String? finalizedByName,  DateTime? withdrawnAt,  DateTime? supersededAt,  String? supersededById,  String? supersedesId,  List<ConsentChild> children,  List<ConsentWitness> witnesses,  String clinicTimezone)?  $default,) {final _that = this;
switch (_that) {
case _Consent() when $default != null:
return $default(_that.summary,_that.doctorId,_that.doctorName,_that.clinicId,_that.clinicNameAr,_that.clinicNameEn,_that.procedures,_that.generalTemplate,_that.fields,_that.templateFields,_that.localAnaesthesia,_that.radiography,_that.gaPlanned,_that.isMinor,_that.languageLayout,_that.department,_that.identitySource,_that.currentRevisionNo,_that.usesDraftContent,_that.signedAt,_that.verificationCode,_that.pdfSha256,_that.finalizedById,_that.finalizedByName,_that.withdrawnAt,_that.supersededAt,_that.supersededById,_that.supersedesId,_that.children,_that.witnesses,_that.clinicTimezone);case _:
  return null;

}
}

}

/// @nodoc


class _Consent extends Consent {
  const _Consent({required this.summary, this.doctorId, this.doctorName = '', this.clinicId, this.clinicNameAr = '', this.clinicNameEn,  List<ConsentProcedure> procedures = const <ConsentProcedure>[], this.generalTemplate,  Map<String, Object?> fields = const <String, Object?>{},  List<TemplateField> templateFields = const <TemplateField>[], this.localAnaesthesia = false, this.radiography = false, this.gaPlanned = false, this.isMinor = false, this.languageLayout = LanguageLayout.sideBySide, this.department, this.identitySource = 'manual', this.currentRevisionNo = 1, this.usesDraftContent = false, this.signedAt, this.verificationCode, this.pdfSha256, this.finalizedById, this.finalizedByName, this.withdrawnAt, this.supersededAt, this.supersededById, this.supersedesId,  List<ConsentChild> children = const <ConsentChild>[],  List<ConsentWitness> witnesses = const <ConsentWitness>[], this.clinicTimezone = Consent.defaultTimezone}): _procedures = procedures,_fields = fields,_templateFields = templateFields,_children = children,_witnesses = witnesses,super._();
  

@override final  ConsentSummary summary;
@override final  String? doctorId;
@override@JsonKey() final  String doctorName;
@override final  String? clinicId;
@override@JsonKey() final  String clinicNameAr;
@override final  String? clinicNameEn;
 final  List<ConsentProcedure> _procedures;
@override@JsonKey() List<ConsentProcedure> get procedures {
  if (_procedures is EqualUnmodifiableListView) return _procedures;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_procedures);
}

/// A general consent: the template it was made from (`general_template`; null on other records and on servers
/// before it), the answers to its fields as stored (`{key: answer}`) and that version's field definitions.
@override final  TemplateSummary? generalTemplate;
 final  Map<String, Object?> _fields;
@override@JsonKey() Map<String, Object?> get fields {
  if (_fields is EqualUnmodifiableMapView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_fields);
}

 final  List<TemplateField> _templateFields;
@override@JsonKey() List<TemplateField> get templateFields {
  if (_templateFields is EqualUnmodifiableListView) return _templateFields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_templateFields);
}

@override@JsonKey() final  bool localAnaesthesia;
@override@JsonKey() final  bool radiography;
@override@JsonKey() final  bool gaPlanned;
@override@JsonKey() final  bool isMinor;
@override@JsonKey() final  LanguageLayout languageLayout;
/// «القسم / الوحدة», as given at creation.
@override final  String? department;
@override@JsonKey() final  String identitySource;
@override@JsonKey() final  int currentRevisionNo;
@override@JsonKey() final  bool usesDraftContent;
@override final  DateTime? signedAt;
/// `DCV-` and 10 characters, once signed (§12.1).
@override final  String? verificationCode;
@override final  String? pdfSha256;
/// The doctor who gave the final approval.
@override final  String? finalizedById;
@override final  String? finalizedByName;
@override final  DateTime? withdrawnAt;
@override final  DateTime? supersededAt;
/// The corrected consent that replaced this one.
@override final  String? supersededById;
/// The signed consent this corrected one replaces (§12.3).
@override final  String? supersedesId;
/// The GA, withdrawal and addendum records hanging off this one.
 final  List<ConsentChild> _children;
/// The GA, withdrawal and addendum records hanging off this one.
@override@JsonKey() List<ConsentChild> get children {
  if (_children is EqualUnmodifiableListView) return _children;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_children);
}

/// The optional witnesses (§11.1), in the order they were added.
 final  List<ConsentWitness> _witnesses;
/// The optional witnesses (§11.1), in the order they were added.
@override@JsonKey() List<ConsentWitness> get witnesses {
  if (_witnesses is EqualUnmodifiableListView) return _witnesses;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_witnesses);
}

/// IANA name; times are shown in it (§9.6).
@override@JsonKey() final  String clinicTimezone;

/// Create a copy of Consent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsentCopyWith<_Consent> get copyWith => __$ConsentCopyWithImpl<_Consent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Consent&&(identical(other.summary, summary) || other.summary == summary)&&(identical(other.doctorId, doctorId) || other.doctorId == doctorId)&&(identical(other.doctorName, doctorName) || other.doctorName == doctorName)&&(identical(other.clinicId, clinicId) || other.clinicId == clinicId)&&(identical(other.clinicNameAr, clinicNameAr) || other.clinicNameAr == clinicNameAr)&&(identical(other.clinicNameEn, clinicNameEn) || other.clinicNameEn == clinicNameEn)&&const DeepCollectionEquality().equals(other.procedures, _procedures)&&(identical(other.generalTemplate, generalTemplate) || other.generalTemplate == generalTemplate)&&const DeepCollectionEquality().equals(other.fields, _fields)&&const DeepCollectionEquality().equals(other.templateFields, _templateFields)&&(identical(other.localAnaesthesia, localAnaesthesia) || other.localAnaesthesia == localAnaesthesia)&&(identical(other.radiography, radiography) || other.radiography == radiography)&&(identical(other.gaPlanned, gaPlanned) || other.gaPlanned == gaPlanned)&&(identical(other.isMinor, isMinor) || other.isMinor == isMinor)&&(identical(other.languageLayout, languageLayout) || other.languageLayout == languageLayout)&&(identical(other.department, department) || other.department == department)&&(identical(other.identitySource, identitySource) || other.identitySource == identitySource)&&(identical(other.currentRevisionNo, currentRevisionNo) || other.currentRevisionNo == currentRevisionNo)&&(identical(other.usesDraftContent, usesDraftContent) || other.usesDraftContent == usesDraftContent)&&(identical(other.signedAt, signedAt) || other.signedAt == signedAt)&&(identical(other.verificationCode, verificationCode) || other.verificationCode == verificationCode)&&(identical(other.pdfSha256, pdfSha256) || other.pdfSha256 == pdfSha256)&&(identical(other.finalizedById, finalizedById) || other.finalizedById == finalizedById)&&(identical(other.finalizedByName, finalizedByName) || other.finalizedByName == finalizedByName)&&(identical(other.withdrawnAt, withdrawnAt) || other.withdrawnAt == withdrawnAt)&&(identical(other.supersededAt, supersededAt) || other.supersededAt == supersededAt)&&(identical(other.supersededById, supersededById) || other.supersededById == supersededById)&&(identical(other.supersedesId, supersedesId) || other.supersedesId == supersedesId)&&const DeepCollectionEquality().equals(other.children, _children)&&const DeepCollectionEquality().equals(other.witnesses, _witnesses)&&(identical(other.clinicTimezone, clinicTimezone) || other.clinicTimezone == clinicTimezone));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,summary,doctorId,doctorName,clinicId,clinicNameAr,clinicNameEn,const DeepCollectionEquality().hash(_procedures),generalTemplate,const DeepCollectionEquality().hash(_fields),const DeepCollectionEquality().hash(_templateFields),localAnaesthesia,radiography,gaPlanned,isMinor,languageLayout,department,identitySource,currentRevisionNo,usesDraftContent,signedAt,verificationCode,pdfSha256,finalizedById,finalizedByName,withdrawnAt,supersededAt,supersededById,supersedesId,const DeepCollectionEquality().hash(_children),const DeepCollectionEquality().hash(_witnesses),clinicTimezone]);
}

@override
String toString() {
    return 'Consent(summary: $summary, doctorId: $doctorId, doctorName: $doctorName, clinicId: $clinicId, clinicNameAr: $clinicNameAr, clinicNameEn: $clinicNameEn, procedures: $procedures, generalTemplate: $generalTemplate, fields: $fields, templateFields: $templateFields, localAnaesthesia: $localAnaesthesia, radiography: $radiography, gaPlanned: $gaPlanned, isMinor: $isMinor, languageLayout: $languageLayout, department: $department, identitySource: $identitySource, currentRevisionNo: $currentRevisionNo, usesDraftContent: $usesDraftContent, signedAt: $signedAt, verificationCode: $verificationCode, pdfSha256: $pdfSha256, finalizedById: $finalizedById, finalizedByName: $finalizedByName, withdrawnAt: $withdrawnAt, supersededAt: $supersededAt, supersededById: $supersededById, supersedesId: $supersedesId, children: $children, witnesses: $witnesses, clinicTimezone: $clinicTimezone)';
}


}

/// @nodoc
abstract mixin class _$ConsentCopyWith<$Res> implements $ConsentCopyWith<$Res> {
  factory _$ConsentCopyWith(_Consent value, $Res Function(_Consent) _then) = __$ConsentCopyWithImpl;
@override @useResult
$Res call({
 ConsentSummary summary, String? doctorId, String doctorName, String? clinicId, String clinicNameAr, String? clinicNameEn, List<ConsentProcedure> procedures, TemplateSummary? generalTemplate, Map<String, Object?> fields, List<TemplateField> templateFields, bool localAnaesthesia, bool radiography, bool gaPlanned, bool isMinor, LanguageLayout languageLayout, String? department, String identitySource, int currentRevisionNo, bool usesDraftContent, DateTime? signedAt, String? verificationCode, String? pdfSha256, String? finalizedById, String? finalizedByName, DateTime? withdrawnAt, DateTime? supersededAt, String? supersededById, String? supersedesId, List<ConsentChild> children, List<ConsentWitness> witnesses, String clinicTimezone
});


@override $ConsentSummaryCopyWith<$Res> get summary;@override $TemplateSummaryCopyWith<$Res>? get generalTemplate;

}
/// @nodoc
class __$ConsentCopyWithImpl<$Res>
    implements _$ConsentCopyWith<$Res> {
  __$ConsentCopyWithImpl(this._self, this._then);

  final _Consent _self;
  final $Res Function(_Consent) _then;

/// Create a copy of Consent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? summary = null,Object? doctorId = freezed,Object? doctorName = null,Object? clinicId = freezed,Object? clinicNameAr = null,Object? clinicNameEn = freezed,Object? procedures = null,Object? generalTemplate = freezed,Object? fields = null,Object? templateFields = null,Object? localAnaesthesia = null,Object? radiography = null,Object? gaPlanned = null,Object? isMinor = null,Object? languageLayout = null,Object? department = freezed,Object? identitySource = null,Object? currentRevisionNo = null,Object? usesDraftContent = null,Object? signedAt = freezed,Object? verificationCode = freezed,Object? pdfSha256 = freezed,Object? finalizedById = freezed,Object? finalizedByName = freezed,Object? withdrawnAt = freezed,Object? supersededAt = freezed,Object? supersededById = freezed,Object? supersedesId = freezed,Object? children = null,Object? witnesses = null,Object? clinicTimezone = null,}) {
  return _then(_Consent(
summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as ConsentSummary,doctorId: freezed == doctorId ? _self.doctorId : doctorId // ignore: cast_nullable_to_non_nullable
as String?,doctorName: null == doctorName ? _self.doctorName : doctorName // ignore: cast_nullable_to_non_nullable
as String,clinicId: freezed == clinicId ? _self.clinicId : clinicId // ignore: cast_nullable_to_non_nullable
as String?,clinicNameAr: null == clinicNameAr ? _self.clinicNameAr : clinicNameAr // ignore: cast_nullable_to_non_nullable
as String,clinicNameEn: freezed == clinicNameEn ? _self.clinicNameEn : clinicNameEn // ignore: cast_nullable_to_non_nullable
as String?,procedures: null == procedures ? _self._procedures : procedures // ignore: cast_nullable_to_non_nullable
as List<ConsentProcedure>,generalTemplate: freezed == generalTemplate ? _self.generalTemplate : generalTemplate // ignore: cast_nullable_to_non_nullable
as TemplateSummary?,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,templateFields: null == templateFields ? _self._templateFields : templateFields // ignore: cast_nullable_to_non_nullable
as List<TemplateField>,localAnaesthesia: null == localAnaesthesia ? _self.localAnaesthesia : localAnaesthesia // ignore: cast_nullable_to_non_nullable
as bool,radiography: null == radiography ? _self.radiography : radiography // ignore: cast_nullable_to_non_nullable
as bool,gaPlanned: null == gaPlanned ? _self.gaPlanned : gaPlanned // ignore: cast_nullable_to_non_nullable
as bool,isMinor: null == isMinor ? _self.isMinor : isMinor // ignore: cast_nullable_to_non_nullable
as bool,languageLayout: null == languageLayout ? _self.languageLayout : languageLayout // ignore: cast_nullable_to_non_nullable
as LanguageLayout,department: freezed == department ? _self.department : department // ignore: cast_nullable_to_non_nullable
as String?,identitySource: null == identitySource ? _self.identitySource : identitySource // ignore: cast_nullable_to_non_nullable
as String,currentRevisionNo: null == currentRevisionNo ? _self.currentRevisionNo : currentRevisionNo // ignore: cast_nullable_to_non_nullable
as int,usesDraftContent: null == usesDraftContent ? _self.usesDraftContent : usesDraftContent // ignore: cast_nullable_to_non_nullable
as bool,signedAt: freezed == signedAt ? _self.signedAt : signedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,verificationCode: freezed == verificationCode ? _self.verificationCode : verificationCode // ignore: cast_nullable_to_non_nullable
as String?,pdfSha256: freezed == pdfSha256 ? _self.pdfSha256 : pdfSha256 // ignore: cast_nullable_to_non_nullable
as String?,finalizedById: freezed == finalizedById ? _self.finalizedById : finalizedById // ignore: cast_nullable_to_non_nullable
as String?,finalizedByName: freezed == finalizedByName ? _self.finalizedByName : finalizedByName // ignore: cast_nullable_to_non_nullable
as String?,withdrawnAt: freezed == withdrawnAt ? _self.withdrawnAt : withdrawnAt // ignore: cast_nullable_to_non_nullable
as DateTime?,supersededAt: freezed == supersededAt ? _self.supersededAt : supersededAt // ignore: cast_nullable_to_non_nullable
as DateTime?,supersededById: freezed == supersededById ? _self.supersededById : supersededById // ignore: cast_nullable_to_non_nullable
as String?,supersedesId: freezed == supersedesId ? _self.supersedesId : supersedesId // ignore: cast_nullable_to_non_nullable
as String?,children: null == children ? _self._children : children // ignore: cast_nullable_to_non_nullable
as List<ConsentChild>,witnesses: null == witnesses ? _self._witnesses : witnesses // ignore: cast_nullable_to_non_nullable
as List<ConsentWitness>,clinicTimezone: null == clinicTimezone ? _self.clinicTimezone : clinicTimezone // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of Consent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConsentSummaryCopyWith<$Res> get summary {
  
  return $ConsentSummaryCopyWith<$Res>(_self.summary, (value) {
    return _then(_self.copyWith(summary: value));
  });
}/// Create a copy of Consent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TemplateSummaryCopyWith<$Res>? get generalTemplate {
    if (_self.generalTemplate == null) {
    return null;
  }

  return $TemplateSummaryCopyWith<$Res>(_self.generalTemplate!, (value) {
    return _then(_self.copyWith(generalTemplate: value));
  });
}
}

/// @nodoc
mixin _$ConsentChild {

 String get id; String get number; ConsentKind get kind; ConsentStatus get status;
/// Create a copy of ConsentChild
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsentChildCopyWith<ConsentChild> get copyWith => _$ConsentChildCopyWithImpl<ConsentChild>(this as ConsentChild, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ConsentChild;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsentChild&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.number, _this.number) || other.number == _this.number)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.status, _this.status) || other.status == _this.status));
}


@override
int get hashCode {
  final _this = this as ConsentChild;
  return Object.hash(runtimeType,_this.id,_this.number,_this.kind,_this.status);
}

@override
String toString() {
  final _this = this as ConsentChild;
  return 'ConsentChild(id: ${_this.id}, number: ${_this.number}, kind: ${_this.kind}, status: ${_this.status})';
}


}

/// @nodoc
abstract mixin class $ConsentChildCopyWith<$Res>  {
  factory $ConsentChildCopyWith(ConsentChild value, $Res Function(ConsentChild) _then) = _$ConsentChildCopyWithImpl;
@useResult
$Res call({
 String id, String number, ConsentKind kind, ConsentStatus status
});




}
/// @nodoc
class _$ConsentChildCopyWithImpl<$Res>
    implements $ConsentChildCopyWith<$Res> {
  _$ConsentChildCopyWithImpl(this._self, this._then);

  final ConsentChild _self;
  final $Res Function(ConsentChild) _then;

/// Create a copy of ConsentChild
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? number = null,Object? kind = null,Object? status = null,}) {
  return _then(ConsentChild(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ConsentKind,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ConsentStatus,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsentChild].
extension ConsentChildPatterns on ConsentChild {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsentChild value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsentChild() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsentChild value)  $default,){
final _that = this;
switch (_that) {
case _ConsentChild():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsentChild value)?  $default,){
final _that = this;
switch (_that) {
case _ConsentChild() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String number,  ConsentKind kind,  ConsentStatus status)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsentChild() when $default != null:
return $default(_that.id,_that.number,_that.kind,_that.status);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String number,  ConsentKind kind,  ConsentStatus status)  $default,) {final _that = this;
switch (_that) {
case _ConsentChild():
return $default(_that.id,_that.number,_that.kind,_that.status);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String number,  ConsentKind kind,  ConsentStatus status)?  $default,) {final _that = this;
switch (_that) {
case _ConsentChild() when $default != null:
return $default(_that.id,_that.number,_that.kind,_that.status);case _:
  return null;

}
}

}

/// @nodoc


class _ConsentChild implements ConsentChild {
  const _ConsentChild({required this.id, required this.number, required this.kind, required this.status});
  

@override final  String id;
@override final  String number;
@override final  ConsentKind kind;
@override final  ConsentStatus status;

/// Create a copy of ConsentChild
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsentChildCopyWith<_ConsentChild> get copyWith => __$ConsentChildCopyWithImpl<_ConsentChild>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsentChild&&(identical(other.id, id) || other.id == id)&&(identical(other.number, number) || other.number == number)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.status, status) || other.status == status));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,number,kind,status);
}

@override
String toString() {
    return 'ConsentChild(id: $id, number: $number, kind: $kind, status: $status)';
}


}

/// @nodoc
abstract mixin class _$ConsentChildCopyWith<$Res> implements $ConsentChildCopyWith<$Res> {
  factory _$ConsentChildCopyWith(_ConsentChild value, $Res Function(_ConsentChild) _then) = __$ConsentChildCopyWithImpl;
@override @useResult
$Res call({
 String id, String number, ConsentKind kind, ConsentStatus status
});




}
/// @nodoc
class __$ConsentChildCopyWithImpl<$Res>
    implements _$ConsentChildCopyWith<$Res> {
  __$ConsentChildCopyWithImpl(this._self, this._then);

  final _ConsentChild _self;
  final $Res Function(_ConsentChild) _then;

/// Create a copy of ConsentChild
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? number = null,Object? kind = null,Object? status = null,}) {
  return _then(_ConsentChild(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ConsentKind,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ConsentStatus,
  ));
}


}

/// @nodoc
mixin _$ConsentWitness {

 String get id; String get fullName; DateTime? get signedAt;
/// Create a copy of ConsentWitness
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsentWitnessCopyWith<ConsentWitness> get copyWith => _$ConsentWitnessCopyWithImpl<ConsentWitness>(this as ConsentWitness, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ConsentWitness;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsentWitness&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.fullName, _this.fullName) || other.fullName == _this.fullName)&&(identical(other.signedAt, _this.signedAt) || other.signedAt == _this.signedAt));
}


@override
int get hashCode {
  final _this = this as ConsentWitness;
  return Object.hash(runtimeType,_this.id,_this.fullName,_this.signedAt);
}

@override
String toString() {
  final _this = this as ConsentWitness;
  return 'ConsentWitness(id: ${_this.id}, fullName: ${_this.fullName}, signedAt: ${_this.signedAt})';
}


}

/// @nodoc
abstract mixin class $ConsentWitnessCopyWith<$Res>  {
  factory $ConsentWitnessCopyWith(ConsentWitness value, $Res Function(ConsentWitness) _then) = _$ConsentWitnessCopyWithImpl;
@useResult
$Res call({
 String id, String fullName, DateTime? signedAt
});




}
/// @nodoc
class _$ConsentWitnessCopyWithImpl<$Res>
    implements $ConsentWitnessCopyWith<$Res> {
  _$ConsentWitnessCopyWithImpl(this._self, this._then);

  final ConsentWitness _self;
  final $Res Function(ConsentWitness) _then;

/// Create a copy of ConsentWitness
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? fullName = null,Object? signedAt = freezed,}) {
  return _then(ConsentWitness(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,signedAt: freezed == signedAt ? _self.signedAt : signedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsentWitness].
extension ConsentWitnessPatterns on ConsentWitness {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsentWitness value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsentWitness() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsentWitness value)  $default,){
final _that = this;
switch (_that) {
case _ConsentWitness():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsentWitness value)?  $default,){
final _that = this;
switch (_that) {
case _ConsentWitness() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String fullName,  DateTime? signedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsentWitness() when $default != null:
return $default(_that.id,_that.fullName,_that.signedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String fullName,  DateTime? signedAt)  $default,) {final _that = this;
switch (_that) {
case _ConsentWitness():
return $default(_that.id,_that.fullName,_that.signedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String fullName,  DateTime? signedAt)?  $default,) {final _that = this;
switch (_that) {
case _ConsentWitness() when $default != null:
return $default(_that.id,_that.fullName,_that.signedAt);case _:
  return null;

}
}

}

/// @nodoc


class _ConsentWitness implements ConsentWitness {
  const _ConsentWitness({required this.id, required this.fullName, this.signedAt});
  

@override final  String id;
@override final  String fullName;
@override final  DateTime? signedAt;

/// Create a copy of ConsentWitness
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsentWitnessCopyWith<_ConsentWitness> get copyWith => __$ConsentWitnessCopyWithImpl<_ConsentWitness>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsentWitness&&(identical(other.id, id) || other.id == id)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.signedAt, signedAt) || other.signedAt == signedAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,fullName,signedAt);
}

@override
String toString() {
    return 'ConsentWitness(id: $id, fullName: $fullName, signedAt: $signedAt)';
}


}

/// @nodoc
abstract mixin class _$ConsentWitnessCopyWith<$Res> implements $ConsentWitnessCopyWith<$Res> {
  factory _$ConsentWitnessCopyWith(_ConsentWitness value, $Res Function(_ConsentWitness) _then) = __$ConsentWitnessCopyWithImpl;
@override @useResult
$Res call({
 String id, String fullName, DateTime? signedAt
});




}
/// @nodoc
class __$ConsentWitnessCopyWithImpl<$Res>
    implements _$ConsentWitnessCopyWith<$Res> {
  __$ConsentWitnessCopyWithImpl(this._self, this._then);

  final _ConsentWitness _self;
  final $Res Function(_ConsentWitness) _then;

/// Create a copy of ConsentWitness
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? fullName = null,Object? signedAt = freezed,}) {
  return _then(_ConsentWitness(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,signedAt: freezed == signedAt ? _self.signedAt : signedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$ConsentPage {

 List<ConsentSummary> get items; String? get nextCursor;
/// Create a copy of ConsentPage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsentPageCopyWith<ConsentPage> get copyWith => _$ConsentPageCopyWithImpl<ConsentPage>(this as ConsentPage, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ConsentPage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsentPage&&const DeepCollectionEquality().equals(other.items, _this.items)&&(identical(other.nextCursor, _this.nextCursor) || other.nextCursor == _this.nextCursor));
}


@override
int get hashCode {
  final _this = this as ConsentPage;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.items),_this.nextCursor);
}

@override
String toString() {
  final _this = this as ConsentPage;
  return 'ConsentPage(items: ${_this.items}, nextCursor: ${_this.nextCursor})';
}


}

/// @nodoc
abstract mixin class $ConsentPageCopyWith<$Res>  {
  factory $ConsentPageCopyWith(ConsentPage value, $Res Function(ConsentPage) _then) = _$ConsentPageCopyWithImpl;
@useResult
$Res call({
 List<ConsentSummary> items, String? nextCursor
});




}
/// @nodoc
class _$ConsentPageCopyWithImpl<$Res>
    implements $ConsentPageCopyWith<$Res> {
  _$ConsentPageCopyWithImpl(this._self, this._then);

  final ConsentPage _self;
  final $Res Function(ConsentPage) _then;

/// Create a copy of ConsentPage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? nextCursor = freezed,}) {
  return _then(ConsentPage(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<ConsentSummary>,nextCursor: freezed == nextCursor ? _self.nextCursor : nextCursor // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsentPage].
extension ConsentPagePatterns on ConsentPage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsentPage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsentPage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsentPage value)  $default,){
final _that = this;
switch (_that) {
case _ConsentPage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsentPage value)?  $default,){
final _that = this;
switch (_that) {
case _ConsentPage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<ConsentSummary> items,  String? nextCursor)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsentPage() when $default != null:
return $default(_that.items,_that.nextCursor);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<ConsentSummary> items,  String? nextCursor)  $default,) {final _that = this;
switch (_that) {
case _ConsentPage():
return $default(_that.items,_that.nextCursor);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<ConsentSummary> items,  String? nextCursor)?  $default,) {final _that = this;
switch (_that) {
case _ConsentPage() when $default != null:
return $default(_that.items,_that.nextCursor);case _:
  return null;

}
}

}

/// @nodoc


class _ConsentPage implements ConsentPage {
  const _ConsentPage({ List<ConsentSummary> items = const <ConsentSummary>[], this.nextCursor}): _items = items;
  

 final  List<ConsentSummary> _items;
@override@JsonKey() List<ConsentSummary> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override final  String? nextCursor;

/// Create a copy of ConsentPage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsentPageCopyWith<_ConsentPage> get copyWith => __$ConsentPageCopyWithImpl<_ConsentPage>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsentPage&&const DeepCollectionEquality().equals(other.items, _items)&&(identical(other.nextCursor, nextCursor) || other.nextCursor == nextCursor));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),nextCursor);
}

@override
String toString() {
    return 'ConsentPage(items: $items, nextCursor: $nextCursor)';
}


}

/// @nodoc
abstract mixin class _$ConsentPageCopyWith<$Res> implements $ConsentPageCopyWith<$Res> {
  factory _$ConsentPageCopyWith(_ConsentPage value, $Res Function(_ConsentPage) _then) = __$ConsentPageCopyWithImpl;
@override @useResult
$Res call({
 List<ConsentSummary> items, String? nextCursor
});




}
/// @nodoc
class __$ConsentPageCopyWithImpl<$Res>
    implements _$ConsentPageCopyWith<$Res> {
  __$ConsentPageCopyWithImpl(this._self, this._then);

  final _ConsentPage _self;
  final $Res Function(_ConsentPage) _then;

/// Create a copy of ConsentPage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? nextCursor = freezed,}) {
  return _then(_ConsentPage(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<ConsentSummary>,nextCursor: freezed == nextCursor ? _self.nextCursor : nextCursor // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$ConsentQuery {

/// A consent number (exact or prefix), or a patient's national ID, mobile, file number or name words.
 String? get q; List<ConsentStatus> get statuses; List<ConsentKind> get kinds; String? get patientId; String? get procedureId; String? get specialtyId; DateTime? get createdFrom; DateTime? get createdTo; DateTime? get signedFrom; DateTime? get signedTo; bool? get hasGa;/// Only patients with a recorded age match an age filter.
 int? get ageMin; int? get ageMax; ConsentSort get sort;
/// Create a copy of ConsentQuery
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsentQueryCopyWith<ConsentQuery> get copyWith => _$ConsentQueryCopyWithImpl<ConsentQuery>(this as ConsentQuery, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ConsentQuery;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsentQuery&&(identical(other.q, _this.q) || other.q == _this.q)&&const DeepCollectionEquality().equals(other.statuses, _this.statuses)&&const DeepCollectionEquality().equals(other.kinds, _this.kinds)&&(identical(other.patientId, _this.patientId) || other.patientId == _this.patientId)&&(identical(other.procedureId, _this.procedureId) || other.procedureId == _this.procedureId)&&(identical(other.specialtyId, _this.specialtyId) || other.specialtyId == _this.specialtyId)&&(identical(other.createdFrom, _this.createdFrom) || other.createdFrom == _this.createdFrom)&&(identical(other.createdTo, _this.createdTo) || other.createdTo == _this.createdTo)&&(identical(other.signedFrom, _this.signedFrom) || other.signedFrom == _this.signedFrom)&&(identical(other.signedTo, _this.signedTo) || other.signedTo == _this.signedTo)&&(identical(other.hasGa, _this.hasGa) || other.hasGa == _this.hasGa)&&(identical(other.ageMin, _this.ageMin) || other.ageMin == _this.ageMin)&&(identical(other.ageMax, _this.ageMax) || other.ageMax == _this.ageMax)&&(identical(other.sort, _this.sort) || other.sort == _this.sort));
}


@override
int get hashCode {
  final _this = this as ConsentQuery;
  return Object.hash(runtimeType,_this.q,const DeepCollectionEquality().hash(_this.statuses),const DeepCollectionEquality().hash(_this.kinds),_this.patientId,_this.procedureId,_this.specialtyId,_this.createdFrom,_this.createdTo,_this.signedFrom,_this.signedTo,_this.hasGa,_this.ageMin,_this.ageMax,_this.sort);
}

@override
String toString() {
  final _this = this as ConsentQuery;
  return 'ConsentQuery(q: ${_this.q}, statuses: ${_this.statuses}, kinds: ${_this.kinds}, patientId: ${_this.patientId}, procedureId: ${_this.procedureId}, specialtyId: ${_this.specialtyId}, createdFrom: ${_this.createdFrom}, createdTo: ${_this.createdTo}, signedFrom: ${_this.signedFrom}, signedTo: ${_this.signedTo}, hasGa: ${_this.hasGa}, ageMin: ${_this.ageMin}, ageMax: ${_this.ageMax}, sort: ${_this.sort})';
}


}

/// @nodoc
abstract mixin class $ConsentQueryCopyWith<$Res>  {
  factory $ConsentQueryCopyWith(ConsentQuery value, $Res Function(ConsentQuery) _then) = _$ConsentQueryCopyWithImpl;
@useResult
$Res call({
 String? q, List<ConsentStatus> statuses, List<ConsentKind> kinds, String? patientId, String? procedureId, String? specialtyId, DateTime? createdFrom, DateTime? createdTo, DateTime? signedFrom, DateTime? signedTo, bool? hasGa, int? ageMin, int? ageMax, ConsentSort sort
});




}
/// @nodoc
class _$ConsentQueryCopyWithImpl<$Res>
    implements $ConsentQueryCopyWith<$Res> {
  _$ConsentQueryCopyWithImpl(this._self, this._then);

  final ConsentQuery _self;
  final $Res Function(ConsentQuery) _then;

/// Create a copy of ConsentQuery
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? q = freezed,Object? statuses = null,Object? kinds = null,Object? patientId = freezed,Object? procedureId = freezed,Object? specialtyId = freezed,Object? createdFrom = freezed,Object? createdTo = freezed,Object? signedFrom = freezed,Object? signedTo = freezed,Object? hasGa = freezed,Object? ageMin = freezed,Object? ageMax = freezed,Object? sort = null,}) {
  return _then(ConsentQuery(
q: freezed == q ? _self.q : q // ignore: cast_nullable_to_non_nullable
as String?,statuses: null == statuses ? _self.statuses : statuses // ignore: cast_nullable_to_non_nullable
as List<ConsentStatus>,kinds: null == kinds ? _self.kinds : kinds // ignore: cast_nullable_to_non_nullable
as List<ConsentKind>,patientId: freezed == patientId ? _self.patientId : patientId // ignore: cast_nullable_to_non_nullable
as String?,procedureId: freezed == procedureId ? _self.procedureId : procedureId // ignore: cast_nullable_to_non_nullable
as String?,specialtyId: freezed == specialtyId ? _self.specialtyId : specialtyId // ignore: cast_nullable_to_non_nullable
as String?,createdFrom: freezed == createdFrom ? _self.createdFrom : createdFrom // ignore: cast_nullable_to_non_nullable
as DateTime?,createdTo: freezed == createdTo ? _self.createdTo : createdTo // ignore: cast_nullable_to_non_nullable
as DateTime?,signedFrom: freezed == signedFrom ? _self.signedFrom : signedFrom // ignore: cast_nullable_to_non_nullable
as DateTime?,signedTo: freezed == signedTo ? _self.signedTo : signedTo // ignore: cast_nullable_to_non_nullable
as DateTime?,hasGa: freezed == hasGa ? _self.hasGa : hasGa // ignore: cast_nullable_to_non_nullable
as bool?,ageMin: freezed == ageMin ? _self.ageMin : ageMin // ignore: cast_nullable_to_non_nullable
as int?,ageMax: freezed == ageMax ? _self.ageMax : ageMax // ignore: cast_nullable_to_non_nullable
as int?,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as ConsentSort,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsentQuery].
extension ConsentQueryPatterns on ConsentQuery {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsentQuery value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsentQuery() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsentQuery value)  $default,){
final _that = this;
switch (_that) {
case _ConsentQuery():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsentQuery value)?  $default,){
final _that = this;
switch (_that) {
case _ConsentQuery() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? q,  List<ConsentStatus> statuses,  List<ConsentKind> kinds,  String? patientId,  String? procedureId,  String? specialtyId,  DateTime? createdFrom,  DateTime? createdTo,  DateTime? signedFrom,  DateTime? signedTo,  bool? hasGa,  int? ageMin,  int? ageMax,  ConsentSort sort)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsentQuery() when $default != null:
return $default(_that.q,_that.statuses,_that.kinds,_that.patientId,_that.procedureId,_that.specialtyId,_that.createdFrom,_that.createdTo,_that.signedFrom,_that.signedTo,_that.hasGa,_that.ageMin,_that.ageMax,_that.sort);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? q,  List<ConsentStatus> statuses,  List<ConsentKind> kinds,  String? patientId,  String? procedureId,  String? specialtyId,  DateTime? createdFrom,  DateTime? createdTo,  DateTime? signedFrom,  DateTime? signedTo,  bool? hasGa,  int? ageMin,  int? ageMax,  ConsentSort sort)  $default,) {final _that = this;
switch (_that) {
case _ConsentQuery():
return $default(_that.q,_that.statuses,_that.kinds,_that.patientId,_that.procedureId,_that.specialtyId,_that.createdFrom,_that.createdTo,_that.signedFrom,_that.signedTo,_that.hasGa,_that.ageMin,_that.ageMax,_that.sort);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? q,  List<ConsentStatus> statuses,  List<ConsentKind> kinds,  String? patientId,  String? procedureId,  String? specialtyId,  DateTime? createdFrom,  DateTime? createdTo,  DateTime? signedFrom,  DateTime? signedTo,  bool? hasGa,  int? ageMin,  int? ageMax,  ConsentSort sort)?  $default,) {final _that = this;
switch (_that) {
case _ConsentQuery() when $default != null:
return $default(_that.q,_that.statuses,_that.kinds,_that.patientId,_that.procedureId,_that.specialtyId,_that.createdFrom,_that.createdTo,_that.signedFrom,_that.signedTo,_that.hasGa,_that.ageMin,_that.ageMax,_that.sort);case _:
  return null;

}
}

}

/// @nodoc


class _ConsentQuery extends ConsentQuery {
  const _ConsentQuery({this.q,  List<ConsentStatus> statuses = const <ConsentStatus>[],  List<ConsentKind> kinds = const <ConsentKind>[], this.patientId, this.procedureId, this.specialtyId, this.createdFrom, this.createdTo, this.signedFrom, this.signedTo, this.hasGa, this.ageMin, this.ageMax, this.sort = ConsentSort.createdAt}): _statuses = statuses,_kinds = kinds,super._();
  

/// A consent number (exact or prefix), or a patient's national ID, mobile, file number or name words.
@override final  String? q;
 final  List<ConsentStatus> _statuses;
@override@JsonKey() List<ConsentStatus> get statuses {
  if (_statuses is EqualUnmodifiableListView) return _statuses;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_statuses);
}

 final  List<ConsentKind> _kinds;
@override@JsonKey() List<ConsentKind> get kinds {
  if (_kinds is EqualUnmodifiableListView) return _kinds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_kinds);
}

@override final  String? patientId;
@override final  String? procedureId;
@override final  String? specialtyId;
@override final  DateTime? createdFrom;
@override final  DateTime? createdTo;
@override final  DateTime? signedFrom;
@override final  DateTime? signedTo;
@override final  bool? hasGa;
/// Only patients with a recorded age match an age filter.
@override final  int? ageMin;
@override final  int? ageMax;
@override@JsonKey() final  ConsentSort sort;

/// Create a copy of ConsentQuery
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsentQueryCopyWith<_ConsentQuery> get copyWith => __$ConsentQueryCopyWithImpl<_ConsentQuery>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsentQuery&&(identical(other.q, q) || other.q == q)&&const DeepCollectionEquality().equals(other.statuses, _statuses)&&const DeepCollectionEquality().equals(other.kinds, _kinds)&&(identical(other.patientId, patientId) || other.patientId == patientId)&&(identical(other.procedureId, procedureId) || other.procedureId == procedureId)&&(identical(other.specialtyId, specialtyId) || other.specialtyId == specialtyId)&&(identical(other.createdFrom, createdFrom) || other.createdFrom == createdFrom)&&(identical(other.createdTo, createdTo) || other.createdTo == createdTo)&&(identical(other.signedFrom, signedFrom) || other.signedFrom == signedFrom)&&(identical(other.signedTo, signedTo) || other.signedTo == signedTo)&&(identical(other.hasGa, hasGa) || other.hasGa == hasGa)&&(identical(other.ageMin, ageMin) || other.ageMin == ageMin)&&(identical(other.ageMax, ageMax) || other.ageMax == ageMax)&&(identical(other.sort, sort) || other.sort == sort));
}


@override
int get hashCode {
    return Object.hash(runtimeType,q,const DeepCollectionEquality().hash(_statuses),const DeepCollectionEquality().hash(_kinds),patientId,procedureId,specialtyId,createdFrom,createdTo,signedFrom,signedTo,hasGa,ageMin,ageMax,sort);
}

@override
String toString() {
    return 'ConsentQuery(q: $q, statuses: $statuses, kinds: $kinds, patientId: $patientId, procedureId: $procedureId, specialtyId: $specialtyId, createdFrom: $createdFrom, createdTo: $createdTo, signedFrom: $signedFrom, signedTo: $signedTo, hasGa: $hasGa, ageMin: $ageMin, ageMax: $ageMax, sort: $sort)';
}


}

/// @nodoc
abstract mixin class _$ConsentQueryCopyWith<$Res> implements $ConsentQueryCopyWith<$Res> {
  factory _$ConsentQueryCopyWith(_ConsentQuery value, $Res Function(_ConsentQuery) _then) = __$ConsentQueryCopyWithImpl;
@override @useResult
$Res call({
 String? q, List<ConsentStatus> statuses, List<ConsentKind> kinds, String? patientId, String? procedureId, String? specialtyId, DateTime? createdFrom, DateTime? createdTo, DateTime? signedFrom, DateTime? signedTo, bool? hasGa, int? ageMin, int? ageMax, ConsentSort sort
});




}
/// @nodoc
class __$ConsentQueryCopyWithImpl<$Res>
    implements _$ConsentQueryCopyWith<$Res> {
  __$ConsentQueryCopyWithImpl(this._self, this._then);

  final _ConsentQuery _self;
  final $Res Function(_ConsentQuery) _then;

/// Create a copy of ConsentQuery
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? q = freezed,Object? statuses = null,Object? kinds = null,Object? patientId = freezed,Object? procedureId = freezed,Object? specialtyId = freezed,Object? createdFrom = freezed,Object? createdTo = freezed,Object? signedFrom = freezed,Object? signedTo = freezed,Object? hasGa = freezed,Object? ageMin = freezed,Object? ageMax = freezed,Object? sort = null,}) {
  return _then(_ConsentQuery(
q: freezed == q ? _self.q : q // ignore: cast_nullable_to_non_nullable
as String?,statuses: null == statuses ? _self._statuses : statuses // ignore: cast_nullable_to_non_nullable
as List<ConsentStatus>,kinds: null == kinds ? _self._kinds : kinds // ignore: cast_nullable_to_non_nullable
as List<ConsentKind>,patientId: freezed == patientId ? _self.patientId : patientId // ignore: cast_nullable_to_non_nullable
as String?,procedureId: freezed == procedureId ? _self.procedureId : procedureId // ignore: cast_nullable_to_non_nullable
as String?,specialtyId: freezed == specialtyId ? _self.specialtyId : specialtyId // ignore: cast_nullable_to_non_nullable
as String?,createdFrom: freezed == createdFrom ? _self.createdFrom : createdFrom // ignore: cast_nullable_to_non_nullable
as DateTime?,createdTo: freezed == createdTo ? _self.createdTo : createdTo // ignore: cast_nullable_to_non_nullable
as DateTime?,signedFrom: freezed == signedFrom ? _self.signedFrom : signedFrom // ignore: cast_nullable_to_non_nullable
as DateTime?,signedTo: freezed == signedTo ? _self.signedTo : signedTo // ignore: cast_nullable_to_non_nullable
as DateTime?,hasGa: freezed == hasGa ? _self.hasGa : hasGa // ignore: cast_nullable_to_non_nullable
as bool?,ageMin: freezed == ageMin ? _self.ageMin : ageMin // ignore: cast_nullable_to_non_nullable
as int?,ageMax: freezed == ageMax ? _self.ageMax : ageMax // ignore: cast_nullable_to_non_nullable
as int?,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as ConsentSort,
  ));
}


}

/// @nodoc
mixin _$BlockSource {

 String? get templateId; String? get versionId; String? get sectionId;
/// Create a copy of BlockSource
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BlockSourceCopyWith<BlockSource> get copyWith => _$BlockSourceCopyWithImpl<BlockSource>(this as BlockSource, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BlockSource;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BlockSource&&(identical(other.templateId, _this.templateId) || other.templateId == _this.templateId)&&(identical(other.versionId, _this.versionId) || other.versionId == _this.versionId)&&(identical(other.sectionId, _this.sectionId) || other.sectionId == _this.sectionId));
}


@override
int get hashCode {
  final _this = this as BlockSource;
  return Object.hash(runtimeType,_this.templateId,_this.versionId,_this.sectionId);
}

@override
String toString() {
  final _this = this as BlockSource;
  return 'BlockSource(templateId: ${_this.templateId}, versionId: ${_this.versionId}, sectionId: ${_this.sectionId})';
}


}

/// @nodoc
abstract mixin class $BlockSourceCopyWith<$Res>  {
  factory $BlockSourceCopyWith(BlockSource value, $Res Function(BlockSource) _then) = _$BlockSourceCopyWithImpl;
@useResult
$Res call({
 String? templateId, String? versionId, String? sectionId
});




}
/// @nodoc
class _$BlockSourceCopyWithImpl<$Res>
    implements $BlockSourceCopyWith<$Res> {
  _$BlockSourceCopyWithImpl(this._self, this._then);

  final BlockSource _self;
  final $Res Function(BlockSource) _then;

/// Create a copy of BlockSource
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? templateId = freezed,Object? versionId = freezed,Object? sectionId = freezed,}) {
  return _then(BlockSource(
templateId: freezed == templateId ? _self.templateId : templateId // ignore: cast_nullable_to_non_nullable
as String?,versionId: freezed == versionId ? _self.versionId : versionId // ignore: cast_nullable_to_non_nullable
as String?,sectionId: freezed == sectionId ? _self.sectionId : sectionId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [BlockSource].
extension BlockSourcePatterns on BlockSource {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BlockSource value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BlockSource() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BlockSource value)  $default,){
final _that = this;
switch (_that) {
case _BlockSource():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BlockSource value)?  $default,){
final _that = this;
switch (_that) {
case _BlockSource() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? templateId,  String? versionId,  String? sectionId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BlockSource() when $default != null:
return $default(_that.templateId,_that.versionId,_that.sectionId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? templateId,  String? versionId,  String? sectionId)  $default,) {final _that = this;
switch (_that) {
case _BlockSource():
return $default(_that.templateId,_that.versionId,_that.sectionId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? templateId,  String? versionId,  String? sectionId)?  $default,) {final _that = this;
switch (_that) {
case _BlockSource() when $default != null:
return $default(_that.templateId,_that.versionId,_that.sectionId);case _:
  return null;

}
}

}

/// @nodoc


class _BlockSource implements BlockSource {
  const _BlockSource({this.templateId, this.versionId, this.sectionId});
  

@override final  String? templateId;
@override final  String? versionId;
@override final  String? sectionId;

/// Create a copy of BlockSource
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BlockSourceCopyWith<_BlockSource> get copyWith => __$BlockSourceCopyWithImpl<_BlockSource>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BlockSource&&(identical(other.templateId, templateId) || other.templateId == templateId)&&(identical(other.versionId, versionId) || other.versionId == versionId)&&(identical(other.sectionId, sectionId) || other.sectionId == sectionId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,templateId,versionId,sectionId);
}

@override
String toString() {
    return 'BlockSource(templateId: $templateId, versionId: $versionId, sectionId: $sectionId)';
}


}

/// @nodoc
abstract mixin class _$BlockSourceCopyWith<$Res> implements $BlockSourceCopyWith<$Res> {
  factory _$BlockSourceCopyWith(_BlockSource value, $Res Function(_BlockSource) _then) = __$BlockSourceCopyWithImpl;
@override @useResult
$Res call({
 String? templateId, String? versionId, String? sectionId
});




}
/// @nodoc
class __$BlockSourceCopyWithImpl<$Res>
    implements _$BlockSourceCopyWith<$Res> {
  __$BlockSourceCopyWithImpl(this._self, this._then);

  final _BlockSource _self;
  final $Res Function(_BlockSource) _then;

/// Create a copy of BlockSource
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? templateId = freezed,Object? versionId = freezed,Object? sectionId = freezed,}) {
  return _then(_BlockSource(
templateId: freezed == templateId ? _self.templateId : templateId // ignore: cast_nullable_to_non_nullable
as String?,versionId: freezed == versionId ? _self.versionId : versionId // ignore: cast_nullable_to_non_nullable
as String?,sectionId: freezed == sectionId ? _self.sectionId : sectionId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$ConsentBlock {

 String get key; BlockGroup get group; int? get procedureIndex; String get sectionType; SectionCondition get condition; String? get dedupeKey; EditPolicy get editPolicy; bool get mandatory; bool get reviewOnChange; String get bodyAr; String get bodyEn; BlockSource get source;
/// Create a copy of ConsentBlock
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsentBlockCopyWith<ConsentBlock> get copyWith => _$ConsentBlockCopyWithImpl<ConsentBlock>(this as ConsentBlock, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ConsentBlock;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsentBlock&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.group, _this.group) || other.group == _this.group)&&(identical(other.procedureIndex, _this.procedureIndex) || other.procedureIndex == _this.procedureIndex)&&(identical(other.sectionType, _this.sectionType) || other.sectionType == _this.sectionType)&&(identical(other.condition, _this.condition) || other.condition == _this.condition)&&(identical(other.dedupeKey, _this.dedupeKey) || other.dedupeKey == _this.dedupeKey)&&(identical(other.editPolicy, _this.editPolicy) || other.editPolicy == _this.editPolicy)&&(identical(other.mandatory, _this.mandatory) || other.mandatory == _this.mandatory)&&(identical(other.reviewOnChange, _this.reviewOnChange) || other.reviewOnChange == _this.reviewOnChange)&&(identical(other.bodyAr, _this.bodyAr) || other.bodyAr == _this.bodyAr)&&(identical(other.bodyEn, _this.bodyEn) || other.bodyEn == _this.bodyEn)&&(identical(other.source, _this.source) || other.source == _this.source));
}


@override
int get hashCode {
  final _this = this as ConsentBlock;
  return Object.hash(runtimeType,_this.key,_this.group,_this.procedureIndex,_this.sectionType,_this.condition,_this.dedupeKey,_this.editPolicy,_this.mandatory,_this.reviewOnChange,_this.bodyAr,_this.bodyEn,_this.source);
}

@override
String toString() {
  final _this = this as ConsentBlock;
  return 'ConsentBlock(key: ${_this.key}, group: ${_this.group}, procedureIndex: ${_this.procedureIndex}, sectionType: ${_this.sectionType}, condition: ${_this.condition}, dedupeKey: ${_this.dedupeKey}, editPolicy: ${_this.editPolicy}, mandatory: ${_this.mandatory}, reviewOnChange: ${_this.reviewOnChange}, bodyAr: ${_this.bodyAr}, bodyEn: ${_this.bodyEn}, source: ${_this.source})';
}


}

/// @nodoc
abstract mixin class $ConsentBlockCopyWith<$Res>  {
  factory $ConsentBlockCopyWith(ConsentBlock value, $Res Function(ConsentBlock) _then) = _$ConsentBlockCopyWithImpl;
@useResult
$Res call({
 String key, BlockGroup group, int? procedureIndex, String sectionType, SectionCondition condition, String? dedupeKey, EditPolicy editPolicy, bool mandatory, bool reviewOnChange, String bodyAr, String bodyEn, BlockSource source
});


$BlockSourceCopyWith<$Res> get source;

}
/// @nodoc
class _$ConsentBlockCopyWithImpl<$Res>
    implements $ConsentBlockCopyWith<$Res> {
  _$ConsentBlockCopyWithImpl(this._self, this._then);

  final ConsentBlock _self;
  final $Res Function(ConsentBlock) _then;

/// Create a copy of ConsentBlock
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? group = null,Object? procedureIndex = freezed,Object? sectionType = null,Object? condition = null,Object? dedupeKey = freezed,Object? editPolicy = null,Object? mandatory = null,Object? reviewOnChange = null,Object? bodyAr = null,Object? bodyEn = null,Object? source = null,}) {
  return _then(ConsentBlock(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,group: null == group ? _self.group : group // ignore: cast_nullable_to_non_nullable
as BlockGroup,procedureIndex: freezed == procedureIndex ? _self.procedureIndex : procedureIndex // ignore: cast_nullable_to_non_nullable
as int?,sectionType: null == sectionType ? _self.sectionType : sectionType // ignore: cast_nullable_to_non_nullable
as String,condition: null == condition ? _self.condition : condition // ignore: cast_nullable_to_non_nullable
as SectionCondition,dedupeKey: freezed == dedupeKey ? _self.dedupeKey : dedupeKey // ignore: cast_nullable_to_non_nullable
as String?,editPolicy: null == editPolicy ? _self.editPolicy : editPolicy // ignore: cast_nullable_to_non_nullable
as EditPolicy,mandatory: null == mandatory ? _self.mandatory : mandatory // ignore: cast_nullable_to_non_nullable
as bool,reviewOnChange: null == reviewOnChange ? _self.reviewOnChange : reviewOnChange // ignore: cast_nullable_to_non_nullable
as bool,bodyAr: null == bodyAr ? _self.bodyAr : bodyAr // ignore: cast_nullable_to_non_nullable
as String,bodyEn: null == bodyEn ? _self.bodyEn : bodyEn // ignore: cast_nullable_to_non_nullable
as String,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as BlockSource,
  ));
}
/// Create a copy of ConsentBlock
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BlockSourceCopyWith<$Res> get source {
  
  return $BlockSourceCopyWith<$Res>(_self.source, (value) {
    return _then(_self.copyWith(source: value));
  });
}
}


/// Adds pattern-matching-related methods to [ConsentBlock].
extension ConsentBlockPatterns on ConsentBlock {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsentBlock value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsentBlock() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsentBlock value)  $default,){
final _that = this;
switch (_that) {
case _ConsentBlock():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsentBlock value)?  $default,){
final _that = this;
switch (_that) {
case _ConsentBlock() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key,  BlockGroup group,  int? procedureIndex,  String sectionType,  SectionCondition condition,  String? dedupeKey,  EditPolicy editPolicy,  bool mandatory,  bool reviewOnChange,  String bodyAr,  String bodyEn,  BlockSource source)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsentBlock() when $default != null:
return $default(_that.key,_that.group,_that.procedureIndex,_that.sectionType,_that.condition,_that.dedupeKey,_that.editPolicy,_that.mandatory,_that.reviewOnChange,_that.bodyAr,_that.bodyEn,_that.source);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key,  BlockGroup group,  int? procedureIndex,  String sectionType,  SectionCondition condition,  String? dedupeKey,  EditPolicy editPolicy,  bool mandatory,  bool reviewOnChange,  String bodyAr,  String bodyEn,  BlockSource source)  $default,) {final _that = this;
switch (_that) {
case _ConsentBlock():
return $default(_that.key,_that.group,_that.procedureIndex,_that.sectionType,_that.condition,_that.dedupeKey,_that.editPolicy,_that.mandatory,_that.reviewOnChange,_that.bodyAr,_that.bodyEn,_that.source);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key,  BlockGroup group,  int? procedureIndex,  String sectionType,  SectionCondition condition,  String? dedupeKey,  EditPolicy editPolicy,  bool mandatory,  bool reviewOnChange,  String bodyAr,  String bodyEn,  BlockSource source)?  $default,) {final _that = this;
switch (_that) {
case _ConsentBlock() when $default != null:
return $default(_that.key,_that.group,_that.procedureIndex,_that.sectionType,_that.condition,_that.dedupeKey,_that.editPolicy,_that.mandatory,_that.reviewOnChange,_that.bodyAr,_that.bodyEn,_that.source);case _:
  return null;

}
}

}

/// @nodoc


class _ConsentBlock extends ConsentBlock {
  const _ConsentBlock({required this.key, this.group = BlockGroup.procedure, this.procedureIndex, required this.sectionType, this.condition = SectionCondition.always, this.dedupeKey, this.editPolicy = EditPolicy.locked, this.mandatory = false, this.reviewOnChange = false, required this.bodyAr, required this.bodyEn, this.source = const BlockSource()}): super._();
  

@override final  String key;
@override@JsonKey() final  BlockGroup group;
@override final  int? procedureIndex;
@override final  String sectionType;
@override@JsonKey() final  SectionCondition condition;
@override final  String? dedupeKey;
@override@JsonKey() final  EditPolicy editPolicy;
@override@JsonKey() final  bool mandatory;
@override@JsonKey() final  bool reviewOnChange;
@override final  String bodyAr;
@override final  String bodyEn;
@override@JsonKey() final  BlockSource source;

/// Create a copy of ConsentBlock
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsentBlockCopyWith<_ConsentBlock> get copyWith => __$ConsentBlockCopyWithImpl<_ConsentBlock>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsentBlock&&(identical(other.key, key) || other.key == key)&&(identical(other.group, group) || other.group == group)&&(identical(other.procedureIndex, procedureIndex) || other.procedureIndex == procedureIndex)&&(identical(other.sectionType, sectionType) || other.sectionType == sectionType)&&(identical(other.condition, condition) || other.condition == condition)&&(identical(other.dedupeKey, dedupeKey) || other.dedupeKey == dedupeKey)&&(identical(other.editPolicy, editPolicy) || other.editPolicy == editPolicy)&&(identical(other.mandatory, mandatory) || other.mandatory == mandatory)&&(identical(other.reviewOnChange, reviewOnChange) || other.reviewOnChange == reviewOnChange)&&(identical(other.bodyAr, bodyAr) || other.bodyAr == bodyAr)&&(identical(other.bodyEn, bodyEn) || other.bodyEn == bodyEn)&&(identical(other.source, source) || other.source == source));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,group,procedureIndex,sectionType,condition,dedupeKey,editPolicy,mandatory,reviewOnChange,bodyAr,bodyEn,source);
}

@override
String toString() {
    return 'ConsentBlock(key: $key, group: $group, procedureIndex: $procedureIndex, sectionType: $sectionType, condition: $condition, dedupeKey: $dedupeKey, editPolicy: $editPolicy, mandatory: $mandatory, reviewOnChange: $reviewOnChange, bodyAr: $bodyAr, bodyEn: $bodyEn, source: $source)';
}


}

/// @nodoc
abstract mixin class _$ConsentBlockCopyWith<$Res> implements $ConsentBlockCopyWith<$Res> {
  factory _$ConsentBlockCopyWith(_ConsentBlock value, $Res Function(_ConsentBlock) _then) = __$ConsentBlockCopyWithImpl;
@override @useResult
$Res call({
 String key, BlockGroup group, int? procedureIndex, String sectionType, SectionCondition condition, String? dedupeKey, EditPolicy editPolicy, bool mandatory, bool reviewOnChange, String bodyAr, String bodyEn, BlockSource source
});


@override $BlockSourceCopyWith<$Res> get source;

}
/// @nodoc
class __$ConsentBlockCopyWithImpl<$Res>
    implements _$ConsentBlockCopyWith<$Res> {
  __$ConsentBlockCopyWithImpl(this._self, this._then);

  final _ConsentBlock _self;
  final $Res Function(_ConsentBlock) _then;

/// Create a copy of ConsentBlock
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? group = null,Object? procedureIndex = freezed,Object? sectionType = null,Object? condition = null,Object? dedupeKey = freezed,Object? editPolicy = null,Object? mandatory = null,Object? reviewOnChange = null,Object? bodyAr = null,Object? bodyEn = null,Object? source = null,}) {
  return _then(_ConsentBlock(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,group: null == group ? _self.group : group // ignore: cast_nullable_to_non_nullable
as BlockGroup,procedureIndex: freezed == procedureIndex ? _self.procedureIndex : procedureIndex // ignore: cast_nullable_to_non_nullable
as int?,sectionType: null == sectionType ? _self.sectionType : sectionType // ignore: cast_nullable_to_non_nullable
as String,condition: null == condition ? _self.condition : condition // ignore: cast_nullable_to_non_nullable
as SectionCondition,dedupeKey: freezed == dedupeKey ? _self.dedupeKey : dedupeKey // ignore: cast_nullable_to_non_nullable
as String?,editPolicy: null == editPolicy ? _self.editPolicy : editPolicy // ignore: cast_nullable_to_non_nullable
as EditPolicy,mandatory: null == mandatory ? _self.mandatory : mandatory // ignore: cast_nullable_to_non_nullable
as bool,reviewOnChange: null == reviewOnChange ? _self.reviewOnChange : reviewOnChange // ignore: cast_nullable_to_non_nullable
as bool,bodyAr: null == bodyAr ? _self.bodyAr : bodyAr // ignore: cast_nullable_to_non_nullable
as String,bodyEn: null == bodyEn ? _self.bodyEn : bodyEn // ignore: cast_nullable_to_non_nullable
as String,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as BlockSource,
  ));
}

/// Create a copy of ConsentBlock
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BlockSourceCopyWith<$Res> get source {
  
  return $BlockSourceCopyWith<$Res>(_self.source, (value) {
    return _then(_self.copyWith(source: value));
  });
}
}

/// @nodoc
mixin _$HeaderLogo {

 String get url; double get heightMm;
/// Create a copy of HeaderLogo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeaderLogoCopyWith<HeaderLogo> get copyWith => _$HeaderLogoCopyWithImpl<HeaderLogo>(this as HeaderLogo, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as HeaderLogo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderLogo&&(identical(other.url, _this.url) || other.url == _this.url)&&(identical(other.heightMm, _this.heightMm) || other.heightMm == _this.heightMm));
}


@override
int get hashCode {
  final _this = this as HeaderLogo;
  return Object.hash(runtimeType,_this.url,_this.heightMm);
}

@override
String toString() {
  final _this = this as HeaderLogo;
  return 'HeaderLogo(url: ${_this.url}, heightMm: ${_this.heightMm})';
}


}

/// @nodoc
abstract mixin class $HeaderLogoCopyWith<$Res>  {
  factory $HeaderLogoCopyWith(HeaderLogo value, $Res Function(HeaderLogo) _then) = _$HeaderLogoCopyWithImpl;
@useResult
$Res call({
 String url, double heightMm
});




}
/// @nodoc
class _$HeaderLogoCopyWithImpl<$Res>
    implements $HeaderLogoCopyWith<$Res> {
  _$HeaderLogoCopyWithImpl(this._self, this._then);

  final HeaderLogo _self;
  final $Res Function(HeaderLogo) _then;

/// Create a copy of HeaderLogo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? url = null,Object? heightMm = null,}) {
  return _then(HeaderLogo(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,heightMm: null == heightMm ? _self.heightMm : heightMm // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [HeaderLogo].
extension HeaderLogoPatterns on HeaderLogo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HeaderLogo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HeaderLogo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HeaderLogo value)  $default,){
final _that = this;
switch (_that) {
case _HeaderLogo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HeaderLogo value)?  $default,){
final _that = this;
switch (_that) {
case _HeaderLogo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String url,  double heightMm)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HeaderLogo() when $default != null:
return $default(_that.url,_that.heightMm);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String url,  double heightMm)  $default,) {final _that = this;
switch (_that) {
case _HeaderLogo():
return $default(_that.url,_that.heightMm);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String url,  double heightMm)?  $default,) {final _that = this;
switch (_that) {
case _HeaderLogo() when $default != null:
return $default(_that.url,_that.heightMm);case _:
  return null;

}
}

}

/// @nodoc


class _HeaderLogo implements HeaderLogo {
  const _HeaderLogo({required this.url, this.heightMm = 18});
  

@override final  String url;
@override@JsonKey() final  double heightMm;

/// Create a copy of HeaderLogo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HeaderLogoCopyWith<_HeaderLogo> get copyWith => __$HeaderLogoCopyWithImpl<_HeaderLogo>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HeaderLogo&&(identical(other.url, url) || other.url == url)&&(identical(other.heightMm, heightMm) || other.heightMm == heightMm));
}


@override
int get hashCode {
    return Object.hash(runtimeType,url,heightMm);
}

@override
String toString() {
    return 'HeaderLogo(url: $url, heightMm: $heightMm)';
}


}

/// @nodoc
abstract mixin class _$HeaderLogoCopyWith<$Res> implements $HeaderLogoCopyWith<$Res> {
  factory _$HeaderLogoCopyWith(_HeaderLogo value, $Res Function(_HeaderLogo) _then) = __$HeaderLogoCopyWithImpl;
@override @useResult
$Res call({
 String url, double heightMm
});




}
/// @nodoc
class __$HeaderLogoCopyWithImpl<$Res>
    implements _$HeaderLogoCopyWith<$Res> {
  __$HeaderLogoCopyWithImpl(this._self, this._then);

  final _HeaderLogo _self;
  final $Res Function(_HeaderLogo) _then;

/// Create a copy of HeaderLogo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? url = null,Object? heightMm = null,}) {
  return _then(_HeaderLogo(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,heightMm: null == heightMm ? _self.heightMm : heightMm // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc
mixin _$HeaderFieldOption {

 String get key; String get labelAr; String get labelEn; bool get checked;
/// Create a copy of HeaderFieldOption
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeaderFieldOptionCopyWith<HeaderFieldOption> get copyWith => _$HeaderFieldOptionCopyWithImpl<HeaderFieldOption>(this as HeaderFieldOption, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as HeaderFieldOption;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderFieldOption&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.labelAr, _this.labelAr) || other.labelAr == _this.labelAr)&&(identical(other.labelEn, _this.labelEn) || other.labelEn == _this.labelEn)&&(identical(other.checked, _this.checked) || other.checked == _this.checked));
}


@override
int get hashCode {
  final _this = this as HeaderFieldOption;
  return Object.hash(runtimeType,_this.key,_this.labelAr,_this.labelEn,_this.checked);
}

@override
String toString() {
  final _this = this as HeaderFieldOption;
  return 'HeaderFieldOption(key: ${_this.key}, labelAr: ${_this.labelAr}, labelEn: ${_this.labelEn}, checked: ${_this.checked})';
}


}

/// @nodoc
abstract mixin class $HeaderFieldOptionCopyWith<$Res>  {
  factory $HeaderFieldOptionCopyWith(HeaderFieldOption value, $Res Function(HeaderFieldOption) _then) = _$HeaderFieldOptionCopyWithImpl;
@useResult
$Res call({
 String key, String labelAr, String labelEn, bool checked
});




}
/// @nodoc
class _$HeaderFieldOptionCopyWithImpl<$Res>
    implements $HeaderFieldOptionCopyWith<$Res> {
  _$HeaderFieldOptionCopyWithImpl(this._self, this._then);

  final HeaderFieldOption _self;
  final $Res Function(HeaderFieldOption) _then;

/// Create a copy of HeaderFieldOption
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? labelAr = null,Object? labelEn = null,Object? checked = null,}) {
  return _then(HeaderFieldOption(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,labelAr: null == labelAr ? _self.labelAr : labelAr // ignore: cast_nullable_to_non_nullable
as String,labelEn: null == labelEn ? _self.labelEn : labelEn // ignore: cast_nullable_to_non_nullable
as String,checked: null == checked ? _self.checked : checked // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [HeaderFieldOption].
extension HeaderFieldOptionPatterns on HeaderFieldOption {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HeaderFieldOption value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HeaderFieldOption() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HeaderFieldOption value)  $default,){
final _that = this;
switch (_that) {
case _HeaderFieldOption():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HeaderFieldOption value)?  $default,){
final _that = this;
switch (_that) {
case _HeaderFieldOption() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key,  String labelAr,  String labelEn,  bool checked)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HeaderFieldOption() when $default != null:
return $default(_that.key,_that.labelAr,_that.labelEn,_that.checked);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key,  String labelAr,  String labelEn,  bool checked)  $default,) {final _that = this;
switch (_that) {
case _HeaderFieldOption():
return $default(_that.key,_that.labelAr,_that.labelEn,_that.checked);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key,  String labelAr,  String labelEn,  bool checked)?  $default,) {final _that = this;
switch (_that) {
case _HeaderFieldOption() when $default != null:
return $default(_that.key,_that.labelAr,_that.labelEn,_that.checked);case _:
  return null;

}
}

}

/// @nodoc


class _HeaderFieldOption extends HeaderFieldOption {
  const _HeaderFieldOption({required this.key, required this.labelAr, required this.labelEn, this.checked = false}): super._();
  

@override final  String key;
@override final  String labelAr;
@override final  String labelEn;
@override@JsonKey() final  bool checked;

/// Create a copy of HeaderFieldOption
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HeaderFieldOptionCopyWith<_HeaderFieldOption> get copyWith => __$HeaderFieldOptionCopyWithImpl<_HeaderFieldOption>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HeaderFieldOption&&(identical(other.key, key) || other.key == key)&&(identical(other.labelAr, labelAr) || other.labelAr == labelAr)&&(identical(other.labelEn, labelEn) || other.labelEn == labelEn)&&(identical(other.checked, checked) || other.checked == checked));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,labelAr,labelEn,checked);
}

@override
String toString() {
    return 'HeaderFieldOption(key: $key, labelAr: $labelAr, labelEn: $labelEn, checked: $checked)';
}


}

/// @nodoc
abstract mixin class _$HeaderFieldOptionCopyWith<$Res> implements $HeaderFieldOptionCopyWith<$Res> {
  factory _$HeaderFieldOptionCopyWith(_HeaderFieldOption value, $Res Function(_HeaderFieldOption) _then) = __$HeaderFieldOptionCopyWithImpl;
@override @useResult
$Res call({
 String key, String labelAr, String labelEn, bool checked
});




}
/// @nodoc
class __$HeaderFieldOptionCopyWithImpl<$Res>
    implements _$HeaderFieldOptionCopyWith<$Res> {
  __$HeaderFieldOptionCopyWithImpl(this._self, this._then);

  final _HeaderFieldOption _self;
  final $Res Function(_HeaderFieldOption) _then;

/// Create a copy of HeaderFieldOption
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? labelAr = null,Object? labelEn = null,Object? checked = null,}) {
  return _then(_HeaderFieldOption(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,labelAr: null == labelAr ? _self.labelAr : labelAr // ignore: cast_nullable_to_non_nullable
as String,labelEn: null == labelEn ? _self.labelEn : labelEn // ignore: cast_nullable_to_non_nullable
as String,checked: null == checked ? _self.checked : checked // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$HeaderField {

 String get key; String get type; String get labelAr; String get labelEn; List<HeaderFieldOption> get options; String? get other; String? get text;
/// Create a copy of HeaderField
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeaderFieldCopyWith<HeaderField> get copyWith => _$HeaderFieldCopyWithImpl<HeaderField>(this as HeaderField, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as HeaderField;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderField&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.labelAr, _this.labelAr) || other.labelAr == _this.labelAr)&&(identical(other.labelEn, _this.labelEn) || other.labelEn == _this.labelEn)&&const DeepCollectionEquality().equals(other.options, _this.options)&&(identical(other.other, _this.other) || other.other == _this.other)&&(identical(other.text, _this.text) || other.text == _this.text));
}


@override
int get hashCode {
  final _this = this as HeaderField;
  return Object.hash(runtimeType,_this.key,_this.type,_this.labelAr,_this.labelEn,const DeepCollectionEquality().hash(_this.options),_this.other,_this.text);
}

@override
String toString() {
  final _this = this as HeaderField;
  return 'HeaderField(key: ${_this.key}, type: ${_this.type}, labelAr: ${_this.labelAr}, labelEn: ${_this.labelEn}, options: ${_this.options}, other: ${_this.other}, text: ${_this.text})';
}


}

/// @nodoc
abstract mixin class $HeaderFieldCopyWith<$Res>  {
  factory $HeaderFieldCopyWith(HeaderField value, $Res Function(HeaderField) _then) = _$HeaderFieldCopyWithImpl;
@useResult
$Res call({
 String key, String type, String labelAr, String labelEn, List<HeaderFieldOption> options, String? other, String? text
});




}
/// @nodoc
class _$HeaderFieldCopyWithImpl<$Res>
    implements $HeaderFieldCopyWith<$Res> {
  _$HeaderFieldCopyWithImpl(this._self, this._then);

  final HeaderField _self;
  final $Res Function(HeaderField) _then;

/// Create a copy of HeaderField
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? type = null,Object? labelAr = null,Object? labelEn = null,Object? options = null,Object? other = freezed,Object? text = freezed,}) {
  return _then(HeaderField(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,labelAr: null == labelAr ? _self.labelAr : labelAr // ignore: cast_nullable_to_non_nullable
as String,labelEn: null == labelEn ? _self.labelEn : labelEn // ignore: cast_nullable_to_non_nullable
as String,options: null == options ? _self.options : options // ignore: cast_nullable_to_non_nullable
as List<HeaderFieldOption>,other: freezed == other ? _self.other : other // ignore: cast_nullable_to_non_nullable
as String?,text: freezed == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [HeaderField].
extension HeaderFieldPatterns on HeaderField {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HeaderField value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HeaderField() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HeaderField value)  $default,){
final _that = this;
switch (_that) {
case _HeaderField():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HeaderField value)?  $default,){
final _that = this;
switch (_that) {
case _HeaderField() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key,  String type,  String labelAr,  String labelEn,  List<HeaderFieldOption> options,  String? other,  String? text)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HeaderField() when $default != null:
return $default(_that.key,_that.type,_that.labelAr,_that.labelEn,_that.options,_that.other,_that.text);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key,  String type,  String labelAr,  String labelEn,  List<HeaderFieldOption> options,  String? other,  String? text)  $default,) {final _that = this;
switch (_that) {
case _HeaderField():
return $default(_that.key,_that.type,_that.labelAr,_that.labelEn,_that.options,_that.other,_that.text);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key,  String type,  String labelAr,  String labelEn,  List<HeaderFieldOption> options,  String? other,  String? text)?  $default,) {final _that = this;
switch (_that) {
case _HeaderField() when $default != null:
return $default(_that.key,_that.type,_that.labelAr,_that.labelEn,_that.options,_that.other,_that.text);case _:
  return null;

}
}

}

/// @nodoc


class _HeaderField extends HeaderField {
  const _HeaderField({required this.key, required this.type, required this.labelAr, required this.labelEn,  List<HeaderFieldOption> options = const <HeaderFieldOption>[], this.other, this.text}): _options = options,super._();
  

@override final  String key;
@override final  String type;
@override final  String labelAr;
@override final  String labelEn;
 final  List<HeaderFieldOption> _options;
@override@JsonKey() List<HeaderFieldOption> get options {
  if (_options is EqualUnmodifiableListView) return _options;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_options);
}

@override final  String? other;
@override final  String? text;

/// Create a copy of HeaderField
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HeaderFieldCopyWith<_HeaderField> get copyWith => __$HeaderFieldCopyWithImpl<_HeaderField>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HeaderField&&(identical(other.key, key) || other.key == key)&&(identical(other.type, type) || other.type == type)&&(identical(other.labelAr, labelAr) || other.labelAr == labelAr)&&(identical(other.labelEn, labelEn) || other.labelEn == labelEn)&&const DeepCollectionEquality().equals(other.options, _options)&&(identical(other.other, this.other) || other.other == this.other)&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,type,labelAr,labelEn,const DeepCollectionEquality().hash(_options),other,text);
}

@override
String toString() {
    return 'HeaderField(key: $key, type: $type, labelAr: $labelAr, labelEn: $labelEn, options: $options, other: $other, text: $text)';
}


}

/// @nodoc
abstract mixin class _$HeaderFieldCopyWith<$Res> implements $HeaderFieldCopyWith<$Res> {
  factory _$HeaderFieldCopyWith(_HeaderField value, $Res Function(_HeaderField) _then) = __$HeaderFieldCopyWithImpl;
@override @useResult
$Res call({
 String key, String type, String labelAr, String labelEn, List<HeaderFieldOption> options, String? other, String? text
});




}
/// @nodoc
class __$HeaderFieldCopyWithImpl<$Res>
    implements _$HeaderFieldCopyWith<$Res> {
  __$HeaderFieldCopyWithImpl(this._self, this._then);

  final _HeaderField _self;
  final $Res Function(_HeaderField) _then;

/// Create a copy of HeaderField
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? type = null,Object? labelAr = null,Object? labelEn = null,Object? options = null,Object? other = freezed,Object? text = freezed,}) {
  return _then(_HeaderField(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,labelAr: null == labelAr ? _self.labelAr : labelAr // ignore: cast_nullable_to_non_nullable
as String,labelEn: null == labelEn ? _self.labelEn : labelEn // ignore: cast_nullable_to_non_nullable
as String,options: null == options ? _self._options : options // ignore: cast_nullable_to_non_nullable
as List<HeaderFieldOption>,other: freezed == other ? _self.other : other // ignore: cast_nullable_to_non_nullable
as String?,text: freezed == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$HeaderProcedure {

 String get nameAr; String get nameEn; ProcedurePlaceholders get placeholders;/// The procedure's template fields, resolved (empty on documents made before fields existed).
 List<HeaderField> get fields;
/// Create a copy of HeaderProcedure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeaderProcedureCopyWith<HeaderProcedure> get copyWith => _$HeaderProcedureCopyWithImpl<HeaderProcedure>(this as HeaderProcedure, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as HeaderProcedure;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderProcedure&&(identical(other.nameAr, _this.nameAr) || other.nameAr == _this.nameAr)&&(identical(other.nameEn, _this.nameEn) || other.nameEn == _this.nameEn)&&(identical(other.placeholders, _this.placeholders) || other.placeholders == _this.placeholders)&&const DeepCollectionEquality().equals(other.fields, _this.fields));
}


@override
int get hashCode {
  final _this = this as HeaderProcedure;
  return Object.hash(runtimeType,_this.nameAr,_this.nameEn,_this.placeholders,const DeepCollectionEquality().hash(_this.fields));
}

@override
String toString() {
  final _this = this as HeaderProcedure;
  return 'HeaderProcedure(nameAr: ${_this.nameAr}, nameEn: ${_this.nameEn}, placeholders: ${_this.placeholders}, fields: ${_this.fields})';
}


}

/// @nodoc
abstract mixin class $HeaderProcedureCopyWith<$Res>  {
  factory $HeaderProcedureCopyWith(HeaderProcedure value, $Res Function(HeaderProcedure) _then) = _$HeaderProcedureCopyWithImpl;
@useResult
$Res call({
 String nameAr, String nameEn, ProcedurePlaceholders placeholders, List<HeaderField> fields
});


$ProcedurePlaceholdersCopyWith<$Res> get placeholders;

}
/// @nodoc
class _$HeaderProcedureCopyWithImpl<$Res>
    implements $HeaderProcedureCopyWith<$Res> {
  _$HeaderProcedureCopyWithImpl(this._self, this._then);

  final HeaderProcedure _self;
  final $Res Function(HeaderProcedure) _then;

/// Create a copy of HeaderProcedure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? nameAr = null,Object? nameEn = null,Object? placeholders = null,Object? fields = null,}) {
  return _then(HeaderProcedure(
nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: null == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String,placeholders: null == placeholders ? _self.placeholders : placeholders // ignore: cast_nullable_to_non_nullable
as ProcedurePlaceholders,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as List<HeaderField>,
  ));
}
/// Create a copy of HeaderProcedure
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProcedurePlaceholdersCopyWith<$Res> get placeholders {
  
  return $ProcedurePlaceholdersCopyWith<$Res>(_self.placeholders, (value) {
    return _then(_self.copyWith(placeholders: value));
  });
}
}


/// Adds pattern-matching-related methods to [HeaderProcedure].
extension HeaderProcedurePatterns on HeaderProcedure {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HeaderProcedure value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HeaderProcedure() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HeaderProcedure value)  $default,){
final _that = this;
switch (_that) {
case _HeaderProcedure():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HeaderProcedure value)?  $default,){
final _that = this;
switch (_that) {
case _HeaderProcedure() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String nameAr,  String nameEn,  ProcedurePlaceholders placeholders,  List<HeaderField> fields)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HeaderProcedure() when $default != null:
return $default(_that.nameAr,_that.nameEn,_that.placeholders,_that.fields);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String nameAr,  String nameEn,  ProcedurePlaceholders placeholders,  List<HeaderField> fields)  $default,) {final _that = this;
switch (_that) {
case _HeaderProcedure():
return $default(_that.nameAr,_that.nameEn,_that.placeholders,_that.fields);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String nameAr,  String nameEn,  ProcedurePlaceholders placeholders,  List<HeaderField> fields)?  $default,) {final _that = this;
switch (_that) {
case _HeaderProcedure() when $default != null:
return $default(_that.nameAr,_that.nameEn,_that.placeholders,_that.fields);case _:
  return null;

}
}

}

/// @nodoc


class _HeaderProcedure implements HeaderProcedure {
  const _HeaderProcedure({required this.nameAr, required this.nameEn, this.placeholders = const ProcedurePlaceholders(),  List<HeaderField> fields = const <HeaderField>[]}): _fields = fields;
  

@override final  String nameAr;
@override final  String nameEn;
@override@JsonKey() final  ProcedurePlaceholders placeholders;
/// The procedure's template fields, resolved (empty on documents made before fields existed).
 final  List<HeaderField> _fields;
/// The procedure's template fields, resolved (empty on documents made before fields existed).
@override@JsonKey() List<HeaderField> get fields {
  if (_fields is EqualUnmodifiableListView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_fields);
}


/// Create a copy of HeaderProcedure
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HeaderProcedureCopyWith<_HeaderProcedure> get copyWith => __$HeaderProcedureCopyWithImpl<_HeaderProcedure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HeaderProcedure&&(identical(other.nameAr, nameAr) || other.nameAr == nameAr)&&(identical(other.nameEn, nameEn) || other.nameEn == nameEn)&&(identical(other.placeholders, placeholders) || other.placeholders == placeholders)&&const DeepCollectionEquality().equals(other.fields, _fields));
}


@override
int get hashCode {
    return Object.hash(runtimeType,nameAr,nameEn,placeholders,const DeepCollectionEquality().hash(_fields));
}

@override
String toString() {
    return 'HeaderProcedure(nameAr: $nameAr, nameEn: $nameEn, placeholders: $placeholders, fields: $fields)';
}


}

/// @nodoc
abstract mixin class _$HeaderProcedureCopyWith<$Res> implements $HeaderProcedureCopyWith<$Res> {
  factory _$HeaderProcedureCopyWith(_HeaderProcedure value, $Res Function(_HeaderProcedure) _then) = __$HeaderProcedureCopyWithImpl;
@override @useResult
$Res call({
 String nameAr, String nameEn, ProcedurePlaceholders placeholders, List<HeaderField> fields
});


@override $ProcedurePlaceholdersCopyWith<$Res> get placeholders;

}
/// @nodoc
class __$HeaderProcedureCopyWithImpl<$Res>
    implements _$HeaderProcedureCopyWith<$Res> {
  __$HeaderProcedureCopyWithImpl(this._self, this._then);

  final _HeaderProcedure _self;
  final $Res Function(_HeaderProcedure) _then;

/// Create a copy of HeaderProcedure
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? nameAr = null,Object? nameEn = null,Object? placeholders = null,Object? fields = null,}) {
  return _then(_HeaderProcedure(
nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: null == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String,placeholders: null == placeholders ? _self.placeholders : placeholders // ignore: cast_nullable_to_non_nullable
as ProcedurePlaceholders,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as List<HeaderField>,
  ));
}

/// Create a copy of HeaderProcedure
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProcedurePlaceholdersCopyWith<$Res> get placeholders {
  
  return $ProcedurePlaceholdersCopyWith<$Res>(_self.placeholders, (value) {
    return _then(_self.copyWith(placeholders: value));
  });
}
}

/// @nodoc
mixin _$DocumentHeader {

 String get clinicNameAr; String? get clinicNameEn; HeaderLogo? get logo; String get doctorName; String? get doctorLicenceNo; String get patientName;/// In full: the document shows the national ID whole and the mobile masked (§9.5).
 String? get patientNationalId;/// The last four digits, from servers before §9.5.
 String? get patientNationalIdLast4; String? get patientFileNo;/// `05• ••• 4417`.
 String? get patientMobileMasked; MobileOwner get patientMobileOwner;/// Null when unknown; never calculated.
 int? get patientAge;/// «الجنس / Sex»; null when not recorded or on documents made before it existed.
 PatientSex? get patientSex;/// «القسم / الوحدة / Dept.» (`header.department`); null when not given.
 String? get department; String? get date; String get titleAr; String get titleEn; List<HeaderProcedure> get procedures;/// A general consent's own template fields, resolved (`header.fields`); empty on other records and on documents
/// made before they existed.
 List<HeaderField> get fields;/// A withdrawal or addendum names the signed consent it refers to (`header.parent`, §12.3).
 String? get parentNumber; DateTime? get parentSignedAt;
/// Create a copy of DocumentHeader
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DocumentHeaderCopyWith<DocumentHeader> get copyWith => _$DocumentHeaderCopyWithImpl<DocumentHeader>(this as DocumentHeader, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DocumentHeader;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DocumentHeader&&(identical(other.clinicNameAr, _this.clinicNameAr) || other.clinicNameAr == _this.clinicNameAr)&&(identical(other.clinicNameEn, _this.clinicNameEn) || other.clinicNameEn == _this.clinicNameEn)&&(identical(other.logo, _this.logo) || other.logo == _this.logo)&&(identical(other.doctorName, _this.doctorName) || other.doctorName == _this.doctorName)&&(identical(other.doctorLicenceNo, _this.doctorLicenceNo) || other.doctorLicenceNo == _this.doctorLicenceNo)&&(identical(other.patientName, _this.patientName) || other.patientName == _this.patientName)&&(identical(other.patientNationalId, _this.patientNationalId) || other.patientNationalId == _this.patientNationalId)&&(identical(other.patientNationalIdLast4, _this.patientNationalIdLast4) || other.patientNationalIdLast4 == _this.patientNationalIdLast4)&&(identical(other.patientFileNo, _this.patientFileNo) || other.patientFileNo == _this.patientFileNo)&&(identical(other.patientMobileMasked, _this.patientMobileMasked) || other.patientMobileMasked == _this.patientMobileMasked)&&(identical(other.patientMobileOwner, _this.patientMobileOwner) || other.patientMobileOwner == _this.patientMobileOwner)&&(identical(other.patientAge, _this.patientAge) || other.patientAge == _this.patientAge)&&(identical(other.patientSex, _this.patientSex) || other.patientSex == _this.patientSex)&&(identical(other.department, _this.department) || other.department == _this.department)&&(identical(other.date, _this.date) || other.date == _this.date)&&(identical(other.titleAr, _this.titleAr) || other.titleAr == _this.titleAr)&&(identical(other.titleEn, _this.titleEn) || other.titleEn == _this.titleEn)&&const DeepCollectionEquality().equals(other.procedures, _this.procedures)&&const DeepCollectionEquality().equals(other.fields, _this.fields)&&(identical(other.parentNumber, _this.parentNumber) || other.parentNumber == _this.parentNumber)&&(identical(other.parentSignedAt, _this.parentSignedAt) || other.parentSignedAt == _this.parentSignedAt));
}


@override
int get hashCode {
  final _this = this as DocumentHeader;
  return Object.hashAll([runtimeType,_this.clinicNameAr,_this.clinicNameEn,_this.logo,_this.doctorName,_this.doctorLicenceNo,_this.patientName,_this.patientNationalId,_this.patientNationalIdLast4,_this.patientFileNo,_this.patientMobileMasked,_this.patientMobileOwner,_this.patientAge,_this.patientSex,_this.department,_this.date,_this.titleAr,_this.titleEn,const DeepCollectionEquality().hash(_this.procedures),const DeepCollectionEquality().hash(_this.fields),_this.parentNumber,_this.parentSignedAt]);
}

@override
String toString() {
  final _this = this as DocumentHeader;
  return 'DocumentHeader(clinicNameAr: ${_this.clinicNameAr}, clinicNameEn: ${_this.clinicNameEn}, logo: ${_this.logo}, doctorName: ${_this.doctorName}, doctorLicenceNo: ${_this.doctorLicenceNo}, patientName: ${_this.patientName}, patientNationalId: ${_this.patientNationalId}, patientNationalIdLast4: ${_this.patientNationalIdLast4}, patientFileNo: ${_this.patientFileNo}, patientMobileMasked: ${_this.patientMobileMasked}, patientMobileOwner: ${_this.patientMobileOwner}, patientAge: ${_this.patientAge}, patientSex: ${_this.patientSex}, department: ${_this.department}, date: ${_this.date}, titleAr: ${_this.titleAr}, titleEn: ${_this.titleEn}, procedures: ${_this.procedures}, fields: ${_this.fields}, parentNumber: ${_this.parentNumber}, parentSignedAt: ${_this.parentSignedAt})';
}


}

/// @nodoc
abstract mixin class $DocumentHeaderCopyWith<$Res>  {
  factory $DocumentHeaderCopyWith(DocumentHeader value, $Res Function(DocumentHeader) _then) = _$DocumentHeaderCopyWithImpl;
@useResult
$Res call({
 String clinicNameAr, String? clinicNameEn, HeaderLogo? logo, String doctorName, String? doctorLicenceNo, String patientName, String? patientNationalId, String? patientNationalIdLast4, String? patientFileNo, String? patientMobileMasked, MobileOwner patientMobileOwner, int? patientAge, PatientSex? patientSex, String? department, String? date, String titleAr, String titleEn, List<HeaderProcedure> procedures, List<HeaderField> fields, String? parentNumber, DateTime? parentSignedAt
});


$HeaderLogoCopyWith<$Res>? get logo;

}
/// @nodoc
class _$DocumentHeaderCopyWithImpl<$Res>
    implements $DocumentHeaderCopyWith<$Res> {
  _$DocumentHeaderCopyWithImpl(this._self, this._then);

  final DocumentHeader _self;
  final $Res Function(DocumentHeader) _then;

/// Create a copy of DocumentHeader
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? clinicNameAr = null,Object? clinicNameEn = freezed,Object? logo = freezed,Object? doctorName = null,Object? doctorLicenceNo = freezed,Object? patientName = null,Object? patientNationalId = freezed,Object? patientNationalIdLast4 = freezed,Object? patientFileNo = freezed,Object? patientMobileMasked = freezed,Object? patientMobileOwner = null,Object? patientAge = freezed,Object? patientSex = freezed,Object? department = freezed,Object? date = freezed,Object? titleAr = null,Object? titleEn = null,Object? procedures = null,Object? fields = null,Object? parentNumber = freezed,Object? parentSignedAt = freezed,}) {
  return _then(DocumentHeader(
clinicNameAr: null == clinicNameAr ? _self.clinicNameAr : clinicNameAr // ignore: cast_nullable_to_non_nullable
as String,clinicNameEn: freezed == clinicNameEn ? _self.clinicNameEn : clinicNameEn // ignore: cast_nullable_to_non_nullable
as String?,logo: freezed == logo ? _self.logo : logo // ignore: cast_nullable_to_non_nullable
as HeaderLogo?,doctorName: null == doctorName ? _self.doctorName : doctorName // ignore: cast_nullable_to_non_nullable
as String,doctorLicenceNo: freezed == doctorLicenceNo ? _self.doctorLicenceNo : doctorLicenceNo // ignore: cast_nullable_to_non_nullable
as String?,patientName: null == patientName ? _self.patientName : patientName // ignore: cast_nullable_to_non_nullable
as String,patientNationalId: freezed == patientNationalId ? _self.patientNationalId : patientNationalId // ignore: cast_nullable_to_non_nullable
as String?,patientNationalIdLast4: freezed == patientNationalIdLast4 ? _self.patientNationalIdLast4 : patientNationalIdLast4 // ignore: cast_nullable_to_non_nullable
as String?,patientFileNo: freezed == patientFileNo ? _self.patientFileNo : patientFileNo // ignore: cast_nullable_to_non_nullable
as String?,patientMobileMasked: freezed == patientMobileMasked ? _self.patientMobileMasked : patientMobileMasked // ignore: cast_nullable_to_non_nullable
as String?,patientMobileOwner: null == patientMobileOwner ? _self.patientMobileOwner : patientMobileOwner // ignore: cast_nullable_to_non_nullable
as MobileOwner,patientAge: freezed == patientAge ? _self.patientAge : patientAge // ignore: cast_nullable_to_non_nullable
as int?,patientSex: freezed == patientSex ? _self.patientSex : patientSex // ignore: cast_nullable_to_non_nullable
as PatientSex?,department: freezed == department ? _self.department : department // ignore: cast_nullable_to_non_nullable
as String?,date: freezed == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String?,titleAr: null == titleAr ? _self.titleAr : titleAr // ignore: cast_nullable_to_non_nullable
as String,titleEn: null == titleEn ? _self.titleEn : titleEn // ignore: cast_nullable_to_non_nullable
as String,procedures: null == procedures ? _self.procedures : procedures // ignore: cast_nullable_to_non_nullable
as List<HeaderProcedure>,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as List<HeaderField>,parentNumber: freezed == parentNumber ? _self.parentNumber : parentNumber // ignore: cast_nullable_to_non_nullable
as String?,parentSignedAt: freezed == parentSignedAt ? _self.parentSignedAt : parentSignedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}
/// Create a copy of DocumentHeader
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$HeaderLogoCopyWith<$Res>? get logo {
    if (_self.logo == null) {
    return null;
  }

  return $HeaderLogoCopyWith<$Res>(_self.logo!, (value) {
    return _then(_self.copyWith(logo: value));
  });
}
}


/// Adds pattern-matching-related methods to [DocumentHeader].
extension DocumentHeaderPatterns on DocumentHeader {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DocumentHeader value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DocumentHeader() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DocumentHeader value)  $default,){
final _that = this;
switch (_that) {
case _DocumentHeader():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DocumentHeader value)?  $default,){
final _that = this;
switch (_that) {
case _DocumentHeader() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String clinicNameAr,  String? clinicNameEn,  HeaderLogo? logo,  String doctorName,  String? doctorLicenceNo,  String patientName,  String? patientNationalId,  String? patientNationalIdLast4,  String? patientFileNo,  String? patientMobileMasked,  MobileOwner patientMobileOwner,  int? patientAge,  PatientSex? patientSex,  String? department,  String? date,  String titleAr,  String titleEn,  List<HeaderProcedure> procedures,  List<HeaderField> fields,  String? parentNumber,  DateTime? parentSignedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DocumentHeader() when $default != null:
return $default(_that.clinicNameAr,_that.clinicNameEn,_that.logo,_that.doctorName,_that.doctorLicenceNo,_that.patientName,_that.patientNationalId,_that.patientNationalIdLast4,_that.patientFileNo,_that.patientMobileMasked,_that.patientMobileOwner,_that.patientAge,_that.patientSex,_that.department,_that.date,_that.titleAr,_that.titleEn,_that.procedures,_that.fields,_that.parentNumber,_that.parentSignedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String clinicNameAr,  String? clinicNameEn,  HeaderLogo? logo,  String doctorName,  String? doctorLicenceNo,  String patientName,  String? patientNationalId,  String? patientNationalIdLast4,  String? patientFileNo,  String? patientMobileMasked,  MobileOwner patientMobileOwner,  int? patientAge,  PatientSex? patientSex,  String? department,  String? date,  String titleAr,  String titleEn,  List<HeaderProcedure> procedures,  List<HeaderField> fields,  String? parentNumber,  DateTime? parentSignedAt)  $default,) {final _that = this;
switch (_that) {
case _DocumentHeader():
return $default(_that.clinicNameAr,_that.clinicNameEn,_that.logo,_that.doctorName,_that.doctorLicenceNo,_that.patientName,_that.patientNationalId,_that.patientNationalIdLast4,_that.patientFileNo,_that.patientMobileMasked,_that.patientMobileOwner,_that.patientAge,_that.patientSex,_that.department,_that.date,_that.titleAr,_that.titleEn,_that.procedures,_that.fields,_that.parentNumber,_that.parentSignedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String clinicNameAr,  String? clinicNameEn,  HeaderLogo? logo,  String doctorName,  String? doctorLicenceNo,  String patientName,  String? patientNationalId,  String? patientNationalIdLast4,  String? patientFileNo,  String? patientMobileMasked,  MobileOwner patientMobileOwner,  int? patientAge,  PatientSex? patientSex,  String? department,  String? date,  String titleAr,  String titleEn,  List<HeaderProcedure> procedures,  List<HeaderField> fields,  String? parentNumber,  DateTime? parentSignedAt)?  $default,) {final _that = this;
switch (_that) {
case _DocumentHeader() when $default != null:
return $default(_that.clinicNameAr,_that.clinicNameEn,_that.logo,_that.doctorName,_that.doctorLicenceNo,_that.patientName,_that.patientNationalId,_that.patientNationalIdLast4,_that.patientFileNo,_that.patientMobileMasked,_that.patientMobileOwner,_that.patientAge,_that.patientSex,_that.department,_that.date,_that.titleAr,_that.titleEn,_that.procedures,_that.fields,_that.parentNumber,_that.parentSignedAt);case _:
  return null;

}
}

}

/// @nodoc


class _DocumentHeader implements DocumentHeader {
  const _DocumentHeader({required this.clinicNameAr, this.clinicNameEn, this.logo, required this.doctorName, this.doctorLicenceNo, required this.patientName, this.patientNationalId, this.patientNationalIdLast4, this.patientFileNo, this.patientMobileMasked, this.patientMobileOwner = MobileOwner.patient, this.patientAge, this.patientSex, this.department, this.date, required this.titleAr, required this.titleEn,  List<HeaderProcedure> procedures = const <HeaderProcedure>[],  List<HeaderField> fields = const <HeaderField>[], this.parentNumber, this.parentSignedAt}): _procedures = procedures,_fields = fields;
  

@override final  String clinicNameAr;
@override final  String? clinicNameEn;
@override final  HeaderLogo? logo;
@override final  String doctorName;
@override final  String? doctorLicenceNo;
@override final  String patientName;
/// In full: the document shows the national ID whole and the mobile masked (§9.5).
@override final  String? patientNationalId;
/// The last four digits, from servers before §9.5.
@override final  String? patientNationalIdLast4;
@override final  String? patientFileNo;
/// `05• ••• 4417`.
@override final  String? patientMobileMasked;
@override@JsonKey() final  MobileOwner patientMobileOwner;
/// Null when unknown; never calculated.
@override final  int? patientAge;
/// «الجنس / Sex»; null when not recorded or on documents made before it existed.
@override final  PatientSex? patientSex;
/// «القسم / الوحدة / Dept.» (`header.department`); null when not given.
@override final  String? department;
@override final  String? date;
@override final  String titleAr;
@override final  String titleEn;
 final  List<HeaderProcedure> _procedures;
@override@JsonKey() List<HeaderProcedure> get procedures {
  if (_procedures is EqualUnmodifiableListView) return _procedures;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_procedures);
}

/// A general consent's own template fields, resolved (`header.fields`); empty on other records and on documents
/// made before they existed.
 final  List<HeaderField> _fields;
/// A general consent's own template fields, resolved (`header.fields`); empty on other records and on documents
/// made before they existed.
@override@JsonKey() List<HeaderField> get fields {
  if (_fields is EqualUnmodifiableListView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_fields);
}

/// A withdrawal or addendum names the signed consent it refers to (`header.parent`, §12.3).
@override final  String? parentNumber;
@override final  DateTime? parentSignedAt;

/// Create a copy of DocumentHeader
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DocumentHeaderCopyWith<_DocumentHeader> get copyWith => __$DocumentHeaderCopyWithImpl<_DocumentHeader>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DocumentHeader&&(identical(other.clinicNameAr, clinicNameAr) || other.clinicNameAr == clinicNameAr)&&(identical(other.clinicNameEn, clinicNameEn) || other.clinicNameEn == clinicNameEn)&&(identical(other.logo, logo) || other.logo == logo)&&(identical(other.doctorName, doctorName) || other.doctorName == doctorName)&&(identical(other.doctorLicenceNo, doctorLicenceNo) || other.doctorLicenceNo == doctorLicenceNo)&&(identical(other.patientName, patientName) || other.patientName == patientName)&&(identical(other.patientNationalId, patientNationalId) || other.patientNationalId == patientNationalId)&&(identical(other.patientNationalIdLast4, patientNationalIdLast4) || other.patientNationalIdLast4 == patientNationalIdLast4)&&(identical(other.patientFileNo, patientFileNo) || other.patientFileNo == patientFileNo)&&(identical(other.patientMobileMasked, patientMobileMasked) || other.patientMobileMasked == patientMobileMasked)&&(identical(other.patientMobileOwner, patientMobileOwner) || other.patientMobileOwner == patientMobileOwner)&&(identical(other.patientAge, patientAge) || other.patientAge == patientAge)&&(identical(other.patientSex, patientSex) || other.patientSex == patientSex)&&(identical(other.department, department) || other.department == department)&&(identical(other.date, date) || other.date == date)&&(identical(other.titleAr, titleAr) || other.titleAr == titleAr)&&(identical(other.titleEn, titleEn) || other.titleEn == titleEn)&&const DeepCollectionEquality().equals(other.procedures, _procedures)&&const DeepCollectionEquality().equals(other.fields, _fields)&&(identical(other.parentNumber, parentNumber) || other.parentNumber == parentNumber)&&(identical(other.parentSignedAt, parentSignedAt) || other.parentSignedAt == parentSignedAt));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,clinicNameAr,clinicNameEn,logo,doctorName,doctorLicenceNo,patientName,patientNationalId,patientNationalIdLast4,patientFileNo,patientMobileMasked,patientMobileOwner,patientAge,patientSex,department,date,titleAr,titleEn,const DeepCollectionEquality().hash(_procedures),const DeepCollectionEquality().hash(_fields),parentNumber,parentSignedAt]);
}

@override
String toString() {
    return 'DocumentHeader(clinicNameAr: $clinicNameAr, clinicNameEn: $clinicNameEn, logo: $logo, doctorName: $doctorName, doctorLicenceNo: $doctorLicenceNo, patientName: $patientName, patientNationalId: $patientNationalId, patientNationalIdLast4: $patientNationalIdLast4, patientFileNo: $patientFileNo, patientMobileMasked: $patientMobileMasked, patientMobileOwner: $patientMobileOwner, patientAge: $patientAge, patientSex: $patientSex, department: $department, date: $date, titleAr: $titleAr, titleEn: $titleEn, procedures: $procedures, fields: $fields, parentNumber: $parentNumber, parentSignedAt: $parentSignedAt)';
}


}

/// @nodoc
abstract mixin class _$DocumentHeaderCopyWith<$Res> implements $DocumentHeaderCopyWith<$Res> {
  factory _$DocumentHeaderCopyWith(_DocumentHeader value, $Res Function(_DocumentHeader) _then) = __$DocumentHeaderCopyWithImpl;
@override @useResult
$Res call({
 String clinicNameAr, String? clinicNameEn, HeaderLogo? logo, String doctorName, String? doctorLicenceNo, String patientName, String? patientNationalId, String? patientNationalIdLast4, String? patientFileNo, String? patientMobileMasked, MobileOwner patientMobileOwner, int? patientAge, PatientSex? patientSex, String? department, String? date, String titleAr, String titleEn, List<HeaderProcedure> procedures, List<HeaderField> fields, String? parentNumber, DateTime? parentSignedAt
});


@override $HeaderLogoCopyWith<$Res>? get logo;

}
/// @nodoc
class __$DocumentHeaderCopyWithImpl<$Res>
    implements _$DocumentHeaderCopyWith<$Res> {
  __$DocumentHeaderCopyWithImpl(this._self, this._then);

  final _DocumentHeader _self;
  final $Res Function(_DocumentHeader) _then;

/// Create a copy of DocumentHeader
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? clinicNameAr = null,Object? clinicNameEn = freezed,Object? logo = freezed,Object? doctorName = null,Object? doctorLicenceNo = freezed,Object? patientName = null,Object? patientNationalId = freezed,Object? patientNationalIdLast4 = freezed,Object? patientFileNo = freezed,Object? patientMobileMasked = freezed,Object? patientMobileOwner = null,Object? patientAge = freezed,Object? patientSex = freezed,Object? department = freezed,Object? date = freezed,Object? titleAr = null,Object? titleEn = null,Object? procedures = null,Object? fields = null,Object? parentNumber = freezed,Object? parentSignedAt = freezed,}) {
  return _then(_DocumentHeader(
clinicNameAr: null == clinicNameAr ? _self.clinicNameAr : clinicNameAr // ignore: cast_nullable_to_non_nullable
as String,clinicNameEn: freezed == clinicNameEn ? _self.clinicNameEn : clinicNameEn // ignore: cast_nullable_to_non_nullable
as String?,logo: freezed == logo ? _self.logo : logo // ignore: cast_nullable_to_non_nullable
as HeaderLogo?,doctorName: null == doctorName ? _self.doctorName : doctorName // ignore: cast_nullable_to_non_nullable
as String,doctorLicenceNo: freezed == doctorLicenceNo ? _self.doctorLicenceNo : doctorLicenceNo // ignore: cast_nullable_to_non_nullable
as String?,patientName: null == patientName ? _self.patientName : patientName // ignore: cast_nullable_to_non_nullable
as String,patientNationalId: freezed == patientNationalId ? _self.patientNationalId : patientNationalId // ignore: cast_nullable_to_non_nullable
as String?,patientNationalIdLast4: freezed == patientNationalIdLast4 ? _self.patientNationalIdLast4 : patientNationalIdLast4 // ignore: cast_nullable_to_non_nullable
as String?,patientFileNo: freezed == patientFileNo ? _self.patientFileNo : patientFileNo // ignore: cast_nullable_to_non_nullable
as String?,patientMobileMasked: freezed == patientMobileMasked ? _self.patientMobileMasked : patientMobileMasked // ignore: cast_nullable_to_non_nullable
as String?,patientMobileOwner: null == patientMobileOwner ? _self.patientMobileOwner : patientMobileOwner // ignore: cast_nullable_to_non_nullable
as MobileOwner,patientAge: freezed == patientAge ? _self.patientAge : patientAge // ignore: cast_nullable_to_non_nullable
as int?,patientSex: freezed == patientSex ? _self.patientSex : patientSex // ignore: cast_nullable_to_non_nullable
as PatientSex?,department: freezed == department ? _self.department : department // ignore: cast_nullable_to_non_nullable
as String?,date: freezed == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String?,titleAr: null == titleAr ? _self.titleAr : titleAr // ignore: cast_nullable_to_non_nullable
as String,titleEn: null == titleEn ? _self.titleEn : titleEn // ignore: cast_nullable_to_non_nullable
as String,procedures: null == procedures ? _self._procedures : procedures // ignore: cast_nullable_to_non_nullable
as List<HeaderProcedure>,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as List<HeaderField>,parentNumber: freezed == parentNumber ? _self.parentNumber : parentNumber // ignore: cast_nullable_to_non_nullable
as String?,parentSignedAt: freezed == parentSignedAt ? _self.parentSignedAt : parentSignedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

/// Create a copy of DocumentHeader
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$HeaderLogoCopyWith<$Res>? get logo {
    if (_self.logo == null) {
    return null;
  }

  return $HeaderLogoCopyWith<$Res>(_self.logo!, (value) {
    return _then(_self.copyWith(logo: value));
  });
}
}

/// @nodoc
mixin _$DocumentSigned {

 DateTime? get signedAt; String? get verificationCode; String? get pdfSha256;
/// Create a copy of DocumentSigned
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DocumentSignedCopyWith<DocumentSigned> get copyWith => _$DocumentSignedCopyWithImpl<DocumentSigned>(this as DocumentSigned, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DocumentSigned;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DocumentSigned&&(identical(other.signedAt, _this.signedAt) || other.signedAt == _this.signedAt)&&(identical(other.verificationCode, _this.verificationCode) || other.verificationCode == _this.verificationCode)&&(identical(other.pdfSha256, _this.pdfSha256) || other.pdfSha256 == _this.pdfSha256));
}


@override
int get hashCode {
  final _this = this as DocumentSigned;
  return Object.hash(runtimeType,_this.signedAt,_this.verificationCode,_this.pdfSha256);
}

@override
String toString() {
  final _this = this as DocumentSigned;
  return 'DocumentSigned(signedAt: ${_this.signedAt}, verificationCode: ${_this.verificationCode}, pdfSha256: ${_this.pdfSha256})';
}


}

/// @nodoc
abstract mixin class $DocumentSignedCopyWith<$Res>  {
  factory $DocumentSignedCopyWith(DocumentSigned value, $Res Function(DocumentSigned) _then) = _$DocumentSignedCopyWithImpl;
@useResult
$Res call({
 DateTime? signedAt, String? verificationCode, String? pdfSha256
});




}
/// @nodoc
class _$DocumentSignedCopyWithImpl<$Res>
    implements $DocumentSignedCopyWith<$Res> {
  _$DocumentSignedCopyWithImpl(this._self, this._then);

  final DocumentSigned _self;
  final $Res Function(DocumentSigned) _then;

/// Create a copy of DocumentSigned
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? signedAt = freezed,Object? verificationCode = freezed,Object? pdfSha256 = freezed,}) {
  return _then(DocumentSigned(
signedAt: freezed == signedAt ? _self.signedAt : signedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,verificationCode: freezed == verificationCode ? _self.verificationCode : verificationCode // ignore: cast_nullable_to_non_nullable
as String?,pdfSha256: freezed == pdfSha256 ? _self.pdfSha256 : pdfSha256 // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [DocumentSigned].
extension DocumentSignedPatterns on DocumentSigned {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DocumentSigned value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DocumentSigned() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DocumentSigned value)  $default,){
final _that = this;
switch (_that) {
case _DocumentSigned():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DocumentSigned value)?  $default,){
final _that = this;
switch (_that) {
case _DocumentSigned() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DateTime? signedAt,  String? verificationCode,  String? pdfSha256)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DocumentSigned() when $default != null:
return $default(_that.signedAt,_that.verificationCode,_that.pdfSha256);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DateTime? signedAt,  String? verificationCode,  String? pdfSha256)  $default,) {final _that = this;
switch (_that) {
case _DocumentSigned():
return $default(_that.signedAt,_that.verificationCode,_that.pdfSha256);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DateTime? signedAt,  String? verificationCode,  String? pdfSha256)?  $default,) {final _that = this;
switch (_that) {
case _DocumentSigned() when $default != null:
return $default(_that.signedAt,_that.verificationCode,_that.pdfSha256);case _:
  return null;

}
}

}

/// @nodoc


class _DocumentSigned implements DocumentSigned {
  const _DocumentSigned({this.signedAt, this.verificationCode, this.pdfSha256});
  

@override final  DateTime? signedAt;
@override final  String? verificationCode;
@override final  String? pdfSha256;

/// Create a copy of DocumentSigned
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DocumentSignedCopyWith<_DocumentSigned> get copyWith => __$DocumentSignedCopyWithImpl<_DocumentSigned>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DocumentSigned&&(identical(other.signedAt, signedAt) || other.signedAt == signedAt)&&(identical(other.verificationCode, verificationCode) || other.verificationCode == verificationCode)&&(identical(other.pdfSha256, pdfSha256) || other.pdfSha256 == pdfSha256));
}


@override
int get hashCode {
    return Object.hash(runtimeType,signedAt,verificationCode,pdfSha256);
}

@override
String toString() {
    return 'DocumentSigned(signedAt: $signedAt, verificationCode: $verificationCode, pdfSha256: $pdfSha256)';
}


}

/// @nodoc
abstract mixin class _$DocumentSignedCopyWith<$Res> implements $DocumentSignedCopyWith<$Res> {
  factory _$DocumentSignedCopyWith(_DocumentSigned value, $Res Function(_DocumentSigned) _then) = __$DocumentSignedCopyWithImpl;
@override @useResult
$Res call({
 DateTime? signedAt, String? verificationCode, String? pdfSha256
});




}
/// @nodoc
class __$DocumentSignedCopyWithImpl<$Res>
    implements _$DocumentSignedCopyWith<$Res> {
  __$DocumentSignedCopyWithImpl(this._self, this._then);

  final _DocumentSigned _self;
  final $Res Function(_DocumentSigned) _then;

/// Create a copy of DocumentSigned
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? signedAt = freezed,Object? verificationCode = freezed,Object? pdfSha256 = freezed,}) {
  return _then(_DocumentSigned(
signedAt: freezed == signedAt ? _self.signedAt : signedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,verificationCode: freezed == verificationCode ? _self.verificationCode : verificationCode // ignore: cast_nullable_to_non_nullable
as String?,pdfSha256: freezed == pdfSha256 ? _self.pdfSha256 : pdfSha256 // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$ConsentDocument {

 String get consentId; String get number; int get revisionNo; LanguageLayout get layout; String? get watermark; DocumentHeader get header; List<ConsentBlock> get blocks;/// Only from `GET …/document` of a signed record: the snapshot's signing details.
 DocumentSigned? get signed;
/// Create a copy of ConsentDocument
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsentDocumentCopyWith<ConsentDocument> get copyWith => _$ConsentDocumentCopyWithImpl<ConsentDocument>(this as ConsentDocument, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ConsentDocument;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsentDocument&&(identical(other.consentId, _this.consentId) || other.consentId == _this.consentId)&&(identical(other.number, _this.number) || other.number == _this.number)&&(identical(other.revisionNo, _this.revisionNo) || other.revisionNo == _this.revisionNo)&&(identical(other.layout, _this.layout) || other.layout == _this.layout)&&(identical(other.watermark, _this.watermark) || other.watermark == _this.watermark)&&(identical(other.header, _this.header) || other.header == _this.header)&&const DeepCollectionEquality().equals(other.blocks, _this.blocks)&&(identical(other.signed, _this.signed) || other.signed == _this.signed));
}


@override
int get hashCode {
  final _this = this as ConsentDocument;
  return Object.hash(runtimeType,_this.consentId,_this.number,_this.revisionNo,_this.layout,_this.watermark,_this.header,const DeepCollectionEquality().hash(_this.blocks),_this.signed);
}

@override
String toString() {
  final _this = this as ConsentDocument;
  return 'ConsentDocument(consentId: ${_this.consentId}, number: ${_this.number}, revisionNo: ${_this.revisionNo}, layout: ${_this.layout}, watermark: ${_this.watermark}, header: ${_this.header}, blocks: ${_this.blocks}, signed: ${_this.signed})';
}


}

/// @nodoc
abstract mixin class $ConsentDocumentCopyWith<$Res>  {
  factory $ConsentDocumentCopyWith(ConsentDocument value, $Res Function(ConsentDocument) _then) = _$ConsentDocumentCopyWithImpl;
@useResult
$Res call({
 String consentId, String number, int revisionNo, LanguageLayout layout, String? watermark, DocumentHeader header, List<ConsentBlock> blocks, DocumentSigned? signed
});


$DocumentHeaderCopyWith<$Res> get header;$DocumentSignedCopyWith<$Res>? get signed;

}
/// @nodoc
class _$ConsentDocumentCopyWithImpl<$Res>
    implements $ConsentDocumentCopyWith<$Res> {
  _$ConsentDocumentCopyWithImpl(this._self, this._then);

  final ConsentDocument _self;
  final $Res Function(ConsentDocument) _then;

/// Create a copy of ConsentDocument
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? consentId = null,Object? number = null,Object? revisionNo = null,Object? layout = null,Object? watermark = freezed,Object? header = null,Object? blocks = null,Object? signed = freezed,}) {
  return _then(ConsentDocument(
consentId: null == consentId ? _self.consentId : consentId // ignore: cast_nullable_to_non_nullable
as String,number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as String,revisionNo: null == revisionNo ? _self.revisionNo : revisionNo // ignore: cast_nullable_to_non_nullable
as int,layout: null == layout ? _self.layout : layout // ignore: cast_nullable_to_non_nullable
as LanguageLayout,watermark: freezed == watermark ? _self.watermark : watermark // ignore: cast_nullable_to_non_nullable
as String?,header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as DocumentHeader,blocks: null == blocks ? _self.blocks : blocks // ignore: cast_nullable_to_non_nullable
as List<ConsentBlock>,signed: freezed == signed ? _self.signed : signed // ignore: cast_nullable_to_non_nullable
as DocumentSigned?,
  ));
}
/// Create a copy of ConsentDocument
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DocumentHeaderCopyWith<$Res> get header {
  
  return $DocumentHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}/// Create a copy of ConsentDocument
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DocumentSignedCopyWith<$Res>? get signed {
    if (_self.signed == null) {
    return null;
  }

  return $DocumentSignedCopyWith<$Res>(_self.signed!, (value) {
    return _then(_self.copyWith(signed: value));
  });
}
}


/// Adds pattern-matching-related methods to [ConsentDocument].
extension ConsentDocumentPatterns on ConsentDocument {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsentDocument value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsentDocument() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsentDocument value)  $default,){
final _that = this;
switch (_that) {
case _ConsentDocument():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsentDocument value)?  $default,){
final _that = this;
switch (_that) {
case _ConsentDocument() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String consentId,  String number,  int revisionNo,  LanguageLayout layout,  String? watermark,  DocumentHeader header,  List<ConsentBlock> blocks,  DocumentSigned? signed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsentDocument() when $default != null:
return $default(_that.consentId,_that.number,_that.revisionNo,_that.layout,_that.watermark,_that.header,_that.blocks,_that.signed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String consentId,  String number,  int revisionNo,  LanguageLayout layout,  String? watermark,  DocumentHeader header,  List<ConsentBlock> blocks,  DocumentSigned? signed)  $default,) {final _that = this;
switch (_that) {
case _ConsentDocument():
return $default(_that.consentId,_that.number,_that.revisionNo,_that.layout,_that.watermark,_that.header,_that.blocks,_that.signed);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String consentId,  String number,  int revisionNo,  LanguageLayout layout,  String? watermark,  DocumentHeader header,  List<ConsentBlock> blocks,  DocumentSigned? signed)?  $default,) {final _that = this;
switch (_that) {
case _ConsentDocument() when $default != null:
return $default(_that.consentId,_that.number,_that.revisionNo,_that.layout,_that.watermark,_that.header,_that.blocks,_that.signed);case _:
  return null;

}
}

}

/// @nodoc


class _ConsentDocument extends ConsentDocument {
  const _ConsentDocument({required this.consentId, required this.number, this.revisionNo = 1, this.layout = LanguageLayout.sideBySide, this.watermark, required this.header,  List<ConsentBlock> blocks = const <ConsentBlock>[], this.signed}): _blocks = blocks,super._();
  

@override final  String consentId;
@override final  String number;
@override@JsonKey() final  int revisionNo;
@override@JsonKey() final  LanguageLayout layout;
@override final  String? watermark;
@override final  DocumentHeader header;
 final  List<ConsentBlock> _blocks;
@override@JsonKey() List<ConsentBlock> get blocks {
  if (_blocks is EqualUnmodifiableListView) return _blocks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_blocks);
}

/// Only from `GET …/document` of a signed record: the snapshot's signing details.
@override final  DocumentSigned? signed;

/// Create a copy of ConsentDocument
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsentDocumentCopyWith<_ConsentDocument> get copyWith => __$ConsentDocumentCopyWithImpl<_ConsentDocument>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsentDocument&&(identical(other.consentId, consentId) || other.consentId == consentId)&&(identical(other.number, number) || other.number == number)&&(identical(other.revisionNo, revisionNo) || other.revisionNo == revisionNo)&&(identical(other.layout, layout) || other.layout == layout)&&(identical(other.watermark, watermark) || other.watermark == watermark)&&(identical(other.header, header) || other.header == header)&&const DeepCollectionEquality().equals(other.blocks, _blocks)&&(identical(other.signed, signed) || other.signed == signed));
}


@override
int get hashCode {
    return Object.hash(runtimeType,consentId,number,revisionNo,layout,watermark,header,const DeepCollectionEquality().hash(_blocks),signed);
}

@override
String toString() {
    return 'ConsentDocument(consentId: $consentId, number: $number, revisionNo: $revisionNo, layout: $layout, watermark: $watermark, header: $header, blocks: $blocks, signed: $signed)';
}


}

/// @nodoc
abstract mixin class _$ConsentDocumentCopyWith<$Res> implements $ConsentDocumentCopyWith<$Res> {
  factory _$ConsentDocumentCopyWith(_ConsentDocument value, $Res Function(_ConsentDocument) _then) = __$ConsentDocumentCopyWithImpl;
@override @useResult
$Res call({
 String consentId, String number, int revisionNo, LanguageLayout layout, String? watermark, DocumentHeader header, List<ConsentBlock> blocks, DocumentSigned? signed
});


@override $DocumentHeaderCopyWith<$Res> get header;@override $DocumentSignedCopyWith<$Res>? get signed;

}
/// @nodoc
class __$ConsentDocumentCopyWithImpl<$Res>
    implements _$ConsentDocumentCopyWith<$Res> {
  __$ConsentDocumentCopyWithImpl(this._self, this._then);

  final _ConsentDocument _self;
  final $Res Function(_ConsentDocument) _then;

/// Create a copy of ConsentDocument
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? consentId = null,Object? number = null,Object? revisionNo = null,Object? layout = null,Object? watermark = freezed,Object? header = null,Object? blocks = null,Object? signed = freezed,}) {
  return _then(_ConsentDocument(
consentId: null == consentId ? _self.consentId : consentId // ignore: cast_nullable_to_non_nullable
as String,number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as String,revisionNo: null == revisionNo ? _self.revisionNo : revisionNo // ignore: cast_nullable_to_non_nullable
as int,layout: null == layout ? _self.layout : layout // ignore: cast_nullable_to_non_nullable
as LanguageLayout,watermark: freezed == watermark ? _self.watermark : watermark // ignore: cast_nullable_to_non_nullable
as String?,header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as DocumentHeader,blocks: null == blocks ? _self._blocks : blocks // ignore: cast_nullable_to_non_nullable
as List<ConsentBlock>,signed: freezed == signed ? _self.signed : signed // ignore: cast_nullable_to_non_nullable
as DocumentSigned?,
  ));
}

/// Create a copy of ConsentDocument
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DocumentHeaderCopyWith<$Res> get header {
  
  return $DocumentHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}/// Create a copy of ConsentDocument
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DocumentSignedCopyWith<$Res>? get signed {
    if (_self.signed == null) {
    return null;
  }

  return $DocumentSignedCopyWith<$Res>(_self.signed!, (value) {
    return _then(_self.copyWith(signed: value));
  });
}
}

// dart format on
