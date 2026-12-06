<script setup lang="ts">
// ログインしたあとの最初の画面。レシピ一覧（S-02）ができたら置き換える
const { user } = useAuth()
</script>

<template>
  <section>
    <h1>ようこそ、{{ user?.username }} さん</h1>
    <p>レシピの画面は準備中です。</p>
    <p>
      <NuxtLink to="/ingredients">
        食材を登録する
      </NuxtLink>
    </p>
  </section>
</template>
