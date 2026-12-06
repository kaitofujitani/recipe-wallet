import { describe, expect, it } from 'vitest'
import { mountSuspended } from '@nuxt/test-utils/runtime'
import IndexPage from '~/pages/index.vue'

describe('ログインしたあとの最初の画面', () => {
  it('ログイン中のユーザー名を表示する', async () => {
    useAuth().user.value = { id: 1, username: 'taro' }

    const wrapper = await mountSuspended(IndexPage)

    expect(wrapper.text()).toContain('ようこそ、taro さん')
  })
})
