import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/clinic_models.dart';

/// The clinic's editable fields: the Arabic name (required), the English name, city, address, phone and licence.
/// Used to create the first clinic, another clinic, and to edit one.
class ClinicForm extends StatefulWidget {
  const ClinicForm({super.key, required this.initial, required this.submitLabel, required this.onSubmit, this.busy = false});

  final ClinicDraft initial;
  final String submitLabel;
  final bool busy;
  final ValueChanged<ClinicDraft> onSubmit;

  @override
  State<ClinicForm> createState() => _ClinicFormState();
}

class _ClinicFormState extends State<ClinicForm> {
  final _form = GlobalKey<FormState>();
  late final _nameAr = TextEditingController(text: widget.initial.nameAr);
  late final _nameEn = TextEditingController(text: widget.initial.nameEn);
  late final _city = TextEditingController(text: widget.initial.city);
  late final _address = TextEditingController(text: widget.initial.address);
  late final _phone = TextEditingController(text: widget.initial.phone);
  late final _licence = TextEditingController(text: widget.initial.licenceNo);

  @override
  void dispose() {
    for (final c in [_nameAr, _nameEn, _city, _address, _phone, _licence]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (widget.busy || !(_form.currentState?.validate() ?? false)) return;
    widget.onSubmit(
      ClinicDraft(nameAr: _nameAr.text, nameEn: _nameEn.text, city: _city.text, address: _address.text, phone: _phone.text, licenceNo: _licence.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget field(String key, TextEditingController c, String label, {bool required = false, bool ltr = false, TextInputType? keyboard}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: Key('clinic-form-$key'),
        controller: c,
        textDirection: ltr ? TextDirection.ltr : null,
        keyboardType: keyboard,
        textInputAction: TextInputAction.next,
        validator: required ? (v) => (v == null || v.trim().isEmpty) ? l10n.signInFieldRequired : null : null,
        decoration: InputDecoration(labelText: label),
      ),
    );

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          field('name-ar', _nameAr, l10n.clinicFieldNameAr, required: true),
          field('name-en', _nameEn, l10n.clinicFieldNameEn, ltr: true),
          field('city', _city, l10n.clinicFieldCity),
          field('address', _address, l10n.clinicFieldAddress),
          field('phone', _phone, l10n.clinicFieldPhone, ltr: true, keyboard: TextInputType.phone),
          field('licence', _licence, l10n.clinicFieldLicence, ltr: true),
          const SizedBox(height: 6),
          FilledButton(
            key: const Key('clinic-form-submit'),
            onPressed: widget.busy ? null : _submit,
            child: widget.busy
                ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).colorScheme.onPrimary))
                : Text(widget.submitLabel),
          ),
        ],
      ),
    );
  }
}
