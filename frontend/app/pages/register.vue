<script setup lang="ts">
// S-01b ユーザー登録。登録したらログインした状態になる（A-01）
import type { Credentials } from '~/composables/useAuth'

definePageMeta({ layout: 'auth' })
useHead({ title: 'ユーザー登録 | recipe-wallet' })

const { register } = useAuth()

async function submit(credentials: Credentials) {
  await register(credentials)
  await navigateTo('/')
}
</script>

<template>
  <section>
    <h1>ユーザー登録</h1>
    <AuthForm
      mode="register"
      :submit="submit"
    />
    <p class="switch">
      登録済みの方は <NuxtLink to="/login">
        ログイン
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
