<script setup lang="ts">
// S-04 レシピの登録
import type { RecipeInput } from '~/composables/useRecipes'

definePageMeta({ title: 'レシピの登録', back: true })
useHead({ title: 'レシピの登録 | recipe-wallet' })

const { create } = useRecipes()
const { showToast } = useToast()

async function submit(input: RecipeInput) {
  const recipe = await create(input)
  showToast('保存しました')
  // 「戻る」で登録の画面に戻らないよう、履歴を置き換えて詳細に移る
  await navigateTo(`/recipes/${recipe.id}`, { replace: true })
}
</script>

<template>
  <section>
    <h1 class="visually-hidden">
      レシピの登録
    </h1>
    <RecipeForm
      :recipe="null"
      :submit="submit"
    />
  </section>
</template>
