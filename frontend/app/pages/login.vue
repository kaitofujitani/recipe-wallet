<script setup lang="ts">
// S-01a ログイン
import type { Credentials } from '~/composables/useAuth'

definePageMeta({ layout: 'auth' })
useHead({ title: 'ログイン | recipe-wallet' })

const route = useRoute()
const { login } = useAuth()

async function submit(credentials: Credentials) {
  await login(credentials)
  await navigateTo(safeRedirect(route.query.redirect))
}
</script>

<template>
  <section>
    <h1>ログイン</h1>
    <p
      v-if="route.query.expired"
      class="expired"
      role="status"
    >
      ログインの有効期限が切れました。もう一度ログインしてください
    </p>
    <AuthForm
      mode="login"
      :submit="submit"
    />
    <p class="switch">
      はじめての方は <NuxtLink to="/register">
        ユーザー登録
      </NuxtLink>
    </p>
  </section>
</template>

<style scoped>
h1 {
  font-size: 1.25rem;
}

.expired {
  padding: var(--space-3);
  border-radius: var(--radius);
  background: var(--color-surface);
  border: 1px solid var(--color-border);
}

.switch {
  margin-top: var(--space-6);
  text-align: center;
}
</style>
