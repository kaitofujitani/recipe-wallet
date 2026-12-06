// レシピのカテゴリと、費用の目安の計算

export const CATEGORIES = [
  { value: 'dish', label: '料理' },
  { value: 'sweets', label: 'お菓子' },
  { value: 'other', label: 'その他' },
] as const

export type Category = (typeof CATEGORIES)[number]['value']

export function isCategory(value: unknown): value is Category {
  return CATEGORIES.some(category => category.value === value)
}

export function categoryLabel(value: string): string {
  return CATEGORIES.find(category => category.value === value)?.label ?? value
}

export type CostRow = { purchasePrice: number, purchaseQuantity: number, quantity: number }

// 四捨五入。小数の計算でわずかに出る誤差（0.49999999… など）で、結果が変わらないようにしてから丸める
function roundYen(value: number): number {
  return Math.round(Number(value.toFixed(6)))
}

// サーバーと同じ計算（データベース設計書 4.2）。材料ごとには丸めず、合計してから1回だけ丸める。
// 1人分は、丸める前の合計を人数で割ってから丸める。画面では入力のたびに計算し直す「目安」に使う
export function estimateCost(rows: CostRow[], servings: number): { totalCost: number, costPerServing: number } {
  const exactTotal = rows.reduce((sum, row) => sum + (row.purchasePrice * row.quantity) / row.purchaseQuantity, 0)
  return {
    totalCost: roundYen(exactTotal),
    costPerServing: servings > 0 ? roundYen(exactTotal / servings) : 0,
  }
}
