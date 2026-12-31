import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/mock_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/language_button.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../clinics/data/fake_clinic_store.dart';
import '../../clinics/presentation/clinic_ui.dart';
import '../domain/staff_activation_repository.dart' show StaffPasswordRule;
import 'staff_providers.dart';

/// A clinic employee's first sign-in: their mobile number, the one-time access code the clinic gave them, and a new
/// password (`POST /dc/staff/activate`). Then they are signed in; later they sign in with phone and password.
class StaffActivationPage extends ConsumerStatefulWidget {
  const StaffActivationPage({super.key});

  @override
  ConsumerState<StaffActivationPage> createState() => _StaffActivationPageState();
}

class _StaffActivationPageState extends ConsumerState<StaffActivationPage> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_phone, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await ref.read(staffActivationRepositoryProvider).activate(phone: _phone.text, accessCode: _code.text, password: _password.text);
      // The router moves on: the entitlement check, the clinic, then home.
      ref.read(authControllerProvider.notifier).signedIn(session);
    } on Object catch (e) {
      if (mounted) setState(() => _error = clinicErrorText(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String? required(String? v) => (v == null || v.trim().isEmpty) ? l10n.signInFieldRequired : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.staffActivateTitle),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/sign-in')),
        actions: const [LanguageButton(), SizedBox(width: 8)],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Form(
              key: _form,
              child: AutofillGroup(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                  children: [
                    Center(
                      child: CircleAvatar(
                        radius: 32,
                        backgroundColor: BrandColors.soft,
                        child: Icon(LucideIcons.keyRound, size: 28, color: BrandColors.primary),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.staffActivateBody,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      key: const Key('activate-phone'),
                      controller: _phone,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.phone,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      textInputAction: TextInputAction.next,
                      validator: required,
                      decoration: InputDecoration(labelText: l10n.staffFieldPhone, hintText: '05X XXX XXXX'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('activate-code'),
                      controller: _code,
                      textDirection: TextDirection.ltr,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.next,
                      validator: required,
                      decoration: InputDecoration(labelText: l10n.staffActivateCode, hintText: 'XXXX-XXXX'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('activate-password'),
                      controller: _password,
                      textDirection: TextDirection.ltr,
                      obscureText: _obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.next,
                      validator: (v) => StaffPasswordRule.ok(v ?? '') ? null : l10n.staffActivatePasswordShort,
                      decoration: InputDecoration(
                        labelText: l10n.staffActivateNewPassword,
                        helperText: l10n.staffActivatePasswordRule,
                        suffixIcon: IconButton(
                          tooltip: _obscure ? l10n.signInShowPassword : l10n.signInHidePassword,
                          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('activate-confirm'),
                      controller: _confirm,
                      textDirection: TextDirection.ltr,
                      obscureText: _obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) => v != _password.text ? l10n.staffActivatePasswordMismatch : null,
                      decoration: InputDecoration(labelText: l10n.staffActivateConfirmPassword),
                    ),
                    if (_error case final error?) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          key: const Key('activate-error'),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.red50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.redLine),
                          ),
                          child: Text(
                            error,
                            style: TextStyle(color: AppColors.red600, fontWeight: FontWeight.w600, fontSize: 13.5),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      key: const Key('activate-submit'),
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).colorScheme.onPrimary))
                          : Text(l10n.staffActivateSubmit),
                    ),
                    if (MockBadge.visible && ApiConfig.mockData) ...[
                      const SizedBox(height: 12),
                      Text(
                        l10n.staffActivateDemoHint(ltr('0${FakeClinicStore.reemPhone}'), ltr(FakeClinicStore.reemCode)),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: AppColors.faint),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
