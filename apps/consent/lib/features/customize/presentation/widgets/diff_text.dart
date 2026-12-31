import 'package:dl_core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/customization_models.dart';

/// A word-level diff in one language: inserted text green and underlined, deleted text red and struck through, the
/// rest as is. The template markup is rendered, not shown as typed: `**bold**` is bold and a `- ` line is a bullet,
/// in the old text for deleted words and in the new one for the rest, so a word that became bold shows bold and
/// highlighted.
class DiffText extends StatelessWidget {
  const DiffText({super.key, required this.ops, required this.lang});

  final List<DiffOp> ops;
  final BlockLanguage lang;

  static TextStyle insertStyle() => TextStyle(
    color: AppColors.green600,
    backgroundColor: AppColors.green50,
    decoration: TextDecoration.underline,
    decorationColor: AppColors.green600,
    decorationThickness: 2,
    fontWeight: FontWeight.w700,
  );

  static TextStyle deleteStyle() => TextStyle(
    color: AppColors.red600,
    backgroundColor: AppColors.red50,
    decoration: TextDecoration.lineThrough,
    decorationColor: AppColors.red600,
    decorationThickness: 2,
  );

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.copyWith(fontSize: 14.5, height: 1.7, color: AppColors.ink);
    return Directionality(
      textDirection: lang == BlockLanguage.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Text.rich(TextSpan(style: base, children: markupDiffSpans(ops))),
    );
  }
}

/// Text in the template subset rendered as spans (bold, bullets), without diff marks.
List<InlineSpan> markupSpans(String text) => markupDiffSpans([DiffOp(DiffOpKind.equal, text)]);

/// One run of a diff with its markup resolved: what to show, the op it came from, and whether it is bold.
typedef MarkupRun = ({String text, DiffOpKind kind, bool bold});

/// [ops] as runs of text to show: `**` around a bold run and the `- ` that starts a bullet line are replaced by bold
/// text and «• ». Deleted text takes its markup from the old text; equal and inserted text from the new one.
List<MarkupRun> markupRuns(List<DiffOp> ops) {
  final old = _Markup(ops.where((o) => o.kind != DiffOpKind.insert).map((o) => o.text).join());
  final fresh = _Markup(ops.where((o) => o.kind != DiffOpKind.delete).map((o) => o.text).join());
  final runs = <MarkupRun>[];
  final buffer = StringBuffer();
  DiffOpKind? kind;
  bool? bold;

  void flush() {
    if (buffer.isNotEmpty) runs.add((text: buffer.toString(), kind: kind!, bold: bold!));
    buffer.clear();
  }

  var oi = 0;
  var ni = 0;
  for (final op in ops) {
    for (final unit in op.text.codeUnits) {
      final _Markup view;
      final int at;
      switch (op.kind) {
        case DiffOpKind.delete:
          (view, at) = (old, oi++);
        case DiffOpKind.insert:
          (view, at) = (fresh, ni++);
        case DiffOpKind.equal:
          (view, at) = (fresh, ni++);
          oi++;
      }
      if (view.hidden[at]) continue;
      final b = view.bold[at];
      if (op.kind != kind || b != bold) {
        flush();
        kind = op.kind;
        bold = b;
      }
      buffer.writeCharCode(view.bullets.contains(at) ? 0x2022 : unit);
    }
  }
  flush();
  return runs;
}

List<InlineSpan> markupDiffSpans(List<DiffOp> ops) => [
  for (final run in markupRuns(ops))
    TextSpan(
      text: run.text,
      semanticsLabel: switch (run.kind) {
        DiffOpKind.equal => null,
        DiffOpKind.insert => '+ ${run.text}',
        DiffOpKind.delete => '- ${run.text}',
      },
      style: switch (run.kind) {
        DiffOpKind.equal => run.bold ? const TextStyle(fontWeight: FontWeight.w800) : null,
        DiffOpKind.insert => DiffText.insertStyle().copyWith(fontWeight: run.bold ? FontWeight.w900 : null),
        DiffOpKind.delete => DiffText.deleteStyle().copyWith(fontWeight: run.bold ? FontWeight.w800 : null),
      },
    ),
];

/// Where the markup of one text is, per UTF-16 unit: bold units, hidden units (the `**` pairs), and the `-` that starts
/// each bullet line (shown as «•»). Bold runs stay on one line, like the template's own parser.
class _Markup {
  _Markup(String text) : bold = List.filled(text.length, false), hidden = List.filled(text.length, false) {
    for (var i = 0; i < text.length; i++) {
      if ((i == 0 || text.codeUnitAt(i - 1) == 0x0A) && text.startsWith('- ', i)) bullets.add(i);
    }
    for (final m in _bold.allMatches(text)) {
      hidden
        ..[m.start] = true
        ..[m.start + 1] = true
        ..[m.end - 2] = true
        ..[m.end - 1] = true;
      for (var i = m.start + 2; i < m.end - 2; i++) {
        bold[i] = true;
      }
    }
  }

  static final _bold = RegExp(r'\*\*([^\n]+?)\*\*');

  final List<bool> bold;
  final List<bool> hidden;
  final Set<int> bullets = {};
}
