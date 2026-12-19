// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'patient.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Patient {

 String get id; String get fullName; String? get nationalIdLast4; String? get fileNo; int get consentsCount; DateTime? get createdAt;
/// Create a copy of Patient
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PatientCopyWith<Patient> get copyWith => _$PatientCopyWithImpl<Patient>(this as Patient, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Patient;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Patient&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.fullName, _this.fullName) || other.fullName == _this.fullName)&&(identical(other.nationalIdLast4, _this.nationalIdLast4) || other.nationalIdLast4 == _this.nationalIdLast4)&&(identical(other.fileNo, _this.fileNo) || other.fileNo == _this.fileNo)&&(identical(other.consentsCount, _this.consentsCount) || other.consentsCount == _this.consentsCount)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as Patient;
  return Object.hash(runtimeType,_this.id,_this.fullName,_this.nationalIdLast4,_this.fileNo,_this.consentsCount,_this.createdAt);
}

@override
String toString() {
  final _this = this as Patient;
  return 'Patient(id: ${_this.id}, fullName: ${_this.fullName}, nationalIdLast4: ${_this.nationalIdLast4}, fileNo: ${_this.fileNo}, consentsCount: ${_this.consentsCount}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $PatientCopyWith<$Res>  {
  factory $PatientCopyWith(Patient value, $Res Function(Patient) _then) = _$PatientCopyWithImpl;
@useResult
$Res call({
 String id, String fullName, String? nationalIdLast4, String? fileNo, int consentsCount, DateTime? createdAt
});




}
/// @nodoc
class _$PatientCopyWithImpl<$Res>
    implements $PatientCopyWith<$Res> {
  _$PatientCopyWithImpl(this._self, this._then);

  final Patient _self;
  final $Res Function(Patient) _then;

/// Create a copy of Patient
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? fullName = null,Object? nationalIdLast4 = freezed,Object? fileNo = freezed,Object? consentsCount = null,Object? createdAt = freezed,}) {
  return _then(Patient(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,nationalIdLast4: freezed == nationalIdLast4 ? _self.nationalIdLast4 : nationalIdLast4 // ignore: cast_nullable_to_non_nullable
as String?,fileNo: freezed == fileNo ? _self.fileNo : fileNo // ignore: cast_nullable_to_non_nullable
as String?,consentsCount: null == consentsCount ? _self.consentsCount : consentsCount // ignore: cast_nullable_to_non_nullable
as int,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [Patient].
extension PatientPatterns on Patient {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Patient value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Patient() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Patient value)  $default,){
final _that = this;
switch (_that) {
case _Patient():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Patient value)?  $default,){
final _that = this;
switch (_that) {
case _Patient() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String fullName,  String? nationalIdLast4,  String? fileNo,  int consentsCount,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Patient() when $default != null:
return $default(_that.id,_that.fullName,_that.nationalIdLast4,_that.fileNo,_that.consentsCount,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String fullName,  String? nationalIdLast4,  String? fileNo,  int consentsCount,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _Patient():
return $default(_that.id,_that.fullName,_that.nationalIdLast4,_that.fileNo,_that.consentsCount,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String fullName,  String? nationalIdLast4,  String? fileNo,  int consentsCount,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _Patient() when $default != null:
return $default(_that.id,_that.fullName,_that.nationalIdLast4,_that.fileNo,_that.consentsCount,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _Patient extends Patient {
  const _Patient({required this.id, required this.fullName, this.nationalIdLast4, this.fileNo, this.consentsCount = 0, this.createdAt}): super._();
  

@override final  String id;
@override final  String fullName;
@override final  String? nationalIdLast4;
@override final  String? fileNo;
@override@JsonKey() final  int consentsCount;
@override final  DateTime? createdAt;

/// Create a copy of Patient
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PatientCopyWith<_Patient> get copyWith => __$PatientCopyWithImpl<_Patient>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Patient&&(identical(other.id, id) || other.id == id)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.nationalIdLast4, nationalIdLast4) || other.nationalIdLast4 == nationalIdLast4)&&(identical(other.fileNo, fileNo) || other.fileNo == fileNo)&&(identical(other.consentsCount, consentsCount) || other.consentsCount == consentsCount)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,fullName,nationalIdLast4,fileNo,consentsCount,createdAt);
}

@override
String toString() {
    return 'Patient(id: $id, fullName: $fullName, nationalIdLast4: $nationalIdLast4, fileNo: $fileNo, consentsCount: $consentsCount, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$PatientCopyWith<$Res> implements $PatientCopyWith<$Res> {
  factory _$PatientCopyWith(_Patient value, $Res Function(_Patient) _then) = __$PatientCopyWithImpl;
@override @useResult
$Res call({
 String id, String fullName, String? nationalIdLast4, String? fileNo, int consentsCount, DateTime? createdAt
});




}
/// @nodoc
class __$PatientCopyWithImpl<$Res>
    implements _$PatientCopyWith<$Res> {
  __$PatientCopyWithImpl(this._self, this._then);

  final _Patient _self;
  final $Res Function(_Patient) _then;

/// Create a copy of Patient
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? fullName = null,Object? nationalIdLast4 = freezed,Object? fileNo = freezed,Object? consentsCount = null,Object? createdAt = freezed,}) {
  return _then(_Patient(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,nationalIdLast4: freezed == nationalIdLast4 ? _self.nationalIdLast4 : nationalIdLast4 // ignore: cast_nullable_to_non_nullable
as String?,fileNo: freezed == fileNo ? _self.fileNo : fileNo // ignore: cast_nullable_to_non_nullable
as String?,consentsCount: null == consentsCount ? _self.consentsCount : consentsCount // ignore: cast_nullable_to_non_nullable
as int,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$PatientMatch {

 Patient? get nationalIdMatch; Patient? get fileNoMatch; List<Patient> get nameMatches;
/// Create a copy of PatientMatch
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PatientMatchCopyWith<PatientMatch> get copyWith => _$PatientMatchCopyWithImpl<PatientMatch>(this as PatientMatch, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PatientMatch;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PatientMatch&&(identical(other.nationalIdMatch, _this.nationalIdMatch) || other.nationalIdMatch == _this.nationalIdMatch)&&(identical(other.fileNoMatch, _this.fileNoMatch) || other.fileNoMatch == _this.fileNoMatch)&&const DeepCollectionEquality().equals(other.nameMatches, _this.nameMatches));
}


@override
int get hashCode {
  final _this = this as PatientMatch;
  return Object.hash(runtimeType,_this.nationalIdMatch,_this.fileNoMatch,const DeepCollectionEquality().hash(_this.nameMatches));
}

@override
String toString() {
  final _this = this as PatientMatch;
  return 'PatientMatch(nationalIdMatch: ${_this.nationalIdMatch}, fileNoMatch: ${_this.fileNoMatch}, nameMatches: ${_this.nameMatches})';
}


}

/// @nodoc
abstract mixin class $PatientMatchCopyWith<$Res>  {
  factory $PatientMatchCopyWith(PatientMatch value, $Res Function(PatientMatch) _then) = _$PatientMatchCopyWithImpl;
@useResult
$Res call({
 Patient? nationalIdMatch, Patient? fileNoMatch, List<Patient> nameMatches
});


$PatientCopyWith<$Res>? get nationalIdMatch;$PatientCopyWith<$Res>? get fileNoMatch;

}
/// @nodoc
class _$PatientMatchCopyWithImpl<$Res>
    implements $PatientMatchCopyWith<$Res> {
  _$PatientMatchCopyWithImpl(this._self, this._then);

  final PatientMatch _self;
  final $Res Function(PatientMatch) _then;

/// Create a copy of PatientMatch
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? nationalIdMatch = freezed,Object? fileNoMatch = freezed,Object? nameMatches = null,}) {
  return _then(PatientMatch(
nationalIdMatch: freezed == nationalIdMatch ? _self.nationalIdMatch : nationalIdMatch // ignore: cast_nullable_to_non_nullable
as Patient?,fileNoMatch: freezed == fileNoMatch ? _self.fileNoMatch : fileNoMatch // ignore: cast_nullable_to_non_nullable
as Patient?,nameMatches: null == nameMatches ? _self.nameMatches : nameMatches // ignore: cast_nullable_to_non_nullable
as List<Patient>,
  ));
}
/// Create a copy of PatientMatch
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PatientCopyWith<$Res>? get nationalIdMatch {
    if (_self.nationalIdMatch == null) {
    return null;
  }

  return $PatientCopyWith<$Res>(_self.nationalIdMatch!, (value) {
    return _then(_self.copyWith(nationalIdMatch: value));
  });
}/// Create a copy of PatientMatch
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PatientCopyWith<$Res>? get fileNoMatch {
    if (_self.fileNoMatch == null) {
    return null;
  }

  return $PatientCopyWith<$Res>(_self.fileNoMatch!, (value) {
    return _then(_self.copyWith(fileNoMatch: value));
  });
}
}


/// Adds pattern-matching-related methods to [PatientMatch].
extension PatientMatchPatterns on PatientMatch {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PatientMatch value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PatientMatch() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PatientMatch value)  $default,){
final _that = this;
switch (_that) {
case _PatientMatch():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PatientMatch value)?  $default,){
final _that = this;
switch (_that) {
case _PatientMatch() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Patient? nationalIdMatch,  Patient? fileNoMatch,  List<Patient> nameMatches)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PatientMatch() when $default != null:
return $default(_that.nationalIdMatch,_that.fileNoMatch,_that.nameMatches);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Patient? nationalIdMatch,  Patient? fileNoMatch,  List<Patient> nameMatches)  $default,) {final _that = this;
switch (_that) {
case _PatientMatch():
return $default(_that.nationalIdMatch,_that.fileNoMatch,_that.nameMatches);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Patient? nationalIdMatch,  Patient? fileNoMatch,  List<Patient> nameMatches)?  $default,) {final _that = this;
switch (_that) {
case _PatientMatch() when $default != null:
return $default(_that.nationalIdMatch,_that.fileNoMatch,_that.nameMatches);case _:
  return null;

}
}

}

/// @nodoc


class _PatientMatch extends PatientMatch {
  const _PatientMatch({this.nationalIdMatch, this.fileNoMatch,  List<Patient> nameMatches = const <Patient>[]}): _nameMatches = nameMatches,super._();
  

@override final  Patient? nationalIdMatch;
@override final  Patient? fileNoMatch;
 final  List<Patient> _nameMatches;
@override@JsonKey() List<Patient> get nameMatches {
  if (_nameMatches is EqualUnmodifiableListView) return _nameMatches;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_nameMatches);
}


/// Create a copy of PatientMatch
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PatientMatchCopyWith<_PatientMatch> get copyWith => __$PatientMatchCopyWithImpl<_PatientMatch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PatientMatch&&(identical(other.nationalIdMatch, nationalIdMatch) || other.nationalIdMatch == nationalIdMatch)&&(identical(other.fileNoMatch, fileNoMatch) || other.fileNoMatch == fileNoMatch)&&const DeepCollectionEquality().equals(other.nameMatches, _nameMatches));
}


@override
int get hashCode {
    return Object.hash(runtimeType,nationalIdMatch,fileNoMatch,const DeepCollectionEquality().hash(_nameMatches));
}

@override
String toString() {
    return 'PatientMatch(nationalIdMatch: $nationalIdMatch, fileNoMatch: $fileNoMatch, nameMatches: $nameMatches)';
}


}

/// @nodoc
abstract mixin class _$PatientMatchCopyWith<$Res> implements $PatientMatchCopyWith<$Res> {
  factory _$PatientMatchCopyWith(_PatientMatch value, $Res Function(_PatientMatch) _then) = __$PatientMatchCopyWithImpl;
@override @useResult
$Res call({
 Patient? nationalIdMatch, Patient? fileNoMatch, List<Patient> nameMatches
});


@override $PatientCopyWith<$Res>? get nationalIdMatch;@override $PatientCopyWith<$Res>? get fileNoMatch;

}
/// @nodoc
class __$PatientMatchCopyWithImpl<$Res>
    implements _$PatientMatchCopyWith<$Res> {
  __$PatientMatchCopyWithImpl(this._self, this._then);

  final _PatientMatch _self;
  final $Res Function(_PatientMatch) _then;

/// Create a copy of PatientMatch
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? nationalIdMatch = freezed,Object? fileNoMatch = freezed,Object? nameMatches = null,}) {
  return _then(_PatientMatch(
nationalIdMatch: freezed == nationalIdMatch ? _self.nationalIdMatch : nationalIdMatch // ignore: cast_nullable_to_non_nullable
as Patient?,fileNoMatch: freezed == fileNoMatch ? _self.fileNoMatch : fileNoMatch // ignore: cast_nullable_to_non_nullable
as Patient?,nameMatches: null == nameMatches ? _self._nameMatches : nameMatches // ignore: cast_nullable_to_non_nullable
as List<Patient>,
  ));
}

/// Create a copy of PatientMatch
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PatientCopyWith<$Res>? get nationalIdMatch {
    if (_self.nationalIdMatch == null) {
    return null;
  }

  return $PatientCopyWith<$Res>(_self.nationalIdMatch!, (value) {
    return _then(_self.copyWith(nationalIdMatch: value));
  });
}/// Create a copy of PatientMatch
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PatientCopyWith<$Res>? get fileNoMatch {
    if (_self.fileNoMatch == null) {
    return null;
  }

  return $PatientCopyWith<$Res>(_self.fileNoMatch!, (value) {
    return _then(_self.copyWith(fileNoMatch: value));
  });
}
}

/// @nodoc
mixin _$NewPatient {

 String get fullName; String? get nationalId; String? get fileNo;
/// Create a copy of NewPatient
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NewPatientCopyWith<NewPatient> get copyWith => _$NewPatientCopyWithImpl<NewPatient>(this as NewPatient, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as NewPatient;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NewPatient&&(identical(other.fullName, _this.fullName) || other.fullName == _this.fullName)&&(identical(other.nationalId, _this.nationalId) || other.nationalId == _this.nationalId)&&(identical(other.fileNo, _this.fileNo) || other.fileNo == _this.fileNo));
}


@override
int get hashCode {
  final _this = this as NewPatient;
  return Object.hash(runtimeType,_this.fullName,_this.nationalId,_this.fileNo);
}

@override
String toString() {
  final _this = this as NewPatient;
  return 'NewPatient(fullName: ${_this.fullName}, nationalId: ${_this.nationalId}, fileNo: ${_this.fileNo})';
}


}

/// @nodoc
abstract mixin class $NewPatientCopyWith<$Res>  {
  factory $NewPatientCopyWith(NewPatient value, $Res Function(NewPatient) _then) = _$NewPatientCopyWithImpl;
@useResult
$Res call({
 String fullName, String? nationalId, String? fileNo
});




}
/// @nodoc
class _$NewPatientCopyWithImpl<$Res>
    implements $NewPatientCopyWith<$Res> {
  _$NewPatientCopyWithImpl(this._self, this._then);

  final NewPatient _self;
  final $Res Function(NewPatient) _then;

/// Create a copy of NewPatient
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? fullName = null,Object? nationalId = freezed,Object? fileNo = freezed,}) {
  return _then(NewPatient(
fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,nationalId: freezed == nationalId ? _self.nationalId : nationalId // ignore: cast_nullable_to_non_nullable
as String?,fileNo: freezed == fileNo ? _self.fileNo : fileNo // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [NewPatient].
extension NewPatientPatterns on NewPatient {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NewPatient value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NewPatient() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NewPatient value)  $default,){
final _that = this;
switch (_that) {
case _NewPatient():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NewPatient value)?  $default,){
final _that = this;
switch (_that) {
case _NewPatient() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String fullName,  String? nationalId,  String? fileNo)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NewPatient() when $default != null:
return $default(_that.fullName,_that.nationalId,_that.fileNo);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String fullName,  String? nationalId,  String? fileNo)  $default,) {final _that = this;
switch (_that) {
case _NewPatient():
return $default(_that.fullName,_that.nationalId,_that.fileNo);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String fullName,  String? nationalId,  String? fileNo)?  $default,) {final _that = this;
switch (_that) {
case _NewPatient() when $default != null:
return $default(_that.fullName,_that.nationalId,_that.fileNo);case _:
  return null;

}
}

}

/// @nodoc


class _NewPatient implements NewPatient {
  const _NewPatient({required this.fullName, this.nationalId, this.fileNo});
  

@override final  String fullName;
@override final  String? nationalId;
@override final  String? fileNo;

/// Create a copy of NewPatient
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NewPatientCopyWith<_NewPatient> get copyWith => __$NewPatientCopyWithImpl<_NewPatient>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NewPatient&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.nationalId, nationalId) || other.nationalId == nationalId)&&(identical(other.fileNo, fileNo) || other.fileNo == fileNo));
}


@override
int get hashCode {
    return Object.hash(runtimeType,fullName,nationalId,fileNo);
}

@override
String toString() {
    return 'NewPatient(fullName: $fullName, nationalId: $nationalId, fileNo: $fileNo)';
}


}

/// @nodoc
abstract mixin class _$NewPatientCopyWith<$Res> implements $NewPatientCopyWith<$Res> {
  factory _$NewPatientCopyWith(_NewPatient value, $Res Function(_NewPatient) _then) = __$NewPatientCopyWithImpl;
@override @useResult
$Res call({
 String fullName, String? nationalId, String? fileNo
});




}
/// @nodoc
class __$NewPatientCopyWithImpl<$Res>
    implements _$NewPatientCopyWith<$Res> {
  __$NewPatientCopyWithImpl(this._self, this._then);

  final _NewPatient _self;
  final $Res Function(_NewPatient) _then;

/// Create a copy of NewPatient
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? fullName = null,Object? nationalId = freezed,Object? fileNo = freezed,}) {
  return _then(_NewPatient(
fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,nationalId: freezed == nationalId ? _self.nationalId : nationalId // ignore: cast_nullable_to_non_nullable
as String?,fileNo: freezed == fileNo ? _self.fileNo : fileNo // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
