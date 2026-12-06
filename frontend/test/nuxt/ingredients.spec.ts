import { beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises } from '@vue/test-utils'
import { mountSuspended, registerEndpoint } from '@nuxt/test-utils/runtime'
import { readBody, setResponseStatus } from 'h3'
import IngredientsPage from '~/pages/ingredients.vue'
import type { Ingredient, IngredientInput } from '~/composables/useIngredients'

const egg: Ingredient = { id: 1, name: '卵', purchaseQuantity: 10, unit: '個', purchasePrice: 250, unitPrice: 25 }
const milk: Ingredient = { id: 2, name: '牛乳', purchaseQuantity: 1000, unit: 'ml', purchasePrice: 230, unitPrice: 0.23 }
const onion: Ingredient = { id: 3, name: 'たまねぎ', purchaseQuantity: 3, unit: '個', purchasePrice: 198, unitPrice: 66 }

// 偽のサーバー。一覧（GET）は、登録・削除のあとの中身を返す
function fakeServer(initial: Ingredient[]) {
  const server = { items: [...initial], posted: [] as IngredientInput[], putBodies: [] as IngredientInput[], deletedIds: [] as number[] }
  registerEndpoint('/api/ingredients', { method: 'GET', handler: () => server.items })
  registerEndpoint('/api/ingredients', {
    method: 'POST',
    handler: async (event) => {
      const body = await readBody<IngredientInput>(event)
      server.posted.push(body)
      const created = { id: 10, ...body, unitPrice: body.purchasePrice / body.purchaseQuantity }
      server.items = [...server.items, created]
      setResponseStatus(event, 201)
      return created
    },
  })
  registerEndpoint('/api/ingredients/1', {
    method: 'PUT',
    handler: async (event) => {
      const body = await readBody<IngredientInput>(event)
      server.putBodies.push(body)
      return { id: 1, ...body, unitPrice: body.purchasePrice / body.purchaseQuantity }
    },
  })
  registerEndpoint('/api/ingredients/1', {
    method: 'DELETE',
    handler: (event) => {
      server.deletedIds.push(1)
      server.items = server.items.filter(item => item.id !== 1)
      setResponseStatus(event, 204)
      return null
    },
  })
  return server
}

async function mountPage() {
  const wrapper = await mountSuspended(IngredientsPage)
  await vi.waitFor(() => expect(wrapper.find('.skeletons').exists()).toBe(false))
  return wrapper
}

async function fillForm(wrapper: Awaited<ReturnType<typeof mountSuspended>>, values: Record<string, string>) {
  for (const [id, value] of Object.entries(values)) {
    await wrapper.find(`#${id}`).setValue(value)
  }
}

describe('S-05 食材', () => {
  beforeEach(() => {
    useToast().message.value = ''
  })

  it('食材を、量・値段・1単位あたりの値段と一緒に並べる', async () => {
    fakeServer([egg, milk])
    const wrapper = await mountPage()

    const items = wrapper.findAll('.item').map(item => item.text())
    expect(items[0]).toContain('卵')
    expect(items[0]).toContain('10個 250円')
    expect(items[0]).toContain('1個あたり 25円')
    expect(items[1]).toContain('1,000ml 230円')
    expect(items[1]).toContain('1mlあたり 0.23円')
  })

  it('名前で探せる。カタカナで入れても、ひらがなの食材が見つかる', async () => {
    fakeServer([egg, milk, onion])
    const wrapper = await mountPage()

    await wrapper.find('#ingredient-search').setValue('タマ')

    const names = wrapper.findAll('.item .name').map(name => name.text())
    expect(names).toEqual(['たまねぎ'])
  })

  it('食材がなければ、説明と登録のボタンを出す', async () => {
    fakeServer([])
    const wrapper = await mountPage()

    expect(wrapper.text()).toContain('まだ食材がありません')
    expect(wrapper.text()).toContain('食材を登録する')
  })

  it('読み込みに失敗したら、エラーの帯と再読み込みのボタンを出す', async () => {
    registerEndpoint('/api/ingredients', {
      method: 'GET',
      handler: (event) => {
        setResponseStatus(event, 500)
        return { code: 'INTERNAL_ERROR', message: 'サーバーでエラーが起きました' }
      },
    })
    const wrapper = await mountPage()

    expect(wrapper.find('.error-band').text()).toContain('通信に失敗しました')
    expect(wrapper.find('.error-band button').text()).toBe('再読み込み')
  })

  it('＋ から登録すると、送った内容が一覧に加わり、「保存しました」と出す', async () => {
    const server = fakeServer([egg])
    const wrapper = await mountPage()

    await wrapper.find('.fab').trigger('click')
    await fillForm(wrapper, { name: ' 牛乳 ', purchaseQuantity: '1000', unit: 'ml', purchasePrice: '230' })
    await wrapper.find('.ingredient-form').trigger('submit')
    await vi.waitFor(() => expect(wrapper.findAll('.item')).toHaveLength(2))

    expect(server.posted).toEqual([{ name: '牛乳', purchaseQuantity: 1000, unit: 'ml', purchasePrice: 230 }])
    expect(useToast().message.value).toBe('保存しました')
  })

  it('何も入れずに保存すると、入力欄の下にエラーを出し、送らない', async () => {
    const server = fakeServer([egg])
    const wrapper = await mountPage()

    await wrapper.find('.fab').trigger('click')
    await wrapper.find('.ingredient-form').trigger('submit')
    await flushPromises()

    expect(wrapper.find('#name-error').text()).toBe('食材の名前を入力してください')
    expect(wrapper.find('#purchaseQuantity-error').text()).toBe('買った量を入力してください')
    expect(wrapper.find('#unit-error').text()).toBe('単位を入力してください')
    expect(wrapper.find('#purchasePrice-error').text()).toBe('値段を入力してください')
    expect(server.posted).toEqual([])
  })

  it('量の小数3桁と、値段の小数は、送る前に止める', async () => {
    fakeServer([egg])
    const wrapper = await mountPage()

    await wrapper.find('.fab').trigger('click')
    await fillForm(wrapper, { name: '砂糖', purchaseQuantity: '0.555', unit: 'kg', purchasePrice: '1.5' })
    await wrapper.find('.ingredient-form').trigger('submit')

    expect(wrapper.find('#purchaseQuantity-error').text()).toBe('買った量は小数2桁までにしてください')
    expect(wrapper.find('#purchasePrice-error').text()).toBe('値段は0〜9,999,999円の整数にしてください')
  })

  it('同じ名前の食材があれば（409）、名前の欄の下に出す', async () => {
    fakeServer([egg])
    registerEndpoint('/api/ingredients', {
      method: 'POST',
      handler: (event) => {
        setResponseStatus(event, 409)
        return {
          code: 'CONFLICT',
          message: '同じ名前の食材があります',
          fieldErrors: [{ field: 'name', message: '同じ名前の食材があります' }],
        }
      },
    })
    const wrapper = await mountPage()

    await wrapper.find('.fab').trigger('click')
    await fillForm(wrapper, { name: '卵', purchaseQuantity: '6', unit: '個', purchasePrice: '200' })
    await wrapper.find('.ingredient-form').trigger('submit')
    await vi.waitFor(() => expect(wrapper.find('#name-error').exists()).toBe(true))

    expect(wrapper.find('#name-error').text()).toBe('同じ名前の食材があります')
  })

  it('食材を押すと、今の値が入った編集のフォームを開き、値段を変えると注意を出す', async () => {
    const server = fakeServer([egg])
    const wrapper = await mountPage()

    await wrapper.find('.item').trigger('click')
    expect((wrapper.find('#name').element as HTMLInputElement).value).toBe('卵')
    expect(wrapper.find('#price-note').exists()).toBe(false)

    await wrapper.find('#purchasePrice').setValue('300')
    expect(wrapper.find('#price-note').text()).toContain('この食材を使うレシピの費用が変わります')

    await wrapper.find('.ingredient-form').trigger('submit')
    await vi.waitFor(() => expect(server.putBodies).toHaveLength(1))
    expect(server.putBodies[0]).toEqual({ name: '卵', purchaseQuantity: 10, unit: '個', purchasePrice: 300 })
  })

  it('レシピで使われている食材は消せず、使っているレシピを出す', async () => {
    fakeServer([egg])
    registerEndpoint('/api/ingredients/1', {
      method: 'DELETE',
      handler: (event) => {
        setResponseStatus(event, 409)
        return {
          code: 'CONFLICT',
          message: 'この食材はレシピで使われているため削除できません',
          recipes: [{ id: 5, name: 'オムライス' }, { id: 6, name: 'プリン' }],
        }
      },
    })
    const wrapper = await mountPage()

    await wrapper.find('.item').trigger('click')
    await wrapper.find('.ingredient-form .delete').trigger('click')
    await wrapper.find('.confirm .danger').trigger('click')
    await vi.waitFor(() => expect(wrapper.find('.delete-error').exists()).toBe(true))

    expect(wrapper.find('.delete-error p').text()).toBe('この食材は次のレシピで使われているため削除できません')
    const links = wrapper.findAll('.delete-error a')
    expect(links.map(link => link.text())).toEqual(['オムライス', 'プリン'])
    expect(links[0]!.attributes('href')).toBe('/recipes/5')
  })

  it('削除は、確認で「削除する」を押したときだけ行う', async () => {
    const server = fakeServer([egg, milk])
    const wrapper = await mountPage()

    await wrapper.find('.item').trigger('click')
    await wrapper.find('.ingredient-form .delete').trigger('click')
    expect(wrapper.find('.confirm').text()).toContain('『卵』を削除しますか？')

    await wrapper.find('.confirm .cancel').trigger('click')
    expect(server.deletedIds).toEqual([])

    await wrapper.find('.ingredient-form .delete').trigger('click')
    await wrapper.find('.confirm .danger').trigger('click')
    await vi.waitFor(() => expect(wrapper.findAll('.item')).toHaveLength(1))

    expect(server.deletedIds).toEqual([1])
    expect(useToast().message.value).toBe('削除しました')
  })
})
