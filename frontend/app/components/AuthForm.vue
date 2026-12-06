<script setup lang="ts">
// ログイン（S-01a）とユーザー登録（S-01b）で使う入力フォーム（画面設計書 S-01a・S-01b・4.4）
import type { Credentials } from '~/composables/useAuth'

const props = defineProps<{
  mode: 'login' | 'register'
  submit: (credentials: Credentials) => Promise<void>
}>()

const username = ref('')
const password = ref('')
const showPassword = ref(false)
const submitting = ref(false)
const formError = ref('')
const errors = reactive<{ username?: string, password?: string }>({})

const isRegister = computed(() => props.mode === 'register')
const buttonLabel = computed(() => (isRegister.value ? '登録する' : 'ログイン'))

// サーバーと同じきまりで、画面でもチェックする（API 設計書 5章）
function validateUsername() {
  const value = username.value.trim()
  if (!value) errors.username = 'ユーザー名を入力してください'
  else if (isRegister.value && !/^[a-zA-Z0-9_]{3,30}$/.test(value)) errors.username = 'ユーザー名は英数字と _ で3〜30文字にしてください'
  else errors.username = undefined
}

function validatePassword() {
  const value = password.value
  if (!value) errors.password = 'パスワードを入力してください'
  else if (isRegister.value && (value.length < 8 || value.length > 72)) errors.password = 'パスワードは8〜72文字で入力してください'
  else errors.password = undefined
}

async function onSubmit() {
  validateUsername()
  validatePassword()
  formError.value = ''
  if (errors.username || errors.password) return

  submitting.value = true
  try {
    await props.submit({ username: username.value.trim(), password: password.value })
  }
  catch (error) {
    if (error instanceof ApiError && error.fieldErrors.length > 0) {
      for (const fieldError of error.fieldErrors) {
        if (fieldError.field === 'username' || fieldError.field === 'password') errors[fieldError.field] = fieldError.message
      }
    }
    else {
      formError.value = error instanceof ApiError ? error.message : '通信に失敗しました。もう一度お試しください'
    }
  }
  finally {
    submitting.value = false
  }
}
</script>

<template>
  <form
    class="auth-form"
    novalidate
    @submit.prevent="onSubmit"
  >
    <p
      v-if="formError"
      class="form-error"
      role="alert"
    >
      {{ formError }}
    </p>

    <div class="field">
      <label for="username">ユーザー名</label>
      <input
        id="username"
        v-model="username"
        type="text"
        name="username"
        autocomplete="username"
        autocapitalize="none"
        spellcheck="false"
        :aria-invalid="Boolean(errors.username)"
        :aria-describedby="errors.username ? 'username-error' : (isRegister ? 'username-hint' : undefined)"
        @blur="validateUsername"
      >
      <p
        v-if="errors.username"
        id="username-error"
        class="field-error"
      >
        {{ errors.username }}
      </p>
      <p
        v-else-if="isRegister"
        id="username-hint"
        class="hint"
      >
        英数字と _ で3〜30文字
      </p>
    </div>

    <div class="field">
      <label for="password">パスワード</label>
      <div class="password">
        <input
          id="password"
          v-model="password"
          :type="showPassword ? 'text' : 'password'"
          name="password"
          :autocomplete="isRegister ? 'new-password' : 'current-password'"
          :aria-invalid="Boolean(errors.password)"
          :aria-describedby="errors.password ? 'password-error' : (isRegister ? 'password-hint' : undefined)"
          @blur="validatePassword"
        >
        <button
          type="button"
          class="toggle"
          :aria-pressed="showPassword"
          @click="showPassword = !showPassword"
        >
          <span aria-hidden="true">👁</span>
          <span class="visually-hidden">パスワードを表示する</span>
        </button>
      </div>
      <p
        v-if="errors.password"
        id="password-error"
        class="field-error"
      >
        {{ errors.password }}
      </p>
      <p
        v-else-if="isRegister"
        id="password-hint"
        class="hint"
      >
        8文字以上
      </p>
    </div>

    <button
      type="submit"
      class="submit"
      :disabled="submitting"
    >
      {{ submitting ? '送信中…' : buttonLabel }}
    </button>
  </form>
</template>

<style scoped>
.auth-form {
  display: grid;
  gap: var(--space-4);
}

.field {
  display: grid;
  gap: var(--space-1);
}

label {
  font-weight: 600;
}

input {
  width: 100%;
  min-height: var(--tap-size);
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  background: var(--color-surface);
}

input[aria-invalid="true"] {
  border-color: var(--color-danger);
}

.password {
  position: relative;
}

.password input {
  padding-right: calc(var(--tap-size) + var(--space-2));
}

.toggle {
  position: absolute;
  top: 0;
  right: 0;
  width: var(--tap-size);
  height: var(--tap-size);
  border: none;
  background: none;
  cursor: pointer;
  opacity: 0.6;
}

.toggle[aria-pressed="true"] {
  opacity: 1;
}

.hint,
.field-error {
  margin: 0;
  font-size: 0.875rem;
}

.hint {
  color: var(--color-muted);
}

.field-error {
  color: var(--color-danger);
}

.form-error {
  margin: 0;
  padding: var(--space-3);
  border-radius: var(--radius);
  background: var(--color-danger-bg);
  color: var(--color-danger);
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

.submit:hover:not(:disabled) {
  background: var(--color-primary-hover);
}

.submit:disabled {
  opacity: 0.6;
  cursor: wait;
}
</style>
