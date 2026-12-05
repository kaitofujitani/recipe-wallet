# recipe-wallet API 設計書

| 項目 | 内容 |
|---|---|
| 版 | 0.2 |
| 作成日 | 2026-12-05 |
| 更新日 | 2026-12-05 |
| もとにした資料 | [要件定義書](requirements.md) 0.5、[データベース設計書](database.md) 0.2 |

### 改訂履歴

| 版 | 日付 | 内容 |
|---|---|---|
| 0.1 | 2026-12-05 | 最初の下書き |
| 0.2 | 2026-12-05 | 未決事項の Q-01〜Q-03 を案のとおりに決めた。データベースは JdbcClient で扱う（6.2）、パッケージ名は `io.github.kaitofujitani.recipewallet`（6.3）、セッションの有効期限は最後に使ってから 30日（2.1） |

---

## 1. 共通のきまり

| 項目 | 決めたこと |
|---|---|
| URL | すべて `/api` から始める。名詞の複数形で、単語はハイフンでつなぐ（例: `/api/cooking-logs`） |
| データの形式 | JSON（UTF-8）。項目名は camelCase（例: `cookedOn`） |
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
- Spring Security と Spring Session（JDBC 版）を使い、ログインの状態を MySQL に保存する（[データベース設計書](database.md) 3.7）
- ログインに成功すると、セッション ID を Cookie で返す

| Cookie の設定 | 値 | 理由 |
|---|---|---|
| 名前 | `SESSION` | Spring Session の標準 |
| `HttpOnly` | あり | JavaScript から読めないようにして、盗まれにくくする |
| `Secure` | あり（本番） | HTTPS のときだけ送る。ローカルの開発では外す |
| `SameSite` | `Lax` | ほかのサイトからの書き換えの操作で、Cookie が送られないようにする |
| 有効期限 | 最後に使ってから 30日 | スマホで毎回ログインし直さなくて済むようにする |

- ログインに成功したときは、セッション ID を新しく作り直す（セッション固定攻撃を防ぐ。Spring Security の標準の動き）

### 2.2 パスワード
- BCrypt でハッシュ化して保存する
- 8〜72文字（BCrypt は 72 バイトまでしか使わないため、上限を決める。半角英数字と記号を想定）

### 2.3 CSRF 対策
- Spring Security の CSRF 対策を使う。トークンは Cookie `XSRF-TOKEN` で渡し、画面は `POST`・`PUT`・`DELETE` のときにその値をヘッダー `X-XSRF-TOKEN` に付ける
- 画面を開いたときに `GET /api/auth/me` を呼び、このときにトークンの Cookie を受け取る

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
- `ingredientIds` が空: `400`

### 4.4 作った記録（A-15〜A-19）

**A-15 `GET /api/cooking-logs?month=2026-12`**

```json
[
  { "id": 20, "recipeId": 5, "recipeName": "オムライス", "cookedOn": "2026-12-05", "cost": 180, "purchasedTotal": 800 }
]
```

- `month` を省いたら今月。日付の新しい順
- `purchasedTotal` は、この記録のために買ったものの合計（F-11）。なければ `0`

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

**A-18 `PUT /api/cooking-logs/{id}`**

```json
{ "cookedOn": "2026-12-05", "note": "卵がふわふわにできた" }
```

- 変えられるのは、作った日と感想だけ。レシピと費用は変えない（記録したときの値を残すため）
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

- `cookingLogId` を指定するときは、ログイン中のユーザーの作った記録でなければ `400`

### 4.6 月ごとの食費（A-24）

**A-24 `GET /api/reports/monthly?from=2026-07&to=2026-12`**

```json
[
  { "month": "2026-11", "total": 32000, "forCooking": 12000, "other": 20000 },
  { "month": "2026-12", "total": 1800, "forCooking": 800, "other": 1000 }
]
```

- 省いたら、今月までの6か月分。古い月から順に並べる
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
| `cookedOn`・`purchasedOn` | 正しい日付。未来の日付は不可 |
| `purchases`（A-17） | 20 件まで |

- 文字の前後の空白は取り除いてからチェックする
- 文字数は、見た目の1文字を1文字として数える

---

## 6. サーバーの構成

### 6.1 層の分け方

```mermaid
flowchart LR
  C[Controller<br>URL と JSON] --> S[Service<br>計算・持ち主の確認<br>トランザクション]
  S --> R[Repository<br>SQL]
  R --> D[(MySQL)]
```

| 層 | 役割 |
|---|---|
| Controller | URL と JSON を受け取り、入力をチェックして Service を呼ぶ。ログイン中のユーザーの ID を Service に渡す |
| Service | 費用の計算、持ち主の確認、トランザクション |
| Repository | SQL を実行する。すべてのメソッドが `userId` を受け取り、SQL の条件に入れる |

### 6.2 データベースの扱い方
Spring の `JdbcClient` を使い、SQL を自分で書く。

| 方法 | 良いところ | 気になるところ |
|---|---|---|
| **JdbcClient**（使う） | 実行される SQL がそのまま見える。集計（4.3）や家にある食材から探す（4.5）のような SQL をそのまま書ける。MySQL の SQL を学べる | 単純な登録・変更の SQL も自分で書く |
| Spring Data JPA | 単純な登録・変更を書く量が少ない | 前のアプリで使った（転用しすぎない、のルール）。Kotlin と組み合わせるための設定が要る。実行される SQL が見えにくい |

### 6.3 パッケージ（機能ごとに分ける）

```
io.github.kaitofujitani.recipewallet
├── auth          ユーザー登録・ログイン（A-01〜A-04）
├── ingredient    食材（A-05〜A-08）
├── recipe        レシピ・費用の計算・家にある食材から探す（A-09〜A-14）
├── cookinglog    作った記録（A-15〜A-19）
├── purchase      買い物の記録（A-20〜A-23）
├── report        月ごとの食費（A-24）
└── common        エラーの返し方・セキュリティの設定
```


