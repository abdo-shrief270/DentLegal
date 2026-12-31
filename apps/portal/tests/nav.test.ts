import { describe, expect, it } from 'vitest'
import { activeGroupId, ADMIN_NAV, filterNav, isItemActive, LAWYER_NAV } from '../app/utils/nav'

describe('sidebar navigation', () => {
  it('opens the group of the page on screen, child pages included', () => {
    expect(activeGroupId(ADMIN_NAV, '/admin/dc/templates/42')).toBe('dc')
    expect(activeGroupId(ADMIN_NAV, '/admin/evals')).toBe('ai')
    expect(activeGroupId(ADMIN_NAV, '/admin')).toBe('home')
  })

  it('does not confuse sibling paths that share a prefix', () => {
    const evals = ADMIN_NAV.flatMap(g => g.items).find(i => i.to === '/admin/evals')!
    expect(isItemActive(evals, '/admin/eval-questions')).toBe(false)
    expect(isItemActive(evals, '/admin/evals/7')).toBe(true)
  })

  it('keeps the review queue active on a review page', () => {
    expect(isItemActive(LAWYER_NAV[0]!.items[0]!, '/lawyer/reviews/9')).toBe(true)
  })

  it('filters items, matching Arabic spellings loosely', () => {
    const hit = filterNav(ADMIN_NAV, 'اقرارات')
    expect(hit.map(g => g.id)).toContain('dc')
    expect(filterNav(ADMIN_NAV, 'تكاليف').flatMap(g => g.items.map(i => i.to))).toEqual(['/admin/ai-costs'])
    expect(filterNav(ADMIN_NAV, 'zzz')).toEqual([])
  })

  it('lists every admin page once', () => {
    const paths = ADMIN_NAV.flatMap(g => g.items.map(i => i.to))
    expect(new Set(paths).size).toBe(paths.length)
  })
})
