// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'new_stage_controller.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$NewStageState {

 CaseStage get stage; DateTime? get receivedOn; String get referenceNo; String get notes; List<CaseDocument> get documents; bool get picking; bool get submitting;/// Set once the stage exists on the server: a retry after a failed upload continues with it.
 String? get stageId; Set<String> get uploaded; String? get failedDocumentId;
/// Create a copy of NewStageState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NewStageStateCopyWith<NewStageState> get copyWith => _$NewStageStateCopyWithImpl<NewStageState>(this as NewStageState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as NewStageState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NewStageState&&(identical(other.stage, _this.stage) || other.stage == _this.stage)&&(identical(other.receivedOn, _this.receivedOn) || other.receivedOn == _this.receivedOn)&&(identical(other.referenceNo, _this.referenceNo) || other.referenceNo == _this.referenceNo)&&(identical(other.notes, _this.notes) || other.notes == _this.notes)&&const DeepCollectionEquality().equals(other.documents, _this.documents)&&(identical(other.picking, _this.picking) || other.picking == _this.picking)&&(identical(other.submitting, _this.submitting) || other.submitting == _this.submitting)&&(identical(other.stageId, _this.stageId) || other.stageId == _this.stageId)&&const DeepCollectionEquality().equals(other.uploaded, _this.uploaded)&&(identical(other.failedDocumentId, _this.failedDocumentId) || other.failedDocumentId == _this.failedDocumentId));
}


@override
int get hashCode {
  final _this = this as NewStageState;
  return Object.hash(runtimeType,_this.stage,_this.receivedOn,_this.referenceNo,_this.notes,const DeepCollectionEquality().hash(_this.documents),_this.picking,_this.submitting,_this.stageId,const DeepCollectionEquality().hash(_this.uploaded),_this.failedDocumentId);
}

@override
String toString() {
  final _this = this as NewStageState;
  return 'NewStageState(stage: ${_this.stage}, receivedOn: ${_this.receivedOn}, referenceNo: ${_this.referenceNo}, notes: ${_this.notes}, documents: ${_this.documents}, picking: ${_this.picking}, submitting: ${_this.submitting}, stageId: ${_this.stageId}, uploaded: ${_this.uploaded}, failedDocumentId: ${_this.failedDocumentId})';
}


}

/// @nodoc
abstract mixin class $NewStageStateCopyWith<$Res>  {
  factory $NewStageStateCopyWith(NewStageState value, $Res Function(NewStageState) _then) = _$NewStageStateCopyWithImpl;
@useResult
$Res call({
 CaseStage stage, DateTime? receivedOn, String referenceNo, String notes, List<CaseDocument> documents, bool picking, bool submitting, String? stageId, Set<String> uploaded, String? failedDocumentId
});




}
/// @nodoc
class _$NewStageStateCopyWithImpl<$Res>
    implements $NewStageStateCopyWith<$Res> {
  _$NewStageStateCopyWithImpl(this._self, this._then);

  final NewStageState _self;
  final $Res Function(NewStageState) _then;

/// Create a copy of NewStageState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? stage = null,Object? receivedOn = freezed,Object? referenceNo = null,Object? notes = null,Object? documents = null,Object? picking = null,Object? submitting = null,Object? stageId = freezed,Object? uploaded = null,Object? failedDocumentId = freezed,}) {
  return _then(NewStageState(
stage: null == stage ? _self.stage : stage // ignore: cast_nullable_to_non_nullable
as CaseStage,receivedOn: freezed == receivedOn ? _self.receivedOn : receivedOn // ignore: cast_nullable_to_non_nullable
as DateTime?,referenceNo: null == referenceNo ? _self.referenceNo : referenceNo // ignore: cast_nullable_to_non_nullable
as String,notes: null == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String,documents: null == documents ? _self.documents : documents // ignore: cast_nullable_to_non_nullable
as List<CaseDocument>,picking: null == picking ? _self.picking : picking // ignore: cast_nullable_to_non_nullable
as bool,submitting: null == submitting ? _self.submitting : submitting // ignore: cast_nullable_to_non_nullable
as bool,stageId: freezed == stageId ? _self.stageId : stageId // ignore: cast_nullable_to_non_nullable
as String?,uploaded: null == uploaded ? _self.uploaded : uploaded // ignore: cast_nullable_to_non_nullable
as Set<String>,failedDocumentId: freezed == failedDocumentId ? _self.failedDocumentId : failedDocumentId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [NewStageState].
extension NewStageStatePatterns on NewStageState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NewStageState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NewStageState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NewStageState value)  $default,){
final _that = this;
switch (_that) {
case _NewStageState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NewStageState value)?  $default,){
final _that = this;
switch (_that) {
case _NewStageState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( CaseStage stage,  DateTime? receivedOn,  String referenceNo,  String notes,  List<CaseDocument> documents,  bool picking,  bool submitting,  String? stageId,  Set<String> uploaded,  String? failedDocumentId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NewStageState() when $default != null:
return $default(_that.stage,_that.receivedOn,_that.referenceNo,_that.notes,_that.documents,_that.picking,_that.submitting,_that.stageId,_that.uploaded,_that.failedDocumentId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( CaseStage stage,  DateTime? receivedOn,  String referenceNo,  String notes,  List<CaseDocument> documents,  bool picking,  bool submitting,  String? stageId,  Set<String> uploaded,  String? failedDocumentId)  $default,) {final _that = this;
switch (_that) {
case _NewStageState():
return $default(_that.stage,_that.receivedOn,_that.referenceNo,_that.notes,_that.documents,_that.picking,_that.submitting,_that.stageId,_that.uploaded,_that.failedDocumentId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( CaseStage stage,  DateTime? receivedOn,  String referenceNo,  String notes,  List<CaseDocument> documents,  bool picking,  bool submitting,  String? stageId,  Set<String> uploaded,  String? failedDocumentId)?  $default,) {final _that = this;
switch (_that) {
case _NewStageState() when $default != null:
return $default(_that.stage,_that.receivedOn,_that.referenceNo,_that.notes,_that.documents,_that.picking,_that.submitting,_that.stageId,_that.uploaded,_that.failedDocumentId);case _:
  return null;

}
}

}

/// @nodoc


class _NewStageState extends NewStageState {
  const _NewStageState({this.stage = CaseStage.statement, this.receivedOn, this.referenceNo = '', this.notes = '',  List<CaseDocument> documents = const [], this.picking = false, this.submitting = false, this.stageId,  Set<String> uploaded = const <String>{}, this.failedDocumentId}): _documents = documents,_uploaded = uploaded,super._();
  

@override@JsonKey() final  CaseStage stage;
@override final  DateTime? receivedOn;
@override@JsonKey() final  String referenceNo;
@override@JsonKey() final  String notes;
 final  List<CaseDocument> _documents;
@override@JsonKey() List<CaseDocument> get documents {
  if (_documents is EqualUnmodifiableListView) return _documents;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_documents);
}

@override@JsonKey() final  bool picking;
@override@JsonKey() final  bool submitting;
/// Set once the stage exists on the server: a retry after a failed upload continues with it.
@override final  String? stageId;
 final  Set<String> _uploaded;
@override@JsonKey() Set<String> get uploaded {
  if (_uploaded is EqualUnmodifiableSetView) return _uploaded;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_uploaded);
}

@override final  String? failedDocumentId;

/// Create a copy of NewStageState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NewStageStateCopyWith<_NewStageState> get copyWith => __$NewStageStateCopyWithImpl<_NewStageState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NewStageState&&(identical(other.stage, stage) || other.stage == stage)&&(identical(other.receivedOn, receivedOn) || other.receivedOn == receivedOn)&&(identical(other.referenceNo, referenceNo) || other.referenceNo == referenceNo)&&(identical(other.notes, notes) || other.notes == notes)&&const DeepCollectionEquality().equals(other.documents, _documents)&&(identical(other.picking, picking) || other.picking == picking)&&(identical(other.submitting, submitting) || other.submitting == submitting)&&(identical(other.stageId, stageId) || other.stageId == stageId)&&const DeepCollectionEquality().equals(other.uploaded, _uploaded)&&(identical(other.failedDocumentId, failedDocumentId) || other.failedDocumentId == failedDocumentId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,stage,receivedOn,referenceNo,notes,const DeepCollectionEquality().hash(_documents),picking,submitting,stageId,const DeepCollectionEquality().hash(_uploaded),failedDocumentId);
}

@override
String toString() {
    return 'NewStageState(stage: $stage, receivedOn: $receivedOn, referenceNo: $referenceNo, notes: $notes, documents: $documents, picking: $picking, submitting: $submitting, stageId: $stageId, uploaded: $uploaded, failedDocumentId: $failedDocumentId)';
}


}

/// @nodoc
abstract mixin class _$NewStageStateCopyWith<$Res> implements $NewStageStateCopyWith<$Res> {
  factory _$NewStageStateCopyWith(_NewStageState value, $Res Function(_NewStageState) _then) = __$NewStageStateCopyWithImpl;
@override @useResult
$Res call({
 CaseStage stage, DateTime? receivedOn, String referenceNo, String notes, List<CaseDocument> documents, bool picking, bool submitting, String? stageId, Set<String> uploaded, String? failedDocumentId
});




}
/// @nodoc
class __$NewStageStateCopyWithImpl<$Res>
    implements _$NewStageStateCopyWith<$Res> {
  __$NewStageStateCopyWithImpl(this._self, this._then);

  final _NewStageState _self;
  final $Res Function(_NewStageState) _then;

/// Create a copy of NewStageState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? stage = null,Object? receivedOn = freezed,Object? referenceNo = null,Object? notes = null,Object? documents = null,Object? picking = null,Object? submitting = null,Object? stageId = freezed,Object? uploaded = null,Object? failedDocumentId = freezed,}) {
  return _then(_NewStageState(
stage: null == stage ? _self.stage : stage // ignore: cast_nullable_to_non_nullable
as CaseStage,receivedOn: freezed == receivedOn ? _self.receivedOn : receivedOn // ignore: cast_nullable_to_non_nullable
as DateTime?,referenceNo: null == referenceNo ? _self.referenceNo : referenceNo // ignore: cast_nullable_to_non_nullable
as String,notes: null == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String,documents: null == documents ? _self._documents : documents // ignore: cast_nullable_to_non_nullable
as List<CaseDocument>,picking: null == picking ? _self.picking : picking // ignore: cast_nullable_to_non_nullable
as bool,submitting: null == submitting ? _self.submitting : submitting // ignore: cast_nullable_to_non_nullable
as bool,stageId: freezed == stageId ? _self.stageId : stageId // ignore: cast_nullable_to_non_nullable
as String?,uploaded: null == uploaded ? _self._uploaded : uploaded // ignore: cast_nullable_to_non_nullable
as Set<String>,failedDocumentId: freezed == failedDocumentId ? _self.failedDocumentId : failedDocumentId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
