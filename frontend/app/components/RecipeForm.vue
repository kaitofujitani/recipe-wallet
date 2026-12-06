<script setup lang="ts">
// レシピの登録・編集のフォーム（画面設計書 S-04）
import type { Ingredient, IngredientInput } from '~/composables/useIngredients'
import type { RecipeDetail, RecipeInput } from '~/composables/useRecipes'
import type { Category } from '~/utils/recipe'

const props = defineProps<{
  // 編集するときはレシピを渡す。登録のときは null
  recipe: RecipeDetail | null
  submit: (input: RecipeInput) => Promise<void>
}>()

const MAX_INGREDIENTS = 50
const { list: listIngredients, create: createIngredient } = useIngredients()

// 材料の1行。key は並べ替えても行を見分けられるようにするための番号
type Row = { key: number, ingredient: Ingredient, quantity: string, error?: string }
type Field = 'name' | 'category' | 'servings' | 'instructions' | 'ingredients'

const form = reactive({
  name: props.recipe?.name ?? '',
  category: (props.recipe?.category ?? 'dish') as Category,
  servings: String(props.recipe?.servings ?? 2),
  instructions: props.recipe?.instructions ?? '',
})
const rows = ref<Row[]>([])
let nextKey = 0
const errors = reactive<Partial<Record<Field, string>>>({})
const formError = ref('')
const submitting = ref(false)

// 材料は登録した食材から選ぶので、食材の一覧を読んでおく
const ingredients = ref<Ingredient[]>([])
const loadStatus = ref<'loading' | 'ready' | 'error'>('loading')

async function loadIngredients() {
  loadStatus.value = 'loading'
  try {
    ingredients.value = await listIngredients()
    if (props.recipe && rows.value.length === 0) {
      const byId = new Map(ingredients.value.map(ingredient => [ingredient.id, ingredient]))
      rows.value = props.recipe.ingredients.flatMap((item) => {
        const ingredient = byId.get(item.ingredientId)
        return ingredient ? [{ key: nextKey++, ingredient, quantity: String(item.quantity) }] : []
      })
    }
    initialSnapshot.value = snapshot()
    loadStatus.value = 'ready'
  }
  catch {
    loadStatus.value = 'error'
  }
}

onMounted(loadIngredients)

// ---- 入力のチェック（API 設計書 5章と同じきまり・同じ文言） ----
const validators: Record<Field, () => string | undefined> = {
  name: () => {
    const value = form.name.trim()
    if (!value) return '料理名を入力してください'
    if (charLength(value) > 100) return '料理名は100文字以内で入力してください'
    return undefined
  },
  category: () => (isCategory(form.category) ? undefined : 'カテゴリを選んでください'),
  servings: () => {
    const value = form.servings.trim()
    if (!value) return '何人分かを入力してください'
    if (!/^\d+$/.test(value) || Number(value) < 1 || Number(value) > 99) return '何人分かは1〜99の整数にしてください'
    return undefined
  },
  instructions: () => (charLength(form.instructions.trim()) > 10_000 ? '作り方は10,000文字以内で入力してください' : undefined),
  ingredients: () => {
    if (rows.value.length === 0) return '材料を1つ以上入れてください'
    if (rows.value.length > MAX_INGREDIENTS) return `材料は${MAX_INGREDIENTS}件までにしてください`
    return undefined
  },
}

function validate(field: Field) {
  errors[field] = validators[field]()
}

function validateRow(row: Row) {
  row.error = quantityError(row.quantity.trim(), '使う量')
}

// ---- 何人分か（− ＋ で1ずつ変える） ----
const servingsNumber = computed(() => {
  const value = Number(form.servings.trim())
  return Number.isInteger(value) && value >= 1 && value <= 99 ? value : 0
})

function changeServings(delta: number) {
  const current = servingsNumber.value || 2
  form.servings = String(Math.min(99, Math.max(1, current + delta)))
  errors.servings = undefined
}

// ---- 材料の行（↑ ↓ で並べ替え、× で外す） ----
function moveRow(index: number, delta: number) {
  const target = index + delta
  if (target < 0 || target >= rows.value.length) return
  const next = [...rows.value]
  const [moved] = next.splice(index, 1)
  if (moved) next.splice(target, 0, moved)
  rows.value = next
}

function removeRow(index: number) {
  rows.value = rows.value.filter((_, i) => i !== index)
}

// ---- 材料を選ぶボトムシート ----
const pickerOpen = ref(false)
const pickerQuery = ref('')
// 一覧にない食材は、その場で登録できる（食材の画面に移らずに済むように）
const pickerMode = ref<'list' | 'new'>('list')

const availableIngredients = computed(() => {
  const chosen = new Set(rows.value.map(row => row.ingredient.id))
  const keyword = normalizeForSearch(pickerQuery.value.trim())
  return ingredients.value.filter(ingredient =>
    !chosen.has(ingredient.id) && (!keyword || normalizeForSearch(ingredient.name).includes(keyword)),
  )
})

function openPicker() {
  pickerQuery.value = ''
  pickerMode.value = 'list'
  pickerOpen.value = true
}

async function addRow(ingredient: Ingredient) {
  const row: Row = { key: nextKey++, ingredient, quantity: '' }
  rows.value = [...rows.value, row]
  errors.ingredients = undefined
  pickerOpen.value = false
  // 選んだらすぐ量を入れられるよう、量の入力欄に移る
  await nextTick()
  document.getElementById(`quantity-${row.key}`)?.focus()
}

async function createAndAdd(input: IngredientInput) {
  const created = await createIngredient(input)
  ingredients.value = [...ingredients.value, created]
  await addRow(created)
}

// ---- 費用の目安（入力のたびに計算し直す。計算はサーバーと同じ） ----
const estimate = computed(() => {
  const costRows = rows.value
    .filter(row => !quantityError(row.quantity.trim(), '使う量'))
    .map(row => ({ ...row.ingredient, quantity: Number(row.quantity.trim()) }))
  return estimateCost(costRows, servingsNumber.value)
})

// ---- 保存 ----
const allowLeave = ref(false)

async function onSubmit() {
  const fields = Object.keys(validators) as Field[]
  fields.forEach(validate)
  rows.value.forEach(validateRow)
  formError.value = ''
  if (fields.some(field => errors[field]) || rows.value.some(row => row.error)) {
    formError.value = '入力に誤りがあります。赤い文字のところを直してください'
    return
  }

  submitting.value = true
  // 保存できたら画面を移るので、「破棄しますか？」を出さない
  allowLeave.value = true
  try {
    await props.submit({
      name: form.name.trim(),
      category: form.category,
      servings: Number(form.servings.trim()),
      instructions: form.instructions.trim(),
      ingredients: rows.value.map(row => ({ ingredientId: row.ingredient.id, quantity: Number(row.quantity.trim()) })),
    })
  }
  catch (error) {
    allowLeave.value = false
    showServerErrors(error)
  }
  finally {
    submitting.value = false
  }
}

// サーバーの fieldErrors を、それぞれの入力欄の下に出す。材料の量は ingredients[1].quantity の形で返る
function showServerErrors(error: unknown) {
  if (!(error instanceof ApiError) || error.fieldErrors.length === 0) {
    formError.value = error instanceof ApiError ? error.message : '通信に失敗しました。もう一度お試しください'
    return
  }
  formError.value = '入力に誤りがあります。赤い文字のところを直してください'
  for (const { field, message } of error.fieldErrors) {
    const rowMatch = /^ingredients\[(\d+)\]\.quantity$/.exec(field)
    const row = rowMatch ? rows.value[Number(rowMatch[1])] : undefined
    if (row) row.error = message
    else if (field in validators) errors[field as Field] = message
  }
}

// ---- 入力の途中で画面を離れるときの確認 ----
const snapshot = () => JSON.stringify({ ...form, rows: rows.value.map(row => [row.ingredient.id, row.quantity]) })
const initialSnapshot = ref('')
const isDirty = computed(() => loadStatus.value === 'ready' && snapshot() !== initialSnapshot.value)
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
  <div
    v-if="loadStatus === 'error'"
    class="error-band"
    role="alert"
  >
    <p>通信に失敗しました。もう一度お試しください</p>
    <button
      type="button"
      @click="loadIngredients"
    >
      再読み込み
    </button>
  </div>

  <p
    v-else-if="loadStatus === 'loading'"
    class="loading"
  >
    読み込み中…
  </p>

  <form
    v-else
    class="recipe-form"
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
      <label for="recipe-name">料理名</label>
      <input
        id="recipe-name"
        v-model="form.name"
        type="text"
        autocomplete="off"
        placeholder="オムライス"
        :aria-invalid="Boolean(errors.name)"
        :aria-describedby="errors.name ? 'recipe-name-error' : undefined"
        @blur="validate('name')"
      >
      <p
        v-if="errors.name"
        id="recipe-name-error"
        class="field-error"
      >
        {{ errors.name }}
      </p>
    </div>

    <div class="field">
      <span
        id="category-label"
        class="label"
      >カテゴリ</span>
      <div
        class="choices"
        role="group"
        aria-labelledby="category-label"
      >
        <button
          v-for="category in CATEGORIES"
          :key="category.value"
          type="button"
          :aria-pressed="form.category === category.value"
          @click="form.category = category.value"
        >
          {{ category.label }}
        </button>
      </div>
      <p
        v-if="errors.category"
        class="field-error"
      >
        {{ errors.category }}
      </p>
    </div>

    <div class="field">
      <label for="servings">何人分</label>
      <div class="stepper">
        <button
          type="button"
          aria-label="1人分減らす"
          :disabled="servingsNumber <= 1"
          @click="changeServings(-1)"
        >
          −
        </button>
        <input
          id="servings"
          v-model="form.servings"
          type="text"
          inputmode="numeric"
          autocomplete="off"
          :aria-invalid="Boolean(errors.servings)"
          :aria-describedby="errors.servings ? 'servings-error' : undefined"
          @blur="validate('servings')"
        >
        <button
          type="button"
          aria-label="1人分増やす"
          :disabled="servingsNumber >= 99"
          @click="changeServings(1)"
        >
          ＋
        </button>
      </div>
      <p
        v-if="errors.servings"
        id="servings-error"
        class="field-error"
      >
        {{ errors.servings }}
      </p>
    </div>

    <fieldset class="field ingredients">
      <legend class="label">
        材料
      </legend>
      <ul
        v-if="rows.length > 0"
        class="rows"
      >
        <li
          v-for="(row, index) in rows"
          :key="row.key"
          class="row"
        >
          <label
            class="row-name"
            :for="`quantity-${row.key}`"
          >{{ row.ingredient.name }}</label>
          <input
            :id="`quantity-${row.key}`"
            v-model="row.quantity"
            class="row-quantity"
            type="text"
            inputmode="decimal"
            autocomplete="off"
            :aria-invalid="Boolean(row.error)"
            :aria-describedby="row.error ? `quantity-${row.key}-error` : undefined"
            @blur="validateRow(row)"
          >
          <span class="row-unit">{{ row.ingredient.unit }}</span>
          <span class="row-actions">
            <button
              type="button"
              :aria-label="`${row.ingredient.name}を上へ`"
              :disabled="index === 0"
              @click="moveRow(index, -1)"
            >↑</button>
            <button
              type="button"
              :aria-label="`${row.ingredient.name}を下へ`"
              :disabled="index === rows.length - 1"
              @click="moveRow(index, 1)"
            >↓</button>
            <button
              type="button"
              :aria-label="`${row.ingredient.name}を外す`"
              @click="removeRow(index)"
            >×</button>
          </span>
          <p
            v-if="row.error"
            :id="`quantity-${row.key}-error`"
            class="field-error row-error"
          >
            {{ row.error }}
          </p>
        </li>
      </ul>
      <button
        type="button"
        class="add-ingredient"
        :disabled="rows.length >= MAX_INGREDIENTS"
        @click="openPicker"
      >
        ＋ 材料を追加
      </button>
      <p
        v-if="errors.ingredients"
        class="field-error"
      >
        {{ errors.ingredients }}
      </p>
    </fieldset>

    <div class="field">
      <label for="instructions">作り方（任意）</label>
      <textarea
        id="instructions"
        v-model="form.instructions"
        rows="6"
        placeholder="1. 玉ねぎを切る"
        :aria-invalid="Boolean(errors.instructions)"
        :aria-describedby="errors.instructions ? 'instructions-error' : undefined"
        @blur="validate('instructions')"
      />
      <p
        v-if="errors.instructions"
        id="instructions-error"
        class="field-error"
      >
        {{ errors.instructions }}
      </p>
    </div>

    <p
      class="estimate"
      aria-live="polite"
    >
      費用の目安: 全体 {{ formatYen(estimate.totalCost) }} ・ 1人分 {{ formatYen(estimate.costPerServing) }}
    </p>

    <button
      type="submit"
      class="submit"
      :disabled="submitting"
    >
      {{ submitting ? '保存中…' : '保存する' }}
    </button>
  </form>

  <BottomSheet
    v-model:open="pickerOpen"
    :title="pickerMode === 'list' ? '材料を選ぶ' : '食材を登録して追加'"
  >
    <template v-if="pickerMode === 'list'">
      <label
        for="picker-search"
        class="visually-hidden"
      >食材の名前で検索</label>
      <input
        id="picker-search"
        v-model="pickerQuery"
        class="picker-search"
        type="search"
        placeholder="🔍 食材の名前で検索"
      >
      <ul class="picker-list">
        <li
          v-for="ingredient in availableIngredients"
          :key="ingredient.id"
        >
          <button
            type="button"
            @click="addRow(ingredient)"
          >
            <span>{{ ingredient.name }}</span>
            <span class="picker-unit">{{ ingredient.unit }}</span>
          </button>
        </li>
      </ul>
      <p
        v-if="availableIngredients.length === 0"
        class="picker-empty"
      >
        選べる食材がありません
      </p>
      <button
        type="button"
        class="picker-new"
        @click="pickerMode = 'new'"
      >
        ＋ 一覧にない食材を登録する
      </button>
    </template>
    <IngredientForm
      v-else
      :ingredient="null"
      :submit="createAndAdd"
      id-prefix="new-ingredient-"
    />
  </BottomSheet>

  <ConfirmDialog
    v-model:open="discardOpen"
    message="入力した内容を破棄しますか？"
    confirm-label="破棄する"
    @confirm="discard"
  />
</template>

<style scoped>
.recipe-form {
  display: grid;
  gap: var(--space-6);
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

.choices {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
}

.choices button {
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: 999px;
  background: var(--color-surface);
  cursor: pointer;
}

.choices button[aria-pressed="true"] {
  border-color: var(--color-primary);
  background: var(--color-primary);
  color: var(--color-on-primary);
  font-weight: 700;
}

.stepper {
  display: flex;
  gap: var(--space-2);
  align-items: center;
}

.stepper input {
  width: 4em;
  text-align: center;
}

.stepper button,
.row-actions button {
  width: var(--tap-size);
  height: var(--tap-size);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
  cursor: pointer;
}

button:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}

.rows {
  display: grid;
  gap: var(--space-2);
  margin: 0;
  padding: 0;
  list-style: none;
}

.row {
  display: grid;
  grid-template-columns: 1fr 5em auto;
  grid-template-areas:
    "name quantity unit"
    "actions actions actions"
    "error error error";
  gap: var(--space-1) var(--space-2);
  align-items: center;
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

.row-name {
  grid-area: name;
  font-weight: 400;
  overflow-wrap: anywhere;
}

.row-quantity {
  grid-area: quantity;
  text-align: right;
}

.row-unit {
  grid-area: unit;
}

.row-actions {
  display: flex;
  grid-area: actions;
  gap: var(--space-2);
  justify-content: flex-end;
}

.row-error {
  grid-area: error;
}

.add-ingredient,
.picker-new {
  min-height: var(--tap-size);
  border: 1px dashed var(--color-primary);
  border-radius: var(--radius);
  background: none;
  color: var(--color-primary);
  font-weight: 700;
  cursor: pointer;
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

.estimate {
  margin: 0;
  padding: var(--space-3);
  border-radius: var(--radius);
  background: var(--color-surface);
  font-weight: 700;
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

.picker-search {
  margin-bottom: var(--space-3);
}

.picker-list {
  display: grid;
  max-height: 50dvh;
  margin: 0 0 var(--space-3);
  padding: 0;
  overflow-y: auto;
  list-style: none;
}

.picker-list button {
  display: flex;
  justify-content: space-between;
  width: 100%;
  min-height: var(--tap-size);
  padding: 0 var(--space-2);
  border: none;
  border-bottom: 1px solid var(--color-border);
  background: none;
  text-align: left;
  cursor: pointer;
}

.picker-unit,
.picker-empty {
  color: var(--color-muted);
}

.picker-new {
  width: 100%;
}
</style>
