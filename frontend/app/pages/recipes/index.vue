<script setup lang="ts">
// S-02 レシピ一覧（画面設計書 S-02）
import type { RecipeFilters, RecipeSummary } from '~/composables/useRecipes'
import type { Category } from '~/utils/recipe'

definePageMeta({ title: 'レシピ' })
useHead({ title: 'レシピ | recipe-wallet' })

const SEARCH_DELAY_MS = 300

const route = useRoute()
const router = useRouter()
const { list } = useRecipes()
const { list: listIngredients } = useIngredients()

// 検索の条件は URL に残す（/recipes?q=卵&category=dish）。戻ってきたときに同じ条件で表示するため
const filters = computed<RecipeFilters>(() => {
  const q = typeof route.query.q === 'string' ? route.query.q.trim() : ''
  const category = isCategory(route.query.category) ? route.query.category : undefined
  return { q: q || undefined, category }
})
const hasFilters = computed(() => Boolean(filters.value.q || filters.value.category))

const recipes = ref<RecipeSummary[]>([])
const status = ref<'loading' | 'ready' | 'error'>('loading')
// レシピも食材もまだないときは、先に食材の登録を案内する（レシピの材料は食材から選ぶため）
const hasIngredients = ref(true)

async function load() {
  status.value = 'loading'
  try {
    recipes.value = await list(filters.value)
    if (recipes.value.length === 0 && !hasFilters.value) {
      hasIngredients.value = (await listIngredients()).length > 0
    }
    status.value = 'ready'
  }
  catch {
    status.value = 'error'
  }
}

// 条件の中身が変わったときだけ読み直す（URL が同じ条件で置き換わっただけでは読み直さない）
watch(() => JSON.stringify(filters.value), load, { immediate: true })

// 検索の欄は、入力が止まってから 0.3 秒後に URL を変える（1文字ごとにサーバーを呼ばないため）
const keyword = ref(filters.value.q ?? '')
let timer: ReturnType<typeof setTimeout> | undefined

function updateQuery(changes: { q?: string, category?: Category | undefined }) {
  const next = { ...filters.value, ...changes }
  router.replace({ query: { ...(next.q ? { q: next.q } : {}), ...(next.category ? { category: next.category } : {}) } })
}

watch(keyword, (value) => {
  clearTimeout(timer)
  timer = setTimeout(() => updateQuery({ q: value.trim() || undefined }), SEARCH_DELAY_MS)
})
onBeforeUnmount(() => clearTimeout(timer))

function selectCategory(category: Category | undefined) {
  updateQuery({ category })
}
</script>

<template>
  <section class="recipes">
    <h1 class="visually-hidden">
      レシピ一覧
    </h1>

    <div class="search">
      <label
        for="recipe-search"
        class="visually-hidden"
      >料理名・材料で検索</label>
      <input
        id="recipe-search"
        v-model="keyword"
        type="search"
        placeholder="🔍 料理名・材料で検索"
      >
    </div>

    <div
      class="categories"
      role="group"
      aria-label="カテゴリ"
    >
      <button
        type="button"
        :aria-pressed="!filters.category"
        @click="selectCategory(undefined)"
      >
        すべて
      </button>
      <button
        v-for="category in CATEGORIES"
        :key="category.value"
        type="button"
        :aria-pressed="filters.category === category.value"
        @click="selectCategory(category.value)"
      >
        {{ category.label }}
      </button>
    </div>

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

    <template v-else-if="recipes.length === 0">
      <p
        v-if="hasFilters"
        class="empty"
      >
        条件に合うレシピはありません
      </p>
      <div
        v-else-if="!hasIngredients"
        class="empty"
      >
        <p>まずは食材を登録しましょう</p>
        <p class="hint">
          レシピの材料は、登録した食材から選びます
        </p>
        <NuxtLink
          to="/ingredients"
          class="primary"
        >
          食材を登録する
        </NuxtLink>
      </div>
      <div
        v-else
        class="empty"
      >
        <p>まだレシピがありません</p>
        <NuxtLink
          to="/recipes/new"
          class="primary"
        >
          レシピを登録する
        </NuxtLink>
      </div>
    </template>

    <ul
      v-else
      class="list"
    >
      <li
        v-for="recipe in recipes"
        :key="recipe.id"
      >
        <NuxtLink
          :to="`/recipes/${recipe.id}`"
          class="item"
        >
          <span class="name">{{ recipe.name }}</span>
          <span class="category">{{ categoryLabel(recipe.category) }}</span>
          <span class="meta">{{ recipe.servings }}人分 ・ 1人分 {{ formatYen(recipe.costPerServing) }}</span>
        </NuxtLink>
      </li>
    </ul>

    <NuxtLink
      v-if="hasIngredients"
      to="/recipes/new"
      class="fab"
      aria-label="レシピを登録"
    >
      <span aria-hidden="true">＋</span>
    </NuxtLink>
  </section>
</template>

<style scoped>
.recipes {
  /* 右下の追加ボタンに、最後のレシピが隠れないようにする */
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

.categories {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
  margin: var(--space-3) 0 var(--space-4);
}

.categories button {
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: 999px;
  background: var(--color-surface);
  cursor: pointer;
}

.categories button[aria-pressed="true"] {
  border-color: var(--color-primary);
  background: var(--color-primary);
  color: var(--color-on-primary);
  font-weight: 700;
}

.list {
  display: grid;
  gap: var(--space-2);
  margin: 0;
  padding: 0;
  list-style: none;
}

.item {
  display: grid;
  grid-template-columns: 1fr auto;
  gap: var(--space-1) var(--space-3);
  padding: var(--space-3) var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
  color: var(--color-text);
  text-decoration: none;
}

.name {
  font-weight: 700;
}

.category {
  color: var(--color-muted);
  font-size: 0.875rem;
}

.meta {
  grid-column: 1 / -1;
  color: var(--color-muted);
  font-size: 0.875rem;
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

.empty {
  margin-top: var(--space-8);
  text-align: center;
}

.hint {
  color: var(--color-muted);
  font-size: 0.875rem;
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

.error-band {
  padding: var(--space-3) var(--space-4);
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

.fab {
  position: fixed;
  right: var(--space-4);
  bottom: calc(var(--bottom-offset) + var(--space-4));
  display: flex;
  align-items: center;
  justify-content: center;
  width: 56px;
  height: 56px;
  border-radius: 50%;
  background: var(--color-primary);
  color: var(--color-on-primary);
  font-size: 1.75rem;
  text-decoration: none;
  box-shadow: 0 2px 8px rgb(0 0 0 / 30%);
}
</style>
