// Word-level diff of two block texts, in the shape of the customisation diff (docs/dental-consent-api.md §10):
// `[{op: "equal"|"insert"|"delete", text}]`. Words and the whitespace between them are separate tokens, so line breaks
// and bullets survive; adjacent operations of the same kind are merged. Joining the non-insert texts gives `before`,
// the non-delete texts give `after`.
export type DcDiffOp = { op: 'equal' | 'insert' | 'delete'; text: string }

const tokens = (text: string) => text.split(/(\s+)/).filter((t) => t !== '')

/** Longest-common-subsequence walk over two token lists, as delete/insert/equal operations in order. */
function lcsOps<T>(a: T[], b: T[]): { op: DcDiffOp['op']; a?: T; b?: T }[] {
  const lcs: number[][] = Array.from({ length: a.length + 1 }, () => new Array<number>(b.length + 1).fill(0))
  for (let i = a.length - 1; i >= 0; i--) {
    for (let j = b.length - 1; j >= 0; j--) {
      lcs[i]![j] = a[i] === b[j] ? lcs[i + 1]![j + 1]! + 1 : Math.max(lcs[i + 1]![j]!, lcs[i]![j + 1]!)
    }
  }
  const out: { op: DcDiffOp['op']; a?: T; b?: T }[] = []
  let i = 0
  let j = 0
  while (i < a.length && j < b.length) {
    if (a[i] === b[j]) { out.push({ op: 'equal', a: a[i], b: b[j] }); i++; j++ }
    else if (lcs[i + 1]![j]! >= lcs[i]![j + 1]!) out.push({ op: 'delete', a: a[i++] })
    else out.push({ op: 'insert', b: b[j++] })
  }
  while (i < a.length) out.push({ op: 'delete', a: a[i++] })
  while (j < b.length) out.push({ op: 'insert', b: b[j++] })
  return out
}

/**
 * Lines are matched first, so a new bullet shows as one inserted line rather than words spread over its neighbours;
 * a changed line (a removed line paired with an added one) is then compared word by word.
 */
export function wordDiff(before: string, after: string): DcDiffOp[] {
  const ops: DcDiffOp[] = []
  const push = (op: DcDiffOp['op'], text: string) => {
    if (!text) return
    const last = ops.at(-1)
    if (last?.op === op) last.text += text
    else ops.push({ op, text })
  }
  const a = before ? before.split('\n') : []
  const b = after ? after.split('\n') : []
  const lines = lcsOps(a, b)
  // Each line but the last of its text is followed by a newline; it is emitted with the line.
  let ai = 0
  let bi = 0
  const nlA = () => (ai < a.length ? '\n' : '')
  const nlB = () => (bi < b.length ? '\n' : '')
  for (let k = 0; k < lines.length;) {
    if (lines[k]!.op === 'equal') {
      ai++; bi++
      const nlBoth = nlA() && nlB() ? '\n' : ''
      push('equal', lines[k]!.a! + nlBoth)
      if (!nlBoth) { push('delete', nlA()); push('insert', nlB()) }
      k++
      continue
    }
    const removed: string[] = []
    const added: string[] = []
    while (k < lines.length && lines[k]!.op !== 'equal') {
      if (lines[k]!.op === 'delete') removed.push(lines[k]!.a!)
      else added.push(lines[k]!.b!)
      k++
    }
    const paired = Math.min(removed.length, added.length)
    for (let n = 0; n < Math.max(removed.length, added.length); n++) {
      if (n < paired) {
        for (const t of lcsOps(tokens(removed[n]!), tokens(added[n]!))) push(t.op, (t.op === 'insert' ? t.b : t.a)!)
        ai++; bi++
        const nl = nlA() && nlB() ? '\n' : ''
        push('equal', nl)
        if (!nl) { push('delete', nlA()); push('insert', nlB()) }
      } else if (n < removed.length) {
        ai++
        push('delete', removed[n]! + nlA())
      } else {
        bi++
        push('insert', added[n]! + nlB())
      }
    }
  }
  return ops
}

/** Counts of inserted and deleted words (whitespace not counted). */
export function diffStats(ops: DcDiffOp[]): { inserted: number; deleted: number } {
  const words = (t: string) => tokens(t).filter((w) => !/^\s+$/.test(w)).length
  return {
    inserted: ops.filter((o) => o.op === 'insert').reduce((n, o) => n + words(o.text), 0),
    deleted: ops.filter((o) => o.op === 'delete').reduce((n, o) => n + words(o.text), 0),
  }
}
