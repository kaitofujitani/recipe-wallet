// API を呼ぶ関数をまとめる（画面設計書 6.2・API 設計書 1.2・2.3）

export type FieldError = { field: string, message: string }

// サーバーが返すエラーの JSON（API 設計書 1.2）
export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
    readonly fieldErrors: FieldError[] = [],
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
    return new ApiError(status, data.code, data.message, data.fieldErrors ?? [])
  }
  return new ApiError(status, 'NETWORK_ERROR', '通信に失敗しました。もう一度お試しください')
}

export function useApi() {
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
      throw toApiError(error)
    }
  }

  return {
    get: <T>(path: string) => request<T>('GET', path),
    post: <T>(path: string, body?: unknown) => request<T>('POST', path, body),
    put: <T>(path: string, body?: unknown) => request<T>('PUT', path, body),
    del: <T>(path: string) => request<T>('DELETE', path),
  }
}
