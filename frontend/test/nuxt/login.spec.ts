import { beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises } from '@vue/test-utils'
import { mountSuspended, registerEndpoint } from '@nuxt/test-utils/runtime'
import { getHeader, readBody, setResponseStatus } from 'h3'
import LoginPage from '~/pages/login.vue'

async function fillAndSubmit(wrapper: Awaited<ReturnType<typeof mountSuspended>>, username: string, password: string) {
  await wrapper.find('#username').setValue(username)
  await wrapper.find('#password').setValue(password)
  await wrapper.find('form').trigger('submit')
  // 送信が終わる（ボタンがまた押せるようになる）まで待つ
  await vi.waitFor(() => expect(wrapper.find('button.submit').attributes('disabled')).toBeUndefined())
  await flushPromises()
}

describe('S-01a ログイン', () => {
  beforeEach(() => {
    useAuth().user.value = null
  })

  it('何も入れずに押すと、入力欄の下にエラーを出す', async () => {
    const wrapper = await mountSuspended(LoginPage)

    await wrapper.find('form').trigger('submit')

    expect(wrapper.text()).toContain('ユーザー名を入力してください')
    expect(wrapper.text()).toContain('パスワードを入力してください')
  })

  it('成功すると、ログイン中のユーザーを持つ。CSRF のトークンをヘッダーに付けて送る', async () => {
    document.cookie = 'CSRF-TOKEN=abc%2B123'
    let receivedToken: string | undefined
    let receivedBody: unknown
    registerEndpoint('/api/auth/login', {
      method: 'POST',
      handler: async (event) => {
        receivedToken = getHeader(event, 'x-csrf-token')
        receivedBody = await readBody(event)
        return { id: 1, username: 'taro' }
      },
    })
    const wrapper = await mountSuspended(LoginPage)

    await fillAndSubmit(wrapper, ' taro ', 'password123')

    expect(receivedToken).toBe('abc+123')
    expect(receivedBody).toEqual({ username: 'taro', password: 'password123' })
    expect(useAuth().user.value).toEqual({ id: 1, username: 'taro' })
  })

  it('ユーザー名かパスワードが違えば、フォームの上にサーバーの文言を出す', async () => {
    registerEndpoint('/api/auth/login', {
      method: 'POST',
      handler: (event) => {
        setResponseStatus(event, 401)
        return { code: 'UNAUTHENTICATED', message: 'ユーザー名またはパスワードが違います' }
      },
    })
    const wrapper = await mountSuspended(LoginPage)

    await fillAndSubmit(wrapper, 'taro', 'wrong-password')

    expect(wrapper.find('[role="alert"]').text()).toBe('ユーザー名またはパスワードが違います')
    expect(useAuth().user.value).toBeNull()
  })

  it('ロック中（429）は、待つように伝える', async () => {
    registerEndpoint('/api/auth/login', {
      method: 'POST',
      handler: (event) => {
        setResponseStatus(event, 429)
        return { code: 'LOGIN_LOCKED', message: 'ログインに続けて失敗したため、15分ほど待ってからやり直してください' }
      },
    })
    const wrapper = await mountSuspended(LoginPage)

    await fillAndSubmit(wrapper, 'taro', 'password123')

    expect(wrapper.find('[role="alert"]').text()).toContain('15分ほど待って')
  })

  it('👁 でパスワードの表示・非表示を切り替える', async () => {
    const wrapper = await mountSuspended(LoginPage)
    const toggle = wrapper.find('button.toggle')

    expect(wrapper.find('#password').attributes('type')).toBe('password')
    await toggle.trigger('click')
    expect(wrapper.find('#password').attributes('type')).toBe('text')
    expect(toggle.attributes('aria-pressed')).toBe('true')
  })
})
