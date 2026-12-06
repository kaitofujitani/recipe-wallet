import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { mountSuspended, registerEndpoint } from '@nuxt/test-utils/runtime'
import { getQuery, setResponseStatus } from 'h3'
import SearchPage from '~/pages/search.vue'
import type { Ingredient } from '~/composables/useIngredients'
import type { RecipeMatch } from '~/composables/useRecipes'

const egg: Ingredient = { id: 3, name: '卵', purchaseQuantity: 10, unit: '個', purchasePrice: 250, unitPrice: 25 }
const onion: Ingredient = { id: 8, name: '玉ねぎ', purchaseQuantity: 3, unit: '個', purchasePrice: 150, unitPrice: 50 }
const milk: Ingredient = { id: 12, name: 'ミルク', purchaseQuantity: 1000, unit: 'ml', purchasePrice: 230, unitPrice: 0.23 }

const tamagoyaki: RecipeMatch = { id: 1, name: '卵焼き', costPerServing: 25, totalIngredients: 1, missingCount: 0, missing: [] }
const omurice: RecipeMatch = {
  id: 5, name: 'オムライス', costPerServing: 90, totalIngredients: 3, missingCount: 2,
  missing: [{ ingredientId: 9, name: 'ケチャップ' }, { ingredientId: 10, name: 'ごはん' }],
}

const mounted: { unmount: () => void }[] = []
async function mountPage() {
  const wrapper = await mountSuspended(SearchPage, { route: '/search' })
  mounted.push(wrapper)
  return wrapper
}

// サーバーに聞いた ingredientIds を覚えておく
let searched: string[] = []

beforeEach(() => {
  useAuth().user.value = { id: 1, username: 'taro' }
  sessionStorage.clear()
  searched = []
  registerEndpoint('/api/ingredients', () => [egg, onion, milk])
  registerEndpoint('/api/recipes/by-ingredients', (event) => {
    const ids = String(getQuery(event).ingredientIds)
    searched.push(ids)
    return ids === '3' ? [tamagoyaki, omurice] : [omurice]
  })
})

afterEach(() => {
  mounted.splice(0).forEach(wrapper => wrapper.unmount())
})

function chip(wrapper: Awaited<ReturnType<typeof mountPage>>, name: string) {
  return wrapper.findAll('.chip').find(button => button.text().includes(name))!
}

describe('S-06 家にある食材から探す', () => {
  it('はじめは食材を並べるだけで、サーバーには聞かない', async () => {
    const wrapper = await mountPage()
    await vi.waitFor(() => expect(wrapper.findAll('.chip')).toHaveLength(3))

    expect(wrapper.text()).toContain('食材を選ぶと、作れるレシピが出ます')
    expect(searched).toEqual([])
  })

  it('食材を押すと選んだ印が付き、作れるレシピを出す。足りない材料が 0 なら「すぐ作れる！」', async () => {
    const wrapper = await mountPage()
    await vi.waitFor(() => expect(wrapper.findAll('.chip')).toHaveLength(3))

    await chip(wrapper, '卵').trigger('click')
    await vi.waitFor(() => expect(wrapper.findAll('.item')).toHaveLength(2))

    expect(chip(wrapper, '卵').attributes('aria-pressed')).toBe('true')
    expect(searched).toEqual(['3'])
    expect(wrapper.find('h2').text()).toBe('作れるレシピ（2件）')
    const [first, second] = wrapper.findAll('.item')
    expect(first!.text()).toContain('卵焼き')
    expect(first!.find('.badge.ready').text()).toBe('すぐ作れる！')
    expect(first!.attributes('href')).toBe('/recipes/1')
    expect(second!.text()).toContain('足りない: 2つ')
    expect(second!.find('.missing').text()).toBe('ケチャップ、ごはん')
    expect(second!.text()).toContain('1人分 90円')
  })

  it('もう一度押すと外れる。全部外すと結果も消える', async () => {
    const wrapper = await mountPage()
    await vi.waitFor(() => expect(wrapper.findAll('.chip')).toHaveLength(3))
    await chip(wrapper, '卵').trigger('click')
    await chip(wrapper, '玉ねぎ').trigger('click')
    await vi.waitFor(() => expect(searched.at(-1)).toBe('3,8'))

    await chip(wrapper, '卵').trigger('click')
    await vi.waitFor(() => expect(searched.at(-1)).toBe('8'))
    expect(chip(wrapper, '卵').attributes('aria-pressed')).toBe('false')

    await wrapper.find('.clear').trigger('click')
    await vi.waitFor(() => expect(wrapper.text()).toContain('食材を選ぶと、作れるレシピが出ます'))
    expect(wrapper.findAll('.item')).toHaveLength(0)
  })

  it('選んだ食材は、画面を出て戻ってきても覚えている。消された食材は外す', async () => {
    sessionStorage.setItem('search.ingredientIds', JSON.stringify([3, 999]))

    const wrapper = await mountPage()
    await vi.waitFor(() => expect(wrapper.findAll('.item')).toHaveLength(2))

    expect(chip(wrapper, '卵').attributes('aria-pressed')).toBe('true')
    expect(searched).toEqual(['3'])
    expect(JSON.parse(sessionStorage.getItem('search.ingredientIds')!)).toEqual([3])
  })

  it('食材の名前で絞り込める（カタカナで入れても、ひらがなが見つかる）', async () => {
    registerEndpoint('/api/ingredients', () => [egg, { ...onion, name: 'たまねぎ' }, milk])
    const wrapper = await mountPage()
    await vi.waitFor(() => expect(wrapper.findAll('.chip')).toHaveLength(3))

    await wrapper.find('#ingredient-filter').setValue('タマ')
    expect(wrapper.findAll('.chip').map(button => button.text())).toEqual(['たまねぎ'])
  })

  it('選んだ食材を使うレシピがなければ、そう伝える', async () => {
    registerEndpoint('/api/recipes/by-ingredients', () => [])
    const wrapper = await mountPage()
    await vi.waitFor(() => expect(wrapper.findAll('.chip')).toHaveLength(3))

    await chip(wrapper, 'ミルク').trigger('click')
    await vi.waitFor(() => expect(wrapper.text()).toContain('選んだ食材を使うレシピはありません'))
  })

  it('食材がまだなければ、食材の登録を案内する', async () => {
    registerEndpoint('/api/ingredients', () => [])
    const wrapper = await mountPage()
    await vi.waitFor(() => expect(wrapper.text()).toContain('まずは食材を登録しましょう'))
    expect(wrapper.find('a.primary').attributes('href')).toBe('/ingredients')
  })

  it('探すのに失敗したら、エラーと再読み込みのボタンを出す', async () => {
    registerEndpoint('/api/recipes/by-ingredients', (event) => {
      setResponseStatus(event, 500)
      return { code: 'INTERNAL_ERROR', message: 'サーバーでエラーが起きました' }
    })
    const wrapper = await mountPage()
    await vi.waitFor(() => expect(wrapper.findAll('.chip')).toHaveLength(3))

    await chip(wrapper, '卵').trigger('click')
    await vi.waitFor(() => expect(wrapper.find('[role=alert]').text()).toContain('通信に失敗しました'))
  })
})
