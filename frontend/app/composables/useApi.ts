// API を呼ぶ関数をまとめる（画面設計書 6.2・API 設計書 1.2・2.3）

export type FieldError = { field: string, message: string }

// サーバーが返すエラーの JSON（API 設計書 1.2）
export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
    readonly fieldErrors: FieldError[] = [],
    // エラーの JSON の全体。409 で返る「使っているレシピ」のような、決まった項目以外を読むときに使う
    readonly data: Record<string, unknown> = {},
  ) {
    super(message)
  }
}

type Method = 'GET' | 'POST' | 'PUT' | 'DELETE'

// Cookie CSRF-TOKEN の値を読む。サーバーがレスポンスのたびに書き換えるので、毎回読み直す
function readCsrfToken(): string | undefined {
  const pair = document.cookie.split('; ').find(c => c.startsWith('CSRF-TOKEN='))
  return pair ? decodeURIComponent(pair.slice('CSRF-TOKEN='.length)) : undefined
}

function toApiError(error: unknown): ApiError {
  const status = (error as { response?: { status?: number } }).response?.status ?? 0
  const data = (error as { data?: Partial<{ code: string, message: string, fieldErrors: FieldError[] }> }).data
  if (status && data?.code && data.message) {
    return new ApiError(status, data.code, data.message, data.fieldErrors ?? [], data as Record<string, unknown>)
  }
  return new ApiError(status, 'NETWORK_ERROR', '通信に失敗しました。もう一度お試しください')
}

export function useApi() {
  // await のあとでも Nuxt の機能（useState・navigateTo）を使えるよう、呼ばれたときの Nuxt を覚えておく
  const nuxtApp = useNuxtApp()

  // ログインが切れたら、ログイン画面に移って知らせる（画面設計書 4.2）。ログインの API 自体の 401 は画面で扱う
  async function handleExpired(path: string) {
    if (path.startsWith('/api/auth/')) return
    await nuxtApp.runWithContext(async () => {
      const { user } = useAuth()
      user.value = null
      const route = useRoute()
      await navigateTo({ path: '/login', query: { expired: '1', redirect: route.fullPath } })
    })
  }

  async function request<T>(method: Method, path: string, body?: unknown): Promise<T> {
    const headers: Record<string, string> = {}
    if (method !== 'GET') {
      const token = readCsrfToken()
      if (token) headers['X-CSRF-Token'] = token
    }
    try {
      return await $fetch<T>(path, { method, body: body as Record<string, unknown> | undefined, headers })
    }
    catch (error) {
      const apiError = toApiError(error)
      if (apiError.status === 401) await handleExpired(path)
      throw apiError
    }
  }

  return {
    get: <T>(path: string) => request<T>('GET', path),
    post: <T>(path: string, body?: unknown) => request<T>('POST', path, body),
    put: <T>(path: string, body?: unknown) => request<T>('PUT', path, body),
    del: <T>(path: string) => request<T>('DELETE', path),
  }
}
