import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_providers.dart';
import '../../consents/presentation/consent_routes.dart';
import '../domain/lifecycle_models.dart';
import 'lifecycle_errors.dart';
import 'lifecycle_providers.dart';
import 'widgets/signed_widgets.dart';

/// «سحب الموافقة» (§12.3): an optional reason, then a withdrawal record (a draft) whose preview opens, to present
/// and sign like any consent. The signed consent becomes `withdrawn` only once the withdrawal is finalised.
class WithdrawalPage extends ConsumerStatefulWidget {
  const WithdrawalPage({super.key, required this.consentId});

  final String consentId;

  @override
  ConsumerState<WithdrawalPage> createState() => _WithdrawalPageState();
}

class _WithdrawalPageState extends ConsumerState<WithdrawalPage> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _FollowUpScaffold(
      consentId: widget.consentId,
      title: l10n.finalWithdrawTitle,
      icon: LucideIcons.fileX2,
      intro: l10n.finalWithdrawIntro,
      submitKey: 'withdraw-submit',
      submitLabel: l10n.finalWithdrawSubmit,
      validate: () => true,
      create: () => ref.read(lifecycleRepositoryProvider).withdrawal(widget.consentId, reason: _reason.text),
      fields: [
        TextField(
          key: const Key('withdraw-reason'),
          controller: _reason,
          maxLength: maxWithdrawalReason,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(labelText: l10n.finalWithdrawReason, helperText: l10n.finalOptional, alignLabelWithHint: true),
        ),
      ],
    );
  }
}

/// «ملحق» (§12.3): the Arabic text (required), the English text (optional) and the reason (required), then an
/// addendum record (a draft) whose preview opens. The signed consent itself does not change.
class AddendumPage extends ConsumerStatefulWidget {
  const AddendumPage({super.key, required this.consentId});

  final String consentId;

  @override
  ConsumerState<AddendumPage> createState() => _AddendumPageState();
}

class _AddendumPageState extends ConsumerState<AddendumPage> {
  final _ar = TextEditingController();
  final _en = TextEditingController();
  final _reason = TextEditingController();
  bool _attempted = false;

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    _reason.dispose();
    super.dispose();
  }

  bool get _valid => _ar.text.trim().isNotEmpty && _reason.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String? required(TextEditingController c) => _attempted && c.text.trim().isEmpty ? l10n.finalRequired : null;
    return _FollowUpScaffold(
      consentId: widget.consentId,
      title: l10n.finalAddendumTitle,
      icon: LucideIcons.filePlus2,
      intro: l10n.finalAddendumIntro,
      submitKey: 'addendum-submit',
      submitLabel: l10n.finalAddendumSubmit,
      validate: () {
        setState(() => _attempted = true);
        return _valid;
      },
      create: () => ref.read(lifecycleRepositoryProvider).addendum(widget.consentId, AddendumInput(textAr: _ar.text, textEn: _en.text, reason: _reason.text)),
      fields: [
        Directionality(
          textDirection: TextDirection.rtl,
          child: TextField(
            key: const Key('addendum-text-ar'),
            controller: _ar,
            maxLength: AddendumInput.maxText,
            minLines: 4,
            maxLines: 10,
            onChanged: (_) => _attempted ? setState(() {}) : null,
            decoration: InputDecoration(labelText: l10n.finalAddendumTextAr, errorText: required(_ar), alignLabelWithHint: true),
          ),
        ),
        const SizedBox(height: 8),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            key: const Key('addendum-text-en'),
            controller: _en,
            maxLength: AddendumInput.maxText,
            minLines: 3,
            maxLines: 8,
            decoration: InputDecoration(labelText: l10n.finalAddendumTextEn, helperText: l10n.finalOptional, alignLabelWithHint: true),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('addendum-reason'),
          controller: _reason,
          maxLength: AddendumInput.maxReason,
          minLines: 2,
          maxLines: 4,
          onChanged: (_) => _attempted ? setState(() {}) : null,
          decoration: InputDecoration(labelText: l10n.finalAddendumReason, errorText: required(_reason), alignLabelWithHint: true),
        ),
      ],
    );
  }
}

/// The shared frame of the two forms: which signed consent, the fields, the error, and the button that creates the
/// record and opens its preview.
class _FollowUpScaffold extends ConsumerStatefulWidget {
  const _FollowUpScaffold({
    required this.consentId,
    required this.title,
    required this.icon,
    required this.intro,
    required this.submitKey,
    required this.submitLabel,
    required this.validate,
    required this.create,
    required this.fields,
  });

  final String consentId;
  final String title;
  final IconData icon;
  final String intro;
  final String submitKey;
  final String submitLabel;
  final bool Function() validate;
  final Future<Consent> Function() create;
  final List<Widget> fields;

  @override
  ConsumerState<_FollowUpScaffold> createState() => _FollowUpScaffoldState();
}

class _FollowUpScaffoldState extends ConsumerState<_FollowUpScaffold> {
  bool _busy = false;
  Object? _error;

  Future<void> _submit() async {
    if (_busy || !widget.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final created = await widget.create();
      if (!mounted) return;
      ref
        ..invalidate(consentDetailProvider(widget.consentId))
        ..invalidate(consentListProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.finalFollowUpCreated(ltr(created.summary.number)))));
      // The new record's preview, to present and sign it; back from there goes to that record.
      context.go(ConsentRoutes.preview(created.id));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final parent = ref.watch(consentDetailProvider(widget.consentId)).value;
    final openId = _error == null ? null : lifecycleErrorRecordId(_error!);
    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                key: Key('follow-up-${widget.submitKey}'),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  AppCard(
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: BrandColors.soft,
                          child: Icon(widget.icon, color: BrandColors.primary, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(parent?.summary.patientName ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                              const SizedBox(height: 2),
                              Text(
                                parent == null ? '' : l10n.finalFollowUpOf(ltr(parent.summary.number), clinicTimeLabel(parent.signedAt, parent.clinicTimezone)),
                                style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(widget.intro, style: TextStyle(color: AppColors.ink2, fontSize: 13.5, height: 1.55)),
                  const SizedBox(height: 16),
                  ...widget.fields,
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    LifecycleBanner(
                      key: const Key('follow-up-error'),
                      icon: LucideIcons.triangleAlert,
                      color: AppColors.red600,
                      background: AppColors.red50,
                      border: AppColors.redLine,
                      title: lifecycleErrorMessage(l10n, _error!),
                      action: openId == null
                          ? null
                          : TextButton(
                              key: const Key('follow-up-open-existing'),
                              onPressed: () => context.go(ConsentRoutes.detail(openId)),
                              child: Text(l10n.finalOpenRecord),
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: Material(
          color: AppColors.surface,
          elevation: 6,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: FilledButton.icon(
                key: Key(widget.submitKey),
                onPressed: _busy ? null : _submit,
                icon: _busy
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                    : const Icon(LucideIcons.fileCheck, size: 18),
                label: Text(widget.submitLabel),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
