// 画面の中で名前を探すときの比べ方。サーバー（MySQL の日本語向けの照合順序）に近づけて、
// 全角・半角、大文字・小文字、ひらがな・カタカナの違いを気にせずに見つかるようにする
export function normalizeForSearch(text: string): string {
  return text
    .normalize('NFKC')
    .toLowerCase()
    .replace(/[ァ-ヶ]/g, char => String.fromCharCode(char.charCodeAt(0) - 0x60))
}
