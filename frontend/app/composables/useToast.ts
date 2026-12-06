// 保存・削除に成功したときに、画面の下に2秒だけ出すお知らせ（画面設計書 4.3）
const DURATION_MS = 2000
let timer: ReturnType<typeof setTimeout> | undefined

export function useToast() {
  const message = useState('toast-message', () => '')

  function showToast(text: string) {
    message.value = text
    clearTimeout(timer)
    timer = setTimeout(() => {
      message.value = ''
    }, DURATION_MS)
  }

  return { message, showToast }
}
