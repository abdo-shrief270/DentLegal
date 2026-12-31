import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/clinic_models.dart';
import 'clinic_ui.dart';

/// A sample first page of a consent document, drawn to A4 proportions (210 × 297 mm), so the clinic sees its logo at
/// the chosen height next to its names. The real PDF is made by the server; this is an approximation for choosing.
class ConsentFirstPagePreview extends StatelessWidget {
  const ConsentFirstPagePreview({super.key, required this.nameAr, this.nameEn, this.logo, required this.logoHeightMm});

  final String nameAr;
  final String? nameEn;
  final ClinicLogo? logo;
  final double logoHeightMm;

  static const pageWidthMm = 210.0;
  static const pageHeightMm = 297.0;
  static const marginMm = 15.0;

  /// The widest a logo may be drawn, so the names keep room beside it.
  static const maxLogoWidthMm = 70.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AspectRatio(
      aspectRatio: pageWidthMm / pageHeightMm,
      child: LayoutBuilder(
        builder: (context, box) {
          // Pixels per millimetre on screen; every size on the page follows it.
          final mm = box.maxWidth / pageWidthMm;
          double pt(double points) => points * 0.3528 * mm;
          final logoHeight = logoHeightMm * mm;
          final logoWidth = min((logo?.aspectRatio ?? 1.6) * logoHeight, maxLogoWidthMm * mm);
          const ink = Color(0xFF1F2333);
          const faint = Color(0xFFDADCE5);
          Widget lines(int count, {double last = 0.6}) => Column(
            children: [
              for (var i = 0; i < count; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: 2.6 * mm),
                  child: FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: i == count - 1 ? last : 1,
                    child: Container(height: 1.3 * mm, color: faint),
                  ),
                ),
            ],
          );

          return Container(
            key: const Key('branding-preview'),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFD5D7E0)),
              boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 10, offset: Offset(0, 3))],
            ),
            padding: EdgeInsets.all(marginMm * mm),
            child: DefaultTextStyle(
              style: TextStyle(color: ink, fontSize: pt(9), height: 1.25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // English name on the left, the logo in the middle, the Arabic name on the right: the same header
                  // in both document languages.
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            nameEn ?? '',
                            key: const Key('branding-preview-name-en'),
                            style: TextStyle(fontSize: pt(10), fontWeight: FontWeight.w700),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(width: 4 * mm),
                        SizedBox(
                          key: const Key('branding-preview-logo'),
                          height: logoHeight,
                          width: logoWidth,
                          child: logo == null
                              ? DecoratedBox(
                                  decoration: BoxDecoration(
                                    border: Border.all(color: faint, width: 0.4 * mm),
                                  ),
                                  child: Center(
                                    child: FittedBox(
                                      child: Padding(
                                        padding: EdgeInsets.all(mm),
                                        child: Text(l10n.brandingPreviewNoLogo, style: const TextStyle(color: Color(0xFF9A9DB0))),
                                      ),
                                    ),
                                  ),
                                )
                              : ClinicLogoImage(logo: logo!),
                        ),
                        SizedBox(width: 4 * mm),
                        Expanded(
                          child: Text(
                            nameAr,
                            key: const Key('branding-preview-name-ar'),
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(fontSize: pt(10), fontWeight: FontWeight.w700),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 4 * mm),
                  Container(height: 0.5 * mm, color: const Color(0xFF3B44B8)),
                  SizedBox(height: 6 * mm),
                  Text(
                    'إقرار موافقة مستنيرة',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontSize: pt(14), fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Informed consent',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: pt(11), color: const Color(0xFF5A5F75)),
                  ),
                  SizedBox(height: 6 * mm),
                  Container(
                    padding: EdgeInsets.all(3 * mm),
                    decoration: BoxDecoration(
                      border: Border.all(color: faint, width: 0.3 * mm),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: lines(3, last: 0.7)),
                        SizedBox(width: 6 * mm),
                        Expanded(child: lines(3, last: 0.5)),
                      ],
                    ),
                  ),
                  SizedBox(height: 6 * mm),
                  Expanded(
                    child: ClipRect(
                      child: OverflowBox(alignment: Alignment.topCenter, maxHeight: double.infinity, child: lines(22, last: 0.4)),
                    ),
                  ),
                  SizedBox(height: 4 * mm),
                  Row(
                    children: [
                      for (var i = 0; i < 2; i++) ...[
                        if (i > 0) SizedBox(width: 10 * mm),
                        Expanded(
                          child: Container(
                            height: 16 * mm,
                            decoration: BoxDecoration(
                              border: Border.all(color: faint, width: 0.3 * mm),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
