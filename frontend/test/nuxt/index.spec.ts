import { describe, expect, it, vi } from 'vitest'
import { registerEndpoint } from '@nuxt/test-utils/runtime'

describe('最初の画面（/）', () => {
  it('ログインしていれば、レシピ一覧に移る', async () => {
    useAuth().user.value = { id: 1, username: 'taro' }
    registerEndpoint('/api/recipes', () => [])
    registerEndpoint('/api/ingredients', () => [])

    const router = useRouter()
    await router.push('/')

    await vi.waitFor(() => expect(router.currentRoute.value.path).toBe('/recipes'))
  })
})
