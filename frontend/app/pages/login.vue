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

.switch {
  margin-top: var(--space-6);
  text-align: center;
}
</style>
