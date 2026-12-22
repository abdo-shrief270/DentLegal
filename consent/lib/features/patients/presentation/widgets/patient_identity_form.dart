import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/app_localizations.dart';
import '../../domain/mobile.dart';
import '../../domain/patient.dart';
import '../../domain/patient_query.dart';

enum PatientField {
  fullName('full_name'),
  nationalId('national_id'),
  mobile('mobile'),
  age('age'),
  fileNo('medical_file_no');

  const PatientField(this.key);

  /// The API's field name (request body, `details.codes`, `corrected_fields`).
  final String key;

  /// The name, the national ID and the mobile are required (§9.2); the age and the file number are not.
  bool get required => this == fullName || this == nationalId || this == mobile;
}

/// The identity fields of a patient (docs/dental-consent-api.md §9.2): full name, national ID and mobile (required),
/// whose number the mobile is, age, sex and file number (optional), and «تم التحقق من وثيقة الهوية». The sex («الجنس»,
/// as on the paper form) is never read from the sheet: it is kept from [initial] and otherwise chosen here.
///
/// Reused by the examination-sheet reading: [initial] pre-fills the fields. A field in [uncertain] was read but not
/// surely: it is highlighted (amber) and blocks [onSubmit] until the user has touched it (focused or edited it). A
/// field in [unread] was not read at all: it is marked (violet) while empty; a required one has to be typed, an
/// optional one may stay empty. [fieldErrors] are the server's messages per field (a 422), shown until the field is
/// edited. Arabic-Indic digits are turned into Latin ones as they are typed.
class PatientIdentityForm extends StatefulWidget {
  const PatientIdentityForm({
    super.key,
    this.initial = const NewPatient(fullName: ''),
    this.uncertain = const {},
    this.unread = const {},
    this.fieldErrors = const {},
    required this.onSubmit,
    this.busy = false,
    this.submitLabel,
  });

  final NewPatient initial;
  final Set<PatientField> uncertain;
  final Set<PatientField> unread;
  final Map<PatientField, String> fieldErrors;
  final ValueChanged<NewPatient> onSubmit;
  final bool busy;
  final String? submitLabel;

  @override
  State<PatientIdentityForm> createState() => _PatientIdentityFormState();
}

class _PatientIdentityFormState extends State<PatientIdentityForm> {
  final _form = GlobalKey<FormState>();
  late final Map<PatientField, TextEditingController> _text = {
    PatientField.fullName: TextEditingController(text: widget.initial.fullName),
    PatientField.nationalId: TextEditingController(text: latinDigits(widget.initial.nationalId ?? '')),
    PatientField.mobile: TextEditingController(text: widget.initial.mobile == null ? '' : SaudiMobile.display(latinDigits(widget.initial.mobile!))),
    PatientField.age: TextEditingController(text: widget.initial.age?.toString() ?? ''),
    PatientField.fileNo: TextEditingController(text: latinDigits(widget.initial.fileNo ?? '')),
  };
  late final Map<PatientField, FocusNode> _focus = {for (final f in PatientField.values) f: FocusNode()..addListener(() => _onFocus(f))};

  /// «الجنس»: optional; null until chosen.
  late PatientSex? _sex = widget.initial.sex;
  final Set<PatientField> _touched = {};
  final Set<PatientField> _edited = {};

  /// «ليس لدى المريض جوال»: the guardian's number is entered instead.
  late bool _noPhone = widget.initial.mobileOwner == MobileOwner.guardian && !widget.initial.isMinor;

  /// The guardian switch as the user left it; null until touched, so it follows its default (on).
  late bool? _guardianChoice = widget.initial.mobileOwner == MobileOwner.guardian ? true : null;
  late bool _idChecked = widget.initial.idDocumentChecked;

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _onFocus(PatientField field) {
    final node = _focus[field]!;
    if (node.hasFocus) {
      _touch(field);
    } else if (field == PatientField.mobile) {
      // Leaving the field shows a valid number in one form: `050 000 0123`.
      final c = _text[field]!;
      final shown = SaudiMobile.display(c.text.trim());
      if (shown != c.text && SaudiMobile.isValid(c.text)) c.text = shown;
    }
  }

  void _touch(PatientField field) {
    if (widget.uncertain.contains(field) && !_touched.contains(field)) setState(() => _touched.add(field));
  }

  void _changed(PatientField field) {
    _touch(field);
    setState(() => _edited.add(field));
  }

  bool _pending(PatientField field) => widget.uncertain.contains(field) && !_touched.contains(field);

  bool _unreadShown(PatientField field) => widget.unread.contains(field) && _text[field]!.text.trim().isEmpty;

  bool get _blocked => widget.uncertain.any(_pending);

  int? get _age {
    final t = latinDigits(_text[PatientField.age]!.text).trim();
    final v = int.tryParse(t);
    return v == null || v < 0 || v > NewPatient.maxAge ? null : v;
  }

  bool get _minor => (_age ?? NewPatient.adultAge) < NewPatient.adultAge;

  /// The guardian switch is offered for a minor or a patient without a phone, and is on by default there.
  bool get _guardianShown => _minor || _noPhone;

  bool get _guardian => _guardianShown && (_guardianChoice ?? true);

  void _submit() {
    if (_blocked || widget.busy) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    String? optional(String v) => v.trim().isEmpty ? null : v.trim();
    widget.onSubmit(
      NewPatient(
        fullName: _text[PatientField.fullName]!.text.trim().replaceAll(RegExp(r'\s+'), ' '),
        nationalId: normaliseNationalId(_text[PatientField.nationalId]!.text),
        mobile: SaudiMobile.normalise(_text[PatientField.mobile]!.text),
        mobileOwner: _guardian ? MobileOwner.guardian : MobileOwner.patient,
        age: _age,
        sex: _sex,
        fileNo: optional(latinDigits(_text[PatientField.fileNo]!.text))?.toUpperCase(),
        idDocumentChecked: _idChecked,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final unreadRequired = widget.unread.where((f) => f.required && _unreadShown(f)).isNotEmpty;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(
            PatientField.fullName,
            label: l10n.patientFullNameLabel,
            hint: l10n.patientFullNameHint,
            icon: LucideIcons.user,
            action: TextInputAction.next,
            validator: (v) => (v ?? '').trim().length < 3 ? l10n.patientNameRequired : null,
          ),
          const SizedBox(height: 14),
          _field(
            PatientField.nationalId,
            label: l10n.patientNationalIdLabel,
            hint: l10n.patientNationalIdHint,
            icon: LucideIcons.idCard,
            keyboard: TextInputType.number,
            ltrValue: true,
            formatters: [const LatinDigitsFormatter(), FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
            action: TextInputAction.next,
            validator: (v) {
              final id = normaliseNationalId(v ?? '');
              if (id == null) return l10n.cr1NationalIdRequired;
              return isValidNationalId(id) ? null : l10n.patientNationalIdInvalid;
            },
          ),
          const SizedBox(height: 14),
          _field(
            PatientField.age,
            label: l10n.cr1AgeLabel,
            hint: l10n.cr1AgeHint,
            helper: l10n.cr1AgeHelper,
            icon: LucideIcons.cake,
            keyboard: TextInputType.number,
            ltrValue: true,
            formatters: [const LatinDigitsFormatter(), FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
            action: TextInputAction.next,
            validator: (v) => (v ?? '').trim().isEmpty || _age != null ? null : l10n.cr1AgeInvalid,
          ),
          const SizedBox(height: 14),
          _SexPicker(value: _sex, enabled: !widget.busy, onChanged: (v) => setState(() => _sex = v)),
          const SizedBox(height: 14),
          _field(
            PatientField.mobile,
            label: _guardian ? l10n.cr1MobileGuardianLabel : l10n.cr1MobileLabel,
            hint: l10n.cr1MobileHint,
            icon: LucideIcons.smartphone,
            keyboard: TextInputType.phone,
            ltrValue: true,
            formatters: [const LatinDigitsFormatter(), FilteringTextInputFormatter.allow(RegExp(r'[\d+ \-]')), LengthLimitingTextInputFormatter(17)],
            action: TextInputAction.next,
            validator: (v) {
              if ((v ?? '').trim().isEmpty) return l10n.cr1MobileRequired;
              return SaudiMobile.isValid(v!) ? null : l10n.cr1MobileInvalid;
            },
          ),
          const SizedBox(height: 4),
          CheckboxListTile(
            key: const Key('patient-no-phone'),
            value: _noPhone,
            onChanged: widget.busy ? null : (v) => setState(() => _noPhone = v ?? false),
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.cr1NoPhone, style: const TextStyle(fontSize: 14)),
          ),
          if (_guardianShown)
            Material(
              key: const Key('patient-guardian-box'),
              color: AppColors.blue50,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.blueLine),
              ),
              child: SwitchListTile(
                key: const Key('patient-mobile-guardian'),
                value: _guardian,
                onChanged: widget.busy ? null : (v) => setState(() => _guardianChoice = v),
                contentPadding: const EdgeInsetsDirectional.only(start: 12, end: 6),
                secondary: Icon(LucideIcons.shieldUser, color: AppColors.blue600),
                title: Text(l10n.cr1MobileGuardianSwitch, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                subtitle: Text(_minor ? l10n.cr1MobileGuardianMinor : l10n.cr1MobileGuardianNoPhone, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
              ),
            ),
          const SizedBox(height: 14),
          _field(
            PatientField.fileNo,
            label: l10n.patientFileNoLabel,
            hint: l10n.patientFileNoHint,
            icon: LucideIcons.folderOpen,
            ltrValue: true,
            formatters: [const LatinDigitsFormatter(), LengthLimitingTextInputFormatter(40)],
            action: TextInputAction.done,
            validator: (v) => (v ?? '').trim().isEmpty || isValidFileNo(v!) ? null : l10n.patientFileNoInvalid,
          ),
          const SizedBox(height: 10),
          CheckboxListTile(
            key: const Key('patient-id-document-checked'),
            value: _idChecked,
            onChanged: widget.busy ? null : (v) => setState(() => _idChecked = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l10n.cr1IdDocumentChecked, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
            subtitle: Text(l10n.cr1IdDocumentCheckedHint, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          ),
          const SizedBox(height: 14),
          if (unreadRequired) ...[
            _Note(key: const Key('patient-unread-pending'), icon: LucideIcons.eyeOff, color: AppColors.violet600, text: l10n.cr1UnreadPending),
            const SizedBox(height: 8),
          ],
          if (_blocked) ...[
            _Note(key: const Key('patient-uncertain-pending'), icon: LucideIcons.eye, color: AppColors.amberInk, text: l10n.patientUncertainPending),
            const SizedBox(height: 10),
          ],
          FilledButton(
            key: const Key('patient-submit'),
            onPressed: _blocked || widget.busy ? null : _submit,
            child: widget.busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : Text(widget.submitLabel ?? l10n.patientContinue),
          ),
        ],
      ),
    );
  }

  Widget _field(
    PatientField field, {
    required String label,
    required String hint,
    required IconData icon,
    String? helper,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    TextInputAction? action,
    String? Function(String?)? validator,
    bool ltrValue = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final pending = _pending(field);
    final unread = !pending && _unreadShown(field);
    final color = pending ? AppColors.amber600 : AppColors.violet600;
    final marked = pending || unread;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: 1.8),
    );
    final note = pending
        ? l10n.patientUncertainField
        : unread
        ? (field.required ? l10n.cr1UnreadRequired : l10n.cr1UnreadOptional)
        : helper;
    final serverError = _edited.contains(field) ? null : widget.fieldErrors[field];
    return TextFormField(
      key: Key('patient-field-${field.name}'),
      controller: _text[field],
      focusNode: _focus[field],
      enabled: !widget.busy,
      keyboardType: keyboard,
      inputFormatters: formatters,
      textInputAction: action,
      textDirection: ltrValue ? TextDirection.ltr : null,
      textAlign: ltrValue && Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.start,
      validator: validator,
      forceErrorText: serverError,
      onChanged: (_) => _changed(field),
      onFieldSubmitted: (_) => action == TextInputAction.done ? _submit() : null,
      decoration: InputDecoration(
        labelText: field.required ? '$label *' : label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 20),
        suffixIcon: pending
            ? Icon(LucideIcons.triangleAlert, color: color, key: Key('patient-uncertain-${field.name}'))
            : unread
            ? Icon(LucideIcons.eyeOff, color: color, key: Key('patient-unread-${field.name}'))
            : null,
        helperText: note,
        helperMaxLines: 3,
        helperStyle: marked ? TextStyle(color: pending ? AppColors.amberInk : AppColors.violet600, fontWeight: FontWeight.w600) : null,
        filled: marked ? true : null,
        fillColor: pending
            ? AppColors.amber50
            : unread
            ? AppColors.violet50
            : null,
        enabledBorder: marked ? border : null,
        focusedBorder: marked ? border : null,
      ),
    );
  }
}

/// «الجنس»: two tiles with the male and female symbols, as the paper form's two boxes. Optional: tapping the chosen
/// one clears it.
class _SexPicker extends StatelessWidget {
  const _SexPicker({required this.value, required this.enabled, required this.onChanged});

  final PatientSex? value;
  final bool enabled;
  final ValueChanged<PatientSex?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: const Key('patient-sex'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(LucideIcons.venusAndMars, size: 18, color: AppColors.muted),
            const SizedBox(width: 6),
            Text(
              l10n.patientSexLabel,
              style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink2),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (i, sex) in PatientSex.values.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: _SexOption(
                  sex: sex,
                  label: sex == PatientSex.male ? l10n.patientSexMale : l10n.patientSexFemale,
                  selected: value == sex,
                  onTap: enabled ? () => onChanged(value == sex ? null : sex) : null,
                ),
              ),
            ],
          ],
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 12, top: 6),
          child: Text(l10n.patientSexHelper, style: TextStyle(fontSize: 12, color: AppColors.muted)),
        ),
      ],
    );
  }
}

class _SexOption extends StatelessWidget {
  const _SexOption({required this.sex, required this.label, required this.selected, required this.onTap});

  final PatientSex sex;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.blue600 : AppColors.ink2;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        key: Key('patient-sex-${sex.name}'),
        color: selected ? AppColors.blue50 : AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? AppColors.blue600 : AppColors.line, width: selected ? 1.6 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(sex == PatientSex.male ? LucideIcons.mars : LucideIcons.venus, size: 20, color: color),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: color),
                  ),
                ),
                if (selected) ...[const SizedBox(width: 6), Icon(LucideIcons.circleCheck, size: 16, color: color)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: 6),
      Expanded(
        child: Text(text, style: TextStyle(color: color, fontSize: 13)),
      ),
    ],
  );
}

/// Arabic-Indic and Eastern Arabic-Indic digits become Latin digits as they are typed.
class LatinDigitsFormatter extends TextInputFormatter {
  const LatinDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = latinDigits(newValue.text);
    return text == newValue.text ? newValue : newValue.copyWith(text: text);
  }
}
