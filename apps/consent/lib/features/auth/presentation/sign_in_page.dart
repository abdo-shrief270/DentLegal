import 'package:dl_core/api/api_config.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/mock_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/demo_badge.dart';
import '../../../core/widgets/language_button.dart';
import '../../../l10n/app_localizations.dart';
import '../data/fake_auth_repository.dart';
import '../domain/auth_repository.dart';
import 'auth_controller.dart';

/// Sign-in with the DentLegal account: mobile number or email + password. Activation and forgotten passwords are
/// handled in the DentLegal app.
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final _form = GlobalKey<FormState>();
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _errorCode;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _errorCode = null;
    });
    try {
      // The router moves on when the session changes (the entitlement check, then home).
      await ref.read(authControllerProvider.notifier).login(_login.text, _password.text);
    } on AuthException catch (e) {
      if (mounted) setState(() => _errorCode = e.code);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static String errorText(AppLocalizations l10n, String code) => switch (code) {
    AuthException.invalidCredentials || 'validation_failed' => l10n.signInInvalidCredentials,
    AuthException.accountNotActive => l10n.signInAccountNotActive,
    'network_error' || 'timeout' => l10n.signInNetworkError,
    'rate_limited' => l10n.signInRateLimited,
    _ => l10n.errorUnexpected,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    String? required(String? v) => (v == null || v.trim().isEmpty) ? l10n.signInFieldRequired : null;
    void clearError(String _) {
      if (_errorCode != null) setState(() => _errorCode = null);
    }

    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsetsDirectional.only(start: 16),
          child: Center(child: DemoBadge()),
        ),
        leadingWidth: 140,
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
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                  children: [
                    Center(child: Image.asset('assets/branding/splash_logo.png', width: 112, height: 112, semanticLabel: l10n.appName)),
                    Text(
                      l10n.appName,
                      textAlign: TextAlign.center,
                      style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.appTagline,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 28),
                    Text(l10n.signInTitle, style: text.titleLarge),
                    const SizedBox(height: 4),
                    Text(l10n.signInSubtitle, style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
                    const SizedBox(height: 18),
                    TextFormField(
                      key: const Key('sign-in-login'),
                      controller: _login,
                      // Numbers and emails read left to right in both languages.
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.username, AutofillHints.telephoneNumber, AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      onChanged: clearError,
                      validator: required,
                      decoration: InputDecoration(labelText: l10n.signInIdentifierLabel, hintText: '05X XXX XXXX'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('sign-in-password'),
                      controller: _password,
                      textDirection: TextDirection.ltr,
                      obscureText: _obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onChanged: clearError,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) => (v == null || v.isEmpty) ? l10n.signInFieldRequired : null,
                      decoration: InputDecoration(
                        labelText: l10n.signInPasswordLabel,
                        suffixIcon: IconButton(
                          tooltip: _obscure ? l10n.signInShowPassword : l10n.signInHidePassword,
                          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    if (_errorCode case final code?) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.red50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.redLine),
                          ),
                          child: Text(
                            errorText(l10n, code),
                            style: TextStyle(color: AppColors.red600, fontWeight: FontWeight.w600, fontSize: 13.5),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      key: const Key('sign-in-submit'),
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).colorScheme.onPrimary))
                          : Text(l10n.signInButton),
                    ),
                    const SizedBox(height: 8),
                    // Clinic employees start here with the one-time code from their clinic.
                    TextButton(key: const Key('sign-in-staff-activate'), onPressed: () => context.push('/staff-activate'), child: Text(l10n.staffActivateLink)),
                    const SizedBox(height: 8),
                    Text(
                      l10n.signInNoAccountHint,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                    if (MockBadge.visible && ApiConfig.mockData) ...[
                      const SizedBox(height: 12),
                      Text(
                        l10n.mockDemoHint(ltr(FakeAuthRepository.demoPhone), ltr(FakeAuthRepository.demoPassword)),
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
