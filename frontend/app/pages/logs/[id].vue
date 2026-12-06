<script setup lang="ts">
// S-07c 作った記録の詳細（画面設計書 S-07c）
import type { CookingLogDetail } from '~/composables/useCookingLogs'

definePageMeta({ title: '作った記録', back: true })

const route = useRoute()
const { get, update, remove } = useCookingLogs()
const { showToast } = useToast()

const log = ref<CookingLogDetail | null>(null)
const status = ref<'loading' | 'ready' | 'not-found' | 'error'>('loading')

useHead({ title: () => `${log.value?.recipeName ?? '作った記録'} | recipe-wallet` })

async function load() {
  const id = Number(route.params.id)
  if (!Number.isInteger(id) || id <= 0) {
    status.value = 'not-found'
    return
  }
  status.value = 'loading'
  try {
    log.value = await get(id)
    status.value = 'ready'
  }
  catch (error) {
    // ほかのユーザーの記録も「ない」として 404 が返る（要件定義書 T-11）
    status.value = error instanceof ApiError && error.status === 404 ? 'not-found' : 'error'
  }
}

onMounted(load)

// 右上の ⋮ のメニュー（編集・削除）
const menuOpen = ref(false)

// ---- 編集（作った日と感想だけ。レシピと費用は、記録したときの値を残す） ----
const today = todayString()
const editOpen = ref(false)
const editForm = reactive({ cookedOn: '', note: '' })
const editErrors = reactive<{ cookedOn?: string, note?: string }>({})
const editError = ref('')
const saving = ref(false)

function openEdit() {
  if (!log.value) return
  menuOpen.value = false
  editForm.cookedOn = log.value.cookedOn
  editForm.note = log.value.note ?? ''
  editErrors.cookedOn = undefined
  editErrors.note = undefined
  editError.value = ''
  editOpen.value = true
}

function validateEdit() {
  editErrors.cookedOn = dateError(editForm.cookedOn, '作った日', today)
  editErrors.note = charLength(editForm.note.trim()) > 10_000 ? '感想は10,000文字以内で入力してください' : undefined
  return !editErrors.cookedOn && !editErrors.note
}

async function saveEdit() {
  if (!log.value || !validateEdit()) return
  saving.value = true
  editError.value = ''
  try {
    log.value = await update(log.value.id, { cookedOn: editForm.cookedOn, note: editForm.note.trim() })
    editOpen.value = false
    showToast('保存しました')
  }
  catch (error) {
    if (error instanceof ApiError && error.fieldErrors.length > 0) {
      for (const { field, message } of error.fieldErrors) {
        if (field === 'cookedOn' || field === 'note') editErrors[field] = message
      }
    }
    else {
      editError.value = error instanceof ApiError ? error.message : '通信に失敗しました。もう一度お試しください'
    }
  }
  finally {
    saving.value = false
  }
}

// ---- 削除 ----
const confirmOpen = ref(false)
const deleteError = ref('')

async function confirmDelete() {
  confirmOpen.value = false
  if (!log.value) return
  deleteError.value = ''
  try {
    await remove(log.value.id)
    showToast('削除しました')
    await navigateTo('/logs', { replace: true })
  }
  catch (error) {
    deleteError.value = error instanceof ApiError ? error.message : '通信に失敗しました。もう一度お試しください'
  }
}
</script>

<template>
  <section class="log-detail">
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
        to="/logs"
        class="primary"
      >
        記録の一覧に戻る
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

    <template v-else-if="log">
      <div class="heading">
        <div>
          <h1>
            <!-- レシピを消していたら、押せない（ただの文字にする） -->
            <NuxtLink
              v-if="log.recipeId"
              :to="`/recipes/${log.recipeId}`"
            >
              {{ log.recipeName }}
            </NuxtLink>
            <template v-else>
              {{ log.recipeName }}
            </template>
          </h1>
          <p class="meta">
            {{ formatDate(log.cookedOn) }}に作った
          </p>
        </div>
        <div class="menu">
          <button
            type="button"
            class="menu-button"
            aria-label="記録の操作"
            aria-controls="log-menu"
            :aria-expanded="menuOpen"
            @click="menuOpen = !menuOpen"
          >
            <span aria-hidden="true">⋮</span>
          </button>
          <ul
            v-show="menuOpen"
            id="log-menu"
            class="menu-list"
          >
            <li>
              <button
                type="button"
                @click="openEdit"
              >
                編集
              </button>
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

      <!-- 計算した費用と、実際に買った額を並べる（要件定義書 F-11） -->
      <dl class="costs">
        <div>
          <dt>計算した費用</dt>
          <dd>{{ formatYen(log.cost) }}</dd>
        </div>
        <div>
          <dt>買った額</dt>
          <dd>{{ formatYen(log.purchasedTotal) }}</dd>
        </div>
      </dl>
      <p class="hint">
        計算した費用は、記録したときの食材の値段から計算したレシピ全体の費用です
      </p>

      <template v-if="log.note">
        <h2>感想</h2>
        <!-- 改行をそのまま見せる。v-text は文字として入れるので、HTML としては扱われない（要件定義書 T-13） -->
        <p
          class="note"
          v-text="log.note"
        />
      </template>

      <h2>この料理のために買ったもの</h2>
      <p
        v-if="log.purchases.length === 0"
        class="hint"
      >
        ありません
      </p>
      <ul
        v-else
        class="purchases"
      >
        <li
          v-for="purchase in log.purchases"
          :key="purchase.id"
        >
          <span class="item-name">{{ purchase.itemName }}</span>
          <span class="store">{{ purchase.store ?? '' }}</span>
          <span class="amount">{{ formatYen(purchase.amount) }}</span>
        </li>
      </ul>
    </template>

    <BottomSheet
      v-model:open="editOpen"
      title="記録を編集"
    >
      <form
        class="edit-form"
        novalidate
        @submit.prevent="saveEdit"
      >
        <p
          v-if="editError"
          class="form-error"
          role="alert"
        >
          {{ editError }}
        </p>
        <div class="field">
          <label for="edit-cooked-on">作った日</label>
          <input
            id="edit-cooked-on"
            v-model="editForm.cookedOn"
            type="date"
            :max="today"
            :aria-invalid="Boolean(editErrors.cookedOn)"
            :aria-describedby="editErrors.cookedOn ? 'edit-cooked-on-error' : undefined"
          >
          <p
            v-if="editErrors.cookedOn"
            id="edit-cooked-on-error"
            class="field-error"
          >
            {{ editErrors.cookedOn }}
          </p>
        </div>
        <div class="field">
          <label for="edit-note">感想（任意）</label>
          <textarea
            id="edit-note"
            v-model="editForm.note"
            rows="4"
            :aria-invalid="Boolean(editErrors.note)"
            :aria-describedby="editErrors.note ? 'edit-note-error' : undefined"
          />
          <p
            v-if="editErrors.note"
            id="edit-note-error"
            class="field-error"
          >
            {{ editErrors.note }}
          </p>
        </div>
        <p class="hint">
          レシピと費用は、記録したときのまま変わりません
        </p>
        <button
          type="submit"
          class="submit"
          :disabled="saving"
        >
          {{ saving ? '保存中…' : '保存する' }}
        </button>
      </form>
    </BottomSheet>

    <ConfirmDialog
      v-model:open="confirmOpen"
      :message="`${log ? formatDate(log.cookedOn) : ''}の『${log?.recipeName ?? ''}』の記録を削除しますか？この記録のために買ったものは、買い物の記録に残ります`"
      confirm-label="削除する"
      @confirm="confirmDelete"
    />
  </section>
</template>

<style scoped>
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
  cursor: pointer;
}

.menu-list .danger {
  color: var(--color-danger);
}

.costs {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: var(--space-2);
  margin: var(--space-4) 0 var(--space-1);
}

.costs div {
  padding: var(--space-3) var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

.costs dt {
  color: var(--color-muted);
  font-size: 0.875rem;
}

.costs dd {
  margin: 0;
  font-size: 1.5rem;
  font-weight: 700;
}

.note {
  margin: 0;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}

.purchases {
  margin: 0;
  padding: 0;
  list-style: none;
}

.purchases li {
  display: grid;
  grid-template-columns: 1fr auto;
  gap: 0 var(--space-3);
  padding: var(--space-2) 0;
  border-bottom: 1px solid var(--color-border);
}

.item-name {
  overflow-wrap: anywhere;
}

.store {
  grid-row: 2;
  color: var(--color-muted);
  font-size: 0.875rem;
  overflow-wrap: anywhere;
}

.amount {
  grid-row: 1 / span 2;
  grid-column: 2;
  align-self: center;
}

.hint {
  margin: 0;
  color: var(--color-muted);
  font-size: 0.875rem;
}

.edit-form {
  display: grid;
  gap: var(--space-4);
  margin-top: var(--space-2);
}

.field {
  display: grid;
  gap: var(--space-1);
}

label {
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

[aria-invalid="true"] {
  border-color: var(--color-danger);
}

.field-error {
  margin: 0;
  color: var(--color-danger);
  font-size: 0.875rem;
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

.form-error,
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
