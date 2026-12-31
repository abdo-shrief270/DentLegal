// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'library_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Specialty {

 String get id; String get code; String get nameAr; String get nameEn; int get ordinal;
/// Create a copy of Specialty
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SpecialtyCopyWith<Specialty> get copyWith => _$SpecialtyCopyWithImpl<Specialty>(this as Specialty, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Specialty;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Specialty&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.code, _this.code) || other.code == _this.code)&&(identical(other.nameAr, _this.nameAr) || other.nameAr == _this.nameAr)&&(identical(other.nameEn, _this.nameEn) || other.nameEn == _this.nameEn)&&(identical(other.ordinal, _this.ordinal) || other.ordinal == _this.ordinal));
}


@override
int get hashCode {
  final _this = this as Specialty;
  return Object.hash(runtimeType,_this.id,_this.code,_this.nameAr,_this.nameEn,_this.ordinal);
}

@override
String toString() {
  final _this = this as Specialty;
  return 'Specialty(id: ${_this.id}, code: ${_this.code}, nameAr: ${_this.nameAr}, nameEn: ${_this.nameEn}, ordinal: ${_this.ordinal})';
}


}

/// @nodoc
abstract mixin class $SpecialtyCopyWith<$Res>  {
  factory $SpecialtyCopyWith(Specialty value, $Res Function(Specialty) _then) = _$SpecialtyCopyWithImpl;
@useResult
$Res call({
 String id, String code, String nameAr, String nameEn, int ordinal
});




}
/// @nodoc
class _$SpecialtyCopyWithImpl<$Res>
    implements $SpecialtyCopyWith<$Res> {
  _$SpecialtyCopyWithImpl(this._self, this._then);

  final Specialty _self;
  final $Res Function(Specialty) _then;

/// Create a copy of Specialty
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? code = null,Object? nameAr = null,Object? nameEn = null,Object? ordinal = null,}) {
  return _then(Specialty(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: null == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String,ordinal: null == ordinal ? _self.ordinal : ordinal // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [Specialty].
extension SpecialtyPatterns on Specialty {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Specialty value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Specialty() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Specialty value)  $default,){
final _that = this;
switch (_that) {
case _Specialty():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Specialty value)?  $default,){
final _that = this;
switch (_that) {
case _Specialty() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String code,  String nameAr,  String nameEn,  int ordinal)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Specialty() when $default != null:
return $default(_that.id,_that.code,_that.nameAr,_that.nameEn,_that.ordinal);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String code,  String nameAr,  String nameEn,  int ordinal)  $default,) {final _that = this;
switch (_that) {
case _Specialty():
return $default(_that.id,_that.code,_that.nameAr,_that.nameEn,_that.ordinal);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String code,  String nameAr,  String nameEn,  int ordinal)?  $default,) {final _that = this;
switch (_that) {
case _Specialty() when $default != null:
return $default(_that.id,_that.code,_that.nameAr,_that.nameEn,_that.ordinal);case _:
  return null;

}
}

}

/// @nodoc


class _Specialty extends Specialty {
  const _Specialty({required this.id, required this.code, required this.nameAr, required this.nameEn, this.ordinal = 0}): super._();
  

@override final  String id;
@override final  String code;
@override final  String nameAr;
@override final  String nameEn;
@override@JsonKey() final  int ordinal;

/// Create a copy of Specialty
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SpecialtyCopyWith<_Specialty> get copyWith => __$SpecialtyCopyWithImpl<_Specialty>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Specialty&&(identical(other.id, id) || other.id == id)&&(identical(other.code, code) || other.code == code)&&(identical(other.nameAr, nameAr) || other.nameAr == nameAr)&&(identical(other.nameEn, nameEn) || other.nameEn == nameEn)&&(identical(other.ordinal, ordinal) || other.ordinal == ordinal));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,code,nameAr,nameEn,ordinal);
}

@override
String toString() {
    return 'Specialty(id: $id, code: $code, nameAr: $nameAr, nameEn: $nameEn, ordinal: $ordinal)';
}


}

/// @nodoc
abstract mixin class _$SpecialtyCopyWith<$Res> implements $SpecialtyCopyWith<$Res> {
  factory _$SpecialtyCopyWith(_Specialty value, $Res Function(_Specialty) _then) = __$SpecialtyCopyWithImpl;
@override @useResult
$Res call({
 String id, String code, String nameAr, String nameEn, int ordinal
});




}
/// @nodoc
class __$SpecialtyCopyWithImpl<$Res>
    implements _$SpecialtyCopyWith<$Res> {
  __$SpecialtyCopyWithImpl(this._self, this._then);

  final _Specialty _self;
  final $Res Function(_Specialty) _then;

/// Create a copy of Specialty
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? code = null,Object? nameAr = null,Object? nameEn = null,Object? ordinal = null,}) {
  return _then(_Specialty(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: null == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String,ordinal: null == ordinal ? _self.ordinal : ordinal // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$Procedure {

 String get id; String get specialtyId; String get code; String get nameAr; String get nameEn; bool get localAnaesthesiaDefault; bool get radiographyDefault; String? get templateId;/// The form fields of the version the procedure's template opens with (`fields` of `GET /dc/procedures`).
 List<TemplateField> get fields;
/// Create a copy of Procedure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProcedureCopyWith<Procedure> get copyWith => _$ProcedureCopyWithImpl<Procedure>(this as Procedure, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Procedure;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Procedure&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.specialtyId, _this.specialtyId) || other.specialtyId == _this.specialtyId)&&(identical(other.code, _this.code) || other.code == _this.code)&&(identical(other.nameAr, _this.nameAr) || other.nameAr == _this.nameAr)&&(identical(other.nameEn, _this.nameEn) || other.nameEn == _this.nameEn)&&(identical(other.localAnaesthesiaDefault, _this.localAnaesthesiaDefault) || other.localAnaesthesiaDefault == _this.localAnaesthesiaDefault)&&(identical(other.radiographyDefault, _this.radiographyDefault) || other.radiographyDefault == _this.radiographyDefault)&&(identical(other.templateId, _this.templateId) || other.templateId == _this.templateId)&&const DeepCollectionEquality().equals(other.fields, _this.fields));
}


@override
int get hashCode {
  final _this = this as Procedure;
  return Object.hash(runtimeType,_this.id,_this.specialtyId,_this.code,_this.nameAr,_this.nameEn,_this.localAnaesthesiaDefault,_this.radiographyDefault,_this.templateId,const DeepCollectionEquality().hash(_this.fields));
}

@override
String toString() {
  final _this = this as Procedure;
  return 'Procedure(id: ${_this.id}, specialtyId: ${_this.specialtyId}, code: ${_this.code}, nameAr: ${_this.nameAr}, nameEn: ${_this.nameEn}, localAnaesthesiaDefault: ${_this.localAnaesthesiaDefault}, radiographyDefault: ${_this.radiographyDefault}, templateId: ${_this.templateId}, fields: ${_this.fields})';
}


}

/// @nodoc
abstract mixin class $ProcedureCopyWith<$Res>  {
  factory $ProcedureCopyWith(Procedure value, $Res Function(Procedure) _then) = _$ProcedureCopyWithImpl;
@useResult
$Res call({
 String id, String specialtyId, String code, String nameAr, String nameEn, bool localAnaesthesiaDefault, bool radiographyDefault, String? templateId, List<TemplateField> fields
});




}
/// @nodoc
class _$ProcedureCopyWithImpl<$Res>
    implements $ProcedureCopyWith<$Res> {
  _$ProcedureCopyWithImpl(this._self, this._then);

  final Procedure _self;
  final $Res Function(Procedure) _then;

/// Create a copy of Procedure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? specialtyId = null,Object? code = null,Object? nameAr = null,Object? nameEn = null,Object? localAnaesthesiaDefault = null,Object? radiographyDefault = null,Object? templateId = freezed,Object? fields = null,}) {
  return _then(Procedure(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,specialtyId: null == specialtyId ? _self.specialtyId : specialtyId // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: null == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String,localAnaesthesiaDefault: null == localAnaesthesiaDefault ? _self.localAnaesthesiaDefault : localAnaesthesiaDefault // ignore: cast_nullable_to_non_nullable
as bool,radiographyDefault: null == radiographyDefault ? _self.radiographyDefault : radiographyDefault // ignore: cast_nullable_to_non_nullable
as bool,templateId: freezed == templateId ? _self.templateId : templateId // ignore: cast_nullable_to_non_nullable
as String?,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as List<TemplateField>,
  ));
}

}


/// Adds pattern-matching-related methods to [Procedure].
extension ProcedurePatterns on Procedure {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Procedure value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Procedure() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Procedure value)  $default,){
final _that = this;
switch (_that) {
case _Procedure():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Procedure value)?  $default,){
final _that = this;
switch (_that) {
case _Procedure() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String specialtyId,  String code,  String nameAr,  String nameEn,  bool localAnaesthesiaDefault,  bool radiographyDefault,  String? templateId,  List<TemplateField> fields)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Procedure() when $default != null:
return $default(_that.id,_that.specialtyId,_that.code,_that.nameAr,_that.nameEn,_that.localAnaesthesiaDefault,_that.radiographyDefault,_that.templateId,_that.fields);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String specialtyId,  String code,  String nameAr,  String nameEn,  bool localAnaesthesiaDefault,  bool radiographyDefault,  String? templateId,  List<TemplateField> fields)  $default,) {final _that = this;
switch (_that) {
case _Procedure():
return $default(_that.id,_that.specialtyId,_that.code,_that.nameAr,_that.nameEn,_that.localAnaesthesiaDefault,_that.radiographyDefault,_that.templateId,_that.fields);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String specialtyId,  String code,  String nameAr,  String nameEn,  bool localAnaesthesiaDefault,  bool radiographyDefault,  String? templateId,  List<TemplateField> fields)?  $default,) {final _that = this;
switch (_that) {
case _Procedure() when $default != null:
return $default(_that.id,_that.specialtyId,_that.code,_that.nameAr,_that.nameEn,_that.localAnaesthesiaDefault,_that.radiographyDefault,_that.templateId,_that.fields);case _:
  return null;

}
}

}

/// @nodoc


class _Procedure extends Procedure {
  const _Procedure({required this.id, required this.specialtyId, required this.code, required this.nameAr, required this.nameEn, this.localAnaesthesiaDefault = false, this.radiographyDefault = false, this.templateId,  List<TemplateField> fields = const <TemplateField>[]}): _fields = fields,super._();
  

@override final  String id;
@override final  String specialtyId;
@override final  String code;
@override final  String nameAr;
@override final  String nameEn;
@override@JsonKey() final  bool localAnaesthesiaDefault;
@override@JsonKey() final  bool radiographyDefault;
@override final  String? templateId;
/// The form fields of the version the procedure's template opens with (`fields` of `GET /dc/procedures`).
 final  List<TemplateField> _fields;
/// The form fields of the version the procedure's template opens with (`fields` of `GET /dc/procedures`).
@override@JsonKey() List<TemplateField> get fields {
  if (_fields is EqualUnmodifiableListView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_fields);
}


/// Create a copy of Procedure
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProcedureCopyWith<_Procedure> get copyWith => __$ProcedureCopyWithImpl<_Procedure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Procedure&&(identical(other.id, id) || other.id == id)&&(identical(other.specialtyId, specialtyId) || other.specialtyId == specialtyId)&&(identical(other.code, code) || other.code == code)&&(identical(other.nameAr, nameAr) || other.nameAr == nameAr)&&(identical(other.nameEn, nameEn) || other.nameEn == nameEn)&&(identical(other.localAnaesthesiaDefault, localAnaesthesiaDefault) || other.localAnaesthesiaDefault == localAnaesthesiaDefault)&&(identical(other.radiographyDefault, radiographyDefault) || other.radiographyDefault == radiographyDefault)&&(identical(other.templateId, templateId) || other.templateId == templateId)&&const DeepCollectionEquality().equals(other.fields, _fields));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,specialtyId,code,nameAr,nameEn,localAnaesthesiaDefault,radiographyDefault,templateId,const DeepCollectionEquality().hash(_fields));
}

@override
String toString() {
    return 'Procedure(id: $id, specialtyId: $specialtyId, code: $code, nameAr: $nameAr, nameEn: $nameEn, localAnaesthesiaDefault: $localAnaesthesiaDefault, radiographyDefault: $radiographyDefault, templateId: $templateId, fields: $fields)';
}


}

/// @nodoc
abstract mixin class _$ProcedureCopyWith<$Res> implements $ProcedureCopyWith<$Res> {
  factory _$ProcedureCopyWith(_Procedure value, $Res Function(_Procedure) _then) = __$ProcedureCopyWithImpl;
@override @useResult
$Res call({
 String id, String specialtyId, String code, String nameAr, String nameEn, bool localAnaesthesiaDefault, bool radiographyDefault, String? templateId, List<TemplateField> fields
});




}
/// @nodoc
class __$ProcedureCopyWithImpl<$Res>
    implements _$ProcedureCopyWith<$Res> {
  __$ProcedureCopyWithImpl(this._self, this._then);

  final _Procedure _self;
  final $Res Function(_Procedure) _then;

/// Create a copy of Procedure
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? specialtyId = null,Object? code = null,Object? nameAr = null,Object? nameEn = null,Object? localAnaesthesiaDefault = null,Object? radiographyDefault = null,Object? templateId = freezed,Object? fields = null,}) {
  return _then(_Procedure(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,specialtyId: null == specialtyId ? _self.specialtyId : specialtyId // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: null == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String,localAnaesthesiaDefault: null == localAnaesthesiaDefault ? _self.localAnaesthesiaDefault : localAnaesthesiaDefault // ignore: cast_nullable_to_non_nullable
as bool,radiographyDefault: null == radiographyDefault ? _self.radiographyDefault : radiographyDefault // ignore: cast_nullable_to_non_nullable
as bool,templateId: freezed == templateId ? _self.templateId : templateId // ignore: cast_nullable_to_non_nullable
as String?,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as List<TemplateField>,
  ));
}


}

/// @nodoc
mixin _$FieldOption {

 String get key; String get labelAr; String get labelEn;
/// Create a copy of FieldOption
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FieldOptionCopyWith<FieldOption> get copyWith => _$FieldOptionCopyWithImpl<FieldOption>(this as FieldOption, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as FieldOption;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FieldOption&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.labelAr, _this.labelAr) || other.labelAr == _this.labelAr)&&(identical(other.labelEn, _this.labelEn) || other.labelEn == _this.labelEn));
}


@override
int get hashCode {
  final _this = this as FieldOption;
  return Object.hash(runtimeType,_this.key,_this.labelAr,_this.labelEn);
}

@override
String toString() {
  final _this = this as FieldOption;
  return 'FieldOption(key: ${_this.key}, labelAr: ${_this.labelAr}, labelEn: ${_this.labelEn})';
}


}

/// @nodoc
abstract mixin class $FieldOptionCopyWith<$Res>  {
  factory $FieldOptionCopyWith(FieldOption value, $Res Function(FieldOption) _then) = _$FieldOptionCopyWithImpl;
@useResult
$Res call({
 String key, String labelAr, String labelEn
});




}
/// @nodoc
class _$FieldOptionCopyWithImpl<$Res>
    implements $FieldOptionCopyWith<$Res> {
  _$FieldOptionCopyWithImpl(this._self, this._then);

  final FieldOption _self;
  final $Res Function(FieldOption) _then;

/// Create a copy of FieldOption
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? labelAr = null,Object? labelEn = null,}) {
  return _then(FieldOption(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,labelAr: null == labelAr ? _self.labelAr : labelAr // ignore: cast_nullable_to_non_nullable
as String,labelEn: null == labelEn ? _self.labelEn : labelEn // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [FieldOption].
extension FieldOptionPatterns on FieldOption {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FieldOption value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FieldOption() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FieldOption value)  $default,){
final _that = this;
switch (_that) {
case _FieldOption():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FieldOption value)?  $default,){
final _that = this;
switch (_that) {
case _FieldOption() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key,  String labelAr,  String labelEn)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FieldOption() when $default != null:
return $default(_that.key,_that.labelAr,_that.labelEn);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key,  String labelAr,  String labelEn)  $default,) {final _that = this;
switch (_that) {
case _FieldOption():
return $default(_that.key,_that.labelAr,_that.labelEn);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key,  String labelAr,  String labelEn)?  $default,) {final _that = this;
switch (_that) {
case _FieldOption() when $default != null:
return $default(_that.key,_that.labelAr,_that.labelEn);case _:
  return null;

}
}

}

/// @nodoc


class _FieldOption extends FieldOption {
  const _FieldOption({required this.key, required this.labelAr, required this.labelEn}): super._();
  

@override final  String key;
@override final  String labelAr;
@override final  String labelEn;

/// Create a copy of FieldOption
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FieldOptionCopyWith<_FieldOption> get copyWith => __$FieldOptionCopyWithImpl<_FieldOption>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FieldOption&&(identical(other.key, key) || other.key == key)&&(identical(other.labelAr, labelAr) || other.labelAr == labelAr)&&(identical(other.labelEn, labelEn) || other.labelEn == labelEn));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,labelAr,labelEn);
}

@override
String toString() {
    return 'FieldOption(key: $key, labelAr: $labelAr, labelEn: $labelEn)';
}


}

/// @nodoc
abstract mixin class _$FieldOptionCopyWith<$Res> implements $FieldOptionCopyWith<$Res> {
  factory _$FieldOptionCopyWith(_FieldOption value, $Res Function(_FieldOption) _then) = __$FieldOptionCopyWithImpl;
@override @useResult
$Res call({
 String key, String labelAr, String labelEn
});




}
/// @nodoc
class __$FieldOptionCopyWithImpl<$Res>
    implements _$FieldOptionCopyWith<$Res> {
  __$FieldOptionCopyWithImpl(this._self, this._then);

  final _FieldOption _self;
  final $Res Function(_FieldOption) _then;

/// Create a copy of FieldOption
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? labelAr = null,Object? labelEn = null,}) {
  return _then(_FieldOption(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,labelAr: null == labelAr ? _self.labelAr : labelAr // ignore: cast_nullable_to_non_nullable
as String,labelEn: null == labelEn ? _self.labelEn : labelEn // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$TemplateField {

 String get key; TemplateFieldType get type; String get labelAr; String get labelEn;/// `required` in the API: the consent can't be created without an answer.
 bool get isRequired;/// «أخرى / Other» with a free text (checkboxes and choice only).
 bool get allowsOther; List<FieldOption> get options;
/// Create a copy of TemplateField
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TemplateFieldCopyWith<TemplateField> get copyWith => _$TemplateFieldCopyWithImpl<TemplateField>(this as TemplateField, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TemplateField;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TemplateField&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.labelAr, _this.labelAr) || other.labelAr == _this.labelAr)&&(identical(other.labelEn, _this.labelEn) || other.labelEn == _this.labelEn)&&(identical(other.isRequired, _this.isRequired) || other.isRequired == _this.isRequired)&&(identical(other.allowsOther, _this.allowsOther) || other.allowsOther == _this.allowsOther)&&const DeepCollectionEquality().equals(other.options, _this.options));
}


@override
int get hashCode {
  final _this = this as TemplateField;
  return Object.hash(runtimeType,_this.key,_this.type,_this.labelAr,_this.labelEn,_this.isRequired,_this.allowsOther,const DeepCollectionEquality().hash(_this.options));
}

@override
String toString() {
  final _this = this as TemplateField;
  return 'TemplateField(key: ${_this.key}, type: ${_this.type}, labelAr: ${_this.labelAr}, labelEn: ${_this.labelEn}, isRequired: ${_this.isRequired}, allowsOther: ${_this.allowsOther}, options: ${_this.options})';
}


}

/// @nodoc
abstract mixin class $TemplateFieldCopyWith<$Res>  {
  factory $TemplateFieldCopyWith(TemplateField value, $Res Function(TemplateField) _then) = _$TemplateFieldCopyWithImpl;
@useResult
$Res call({
 String key, TemplateFieldType type, String labelAr, String labelEn, bool isRequired, bool allowsOther, List<FieldOption> options
});




}
/// @nodoc
class _$TemplateFieldCopyWithImpl<$Res>
    implements $TemplateFieldCopyWith<$Res> {
  _$TemplateFieldCopyWithImpl(this._self, this._then);

  final TemplateField _self;
  final $Res Function(TemplateField) _then;

/// Create a copy of TemplateField
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? type = null,Object? labelAr = null,Object? labelEn = null,Object? isRequired = null,Object? allowsOther = null,Object? options = null,}) {
  return _then(TemplateField(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as TemplateFieldType,labelAr: null == labelAr ? _self.labelAr : labelAr // ignore: cast_nullable_to_non_nullable
as String,labelEn: null == labelEn ? _self.labelEn : labelEn // ignore: cast_nullable_to_non_nullable
as String,isRequired: null == isRequired ? _self.isRequired : isRequired // ignore: cast_nullable_to_non_nullable
as bool,allowsOther: null == allowsOther ? _self.allowsOther : allowsOther // ignore: cast_nullable_to_non_nullable
as bool,options: null == options ? _self.options : options // ignore: cast_nullable_to_non_nullable
as List<FieldOption>,
  ));
}

}


/// Adds pattern-matching-related methods to [TemplateField].
extension TemplateFieldPatterns on TemplateField {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TemplateField value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TemplateField() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TemplateField value)  $default,){
final _that = this;
switch (_that) {
case _TemplateField():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TemplateField value)?  $default,){
final _that = this;
switch (_that) {
case _TemplateField() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key,  TemplateFieldType type,  String labelAr,  String labelEn,  bool isRequired,  bool allowsOther,  List<FieldOption> options)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TemplateField() when $default != null:
return $default(_that.key,_that.type,_that.labelAr,_that.labelEn,_that.isRequired,_that.allowsOther,_that.options);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key,  TemplateFieldType type,  String labelAr,  String labelEn,  bool isRequired,  bool allowsOther,  List<FieldOption> options)  $default,) {final _that = this;
switch (_that) {
case _TemplateField():
return $default(_that.key,_that.type,_that.labelAr,_that.labelEn,_that.isRequired,_that.allowsOther,_that.options);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key,  TemplateFieldType type,  String labelAr,  String labelEn,  bool isRequired,  bool allowsOther,  List<FieldOption> options)?  $default,) {final _that = this;
switch (_that) {
case _TemplateField() when $default != null:
return $default(_that.key,_that.type,_that.labelAr,_that.labelEn,_that.isRequired,_that.allowsOther,_that.options);case _:
  return null;

}
}

}

/// @nodoc


class _TemplateField extends TemplateField {
  const _TemplateField({required this.key, required this.type, required this.labelAr, required this.labelEn, this.isRequired = false, this.allowsOther = false,  List<FieldOption> options = const <FieldOption>[]}): _options = options,super._();
  

@override final  String key;
@override final  TemplateFieldType type;
@override final  String labelAr;
@override final  String labelEn;
/// `required` in the API: the consent can't be created without an answer.
@override@JsonKey() final  bool isRequired;
/// «أخرى / Other» with a free text (checkboxes and choice only).
@override@JsonKey() final  bool allowsOther;
 final  List<FieldOption> _options;
@override@JsonKey() List<FieldOption> get options {
  if (_options is EqualUnmodifiableListView) return _options;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_options);
}


/// Create a copy of TemplateField
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TemplateFieldCopyWith<_TemplateField> get copyWith => __$TemplateFieldCopyWithImpl<_TemplateField>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TemplateField&&(identical(other.key, key) || other.key == key)&&(identical(other.type, type) || other.type == type)&&(identical(other.labelAr, labelAr) || other.labelAr == labelAr)&&(identical(other.labelEn, labelEn) || other.labelEn == labelEn)&&(identical(other.isRequired, isRequired) || other.isRequired == isRequired)&&(identical(other.allowsOther, allowsOther) || other.allowsOther == allowsOther)&&const DeepCollectionEquality().equals(other.options, _options));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,type,labelAr,labelEn,isRequired,allowsOther,const DeepCollectionEquality().hash(_options));
}

@override
String toString() {
    return 'TemplateField(key: $key, type: $type, labelAr: $labelAr, labelEn: $labelEn, isRequired: $isRequired, allowsOther: $allowsOther, options: $options)';
}


}

/// @nodoc
abstract mixin class _$TemplateFieldCopyWith<$Res> implements $TemplateFieldCopyWith<$Res> {
  factory _$TemplateFieldCopyWith(_TemplateField value, $Res Function(_TemplateField) _then) = __$TemplateFieldCopyWithImpl;
@override @useResult
$Res call({
 String key, TemplateFieldType type, String labelAr, String labelEn, bool isRequired, bool allowsOther, List<FieldOption> options
});




}
/// @nodoc
class __$TemplateFieldCopyWithImpl<$Res>
    implements _$TemplateFieldCopyWith<$Res> {
  __$TemplateFieldCopyWithImpl(this._self, this._then);

  final _TemplateField _self;
  final $Res Function(_TemplateField) _then;

/// Create a copy of TemplateField
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? type = null,Object? labelAr = null,Object? labelEn = null,Object? isRequired = null,Object? allowsOther = null,Object? options = null,}) {
  return _then(_TemplateField(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as TemplateFieldType,labelAr: null == labelAr ? _self.labelAr : labelAr // ignore: cast_nullable_to_non_nullable
as String,labelEn: null == labelEn ? _self.labelEn : labelEn // ignore: cast_nullable_to_non_nullable
as String,isRequired: null == isRequired ? _self.isRequired : isRequired // ignore: cast_nullable_to_non_nullable
as bool,allowsOther: null == allowsOther ? _self.allowsOther : allowsOther // ignore: cast_nullable_to_non_nullable
as bool,options: null == options ? _self._options : options // ignore: cast_nullable_to_non_nullable
as List<FieldOption>,
  ));
}


}

/// @nodoc
mixin _$TemplateSummary {

 String get id; String get code; String get kind; String? get specialtyId; String? get procedureId; String get titleAr; String get titleEn; int? get currentVersionNo; bool get isDraft;/// The form fields of the version shown (`fields` of `GET /dc/templates`): a general template's are asked in the
/// wizard when it is chosen.
 List<TemplateField> get fields;
/// Create a copy of TemplateSummary
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TemplateSummaryCopyWith<TemplateSummary> get copyWith => _$TemplateSummaryCopyWithImpl<TemplateSummary>(this as TemplateSummary, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TemplateSummary;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TemplateSummary&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.code, _this.code) || other.code == _this.code)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.specialtyId, _this.specialtyId) || other.specialtyId == _this.specialtyId)&&(identical(other.procedureId, _this.procedureId) || other.procedureId == _this.procedureId)&&(identical(other.titleAr, _this.titleAr) || other.titleAr == _this.titleAr)&&(identical(other.titleEn, _this.titleEn) || other.titleEn == _this.titleEn)&&(identical(other.currentVersionNo, _this.currentVersionNo) || other.currentVersionNo == _this.currentVersionNo)&&(identical(other.isDraft, _this.isDraft) || other.isDraft == _this.isDraft)&&const DeepCollectionEquality().equals(other.fields, _this.fields));
}


@override
int get hashCode {
  final _this = this as TemplateSummary;
  return Object.hash(runtimeType,_this.id,_this.code,_this.kind,_this.specialtyId,_this.procedureId,_this.titleAr,_this.titleEn,_this.currentVersionNo,_this.isDraft,const DeepCollectionEquality().hash(_this.fields));
}

@override
String toString() {
  final _this = this as TemplateSummary;
  return 'TemplateSummary(id: ${_this.id}, code: ${_this.code}, kind: ${_this.kind}, specialtyId: ${_this.specialtyId}, procedureId: ${_this.procedureId}, titleAr: ${_this.titleAr}, titleEn: ${_this.titleEn}, currentVersionNo: ${_this.currentVersionNo}, isDraft: ${_this.isDraft}, fields: ${_this.fields})';
}


}

/// @nodoc
abstract mixin class $TemplateSummaryCopyWith<$Res>  {
  factory $TemplateSummaryCopyWith(TemplateSummary value, $Res Function(TemplateSummary) _then) = _$TemplateSummaryCopyWithImpl;
@useResult
$Res call({
 String id, String code, String kind, String? specialtyId, String? procedureId, String titleAr, String titleEn, int? currentVersionNo, bool isDraft, List<TemplateField> fields
});




}
/// @nodoc
class _$TemplateSummaryCopyWithImpl<$Res>
    implements $TemplateSummaryCopyWith<$Res> {
  _$TemplateSummaryCopyWithImpl(this._self, this._then);

  final TemplateSummary _self;
  final $Res Function(TemplateSummary) _then;

/// Create a copy of TemplateSummary
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? code = null,Object? kind = null,Object? specialtyId = freezed,Object? procedureId = freezed,Object? titleAr = null,Object? titleEn = null,Object? currentVersionNo = freezed,Object? isDraft = null,Object? fields = null,}) {
  return _then(TemplateSummary(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,specialtyId: freezed == specialtyId ? _self.specialtyId : specialtyId // ignore: cast_nullable_to_non_nullable
as String?,procedureId: freezed == procedureId ? _self.procedureId : procedureId // ignore: cast_nullable_to_non_nullable
as String?,titleAr: null == titleAr ? _self.titleAr : titleAr // ignore: cast_nullable_to_non_nullable
as String,titleEn: null == titleEn ? _self.titleEn : titleEn // ignore: cast_nullable_to_non_nullable
as String,currentVersionNo: freezed == currentVersionNo ? _self.currentVersionNo : currentVersionNo // ignore: cast_nullable_to_non_nullable
as int?,isDraft: null == isDraft ? _self.isDraft : isDraft // ignore: cast_nullable_to_non_nullable
as bool,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as List<TemplateField>,
  ));
}

}


/// Adds pattern-matching-related methods to [TemplateSummary].
extension TemplateSummaryPatterns on TemplateSummary {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TemplateSummary value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TemplateSummary() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TemplateSummary value)  $default,){
final _that = this;
switch (_that) {
case _TemplateSummary():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TemplateSummary value)?  $default,){
final _that = this;
switch (_that) {
case _TemplateSummary() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String code,  String kind,  String? specialtyId,  String? procedureId,  String titleAr,  String titleEn,  int? currentVersionNo,  bool isDraft,  List<TemplateField> fields)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TemplateSummary() when $default != null:
return $default(_that.id,_that.code,_that.kind,_that.specialtyId,_that.procedureId,_that.titleAr,_that.titleEn,_that.currentVersionNo,_that.isDraft,_that.fields);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String code,  String kind,  String? specialtyId,  String? procedureId,  String titleAr,  String titleEn,  int? currentVersionNo,  bool isDraft,  List<TemplateField> fields)  $default,) {final _that = this;
switch (_that) {
case _TemplateSummary():
return $default(_that.id,_that.code,_that.kind,_that.specialtyId,_that.procedureId,_that.titleAr,_that.titleEn,_that.currentVersionNo,_that.isDraft,_that.fields);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String code,  String kind,  String? specialtyId,  String? procedureId,  String titleAr,  String titleEn,  int? currentVersionNo,  bool isDraft,  List<TemplateField> fields)?  $default,) {final _that = this;
switch (_that) {
case _TemplateSummary() when $default != null:
return $default(_that.id,_that.code,_that.kind,_that.specialtyId,_that.procedureId,_that.titleAr,_that.titleEn,_that.currentVersionNo,_that.isDraft,_that.fields);case _:
  return null;

}
}

}

/// @nodoc


class _TemplateSummary extends TemplateSummary {
  const _TemplateSummary({required this.id, required this.code, required this.kind, this.specialtyId, this.procedureId, required this.titleAr, required this.titleEn, this.currentVersionNo, this.isDraft = false,  List<TemplateField> fields = const <TemplateField>[]}): _fields = fields,super._();
  

@override final  String id;
@override final  String code;
@override final  String kind;
@override final  String? specialtyId;
@override final  String? procedureId;
@override final  String titleAr;
@override final  String titleEn;
@override final  int? currentVersionNo;
@override@JsonKey() final  bool isDraft;
/// The form fields of the version shown (`fields` of `GET /dc/templates`): a general template's are asked in the
/// wizard when it is chosen.
 final  List<TemplateField> _fields;
/// The form fields of the version shown (`fields` of `GET /dc/templates`): a general template's are asked in the
/// wizard when it is chosen.
@override@JsonKey() List<TemplateField> get fields {
  if (_fields is EqualUnmodifiableListView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_fields);
}


/// Create a copy of TemplateSummary
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TemplateSummaryCopyWith<_TemplateSummary> get copyWith => __$TemplateSummaryCopyWithImpl<_TemplateSummary>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TemplateSummary&&(identical(other.id, id) || other.id == id)&&(identical(other.code, code) || other.code == code)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.specialtyId, specialtyId) || other.specialtyId == specialtyId)&&(identical(other.procedureId, procedureId) || other.procedureId == procedureId)&&(identical(other.titleAr, titleAr) || other.titleAr == titleAr)&&(identical(other.titleEn, titleEn) || other.titleEn == titleEn)&&(identical(other.currentVersionNo, currentVersionNo) || other.currentVersionNo == currentVersionNo)&&(identical(other.isDraft, isDraft) || other.isDraft == isDraft)&&const DeepCollectionEquality().equals(other.fields, _fields));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,code,kind,specialtyId,procedureId,titleAr,titleEn,currentVersionNo,isDraft,const DeepCollectionEquality().hash(_fields));
}

@override
String toString() {
    return 'TemplateSummary(id: $id, code: $code, kind: $kind, specialtyId: $specialtyId, procedureId: $procedureId, titleAr: $titleAr, titleEn: $titleEn, currentVersionNo: $currentVersionNo, isDraft: $isDraft, fields: $fields)';
}


}

/// @nodoc
abstract mixin class _$TemplateSummaryCopyWith<$Res> implements $TemplateSummaryCopyWith<$Res> {
  factory _$TemplateSummaryCopyWith(_TemplateSummary value, $Res Function(_TemplateSummary) _then) = __$TemplateSummaryCopyWithImpl;
@override @useResult
$Res call({
 String id, String code, String kind, String? specialtyId, String? procedureId, String titleAr, String titleEn, int? currentVersionNo, bool isDraft, List<TemplateField> fields
});




}
/// @nodoc
class __$TemplateSummaryCopyWithImpl<$Res>
    implements _$TemplateSummaryCopyWith<$Res> {
  __$TemplateSummaryCopyWithImpl(this._self, this._then);

  final _TemplateSummary _self;
  final $Res Function(_TemplateSummary) _then;

/// Create a copy of TemplateSummary
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? code = null,Object? kind = null,Object? specialtyId = freezed,Object? procedureId = freezed,Object? titleAr = null,Object? titleEn = null,Object? currentVersionNo = freezed,Object? isDraft = null,Object? fields = null,}) {
  return _then(_TemplateSummary(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,specialtyId: freezed == specialtyId ? _self.specialtyId : specialtyId // ignore: cast_nullable_to_non_nullable
as String?,procedureId: freezed == procedureId ? _self.procedureId : procedureId // ignore: cast_nullable_to_non_nullable
as String?,titleAr: null == titleAr ? _self.titleAr : titleAr // ignore: cast_nullable_to_non_nullable
as String,titleEn: null == titleEn ? _self.titleEn : titleEn // ignore: cast_nullable_to_non_nullable
as String,currentVersionNo: freezed == currentVersionNo ? _self.currentVersionNo : currentVersionNo // ignore: cast_nullable_to_non_nullable
as int?,isDraft: null == isDraft ? _self.isDraft : isDraft // ignore: cast_nullable_to_non_nullable
as bool,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as List<TemplateField>,
  ));
}


}

/// @nodoc
mixin _$TemplateSection {

 String get id; int get ordinal; String get sectionType; SectionCondition get condition; String? get dedupeKey; String get bodyAr; String get bodyEn; EditPolicy get editPolicy; bool get mandatory; bool get reviewOnChange;
/// Create a copy of TemplateSection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TemplateSectionCopyWith<TemplateSection> get copyWith => _$TemplateSectionCopyWithImpl<TemplateSection>(this as TemplateSection, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TemplateSection;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TemplateSection&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.ordinal, _this.ordinal) || other.ordinal == _this.ordinal)&&(identical(other.sectionType, _this.sectionType) || other.sectionType == _this.sectionType)&&(identical(other.condition, _this.condition) || other.condition == _this.condition)&&(identical(other.dedupeKey, _this.dedupeKey) || other.dedupeKey == _this.dedupeKey)&&(identical(other.bodyAr, _this.bodyAr) || other.bodyAr == _this.bodyAr)&&(identical(other.bodyEn, _this.bodyEn) || other.bodyEn == _this.bodyEn)&&(identical(other.editPolicy, _this.editPolicy) || other.editPolicy == _this.editPolicy)&&(identical(other.mandatory, _this.mandatory) || other.mandatory == _this.mandatory)&&(identical(other.reviewOnChange, _this.reviewOnChange) || other.reviewOnChange == _this.reviewOnChange));
}


@override
int get hashCode {
  final _this = this as TemplateSection;
  return Object.hash(runtimeType,_this.id,_this.ordinal,_this.sectionType,_this.condition,_this.dedupeKey,_this.bodyAr,_this.bodyEn,_this.editPolicy,_this.mandatory,_this.reviewOnChange);
}

@override
String toString() {
  final _this = this as TemplateSection;
  return 'TemplateSection(id: ${_this.id}, ordinal: ${_this.ordinal}, sectionType: ${_this.sectionType}, condition: ${_this.condition}, dedupeKey: ${_this.dedupeKey}, bodyAr: ${_this.bodyAr}, bodyEn: ${_this.bodyEn}, editPolicy: ${_this.editPolicy}, mandatory: ${_this.mandatory}, reviewOnChange: ${_this.reviewOnChange})';
}


}

/// @nodoc
abstract mixin class $TemplateSectionCopyWith<$Res>  {
  factory $TemplateSectionCopyWith(TemplateSection value, $Res Function(TemplateSection) _then) = _$TemplateSectionCopyWithImpl;
@useResult
$Res call({
 String id, int ordinal, String sectionType, SectionCondition condition, String? dedupeKey, String bodyAr, String bodyEn, EditPolicy editPolicy, bool mandatory, bool reviewOnChange
});




}
/// @nodoc
class _$TemplateSectionCopyWithImpl<$Res>
    implements $TemplateSectionCopyWith<$Res> {
  _$TemplateSectionCopyWithImpl(this._self, this._then);

  final TemplateSection _self;
  final $Res Function(TemplateSection) _then;

/// Create a copy of TemplateSection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? ordinal = null,Object? sectionType = null,Object? condition = null,Object? dedupeKey = freezed,Object? bodyAr = null,Object? bodyEn = null,Object? editPolicy = null,Object? mandatory = null,Object? reviewOnChange = null,}) {
  return _then(TemplateSection(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,ordinal: null == ordinal ? _self.ordinal : ordinal // ignore: cast_nullable_to_non_nullable
as int,sectionType: null == sectionType ? _self.sectionType : sectionType // ignore: cast_nullable_to_non_nullable
as String,condition: null == condition ? _self.condition : condition // ignore: cast_nullable_to_non_nullable
as SectionCondition,dedupeKey: freezed == dedupeKey ? _self.dedupeKey : dedupeKey // ignore: cast_nullable_to_non_nullable
as String?,bodyAr: null == bodyAr ? _self.bodyAr : bodyAr // ignore: cast_nullable_to_non_nullable
as String,bodyEn: null == bodyEn ? _self.bodyEn : bodyEn // ignore: cast_nullable_to_non_nullable
as String,editPolicy: null == editPolicy ? _self.editPolicy : editPolicy // ignore: cast_nullable_to_non_nullable
as EditPolicy,mandatory: null == mandatory ? _self.mandatory : mandatory // ignore: cast_nullable_to_non_nullable
as bool,reviewOnChange: null == reviewOnChange ? _self.reviewOnChange : reviewOnChange // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [TemplateSection].
extension TemplateSectionPatterns on TemplateSection {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TemplateSection value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TemplateSection() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TemplateSection value)  $default,){
final _that = this;
switch (_that) {
case _TemplateSection():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TemplateSection value)?  $default,){
final _that = this;
switch (_that) {
case _TemplateSection() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  int ordinal,  String sectionType,  SectionCondition condition,  String? dedupeKey,  String bodyAr,  String bodyEn,  EditPolicy editPolicy,  bool mandatory,  bool reviewOnChange)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TemplateSection() when $default != null:
return $default(_that.id,_that.ordinal,_that.sectionType,_that.condition,_that.dedupeKey,_that.bodyAr,_that.bodyEn,_that.editPolicy,_that.mandatory,_that.reviewOnChange);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  int ordinal,  String sectionType,  SectionCondition condition,  String? dedupeKey,  String bodyAr,  String bodyEn,  EditPolicy editPolicy,  bool mandatory,  bool reviewOnChange)  $default,) {final _that = this;
switch (_that) {
case _TemplateSection():
return $default(_that.id,_that.ordinal,_that.sectionType,_that.condition,_that.dedupeKey,_that.bodyAr,_that.bodyEn,_that.editPolicy,_that.mandatory,_that.reviewOnChange);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  int ordinal,  String sectionType,  SectionCondition condition,  String? dedupeKey,  String bodyAr,  String bodyEn,  EditPolicy editPolicy,  bool mandatory,  bool reviewOnChange)?  $default,) {final _that = this;
switch (_that) {
case _TemplateSection() when $default != null:
return $default(_that.id,_that.ordinal,_that.sectionType,_that.condition,_that.dedupeKey,_that.bodyAr,_that.bodyEn,_that.editPolicy,_that.mandatory,_that.reviewOnChange);case _:
  return null;

}
}

}

/// @nodoc


class _TemplateSection implements TemplateSection {
  const _TemplateSection({required this.id, required this.ordinal, required this.sectionType, this.condition = SectionCondition.always, this.dedupeKey, required this.bodyAr, required this.bodyEn, this.editPolicy = EditPolicy.locked, this.mandatory = false, this.reviewOnChange = false});
  

@override final  String id;
@override final  int ordinal;
@override final  String sectionType;
@override@JsonKey() final  SectionCondition condition;
@override final  String? dedupeKey;
@override final  String bodyAr;
@override final  String bodyEn;
@override@JsonKey() final  EditPolicy editPolicy;
@override@JsonKey() final  bool mandatory;
@override@JsonKey() final  bool reviewOnChange;

/// Create a copy of TemplateSection
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TemplateSectionCopyWith<_TemplateSection> get copyWith => __$TemplateSectionCopyWithImpl<_TemplateSection>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TemplateSection&&(identical(other.id, id) || other.id == id)&&(identical(other.ordinal, ordinal) || other.ordinal == ordinal)&&(identical(other.sectionType, sectionType) || other.sectionType == sectionType)&&(identical(other.condition, condition) || other.condition == condition)&&(identical(other.dedupeKey, dedupeKey) || other.dedupeKey == dedupeKey)&&(identical(other.bodyAr, bodyAr) || other.bodyAr == bodyAr)&&(identical(other.bodyEn, bodyEn) || other.bodyEn == bodyEn)&&(identical(other.editPolicy, editPolicy) || other.editPolicy == editPolicy)&&(identical(other.mandatory, mandatory) || other.mandatory == mandatory)&&(identical(other.reviewOnChange, reviewOnChange) || other.reviewOnChange == reviewOnChange));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,ordinal,sectionType,condition,dedupeKey,bodyAr,bodyEn,editPolicy,mandatory,reviewOnChange);
}

@override
String toString() {
    return 'TemplateSection(id: $id, ordinal: $ordinal, sectionType: $sectionType, condition: $condition, dedupeKey: $dedupeKey, bodyAr: $bodyAr, bodyEn: $bodyEn, editPolicy: $editPolicy, mandatory: $mandatory, reviewOnChange: $reviewOnChange)';
}


}

/// @nodoc
abstract mixin class _$TemplateSectionCopyWith<$Res> implements $TemplateSectionCopyWith<$Res> {
  factory _$TemplateSectionCopyWith(_TemplateSection value, $Res Function(_TemplateSection) _then) = __$TemplateSectionCopyWithImpl;
@override @useResult
$Res call({
 String id, int ordinal, String sectionType, SectionCondition condition, String? dedupeKey, String bodyAr, String bodyEn, EditPolicy editPolicy, bool mandatory, bool reviewOnChange
});




}
/// @nodoc
class __$TemplateSectionCopyWithImpl<$Res>
    implements _$TemplateSectionCopyWith<$Res> {
  __$TemplateSectionCopyWithImpl(this._self, this._then);

  final _TemplateSection _self;
  final $Res Function(_TemplateSection) _then;

/// Create a copy of TemplateSection
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? ordinal = null,Object? sectionType = null,Object? condition = null,Object? dedupeKey = freezed,Object? bodyAr = null,Object? bodyEn = null,Object? editPolicy = null,Object? mandatory = null,Object? reviewOnChange = null,}) {
  return _then(_TemplateSection(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,ordinal: null == ordinal ? _self.ordinal : ordinal // ignore: cast_nullable_to_non_nullable
as int,sectionType: null == sectionType ? _self.sectionType : sectionType // ignore: cast_nullable_to_non_nullable
as String,condition: null == condition ? _self.condition : condition // ignore: cast_nullable_to_non_nullable
as SectionCondition,dedupeKey: freezed == dedupeKey ? _self.dedupeKey : dedupeKey // ignore: cast_nullable_to_non_nullable
as String?,bodyAr: null == bodyAr ? _self.bodyAr : bodyAr // ignore: cast_nullable_to_non_nullable
as String,bodyEn: null == bodyEn ? _self.bodyEn : bodyEn // ignore: cast_nullable_to_non_nullable
as String,editPolicy: null == editPolicy ? _self.editPolicy : editPolicy // ignore: cast_nullable_to_non_nullable
as EditPolicy,mandatory: null == mandatory ? _self.mandatory : mandatory // ignore: cast_nullable_to_non_nullable
as bool,reviewOnChange: null == reviewOnChange ? _self.reviewOnChange : reviewOnChange // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$TemplateVersion {

 String get id; int get versionNo; String get status; String get layout; String? get approvedOn; List<TemplateSection> get sections;/// The template's form fields, filled under the procedure in the wizard.
 List<TemplateField> get fields;
/// Create a copy of TemplateVersion
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TemplateVersionCopyWith<TemplateVersion> get copyWith => _$TemplateVersionCopyWithImpl<TemplateVersion>(this as TemplateVersion, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TemplateVersion;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TemplateVersion&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.versionNo, _this.versionNo) || other.versionNo == _this.versionNo)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.layout, _this.layout) || other.layout == _this.layout)&&(identical(other.approvedOn, _this.approvedOn) || other.approvedOn == _this.approvedOn)&&const DeepCollectionEquality().equals(other.sections, _this.sections)&&const DeepCollectionEquality().equals(other.fields, _this.fields));
}


@override
int get hashCode {
  final _this = this as TemplateVersion;
  return Object.hash(runtimeType,_this.id,_this.versionNo,_this.status,_this.layout,_this.approvedOn,const DeepCollectionEquality().hash(_this.sections),const DeepCollectionEquality().hash(_this.fields));
}

@override
String toString() {
  final _this = this as TemplateVersion;
  return 'TemplateVersion(id: ${_this.id}, versionNo: ${_this.versionNo}, status: ${_this.status}, layout: ${_this.layout}, approvedOn: ${_this.approvedOn}, sections: ${_this.sections}, fields: ${_this.fields})';
}


}

/// @nodoc
abstract mixin class $TemplateVersionCopyWith<$Res>  {
  factory $TemplateVersionCopyWith(TemplateVersion value, $Res Function(TemplateVersion) _then) = _$TemplateVersionCopyWithImpl;
@useResult
$Res call({
 String id, int versionNo, String status, String layout, String? approvedOn, List<TemplateSection> sections, List<TemplateField> fields
});




}
/// @nodoc
class _$TemplateVersionCopyWithImpl<$Res>
    implements $TemplateVersionCopyWith<$Res> {
  _$TemplateVersionCopyWithImpl(this._self, this._then);

  final TemplateVersion _self;
  final $Res Function(TemplateVersion) _then;

/// Create a copy of TemplateVersion
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? versionNo = null,Object? status = null,Object? layout = null,Object? approvedOn = freezed,Object? sections = null,Object? fields = null,}) {
  return _then(TemplateVersion(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,versionNo: null == versionNo ? _self.versionNo : versionNo // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,layout: null == layout ? _self.layout : layout // ignore: cast_nullable_to_non_nullable
as String,approvedOn: freezed == approvedOn ? _self.approvedOn : approvedOn // ignore: cast_nullable_to_non_nullable
as String?,sections: null == sections ? _self.sections : sections // ignore: cast_nullable_to_non_nullable
as List<TemplateSection>,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as List<TemplateField>,
  ));
}

}


/// Adds pattern-matching-related methods to [TemplateVersion].
extension TemplateVersionPatterns on TemplateVersion {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TemplateVersion value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TemplateVersion() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TemplateVersion value)  $default,){
final _that = this;
switch (_that) {
case _TemplateVersion():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TemplateVersion value)?  $default,){
final _that = this;
switch (_that) {
case _TemplateVersion() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  int versionNo,  String status,  String layout,  String? approvedOn,  List<TemplateSection> sections,  List<TemplateField> fields)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TemplateVersion() when $default != null:
return $default(_that.id,_that.versionNo,_that.status,_that.layout,_that.approvedOn,_that.sections,_that.fields);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  int versionNo,  String status,  String layout,  String? approvedOn,  List<TemplateSection> sections,  List<TemplateField> fields)  $default,) {final _that = this;
switch (_that) {
case _TemplateVersion():
return $default(_that.id,_that.versionNo,_that.status,_that.layout,_that.approvedOn,_that.sections,_that.fields);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  int versionNo,  String status,  String layout,  String? approvedOn,  List<TemplateSection> sections,  List<TemplateField> fields)?  $default,) {final _that = this;
switch (_that) {
case _TemplateVersion() when $default != null:
return $default(_that.id,_that.versionNo,_that.status,_that.layout,_that.approvedOn,_that.sections,_that.fields);case _:
  return null;

}
}

}

/// @nodoc


class _TemplateVersion extends TemplateVersion {
  const _TemplateVersion({required this.id, required this.versionNo, required this.status, this.layout = 'side_by_side', this.approvedOn,  List<TemplateSection> sections = const <TemplateSection>[],  List<TemplateField> fields = const <TemplateField>[]}): _sections = sections,_fields = fields,super._();
  

@override final  String id;
@override final  int versionNo;
@override final  String status;
@override@JsonKey() final  String layout;
@override final  String? approvedOn;
 final  List<TemplateSection> _sections;
@override@JsonKey() List<TemplateSection> get sections {
  if (_sections is EqualUnmodifiableListView) return _sections;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_sections);
}

/// The template's form fields, filled under the procedure in the wizard.
 final  List<TemplateField> _fields;
/// The template's form fields, filled under the procedure in the wizard.
@override@JsonKey() List<TemplateField> get fields {
  if (_fields is EqualUnmodifiableListView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_fields);
}


/// Create a copy of TemplateVersion
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TemplateVersionCopyWith<_TemplateVersion> get copyWith => __$TemplateVersionCopyWithImpl<_TemplateVersion>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TemplateVersion&&(identical(other.id, id) || other.id == id)&&(identical(other.versionNo, versionNo) || other.versionNo == versionNo)&&(identical(other.status, status) || other.status == status)&&(identical(other.layout, layout) || other.layout == layout)&&(identical(other.approvedOn, approvedOn) || other.approvedOn == approvedOn)&&const DeepCollectionEquality().equals(other.sections, _sections)&&const DeepCollectionEquality().equals(other.fields, _fields));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,versionNo,status,layout,approvedOn,const DeepCollectionEquality().hash(_sections),const DeepCollectionEquality().hash(_fields));
}

@override
String toString() {
    return 'TemplateVersion(id: $id, versionNo: $versionNo, status: $status, layout: $layout, approvedOn: $approvedOn, sections: $sections, fields: $fields)';
}


}

/// @nodoc
abstract mixin class _$TemplateVersionCopyWith<$Res> implements $TemplateVersionCopyWith<$Res> {
  factory _$TemplateVersionCopyWith(_TemplateVersion value, $Res Function(_TemplateVersion) _then) = __$TemplateVersionCopyWithImpl;
@override @useResult
$Res call({
 String id, int versionNo, String status, String layout, String? approvedOn, List<TemplateSection> sections, List<TemplateField> fields
});




}
/// @nodoc
class __$TemplateVersionCopyWithImpl<$Res>
    implements _$TemplateVersionCopyWith<$Res> {
  __$TemplateVersionCopyWithImpl(this._self, this._then);

  final _TemplateVersion _self;
  final $Res Function(_TemplateVersion) _then;

/// Create a copy of TemplateVersion
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? versionNo = null,Object? status = null,Object? layout = null,Object? approvedOn = freezed,Object? sections = null,Object? fields = null,}) {
  return _then(_TemplateVersion(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,versionNo: null == versionNo ? _self.versionNo : versionNo // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,layout: null == layout ? _self.layout : layout // ignore: cast_nullable_to_non_nullable
as String,approvedOn: freezed == approvedOn ? _self.approvedOn : approvedOn // ignore: cast_nullable_to_non_nullable
as String?,sections: null == sections ? _self._sections : sections // ignore: cast_nullable_to_non_nullable
as List<TemplateSection>,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as List<TemplateField>,
  ));
}


}

/// @nodoc
mixin _$TemplateDetail {

 TemplateSummary get summary; TemplateVersion get version;
/// Create a copy of TemplateDetail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TemplateDetailCopyWith<TemplateDetail> get copyWith => _$TemplateDetailCopyWithImpl<TemplateDetail>(this as TemplateDetail, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TemplateDetail;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TemplateDetail&&(identical(other.summary, _this.summary) || other.summary == _this.summary)&&(identical(other.version, _this.version) || other.version == _this.version));
}


@override
int get hashCode {
  final _this = this as TemplateDetail;
  return Object.hash(runtimeType,_this.summary,_this.version);
}

@override
String toString() {
  final _this = this as TemplateDetail;
  return 'TemplateDetail(summary: ${_this.summary}, version: ${_this.version})';
}


}

/// @nodoc
abstract mixin class $TemplateDetailCopyWith<$Res>  {
  factory $TemplateDetailCopyWith(TemplateDetail value, $Res Function(TemplateDetail) _then) = _$TemplateDetailCopyWithImpl;
@useResult
$Res call({
 TemplateSummary summary, TemplateVersion version
});


$TemplateSummaryCopyWith<$Res> get summary;$TemplateVersionCopyWith<$Res> get version;

}
/// @nodoc
class _$TemplateDetailCopyWithImpl<$Res>
    implements $TemplateDetailCopyWith<$Res> {
  _$TemplateDetailCopyWithImpl(this._self, this._then);

  final TemplateDetail _self;
  final $Res Function(TemplateDetail) _then;

/// Create a copy of TemplateDetail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? summary = null,Object? version = null,}) {
  return _then(TemplateDetail(
summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as TemplateSummary,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as TemplateVersion,
  ));
}
/// Create a copy of TemplateDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TemplateSummaryCopyWith<$Res> get summary {
  
  return $TemplateSummaryCopyWith<$Res>(_self.summary, (value) {
    return _then(_self.copyWith(summary: value));
  });
}/// Create a copy of TemplateDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TemplateVersionCopyWith<$Res> get version {
  
  return $TemplateVersionCopyWith<$Res>(_self.version, (value) {
    return _then(_self.copyWith(version: value));
  });
}
}


/// Adds pattern-matching-related methods to [TemplateDetail].
extension TemplateDetailPatterns on TemplateDetail {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TemplateDetail value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TemplateDetail() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TemplateDetail value)  $default,){
final _that = this;
switch (_that) {
case _TemplateDetail():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TemplateDetail value)?  $default,){
final _that = this;
switch (_that) {
case _TemplateDetail() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( TemplateSummary summary,  TemplateVersion version)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TemplateDetail() when $default != null:
return $default(_that.summary,_that.version);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( TemplateSummary summary,  TemplateVersion version)  $default,) {final _that = this;
switch (_that) {
case _TemplateDetail():
return $default(_that.summary,_that.version);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( TemplateSummary summary,  TemplateVersion version)?  $default,) {final _that = this;
switch (_that) {
case _TemplateDetail() when $default != null:
return $default(_that.summary,_that.version);case _:
  return null;

}
}

}

/// @nodoc


class _TemplateDetail implements TemplateDetail {
  const _TemplateDetail({required this.summary, required this.version});
  

@override final  TemplateSummary summary;
@override final  TemplateVersion version;

/// Create a copy of TemplateDetail
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TemplateDetailCopyWith<_TemplateDetail> get copyWith => __$TemplateDetailCopyWithImpl<_TemplateDetail>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TemplateDetail&&(identical(other.summary, summary) || other.summary == summary)&&(identical(other.version, version) || other.version == version));
}


@override
int get hashCode {
    return Object.hash(runtimeType,summary,version);
}

@override
String toString() {
    return 'TemplateDetail(summary: $summary, version: $version)';
}


}

/// @nodoc
abstract mixin class _$TemplateDetailCopyWith<$Res> implements $TemplateDetailCopyWith<$Res> {
  factory _$TemplateDetailCopyWith(_TemplateDetail value, $Res Function(_TemplateDetail) _then) = __$TemplateDetailCopyWithImpl;
@override @useResult
$Res call({
 TemplateSummary summary, TemplateVersion version
});


@override $TemplateSummaryCopyWith<$Res> get summary;@override $TemplateVersionCopyWith<$Res> get version;

}
/// @nodoc
class __$TemplateDetailCopyWithImpl<$Res>
    implements _$TemplateDetailCopyWith<$Res> {
  __$TemplateDetailCopyWithImpl(this._self, this._then);

  final _TemplateDetail _self;
  final $Res Function(_TemplateDetail) _then;

/// Create a copy of TemplateDetail
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? summary = null,Object? version = null,}) {
  return _then(_TemplateDetail(
summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as TemplateSummary,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as TemplateVersion,
  ));
}

/// Create a copy of TemplateDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TemplateSummaryCopyWith<$Res> get summary {
  
  return $TemplateSummaryCopyWith<$Res>(_self.summary, (value) {
    return _then(_self.copyWith(summary: value));
  });
}/// Create a copy of TemplateDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TemplateVersionCopyWith<$Res> get version {
  
  return $TemplateVersionCopyWith<$Res>(_self.version, (value) {
    return _then(_self.copyWith(version: value));
  });
}
}

// dart format on
