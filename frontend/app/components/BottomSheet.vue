<script setup lang="ts">
// 画面の下から出てくる入力の場所（画面設計書 S-05）
// <dialog> の showModal() を使うので、開いている間は後ろを操作できず、Esc で閉じられ、
// キーボードの移動（フォーカス）も中に閉じ込められる
const open = defineModel<boolean>('open', { required: true })
defineProps<{ title: string }>()

const dialog = useTemplateRef<HTMLDialogElement>('dialog')
const titleId = useId()

function sync() {
  const element = dialog.value
  if (!element) return
  if (open.value && !element.open) element.showModal()
  if (!open.value && element.open) element.close()
}

watch(open, sync, { flush: 'post' })
onMounted(sync)
</script>

<template>
  <dialog
    ref="dialog"
    class="sheet"
    :aria-labelledby="titleId"
    @close="open = false"
    @click.self="open = false"
  >
    <div class="inner">
      <header class="sheet-header">
        <h2 :id="titleId">
          {{ title }}
        </h2>
        <button
          type="button"
          class="close"
          aria-label="閉じる"
          @click="open = false"
        >
          <span aria-hidden="true">×</span>
        </button>
      </header>
      <slot />
    </div>
  </dialog>
</template>

<style scoped>
.sheet {
  width: 100%;
  max-width: 720px;
  max-height: 90dvh;
  margin: auto auto 0;
  padding: 0;
  border: none;
  border-radius: var(--radius) var(--radius) 0 0;
  background: var(--color-surface);
  color: var(--color-text);
}

.sheet::backdrop {
  background: rgb(0 0 0 / 40%);
}

.inner {
  padding: var(--space-2) var(--space-4) calc(var(--space-6) + env(safe-area-inset-bottom));
}

.sheet-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

h2 {
  margin: 0;
  font-size: 1.125rem;
}

.close {
  width: var(--tap-size);
  height: var(--tap-size);
  border: none;
  background: none;
  font-size: 1.5rem;
  cursor: pointer;
}
</style>
