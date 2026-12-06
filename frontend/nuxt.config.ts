// https://nuxt.com/docs/api/configuration/nuxt-config
export default defineNuxtConfig({
  modules: ['@nuxt/eslint', '@nuxt/test-utils/module'],
  compatibilityDate: '2025-07-15',
  devtools: { enabled: true },

  // SPA として書き出し、Rails が配る（画面設計書 6.2）。Node.js のサーバーは使わない
  ssr: false,

  app: {
    head: {
      htmlAttrs: { lang: 'ja' },
      title: 'recipe-wallet',
      meta: [{ name: 'viewport', content: 'width=device-width, initial-scale=1' }],
    },
  },

  // 開発用のサーバーは 5173 に固定する（Nuxt の標準の 3000 から変える）
  devServer: {
    port: 5173,
  },

  // 開発中は /api を Rails（8080）に転送し、本番と同じく画面と API を同じドメインにする
  nitro: {
    devProxy: {
      '/api': { target: 'http://localhost:8080/api', changeOrigin: true },
    },
  },

  // コードの書き方（インデント・引用符など）も ESLint でそろえる
  eslint: {
    config: {
      stylistic: true,
    },
  },
})
