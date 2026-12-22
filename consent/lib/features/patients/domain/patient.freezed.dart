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

 String get id; String get fullName; String? get nationalIdLast4; String? get fileNo; String? get mobileLast4;/// `mobile_masked`, which only `GET /dc/patients/{id}` returns; null in lists.
 String? get mobileMasked; MobileOwner get mobileOwner; int? get age;/// Null when not recorded.
 PatientSex? get sex; int get consentsCount; DateTime? get createdAt;
/// Create a copy of Patient
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PatientCopyWith<Patient> get copyWith => _$PatientCopyWithImpl<Patient>(this as Patient, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Patient;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Patient&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.fullName, _this.fullName) || other.fullName == _this.fullName)&&(identical(other.nationalIdLast4, _this.nationalIdLast4) || other.nationalIdLast4 == _this.nationalIdLast4)&&(identical(other.fileNo, _this.fileNo) || other.fileNo == _this.fileNo)&&(identical(other.mobileLast4, _this.mobileLast4) || other.mobileLast4 == _this.mobileLast4)&&(identical(other.mobileMasked, _this.mobileMasked) || other.mobileMasked == _this.mobileMasked)&&(identical(other.mobileOwner, _this.mobileOwner) || other.mobileOwner == _this.mobileOwner)&&(identical(other.age, _this.age) || other.age == _this.age)&&(identical(other.sex, _this.sex) || other.sex == _this.sex)&&(identical(other.consentsCount, _this.consentsCount) || other.consentsCount == _this.consentsCount)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as Patient;
  return Object.hash(runtimeType,_this.id,_this.fullName,_this.nationalIdLast4,_this.fileNo,_this.mobileLast4,_this.mobileMasked,_this.mobileOwner,_this.age,_this.sex,_this.consentsCount,_this.createdAt);
}

@override
String toString() {
  final _this = this as Patient;
  return 'Patient(id: ${_this.id}, fullName: ${_this.fullName}, nationalIdLast4: ${_this.nationalIdLast4}, fileNo: ${_this.fileNo}, mobileLast4: ${_this.mobileLast4}, mobileMasked: ${_this.mobileMasked}, mobileOwner: ${_this.mobileOwner}, age: ${_this.age}, sex: ${_this.sex}, consentsCount: ${_this.consentsCount}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $PatientCopyWith<$Res>  {
  factory $PatientCopyWith(Patient value, $Res Function(Patient) _then) = _$PatientCopyWithImpl;
@useResult
$Res call({
 String id, String fullName, String? nationalIdLast4, String? fileNo, String? mobileLast4, String? mobileMasked, MobileOwner mobileOwner, int? age, PatientSex? sex, int consentsCount, DateTime? createdAt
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
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? fullName = null,Object? nationalIdLast4 = freezed,Object? fileNo = freezed,Object? mobileLast4 = freezed,Object? mobileMasked = freezed,Object? mobileOwner = null,Object? age = freezed,Object? sex = freezed,Object? consentsCount = null,Object? createdAt = freezed,}) {
  return _then(Patient(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,nationalIdLast4: freezed == nationalIdLast4 ? _self.nationalIdLast4 : nationalIdLast4 // ignore: cast_nullable_to_non_nullable
as String?,fileNo: freezed == fileNo ? _self.fileNo : fileNo // ignore: cast_nullable_to_non_nullable
as String?,mobileLast4: freezed == mobileLast4 ? _self.mobileLast4 : mobileLast4 // ignore: cast_nullable_to_non_nullable
as String?,mobileMasked: freezed == mobileMasked ? _self.mobileMasked : mobileMasked // ignore: cast_nullable_to_non_nullable
as String?,mobileOwner: null == mobileOwner ? _self.mobileOwner : mobileOwner // ignore: cast_nullable_to_non_nullable
as MobileOwner,age: freezed == age ? _self.age : age // ignore: cast_nullable_to_non_nullable
as int?,sex: freezed == sex ? _self.sex : sex // ignore: cast_nullable_to_non_nullable
as PatientSex?,consentsCount: null == consentsCount ? _self.consentsCount : consentsCount // ignore: cast_nullable_to_non_nullable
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String fullName,  String? nationalIdLast4,  String? fileNo,  String? mobileLast4,  String? mobileMasked,  MobileOwner mobileOwner,  int? age,  PatientSex? sex,  int consentsCount,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Patient() when $default != null:
return $default(_that.id,_that.fullName,_that.nationalIdLast4,_that.fileNo,_that.mobileLast4,_that.mobileMasked,_that.mobileOwner,_that.age,_that.sex,_that.consentsCount,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String fullName,  String? nationalIdLast4,  String? fileNo,  String? mobileLast4,  String? mobileMasked,  MobileOwner mobileOwner,  int? age,  PatientSex? sex,  int consentsCount,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _Patient():
return $default(_that.id,_that.fullName,_that.nationalIdLast4,_that.fileNo,_that.mobileLast4,_that.mobileMasked,_that.mobileOwner,_that.age,_that.sex,_that.consentsCount,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String fullName,  String? nationalIdLast4,  String? fileNo,  String? mobileLast4,  String? mobileMasked,  MobileOwner mobileOwner,  int? age,  PatientSex? sex,  int consentsCount,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _Patient() when $default != null:
return $default(_that.id,_that.fullName,_that.nationalIdLast4,_that.fileNo,_that.mobileLast4,_that.mobileMasked,_that.mobileOwner,_that.age,_that.sex,_that.consentsCount,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _Patient extends Patient {
  const _Patient({required this.id, required this.fullName, this.nationalIdLast4, this.fileNo, this.mobileLast4, this.mobileMasked, this.mobileOwner = MobileOwner.patient, this.age, this.sex, this.consentsCount = 0, this.createdAt}): super._();
  

@override final  String id;
@override final  String fullName;
@override final  String? nationalIdLast4;
@override final  String? fileNo;
@override final  String? mobileLast4;
/// `mobile_masked`, which only `GET /dc/patients/{id}` returns; null in lists.
@override final  String? mobileMasked;
@override@JsonKey() final  MobileOwner mobileOwner;
@override final  int? age;
/// Null when not recorded.
@override final  PatientSex? sex;
@override@JsonKey() final  int consentsCount;
@override final  DateTime? createdAt;

/// Create a copy of Patient
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PatientCopyWith<_Patient> get copyWith => __$PatientCopyWithImpl<_Patient>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Patient&&(identical(other.id, id) || other.id == id)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.nationalIdLast4, nationalIdLast4) || other.nationalIdLast4 == nationalIdLast4)&&(identical(other.fileNo, fileNo) || other.fileNo == fileNo)&&(identical(other.mobileLast4, mobileLast4) || other.mobileLast4 == mobileLast4)&&(identical(other.mobileMasked, mobileMasked) || other.mobileMasked == mobileMasked)&&(identical(other.mobileOwner, mobileOwner) || other.mobileOwner == mobileOwner)&&(identical(other.age, age) || other.age == age)&&(identical(other.sex, sex) || other.sex == sex)&&(identical(other.consentsCount, consentsCount) || other.consentsCount == consentsCount)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,fullName,nationalIdLast4,fileNo,mobileLast4,mobileMasked,mobileOwner,age,sex,consentsCount,createdAt);
}

@override
String toString() {
    return 'Patient(id: $id, fullName: $fullName, nationalIdLast4: $nationalIdLast4, fileNo: $fileNo, mobileLast4: $mobileLast4, mobileMasked: $mobileMasked, mobileOwner: $mobileOwner, age: $age, sex: $sex, consentsCount: $consentsCount, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$PatientCopyWith<$Res> implements $PatientCopyWith<$Res> {
  factory _$PatientCopyWith(_Patient value, $Res Function(_Patient) _then) = __$PatientCopyWithImpl;
@override @useResult
$Res call({
 String id, String fullName, String? nationalIdLast4, String? fileNo, String? mobileLast4, String? mobileMasked, MobileOwner mobileOwner, int? age, PatientSex? sex, int consentsCount, DateTime? createdAt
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
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? fullName = null,Object? nationalIdLast4 = freezed,Object? fileNo = freezed,Object? mobileLast4 = freezed,Object? mobileMasked = freezed,Object? mobileOwner = null,Object? age = freezed,Object? sex = freezed,Object? consentsCount = null,Object? createdAt = freezed,}) {
  return _then(_Patient(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,nationalIdLast4: freezed == nationalIdLast4 ? _self.nationalIdLast4 : nationalIdLast4 // ignore: cast_nullable_to_non_nullable
as String?,fileNo: freezed == fileNo ? _self.fileNo : fileNo // ignore: cast_nullable_to_non_nullable
as String?,mobileLast4: freezed == mobileLast4 ? _self.mobileLast4 : mobileLast4 // ignore: cast_nullable_to_non_nullable
as String?,mobileMasked: freezed == mobileMasked ? _self.mobileMasked : mobileMasked // ignore: cast_nullable_to_non_nullable
as String?,mobileOwner: null == mobileOwner ? _self.mobileOwner : mobileOwner // ignore: cast_nullable_to_non_nullable
as MobileOwner,age: freezed == age ? _self.age : age // ignore: cast_nullable_to_non_nullable
as int?,sex: freezed == sex ? _self.sex : sex // ignore: cast_nullable_to_non_nullable
as PatientSex?,consentsCount: null == consentsCount ? _self.consentsCount : consentsCount // ignore: cast_nullable_to_non_nullable
as int,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$PatientMatch {

 Patient? get nationalIdMatch; Patient? get fileNoMatch; List<Patient> get mobileMatches; List<Patient> get nameMatches;
/// Create a copy of PatientMatch
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PatientMatchCopyWith<PatientMatch> get copyWith => _$PatientMatchCopyWithImpl<PatientMatch>(this as PatientMatch, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PatientMatch;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PatientMatch&&(identical(other.nationalIdMatch, _this.nationalIdMatch) || other.nationalIdMatch == _this.nationalIdMatch)&&(identical(other.fileNoMatch, _this.fileNoMatch) || other.fileNoMatch == _this.fileNoMatch)&&const DeepCollectionEquality().equals(other.mobileMatches, _this.mobileMatches)&&const DeepCollectionEquality().equals(other.nameMatches, _this.nameMatches));
}


@override
int get hashCode {
  final _this = this as PatientMatch;
  return Object.hash(runtimeType,_this.nationalIdMatch,_this.fileNoMatch,const DeepCollectionEquality().hash(_this.mobileMatches),const DeepCollectionEquality().hash(_this.nameMatches));
}

@override
String toString() {
  final _this = this as PatientMatch;
  return 'PatientMatch(nationalIdMatch: ${_this.nationalIdMatch}, fileNoMatch: ${_this.fileNoMatch}, mobileMatches: ${_this.mobileMatches}, nameMatches: ${_this.nameMatches})';
}


}

/// @nodoc
abstract mixin class $PatientMatchCopyWith<$Res>  {
  factory $PatientMatchCopyWith(PatientMatch value, $Res Function(PatientMatch) _then) = _$PatientMatchCopyWithImpl;
@useResult
$Res call({
 Patient? nationalIdMatch, Patient? fileNoMatch, List<Patient> mobileMatches, List<Patient> nameMatches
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
@pragma('vm:prefer-inline') @override $Res call({Object? nationalIdMatch = freezed,Object? fileNoMatch = freezed,Object? mobileMatches = null,Object? nameMatches = null,}) {
  return _then(PatientMatch(
nationalIdMatch: freezed == nationalIdMatch ? _self.nationalIdMatch : nationalIdMatch // ignore: cast_nullable_to_non_nullable
as Patient?,fileNoMatch: freezed == fileNoMatch ? _self.fileNoMatch : fileNoMatch // ignore: cast_nullable_to_non_nullable
as Patient?,mobileMatches: null == mobileMatches ? _self.mobileMatches : mobileMatches // ignore: cast_nullable_to_non_nullable
as List<Patient>,nameMatches: null == nameMatches ? _self.nameMatches : nameMatches // ignore: cast_nullable_to_non_nullable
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Patient? nationalIdMatch,  Patient? fileNoMatch,  List<Patient> mobileMatches,  List<Patient> nameMatches)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PatientMatch() when $default != null:
return $default(_that.nationalIdMatch,_that.fileNoMatch,_that.mobileMatches,_that.nameMatches);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Patient? nationalIdMatch,  Patient? fileNoMatch,  List<Patient> mobileMatches,  List<Patient> nameMatches)  $default,) {final _that = this;
switch (_that) {
case _PatientMatch():
return $default(_that.nationalIdMatch,_that.fileNoMatch,_that.mobileMatches,_that.nameMatches);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Patient? nationalIdMatch,  Patient? fileNoMatch,  List<Patient> mobileMatches,  List<Patient> nameMatches)?  $default,) {final _that = this;
switch (_that) {
case _PatientMatch() when $default != null:
return $default(_that.nationalIdMatch,_that.fileNoMatch,_that.mobileMatches,_that.nameMatches);case _:
  return null;

}
}

}

/// @nodoc


class _PatientMatch extends PatientMatch {
  const _PatientMatch({this.nationalIdMatch, this.fileNoMatch,  List<Patient> mobileMatches = const <Patient>[],  List<Patient> nameMatches = const <Patient>[]}): _mobileMatches = mobileMatches,_nameMatches = nameMatches,super._();
  

@override final  Patient? nationalIdMatch;
@override final  Patient? fileNoMatch;
 final  List<Patient> _mobileMatches;
@override@JsonKey() List<Patient> get mobileMatches {
  if (_mobileMatches is EqualUnmodifiableListView) return _mobileMatches;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mobileMatches);
}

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
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PatientMatch&&(identical(other.nationalIdMatch, nationalIdMatch) || other.nationalIdMatch == nationalIdMatch)&&(identical(other.fileNoMatch, fileNoMatch) || other.fileNoMatch == fileNoMatch)&&const DeepCollectionEquality().equals(other.mobileMatches, _mobileMatches)&&const DeepCollectionEquality().equals(other.nameMatches, _nameMatches));
}


@override
int get hashCode {
    return Object.hash(runtimeType,nationalIdMatch,fileNoMatch,const DeepCollectionEquality().hash(_mobileMatches),const DeepCollectionEquality().hash(_nameMatches));
}

@override
String toString() {
    return 'PatientMatch(nationalIdMatch: $nationalIdMatch, fileNoMatch: $fileNoMatch, mobileMatches: $mobileMatches, nameMatches: $nameMatches)';
}


}

/// @nodoc
abstract mixin class _$PatientMatchCopyWith<$Res> implements $PatientMatchCopyWith<$Res> {
  factory _$PatientMatchCopyWith(_PatientMatch value, $Res Function(_PatientMatch) _then) = __$PatientMatchCopyWithImpl;
@override @useResult
$Res call({
 Patient? nationalIdMatch, Patient? fileNoMatch, List<Patient> mobileMatches, List<Patient> nameMatches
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
@override @pragma('vm:prefer-inline') $Res call({Object? nationalIdMatch = freezed,Object? fileNoMatch = freezed,Object? mobileMatches = null,Object? nameMatches = null,}) {
  return _then(_PatientMatch(
nationalIdMatch: freezed == nationalIdMatch ? _self.nationalIdMatch : nationalIdMatch // ignore: cast_nullable_to_non_nullable
as Patient?,fileNoMatch: freezed == fileNoMatch ? _self.fileNoMatch : fileNoMatch // ignore: cast_nullable_to_non_nullable
as Patient?,mobileMatches: null == mobileMatches ? _self._mobileMatches : mobileMatches // ignore: cast_nullable_to_non_nullable
as List<Patient>,nameMatches: null == nameMatches ? _self._nameMatches : nameMatches // ignore: cast_nullable_to_non_nullable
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

 String get fullName; String? get nationalId; String? get mobile; MobileOwner get mobileOwner; int? get age;/// «الجنس / Sex»: optional, never read from the sheet.
 PatientSex? get sex; String? get fileNo;/// «تم التحقق من وثيقة الهوية»: staff looked at the identity document. Sent on create only; never described as a
/// government identity check.
 bool get idDocumentChecked;
/// Create a copy of NewPatient
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NewPatientCopyWith<NewPatient> get copyWith => _$NewPatientCopyWithImpl<NewPatient>(this as NewPatient, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as NewPatient;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NewPatient&&(identical(other.fullName, _this.fullName) || other.fullName == _this.fullName)&&(identical(other.nationalId, _this.nationalId) || other.nationalId == _this.nationalId)&&(identical(other.mobile, _this.mobile) || other.mobile == _this.mobile)&&(identical(other.mobileOwner, _this.mobileOwner) || other.mobileOwner == _this.mobileOwner)&&(identical(other.age, _this.age) || other.age == _this.age)&&(identical(other.sex, _this.sex) || other.sex == _this.sex)&&(identical(other.fileNo, _this.fileNo) || other.fileNo == _this.fileNo)&&(identical(other.idDocumentChecked, _this.idDocumentChecked) || other.idDocumentChecked == _this.idDocumentChecked));
}


@override
int get hashCode {
  final _this = this as NewPatient;
  return Object.hash(runtimeType,_this.fullName,_this.nationalId,_this.mobile,_this.mobileOwner,_this.age,_this.sex,_this.fileNo,_this.idDocumentChecked);
}

@override
String toString() {
  final _this = this as NewPatient;
  return 'NewPatient(fullName: ${_this.fullName}, nationalId: ${_this.nationalId}, mobile: ${_this.mobile}, mobileOwner: ${_this.mobileOwner}, age: ${_this.age}, sex: ${_this.sex}, fileNo: ${_this.fileNo}, idDocumentChecked: ${_this.idDocumentChecked})';
}


}

/// @nodoc
abstract mixin class $NewPatientCopyWith<$Res>  {
  factory $NewPatientCopyWith(NewPatient value, $Res Function(NewPatient) _then) = _$NewPatientCopyWithImpl;
@useResult
$Res call({
 String fullName, String? nationalId, String? mobile, MobileOwner mobileOwner, int? age, PatientSex? sex, String? fileNo, bool idDocumentChecked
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
@pragma('vm:prefer-inline') @override $Res call({Object? fullName = null,Object? nationalId = freezed,Object? mobile = freezed,Object? mobileOwner = null,Object? age = freezed,Object? sex = freezed,Object? fileNo = freezed,Object? idDocumentChecked = null,}) {
  return _then(NewPatient(
fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,nationalId: freezed == nationalId ? _self.nationalId : nationalId // ignore: cast_nullable_to_non_nullable
as String?,mobile: freezed == mobile ? _self.mobile : mobile // ignore: cast_nullable_to_non_nullable
as String?,mobileOwner: null == mobileOwner ? _self.mobileOwner : mobileOwner // ignore: cast_nullable_to_non_nullable
as MobileOwner,age: freezed == age ? _self.age : age // ignore: cast_nullable_to_non_nullable
as int?,sex: freezed == sex ? _self.sex : sex // ignore: cast_nullable_to_non_nullable
as PatientSex?,fileNo: freezed == fileNo ? _self.fileNo : fileNo // ignore: cast_nullable_to_non_nullable
as String?,idDocumentChecked: null == idDocumentChecked ? _self.idDocumentChecked : idDocumentChecked // ignore: cast_nullable_to_non_nullable
as bool,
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String fullName,  String? nationalId,  String? mobile,  MobileOwner mobileOwner,  int? age,  PatientSex? sex,  String? fileNo,  bool idDocumentChecked)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NewPatient() when $default != null:
return $default(_that.fullName,_that.nationalId,_that.mobile,_that.mobileOwner,_that.age,_that.sex,_that.fileNo,_that.idDocumentChecked);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String fullName,  String? nationalId,  String? mobile,  MobileOwner mobileOwner,  int? age,  PatientSex? sex,  String? fileNo,  bool idDocumentChecked)  $default,) {final _that = this;
switch (_that) {
case _NewPatient():
return $default(_that.fullName,_that.nationalId,_that.mobile,_that.mobileOwner,_that.age,_that.sex,_that.fileNo,_that.idDocumentChecked);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String fullName,  String? nationalId,  String? mobile,  MobileOwner mobileOwner,  int? age,  PatientSex? sex,  String? fileNo,  bool idDocumentChecked)?  $default,) {final _that = this;
switch (_that) {
case _NewPatient() when $default != null:
return $default(_that.fullName,_that.nationalId,_that.mobile,_that.mobileOwner,_that.age,_that.sex,_that.fileNo,_that.idDocumentChecked);case _:
  return null;

}
}

}

/// @nodoc


class _NewPatient extends NewPatient {
  const _NewPatient({required this.fullName, this.nationalId, this.mobile, this.mobileOwner = MobileOwner.patient, this.age, this.sex, this.fileNo, this.idDocumentChecked = false}): super._();
  

@override final  String fullName;
@override final  String? nationalId;
@override final  String? mobile;
@override@JsonKey() final  MobileOwner mobileOwner;
@override final  int? age;
/// «الجنس / Sex»: optional, never read from the sheet.
@override final  PatientSex? sex;
@override final  String? fileNo;
/// «تم التحقق من وثيقة الهوية»: staff looked at the identity document. Sent on create only; never described as a
/// government identity check.
@override@JsonKey() final  bool idDocumentChecked;

/// Create a copy of NewPatient
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NewPatientCopyWith<_NewPatient> get copyWith => __$NewPatientCopyWithImpl<_NewPatient>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NewPatient&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.nationalId, nationalId) || other.nationalId == nationalId)&&(identical(other.mobile, mobile) || other.mobile == mobile)&&(identical(other.mobileOwner, mobileOwner) || other.mobileOwner == mobileOwner)&&(identical(other.age, age) || other.age == age)&&(identical(other.sex, sex) || other.sex == sex)&&(identical(other.fileNo, fileNo) || other.fileNo == fileNo)&&(identical(other.idDocumentChecked, idDocumentChecked) || other.idDocumentChecked == idDocumentChecked));
}


@override
int get hashCode {
    return Object.hash(runtimeType,fullName,nationalId,mobile,mobileOwner,age,sex,fileNo,idDocumentChecked);
}

@override
String toString() {
    return 'NewPatient(fullName: $fullName, nationalId: $nationalId, mobile: $mobile, mobileOwner: $mobileOwner, age: $age, sex: $sex, fileNo: $fileNo, idDocumentChecked: $idDocumentChecked)';
}


}

/// @nodoc
abstract mixin class _$NewPatientCopyWith<$Res> implements $NewPatientCopyWith<$Res> {
  factory _$NewPatientCopyWith(_NewPatient value, $Res Function(_NewPatient) _then) = __$NewPatientCopyWithImpl;
@override @useResult
$Res call({
 String fullName, String? nationalId, String? mobile, MobileOwner mobileOwner, int? age, PatientSex? sex, String? fileNo, bool idDocumentChecked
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
@override @pragma('vm:prefer-inline') $Res call({Object? fullName = null,Object? nationalId = freezed,Object? mobile = freezed,Object? mobileOwner = null,Object? age = freezed,Object? sex = freezed,Object? fileNo = freezed,Object? idDocumentChecked = null,}) {
  return _then(_NewPatient(
fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,nationalId: freezed == nationalId ? _self.nationalId : nationalId // ignore: cast_nullable_to_non_nullable
as String?,mobile: freezed == mobile ? _self.mobile : mobile // ignore: cast_nullable_to_non_nullable
as String?,mobileOwner: null == mobileOwner ? _self.mobileOwner : mobileOwner // ignore: cast_nullable_to_non_nullable
as MobileOwner,age: freezed == age ? _self.age : age // ignore: cast_nullable_to_non_nullable
as int?,sex: freezed == sex ? _self.sex : sex // ignore: cast_nullable_to_non_nullable
as PatientSex?,fileNo: freezed == fileNo ? _self.fileNo : fileNo // ignore: cast_nullable_to_non_nullable
as String?,idDocumentChecked: null == idDocumentChecked ? _self.idDocumentChecked : idDocumentChecked // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
