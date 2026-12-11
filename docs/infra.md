# recipe-wallet インフラ構成書

| 項目 | 内容 |
|---|---|
| 版 | 0.8 |
| 作成日 | 2026-12-06 |
| 更新日 | 2026-12-07 |
| もとにした資料 | [要件定義書](requirements.md) 0.7、[API 設計書](api.md) 0.2 |

### 改訂履歴

| 版 | 日付 | 内容 |
|---|---|---|
| 0.1 | 2026-12-06 | 最初の下書き |
| 0.2 | 2026-12-06 | 構成のコードを Terraform に決めた。AWS のアカウントの状態を確かめ、リージョンをシドニーに変えた（東京が使えないため）。料金の目安をシドニーの料金表で確かめ、クレジットのことを加えた（10章） |
| 1.0 | 2026-12-11 | しばらく見せないときに、最後のスナップショットを残して RDS を消し、あとで戻せるようにした（3.1・6.1・10.1） |
| 0.9 | 2026-12-10 | 提出に向けて、開ける IP の確認を外し、誰でも開けるようにした（1章・7章） |
| 0.8 | 2026-12-08 | GitHub の immutable subject に合わせて、OIDC の条件を直した（9.1） |
| 0.7 | 2026-12-07 | main の CI が通ったら、GitHub Actions がイメージを ECR に置くようにした（9.1） |
| 0.6 | 2026-12-07 | 環境を作った。止めていてもかかる料金を減らすため、RDS の管理者のパスワードを Secrets Manager から Parameter Store に移し、EC2 のディスクを 8GB にした。アプリ用の DB のユーザーを作る手順を書いた（5章・6章・8章・9章・10章） |
| 0.5 | 2026-12-07 | Terraform のコードを書いたときに決めたことを書いた。state はこのパソコンに置く、秘密の値を state に入れない方法、CloudFront は IPv4 だけ、`index.html` などの URL でも Cookie・ヘッダーを送る、TLS は CloudFront の標準の証明書のまま（1章・7章・8章） |
| 0.4 | 2026-12-07 | 本番のイメージを作ったときに決めたことを書いた。Dockerfile はリポジトリのルートに置く、秘密のヘッダーを確かめない例外は `/up` だけ、Rails は画面のファイルをキャッシュさせず `/_nuxt/` は CloudFront が長くキャッシュする（4.3・5.1・7.1） |
| 0.3 | 2026-12-07 | サーバーを Ruby on Rails に、画面を Nuxt（SPA として書き出す）に変えたのに合わせて直した（イメージ・メモリ・秘密の値・ヘルスチェック・テーブルの作成・キャッシュする URL） |

---

## 1. 方針

| 項目 | 決めたこと | 理由 |
|---|---|---|
| 料金 | **月 1,000〜3,000円に収める** | 個人の学習のアプリなので、なるべく安くする |
| 動かし方 | **見せるときだけ動かす**。普段は EC2 と RDS を止めておき、動いている様子は README のスクリーンショットで見てもらう | EC2 と RDS は動かしている時間で料金がかかるため。一日中動かすと月 5,000円を超える |
| 環境を作る時期 | 開発中は AWS を使わず、ローカル（Docker で MySQL を動かす）だけで作る。AWS の環境は、公開する準備ができてから作る | 作るまでは料金がかからない |
| リージョン | シドニー（`ap-southeast-2`） | このアカウントは、所属する組織の決まり（SCP）で東京リージョンが使えないため（2026-12-06 に確かめた）。日本からは少し遠い（片道 0.1 秒ほど）が、画面のファイルは CloudFront が日本の近くでキャッシュするので、大きな差はない |
| 環境 | 本番の1つだけ | 料金を抑えるため |
| HTTPS | CloudFront。URL は CloudFront が用意する `https://xxxx.cloudfront.net` | 独自ドメインを買わなくても HTTPS にできる（要件定義書 Q-05 を決めた） |
| 画面のファイル | Rails が API と一緒に配る（EC2） | 要件定義書 8.3。公開するものが1つで済む |
| 外から入れる場所 | CloudFront だけ。EC2 と RDS には直接つなげない | 守る場所を1つにするため |
| 開ける人 | 誰でも開ける（提出まで自分の IP からだけにしていたが、提出に向けて外した） | 要件定義書 P-03 |
| EC2 の操作 | SSM のセッションマネージャー。SSH のポートは開けない | 鍵の管理がいらず、開けるポートを減らせる |
| 構成の管理 | Terraform のコード（`infra/`）で作り、手で画面から作らない。コードは前のアプリのものを写さず、一から書く。state（AWS に何があるかの記録）はこのパソコンの `infra/terraform.tfstate` に置き、Git には入れない | 同じ環境を作り直せる。変更の履歴が残る。前のアプリで使って慣れているので、アプリの新しい技術（Nuxt・Rails・MySQL）に時間を使える。触るのは自分1人なので、state を S3 に置いて共有する仕組みまではいらない |

---

## 2. 構成図

```mermaid
flowchart LR
  U[ユーザーのブラウザ<br>スマホ・パソコン] -- "HTTPS" --> CF[CloudFront<br>xxxx.cloudfront.net]

  subgraph AWS["AWS シドニーリージョン"]
    CF -- "HTTP 80<br>秘密のヘッダー付き" --> EC2

    subgraph VPC["VPC 10.0.0.0/16"]
      subgraph PUB["パブリックサブネット"]
        EC2[EC2<br>Docker<br>Ruby on Rails]
      end
      subgraph PRI["プライベートサブネット（2つのAZ）"]
        RDS[(RDS<br>MySQL 8.4)]
      end
      EC2 -- "3306" --> RDS
    end

    ECR[ECR<br>アプリのイメージ]
    PS[Parameter Store<br>秘密の値]
    CW[CloudWatch Logs<br>アプリのログ]
    SC[EventBridge Scheduler<br>毎晩止める]
  end

  ECR -.-> EC2
  PS -.-> EC2
  CW -. "ログを送る" .- EC2
  SC -. "EC2 と RDS を止める" .-> EC2
  GH[GitHub Actions] -- "イメージを push" --> ECR
```

---

## 3. 動かし方

### 3.1 ふだん
- EC2 と RDS は止めておく。止めている間にかかるのは、ディスクなどの保存の料金だけ（10章）
- 止め忘れを防ぐため、**毎晩 2時に EC2 と RDS を自動で止める**（EventBridge Scheduler。すでに止まっていれば何もしない）
- RDS は、止めてから7日たつと AWS が自動で起動し直す。毎晩止める仕組みで、起動し直してもその晩に止まる
- 1か月以上見せないときは、最後のスナップショットを残して RDS を消す（6.1）。止めていてもかかる料金が、月 約525円から約120円になる

### 3.2 見せるとき
`infra/scripts/start.sh` を実行する。次のことを順に行う（10〜15分ほどかかる）。

1. RDS を起動し、使えるようになるまで待つ
2. EC2 を起動する。EC2 は起動するときに、ECR から最新のイメージを取って動かす
3. EC2 の新しいアドレス（パブリック DNS 名）を CloudFront の送り先に入れ直す（4.1）
4. ヘルスチェックで、アプリが動いていることを確かめる

見せ終わったら `infra/scripts/stop.sh` で止める（止め忘れても、その晩に止まる）。

### 3.3 スクリーンショット
README のスクリーンショットと GIF は、3.2 で動かした本番の環境で撮る。あわせて、AWS の画面（EC2・RDS・CloudFront が動いている様子）も撮り、AWS で動かしたことを示す。

---

## 4. ネットワーク

| もの | 設定 |
|---|---|
| VPC | `10.0.0.0/16` |
| パブリックサブネット | 1つ（`10.0.1.0/24`、`ap-southeast-2a`）。EC2 を置く。インターネットゲートウェイにつなぐ |
| プライベートサブネット | 2つ（`10.0.11.0/24`・`10.0.12.0/24`、`2a`・`2b`）。RDS を置く。インターネットにはつながない。RDS は2つの AZ のサブネットが必要なため2つ作る（データベースを置くのは片方だけ） |
| NAT ゲートウェイ | 使わない（毎月の料金が高いため）。EC2 はパブリックサブネットに置き、インターネットへの通信はインターネットゲートウェイを通す |

### 4.1 EC2 のアドレス
- EC2 には、起動するたびに AWS が割り当てるパブリック IP を使う。固定の IP（Elastic IP）は、止めている間も料金（月 約550円）がかかるので使わない
- そのかわり、起動するたびにアドレスが変わるので、`start.sh` が CloudFront の送り先を入れ直す（3.2）

### 4.2 セキュリティグループ（通してよい通信）

| 対象 | 入ってくる通信 | 理由 |
|---|---|---|
| EC2 | 80番ポート、CloudFront からだけ（AWS が用意する CloudFront の IP の一覧 `com.amazonaws.global.cloudfront.origin-facing` を指定） | CloudFront を通さずに EC2 を直接開けないようにする |
| RDS | 3306番ポート、EC2 のセキュリティグループからだけ | データベースには、アプリからしかつなげないようにする |

- EC2 から出ていく通信は許す（ECR からイメージを取る、秘密の値を読む、OS を更新するなど）

### 4.3 CloudFront からの通信だけを受け付ける
CloudFront の IP の一覧は、ほかの人の CloudFront とも同じものなので、セキュリティグループだけでは「自分の CloudFront から来た通信か」まではわからない。そこで次の2つを組み合わせる。

1. CloudFront が EC2 に送るときに、秘密の値を入れたヘッダー（`X-Origin-Verify`）を付ける
2. Rails は、このヘッダーの値が合わないリクエストを `403` で断る（`backend/lib/origin_verify.rb`）。例外は、EC2 の中から確かめるヘルスチェックの `/up` だけ（「動いている」以外の情報は出さない）
3. 秘密の値が設定されていないときは、すべてのリクエストを断る（設定し忘れて、誰でも開ける状態にしないため）

---

## 5. EC2（アプリを動かす）

| 項目 | 設定 | 理由 |
|---|---|---|
| インスタンスの種類 | `t4g.micro`（Arm、2 vCPU、メモリ 1GB） | いちばん安い種類。Rails は1つのプロセスで動かせば 1GB で足りる。Arm は同じ性能で安い |
| メモリの工夫 | Puma（Rails の Web サーバー）は1つのプロセスで動かす。メモリを効率よく使う jemalloc を使う（Rails の Dockerfile の標準）。スワップ（ディスクをメモリの代わりに使う）を 1GB 作る | 1GB のメモリで足りるようにする。足りなければ `t4g.small` に上げる |
| OS | Amazon Linux 2023 | AWS が保守していて、SSM のエージェントが最初から入っている |
| ディスク | 8GB（gp3）、暗号化する | AMI と同じ、いちばん小さい大きさ。古い Docker のイメージは、アプリを起動するたびに消す |
| 動かし方 | 起動するときに ECR から最新のイメージを取り、Docker で動かす（systemd に登録する） | 起動するだけで最新の版になる |
| IAM ロール | ECR から読む、`/recipe-wallet/` の秘密の値だけを読む、CloudWatch Logs に書く、SSM で操作される | 必要な権限だけにする（最小権限）。コンテナからはこの権限を使えない（メタデータの hop limit 1） |
| メタデータ | IMDSv2 だけを使う | 古い方式（IMDSv1）を狙った攻撃を防ぐ |

### 5.1 アプリのイメージ
- Dockerfile はリポジトリのルートに置く（`docker build -t recipe-wallet .`）。`rails new` が作る本番用の Dockerfile をもとにする。画面（Nuxt で SPA として書き出したファイル）を Rails の `public/` に入れて、1つのイメージにまとめる。画面のために Node.js のサーバーは動かさない
- コンテナの中では Thruster が 80 番で受けて、Puma（3000 番）に渡す
- 手元で動かしたとき、メモリは 130MB ほどだった（2026-12-07）
- Rails は、`/api` 以外の URL には画面の `index.html` を返す（Nuxt の画面の URL を直接開いたり、再読み込みしたりしても画面が出るようにするため。`SpaController`）
- コンテナが起動するときに `bin/rails db:prepare` を実行し、まだ実行していないマイグレーションを流す
- EC2 が Arm なので、イメージも Arm 向けに作る

---

## 6. RDS（データベース）

| 項目 | 設定 | 理由 |
|---|---|---|
| エンジン | MySQL 8.4 | [データベース設計書](database.md) 1章 |
| インスタンスの種類 | `db.t4g.micro`（メモリ 1GB） | いちばん安い種類。1人〜数人で使うアプリには足りる |
| 置き方 | シングル AZ（予備を持たない） | マルチ AZ は料金が倍になる |
| ストレージ | 20GB（gp3）、暗号化する | MySQL で選べるいちばん小さい大きさ |
| 外からの接続 | しない（パブリックアクセスを無効にする） | EC2 からだけつなぐ |
| 自動バックアップ | 7日分を残す | 要件定義書 P-02。バックアップの保存は、データベースの大きさまでは料金がかからない |
| 削除の保護 | 有効にする（消すときだけ外す。6.1） | 間違えて消さないようにする |
| パラメータ | 文字コードを `utf8mb4`、照合順序を `utf8mb4_ja_0900_as_cs`、タイムゾーンを UTC にする | [データベース設計書](database.md) 1章 |
| 管理者のパスワード | Terraform がその場で作り（`ephemeral`）、RDS と Parameter Store に write-only の項目で渡す | 人がパスワードを見たり、Terraform の state に残ったりしない。Secrets Manager（月 約60円）を使わずに済む |

- アプリは管理者ではなく、アプリ用のユーザー（`recipewallet` のデータベースの中だけの権限）でつなぐ。アプリ用のユーザーは、最初に一度だけ `infra/scripts/create-db-user.sh` で作る（EC2 の中で動き、管理者のパスワードは EC2 が Parameter Store から読む）

### 6.1 RDS を消す・戻す
しばらく見せないときは、最後のスナップショットを残して RDS を消す。RDS のストレージの料金（月 約410円）がなくなり、かかるのはスナップショットの料金（使っているデータの分だけ。数円〜十数円）になる。切り替えは Terraform の変数で行う。

| 変数 | 既定値 | 内容 |
|---|---|---|
| `db_enabled` | `true` | RDS を作るかどうか。`false` にすると、RDS と、RDS を毎晩止める仕組みを消す |
| `db_deletion_protection` | `true` | 削除の保護。消す前にだけ `false` にする |
| `db_restore_snapshot` | `null` | 戻すときに使うスナップショットの名前 |

- EC2 は消さない。EC2 の user_data（RDS の接続先を含む）は最初に起動したときに一度だけ動くので、Terraform では変更を見ない（`ignore_changes`）。RDS を同じ名前で戻すと、接続先のアドレスも前と同じになるので、EC2 はそのまま使える
- RDS を消しているあいだ、`start.sh` は「先に RDS を戻す」と出して止まる。`stop.sh` は EC2 だけを止める

**消す**（20〜30分ほど）

1. RDS を起動する。止まっている RDS は設定を変えられないため
   `aws rds start-db-instance --region ap-southeast-2 --db-instance-identifier recipe-wallet` のあと、`aws rds wait db-instance-available --region ap-southeast-2 --db-instance-identifier recipe-wallet`
2. 削除の保護を外す: `terraform -chdir=infra apply -var db_deletion_protection=false`（変わるのは RDS の削除の保護だけ）
3. RDS を消す: `terraform -chdir=infra apply -var db_enabled=false`。消すときに、最後のスナップショット `recipe-wallet-final` が自動で作られる。plan で、消えるのが RDS と `stop_rds` だけで、EC2 が変わらないことを確かめてから実行する
4. `infra/terraform.tfvars` に `db_enabled = false` を書く（次に apply したときに、空の RDS が作られないようにするため）
5. スナップショットができたか確かめる: `aws rds describe-db-snapshots --region ap-southeast-2 --db-snapshot-identifier recipe-wallet-final`

- 自動バックアップ（7日分）は RDS と一緒に消える。残るのは `recipe-wallet-final` だけ
- `recipe-wallet-final` がすでにあると、3 が失敗する。2回目に消すときは、前のスナップショットを消すか、名前を変えておく

**戻す**（15〜30分ほど）

1. `infra/terraform.tfvars` を `db_enabled = true` と `db_restore_snapshot = "recipe-wallet-final"` にする
2. `terraform -chdir=infra plan` で、作られるのが RDS と `stop_rds` だけなのを確かめてから `apply` する
3. 見せるときは、いつもどおり `bash infra/scripts/start.sh`（3.2）
4. 戻せたら、`db_restore_snapshot` は消してよい（`ignore_changes` で、RDS は作り直されない）。`recipe-wallet-final` は、また消すときの前に消しておく

- アプリ用のユーザーとデータはスナップショットに入っているので、`create-db-user.sh` をやり直す必要はない
- 戻した RDS の管理者のパスワードが、Parameter Store の `db-admin-password` と合わなくなることがある（アプリは管理者を使わないので、動きには関係ない）。管理者のパスワードが必要になったら、`rds.tf` の `password_wo_version` と `value_wo_version` を同じ数だけ上げて apply し、両方を新しいパスワードにそろえる

---

## 7. CloudFront

| 項目 | 設定 |
|---|---|
| オリジン（送り先） | EC2 のパブリック DNS 名、HTTP 80 番（起動するたびに入れ直す。4.1） |
| オリジンに付けるヘッダー | `X-Origin-Verify: <秘密の値>`（4.3） |
| ブラウザとの通信 | HTTP は HTTPS に転送する。証明書は CloudFront の標準のもの（`*.cloudfront.net`）を使う。この証明書では TLS の最低の版を選べないので、AWS の決まった設定（TLS 1.0 以上）になる。独自ドメインを使うときに TLS 1.2 以上にする |
| IPv6 | 使わない。開ける人を IP で確かめていたときの名残。また IP で絞るときに困らないよう、そのままにしている |
| 開ける人 | 誰でも開ける。`allowed_ips` に IP を書くと、CloudFront Functions でブラウザの IP を確かめ、それ以外には `403` を返す（提出までこれで自分の IP だけにしていた）。今は空にしてある |
| 料金のクラス | 北米・ヨーロッパ・アジアの拠点だけを使う（`PriceClass_200`） |

### 7.1 URL ごとの扱い

| URL | キャッシュ | オリジンに送るもの | 理由 |
|---|---|---|---|
| `/api/*` | しない | すべての Cookie・クエリ・ヘッダー（`Host` を除く） | ログインのセッション（Cookie `session_id`）と CSRF のヘッダー（`X-CSRF-Token`）を API に届けるため（[API 設計書](api.md) 2章） |
| `/_nuxt/*` | する（1年） | なし | Nuxt（中の Vite）がファイル名に中身のハッシュを付けるので、中身が変わればファイル名も変わる。長くキャッシュしても古いものが出ない。Rails はどのファイルにも `cache-control: no-cache` を付けるので、CloudFront のキャッシュの最小の時間を1年にして上書きする |
| それ以外（`index.html` など） | しない | すべての Cookie・クエリ・ヘッダー（`Host` を除く）。`/api/*` と同じ AWS の決まった設定を使う | 新しい版を公開したら、すぐに画面に反映されるようにする |

- Cookie の `Secure` は本番だけ有効にする（[API 設計書](api.md) 2.1）。CloudFront と EC2 の間は HTTP なので、Rails は `config.assume_ssl = true` で「もとは HTTPS で来た」として扱い、`Secure` 付きの Cookie を出せるようにする（EC2 には CloudFront からしか届かないため、こう扱ってよい）

---

## 8. 秘密の値

| 値 | 置き場所 | 読む人 |
|---|---|---|
| RDS の管理者のパスワード | Parameter Store（`SecureString`、Terraform が write-only で入れる） | `create-db-user.sh`（EC2 の中）が、アプリ用のユーザーを作るときだけ |
| アプリ用の DB のユーザーとパスワード | Parameter Store（`SecureString`） | EC2（アプリの起動時） |
| Rails の `SECRET_KEY_BASE`（Cookie の署名に使う） | Parameter Store（`SecureString`） | EC2（アプリの起動時） |
| CloudFront の秘密のヘッダーの値 | Parameter Store（`SecureString`） | EC2（アプリの起動時）と CloudFront の設定 |

- Terraform は Parameter Store の入れ物だけを仮の値で作り、値の変更は気にしない（`ignore_changes`）。本当の値は `infra/scripts/put-secrets.sh` が作って入れる。こうすると、秘密の値が Terraform の state に入らない
- CloudFront の秘密のヘッダーも、Terraform ではなく `start.sh` が送り先と一緒に入れる（同じ理由）
- Parameter Store の `SecureString` は料金がかからない。Secrets Manager は1つ月 約60円かかるので使わない
- 秘密の値は、ソースコード・GitHub・Docker のイメージ・構成のコード（Terraform などの state を含む）に入れない（要件定義書 6.6）
- アプリは、起動するときに秘密の値を読み、環境変数で Rails に渡す

---

## 9. 公開の手順とログ

### 9.1 新しい版の公開

最初の環境づくりは次の順に行う: `terraform apply` → `scripts/put-secrets.sh`（秘密の値）→ `scripts/push-image.sh`（イメージを ECR に置く）→ `scripts/create-db-user.sh`（アプリ用の DB のユーザー）→ `scripts/start.sh`。2回目からは、main にマージすれば GitHub Actions（`.github/workflows/deploy.yml`）が置く。手元から置きたいときは `push-image.sh` を使う
```mermaid
flowchart LR
  M[main にマージ] --> T[テスト・lint]
  T --> B[イメージを作る<br>Arm 向け]
  B --> P[ECR に push]
  P --> S[次に EC2 を起動したときに<br>最新のイメージで動く]
```

- main の CI（`.github/workflows/ci.yml`）が成功したら、`deploy.yml` が動く。CI が確かめたのと同じコミットで、Arm のランナー（`ubuntu-24.04-arm`）でイメージを作る。名前は `latest` とコミットの ID の2つを付ける
- GitHub Actions は、AWS のアクセスキーを使わずに、OIDC で一時的な権限を受け取る（長く使える鍵を GitHub に置かないため）。この権限は、決まった ECR のリポジトリへの push だけにする。使えるのはこのリポジトリの main ブランチからだけ（`infra/github.tf`）
- このリポジトリは GitHub の immutable subject を使うので、OIDC の `sub` は `repo:<owner>@<owner_id>/<repo>@<repo_id>:ref:refs/heads/main` の形になる。IAM ロールの条件もこの形で書く（名前だけの形では合わず、権限を受け取れない）。番号が入るので、リポジトリを消して同じ名前で作り直されても、なりすませない
- 使うロールの ARN は、リポジトリの変数 `AWS_DEPLOY_ROLE_ARN` に入れる（秘密の値ではないが、アカウント ID をコードに書かないため）
- EC2 が動いている間に新しい版にしたいときは、`start.sh` と同じように EC2 を再起動する
- ECR には最新の5つのイメージだけを残し、古いものは自動で消す
- データベースのテーブルの変更は、アプリの起動時に `bin/rails db:prepare` が行う（[データベース設計書](database.md) 7章）

### 9.2 ログと見張り

| 項目 | 設定 |
|---|---|
| アプリのログ | Docker から CloudWatch Logs に送る。7日で消す |
| ヘルスチェック | Rails に最初からある `/up` を、`/api/health` でも開けるようにする（ほかの情報は出さない） |
| 料金の見張り | AWS Budgets で月の予算を 3,000円（約 20ドル）にし、1,500円を超えたときと 3,000円を超えたとき・超えそうなときにメールで知らせる。クレジットを差し引く前の金額で見張る（クレジットがなくなったあとにかかる額がわかるようにするため） |

---

## 10. 料金の目安

### 10.1 止めていてもかかる分（月）

| もの | 目安 |
|---|---|
| RDS のストレージ 20GB（0.138ドル/GB） | 約 410円 |
| EC2 のディスク 8GB（0.096ドル/GB） | 約 115円 |
| ECR・CloudWatch Logs・Parameter Store・CloudFront・Budgets・Scheduler | ほぼ 0円（無料の範囲） |
| **合計** | **約 525円** |

- いちばん大きいのは RDS のストレージ。見せる回数が減ったら、最後のスナップショットを残して RDS を消すと、月 約410円減らせる（6.1）。消しているあいだは、EC2 のディスクとスナップショットだけで、月 約120円になる

### 10.2 動かしている間にかかる分（1時間）

| もの | 目安 |
|---|---|
| EC2 `t4g.micro`（0.0106ドル） | 約 1.6円 |
| RDS `db.t4g.micro`（0.025ドル） | 約 3.8円 |
| パブリック IPv4（0.005ドル） | 約 0.8円 |
| **合計** | **約 6円** |

### 10.3 月の合計

| 動かす時間（月） | 例 | 目安（月） |
|---|---|---|
| 0時間 | 止めたまま | 約 525円 |
| 50時間 | 週に3回、3〜4時間ずつ | 約 825円 |
| 100時間 | 公開の準備や提出の前後でよく使う月 | 約 1,125円 |
| 300時間 | 毎日10時間 | 約 2,325円 |

- 1ドル 150円で計算した目安。料金は、AWS の料金表（Price List API）でシドニーの料金を確かめた（2026-12-06）
- 表の額には消費税（10%）が入っていない。また、円安になると上がる。予算は、表の額より1〜2割多めに見ておく
- 表は、いちばん安い構成で計算している。`t4g.micro` でメモリが足りず `t4g.small` に上げると、EC2 の1時間あたりの料金は倍になる
- 止め忘れても毎晩 2時に止まるので、1回の止め忘れで増えるのは最大でも1日分（約 150円）
- 前のアプリ（tasukumanezimennto）の環境も同じアカウントにある。そちらを動かした分も、同じ請求と予算に入る

### 10.4 クレジット
2026-12-06 に確かめたアカウントの状態は次のとおり。

| 項目 | 状態 |
|---|---|
| プラン | 有料プラン（Paid） |
| 残っているクレジット | 約 120ドル（約 18,000円） |
| アカウントを作った日 | 2026-11-29 |

- クレジットが残っている間は、10.3 の料金はクレジットから払われ、実際の支払いはほぼない。月 1,000〜2,500円ほどの使い方なら、クレジットだけで1年近くまかなえる見込み
- クレジットには期限がある（アカウントを作ってから12か月、2027年11月ごろが目安）。正確な期限は、AWS の請求の画面の「クレジット」で確かめる
- AWS の決まった操作をすると、クレジットが増える（1つ 20ドル）。このアプリで行う「RDS のデータベースを作る」もその1つ
- 環境を作る前（開発中）は 0円
- 提出が終わってしばらく使わないときは、RDS の最後のスナップショットを残して、環境を消すことも考える

