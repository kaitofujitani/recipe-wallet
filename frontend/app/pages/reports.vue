<script setup lang="ts">
// S-09 食費（画面設計書 S-09）
import type { MonthlyReport } from '~/composables/useReports'

definePageMeta({ title: '食費' })
useHead({ title: '食費 | recipe-wallet' })

const route = useRoute()
const router = useRouter()
const { monthly } = useReports()

// 選んでいる月は URL に残す（/reports?month=2026-11）。今月なら付けない
const thisMonth = currentMonth()
const selected = computed(() => (isMonthString(route.query.month) && route.query.month <= thisMonth ? route.query.month : thisMonth))
const canGoNext = computed(() => selected.value < thisMonth)

function select(month: string) {
  router.replace({ query: month === thisMonth ? {} : { month } })
}

// グラフに出す6か月の、いちばん新しい月。選んだ月が期間の外に出たときだけ動かす
const windowEnd = ref(selected.value)
watch(selected, (month) => {
  windowEnd.value = nextWindowEnd(month, windowEnd.value, thisMonth)
})

const rows = ref<MonthlyReport[]>([])
const status = ref<'loading' | 'ready' | 'error'>('loading')

async function load() {
  status.value = 'loading'
  try {
    rows.value = await monthly(shiftMonth(windowEnd.value, -(REPORT_MONTHS - 1)), windowEnd.value)
    status.value = 'ready'
  }
  catch {
    status.value = 'error'
  }
}

watch(windowEnd, load, { immediate: true })

const current = computed(() => rows.value.find(row => row.month === selected.value))
const hasAny = computed(() => rows.value.some(row => row.total > 0))
</script>

<template>
  <section class="reports">
    <h1 class="visually-hidden">
      食費
    </h1>

    <div class="month">
      <button
        type="button"
        aria-label="前の月"
        @click="select(shiftMonth(selected, -1))"
      >
        <span aria-hidden="true">‹</span>
      </button>
      <p aria-live="polite">
        {{ formatMonth(selected) }}
      </p>
      <button
        type="button"
        aria-label="次の月"
        :disabled="!canGoNext"
        @click="select(shiftMonth(selected, 1))"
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
      v-else-if="status === 'loading' && rows.length === 0"
      class="skeletons"
    >
      <span class="visually-hidden">読み込み中</span>
      <div
        class="skeleton"
        aria-hidden="true"
      />
      <div
        class="skeleton chart"
        aria-hidden="true"
      />
    </div>

    <template v-else>
      <!-- 選んだ月の合計と内訳を、大きな数字で出す -->
      <div
        class="summary"
        aria-live="polite"
      >
        <p class="summary-label">
          {{ formatMonth(selected) }}の食費
        </p>
        <p class="summary-total">
          {{ formatYen(current?.total ?? 0) }}
        </p>
        <p class="summary-breakdown">
          <span><span
            class="swatch cooking"
            aria-hidden="true"
          />料理のため {{ formatYen(current?.forCooking ?? 0) }}</span>
          <span><span
            class="swatch other"
            aria-hidden="true"
          />それ以外 {{ formatYen(current?.other ?? 0) }}</span>
        </p>
      </div>
      <p class="hint">
        買い物の記録の合計です（作った記録の「計算した費用」は足しません）
      </p>

      <h2>最近6か月</h2>
      <p
        v-if="!hasAny"
        class="hint"
      >
        この期間の買い物の記録はありません。
        <NuxtLink to="/purchases">
          買い物の記録
        </NuxtLink>
        から入れられます
      </p>

      <!-- 色だけで区別しないよう、名前の付いた凡例を出す -->
      <ul class="legend">
        <li>
          <span
            class="swatch cooking"
            aria-hidden="true"
          />料理のため
        </li>
        <li>
          <span
            class="swatch other"
            aria-hidden="true"
          />それ以外
        </li>
      </ul>

      <MonthlyChart
        :rows="rows"
        :selected="selected"
        @select="select"
      />

      <!-- グラフと同じ数字の表。月を押すと、その月を選ぶ（キーボードでも選べる） -->
      <table class="table">
        <caption class="visually-hidden">
          最近6か月の食費
        </caption>
        <thead>
          <tr>
            <th scope="col">
              月
            </th>
            <th scope="col">
              料理のため
            </th>
            <th scope="col">
              それ以外
            </th>
            <th scope="col">
              合計
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="row in [...rows].reverse()"
            :key="row.month"
            :class="{ selected: row.month === selected }"
          >
            <th scope="row">
              <button
                type="button"
                :aria-pressed="row.month === selected"
                @click="select(row.month)"
              >
                {{ formatMonth(row.month) }}
              </button>
            </th>
            <td>{{ formatYen(row.forCooking) }}</td>
            <td>{{ formatYen(row.other) }}</td>
            <td>{{ formatYen(row.total) }}</td>
          </tr>
        </tbody>
      </table>
    </template>
  </section>
</template>

<style scoped>
.month {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: var(--space-4);
  margin-bottom: var(--space-3);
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

.summary {
  padding: var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

.summary p {
  margin: 0;
}

.summary-label {
  color: var(--color-muted);
  font-size: 0.875rem;
}

.summary-total {
  font-size: 2rem;
  font-weight: 700;
}

.summary-breakdown {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-1) var(--space-4);
  color: var(--color-muted);
  font-size: 0.875rem;
}

.hint {
  margin: var(--space-1) 0 0;
  color: var(--color-muted);
  font-size: 0.875rem;
}

h2 {
  margin: var(--space-6) 0 var(--space-2);
  font-size: 1.125rem;
}

.legend {
  display: flex;
  gap: var(--space-4);
  margin: var(--space-2) 0;
  padding: 0;
  font-size: 0.875rem;
  list-style: none;
}

.swatch {
  display: inline-block;
  width: 10px;
  height: 10px;
  margin-right: var(--space-1);
  border-radius: 2px;
}

.swatch.cooking {
  background: var(--chart-cooking);
}

.swatch.other {
  background: var(--chart-other);
}

.table {
  width: 100%;
  margin-top: var(--space-4);
  border-collapse: collapse;
  font-size: 0.875rem;
}

.table th,
.table td {
  padding: var(--space-1) var(--space-2);
  border-bottom: 1px solid var(--color-border);
  text-align: right;
  white-space: nowrap;
}

.table th:first-child {
  padding-left: 0;
  text-align: left;
}

.table thead th {
  color: var(--color-muted);
  font-weight: 400;
}

.table button {
  min-height: var(--tap-size);
  padding: 0;
  border: none;
  background: none;
  color: var(--color-primary);
  font-weight: 400;
  text-decoration: underline;
  cursor: pointer;
}

/* 選んでいる月は太字にする（色だけに頼らない） */
.table tr.selected th,
.table tr.selected td {
  font-weight: 700;
}

.table tr.selected button {
  color: var(--color-text);
  font-weight: 700;
  text-decoration: none;
}

.skeletons {
  display: grid;
  gap: var(--space-3);
}

.skeleton {
  height: 120px;
  border-radius: var(--radius);
  background: var(--color-border);
  opacity: 0.5;
}

.skeleton.chart {
  height: 240px;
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
