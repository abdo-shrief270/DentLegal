/// The editor toolbar over plain text, writing the same markup as the templates
/// (docs/dental-consent-template-format.md): `- ` at the start of a bullet line and `**bold**` closed on its line.
library;

typedef TextEdit = ({String text, int start, int end});

/// Wraps the selection in `**`, line by line (bold never spans lines); an already bold selection is unwrapped. With
/// nothing selected, inserts `****` and puts the cursor between.
TextEdit toggleBold(String text, int start, int end) {
  if (start < 0 || end < 0) start = end = text.length;
  if (start > end) (start, end) = (end, start);
  if (start == end) {
    return (text: '${text.substring(0, start)}****${text.substring(end)}', start: start + 2, end: start + 2);
  }
  final selected = text.substring(start, end);
  final lines = selected.split('\n');
  final bold = lines.every((l) => l.trim().isEmpty || (l.startsWith('**') && l.endsWith('**') && l.length >= 4));
  final replaced = [
    for (final l in lines)
      if (l.trim().isEmpty) l else if (bold) l.substring(2, l.length - 2) else '**$l**',
  ].join('\n');
  return (text: text.substring(0, start) + replaced + text.substring(end), start: start, end: start + replaced.length);
}

/// Makes every line the selection touches a bullet (`- `), or plain text again when all of them already are.
TextEdit toggleBullets(String text, int start, int end) {
  if (start < 0 || end < 0) start = end = text.length;
  if (start > end) (start, end) = (end, start);
  final lineStart = start == 0 ? 0 : text.lastIndexOf('\n', start - 1) + 1;
  final nextBreak = text.indexOf('\n', end);
  final lineEnd = nextBreak < 0 ? text.length : nextBreak;
  final lines = text.substring(lineStart, lineEnd).split('\n');
  final bullets = lines.where((l) => l.trim().isNotEmpty).every((l) => l.startsWith('- ')) && lines.any((l) => l.trim().isNotEmpty);
  final replaced = [
    for (final l in lines)
      if (bullets) l.startsWith('- ') ? l.substring(2) : l else if (l.startsWith('- ') || (l.trim().isEmpty && lines.length > 1)) l else '- $l',
  ].join('\n');
  final out = text.substring(0, lineStart) + replaced + text.substring(lineEnd);
  final caret = lineStart + replaced.length;
  return (text: out, start: start == end ? caret : lineStart, end: caret);
}
