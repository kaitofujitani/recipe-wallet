// README 用のスクリーンショットを docs/images に撮る
// 見本のデータは、新しく作るユーザーに入れる。同じユーザー名ではもう作れないので、撮り直すときは名前を変える
//
// 使い方（frontend で）:
//   npm install --no-save playwright-core
//   node scripts/readme-screenshots.mjs sample_user
// 撮る先は、環境変数 BASE_URL で変えられる（省くと開発用の http://localhost:5173）。
// README の画像は本番で撮る（インフラ構成書 3.3）: BASE_URL=https://xxxx.cloudfront.net node scripts/readme-screenshots.mjs sample_user
// Chrome の場所が違うときは、環境変数 CHROME_PATH で指定する
import { chromium } from 'playwright-core'

const BASE = process.env.BASE_URL ?? 'http://localhost:5173'
const OUT = new URL('../../docs/images', import.meta.url).pathname
const USER = { username: process.argv[2] ?? 'sample_user', password: 'password123' }
const CHROME_PATH = process.env.CHROME_PATH ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'

const browser = await chromium.launch({ executablePath: CHROME_PATH, headless: true })
const context = await browser.newContext({ viewport: { width: 375, height: 740 }, deviceScaleFactor: 2, locale: 'ja-JP', colorScheme: 'light' })
const page = await context.newPage()
const errors = []
page.on('pageerror', e => errors.push(e.message))

// ページの中から API を呼ぶ（Cookie のログインと CSRF のトークンを使う）
async function api(method, path, body) {
  return page.evaluate(async ({ method, path, body }) => {
    const token = document.cookie.split('; ').find(c => c.startsWith('CSRF-TOKEN='))?.slice(11)
    const res = await fetch(path, {
      method,
      headers: { 'Content-Type': 'application/json', ...(token ? { 'X-CSRF-Token': decodeURIComponent(token) } : {}) },
      body: body ? JSON.stringify(body) : undefined,
    })
    const text = await res.text()
    if (!res.ok) throw new Error(`${method} ${path} ${res.status} ${text.slice(0, 300)}`)
    return text ? JSON.parse(text) : null
  }, { method, path, body })
}

// 開発中だけ出る Nuxt DevTools のボタンを隠して撮る
async function shot(path, name, waitFor) {
  await page.goto(`${BASE}${path}`)
  if (waitFor) await page.waitForSelector(waitFor)
  await page.waitForLoadState('networkidle')
  await page.addStyleTag({ content: 'devframes-onboard { display: none !important; }' })
  await page.waitForTimeout(800)
  await page.screenshot({ path: `${OUT}/${name}.png` })
  console.log('撮った:', name)
}

try {
  // 1. ユーザーを作る（もうあれば、データが重なるので止める）
  await page.goto(`${BASE}/register`)
  await page.fill('#username', USER.username)
  await page.fill('#password', USER.password)
  await page.click('button[type=submit]')
  await page.waitForTimeout(1500)
  if (page.url().includes('/register')) throw new Error('sample_user を作れなかった（もうあるかもしれない）')

  // 2. 食材
  const ing = {}
  const ingredients = [
    ['卵', 10, '個', 250], ['鶏もも肉', 300, 'g', 450], ['玉ねぎ', 3, '個', 200], ['米', 5000, 'g', 2500],
    ['ケチャップ', 500, 'g', 250], ['牛乳', 1000, 'ml', 230], ['薄力粉', 1000, 'g', 220], ['砂糖', 1000, 'g', 230],
    ['バター', 200, 'g', 450], ['じゃがいも', 5, '個', 300], ['にんじん', 3, '本', 150], ['カレールウ', 200, 'g', 250],
    ['豚こま肉', 300, 'g', 500], ['キャベツ', 1, '個', 200], ['味噌', 750, 'g', 400], ['豆腐', 1, '丁', 60],
  ]
  for (const [name, purchaseQuantity, unit, purchasePrice] of ingredients) {
    ing[name] = (await api('POST', '/api/ingredients', { name, purchaseQuantity, unit, purchasePrice })).id
  }

  // 3. レシピ
  const recipe = {}
  const recipes = [
    ['豆腐の味噌汁', 'dish', 2, '1. 豆腐をさいの目に切る\n2. だしで温め、火を止めて味噌をとく', [['豆腐', 0.5], ['味噌', 30]]],
    ['ホットケーキ', 'sweets', 2, '1. 粉と砂糖を混ぜる\n2. 卵と牛乳を加えて混ぜる\n3. バターをひいて弱火で焼く', [['薄力粉', 150], ['卵', 1], ['牛乳', 120], ['砂糖', 30], ['バター', 10]]],
    ['豚こまとキャベツの味噌炒め', 'dish', 2, '1. キャベツをざく切りにする\n2. 豚肉を炒め、キャベツを加える\n3. 味噌で味をつける', [['豚こま肉', 200], ['キャベツ', 0.25], ['味噌', 20]]],
    ['カレーライス', 'dish', 4, '1. 野菜と肉を切って炒める\n2. 水を入れて煮る\n3. ルウを溶かして煮込む', [['鶏もも肉', 300], ['じゃがいも', 2], ['にんじん', 1], ['玉ねぎ', 2], ['カレールウ', 100], ['米', 600]]],
    ['親子丼', 'dish', 2, '1. 玉ねぎと鶏肉を煮る\n2. 溶き卵を回し入れる\n3. ご飯にのせる', [['鶏もも肉', 200], ['卵', 3], ['玉ねぎ', 0.5], ['米', 300]]],
    ['オムライス', 'dish', 2, '1. 玉ねぎと鶏肉を炒める\n2. ご飯とケチャップを加えて炒める\n3. 卵で包む', [['卵', 4], ['鶏もも肉', 100], ['玉ねぎ', 0.5], ['米', 300], ['ケチャップ', 40]]],
  ]
  for (const [name, category, servings, instructions, items] of recipes) {
    recipe[name] = (await api('POST', '/api/recipes', {
      name, category, servings, instructions,
      ingredients: items.map(([n, quantity]) => ({ ingredientId: ing[n], quantity })),
    })).id
  }

  // 4. 作った記録（そのために買ったものも一緒に）
  const logs = [
    ['カレーライス', '2026-07-12', '', [['豚こま肉', 500], ['じゃがいも', 300], ['にんじん', 150], ['カレールウ', 250]]],
    ['オムライス', '2026-07-24', '', [['鶏もも肉', 450], ['卵', 250]]],
    ['豚こまとキャベツの味噌炒め', '2026-08-10', '', [['豚こま肉', 500], ['キャベツ', 200], ['味噌', 400]]],
    ['親子丼', '2026-08-27', '', [['鶏もも肉', 450], ['卵', 250], ['玉ねぎ', 200]]],
    ['ホットケーキ', '2026-09-08', '', [['薄力粉', 220], ['砂糖', 230], ['卵', 250]]],
    ['カレーライス', '2026-09-27', '', [['鶏もも肉', 900], ['じゃがいも', 300], ['カレールウ', 250]]],
    ['オムライス', '2026-10-15', '', [['鶏もも肉', 450], ['ケチャップ', 250], ['卵', 250]]],
    ['豆腐の味噌汁', '2026-10-28', '', [['豆腐', 60], ['味噌', 400]]],
    ['親子丼', '2026-11-03', '', [['鶏もも肉', 450], ['卵', 250], ['米', 2500]]],
    ['カレーライス', '2026-11-22', '', [['鶏もも肉', 900], ['じゃがいも', 300], ['にんじん', 150], ['カレールウ', 250]]],
    ['ホットケーキ', '2026-08-03', '', [['バター', 450], ['牛乳', 230]]],
    ['親子丼', '2026-09-20', '', [['鶏もも肉', 450]]],
    ['カレーライス', '2026-10-05', '', [['じゃがいも', 300], ['カレールウ', 250]]],
    ['豚こまとキャベツの味噌炒め', '2026-11-14', '', [['豚こま肉', 500], ['キャベツ', 200]]],
    ['ホットケーキ', '2026-12-05', '', [['牛乳', 230], ['バター', 450]]],
    ['親子丼', '2026-12-02', '卵がとろとろにできた', [['鶏もも肉', 450]]],
    ['オムライス', '2026-12-06', '卵がふわふわにできた。ケチャップは少なめでもよかった', [['鶏もも肉', 450], ['ケチャップ', 250]]],
  ]
  let lastLogId
  for (const [name, cookedOn, note, items] of logs) {
    lastLogId = (await api('POST', '/api/cooking-logs', {
      recipeId: recipe[name], cookedOn, note,
      purchases: items.map(([itemName, amount]) => ({ itemName, store: '近所のスーパー', amount })),
    })).id
  }

  // 5. それ以外の買い物（月ごとの食費のグラフ用）
  const others = [
    ['2026-07-05', 'まとめ買い', 'スーパー', 6800], ['2026-07-19', 'まとめ買い', 'スーパー', 7200], ['2026-07-26', 'お弁当', 'コンビニ', 650],
    ['2026-08-02', 'まとめ買い', 'スーパー', 8100], ['2026-08-16', 'まとめ買い', 'スーパー', 6400], ['2026-08-22', 'アイス', 'コンビニ', 480],
    ['2026-09-06', 'まとめ買い', 'スーパー', 7600], ['2026-09-21', 'まとめ買い', 'スーパー', 5900],
    ['2026-10-04', 'まとめ買い', 'スーパー', 7300], ['2026-10-18', 'まとめ買い', 'スーパー', 6900], ['2026-10-25', 'パン', 'パン屋', 820],
    ['2026-11-01', 'まとめ買い', 'スーパー', 8400], ['2026-11-15', 'まとめ買い', 'スーパー', 7100], ['2026-11-29', 'お米 5kg', 'スーパー', 2500],
    ['2026-12-01', 'まとめ買い', 'スーパー', 5800], ['2026-12-04', '牛乳・パン', 'コンビニ', 520], ['2026-12-06', 'まとめ買い', 'スーパー', 3600],
  ]
  for (const [purchasedOn, itemName, store, amount] of others) {
    await api('POST', '/api/purchases', { purchasedOn, itemName, store, amount, memo: '', cookingLogId: null })
  }

  // 6. 撮る
  await shot('/recipes', '01-recipes')
  await shot(`/recipes/${recipe['オムライス']}`, '02-recipe-cost')
  await page.evaluate(ids => sessionStorage.setItem('search.ingredientIds', JSON.stringify(ids)), [ing['卵'], ing['鶏もも肉'], ing['玉ねぎ'], ing['米']])
  await shot('/search', '03-search')
  await shot(`/logs/${lastLogId}`, '04-cooking-log')
  await shot('/purchases', '05-purchases')
  await shot('/reports', '06-reports', '.monthly-chart canvas')
}
catch (error) {
  console.log('NG:', error.message)
  await page.screenshot({ path: `${OUT}/error.png` }).catch(() => {})
}
finally {
  await browser.close()
}
console.log(errors.length ? `ページのエラー:\n${errors.join('\n')}` : 'ページのエラー: なし')
