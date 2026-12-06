// 金額と量の表示（画面設計書 4.5）

// 1800 → "1,800円"、0.23 → "0.23円"
export function formatYen(value: number): string {
  return `${value.toLocaleString('ja-JP', { maximumFractionDigits: 2 })}円`
}

// 1000 → "1,000"、0.5 → "0.5"
export function formatQuantity(value: number): string {
  return value.toLocaleString('ja-JP', { maximumFractionDigits: 2 })
}
