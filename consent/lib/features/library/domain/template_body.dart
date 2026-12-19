/// The safe text subset of a template section (plan §6.1): paragraphs separated by a blank line, `- ` bullet lines,
/// `**bold**`, and named placeholders such as `{{tooth}}` that the doctor fills in later. Anything else is plain text:
/// no HTML, links or images.
library;

sealed class BodyInline {
  const BodyInline();
}

class BodyText extends BodyInline {
  const BodyText(this.text, {this.bold = false});
  final String text;
  final bool bold;

  @override
  bool operator ==(Object other) => other is BodyText && other.text == text && other.bold == bold;

  @override
  int get hashCode => Object.hash(text, bold);

  @override
  String toString() => bold ? '**$text**' : text;
}

class BodyPlaceholder extends BodyInline {
  const BodyPlaceholder(this.name);
  final String name;

  @override
  bool operator ==(Object other) => other is BodyPlaceholder && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => '{{$name}}';
}

sealed class BodyBlock {
  const BodyBlock();
}

class BodyParagraph extends BodyBlock {
  const BodyParagraph(this.inlines);
  final List<BodyInline> inlines;
}

class BodyBullets extends BodyBlock {
  const BodyBullets(this.items);
  final List<List<BodyInline>> items;
}

/// Splits [source] into paragraphs and bullet lists. Lines of a paragraph are joined with a space; a run of `- `
/// lines is one list, and a non-bullet line after it starts a new paragraph.
List<BodyBlock> parseTemplateBody(String source) {
  final blocks = <BodyBlock>[];
  final paragraph = <String>[];
  final bullets = <String>[];

  void flushParagraph() {
    if (paragraph.isNotEmpty) blocks.add(BodyParagraph(parseInlines(paragraph.join(' '))));
    paragraph.clear();
  }

  void flushBullets() {
    if (bullets.isNotEmpty) blocks.add(BodyBullets([for (final b in bullets) parseInlines(b)]));
    bullets.clear();
  }

  for (final raw in source.replaceAll('\r\n', '\n').split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) {
      flushParagraph();
      flushBullets();
    } else if (line.startsWith('- ')) {
      flushParagraph();
      bullets.add(line.substring(2).trim());
    } else {
      flushBullets();
      paragraph.add(line);
    }
  }
  flushParagraph();
  flushBullets();
  return blocks;
}

final _inline = RegExp(r'\*\*(.+?)\*\*|\{\{\s*([A-Za-z_][A-Za-z0-9_]*)\s*\}\}');

/// `**bold**` runs and `{{name}}` placeholders inside one line. Bold text may hold placeholders. An unclosed `**`
/// stays as typed.
List<BodyInline> parseInlines(String text, {bool bold = false}) {
  final out = <BodyInline>[];
  var at = 0;
  for (final m in _inline.allMatches(text)) {
    if (m.start > at) out.add(BodyText(text.substring(at, m.start), bold: bold));
    if (m.group(1) != null) {
      out.addAll(parseInlines(m.group(1)!, bold: true));
    } else {
      out.add(BodyPlaceholder(m.group(2)!));
    }
    at = m.end;
  }
  if (at < text.length) out.add(BodyText(text.substring(at), bold: bold));
  return out;
}
