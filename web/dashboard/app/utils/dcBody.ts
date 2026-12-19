// The minimal text syntax of a consent template section (DENTAL_CONSENT_PLAN.md §6.1): paragraphs separated by a blank
// line, `- ` bullets, **bold**, the procedure placeholders the doctor fills in the wizard ({{tooth}}, {{area}}) and the
// patient placeholders the server fills from the patient record (§9.5: {{patient_name}}, {{patient_national_id}}, …).
// Parsed into plain tokens so the preview renders with text interpolation only, never as HTML.

export const DC_PLACEHOLDERS = ['tooth', 'area', 'patient_name', 'patient_national_id', 'patient_mobile', 'patient_age', 'medical_record_number'] as const
export type DcPlaceholder = (typeof DC_PLACEHOLDERS)[number]

export interface DcInline { text: string; bold: boolean; placeholder: string | null }
export type DcBlock = { type: 'p'; lines: DcInline[][] } | { type: 'ul'; items: DcInline[][] }

export interface DcParsedBody {
  blocks: DcBlock[]
  /** Every placeholder name used, in order of first use. */
  placeholders: string[]
  /** Placeholder names outside DC_PLACEHOLDERS. */
  unknownPlaceholders: string[]
  /** 1-based line numbers whose `**` don't pair up. */
  unbalancedBoldLines: number[]
}

const PLACEHOLDER = /\{\{\s*([A-Za-z_][A-Za-z0-9_]*)\s*\}\}/g

function parseInline(line: string, found: Set<string>): { parts: DcInline[]; balanced: boolean } {
  const segments = line.split('**')
  const balanced = segments.length % 2 === 1
  // An odd number of markers: the last one stays literal text.
  if (!balanced) segments.splice(-2, 2, `${segments.at(-2)}**${segments.at(-1)}`)
  const parts: DcInline[] = []
  segments.forEach((segment, i) => {
    const bold = i % 2 === 1
    let last = 0
    for (const m of segment.matchAll(PLACEHOLDER)) {
      if (m.index > last) parts.push({ text: segment.slice(last, m.index), bold, placeholder: null })
      found.add(m[1]!)
      parts.push({ text: m[1]!, bold, placeholder: m[1]! })
      last = m.index + m[0].length
    }
    if (last < segment.length) parts.push({ text: segment.slice(last), bold, placeholder: null })
  })
  return { parts, balanced }
}

export function parseDcBody(source: string): DcParsedBody {
  const blocks: DcBlock[] = []
  const found = new Set<string>()
  const unbalancedBoldLines: number[] = []
  let current: DcBlock | null = null

  source.replace(/\r\n?/g, '\n').split('\n').forEach((raw, index) => {
    const line = raw.trim()
    if (!line) { current = null; return }
    const bullet = /^[-•]\s+/.exec(line)
    const { parts, balanced } = parseInline(bullet ? line.slice(bullet[0].length) : line, found)
    if (!balanced) unbalancedBoldLines.push(index + 1)
    if (bullet) {
      if (current?.type !== 'ul') { current = { type: 'ul', items: [] }; blocks.push(current) }
      current.items.push(parts)
    } else {
      if (current?.type !== 'p') { current = { type: 'p', lines: [] }; blocks.push(current) }
      current.lines.push(parts)
    }
  })

  const placeholders = [...found]
  return {
    blocks, placeholders, unbalancedBoldLines,
    unknownPlaceholders: placeholders.filter((p) => !(DC_PLACEHOLDERS as readonly string[]).includes(p)),
  }
}
