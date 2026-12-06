import { describe, expect, it } from 'vitest'
import { formatQuantity, formatYen } from '~/utils/format'
import { normalizeForSearch } from '~/utils/search'

describe('金額と量の表示', () => {
  it('3桁ごとにカンマを入れ、小数は2桁まで出す', () => {
    expect(formatYen(1800)).toBe('1,800円')
    expect(formatYen(0.23)).toBe('0.23円')
    expect(formatQuantity(1000)).toBe('1,000')
    expect(formatQuantity(0.5)).toBe('0.5')
  })
})

describe('探すときの比べ方', () => {
  it('カタカナはひらがなに、全角の英数字は半角の小文字にそろえる', () => {
    expect(normalizeForSearch('タマゴ')).toBe('たまご')
    expect(normalizeForSearch('ＢＡＣＯＮ')).toBe('bacon')
  })

  it('濁点・半濁点の違いは残す（「パン」と「ハン」は違う）', () => {
    expect(normalizeForSearch('パン')).not.toBe(normalizeForSearch('ハン'))
  })
})
