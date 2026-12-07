<script setup lang="ts">
// 記録の画面の上の「作った ／ 買い物」の切り替え（画面設計書 S-07a・S-08）
// 見ている月はそのまま持っていく
const props = defineProps<{ month: string }>()

const route = useRoute()
const query = computed(() => (props.month === currentMonth() ? {} : { month: props.month }))
const LINKS = [
  { path: '/logs', label: '作った' },
  { path: '/purchases', label: '買い物' },
] as const
</script>

<template>
  <nav
    class="record-tabs"
    aria-label="記録の種類"
  >
    <NuxtLink
      v-for="link in LINKS"
      :key="link.path"
      :to="{ path: link.path, query }"
      :class="{ active: route.path === link.path }"
      :aria-current="route.path === link.path ? 'page' : undefined"
    >
      {{ link.label }}
    </NuxtLink>
  </nav>
</template>

<style scoped>
.record-tabs {
  display: grid;
  grid-template-columns: 1fr 1fr;
  margin-bottom: var(--space-3);
  padding: var(--space-1);
  border-radius: var(--radius);
  background: var(--color-border);
}

a {
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: calc(var(--tap-size) - var(--space-2));
  border-radius: calc(var(--radius) - 2px);
  color: var(--color-text);
  text-decoration: none;
}

a.active {
  background: var(--color-surface);
  font-weight: 700;
  box-shadow: 0 1px 2px rgb(0 0 0 / 15%);
}
</style>
