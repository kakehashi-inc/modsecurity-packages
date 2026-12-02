# modsecurity-packages 概要

## 目的

ModSecurity と OWASP CRS を、各 OS の OS 標準の Apache と nginx で使えるパッケージとしてビルドし、署名付きのリポジトリとして配信します。各 OS の配布を待たずに、上流の最新の版（対策版）を、OS のパッケージ管理の仕組みのまま導入、更新、切り戻しできるようにするためのものです。

Apache と nginx の本体はビルドも配布もしません。OS 標準のものを使います。サイト固有の設定と除外ルールは、このリポジトリでは扱いません（置き場所だけを決めています）。

## 非公式かつ無保証であること

このリポジトリと配布物は、ModSecurity、OWASP CRS、各 OS の提供元とは関係のない非公式のものです。動作の保証はありません。導入と運用は、利用者の責任で、検証サーバで確認してから本番サーバに適用してください。

## 対象環境

### OS と Web サーバ

| OS | Apache（OS 標準） | nginx（OS 標準） |
|---|---|---|
| AlmaLinux 9 | 対応（ModSecurity v2） | 対応（ModSecurity v3 とコネクタ）。nginx が稼働しているサーバが対象 |
| Amazon Linux 2023 | 対応（ModSecurity v2） | 対応（ModSecurity v3 とコネクタ）。nginx が稼働しているサーバが対象 |
| Ubuntu 24.04 | 対応（ModSecurity v2） | 対応（ModSecurity v3 とコネクタ） |

- アーキテクチャは amd64（x86_64）だけです。
- AlmaLinux 9 と Amazon Linux 2023 で、nginx が入っていても起動していないサーバには、Apache 用だけを入れます。
- 対応する nginx は、各 OS の標準の nginx です（AlmaLinux 9 のモジュールで選べる別の版の nginx は対象外）。
- 配布している版と、nginx の版への依存は [versions.md](versions.md) にあります。

### 配布物

| OS | Web サーバ | パッケージ | 内容 |
|---|---|---|---|
| AlmaLinux 9、Amazon Linux 2023 | Apache | `mod_security` | Apache 用モジュール（v2） |
| | | `mod_security-mlogc` | 監査ログの転送プログラム（OS と同じく別パッケージ。使わない場合は入れない） |
| | | `mod_security_crs` | OWASP CRS（Apache 用。両 OS で同じファイル） |
| | nginx | `libmodsecurity`、`libmodsecurity-devel`、`libmodsecurity-static` | ModSecurity v3 のライブラリと開発用ファイル |
| | | `nginx-mod-modsecurity` | nginx 用コネクタ |
| | | `mod_security_crs-nginx` | OWASP CRS（nginx 用。両 OS で同じファイル） |
| Ubuntu 24.04 | Apache | `libapache2-mod-security2` | Apache 用モジュール（v2） |
| | nginx | `libmodsecurity3t64`、`libmodsecurity-dev` | ModSecurity v3 のライブラリと開発用ファイル |
| | | `libnginx-mod-http-modsecurity` | nginx 用コネクタ |
| | 共用 | `modsecurity-crs` | OWASP CRS（Apache と nginx で共用） |

パッケージの名前は、OS（AlmaLinux 9 では EPEL を含む）に同じ名前のパッケージがあればそれに合わせています。nginx 用の CRS（`mod_security_crs-nginx`）は OS にないため、OS の `mod_security-mlogc` と同じ「本体の名前-用途」の形にしています。

配信サイト: https://kakehashi-inc.github.io/modsecurity-packages/

## 文書の一覧

### サーバの管理者向け

| 文書 | 内容 |
|---|---|
| [install/almalinux9-apache.md](install/almalinux9-apache.md) | AlmaLinux 9 の Apache: リポジトリの登録、導入、移行、設定 |
| [install/almalinux9-nginx.md](install/almalinux9-nginx.md) | AlmaLinux 9 の nginx: 導入、移行、設定、nginx の注意 |
| [install/amazonlinux2023-apache.md](install/amazonlinux2023-apache.md) | Amazon Linux 2023 の Apache: リポジトリの登録、導入、移行、設定 |
| [install/amazonlinux2023-nginx.md](install/amazonlinux2023-nginx.md) | Amazon Linux 2023 の nginx: 導入、移行、設定、nginx の注意 |
| [install/ubuntu-apache.md](install/ubuntu-apache.md) | Ubuntu 24.04 の Apache: リポジトリの登録、導入、移行、設定 |
| [install/ubuntu-nginx.md](install/ubuntu-nginx.md) | Ubuntu 24.04 の nginx: 導入、移行、設定、nginx の注意 |
| [install/update-and-rollback.md](install/update-and-rollback.md) | 更新の進め方、版の固定、切り戻し（全 OS） |
| [verification/almalinux9-apache.md](verification/almalinux9-apache.md) | AlmaLinux 9 の Apache の検証サーバ1台での確認手順 |
| [verification/almalinux9-nginx.md](verification/almalinux9-nginx.md) | AlmaLinux 9 の nginx の検証サーバ1台での確認手順 |
| [verification/amazonlinux2023-apache.md](verification/amazonlinux2023-apache.md) | Amazon Linux 2023 の Apache の検証サーバ1台での確認手順 |
| [verification/amazonlinux2023-nginx.md](verification/amazonlinux2023-nginx.md) | Amazon Linux 2023 の nginx の検証サーバ1台での確認手順 |
| [verification/ubuntu-apache.md](verification/ubuntu-apache.md) | Ubuntu 24.04 の Apache の検証サーバ1台での確認手順 |
| [verification/ubuntu-nginx.md](verification/ubuntu-nginx.md) | Ubuntu 24.04 の nginx の検証サーバ1台での確認手順 |

### リポジトリの運用者向け

| 文書 | 内容 |
|---|---|
| [owner-tasks.md](owner-tasks.md) | 依頼者の作業の一覧（公開を始めるまで、検証、継続して行うこと） |
| [operations/signing-key.md](operations/signing-key.md) | 署名鍵の生成、GitHub への登録、期限前の更新 |
| [operations/publishing.md](operations/publishing.md) | ビルドと公開の流れ、公開の承認、手動での実行 |
| [operations/upstream-check.md](operations/upstream-check.md) | 上流の定期の検知（Claude のスケジュール実行）の手順と、見るところ |
| [operations/troubleshooting.md](operations/troubleshooting.md) | 実行が失敗したときの対応 |
| [development/design.md](development/design.md) | リポジトリの構成、ビルドとテストの仕組み、手元での実行方法 |
| [development/os-patches.md](development/os-patches.md) | 土台にしたパッケージ定義のパッチの確認結果 |
| [development/regression-tests.md](development/regression-tests.md) | CRS の回帰テストの条件と既知の不一致 |
| [licenses.md](licenses.md) | ライセンス |
