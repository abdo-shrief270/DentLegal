// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'customization_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ChangeError {

 int get index; String get code;
/// Create a copy of ChangeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChangeErrorCopyWith<ChangeError> get copyWith => _$ChangeErrorCopyWithImpl<ChangeError>(this as ChangeError, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ChangeError;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChangeError&&(identical(other.index, _this.index) || other.index == _this.index)&&(identical(other.code, _this.code) || other.code == _this.code));
}


@override
int get hashCode {
  final _this = this as ChangeError;
  return Object.hash(runtimeType,_this.index,_this.code);
}

@override
String toString() {
  final _this = this as ChangeError;
  return 'ChangeError(index: ${_this.index}, code: ${_this.code})';
}


}

/// @nodoc
abstract mixin class $ChangeErrorCopyWith<$Res>  {
  factory $ChangeErrorCopyWith(ChangeError value, $Res Function(ChangeError) _then) = _$ChangeErrorCopyWithImpl;
@useResult
$Res call({
 int index, String code
});




}
/// @nodoc
class _$ChangeErrorCopyWithImpl<$Res>
    implements $ChangeErrorCopyWith<$Res> {
  _$ChangeErrorCopyWithImpl(this._self, this._then);

  final ChangeError _self;
  final $Res Function(ChangeError) _then;

/// Create a copy of ChangeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? index = null,Object? code = null,}) {
  return _then(ChangeError(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ChangeError].
extension ChangeErrorPatterns on ChangeError {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChangeError value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChangeError() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChangeError value)  $default,){
final _that = this;
switch (_that) {
case _ChangeError():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChangeError value)?  $default,){
final _that = this;
switch (_that) {
case _ChangeError() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int index,  String code)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChangeError() when $default != null:
return $default(_that.index,_that.code);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int index,  String code)  $default,) {final _that = this;
switch (_that) {
case _ChangeError():
return $default(_that.index,_that.code);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int index,  String code)?  $default,) {final _that = this;
switch (_that) {
case _ChangeError() when $default != null:
return $default(_that.index,_that.code);case _:
  return null;

}
}

}

/// @nodoc


class _ChangeError implements ChangeError {
  const _ChangeError({required this.index, required this.code});
  

@override final  int index;
@override final  String code;

/// Create a copy of ChangeError
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChangeErrorCopyWith<_ChangeError> get copyWith => __$ChangeErrorCopyWithImpl<_ChangeError>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChangeError&&(identical(other.index, index) || other.index == index)&&(identical(other.code, code) || other.code == code));
}


@override
int get hashCode {
    return Object.hash(runtimeType,index,code);
}

@override
String toString() {
    return 'ChangeError(index: $index, code: $code)';
}


}

/// @nodoc
abstract mixin class _$ChangeErrorCopyWith<$Res> implements $ChangeErrorCopyWith<$Res> {
  factory _$ChangeErrorCopyWith(_ChangeError value, $Res Function(_ChangeError) _then) = __$ChangeErrorCopyWithImpl;
@override @useResult
$Res call({
 int index, String code
});




}
/// @nodoc
class __$ChangeErrorCopyWithImpl<$Res>
    implements _$ChangeErrorCopyWith<$Res> {
  __$ChangeErrorCopyWithImpl(this._self, this._then);

  final _ChangeError _self;
  final $Res Function(_ChangeError) _then;

/// Create a copy of ChangeError
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? index = null,Object? code = null,}) {
  return _then(_ChangeError(
index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$CustomizationRevision {

 int get revisionNo; CustomizationMode get mode; String? get authorId; String get authorName; DateTime? get createdAt; bool get isCurrent; int get changesCount;
/// Create a copy of CustomizationRevision
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CustomizationRevisionCopyWith<CustomizationRevision> get copyWith => _$CustomizationRevisionCopyWithImpl<CustomizationRevision>(this as CustomizationRevision, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CustomizationRevision;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CustomizationRevision&&(identical(other.revisionNo, _this.revisionNo) || other.revisionNo == _this.revisionNo)&&(identical(other.mode, _this.mode) || other.mode == _this.mode)&&(identical(other.authorId, _this.authorId) || other.authorId == _this.authorId)&&(identical(other.authorName, _this.authorName) || other.authorName == _this.authorName)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.isCurrent, _this.isCurrent) || other.isCurrent == _this.isCurrent)&&(identical(other.changesCount, _this.changesCount) || other.changesCount == _this.changesCount));
}


@override
int get hashCode {
  final _this = this as CustomizationRevision;
  return Object.hash(runtimeType,_this.revisionNo,_this.mode,_this.authorId,_this.authorName,_this.createdAt,_this.isCurrent,_this.changesCount);
}

@override
String toString() {
  final _this = this as CustomizationRevision;
  return 'CustomizationRevision(revisionNo: ${_this.revisionNo}, mode: ${_this.mode}, authorId: ${_this.authorId}, authorName: ${_this.authorName}, createdAt: ${_this.createdAt}, isCurrent: ${_this.isCurrent}, changesCount: ${_this.changesCount})';
}


}

/// @nodoc
abstract mixin class $CustomizationRevisionCopyWith<$Res>  {
  factory $CustomizationRevisionCopyWith(CustomizationRevision value, $Res Function(CustomizationRevision) _then) = _$CustomizationRevisionCopyWithImpl;
@useResult
$Res call({
 int revisionNo, CustomizationMode mode, String? authorId, String authorName, DateTime? createdAt, bool isCurrent, int changesCount
});




}
/// @nodoc
class _$CustomizationRevisionCopyWithImpl<$Res>
    implements $CustomizationRevisionCopyWith<$Res> {
  _$CustomizationRevisionCopyWithImpl(this._self, this._then);

  final CustomizationRevision _self;
  final $Res Function(CustomizationRevision) _then;

/// Create a copy of CustomizationRevision
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? revisionNo = null,Object? mode = null,Object? authorId = freezed,Object? authorName = null,Object? createdAt = freezed,Object? isCurrent = null,Object? changesCount = null,}) {
  return _then(CustomizationRevision(
revisionNo: null == revisionNo ? _self.revisionNo : revisionNo // ignore: cast_nullable_to_non_nullable
as int,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as CustomizationMode,authorId: freezed == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String?,authorName: null == authorName ? _self.authorName : authorName // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,isCurrent: null == isCurrent ? _self.isCurrent : isCurrent // ignore: cast_nullable_to_non_nullable
as bool,changesCount: null == changesCount ? _self.changesCount : changesCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [CustomizationRevision].
extension CustomizationRevisionPatterns on CustomizationRevision {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CustomizationRevision value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CustomizationRevision() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CustomizationRevision value)  $default,){
final _that = this;
switch (_that) {
case _CustomizationRevision():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CustomizationRevision value)?  $default,){
final _that = this;
switch (_that) {
case _CustomizationRevision() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int revisionNo,  CustomizationMode mode,  String? authorId,  String authorName,  DateTime? createdAt,  bool isCurrent,  int changesCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CustomizationRevision() when $default != null:
return $default(_that.revisionNo,_that.mode,_that.authorId,_that.authorName,_that.createdAt,_that.isCurrent,_that.changesCount);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int revisionNo,  CustomizationMode mode,  String? authorId,  String authorName,  DateTime? createdAt,  bool isCurrent,  int changesCount)  $default,) {final _that = this;
switch (_that) {
case _CustomizationRevision():
return $default(_that.revisionNo,_that.mode,_that.authorId,_that.authorName,_that.createdAt,_that.isCurrent,_that.changesCount);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int revisionNo,  CustomizationMode mode,  String? authorId,  String authorName,  DateTime? createdAt,  bool isCurrent,  int changesCount)?  $default,) {final _that = this;
switch (_that) {
case _CustomizationRevision() when $default != null:
return $default(_that.revisionNo,_that.mode,_that.authorId,_that.authorName,_that.createdAt,_that.isCurrent,_that.changesCount);case _:
  return null;

}
}

}

/// @nodoc


class _CustomizationRevision extends CustomizationRevision {
  const _CustomizationRevision({required this.revisionNo, this.mode = CustomizationMode.other, this.authorId, this.authorName = '', this.createdAt, this.isCurrent = false, this.changesCount = 0}): super._();
  

@override final  int revisionNo;
@override@JsonKey() final  CustomizationMode mode;
@override final  String? authorId;
@override@JsonKey() final  String authorName;
@override final  DateTime? createdAt;
@override@JsonKey() final  bool isCurrent;
@override@JsonKey() final  int changesCount;

/// Create a copy of CustomizationRevision
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CustomizationRevisionCopyWith<_CustomizationRevision> get copyWith => __$CustomizationRevisionCopyWithImpl<_CustomizationRevision>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CustomizationRevision&&(identical(other.revisionNo, revisionNo) || other.revisionNo == revisionNo)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.authorId, authorId) || other.authorId == authorId)&&(identical(other.authorName, authorName) || other.authorName == authorName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.isCurrent, isCurrent) || other.isCurrent == isCurrent)&&(identical(other.changesCount, changesCount) || other.changesCount == changesCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,revisionNo,mode,authorId,authorName,createdAt,isCurrent,changesCount);
}

@override
String toString() {
    return 'CustomizationRevision(revisionNo: $revisionNo, mode: $mode, authorId: $authorId, authorName: $authorName, createdAt: $createdAt, isCurrent: $isCurrent, changesCount: $changesCount)';
}


}

/// @nodoc
abstract mixin class _$CustomizationRevisionCopyWith<$Res> implements $CustomizationRevisionCopyWith<$Res> {
  factory _$CustomizationRevisionCopyWith(_CustomizationRevision value, $Res Function(_CustomizationRevision) _then) = __$CustomizationRevisionCopyWithImpl;
@override @useResult
$Res call({
 int revisionNo, CustomizationMode mode, String? authorId, String authorName, DateTime? createdAt, bool isCurrent, int changesCount
});




}
/// @nodoc
class __$CustomizationRevisionCopyWithImpl<$Res>
    implements _$CustomizationRevisionCopyWith<$Res> {
  __$CustomizationRevisionCopyWithImpl(this._self, this._then);

  final _CustomizationRevision _self;
  final $Res Function(_CustomizationRevision) _then;

/// Create a copy of CustomizationRevision
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? revisionNo = null,Object? mode = null,Object? authorId = freezed,Object? authorName = null,Object? createdAt = freezed,Object? isCurrent = null,Object? changesCount = null,}) {
  return _then(_CustomizationRevision(
revisionNo: null == revisionNo ? _self.revisionNo : revisionNo // ignore: cast_nullable_to_non_nullable
as int,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as CustomizationMode,authorId: freezed == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String?,authorName: null == authorName ? _self.authorName : authorName // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,isCurrent: null == isCurrent ? _self.isCurrent : isCurrent // ignore: cast_nullable_to_non_nullable
as bool,changesCount: null == changesCount ? _self.changesCount : changesCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$CustomizationWarning {

 String? get key; String get code;
/// Create a copy of CustomizationWarning
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CustomizationWarningCopyWith<CustomizationWarning> get copyWith => _$CustomizationWarningCopyWithImpl<CustomizationWarning>(this as CustomizationWarning, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CustomizationWarning;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CustomizationWarning&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.code, _this.code) || other.code == _this.code));
}


@override
int get hashCode {
  final _this = this as CustomizationWarning;
  return Object.hash(runtimeType,_this.key,_this.code);
}

@override
String toString() {
  final _this = this as CustomizationWarning;
  return 'CustomizationWarning(key: ${_this.key}, code: ${_this.code})';
}


}

/// @nodoc
abstract mixin class $CustomizationWarningCopyWith<$Res>  {
  factory $CustomizationWarningCopyWith(CustomizationWarning value, $Res Function(CustomizationWarning) _then) = _$CustomizationWarningCopyWithImpl;
@useResult
$Res call({
 String? key, String code
});




}
/// @nodoc
class _$CustomizationWarningCopyWithImpl<$Res>
    implements $CustomizationWarningCopyWith<$Res> {
  _$CustomizationWarningCopyWithImpl(this._self, this._then);

  final CustomizationWarning _self;
  final $Res Function(CustomizationWarning) _then;

/// Create a copy of CustomizationWarning
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = freezed,Object? code = null,}) {
  return _then(CustomizationWarning(
key: freezed == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String?,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CustomizationWarning].
extension CustomizationWarningPatterns on CustomizationWarning {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CustomizationWarning value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CustomizationWarning() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CustomizationWarning value)  $default,){
final _that = this;
switch (_that) {
case _CustomizationWarning():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CustomizationWarning value)?  $default,){
final _that = this;
switch (_that) {
case _CustomizationWarning() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? key,  String code)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CustomizationWarning() when $default != null:
return $default(_that.key,_that.code);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? key,  String code)  $default,) {final _that = this;
switch (_that) {
case _CustomizationWarning():
return $default(_that.key,_that.code);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? key,  String code)?  $default,) {final _that = this;
switch (_that) {
case _CustomizationWarning() when $default != null:
return $default(_that.key,_that.code);case _:
  return null;

}
}

}

/// @nodoc


class _CustomizationWarning implements CustomizationWarning {
  const _CustomizationWarning({this.key, this.code = 'review_on_change'});
  

@override final  String? key;
@override@JsonKey() final  String code;

/// Create a copy of CustomizationWarning
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CustomizationWarningCopyWith<_CustomizationWarning> get copyWith => __$CustomizationWarningCopyWithImpl<_CustomizationWarning>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CustomizationWarning&&(identical(other.key, key) || other.key == key)&&(identical(other.code, code) || other.code == code));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,code);
}

@override
String toString() {
    return 'CustomizationWarning(key: $key, code: $code)';
}


}

/// @nodoc
abstract mixin class _$CustomizationWarningCopyWith<$Res> implements $CustomizationWarningCopyWith<$Res> {
  factory _$CustomizationWarningCopyWith(_CustomizationWarning value, $Res Function(_CustomizationWarning) _then) = __$CustomizationWarningCopyWithImpl;
@override @useResult
$Res call({
 String? key, String code
});




}
/// @nodoc
class __$CustomizationWarningCopyWithImpl<$Res>
    implements _$CustomizationWarningCopyWith<$Res> {
  __$CustomizationWarningCopyWithImpl(this._self, this._then);

  final _CustomizationWarning _self;
  final $Res Function(_CustomizationWarning) _then;

/// Create a copy of CustomizationWarning
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = freezed,Object? code = null,}) {
  return _then(_CustomizationWarning(
key: freezed == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String?,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$CustomizationResult {

 int get revisionNo; ConsentDocument get document; List<CustomizationWarning> get warnings;
/// Create a copy of CustomizationResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CustomizationResultCopyWith<CustomizationResult> get copyWith => _$CustomizationResultCopyWithImpl<CustomizationResult>(this as CustomizationResult, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CustomizationResult;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CustomizationResult&&(identical(other.revisionNo, _this.revisionNo) || other.revisionNo == _this.revisionNo)&&(identical(other.document, _this.document) || other.document == _this.document)&&const DeepCollectionEquality().equals(other.warnings, _this.warnings));
}


@override
int get hashCode {
  final _this = this as CustomizationResult;
  return Object.hash(runtimeType,_this.revisionNo,_this.document,const DeepCollectionEquality().hash(_this.warnings));
}

@override
String toString() {
  final _this = this as CustomizationResult;
  return 'CustomizationResult(revisionNo: ${_this.revisionNo}, document: ${_this.document}, warnings: ${_this.warnings})';
}


}

/// @nodoc
abstract mixin class $CustomizationResultCopyWith<$Res>  {
  factory $CustomizationResultCopyWith(CustomizationResult value, $Res Function(CustomizationResult) _then) = _$CustomizationResultCopyWithImpl;
@useResult
$Res call({
 int revisionNo, ConsentDocument document, List<CustomizationWarning> warnings
});


$ConsentDocumentCopyWith<$Res> get document;

}
/// @nodoc
class _$CustomizationResultCopyWithImpl<$Res>
    implements $CustomizationResultCopyWith<$Res> {
  _$CustomizationResultCopyWithImpl(this._self, this._then);

  final CustomizationResult _self;
  final $Res Function(CustomizationResult) _then;

/// Create a copy of CustomizationResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? revisionNo = null,Object? document = null,Object? warnings = null,}) {
  return _then(CustomizationResult(
revisionNo: null == revisionNo ? _self.revisionNo : revisionNo // ignore: cast_nullable_to_non_nullable
as int,document: null == document ? _self.document : document // ignore: cast_nullable_to_non_nullable
as ConsentDocument,warnings: null == warnings ? _self.warnings : warnings // ignore: cast_nullable_to_non_nullable
as List<CustomizationWarning>,
  ));
}
/// Create a copy of CustomizationResult
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConsentDocumentCopyWith<$Res> get document {
  
  return $ConsentDocumentCopyWith<$Res>(_self.document, (value) {
    return _then(_self.copyWith(document: value));
  });
}
}


/// Adds pattern-matching-related methods to [CustomizationResult].
extension CustomizationResultPatterns on CustomizationResult {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CustomizationResult value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CustomizationResult() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CustomizationResult value)  $default,){
final _that = this;
switch (_that) {
case _CustomizationResult():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CustomizationResult value)?  $default,){
final _that = this;
switch (_that) {
case _CustomizationResult() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int revisionNo,  ConsentDocument document,  List<CustomizationWarning> warnings)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CustomizationResult() when $default != null:
return $default(_that.revisionNo,_that.document,_that.warnings);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int revisionNo,  ConsentDocument document,  List<CustomizationWarning> warnings)  $default,) {final _that = this;
switch (_that) {
case _CustomizationResult():
return $default(_that.revisionNo,_that.document,_that.warnings);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int revisionNo,  ConsentDocument document,  List<CustomizationWarning> warnings)?  $default,) {final _that = this;
switch (_that) {
case _CustomizationResult() when $default != null:
return $default(_that.revisionNo,_that.document,_that.warnings);case _:
  return null;

}
}

}

/// @nodoc


class _CustomizationResult implements CustomizationResult {
  const _CustomizationResult({required this.revisionNo, required this.document,  List<CustomizationWarning> warnings = const <CustomizationWarning>[]}): _warnings = warnings;
  

@override final  int revisionNo;
@override final  ConsentDocument document;
 final  List<CustomizationWarning> _warnings;
@override@JsonKey() List<CustomizationWarning> get warnings {
  if (_warnings is EqualUnmodifiableListView) return _warnings;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_warnings);
}


/// Create a copy of CustomizationResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CustomizationResultCopyWith<_CustomizationResult> get copyWith => __$CustomizationResultCopyWithImpl<_CustomizationResult>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CustomizationResult&&(identical(other.revisionNo, revisionNo) || other.revisionNo == revisionNo)&&(identical(other.document, document) || other.document == document)&&const DeepCollectionEquality().equals(other.warnings, _warnings));
}


@override
int get hashCode {
    return Object.hash(runtimeType,revisionNo,document,const DeepCollectionEquality().hash(_warnings));
}

@override
String toString() {
    return 'CustomizationResult(revisionNo: $revisionNo, document: $document, warnings: $warnings)';
}


}

/// @nodoc
abstract mixin class _$CustomizationResultCopyWith<$Res> implements $CustomizationResultCopyWith<$Res> {
  factory _$CustomizationResultCopyWith(_CustomizationResult value, $Res Function(_CustomizationResult) _then) = __$CustomizationResultCopyWithImpl;
@override @useResult
$Res call({
 int revisionNo, ConsentDocument document, List<CustomizationWarning> warnings
});


@override $ConsentDocumentCopyWith<$Res> get document;

}
/// @nodoc
class __$CustomizationResultCopyWithImpl<$Res>
    implements _$CustomizationResultCopyWith<$Res> {
  __$CustomizationResultCopyWithImpl(this._self, this._then);

  final _CustomizationResult _self;
  final $Res Function(_CustomizationResult) _then;

/// Create a copy of CustomizationResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? revisionNo = null,Object? document = null,Object? warnings = null,}) {
  return _then(_CustomizationResult(
revisionNo: null == revisionNo ? _self.revisionNo : revisionNo // ignore: cast_nullable_to_non_nullable
as int,document: null == document ? _self.document : document // ignore: cast_nullable_to_non_nullable
as ConsentDocument,warnings: null == warnings ? _self._warnings : warnings // ignore: cast_nullable_to_non_nullable
as List<CustomizationWarning>,
  ));
}

/// Create a copy of CustomizationResult
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConsentDocumentCopyWith<$Res> get document {
  
  return $ConsentDocumentCopyWith<$Res>(_self.document, (value) {
    return _then(_self.copyWith(document: value));
  });
}
}

/// @nodoc
mixin _$DiffOp {

 DiffOpKind get kind; String get text;
/// Create a copy of DiffOp
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DiffOpCopyWith<DiffOp> get copyWith => _$DiffOpCopyWithImpl<DiffOp>(this as DiffOp, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DiffOp;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DiffOp&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.text, _this.text) || other.text == _this.text));
}


@override
int get hashCode {
  final _this = this as DiffOp;
  return Object.hash(runtimeType,_this.kind,_this.text);
}

@override
String toString() {
  final _this = this as DiffOp;
  return 'DiffOp(kind: ${_this.kind}, text: ${_this.text})';
}


}

/// @nodoc
abstract mixin class $DiffOpCopyWith<$Res>  {
  factory $DiffOpCopyWith(DiffOp value, $Res Function(DiffOp) _then) = _$DiffOpCopyWithImpl;
@useResult
$Res call({
 DiffOpKind kind, String text
});




}
/// @nodoc
class _$DiffOpCopyWithImpl<$Res>
    implements $DiffOpCopyWith<$Res> {
  _$DiffOpCopyWithImpl(this._self, this._then);

  final DiffOp _self;
  final $Res Function(DiffOp) _then;

/// Create a copy of DiffOp
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? text = null,}) {
  return _then(DiffOp(
null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as DiffOpKind,null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [DiffOp].
extension DiffOpPatterns on DiffOp {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DiffOp value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DiffOp() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DiffOp value)  $default,){
final _that = this;
switch (_that) {
case _DiffOp():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DiffOp value)?  $default,){
final _that = this;
switch (_that) {
case _DiffOp() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DiffOpKind kind,  String text)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DiffOp() when $default != null:
return $default(_that.kind,_that.text);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DiffOpKind kind,  String text)  $default,) {final _that = this;
switch (_that) {
case _DiffOp():
return $default(_that.kind,_that.text);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DiffOpKind kind,  String text)?  $default,) {final _that = this;
switch (_that) {
case _DiffOp() when $default != null:
return $default(_that.kind,_that.text);case _:
  return null;

}
}

}

/// @nodoc


class _DiffOp implements DiffOp {
  const _DiffOp(this.kind, this.text);
  

@override final  DiffOpKind kind;
@override final  String text;

/// Create a copy of DiffOp
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DiffOpCopyWith<_DiffOp> get copyWith => __$DiffOpCopyWithImpl<_DiffOp>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DiffOp&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,kind,text);
}

@override
String toString() {
    return 'DiffOp(kind: $kind, text: $text)';
}


}

/// @nodoc
abstract mixin class _$DiffOpCopyWith<$Res> implements $DiffOpCopyWith<$Res> {
  factory _$DiffOpCopyWith(_DiffOp value, $Res Function(_DiffOp) _then) = __$DiffOpCopyWithImpl;
@override @useResult
$Res call({
 DiffOpKind kind, String text
});




}
/// @nodoc
class __$DiffOpCopyWithImpl<$Res>
    implements _$DiffOpCopyWith<$Res> {
  __$DiffOpCopyWithImpl(this._self, this._then);

  final _DiffOp _self;
  final $Res Function(_DiffOp) _then;

/// Create a copy of DiffOp
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? text = null,}) {
  return _then(_DiffOp(
null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as DiffOpKind,null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$BlockDiff {

 String get key; BlockLanguage get lang; DiffStatus? get status; List<DiffOp> get ops;
/// Create a copy of BlockDiff
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BlockDiffCopyWith<BlockDiff> get copyWith => _$BlockDiffCopyWithImpl<BlockDiff>(this as BlockDiff, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BlockDiff;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BlockDiff&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.lang, _this.lang) || other.lang == _this.lang)&&(identical(other.status, _this.status) || other.status == _this.status)&&const DeepCollectionEquality().equals(other.ops, _this.ops));
}


@override
int get hashCode {
  final _this = this as BlockDiff;
  return Object.hash(runtimeType,_this.key,_this.lang,_this.status,const DeepCollectionEquality().hash(_this.ops));
}

@override
String toString() {
  final _this = this as BlockDiff;
  return 'BlockDiff(key: ${_this.key}, lang: ${_this.lang}, status: ${_this.status}, ops: ${_this.ops})';
}


}

/// @nodoc
abstract mixin class $BlockDiffCopyWith<$Res>  {
  factory $BlockDiffCopyWith(BlockDiff value, $Res Function(BlockDiff) _then) = _$BlockDiffCopyWithImpl;
@useResult
$Res call({
 String key, BlockLanguage lang, DiffStatus? status, List<DiffOp> ops
});




}
/// @nodoc
class _$BlockDiffCopyWithImpl<$Res>
    implements $BlockDiffCopyWith<$Res> {
  _$BlockDiffCopyWithImpl(this._self, this._then);

  final BlockDiff _self;
  final $Res Function(BlockDiff) _then;

/// Create a copy of BlockDiff
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? lang = null,Object? status = freezed,Object? ops = null,}) {
  return _then(BlockDiff(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,lang: null == lang ? _self.lang : lang // ignore: cast_nullable_to_non_nullable
as BlockLanguage,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as DiffStatus?,ops: null == ops ? _self.ops : ops // ignore: cast_nullable_to_non_nullable
as List<DiffOp>,
  ));
}

}


/// Adds pattern-matching-related methods to [BlockDiff].
extension BlockDiffPatterns on BlockDiff {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BlockDiff value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BlockDiff() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BlockDiff value)  $default,){
final _that = this;
switch (_that) {
case _BlockDiff():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BlockDiff value)?  $default,){
final _that = this;
switch (_that) {
case _BlockDiff() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key,  BlockLanguage lang,  DiffStatus? status,  List<DiffOp> ops)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BlockDiff() when $default != null:
return $default(_that.key,_that.lang,_that.status,_that.ops);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key,  BlockLanguage lang,  DiffStatus? status,  List<DiffOp> ops)  $default,) {final _that = this;
switch (_that) {
case _BlockDiff():
return $default(_that.key,_that.lang,_that.status,_that.ops);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key,  BlockLanguage lang,  DiffStatus? status,  List<DiffOp> ops)?  $default,) {final _that = this;
switch (_that) {
case _BlockDiff() when $default != null:
return $default(_that.key,_that.lang,_that.status,_that.ops);case _:
  return null;

}
}

}

/// @nodoc


class _BlockDiff extends BlockDiff {
  const _BlockDiff({required this.key, required this.lang, this.status,  List<DiffOp> ops = const <DiffOp>[]}): _ops = ops,super._();
  

@override final  String key;
@override final  BlockLanguage lang;
@override final  DiffStatus? status;
 final  List<DiffOp> _ops;
@override@JsonKey() List<DiffOp> get ops {
  if (_ops is EqualUnmodifiableListView) return _ops;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_ops);
}


/// Create a copy of BlockDiff
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BlockDiffCopyWith<_BlockDiff> get copyWith => __$BlockDiffCopyWithImpl<_BlockDiff>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BlockDiff&&(identical(other.key, key) || other.key == key)&&(identical(other.lang, lang) || other.lang == lang)&&(identical(other.status, status) || other.status == status)&&const DeepCollectionEquality().equals(other.ops, _ops));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,lang,status,const DeepCollectionEquality().hash(_ops));
}

@override
String toString() {
    return 'BlockDiff(key: $key, lang: $lang, status: $status, ops: $ops)';
}


}

/// @nodoc
abstract mixin class _$BlockDiffCopyWith<$Res> implements $BlockDiffCopyWith<$Res> {
  factory _$BlockDiffCopyWith(_BlockDiff value, $Res Function(_BlockDiff) _then) = __$BlockDiffCopyWithImpl;
@override @useResult
$Res call({
 String key, BlockLanguage lang, DiffStatus? status, List<DiffOp> ops
});




}
/// @nodoc
class __$BlockDiffCopyWithImpl<$Res>
    implements _$BlockDiffCopyWith<$Res> {
  __$BlockDiffCopyWithImpl(this._self, this._then);

  final _BlockDiff _self;
  final $Res Function(_BlockDiff) _then;

/// Create a copy of BlockDiff
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? lang = null,Object? status = freezed,Object? ops = null,}) {
  return _then(_BlockDiff(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,lang: null == lang ? _self.lang : lang // ignore: cast_nullable_to_non_nullable
as BlockLanguage,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as DiffStatus?,ops: null == ops ? _self._ops : ops // ignore: cast_nullable_to_non_nullable
as List<DiffOp>,
  ));
}


}

/// @nodoc
mixin _$ChangeRow {

 int? get revisionNo; String get op; String? get key; BlockLanguage? get lang; String? get before; String? get after; String? get reason; String get authorName; DateTime? get createdAt; bool get reviewFlag;
/// Create a copy of ChangeRow
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChangeRowCopyWith<ChangeRow> get copyWith => _$ChangeRowCopyWithImpl<ChangeRow>(this as ChangeRow, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ChangeRow;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChangeRow&&(identical(other.revisionNo, _this.revisionNo) || other.revisionNo == _this.revisionNo)&&(identical(other.op, _this.op) || other.op == _this.op)&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.lang, _this.lang) || other.lang == _this.lang)&&(identical(other.before, _this.before) || other.before == _this.before)&&(identical(other.after, _this.after) || other.after == _this.after)&&(identical(other.reason, _this.reason) || other.reason == _this.reason)&&(identical(other.authorName, _this.authorName) || other.authorName == _this.authorName)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.reviewFlag, _this.reviewFlag) || other.reviewFlag == _this.reviewFlag));
}


@override
int get hashCode {
  final _this = this as ChangeRow;
  return Object.hash(runtimeType,_this.revisionNo,_this.op,_this.key,_this.lang,_this.before,_this.after,_this.reason,_this.authorName,_this.createdAt,_this.reviewFlag);
}

@override
String toString() {
  final _this = this as ChangeRow;
  return 'ChangeRow(revisionNo: ${_this.revisionNo}, op: ${_this.op}, key: ${_this.key}, lang: ${_this.lang}, before: ${_this.before}, after: ${_this.after}, reason: ${_this.reason}, authorName: ${_this.authorName}, createdAt: ${_this.createdAt}, reviewFlag: ${_this.reviewFlag})';
}


}

/// @nodoc
abstract mixin class $ChangeRowCopyWith<$Res>  {
  factory $ChangeRowCopyWith(ChangeRow value, $Res Function(ChangeRow) _then) = _$ChangeRowCopyWithImpl;
@useResult
$Res call({
 int? revisionNo, String op, String? key, BlockLanguage? lang, String? before, String? after, String? reason, String authorName, DateTime? createdAt, bool reviewFlag
});




}
/// @nodoc
class _$ChangeRowCopyWithImpl<$Res>
    implements $ChangeRowCopyWith<$Res> {
  _$ChangeRowCopyWithImpl(this._self, this._then);

  final ChangeRow _self;
  final $Res Function(ChangeRow) _then;

/// Create a copy of ChangeRow
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? revisionNo = freezed,Object? op = null,Object? key = freezed,Object? lang = freezed,Object? before = freezed,Object? after = freezed,Object? reason = freezed,Object? authorName = null,Object? createdAt = freezed,Object? reviewFlag = null,}) {
  return _then(ChangeRow(
revisionNo: freezed == revisionNo ? _self.revisionNo : revisionNo // ignore: cast_nullable_to_non_nullable
as int?,op: null == op ? _self.op : op // ignore: cast_nullable_to_non_nullable
as String,key: freezed == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String?,lang: freezed == lang ? _self.lang : lang // ignore: cast_nullable_to_non_nullable
as BlockLanguage?,before: freezed == before ? _self.before : before // ignore: cast_nullable_to_non_nullable
as String?,after: freezed == after ? _self.after : after // ignore: cast_nullable_to_non_nullable
as String?,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,authorName: null == authorName ? _self.authorName : authorName // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,reviewFlag: null == reviewFlag ? _self.reviewFlag : reviewFlag // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ChangeRow].
extension ChangeRowPatterns on ChangeRow {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChangeRow value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChangeRow() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChangeRow value)  $default,){
final _that = this;
switch (_that) {
case _ChangeRow():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChangeRow value)?  $default,){
final _that = this;
switch (_that) {
case _ChangeRow() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int? revisionNo,  String op,  String? key,  BlockLanguage? lang,  String? before,  String? after,  String? reason,  String authorName,  DateTime? createdAt,  bool reviewFlag)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChangeRow() when $default != null:
return $default(_that.revisionNo,_that.op,_that.key,_that.lang,_that.before,_that.after,_that.reason,_that.authorName,_that.createdAt,_that.reviewFlag);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int? revisionNo,  String op,  String? key,  BlockLanguage? lang,  String? before,  String? after,  String? reason,  String authorName,  DateTime? createdAt,  bool reviewFlag)  $default,) {final _that = this;
switch (_that) {
case _ChangeRow():
return $default(_that.revisionNo,_that.op,_that.key,_that.lang,_that.before,_that.after,_that.reason,_that.authorName,_that.createdAt,_that.reviewFlag);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int? revisionNo,  String op,  String? key,  BlockLanguage? lang,  String? before,  String? after,  String? reason,  String authorName,  DateTime? createdAt,  bool reviewFlag)?  $default,) {final _that = this;
switch (_that) {
case _ChangeRow() when $default != null:
return $default(_that.revisionNo,_that.op,_that.key,_that.lang,_that.before,_that.after,_that.reason,_that.authorName,_that.createdAt,_that.reviewFlag);case _:
  return null;

}
}

}

/// @nodoc


class _ChangeRow implements ChangeRow {
  const _ChangeRow({this.revisionNo, required this.op, this.key, this.lang, this.before, this.after, this.reason, this.authorName = '', this.createdAt, this.reviewFlag = false});
  

@override final  int? revisionNo;
@override final  String op;
@override final  String? key;
@override final  BlockLanguage? lang;
@override final  String? before;
@override final  String? after;
@override final  String? reason;
@override@JsonKey() final  String authorName;
@override final  DateTime? createdAt;
@override@JsonKey() final  bool reviewFlag;

/// Create a copy of ChangeRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChangeRowCopyWith<_ChangeRow> get copyWith => __$ChangeRowCopyWithImpl<_ChangeRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChangeRow&&(identical(other.revisionNo, revisionNo) || other.revisionNo == revisionNo)&&(identical(other.op, op) || other.op == op)&&(identical(other.key, key) || other.key == key)&&(identical(other.lang, lang) || other.lang == lang)&&(identical(other.before, before) || other.before == before)&&(identical(other.after, after) || other.after == after)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.authorName, authorName) || other.authorName == authorName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.reviewFlag, reviewFlag) || other.reviewFlag == reviewFlag));
}


@override
int get hashCode {
    return Object.hash(runtimeType,revisionNo,op,key,lang,before,after,reason,authorName,createdAt,reviewFlag);
}

@override
String toString() {
    return 'ChangeRow(revisionNo: $revisionNo, op: $op, key: $key, lang: $lang, before: $before, after: $after, reason: $reason, authorName: $authorName, createdAt: $createdAt, reviewFlag: $reviewFlag)';
}


}

/// @nodoc
abstract mixin class _$ChangeRowCopyWith<$Res> implements $ChangeRowCopyWith<$Res> {
  factory _$ChangeRowCopyWith(_ChangeRow value, $Res Function(_ChangeRow) _then) = __$ChangeRowCopyWithImpl;
@override @useResult
$Res call({
 int? revisionNo, String op, String? key, BlockLanguage? lang, String? before, String? after, String? reason, String authorName, DateTime? createdAt, bool reviewFlag
});




}
/// @nodoc
class __$ChangeRowCopyWithImpl<$Res>
    implements _$ChangeRowCopyWith<$Res> {
  __$ChangeRowCopyWithImpl(this._self, this._then);

  final _ChangeRow _self;
  final $Res Function(_ChangeRow) _then;

/// Create a copy of ChangeRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? revisionNo = freezed,Object? op = null,Object? key = freezed,Object? lang = freezed,Object? before = freezed,Object? after = freezed,Object? reason = freezed,Object? authorName = null,Object? createdAt = freezed,Object? reviewFlag = null,}) {
  return _then(_ChangeRow(
revisionNo: freezed == revisionNo ? _self.revisionNo : revisionNo // ignore: cast_nullable_to_non_nullable
as int?,op: null == op ? _self.op : op // ignore: cast_nullable_to_non_nullable
as String,key: freezed == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String?,lang: freezed == lang ? _self.lang : lang // ignore: cast_nullable_to_non_nullable
as BlockLanguage?,before: freezed == before ? _self.before : before // ignore: cast_nullable_to_non_nullable
as String?,after: freezed == after ? _self.after : after // ignore: cast_nullable_to_non_nullable
as String?,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,authorName: null == authorName ? _self.authorName : authorName // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,reviewFlag: null == reviewFlag ? _self.reviewFlag : reviewFlag // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$CustomizationDiff {

 List<BlockDiff> get blocks; List<ChangeRow> get changes;
/// Create a copy of CustomizationDiff
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CustomizationDiffCopyWith<CustomizationDiff> get copyWith => _$CustomizationDiffCopyWithImpl<CustomizationDiff>(this as CustomizationDiff, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CustomizationDiff;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CustomizationDiff&&const DeepCollectionEquality().equals(other.blocks, _this.blocks)&&const DeepCollectionEquality().equals(other.changes, _this.changes));
}


@override
int get hashCode {
  final _this = this as CustomizationDiff;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.blocks),const DeepCollectionEquality().hash(_this.changes));
}

@override
String toString() {
  final _this = this as CustomizationDiff;
  return 'CustomizationDiff(blocks: ${_this.blocks}, changes: ${_this.changes})';
}


}

/// @nodoc
abstract mixin class $CustomizationDiffCopyWith<$Res>  {
  factory $CustomizationDiffCopyWith(CustomizationDiff value, $Res Function(CustomizationDiff) _then) = _$CustomizationDiffCopyWithImpl;
@useResult
$Res call({
 List<BlockDiff> blocks, List<ChangeRow> changes
});




}
/// @nodoc
class _$CustomizationDiffCopyWithImpl<$Res>
    implements $CustomizationDiffCopyWith<$Res> {
  _$CustomizationDiffCopyWithImpl(this._self, this._then);

  final CustomizationDiff _self;
  final $Res Function(CustomizationDiff) _then;

/// Create a copy of CustomizationDiff
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? blocks = null,Object? changes = null,}) {
  return _then(CustomizationDiff(
blocks: null == blocks ? _self.blocks : blocks // ignore: cast_nullable_to_non_nullable
as List<BlockDiff>,changes: null == changes ? _self.changes : changes // ignore: cast_nullable_to_non_nullable
as List<ChangeRow>,
  ));
}

}


/// Adds pattern-matching-related methods to [CustomizationDiff].
extension CustomizationDiffPatterns on CustomizationDiff {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CustomizationDiff value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CustomizationDiff() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CustomizationDiff value)  $default,){
final _that = this;
switch (_that) {
case _CustomizationDiff():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CustomizationDiff value)?  $default,){
final _that = this;
switch (_that) {
case _CustomizationDiff() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<BlockDiff> blocks,  List<ChangeRow> changes)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CustomizationDiff() when $default != null:
return $default(_that.blocks,_that.changes);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<BlockDiff> blocks,  List<ChangeRow> changes)  $default,) {final _that = this;
switch (_that) {
case _CustomizationDiff():
return $default(_that.blocks,_that.changes);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<BlockDiff> blocks,  List<ChangeRow> changes)?  $default,) {final _that = this;
switch (_that) {
case _CustomizationDiff() when $default != null:
return $default(_that.blocks,_that.changes);case _:
  return null;

}
}

}

/// @nodoc


class _CustomizationDiff implements CustomizationDiff {
  const _CustomizationDiff({ List<BlockDiff> blocks = const <BlockDiff>[],  List<ChangeRow> changes = const <ChangeRow>[]}): _blocks = blocks,_changes = changes;
  

 final  List<BlockDiff> _blocks;
@override@JsonKey() List<BlockDiff> get blocks {
  if (_blocks is EqualUnmodifiableListView) return _blocks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_blocks);
}

 final  List<ChangeRow> _changes;
@override@JsonKey() List<ChangeRow> get changes {
  if (_changes is EqualUnmodifiableListView) return _changes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_changes);
}


/// Create a copy of CustomizationDiff
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CustomizationDiffCopyWith<_CustomizationDiff> get copyWith => __$CustomizationDiffCopyWithImpl<_CustomizationDiff>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CustomizationDiff&&const DeepCollectionEquality().equals(other.blocks, _blocks)&&const DeepCollectionEquality().equals(other.changes, _changes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_blocks),const DeepCollectionEquality().hash(_changes));
}

@override
String toString() {
    return 'CustomizationDiff(blocks: $blocks, changes: $changes)';
}


}

/// @nodoc
abstract mixin class _$CustomizationDiffCopyWith<$Res> implements $CustomizationDiffCopyWith<$Res> {
  factory _$CustomizationDiffCopyWith(_CustomizationDiff value, $Res Function(_CustomizationDiff) _then) = __$CustomizationDiffCopyWithImpl;
@override @useResult
$Res call({
 List<BlockDiff> blocks, List<ChangeRow> changes
});




}
/// @nodoc
class __$CustomizationDiffCopyWithImpl<$Res>
    implements _$CustomizationDiffCopyWith<$Res> {
  __$CustomizationDiffCopyWithImpl(this._self, this._then);

  final _CustomizationDiff _self;
  final $Res Function(_CustomizationDiff) _then;

/// Create a copy of CustomizationDiff
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? blocks = null,Object? changes = null,}) {
  return _then(_CustomizationDiff(
blocks: null == blocks ? _self._blocks : blocks // ignore: cast_nullable_to_non_nullable
as List<BlockDiff>,changes: null == changes ? _self._changes : changes // ignore: cast_nullable_to_non_nullable
as List<ChangeRow>,
  ));
}


}

// dart format on
