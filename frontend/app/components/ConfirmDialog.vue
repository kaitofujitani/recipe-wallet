<script setup lang="ts">
// 削除などの前に出す確認（画面設計書 4.3）
const open = defineModel<boolean>('open', { required: true })
defineProps<{ message: string, confirmLabel: string }>()
const emit = defineEmits<{ confirm: [] }>()

const dialog = useTemplateRef<HTMLDialogElement>('dialog')
const messageId = useId()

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
    class="confirm"
    role="alertdialog"
    :aria-labelledby="messageId"
    @close="open = false"
  >
    <p :id="messageId">
      {{ message }}
    </p>
    <div class="actions">
      <button
        type="button"
        class="cancel"
        autofocus
        @click="open = false"
      >
        キャンセル
      </button>
      <button
        type="button"
        class="danger"
        @click="emit('confirm')"
      >
        {{ confirmLabel }}
      </button>
    </div>
  </dialog>
</template>

<style scoped>
.confirm {
  width: min(360px, calc(100% - var(--space-8)));
  padding: var(--space-6) var(--space-4) var(--space-4);
  border: none;
  border-radius: var(--radius);
  background: var(--color-surface);
  color: var(--color-text);
}

.confirm::backdrop {
  background: rgb(0 0 0 / 40%);
}

p {
  margin: 0 0 var(--space-6);
}

.actions {
  display: flex;
  gap: var(--space-2);
  justify-content: flex-end;
}

button {
  min-width: 96px;
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border-radius: var(--radius);
  font-weight: 700;
  cursor: pointer;
}

.cancel {
  border: 1px solid var(--color-border);
  background: none;
}

.danger {
  border: none;
  background: var(--color-danger);
  color: var(--color-surface);
}
</style>
