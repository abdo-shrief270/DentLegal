import type { EvalTarget } from '~/types/api'

/** Dollar amounts as LTR isolates, so «$1.25» keeps its order inside Arabic text. */
export const usd = (v: number | null | undefined, digits = 2) => (v === null || v === undefined ? '—' : `⁦${v < 0 ? '-' : ''}$${Math.abs(v).toFixed(digits)}⁩`)

const RATE = /(_rate|validity|accuracy|recall|_in_range|keep_rate)/

/** A metric value as people read it: rates as percentages, costs in dollars, counts as they are. */
export function metricValue(name: string, v: number | null | undefined): string {
  if (v === null || v === undefined) return '—'
  if (name.endsWith('_usd')) return usd(v, 3)
  if (RATE.test(name) || name.startsWith('recall')) return percent(v, 1)
  return `⁦${Number.isInteger(v) ? v : v.toFixed(1)}⁩`
}

/** Whether a value meets its §5.14 target (null: the metric has none). */
export function meets(t: EvalTarget | undefined, v: number | null | undefined): boolean | null {
  if (!t || v === null || v === undefined) return null
  return t.higherIsBetter ? v >= t.target : v <= t.target
}

/** «≥ 98.0%» as one LTR isolate: inside Arabic text the comparison sign would otherwise be mirrored. */
export const targetText = (name: string, t: EvalTarget | undefined) =>
  (t ? `\u2066${t.higherIsBetter ? '≥' : '≤'} ${metricValue(name, t.target).replace(/[\u2066\u2069]/g, '')}\u2069` : '')
