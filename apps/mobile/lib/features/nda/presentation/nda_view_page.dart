import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/async_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'nda_providers.dart';
import 'nda_text.dart';

/// «حسابي ← اتفاقية عدم الإفصاح»: the version accepted, when (Riyadh time), and the text.
class NdaViewPage extends ConsumerWidget {
  const NdaViewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('اتفاقية عدم الإفصاح')),
    body: AsyncView(
      value: ref.watch(ndaStatusProvider),
      onRetry: () => ref.invalidate(ndaStatusProvider),
      builder: (s) {
        final document = s.current;
        if (document == null) return const Center(child: Text('لا توجد اتفاقية منشورة حاليًا.'));
        final acceptance = s.acceptance;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            AppCard(
              child: Row(
                children: [
                  Icon(
                    s.acceptedCurrent ? LucideIcons.circleCheck : LucideIcons.circleAlert,
                    color: s.acceptedCurrent ? AppColors.teal700 : AppColors.amber600,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      acceptance == null
                          ? 'لم تُسجَّل موافقتك بعد.'
                          : 'وافقت على الإصدار ${acceptance.version} في ${acceptance.acceptedAtLabel}.'
                                '${s.acceptedCurrent ? '' : ' صدر إصدار أحدث يلزم الموافقة عليه.'}',
                      key: const Key('nda-acceptance-summary'),
                      style: const TextStyle(height: 1.6),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppCard(child: NdaText(document: document)),
          ],
        );
      },
    ),
  );
}
