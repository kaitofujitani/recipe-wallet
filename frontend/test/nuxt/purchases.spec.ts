import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import type { VueWrapper } from '@vue/test-utils'
import { mountSuspended, registerEndpoint } from '@nuxt/test-utils/runtime'
import { getQuery, readBody, setResponseStatus } from 'h3'
import PurchasesPage from '~/pages/purchases.vue'
import LogsPage from '~/pages/logs/index.vue'
import TabBar from '~/components/TabBar.vue'
import type { Purchase, PurchaseInput } from '~/composables/usePurchases'

const chicken: Purchase = {
  id: 31, purchasedOn: '2026-12-05', store: '近所のスーパー', itemName: '鶏もも肉', amount: 500, memo: null,
  cookingLogId: 20, recipeName: 'オムライス',
}
const bulk: Purchase = {
  id: 33, purchasedOn: '2026-12-06', store: null, itemName: 'まとめ買い', amount: 1000, memo: null, cookingLogId: null, recipeName: null,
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

async function mountList(purchases: Purchase[] = [bulk, chicken]) {
  registerEndpoint('/api/purchases', { method: 'GET', handler: () => purchases })
  const wrapper = await mountAt(PurchasesPage, '/purchases')
  await vi.waitFor(() => expect(wrapper.find('.empty, .item').exists()).toBe(true))
  return wrapper
}

describe('S-08 記録（買い物の記録の一覧）', () => {
  it('今月の買い物を日付ごとに並べ、料理のために買ったものには料理名を付ける（要件定義書 T-09）', async () => {
    const months: unknown[] = []
    registerEndpoint('/api/purchases', {
      method: 'GET',
      handler: (event) => {
        months.push(getQuery(event).month)
        return [bulk, chicken]
      },
    })
    const wrapper = await mountAt(PurchasesPage, '/purchases')
    await vi.waitFor(() => expect(wrapper.findAll('.item')).toHaveLength(2))

    expect(months).toEqual(['2026-12'])
    expect(wrapper.findAll('.day h2').map(h => h.text())).toEqual(['12月6日（日）', '12月5日（土）'])
    const [first, second] = wrapper.findAll('.item')
    expect(first!.text()).toContain('まとめ買い')
    expect(first!.text()).toContain('1,000円')
    expect(first!.find('.recipe').exists()).toBe(false)
    expect(second!.find('.meta').text()).toContain('近所のスーパー')
    expect(second!.find('.recipe').text()).toBe('🍳 オムライス')
  })

  it('記録がない月は、そう伝える', async () => {
    const wrapper = await mountList([])
    expect(wrapper.text()).toContain('この月の買い物の記録はありません')
  })

  it('（＋）で、日付の初期値を今日にして記録する', async () => {
    let sent: PurchaseInput | undefined
    registerEndpoint('/api/purchases', {
      method: 'POST',
      handler: async (event) => {
        sent = await readBody(event)
        setResponseStatus(event, 201)
        return bulk
      },
    })
    const wrapper = await mountList([])

    await wrapper.find('.fab').trigger('click')
    expect(wrapper.find('#purchase-purchasedOn').element).toHaveProperty('value', '2026-12-06')
    await wrapper.find('#purchase-itemName').setValue(' まとめ買い ')
    await wrapper.find('#purchase-amount').setValue('1000')
    await wrapper.find('.purchase-form').trigger('submit')

    await vi.waitFor(() => expect(sent).toEqual({
      purchasedOn: '2026-12-06', itemName: 'まとめ買い', store: '', amount: 1000, memo: '', cookingLogId: null,
    }))
  })

  it('品名と金額がなければ、送らずにエラーを出す', async () => {
    const post = vi.fn(() => bulk)
    registerEndpoint('/api/purchases', { method: 'POST', handler: post })
    const wrapper = await mountList([])

    await wrapper.find('.fab').trigger('click')
    await wrapper.find('.purchase-form').trigger('submit')

    expect(wrapper.find('#purchase-itemName-error').text()).toBe('品名を入力してください')
    expect(wrapper.find('#purchase-amount-error').text()).toBe('金額を入力してください')
    expect(post).not.toHaveBeenCalled()
  })

  it('記録を押すと編集でき、作った記録との結びつきはそのまま送る', async () => {
    let sent: PurchaseInput | undefined
    registerEndpoint('/api/purchases/31', {
      method: 'PUT',
      handler: async (event) => {
        sent = await readBody(event)
        return { ...chicken, amount: 450 }
      },
    })
    const wrapper = await mountList()

    await wrapper.findAll('.item')[1]!.trigger('click')
    expect(wrapper.find('.purchase-form').text()).toContain('『オムライス』のために買ったもの')
    await wrapper.find('#purchase-amount').setValue('450')
    await wrapper.find('.purchase-form').trigger('submit')

    await vi.waitFor(() => expect(sent).toMatchObject({ itemName: '鶏もも肉', amount: 450, cookingLogId: 20 }))
  })

  it('作った記録のために買ったものを消すときは、「買った額」からも外れると伝える', async () => {
    const remove = vi.fn((event: Parameters<typeof setResponseStatus>[0]) => {
      setResponseStatus(event, 204)
      return null
    })
    registerEndpoint('/api/purchases/31', { method: 'DELETE', handler: remove })
    const wrapper = await mountList()

    await wrapper.findAll('.item')[1]!.trigger('click')
    await wrapper.find('.purchase-form .delete').trigger('click')
    expect(wrapper.find('dialog.confirm').text()).toContain('『鶏もも肉』を削除しますか？『オムライス』の作った記録の「買った額」からも外れます')
    await wrapper.find('dialog.confirm .danger').trigger('click')

    await vi.waitFor(() => expect(remove).toHaveBeenCalled())
  })
})

describe('記録の「作った ／ 買い物」の切り替えと、下のタブ', () => {
  it('見ている月を持ったまま、作った記録と買い物の記録を行き来できる', async () => {
    registerEndpoint('/api/cooking-logs', () => [])
    const wrapper = await mountAt(LogsPage, '/logs?month=2026-11')
    await vi.waitFor(() => expect(wrapper.find('.empty').exists()).toBe(true))

    const links = wrapper.findAll('.record-tabs a')
    expect(links.map(link => link.text())).toEqual(['作った', '買い物'])
    expect(links[0]!.attributes('aria-current')).toBe('page')
    expect(links[1]!.attributes('href')).toBe('/purchases?month=2026-11')
  })

  it('買い物の記録を見ているときも、下のタブの「記録」が選ばれる', async () => {
    const wrapper = await mountAt(TabBar, '/purchases')
    const active = wrapper.findAll('.tab').find(tab => tab.attributes('aria-current') === 'page')
    expect(active?.text()).toContain('記録')
  })
})
