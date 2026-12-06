// レシピの API（A-09〜A-14）を呼ぶ
import type { Category } from '~/utils/recipe'

export type RecipeSummary = {
  id: number
  name: string
  category: Category
  servings: number
  totalCost: number
  costPerServing: number
}

export type RecipeIngredientDetail = {
  ingredientId: number
  name: string
  quantity: number
  unit: string
  // 材料ごとの費用（表示用に四捨五入した値。合計は totalCost を使う）
  cost: number
}

export type RecipeDetail = RecipeSummary & {
  instructions: string | null
  ingredients: RecipeIngredientDetail[]
}

export type RecipeInput = {
  name: string
  category: Category
  servings: number
  instructions: string
  // この並びが、材料の並び順になる
  ingredients: { ingredientId: number, quantity: number }[]
}

// 家にある食材から探した結果（A-14）
export type RecipeMatch = {
  id: number
  name: string
  costPerServing: number
  totalIngredients: number
  // 足りない材料の数。0 なら、選んだ食材だけで作れる
  missingCount: number
  missing: { ingredientId: number, name: string }[]
}

export type RecipeFilters = { q?: string, category?: Category }

export function useRecipes() {
  const api = useApi()

  function listPath(filters: RecipeFilters): string {
    const params = new URLSearchParams()
    if (filters.q) params.set('q', filters.q)
    if (filters.category) params.set('category', filters.category)
    const query = params.toString()
    return query ? `/api/recipes?${query}` : '/api/recipes'
  }

  return {
    list: (filters: RecipeFilters = {}) => api.get<RecipeSummary[]>(listPath(filters)),
    get: (id: number) => api.get<RecipeDetail>(`/api/recipes/${id}`),
    create: (input: RecipeInput) => api.post<RecipeDetail>('/api/recipes', input),
    update: (id: number, input: RecipeInput) => api.put<RecipeDetail>(`/api/recipes/${id}`, input),
    remove: (id: number) => api.del<unknown>(`/api/recipes/${id}`),
    byIngredients: (ingredientIds: number[]) =>
      api.get<RecipeMatch[]>(`/api/recipes/by-ingredients?ingredientIds=${ingredientIds.join(',')}`),
  }
}
