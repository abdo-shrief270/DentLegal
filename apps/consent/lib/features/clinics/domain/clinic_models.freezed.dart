// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'clinic_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ClinicLogo {

 String get id; String get url; int get widthPx; int get heightPx; String? get originalMime; DateTime? get createdAt; Uint8List? get bytes;
/// Create a copy of ClinicLogo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ClinicLogoCopyWith<ClinicLogo> get copyWith => _$ClinicLogoCopyWithImpl<ClinicLogo>(this as ClinicLogo, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ClinicLogo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ClinicLogo&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.url, _this.url) || other.url == _this.url)&&(identical(other.widthPx, _this.widthPx) || other.widthPx == _this.widthPx)&&(identical(other.heightPx, _this.heightPx) || other.heightPx == _this.heightPx)&&(identical(other.originalMime, _this.originalMime) || other.originalMime == _this.originalMime)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&const DeepCollectionEquality().equals(other.bytes, _this.bytes));
}


@override
int get hashCode {
  final _this = this as ClinicLogo;
  return Object.hash(runtimeType,_this.id,_this.url,_this.widthPx,_this.heightPx,_this.originalMime,_this.createdAt,const DeepCollectionEquality().hash(_this.bytes));
}

@override
String toString() {
  final _this = this as ClinicLogo;
  return 'ClinicLogo(id: ${_this.id}, url: ${_this.url}, widthPx: ${_this.widthPx}, heightPx: ${_this.heightPx}, originalMime: ${_this.originalMime}, createdAt: ${_this.createdAt}, bytes: ${_this.bytes})';
}


}

/// @nodoc
abstract mixin class $ClinicLogoCopyWith<$Res>  {
  factory $ClinicLogoCopyWith(ClinicLogo value, $Res Function(ClinicLogo) _then) = _$ClinicLogoCopyWithImpl;
@useResult
$Res call({
 String id, String url, int widthPx, int heightPx, String? originalMime, DateTime? createdAt, Uint8List? bytes
});




}
/// @nodoc
class _$ClinicLogoCopyWithImpl<$Res>
    implements $ClinicLogoCopyWith<$Res> {
  _$ClinicLogoCopyWithImpl(this._self, this._then);

  final ClinicLogo _self;
  final $Res Function(ClinicLogo) _then;

/// Create a copy of ClinicLogo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? url = null,Object? widthPx = null,Object? heightPx = null,Object? originalMime = freezed,Object? createdAt = freezed,Object? bytes = freezed,}) {
  return _then(ClinicLogo(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,widthPx: null == widthPx ? _self.widthPx : widthPx // ignore: cast_nullable_to_non_nullable
as int,heightPx: null == heightPx ? _self.heightPx : heightPx // ignore: cast_nullable_to_non_nullable
as int,originalMime: freezed == originalMime ? _self.originalMime : originalMime // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,bytes: freezed == bytes ? _self.bytes : bytes // ignore: cast_nullable_to_non_nullable
as Uint8List?,
  ));
}

}


/// Adds pattern-matching-related methods to [ClinicLogo].
extension ClinicLogoPatterns on ClinicLogo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ClinicLogo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ClinicLogo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ClinicLogo value)  $default,){
final _that = this;
switch (_that) {
case _ClinicLogo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ClinicLogo value)?  $default,){
final _that = this;
switch (_that) {
case _ClinicLogo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String url,  int widthPx,  int heightPx,  String? originalMime,  DateTime? createdAt,  Uint8List? bytes)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ClinicLogo() when $default != null:
return $default(_that.id,_that.url,_that.widthPx,_that.heightPx,_that.originalMime,_that.createdAt,_that.bytes);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String url,  int widthPx,  int heightPx,  String? originalMime,  DateTime? createdAt,  Uint8List? bytes)  $default,) {final _that = this;
switch (_that) {
case _ClinicLogo():
return $default(_that.id,_that.url,_that.widthPx,_that.heightPx,_that.originalMime,_that.createdAt,_that.bytes);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String url,  int widthPx,  int heightPx,  String? originalMime,  DateTime? createdAt,  Uint8List? bytes)?  $default,) {final _that = this;
switch (_that) {
case _ClinicLogo() when $default != null:
return $default(_that.id,_that.url,_that.widthPx,_that.heightPx,_that.originalMime,_that.createdAt,_that.bytes);case _:
  return null;

}
}

}

/// @nodoc


class _ClinicLogo extends ClinicLogo {
  const _ClinicLogo({required this.id, required this.url, required this.widthPx, required this.heightPx, this.originalMime, this.createdAt, this.bytes}): super._();
  

@override final  String id;
@override final  String url;
@override final  int widthPx;
@override final  int heightPx;
@override final  String? originalMime;
@override final  DateTime? createdAt;
@override final  Uint8List? bytes;

/// Create a copy of ClinicLogo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ClinicLogoCopyWith<_ClinicLogo> get copyWith => __$ClinicLogoCopyWithImpl<_ClinicLogo>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ClinicLogo&&(identical(other.id, id) || other.id == id)&&(identical(other.url, url) || other.url == url)&&(identical(other.widthPx, widthPx) || other.widthPx == widthPx)&&(identical(other.heightPx, heightPx) || other.heightPx == heightPx)&&(identical(other.originalMime, originalMime) || other.originalMime == originalMime)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&const DeepCollectionEquality().equals(other.bytes, bytes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,url,widthPx,heightPx,originalMime,createdAt,const DeepCollectionEquality().hash(bytes));
}

@override
String toString() {
    return 'ClinicLogo(id: $id, url: $url, widthPx: $widthPx, heightPx: $heightPx, originalMime: $originalMime, createdAt: $createdAt, bytes: $bytes)';
}


}

/// @nodoc
abstract mixin class _$ClinicLogoCopyWith<$Res> implements $ClinicLogoCopyWith<$Res> {
  factory _$ClinicLogoCopyWith(_ClinicLogo value, $Res Function(_ClinicLogo) _then) = __$ClinicLogoCopyWithImpl;
@override @useResult
$Res call({
 String id, String url, int widthPx, int heightPx, String? originalMime, DateTime? createdAt, Uint8List? bytes
});




}
/// @nodoc
class __$ClinicLogoCopyWithImpl<$Res>
    implements _$ClinicLogoCopyWith<$Res> {
  __$ClinicLogoCopyWithImpl(this._self, this._then);

  final _ClinicLogo _self;
  final $Res Function(_ClinicLogo) _then;

/// Create a copy of ClinicLogo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? url = null,Object? widthPx = null,Object? heightPx = null,Object? originalMime = freezed,Object? createdAt = freezed,Object? bytes = freezed,}) {
  return _then(_ClinicLogo(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,widthPx: null == widthPx ? _self.widthPx : widthPx // ignore: cast_nullable_to_non_nullable
as int,heightPx: null == heightPx ? _self.heightPx : heightPx // ignore: cast_nullable_to_non_nullable
as int,originalMime: freezed == originalMime ? _self.originalMime : originalMime // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,bytes: freezed == bytes ? _self.bytes : bytes // ignore: cast_nullable_to_non_nullable
as Uint8List?,
  ));
}


}

/// @nodoc
mixin _$Clinic {

 String get id; String get nameAr; String? get nameEn; String? get city; String? get address; String? get phone; String? get licenceNo; String get status; bool get isDemo; int get logoMaxHeightMm; ClinicLogo? get activeLogo; ClinicRole get myRole; DateTime? get createdAt;
/// Create a copy of Clinic
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ClinicCopyWith<Clinic> get copyWith => _$ClinicCopyWithImpl<Clinic>(this as Clinic, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Clinic;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Clinic&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.nameAr, _this.nameAr) || other.nameAr == _this.nameAr)&&(identical(other.nameEn, _this.nameEn) || other.nameEn == _this.nameEn)&&(identical(other.city, _this.city) || other.city == _this.city)&&(identical(other.address, _this.address) || other.address == _this.address)&&(identical(other.phone, _this.phone) || other.phone == _this.phone)&&(identical(other.licenceNo, _this.licenceNo) || other.licenceNo == _this.licenceNo)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.isDemo, _this.isDemo) || other.isDemo == _this.isDemo)&&(identical(other.logoMaxHeightMm, _this.logoMaxHeightMm) || other.logoMaxHeightMm == _this.logoMaxHeightMm)&&(identical(other.activeLogo, _this.activeLogo) || other.activeLogo == _this.activeLogo)&&(identical(other.myRole, _this.myRole) || other.myRole == _this.myRole)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as Clinic;
  return Object.hash(runtimeType,_this.id,_this.nameAr,_this.nameEn,_this.city,_this.address,_this.phone,_this.licenceNo,_this.status,_this.isDemo,_this.logoMaxHeightMm,_this.activeLogo,_this.myRole,_this.createdAt);
}

@override
String toString() {
  final _this = this as Clinic;
  return 'Clinic(id: ${_this.id}, nameAr: ${_this.nameAr}, nameEn: ${_this.nameEn}, city: ${_this.city}, address: ${_this.address}, phone: ${_this.phone}, licenceNo: ${_this.licenceNo}, status: ${_this.status}, isDemo: ${_this.isDemo}, logoMaxHeightMm: ${_this.logoMaxHeightMm}, activeLogo: ${_this.activeLogo}, myRole: ${_this.myRole}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $ClinicCopyWith<$Res>  {
  factory $ClinicCopyWith(Clinic value, $Res Function(Clinic) _then) = _$ClinicCopyWithImpl;
@useResult
$Res call({
 String id, String nameAr, String? nameEn, String? city, String? address, String? phone, String? licenceNo, String status, bool isDemo, int logoMaxHeightMm, ClinicLogo? activeLogo, ClinicRole myRole, DateTime? createdAt
});


$ClinicLogoCopyWith<$Res>? get activeLogo;

}
/// @nodoc
class _$ClinicCopyWithImpl<$Res>
    implements $ClinicCopyWith<$Res> {
  _$ClinicCopyWithImpl(this._self, this._then);

  final Clinic _self;
  final $Res Function(Clinic) _then;

/// Create a copy of Clinic
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? nameAr = null,Object? nameEn = freezed,Object? city = freezed,Object? address = freezed,Object? phone = freezed,Object? licenceNo = freezed,Object? status = null,Object? isDemo = null,Object? logoMaxHeightMm = null,Object? activeLogo = freezed,Object? myRole = null,Object? createdAt = freezed,}) {
  return _then(Clinic(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: freezed == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,licenceNo: freezed == licenceNo ? _self.licenceNo : licenceNo // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,isDemo: null == isDemo ? _self.isDemo : isDemo // ignore: cast_nullable_to_non_nullable
as bool,logoMaxHeightMm: null == logoMaxHeightMm ? _self.logoMaxHeightMm : logoMaxHeightMm // ignore: cast_nullable_to_non_nullable
as int,activeLogo: freezed == activeLogo ? _self.activeLogo : activeLogo // ignore: cast_nullable_to_non_nullable
as ClinicLogo?,myRole: null == myRole ? _self.myRole : myRole // ignore: cast_nullable_to_non_nullable
as ClinicRole,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}
/// Create a copy of Clinic
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClinicLogoCopyWith<$Res>? get activeLogo {
    if (_self.activeLogo == null) {
    return null;
  }

  return $ClinicLogoCopyWith<$Res>(_self.activeLogo!, (value) {
    return _then(_self.copyWith(activeLogo: value));
  });
}
}


/// Adds pattern-matching-related methods to [Clinic].
extension ClinicPatterns on Clinic {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Clinic value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Clinic() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Clinic value)  $default,){
final _that = this;
switch (_that) {
case _Clinic():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Clinic value)?  $default,){
final _that = this;
switch (_that) {
case _Clinic() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String nameAr,  String? nameEn,  String? city,  String? address,  String? phone,  String? licenceNo,  String status,  bool isDemo,  int logoMaxHeightMm,  ClinicLogo? activeLogo,  ClinicRole myRole,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Clinic() when $default != null:
return $default(_that.id,_that.nameAr,_that.nameEn,_that.city,_that.address,_that.phone,_that.licenceNo,_that.status,_that.isDemo,_that.logoMaxHeightMm,_that.activeLogo,_that.myRole,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String nameAr,  String? nameEn,  String? city,  String? address,  String? phone,  String? licenceNo,  String status,  bool isDemo,  int logoMaxHeightMm,  ClinicLogo? activeLogo,  ClinicRole myRole,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _Clinic():
return $default(_that.id,_that.nameAr,_that.nameEn,_that.city,_that.address,_that.phone,_that.licenceNo,_that.status,_that.isDemo,_that.logoMaxHeightMm,_that.activeLogo,_that.myRole,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String nameAr,  String? nameEn,  String? city,  String? address,  String? phone,  String? licenceNo,  String status,  bool isDemo,  int logoMaxHeightMm,  ClinicLogo? activeLogo,  ClinicRole myRole,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _Clinic() when $default != null:
return $default(_that.id,_that.nameAr,_that.nameEn,_that.city,_that.address,_that.phone,_that.licenceNo,_that.status,_that.isDemo,_that.logoMaxHeightMm,_that.activeLogo,_that.myRole,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _Clinic extends Clinic {
  const _Clinic({required this.id, required this.nameAr, this.nameEn, this.city, this.address, this.phone, this.licenceNo, this.status = 'active', this.isDemo = false, this.logoMaxHeightMm = 18, this.activeLogo, this.myRole = ClinicRole.staff, this.createdAt}): super._();
  

@override final  String id;
@override final  String nameAr;
@override final  String? nameEn;
@override final  String? city;
@override final  String? address;
@override final  String? phone;
@override final  String? licenceNo;
@override@JsonKey() final  String status;
@override@JsonKey() final  bool isDemo;
@override@JsonKey() final  int logoMaxHeightMm;
@override final  ClinicLogo? activeLogo;
@override@JsonKey() final  ClinicRole myRole;
@override final  DateTime? createdAt;

/// Create a copy of Clinic
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ClinicCopyWith<_Clinic> get copyWith => __$ClinicCopyWithImpl<_Clinic>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Clinic&&(identical(other.id, id) || other.id == id)&&(identical(other.nameAr, nameAr) || other.nameAr == nameAr)&&(identical(other.nameEn, nameEn) || other.nameEn == nameEn)&&(identical(other.city, city) || other.city == city)&&(identical(other.address, address) || other.address == address)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.licenceNo, licenceNo) || other.licenceNo == licenceNo)&&(identical(other.status, status) || other.status == status)&&(identical(other.isDemo, isDemo) || other.isDemo == isDemo)&&(identical(other.logoMaxHeightMm, logoMaxHeightMm) || other.logoMaxHeightMm == logoMaxHeightMm)&&(identical(other.activeLogo, activeLogo) || other.activeLogo == activeLogo)&&(identical(other.myRole, myRole) || other.myRole == myRole)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,nameAr,nameEn,city,address,phone,licenceNo,status,isDemo,logoMaxHeightMm,activeLogo,myRole,createdAt);
}

@override
String toString() {
    return 'Clinic(id: $id, nameAr: $nameAr, nameEn: $nameEn, city: $city, address: $address, phone: $phone, licenceNo: $licenceNo, status: $status, isDemo: $isDemo, logoMaxHeightMm: $logoMaxHeightMm, activeLogo: $activeLogo, myRole: $myRole, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$ClinicCopyWith<$Res> implements $ClinicCopyWith<$Res> {
  factory _$ClinicCopyWith(_Clinic value, $Res Function(_Clinic) _then) = __$ClinicCopyWithImpl;
@override @useResult
$Res call({
 String id, String nameAr, String? nameEn, String? city, String? address, String? phone, String? licenceNo, String status, bool isDemo, int logoMaxHeightMm, ClinicLogo? activeLogo, ClinicRole myRole, DateTime? createdAt
});


@override $ClinicLogoCopyWith<$Res>? get activeLogo;

}
/// @nodoc
class __$ClinicCopyWithImpl<$Res>
    implements _$ClinicCopyWith<$Res> {
  __$ClinicCopyWithImpl(this._self, this._then);

  final _Clinic _self;
  final $Res Function(_Clinic) _then;

/// Create a copy of Clinic
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? nameAr = null,Object? nameEn = freezed,Object? city = freezed,Object? address = freezed,Object? phone = freezed,Object? licenceNo = freezed,Object? status = null,Object? isDemo = null,Object? logoMaxHeightMm = null,Object? activeLogo = freezed,Object? myRole = null,Object? createdAt = freezed,}) {
  return _then(_Clinic(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: freezed == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,licenceNo: freezed == licenceNo ? _self.licenceNo : licenceNo // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,isDemo: null == isDemo ? _self.isDemo : isDemo // ignore: cast_nullable_to_non_nullable
as bool,logoMaxHeightMm: null == logoMaxHeightMm ? _self.logoMaxHeightMm : logoMaxHeightMm // ignore: cast_nullable_to_non_nullable
as int,activeLogo: freezed == activeLogo ? _self.activeLogo : activeLogo // ignore: cast_nullable_to_non_nullable
as ClinicLogo?,myRole: null == myRole ? _self.myRole : myRole // ignore: cast_nullable_to_non_nullable
as ClinicRole,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

/// Create a copy of Clinic
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClinicLogoCopyWith<$Res>? get activeLogo {
    if (_self.activeLogo == null) {
    return null;
  }

  return $ClinicLogoCopyWith<$Res>(_self.activeLogo!, (value) {
    return _then(_self.copyWith(activeLogo: value));
  });
}
}

/// @nodoc
mixin _$ClinicDraft {

 String get nameAr; String? get nameEn; String? get city; String? get address; String? get phone; String? get licenceNo;
/// Create a copy of ClinicDraft
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ClinicDraftCopyWith<ClinicDraft> get copyWith => _$ClinicDraftCopyWithImpl<ClinicDraft>(this as ClinicDraft, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ClinicDraft;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ClinicDraft&&(identical(other.nameAr, _this.nameAr) || other.nameAr == _this.nameAr)&&(identical(other.nameEn, _this.nameEn) || other.nameEn == _this.nameEn)&&(identical(other.city, _this.city) || other.city == _this.city)&&(identical(other.address, _this.address) || other.address == _this.address)&&(identical(other.phone, _this.phone) || other.phone == _this.phone)&&(identical(other.licenceNo, _this.licenceNo) || other.licenceNo == _this.licenceNo));
}


@override
int get hashCode {
  final _this = this as ClinicDraft;
  return Object.hash(runtimeType,_this.nameAr,_this.nameEn,_this.city,_this.address,_this.phone,_this.licenceNo);
}

@override
String toString() {
  final _this = this as ClinicDraft;
  return 'ClinicDraft(nameAr: ${_this.nameAr}, nameEn: ${_this.nameEn}, city: ${_this.city}, address: ${_this.address}, phone: ${_this.phone}, licenceNo: ${_this.licenceNo})';
}


}

/// @nodoc
abstract mixin class $ClinicDraftCopyWith<$Res>  {
  factory $ClinicDraftCopyWith(ClinicDraft value, $Res Function(ClinicDraft) _then) = _$ClinicDraftCopyWithImpl;
@useResult
$Res call({
 String nameAr, String? nameEn, String? city, String? address, String? phone, String? licenceNo
});




}
/// @nodoc
class _$ClinicDraftCopyWithImpl<$Res>
    implements $ClinicDraftCopyWith<$Res> {
  _$ClinicDraftCopyWithImpl(this._self, this._then);

  final ClinicDraft _self;
  final $Res Function(ClinicDraft) _then;

/// Create a copy of ClinicDraft
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? nameAr = null,Object? nameEn = freezed,Object? city = freezed,Object? address = freezed,Object? phone = freezed,Object? licenceNo = freezed,}) {
  return _then(ClinicDraft(
nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: freezed == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,licenceNo: freezed == licenceNo ? _self.licenceNo : licenceNo // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [ClinicDraft].
extension ClinicDraftPatterns on ClinicDraft {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ClinicDraft value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ClinicDraft() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ClinicDraft value)  $default,){
final _that = this;
switch (_that) {
case _ClinicDraft():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ClinicDraft value)?  $default,){
final _that = this;
switch (_that) {
case _ClinicDraft() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String nameAr,  String? nameEn,  String? city,  String? address,  String? phone,  String? licenceNo)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ClinicDraft() when $default != null:
return $default(_that.nameAr,_that.nameEn,_that.city,_that.address,_that.phone,_that.licenceNo);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String nameAr,  String? nameEn,  String? city,  String? address,  String? phone,  String? licenceNo)  $default,) {final _that = this;
switch (_that) {
case _ClinicDraft():
return $default(_that.nameAr,_that.nameEn,_that.city,_that.address,_that.phone,_that.licenceNo);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String nameAr,  String? nameEn,  String? city,  String? address,  String? phone,  String? licenceNo)?  $default,) {final _that = this;
switch (_that) {
case _ClinicDraft() when $default != null:
return $default(_that.nameAr,_that.nameEn,_that.city,_that.address,_that.phone,_that.licenceNo);case _:
  return null;

}
}

}

/// @nodoc


class _ClinicDraft extends ClinicDraft {
  const _ClinicDraft({required this.nameAr, this.nameEn, this.city, this.address, this.phone, this.licenceNo}): super._();
  

@override final  String nameAr;
@override final  String? nameEn;
@override final  String? city;
@override final  String? address;
@override final  String? phone;
@override final  String? licenceNo;

/// Create a copy of ClinicDraft
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ClinicDraftCopyWith<_ClinicDraft> get copyWith => __$ClinicDraftCopyWithImpl<_ClinicDraft>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ClinicDraft&&(identical(other.nameAr, nameAr) || other.nameAr == nameAr)&&(identical(other.nameEn, nameEn) || other.nameEn == nameEn)&&(identical(other.city, city) || other.city == city)&&(identical(other.address, address) || other.address == address)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.licenceNo, licenceNo) || other.licenceNo == licenceNo));
}


@override
int get hashCode {
    return Object.hash(runtimeType,nameAr,nameEn,city,address,phone,licenceNo);
}

@override
String toString() {
    return 'ClinicDraft(nameAr: $nameAr, nameEn: $nameEn, city: $city, address: $address, phone: $phone, licenceNo: $licenceNo)';
}


}

/// @nodoc
abstract mixin class _$ClinicDraftCopyWith<$Res> implements $ClinicDraftCopyWith<$Res> {
  factory _$ClinicDraftCopyWith(_ClinicDraft value, $Res Function(_ClinicDraft) _then) = __$ClinicDraftCopyWithImpl;
@override @useResult
$Res call({
 String nameAr, String? nameEn, String? city, String? address, String? phone, String? licenceNo
});




}
/// @nodoc
class __$ClinicDraftCopyWithImpl<$Res>
    implements _$ClinicDraftCopyWith<$Res> {
  __$ClinicDraftCopyWithImpl(this._self, this._then);

  final _ClinicDraft _self;
  final $Res Function(_ClinicDraft) _then;

/// Create a copy of ClinicDraft
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? nameAr = null,Object? nameEn = freezed,Object? city = freezed,Object? address = freezed,Object? phone = freezed,Object? licenceNo = freezed,}) {
  return _then(_ClinicDraft(
nameAr: null == nameAr ? _self.nameAr : nameAr // ignore: cast_nullable_to_non_nullable
as String,nameEn: freezed == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,licenceNo: freezed == licenceNo ? _self.licenceNo : licenceNo // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$ContextDoctor {

 String get id; String get name; Set<StaffPermission> get permissions;
/// Create a copy of ContextDoctor
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ContextDoctorCopyWith<ContextDoctor> get copyWith => _$ContextDoctorCopyWithImpl<ContextDoctor>(this as ContextDoctor, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ContextDoctor;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ContextDoctor&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&const DeepCollectionEquality().equals(other.permissions, _this.permissions));
}


@override
int get hashCode {
  final _this = this as ContextDoctor;
  return Object.hash(runtimeType,_this.id,_this.name,const DeepCollectionEquality().hash(_this.permissions));
}

@override
String toString() {
  final _this = this as ContextDoctor;
  return 'ContextDoctor(id: ${_this.id}, name: ${_this.name}, permissions: ${_this.permissions})';
}


}

/// @nodoc
abstract mixin class $ContextDoctorCopyWith<$Res>  {
  factory $ContextDoctorCopyWith(ContextDoctor value, $Res Function(ContextDoctor) _then) = _$ContextDoctorCopyWithImpl;
@useResult
$Res call({
 String id, String name, Set<StaffPermission> permissions
});




}
/// @nodoc
class _$ContextDoctorCopyWithImpl<$Res>
    implements $ContextDoctorCopyWith<$Res> {
  _$ContextDoctorCopyWithImpl(this._self, this._then);

  final ContextDoctor _self;
  final $Res Function(ContextDoctor) _then;

/// Create a copy of ContextDoctor
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? permissions = null,}) {
  return _then(ContextDoctor(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,permissions: null == permissions ? _self.permissions : permissions // ignore: cast_nullable_to_non_nullable
as Set<StaffPermission>,
  ));
}

}


/// Adds pattern-matching-related methods to [ContextDoctor].
extension ContextDoctorPatterns on ContextDoctor {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ContextDoctor value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ContextDoctor() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ContextDoctor value)  $default,){
final _that = this;
switch (_that) {
case _ContextDoctor():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ContextDoctor value)?  $default,){
final _that = this;
switch (_that) {
case _ContextDoctor() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  Set<StaffPermission> permissions)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ContextDoctor() when $default != null:
return $default(_that.id,_that.name,_that.permissions);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  Set<StaffPermission> permissions)  $default,) {final _that = this;
switch (_that) {
case _ContextDoctor():
return $default(_that.id,_that.name,_that.permissions);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  Set<StaffPermission> permissions)?  $default,) {final _that = this;
switch (_that) {
case _ContextDoctor() when $default != null:
return $default(_that.id,_that.name,_that.permissions);case _:
  return null;

}
}

}

/// @nodoc


class _ContextDoctor implements ContextDoctor {
  const _ContextDoctor({required this.id, required this.name,  Set<StaffPermission> permissions = const <StaffPermission>{}}): _permissions = permissions;
  

@override final  String id;
@override final  String name;
 final  Set<StaffPermission> _permissions;
@override@JsonKey() Set<StaffPermission> get permissions {
  if (_permissions is EqualUnmodifiableSetView) return _permissions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_permissions);
}


/// Create a copy of ContextDoctor
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ContextDoctorCopyWith<_ContextDoctor> get copyWith => __$ContextDoctorCopyWithImpl<_ContextDoctor>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ContextDoctor&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&const DeepCollectionEquality().equals(other.permissions, _permissions));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,const DeepCollectionEquality().hash(_permissions));
}

@override
String toString() {
    return 'ContextDoctor(id: $id, name: $name, permissions: $permissions)';
}


}

/// @nodoc
abstract mixin class _$ContextDoctorCopyWith<$Res> implements $ContextDoctorCopyWith<$Res> {
  factory _$ContextDoctorCopyWith(_ContextDoctor value, $Res Function(_ContextDoctor) _then) = __$ContextDoctorCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, Set<StaffPermission> permissions
});




}
/// @nodoc
class __$ContextDoctorCopyWithImpl<$Res>
    implements _$ContextDoctorCopyWith<$Res> {
  __$ContextDoctorCopyWithImpl(this._self, this._then);

  final _ContextDoctor _self;
  final $Res Function(_ContextDoctor) _then;

/// Create a copy of ContextDoctor
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? permissions = null,}) {
  return _then(_ContextDoctor(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,permissions: null == permissions ? _self._permissions : permissions // ignore: cast_nullable_to_non_nullable
as Set<StaffPermission>,
  ));
}


}

/// @nodoc
mixin _$ClinicAccess {

 Clinic get clinic; List<ContextDoctor> get doctors;
/// Create a copy of ClinicAccess
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ClinicAccessCopyWith<ClinicAccess> get copyWith => _$ClinicAccessCopyWithImpl<ClinicAccess>(this as ClinicAccess, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ClinicAccess;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ClinicAccess&&(identical(other.clinic, _this.clinic) || other.clinic == _this.clinic)&&const DeepCollectionEquality().equals(other.doctors, _this.doctors));
}


@override
int get hashCode {
  final _this = this as ClinicAccess;
  return Object.hash(runtimeType,_this.clinic,const DeepCollectionEquality().hash(_this.doctors));
}

@override
String toString() {
  final _this = this as ClinicAccess;
  return 'ClinicAccess(clinic: ${_this.clinic}, doctors: ${_this.doctors})';
}


}

/// @nodoc
abstract mixin class $ClinicAccessCopyWith<$Res>  {
  factory $ClinicAccessCopyWith(ClinicAccess value, $Res Function(ClinicAccess) _then) = _$ClinicAccessCopyWithImpl;
@useResult
$Res call({
 Clinic clinic, List<ContextDoctor> doctors
});


$ClinicCopyWith<$Res> get clinic;

}
/// @nodoc
class _$ClinicAccessCopyWithImpl<$Res>
    implements $ClinicAccessCopyWith<$Res> {
  _$ClinicAccessCopyWithImpl(this._self, this._then);

  final ClinicAccess _self;
  final $Res Function(ClinicAccess) _then;

/// Create a copy of ClinicAccess
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? clinic = null,Object? doctors = null,}) {
  return _then(ClinicAccess(
clinic: null == clinic ? _self.clinic : clinic // ignore: cast_nullable_to_non_nullable
as Clinic,doctors: null == doctors ? _self.doctors : doctors // ignore: cast_nullable_to_non_nullable
as List<ContextDoctor>,
  ));
}
/// Create a copy of ClinicAccess
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClinicCopyWith<$Res> get clinic {
  
  return $ClinicCopyWith<$Res>(_self.clinic, (value) {
    return _then(_self.copyWith(clinic: value));
  });
}
}


/// Adds pattern-matching-related methods to [ClinicAccess].
extension ClinicAccessPatterns on ClinicAccess {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ClinicAccess value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ClinicAccess() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ClinicAccess value)  $default,){
final _that = this;
switch (_that) {
case _ClinicAccess():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ClinicAccess value)?  $default,){
final _that = this;
switch (_that) {
case _ClinicAccess() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Clinic clinic,  List<ContextDoctor> doctors)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ClinicAccess() when $default != null:
return $default(_that.clinic,_that.doctors);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Clinic clinic,  List<ContextDoctor> doctors)  $default,) {final _that = this;
switch (_that) {
case _ClinicAccess():
return $default(_that.clinic,_that.doctors);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Clinic clinic,  List<ContextDoctor> doctors)?  $default,) {final _that = this;
switch (_that) {
case _ClinicAccess() when $default != null:
return $default(_that.clinic,_that.doctors);case _:
  return null;

}
}

}

/// @nodoc


class _ClinicAccess implements ClinicAccess {
  const _ClinicAccess({required this.clinic,  List<ContextDoctor> doctors = const <ContextDoctor>[]}): _doctors = doctors;
  

@override final  Clinic clinic;
 final  List<ContextDoctor> _doctors;
@override@JsonKey() List<ContextDoctor> get doctors {
  if (_doctors is EqualUnmodifiableListView) return _doctors;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_doctors);
}


/// Create a copy of ClinicAccess
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ClinicAccessCopyWith<_ClinicAccess> get copyWith => __$ClinicAccessCopyWithImpl<_ClinicAccess>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ClinicAccess&&(identical(other.clinic, clinic) || other.clinic == clinic)&&const DeepCollectionEquality().equals(other.doctors, _doctors));
}


@override
int get hashCode {
    return Object.hash(runtimeType,clinic,const DeepCollectionEquality().hash(_doctors));
}

@override
String toString() {
    return 'ClinicAccess(clinic: $clinic, doctors: $doctors)';
}


}

/// @nodoc
abstract mixin class _$ClinicAccessCopyWith<$Res> implements $ClinicAccessCopyWith<$Res> {
  factory _$ClinicAccessCopyWith(_ClinicAccess value, $Res Function(_ClinicAccess) _then) = __$ClinicAccessCopyWithImpl;
@override @useResult
$Res call({
 Clinic clinic, List<ContextDoctor> doctors
});


@override $ClinicCopyWith<$Res> get clinic;

}
/// @nodoc
class __$ClinicAccessCopyWithImpl<$Res>
    implements _$ClinicAccessCopyWith<$Res> {
  __$ClinicAccessCopyWithImpl(this._self, this._then);

  final _ClinicAccess _self;
  final $Res Function(_ClinicAccess) _then;

/// Create a copy of ClinicAccess
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? clinic = null,Object? doctors = null,}) {
  return _then(_ClinicAccess(
clinic: null == clinic ? _self.clinic : clinic // ignore: cast_nullable_to_non_nullable
as Clinic,doctors: null == doctors ? _self._doctors : doctors // ignore: cast_nullable_to_non_nullable
as List<ContextDoctor>,
  ));
}

/// Create a copy of ClinicAccess
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClinicCopyWith<$Res> get clinic {
  
  return $ClinicCopyWith<$Res>(_self.clinic, (value) {
    return _then(_self.copyWith(clinic: value));
  });
}
}

/// @nodoc
mixin _$ClinicContext {

 bool get isStaff; List<ClinicAccess> get clinics;
/// Create a copy of ClinicContext
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ClinicContextCopyWith<ClinicContext> get copyWith => _$ClinicContextCopyWithImpl<ClinicContext>(this as ClinicContext, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ClinicContext;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ClinicContext&&(identical(other.isStaff, _this.isStaff) || other.isStaff == _this.isStaff)&&const DeepCollectionEquality().equals(other.clinics, _this.clinics));
}


@override
int get hashCode {
  final _this = this as ClinicContext;
  return Object.hash(runtimeType,_this.isStaff,const DeepCollectionEquality().hash(_this.clinics));
}

@override
String toString() {
  final _this = this as ClinicContext;
  return 'ClinicContext(isStaff: ${_this.isStaff}, clinics: ${_this.clinics})';
}


}

/// @nodoc
abstract mixin class $ClinicContextCopyWith<$Res>  {
  factory $ClinicContextCopyWith(ClinicContext value, $Res Function(ClinicContext) _then) = _$ClinicContextCopyWithImpl;
@useResult
$Res call({
 bool isStaff, List<ClinicAccess> clinics
});




}
/// @nodoc
class _$ClinicContextCopyWithImpl<$Res>
    implements $ClinicContextCopyWith<$Res> {
  _$ClinicContextCopyWithImpl(this._self, this._then);

  final ClinicContext _self;
  final $Res Function(ClinicContext) _then;

/// Create a copy of ClinicContext
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? isStaff = null,Object? clinics = null,}) {
  return _then(ClinicContext(
isStaff: null == isStaff ? _self.isStaff : isStaff // ignore: cast_nullable_to_non_nullable
as bool,clinics: null == clinics ? _self.clinics : clinics // ignore: cast_nullable_to_non_nullable
as List<ClinicAccess>,
  ));
}

}


/// Adds pattern-matching-related methods to [ClinicContext].
extension ClinicContextPatterns on ClinicContext {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ClinicContext value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ClinicContext() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ClinicContext value)  $default,){
final _that = this;
switch (_that) {
case _ClinicContext():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ClinicContext value)?  $default,){
final _that = this;
switch (_that) {
case _ClinicContext() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool isStaff,  List<ClinicAccess> clinics)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ClinicContext() when $default != null:
return $default(_that.isStaff,_that.clinics);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool isStaff,  List<ClinicAccess> clinics)  $default,) {final _that = this;
switch (_that) {
case _ClinicContext():
return $default(_that.isStaff,_that.clinics);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool isStaff,  List<ClinicAccess> clinics)?  $default,) {final _that = this;
switch (_that) {
case _ClinicContext() when $default != null:
return $default(_that.isStaff,_that.clinics);case _:
  return null;

}
}

}

/// @nodoc


class _ClinicContext extends ClinicContext {
  const _ClinicContext({required this.isStaff,  List<ClinicAccess> clinics = const <ClinicAccess>[]}): _clinics = clinics,super._();
  

@override final  bool isStaff;
 final  List<ClinicAccess> _clinics;
@override@JsonKey() List<ClinicAccess> get clinics {
  if (_clinics is EqualUnmodifiableListView) return _clinics;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_clinics);
}


/// Create a copy of ClinicContext
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ClinicContextCopyWith<_ClinicContext> get copyWith => __$ClinicContextCopyWithImpl<_ClinicContext>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ClinicContext&&(identical(other.isStaff, isStaff) || other.isStaff == isStaff)&&const DeepCollectionEquality().equals(other.clinics, _clinics));
}


@override
int get hashCode {
    return Object.hash(runtimeType,isStaff,const DeepCollectionEquality().hash(_clinics));
}

@override
String toString() {
    return 'ClinicContext(isStaff: $isStaff, clinics: $clinics)';
}


}

/// @nodoc
abstract mixin class _$ClinicContextCopyWith<$Res> implements $ClinicContextCopyWith<$Res> {
  factory _$ClinicContextCopyWith(_ClinicContext value, $Res Function(_ClinicContext) _then) = __$ClinicContextCopyWithImpl;
@override @useResult
$Res call({
 bool isStaff, List<ClinicAccess> clinics
});




}
/// @nodoc
class __$ClinicContextCopyWithImpl<$Res>
    implements _$ClinicContextCopyWith<$Res> {
  __$ClinicContextCopyWithImpl(this._self, this._then);

  final _ClinicContext _self;
  final $Res Function(_ClinicContext) _then;

/// Create a copy of ClinicContext
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? isStaff = null,Object? clinics = null,}) {
  return _then(_ClinicContext(
isStaff: null == isStaff ? _self.isStaff : isStaff // ignore: cast_nullable_to_non_nullable
as bool,clinics: null == clinics ? _self._clinics : clinics // ignore: cast_nullable_to_non_nullable
as List<ClinicAccess>,
  ));
}


}

/// @nodoc
mixin _$ClinicMember {

 String get id; String get userId; String get name; String? get phoneLast4; String? get email; ClinicRole get role; MemberStatus get status; String? get invitedBy; DateTime? get createdAt;
/// Create a copy of ClinicMember
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ClinicMemberCopyWith<ClinicMember> get copyWith => _$ClinicMemberCopyWithImpl<ClinicMember>(this as ClinicMember, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ClinicMember;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ClinicMember&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.userId, _this.userId) || other.userId == _this.userId)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.phoneLast4, _this.phoneLast4) || other.phoneLast4 == _this.phoneLast4)&&(identical(other.email, _this.email) || other.email == _this.email)&&(identical(other.role, _this.role) || other.role == _this.role)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.invitedBy, _this.invitedBy) || other.invitedBy == _this.invitedBy)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as ClinicMember;
  return Object.hash(runtimeType,_this.id,_this.userId,_this.name,_this.phoneLast4,_this.email,_this.role,_this.status,_this.invitedBy,_this.createdAt);
}

@override
String toString() {
  final _this = this as ClinicMember;
  return 'ClinicMember(id: ${_this.id}, userId: ${_this.userId}, name: ${_this.name}, phoneLast4: ${_this.phoneLast4}, email: ${_this.email}, role: ${_this.role}, status: ${_this.status}, invitedBy: ${_this.invitedBy}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $ClinicMemberCopyWith<$Res>  {
  factory $ClinicMemberCopyWith(ClinicMember value, $Res Function(ClinicMember) _then) = _$ClinicMemberCopyWithImpl;
@useResult
$Res call({
 String id, String userId, String name, String? phoneLast4, String? email, ClinicRole role, MemberStatus status, String? invitedBy, DateTime? createdAt
});




}
/// @nodoc
class _$ClinicMemberCopyWithImpl<$Res>
    implements $ClinicMemberCopyWith<$Res> {
  _$ClinicMemberCopyWithImpl(this._self, this._then);

  final ClinicMember _self;
  final $Res Function(ClinicMember) _then;

/// Create a copy of ClinicMember
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? userId = null,Object? name = null,Object? phoneLast4 = freezed,Object? email = freezed,Object? role = null,Object? status = null,Object? invitedBy = freezed,Object? createdAt = freezed,}) {
  return _then(ClinicMember(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,phoneLast4: freezed == phoneLast4 ? _self.phoneLast4 : phoneLast4 // ignore: cast_nullable_to_non_nullable
as String?,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ClinicRole,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as MemberStatus,invitedBy: freezed == invitedBy ? _self.invitedBy : invitedBy // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [ClinicMember].
extension ClinicMemberPatterns on ClinicMember {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ClinicMember value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ClinicMember() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ClinicMember value)  $default,){
final _that = this;
switch (_that) {
case _ClinicMember():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ClinicMember value)?  $default,){
final _that = this;
switch (_that) {
case _ClinicMember() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String userId,  String name,  String? phoneLast4,  String? email,  ClinicRole role,  MemberStatus status,  String? invitedBy,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ClinicMember() when $default != null:
return $default(_that.id,_that.userId,_that.name,_that.phoneLast4,_that.email,_that.role,_that.status,_that.invitedBy,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String userId,  String name,  String? phoneLast4,  String? email,  ClinicRole role,  MemberStatus status,  String? invitedBy,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _ClinicMember():
return $default(_that.id,_that.userId,_that.name,_that.phoneLast4,_that.email,_that.role,_that.status,_that.invitedBy,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String userId,  String name,  String? phoneLast4,  String? email,  ClinicRole role,  MemberStatus status,  String? invitedBy,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _ClinicMember() when $default != null:
return $default(_that.id,_that.userId,_that.name,_that.phoneLast4,_that.email,_that.role,_that.status,_that.invitedBy,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _ClinicMember implements ClinicMember {
  const _ClinicMember({required this.id, required this.userId, required this.name, this.phoneLast4, this.email, required this.role, required this.status, this.invitedBy, this.createdAt});
  

@override final  String id;
@override final  String userId;
@override final  String name;
@override final  String? phoneLast4;
@override final  String? email;
@override final  ClinicRole role;
@override final  MemberStatus status;
@override final  String? invitedBy;
@override final  DateTime? createdAt;

/// Create a copy of ClinicMember
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ClinicMemberCopyWith<_ClinicMember> get copyWith => __$ClinicMemberCopyWithImpl<_ClinicMember>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ClinicMember&&(identical(other.id, id) || other.id == id)&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.name, name) || other.name == name)&&(identical(other.phoneLast4, phoneLast4) || other.phoneLast4 == phoneLast4)&&(identical(other.email, email) || other.email == email)&&(identical(other.role, role) || other.role == role)&&(identical(other.status, status) || other.status == status)&&(identical(other.invitedBy, invitedBy) || other.invitedBy == invitedBy)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,userId,name,phoneLast4,email,role,status,invitedBy,createdAt);
}

@override
String toString() {
    return 'ClinicMember(id: $id, userId: $userId, name: $name, phoneLast4: $phoneLast4, email: $email, role: $role, status: $status, invitedBy: $invitedBy, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$ClinicMemberCopyWith<$Res> implements $ClinicMemberCopyWith<$Res> {
  factory _$ClinicMemberCopyWith(_ClinicMember value, $Res Function(_ClinicMember) _then) = __$ClinicMemberCopyWithImpl;
@override @useResult
$Res call({
 String id, String userId, String name, String? phoneLast4, String? email, ClinicRole role, MemberStatus status, String? invitedBy, DateTime? createdAt
});




}
/// @nodoc
class __$ClinicMemberCopyWithImpl<$Res>
    implements _$ClinicMemberCopyWith<$Res> {
  __$ClinicMemberCopyWithImpl(this._self, this._then);

  final _ClinicMember _self;
  final $Res Function(_ClinicMember) _then;

/// Create a copy of ClinicMember
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? userId = null,Object? name = null,Object? phoneLast4 = freezed,Object? email = freezed,Object? role = null,Object? status = null,Object? invitedBy = freezed,Object? createdAt = freezed,}) {
  return _then(_ClinicMember(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,phoneLast4: freezed == phoneLast4 ? _self.phoneLast4 : phoneLast4 // ignore: cast_nullable_to_non_nullable
as String?,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ClinicRole,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as MemberStatus,invitedBy: freezed == invitedBy ? _self.invitedBy : invitedBy // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$AccessCode {

 String get code; DateTime? get expiresAt;
/// Create a copy of AccessCode
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AccessCodeCopyWith<AccessCode> get copyWith => _$AccessCodeCopyWithImpl<AccessCode>(this as AccessCode, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AccessCode;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AccessCode&&(identical(other.code, _this.code) || other.code == _this.code)&&(identical(other.expiresAt, _this.expiresAt) || other.expiresAt == _this.expiresAt));
}


@override
int get hashCode {
  final _this = this as AccessCode;
  return Object.hash(runtimeType,_this.code,_this.expiresAt);
}

@override
String toString() {
  final _this = this as AccessCode;
  return 'AccessCode(code: ${_this.code}, expiresAt: ${_this.expiresAt})';
}


}

/// @nodoc
abstract mixin class $AccessCodeCopyWith<$Res>  {
  factory $AccessCodeCopyWith(AccessCode value, $Res Function(AccessCode) _then) = _$AccessCodeCopyWithImpl;
@useResult
$Res call({
 String code, DateTime? expiresAt
});




}
/// @nodoc
class _$AccessCodeCopyWithImpl<$Res>
    implements $AccessCodeCopyWith<$Res> {
  _$AccessCodeCopyWithImpl(this._self, this._then);

  final AccessCode _self;
  final $Res Function(AccessCode) _then;

/// Create a copy of AccessCode
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? code = null,Object? expiresAt = freezed,}) {
  return _then(AccessCode(
code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,expiresAt: freezed == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [AccessCode].
extension AccessCodePatterns on AccessCode {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AccessCode value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AccessCode() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AccessCode value)  $default,){
final _that = this;
switch (_that) {
case _AccessCode():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AccessCode value)?  $default,){
final _that = this;
switch (_that) {
case _AccessCode() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String code,  DateTime? expiresAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AccessCode() when $default != null:
return $default(_that.code,_that.expiresAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String code,  DateTime? expiresAt)  $default,) {final _that = this;
switch (_that) {
case _AccessCode():
return $default(_that.code,_that.expiresAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String code,  DateTime? expiresAt)?  $default,) {final _that = this;
switch (_that) {
case _AccessCode() when $default != null:
return $default(_that.code,_that.expiresAt);case _:
  return null;

}
}

}

/// @nodoc


class _AccessCode implements AccessCode {
  const _AccessCode({required this.code, this.expiresAt});
  

@override final  String code;
@override final  DateTime? expiresAt;

/// Create a copy of AccessCode
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AccessCodeCopyWith<_AccessCode> get copyWith => __$AccessCodeCopyWithImpl<_AccessCode>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AccessCode&&(identical(other.code, code) || other.code == code)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,code,expiresAt);
}

@override
String toString() {
    return 'AccessCode(code: $code, expiresAt: $expiresAt)';
}


}

/// @nodoc
abstract mixin class _$AccessCodeCopyWith<$Res> implements $AccessCodeCopyWith<$Res> {
  factory _$AccessCodeCopyWith(_AccessCode value, $Res Function(_AccessCode) _then) = __$AccessCodeCopyWithImpl;
@override @useResult
$Res call({
 String code, DateTime? expiresAt
});




}
/// @nodoc
class __$AccessCodeCopyWithImpl<$Res>
    implements _$AccessCodeCopyWith<$Res> {
  __$AccessCodeCopyWithImpl(this._self, this._then);

  final _AccessCode _self;
  final $Res Function(_AccessCode) _then;

/// Create a copy of AccessCode
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? code = null,Object? expiresAt = freezed,}) {
  return _then(_AccessCode(
code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,expiresAt: freezed == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$StaffInvite {

 ClinicMember get member; AccessCode get code;
/// Create a copy of StaffInvite
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StaffInviteCopyWith<StaffInvite> get copyWith => _$StaffInviteCopyWithImpl<StaffInvite>(this as StaffInvite, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as StaffInvite;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StaffInvite&&(identical(other.member, _this.member) || other.member == _this.member)&&(identical(other.code, _this.code) || other.code == _this.code));
}


@override
int get hashCode {
  final _this = this as StaffInvite;
  return Object.hash(runtimeType,_this.member,_this.code);
}

@override
String toString() {
  final _this = this as StaffInvite;
  return 'StaffInvite(member: ${_this.member}, code: ${_this.code})';
}


}

/// @nodoc
abstract mixin class $StaffInviteCopyWith<$Res>  {
  factory $StaffInviteCopyWith(StaffInvite value, $Res Function(StaffInvite) _then) = _$StaffInviteCopyWithImpl;
@useResult
$Res call({
 ClinicMember member, AccessCode code
});


$ClinicMemberCopyWith<$Res> get member;$AccessCodeCopyWith<$Res> get code;

}
/// @nodoc
class _$StaffInviteCopyWithImpl<$Res>
    implements $StaffInviteCopyWith<$Res> {
  _$StaffInviteCopyWithImpl(this._self, this._then);

  final StaffInvite _self;
  final $Res Function(StaffInvite) _then;

/// Create a copy of StaffInvite
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? member = null,Object? code = null,}) {
  return _then(StaffInvite(
member: null == member ? _self.member : member // ignore: cast_nullable_to_non_nullable
as ClinicMember,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as AccessCode,
  ));
}
/// Create a copy of StaffInvite
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClinicMemberCopyWith<$Res> get member {
  
  return $ClinicMemberCopyWith<$Res>(_self.member, (value) {
    return _then(_self.copyWith(member: value));
  });
}/// Create a copy of StaffInvite
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AccessCodeCopyWith<$Res> get code {
  
  return $AccessCodeCopyWith<$Res>(_self.code, (value) {
    return _then(_self.copyWith(code: value));
  });
}
}


/// Adds pattern-matching-related methods to [StaffInvite].
extension StaffInvitePatterns on StaffInvite {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StaffInvite value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StaffInvite() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StaffInvite value)  $default,){
final _that = this;
switch (_that) {
case _StaffInvite():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StaffInvite value)?  $default,){
final _that = this;
switch (_that) {
case _StaffInvite() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ClinicMember member,  AccessCode code)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StaffInvite() when $default != null:
return $default(_that.member,_that.code);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ClinicMember member,  AccessCode code)  $default,) {final _that = this;
switch (_that) {
case _StaffInvite():
return $default(_that.member,_that.code);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ClinicMember member,  AccessCode code)?  $default,) {final _that = this;
switch (_that) {
case _StaffInvite() when $default != null:
return $default(_that.member,_that.code);case _:
  return null;

}
}

}

/// @nodoc


class _StaffInvite implements StaffInvite {
  const _StaffInvite({required this.member, required this.code});
  

@override final  ClinicMember member;
@override final  AccessCode code;

/// Create a copy of StaffInvite
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StaffInviteCopyWith<_StaffInvite> get copyWith => __$StaffInviteCopyWithImpl<_StaffInvite>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _StaffInvite&&(identical(other.member, member) || other.member == member)&&(identical(other.code, code) || other.code == code));
}


@override
int get hashCode {
    return Object.hash(runtimeType,member,code);
}

@override
String toString() {
    return 'StaffInvite(member: $member, code: $code)';
}


}

/// @nodoc
abstract mixin class _$StaffInviteCopyWith<$Res> implements $StaffInviteCopyWith<$Res> {
  factory _$StaffInviteCopyWith(_StaffInvite value, $Res Function(_StaffInvite) _then) = __$StaffInviteCopyWithImpl;
@override @useResult
$Res call({
 ClinicMember member, AccessCode code
});


@override $ClinicMemberCopyWith<$Res> get member;@override $AccessCodeCopyWith<$Res> get code;

}
/// @nodoc
class __$StaffInviteCopyWithImpl<$Res>
    implements _$StaffInviteCopyWith<$Res> {
  __$StaffInviteCopyWithImpl(this._self, this._then);

  final _StaffInvite _self;
  final $Res Function(_StaffInvite) _then;

/// Create a copy of StaffInvite
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? member = null,Object? code = null,}) {
  return _then(_StaffInvite(
member: null == member ? _self.member : member // ignore: cast_nullable_to_non_nullable
as ClinicMember,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as AccessCode,
  ));
}

/// Create a copy of StaffInvite
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClinicMemberCopyWith<$Res> get member {
  
  return $ClinicMemberCopyWith<$Res>(_self.member, (value) {
    return _then(_self.copyWith(member: value));
  });
}/// Create a copy of StaffInvite
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AccessCodeCopyWith<$Res> get code {
  
  return $AccessCodeCopyWith<$Res>(_self.code, (value) {
    return _then(_self.copyWith(code: value));
  });
}
}

/// @nodoc
mixin _$StaffGrant {

 String get id; String get doctorUserId; String get staffUserId; Set<StaffPermission> get permissions; String? get grantedBy; DateTime? get createdAt;
/// Create a copy of StaffGrant
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StaffGrantCopyWith<StaffGrant> get copyWith => _$StaffGrantCopyWithImpl<StaffGrant>(this as StaffGrant, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as StaffGrant;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StaffGrant&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.doctorUserId, _this.doctorUserId) || other.doctorUserId == _this.doctorUserId)&&(identical(other.staffUserId, _this.staffUserId) || other.staffUserId == _this.staffUserId)&&const DeepCollectionEquality().equals(other.permissions, _this.permissions)&&(identical(other.grantedBy, _this.grantedBy) || other.grantedBy == _this.grantedBy)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}


@override
int get hashCode {
  final _this = this as StaffGrant;
  return Object.hash(runtimeType,_this.id,_this.doctorUserId,_this.staffUserId,const DeepCollectionEquality().hash(_this.permissions),_this.grantedBy,_this.createdAt);
}

@override
String toString() {
  final _this = this as StaffGrant;
  return 'StaffGrant(id: ${_this.id}, doctorUserId: ${_this.doctorUserId}, staffUserId: ${_this.staffUserId}, permissions: ${_this.permissions}, grantedBy: ${_this.grantedBy}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $StaffGrantCopyWith<$Res>  {
  factory $StaffGrantCopyWith(StaffGrant value, $Res Function(StaffGrant) _then) = _$StaffGrantCopyWithImpl;
@useResult
$Res call({
 String id, String doctorUserId, String staffUserId, Set<StaffPermission> permissions, String? grantedBy, DateTime? createdAt
});




}
/// @nodoc
class _$StaffGrantCopyWithImpl<$Res>
    implements $StaffGrantCopyWith<$Res> {
  _$StaffGrantCopyWithImpl(this._self, this._then);

  final StaffGrant _self;
  final $Res Function(StaffGrant) _then;

/// Create a copy of StaffGrant
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? doctorUserId = null,Object? staffUserId = null,Object? permissions = null,Object? grantedBy = freezed,Object? createdAt = freezed,}) {
  return _then(StaffGrant(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,doctorUserId: null == doctorUserId ? _self.doctorUserId : doctorUserId // ignore: cast_nullable_to_non_nullable
as String,staffUserId: null == staffUserId ? _self.staffUserId : staffUserId // ignore: cast_nullable_to_non_nullable
as String,permissions: null == permissions ? _self.permissions : permissions // ignore: cast_nullable_to_non_nullable
as Set<StaffPermission>,grantedBy: freezed == grantedBy ? _self.grantedBy : grantedBy // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [StaffGrant].
extension StaffGrantPatterns on StaffGrant {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StaffGrant value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StaffGrant() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StaffGrant value)  $default,){
final _that = this;
switch (_that) {
case _StaffGrant():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StaffGrant value)?  $default,){
final _that = this;
switch (_that) {
case _StaffGrant() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String doctorUserId,  String staffUserId,  Set<StaffPermission> permissions,  String? grantedBy,  DateTime? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StaffGrant() when $default != null:
return $default(_that.id,_that.doctorUserId,_that.staffUserId,_that.permissions,_that.grantedBy,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String doctorUserId,  String staffUserId,  Set<StaffPermission> permissions,  String? grantedBy,  DateTime? createdAt)  $default,) {final _that = this;
switch (_that) {
case _StaffGrant():
return $default(_that.id,_that.doctorUserId,_that.staffUserId,_that.permissions,_that.grantedBy,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String doctorUserId,  String staffUserId,  Set<StaffPermission> permissions,  String? grantedBy,  DateTime? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _StaffGrant() when $default != null:
return $default(_that.id,_that.doctorUserId,_that.staffUserId,_that.permissions,_that.grantedBy,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc


class _StaffGrant implements StaffGrant {
  const _StaffGrant({required this.id, required this.doctorUserId, required this.staffUserId, required  Set<StaffPermission> permissions, this.grantedBy, this.createdAt}): _permissions = permissions;
  

@override final  String id;
@override final  String doctorUserId;
@override final  String staffUserId;
 final  Set<StaffPermission> _permissions;
@override Set<StaffPermission> get permissions {
  if (_permissions is EqualUnmodifiableSetView) return _permissions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_permissions);
}

@override final  String? grantedBy;
@override final  DateTime? createdAt;

/// Create a copy of StaffGrant
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StaffGrantCopyWith<_StaffGrant> get copyWith => __$StaffGrantCopyWithImpl<_StaffGrant>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _StaffGrant&&(identical(other.id, id) || other.id == id)&&(identical(other.doctorUserId, doctorUserId) || other.doctorUserId == doctorUserId)&&(identical(other.staffUserId, staffUserId) || other.staffUserId == staffUserId)&&const DeepCollectionEquality().equals(other.permissions, _permissions)&&(identical(other.grantedBy, grantedBy) || other.grantedBy == grantedBy)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,doctorUserId,staffUserId,const DeepCollectionEquality().hash(_permissions),grantedBy,createdAt);
}

@override
String toString() {
    return 'StaffGrant(id: $id, doctorUserId: $doctorUserId, staffUserId: $staffUserId, permissions: $permissions, grantedBy: $grantedBy, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$StaffGrantCopyWith<$Res> implements $StaffGrantCopyWith<$Res> {
  factory _$StaffGrantCopyWith(_StaffGrant value, $Res Function(_StaffGrant) _then) = __$StaffGrantCopyWithImpl;
@override @useResult
$Res call({
 String id, String doctorUserId, String staffUserId, Set<StaffPermission> permissions, String? grantedBy, DateTime? createdAt
});




}
/// @nodoc
class __$StaffGrantCopyWithImpl<$Res>
    implements _$StaffGrantCopyWith<$Res> {
  __$StaffGrantCopyWithImpl(this._self, this._then);

  final _StaffGrant _self;
  final $Res Function(_StaffGrant) _then;

/// Create a copy of StaffGrant
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? doctorUserId = null,Object? staffUserId = null,Object? permissions = null,Object? grantedBy = freezed,Object? createdAt = freezed,}) {
  return _then(_StaffGrant(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,doctorUserId: null == doctorUserId ? _self.doctorUserId : doctorUserId // ignore: cast_nullable_to_non_nullable
as String,staffUserId: null == staffUserId ? _self.staffUserId : staffUserId // ignore: cast_nullable_to_non_nullable
as String,permissions: null == permissions ? _self._permissions : permissions // ignore: cast_nullable_to_non_nullable
as Set<StaffPermission>,grantedBy: freezed == grantedBy ? _self.grantedBy : grantedBy // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$ClinicBranding {

 List<ClinicLogo> get logos; String? get activeLogoId; int get logoMaxHeightMm;
/// Create a copy of ClinicBranding
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ClinicBrandingCopyWith<ClinicBranding> get copyWith => _$ClinicBrandingCopyWithImpl<ClinicBranding>(this as ClinicBranding, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ClinicBranding;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ClinicBranding&&const DeepCollectionEquality().equals(other.logos, _this.logos)&&(identical(other.activeLogoId, _this.activeLogoId) || other.activeLogoId == _this.activeLogoId)&&(identical(other.logoMaxHeightMm, _this.logoMaxHeightMm) || other.logoMaxHeightMm == _this.logoMaxHeightMm));
}


@override
int get hashCode {
  final _this = this as ClinicBranding;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.logos),_this.activeLogoId,_this.logoMaxHeightMm);
}

@override
String toString() {
  final _this = this as ClinicBranding;
  return 'ClinicBranding(logos: ${_this.logos}, activeLogoId: ${_this.activeLogoId}, logoMaxHeightMm: ${_this.logoMaxHeightMm})';
}


}

/// @nodoc
abstract mixin class $ClinicBrandingCopyWith<$Res>  {
  factory $ClinicBrandingCopyWith(ClinicBranding value, $Res Function(ClinicBranding) _then) = _$ClinicBrandingCopyWithImpl;
@useResult
$Res call({
 List<ClinicLogo> logos, String? activeLogoId, int logoMaxHeightMm
});




}
/// @nodoc
class _$ClinicBrandingCopyWithImpl<$Res>
    implements $ClinicBrandingCopyWith<$Res> {
  _$ClinicBrandingCopyWithImpl(this._self, this._then);

  final ClinicBranding _self;
  final $Res Function(ClinicBranding) _then;

/// Create a copy of ClinicBranding
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? logos = null,Object? activeLogoId = freezed,Object? logoMaxHeightMm = null,}) {
  return _then(ClinicBranding(
logos: null == logos ? _self.logos : logos // ignore: cast_nullable_to_non_nullable
as List<ClinicLogo>,activeLogoId: freezed == activeLogoId ? _self.activeLogoId : activeLogoId // ignore: cast_nullable_to_non_nullable
as String?,logoMaxHeightMm: null == logoMaxHeightMm ? _self.logoMaxHeightMm : logoMaxHeightMm // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [ClinicBranding].
extension ClinicBrandingPatterns on ClinicBranding {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ClinicBranding value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ClinicBranding() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ClinicBranding value)  $default,){
final _that = this;
switch (_that) {
case _ClinicBranding():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ClinicBranding value)?  $default,){
final _that = this;
switch (_that) {
case _ClinicBranding() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<ClinicLogo> logos,  String? activeLogoId,  int logoMaxHeightMm)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ClinicBranding() when $default != null:
return $default(_that.logos,_that.activeLogoId,_that.logoMaxHeightMm);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<ClinicLogo> logos,  String? activeLogoId,  int logoMaxHeightMm)  $default,) {final _that = this;
switch (_that) {
case _ClinicBranding():
return $default(_that.logos,_that.activeLogoId,_that.logoMaxHeightMm);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<ClinicLogo> logos,  String? activeLogoId,  int logoMaxHeightMm)?  $default,) {final _that = this;
switch (_that) {
case _ClinicBranding() when $default != null:
return $default(_that.logos,_that.activeLogoId,_that.logoMaxHeightMm);case _:
  return null;

}
}

}

/// @nodoc


class _ClinicBranding extends ClinicBranding {
  const _ClinicBranding({ List<ClinicLogo> logos = const <ClinicLogo>[], this.activeLogoId, this.logoMaxHeightMm = 18}): _logos = logos,super._();
  

 final  List<ClinicLogo> _logos;
@override@JsonKey() List<ClinicLogo> get logos {
  if (_logos is EqualUnmodifiableListView) return _logos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_logos);
}

@override final  String? activeLogoId;
@override@JsonKey() final  int logoMaxHeightMm;

/// Create a copy of ClinicBranding
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ClinicBrandingCopyWith<_ClinicBranding> get copyWith => __$ClinicBrandingCopyWithImpl<_ClinicBranding>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ClinicBranding&&const DeepCollectionEquality().equals(other.logos, _logos)&&(identical(other.activeLogoId, activeLogoId) || other.activeLogoId == activeLogoId)&&(identical(other.logoMaxHeightMm, logoMaxHeightMm) || other.logoMaxHeightMm == logoMaxHeightMm));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_logos),activeLogoId,logoMaxHeightMm);
}

@override
String toString() {
    return 'ClinicBranding(logos: $logos, activeLogoId: $activeLogoId, logoMaxHeightMm: $logoMaxHeightMm)';
}


}

/// @nodoc
abstract mixin class _$ClinicBrandingCopyWith<$Res> implements $ClinicBrandingCopyWith<$Res> {
  factory _$ClinicBrandingCopyWith(_ClinicBranding value, $Res Function(_ClinicBranding) _then) = __$ClinicBrandingCopyWithImpl;
@override @useResult
$Res call({
 List<ClinicLogo> logos, String? activeLogoId, int logoMaxHeightMm
});




}
/// @nodoc
class __$ClinicBrandingCopyWithImpl<$Res>
    implements _$ClinicBrandingCopyWith<$Res> {
  __$ClinicBrandingCopyWithImpl(this._self, this._then);

  final _ClinicBranding _self;
  final $Res Function(_ClinicBranding) _then;

/// Create a copy of ClinicBranding
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? logos = null,Object? activeLogoId = freezed,Object? logoMaxHeightMm = null,}) {
  return _then(_ClinicBranding(
logos: null == logos ? _self._logos : logos // ignore: cast_nullable_to_non_nullable
as List<ClinicLogo>,activeLogoId: freezed == activeLogoId ? _self.activeLogoId : activeLogoId // ignore: cast_nullable_to_non_nullable
as String?,logoMaxHeightMm: null == logoMaxHeightMm ? _self.logoMaxHeightMm : logoMaxHeightMm // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
