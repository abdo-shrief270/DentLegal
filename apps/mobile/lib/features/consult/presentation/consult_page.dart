import 'package:dl_core/widgets/mock_badge.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'consult_controller.dart';
import 'widgets/consult_chat.dart';

/// «المستشار القانوني الذكي» — prototype m15. Answers only from retrieved regulations; refuses otherwise.
class ConsultPage extends ConsumerWidget {
  const ConsultPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(consultControllerProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          children: [
            Text('المستشار القانوني الذكي'),
            SizedBox(height: 2),
            ToneBadge('مدعوم بالمصادر النظامية', tone: Tone.teal, icon: LucideIcons.bookOpen),
          ],
        ),
        toolbarHeight: 68,
        actions: const [Padding(padding: EdgeInsetsDirectional.only(end: 12), child: MockBadge())],
      ),
      body: ConsultChat(
        state: ref.watch(consultControllerProvider),
        suggestions: ref.watch(suggestedQuestionsProvider).value ?? const [],
        greeting: 'مرحبًا د. أحمد. اسألني عن أنظمة مزاولة المهن الصحية والمسؤولية الطبية وحقوق المرضى. أجيب من النصوص النظامية مع ذكر المصدر.',
        hint: 'اكتب سؤالك النظامي…',
        onAsk: controller.ask,
        onRate: (id, useful, comment) => controller.rate(id, useful: useful, comment: comment),
      ),
    );
  }
}
