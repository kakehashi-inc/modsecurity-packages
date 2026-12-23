# 現在の状態

## 状態

- 6つの組み合わせ（下表）のパッケージのビルド、導入テスト、CRS の回帰テストが、クラウド環境と GitHub Actions の両方で合格している。
- 配信サイト（https://kakehashi-inc.github.io/modsecurity-packages/）に初回の公開を済ませた。公開した配信サイトから、署名の検証を有効にして、6つの組み合わせすべてに導入できることを確かめた（`scripts/test-published.sh`）。
- 文書は `docs/README.md` から辿れる。依頼者の作業は `docs/owner-tasks.md` にある。
- 配布する版は `versions.env` と、そこから生成する `docs/versions.md` にある。

## 対象

| OS | Apache（OS 標準） | nginx（OS 標準） |
|---|---|---|
| AlmaLinux 9 | 対象（ModSecurity v2） | 対象（ModSecurity v3 とコネクタ）。nginx が稼働しているサーバ |
| Amazon Linux 2023 | 対象（ModSecurity v2） | 対象（ModSecurity v3 とコネクタ）。nginx が稼働しているサーバ |
| Ubuntu 24.04 | 対象（ModSecurity v2） | 対象（ModSecurity v3 とコネクタ） |

- amd64 だけ。AlmaLinux 9 と Amazon Linux 2023 で、nginx が入っていても起動していないサーバには、Apache 用だけを入れる。
- 対象の nginx は各 OS の標準のもの（AlmaLinux 9 は 1.20.1、Amazon Linux 2023 は 1.30.7、Ubuntu 24.04 は 1.24.0）。AlmaLinux 9 のモジュールで選べる別の版は対象外。
- Ubuntu で Apache と nginx を同時に起動するサーバはない。

## 決まっていること

### 値

| 項目 | 値 |
|---|---|
| 組織とリポジトリ | `kakehashi-inc/modsecurity-packages`、既定ブランチ `master` |
| 配信の URL | `https://kakehashi-inc.github.io/modsecurity-packages/`（独自ドメインは使わないが、後から割り当てられる構成） |
| 版の識別子 | `kkhs`。rpm は `<上流の版>-<ビルド番号>.kkhs<OS>`（CRS は OS 名なし）、deb は `<上流の版>-1+kkhs<ビルド番号>` |
| 署名鍵 | 1本。表示名 `modsecurity-packages (kakehashi-inc)`（メールアドレスなし）、RSA 4096ビット、有効期限2年。指紋 `04921870D262EA66B6A057682A27A759C01EF264`、期限 2028-11-30（公開鍵は `keys/modsecurity-packages.asc`） |
| 配信の置き場 | OS ごとに1つ。検証用と本番用を分けない |
| 残す版の数 | 各パッケージ3つ |
| 公開の承認 | 1回。承認すると配信サイトに載る |
| サーバへの適用 | 自動では行わない。検証サーバで確認してから本番サーバへ適用する |

### パッケージ

- パッケージの名前は、OS（AlmaLinux 9 では EPEL を含む）の同じ名前のパッケージに合わせる。nginx 用の CRS は OS にないため、OS の `mod_security-mlogc` と同じ形の `mod_security_crs-nginx` とする。
- パッケージの定義は OS の定義を土台にする。OS に定義がないもの（RHEL 系の `libmodsecurity`、`nginx-mod-modsecurity`）は Fedora の EPEL 9 向けの定義を土台にする。CRS の deb は CRS 4 系の OS の定義がないため独自に書く。
- OS の定義のパッチは1件ずつ確認する（`docs/development/os-patches.md`）。CRS のルールは無改変。
- 自前の版が選ばれることは、リポジトリの優先度（dnf の `priority=5`、apt の `Pin-Priority: 900`）で保証する。版の表記で OS より新しいと判定されることは保証の手段にしない。
- mlogc は OS の標準どおり扱う（Ubuntu は Apache 用モジュールに含まれ、RHEL 系は別パッケージ）。転送の設定はしない。
- RHEL 系の CRS は、Apache 用（`mod_security_crs`、`/etc/httpd/modsecurity.d/`）と nginx 用（`mod_security_crs-nginx`、`/etc/nginx/modsecurity_crs/`）を分ける。Ubuntu の CRS は Apache と nginx で共用の `modsecurity-crs`。
- サイト固有の設定と除外ルールは、このリポジトリでは扱わない。置き場所は CRS のプラグイン用ディレクトリの `site-config.conf`、`site-before.conf`、`site-after.conf`。
- デバッグ情報のパッケージは配信しない。
- ライセンスは、リポジトリ全体を Apache-2.0（直下の `LICENSE`）とする。Fedora 由来の定義は MIT の表示を残し、Ubuntu の定義は元の `debian/copyright` を残す（`docs/licenses.md`）。
- deb の保守者と変更履歴の欄は、実在しない予約済みのドメインの `noreply@kakehashi-inc.invalid` を使う（公開される場所に実在のメールアドレスを書かないため）。土台にした Ubuntu の定義に含まれる上流と Debian の保守者のメールアドレスは、ライセンス表示のため残す。

### ビルドとテスト

- ソースは上流のリリースファイルだけを使い、署名と SHA-256 の両方で検証する。CRS は署名付きの最小構成版を使う。
- ビルドは対象 OS と同じ版のコンテナで、ビルド依存だけを入れて行う。クラウド環境と GitHub Actions は同じスクリプトを使う。GitHub Actions は標準ランナーだけを使う。
- 回帰テストは CRS の公式 CI と同じツールと設定で行い、公式の既知の差分の定義を適用する。残る不一致は基準（`tests/regression/baseline/`）として記録し、悪化したら不合格にする。

### 配信と自動化

- rpm はパッケージとリポジトリの情報の両方、apt はリポジトリに署名する。
- 秘密鍵は承認付きの実行環境 `github-pages` からだけ読む。署名と公開は master からだけ動く。外部からのプルリクエストでは、シークレットを使うジョブを動かさない。
- 毎日1回（日本時間 8:37）、Claude のスケジュール実行で、検知専用のセッションが上流の新しいリリース（v2 の 2.9 系、v3 の 3.0 系、コネクタ、CRS の 4.25 系）と、各 OS の nginx の版の変化を検知し、`versions.env` を master にコミットして、ビルドとテストを行う。公開の承認待ちに進むのは、公開すると配信サイトが変わるとき（新しいパッケージ、設定例やトップページ、公開鍵の違い）だけ。手動でも実行でき、強制的に公開することもできる。
- `build` の失敗の知らせは GitHub の標準のもの、定期の検知の失敗の知らせは Claude の通知を使う。定期の検知で変更がないときは通知しない。
- 定期の検知は GitHub Actions の定期実行を使わない（ファイルと設定に問題がないのに GitHub が実行を作らなかったため）。手順は `docs/operations/upstream-check.md`。
- 検知専用のセッションは、更新をプッシュした日に `build` の結果も確認する。回帰テストの失敗の原因が公式のテスト環境との設定の差なら `tests/regression/crs-setup-append.conf` を直して master に反映し、一時的な障害なら失敗したジョブを1回だけ再実行し、失敗を許容する変更が必要な場合などは通知して止まる。
- 利用する Action はコミット ID で固定し、ジョブの権限は最小にする。リリースの識別に git のタグを使わない。

## テストの結果

| テスト | Ubuntu Apache | Ubuntu nginx | AlmaLinux 9 Apache | AlmaLinux 9 nginx | Amazon Linux 2023 Apache | Amazon Linux 2023 nginx |
|---|---|---|---|---|---|---|
| 新規導入、設定チェック、検知と遮断、自前の版が選ばれる | 合格 | 合格 | 合格 | 合格 | 合格 | 合格 |
| 同名のパッケージからの更新 | 合格（OS） | 合格（OS） | 合格（OS） | 合格（EPEL） | 合格（OS） | 対象なし |
| nginx を停止して同居（nginx は変わらない） | 対象外 | 対象外 | 合格 | 対象外 | 合格 | 対象外 |
| nginx 用を入れても httpd が入らない | 対象外 | 対象外 | 対象外 | 合格 | 対象外 | 合格 |
| サイト固有のファイルの読み込み順序 | 合格 | 合格 | 合格 | 合格 | 合格 | 合格 |
| 回帰テストの不一致 | 1件 | 1件 | 1件 | 5件（うち3件は実行から除外） | 1件 | 0件 |

回帰テストの不一致は、nginx は nginx 本体の版の違い、Apache は公式の既知の差分の定義が前提とする ModSecurity の版の違いによるもの（`docs/development/regression-tests.md`）。

## 環境について分かっていること

- Docker Hub は取得回数の制限（429）が出ることがある。準備用スクリプトは公式ミラー（`public.ecr.aws`）から取得する（クラウド環境に登録済み）。
- コンテナから AlmaLinux と Amazon Linux の配布元（https）に届くには、中継の CA が要る。スクリプトが自動でコンテナに渡す。
- Docker は、仮想マシンの復元後に PID ファイルが無関係のプロセスを指し、起動に失敗することがある。`scripts/start-docker.sh` で起動する。
- 上流の GitHub のリリースのページと API は 403。`git ls-remote`、`git clone`、`/releases/download/` は使える。
- 回帰テストの外部ツールの実行は、`.claude/settings.json` の許可ルール（`./scripts/regression-test.sh`）で通る。

## 未解決事項（依頼者の判断が必要）

なし。

## 自動の検知の確認（完了）

検知から公開までの自動の流れを、実際の実行で確かめた。わざと古い値にした `ALMA9_NGINX_ABI` を検知専用のセッションが検知して `1.20.1` に戻し、`CONNECTOR_BUILD` を 2 に上げて master にプッシュした。そのプッシュで `build` が動き、公開の承認待ちの通知が依頼者の GitHub Mobile に届いた。承認の後、ビルド番号 2 のコネクタが配信サイトに載り、配信サイトから署名の検証を有効にして6つの組み合わせすべてに導入できることを確かめた（`scripts/test-published.sh`）。

検知が失敗したときの Claude の通知は、セッションから送信したが、依頼者に届いたかは未確認。

## 次に行う作業

1. 依頼者が、回帰テストの既知の不一致を確認し、検証サーバで確認してから本番サーバに適用する（`docs/owner-tasks.md` の2章）。
2. エージェントが、外部からのプルリクエストでシークレットを使うジョブが動かないことを、実際のプルリクエストで確かめる（依頼者に外部のアカウントからのプルリクエストを作ってもらう必要がある）。
