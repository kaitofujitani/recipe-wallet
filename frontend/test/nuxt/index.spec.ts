import { describe, expect, it } from 'vitest'
import { flushPromises } from '@vue/test-utils'
import { mountSuspended, registerEndpoint } from '@nuxt/test-utils/runtime'
import IndexPage from '~/pages/index.vue'

describe('トップページ（土台の確認用）', () => {
  it('サーバーが動いていれば「つながりました」と表示する', async () => {
    registerEndpoint('/api/health', () => ({ status: 'UP' }))

    const wrapper = await mountSuspended(IndexPage)
    await flushPromises()

    expect(wrapper.text()).toContain('サーバーにつながりました')
  })

  it('サーバーがエラーを返せば「つながりません」と表示する', async () => {
    registerEndpoint('/api/health', () => {
      throw createError({ statusCode: 503 })
    })

    const wrapper = await mountSuspended(IndexPage)
    await flushPromises()

    expect(wrapper.text()).toContain('サーバーにつながりません')
  })
})
