import { describe, expect, it } from 'vitest'
import { currentMonth, formatDate, formatMonth, isDateString, isMonthString, shiftMonth, todayString } from '~/utils/date'
import { amountError, dateError } from '~/utils/validation'

const now = new Date(2026, 11, 6, 8, 0)

describe('日付と月', () => {
  it('今日と今月を、ブラウザの時計（日本の時間）で決める', () => {
    expect(todayString(now)).toBe('2026-12-06')
    expect(currentMonth(now)).toBe('2026-12')
  })

  it('日付は「12月5日（土）」、今年でなければ年も付ける（画面設計書 4.5）', () => {
    expect(formatDate('2026-12-05', now)).toBe('12月5日（土）')
    expect(formatDate('2025-12-05', now)).toBe('2025年12月5日（金）')
    expect(formatMonth('2026-01')).toBe('2026年1月')
  })

  it('月をずらすと、年をまたぐ', () => {
    expect(shiftMonth('2026-12', 1)).toBe('2027-01')
    expect(shiftMonth('2026-01', -1)).toBe('2025-12')
  })

  it('ない日付や形の違うものは、日付・月として扱わない', () => {
    expect(isDateString('2026-02-28')).toBe(true)
    expect(isDateString('2026-02-30')).toBe(false)
    expect(isDateString('2026-2-3')).toBe(false)
    expect(isMonthString('2026-12')).toBe(true)
    expect(isMonthString('2026-13')).toBe(false)
    expect(isMonthString(['2026-12'])).toBe(false)
  })
})

describe('入力のチェック（サーバーと同じ文言）', () => {
  it('作った日: 空・ない日付・未来は不可。今日は入れられる', () => {
    expect(dateError('', '作った日', '2026-12-06')).toBe('作った日を入力してください')
    expect(dateError('2026-02-30', '作った日', '2026-12-06')).toBe('作った日は正しい日付にしてください')
    expect(dateError('2026-12-07', '作った日', '2026-12-06')).toBe('作った日に未来の日付は入れられません')
    expect(dateError('2026-12-06', '作った日', '2026-12-06')).toBeUndefined()
  })

  it('金額: 0〜9,999,999 の整数', () => {
    expect(amountError('0')).toBeUndefined()
    expect(amountError('9999999')).toBeUndefined()
    expect(amountError('')).toBe('金額を入力してください')
    for (const value of ['-1', '1.5', '10000000', 'abc']) {
      expect(amountError(value)).toBe('金額は0〜9,999,999円の整数にしてください')
    }
  })
})
