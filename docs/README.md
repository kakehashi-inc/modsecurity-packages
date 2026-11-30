# modsecurity-packages 概要

## 目的

ModSecurity のモジュールと OWASP CRS を、各 OS の標準パッケージと同じ形でビルドし、署名付きのリポジトリとして配信します。OS 標準より新しい上流の版を、OS のパッケージ管理の仕組みのまま導入、更新、切り戻しできるようにするためのものです。

Apache と nginx の本体はビルドも配布もしません。OS 標準のものを使います。サイト固有の設定と除外ルールは、このリポジトリでは扱いません（置き場所だけを決めています）。

## 非公式かつ無保証であること

このリポジトリと配布物は、ModSecurity、OWASP CRS、各 OS の提供元とは関係のない非公式のものです。動作の保証はありません。導入と運用は、利用者の責任で、検証サーバで確認してから本番サーバに適用してください。

## 対象環境

| OS | Web サーバ | エンジン |
|---|---|---|
| AlmaLinux 9 | Apache（OS 標準） | ModSecurity v2 |
| Amazon Linux 2023 | Apache（OS 標準） | ModSecurity v2 |
| Ubuntu 24.04 | Apache（OS 標準） | ModSecurity v2 |
| Ubuntu 24.04 | nginx（OS 標準） | ModSecurity v3（libmodsecurity）とコネクタ |

- アーキテクチャは amd64（x86_64）だけです。
- AlmaLinux 9 と Amazon Linux 2023 の nginx は対象外です。nginx が入っているサーバでも、Apache 用だけを入れます。
- 配布している版は [versions.md](versions.md) にあります。

## 配布物

| OS | パッケージ | 内容 |
|---|---|---|
| AlmaLinux 9、Amazon Linux 2023 | `mod_security` | Apache 用モジュール（v2） |
| AlmaLinux 9、Amazon Linux 2023 | `mod_security-mlogc` | 監査ログの転送プログラム（OS と同じく別パッケージ。使わない場合は入れない） |
| AlmaLinux 9、Amazon Linux 2023 | `mod_security_crs` | OWASP CRS（両 OS で同じファイル） |
| Ubuntu 24.04 | `libapache2-mod-security2` | Apache 用モジュール（v2） |
| Ubuntu 24.04 | `libmodsecurity3t64`、`libmodsecurity-dev` | ModSecurity v3 のライブラリと開発用ファイル |
| Ubuntu 24.04 | `libnginx-mod-http-modsecurity` | nginx 用コネクタ |
| Ubuntu 24.04 | `modsecurity-crs` | OWASP CRS（Apache と nginx で共用） |

配信サイト: https://kakehashi-inc.github.io/modsecurity-packages/

## 文書の一覧

### サーバの管理者向け

| 文書 | 内容 |
|---|---|
| [install/almalinux9.md](install/almalinux9.md) | AlmaLinux 9: リポジトリの登録、導入、移行、設定 |
| [install/amazonlinux2023.md](install/amazonlinux2023.md) | Amazon Linux 2023: リポジトリの登録、導入、移行、設定 |
| [install/ubuntu-apache.md](install/ubuntu-apache.md) | Ubuntu 24.04 の Apache: リポジトリの登録、導入、移行、設定 |
| [install/ubuntu-nginx.md](install/ubuntu-nginx.md) | Ubuntu 24.04 の nginx: リポジトリの登録、導入、移行、設定、nginx の注意 |
| [install/update-and-rollback.md](install/update-and-rollback.md) | 更新の進め方、版の固定、切り戻し（全 OS） |
| [verification/almalinux9.md](verification/almalinux9.md) | AlmaLinux 9 の検証サーバ1台での確認手順 |
| [verification/amazonlinux2023.md](verification/amazonlinux2023.md) | Amazon Linux 2023 の検証サーバ1台での確認手順 |
| [verification/ubuntu-apache.md](verification/ubuntu-apache.md) | Ubuntu 24.04 の Apache の検証サーバ1台での確認手順 |
| [verification/ubuntu-nginx.md](verification/ubuntu-nginx.md) | Ubuntu 24.04 の nginx の検証サーバ1台での確認手順 |

### リポジトリの運用者向け

| 文書 | 内容 |
|---|---|
| [operations/signing-key.md](operations/signing-key.md) | 署名鍵の生成、GitHub への登録、期限前の更新 |
| [operations/publishing.md](operations/publishing.md) | ビルドと公開の流れ、公開の承認、手動での実行 |
| [operations/troubleshooting.md](operations/troubleshooting.md) | 実行が失敗したときの対応 |
| [development/design.md](development/design.md) | リポジトリの構成、ビルドとテストの仕組み、手元での実行方法 |
| [development/os-patches.md](development/os-patches.md) | OS のパッケージ定義のパッチの確認結果 |
| [development/regression-tests.md](development/regression-tests.md) | CRS の回帰テストの条件と既知の不一致 |
| [licenses.md](licenses.md) | ライセンス |
