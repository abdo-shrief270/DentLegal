import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../data/fake_auth_repository.dart';
import '../domain/auth_repository.dart';
import 'auth_controller.dart';

/// «تفعيل الحساب»: phone number + the activation code from the platform's admin + a new password. Used for the first
/// sign-in and after a forgotten password (the admin issues «رمز دخول جديد»; other devices are signed out).
class ActivatePage extends ConsumerStatefulWidget {
  const ActivatePage({super.key});
  @override
  ConsumerState<ActivatePage> createState() => _ActivatePageState();
}

class _ActivatePageState extends ConsumerState<ActivatePage> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  bool get _phoneValid => RegExp(r'^5\d{8}$').hasMatch(_phone.text.replaceAll(' ', ''));
  bool get _codeValid => _code.text.replaceAll(RegExp('[^A-Za-z0-9]'), '').length == 8;
  bool get _passwordValid => FakeAuthRepository.isStrongPassword(_password.text);
  bool get _matches => _password.text == _confirm.text;
  bool get _valid => _phoneValid && _codeValid && _passwordValid && _matches;

  @override
  void dispose() {
    for (final c in [_phone, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // The router moves on when the session changes (profile completion for a new account, otherwise home).
      await ref.read(authControllerProvider.notifier).activate(_phone.text.replaceAll(' ', ''), _code.text, _password.text);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _changed(String _) => setState(() => _error = null);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: SafeArea(
      child: AutofillGroup(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
          children: [
            Text('تفعيل الحساب', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            const Text('أدخل رقم جوالك ورمز التفعيل الذي وصلك من إدارة المنصة، ثم اختر كلمة مرور.', style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 22),
            const _Label('رقم الجوال'),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
                textInputAction: TextInputAction.next,
                onChanged: _changed,
                decoration: const InputDecoration(
                  hintText: '5X XXX XXXX',
                  prefixIcon: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('+966', style: TextStyle(color: AppColors.muted)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const _Label('رمز التفعيل'),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9- ]')),
                  LengthLimitingTextInputFormatter(10),
                  TextInputFormatter.withFunction((_, next) => next.copyWith(text: next.text.toUpperCase())),
                ],
                textInputAction: TextInputAction.next,
                onChanged: _changed,
                style: const TextStyle(letterSpacing: 3, fontWeight: FontWeight.w600),
                decoration: const InputDecoration(hintText: 'XXXX-XXXX'),
              ),
            ),
            const SizedBox(height: 14),
            const _Label('كلمة المرور الجديدة'),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: _password,
                obscureText: _obscure,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                onChanged: _changed,
                decoration: InputDecoration(
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '10 أحرف على الأقل، تجمع بين حروف إنجليزية وأرقام.',
              style: TextStyle(fontSize: 12, color: _password.text.isEmpty || _passwordValid ? AppColors.muted : AppColors.red600),
            ),
            const SizedBox(height: 14),
            const _Label('تأكيد كلمة المرور'),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: _confirm,
                obscureText: _obscure,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onChanged: _changed,
                onSubmitted: (_) => _valid && !_loading ? _submit() : null,
                decoration: InputDecoration(errorText: _confirm.text.isNotEmpty && !_matches ? 'كلمتا المرور غير متطابقتين.' : _error, errorMaxLines: 3),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _valid && !_loading ? _submit : null,
              child: _loading
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('تفعيل ودخول'),
            ),
            const SizedBox(height: 14),
            const Text(
              'الرمز لمرة واحدة. إن انتهت صلاحيته أو نسيت كلمة المرور لاحقًا، اطلب رمزًا جديدًا من إدارة المنصة.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
  );
}
