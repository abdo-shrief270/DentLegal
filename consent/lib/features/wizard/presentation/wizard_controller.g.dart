// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'wizard_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The «إقرار جديد» wizard: its answers survive going back and forth between steps (and to the add-patient screen),
/// each step is checked before the next opens, and the last one creates the record (`POST /dc/consents`). Gone
/// when the wizard closes: nothing about the patient stays on the device.

@ProviderFor(NewConsentWizard)
final newConsentWizardProvider = NewConsentWizardProvider._();

/// The «إقرار جديد» wizard: its answers survive going back and forth between steps (and to the add-patient screen),
/// each step is checked before the next opens, and the last one creates the record (`POST /dc/consents`). Gone
/// when the wizard closes: nothing about the patient stays on the device.
final class NewConsentWizardProvider
    extends $NotifierProvider<NewConsentWizard, WizardState> {
  /// The «إقرار جديد» wizard: its answers survive going back and forth between steps (and to the add-patient screen),
  /// each step is checked before the next opens, and the last one creates the record (`POST /dc/consents`). Gone
  /// when the wizard closes: nothing about the patient stays on the device.
  NewConsentWizardProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'newConsentWizardProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$newConsentWizardHash();

  @$internal
  @override
  NewConsentWizard create() => NewConsentWizard();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(WizardState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<WizardState>(value),
    );
  }
}

String _$newConsentWizardHash() => r'95aef95b5bfba13dc11599a12bc89bdfb1e97431';

/// The «إقرار جديد» wizard: its answers survive going back and forth between steps (and to the add-patient screen),
/// each step is checked before the next opens, and the last one creates the record (`POST /dc/consents`). Gone
/// when the wizard closes: nothing about the patient stays on the device.

abstract class _$NewConsentWizard extends $Notifier<WizardState> {
  WizardState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<WizardState, WizardState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<WizardState, WizardState>,
              WizardState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
