<script setup lang="ts">
// ログインしたあとの画面の枠（画面設計書 4.1）
// 下のタブは、レシピ一覧などの画面ができてから足す
const route = useRoute()
const router = useRouter()
const { logout } = useAuth()
const menuOpen = ref(false)
const logoutError = ref('')

// 画面の名前と「戻る」は、各画面の definePageMeta({ title, back }) で決める
const title = computed(() => (route.meta.title as string | undefined) ?? 'recipe-wallet')
const showBack = computed(() => Boolean(route.meta.back))

// 画面が変わったらメニューを閉じる
watch(() => route.fullPath, () => {
  menuOpen.value = false
})

// このアプリの中から来たときは前の画面に戻り、URL を直接開いたときは最初の画面に移る
function goBack() {
  if (window.history.state?.back) router.back()
  else navigateTo('/')
}

async function onLogout() {
  logoutError.value = ''
  try {
    await logout()
    menuOpen.value = false
    await navigateTo('/login')
  }
  catch {
    logoutError.value = 'ログアウトに失敗しました。もう一度お試しください'
  }
}
</script>

<template>
  <div class="default-layout">
    <header class="header">
      <button
        v-if="showBack"
        type="button"
        class="icon-button"
        aria-label="戻る"
        @click="goBack"
      >
        <span aria-hidden="true">←</span>
      </button>
      <p class="title">
        {{ title }}
      </p>
      <div class="menu">
        <button
          type="button"
          class="icon-button"
          aria-label="メニュー"
          aria-controls="main-menu"
          :aria-expanded="menuOpen"
          @click="menuOpen = !menuOpen"
        >
          <span aria-hidden="true">≡</span>
        </button>
        <ul
          v-show="menuOpen"
          id="main-menu"
          class="menu-list"
        >
          <li>
            <NuxtLink to="/ingredients">
              食材
            </NuxtLink>
          </li>
          <li>
            <button
              type="button"
              @click="onLogout"
            >
              ログアウト
            </button>
          </li>
        </ul>
      </div>
    </header>
    <p
      v-if="logoutError"
      class="error"
      role="alert"
    >
      {{ logoutError }}
    </p>
    <main class="content">
      <slot />
    </main>
    <TabBar />
    <AppToast />
  </div>
</template>

<style scoped>
.header {
  position: sticky;
  top: 0;
  z-index: 10;
  display: flex;
  align-items: center;
  padding: 0 var(--space-2);
  border-bottom: 1px solid var(--color-border);
  background: var(--color-surface);
}

.title {
  flex: 1;
  margin: 0;
  padding: 0 var(--space-2);
  font-weight: 700;
}

.menu {
  position: relative;
}

.icon-button {
  width: var(--tap-size);
  height: var(--tap-size);
  border: none;
  background: none;
  font-size: 1.5rem;
  cursor: pointer;
}

.menu-list {
  position: absolute;
  right: 0;
  min-width: 160px;
  margin: 0;
  padding: var(--space-1) 0;
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
  list-style: none;
}

.menu-list a,
.menu-list button {
  display: flex;
  align-items: center;
  width: 100%;
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border: none;
  background: none;
  color: var(--color-text);
  text-align: left;
  text-decoration: none;
  cursor: pointer;
}

.error {
  margin: 0;
  padding: var(--space-3) var(--space-4);
  background: var(--color-danger-bg);
  color: var(--color-danger);
}

.content {
  max-width: 720px;
  margin: 0 auto;
  /* 下のタブに、最後の行が隠れないようにする */
  padding: var(--space-4) var(--space-4) calc(var(--bottom-offset) + var(--space-4));
}

/* 広い画面では、左のタブの分だけ右に寄せる */
@media (min-width: 768px) {
  .default-layout {
    padding-left: var(--side-nav-width);
  }
}
</style>
