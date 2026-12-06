import { beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises } from '@vue/test-utils'
import { mountSuspended, registerEndpoint } from '@nuxt/test-utils/runtime'
import { setResponseStatus } from 'h3'
import RegisterPage from '~/pages/register.vue'

async function fillAndSubmit(wrapper: Awaited<ReturnType<typeof mountSuspended>>, username: string, password: string) {
  await wrapper.find('#username').setValue(username)
  await wrapper.find('#password').setValue(password)
  await wrapper.find('form').trigger('submit')
  // 送信が終わる（ボタンがまた押せるようになる）まで待つ
  await vi.waitFor(() => expect(wrapper.find('button.submit').attributes('disabled')).toBeUndefined())
  await flushPromises()
}

describe('S-01b ユーザー登録', () => {
  beforeEach(() => {
    useAuth().user.value = null
  })

  it('ユーザー名とパスワードのきまりを、送る前に画面でも確かめる', async () => {
    const wrapper = await mountSuspended(RegisterPage)

    await fillAndSubmit(wrapper, 'ab', 'short')

    expect(wrapper.find('#username-error').text()).toBe('ユーザー名は英数字と _ で3〜30文字にしてください')
    expect(wrapper.find('#password-error').text()).toBe('パスワードは8〜72文字で入力してください')
  })

  it('ユーザー名が使われていれば（409）、ユーザー名の欄の下に出す', async () => {
    registerEndpoint('/api/auth/register', {
      method: 'POST',
      handler: (event) => {
        setResponseStatus(event, 409)
        return {
          code: 'CONFLICT',
          message: 'このユーザー名は使われています',
          fieldErrors: [{ field: 'username', message: 'このユーザー名は使われています' }],
        }
      },
    })
    const wrapper = await mountSuspended(RegisterPage)

    await fillAndSubmit(wrapper, 'taro', 'password123')

    expect(wrapper.find('#username-error').text()).toBe('このユーザー名は使われています')
    expect(wrapper.find('#username').attributes('aria-invalid')).toBe('true')
  })

  it('成功すると、ログインした状態になる', async () => {
    registerEndpoint('/api/auth/register', { method: 'POST', handler: () => ({ id: 2, username: 'hanako' }) })
    const wrapper = await mountSuspended(RegisterPage)

    await fillAndSubmit(wrapper, 'hanako', 'password123')

    expect(useAuth().user.value).toEqual({ id: 2, username: 'hanako' })
  })
})
