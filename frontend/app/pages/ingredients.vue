<script setup lang="ts">
// S-05 食材（画面設計書 S-05）
import type { Ingredient, IngredientInput } from '~/composables/useIngredients'

definePageMeta({ title: '食材', back: true })
useHead({ title: '食材 | recipe-wallet' })

const { list, create, update, remove } = useIngredients()
const { showToast } = useToast()

// 一覧の読み込み
const ingredients = ref<Ingredient[]>([])
const status = ref<'loading' | 'ready' | 'error'>('loading')

async function load() {
  status.value = 'loading'
  await refresh()
}

// 保存・削除のあとは、読み込み中の表示を出さずに一覧を取り直す（並び順はサーバーに合わせる）
async function refresh() {
  try {
    ingredients.value = await list()
    status.value = 'ready'
  }
  catch {
    status.value = 'error'
  }
}

onMounted(load)

// 名前で探す（画面の中で絞り込む）
const query = ref('')
const filtered = computed(() => {
  const keyword = normalizeForSearch(query.value.trim())
  if (!keyword) return ingredients.value
  return ingredients.value.filter(ingredient => normalizeForSearch(ingredient.name).includes(keyword))
})

// 登録・編集のボトムシート
const sheetOpen = ref(false)
const editing = ref<Ingredient | null>(null)
// 開くたびにフォームを作り直して、前に入れた値やエラーを残さない
const formKey = ref(0)
const deleteError = ref('')
// レシピで使われていて消せないときの、使っているレシピ（A-08 の 409）
const usedInRecipes = ref<{ id: number, name: string }[]>([])

function openSheet(ingredient: Ingredient | null) {
  editing.value = ingredient
  deleteError.value = ''
  usedInRecipes.value = []
  formKey.value++
  sheetOpen.value = true
}

async function submit(input: IngredientInput) {
  if (editing.value) await update(editing.value.id, input)
  else await create(input)
  sheetOpen.value = false
  showToast('保存しました')
  await refresh()
}

// 削除
const confirmOpen = ref(false)

async function confirmDelete() {
  const target = editing.value
  confirmOpen.value = false
  if (!target) return
  try {
    await remove(target.id)
    sheetOpen.value = false
    showToast('削除しました')
    await refresh()
  }
  catch (error) {
    if (error instanceof ApiError && error.status === 409 && Array.isArray(error.data.recipes)) {
      deleteError.value = 'この食材は次のレシピで使われているため削除できません'
      usedInRecipes.value = error.data.recipes as { id: number, name: string }[]
      return
    }
    deleteError.value = error instanceof ApiError ? error.message : '通信に失敗しました。もう一度お試しください'
  }
}
</script>

<template>
  <section class="ingredients">
    <h1 class="visually-hidden">
      食材
    </h1>

    <div
      v-if="status === 'error'"
      class="error-band"
      role="alert"
    >
      <p>通信に失敗しました。もう一度お試しください</p>
      <button
        type="button"
        @click="load"
      >
        再読み込み
      </button>
    </div>

    <div
      v-else-if="status === 'loading'"
      class="skeletons"
    >
      <span class="visually-hidden">読み込み中</span>
      <div
        v-for="n in 3"
        :key="n"
        class="skeleton"
        aria-hidden="true"
      />
    </div>

    <div
      v-else-if="ingredients.length === 0"
      class="empty"
    >
      <p>まだ食材がありません</p>
      <button
        type="button"
        class="primary"
        @click="openSheet(null)"
      >
        食材を登録する
      </button>
    </div>

    <template v-else>
      <div class="search">
        <label
          for="ingredient-search"
          class="visually-hidden"
        >食材の名前で検索</label>
        <input
          id="ingredient-search"
          v-model="query"
          type="search"
          placeholder="🔍 食材の名前で検索"
        >
      </div>

      <p
        v-if="filtered.length === 0"
        class="no-match"
      >
        「{{ query.trim() }}」に合う食材はありません
      </p>
      <ul
        v-else
        class="list"
      >
        <li
          v-for="ingredient in filtered"
          :key="ingredient.id"
        >
          <button
            type="button"
            class="item"
            @click="openSheet(ingredient)"
          >
            <span class="name">{{ ingredient.name }}</span>
            <span class="amount">
              {{ formatQuantity(ingredient.purchaseQuantity) }}{{ ingredient.unit }} {{ formatYen(ingredient.purchasePrice) }}
            </span>
            <span class="per-unit">1{{ ingredient.unit }}あたり {{ formatYen(ingredient.unitPrice) }}</span>
          </button>
        </li>
      </ul>
    </template>

    <button
      v-if="status === 'ready'"
      type="button"
      class="fab"
      aria-label="食材を追加"
      @click="openSheet(null)"
    >
      <span aria-hidden="true">＋</span>
    </button>

    <BottomSheet
      v-model:open="sheetOpen"
      :title="editing ? '食材を編集' : '食材を登録'"
    >
      <div
        v-if="deleteError"
        class="delete-error"
        role="alert"
      >
        <p>{{ deleteError }}</p>
        <ul v-if="usedInRecipes.length > 0">
          <li
            v-for="recipe in usedInRecipes"
            :key="recipe.id"
          >
            <NuxtLink :to="`/recipes/${recipe.id}`">
              {{ recipe.name }}
            </NuxtLink>
          </li>
        </ul>
      </div>
      <IngredientForm
        :key="formKey"
        :ingredient="editing"
        :submit="submit"
        @delete="confirmOpen = true"
      />
    </BottomSheet>

    <ConfirmDialog
      v-model:open="confirmOpen"
      :message="`『${editing?.name ?? ''}』を削除しますか？`"
      confirm-label="削除する"
      @confirm="confirmDelete"
    />
  </section>
</template>

<style scoped>
.ingredients {
  /* 右下の追加ボタンに、最後の食材が隠れないようにする */
  padding-bottom: calc(var(--tap-size) + var(--space-8));
}

.search input {
  width: 100%;
  min-height: var(--tap-size);
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

.list {
  display: grid;
  gap: var(--space-2);
  margin: var(--space-4) 0 0;
  padding: 0;
  list-style: none;
}

.item {
  display: grid;
  grid-template-columns: 1fr auto;
  gap: 0 var(--space-3);
  width: 100%;
  min-height: var(--tap-size);
  padding: var(--space-3) var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
  text-align: left;
  cursor: pointer;
}

.name {
  font-weight: 700;
}

.amount {
  text-align: right;
}

.per-unit {
  grid-column: 2;
  color: var(--color-muted);
  font-size: 0.875rem;
  text-align: right;
}

.skeletons {
  display: grid;
  gap: var(--space-2);
}

.skeleton {
  height: 72px;
  border-radius: var(--radius);
  background: var(--color-border);
  opacity: 0.5;
}

.empty,
.no-match {
  margin-top: var(--space-8);
  text-align: center;
}

.no-match {
  color: var(--color-muted);
}

.error-band,
.delete-error {
  padding: var(--space-3) var(--space-4);
  border-radius: var(--radius);
  background: var(--color-danger-bg);
  color: var(--color-danger);
}

.error-band p,
.delete-error {
  margin: 0 0 var(--space-2);
}

.delete-error p {
  margin: 0;
}

.delete-error ul {
  margin: var(--space-2) 0 0;
  padding-left: var(--space-6);
}

.delete-error a {
  color: inherit;
}

.error-band button,
.primary {
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border-radius: var(--radius);
  font-weight: 700;
  cursor: pointer;
}

.error-band button {
  border: 1px solid var(--color-danger);
  background: none;
  color: var(--color-danger);
}

.primary {
  border: none;
  background: var(--color-primary);
  color: var(--color-on-primary);
}

.fab {
  position: fixed;
  right: var(--space-4);
  bottom: calc(var(--bottom-offset) + var(--space-4));
  width: 56px;
  height: 56px;
  border: none;
  border-radius: 50%;
  background: var(--color-primary);
  color: var(--color-on-primary);
  font-size: 1.75rem;
  box-shadow: 0 2px 8px rgb(0 0 0 / 30%);
  cursor: pointer;
}
</style>
