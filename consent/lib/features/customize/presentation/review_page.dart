import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_providers.dart';
import '../domain/change_rules.dart';
import 'compare_page.dart' show blockLabel;
import 'customize_errors.dart';
import 'customize_providers.dart';

/// «إرسال التعديلات للمراجعة»: the doctor picks blocks of the saved revision whose template text they changed and
/// adds an optional note; the admin queue gets a proposal (`POST …/customizations/submit-for-review`). Only template
/// blocks that differ from revision 1 can be proposed (not the doctor's own additions blocks), and one proposal
/// holds blocks of one template: picking a block greys out the other templates' blocks.
class ReviewPage extends ConsumerStatefulWidget {
  const ReviewPage({super.key, required this.consentId});

  final String consentId;

  /// Keys per proposal (§10).
  static const maxBlocks = 30;

  @override
  ConsumerState<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends ConsumerState<ReviewPage> {
  final _picked = <String>{};
  final _note = TextEditingController();
  bool _sending = false;
  bool _tried = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send(List<String> order) async {
    setState(() => _tried = true);
    if (_picked.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      await ref
          .read(customizationRepositoryProvider)
          .submitForReview(
            widget.consentId,
            blockKeys: [
              for (final k in order)
                if (_picked.contains(k)) k,
            ],
            note: _note.text.trim(),
          );
      messenger.showSnackBar(SnackBar(key: const Key('custom-review-sent'), content: Text(l10n.customReviewSent)));
      if (mounted) context.pop();
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(key: const Key('custom-review-error'), content: Text(proposalErrorMessage(l10n, e))));
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final document = ref.watch(consentPreviewProvider(widget.consentId)).value;
    final diff = ref.watch(customizationDiffProvider(widget.consentId));
    final changed = {for (final b in diff.value?.blocks ?? const []) b.key};
    final blocks = <ConsentBlock>[
      for (final b in document?.blocks ?? const <ConsentBlock>[])
        if (changed.contains(b.key) && !ChangeRules.isAddition(b.key)) b,
    ];
    final order = [for (final b in blocks) b.key];
    final template = _picked.isEmpty ? null : blocks.where((b) => b.key == _picked.first).firstOrNull?.source.templateId;
    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.customSubmitReview)),
        body: SafeArea(
          child: document == null || diff.value == null
              ? const Center(child: CircularProgressIndicator())
              : blocks.isEmpty
              ? StateMessage(key: const Key('custom-review-empty'), icon: LucideIcons.fileCheck, title: l10n.customReviewEmpty)
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: ListView(
                      key: const Key('custom-review'),
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                      children: [
                        Text(l10n.customReviewIntro, style: TextStyle(color: AppColors.muted, height: 1.5)),
                        const SizedBox(height: 12),
                        if (_tried && _picked.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              l10n.customReviewPickOne,
                              style: TextStyle(color: AppColors.red600, fontWeight: FontWeight.w700),
                            ),
                          ),
                        for (final b in blocks)
                          Builder(
                            builder: (context) {
                              final other = template != null && b.source.templateId != template;
                              final full = !_picked.contains(b.key) && _picked.length >= ReviewPage.maxBlocks;
                              return CheckboxListTile(
                                key: Key('custom-review-block-${b.key}'),
                                value: _picked.contains(b.key),
                                onChanged: other || full ? null : (v) => setState(() => v == true ? _picked.add(b.key) : _picked.remove(b.key)),
                                controlAffinity: ListTileControlAffinity.leading,
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  [blockLabel(l10n, document, b.key), if (b.procedureIndex != null) l10n.consentGroupProcedure(b.procedureIndex!)].join(' · '),
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                subtitle: Text(other ? l10n.customReviewOtherTemplate : b.bodyAr, maxLines: 2, overflow: TextOverflow.ellipsis),
                              );
                            },
                          ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('custom-review-note'),
                          controller: _note,
                          minLines: 3,
                          maxLines: 6,
                          maxLength: 500,
                          decoration: InputDecoration(labelText: l10n.customReviewNoteLabel),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          key: const Key('custom-review-send'),
                          onPressed: _sending ? null : () => _send(order),
                          style: FilledButton.styleFrom(backgroundColor: BrandColors.primary),
                          icon: const Icon(LucideIcons.send, size: 18),
                          label: Text(l10n.customReviewSend),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
