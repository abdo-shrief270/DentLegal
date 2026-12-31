import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/nda_models.dart';

/// The NDA as written by the admin: version, title, the Arabic text, and the English text when there is one.
class NdaText extends StatelessWidget {
  const NdaText({super.key, required this.document});

  final NdaDocument document;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ToneBadge('الإصدار ${document.version}', icon: LucideIcons.fileLock),
      const SizedBox(height: 10),
      Text(document.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
      const SizedBox(height: 12),
      SelectableText(document.bodyAr, style: const TextStyle(fontSize: 15, height: 1.8)),
      if (document.bodyEn != null && document.bodyEn!.trim().isNotEmpty) ...[
        const SizedBox(height: 20),
        Divider(color: AppColors.line),
        const SizedBox(height: 8),
        Directionality(
          textDirection: TextDirection.ltr,
          child: SelectableText(document.bodyEn!, style: const TextStyle(fontSize: 14, height: 1.6)),
        ),
      ],
    ],
  );
}
