import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import type { VueWrapper } from '@vue/test-utils'
import { mountSuspended, registerEndpoint } from '@nuxt/test-utils/runtime'
import { getQuery, readBody, setResponseStatus } from 'h3'
import LogsPage from '~/pages/logs/index.vue'
import LogNewPage from '~/pages/logs/new.vue'
import LogDetailPage from '~/pages/logs/[id].vue'
import RecipeDetailPage from '~/pages/recipes/[id]/index.vue'
import type { CookingLogDetail, CookingLogInput, CookingLogSummary } from '~/composables/useCookingLogs'
import type { RecipeDetail } from '~/composables/useRecipes'

const omurice: RecipeDetail = {
  id: 5, name: 'オムライス', category: 'dish', servings: 2, totalCost: 180, costPerServing: 90, instructions: null,
  ingredients: [{ ingredientId: 3, name: '卵', quantity: 4, unit: '個', cost: 100 }],
}
const log20: CookingLogSummary = { id: 20, recipeId: 5, recipeName: 'オムライス', cookedOn: '2026-12-05', cost: 180, purchasedTotal: 800 }
const log21: CookingLogSummary = { id: 21, recipeId: 5, recipeName: '卵焼き', cookedOn: '2026-12-05', cost: 50, purchasedTotal: 0 }
const log22: CookingLogSummary = { id: 22, recipeId: null, recipeName: 'ガトーショコラ', cookedOn: '2026-12-03', cost: 512, purchasedTotal: 0 }
const detail20: CookingLogDetail = {
  ...log20, note: '卵がふわふわにできた',
  purchases: [
    { id: 31, purchasedOn: '2026-12-05', store: '近所のスーパー', itemName: '鶏もも肉', amount: 500, memo: null, cookingLogId: 20, recipeName: 'オムライス' },
    { id: 32, purchasedOn: '2026-12-05', store: '近所のスーパー', itemName: 'ケチャップ', amount: 300, memo: null, cookingLogId: 20, recipeName: 'オムライス' },
  ],
}

const mounted: VueWrapper[] = []
async function mountAt(component: Parameters<typeof mountSuspended>[0], route: string) {
  const wrapper = await mountSuspended(component, { route })
  mounted.push(wrapper)
  return wrapper
}

beforeEach(() => {
  useAuth().user.value = { id: 1, username: 'taro' }
  // 「今日」を 2026年12月6日に止める（時計だけを止め、setTimeout などはそのまま動かす）
  vi.useFakeTimers({ toFake: ['Date'] })
  vi.setSystemTime(new Date(2026, 11, 6, 8, 0))
})

afterEach(() => {
  mounted.splice(0).forEach(wrapper => wrapper.unmount())
  vi.useRealTimers()
})

describe('S-03 レシピ詳細の「作った！」', () => {
  it('作った記録の画面に、そのレシピを渡して移る', async () => {
    registerEndpoint('/api/recipes/5', () => omurice)
    const wrapper = await mountAt(RecipeDetailPage, '/recipes/5')
    await vi.waitFor(() => expect(wrapper.find('.cooked').exists()).toBe(true))

    expect(wrapper.find('.cooked').text()).toBe('作った！')
    expect(wrapper.find('.cooked').attributes('href')).toBe('/logs/new?recipeId=5')
  })
})

describe('S-07a 記録（作った記録の一覧）', () => {
  it('今月の記録を日付ごとにまとめ、計算した費用と買った額を並べる', async () => {
    const months: unknown[] = []
    registerEndpoint('/api/cooking-logs', (event) => {
      months.push(getQuery(event).month)
      return [log20, log21, log22]
    })
    const wrapper = await mountAt(LogsPage, '/logs')
    await vi.waitFor(() => expect(wrapper.findAll('.item')).toHaveLength(3))

    expect(months).toEqual(['2026-12'])
    expect(wrapper.find('.month p').text()).toBe('2026年12月')
    expect(wrapper.findAll('.day h2').map(h => h.text())).toEqual(['12月5日（土）', '12月3日（木）'])
    expect(wrapper.findAll('.item')[0]!.text()).toContain('計算 180円 ・ 買った 800円')
    expect(wrapper.findAll('.item')[0]!.attributes('href')).toBe('/logs/20')
  })

  it('‹ で前の月に移り、URL に残す。今月より先には進めない', async () => {
    const months: unknown[] = []
    registerEndpoint('/api/cooking-logs', (event) => {
      months.push(getQuery(event).month)
      return []
    })
    const wrapper = await mountAt(LogsPage, '/logs')
    await vi.waitFor(() => expect(wrapper.text()).toContain('この月の記録はありません'))
    expect(wrapper.find('[aria-label="次の月"]').attributes('disabled')).toBeDefined()

    await wrapper.find('[aria-label="前の月"]').trigger('click')
    await vi.waitFor(() => expect(months).toEqual(['2026-12', '2026-11']))
    expect(useRouter().currentRoute.value.query.month).toBe('2026-11')
    expect(wrapper.find('.month p').text()).toBe('2026年11月')
    expect(wrapper.find('[aria-label="次の月"]').attributes('disabled')).toBeUndefined()
  })

  it('（＋）で、料理名で絞り込みながら作ったレシピを選び、記録の画面に移る', async () => {
    registerEndpoint('/api/cooking-logs', () => [])
    registerEndpoint('/api/recipes', () => [omurice, { ...omurice, id: 6, name: '卵焼き' }])
    const wrapper = await mountAt(LogsPage, '/logs')
    await vi.waitFor(() => expect(wrapper.find('.empty').exists()).toBe(true))

    await wrapper.find('.fab').trigger('click')
    await vi.waitFor(() => expect(wrapper.findAll('.picker-list a')).toHaveLength(2))
    await wrapper.find('#recipe-picker-search').setValue('卵')
    expect(wrapper.findAll('.picker-list a').map(a => a.attributes('href'))).toEqual(['/logs/new?recipeId=6'])
  })
})

describe('S-07b 「作った」の記録', () => {
  beforeEach(() => {
    registerEndpoint('/api/recipes/5', () => omurice)
  })

  async function mountNew() {
    const wrapper = await mountAt(LogNewPage, '/logs/new?recipeId=5')
    await vi.waitFor(() => expect(wrapper.find('.log-form').exists()).toBe(true))
    return wrapper
  }

  it('レシピと費用の目安を出し、作った日の初期値は今日', async () => {
    const wrapper = await mountNew()

    expect(wrapper.find('.recipe').text()).toContain('オムライス（2人分）')
    expect(wrapper.find('.recipe').text()).toContain('費用の目安 180円')
    expect(wrapper.find('#cooked-on').element).toHaveProperty('value', '2026-12-06')
  })

  it('買ったものを足すと、お店は前の行と同じものが入り、合計を出す', async () => {
    const wrapper = await mountNew()

    await wrapper.find('.add-purchase').trigger('click')
    const [firstItem] = wrapper.findAll('.row-item input')
    await firstItem!.setValue('鶏もも肉')
    await wrapper.find('.row-store input').setValue('近所のスーパー')
    await wrapper.find('.row-amount input').setValue('500')
    await wrapper.find('.add-purchase').trigger('click')

    const stores = wrapper.findAll('.row-store input')
    expect(stores[1]!.element).toHaveProperty('value', '近所のスーパー')
    await wrapper.findAll('.row-amount input')[1]!.setValue('300')
    expect(wrapper.find('.total').text()).toBe('合計 800円')

    await wrapper.find('[aria-label="1行目の買ったものを外す"]').trigger('click')
    expect(wrapper.find('.total').text()).toBe('合計 300円')
  })

  it('保存すると、入れた内容を送って記録の詳細に移る', async () => {
    let sent: CookingLogInput | undefined
    registerEndpoint('/api/cooking-logs', {
      method: 'POST',
      handler: async (event) => {
        sent = await readBody(event)
        setResponseStatus(event, 201)
        return detail20
      },
    })
    const wrapper = await mountNew()
    await wrapper.find('#note').setValue('  卵がふわふわにできた ')
    await wrapper.find('.add-purchase').trigger('click')
    await wrapper.find('.row-item input').setValue('鶏もも肉')
    await wrapper.find('.row-store input').setValue('近所のスーパー')
    await wrapper.find('.row-amount input').setValue('500')

    await wrapper.find('.log-form').trigger('submit')

    await vi.waitFor(() => expect(useRouter().currentRoute.value.path).toBe('/logs/20'))
    expect(sent).toEqual({
      recipeId: 5, cookedOn: '2026-12-06', note: '卵がふわふわにできた',
      purchases: [{ itemName: '鶏もも肉', store: '近所のスーパー', amount: 500 }],
    })
  })

  it('未来の日付や、品名・金額のない行があれば送らない', async () => {
    const post = vi.fn(() => detail20)
    registerEndpoint('/api/cooking-logs', { method: 'POST', handler: post })
    const wrapper = await mountNew()
    await wrapper.find('#cooked-on').setValue('2026-12-07')
    await wrapper.find('.add-purchase').trigger('click')

    await wrapper.find('.log-form').trigger('submit')

    expect(wrapper.find('#cooked-on-error').text()).toBe('作った日に未来の日付は入れられません')
    expect(wrapper.find('.row-item .field-error').text()).toBe('品名を入力してください')
    expect(wrapper.find('.row-amount .field-error').text()).toBe('金額を入力してください')
    expect(post).not.toHaveBeenCalled()
  })

  it('サーバーのエラーは、何行目かを見てその入力欄の下に出す', async () => {
    registerEndpoint('/api/cooking-logs', {
      method: 'POST',
      handler: (event) => {
        setResponseStatus(event, 400)
        return { code: 'VALIDATION_ERROR', message: '入力に誤りがあります', fieldErrors: [{ field: 'purchases[0].amount', message: '金額は0〜9,999,999円の整数にしてください' }] }
      },
    })
    const wrapper = await mountNew()
    await wrapper.find('.add-purchase').trigger('click')
    await wrapper.find('.row-item input').setValue('鶏もも肉')
    await wrapper.find('.row-amount input').setValue('500')

    await wrapper.find('.log-form').trigger('submit')

    await vi.waitFor(() => expect(wrapper.find('.row-amount .field-error').text()).toBe('金額は0〜9,999,999円の整数にしてください'))
  })

  it('レシピが見つからなければ、そう伝える', async () => {
    registerEndpoint('/api/recipes/99', (event) => {
      setResponseStatus(event, 404)
      return { code: 'NOT_FOUND', message: '見つかりませんでした' }
    })
    const wrapper = await mountAt(LogNewPage, '/logs/new?recipeId=99')
    await vi.waitFor(() => expect(wrapper.text()).toContain('レシピが見つかりませんでした'))
  })
})

describe('S-07c 作った記録の詳細', () => {
  it('計算した費用と買った額を並べ、感想と買ったものを出す', async () => {
    registerEndpoint('/api/cooking-logs/20', () => detail20)
    const wrapper = await mountAt(LogDetailPage, '/logs/20')
    await vi.waitFor(() => expect(wrapper.find('.costs').exists()).toBe(true))

    expect(wrapper.find('h1 a').attributes('href')).toBe('/recipes/5')
    expect(wrapper.find('.meta').text()).toBe('12月5日（土）に作った')
    expect(wrapper.findAll('.costs dd').map(dd => dd.text())).toEqual(['180円', '800円'])
    expect(wrapper.find('.note').text()).toBe('卵がふわふわにできた')
    expect(wrapper.findAll('.purchases li')[0]!.text()).toContain('鶏もも肉')
  })

  it('レシピを消していたら、料理名は押せない', async () => {
    registerEndpoint('/api/cooking-logs/22', () => ({ ...log22, note: null, purchases: [] }))
    const wrapper = await mountAt(LogDetailPage, '/logs/22')
    await vi.waitFor(() => expect(wrapper.find('h1').text()).toBe('ガトーショコラ'))

    expect(wrapper.find('h1 a').exists()).toBe(false)
  })

  it('編集では作った日と感想だけを送る', async () => {
    let sent: unknown
    registerEndpoint('/api/cooking-logs/20', {
      method: 'GET', handler: () => detail20,
    })
    registerEndpoint('/api/cooking-logs/20', {
      method: 'PUT',
      handler: async (event) => {
        sent = await readBody(event)
        return { ...detail20, cookedOn: '2026-12-04', note: '焦げた' }
      },
    })
    const wrapper = await mountAt(LogDetailPage, '/logs/20')
    await vi.waitFor(() => expect(wrapper.find('.costs').exists()).toBe(true))

    await wrapper.findAll('.menu-list button').find(b => b.text() === '編集')!.trigger('click')
    await wrapper.find('#edit-cooked-on').setValue('2026-12-04')
    await wrapper.find('#edit-note').setValue('焦げた')
    await wrapper.find('.edit-form').trigger('submit')

    await vi.waitFor(() => expect(wrapper.find('.meta').text()).toBe('12月4日（金）に作った'))
    expect(sent).toEqual({ cookedOn: '2026-12-04', note: '焦げた' })
  })

  it('削除の確認で、買ったものは買い物の記録に残ると伝える', async () => {
    registerEndpoint('/api/cooking-logs/20', { method: 'GET', handler: () => detail20 })
    const remove = vi.fn((event: Parameters<typeof setResponseStatus>[0]) => {
      setResponseStatus(event, 204)
      return null
    })
    registerEndpoint('/api/cooking-logs/20', { method: 'DELETE', handler: remove })
    const wrapper = await mountAt(LogDetailPage, '/logs/20')
    await vi.waitFor(() => expect(wrapper.find('.costs').exists()).toBe(true))

    await wrapper.find('.menu-list .danger').trigger('click')
    expect(wrapper.find('dialog.confirm').text()).toContain('この記録のために買ったものは、買い物の記録に残ります')
    await wrapper.find('dialog.confirm .danger').trigger('click')

    await vi.waitFor(() => expect(useRouter().currentRoute.value.path).toBe('/logs'))
    expect(remove).toHaveBeenCalled()
  })
})
