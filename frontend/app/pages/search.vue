<script setup lang="ts">
// S-06 家にある食材から探す（画面設計書 S-06）
import type { Ingredient } from '~/composables/useIngredients'
import type { RecipeMatch } from '~/composables/useRecipes'

definePageMeta({ title: '探す' })
useHead({ title: '探す | recipe-wallet' })

// 選んだ食材は、ほかの画面に移っても覚えておく（ブラウザを閉じるまで）。
// sessionStorage は、タブを閉じると消える保存場所
const STORAGE_KEY = 'search.ingredientIds'

function loadSelected(): number[] {
  try {
    const value: unknown = JSON.parse(sessionStorage.getItem(STORAGE_KEY) ?? '[]')
    return Array.isArray(value) ? value.filter(id => Number.isInteger(id)) : []
  }
  catch {
    return []
  }
}

const { list: listIngredients } = useIngredients()
const { byIngredients } = useRecipes()

const ingredients = ref<Ingredient[]>([])
const ingredientsStatus = ref<'loading' | 'ready' | 'error'>('loading')
const selected = ref<number[]>(loadSelected())

// 食材の名前で絞り込む（ひらがな・カタカナの違いは気にしない）
const keyword = ref('')
const visibleIngredients = computed(() => {
  const normalized = normalizeForSearch(keyword.value.trim())
  if (!normalized) return ingredients.value
  return ingredients.value.filter(ingredient => normalizeForSearch(ingredient.name).includes(normalized))
})

async function loadIngredients() {
  ingredientsStatus.value = 'loading'
  try {
    ingredients.value = await listIngredients()
    // 覚えていた食材のうち、もう削除されたものは外す
    const existing = new Set(ingredients.value.map(ingredient => ingredient.id))
    selected.value = selected.value.filter(id => existing.has(id))
    ingredientsStatus.value = 'ready'
  }
  catch {
    ingredientsStatus.value = 'error'
  }
}

onMounted(loadIngredients)

function isSelected(id: number) {
  return selected.value.includes(id)
}

function toggle(id: number) {
  selected.value = isSelected(id) ? selected.value.filter(value => value !== id) : [...selected.value, id]
}

function clearSelection() {
  selected.value = []
}

// 選ぶたびにサーバーに聞いて、下の結果を変える
const results = ref<RecipeMatch[]>([])
const resultsStatus = ref<'idle' | 'loading' | 'ready' | 'error'>('idle')
// 続けて押したとき、前に聞いた答えが後から届いても使わないよう、何回目の問い合わせかを数える
let requestCount = 0

async function search() {
  const requestId = ++requestCount
  if (selected.value.length === 0) {
    results.value = []
    resultsStatus.value = 'idle'
    return
  }
  resultsStatus.value = 'loading'
  try {
    const found = await byIngredients(selected.value)
    if (requestId !== requestCount) return
    results.value = found
    resultsStatus.value = 'ready'
  }
  catch {
    if (requestId !== requestCount) return
    resultsStatus.value = 'error'
  }
}

watch(selected, ids => sessionStorage.setItem(STORAGE_KEY, JSON.stringify(ids)))
// 食材の一覧を読んだあと（消された食材を外したあと）から探す。
// 2つをまとめて見るので、読み終わりと選び直しが同時に起きても、問い合わせは1回になる
watch([selected, ingredientsStatus], ([, status]) => {
  if (status === 'ready') search()
})
</script>

<template>
  <section class="search-page">
    <h1 class="visually-hidden">
      家にある食材から探す
    </h1>

    <div
      v-if="ingredientsStatus === 'error'"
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

    <div
      v-else-if="ingredientsStatus === 'loading'"
      class="skeletons"
    >
      <span class="visually-hidden">読み込み中</span>
      <div
        v-for="n in 2"
        :key="n"
        class="skeleton"
        aria-hidden="true"
      />
    </div>

    <div
      v-else-if="ingredients.length === 0"
      class="empty"
    >
      <p>まずは食材を登録しましょう</p>
      <p class="hint">
        登録した食材から、家にあるものを選んで探します
      </p>
      <NuxtLink
        to="/ingredients"
        class="primary"
      >
        食材を登録する
      </NuxtLink>
    </div>

    <template v-else>
      <div class="lead">
        <p id="pick-label">
          家にある食材を選んでください
        </p>
        <button
          v-if="selected.length > 0"
          type="button"
          class="clear"
          @click="clearSelection"
        >
          すべて外す
        </button>
      </div>

      <label
        for="ingredient-filter"
        class="visually-hidden"
      >食材の名前で絞り込み</label>
      <input
        id="ingredient-filter"
        v-model="keyword"
        type="search"
        class="filter"
        placeholder="🔍 食材の名前で絞り込み"
      >

      <div
        class="chips"
        role="group"
        aria-labelledby="pick-label"
      >
        <button
          v-for="ingredient in visibleIngredients"
          :key="ingredient.id"
          type="button"
          class="chip"
          :aria-pressed="isSelected(ingredient.id)"
          @click="toggle(ingredient.id)"
        >
          <span
            v-if="isSelected(ingredient.id)"
            aria-hidden="true"
          >✓</span>{{ ingredient.name }}
        </button>
        <p
          v-if="visibleIngredients.length === 0"
          class="hint"
        >
          見つかりません
        </p>
      </div>

      <!-- 結果が変わったことを、画面読み上げソフトにも伝える -->
      <div
        class="results"
        aria-live="polite"
      >
        <p
          v-if="resultsStatus === 'idle'"
          class="hint"
        >
          食材を選ぶと、作れるレシピが出ます
        </p>

        <div
          v-else-if="resultsStatus === 'error'"
          class="error-band"
          role="alert"
        >
          <p>通信に失敗しました。もう一度お試しください</p>
          <button
            type="button"
            @click="search"
          >
            再読み込み
          </button>
        </div>

        <p
          v-else-if="resultsStatus === 'loading' && results.length === 0"
          class="hint"
        >
          探しています…
        </p>

        <template v-else>
          <h2>作れるレシピ（{{ results.length }}件）</h2>
          <p
            v-if="results.length === 0"
            class="hint"
          >
            選んだ食材を使うレシピはありません
          </p>
          <ul
            v-else
            class="list"
          >
            <li
              v-for="recipe in results"
              :key="recipe.id"
            >
              <NuxtLink
                :to="`/recipes/${recipe.id}`"
                class="item"
              >
                <span class="name">{{ recipe.name }}</span>
                <span
                  v-if="recipe.missingCount === 0"
                  class="badge ready"
                >すぐ作れる！</span>
                <span
                  v-else
                  class="badge"
                >足りない: {{ recipe.missingCount }}つ</span>
                <span
                  v-if="recipe.missingCount > 0"
                  class="missing"
                >{{ recipe.missing.map(ingredient => ingredient.name).join('、') }}</span>
                <span class="meta">材料 {{ recipe.totalIngredients }}つ ・ 1人分 {{ formatYen(recipe.costPerServing) }}</span>
              </NuxtLink>
            </li>
          </ul>
        </template>
      </div>
    </template>
  </section>
</template>

<style scoped>
.lead {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-2);
}

.lead p {
  margin: 0;
  font-weight: 700;
}

.clear {
  min-height: var(--tap-size);
  padding: 0 var(--space-2);
  border: none;
  background: none;
  color: var(--color-primary);
  cursor: pointer;
}

.filter {
  width: 100%;
  min-height: var(--tap-size);
  margin-top: var(--space-2);
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

.chips {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
  margin: var(--space-3) 0 var(--space-6);
}

.chip {
  display: inline-flex;
  gap: var(--space-1);
  align-items: center;
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: 999px;
  background: var(--color-surface);
  color: var(--color-text);
  overflow-wrap: anywhere;
  cursor: pointer;
}

.chip[aria-pressed="true"] {
  border-color: var(--color-primary);
  background: var(--color-primary);
  color: var(--color-on-primary);
  font-weight: 700;
}

h2 {
  margin: 0 0 var(--space-2);
  font-size: 1.125rem;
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
  align-items: center;
  padding: var(--space-3) var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
  color: var(--color-text);
  text-decoration: none;
}

.name {
  font-weight: 700;
  overflow-wrap: anywhere;
}

.badge {
  color: var(--color-muted);
  font-size: 0.875rem;
}

.badge.ready {
  padding: var(--space-1) var(--space-2);
  border-radius: 999px;
  background: var(--color-success-bg);
  color: var(--color-success);
  font-weight: 700;
}

.missing {
  grid-column: 1 / -1;
  color: var(--color-danger);
  font-size: 0.875rem;
  overflow-wrap: anywhere;
}

.meta {
  grid-column: 1 / -1;
  color: var(--color-muted);
  font-size: 0.875rem;
}

.hint {
  margin: 0;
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
</style>
