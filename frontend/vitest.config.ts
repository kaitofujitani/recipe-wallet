import { defineVitestConfig } from '@nuxt/test-utils/config'

// Nuxt の機能（自動の import・$fetch など）が使える環境でテストを動かす
export default defineVitestConfig({
  test: {
    environment: 'nuxt',
  },
})
