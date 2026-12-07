# recipe-wallet API 設計書

| 項目 | 内容 |
|---|---|
| 版 | 0.8 |
| 作成日 | 2026-12-05 |
| 更新日 | 2026-12-06 |
| もとにした資料 | [要件定義書](requirements.md) 0.5、[データベース設計書](database.md) 0.2 |

### 改訂履歴

| 版 | 日付 | 内容 |
|---|---|---|
| 0.1 | 2026-12-05 | 最初の下書き |
| 0.2 | 2026-12-05 | 未決事項の Q-01〜Q-03 を案のとおりに決めた。データベースは JdbcClient で扱う（6.2）、パッケージ名は `io.github.kaitofujitani.recipewallet`（6.3）、セッションの有効期限は最後に使ってから 30日（2.1） |
| 0.3 | 2026-12-07 | サーバーを Ruby on Rails に変えたのに合わせて直した。ログインの仕組み（2.1）、CSRF 対策（2.3）、JSON の項目名の変換（1章）、サーバーの構成（6章） |
| 0.8 | 2026-12-07 | 月ごとの食費（A-24）を作ったときに決めたことを書き足した。`from`・`to` の省き方、期間の上限、400 になるとき（4.6） |
| 0.7 | 2026-12-06 | 買い物の記録（A-20〜A-23）を作ったときに決めたことを書き足した。A-21・A-22 で返す形、`cookingLogId` の扱い、A-23 の返し方（4.5） |
| 0.6 | 2026-12-06 | 作った記録（A-15〜A-19）を作ったときに決めたことを書き足した。`month` の形、レシピが見つからないときの 400、買ったもののエラーの項目名（4.4）。「今日」は日本の時間で決める（5章） |
| 0.5 | 2026-12-06 | 家にある食材から探す（A-14）を作ったときに決めたことを書き足した。`ingredientIds` の形と上限、ほかのユーザーの食材の ID の扱い（4.3） |
| 0.4 | 2026-12-06 | ログインを作ったときに決めたことを書き足した。CSRF のトークンの保存場所と、ログイン・ログアウトでトークンを変えること（2.3） |

---

## 1. 共通のきまり

| 項目 | 決めたこと |
|---|---|
| URL | すべて `/api` から始める。名詞の複数形で、単語はハイフンでつなぐ（例: `/api/cooking-logs`） |
| データの形式 | JSON（UTF-8）。項目名は camelCase（例: `cookedOn`）。Rails の中では snake_case（`cooked_on`）で扱い、受け取るときと返すときに変換する（6.4） |
| 日付 | `"2026-12-05"`（ISO 8601）。月は `"2026-12"` |
| 金額 | 円の整数（例: `250`） |
| 量 | 数値。小数は2桁まで（例: `0.5`） |
| 画面と API の場所 | 画面と API は同じドメインから配る（CloudFront → EC2）。そのため CORS の設定はいらない |
| 一覧のページ分け | 最初の版ではしない。1人あたり数百件の見込みで、まとめて返しても問題ないため |

### 1.1 メソッドの使い分け

| メソッド | 使う場面 | 成功したとき |
|---|---|---|
| `GET` | 読む | `200` |
| `POST` | 新しく作る | `201`（作ったデータを返す） |
| `PUT` | 全体を書き換える（送った内容に置き換える） | `200`（書き換えたデータを返す） |
| `DELETE` | 消す | `204`（何も返さない） |

### 1.2 エラーの返し方

エラーのときは、次の形の JSON を返す。

```json
{
  "code": "VALIDATION_ERROR",
  "message": "入力に誤りがあります",
  "fieldErrors": [
    { "field": "name", "message": "料理名を入力してください" }
  ]
}
```

| ステータス | `code` | 場面 |
|---|---|---|
| `400` | `VALIDATION_ERROR` | 入力のチェックに通らない（`fieldErrors` に項目ごとの理由） |
| `401` | `UNAUTHENTICATED` | ログインしていない、ユーザー名かパスワードが違う |
| `403` | `CSRF_INVALID` | CSRF のトークンがない・違う（2.3） |
| `404` | `NOT_FOUND` | データがない。ほかのユーザーのデータを指定したときも、これを返す（[データベース設計書](database.md) 5章） |
| `409` | `CONFLICT` | ユーザー名や食材の名前が重なる、使われている食材を消そうとした |
| `429` | `LOGIN_LOCKED` | ログインに続けて失敗して、ロックされている |
| `500` | `INTERNAL_ERROR` | サーバーの不具合。詳しい理由は画面に出さず、サーバーのログにだけ残す |

- `message` は画面にそのまま出せる日本語にする

---

## 2. ログインの仕組み

### 2.1 セッション
- Rails 8 のログインの仕組み（`rails generate authentication`）をもとにし、ログインの状態を MySQL の `sessions` テーブルに保存する（[データベース設計書](database.md) 3.7）
- ログインに成功すると、`sessions` の行を作り、その ID を署名して Cookie で返す（署名があるので、書き換えられたら気づける）

| Cookie の設定 | 値 | 理由 |
|---|---|---|
| 名前 | `session_id` | Rails のログインの仕組みの標準 |
| `HttpOnly` | あり | JavaScript から読めないようにして、盗まれにくくする |
| `Secure` | あり（本番） | HTTPS のときだけ送る。ローカルの開発では外す |
| `SameSite` | `Lax` | ほかのサイトからの書き換えの操作で、Cookie が送られないようにする |
| 有効期限 | 最後に使ってから 30日。使うたびに Cookie の期限と `sessions.updated_at` を延ばす | スマホで毎回ログインし直さなくて済むようにする。Rails の標準（期限なし）から変える |

- ログインのたびに `sessions` の行を新しく作るので、セッション ID もそのたびに変わる（セッション固定攻撃を防ぐ）

### 2.2 パスワード
- Rails の `has_secure_password`（BCrypt）でハッシュ化して保存する
- 8〜72文字（BCrypt は 72 バイトまでしか使わないため、上限を決める。半角英数字と記号を想定）

### 2.3 CSRF 対策
- Rails の CSRF 対策（`protect_from_forgery`）を使う。サーバーはトークンを Cookie `CSRF-TOKEN` で渡し（画面の JavaScript から読めるよう `HttpOnly` は付けない）、画面は `POST`・`PUT`・`DELETE` のときにその値をヘッダー `X-CSRF-Token` に付ける
- トークンが合わないときは `403` を返す
- 画面を開いたときに `GET /api/auth/me` を呼び、このときにトークンの Cookie を受け取る
- サーバーは、比べるためのトークンを Rails のセッション（暗号化した Cookie `_recipe_wallet_session`。`HttpOnly`・`SameSite=Lax`）に入れておく。このセッションにはトークンだけを入れ、ログインの状態は `sessions` テーブルに持つ（2.1）
- ログイン・ログアウトのたびにトークンを作り直し、前のトークンは使えなくする

### 2.4 ログインのロック
- 同じユーザー名で5回続けて失敗したら、15分ロックする（[データベース設計書](database.md) 3.1）
- ロック中は、正しいパスワードでも `429` を返す
- 存在しないユーザー名でも、パスワードが違うときと同じ `401` と文言を返す（ユーザー名が使われているかを調べられないようにする）

### 2.5 ログインしなくても使える API
`POST /api/auth/register`、`POST /api/auth/login`、`GET /api/auth/me` だけ。ほかはすべてログインが必要で、していなければ `401` を返す。

---

## 3. API の一覧

| No. | メソッド | URL | 内容 | 機能 |
|---|---|---|---|---|
| A-01 | `POST` | `/api/auth/register` | ユーザー登録（登録したらログインした状態になる） | F-01 |
| A-02 | `POST` | `/api/auth/login` | ログイン | F-02 |
| A-03 | `POST` | `/api/auth/logout` | ログアウト | F-02 |
| A-04 | `GET` | `/api/auth/me` | ログイン中のユーザー | F-02 |
| A-05 | `GET` | `/api/ingredients` | 食材の一覧 | F-03 |
| A-06 | `POST` | `/api/ingredients` | 食材の登録 | F-03 |
| A-07 | `PUT` | `/api/ingredients/{id}` | 食材の変更 | F-03 |
| A-08 | `DELETE` | `/api/ingredients/{id}` | 食材の削除 | F-03 |
| A-09 | `GET` | `/api/recipes` | レシピの一覧と検索 | F-04・F-06 |
| A-10 | `GET` | `/api/recipes/{id}` | レシピの詳細 | F-04・F-05 |
| A-11 | `POST` | `/api/recipes` | レシピの登録 | F-04 |
| A-12 | `PUT` | `/api/recipes/{id}` | レシピの変更 | F-04 |
| A-13 | `DELETE` | `/api/recipes/{id}` | レシピの削除 | F-04 |
| A-14 | `GET` | `/api/recipes/by-ingredients` | 家にある食材から探す | F-07 |
| A-15 | `GET` | `/api/cooking-logs` | 作った記録の一覧 | F-08・F-11 |
| A-16 | `GET` | `/api/cooking-logs/{id}` | 作った記録の詳細 | F-08・F-11 |
| A-17 | `POST` | `/api/cooking-logs` | 作った記録の追加（そのために買ったものも一緒に） | F-08 |
| A-18 | `PUT` | `/api/cooking-logs/{id}` | 作った記録の変更 | F-08 |
| A-19 | `DELETE` | `/api/cooking-logs/{id}` | 作った記録の削除 | F-08 |
| A-20 | `GET` | `/api/purchases` | 買い物の記録の一覧 | F-09 |
| A-21 | `POST` | `/api/purchases` | 買い物の記録の追加 | F-09 |
| A-22 | `PUT` | `/api/purchases/{id}` | 買い物の記録の変更 | F-09 |
| A-23 | `DELETE` | `/api/purchases/{id}` | 買い物の記録の削除 | F-09 |
| A-24 | `GET` | `/api/reports/monthly` | 月ごとの食費 | F-10 |

---

## 4. API の詳細

`{id}` のつく API は、どれも指定したデータがない、またはほかのユーザーのものなら `404` を返す（以下では書くのを省く）。

### 4.1 ユーザー登録・ログイン（A-01〜A-04）

**A-01 `POST /api/auth/register`**

```json
{ "username": "taro", "password": "password123" }
```

- 成功: `201`。`{ "id": 1, "username": "taro" }` を返し、ログインした状態にする
- ユーザー名は小文字にそろえてから保存する（`Taro` → `taro`）
- ユーザー名が使われている: `409`（「このユーザー名は使われています」）

**A-02 `POST /api/auth/login`**

- リクエストは A-01 と同じ形
- 成功: `200`。`{ "id": 1, "username": "taro" }`
- 失敗: `401`（「ユーザー名またはパスワードが違います」）、ロック中: `429`（「ログインに続けて失敗したため、15分ほど待ってからやり直してください」）

**A-03 `POST /api/auth/logout`**

- 成功: `204`。セッションを消す

**A-04 `GET /api/auth/me`**

- ログインしている: `200`。`{ "id": 1, "username": "taro" }`
- していない: `401`

### 4.2 食材（A-05〜A-08）

**A-05 `GET /api/ingredients`**

```json
[
  { "id": 3, "name": "卵", "purchaseQuantity": 10, "unit": "個", "purchasePrice": 250, "unitPrice": 25 }
]
```

- 名前の順に並べる
- `unitPrice` は1単位あたりの値段（`purchasePrice ÷ purchaseQuantity`）。表示用で、小数2桁で四捨五入する

**A-06 `POST /api/ingredients`・A-07 `PUT /api/ingredients/{id}`**

```json
{ "name": "卵", "purchaseQuantity": 10, "unit": "個", "purchasePrice": 250 }
```

- 同じ名前の食材がある: `409`（「同じ名前の食材があります」）

**A-08 `DELETE /api/ingredients/{id}`**

- レシピで使われている: `409`。使っているレシピを返す

```json
{
  "code": "CONFLICT",
  "message": "この食材はレシピで使われているため削除できません",
  "recipes": [ { "id": 5, "name": "オムライス" } ]
}
```

### 4.3 レシピ（A-09〜A-14）

**A-09 `GET /api/recipes`**

| パラメータ | 内容 |
|---|---|
| `q` | 料理名または材料の名前に、この文字を含むレシピ（部分一致） |
| `category` | `dish`・`sweets`・`other` のどれか |

```json
[
  { "id": 5, "name": "オムライス", "category": "dish", "servings": 2, "totalCost": 180, "costPerServing": 90 }
]
```

- 料理名の順に並べる
- 費用は [データベース設計書](database.md) 4.2 のとおりに計算する

**A-10 `GET /api/recipes/{id}`**

```json
{
  "id": 5,
  "name": "オムライス",
  "category": "dish",
  "servings": 2,
  "instructions": "1. 玉ねぎを切る…",
  "ingredients": [
    { "ingredientId": 3, "name": "卵", "quantity": 4, "unit": "個", "cost": 100 }
  ],
  "totalCost": 180,
  "costPerServing": 90
}
```

- `ingredients` は `sort_order` の順。`cost` は材料ごとの費用（表示用に四捨五入した値。合計は `totalCost` を使う）

**A-11 `POST /api/recipes`・A-12 `PUT /api/recipes/{id}`**

```json
{
  "name": "オムライス",
  "category": "dish",
  "servings": 2,
  "instructions": "1. 玉ねぎを切る…",
  "ingredients": [
    { "ingredientId": 3, "quantity": 4 },
    { "ingredientId": 8, "quantity": 1 },
    { "ingredientId": 9, "quantity": 30 }
  ]
}
```

- `ingredients` の並びを、そのまま `sort_order` にする
- A-12 では、材料をいったんすべて消して入れ直す（1つのトランザクションで行う）
- 材料の食材が、ほかのユーザーのものか存在しない: `400`
- 同じ食材を2回入れた: `400`

**A-13 `DELETE /api/recipes/{id}`**

- 材料も一緒に消える。作った記録は料理名とともに残る（[データベース設計書](database.md) 3.5）

**A-14 `GET /api/recipes/by-ingredients?ingredientIds=3,8,12`**

```json
[
  {
    "id": 5, "name": "オムライス", "costPerServing": 90,
    "totalIngredients": 3, "missingCount": 1,
    "missing": [ { "ingredientId": 9, "name": "ケチャップ" } ]
  }
]
```

- 足りない材料が少ない順、同じなら料理名の順（[データベース設計書](database.md) 4.5）
- `ingredientIds` は、食材の ID をカンマで区切って並べる（最大 500 個。同じ ID は1つにまとめる）
- `ingredientIds` がない・空・正の整数でないものが混ざる・500 個を超える: `400`（`fieldErrors` の `field` は `ingredientIds`）
- ほかのユーザーの食材の ID が混ざっていても `400` にはしない。自分のレシピの材料には出てこないので、結果は変わらない
- `missing` は、レシピの材料の並び順。`totalIngredients` はレシピの材料の数

### 4.4 作った記録（A-15〜A-19）

**A-15 `GET /api/cooking-logs?month=2026-12`**

```json
[
  { "id": 20, "recipeId": 5, "recipeName": "オムライス", "cookedOn": "2026-12-05", "cost": 180, "purchasedTotal": 800 }
]
```

- `month` を省いたら今月。日付の新しい順（同じ日なら、あとから記録したものが先）
- `month` は `YYYY-MM` の形。違えば `400`
- `purchasedTotal` は、この記録のために買ったものの合計（F-11）。なければ `0`
- `recipeId` は、レシピを消していたら `null`（記録は料理名とともに残る）

**A-16 `GET /api/cooking-logs/{id}`**

- A-15 の項目に、`note`（感想）と `purchases`（この記録のために買ったもの。形は A-20 と同じ）を足したもの

**A-17 `POST /api/cooking-logs`**

```json
{
  "recipeId": 5,
  "cookedOn": "2026-12-05",
  "note": "卵がふわふわにできた",
  "purchases": [
    { "itemName": "鶏もも肉", "store": "近所のスーパー", "amount": 500 },
    { "itemName": "ケチャップ", "store": "近所のスーパー", "amount": 300 }
  ]
}
```

- `cost` と `recipeName` は送らない。サーバーがその時点のレシピから計算・コピーして保存する（[データベース設計書](database.md) 3.5）
- `purchases` は省略できる。入れたものは買い物の記録として保存し、この記録と結びつける。買った日は `cookedOn` と同じにする
- 作った記録と買い物の記録は、1つのトランザクションで保存する（片方だけ保存されることがないようにする）
- `purchases` の各行には `memo` も入れられる（省略できる）
- `recipeId` のレシピが、ほかのユーザーのものか存在しない: `400`（`field` は `recipeId`）
- 買ったものの行ごとのエラーは、`purchases[1].itemName` のように何行目かがわかる項目名で返す（0 から数える）

**A-18 `PUT /api/cooking-logs/{id}`**

```json
{ "cookedOn": "2026-12-05", "note": "卵がふわふわにできた" }
```

- 変えられるのは、作った日と感想だけ。レシピと費用は変えない（記録したときの値を残すため）。ほかの項目は送られてきても無視する
- PUT なので、送られてこなかった項目は空として扱う（作った日がなければ `400`）
- 作った日を変えても、結びついた買い物の日付は変えない
- 結びついた買い物は、A-22・A-23 で変える

**A-19 `DELETE /api/cooking-logs/{id}`**

- 結びついた買い物の記録は消さず、結びつきだけを外す（[データベース設計書](database.md) 3.6）

### 4.5 買い物の記録（A-20〜A-23）

**A-20 `GET /api/purchases?month=2026-12`**

```json
[
  { "id": 31, "purchasedOn": "2026-12-05", "store": "近所のスーパー", "itemName": "鶏もも肉", "amount": 500, "memo": null, "cookingLogId": 20, "recipeName": "オムライス" }
]
```

- `month` を省いたら今月。日付の新しい順
- `recipeName` は、結びつく作った記録の料理名（なければ `null`）

**A-21 `POST /api/purchases`・A-22 `PUT /api/purchases/{id}`**

```json
{ "purchasedOn": "2026-12-05", "store": "近所のスーパー", "itemName": "まとめ買い", "amount": 1000, "memo": null, "cookingLogId": null }
```

- `cookingLogId` を指定するときは、ログイン中のユーザーの作った記録でなければ `400`（存在しない ID や、数でない値も同じ。`field` は `cookingLogId`）
- `cookingLogId` が `null` か、送られてこなければ、料理と関係のない買い物になる。PUT は全体を書き換えるので、作った記録との結びつきを残すときは、今の `cookingLogId` をそのまま送る
- 成功したら、A-20 の1件分の形で返す（A-21 は `201`、A-22 は `200`）
- `month` は A-15 と同じ形（違えば `400`）。同じ日なら、あとから記録したものが先

**A-23 `DELETE /api/purchases/{id}`**

- `204`。作った記録のために買ったものを消すと、その記録の `purchasedTotal` からも外れる

### 4.6 月ごとの食費（A-24）

**A-24 `GET /api/reports/monthly?from=2026-07&to=2026-12`**

```json
[
  { "month": "2026-11", "total": 32000, "forCooking": 12000, "other": 20000 },
  { "month": "2026-12", "total": 1800, "forCooking": 800, "other": 1000 }
]
```

- 省いたら、今月までの6か月分。古い月から順に並べる
- `to` だけ省いたら今月まで、`from` だけ省いたら `to` までの6か月分
- 形が違う（`YYYY-MM` でない）・`from` が `to` より後・24か月を超えるときは `400`（`field` は `from` か `to`）
- `forCooking` は作った記録と結びつく買い物、`other` はそれ以外。`total` はその合計
- 買い物のない月も `0` で返す（グラフの横軸が飛ばないようにする）
- 計算は [データベース設計書](database.md) 4.3 のとおり。作った記録の費用は足さない

---

## 5. 入力のチェック

画面でもチェックするが、サーバーでも必ずチェックする（画面のチェックは回避できるため）。

| 項目 | きまり |
|---|---|
| `username` | 英数字とアンダースコアで 3〜30 文字 |
| `password` | 8〜72 文字 |
| 食材の `name` | 1〜50 文字 |
| `purchaseQuantity`・材料の `quantity` | 0 より大きく、99,999,999.99 以下、小数2桁まで |
| `unit` | 1〜10 文字 |
| `purchasePrice`・`amount` | 0〜9,999,999 の整数 |
| 料理名 `name`・`itemName` | 1〜100 文字 |
| `category` | `dish`・`sweets`・`other` のどれか |
| `servings` | 1〜99 の整数 |
| `instructions`・`note`・`memo` | 10,000 文字まで |
| `store` | 50 文字まで |
| レシピの `ingredients` | 1〜50 件。同じ食材を2回入れない |
| `cookedOn`・`purchasedOn` | `YYYY-MM-DD` の形の正しい日付。未来の日付は不可（「今日」は日本の時間で決める） |
| `purchases`（A-17） | 20 件まで |

- 文字の前後の空白は取り除いてからチェックする
- 文字数は、見た目の1文字を1文字として数える

---

## 6. サーバーの構成

Ruby on Rails（Ruby 4.0・Rails 8.1）の API モード（画面を作らず、JSON だけを返す作り）で作る。

### 6.1 層の分け方

```mermaid
flowchart LR
  C[Controller<br>URL と JSON<br>ログインの確認] --> M[Model<br>入力のチェック<br>費用の計算]
  C --> Q[Query<br>複雑な検索・集計]
  M --> D[(MySQL)]
  Q --> D
  C --> V[Jbuilder<br>返す JSON の形]
```

| 層 | 場所 | 役割 |
|---|---|---|
| Controller | `app/controllers/api/` | URL と JSON を受け取り、ログインを確かめ、Model や Query を呼んで、結果を返す |
| Model | `app/models/` | ActiveRecord のクラス。テーブルのつながり、入力のチェック（5章）、レシピの費用の計算（[データベース設計書](database.md) 4.2） |
| Query | `app/queries/` | 家にある食材から探す（A-14）、月ごとの食費（A-24）のような、SQL を組み立てる処理 |
| View | `app/views/api/` | Jbuilder で、返す JSON の形を決める |

### 6.2 データベースの扱い方
ActiveRecord を使う。集計のように SQL で書いたほうがわかりやすいものは、Query の中で SQL を書く。

- 開発中は、ログに出る SQL を見て、思ったとおりの SQL が実行されているかを確かめる
- 一覧で、行ごとに SQL が実行される（N+1 問題）ことがないよう、`includes` でまとめて読む

### 6.3 ユーザーごとのデータの分け方
[データベース設計書](database.md) 5章を、次の書き方で守る。

- データは必ず、ログイン中のユーザーから辿って探す（例: `Current.user.ingredients.find(params[:id])`）。`Ingredient.find(params[:id])` のように、ID だけで探さない
- ほかのユーザーのデータを指定されたときは、見つからない（`ActiveRecord::RecordNotFound`）ので、`404` を返す

### 6.4 JSON の項目名の変換
- 受け取るとき: JSON の項目名を snake_case に変えてから Controller に渡す（`cookedOn` → `cooked_on`）
- 返すとき: Jbuilder の設定で camelCase に変える（`cooked_on` → `cookedOn`）

### 6.5 フォルダ（機能ごと）

```
app/
├── controllers/api/
│   ├── sessions_controller.rb       ログイン・ログアウト・ログイン中のユーザー（A-02〜A-04）
│   ├── registrations_controller.rb  ユーザー登録（A-01）
│   ├── ingredients_controller.rb    食材（A-05〜A-08）
│   ├── recipes_controller.rb        レシピ（A-09〜A-13）
│   ├── recipe_searches_controller.rb 家にある食材から探す（A-14）
│   ├── cooking_logs_controller.rb   作った記録（A-15〜A-19）
│   ├── purchases_controller.rb      買い物の記録（A-20〜A-23）
│   └── reports_controller.rb        月ごとの食費（A-24）
├── models/       User・Session・Ingredient・Recipe・RecipeIngredient・CookingLog・Purchase
├── queries/      RecipesByIngredientsQuery・MonthlyReportQuery
└── views/api/    Jbuilder のファイル
```

### 6.6 テスト
- RSpec のリクエストスペック（API を呼んで、返ってくるステータスと JSON を確かめる）を中心に書く。テストのデータは FactoryBot で作る
- テストは、本番と同じ MySQL 8.4 で動かす（ローカルは `compose.yaml` の MySQL、GitHub Actions は MySQL のサービスコンテナ）
- コードの書き方は RuboCop で確かめる


