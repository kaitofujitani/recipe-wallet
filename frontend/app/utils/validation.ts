// 画面での入力のチェック。サーバーと同じきまり・同じ文言にする（API 設計書 5章）
import { isDateString, todayString } from './date'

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

// 作った日・買った日: 正しい日付で、未来でない。問題がなければ undefined
export function dateError(value: string, label: '作った日' | '買った日', today: string = todayString()): string | undefined {
  if (!value) return `${label}を入力してください`
  if (!isDateString(value)) return `${label}は正しい日付にしてください`
  // "YYYY-MM-DD" どうしは、文字のまま比べても日付の前後と同じになる
  if (value > today) return `${label}に未来の日付は入れられません`
  return undefined
}

// 金額: 0〜9,999,999 の整数。問題がなければ undefined
export function amountError(value: string): string | undefined {
  if (!value) return '金額を入力してください'
  if (!/^\d+$/.test(value) || Number(value) > 9_999_999) return '金額は0〜9,999,999円の整数にしてください'
  return undefined
}
