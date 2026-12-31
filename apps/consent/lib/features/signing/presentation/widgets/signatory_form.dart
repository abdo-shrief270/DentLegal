import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/signing_models.dart';

/// Staff choose who signs before the device goes to the patient: the patient, or a guardian or representative with
/// their name, relation and ID number. A minor's record is signed by the guardian only, never the patient or a
/// representative (contract §11: `signatory.role: guardian_required`). For the patient, only the role is sent.
class SignatoryForm extends StatefulWidget {
  const SignatoryForm({super.key, required this.patientName, required this.isMinor, required this.busy, required this.onStart, this.error});

  final String patientName;
  final bool isMinor;
  final bool busy;
  final String? error;
  final ValueChanged<SignatoryInput> onStart;

  @override
  State<SignatoryForm> createState() => _SignatoryFormState();
}

class _SignatoryFormState extends State<SignatoryForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _relation = TextEditingController();
  final _id = TextEditingController();
  late SignatoryRole _role = widget.isMinor ? SignatoryRole.guardian : SignatoryRole.patient;

  @override
  void dispose() {
    _name.dispose();
    _relation.dispose();
    _id.dispose();
    super.dispose();
  }

  bool _allowed(SignatoryRole role) => !widget.isMinor || role == SignatoryRole.guardian;

  /// Arabic-Indic digits typed on an Arabic keyboard count as digits.
  static String _digits(String v) => v.trim().replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}');

  void _start() {
    if (_role != SignatoryRole.patient && !(_form.currentState?.validate() ?? false)) return;
    widget.onStart(
      _role == SignatoryRole.patient
          ? const SignatoryInput.patient()
          : SignatoryInput(role: _role, fullName: _name.text.trim(), relation: _relation.text.trim(), idNumber: _digits(_id.text)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final needsDetails = _role != SignatoryRole.patient;
    String? required(String? v) => v == null || v.trim().isEmpty ? l10n.signFieldRequired : null;
    return Form(
      key: _form,
      child: ListView(
        key: const Key('signatory-form'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(l10n.signSignatoryTitle, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(l10n.signSignatoryIntro(widget.patientName), style: TextStyle(color: AppColors.muted)),
          if (widget.isMinor) ...[
            const SizedBox(height: 12),
            AppCard(
              key: const Key('signatory-minor-note'),
              color: AppColors.amber50,
              borderColor: AppColors.amberLine,
              child: Row(
                children: [
                  Icon(LucideIcons.baby, color: AppColors.amber600),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(l10n.signSignatoryMinorNote, style: TextStyle(color: AppColors.amberInk)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          for (final (role, icon, label) in [
            (SignatoryRole.patient, LucideIcons.user, l10n.signRolePatient),
            (SignatoryRole.guardian, LucideIcons.users, l10n.signRoleGuardian),
            (SignatoryRole.representative, LucideIcons.handshake, l10n.signRoleRepresentative),
          ]) ...[
            _RoleTile(
              key: Key('signatory-role-${role.name}'),
              icon: icon,
              label: label,
              selected: _role == role,
              enabled: _allowed(role) && !widget.busy,
              onTap: () => setState(() => _role = role),
            ),
            const SizedBox(height: 8),
          ],
          if (needsDetails) ...[
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('signatory-name'),
              controller: _name,
              enabled: !widget.busy,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: l10n.signSignatoryName, prefixIcon: const Icon(LucideIcons.userRound, size: 20)),
              validator: required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('signatory-relation'),
              controller: _relation,
              enabled: !widget.busy,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: l10n.signSignatoryRelation,
                hintText: l10n.signSignatoryRelationHint,
                prefixIcon: const Icon(LucideIcons.heartHandshake, size: 20),
              ),
              validator: required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('signatory-id'),
              controller: _id,
              enabled: !widget.busy,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]')), LengthLimitingTextInputFormatter(10)],
              decoration: InputDecoration(labelText: l10n.signSignatoryId, prefixIcon: const Icon(LucideIcons.idCard, size: 20)),
              validator: (v) {
                if (required(v) case final e?) return e;
                return RegExp(r'^[12]\d{9}$').hasMatch(_digits(v!)) ? null : l10n.signSignatoryIdInvalid;
              },
            ),
          ],
          if (widget.error != null) ...[
            const SizedBox(height: 12),
            Text(
              widget.error!,
              key: const Key('signatory-error'),
              style: TextStyle(color: AppColors.red600, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 18),
          AppCard(
            color: BrandColors.soft,
            child: Row(
              children: [
                Icon(LucideIcons.tabletSmartphone, color: BrandColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(l10n.signSignatoryHandOver, style: TextStyle(color: AppColors.ink2, fontSize: 13)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const Key('signatory-start'),
            onPressed: widget.busy || !_allowed(_role) ? null : _start,
            style: FilledButton.styleFrom(backgroundColor: BrandColors.primary, minimumSize: const Size.fromHeight(50)),
            icon: widget.busy
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(LucideIcons.play, size: 18),
            label: Text(l10n.signStartPatientMode),
          ),
        ],
      ),
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({super.key, required this.icon, required this.label, required this.selected, required this.enabled, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = !enabled ? AppColors.faint : (selected ? BrandColors.primary : AppColors.ink2);
    return Semantics(
      selected: selected,
      button: true,
      enabled: enabled,
      child: AppCard(
        color: selected ? BrandColors.soft : AppColors.surface,
        borderColor: selected ? BrandColors.primary : AppColors.line,
        onTap: enabled ? onTap : null,
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontWeight: FontWeight.w700, color: color),
              ),
            ),
            Icon(selected ? LucideIcons.circleCheckBig : LucideIcons.circle, color: color, size: 20),
          ],
        ),
      ),
    );
  }
}
