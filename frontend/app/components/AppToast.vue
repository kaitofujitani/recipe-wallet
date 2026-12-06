<script setup lang="ts">
// お知らせを出す場所。読み上げソフトにも伝わるよう、role="status" の入れ物は常に置いておく
const { message } = useToast()
</script>

<template>
  <div
    class="toast-region"
    role="status"
  >
    <p
      v-if="message"
      class="toast"
    >
      {{ message }}
    </p>
  </div>
</template>

<style scoped>
.toast-region {
  position: fixed;
  right: 0;
  bottom: calc(var(--space-8) + env(safe-area-inset-bottom));
  left: 0;
  z-index: 20;
  display: flex;
  justify-content: center;
  pointer-events: none;
}

.toast {
  margin: 0;
  padding: var(--space-2) var(--space-4);
  border-radius: var(--radius);
  background: var(--color-text);
  color: var(--color-bg);
  font-size: 0.875rem;
}
</style>
