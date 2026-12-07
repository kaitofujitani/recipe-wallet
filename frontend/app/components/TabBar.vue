<script setup lang="ts">
// 画面の下のタブ（画面設計書 4.1）。広い画面では左に縦に並べる
const TABS = [
  { to: '/recipes', label: 'レシピ', icon: '📖' },
  { to: '/search', label: '探す', icon: '🔍' },
  // 「記録」は、作った記録（/logs）と買い物の記録（/purchases）のどちらを見ていても選ばれた色にする
  { to: '/logs', label: '記録', icon: '📝', also: ['/purchases'] },
  { to: '/reports', label: '食費', icon: '💴' },
] as const

const route = useRoute()
const matches = (path: string) => route.path === path || route.path.startsWith(`${path}/`)
const isActive = (tab: (typeof TABS)[number]) => matches(tab.to) || ('also' in tab && tab.also.some(matches))
</script>

<template>
  <nav
    class="tab-bar"
    aria-label="メインのメニュー"
  >
    <ul>
      <li
        v-for="tab in TABS"
        :key="tab.to"
      >
        <NuxtLink
          :to="tab.to"
          class="tab"
          :class="{ active: isActive(tab) }"
          :aria-current="isActive(tab) ? 'page' : undefined"
        >
          <span
            class="icon"
            aria-hidden="true"
          >{{ tab.icon }}</span>
          <span>{{ tab.label }}</span>
        </NuxtLink>
      </li>
    </ul>
  </nav>
</template>

<style scoped>
.tab-bar {
  position: fixed;
  right: 0;
  bottom: 0;
  left: 0;
  z-index: 10;
  padding-bottom: env(safe-area-inset-bottom);
  border-top: 1px solid var(--color-border);
  background: var(--color-surface);
}

ul {
  display: flex;
  margin: 0;
  padding: 0;
  list-style: none;
}

li {
  flex: 1;
}

.tab {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  min-height: var(--tab-bar-height);
  color: var(--color-muted);
  font-size: 0.75rem;
  text-decoration: none;
}

.tab.active {
  color: var(--color-primary);
  font-weight: 700;
}

.icon {
  font-size: 1.25rem;
}

/* 広い画面（768px 以上）: 左に縦に並べる */
@media (min-width: 768px) {
  .tab-bar {
    top: 0;
    right: auto;
    width: var(--side-nav-width);
    padding-top: var(--space-16);
    border-top: none;
    border-right: 1px solid var(--color-border);
  }

  ul {
    flex-direction: column;
  }

  .tab {
    flex-direction: row;
    gap: var(--space-2);
    justify-content: flex-start;
    padding: 0 var(--space-4);
    font-size: 1rem;
  }
}
</style>
