import 'dart:typed_data';

import 'package:dl_core/utils/dates.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/case_models.dart';

/// The approved response as an A4 PDF in Arabic (right to left, Tajawal): the case, the lawyer's approval stamp,
/// the letter with its sources, and a footer on every page. Built on the phone; nothing is sent anywhere until the
/// dentist chooses where to share it.
abstract final class ApprovedPdf {
  static const _navy = PdfColor.fromInt(0xFF0A2E3B);
  static const _teal = PdfColor.fromInt(0xFF12806F);
  static const _gold = PdfColor.fromInt(0xFFB8924F);
  static const _goldBg = PdfColor.fromInt(0xFFF5ECDC);
  static const _goldInk = PdfColor.fromInt(0xFF5D4419);
  static const _muted = PdfColor.fromInt(0xFF5D7079);
  static const _line = PdfColor.fromInt(0xFFE2E9EB);

  /// The pdf package draws the tail of a final ر / ز into the following space, so the two words look joined
  /// («مديرالشؤون»). A second space after them (an empty word, one more space wide) restores the gap.
  static final _tailBeforeSpace = RegExp('([رزژ]) ');
  static String _t(String text) => text.replaceAllMapped(_tailBeforeSpace, (m) => '${m[1]}  ');

  static pw.Widget _bullet(String text, {double fontSize = 10.5}) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 2),
    child: pw.Text(_t('•  $text'), style: pw.TextStyle(fontSize: fontSize)),
  );

  /// `DentLegal-DL-2026-0142.pdf`
  static String fileName(DentalCase c) => 'DentLegal-${c.code}.pdf';

  static Future<Uint8List> build(DentalCase c, CaseDraft draft, {DateTime? now}) async {
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Tajawal-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Tajawal-Bold.ttf'));
    final made = now ?? DateTime.now();

    final doc = pw.Document(title: '${draft.title} — ${c.code}', author: 'DentLegal', creator: 'DentLegal', subject: 'رد معتمد من محامٍ');
    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(48, 44, 48, 40),
          textDirection: pw.TextDirection.rtl,
          theme: pw.ThemeData.withFont(base: regular, bold: bold).copyWith(
            defaultTextStyle: pw.TextStyle(font: regular, fontBold: bold, fontSize: 11.5, lineSpacing: 4),
          ),
        ),
        header: (context) => _header(c, context),
        footer: (context) => _footer(made, context),
        build: (context) => [
          _stamp(draft),
          pw.SizedBox(height: 16),
          pw.Text(
            _t(draft.title),
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 15, color: _navy),
          ),
          pw.SizedBox(height: 2),
          pw.Text(_t('${c.title} · ${c.authority} · الإصدار ${draft.versionNo}'), style: const pw.TextStyle(fontSize: 10, color: _muted)),
          pw.Divider(color: _line, height: 20),
          pw.Text(_t(draft.addressee), style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.Text(_t(draft.salutation)),
          ..._paragraph(draft.intro),
          for (final section in draft.sections) ...[
            pw.SizedBox(height: 10),
            pw.Text(
              _t(section.heading),
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12.5, color: _navy),
            ),
            for (final (i, p) in section.paragraphs.indexed) ..._paragraph(p, number: i + 1),
          ],
          pw.SizedBox(height: 12),
          pw.Text(_t(draft.closing)),
          if (draft.attachments.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(_t('المرفقات'), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
            for (final a in draft.attachments) _bullet(a),
          ],
          ..._sources(draft),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _header(DentalCase c, pw.Context context) => pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 14),
    padding: const pw.EdgeInsets.only(bottom: 8),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _teal, width: 1.5)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          _t('DentLegal'),
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14, color: _teal),
        ),
        pw.Text(_t('القضية ${c.code}'), style: const pw.TextStyle(fontSize: 10, color: _muted)),
      ],
    ),
  );

  static pw.Widget _footer(DateTime made, pw.Context context) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 12),
    padding: const pw.EdgeInsets.only(top: 6),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: _line)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          _t('صُدِّر من تطبيق DentLegal في ${AppDates.gregorian(made)}. سرّي: يحتوي على معلومات قضية.'),
          style: const pw.TextStyle(fontSize: 8.5, color: _muted),
        ),
        pw.Text(_t('صفحة ${context.pageNumber} من ${context.pagesCount}'), style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
      ],
    ),
  );

  /// «تمت المراجعة والاعتماد»: the lawyer and the approval date in both calendars.
  static pw.Widget _stamp(CaseDraft draft) => pw.Container(
    padding: const pw.EdgeInsets.all(12),
    decoration: pw.BoxDecoration(
      color: _goldBg,
      border: pw.Border.all(color: _gold, width: 1.5),
      borderRadius: pw.BorderRadius.circular(8),
    ),
    child: pw.Row(
      children: [
        pw.Container(
          width: 46,
          height: 46,
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
            shape: pw.BoxShape.circle,
            border: pw.Border.all(color: _gold, width: 2),
          ),
          child: pw.Text(
            _t('معتمد'),
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: _goldInk),
          ),
        ),
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                _t('تمت مراجعته واعتماده من محامٍ'),
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12.5, color: _goldInk),
              ),
              if (draft.approvedBy != null) pw.Text(_t(draft.approvedBy!), style: const pw.TextStyle(fontSize: 11, color: _goldInk)),
              if (draft.approvedAt != null)
                pw.Text(
                  _t('${AppDates.both(draft.approvedAt!)} · ${AppDates.time(draft.approvedAt!)}'),
                  style: const pw.TextStyle(fontSize: 10, color: _goldInk),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  static List<pw.Widget> _paragraph(DraftParagraph p, {int? number}) => [
    pw.SizedBox(height: 6),
    pw.Text(_t(number == null ? p.text : '$number. ${p.text}'), textAlign: pw.TextAlign.justify),
    if (p.citations.isNotEmpty)
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 2),
        child: pw.Text(_t('المصدر: ${p.citations.map((c) => c.label).join('، ')}'), style: const pw.TextStyle(fontSize: 9, color: _teal)),
      ),
  ];

  /// Every regulation cited, once, at the end.
  static List<pw.Widget> _sources(CaseDraft draft) {
    final seen = <String>{};
    final all = [
      for (final p in [draft.intro, for (final s in draft.sections) ...s.paragraphs])
        for (final c in p.citations)
          if (!c.isDocument && seen.add(c.ref)) c,
    ];
    if (all.isEmpty) return const [];
    return [
      pw.SizedBox(height: 14),
      pw.Text(_t('المصادر النظامية'), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
      for (final c in all) _bullet(c.label, fontSize: 10),
    ];
  }
}
