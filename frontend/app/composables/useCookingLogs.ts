// 作った記録の API（A-15〜A-19）を呼ぶ

export type CookingLogSummary = {
  id: number
  // レシピを消していたら null（記録は料理名とともに残る）
  recipeId: number | null
  recipeName: string
  cookedOn: string
  // 記録したときのレシピ全体の費用（円）
  cost: number
  // この記録のために買ったものの合計（円）
  purchasedTotal: number
}

export type Purchase = {
  id: number
  purchasedOn: string
  store: string | null
  itemName: string
  amount: number
  memo: string | null
  cookingLogId: number | null
  recipeName: string | null
}

export type CookingLogDetail = CookingLogSummary & {
  note: string | null
  purchases: Purchase[]
}

export type CookingLogInput = {
  recipeId: number
  cookedOn: string
  note: string
  purchases: { itemName: string, store: string, amount: number }[]
}

export type CookingLogUpdate = { cookedOn: string, note: string }

export function useCookingLogs() {
  const api = useApi()

  return {
    list: (month: string) => api.get<CookingLogSummary[]>(`/api/cooking-logs?month=${month}`),
    get: (id: number) => api.get<CookingLogDetail>(`/api/cooking-logs/${id}`),
    create: (input: CookingLogInput) => api.post<CookingLogDetail>('/api/cooking-logs', input),
    update: (id: number, input: CookingLogUpdate) => api.put<CookingLogDetail>(`/api/cooking-logs/${id}`, input),
    remove: (id: number) => api.del<unknown>(`/api/cooking-logs/${id}`),
  }
}
