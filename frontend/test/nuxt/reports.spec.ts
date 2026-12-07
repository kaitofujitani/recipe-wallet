import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import type { VueWrapper } from '@vue/test-utils'
import { mountSuspended, registerEndpoint } from '@nuxt/test-utils/runtime'
import { getQuery } from 'h3'
import ReportsPage from '~/pages/reports.vue'
import type { MonthlyReport } from '~/composables/useReports'

// 月ごとに、決まった金額を返す偽のサーバー（from〜to の月をすべて返す）
function report(month: string): MonthlyReport {
  if (month === '2026-12') return { month, total: 1800, forCooking: 800, other: 1000 }
  if (month === '2026-11') return { month, total: 32000, forCooking: 12000, other: 20000 }
  return { month, total: 0, forCooking: 0, other: 0 }
}

let requests: { from: string, to: string }[] = []

const mounted: VueWrapper[] = []
async function mountPage(route = '/reports') {
  // グラフ（canvas）はテストの環境では描けないので、置き換えて、渡した値と select だけを確かめる
  const wrapper = await mountSuspended(ReportsPage, { route, global: { stubs: { MonthlyChart: true } } })
  mounted.push(wrapper)
  await vi.waitFor(() => expect(wrapper.find('.summary').exists()).toBe(true))
  return wrapper
}

beforeEach(() => {
  useAuth().user.value = { id: 1, username: 'taro' }
  vi.useFakeTimers({ toFake: ['Date'] })
  vi.setSystemTime(new Date(2026, 11, 6, 8, 0))
  requests = []
  registerEndpoint('/api/reports/monthly', (event) => {
    const { from, to } = getQuery(event) as { from: string, to: string }
    requests.push({ from, to })
    const months: string[] = []
    for (let month = from; month <= to; month = shiftMonth(month, 1)) months.push(month)
    return months.map(report)
  })
})

afterEach(() => {
  mounted.splice(0).forEach(wrapper => wrapper.unmount())
  vi.useRealTimers()
})

describe('S-09 食費', () => {
  it('今月の食費と内訳を大きく出す（要件定義書 T-10: 1,800円）', async () => {
    const wrapper = await mountPage()

    expect(requests).toEqual([{ from: '2026-07', to: '2026-12' }])
    expect(wrapper.find('.summary-label').text()).toBe('2026年12月の食費')
    expect(wrapper.find('.summary-total').text()).toBe('1,800円')
    expect(wrapper.find('.summary-breakdown').text()).toContain('料理のため 800円')
    expect(wrapper.find('.summary-breakdown').text()).toContain('それ以外 1,000円')
  })

  it('グラフに6か月分を渡し、同じ数字を表にも出す（色だけで区別しない）', async () => {
    const wrapper = await mountPage()

    const chart = wrapper.findComponent({ name: 'MonthlyChart' })
    expect(chart.props('rows')).toHaveLength(6)
    expect(chart.props('selected')).toBe('2026-12')
    expect(wrapper.find('.legend').text()).toContain('料理のため')
    expect(wrapper.find('.legend').text()).toContain('それ以外')
    const firstRow = wrapper.findAll('.table tbody tr')[0]!.findAll('th, td').map(cell => cell.text())
    expect(firstRow).toEqual(['2026年12月', '800円', '1,000円', '1,800円'])
  })

  it('グラフの棒を押すと、その月を選び、上の表示も変わる。グラフの期間は動かない', async () => {
    const wrapper = await mountPage()

    wrapper.findComponent({ name: 'MonthlyChart' }).vm.$emit('select', '2026-11')
    await vi.waitFor(() => expect(wrapper.find('.summary-total').text()).toBe('32,000円'))

    expect(useRouter().currentRoute.value.query.month).toBe('2026-11')
    expect(requests).toHaveLength(1)
  })

  it('表の月を押しても選べる（キーボードでも使える）', async () => {
    const wrapper = await mountPage()

    const button = wrapper.findAll('.table tbody button').find(b => b.text() === '2026年11月')!
    await button.trigger('click')
    await vi.waitFor(() => expect(wrapper.find('.summary-label').text()).toBe('2026年11月の食費'))
    expect(button.attributes('aria-pressed')).toBe('true')
  })

  it('今月より先には進めない', async () => {
    const wrapper = await mountPage()
    expect(wrapper.find('[aria-label="次の月"]').attributes('disabled')).toBeDefined()
  })

  it('URL の月を開くと、その月までの6か月を出す', async () => {
    const wrapper = await mountPage('/reports?month=2026-07')

    expect(requests).toEqual([{ from: '2026-02', to: '2026-07' }])
    expect(wrapper.find('[aria-label="次の月"]').attributes('disabled')).toBeUndefined()
  })

  it('‹ でグラフの期間より前に出ると、期間をずらして読み直す', async () => {
    const wrapper = await mountPage()
    // グラフのいちばん左（7月）を選んでから、‹ で6月に移る
    wrapper.findComponent({ name: 'MonthlyChart' }).vm.$emit('select', '2026-07')
    await vi.waitFor(() => expect(wrapper.find('.summary-label').text()).toBe('2026年7月の食費'))
    expect(requests).toHaveLength(1)

    await wrapper.find('[aria-label="前の月"]').trigger('click')
    // 6月がいちばん左になるよう、1か月だけずらす（6月〜11月）
    await vi.waitFor(() => expect(requests.at(-1)).toEqual({ from: '2026-06', to: '2026-11' }))
    expect(wrapper.find('.summary-label').text()).toBe('2026年6月の食費')
  })

  it('期間に買い物がなければ、買い物の記録への案内を出す', async () => {
    registerEndpoint('/api/reports/monthly', () => ['2026-07', '2026-08', '2026-09', '2026-10', '2026-11', '2026-12']
      .map(month => ({ month, total: 0, forCooking: 0, other: 0 })))
    const wrapper = await mountPage()

    expect(wrapper.text()).toContain('この期間の買い物の記録はありません')
    expect(wrapper.find('.summary-total').text()).toBe('0円')
  })
})
