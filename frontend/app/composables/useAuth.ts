// ログイン中のユーザーを持ち、登録・ログイン・ログアウトを行う（API 設計書 4.1）

export type User = { id: number, username: string }
export type Credentials = { username: string, password: string }

export function useAuth() {
  // undefined: まだサーバーに確かめていない、null: ログインしていない
  const user = useState<User | null | undefined>('auth-user', () => undefined)
  const api = useApi()

  // ログイン中のユーザーを確かめる。このとき CSRF のトークンも Cookie で受け取る（API 設計書 2.3）
  async function fetchMe(): Promise<User | null> {
    try {
      user.value = await api.get<User>('/api/auth/me')
    }
    catch (error) {
      if (error instanceof ApiError && error.status === 401) user.value = null
      else throw error
    }
    return user.value
  }

  async function login(credentials: Credentials) {
    user.value = await api.post<User>('/api/auth/login', credentials)
  }

  async function register(credentials: Credentials) {
    user.value = await api.post<User>('/api/auth/register', credentials)
  }

  async function logout() {
    await api.post('/api/auth/logout')
    user.value = null
    // 次の操作のために、新しい CSRF のトークンを受け取っておく
    await fetchMe()
  }

  return { user, fetchMe, login, register, logout }
}
