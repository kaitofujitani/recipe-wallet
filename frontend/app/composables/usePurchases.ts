// 買い物の記録の API（A-20〜A-23）を呼ぶ

export type Purchase = {
  id: number
  purchasedOn: string
  store: string | null
  itemName: string
  amount: number
  memo: string | null
  // どの作った記録のために買ったか。料理と関係なければ null
  cookingLogId: number | null
  // 結びつく作った記録の料理名（なければ null）
  recipeName: string | null
}

export type PurchaseInput = {
  purchasedOn: string
  store: string
  itemName: string
  amount: number
  memo: string
  cookingLogId: number | null
}

export function usePurchases() {
  const api = useApi()

  return {
    list: (month: string) => api.get<Purchase[]>(`/api/purchases?month=${month}`),
    create: (input: PurchaseInput) => api.post<Purchase>('/api/purchases', input),
    update: (id: number, input: PurchaseInput) => api.put<Purchase>(`/api/purchases/${id}`, input),
    remove: (id: number) => api.del<unknown>(`/api/purchases/${id}`),
  }
}
