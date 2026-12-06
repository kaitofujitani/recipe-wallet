import { describe, expect, it } from 'vitest'
import { safeRedirect } from '~/composables/safeRedirect'

describe('safeRedirect（ログインのあとに移る先）', () => {
  it('このアプリの中の URL はそのまま使う', () => {
    expect(safeRedirect('/recipes/1')).toBe('/recipes/1')
  })

  it('ほかのサイトの URL や、文字でないものは / にする', () => {
    for (const value of ['https://evil.example', '//evil.example', '/\\evil.example', undefined, ['/a']]) {
      expect(safeRedirect(value)).toBe('/')
    }
  })
})
