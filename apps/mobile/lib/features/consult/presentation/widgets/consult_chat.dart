import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/citation_chip.dart';
import '../../../../core/widgets/dictation_button.dart';
import '../../../../core/widgets/rating_row.dart';
import '../../../cases/presentation/widgets/source_sheet.dart';
import '../../domain/consult_models.dart';
import '../consult_controller.dart';

/// The chat shared by «المستشار القانوني الذكي» and «اسأل عن قضيتك»: messages, the answer as it is written, the
/// disclaimer and the input.
class ConsultChat extends StatefulWidget {
  const ConsultChat({
    required this.state,
    required this.greeting,
    required this.hint,
    required this.onAsk,
    required this.onRate,
    this.suggestions = const [],
    this.offerCase = true,
    super.key,
  });

  final ConsultState state;
  final String greeting;
  final String hint;
  final List<String> suggestions;
  final Future<void> Function(String question) onAsk;
  final Future<void> Function(String messageId, bool useful, String? comment) onRate;

  /// A refused answer offers to open a case (not inside a case already).
  final bool offerCase;

  @override
  State<ConsultChat> createState() => _ConsultChatState();
}

class _ConsultChatState extends State<ConsultChat> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ConsultChat old) {
    super.didUpdateWidget(old);
    final s = widget.state;
    if (s.messages.length != old.state.messages.length || s.partial != old.state.partial || s.waiting != old.state.waiting) _scrollToEnd();
  }

  Future<void> _ask(String text) async {
    if (text.trim().isEmpty) return;
    _input.clear();
    FocusScope.of(context).unfocus();
    await widget.onAsk(text);
  }

  void _scrollToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  });

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final busy = state.waiting || state.loading;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              _Bubble(fromDentist: false, child: Text(widget.greeting)),
              if (state.loading)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (!state.loading && state.messages.isEmpty && widget.suggestions.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 8),
                  child: Text(
                    'أسئلة مقترحة',
                    style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.muted, fontSize: 13),
                  ),
                ),
                for (final q in widget.suggestions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : () => _ask(q),
                      style: OutlinedButton.styleFrom(
                        alignment: AlignmentDirectional.centerStart,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      icon: const Icon(LucideIcons.messageCircleQuestion, size: 17),
                      label: Text(q, style: const TextStyle(fontWeight: FontWeight.w500)),
                    ),
                  ),
              ],
              for (final m in state.messages) _MessageView(m, offerCase: widget.offerCase, onRate: widget.onRate),
              if (state.waiting) _Bubble(fromDentist: false, child: state.partial == null ? const _Typing() : _Writing(state.partial!)),
              if (state.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(state.error!, style: TextStyle(color: AppColors.red600, fontSize: 13)),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'الإجابات إرشادية ولا تُغني عن الاستشارة القانونية المعتمدة.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: AppColors.faint),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: busy ? null : _ask,
                    decoration: InputDecoration(hintText: widget.hint),
                  ),
                ),
                const SizedBox(width: 4),
                DictationButton(controller: _input),
                const SizedBox(width: 4),
                IconButton.filled(tooltip: 'إرسال', onPressed: busy ? null : () => _ask(_input.text), icon: const Icon(LucideIcons.sendHorizontal)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView(this.m, {required this.offerCase, required this.onRate});
  final ConsultMessage m;
  final bool offerCase;
  final Future<void> Function(String messageId, bool useful, String? comment) onRate;

  @override
  Widget build(BuildContext context) {
    if (m.fromDentist) {
      return _Bubble(
        fromDentist: true,
        child: Text(m.text, style: const TextStyle(color: Colors.white)),
      );
    }
    return _Bubble(
      fromDentist: false,
      tint: m.refused ? AppColors.amber50 : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (m.refused)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: ToneBadge('لا توجد مصادر كافية', tone: Tone.amber, icon: LucideIcons.circleAlert),
            ),
          Text(m.text, style: const TextStyle(height: 1.8)),
          if (m.citations.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final c in m.citations) CitationChip(c, onTap: () => showCitationSheet(context, c))]),
          ],
          if (!m.refused) ...[
            const SizedBox(height: 8),
            Text(
              'معلومات نظامية عامة من المصادر المذكورة، وليست رأيًا قانونيًا نهائيًا. لتقدير وقائع حالتك راجع المحامي.',
              style: TextStyle(fontSize: 12, height: 1.6, color: AppColors.muted),
            ),
          ],
          if (m.refused && offerCase) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.push('/cases/new'),
              icon: const Icon(LucideIcons.scale, size: 16),
              label: const Text('افتح قضية لمراجعة محامٍ'),
            ),
          ],
          const Divider(height: 18),
          RatingRow(initial: m.ratedUseful, dense: true, onRate: (useful, comment) => onRate(m.id, useful, comment)),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.fromDentist, required this.child, this.tint});
  final bool fromDentist;
  final Widget child;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(18);
    return Align(
      // RTL: the dentist's own messages sit on the left (end), the assistant's on the right (start).
      alignment: fromDentist ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .84),
        child: Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: fromDentist ? AppColors.teal600 : (tint ?? AppColors.surface),
            border: fromDentist ? null : Border.all(color: AppColors.line),
            borderRadius: fromDentist
                ? const BorderRadiusDirectional.only(topStart: r, topEnd: r, bottomStart: r, bottomEnd: Radius.circular(6)).resolve(Directionality.of(context))
                : const BorderRadiusDirectional.only(topStart: r, topEnd: r, bottomEnd: r, bottomStart: Radius.circular(6)).resolve(Directionality.of(context)),
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(fontSize: 14, color: AppColors.ink),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
      const SizedBox(width: 10),
      Flexible(
        child: Text('أبحث في المصادر النظامية…', style: TextStyle(color: AppColors.muted, fontSize: 13)),
      ),
    ],
  );
}

/// The answer while it is written: the text so far, then a note that the sources come at the end.
class _Writing extends StatelessWidget {
  const _Writing(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'الإجابة قيد الكتابة',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: const TextStyle(height: 1.8)),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.8)),
            const SizedBox(width: 8),
            Flexible(
              child: Text('يكتب الإجابة… تظهر المصادر عند الانتهاء', style: TextStyle(color: AppColors.muted, fontSize: 12)),
            ),
          ],
        ),
      ],
    ),
  );
}
