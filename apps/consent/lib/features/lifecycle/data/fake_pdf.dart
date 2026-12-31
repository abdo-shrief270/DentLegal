import 'dart:convert';
import 'dart:typed_data';

/// Fake mode only: a tiny, valid one-page PDF standing in for the server's final PDF (§12.2), so the open, share and
/// verify buttons have a real file to work with. It holds ASCII lines only (the record number, the verification code,
/// the signing time) and says plainly that it is a demo file; the real PDF is rendered by the back end.
abstract final class FakePdf {
  static Uint8List build(List<String> lines) {
    String esc(String s) => s.replaceAll(r'\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)').replaceAll(RegExp(r'[^\x20-\x7E]'), '?');
    final text = StringBuffer('BT /F1 14 Tf 56 780 Td 18 TL\n');
    for (final line in lines) {
      text.write('(${esc(line)}) Tj T*\n');
    }
    text.write('ET');
    final stream = text.toString();
    final objects = [
      '<< /Type /Catalog /Pages 2 0 R >>',
      '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
      '<< /Length ${stream.length} >>\nstream\n$stream\nendstream',
    ];
    final out = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[];
    for (final (i, body) in objects.indexed) {
      offsets.add(out.length);
      out.write('${i + 1} 0 obj\n$body\nendobj\n');
    }
    final xref = out.length;
    out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
    for (final o in offsets) {
      out.write('${o.toString().padLeft(10, '0')} 00000 n \n');
    }
    out.write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n');
    return Uint8List.fromList(latin1.encode(out.toString()));
  }
}
