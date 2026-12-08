import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../domain/credit_models.dart';
import 'credits_providers.dart';

/// «رصيد الذكاء الاصطناعي» on the account screen: what is left, and a way into the history.
class CreditsCard extends ConsumerWidget {
  const CreditsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(creditBalanceProvider);
    return AppCard(
      onTap: () => context.push('/account/credits'),
      child: switch (balance) {
        AsyncData(:final value) => _Balance(value),
        AsyncError() => Row(
          children: [
            const Icon(LucideIcons.triangleAlert, color: AppColors.amber600, size: 20),
            const SizedBox(width: 8),
            const Expanded(child: Text('تعذّر تحميل الرصيد.')),
            TextButton(onPressed: () => ref.invalidate(creditBalanceProvider), child: const Text('إعادة المحاولة')),
          ],
        ),
        _ => const SizedBox(height: 72, child: Center(child: CircularProgressIndicator())),
      },
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance(this.b);

  final CreditBalance b;

  @override
  Widget build(BuildContext context) {
    final low = !b.canConsult;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(LucideIcons.zap, color: AppColors.teal600, size: 20),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('رصيد الذكاء الاصطناعي', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const Text(
              'السجل',
              style: TextStyle(color: AppColors.teal700, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const Icon(LucideIcons.chevronLeft, size: 16, color: AppColors.teal700),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              formatCredits(b.available),
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: low ? AppColors.red600 : AppColors.ink),
            ),
            const SizedBox(width: 6),
            Text('نقطة متاحة من ${formatCredits(b.total)}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: 1 - b.usedShare,
            minHeight: 8,
            backgroundColor: AppColors.bg2,
            color: low ? AppColors.red600 : AppColors.teal500,
            semanticsLabel: 'الرصيد المتبقي',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          [
            'الأساسي ${formatCredits(b.allowanceRemaining)}',
            if (b.addons > 0) 'الإضافي ${formatCredits(b.addonsRemaining)}',
            if (b.held > 0) 'محجوز لطلب جارٍ ${formatCredits(b.held)}',
          ].join(' · '),
          style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
        ),
        if (low) ...[
          const SizedBox(height: 8),
          const Text(
            'الرصيد لا يكفي لطلب جديد. تواصل مع الإدارة لإضافة رصيد.',
            style: TextStyle(color: AppColors.red600, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ],
      ],
    );
  }
}
