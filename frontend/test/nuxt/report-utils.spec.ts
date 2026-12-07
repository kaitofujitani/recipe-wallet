import { describe, expect, it } from 'vitest'
import { monthAxisLabel, nextWindowEnd } from '~/utils/report'

describe('食費のグラフに出す期間', () => {
  const thisMonth = '2026-12'

  it('期間の中の月を選んでも、グラフは動かない', () => {
    expect(nextWindowEnd('2026-09', '2026-12', thisMonth)).toBe('2026-12')
    expect(nextWindowEnd('2026-07', '2026-12', thisMonth)).toBe('2026-12')
  })

  it('‹ で期間より前に出たら、その月がいちばん左になるようにずらす', () => {
    expect(nextWindowEnd('2026-06', '2026-12', thisMonth)).toBe('2026-11')
  })

  it('› で期間より後に出たら、その月がいちばん右になるようにずらす', () => {
    expect(nextWindowEnd('2026-12', '2026-11', thisMonth)).toBe('2026-12')
  })

  it('ずらしても、今月より先は出さない', () => {
    expect(nextWindowEnd('2026-09', '2026-08', '2026-10')).toBe('2026-09')
    expect(nextWindowEnd('2026-01', '2026-12', '2026-03')).toBe('2026-03')
  })
})

describe('グラフの横軸の文字', () => {
  it('ふだんは「11月」、1月だけは年も付ける', () => {
    expect(monthAxisLabel('2026-11')).toBe('11月')
    expect(monthAxisLabel('2027-01')).toBe('2027年1月')
  })
})
