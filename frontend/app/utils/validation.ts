// 画面での入力のチェック。サーバーと同じきまり・同じ文言にする（API 設計書 5章）

// 文字数はサーバー（Ruby）と同じ数え方にする
export function charLength(text: string): number {
  return Array.from(text).length
}

// 量（買った量・使う量）: 0 より大きく 99,999,999.99 以下、小数2桁まで。問題がなければ undefined
export function quantityError(value: string, label: '買った量' | '使う量'): string | undefined {
  if (!value) return `${label}を入力してください`
  if (!/^\d+(\.\d+)?$/.test(value) || Number(value) <= 0 || Number(value) > 99_999_999.99) {
    return `${label}は0より大きく、99,999,999.99以下の数にしてください`
  }
  if (!/^\d+(\.\d{1,2})?$/.test(value)) return `${label}は小数2桁までにしてください`
  return undefined
}
