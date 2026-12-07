<script setup lang="ts">
// 最近6か月の食費の積み上げ棒グラフ（画面設計書 S-09）。Chart.js を vue-chartjs で使う
// - 下が「料理のため」、上が「それ以外」。色だけで区別しないよう、凡例と金額の表は画面側に出す
// - 棒を押すと、その月を選ぶ（select を送る）
import { BarElement, CategoryScale, Chart as ChartJS, LinearScale, Tooltip } from 'chart.js'
import type { ChartData, ChartOptions, ScriptableContext } from 'chart.js'
import { Bar } from 'vue-chartjs'
import type { MonthlyReport } from '~/composables/useReports'

// 使う部品だけを登録する（使わない部品を読み込まない）
ChartJS.register(BarElement, CategoryScale, LinearScale, Tooltip)

const props = defineProps<{ rows: MonthlyReport[], selected: string }>()
const emit = defineEmits<{ select: [month: string] }>()

// 色は CSS 変数から読む。ライト・ダークが切り替わったら読み直す
type Palette = { cooking: string, other: string, background: string, text: string, muted: string, grid: string }
const palette = ref<Palette | null>(null)

function readPalette() {
  const style = getComputedStyle(document.documentElement)
  const value = (name: string) => style.getPropertyValue(name).trim()
  palette.value = {
    cooking: value('--chart-cooking'),
    other: value('--chart-other'),
    // 棒の間のすき間は、グラフが乗っている画面の背景と同じ色にする
    background: value('--color-bg'),
    text: value('--color-text'),
    muted: value('--color-muted'),
    grid: value('--color-border'),
  }
}

let darkQuery: MediaQueryList | undefined
onMounted(() => {
  readPalette()
  darkQuery = window.matchMedia('(prefers-color-scheme: dark)')
  darkQuery.addEventListener('change', readPalette)
})
onBeforeUnmount(() => darkQuery?.removeEventListener('change', readPalette))

const yen = (value: number) => value.toLocaleString('ja-JP')

// 積み上げのいちばん上の部分だけ、上の角を 4px 丸くする（下は横軸に付くので四角のまま）
const RADIUS_TOP = { topLeft: 4, topRight: 4, bottomLeft: 0, bottomRight: 0 }
const NO_RADIUS = { topLeft: 0, topRight: 0, bottomLeft: 0, bottomRight: 0 }

const chartData = computed<ChartData<'bar'>>(() => {
  const colors = palette.value
  const cooking = props.rows.map(row => row.forCooking)
  const other = props.rows.map(row => row.other)
  return {
    labels: props.rows.map(row => monthAxisLabel(row.month)),
    datasets: [
      {
        label: '料理のため',
        data: cooking,
        backgroundColor: colors?.cooking,
        borderRadius: (context: ScriptableContext<'bar'>) => (other[context.dataIndex] ? NO_RADIUS : RADIUS_TOP),
        borderSkipped: false,
        maxBarThickness: 24,
        stack: 'total',
      },
      {
        label: 'それ以外',
        data: other,
        backgroundColor: colors?.other,
        borderRadius: RADIUS_TOP,
        borderSkipped: false,
        // 2つの部分の間に、背景と同じ色の 2px のすき間を入れる（線で囲まずに分ける）
        borderWidth: (context: ScriptableContext<'bar'>) => (cooking[context.dataIndex] && other[context.dataIndex] ? { bottom: 2 } : 0),
        borderColor: colors?.background,
        maxBarThickness: 24,
        stack: 'total',
      },
    ],
  }
})

const chartOptions = computed<ChartOptions<'bar'>>(() => {
  const colors = palette.value
  const selectedIndex = props.rows.findIndex(row => row.month === props.selected)
  return {
    responsive: true,
    maintainAspectRatio: false,
    animation: { duration: 300 },
    // 棒の上でなくても、その月の縦の範囲に入れば反応する（押しやすくする）
    interaction: { mode: 'index', intersect: false },
    onClick: (_event, elements) => {
      const index = elements[0]?.index
      const row = index === undefined ? undefined : props.rows[index]
      if (row) emit('select', row.month)
    },
    onHover: (event, elements) => {
      const target = event.native?.target as HTMLElement | undefined
      if (target) target.style.cursor = elements.length > 0 ? 'pointer' : 'default'
    },
    scales: {
      x: {
        stacked: true,
        grid: { display: false },
        border: { color: colors?.grid },
        // 選んでいる月の文字を太く・濃くする（色の変化だけに頼らない）
        ticks: {
          color: context => (context.index === selectedIndex ? colors?.text : colors?.muted),
          font: context => ({ weight: context.index === selectedIndex ? 'bold' : 'normal' }),
        },
      },
      y: {
        stacked: true,
        beginAtZero: true,
        grid: { color: colors?.grid },
        border: { display: false },
        ticks: { color: colors?.muted, maxTicksLimit: 5, callback: value => yen(Number(value)) },
      },
    },
    plugins: {
      tooltip: {
        callbacks: {
          title: items => formatMonth(props.rows[items[0]?.dataIndex ?? 0]?.month ?? ''),
          label: item => `${item.dataset.label}: ${yen(Number(item.raw))}円`,
          footer: items => `合計: ${yen(props.rows[items[0]?.dataIndex ?? 0]?.total ?? 0)}円`,
        },
      },
    },
  }
})
</script>

<template>
  <!-- 中身は下の表と同じなので、画面読み上げソフトには表を読んでもらう -->
  <div
    class="monthly-chart"
    aria-hidden="true"
  >
    <Bar
      v-if="palette"
      :data="chartData"
      :options="chartOptions"
    />
  </div>
</template>

<style scoped>
.monthly-chart {
  position: relative;
  height: 240px;
}
</style>
