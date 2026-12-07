// 月ごとの食費の API（A-24）を呼ぶ

export type MonthlyReport = {
  month: string
  // その月の食費（買い物の記録の合計）
  total: number
  // 作った記録と結びつく買い物の合計
  forCooking: number
  // それ以外の買い物の合計
  other: number
}

export function useReports() {
  const api = useApi()

  return {
    monthly: (from: string, to: string) => api.get<MonthlyReport[]>(`/api/reports/monthly?from=${from}&to=${to}`),
  }
}
