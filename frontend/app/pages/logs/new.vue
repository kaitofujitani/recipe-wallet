<script setup lang="ts">
// S-07b 「作った」の記録（画面設計書 S-07b）
import type { RecipeDetail } from '~/composables/useRecipes'

definePageMeta({ title: '作った！', back: true })
useHead({ title: '作った！ | recipe-wallet' })

const MAX_PURCHASES = 20

const route = useRoute()
const { get: getRecipe } = useRecipes()
const { create } = useCookingLogs()
const { showToast } = useToast()

// ---- 作ったレシピ（URL の ?recipeId=5） ----
const recipe = ref<RecipeDetail | null>(null)
const status = ref<'loading' | 'ready' | 'not-found' | 'error'>('loading')

async function loadRecipe() {
  const id = Number(route.query.recipeId)
  if (!Number.isInteger(id) || id <= 0) {
    status.value = 'not-found'
    return
  }
  status.value = 'loading'
  try {
    recipe.value = await getRecipe(id)
    status.value = 'ready'
  }
  catch (error) {
    status.value = error instanceof ApiError && error.status === 404 ? 'not-found' : 'error'
  }
}

onMounted(loadRecipe)

// ---- 入力 ----
// 買ったものの1行。key は行を消しても見分けられるようにするための番号
type PurchaseField = 'itemName' | 'store' | 'amount'
type Row = { key: number, itemName: string, store: string, amount: string, errors: Partial<Record<PurchaseField, string>> }
type Field = 'cookedOn' | 'note' | 'purchases'

const today = todayString()
const form = reactive({ cookedOn: today, note: '' })
const rows = ref<Row[]>([])
let nextKey = 0
const errors = reactive<Partial<Record<Field, string>>>({})
const formError = ref('')
const submitting = ref(false)

const validators: Record<Field, () => string | undefined> = {
  cookedOn: () => dateError(form.cookedOn, '作った日', today),
  note: () => (charLength(form.note.trim()) > 10_000 ? '感想は10,000文字以内で入力してください' : undefined),
  purchases: () => (rows.value.length > MAX_PURCHASES ? `買ったものは${MAX_PURCHASES}件までにしてください` : undefined),
}

const rowValidators: Record<PurchaseField, (row: Row) => string | undefined> = {
  itemName: (row) => {
    const value = row.itemName.trim()
    if (!value) return '品名を入力してください'
    if (charLength(value) > 100) return '品名は100文字以内で入力してください'
    return undefined
  },
  store: row => (charLength(row.store.trim()) > 50 ? 'お店は50文字以内で入力してください' : undefined),
  amount: row => amountError(row.amount.trim()),
}

function validate(field: Field) {
  errors[field] = validators[field]()
}

function validateRowField(row: Row, field: PurchaseField) {
  row.errors[field] = rowValidators[field](row)
}

// 「＋ 買ったものを追加」。お店は、前の行と同じものを初期値にする（同じ店でまとめて買うことが多いため）
async function addRow() {
  const row: Row = { key: nextKey++, itemName: '', store: rows.value.at(-1)?.store ?? '', amount: '', errors: {} }
  rows.value = [...rows.value, row]
  await nextTick()
  document.getElementById(`item-name-${row.key}`)?.focus()
}

function removeRow(index: number) {
  rows.value = rows.value.filter((_, i) => i !== index)
}

// 入れた金額の合計（まだ正しくない金額は数えない）
const total = computed(() => rows.value.reduce((sum, row) => sum + (amountError(row.amount.trim()) ? 0 : Number(row.amount.trim())), 0))

// ---- 保存 ----
const allowLeave = ref(false)

async function onSubmit() {
  if (!recipe.value) return
  const fields = Object.keys(validators) as Field[]
  fields.forEach(validate)
  rows.value.forEach(row => (Object.keys(rowValidators) as PurchaseField[]).forEach(field => validateRowField(row, field)))
  formError.value = ''
  if (fields.some(field => errors[field]) || rows.value.some(row => Object.values(row.errors).some(Boolean))) {
    formError.value = '入力に誤りがあります。赤い文字のところを直してください'
    return
  }

  submitting.value = true
  // 保存できたら画面を移るので、「破棄しますか？」を出さない
  allowLeave.value = true
  try {
    const log = await create({
      recipeId: recipe.value.id,
      cookedOn: form.cookedOn,
      note: form.note.trim(),
      purchases: rows.value.map(row => ({ itemName: row.itemName.trim(), store: row.store.trim(), amount: Number(row.amount.trim()) })),
    })
    showToast('記録しました')
    // 「戻る」で記録の画面に戻らないよう、履歴を置き換えて詳細に移る
    await navigateTo(`/logs/${log.id}`, { replace: true })
  }
  catch (error) {
    allowLeave.value = false
    showServerErrors(error)
  }
  finally {
    submitting.value = false
  }
}

// サーバーの fieldErrors を、それぞれの入力欄の下に出す。買ったものは purchases[1].itemName の形で返る
function showServerErrors(error: unknown) {
  if (!(error instanceof ApiError) || error.fieldErrors.length === 0) {
    formError.value = error instanceof ApiError ? error.message : '通信に失敗しました。もう一度お試しください'
    return
  }
  formError.value = '入力に誤りがあります。赤い文字のところを直してください'
  for (const { field, message } of error.fieldErrors) {
    const rowMatch = /^purchases\[(\d+)\]\.(itemName|store|amount)$/.exec(field)
    const row = rowMatch ? rows.value[Number(rowMatch[1])] : undefined
    if (row && rowMatch) row.errors[rowMatch[2] as PurchaseField] = message
    else if (field in validators) errors[field as Field] = message
    // レシピが消されていた（recipeId）ときなどは、上の帯に出す
    else formError.value = message
  }
}

// ---- 入力の途中で画面を離れるときの確認 ----
const isDirty = computed(() => form.cookedOn !== today || form.note.trim() !== '' || rows.value.length > 0)
const discardOpen = ref(false)
let pendingPath: string | null = null

onBeforeRouteLeave((to) => {
  if (allowLeave.value || !isDirty.value) return true
  pendingPath = to.fullPath
  discardOpen.value = true
  return false
})

async function discard() {
  allowLeave.value = true
  discardOpen.value = false
  if (pendingPath) await navigateTo(pendingPath)
}
</script>

<template>
  <section class="log-new">
    <h1 class="visually-hidden">
      作った記録を入れる
    </h1>

    <p
      v-if="status === 'loading'"
      class="hint"
    >
      読み込み中…
    </p>

    <div
      v-else-if="status === 'not-found'"
      class="empty"
    >
      <p>レシピが見つかりませんでした</p>
      <NuxtLink
        to="/recipes"
        class="primary"
      >
        レシピ一覧に戻る
      </NuxtLink>
    </div>

    <div
      v-else-if="status === 'error'"
      class="error-band"
      role="alert"
    >
      <p>通信に失敗しました。もう一度お試しください</p>
      <button
        type="button"
        @click="loadRecipe"
      >
        再読み込み
      </button>
    </div>

    <form
      v-else-if="recipe"
      class="log-form"
      novalidate
      @submit.prevent="onSubmit"
    >
      <div class="recipe">
        <p class="recipe-name">
          {{ recipe.name }}（{{ recipe.servings }}人分）
        </p>
        <p class="recipe-cost">
          費用の目安 {{ formatYen(recipe.totalCost) }}
        </p>
      </div>

      <p
        v-if="formError"
        class="form-error"
        role="alert"
      >
        {{ formError }}
      </p>

      <div class="field">
        <label for="cooked-on">作った日</label>
        <input
          id="cooked-on"
          v-model="form.cookedOn"
          type="date"
          :max="today"
          :aria-invalid="Boolean(errors.cookedOn)"
          :aria-describedby="errors.cookedOn ? 'cooked-on-error' : undefined"
          @blur="validate('cookedOn')"
        >
        <p
          v-if="errors.cookedOn"
          id="cooked-on-error"
          class="field-error"
        >
          {{ errors.cookedOn }}
        </p>
      </div>

      <div class="field">
        <label for="note">感想（任意）</label>
        <textarea
          id="note"
          v-model="form.note"
          rows="3"
          placeholder="卵がふわふわにできた"
          :aria-invalid="Boolean(errors.note)"
          :aria-describedby="errors.note ? 'note-error' : undefined"
          @blur="validate('note')"
        />
        <p
          v-if="errors.note"
          id="note-error"
          class="field-error"
        >
          {{ errors.note }}
        </p>
      </div>

      <fieldset class="field">
        <legend class="label">
          この料理のために買ったもの（任意）
        </legend>
        <p class="hint">
          何回かの料理で使い回すもの（卵1パックなど）は、ここではなく買い物の記録に入れてください
        </p>
        <ul
          v-if="rows.length > 0"
          class="rows"
        >
          <li
            v-for="(row, index) in rows"
            :key="row.key"
            class="row"
          >
            <div class="row-item">
              <label :for="`item-name-${row.key}`">品名</label>
              <input
                :id="`item-name-${row.key}`"
                v-model="row.itemName"
                type="text"
                autocomplete="off"
                placeholder="鶏もも肉"
                :aria-invalid="Boolean(row.errors.itemName)"
                :aria-describedby="row.errors.itemName ? `item-name-${row.key}-error` : undefined"
                @blur="validateRowField(row, 'itemName')"
              >
              <p
                v-if="row.errors.itemName"
                :id="`item-name-${row.key}-error`"
                class="field-error"
              >
                {{ row.errors.itemName }}
              </p>
            </div>
            <div class="row-store">
              <label :for="`store-${row.key}`">お店（任意）</label>
              <input
                :id="`store-${row.key}`"
                v-model="row.store"
                type="text"
                autocomplete="off"
                placeholder="近所のスーパー"
                :aria-invalid="Boolean(row.errors.store)"
                :aria-describedby="row.errors.store ? `store-${row.key}-error` : undefined"
                @blur="validateRowField(row, 'store')"
              >
              <p
                v-if="row.errors.store"
                :id="`store-${row.key}-error`"
                class="field-error"
              >
                {{ row.errors.store }}
              </p>
            </div>
            <div class="row-amount">
              <label :for="`amount-${row.key}`">金額（円）</label>
              <input
                :id="`amount-${row.key}`"
                v-model="row.amount"
                type="text"
                inputmode="numeric"
                autocomplete="off"
                placeholder="500"
                :aria-invalid="Boolean(row.errors.amount)"
                :aria-describedby="row.errors.amount ? `amount-${row.key}-error` : undefined"
                @blur="validateRowField(row, 'amount')"
              >
              <p
                v-if="row.errors.amount"
                :id="`amount-${row.key}-error`"
                class="field-error"
              >
                {{ row.errors.amount }}
              </p>
            </div>
            <button
              type="button"
              class="remove"
              :aria-label="`${index + 1}行目の買ったものを外す`"
              @click="removeRow(index)"
            >
              <span aria-hidden="true">×</span>
            </button>
          </li>
        </ul>
        <button
          type="button"
          class="add-purchase"
          :disabled="rows.length >= MAX_PURCHASES"
          @click="addRow"
        >
          ＋ 買ったものを追加
        </button>
        <p
          v-if="errors.purchases"
          class="field-error"
        >
          {{ errors.purchases }}
        </p>
        <p
          v-if="rows.length > 0"
          class="total"
          aria-live="polite"
        >
          合計 {{ formatYen(total) }}
        </p>
      </fieldset>

      <button
        type="submit"
        class="submit"
        :disabled="submitting"
      >
        {{ submitting ? '保存中…' : '保存する' }}
      </button>
    </form>

    <ConfirmDialog
      v-model:open="discardOpen"
      message="入力した内容を破棄しますか？"
      confirm-label="破棄する"
      @confirm="discard"
    />
  </section>
</template>

<style scoped>
.log-form {
  display: grid;
  gap: var(--space-6);
}

.recipe {
  padding: var(--space-3) var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

.recipe p {
  margin: 0;
}

.recipe-name {
  font-size: 1.125rem;
  font-weight: 700;
  overflow-wrap: anywhere;
}

.recipe-cost {
  color: var(--color-muted);
}

.field {
  display: grid;
  gap: var(--space-1);
  min-width: 0;
  margin: 0;
  padding: 0;
  border: none;
}

label,
.label {
  padding: 0;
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

[aria-invalid="true"] {
  border-color: var(--color-danger);
}

.rows {
  display: grid;
  gap: var(--space-2);
  margin: 0;
  padding: 0;
  list-style: none;
}

/* スマホの幅では「品名」を1行目、「お店」「金額」を2行目に並べる。
   minmax(0, …) にして、入力欄のもともとの幅に引っぱられて列の幅が崩れないようにする */
.row {
  display: grid;
  grid-template-columns: minmax(0, 3fr) minmax(0, 2fr) var(--tap-size);
  grid-template-areas:
    "item item remove"
    "store amount amount";
  gap: var(--space-2);
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

.row label {
  font-size: 0.875rem;
}

.row-item {
  grid-area: item;
  min-width: 0;
}

.row-store {
  grid-area: store;
  min-width: 0;
}

.row-amount {
  grid-area: amount;
  min-width: 0;
}

.row-amount input {
  text-align: right;
}

.remove {
  grid-area: remove;
  align-self: start;
  width: var(--tap-size);
  height: var(--tap-size);
  border: none;
  background: none;
  font-size: 1.25rem;
  cursor: pointer;
}

.add-purchase {
  min-height: var(--tap-size);
  border: 1px dashed var(--color-primary);
  border-radius: var(--radius);
  background: none;
  color: var(--color-primary);
  font-weight: 700;
  cursor: pointer;
}

button:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}

.total {
  margin: 0;
  font-weight: 700;
  text-align: right;
}

.hint {
  margin: 0;
  color: var(--color-muted);
  font-size: 0.875rem;
}

.field-error {
  margin: 0;
  color: var(--color-danger);
  font-size: 0.875rem;
}

.form-error,
.error-band {
  margin: 0;
  padding: var(--space-3);
  border-radius: var(--radius);
  background: var(--color-danger-bg);
  color: var(--color-danger);
}

.error-band p {
  margin: 0 0 var(--space-2);
}

.error-band button {
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border: 1px solid var(--color-danger);
  border-radius: var(--radius);
  background: none;
  color: var(--color-danger);
  font-weight: 700;
  cursor: pointer;
}

.submit {
  min-height: var(--tap-size);
  border: none;
  border-radius: var(--radius);
  background: var(--color-primary);
  color: var(--color-on-primary);
  font-weight: 700;
  cursor: pointer;
}

.submit:hover:not(:disabled) {
  background: var(--color-primary-hover);
}

.empty {
  margin-top: var(--space-8);
  text-align: center;
}

.primary {
  display: inline-flex;
  align-items: center;
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border-radius: var(--radius);
  background: var(--color-primary);
  color: var(--color-on-primary);
  font-weight: 700;
  text-decoration: none;
}
</style>
