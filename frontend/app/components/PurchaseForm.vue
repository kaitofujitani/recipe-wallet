<script setup lang="ts">
// 買い物の記録の追加・編集のフォーム（画面設計書 S-08・4.4）
import type { Purchase, PurchaseInput } from '~/composables/usePurchases'

const props = defineProps<{
  // 編集するときは買い物を渡す。追加のときは null
  purchase: Purchase | null
  submit: (input: PurchaseInput) => Promise<void>
}>()
const emit = defineEmits<{ delete: [] }>()

type Field = 'purchasedOn' | 'itemName' | 'store' | 'amount' | 'memo'

const today = todayString()
// 入力欄の値は文字のまま持ち、送るときに数に直す。追加のとき、日付の初期値は今日
const form = reactive<Record<Field, string>>({
  purchasedOn: props.purchase?.purchasedOn ?? today,
  itemName: props.purchase?.itemName ?? '',
  store: props.purchase?.store ?? '',
  amount: props.purchase ? String(props.purchase.amount) : '',
  memo: props.purchase?.memo ?? '',
})
const errors = reactive<Partial<Record<Field, string>>>({})
const formError = ref('')
const submitting = ref(false)

// サーバーと同じきまりで確かめる（API 設計書 5章）。問題がなければ undefined
const validators: Record<Field, (value: string) => string | undefined> = {
  purchasedOn: value => dateError(value, '買った日', today),
  itemName: (value) => {
    if (!value) return '品名を入力してください'
    if (charLength(value) > 100) return '品名は100文字以内で入力してください'
  },
  store: value => (charLength(value) > 50 ? 'お店は50文字以内で入力してください' : undefined),
  amount: value => amountError(value),
  memo: value => (charLength(value) > 10_000 ? 'メモは10,000文字以内で入力してください' : undefined),
}

function validate(field: Field) {
  errors[field] = validators[field](form[field].trim())
}

async function onSubmit() {
  const fields = Object.keys(validators) as Field[]
  fields.forEach(validate)
  formError.value = ''
  if (fields.some(field => errors[field])) return

  submitting.value = true
  try {
    await props.submit({
      purchasedOn: form.purchasedOn,
      itemName: form.itemName.trim(),
      store: form.store.trim(),
      amount: Number(form.amount.trim()),
      memo: form.memo.trim(),
      // 作った記録との結びつきは、この画面では変えない（そのまま送る）
      cookingLogId: props.purchase?.cookingLogId ?? null,
    })
  }
  catch (error) {
    if (error instanceof ApiError && error.fieldErrors.length > 0) {
      for (const { field, message } of error.fieldErrors) {
        if (field in validators) errors[field as Field] = message
        else formError.value = message
      }
    }
    else {
      formError.value = error instanceof ApiError ? error.message : '通信に失敗しました。もう一度お試しください'
    }
  }
  finally {
    submitting.value = false
  }
}

const describedBy = (field: Field) => (errors[field] ? `purchase-${field}-error` : undefined)
</script>

<template>
  <form
    class="purchase-form"
    novalidate
    @submit.prevent="onSubmit"
  >
    <p
      v-if="formError"
      class="form-error"
      role="alert"
    >
      {{ formError }}
    </p>

    <!-- 作った記録から入れた買い物は、どの料理のためかを出す -->
    <p
      v-if="purchase?.recipeName"
      class="hint"
    >
      『{{ purchase.recipeName }}』のために買ったもの
    </p>

    <div class="field">
      <label for="purchase-purchasedOn">買った日</label>
      <input
        id="purchase-purchasedOn"
        v-model="form.purchasedOn"
        type="date"
        :max="today"
        :aria-invalid="Boolean(errors.purchasedOn)"
        :aria-describedby="describedBy('purchasedOn')"
        @blur="validate('purchasedOn')"
      >
      <p
        v-if="errors.purchasedOn"
        id="purchase-purchasedOn-error"
        class="field-error"
      >
        {{ errors.purchasedOn }}
      </p>
    </div>

    <div class="field">
      <label for="purchase-itemName">品名</label>
      <input
        id="purchase-itemName"
        v-model="form.itemName"
        type="text"
        autocomplete="off"
        placeholder="まとめ買い"
        :aria-invalid="Boolean(errors.itemName)"
        :aria-describedby="describedBy('itemName')"
        @blur="validate('itemName')"
      >
      <p
        v-if="errors.itemName"
        id="purchase-itemName-error"
        class="field-error"
      >
        {{ errors.itemName }}
      </p>
    </div>

    <div class="row">
      <div class="field">
        <label for="purchase-store">お店（任意）</label>
        <input
          id="purchase-store"
          v-model="form.store"
          type="text"
          autocomplete="off"
          placeholder="近所のスーパー"
          :aria-invalid="Boolean(errors.store)"
          :aria-describedby="describedBy('store')"
          @blur="validate('store')"
        >
        <p
          v-if="errors.store"
          id="purchase-store-error"
          class="field-error"
        >
          {{ errors.store }}
        </p>
      </div>
      <div class="field">
        <label for="purchase-amount">金額（円）</label>
        <input
          id="purchase-amount"
          v-model="form.amount"
          type="text"
          inputmode="numeric"
          autocomplete="off"
          placeholder="1000"
          class="amount"
          :aria-invalid="Boolean(errors.amount)"
          :aria-describedby="describedBy('amount')"
          @blur="validate('amount')"
        >
        <p
          v-if="errors.amount"
          id="purchase-amount-error"
          class="field-error"
        >
          {{ errors.amount }}
        </p>
      </div>
    </div>

    <div class="field">
      <label for="purchase-memo">メモ（任意）</label>
      <textarea
        id="purchase-memo"
        v-model="form.memo"
        rows="2"
        :aria-invalid="Boolean(errors.memo)"
        :aria-describedby="describedBy('memo')"
        @blur="validate('memo')"
      />
      <p
        v-if="errors.memo"
        id="purchase-memo-error"
        class="field-error"
      >
        {{ errors.memo }}
      </p>
    </div>

    <button
      type="submit"
      class="submit"
      :disabled="submitting"
    >
      {{ submitting ? '保存中…' : '保存する' }}
    </button>
    <button
      v-if="purchase"
      type="button"
      class="delete"
      :disabled="submitting"
      @click="emit('delete')"
    >
      削除
    </button>
  </form>
</template>

<style scoped>
.purchase-form {
  display: grid;
  gap: var(--space-4);
}

.row {
  display: grid;
  grid-template-columns: minmax(0, 3fr) minmax(0, 2fr);
  gap: var(--space-3);
}

.field {
  display: grid;
  align-content: start;
  gap: var(--space-1);
}

label {
  font-weight: 600;
}

input,
textarea {
  width: 100%;
  min-height: var(--tap-size);
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

textarea {
  resize: vertical;
}

.amount {
  text-align: right;
}

[aria-invalid="true"] {
  border-color: var(--color-danger);
}

.hint,
.field-error {
  margin: 0;
  font-size: 0.875rem;
}

.hint {
  color: var(--color-muted);
}

.field-error {
  color: var(--color-danger);
}

.form-error {
  margin: 0;
  padding: var(--space-3);
  border-radius: var(--radius);
  background: var(--color-danger-bg);
  color: var(--color-danger);
}

.submit,
.delete {
  min-height: var(--tap-size);
  border-radius: var(--radius);
  font-weight: 700;
  cursor: pointer;
}

.submit {
  border: none;
  background: var(--color-primary);
  color: var(--color-on-primary);
}

.submit:hover:not(:disabled) {
  background: var(--color-primary-hover);
}

.delete {
  border: 1px solid var(--color-danger);
  background: none;
  color: var(--color-danger);
}

button:disabled {
  opacity: 0.6;
  cursor: wait;
}
</style>
