import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/utils/dates.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/async_view.dart';
import 'package:dl_core/widgets/mock_badge.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/credit_models.dart';
import 'credits_card.dart';
import 'credits_providers.dart';

/// «سجل الرصيد»: every grant and every AI request, with the tokens it used and what it cost.
class CreditsPage extends ConsumerWidget {
  const CreditsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(creditHistoryProvider);
    Future<void> refresh() async {
      ref.invalidate(creditBalanceProvider);
      ref.invalidate(creditHistoryProvider);
      await ref.read(creditHistoryProvider.future);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('رصيد الذكاء الاصطناعي'),
        actions: const [Padding(padding: EdgeInsetsDirectional.only(end: 12), child: MockBadge())],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: AsyncView(
          value: history,
          onRetry: () => ref.invalidate(creditHistoryProvider),
          builder: (lines) {
            final hasMore = ref.read(creditHistoryProvider.notifier).hasMore;
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              itemCount: lines.length + 2 + (hasMore ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == 0) return const CreditsCard();
                if (i == 1) return const _Explainer();
                if (i == lines.length + 2) {
                  return Center(
                    child: TextButton(onPressed: () => ref.read(creditHistoryProvider.notifier).loadMore(), child: const Text('عرض المزيد')),
                  );
                }
                return _LineTile(lines[i - 2]);
              },
            );
          },
        ),
      ),
    );
  }
}

class _Explainer extends StatelessWidget {
  const _Explainer();

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(4, 12, 4, 12),
    child: Text(
      'تُحسب كل عملية بعدد الرموز (الكلمات) التي عالجها الذكاء الاصطناعي. النقطة الواحدة = 0.01 دولار. '
      'يُخصم الرصيد الأساسي أولًا ثم الرصيد الإضافي، والطلبات التي تفشل أو يُعتذر عنها لا تُخصم.',
      style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.6),
    ),
  );
}

class _LineTile extends StatelessWidget {
  const _LineTile(this.line);

  final CreditLine line;

  IconData get _icon => switch (line.type) {
    CreditLineType.allowance => LucideIcons.wallet,
    CreditLineType.addon => LucideIcons.circlePlus,
    CreditLineType.usage => switch (line.operation) {
      CreditOperation.consult => LucideIcons.messagesSquare,
      CreditOperation.caseAsk => LucideIcons.messageCircleQuestion,
      CreditOperation.analysis => LucideIcons.scanSearch,
      CreditOperation.draft => LucideIcons.fileText,
      null => LucideIcons.zap,
    },
  };

  @override
  Widget build(BuildContext context) {
    final usage = line.type == CreditLineType.usage;
    final amount = line.waived
        ? const ToneBadge('لم تُخصم', tone: Tone.amber)
        : Text(
            ltr('${line.amount > 0 ? '+' : ''}${formatCredits(line.amount)}'),
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: line.amount < 0 ? AppColors.ink : AppColors.green600),
          );
    final subtitle = [
      AppDates.relative(line.createdAt),
      if (usage) 'إدخال ${formatTokens(line.inputTokens)} · إخراج ${formatTokens(line.outputTokens)} رمز',
      if (!usage && line.note != null) line.note!,
    ].join(' · ');

    final leading = CircleAvatar(
      radius: 18,
      backgroundColor: AppColors.teal50,
      child: Icon(_icon, size: 18, color: AppColors.teal700),
    );
    final title = Text(line.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5));
    final sub = Text(subtitle, style: TextStyle(color: AppColors.muted, fontSize: 12));
    final expandable = usage && line.calls.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: !expandable
            ? ListTile(leading: leading, title: title, subtitle: sub, trailing: amount)
            : Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: leading,
                  title: title,
                  subtitle: sub,
                  trailing: amount,
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.waived
                          ? 'التكلفة الفعلية ${formatCredits(line.cost)} نقطة، ولم تُخصم لأن الطلب لم يكتمل.'
                          : 'التكلفة الفعلية ${formatCredits(line.cost)} نقطة · الرصيد بعدها ${formatCredits(line.balanceAfter)}',
                      style: TextStyle(fontSize: 12.5, color: AppColors.ink2),
                    ),
                    const SizedBox(height: 6),
                    for (final (i, c) in line.calls.indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'الاستدعاء ${i + 1}: إدخال ${formatTokens(c.promptTokens)} (منها ${formatTokens(c.cacheReadTokens)} من الذاكرة) · '
                          'إخراج ${formatTokens(c.outputTokens)} · ${formatCredits(c.cost)} نقطة',
                          style: TextStyle(fontSize: 12, color: AppColors.muted),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
