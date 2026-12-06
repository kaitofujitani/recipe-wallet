// 日付と月の扱い（画面設計書 4.5）
// 日付は "2026-12-05"、月は "2026-12" の文字でやり取りする（API と同じ形）。
// 「今日」はブラウザの時計（日本で使う前提なので日本の時間）で決める

const WEEKDAYS = ['日', '月', '火', '水', '木', '金', '土']
const DATE_PATTERN = /^(\d{4})-(\d{2})-(\d{2})$/
const MONTH_PATTERN = /^(\d{4})-(0[1-9]|1[0-2])$/

const pad = (value: number) => String(value).padStart(2, '0')

// "2026-12-05" が、ある日付か（2026-02-30 のような、ない日付は false）
export function isDateString(value: string): boolean {
  const match = DATE_PATTERN.exec(value)
  if (!match) return false
  const [year, month, day] = [Number(match[1]), Number(match[2]), Number(match[3])]
  const date = new Date(year, month - 1, day)
  return date.getFullYear() === year && date.getMonth() === month - 1 && date.getDate() === day
}

export function isMonthString(value: unknown): value is string {
  return typeof value === 'string' && MONTH_PATTERN.test(value)
}

// 今日の "YYYY-MM-DD"
export function todayString(now: Date = new Date()): string {
  return `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`
}

// 今月の "YYYY-MM"
export function currentMonth(now: Date = new Date()): string {
  return todayString(now).slice(0, 7)
}

// "2026-12" から delta か月ずらした月（"2026-12" と 1 → "2027-01"）
export function shiftMonth(month: string, delta: number): string {
  const [year, monthNumber] = month.split('-').map(Number)
  const date = new Date(year!, monthNumber! - 1 + delta, 1)
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}`
}

// "2026-12" → "2026年12月"
export function formatMonth(month: string): string {
  const [year, monthNumber] = month.split('-').map(Number)
  return `${year}年${monthNumber}月`
}

// "2026-12-05" → "12月5日（土）"。今年でなければ "2025年12月5日（金）"
export function formatDate(value: string, now: Date = new Date()): string {
  const [year, month, day] = value.split('-').map(Number)
  const weekday = WEEKDAYS[new Date(year!, month! - 1, day!).getDay()]
  const prefix = year === now.getFullYear() ? '' : `${year}年`
  return `${prefix}${month}月${day}日（${weekday}）`
}
