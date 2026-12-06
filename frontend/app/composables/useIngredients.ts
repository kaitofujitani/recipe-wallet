// 食材の API（A-05〜A-08）を呼ぶ

export type Ingredient = {
  id: number
  name: string
  purchaseQuantity: number
  unit: string
  purchasePrice: number
  // 1単位あたりの値段（サーバーが計算する）
  unitPrice: number
}

export type IngredientInput = Omit<Ingredient, 'id' | 'unitPrice'>

export function useIngredients() {
  const api = useApi()

  return {
    list: () => api.get<Ingredient[]>('/api/ingredients'),
    create: (input: IngredientInput) => api.post<Ingredient>('/api/ingredients', input),
    update: (id: number, input: IngredientInput) => api.put<Ingredient>(`/api/ingredients/${id}`, input),
    remove: (id: number) => api.del<unknown>(`/api/ingredients/${id}`),
  }
}
