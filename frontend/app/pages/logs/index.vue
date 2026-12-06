<script setup lang="ts">
// S-07a 記録（作った記録の一覧）（画面設計書 S-07a）
// 上の「作った ／ 買い物」の切り替えは、買い物の記録（S-08）ができたら足す
import type { CookingLogSummary } from '~/composables/useCookingLogs'
import type { RecipeSummary } from '~/composables/useRecipes'

definePageMeta({ title: '記録' })
useHead({ title: '記録 | recipe-wallet' })

const route = useRoute()
const router = useRouter()
const { list } = useCookingLogs()
const { list: listRecipes } = useRecipes()

// 見ている月は URL に残す（/logs?month=2026-11）。詳細から戻ってきたときに同じ月を表示するため
const thisMonth = currentMonth()
const month = computed(() => (isMonthString(route.query.month) ? route.query.month : thisMonth))
// 未来の記録は入れられないので、今月より先には進めない
const canGoNext = computed(() => month.value < thisMonth)

function changeMonth(delta: number) {
  const next = shiftMonth(month.value, delta)
  router.replace({ query: next === thisMonth ? {} : { month: next } })
}

const logs = ref<CookingLogSummary[]>([])
const status = ref<'loading' | 'ready' | 'error'>('loading')

async function load() {
  status.value = 'loading'
  try {
    logs.value = await list(month.value)
    status.value = 'ready'
  }
  catch {
    status.value = 'error'
  }
}

watch(month, load, { immediate: true })

// 同じ日の記録をまとめる（サーバーが日付の新しい順に返すので、その順のまま）
const groups = computed(() => {
  const result: { date: string, logs: CookingLogSummary[] }[] = []
  for (const log of logs.value) {
    const last = result.at(-1)
    if (last?.date === log.cookedOn) last.logs.push(log)
    else result.push({ date: log.cookedOn, logs: [log] })
  }
  return result
})

// ---- （＋）: 作ったレシピを選ぶボトムシート ----
const pickerOpen = ref(false)
const pickerQuery = ref('')
const recipes = ref<RecipeSummary[]>([])
const recipesStatus = ref<'idle' | 'loading' | 'ready' | 'error'>('idle')

const visibleRecipes = computed(() => {
  const keyword = normalizeForSearch(pickerQuery.value.trim())
  if (!keyword) return recipes.value
  return recipes.value.filter(recipe => normalizeForSearch(recipe.name).includes(keyword))
})

async function openPicker() {
  pickerQuery.value = ''
  pickerOpen.value = true
  recipesStatus.value = 'loading'
  try {
    recipes.value = await listRecipes()
    recipesStatus.value = 'ready'
  }
  catch {
    recipesStatus.value = 'error'
  }
}
</script>

<template>
  <section class="logs">
    <h1 class="visually-hidden">
      作った記録
    </h1>

    <div class="month">
      <button
        type="button"
        aria-label="前の月"
        @click="changeMonth(-1)"
      >
        <span aria-hidden="true">‹</span>
      </button>
      <p aria-live="polite">
        {{ formatMonth(month) }}
      </p>
      <button
        type="button"
        aria-label="次の月"
        :disabled="!canGoNext"
        @click="changeMonth(1)"
      >
        <span aria-hidden="true">›</span>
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

    <div
      v-else-if="logs.length === 0"
      class="empty"
    >
      <p>この月の記録はありません</p>
      <p class="hint">
        レシピの画面の「作った！」か、右下の（＋）から記録できます
      </p>
    </div>

    <template v-else>
      <section
        v-for="group in groups"
        :key="group.date"
        class="day"
      >
        <h2>{{ formatDate(group.date) }}</h2>
        <ul class="list">
          <li
            v-for="log in group.logs"
            :key="log.id"
          >
            <NuxtLink
              :to="`/logs/${log.id}`"
              class="item"
            >
              <span class="name">{{ log.recipeName }}</span>
              <!-- 計算した費用と、そのために買った額を並べる（要件定義書 F-11） -->
              <span class="meta">計算 {{ formatYen(log.cost) }} ・ 買った {{ formatYen(log.purchasedTotal) }}</span>
            </NuxtLink>
          </li>
        </ul>
      </section>
    </template>

    <button
      type="button"
      class="fab"
      aria-label="作った記録を追加"
      @click="openPicker"
    >
      <span aria-hidden="true">＋</span>
    </button>

    <BottomSheet
      v-model:open="pickerOpen"
      title="作ったレシピを選ぶ"
    >
      <label
        for="recipe-picker-search"
        class="visually-hidden"
      >料理名で検索</label>
      <input
        id="recipe-picker-search"
        v-model="pickerQuery"
        class="picker-search"
        type="search"
        placeholder="🔍 料理名で検索"
      >
      <p
        v-if="recipesStatus === 'loading'"
        class="hint"
      >
        読み込み中…
      </p>
      <p
        v-else-if="recipesStatus === 'error'"
        class="field-error"
        role="alert"
      >
        通信に失敗しました。閉じてから、もう一度お試しください
      </p>
      <div
        v-else-if="recipes.length === 0"
        class="picker-empty"
      >
        <p>まだレシピがありません</p>
        <NuxtLink
          to="/recipes/new"
          class="primary"
        >
          レシピを登録する
        </NuxtLink>
      </div>
      <template v-else>
        <ul class="picker-list">
          <li
            v-for="recipe in visibleRecipes"
            :key="recipe.id"
          >
            <NuxtLink :to="`/logs/new?recipeId=${recipe.id}`">
              <span>{{ recipe.name }}</span>
              <span class="picker-meta">{{ recipe.servings }}人分</span>
            </NuxtLink>
          </li>
        </ul>
        <p
          v-if="visibleRecipes.length === 0"
          class="hint"
        >
          見つかりません
        </p>
      </template>
    </BottomSheet>
  </section>
</template>

<style scoped>
.logs {
  /* 右下の追加ボタンに、最後の記録が隠れないようにする */
  padding-bottom: calc(var(--tap-size) + var(--space-8));
}

.month {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: var(--space-4);
  margin-bottom: var(--space-2);
}

.month p {
  min-width: 8em;
  margin: 0;
  font-weight: 700;
  text-align: center;
}

.month button {
  width: var(--tap-size);
  height: var(--tap-size);
  border: 1px solid var(--color-border);
  border-radius: 50%;
  background: var(--color-surface);
  font-size: 1.25rem;
  cursor: pointer;
}

.month button:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}

h2 {
  margin: var(--space-4) 0 var(--space-2);
  color: var(--color-muted);
  font-size: 0.875rem;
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
  gap: var(--space-1);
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

.meta,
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

.empty p {
  margin: 0 0 var(--space-2);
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

.field-error {
  margin: 0;
  color: var(--color-danger);
  font-size: 0.875rem;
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
  border: none;
  border-radius: 50%;
  background: var(--color-primary);
  color: var(--color-on-primary);
  font-size: 1.75rem;
  box-shadow: 0 2px 8px rgb(0 0 0 / 30%);
  cursor: pointer;
}

.picker-search {
  width: 100%;
  min-height: var(--tap-size);
  margin: var(--space-2) 0 var(--space-3);
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

.picker-list {
  display: grid;
  max-height: 50dvh;
  margin: 0;
  padding: 0;
  overflow-y: auto;
  list-style: none;
}

.picker-list a {
  display: flex;
  align-items: center;
  justify-content: space-between;
  min-height: var(--tap-size);
  padding: 0 var(--space-2);
  border-bottom: 1px solid var(--color-border);
  color: var(--color-text);
  text-decoration: none;
}

.picker-meta {
  color: var(--color-muted);
}

.picker-empty {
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
