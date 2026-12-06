<script setup lang="ts">
// S-04 レシピの編集
import type { RecipeDetail, RecipeInput } from '~/composables/useRecipes'

definePageMeta({ title: 'レシピの編集', back: true })
useHead({ title: 'レシピの編集 | recipe-wallet' })

const route = useRoute()
const { get, update } = useRecipes()
const { showToast } = useToast()

const recipe = ref<RecipeDetail | null>(null)
const status = ref<'loading' | 'ready' | 'not-found' | 'error'>('loading')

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
    status.value = error instanceof ApiError && error.status === 404 ? 'not-found' : 'error'
  }
}

onMounted(load)

async function submit(input: RecipeInput) {
  if (!recipe.value) return
  await update(recipe.value.id, input)
  showToast('保存しました')
  await navigateTo(`/recipes/${recipe.value.id}`, { replace: true })
}
</script>

<template>
  <section>
    <h1 class="visually-hidden">
      レシピの編集
    </h1>
    <p v-if="status === 'loading'">
      読み込み中…
    </p>
    <div
      v-else-if="status === 'not-found'"
      class="message"
    >
      <p>見つかりませんでした</p>
      <NuxtLink to="/recipes">
        レシピ一覧に戻る
      </NuxtLink>
    </div>
    <div
      v-else-if="status === 'error'"
      class="message"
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
    <RecipeForm
      v-else-if="recipe"
      :recipe="recipe"
      :submit="submit"
    />
  </section>
</template>

<style scoped>
.message {
  margin-top: var(--space-8);
  text-align: center;
}

.message button {
  min-height: var(--tap-size);
  padding: 0 var(--space-4);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
  cursor: pointer;
}
</style>
