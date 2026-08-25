# dbt-olist — ECデータ分析基盤

Snowflake × dbt によるELTパイプラインの構築プロジェクト（個人開発）。
公開データセット「OLIST」（ブラジルEC・9テーブル・約145万件）を題材に、
**データ取り込みからBI利用までを一気通貫で実装**する。

---

## 1. 全体構成

```
Kaggle CSV 9ファイル
      │  PUT（ローカル → ステージへ転送）
      ▼
  ステージ  OLIST.RAW.OLIST_STAGE
      │  COPY INTO
      ▼
  生データ  OLIST.RAW.*  （9テーブル／約145万件）
      │
      │  dbt
      ▼
  OLIST.DBT_YK
      ├─ staging       (7) 型変換・リネームのみ
      ├─ intermediate  (2) 結合・粒度合わせ
      └─ marts         (6) dim / fct / BI向け集計
      │
      ▼
  Tableau / QuickSight

  ────────────────────────────────────────
  別系統（dbt snapshot）
  OLIST.RAW.ORDERS → OLIST.DBT_YK_snapshots.SNAP_ORDERS
      ステータスの変化を有効期間付きで積む（SCD Type 2）

  ────────────────────────────────────────
  Pull Request 作成
      └─ GitHub Actions（dbt_ci.yml）
           前回のmanifestと比較して state:modified+ で差分ビルド
           → CI専用スキーマ DBT_CI へ

  main にマージ
      └─ GitHub Actions（dbt_prod.yml）
           本番ビルド → 本番スキーマ MARTS へ
           manifest.json を artifact として保存（次回PRの比較対象）
```

### 環境（同じコードで出力先だけを切り替える）

| target | スキーマ | 用途 | 実行者 |
|---|---|---|---|
| `dev` | `OLIST.DBT_YK` | 自分の開発用 | ローカル |
| `ci` | `OLIST.DBT_CI` | PR時の検証用 | GitHub Actions |
| `prod` | `OLIST.MARTS` | 本番 | GitHub Actions（mainマージ時） |

### 使用技術

| 分類 | 技術 |
|---|---|
| DWH | Snowflake |
| データ変換 | dbt-core 1.12 / dbt-snowflake |
| 言語 | SQL、Jinja、YAML |
| バージョン管理 | Git / GitHub |
| CI / CD | GitHub Actions |
| IaC | Terraform（snowflakedb/snowflake provider） |
| 開発環境 | VS Code、Snowflake CLI、Snowsight、Python 3.11（venv） |
| 認証 | キーペア認証（RSA）、GitHub Secrets |

---

## 2. ディレクトリ構成

```
dbt_olist/                         ← Gitリポジトリのルート（git はここで実行）
├── .gitignore
├── README.md
├── .github/
│   └── workflows/
│       ├── dbt_ci.yml             CI：PR時に差分ビルド（state:modified+）
│       └── dbt_prod.yml           CD：mainマージ時に本番ビルド＋manifest保存
├── ci/
│   └── profiles.yml               CI/CD用の接続設定（値は環境変数から読む）
├── data/                          KaggleのCSV（.gitignore対象）
├── snowflake/                     環境構築SQL（snow sql -f で実行）
│   ├── 00_setup_OLIST.sql         ウェアハウス・DB・スキーマ・ロール・権限
│   ├── 01_file_format.sql         ファイルフォーマット・ステージ
│   ├── 02_create_tables.sql       RAWテーブル 9本
│   ├── 03_copy_into.sql           COPY INTO 9本
│   ├── 04_check.sql               件数確認
│   ├── 06_masking.sql             マスキングポリシー・ANALYST_ROLE
│   └── scratch.sql                試し書き（.gitignore対象）
├── terraform/                     IaC（Snowflakeオブジェクトの宣言的管理）
│   ├── main.tf                    provider設定 + リソース定義
│   ├── variables.tf               変数の宣言（型・説明のみ）
│   ├── terraform.tfvars           実際の値（.gitignore対象）
│   ├── terraform.tfvars.example   値の雛形（コミットする）
│   ├── .terraform.lock.hcl        providerバージョンの固定（コミットする）
│   └── terraform.tfstate          実環境の状態記録（.gitignore対象・秘密情報を含む）
└── olist_analytics/               ← dbtプロジェクトのルート（dbt はここで実行）
    ├── dbt_project.yml
    ├── packages.yml
    ├── models/                    dbt run の対象（.sql = すべてモデル）
    │   ├── staging/
    │   ├── intermediate/
    │   └── marts/
    ├── snapshots/                 dbt snapshot の対象
    │   └── snap_orders.sql
    └── macros/                    関数定義（単体では実行されない）
        ├── delivery_bucket.sql
        └── test_positive_value.sql

~/.dbt/profiles.yml                ローカル開発用の接続設定（リポジトリ外）
~/.snowflake/connections.toml      Snowflake CLI の接続設定（リポジトリ外）
~/.snowflake/rsa_key.p8            秘密鍵（リポジトリ外・chmod 600）
```

> **認証情報はリポジトリの外**に置く。`profiles.yml`・`connections.toml`・秘密鍵は
> すべてホームディレクトリ配下で、Gitには一切含めない。

### コマンドを実行する場所

| コマンド | ディレクトリ |
|---|---|
| `git` | `dbt_olist/` |
| `dbt` | `dbt_olist/olist_analytics/` |
| `snow` | どこでも（パス指定が正しければ） |

```bash
# .zshrc に登録しておくと事故が減る
alias cdd="cd ~/dbt_olist/olist_analytics"   # dbt 用
alias cdg="cd ~/dbt_olist"                   # git 用
```

### ファイルの置き場所（dbtはディレクトリで役割を決める）

| ファイルの性質 | 置き場所 |
|---|---|
| `ref()` / `source()` を使う SELECT 1文 | `olist_analytics/models/` |
| snapshot 定義（`{% snapshot %}`） | `olist_analytics/snapshots/` |
| macro・カスタムテスト（`{% macro %}` / `{% test %}`） | `olist_analytics/macros/` |
| 環境構築SQL（再現に必要） | `snowflake/0X_*.sql` |
| 使い捨ての確認クエリ | Snowsightのワークシート、または `snowflake/scratch.sql` |

> **判断基準は「環境を作り直すときに必要か」。**
> 加えて、**`;` が2個以上あるファイルは `models/` に置けない**（dbtが `create view ... as ( )` で包むため）。
>
> ファイルを作るコマンド（`cat >` など）は**絶対パス**で書く。相対パスだと現在地に依存し、
> ディレクトリが無ければ自動生成されるため、**エラーを出さずに間違った場所へ保存される**。

---

## 3. セットアップ（ゼロから再現する手順）

### 3-1. Snowflake環境

```bash
snow sql -c olist -f snowflake/00_setup_OLIST.sql
snow sql -c olist -f snowflake/01_file_format.sql
snow sql -c olist -f snowflake/02_create_tables.sql
```

### 3-2. データ投入

Kaggleから OLIST の9ファイルを `data/` に配置してから、

```bash
snow sql -c olist -q "PUT 'file:///Users/<user>/dbt_olist/data/*.csv' \
  @OLIST.RAW.OLIST_STAGE AUTO_COMPRESS=TRUE OVERWRITE=TRUE"

snow sql -c olist -q "LIST @OLIST.RAW.OLIST_STAGE;"
snow sql -c olist -f snowflake/03_copy_into.sql
snow sql -c olist -f snowflake/04_check.sql
```

### 3-3. 認証（キーペア）

MFA必須環境ではパスワード認証がプログラムから使えないため、キーペア認証を用いる。

```bash
openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM \
  -out ~/.snowflake/rsa_key.p8 -nocrypt
openssl rsa -in ~/.snowflake/rsa_key.p8 -pubout -out ~/.snowflake/rsa_key.pub
chmod 600 ~/.snowflake/rsa_key.p8
```

公開鍵をSnowflakeに登録（`-----BEGIN/END-----` の行を除いた本体を貼る）。

```sql
ALTER USER <YOUR_USER> SET RSA_PUBLIC_KEY = 'MIIBIjANBgkqh...';
DESC USER <YOUR_USER>;   -- RSA_PUBLIC_KEY_FP が入っていれば成功
```

### 3-4. dbt

```bash
python3.11 -m venv .venv-dbt
source .venv-dbt/bin/activate
pip install --upgrade pip
pip install "dbt-snowflake<2.0"

cd olist_analytics
dbt deps
dbt debug        # All checks passed! を確認
dbt build
```

`~/.dbt/profiles.yml`

```yaml
olist_analytics:
  target: dev
  outputs:
    dev:
      type: snowflake
      account: <ORG>-<ACCOUNT>
      user: <YOUR_USER>
      private_key_path: /Users/<user>/.snowflake/rsa_key.p8
      role: DBT_ROLE
      warehouse: DBT_WH
      database: OLIST
      schema: DBT_YK
      threads: 4
```

---

## 4. モデル一覧

### staging（7本・view）

生データを扱いやすい形に整えるだけの層。**1ソーステーブル＝1モデル。**

| モデル | 内容 |
|---|---|
| `stg_orders` | 注文ヘッダ。列名を `_at` 系に統一、`purchase_date` を派生 |
| `stg_order_items` | 注文明細。`order_id` + `order_item_id` からサロゲートキーを生成 |
| `stg_customers` | 顧客。`customer_id` は注文ごと、`customer_unique_id` が個人 |
| `stg_products` | 商品。カテゴリ名を英語に変換（マスタ無しは `unknown`） |
| `stg_sellers` | 出品者 |
| `stg_order_payments` | 支払。1注文に複数行あり得る |
| `stg_order_reviews` | レビュー。`review_id` に重複があるため `unique` は付けない |

**やること**：リネーム、型変換、単純なクレンジング、基本的な派生列
**やらないこと**：結合、集計、ビジネスロジック、行の除外

### intermediate（2本・view）

複数のmartsが共通で使う加工と、粒度合わせを置く層。

| モデル | 内容 |
|---|---|
| `int_order_items_enriched` | 明細に商品カテゴリ・出品者の州・注文属性・配送指標を付与 |
| `int_order_payments_agg` | 支払を注文単位に集約。**fan-out防止が唯一の存在理由** |

### marts（6本・table）

BIが直接参照する層。

| モデル | 粒度 | 内容 |
|---|---|---|
| `dim_customers` | 1顧客 | 属性＋注文実績。`is_repeat_customer` の定義をここに固定 |
| `dim_products` | 1商品 | カテゴリ、重量、体積 |
| `fct_orders` | 1注文 | 金額・支払・評価・配送日数（99,441行） |
| `fct_order_items` | 1明細 | **incremental**で差分マージ（112,650行） |
| `mart_daily_sales` | 日付×カテゴリ×州 | Tableau接続用の日次集計 |
| `mart_seller_performance` | 1出品者 | 実績＋`delivery_rating`（good / warning / poor） |

### snapshot（1本）

ソース側で上書きされてしまう状態の履歴を残す層。**モデルではないので `dbt snapshot` で実行する。**

| snapshot | 内容 |
|---|---|
| `snap_orders` | 注文ステータスの履歴。`check` 戦略で `order_status` の変化を追跡（SCD Type 2） |

出力先は `OLIST.DBT_YK_snapshots.SNAP_ORDERS`。
`schema='snapshots'` と書いても、実際は **接続先スキーマ + `_` + カスタムスキーマ名** になる。

| 自動付与される列 | 意味 |
|---|---|
| `dbt_scd_id` | 履歴行を一意にするハッシュ。snapshotテーブルの実質的な主キー |
| `dbt_updated_at` | dbtがこの行を書いた時刻 |
| `dbt_valid_from` | この状態が有効になった時刻 |
| `dbt_valid_to` | この状態が終わった時刻。**NULL = 現在有効** |

```sql
-- 現在の姿だけ
WHERE dbt_valid_to IS NULL

-- 過去のある時点を復元（タイムトラベルクエリ）
WHERE dbt_valid_from <= '2026-08-20'
  AND (dbt_valid_to > '2026-08-20' OR dbt_valid_to IS NULL)
```

**限界：** 実行間隔より細かい変化は取れない。1日1回の実行なら、その日のうちの複数回の変化は
最後の状態しか残らない。それ以上を求めるならCDCが必要。

### macro（2本）

| macro | 用途 |
|---|---|
| `delivery_bucket(days_column)` | 配送日数を5区分の `case` 式に展開。複数モデルで定義を共有する |
| `positive_value`（カスタム汎用テスト） | 「値が0以下の行」を返す。0行なら合格 |

`{% macro %}` は SQL を返す関数、`{% test %}` はそれをテストとして登録したもの。
`ref()` / `source()` / `dbt_utils.*` もすべて macro であり、自作も同じ仕組みで動く。

---

## 5. よく使うコマンド

### dbt

```bash
dbt debug                          # 接続確認
dbt deps                           # パッケージ取得
dbt parse                          # 構文チェックのみ（Snowflakeに投げない）
dbt compile --select <model>       # SQLを組み立てるだけ

dbt run   --select staging         # モデル作成
dbt test  --select staging         # テストのみ
dbt build --select staging         # run + test をモデル単位で交互に

dbt ls --resource-type model       # 認識されているモデル一覧
dbt ls --resource-type test        # テスト一覧

dbt run --select stg_orders+       # このモデルと下流すべて
dbt run --select +fct_orders       # このモデルと上流すべて
dbt run --select marts             # フォルダ単位
dbt run --select fct_x --full-refresh              # incrementalの作り直し
dbt build --select state:modified+ --state ./prev  # 差分だけ

dbt snapshot                          # snapshotのみ実行（run/buildとは別コマンド）
dbt ls --resource-type snapshot       # 認識されているsnapshot一覧

dbt test --select fct_x --store-failures   # 失敗行をテーブルに保存して中身を見る

dbt docs generate && dbt docs serve   # lineageをブラウザで確認
dbt docs generate --static            # target/static_index.html（単体で完結・共有用）
```

### Snowflake CLI

```bash
snow connection test -c olist
snow sql -c olist -q "SELECT COUNT(*) FROM OLIST.RAW.ORDERS;"
snow sql -c olist -f snowflake/03_copy_into.sql
snow sql -c olist -q "LIST @OLIST.RAW.OLIST_STAGE;"
snow sql -c olist -q "DESC VIEW OLIST.DBT_YK.STG_ORDERS;"
```

### Git / GitHub

```bash
git switch main && git pull
git switch -c feature/xxx
git add . && git commit -m "feat: xxx"
git push -u origin feature/xxx
gh pr create --title "..." --body "..."
gh pr diff                         # 差分を読む
gh pr merge --squash --delete-branch

gh run list --limit 5              # 実行の一覧と状態
gh run list --workflow=dbt_prod.yml --limit 3
gh run watch                       # CIの進捗
gh run view --log-failed           # 失敗したステップのログ
gh secret list                     # 登録済みSecretsの確認

git commit --allow-empty -m "chore: trigger workflow"   # ワークフローを起動だけしたいとき

git status -s -uall <dir>          # 未追跡ファイルを1つずつ表示（?? dir/ の折りたたみを解除）
git check-ignore -v <file>         # そのファイルが無視されるか、どのルールでかを判定
```

### Terraform

```bash
terraform init                     # providerを取得（dbt deps 相当）
terraform fmt                      # 自動整形。CIで -check して未整形を弾くのが標準
terraform validate                 # 構文・型チェック（Snowflakeに接続しない）
terraform console                  # 変数や関数の評価を試す。設定の切り分けに有効

terraform plan                     # 差分を計算して表示するだけ（実物を見に行く）
terraform apply                    # 差分を適用（yes とフルスペル入力）
terraform destroy                  # 管理下のリソースを削除

TF_LOG=DEBUG terraform plan        # 内部動作を全出力（接続パラメータの確認に）
```

`plan` の記号：

| 記号 | 意味 | 危険度 |
|---|---|---|
| `+` | 新規作成 | 低 |
| `~` | その場で変更（in-place） | 中 |
| `-` | 削除 | 高 |
| `-/+` | **削除してから再作成**（replace）。中のデータが消える | **最高** |

> **`plan` の最終行（`Plan: N to add, N to change, N to destroy.`）を読まずに `apply` しない。**
> PRで Files changed を読んでからマージするのと同じ習慣。

### push前の検算（推奨）

```bash
# YAMLの構文チェック
python3 -c "import yaml; yaml.safe_load(open('.github/workflows/dbt_ci.yml')); print('YAML OK')"

# 重要な記述が入っているか
grep -n "setup-python\|base64 -d\|dbt deps\|target prod" .github/workflows/dbt_prod.yml

# profiles.yml のターゲット一覧
python3 -c "import yaml; d=yaml.safe_load(open('ci/profiles.yml')); print(list(d['olist_analytics']['outputs'].keys()))"

# GitHub上の実物を確認（CIが実際に読むファイル）
gh api repos/<user>/dbt-olist/contents/.github/workflows/dbt_prod.yml \
  --jq '.content' | base64 -d | grep -n "setup-python"
```

---

## 6. 用語集

### Snowflake

| 用語 | 意味 |
|---|---|
| **ウェアハウス** | 計算資源（CPU）。クエリを実行する力。データは持たない |
| **データベース / スキーマ** | データの入れ物。テーブルは `DATABASE.SCHEMA.TABLE` の3階層で指定する |
| **ロール** | 権限の束。「誰が何をできるか」。用途別に分けるのが原則 |
| **AUTO_SUSPEND** | 一定時間アイドルでウェアハウスを自動停止する設定。課金は稼働秒数なので必須 |
| **ステージ** | ファイルの荷降ろし場。内部ステージ＝PUTでアップロード／外部ステージ＝S3等を参照 |
| **ファイルフォーマット** | CSVの読み方（区切り文字、ヘッダ、クォート等）を名前付きで保存したもの |
| **PUT** | ローカルのファイルをステージへ転送するコマンド。ブラウザからは実行できない |
| **COPY INTO** | ステージのファイルをテーブルへ読み込むコマンド。**冪等**（同じファイルは二重に読まない） |
| **ロードメタデータ** | どのファイルをどのテーブルに読んだかの記録（64日保持）。`FORCE = TRUE` で無視できる |
| **COPY_HISTORY()** | ロード履歴を調べる関数。「入っていない」の原因究明に使う |
| **VALIDATE()** | 直前のCOPYで弾かれた行を調べる関数 |
| **ON_ERROR** | ロード時のエラー方針。`ABORT_STATEMENT`（中止）／`CONTINUE`（続行）／`SKIP_FILE` |
| **クエリ結果キャッシュ** | 同じクエリの結果を24時間再利用する仕組み。`Scanned 0%` がその印 |
| **FUTURE 権限** | 「これから作られるオブジェクト」に自動で権限を付与する仕組み |
| **キーペア認証** | 秘密鍵で認証する方式。MFA環境でプログラムから接続する標準手段 |
| **マスキングポリシー** | ロールに応じて列の値を隠す仕組み。**評価はクエリ実行時** |
| **CTAS焼き込み** | マスクされたロールで `CREATE TABLE AS SELECT` すると `***MASKED***` が実体化する現象 |
| **POLICY_REFERENCES()** | ポリシーがどのテーブル・列に適用されているかを調べる関数 |
| **Snowpipe** | ファイル到着をトリガーに自動でCOPY INTOを実行するサーバーレスの取り込み |
| **Openflow** | Apache NiFiベースのマネージドなデータ統合サービス（DBのCDC、SaaS連携など） |
| **Snowsight** | Snowflakeの公式Web画面。**バージョン管理はできない**ので、残すSQLはファイルに置く |
| **Query History** | `Monitoring` 配下。dbtやCIが発行したSQLも含め、全実行履歴が追える。デバッグの主戦場 |
| **Query Profile** | 実行計画を図で見る画面。どのJOIN・スキャンが重いかが分かる |
| **Run All** | ワークシートの全文を実行。▶ は**カーソル位置の1文だけ**なので、複数文はこちら |

### dbt

| 用語 | 意味 |
|---|---|
| **model** | `models/` 配下の `.sql` ファイル1本＝テーブル/ビュー1本。SELECT文だけ書く |
| **source()** | 生データ（RAWテーブル）への参照。`_sources.yml` の `name` を第1引数に渡す |
| **ref()** | dbtが作った他モデルへの参照。**これで依存グラフ（DAG）が自動生成される** |
| **DAG** | 依存関係のグラフ。実行順はここから自動で決まる。人間が順番を書かない |
| **materialization** | 出力形式。`view` / `table` / `incremental` / `ephemeral` |
| **incremental** | 全件作り直さず差分だけマージする方式。大きい追記型テーブル向け |
| **is_incremental()** | 「今回は差分実行か」を判定する関数。初回は `false`（全件）、2回目以降は `true` |
| **unique_key** | incrementalの突合キー。指定するとMERGE文が生成される |
| **ルックバック期間** | 遅れて届いたデータを拾うため、直近N日を重複して読み直す設計 |
| **--full-refresh** | incrementalを強制的に作り直す。ロジック変更時や削除の反映に必要 |
| **ephemeral** | 実体を作らず、下流モデルにCTEとして展開されるマテリアライゼーション |
| **CTE** | `WITH 名前 AS ( ... )`。SQL内の一時的な名前付き結果。dbtでは import → logic → final の3段が慣習 |
| **generic test** | `unique` / `not_null` / `relationships` / `accepted_values` の4種。YAMLに書くだけ |
| **relationships** | 参照整合性のテスト。「子にあって親に無い値」を検出する |
| **singular test** | `tests/` に自分でSQLを書くテスト。異常行を返すSELECTを書き、0行なら合格 |
| **snapshot** | ソースが上書きされて消える状態の履歴を残す仕組み（SCD Type 2）。`dbt snapshot` で実行 |
| **SCD Type 2** | 変化した行に有効期間（`valid_from` / `valid_to`）を付けて履歴を積む古典的な設計 |
| **check 戦略** | 指定列の値そのものを前回と比較して変化を検出。更新日時列が無い／信用できないとき |
| **timestamp 戦略** | `updated_at` の進みで変化を検出。1列比較なので check より速い |
| **macro** | Jinjaで書く再利用可能な関数。SQLの**文字列**を生成する（データは見ない） |
| **カスタム汎用テスト** | `{% test %}` で自作するテスト。`unique` などの標準4種も実装は同じ |
| **テストの原則** | **失敗する行を返すSELECTを書く。** 0行=PASS、1行以上=FAIL |
| **ERROR と FAIL** | ERROR＝テストが実行できなかった（SQLが壊れている）／FAIL＝実行できて違反行があった |
| **manifest.json** | プロジェクト状態のスナップショット。**差分ビルドの土台** |
| **catalog.json** | 実テーブルの列・型・行数。`dbt docs generate` がSnowflakeに問い合わせて作る |
| **dbt docs** | DAG図とデータカタログを自動生成する機能。`description:` を書くほど価値が上がる |
| **state:modified+** | 前回のmanifestと比較し、変更されたモデルとその下流だけを実行する指定 |
| **dbt build** | run + test をモデル単位で交互に実行。失敗したら下流は SKIP |
| **threads** | 同時実行数。依存関係のないモデルは並列で走る |
| **target** | どの接続先を使うか（dev / ci / prod）。同じコードで出力先を切り替える |
| **profiles.yml** | 接続情報。`dbt_project.yml` の `profile:` と名前を一致させる |
| **dbt_utils** | 公式パッケージ。`generate_surrogate_key` など便利なマクロ・テストが入っている |

### データモデリング

| 用語 | 意味 |
|---|---|
| **粒度** | 「1行が何を表すか」。**最も重要な概念。** 決めてから作る |
| **fan-out** | 1対多の結合で行が増殖すること。集計すると金額が二重計上される |
| **サロゲートキー** | 複数列をハッシュ化して作る代理キー。単独の主キーが無いテーブルに使う |
| **ディメンション（dim）** | 「誰が」「何を」を説明する属性テーブル。1顧客1行、1商品1行 |
| **ファクト（fct）** | 「いくら」「何件」の測定値テーブル。行数が多い |
| **スタースキーマ** | 中心のファクトを、周囲のディメンションが囲む設計 |
| **ELT** | Extract → Load → Transform。**生データをそのまま入れてからDWH内で変換する**方式 |
| **冪等性** | 何度実行しても同じ結果になる性質。再実行で壊れないこと |
| **構成ドリフト** | コードと実環境がズレること。手作業で変更すると起きる |

### Git / CI

| 用語 | 意味 |
|---|---|
| **ブランチ** | 作業を分岐させる仕組み。`main` で直接作業しないのが原則 |
| **Pull Request（PR）** | 「この変更を取り込んでいいか」の依頼。**レビューの場**でもある |
| **squash merge** | PRの複数コミットを1つにまとめてマージする方式 |
| **GitHub Actions** | GitHubのサーバー上でジョブを自動実行する仕組み |
| **CI** | PR時に自動でビルドとテストを走らせ、壊れたコードのマージを防ぐ |
| **GitHub Secrets** | 認証情報を暗号化して保存し、ログにも出さずにジョブへ渡す仕組み |
| **ブランチ保護** | CIが通っていないPRのマージをブロックする設定 |

### Terraform / IaC

| 用語 | 意味 |
|---|---|
| **IaC** | Infrastructure as Code。インフラの構成をコードで管理する考え方 |
| **宣言的** | 「手順」ではなく「**あるべき状態**」を書く。差分の埋め方はツールが決める |
| **手続き的** | `CREATE` → `ALTER` と手順を積む書き方。ファイルに履歴が溜まり最終形が読めなくなる |
| **provider** | 操作対象システムへのアダプタ。Snowflakeなら `snowflakedb/snowflake`（公式） |
| **resource** | 管理対象1個。`resource "種別" "内部ラベル"` の2つ目は**Terraform内でだけ使う名前** |
| **state（`terraform.tfstate`）** | 前回applyした実際の状態の記録。**dbtの `manifest.json` に相当** |
| **plan** | コード／state／**Snowflakeの実物**の3つを比較して差分を出す。何も変更しない |
| **apply** | 差分を適用する |
| **destroy** | **stateに記録があるものだけ**を削除する。管理外のオブジェクトは無傷 |
| **構成ドリフト** | コードと実環境のズレ。手作業の変更が原因。`plan` で検出できるのがIaCの最大の価値 |
| **import** | 既存オブジェクトをTerraformの管理下に取り込む操作。失敗すると本番を消す計画が出るので慎重に |
| **`.terraform.lock.hcl`** | providerバージョンの固定ファイル。**コミットする**（`packages.yml` と同じ役割） |
| **`*.auto.tfvars`** | ファイル名に関係なく**自動で読み込まれる**変数ファイル。意図しない上書きの原因になる |

---

## 7. 進捗

| # | 内容 | 状態 |
|---|---|---|
| 1 | Snowflake基盤（ウェアハウス・DB・スキーマ・ロール・権限） | ✅ 完了 |
| 2 | データ取り込み（フォーマット・ステージ・PUT・COPY INTO） | ✅ 完了 |
| 3 | キーペア認証、開発環境の整備 | ✅ 完了 |
| 4 | staging層（7モデル） | ✅ 完了 |
| 5 | intermediate層（2モデル） | ✅ 完了 |
| 6 | marts層（6モデル・うち1本はincremental） | ✅ 完了 |
| 7 | Git / GitHub / PR運用 | ✅ 完了 |
| 8 | CI（GitHub Actions）— PR時に `dbt build` を自動実行 | ✅ 完了 |
| 9 | ブランチ保護（CIが落ちたらマージ不可） | ✅ 完了 |
| 10 | 本番環境（`MARTS`）とCDワークフロー | ✅ 完了 |
| 11 | 差分ビルド（`state:modified+`） | ✅ 完了 |
| 13 | マスキングポリシー | ✅ 完了 |
| 12 | snapshot / macro / dbt docs | ✅ 完了 |
| 14 | Terraform（`plan` / `apply`） | ✅ 完了（最小構成） |

### 完了済みの内訳

**CI / CD（#8〜#11）**

- GitHub Secrets に接続情報を登録（アカウント・ユーザー・秘密鍵をBase64で）
- CI専用スキーマ `DBT_CI`、本番スキーマ `MARTS` を作成し、開発環境と分離
- 環境変数から値を読む `ci/profiles.yml` を作成（**認証情報はコミットしない**）
- PR作成時に `dbt deps → dbt build` を自動実行するワークフローを構築
- mainマージ時に本番ビルドを実行し、`manifest.json` を artifact として保存
- 次回PRではその manifest を `gh run download` で取得し、`state:modified+` で**差分だけビルド**
- mainブランチに保護ルールを設定し、CIが通っていないPRはマージ不可に

**マスキングポリシー（#13）**

- `OLIST.RAW.mask_string` を作成し、`CUSTOMERS.customer_city` に適用
- 読み取り専用の `ANALYST_ROLE` を作成し、マスクされることを実際に確認
- **`DBT_ROLE` をpass-through側に残す**ことで、CTASによる `***MASKED***` の焼き込みを回避
- `DIM_CUSTOMERS` にマスク値が混入していないことを検証

**snapshot / macro / dbt docs（#12）**

- `snap_orders` を `check` 戦略で構築。ソースを実際に更新して2回実行し、
  `dbt_valid_from` / `dbt_valid_to` で有効期間が切られることを確認（SCD Type 2）
- `delivery_bucket` macro で `case` 式を共通化。`target/compiled` で展開結果を確認
- カスタム汎用テスト `positive_value` を実装。**ERROR（列が無い）と FAIL（違反行あり）の
  両方を意図的に発生させ**、テストが機能していることを検証
- incrementalモデルへの列追加では `--full-refresh` が必要なことを実地で確認
- `dbt docs generate --static` でDAG図とデータカタログを生成

**Terraform（#14・最小構成）**

- `snowflakedb/snowflake`（公式provider）でウェアハウスを宣言的に管理
- キーペア認証（`authenticator = "SNOWFLAKE_JWT"`）でTerraformから接続
- `init` → `plan` → `apply` のサイクルを実施。サイズ変更の差分（`~ XSMALL -> SMALL`）を確認
- **Snowsightから手で変更した設定を `plan` が検出して復元できることを確認**（構成ドリフト検出）
- `destroy` で片付け。**管理対象外の `DBT_WH` は無傷**であることも確認
- state・tfvars を `.gitignore` で除外し、`git check-ignore` で検算

> **方針：既存オブジェクト（`DBT_WH` / `OLIST` / `DBT_ROLE`）は管理下に入れていない。**
> 取り込むには `terraform import` が必要で、失敗すると本番を削除する計画が出るため。
> 学習段階では**新規の使い捨てリソースだけ**を管理するのが安全。

### 今後の発展

| 項目 | 内容 |
|---|---|
| Terraform本格移行 | `00_setup_OLIST.sql` の内容（DB・スキーマ・ロール・権限）をコード化。`import` の習得が前提 |
| リモートstate | state をS3等に置き、チームで共有・ロックする。ローカルstateは1人開発限定 |
| Terraform専用ロール | 現状 `ACCOUNTADMIN` を使用。実務では最小権限の専用ロールを作る |
| `plan` のCI自動実行 | PR時に `terraform plan` を回し、差分をコメントする |
| dbt側の未着手 | seed、exposures、`data_tests:` への一括移行 |

### 既知の穴

**`snowflake/*.sql` の変更はCIで一切検証されていない。**
`06_masking.sql` のPRでも、slim CIは「差分なし」と判定して何もビルドしなかった。
Snowflakeのオブジェクト定義をCIで検証するには、Terraform か schemachange のような
別の仕組みが必要になる。#14 はその入口。

---

## 8. 開発の作法（このプロジェクトのルール）

### モデルを作ったら必ず確認する（5観点）

| 観点 | 方法 |
|---|---|
| **粒度** | 件数が想定どおりか（fan-outしていないか） |
| **列** | `DESC VIEW`。意図した列が出ているか、値が入っているか |
| **値の妥当性** | NULL率、最小・最大、マイナス値の有無 |
| **合計の一致** | 集約モデルなら、集約前後で合計が一致するか |
| **意味が通るか** | 最後は人間の目で見て納得できるか |

> **件数だけ見て安心しない。** 「結合はしているが必要な列を取得していない」誤りは、
> SQLも正しく件数も合い、エラーも出ない。テストが「その列が無い」ことで検出した。

### JOINを書くときの手順

1. 粒度を宣言する（1行＝何か）
2. 出発点の件数を測る
3. JOINを1つずつ足して、都度件数を確認する
4. 増えたら fan-out を疑い、集約モデルを挟む
5. 粒度をテストで固定する（キーに `unique`）

### デバッグの型

1. **一番上のエラーだけを見る**（下は最初の1つに引きずられた結果）
2. **エラーメッセージを最後まで読む**（解決方法が本文に書かれていることが多い）
3. **SQLエラーなら `target/compiled/…` を見る**（行番号はこのファイルを指す）
4. **「列が無い」なら上流に遡る**（エラーの場所と原因の場所は違う）
5. **まず「今どこにいるか」を疑う**（venvは有効か、実行ディレクトリは正しいか）

### やってはいけないこと

- `models/` 配下に試し書きの `.sql` を置く（すべてモデルとして扱われる）
- 認証情報をリポジトリに含める（一度コミットすると履歴に残る）
- エラーが提案する回避オプションに飛びつく（`error_on_column_count_mismatch=false` など）
- staging層を `select *` で素通しする（命名統一とソース変更の吸収ができなくなる）
- `main` ブランチで直接作業する
- **テストを書いて「通った」で終わらせる**（わざと落として、機能していることを確認する）
- ファイル作成コマンドを相対パスで打つ（現在地に依存し、間違った場所へ静かに保存される）

### テストは「わざと落として」検証する

`positive_value` を存在しない列に付けたら `ERROR`、0以下の値を含む列に付けたら `FAIL`。
**両方を実際に見て初めて、そのテストが機能していると言える。**

条件を逆に書いたテスト（`where col > 0`）は、データ次第で偶然PASSしてしまう。
「テストがある」という安心感だけ得て何も検証していない状態が、最も危険。

---

## 9. トラブルシューティング

| 症状 | 原因と対処 |
|---|---|
| `command not found: dbt` | venvが無効。`which dbt` と `pwd` を確認 |
| `No dbt_project.yml found` | 実行ディレクトリが違う。`olist_analytics/` へ |
| `Could not find profile` | `profiles.yml` の先頭キーと `dbt_project.yml` の `profile:` が不一致 |
| `does not have a target named 'default'` | `target: dev` の行が無い／インデントが違う |
| `mapping values are not allowed` | YAMLの `- `（ハイフン＋**スペース**）が抜けている |
| `depends on a source ... not found` | `source()` の第1引数は `_sources.yml` の `name`。DB名ではない |
| `two models with the name` | モデル名はプロジェクト全体で一意。同名ファイルを探す |
| `invalid identifier 'X.COLUMN'` | 上流に遡って `DESC VIEW` で実際の列を確認 |
| `syntax error ... unexpected` | `target/compiled/` の該当行を見る。末尾カンマ・CTE名の不一致が多い |
| `duplicate column name` | SELECT句に同じ列名（またはエイリアス）が2回 |
| 特定テーブルだけ0件 | `COPY_HISTORY()` で履歴を確認。ロード済み判定なら `FORCE = TRUE` |
| `MFA authentication is required` | キーペア認証を使う |
| `Unable to load PEM file` | 鍵の改行が壊れている。Base64経由で渡す |
| CIが7秒で落ちる | ワークフローの構文か `uses:` のアクション名の誤り（例 `setup/python`） |
| `does not have a target named 'prod'` | `ci/profiles.yml` に該当ターゲットが無い |
| `chmod: cannot access ...` | 直前の行でファイルが作られていない（`\| base64 -d > ファイル` の欠落） |
| CIが起動しない | pushされていない。`git status` → `git log` → `gh run list` の順に確認 |
| Secretが空 | CIログで `***` はマスク、空欄は未登録。`gh secret list` で確認 |
| コミットメッセージが文字化け | ロケール未設定。`echo $LANG` を確認。当面は英数字で書く |
| `Nothing to do`（snapshot が0個） | ファイルが `olist_analytics/snapshots/` に無い。`find ~/dbt_olist -name "*.sql"` で捜索 |
| 作ったはずのファイルが見つからない | `cat >` を別ディレクトリで実行した。**ディレクトリは自動生成されるのでエラーが出ない** |
| snapshotのテーブルが見つからない | 出力先は `DBT_YK_snapshots`（`DBT_YK.snapshots` ではない）。`SHOW SCHEMAS` で確認 |
| テストが `ERROR`（`invalid identifier`） | 対象列が存在しない。YAMLの列名を実物と照合。**これはテストが機能している証拠** |
| incrementalに列を足したのに値がNULL | 差分条件により既存行が再計算されていない。`--full-refresh` が必要 |
| ワークシートの2文目以降が実行されない | ▶ はカーソル位置の1文だけ。**Run All** を使う |
| `Invalid quoted type constraints` | `type = "string"` → `type = string`。型キーワードはクォート不要 |
| Terraform で `HTTP: 404` | **エラーURLに実際に使われた値が出る**。`https://ORG-ACCOUNT...` を読む |
| 変数は正しいのに接続先が違う | 変数の**中身**ではなく**使われ方**。`main.tf` で同じ変数を2箇所に渡していないか |
| `git status` が `?? dir/` だけ | ディレクトリ丸ごと未追跡の折りたたみ表示。`-uall` で展開する |

---

## 10. 参考

- [How we structure our dbt projects](https://docs.getdbt.com/best-practices/how-we-structure/1-guide-overview) — 層設計の原典
- [dbt Developer Hub](https://docs.getdbt.com/docs/introduction)
- [Snowflake ドキュメント（日本語）](https://docs.snowflake.com/ja/)
- [Snowsight navigation menu](https://docs.snowflake.com/en/user-guide/ui-snowsight-navigation)
- [Query History で実行を追う](https://docs.snowflake.com/en/user-guide/ui-snowsight-activity)
- [dbt_utils](https://github.com/dbt-labs/dbt-utils)
- [Snowflake Terraform Provider（公式・snowflakedb/snowflake）](https://registry.terraform.io/providers/snowflakedb/snowflake/latest/docs) — `Snowflake-Labs/` は旧版なので注意
- [Terraform Authentication Methods（Snowflake provider）](https://registry.terraform.io/providers/snowflakedb/snowflake/latest/docs/guides/authentication_methods)
