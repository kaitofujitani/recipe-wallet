// どの画面に移るときも、ログインしているかを確かめる（画面設計書 2章・6.2）
const PUBLIC_PATHS = ['/login', '/register']

export default defineNuxtRouteMiddleware(async (to) => {
  const { user, fetchMe } = useAuth()

  if (user.value === undefined) {
    try {
      await fetchMe()
    }
    catch {
      // サーバーにつながらないときは、ログイン画面でエラーを出す
      user.value = null
    }
  }

  const isPublic = PUBLIC_PATHS.includes(to.path)

  if (!user.value && !isPublic) {
    // ログインしたら、もともと開こうとした画面に移る
    return navigateTo({ path: '/login', query: to.fullPath === '/' ? {} : { redirect: to.fullPath } })
  }
  if (user.value && isPublic) {
    return navigateTo('/')
  }
})
