// 食費の画面（S-09）のグラフに出す期間の決め方
import { shiftMonth } from './date'

export const REPORT_MONTHS = 6

// グラフに出す期間（windowEnd までの6か月）に、選んだ月が入るよう、windowEnd を動かす。
// - 棒を押して期間の中の月を選んだときは、期間を動かさない（グラフが急に動かないように）
// - ‹ › で期間の外に出たら、選んだ月が見えるところまで期間をずらす。今月より先には出さない
export function nextWindowEnd(selected: string, windowEnd: string, thisMonth: string): string {
  const windowStart = shiftMonth(windowEnd, -(REPORT_MONTHS - 1))
  if (selected > windowEnd) return selected
  if (selected < windowStart) {
    const end = shiftMonth(selected, REPORT_MONTHS - 1)
    return end > thisMonth ? thisMonth : end
  }
  return windowEnd
}

// グラフの横軸の文字。1月だけは年も付けて、年の変わり目がわかるようにする（"2027-01" → "2027年1月"）
export function monthAxisLabel(month: string): string {
  const [year, monthNumber] = month.split('-').map(Number)
  return monthNumber === 1 ? `${year}年1月` : `${monthNumber}月`
}
