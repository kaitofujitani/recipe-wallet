<!-- ログイン・ユーザー登録の画面の枠（ヘッダーとタブを出さない。画面設計書 6.2） -->
<template>
  <div class="auth-layout">
    <header class="brand">
      <p class="name">
        recipe-wallet
      </p>
      <p class="tagline">
        レシピと食費をまとめて管理
      </p>
    </header>
    <main class="content">
      <slot />
    </main>
  </div>
</template>

<style scoped>
.auth-layout {
  max-width: 400px;
  margin: 0 auto;
  padding: var(--space-8) var(--space-4);
}

.brand {
  margin-bottom: var(--space-6);
  text-align: center;
}

.name {
  margin: 0;
  color: var(--color-primary);
  font-size: 1.75rem;
  font-weight: 700;
}

.tagline {
  margin: 0;
  color: var(--color-muted);
}
</style>
