import 'package:dl_core/theme/app_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/template_body.dart';

/// A section text in one language ([languageCode], which also sets the direction): paragraphs, bullet lists, bold,
/// and placeholders as chips labelled in that language («رقم السن» / "Tooth no.").
class TemplateBodyView extends StatelessWidget {
  const TemplateBodyView({super.key, required this.source, required this.languageCode});

  final String source;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final strings = lookupAppLocalizations(Locale(languageCode));
    final base = DefaultTextStyle.of(context).style.copyWith(fontSize: 14.5, height: 1.65, color: AppColors.ink);
    final blocks = parseTemplateBody(source);
    return Directionality(
      textDirection: languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, block) in blocks.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            switch (block) {
              BodyParagraph(:final inlines) => Text.rich(TextSpan(style: base, children: _spans(inlines, strings))),
              BodyBullets(:final items) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 4, end: 8),
                            child: Text(
                              '•',
                              style: base.copyWith(color: BrandColors.primary, fontWeight: FontWeight.w800),
                            ),
                          ),
                          Expanded(
                            child: Text.rich(TextSpan(style: base, children: _spans(item, strings))),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            },
          ],
        ],
      ),
    );
  }

  static List<InlineSpan> _spans(List<BodyInline> inlines, AppLocalizations strings) => [
    for (final inline in inlines)
      switch (inline) {
        BodyText(:final text, :final bold) => TextSpan(
          text: text,
          style: bold ? const TextStyle(fontWeight: FontWeight.w800) : null,
        ),
        BodyPlaceholder(:final name) => WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: PlaceholderChip(label: placeholderLabel(name, strings)),
        ),
      },
  ];

  /// The label of a known placeholder, else its name.
  static String placeholderLabel(String name, AppLocalizations strings) => switch (name) {
    'tooth' => strings.libraryPlaceholderTooth,
    'area' => strings.libraryPlaceholderArea,
    _ => name,
  };
}

/// A blank the doctor fills in later, drawn as a chip inside the text.
class PlaceholderChip extends StatelessWidget {
  const PlaceholderChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
    decoration: BoxDecoration(
      color: BrandColors.soft,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: BrandColors.primary.withValues(alpha: 0.35)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(LucideIcons.textCursorInput, size: 13, color: BrandColors.primary),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BrandColors.primary, height: 1.5),
        ),
      ],
    ),
  );
}
