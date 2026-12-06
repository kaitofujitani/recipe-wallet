# CLAUDE.md

Claude Code がこのリポジトリで作業するときの決まり。

## 概要

recipe-wallet は、レシピ帳と食費の管理をまとめた、スマホ向けの Web アプリ。就職活動で GitHub に提出し、面接で見せる。

- 画面: `frontend/`（Nuxt 4・Vue・Vite・TypeScript。`ssr: false` の SPA として `nuxt generate` で書き出す）
- サーバー: `backend/`（Ruby 4.0・Rails 8.1 の API モード。書き出した画面のファイルも配る）
- データベース: MySQL 8.4（ローカルはルートの `compose.yaml`、本番は AWS RDS）
- 公開: AWS（CloudFront・EC2・RDS、シドニーリージョン）

## 資料が先

- 作るもの・決まりは `docs/` にある（要件定義書・データベース・API・画面・インフラ）。実装は資料に合わせる。
- 資料と違うことをしたくなったら、先にユーザーに確かめ、決まったら資料も直す（改訂履歴に書く）。
- 機能ができたら README（6項目）も更新する。

## 守るルール

- 前のアプリ（tasukumanezimennto）の資料やコードを型として持ち込まない。
- 技術: 画面は React を使わない（Vite と TypeScript は使う）。サーバーは Java・JDK を使わない。DB は PostgreSQL を使わない。AWS の EC2 と RDS を使う。

## 作業の分担

- 準備・設定は Claude が作る。
- 最初の機能（食材の登録・編集・削除）はユーザーが書く。Claude は答えのコードを書かず、ヒントと確認をする。
- 似た機能は Claude が書き、ユーザーがレビューする。
- 難しいところ（費用の計算、食材から探す SQL、食費の集計、ユーザーごとのデータの分離のテスト）は、ユーザーが先に考え、一緒に仕上げる。

## 進め方（Issue → ブランチ → PR → マージ）

1. 先に `gh issue create` で Issue を作る（背景・やること・完了条件）。
2. 最新の `main` から `<type>/#<Issue番号>-<説明>` のブランチを作る（type: feature / fix / docs / refactor / chore）。`#` があるので、コマンドではブランチ名を引用符で囲む。
3. コミットは `<type>: <日本語の説明>`（Conventional Commits。type: feat / fix / docs / refactor / chore / test / style）。
4. push して `gh pr create`。本文に `Closes #番号`。GitHub Actions が通ってからマージする。
5. マージはユーザーの確認を得てから。`main` への直接 commit・push はしない。

## ローカルで動かす

ポートは画面 5173・サーバー 8080・MySQL 3306 に固定する。使われていても別のポートで起動しない。何が使っているかを調べ、ユーザーに伝えてから止める。

```sh
docker compose up -d --wait db                            # MySQL（ルートで）
cd backend && bin/rails db:prepare && bin/rails server -p 8080
cd frontend && npm run dev                                # /api は 8080 に転送される
```

Ruby は rbenv で入れた 4.0.10（`backend/.ruby-version`）。シェルで rbenv が有効になっていなければ、コマンドの前に `export PATH="$HOME/.rbenv/versions/4.0.10/bin:$PATH"` を付ける。

## チェックとテスト

- 画面: `npm run lint`（警告も失敗）・`npm run typecheck`・`npm test`（Vitest + @nuxt/test-utils。API は `registerEndpoint` で差し替える）・`npm run generate`
- サーバー: `bin/rubocop`・`bin/brakeman --no-pager`・`bin/bundler-audit`・`bundle exec rspec`（リクエストスペック + FactoryBot。MySQL が動いている必要がある）
- 変えたら関係するものを動かし、結果をそのまま報告する。

## 書き方の決まり

- 画面の文言・コメントは日本語、識別子は英語。
- サーバーの JSON は camelCase で返し、受け取った JSON は snake_case に変換する。
- 他人のデータは `Current.user.ingredients.find(id)` のように、ログイン中のユーザーから探す（見つからなければ 404）。
- テーブルの変更は Rails のマイグレーションで行い、`db/schema.rb` もコミットする。

## 安全

- `backend/config/master.key`・パスワード・`SECRET_KEY_BASE` などの秘密の値をコミットしない。本番の値は AWS の Parameter Store に置く。
- `terraform apply`・`destroy` など AWS のものを作る・変える・消す操作は、ユーザーの確認を得てから行う。
- 料金をできるだけ抑える。ふだんは EC2 と RDS を止めておき、見せるときだけ動かす（インフラ構成書 3章）。
