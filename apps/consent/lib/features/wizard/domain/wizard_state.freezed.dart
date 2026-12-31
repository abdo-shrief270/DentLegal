// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'wizard_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$WizardProcedure {

 Procedure get procedure; String get tooth; String get area;/// By field key; a field not answered yet has no entry.
 Map<String, FieldAnswer> get answers;
/// Create a copy of WizardProcedure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WizardProcedureCopyWith<WizardProcedure> get copyWith => _$WizardProcedureCopyWithImpl<WizardProcedure>(this as WizardProcedure, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as WizardProcedure;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is WizardProcedure&&(identical(other.procedure, _this.procedure) || other.procedure == _this.procedure)&&(identical(other.tooth, _this.tooth) || other.tooth == _this.tooth)&&(identical(other.area, _this.area) || other.area == _this.area)&&const DeepCollectionEquality().equals(other.answers, _this.answers));
}


@override
int get hashCode {
  final _this = this as WizardProcedure;
  return Object.hash(runtimeType,_this.procedure,_this.tooth,_this.area,const DeepCollectionEquality().hash(_this.answers));
}

@override
String toString() {
  final _this = this as WizardProcedure;
  return 'WizardProcedure(procedure: ${_this.procedure}, tooth: ${_this.tooth}, area: ${_this.area}, answers: ${_this.answers})';
}


}

/// @nodoc
abstract mixin class $WizardProcedureCopyWith<$Res>  {
  factory $WizardProcedureCopyWith(WizardProcedure value, $Res Function(WizardProcedure) _then) = _$WizardProcedureCopyWithImpl;
@useResult
$Res call({
 Procedure procedure, String tooth, String area, Map<String, FieldAnswer> answers
});


$ProcedureCopyWith<$Res> get procedure;

}
/// @nodoc
class _$WizardProcedureCopyWithImpl<$Res>
    implements $WizardProcedureCopyWith<$Res> {
  _$WizardProcedureCopyWithImpl(this._self, this._then);

  final WizardProcedure _self;
  final $Res Function(WizardProcedure) _then;

/// Create a copy of WizardProcedure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? procedure = null,Object? tooth = null,Object? area = null,Object? answers = null,}) {
  return _then(WizardProcedure(
procedure: null == procedure ? _self.procedure : procedure // ignore: cast_nullable_to_non_nullable
as Procedure,tooth: null == tooth ? _self.tooth : tooth // ignore: cast_nullable_to_non_nullable
as String,area: null == area ? _self.area : area // ignore: cast_nullable_to_non_nullable
as String,answers: null == answers ? _self.answers : answers // ignore: cast_nullable_to_non_nullable
as Map<String, FieldAnswer>,
  ));
}
/// Create a copy of WizardProcedure
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProcedureCopyWith<$Res> get procedure {
  
  return $ProcedureCopyWith<$Res>(_self.procedure, (value) {
    return _then(_self.copyWith(procedure: value));
  });
}
}


/// Adds pattern-matching-related methods to [WizardProcedure].
extension WizardProcedurePatterns on WizardProcedure {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _WizardProcedure value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _WizardProcedure() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _WizardProcedure value)  $default,){
final _that = this;
switch (_that) {
case _WizardProcedure():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _WizardProcedure value)?  $default,){
final _that = this;
switch (_that) {
case _WizardProcedure() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Procedure procedure,  String tooth,  String area,  Map<String, FieldAnswer> answers)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _WizardProcedure() when $default != null:
return $default(_that.procedure,_that.tooth,_that.area,_that.answers);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Procedure procedure,  String tooth,  String area,  Map<String, FieldAnswer> answers)  $default,) {final _that = this;
switch (_that) {
case _WizardProcedure():
return $default(_that.procedure,_that.tooth,_that.area,_that.answers);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Procedure procedure,  String tooth,  String area,  Map<String, FieldAnswer> answers)?  $default,) {final _that = this;
switch (_that) {
case _WizardProcedure() when $default != null:
return $default(_that.procedure,_that.tooth,_that.area,_that.answers);case _:
  return null;

}
}

}

/// @nodoc


class _WizardProcedure extends WizardProcedure {
  const _WizardProcedure({required this.procedure, this.tooth = '', this.area = '',  Map<String, FieldAnswer> answers = const <String, FieldAnswer>{}}): _answers = answers,super._();
  

@override final  Procedure procedure;
@override@JsonKey() final  String tooth;
@override@JsonKey() final  String area;
/// By field key; a field not answered yet has no entry.
 final  Map<String, FieldAnswer> _answers;
/// By field key; a field not answered yet has no entry.
@override@JsonKey() Map<String, FieldAnswer> get answers {
  if (_answers is EqualUnmodifiableMapView) return _answers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_answers);
}


/// Create a copy of WizardProcedure
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$WizardProcedureCopyWith<_WizardProcedure> get copyWith => __$WizardProcedureCopyWithImpl<_WizardProcedure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _WizardProcedure&&(identical(other.procedure, procedure) || other.procedure == procedure)&&(identical(other.tooth, tooth) || other.tooth == tooth)&&(identical(other.area, area) || other.area == area)&&const DeepCollectionEquality().equals(other.answers, _answers));
}


@override
int get hashCode {
    return Object.hash(runtimeType,procedure,tooth,area,const DeepCollectionEquality().hash(_answers));
}

@override
String toString() {
    return 'WizardProcedure(procedure: $procedure, tooth: $tooth, area: $area, answers: $answers)';
}


}

/// @nodoc
abstract mixin class _$WizardProcedureCopyWith<$Res> implements $WizardProcedureCopyWith<$Res> {
  factory _$WizardProcedureCopyWith(_WizardProcedure value, $Res Function(_WizardProcedure) _then) = __$WizardProcedureCopyWithImpl;
@override @useResult
$Res call({
 Procedure procedure, String tooth, String area, Map<String, FieldAnswer> answers
});


@override $ProcedureCopyWith<$Res> get procedure;

}
/// @nodoc
class __$WizardProcedureCopyWithImpl<$Res>
    implements _$WizardProcedureCopyWith<$Res> {
  __$WizardProcedureCopyWithImpl(this._self, this._then);

  final _WizardProcedure _self;
  final $Res Function(_WizardProcedure) _then;

/// Create a copy of WizardProcedure
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? procedure = null,Object? tooth = null,Object? area = null,Object? answers = null,}) {
  return _then(_WizardProcedure(
procedure: null == procedure ? _self.procedure : procedure // ignore: cast_nullable_to_non_nullable
as Procedure,tooth: null == tooth ? _self.tooth : tooth // ignore: cast_nullable_to_non_nullable
as String,area: null == area ? _self.area : area // ignore: cast_nullable_to_non_nullable
as String,answers: null == answers ? _self._answers : answers // ignore: cast_nullable_to_non_nullable
as Map<String, FieldAnswer>,
  ));
}

/// Create a copy of WizardProcedure
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProcedureCopyWith<$Res> get procedure {
  
  return $ProcedureCopyWith<$Res>(_self.procedure, (value) {
    return _then(_self.copyWith(procedure: value));
  });
}
}

/// @nodoc
mixin _$WizardState {

 WizardStep get step; Patient? get patient; String get identitySource; String? get ocrJobId;/// «تم التحقق من وثيقة الهوية», ticked in the patient step (§9.2).
 bool get idDocumentChecked; ConsentKind get kind; TemplateSummary? get generalTemplate;/// The answers to the chosen general template's form fields, by field key (type step).
 Map<String, FieldAnswer> get generalAnswers; String? get specialtyId; List<WizardProcedure> get procedures;/// The doctor's answers; null until they touch the switch, so the suggestion from the procedures applies.
 bool? get localAnaesthesiaChoice; bool? get radiographyChoice; bool get gaPlanned; bool get isMinor;/// «القسم / الوحدة / Dept.» of the form's header, as typed (review step); optional, for any kind.
 String get department;/// Null until chosen: then the device's default (side by side on a tablet, sequential on a phone).
 LanguageLayout? get layout; LanguageLayout get defaultLayout;/// Steps the user tried to leave: their problems are shown from then on.
 Set<WizardStep> get attempted; bool get submitting; Object? get error;/// Sent as `Idempotency-Key`; renewed whenever the content changes, so a retry of the same request is replayed.
 String get idempotencyKey;/// «إقرار مُصحّح» (§12.3): the signed consent this one corrects. The patient is that consent's and can't change;
/// the record is created with `POST /dc/consents/{id}/correction`.
 String? get correctionOf;
/// Create a copy of WizardState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WizardStateCopyWith<WizardState> get copyWith => _$WizardStateCopyWithImpl<WizardState>(this as WizardState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as WizardState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is WizardState&&(identical(other.step, _this.step) || other.step == _this.step)&&(identical(other.patient, _this.patient) || other.patient == _this.patient)&&(identical(other.identitySource, _this.identitySource) || other.identitySource == _this.identitySource)&&(identical(other.ocrJobId, _this.ocrJobId) || other.ocrJobId == _this.ocrJobId)&&(identical(other.idDocumentChecked, _this.idDocumentChecked) || other.idDocumentChecked == _this.idDocumentChecked)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.generalTemplate, _this.generalTemplate) || other.generalTemplate == _this.generalTemplate)&&const DeepCollectionEquality().equals(other.generalAnswers, _this.generalAnswers)&&(identical(other.specialtyId, _this.specialtyId) || other.specialtyId == _this.specialtyId)&&const DeepCollectionEquality().equals(other.procedures, _this.procedures)&&(identical(other.localAnaesthesiaChoice, _this.localAnaesthesiaChoice) || other.localAnaesthesiaChoice == _this.localAnaesthesiaChoice)&&(identical(other.radiographyChoice, _this.radiographyChoice) || other.radiographyChoice == _this.radiographyChoice)&&(identical(other.gaPlanned, _this.gaPlanned) || other.gaPlanned == _this.gaPlanned)&&(identical(other.isMinor, _this.isMinor) || other.isMinor == _this.isMinor)&&(identical(other.department, _this.department) || other.department == _this.department)&&(identical(other.layout, _this.layout) || other.layout == _this.layout)&&(identical(other.defaultLayout, _this.defaultLayout) || other.defaultLayout == _this.defaultLayout)&&const DeepCollectionEquality().equals(other.attempted, _this.attempted)&&(identical(other.submitting, _this.submitting) || other.submitting == _this.submitting)&&const DeepCollectionEquality().equals(other.error, _this.error)&&(identical(other.idempotencyKey, _this.idempotencyKey) || other.idempotencyKey == _this.idempotencyKey)&&(identical(other.correctionOf, _this.correctionOf) || other.correctionOf == _this.correctionOf));
}


@override
int get hashCode {
  final _this = this as WizardState;
  return Object.hashAll([runtimeType,_this.step,_this.patient,_this.identitySource,_this.ocrJobId,_this.idDocumentChecked,_this.kind,_this.generalTemplate,const DeepCollectionEquality().hash(_this.generalAnswers),_this.specialtyId,const DeepCollectionEquality().hash(_this.procedures),_this.localAnaesthesiaChoice,_this.radiographyChoice,_this.gaPlanned,_this.isMinor,_this.department,_this.layout,_this.defaultLayout,const DeepCollectionEquality().hash(_this.attempted),_this.submitting,const DeepCollectionEquality().hash(_this.error),_this.idempotencyKey,_this.correctionOf]);
}

@override
String toString() {
  final _this = this as WizardState;
  return 'WizardState(step: ${_this.step}, patient: ${_this.patient}, identitySource: ${_this.identitySource}, ocrJobId: ${_this.ocrJobId}, idDocumentChecked: ${_this.idDocumentChecked}, kind: ${_this.kind}, generalTemplate: ${_this.generalTemplate}, generalAnswers: ${_this.generalAnswers}, specialtyId: ${_this.specialtyId}, procedures: ${_this.procedures}, localAnaesthesiaChoice: ${_this.localAnaesthesiaChoice}, radiographyChoice: ${_this.radiographyChoice}, gaPlanned: ${_this.gaPlanned}, isMinor: ${_this.isMinor}, department: ${_this.department}, layout: ${_this.layout}, defaultLayout: ${_this.defaultLayout}, attempted: ${_this.attempted}, submitting: ${_this.submitting}, error: ${_this.error}, idempotencyKey: ${_this.idempotencyKey}, correctionOf: ${_this.correctionOf})';
}


}

/// @nodoc
abstract mixin class $WizardStateCopyWith<$Res>  {
  factory $WizardStateCopyWith(WizardState value, $Res Function(WizardState) _then) = _$WizardStateCopyWithImpl;
@useResult
$Res call({
 WizardStep step, Patient? patient, String identitySource, String? ocrJobId, bool idDocumentChecked, ConsentKind kind, TemplateSummary? generalTemplate, Map<String, FieldAnswer> generalAnswers, String? specialtyId, List<WizardProcedure> procedures, bool? localAnaesthesiaChoice, bool? radiographyChoice, bool gaPlanned, bool isMinor, String department, LanguageLayout? layout, LanguageLayout defaultLayout, Set<WizardStep> attempted, bool submitting, Object? error, String idempotencyKey, String? correctionOf
});


$PatientCopyWith<$Res>? get patient;$TemplateSummaryCopyWith<$Res>? get generalTemplate;

}
/// @nodoc
class _$WizardStateCopyWithImpl<$Res>
    implements $WizardStateCopyWith<$Res> {
  _$WizardStateCopyWithImpl(this._self, this._then);

  final WizardState _self;
  final $Res Function(WizardState) _then;

/// Create a copy of WizardState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? step = null,Object? patient = freezed,Object? identitySource = null,Object? ocrJobId = freezed,Object? idDocumentChecked = null,Object? kind = null,Object? generalTemplate = freezed,Object? generalAnswers = null,Object? specialtyId = freezed,Object? procedures = null,Object? localAnaesthesiaChoice = freezed,Object? radiographyChoice = freezed,Object? gaPlanned = null,Object? isMinor = null,Object? department = null,Object? layout = freezed,Object? defaultLayout = null,Object? attempted = null,Object? submitting = null,Object? error = freezed,Object? idempotencyKey = null,Object? correctionOf = freezed,}) {
  return _then(WizardState(
step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as WizardStep,patient: freezed == patient ? _self.patient : patient // ignore: cast_nullable_to_non_nullable
as Patient?,identitySource: null == identitySource ? _self.identitySource : identitySource // ignore: cast_nullable_to_non_nullable
as String,ocrJobId: freezed == ocrJobId ? _self.ocrJobId : ocrJobId // ignore: cast_nullable_to_non_nullable
as String?,idDocumentChecked: null == idDocumentChecked ? _self.idDocumentChecked : idDocumentChecked // ignore: cast_nullable_to_non_nullable
as bool,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ConsentKind,generalTemplate: freezed == generalTemplate ? _self.generalTemplate : generalTemplate // ignore: cast_nullable_to_non_nullable
as TemplateSummary?,generalAnswers: null == generalAnswers ? _self.generalAnswers : generalAnswers // ignore: cast_nullable_to_non_nullable
as Map<String, FieldAnswer>,specialtyId: freezed == specialtyId ? _self.specialtyId : specialtyId // ignore: cast_nullable_to_non_nullable
as String?,procedures: null == procedures ? _self.procedures : procedures // ignore: cast_nullable_to_non_nullable
as List<WizardProcedure>,localAnaesthesiaChoice: freezed == localAnaesthesiaChoice ? _self.localAnaesthesiaChoice : localAnaesthesiaChoice // ignore: cast_nullable_to_non_nullable
as bool?,radiographyChoice: freezed == radiographyChoice ? _self.radiographyChoice : radiographyChoice // ignore: cast_nullable_to_non_nullable
as bool?,gaPlanned: null == gaPlanned ? _self.gaPlanned : gaPlanned // ignore: cast_nullable_to_non_nullable
as bool,isMinor: null == isMinor ? _self.isMinor : isMinor // ignore: cast_nullable_to_non_nullable
as bool,department: null == department ? _self.department : department // ignore: cast_nullable_to_non_nullable
as String,layout: freezed == layout ? _self.layout : layout // ignore: cast_nullable_to_non_nullable
as LanguageLayout?,defaultLayout: null == defaultLayout ? _self.defaultLayout : defaultLayout // ignore: cast_nullable_to_non_nullable
as LanguageLayout,attempted: null == attempted ? _self.attempted : attempted // ignore: cast_nullable_to_non_nullable
as Set<WizardStep>,submitting: null == submitting ? _self.submitting : submitting // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error ,idempotencyKey: null == idempotencyKey ? _self.idempotencyKey : idempotencyKey // ignore: cast_nullable_to_non_nullable
as String,correctionOf: freezed == correctionOf ? _self.correctionOf : correctionOf // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of WizardState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PatientCopyWith<$Res>? get patient {
    if (_self.patient == null) {
    return null;
  }

  return $PatientCopyWith<$Res>(_self.patient!, (value) {
    return _then(_self.copyWith(patient: value));
  });
}/// Create a copy of WizardState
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


/// Adds pattern-matching-related methods to [WizardState].
extension WizardStatePatterns on WizardState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _WizardState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _WizardState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _WizardState value)  $default,){
final _that = this;
switch (_that) {
case _WizardState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _WizardState value)?  $default,){
final _that = this;
switch (_that) {
case _WizardState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( WizardStep step,  Patient? patient,  String identitySource,  String? ocrJobId,  bool idDocumentChecked,  ConsentKind kind,  TemplateSummary? generalTemplate,  Map<String, FieldAnswer> generalAnswers,  String? specialtyId,  List<WizardProcedure> procedures,  bool? localAnaesthesiaChoice,  bool? radiographyChoice,  bool gaPlanned,  bool isMinor,  String department,  LanguageLayout? layout,  LanguageLayout defaultLayout,  Set<WizardStep> attempted,  bool submitting,  Object? error,  String idempotencyKey,  String? correctionOf)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _WizardState() when $default != null:
return $default(_that.step,_that.patient,_that.identitySource,_that.ocrJobId,_that.idDocumentChecked,_that.kind,_that.generalTemplate,_that.generalAnswers,_that.specialtyId,_that.procedures,_that.localAnaesthesiaChoice,_that.radiographyChoice,_that.gaPlanned,_that.isMinor,_that.department,_that.layout,_that.defaultLayout,_that.attempted,_that.submitting,_that.error,_that.idempotencyKey,_that.correctionOf);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( WizardStep step,  Patient? patient,  String identitySource,  String? ocrJobId,  bool idDocumentChecked,  ConsentKind kind,  TemplateSummary? generalTemplate,  Map<String, FieldAnswer> generalAnswers,  String? specialtyId,  List<WizardProcedure> procedures,  bool? localAnaesthesiaChoice,  bool? radiographyChoice,  bool gaPlanned,  bool isMinor,  String department,  LanguageLayout? layout,  LanguageLayout defaultLayout,  Set<WizardStep> attempted,  bool submitting,  Object? error,  String idempotencyKey,  String? correctionOf)  $default,) {final _that = this;
switch (_that) {
case _WizardState():
return $default(_that.step,_that.patient,_that.identitySource,_that.ocrJobId,_that.idDocumentChecked,_that.kind,_that.generalTemplate,_that.generalAnswers,_that.specialtyId,_that.procedures,_that.localAnaesthesiaChoice,_that.radiographyChoice,_that.gaPlanned,_that.isMinor,_that.department,_that.layout,_that.defaultLayout,_that.attempted,_that.submitting,_that.error,_that.idempotencyKey,_that.correctionOf);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( WizardStep step,  Patient? patient,  String identitySource,  String? ocrJobId,  bool idDocumentChecked,  ConsentKind kind,  TemplateSummary? generalTemplate,  Map<String, FieldAnswer> generalAnswers,  String? specialtyId,  List<WizardProcedure> procedures,  bool? localAnaesthesiaChoice,  bool? radiographyChoice,  bool gaPlanned,  bool isMinor,  String department,  LanguageLayout? layout,  LanguageLayout defaultLayout,  Set<WizardStep> attempted,  bool submitting,  Object? error,  String idempotencyKey,  String? correctionOf)?  $default,) {final _that = this;
switch (_that) {
case _WizardState() when $default != null:
return $default(_that.step,_that.patient,_that.identitySource,_that.ocrJobId,_that.idDocumentChecked,_that.kind,_that.generalTemplate,_that.generalAnswers,_that.specialtyId,_that.procedures,_that.localAnaesthesiaChoice,_that.radiographyChoice,_that.gaPlanned,_that.isMinor,_that.department,_that.layout,_that.defaultLayout,_that.attempted,_that.submitting,_that.error,_that.idempotencyKey,_that.correctionOf);case _:
  return null;

}
}

}

/// @nodoc


class _WizardState extends WizardState {
  const _WizardState({this.step = WizardStep.patient, this.patient, this.identitySource = 'manual', this.ocrJobId, this.idDocumentChecked = false, this.kind = ConsentKind.treatment, this.generalTemplate,  Map<String, FieldAnswer> generalAnswers = const <String, FieldAnswer>{}, this.specialtyId,  List<WizardProcedure> procedures = const <WizardProcedure>[], this.localAnaesthesiaChoice, this.radiographyChoice, this.gaPlanned = false, this.isMinor = false, this.department = '', this.layout, this.defaultLayout = LanguageLayout.sequential,  Set<WizardStep> attempted = const <WizardStep>{}, this.submitting = false, this.error, required this.idempotencyKey, this.correctionOf}): _generalAnswers = generalAnswers,_procedures = procedures,_attempted = attempted,super._();
  

@override@JsonKey() final  WizardStep step;
@override final  Patient? patient;
@override@JsonKey() final  String identitySource;
@override final  String? ocrJobId;
/// «تم التحقق من وثيقة الهوية», ticked in the patient step (§9.2).
@override@JsonKey() final  bool idDocumentChecked;
@override@JsonKey() final  ConsentKind kind;
@override final  TemplateSummary? generalTemplate;
/// The answers to the chosen general template's form fields, by field key (type step).
 final  Map<String, FieldAnswer> _generalAnswers;
/// The answers to the chosen general template's form fields, by field key (type step).
@override@JsonKey() Map<String, FieldAnswer> get generalAnswers {
  if (_generalAnswers is EqualUnmodifiableMapView) return _generalAnswers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_generalAnswers);
}

@override final  String? specialtyId;
 final  List<WizardProcedure> _procedures;
@override@JsonKey() List<WizardProcedure> get procedures {
  if (_procedures is EqualUnmodifiableListView) return _procedures;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_procedures);
}

/// The doctor's answers; null until they touch the switch, so the suggestion from the procedures applies.
@override final  bool? localAnaesthesiaChoice;
@override final  bool? radiographyChoice;
@override@JsonKey() final  bool gaPlanned;
@override@JsonKey() final  bool isMinor;
/// «القسم / الوحدة / Dept.» of the form's header, as typed (review step); optional, for any kind.
@override@JsonKey() final  String department;
/// Null until chosen: then the device's default (side by side on a tablet, sequential on a phone).
@override final  LanguageLayout? layout;
@override@JsonKey() final  LanguageLayout defaultLayout;
/// Steps the user tried to leave: their problems are shown from then on.
 final  Set<WizardStep> _attempted;
/// Steps the user tried to leave: their problems are shown from then on.
@override@JsonKey() Set<WizardStep> get attempted {
  if (_attempted is EqualUnmodifiableSetView) return _attempted;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_attempted);
}

@override@JsonKey() final  bool submitting;
@override final  Object? error;
/// Sent as `Idempotency-Key`; renewed whenever the content changes, so a retry of the same request is replayed.
@override final  String idempotencyKey;
/// «إقرار مُصحّح» (§12.3): the signed consent this one corrects. The patient is that consent's and can't change;
/// the record is created with `POST /dc/consents/{id}/correction`.
@override final  String? correctionOf;

/// Create a copy of WizardState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$WizardStateCopyWith<_WizardState> get copyWith => __$WizardStateCopyWithImpl<_WizardState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _WizardState&&(identical(other.step, step) || other.step == step)&&(identical(other.patient, patient) || other.patient == patient)&&(identical(other.identitySource, identitySource) || other.identitySource == identitySource)&&(identical(other.ocrJobId, ocrJobId) || other.ocrJobId == ocrJobId)&&(identical(other.idDocumentChecked, idDocumentChecked) || other.idDocumentChecked == idDocumentChecked)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.generalTemplate, generalTemplate) || other.generalTemplate == generalTemplate)&&const DeepCollectionEquality().equals(other.generalAnswers, _generalAnswers)&&(identical(other.specialtyId, specialtyId) || other.specialtyId == specialtyId)&&const DeepCollectionEquality().equals(other.procedures, _procedures)&&(identical(other.localAnaesthesiaChoice, localAnaesthesiaChoice) || other.localAnaesthesiaChoice == localAnaesthesiaChoice)&&(identical(other.radiographyChoice, radiographyChoice) || other.radiographyChoice == radiographyChoice)&&(identical(other.gaPlanned, gaPlanned) || other.gaPlanned == gaPlanned)&&(identical(other.isMinor, isMinor) || other.isMinor == isMinor)&&(identical(other.department, department) || other.department == department)&&(identical(other.layout, layout) || other.layout == layout)&&(identical(other.defaultLayout, defaultLayout) || other.defaultLayout == defaultLayout)&&const DeepCollectionEquality().equals(other.attempted, _attempted)&&(identical(other.submitting, submitting) || other.submitting == submitting)&&const DeepCollectionEquality().equals(other.error, error)&&(identical(other.idempotencyKey, idempotencyKey) || other.idempotencyKey == idempotencyKey)&&(identical(other.correctionOf, correctionOf) || other.correctionOf == correctionOf));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,step,patient,identitySource,ocrJobId,idDocumentChecked,kind,generalTemplate,const DeepCollectionEquality().hash(_generalAnswers),specialtyId,const DeepCollectionEquality().hash(_procedures),localAnaesthesiaChoice,radiographyChoice,gaPlanned,isMinor,department,layout,defaultLayout,const DeepCollectionEquality().hash(_attempted),submitting,const DeepCollectionEquality().hash(error),idempotencyKey,correctionOf]);
}

@override
String toString() {
    return 'WizardState(step: $step, patient: $patient, identitySource: $identitySource, ocrJobId: $ocrJobId, idDocumentChecked: $idDocumentChecked, kind: $kind, generalTemplate: $generalTemplate, generalAnswers: $generalAnswers, specialtyId: $specialtyId, procedures: $procedures, localAnaesthesiaChoice: $localAnaesthesiaChoice, radiographyChoice: $radiographyChoice, gaPlanned: $gaPlanned, isMinor: $isMinor, department: $department, layout: $layout, defaultLayout: $defaultLayout, attempted: $attempted, submitting: $submitting, error: $error, idempotencyKey: $idempotencyKey, correctionOf: $correctionOf)';
}


}

/// @nodoc
abstract mixin class _$WizardStateCopyWith<$Res> implements $WizardStateCopyWith<$Res> {
  factory _$WizardStateCopyWith(_WizardState value, $Res Function(_WizardState) _then) = __$WizardStateCopyWithImpl;
@override @useResult
$Res call({
 WizardStep step, Patient? patient, String identitySource, String? ocrJobId, bool idDocumentChecked, ConsentKind kind, TemplateSummary? generalTemplate, Map<String, FieldAnswer> generalAnswers, String? specialtyId, List<WizardProcedure> procedures, bool? localAnaesthesiaChoice, bool? radiographyChoice, bool gaPlanned, bool isMinor, String department, LanguageLayout? layout, LanguageLayout defaultLayout, Set<WizardStep> attempted, bool submitting, Object? error, String idempotencyKey, String? correctionOf
});


@override $PatientCopyWith<$Res>? get patient;@override $TemplateSummaryCopyWith<$Res>? get generalTemplate;

}
/// @nodoc
class __$WizardStateCopyWithImpl<$Res>
    implements _$WizardStateCopyWith<$Res> {
  __$WizardStateCopyWithImpl(this._self, this._then);

  final _WizardState _self;
  final $Res Function(_WizardState) _then;

/// Create a copy of WizardState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? step = null,Object? patient = freezed,Object? identitySource = null,Object? ocrJobId = freezed,Object? idDocumentChecked = null,Object? kind = null,Object? generalTemplate = freezed,Object? generalAnswers = null,Object? specialtyId = freezed,Object? procedures = null,Object? localAnaesthesiaChoice = freezed,Object? radiographyChoice = freezed,Object? gaPlanned = null,Object? isMinor = null,Object? department = null,Object? layout = freezed,Object? defaultLayout = null,Object? attempted = null,Object? submitting = null,Object? error = freezed,Object? idempotencyKey = null,Object? correctionOf = freezed,}) {
  return _then(_WizardState(
step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as WizardStep,patient: freezed == patient ? _self.patient : patient // ignore: cast_nullable_to_non_nullable
as Patient?,identitySource: null == identitySource ? _self.identitySource : identitySource // ignore: cast_nullable_to_non_nullable
as String,ocrJobId: freezed == ocrJobId ? _self.ocrJobId : ocrJobId // ignore: cast_nullable_to_non_nullable
as String?,idDocumentChecked: null == idDocumentChecked ? _self.idDocumentChecked : idDocumentChecked // ignore: cast_nullable_to_non_nullable
as bool,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ConsentKind,generalTemplate: freezed == generalTemplate ? _self.generalTemplate : generalTemplate // ignore: cast_nullable_to_non_nullable
as TemplateSummary?,generalAnswers: null == generalAnswers ? _self._generalAnswers : generalAnswers // ignore: cast_nullable_to_non_nullable
as Map<String, FieldAnswer>,specialtyId: freezed == specialtyId ? _self.specialtyId : specialtyId // ignore: cast_nullable_to_non_nullable
as String?,procedures: null == procedures ? _self._procedures : procedures // ignore: cast_nullable_to_non_nullable
as List<WizardProcedure>,localAnaesthesiaChoice: freezed == localAnaesthesiaChoice ? _self.localAnaesthesiaChoice : localAnaesthesiaChoice // ignore: cast_nullable_to_non_nullable
as bool?,radiographyChoice: freezed == radiographyChoice ? _self.radiographyChoice : radiographyChoice // ignore: cast_nullable_to_non_nullable
as bool?,gaPlanned: null == gaPlanned ? _self.gaPlanned : gaPlanned // ignore: cast_nullable_to_non_nullable
as bool,isMinor: null == isMinor ? _self.isMinor : isMinor // ignore: cast_nullable_to_non_nullable
as bool,department: null == department ? _self.department : department // ignore: cast_nullable_to_non_nullable
as String,layout: freezed == layout ? _self.layout : layout // ignore: cast_nullable_to_non_nullable
as LanguageLayout?,defaultLayout: null == defaultLayout ? _self.defaultLayout : defaultLayout // ignore: cast_nullable_to_non_nullable
as LanguageLayout,attempted: null == attempted ? _self._attempted : attempted // ignore: cast_nullable_to_non_nullable
as Set<WizardStep>,submitting: null == submitting ? _self.submitting : submitting // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error ,idempotencyKey: null == idempotencyKey ? _self.idempotencyKey : idempotencyKey // ignore: cast_nullable_to_non_nullable
as String,correctionOf: freezed == correctionOf ? _self.correctionOf : correctionOf // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of WizardState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PatientCopyWith<$Res>? get patient {
    if (_self.patient == null) {
    return null;
  }

  return $PatientCopyWith<$Res>(_self.patient!, (value) {
    return _then(_self.copyWith(patient: value));
  });
}/// Create a copy of WizardState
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

// dart format on
