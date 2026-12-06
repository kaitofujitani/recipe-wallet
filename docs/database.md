# recipe-wallet データベース設計書

| 項目 | 内容 |
|---|---|
| 版 | 0.4 |
| 作成日 | 2026-12-05 |
| 更新日 | 2026-12-06 |
| もとにした資料 | [要件定義書](requirements.md) 0.4 |

### 改訂履歴

| 版 | 日付 | 内容 |
|---|---|---|
| 0.1 | 2026-12-05 | 最初の下書き |
| 0.2 | 2026-12-05 | 未決事項の Q-01〜Q-04 を案のとおりに決めた。食費の内訳は2つ（4.3）、カテゴリは3つ（3.3）、使われている食材は削除できない（3.4）、ユーザー名は大文字と小文字を区別しない（3.1） |
| 0.3 | 2026-12-07 | サーバーを Ruby on Rails に変えたのに合わせて直した。テーブルは Rails のマイグレーションで作る（1章・7章）、パスワードのカラム名を `password_digest` にした（3.1）、セッションを Rails のログインの仕組みの `sessions` テーブルで持つ（3.7） |
| 0.4 | 2026-12-06 | 照合順序の動きを MySQL で確かめた結果を書いた（1章）。読み出した結果の文字コードの設定を足した |

---

## 1. 方針

| 項目 | 決めたこと | 理由 |
|---|---|---|
| データベース | MySQL 8.4（AWS RDS） | 要件定義書 8.2。8.4 は長期サポート版 |
| 文字コード | `utf8mb4` | 絵文字を含むすべての文字を保存できる |
| 照合順序（文字の比べ方） | `utf8mb4_ja_0900_as_cs` | 日本語向けの比べ方。「は」と「ぱ」のように濁点・半濁点が違う文字を、別の文字として扱う（MySQL の標準の `utf8mb4_0900_ai_ci` では同じ文字として扱ってしまう）。ひらがなとカタカナは同じ文字として扱うので、「たまご」で「タマゴ」も見つかる。MySQL 8.4 で確かめた（テストは `spec/db/japanese_text_spec.rb`） |
| ID | `BIGINT` の連番（`AUTO_INCREMENT`） | 単純で、MySQL で最も扱いやすい |
| 金額 | `INT`（円） | 円は小数を使わない。計算の途中で出る小数は、最後に四捨五入する（4.2） |
| 量 | `DECIMAL(10,2)` | 「0.5個」「12.5g」のような小数を、誤差なく保存できる（`FLOAT` は誤差が出る） |
| 日時 | `DATETIME`（UTC で保存） | 表示するときに日本時間に直す |
| 日付 | `DATE` | 「作った日」「買った日」は日本時間の日付をそのまま保存する |
| テーブルとカラムの名前 | 英小文字とアンダースコア、テーブルは複数形 | MySQL でよく使われる書き方 |
| テーブルの作成・変更 | Rails のマイグレーション（`db/migrate/` の Ruby のファイル）。できあがったテーブルの形は `db/schema.rb` に書き出され、これもコミットする | 変更の履歴をソースコードと一緒に管理でき、どの環境でも同じ手順でテーブルを作れる |
| 文字コードと照合順序の設定場所 | ローカルとテストは `config/database.yml` と `compose.yaml`、本番は RDS のパラメータ | どの環境でも同じ比べ方になるようにする |
| 読み出した結果の文字コード | 接続の設定で `character_set_results` を `utf8mb4` にする（`config/database.yml`） | MySQL につなぐライブラリ（trilogy）が `utf8mb4_ja_0900_as_cs` を知らず、そのままだと読み出した日本語が UTF-8 の文字列にならないため。比べ方・並べ方は列の照合順序で決まるので変わらない |

---

## 2. ER図

```mermaid
erDiagram
  users ||--o{ sessions : "ログインする"
  users ||--o{ ingredients : "登録する"
  users ||--o{ recipes : "登録する"
  users ||--o{ cooking_logs : "記録する"
  users ||--o{ purchases : "記録する"
  recipes ||--|{ recipe_ingredients : "材料を持つ"
  ingredients ||--o{ recipe_ingredients : "材料として使われる"
  recipes |o--o{ cooking_logs : "作られる"
  cooking_logs |o--o{ purchases : "そのために買う"

  users {
    BIGINT id PK
    VARCHAR username UK
    VARCHAR password_digest
    INT failed_login_count
    DATETIME locked_until
  }
  sessions {
    BIGINT id PK
    BIGINT user_id FK
    VARCHAR ip_address
    VARCHAR user_agent
  }
  ingredients {
    BIGINT id PK
    BIGINT user_id FK
    VARCHAR name
    DECIMAL purchase_quantity
    VARCHAR unit
    INT purchase_price
  }
  recipes {
    BIGINT id PK
    BIGINT user_id FK
    VARCHAR name
    VARCHAR category
    SMALLINT servings
    TEXT instructions
  }
  recipe_ingredients {
    BIGINT id PK
    BIGINT recipe_id FK
    BIGINT ingredient_id FK
    DECIMAL quantity
    INT sort_order
  }
  cooking_logs {
    BIGINT id PK
    BIGINT user_id FK
    BIGINT recipe_id FK
    VARCHAR recipe_name
    DATE cooked_on
    INT cost
    TEXT note
  }
  purchases {
    BIGINT id PK
    BIGINT user_id FK
    BIGINT cooking_log_id FK
    DATE purchased_on
    VARCHAR store
    VARCHAR item_name
    INT amount
    TEXT memo
  }
```

- 図では主なカラムだけを書いた。すべてのカラムは「3. テーブル定義」にある
- `created_at`・`updated_at` はすべてのテーブルにある（図では省いた）

---

## 3. テーブル定義

表の「必須」は `NOT NULL` のこと。すべてのテーブルに、次の2つのカラムもある。

| カラム | 型 | 必須 | 内容 |
|---|---|---|---|
| `created_at` | `DATETIME` | ○ | 作った日時（UTC） |
| `updated_at` | `DATETIME` | ○ | 最後に変えた日時（UTC） |

### 3.1 users（ユーザー）

| カラム | 型 | 必須 | 内容 |
|---|---|---|---|
| `id` | `BIGINT` | ○ | 主キー、連番 |
| `username` | `VARCHAR(30)` | ○ | ユーザー名。ほかのユーザーと重ならない |
| `password_digest` | `VARCHAR(100)` | ○ | BCrypt でハッシュ化したパスワード。カラム名は Rails の `has_secure_password` の決まりに合わせる |
| `failed_login_count` | `INT` | ○ | 続けてログインに失敗した回数。成功したら 0 に戻す。初期値 0 |
| `locked_until` | `DATETIME` | | この日時（UTC）まではログインできない。ロックしていなければ空 |

- 制約: `UNIQUE (username)`
- ユーザー名に使える文字は、英数字とアンダースコア（`_`）で 3〜30 文字とする（入力のチェックは API で行う）。大文字と小文字は区別しない（`Taro` と `taro` は同じユーザー名として扱い、重ねて登録できない）。そのため、保存する前に小文字にそろえる
- ログインのロック: 5回続けて失敗したら、15分ロックする（`locked_until` に今から15分後を入れる）。回数と時間は API 設計で確定する

### 3.2 ingredients（食材）

| カラム | 型 | 必須 | 内容 |
|---|---|---|---|
| `id` | `BIGINT` | ○ | 主キー、連番 |
| `user_id` | `BIGINT` | ○ | 持ち主（`users.id`） |
| `name` | `VARCHAR(50)` | ○ | 食材の名前（例: 卵） |
| `purchase_quantity` | `DECIMAL(10,2)` | ○ | 買ったときの量（例: 10） |
| `unit` | `VARCHAR(10)` | ○ | 単位（例: 個、g、ml） |
| `purchase_price` | `INT` | ○ | 買ったときの値段（円）（例: 250） |

- 制約
  - `FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE`
  - `UNIQUE (user_id, name)`（同じユーザーが同じ名前の食材を2つ登録できない）
  - `CHECK (purchase_quantity > 0)`、`CHECK (purchase_price >= 0)`
- レシピで材料として使っている食材は削除できない（`recipe_ingredients` の外部キーで止める。3.4）。削除しようとしたときは、かわりに「この食材を使っているレシピ」を表示する

### 3.3 recipes（レシピ）

| カラム | 型 | 必須 | 内容 |
|---|---|---|---|
| `id` | `BIGINT` | ○ | 主キー、連番 |
| `user_id` | `BIGINT` | ○ | 持ち主（`users.id`） |
| `name` | `VARCHAR(100)` | ○ | 料理名 |
| `category` | `VARCHAR(20)` | ○ | カテゴリ。`dish`（料理）・`sweets`（お菓子）・`other`（その他）のどれか |
| `servings` | `SMALLINT` | ○ | 何人分か（1〜99） |
| `instructions` | `TEXT` | | 作り方 |

- 制約
  - `FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE`
  - `CHECK (category IN ('dish', 'sweets', 'other'))`
  - `CHECK (servings BETWEEN 1 AND 99)`
- カテゴリは `ENUM` 型ではなく、`VARCHAR` と `CHECK` 制約で決まった値だけを入れる。`ENUM` は値を足すときにテーブルの定義を変える必要があり、Rails の `enum`（値を文字列で保存する書き方）とも合わせやすいため

### 3.4 recipe_ingredients（レシピの材料）

| カラム | 型 | 必須 | 内容 |
|---|---|---|---|
| `id` | `BIGINT` | ○ | 主キー、連番 |
| `recipe_id` | `BIGINT` | ○ | どのレシピの材料か（`recipes.id`） |
| `ingredient_id` | `BIGINT` | ○ | どの食材を使うか（`ingredients.id`） |
| `quantity` | `DECIMAL(10,2)` | ○ | 使う量。単位は食材の `unit` と同じ（要件定義書 4.1「単位」） |
| `sort_order` | `INT` | ○ | レシピの中での材料の並び順（0 から） |

- 制約
  - `FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE`（レシピを消したら材料も消える）
  - `FOREIGN KEY (ingredient_id) REFERENCES ingredients(id) ON DELETE RESTRICT`（使われている食材は消せない）
  - `UNIQUE (recipe_id, ingredient_id)`（1つのレシピに同じ食材を2回入れない）
  - `CHECK (quantity > 0)`
- `user_id` は持たない。持ち主はレシピ（`recipes.user_id`）でわかるため
- レシピと食材は、同じユーザーのものでなければならない。これはデータベースの制約では決められないので、API で確かめる（5章）

### 3.5 cooking_logs（作った記録）

| カラム | 型 | 必須 | 内容 |
|---|---|---|---|
| `id` | `BIGINT` | ○ | 主キー、連番 |
| `user_id` | `BIGINT` | ○ | 持ち主（`users.id`） |
| `recipe_id` | `BIGINT` | | 作ったレシピ（`recipes.id`）。レシピを消したら空になる |
| `recipe_name` | `VARCHAR(100)` | ○ | 記録したときの料理名 |
| `cooked_on` | `DATE` | ○ | 作った日 |
| `cost` | `INT` | ○ | 記録したときのレシピの費用（円） |
| `note` | `TEXT` | | 感想 |

- 制約
  - `FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE`
  - `FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE SET NULL`
  - `CHECK (cost >= 0)`
- 料理名と費用は、記録したときの値をコピーして持つ。あとでレシピの名前や食材の値段を変えても、記録は変わらない（要件定義書 4.1「値段が変わったとき」）。レシピを消しても、記録は料理名とともに残る
- `cost` はレシピ全体の費用（何人分かで割る前の額）とする

### 3.6 purchases（買い物の記録）

| カラム | 型 | 必須 | 内容 |
|---|---|---|---|
| `id` | `BIGINT` | ○ | 主キー、連番 |
| `user_id` | `BIGINT` | ○ | 持ち主（`users.id`） |
| `cooking_log_id` | `BIGINT` | | どの作った記録のために買ったか（`cooking_logs.id`）。料理と関係なければ空 |
| `purchased_on` | `DATE` | ○ | 買った日 |
| `store` | `VARCHAR(50)` | | お店 |
| `item_name` | `VARCHAR(100)` | ○ | 買ったもの |
| `amount` | `INT` | ○ | 金額（円） |
| `memo` | `TEXT` | | メモ |

- 制約
  - `FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE`
  - `FOREIGN KEY (cooking_log_id) REFERENCES cooking_logs(id) ON DELETE SET NULL`
  - `CHECK (amount >= 0)`
- 作った記録を消しても、買い物の記録は消さない（お金を使ったことは変わらないため）。結びつきだけが外れて、料理と関係のない買い物として残る
- 作った記録から入れる買い物は、作った記録と同じ日付を初期値にする（API で行う）

### 3.7 ログインのセッション

### sessions（ログインのセッション）

ログインの状態はデータベースに保存する。EC2 でアプリを再起動しても、ログインが切れないようにするため。Rails 8 のログインの仕組み（`rails generate authentication`）が作るテーブルを使う。

| カラム | 型 | 必須 | 内容 |
|---|---|---|---|
| `id` | `BIGINT` | ○ | 主キー、連番。Cookie には、この ID を署名して入れる |
| `user_id` | `BIGINT` | ○ | ログインしたユーザー（`users.id`） |
| `ip_address` | `VARCHAR(255)` | | ログインしたときの IP アドレス |
| `user_agent` | `VARCHAR(255)` | | ログインしたときのブラウザ |

- 制約: `FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE`
- ログアウトしたら、その行を消す。最後に使ってから 30日たった行は、使えないものとして扱い、消す（[API 設計書](api.md) 2.1）
- `updated_at` を「最後に使った日時」として使う

---

## 4. 計算のしかた

### 4.1 食材1単位あたりの値段
`purchase_price ÷ purchase_quantity`（例: 卵 250円 ÷ 10個 ＝ 1個 25円）

### 4.2 レシピの費用（F-05）
```
レシピ全体の費用 ＝ 四捨五入（ Σ（食材1単位あたりの値段 × 使う量） ）
1人分の費用     ＝ 四捨五入（ レシピ全体の費用（四捨五入する前） ÷ servings ）
```
- 例: 卵 2個（25円 × 2 ＝ 50円）、2人分 → 全体 50円、1人分 25円（要件定義書 T-04）
- 途中では四捨五入せず、最後に1回だけ円にする（材料ごとに四捨五入すると、合計がずれるため）
- レシピの費用は保存せず、表示するたびに計算する。食材の値段を変えたら、すぐに新しい値段で表示されるようにするため（要件定義書 4.1）
- Ruby では `BigDecimal` で計算する（`Float` は誤差が出るため）。Rails は `DECIMAL` のカラムを `BigDecimal` で返す

### 4.3 月ごとの食費（F-10）
食費は買い物の記録だけを合計する（要件定義書 4.1「食費の数え方」）。

```sql
SELECT DATE_FORMAT(purchased_on, '%Y-%m') AS month,
       SUM(amount) AS total,
       SUM(CASE WHEN cooking_log_id IS NOT NULL THEN amount ELSE 0 END) AS for_cooking,
       SUM(CASE WHEN cooking_log_id IS NULL THEN amount ELSE 0 END) AS other
FROM purchases
WHERE user_id = ? AND purchased_on BETWEEN ? AND ?
GROUP BY month
ORDER BY month;
```

- 内訳は「料理のための買い物」と「それ以外」の2つとする（要件定義書 F-10 の「内訳」をこの形にする）。お店ごとの内訳は出さない

### 4.4 計算した費用と買った額の比較（F-11）
作った記録ごとに、`cooking_logs.cost` と、その記録に結びつく `purchases.amount` の合計を並べる。

### 4.5 家にある食材から探す（F-07）
選んだ食材の ID の一覧から、レシピごとに「足りない材料の数」を数え、少ない順に並べる。

```sql
SELECT r.id, r.name,
       COUNT(*) AS total,
       SUM(CASE WHEN ri.ingredient_id IN (?, ?, ...) THEN 0 ELSE 1 END) AS missing
FROM recipes r
JOIN recipe_ingredients ri ON ri.recipe_id = r.id
WHERE r.user_id = ?
GROUP BY r.id, r.name
HAVING SUM(CASE WHEN ri.ingredient_id IN (?, ?, ...) THEN 1 ELSE 0 END) > 0
ORDER BY missing, r.name;
```

- 選んだ食材を1つも使わないレシピは出さない（`HAVING`）
- 材料が1つもないレシピは対象にしない

---

## 5. ユーザーごとのデータの分け方

要件定義書 6.6「すべてのデータに『誰のデータか』を持たせ、サーバーは毎回、ログイン中のユーザーのデータかを確かめる」を、次のように守る。

| きまり | 内容 |
|---|---|
| 持ち主のカラム | `ingredients`・`recipes`・`cooking_logs`・`purchases` は `user_id` を持つ。`recipe_ingredients` はレシピを通して持ち主がわかる |
| 検索の条件 | データを読む・変える・消す SQL には、必ず `WHERE user_id = <ログイン中のユーザー>` を付ける。ID だけで探さない |
| 見つからないとき | ほかのユーザーのデータを指定されたときは、「ない」として扱う（404）。「あるが見られない」（403）と返すと、ほかの人のデータがあることがわかってしまうため |
| つながるデータ | レシピの材料に選ぶ食材、作った記録のレシピ、買い物の記録が結びつく作った記録は、どれもログイン中のユーザーのものかを API で確かめてから保存する |
| ユーザーの削除 | ユーザーを消すと、`ON DELETE CASCADE` でそのユーザーのデータもすべて消える（退会の機能は最初の版では作らない） |

テストでは、要件定義書の T-11 のように「ユーザー B から、ユーザー A のデータを読む・変える・消す」がすべて 404 になることを、テーブルごとに確かめる。

---

## 6. インデックス

主キー・`UNIQUE`・外部キーには、MySQL が自動でインデックスを作る。これに加えて、よく使う検索のために次を作る。

| テーブル | インデックス | 使う場面 |
|---|---|---|
| `recipes` | `(user_id, name)` | レシピの一覧と料理名の検索 |
| `cooking_logs` | `(user_id, cooked_on)` | 作った記録の一覧（日付順） |
| `purchases` | `(user_id, purchased_on)` | 買い物の記録の一覧、月ごとの食費 |

- 料理名や材料の部分一致の検索（`LIKE '%卵%'`）はインデックスが効かないが、1人あたりのレシピは数百件ほどの見込みなので問題ない（要件定義書 6.3: 200件で検索がすぐ表示される）

---

## 7. マイグレーション

- マイグレーションは、テーブルごとに1つのファイルにする（例: `db/migrate/20261207000000_create_ingredients.rb`）。機能を作るときに、その機能のテーブルを足していく
- `CHECK` 制約は `t.check_constraint`、外部キーは `t.references ... foreign_key: { on_delete: ... }` で書き、3章の制約がデータベースにも入るようにする（Rails の入力のチェックだけに頼らない）
- 一度 main に入ったマイグレーションのファイルは書き換えない。変えるときは、新しいファイルを足す
- 開発用のテストデータはマイグレーションに入れず、`db/seeds.rb` に書く。本番では使わない

