import 'package:dl_core/security/app_lock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_repository.dart';
import '../../auth/presentation/auth_controller.dart';

/// Leaving patient mode is for the clinic user only (plan §8.2): it asks for their app lock.
abstract interface class StaffVerifier {
  /// True when the signed-in clinic user proved it is them.
  Future<bool> verify(BuildContext context);
}

/// The staff app lock of dl_core: the device biometric (or passcode) when the lock is on and available; otherwise the
/// user's password, checked against the sign-in. The app lock protects the device and is not part of the consent
/// (contract §9.1).
class AppLockStaffVerifier implements StaffVerifier {
  AppLockStaffVerifier(this._ref);

  final Ref _ref;

  @override
  Future<bool> verify(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final lock = _ref.read(appLockProvider);
    if (lock.available && lock.enabled) {
      if (await _ref.read(biometricsProvider).authenticate(l10n.signStaffUnlockReason)) return true;
      if (!context.mounted) return false;
    }
    final session = _ref.read(authControllerProvider);
    if (session == null) return false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PasswordDialog(check: (password) => _ref.read(authRepositoryProvider).login(session.phone, password)),
    );
    return ok ?? false;
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.check});

  final Future<Object?> Function(String password) check;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  bool _wrong = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_password.text.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _wrong = false;
    });
    try {
      await widget.check(_password.text);
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException {
      if (mounted) setState(() => _wrong = true);
    } on Object {
      if (mounted) setState(() => _wrong = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const Key('staff-verify-dialog'),
      icon: const Icon(LucideIcons.lock),
      title: Text(l10n.signStaffUnlockTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.signStaffUnlockBody),
          const SizedBox(height: 12),
          TextField(
            key: const Key('staff-verify-password'),
            controller: _password,
            obscureText: true,
            autofocus: true,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(labelText: l10n.signStaffPassword, errorText: _wrong ? l10n.signStaffPasswordWrong : null),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: Text(l10n.signCancel)),
        FilledButton(key: const Key('staff-verify-submit'), onPressed: _busy ? null : _submit, child: Text(l10n.signStaffUnlockButton)),
      ],
    );
  }
}
