import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { mountSuspended, registerEndpoint } from '@nuxt/test-utils/runtime'
import { getQuery, setResponseStatus } from 'h3'
import RecipesPage from '~/pages/recipes/index.vue'
import RecipeDetailPage from '~/pages/recipes/[id]/index.vue'
import type { RecipeDetail, RecipeSummary } from '~/composables/useRecipes'

const omurice: RecipeSummary = { id: 5, name: 'オムライス', category: 'dish', servings: 2, totalCost: 180, costPerServing: 90 }
const chocolate: RecipeSummary = { id: 6, name: 'ガトーショコラ', category: 'sweets', servings: 8, totalCost: 512, costPerServing: 64 }

// テストごとに画面を外す（前のテストの画面が残ると、URL の変化に反応してサーバーを呼んでしまうため）
const mounted: { unmount: () => void }[] = []
async function mountAt(component: Parameters<typeof mountSuspended>[0], route: string) {
  const wrapper = await mountSuspended(component, { route })
  mounted.push(wrapper)
  return wrapper
}

// 画面に移るときにログインの確認（middleware）が動くので、ログインした状態にしておく
beforeEach(() => {
  useAuth().user.value = { id: 1, username: 'taro' }
})

afterEach(() => {
  mounted.splice(0).forEach(wrapper => wrapper.unmount())
  vi.useRealTimers()
})

describe('S-02 レシピ一覧', () => {
  it('料理名・カテゴリ・何人分・1人分の費用を並べる', async () => {
    registerEndpoint('/api/recipes', () => [omurice, chocolate])
    const wrapper = await mountAt(RecipesPage, '/recipes')
    await vi.waitFor(() => expect(wrapper.findAll('.item')).toHaveLength(2))

    const first = wrapper.findAll('.item')[0]!
    expect(first.text()).toContain('オムライス')
    expect(first.text()).toContain('料理')
    expect(first.text()).toContain('2人分 ・ 1人分 90円')
    expect(first.attributes('href')).toBe('/recipes/5')
  })

  it('カテゴリを押すと URL に残し、その条件でサーバーに聞く', async () => {
    const queries: Record<string, unknown>[] = []
    registerEndpoint('/api/recipes', (event) => {
      const query = getQuery(event)
      queries.push(query)
      return query.category === 'sweets' ? [chocolate] : [omurice, chocolate]
    })
    const wrapper = await mountAt(RecipesPage, '/recipes')
    await vi.waitFor(() => expect(wrapper.findAll('.item')).toHaveLength(2))

    const sweets = wrapper.findAll('.categories button').find(button => button.text() === 'お菓子')!
    await sweets.trigger('click')
    await vi.waitFor(() => expect(wrapper.findAll('.item')).toHaveLength(1))

    expect(useRouter().currentRoute.value.query.category).toBe('sweets')
    expect(queries.at(-1)).toEqual({ category: 'sweets' })
    expect(sweets.attributes('aria-pressed')).toBe('true')
  })

  it('検索の欄は、入力が止まってから 0.3 秒後に1回だけ聞く', async () => {
    const queries: Record<string, unknown>[] = []
    registerEndpoint('/api/recipes', (event) => {
      queries.push(getQuery(event))
      return [omurice]
    })
    const wrapper = await mountAt(RecipesPage, '/recipes')
    await vi.waitFor(() => expect(queries).toHaveLength(1))
    // ここから時計を止め、0.3 秒を自分で進める
    vi.useFakeTimers()

    const input = wrapper.find('#recipe-search')
    await input.setValue('た')
    await input.setValue('たま')
    await input.setValue('たまご')
    vi.advanceTimersByTime(299)
    expect(useRouter().currentRoute.value.query.q).toBeUndefined()
    vi.advanceTimersByTime(1)
    vi.useRealTimers()

    await vi.waitFor(() => expect(queries).toHaveLength(2))
    expect(queries[1]).toEqual({ q: 'たまご' })
    expect(useRouter().currentRoute.value.query.q).toBe('たまご')
  })

  it('レシピも食材もまだなければ、先に食材の登録を案内する', async () => {
    registerEndpoint('/api/recipes', () => [])
    registerEndpoint('/api/ingredients', () => [])
    const wrapper = await mountAt(RecipesPage, '/recipes')

    await vi.waitFor(() => expect(wrapper.text()).toContain('まずは食材を登録しましょう'))
    expect(wrapper.find('a.primary').attributes('href')).toBe('/ingredients')
  })

  it('条件に合うレシピがなければ、そう伝える', async () => {
    registerEndpoint('/api/recipes', () => [])
    const wrapper = await mountAt(RecipesPage, '/recipes?q=xyz')

    await vi.waitFor(() => expect(wrapper.text()).toContain('条件に合うレシピはありません'))
  })
})

describe('S-03 レシピ詳細', () => {
  const detail: RecipeDetail = {
    ...omurice,
    name: '<b>オムライス</b>',
    instructions: '1. 玉ねぎを切る\n2. 卵を焼く',
    ingredients: [
      { ingredientId: 3, name: '卵', quantity: 4, unit: '個', cost: 100 },
      { ingredientId: 8, name: '玉ねぎ', quantity: 1, unit: '個', cost: 50 },
    ],
  }

  async function mountDetail(id: number) {
    const wrapper = await mountAt(RecipeDetailPage, `/recipes/${id}`)
    await vi.waitFor(() => expect(wrapper.find('.skeletons').exists()).toBe(false))
    return wrapper
  }

  it('費用・材料・作り方を出す。料理名の HTML は文字のまま出す（要件定義書 T-13）', async () => {
    registerEndpoint('/api/recipes/5', () => detail)
    const wrapper = await mountDetail(5)

    expect(wrapper.find('h1').text()).toBe('<b>オムライス</b>')
    expect(wrapper.find('h1 b').exists()).toBe(false)
    expect(wrapper.find('.cost').text()).toContain('全体 180円')
    expect(wrapper.find('.cost').text()).toContain('1人分 90円')
    expect(wrapper.find('.cost').text()).toContain('登録した食材の値段から計算した目安です')
    const rows = wrapper.findAll('.ingredients tbody tr').map(row => row.findAll('th, td').map(cell => cell.text()))
    expect(rows).toEqual([['卵', '4個', '100円'], ['玉ねぎ', '1個', '50円']])
    expect(wrapper.find('.instructions').text()).toBe('1. 玉ねぎを切る\n2. 卵を焼く')
  })

  it('ない（またはほかの人の）レシピなら「見つかりませんでした」', async () => {
    registerEndpoint('/api/recipes/99', (event) => {
      setResponseStatus(event, 404)
      return { code: 'NOT_FOUND', message: '見つかりませんでした' }
    })
    const wrapper = await mountDetail(99)

    expect(wrapper.text()).toContain('見つかりませんでした')
  })

  it('削除は確認のあとに行い、一覧に戻る', async () => {
    const deleted: number[] = []
    registerEndpoint('/api/recipes/5', { method: 'GET', handler: () => detail })
    registerEndpoint('/api/recipes/5', {
      method: 'DELETE',
      handler: (event) => {
        deleted.push(5)
        setResponseStatus(event, 204)
        return null
      },
    })
    registerEndpoint('/api/recipes', () => [])
    const wrapper = await mountDetail(5)

    await wrapper.find('.menu-button').trigger('click')
    await wrapper.find('.menu-list .danger').trigger('click')
    expect(wrapper.find('.confirm').text()).toContain('『<b>オムライス</b>』を削除しますか？')
    await wrapper.find('.confirm .danger').trigger('click')

    await vi.waitFor(() => expect(useRouter().currentRoute.value.path).toBe('/recipes'))
    expect(deleted).toEqual([5])
    expect(useToast().message.value).toBe('削除しました')
  })
})
