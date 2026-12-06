import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/mock_badge.dart';
import '../data/fake_auth_repository.dart';
import '../domain/auth_repository.dart';
import 'auth_controller.dart';

/// «تسجيل الدخول» (m02): phone number or email + password. New dentists and forgotten passwords go through
/// «لديّ رمز تفعيل» with the code from the platform's admin (no SMS or email provider).
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  bool get _valid => _login.text.trim().length >= 5 && _password.text.isNotEmpty;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // The router moves on when the session changes (home, or profile completion first).
      await ref.read(authControllerProvider.notifier).login(_login.text, _password.text);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: const [Padding(padding: EdgeInsetsDirectional.only(end: 16), child: MockBadge())],
    ),
    body: SafeArea(
      child: AutofillGroup(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
          children: [
            Text('أهلًا بعودتك', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            const Text('سجّل الدخول برقم جوالك أو بريدك وكلمة المرور.', style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 24),
            const Text('رقم الجوال أو البريد الإلكتروني', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: _login,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                autofillHints: const [AutofillHints.username, AutofillHints.telephoneNumber, AutofillHints.email],
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _error = null),
                decoration: const InputDecoration(hintText: '05X XXX XXXX'),
              ),
            ),
            const SizedBox(height: 14),
            const Text('كلمة المرور', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: _password,
                obscureText: _obscure,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _valid && !_loading ? _submit() : null,
                decoration: InputDecoration(
                  errorText: _error,
                  errorMaxLines: 3,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _valid && !_loading ? _submit : null,
              child: _loading
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('دخول'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _loading ? null : () => context.push('/activate'), child: const Text('لديّ رمز تفعيل')),
            const SizedBox(height: 14),
            const Text(
              'أول مرة أو نسيت كلمة المرور؟ اطلب رمز تفعيل من إدارة المنصة، ثم اختر «لديّ رمز تفعيل».',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 20),
            const Text(
              'بتسجيل الدخول فإنك توافق على الشروط والأحكام وسياسة الخصوصية.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            if (MockBadge.enabled) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.amber50, borderRadius: BorderRadius.circular(14)),
                child: Text(
                  'للتجربة: ${FakeAuthRepository.demoPhone} أو ${FakeAuthRepository.demoEmail} وكلمة المرور ${FakeAuthRepository.demoPassword}. '
                  'أو «لديّ رمز تفعيل» بأي رقم يبدأ بـ 5 والرمز ${FakeAuthRepository.demoActivationCode} لحساب جديد.',
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF7A4A00)),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
