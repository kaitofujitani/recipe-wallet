<script setup lang="ts">
// 食材の登録・編集のフォーム（画面設計書 S-05・4.4）
import type { Ingredient, IngredientInput } from '~/composables/useIngredients'

const props = withDefaults(defineProps<{
  // 編集するときは食材を渡す。登録のときは null
  ingredient: Ingredient | null
  submit: (input: IngredientInput) => Promise<void>
  // 同じ画面にほかのフォームがあるときに、入力欄の id が重ならないよう前に付ける
  idPrefix?: string
}>(), { idPrefix: '' })
const emit = defineEmits<{ delete: [] }>()

type Field = 'name' | 'purchaseQuantity' | 'unit' | 'purchasePrice'

// 入力欄の値は文字のまま持ち、送るときに数に直す
const form = reactive({
  name: props.ingredient?.name ?? '',
  purchaseQuantity: props.ingredient ? String(props.ingredient.purchaseQuantity) : '',
  unit: props.ingredient?.unit ?? '',
  purchasePrice: props.ingredient ? String(props.ingredient.purchasePrice) : '',
})
const errors = reactive<Partial<Record<Field, string>>>({})
const formError = ref('')
const submitting = ref(false)

const priceChanged = computed(() =>
  props.ingredient !== null && form.purchasePrice.trim() !== String(props.ingredient.purchasePrice),
)

// サーバーと同じきまりで確かめる（API 設計書 5章）。問題がなければ undefined
const validators: Record<Field, (value: string) => string | undefined> = {
  name: (value) => {
    if (!value) return '食材の名前を入力してください'
    if (charLength(value) > 50) return '食材の名前は50文字以内で入力してください'
  },
  purchaseQuantity: value => quantityError(value, '買った量'),
  unit: (value) => {
    if (!value) return '単位を入力してください'
    if (charLength(value) > 10) return '単位は10文字以内で入力してください'
  },
  purchasePrice: (value) => {
    if (!value) return '値段を入力してください'
    if (!/^\d+$/.test(value) || Number(value) > 9_999_999) return '値段は0〜9,999,999円の整数にしてください'
  },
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
      name: form.name.trim(),
      purchaseQuantity: Number(form.purchaseQuantity.trim()),
      unit: form.unit.trim(),
      purchasePrice: Number(form.purchasePrice.trim()),
    })
  }
  catch (error) {
    if (error instanceof ApiError && error.fieldErrors.length > 0) {
      for (const { field, message } of error.fieldErrors) {
        if (field in validators) errors[field as Field] = message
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

const fieldId = (field: Field | 'price-note') => `${props.idPrefix}${field}`
const describedBy = (field: Field) => (errors[field] ? fieldId(field) + '-error' : undefined)
</script>

<template>
  <form
    class="ingredient-form"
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

    <div class="field">
      <label :for="fieldId('name')">名前</label>
      <input
        :id="fieldId('name')"
        v-model="form.name"
        type="text"
        autocomplete="off"
        placeholder="卵"
        :aria-invalid="Boolean(errors.name)"
        :aria-describedby="describedBy('name')"
        @blur="validate('name')"
      >
      <p
        v-if="errors.name"
        :id="fieldId('name') + '-error'"
        class="field-error"
      >
        {{ errors.name }}
      </p>
    </div>

    <div class="row">
      <div class="field">
        <label :for="fieldId('purchaseQuantity')">買った量</label>
        <input
          :id="fieldId('purchaseQuantity')"
          v-model="form.purchaseQuantity"
          type="text"
          inputmode="decimal"
          autocomplete="off"
          placeholder="10"
          :aria-invalid="Boolean(errors.purchaseQuantity)"
          :aria-describedby="describedBy('purchaseQuantity')"
          @blur="validate('purchaseQuantity')"
        >
        <p
          v-if="errors.purchaseQuantity"
          :id="fieldId('purchaseQuantity') + '-error'"
          class="field-error"
        >
          {{ errors.purchaseQuantity }}
        </p>
      </div>

      <div class="field">
        <label :for="fieldId('unit')">単位</label>
        <input
          :id="fieldId('unit')"
          v-model="form.unit"
          type="text"
          autocomplete="off"
          placeholder="個"
          :aria-invalid="Boolean(errors.unit)"
          :aria-describedby="describedBy('unit')"
          @blur="validate('unit')"
        >
        <p
          v-if="errors.unit"
          :id="fieldId('unit') + '-error'"
          class="field-error"
        >
          {{ errors.unit }}
        </p>
      </div>
    </div>

    <div class="field">
      <label :for="fieldId('purchasePrice')">値段（円）</label>
      <input
        :id="fieldId('purchasePrice')"
        v-model="form.purchasePrice"
        type="text"
        inputmode="numeric"
        autocomplete="off"
        placeholder="250"
        :aria-invalid="Boolean(errors.purchasePrice)"
        :aria-describedby="describedBy('purchasePrice') ?? (priceChanged ? fieldId('price-note') : undefined)"
        @blur="validate('purchasePrice')"
      >
      <p
        v-if="errors.purchasePrice"
        :id="fieldId('purchasePrice') + '-error'"
        class="field-error"
      >
        {{ errors.purchasePrice }}
      </p>
      <p
        v-else-if="priceChanged"
        :id="fieldId('price-note')"
        class="hint"
      >
        この食材を使うレシピの費用が変わります（作った記録の費用は変わりません）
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
      v-if="ingredient"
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
.ingredient-form {
  display: grid;
  gap: var(--space-4);
}

.row {
  display: grid;
  grid-template-columns: 2fr 1fr;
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

input {
  width: 100%;
  min-height: var(--tap-size);
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

input[aria-invalid="true"] {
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
