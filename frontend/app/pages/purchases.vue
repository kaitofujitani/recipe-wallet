<script setup lang="ts">
// S-08 記録（買い物の記録の一覧）（画面設計書 S-08）
import type { Purchase, PurchaseInput } from '~/composables/usePurchases'

definePageMeta({ title: '記録' })
useHead({ title: '買い物の記録 | recipe-wallet' })

const route = useRoute()
const router = useRouter()
const { list, create, update, remove } = usePurchases()
const { showToast } = useToast()

// 見ている月は URL に残す（/purchases?month=2026-11）。作った記録（S-07a）と同じ
const thisMonth = currentMonth()
const month = computed(() => (isMonthString(route.query.month) ? route.query.month : thisMonth))
const canGoNext = computed(() => month.value < thisMonth)

function changeMonth(delta: number) {
  const next = shiftMonth(month.value, delta)
  router.replace({ query: next === thisMonth ? {} : { month: next } })
}

const purchases = ref<Purchase[]>([])
const status = ref<'loading' | 'ready' | 'error'>('loading')

async function load() {
  status.value = 'loading'
  await refresh()
}

// 保存・削除のあとは、読み込み中の表示を出さずに一覧を取り直す
async function refresh() {
  try {
    purchases.value = await list(month.value)
    status.value = 'ready'
  }
  catch {
    status.value = 'error'
  }
}

watch(month, load, { immediate: true })

// 同じ日の買い物をまとめる（サーバーが日付の新しい順に返すので、その順のまま）
const groups = computed(() => {
  const result: { date: string, purchases: Purchase[] }[] = []
  for (const purchase of purchases.value) {
    const last = result.at(-1)
    if (last?.date === purchase.purchasedOn) last.purchases.push(purchase)
    else result.push({ date: purchase.purchasedOn, purchases: [purchase] })
  }
  return result
})

// ---- 追加・編集のボトムシート ----
const sheetOpen = ref(false)
const editing = ref<Purchase | null>(null)
// 開くたびにフォームを作り直して、前に入れた値やエラーを残さない
const formKey = ref(0)
const deleteError = ref('')

function openSheet(purchase: Purchase | null) {
  editing.value = purchase
  deleteError.value = ''
  formKey.value++
  sheetOpen.value = true
}

async function submit(input: PurchaseInput) {
  if (editing.value) await update(editing.value.id, input)
  else await create(input)
  sheetOpen.value = false
  showToast('保存しました')
  await refresh()
}

// ---- 削除 ----
const confirmOpen = ref(false)
const confirmMessage = computed(() => {
  const target = editing.value
  if (!target) return ''
  // 作った記録のために買ったものなら、その記録の「買った額」も変わることを伝える
  const note = target.recipeName ? `『${target.recipeName}』の作った記録の「買った額」からも外れます` : ''
  return `『${target.itemName}』を削除しますか？${note}`
})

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
    deleteError.value = error instanceof ApiError ? error.message : '通信に失敗しました。もう一度お試しください'
  }
}
</script>

<template>
  <section class="purchases">
    <h1 class="visually-hidden">
      買い物の記録
    </h1>

    <RecordTabs :month="month" />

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
      v-else-if="purchases.length === 0"
      class="empty"
    >
      <p>この月の買い物の記録はありません</p>
      <p class="hint">
        右下の（＋）から記録できます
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
            v-for="purchase in group.purchases"
            :key="purchase.id"
          >
            <button
              type="button"
              class="item"
              @click="openSheet(purchase)"
            >
              <span class="item-name">{{ purchase.itemName }}</span>
              <span class="amount">{{ formatYen(purchase.amount) }}</span>
              <span
                v-if="purchase.store || purchase.recipeName"
                class="meta"
              >
                {{ purchase.store ?? '' }}
                <!-- 料理のために買ったものには、料理名を小さく付ける -->
                <span
                  v-if="purchase.recipeName"
                  class="recipe"
                >🍳 {{ purchase.recipeName }}</span>
              </span>
            </button>
          </li>
        </ul>
      </section>
    </template>

    <button
      type="button"
      class="fab"
      aria-label="買い物を記録"
      @click="openSheet(null)"
    >
      <span aria-hidden="true">＋</span>
    </button>

    <BottomSheet
      v-model:open="sheetOpen"
      :title="editing ? '買い物を編集' : '買い物を記録'"
    >
      <p
        v-if="deleteError"
        class="error-band"
        role="alert"
      >
        {{ deleteError }}
      </p>
      <PurchaseForm
        :key="formKey"
        :purchase="editing"
        :submit="submit"
        @delete="confirmOpen = true"
      />
    </BottomSheet>

    <ConfirmDialog
      v-model:open="confirmOpen"
      :message="confirmMessage"
      confirm-label="削除する"
      @confirm="confirmDelete"
    />
  </section>
</template>

<style scoped>
.purchases {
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
  grid-template-columns: 1fr auto;
  gap: var(--space-1) var(--space-3);
  width: 100%;
  padding: var(--space-3) var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
  color: var(--color-text);
  text-align: left;
  cursor: pointer;
}

.item-name {
  font-weight: 700;
  overflow-wrap: anywhere;
}

.amount {
  font-weight: 700;
}

.meta {
  grid-column: 1 / -1;
  color: var(--color-muted);
  font-size: 0.875rem;
  overflow-wrap: anywhere;
}

.recipe {
  margin-left: var(--space-2);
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

.empty p {
  margin: 0 0 var(--space-2);
}

.error-band {
  margin: 0 0 var(--space-3);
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
  border: none;
  border-radius: 50%;
  background: var(--color-primary);
  color: var(--color-on-primary);
  font-size: 1.75rem;
  box-shadow: 0 2px 8px rgb(0 0 0 / 30%);
  cursor: pointer;
}
</style>
