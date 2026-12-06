<script setup lang="ts">
// S-03 レシピ詳細（画面設計書 S-03）
import type { RecipeDetail } from '~/composables/useRecipes'

definePageMeta({ title: 'レシピ', back: true })

const route = useRoute()
const { get, remove } = useRecipes()
const { showToast } = useToast()

const recipe = ref<RecipeDetail | null>(null)
const status = ref<'loading' | 'ready' | 'not-found' | 'error'>('loading')

useHead({ title: () => `${recipe.value?.name ?? 'レシピ'} | recipe-wallet` })

async function load() {
  const id = Number(route.params.id)
  if (!Number.isInteger(id) || id <= 0) {
    status.value = 'not-found'
    return
  }
  status.value = 'loading'
  try {
    recipe.value = await get(id)
    status.value = 'ready'
  }
  catch (error) {
    // ほかのユーザーのレシピも「ない」として 404 が返る（要件定義書 T-11）
    status.value = error instanceof ApiError && error.status === 404 ? 'not-found' : 'error'
  }
}

onMounted(load)

// 右上の ⋮ のメニュー（編集・削除）
const menuOpen = ref(false)
const confirmOpen = ref(false)
const deleteError = ref('')

async function confirmDelete() {
  confirmOpen.value = false
  if (!recipe.value) return
  deleteError.value = ''
  try {
    await remove(recipe.value.id)
    showToast('削除しました')
    await navigateTo('/recipes', { replace: true })
  }
  catch (error) {
    deleteError.value = error instanceof ApiError ? error.message : '通信に失敗しました。もう一度お試しください'
  }
}
</script>

<template>
  <section class="recipe-detail">
    <div
      v-if="status === 'loading'"
      class="skeletons"
    >
      <span class="visually-hidden">読み込み中</span>
      <div
        class="skeleton title"
        aria-hidden="true"
      />
      <div
        class="skeleton"
        aria-hidden="true"
      />
    </div>

    <div
      v-else-if="status === 'not-found'"
      class="empty"
    >
      <p>見つかりませんでした</p>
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
        @click="load"
      >
        再読み込み
      </button>
    </div>

    <template v-else-if="recipe">
      <div class="heading">
        <div>
          <h1>{{ recipe.name }}</h1>
          <p class="meta">
            {{ categoryLabel(recipe.category) }} ・ {{ recipe.servings }}人分
          </p>
        </div>
        <div class="menu">
          <button
            type="button"
            class="menu-button"
            aria-label="レシピの操作"
            aria-controls="recipe-menu"
            :aria-expanded="menuOpen"
            @click="menuOpen = !menuOpen"
          >
            <span aria-hidden="true">⋮</span>
          </button>
          <ul
            v-show="menuOpen"
            id="recipe-menu"
            class="menu-list"
          >
            <li>
              <NuxtLink :to="`/recipes/${recipe.id}/edit`">
                編集
              </NuxtLink>
            </li>
            <li>
              <button
                type="button"
                class="danger"
                @click="menuOpen = false; confirmOpen = true"
              >
                削除
              </button>
            </li>
          </ul>
        </div>
      </div>

      <p
        v-if="deleteError"
        class="error-band"
        role="alert"
      >
        {{ deleteError }}
      </p>

      <div class="cost">
        <p class="cost-values">
          <span>全体 <strong>{{ formatYen(recipe.totalCost) }}</strong></span>
          <span>1人分 <strong>{{ formatYen(recipe.costPerServing) }}</strong></span>
        </p>
        <p class="cost-note">
          登録した食材の値段から計算した目安です
        </p>
      </div>

      <h2>材料</h2>
      <table class="ingredients">
        <caption class="visually-hidden">
          材料と費用
        </caption>
        <thead class="visually-hidden">
          <tr>
            <th scope="col">
              材料
            </th>
            <th scope="col">
              量
            </th>
            <th scope="col">
              費用
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="ingredient in recipe.ingredients"
            :key="ingredient.ingredientId"
          >
            <th scope="row">
              {{ ingredient.name }}
            </th>
            <td>{{ formatQuantity(ingredient.quantity) }}{{ ingredient.unit }}</td>
            <td>{{ formatYen(ingredient.cost) }}</td>
          </tr>
        </tbody>
      </table>

      <template v-if="recipe.instructions">
        <h2>作り方</h2>
        <!-- 改行をそのまま見せる（pre-wrap）。テンプレートの改行や空白が混ざらないよう v-text で入れる。
             v-text は文字として入れるので、HTML としては扱われない（要件定義書 T-13） -->
        <p
          class="instructions"
          v-text="recipe.instructions"
        />
      </template>

      <!-- 画面の下に固定し、スクロールしても押せるようにする（画面設計書 S-03） -->
      <div class="cooked-bar">
        <NuxtLink
          :to="`/logs/new?recipeId=${recipe.id}`"
          class="cooked"
        >
          作った！
        </NuxtLink>
      </div>
    </template>

    <ConfirmDialog
      v-model:open="confirmOpen"
      :message="`『${recipe?.name ?? ''}』を削除しますか？`"
      confirm-label="削除する"
      @confirm="confirmDelete"
    />
  </section>
</template>

<style scoped>
/* 下に固定した「作った！」に、最後の行が隠れないようにする */
.recipe-detail {
  padding-bottom: calc(var(--tap-size) + var(--space-8));
}

.cooked-bar {
  position: fixed;
  right: 0;
  bottom: var(--bottom-offset);
  left: 0;
  z-index: 5;
  padding: var(--space-2) var(--space-4);
  border-top: 1px solid var(--color-border);
  background: var(--color-bg);
}

.cooked {
  display: flex;
  align-items: center;
  justify-content: center;
  max-width: 720px;
  min-height: var(--tap-size);
  margin: 0 auto;
  border-radius: var(--radius);
  background: var(--color-primary);
  color: var(--color-on-primary);
  font-weight: 700;
  text-decoration: none;
}

/* 広い画面: 左のタブの右側に置く */
@media (min-width: 768px) {
  .cooked-bar {
    left: var(--side-nav-width);
  }
}

.heading {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: var(--space-2);
}

h1 {
  margin: 0;
  font-size: 1.5rem;
  overflow-wrap: anywhere;
}

h2 {
  margin: var(--space-6) 0 var(--space-2);
  font-size: 1.125rem;
}

.meta {
  margin: var(--space-1) 0 0;
  color: var(--color-muted);
}

.menu {
  position: relative;
}

.menu-button {
  width: var(--tap-size);
  height: var(--tap-size);
  border: none;
  background: none;
  font-size: 1.5rem;
  cursor: pointer;
}

.menu-list {
  position: absolute;
  right: 0;
  z-index: 5;
  min-width: 140px;
  margin: 0;
  padding: var(--space-1) 0;
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
  list-style: none;
}

.menu-list a,
.menu-list button {
  display: flex;
  align-items: center;
  width: 100%;
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border: none;
  background: none;
  color: var(--color-text);
  text-align: left;
  text-decoration: none;
  cursor: pointer;
}

.menu-list .danger {
  color: var(--color-danger);
}

.cost {
  margin-top: var(--space-4);
  padding: var(--space-3) var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

.cost-values {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2) var(--space-6);
  margin: 0;
}

.cost-values strong {
  font-size: 1.75rem;
}

.cost-note {
  margin: var(--space-1) 0 0;
  color: var(--color-muted);
  font-size: 0.875rem;
}

.ingredients {
  width: 100%;
  border-collapse: collapse;
}

.ingredients th,
.ingredients td {
  padding: var(--space-2) 0;
  border-bottom: 1px solid var(--color-border);
  text-align: right;
}

.ingredients th {
  font-weight: 400;
  text-align: left;
  overflow-wrap: anywhere;
}

.ingredients td:last-child {
  width: 6em;
}

.instructions {
  margin: 0;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}

.skeletons {
  display: grid;
  gap: var(--space-3);
}

.skeleton {
  height: 96px;
  border-radius: var(--radius);
  background: var(--color-border);
  opacity: 0.5;
}

.skeleton.title {
  height: 40px;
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
  margin: var(--space-3) 0;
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
