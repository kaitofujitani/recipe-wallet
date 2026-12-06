import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import type { VueWrapper } from '@vue/test-utils'
import { mountSuspended, registerEndpoint } from '@nuxt/test-utils/runtime'
import { readBody, setResponseStatus } from 'h3'
import RecipeForm from '~/components/RecipeForm.vue'
import type { Ingredient, IngredientInput } from '~/composables/useIngredients'
import type { RecipeDetail, RecipeInput } from '~/composables/useRecipes'

const egg: Ingredient = { id: 3, name: '卵', purchaseQuantity: 10, unit: '個', purchasePrice: 250, unitPrice: 25 }
const onion: Ingredient = { id: 8, name: '玉ねぎ', purchaseQuantity: 3, unit: '個', purchasePrice: 150, unitPrice: 50 }
const ketchup: Ingredient = { id: 9, name: 'ケチャップ', purchaseQuantity: 500, unit: 'g', purchasePrice: 500, unitPrice: 1 }

type Wrapper = VueWrapper
const mounted: Wrapper[] = []

beforeEach(() => {
  useAuth().user.value = { id: 1, username: 'taro' }
  registerEndpoint('/api/ingredients', { method: 'GET', handler: () => [egg, onion, ketchup] })
})

afterEach(() => {
  mounted.splice(0).forEach(wrapper => wrapper.unmount())
})

async function mountForm(props: { recipe: RecipeDetail | null, submit: (input: RecipeInput) => Promise<void> }) {
  const wrapper = await mountSuspended(RecipeForm, { props, route: '/recipes/new' })
  mounted.push(wrapper)
  await vi.waitFor(() => expect(wrapper.find('.recipe-form').exists()).toBe(true))
  return wrapper
}

async function pick(wrapper: Wrapper, name: string) {
  await wrapper.find('.add-ingredient').trigger('click')
  const button = wrapper.findAll('.picker-list button').find(item => item.text().startsWith(name))
  if (!button) throw new Error(`${name} が選べません`)
  await button.trigger('click')
}

const rowNames = (wrapper: Wrapper) => wrapper.findAll('.row-name').map(row => row.text())

describe('S-04 レシピの登録・編集', () => {
  it('材料を選んで量を入れると、費用の目安を計算し直す', async () => {
    const wrapper = await mountForm({ recipe: null, submit: vi.fn() })

    await pick(wrapper, '卵')
    await wrapper.find('.row-quantity').setValue('2')

    expect(wrapper.find('.estimate').text()).toBe('費用の目安: 全体 50円 ・ 1人分 25円')

    await wrapper.findAll('.stepper button')[0]!.trigger('click')
    expect(wrapper.find('#servings').element).toHaveProperty('value', '1')
    expect(wrapper.find('.estimate').text()).toBe('費用の目安: 全体 50円 ・ 1人分 50円')
  })

  it('選んだ食材は、材料を選ぶ一覧から外れる', async () => {
    const wrapper = await mountForm({ recipe: null, submit: vi.fn() })

    await pick(wrapper, '卵')
    await wrapper.find('.add-ingredient').trigger('click')

    expect(wrapper.findAll('.picker-list button').map(item => item.text())).not.toContain('卵個')
    expect(wrapper.findAll('.picker-list button')).toHaveLength(2)
  })

  it('↑ ↓ で並べ替え、× で外せる', async () => {
    const wrapper = await mountForm({ recipe: null, submit: vi.fn() })
    await pick(wrapper, '卵')
    await pick(wrapper, '玉ねぎ')
    await pick(wrapper, 'ケチャップ')

    await wrapper.find('[aria-label="ケチャップを上へ"]').trigger('click')
    expect(rowNames(wrapper)).toEqual(['卵', 'ケチャップ', '玉ねぎ'])
    expect(wrapper.find('[aria-label="卵を上へ"]').attributes('disabled')).toBeDefined()

    await wrapper.find('[aria-label="卵を外す"]').trigger('click')
    expect(rowNames(wrapper)).toEqual(['ケチャップ', '玉ねぎ'])
  })

  it('保存すると、材料を並べた順に送る', async () => {
    const submit = vi.fn().mockResolvedValue(undefined)
    const wrapper = await mountForm({ recipe: null, submit })

    await wrapper.find('#recipe-name').setValue(' オムライス ')
    await wrapper.findAll('.choices button').find(button => button.text() === 'お菓子')!.trigger('click')
    await pick(wrapper, '玉ねぎ')
    await pick(wrapper, '卵')
    const quantities = wrapper.findAll('.row-quantity')
    await quantities[0]!.setValue('1')
    await quantities[1]!.setValue('0.5')
    await wrapper.find('.recipe-form').trigger('submit')

    expect(submit).toHaveBeenCalledWith({
      name: 'オムライス',
      category: 'sweets',
      servings: 2,
      instructions: '',
      ingredients: [{ ingredientId: 8, quantity: 1 }, { ingredientId: 3, quantity: 0.5 }],
    })
  })

  it('入力に誤りがあれば送らず、それぞれの欄の下にエラーを出す', async () => {
    const submit = vi.fn()
    const wrapper = await mountForm({ recipe: null, submit })

    await wrapper.find('.recipe-form').trigger('submit')
    expect(wrapper.find('#recipe-name-error').text()).toBe('料理名を入力してください')
    expect(wrapper.text()).toContain('材料を1つ以上入れてください')

    await pick(wrapper, '卵')
    await wrapper.find('.row-quantity').setValue('0.555')
    await wrapper.find('.recipe-form').trigger('submit')
    expect(wrapper.find('.row-error').text()).toBe('使う量は小数2桁までにしてください')
    expect(submit).not.toHaveBeenCalled()
  })

  it('サーバーが返した量のエラー（ingredients[1].quantity）を、その行の下に出す', async () => {
    const submit = vi.fn().mockRejectedValue(new ApiError(400, 'VALIDATION_ERROR', '入力に誤りがあります', [
      { field: 'ingredients[1].quantity', message: '使う量は0より大きく、99,999,999.99以下の数にしてください' },
    ]))
    const wrapper = await mountForm({ recipe: null, submit })
    await wrapper.find('#recipe-name').setValue('オムライス')
    await pick(wrapper, '卵')
    await pick(wrapper, '玉ねぎ')
    const quantities = wrapper.findAll('.row-quantity')
    await quantities[0]!.setValue('1')
    await quantities[1]!.setValue('1')

    await wrapper.find('.recipe-form').trigger('submit')
    await vi.waitFor(() => expect(wrapper.findAll('.row-error')).toHaveLength(1))

    const rows = wrapper.findAll('.row')
    expect(rows[1]!.find('.row-error').text()).toBe('使う量は0より大きく、99,999,999.99以下の数にしてください')
  })

  it('一覧にない食材は、その場で登録して材料に加えられる', async () => {
    const posted: IngredientInput[] = []
    registerEndpoint('/api/ingredients', {
      method: 'POST',
      handler: async (event) => {
        const body = await readBody<IngredientInput>(event)
        posted.push(body)
        setResponseStatus(event, 201)
        return { id: 20, ...body, unitPrice: body.purchasePrice / body.purchaseQuantity }
      },
    })
    const wrapper = await mountForm({ recipe: null, submit: vi.fn() })

    await wrapper.find('.add-ingredient').trigger('click')
    await wrapper.find('.picker-new').trigger('click')
    await wrapper.find('#new-ingredient-name').setValue('バター')
    await wrapper.find('#new-ingredient-purchaseQuantity').setValue('200')
    await wrapper.find('#new-ingredient-unit').setValue('g')
    await wrapper.find('#new-ingredient-purchasePrice').setValue('400')
    await wrapper.find('.ingredient-form').trigger('submit')

    await vi.waitFor(() => expect(rowNames(wrapper)).toEqual(['バター']))
    expect(posted).toEqual([{ name: 'バター', purchaseQuantity: 200, unit: 'g', purchasePrice: 400 }])
  })

  it('編集のときは、今のレシピの値と材料を並び順のまま入れておく', async () => {
    const recipe: RecipeDetail = {
      id: 5, name: 'オムライス', category: 'dish', servings: 3, totalCost: 150, costPerServing: 50, instructions: '焼く',
      ingredients: [
        { ingredientId: 8, name: '玉ねぎ', quantity: 1, unit: '個', cost: 50 },
        { ingredientId: 3, name: '卵', quantity: 4, unit: '個', cost: 100 },
      ],
    }
    const wrapper = await mountForm({ recipe, submit: vi.fn() })

    expect(wrapper.find('#recipe-name').element).toHaveProperty('value', 'オムライス')
    expect(wrapper.find('#servings').element).toHaveProperty('value', '3')
    expect(rowNames(wrapper)).toEqual(['玉ねぎ', '卵'])
    expect(wrapper.find('.estimate').text()).toBe('費用の目安: 全体 150円 ・ 1人分 50円')
  })
})
