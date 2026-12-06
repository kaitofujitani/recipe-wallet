// ログインのあとに移る先。ほかのサイトに飛ばされないよう、このアプリの中の URL だけを使う
export function safeRedirect(value: unknown): string {
  if (typeof value === 'string' && value.startsWith('/') && !value.startsWith('//') && !value.startsWith('/\\')) {
    return value
  }
  return '/'
}
