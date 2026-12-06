import { describe, expect, it } from 'vitest'
import { categoryLabel, estimateCost, isCategory } from '~/utils/recipe'
import { quantityError } from '~/utils/validation'

describe('費用の目安（サーバーと同じ計算）', () => {
  const egg = { purchasePrice: 250, purchaseQuantity: 10 }

  it('卵2個・2人分は、全体 50円・1人分 25円（要件定義書 T-04）', () => {
    expect(estimateCost([{ ...egg, quantity: 2 }], 2)).toEqual({ totalCost: 50, costPerServing: 25 })
  })

  it('材料ごとには丸めず、合計してから丸める（0.4円 × 3 = 1.2円 → 1円）', () => {
    const salt = { purchasePrice: 400, purchaseQuantity: 1000, quantity: 1 }
    expect(estimateCost([salt, salt, salt], 1).totalCost).toBe(1)
  })

  it('1人分は、丸める前の合計を人数で割ってから丸める（100.6円・2人分 → 50円）', () => {
    const flour = { purchasePrice: 1006, purchaseQuantity: 1000, quantity: 100 }
    expect(estimateCost([flour], 2)).toEqual({ totalCost: 101, costPerServing: 50 })
  })

  it('0.5 は切り上げる（101円・2人分 → 51円）', () => {
    expect(estimateCost([{ purchasePrice: 101, purchaseQuantity: 1, quantity: 1 }], 2).costPerServing).toBe(51)
  })

  it('人数が決まっていないときの1人分は 0円', () => {
    expect(estimateCost([{ ...egg, quantity: 2 }], 0).costPerServing).toBe(0)
  })
})

describe('カテゴリ', () => {
  it('表示名と、決まった値かどうか', () => {
    expect(categoryLabel('sweets')).toBe('お菓子')
    expect(isCategory('dish')).toBe(true)
    expect(isCategory('drink')).toBe(false)
  })
})

describe('量のチェック', () => {
  it('サーバーと同じきまりで確かめる', () => {
    expect(quantityError('2', '使う量')).toBeUndefined()
    expect(quantityError('0.25', '使う量')).toBeUndefined()
    expect(quantityError('', '使う量')).toBe('使う量を入力してください')
    expect(quantityError('0', '使う量')).toBe('使う量は0より大きく、99,999,999.99以下の数にしてください')
    expect(quantityError('0.555', '使う量')).toBe('使う量は小数2桁までにしてください')
  })
})
