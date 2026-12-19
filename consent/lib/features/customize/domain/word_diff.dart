import '../../consents/domain/consent_models.dart';
import 'customization_models.dart';

final _tokens = RegExp(r'\s+|[^\s]+');

/// A word-level diff of [from] → [to], as the server computes it (docs/dental-consent-api.md §10): words and the
/// whitespace between them are the units, equal runs are kept, and adjacent runs of the same kind are merged.
/// Joining the `equal` and `delete` texts gives [from]; joining `equal` and `insert` gives [to].
List<DiffOp> wordDiff(String from, String to) {
  if (from == to) return from.isEmpty ? const [] : [DiffOp(DiffOpKind.equal, from)];
  if (from.isEmpty) return [DiffOp(DiffOpKind.insert, to)];
  if (to.isEmpty) return [DiffOp(DiffOpKind.delete, from)];
  final a = [for (final m in _tokens.allMatches(from)) m[0]!];
  final b = [for (final m in _tokens.allMatches(to)) m[0]!];

  // The common prefix and suffix are cut first, so the table only covers the part that changed.
  var start = 0;
  while (start < a.length && start < b.length && a[start] == b[start]) {
    start++;
  }
  var endA = a.length;
  var endB = b.length;
  while (endA > start && endB > start && a[endA - 1] == b[endB - 1]) {
    endA--;
    endB--;
  }

  final ops = <DiffOp>[];
  void add(DiffOpKind kind, String text) {
    if (text.isEmpty) return;
    if (ops.isNotEmpty && ops.last.kind == kind) {
      ops[ops.length - 1] = DiffOp(kind, ops.last.text + text);
    } else {
      ops.add(DiffOp(kind, text));
    }
  }

  for (var i = 0; i < start; i++) {
    add(DiffOpKind.equal, a[i]);
  }
  final n = endA - start;
  final m = endB - start;
  if (n * m > 4000000) {
    // Too large to compare word by word (not reachable within 4,000 characters): the whole middle changed.
    for (var i = start; i < endA; i++) {
      add(DiffOpKind.delete, a[i]);
    }
    for (var j = start; j < endB; j++) {
      add(DiffOpKind.insert, b[j]);
    }
  } else {
    // Longest common subsequence, filled from the end so the walk below goes forwards.
    final lcs = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        lcs[i][j] = a[start + i] == b[start + j] ? lcs[i + 1][j + 1] + 1 : (lcs[i + 1][j] >= lcs[i][j + 1] ? lcs[i + 1][j] : lcs[i][j + 1]);
      }
    }
    var i = 0;
    var j = 0;
    while (i < n && j < m) {
      if (a[start + i] == b[start + j]) {
        add(DiffOpKind.equal, a[start + i]);
        i++;
        j++;
      } else if (lcs[i + 1][j] >= lcs[i][j + 1]) {
        add(DiffOpKind.delete, a[start + i]);
        i++;
      } else {
        add(DiffOpKind.insert, b[start + j]);
        j++;
      }
    }
    for (; i < n; i++) {
      add(DiffOpKind.delete, a[start + i]);
    }
    for (; j < m; j++) {
      add(DiffOpKind.insert, b[start + j]);
    }
  }
  for (var i = endA; i < a.length; i++) {
    add(DiffOpKind.equal, a[i]);
  }
  return _joinChanges(ops);
}

/// Spaces alone between two changes are not worth keeping as equal: a rewritten sentence reads as one deletion and
/// one insertion rather than word, space, word. Each change region becomes a deletion followed by an insertion.
List<DiffOp> _joinChanges(List<DiffOp> ops) {
  bool gap(int i) =>
      ops[i].kind == DiffOpKind.equal &&
      ops[i].text.trim().isEmpty &&
      i > 0 &&
      i < ops.length - 1 &&
      ops[i - 1].kind != DiffOpKind.equal &&
      ops[i + 1].kind != DiffOpKind.equal;
  final out = <DiffOp>[];
  var i = 0;
  while (i < ops.length) {
    if (ops[i].kind == DiffOpKind.equal) {
      out.add(ops[i++]);
      continue;
    }
    final deleted = StringBuffer();
    final inserted = StringBuffer();
    while (i < ops.length && (ops[i].kind != DiffOpKind.equal || gap(i))) {
      if (ops[i].kind != DiffOpKind.insert) deleted.write(ops[i].text);
      if (ops[i].kind != DiffOpKind.delete) inserted.write(ops[i].text);
      i++;
    }
    if (deleted.isNotEmpty) out.add(DiffOp(DiffOpKind.delete, deleted.toString()));
    if (inserted.isNotEmpty) out.add(DiffOp(DiffOpKind.insert, inserted.toString()));
  }
  return out;
}

/// The diff of two revisions' blocks, per block and language, in reading order: the blocks of [to], with each block
/// that [to] no longer has placed after the block it followed in [from]. Only the block and language pairs that
/// differ, each with its status.
List<BlockDiff> diffBlocks(List<ConsentBlock> from, List<ConsentBlock> to) {
  final before = {for (final b in from) b.key: b};
  final after = {for (final b in to) b.key: b};
  final order = [for (final b in to) b.key];
  for (final (i, b) in from.indexed) {
    if (after.containsKey(b.key)) continue;
    var at = 0;
    for (var p = i - 1; p >= 0; p--) {
      final found = order.indexOf(from[p].key);
      if (found >= 0) {
        at = found + 1;
        break;
      }
    }
    order.insert(at, b.key);
  }
  return [
    for (final key in order)
      for (final lang in BlockLanguage.values)
        if (_text(before[key], lang) != _text(after[key], lang))
          BlockDiff(
            key: key,
            lang: lang,
            status: _text(before[key], lang).isEmpty
                ? DiffStatus.added
                : _text(after[key], lang).isEmpty
                ? DiffStatus.removed
                : DiffStatus.modified,
            ops: wordDiff(_text(before[key], lang), _text(after[key], lang)),
          ),
  ];
}

String _text(ConsentBlock? b, BlockLanguage lang) => b == null ? '' : (lang == BlockLanguage.ar ? b.bodyAr : b.bodyEn);
