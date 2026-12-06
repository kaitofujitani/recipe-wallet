<script setup lang="ts">
// 土台の確認用: サーバーのヘルスチェックを呼び、つながっているかを表示する。
// 機能を作り始めたら、レシピ一覧（S-02）などに置き換える。
type Status = 'loading' | 'up' | 'down'

const status = ref<Status>('loading')

onMounted(async () => {
  try {
    await $fetch('/api/health')
    status.value = 'up'
  }
  catch {
    status.value = 'down'
  }
})
</script>

<template>
  <main>
    <h1>recipe-wallet</h1>
    <p v-if="status === 'loading'">
      サーバーを確認しています…
    </p>
    <p v-else-if="status === 'up'">
      サーバーにつながりました
    </p>
    <p v-else>
      サーバーにつながりません
    </p>
  </main>
</template>
