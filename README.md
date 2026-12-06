# recipe-wallet

自分のレシピを登録し、**料理にいくらかかったか・今月いくら食費を使ったか**がわかる、スマホ向けのレシピ帳です。

> 作っている途中です。機能ができるたびに、この README を更新します。

## 1. アプリの概要と作った理由

### 概要
- レシピ（料理名・カテゴリ・何人分か・材料・作り方）を登録し、料理名・材料・カテゴリで探せる
- 食材の値段から、レシピ全体と1人分の費用を自動で計算する
- 家にある食材を選ぶと、それで作れるレシピを、足りない材料が少ない順に出す
- 作った記録と買い物の記録をつけ、月ごとの食費をグラフで見られる
- ユーザー登録をすれば、ほかの人も自分のデータだけを使える

### できている機能

| 機能 | 状態 |
|---|---|
| ユーザー登録・ログイン・ログアウト（5回続けて失敗したら15分ロック、ログインは30日保つ） | できた |
| 食材の登録・編集・削除（1単位あたりの値段の表示、名前で検索） | できた |
| レシピの登録・編集・削除、費用の計算（全体と1人分）、料理名・材料・カテゴリでの検索 | できた |
| 家にある食材から探す（選んだ食材で作れるレシピを、足りない材料が少ない順に表示） | できた |
| 作った記録（いつ・どのレシピを作ったか、感想、そのために買ったもの。計算した費用と買った額を並べる） | できた |
| 買い物の記録・月ごとの食費 | これから |

### 作った理由
<!-- TODO: 自分の言葉で書く（料理・お菓子作りが趣味であること、家計簿をつけたいこと など） -->

## 2. スクリーンショット

<!-- TODO: 機能ができたら、主な画面と操作の流れ（GIF）を貼る -->

| ログイン | レシピの一覧 | レシピの詳細と費用 | 月ごとの食費 |
|---|---|---|---|
| （準備中） | （準備中） | （準備中） | （準備中） |

## 3. 使った技術と選んだ理由

| 部分 | 使ったもの | 選んだ理由 |
|---|---|---|
| 画面 | Nuxt 4（Vue・Vite・TypeScript）、SPA として書き出す | <!-- TODO --> |
| サーバー | Ruby 4.0・Ruby on Rails 8.1（API モード） | <!-- TODO --> |
| データベース | MySQL 8.4（AWS RDS） | <!-- TODO --> |
| 公開 | AWS（CloudFront・EC2・RDS）、Docker、Terraform | <!-- TODO --> |
| テスト・チェック | Vitest、RSpec、ESLint、RuboCop、Brakeman、GitHub Actions | <!-- TODO --> |

詳しい比較は [要件定義書 8.2](docs/requirements.md) にあります。

## 4. 構成図

```mermaid
flowchart LR
  U[ブラウザ<br>スマホ・パソコン] -- HTTPS --> CF[CloudFront]
  subgraph AWS["AWS シドニーリージョン"]
    CF -- HTTP --> EC2[EC2<br>Docker<br>Ruby on Rails<br>画面のファイルも配る]
    EC2 -- 3306 --> RDS[(RDS<br>MySQL 8.4)]
  end
```

詳しくは [インフラ構成書](docs/infra.md) にあります。

## 5. ローカルでの起動方法

### 必要なもの
- Docker Desktop（MySQL を動かす）
- Ruby 4.0.10（rbenv などで入れる。版は `backend/.ruby-version`）
- Node.js 24 以上

### 起動
ポートは画面 5173・サーバー 8080・MySQL 3306 を使います。

```sh
# 1. MySQL を起動する（リポジトリのルートで）
docker compose up -d --wait db

# 2. サーバーを起動する
cd backend
bundle install
bin/rails db:prepare
bin/rails server -p 8080

# 3. 画面を起動する（別のターミナルで）
cd frontend
npm install
npm run dev
```

http://localhost:5173 を開きます。画面の `/api` は 8080 のサーバーに転送されます。

### テストとチェック

```sh
# 画面
cd frontend
npm run lint && npm run typecheck && npm test

# サーバー（MySQL を起動しておく）
cd backend
bin/rubocop && bin/brakeman --no-pager && bin/bundler-audit && bundle exec rspec
```

## 6. 工夫した点・苦労した点、今後やりたいこと

### 工夫した点
<!-- TODO: 機能を作りながら書き足す -->

### 苦労した点
<!-- TODO: 機能を作りながら書き足す -->

### 今後やりたいこと
- カメラ検索：冷蔵庫の中を撮ると、写っている食材でレシピを探す
- AI のレシピ考案：家にある食材・気分・予算から新しいレシピを考える

## 資料

| 資料 | 内容 |
|---|---|
| [要件定義書](docs/requirements.md) | 作るもの・作らないもの・完成の条件 |
| [データベース設計書](docs/database.md) | テーブル・計算のしかた・データの分け方 |
| [API 設計書](docs/api.md) | API の一覧と詳細・ログインの仕組み |
| [画面設計書](docs/screens.md) | 画面の一覧と動き |
| [インフラ構成書](docs/infra.md) | AWS の構成・動かし方・料金 |
