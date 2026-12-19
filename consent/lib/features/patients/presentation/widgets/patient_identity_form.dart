import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/app_localizations.dart';
import '../../domain/patient.dart';
import '../../domain/patient_query.dart';

enum PatientField { fullName, nationalId, fileNo }

/// The three identity fields of a patient: full name, national ID (optional) and file number (optional).
///
/// Built to be reused by the examination-sheet reading: [initial] pre-fills the fields, and every field in [uncertain]
/// is highlighted and blocks [onSubmit] until the user has touched it (focused or edited it). Arabic-Indic digits are
/// turned into Latin ones as they are typed.
class PatientIdentityForm extends StatefulWidget {
  const PatientIdentityForm({
    super.key,
    this.initial = const NewPatient(fullName: ''),
    this.uncertain = const {},
    required this.onSubmit,
    this.busy = false,
    this.submitLabel,
  });

  final NewPatient initial;
  final Set<PatientField> uncertain;
  final ValueChanged<NewPatient> onSubmit;
  final bool busy;
  final String? submitLabel;

  @override
  State<PatientIdentityForm> createState() => _PatientIdentityFormState();
}

class _PatientIdentityFormState extends State<PatientIdentityForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial.fullName);
  late final _nationalId = TextEditingController(text: latinDigits(widget.initial.nationalId ?? ''));
  late final _fileNo = TextEditingController(text: latinDigits(widget.initial.fileNo ?? ''));
  late final Map<PatientField, FocusNode> _focus = {for (final f in PatientField.values) f: FocusNode()..addListener(() => _onFocus(f))};
  final Set<PatientField> _touched = {};

  @override
  void dispose() {
    for (final c in [_name, _nationalId, _fileNo]) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _onFocus(PatientField field) {
    if (_focus[field]!.hasFocus) _touch(field);
  }

  void _touch(PatientField field) {
    if (widget.uncertain.contains(field) && !_touched.contains(field)) setState(() => _touched.add(field));
  }

  bool _pending(PatientField field) => widget.uncertain.contains(field) && !_touched.contains(field);

  bool get _blocked => widget.uncertain.any(_pending);

  void _submit() {
    if (_blocked || widget.busy) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    String? optional(String v) => v.trim().isEmpty ? null : v.trim();
    widget.onSubmit(
      NewPatient(
        fullName: _name.text.trim().replaceAll(RegExp(r'\s+'), ' '),
        nationalId: normaliseNationalId(_nationalId.text),
        fileNo: optional(latinDigits(_fileNo.text))?.toUpperCase(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(
            PatientField.fullName,
            controller: _name,
            label: l10n.patientFullNameLabel,
            hint: l10n.patientFullNameHint,
            icon: LucideIcons.user,
            action: TextInputAction.next,
            validator: (v) => (v ?? '').trim().length < 3 ? l10n.patientNameRequired : null,
          ),
          const SizedBox(height: 14),
          _field(
            PatientField.nationalId,
            controller: _nationalId,
            label: l10n.patientNationalIdLabel,
            hint: l10n.patientNationalIdHint,
            icon: LucideIcons.idCard,
            keyboard: TextInputType.number,
            ltrValue: true,
            formatters: [const LatinDigitsFormatter(), FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
            action: TextInputAction.next,
            validator: (v) {
              final id = normaliseNationalId(v ?? '');
              return id == null || isValidNationalId(id) ? null : l10n.patientNationalIdInvalid;
            },
          ),
          const SizedBox(height: 14),
          _field(
            PatientField.fileNo,
            controller: _fileNo,
            label: l10n.patientFileNoLabel,
            hint: l10n.patientFileNoHint,
            icon: LucideIcons.folderOpen,
            ltrValue: true,
            formatters: [const LatinDigitsFormatter(), LengthLimitingTextInputFormatter(40)],
            action: TextInputAction.done,
            validator: (v) => (v ?? '').trim().isEmpty || isValidFileNo(v!) ? null : l10n.patientFileNoInvalid,
          ),
          const SizedBox(height: 22),
          if (_blocked) ...[
            Row(
              children: [
                Icon(LucideIcons.eye, size: 16, color: AppColors.amberInk),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.patientUncertainPending,
                    key: const Key('patient-uncertain-pending'),
                    style: TextStyle(color: AppColors.amberInk, fontSize: 13),
                  ),
                ),
              ],
            ),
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
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    TextInputAction? action,
    String? Function(String?)? validator,
    bool ltrValue = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final pending = _pending(field);
    final amber = AppColors.amber600;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: amber, width: 1.8),
    );
    return TextFormField(
      key: Key('patient-field-${field.name}'),
      controller: controller,
      focusNode: _focus[field],
      enabled: !widget.busy,
      keyboardType: keyboard,
      inputFormatters: formatters,
      textInputAction: action,
      textDirection: ltrValue ? TextDirection.ltr : null,
      textAlign: ltrValue && Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.start,
      validator: validator,
      onChanged: (_) => _touch(field),
      onFieldSubmitted: (_) => action == TextInputAction.done ? _submit() : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 20),
        suffixIcon: pending ? Icon(LucideIcons.triangleAlert, color: amber, key: Key('patient-uncertain-${field.name}')) : null,
        helperText: pending ? l10n.patientUncertainField : null,
        helperStyle: TextStyle(color: AppColors.amberInk, fontWeight: FontWeight.w600),
        filled: pending ? true : null,
        fillColor: pending ? AppColors.amber50 : null,
        enabledBorder: pending ? border : null,
        focusedBorder: pending ? border : null,
      ),
    );
  }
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
