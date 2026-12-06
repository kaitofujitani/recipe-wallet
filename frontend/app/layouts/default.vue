<script setup lang="ts">
// ログインしたあとの画面の枠（画面設計書 4.1）
// 下のタブは、レシピ一覧などの画面ができてから足す
const { logout } = useAuth()
const menuOpen = ref(false)
const logoutError = ref('')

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
      <p class="title">
        recipe-wallet
      </p>
      <div class="menu">
        <button
          type="button"
          class="menu-button"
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
  </div>
</template>

<style scoped>
.header {
  position: sticky;
  top: 0;
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 var(--space-2) 0 var(--space-4);
  border-bottom: 1px solid var(--color-border);
  background: var(--color-surface);
}

.title {
  margin: 0;
  font-weight: 700;
}

.menu {
  position: relative;
}

.menu-button {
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

.menu-list button {
  width: 100%;
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border: none;
  background: none;
  text-align: left;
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
  padding: var(--space-4);
}
</style>
