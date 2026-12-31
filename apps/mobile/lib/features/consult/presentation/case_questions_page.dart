import 'package:dl_core/widgets/mock_badge.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../cases/presentation/cases_providers.dart';
import 'consult_controller.dart';
import 'widgets/consult_chat.dart';

/// «اسأل عن قضيتك»: follow-up questions about one case after its analysis, answered from the case's analysis and
/// sources. Each question uses credits like a consultation.
class CaseQuestionsPage extends ConsumerWidget {
  const CaseQuestionsPage({required this.caseId, super.key});
  final String caseId;

  static const suggestions = ['ما أقوى نقطة في موقفي؟', 'ما المستندات الإضافية التي تقوّي ردي؟', 'هل أذكر في الرد أن المضاعفة واردة في إقرار الموافقة؟'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = caseQuestionsControllerProvider(caseId);
    final controller = ref.read(provider.notifier);
    final code = ref.watch(caseDetailProvider(caseId)).value?.code;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            const Text('اسأل عن قضيتك'),
            const SizedBox(height: 2),
            ToneBadge(code == null ? 'مبني على تحليل القضية' : 'القضية $code', tone: Tone.violet, icon: LucideIcons.briefcase),
          ],
        ),
        toolbarHeight: 68,
        actions: const [Padding(padding: EdgeInsetsDirectional.only(end: 12), child: MockBadge())],
      ),
      body: ConsultChat(
        state: ref.watch(provider),
        suggestions: suggestions,
        offerCase: false,
        greeting: 'اسأل عن قضيتك وسأجيب من تحليلها ومصادرها النظامية: نقاط القوة، ما ينقص الملف، أو صياغة الرد. لا أغيّر المسودة؛ المحامي يراجعها.',
        hint: 'اكتب سؤالك عن القضية…',
        onAsk: controller.ask,
        onRate: (id, useful, comment) => controller.rate(id, useful: useful, comment: comment),
      ),
    );
  }
}
