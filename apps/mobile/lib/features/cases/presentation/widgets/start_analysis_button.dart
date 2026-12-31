import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../case_actions.dart';

/// Starts the analysis of a case saved without one (a draft) or re-runs a failed one, then shows its progress.
/// The API keeps documents already extracted, so a re-run only redoes what failed.
class StartAnalysisButton extends ConsumerStatefulWidget {
  const StartAnalysisButton({super.key, required this.caseId, required this.label, this.openProgress = true});
  final String caseId;
  final String label;

  /// False on the progress page itself, which picks the new run up on its own.
  final bool openProgress;

  @override
  ConsumerState<StartAnalysisButton> createState() => _StartAnalysisButtonState();
}

class _StartAnalysisButtonState extends ConsumerState<StartAnalysisButton> {
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      await ref.read(caseActionsProvider.notifier).startAnalysis(widget.caseId);
      if (mounted && widget.openProgress) await context.push('/cases/${widget.caseId}/processing');
    } on Object catch (e) {
      // ApiError.toString() is the API's Arabic message (no consent, no documents, no credits, daily limit).
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: _busy ? null : _start,
    icon: _busy ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.2)) : const Icon(LucideIcons.sparkles, size: 18),
    label: Text(widget.label),
  );
}
