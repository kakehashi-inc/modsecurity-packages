# 構成とビルドの仕組み

このリポジトリの構成、ビルドとテストの仕組み、手元（Claude Code のクラウド環境を含む）での実行方法です。

## 1. ディレクトリ構成

| パス | 内容 |
|---|---|
| `versions.env` | 上流の版、SHA-256、署名鍵の指紋、ビルド番号、テストツールの版。版の唯一の定義 |
| `keys/upstream/` | 上流の署名の公開鍵（ModSecurity、CRS） |
| `keys/modsecurity-packages.asc` | 配信の署名の公開鍵（鍵の生成後に置く） |
| `packaging/rpm/mod_security/` | `mod_security` の定義（AlmaLinux 9 と Amazon Linux 2023 で共通） |
| `packaging/rpm/libmodsecurity/` | `libmodsecurity` の定義（AlmaLinux 9 と Amazon Linux 2023 で共通。Fedora EPEL 9 の定義が土台） |
| `packaging/rpm/nginx-mod-modsecurity/` | `nginx-mod-modsecurity` の定義（同上） |
| `packaging/rpm/mod_security_crs/` | `mod_security_crs` と `mod_security_crs-nginx` の定義 |
| `packaging/deb/modsecurity-apache/debian/` | `libapache2-mod-security2` の定義（Ubuntu の定義が土台） |
| `packaging/deb/modsecurity/debian/` | `libmodsecurity3t64`、`libmodsecurity-dev` の定義（Ubuntu の定義が土台） |
| `packaging/deb/libnginx-mod-http-modsecurity/debian/` | コネクタの定義（Ubuntu の定義が土台） |
| `packaging/deb/modsecurity-crs/debian/` | `modsecurity-crs` の定義（独自） |
| `site/` | 配信サイトの固定のファイル（トップページ、利用側の設定例） |
| `scripts/` | ビルド、テスト、公開のスクリプト（下表） |
| `scripts/container/` | コンテナの中で動くスクリプト |
| `tests/regression/` | 回帰テストの設定、既知の不一致の基準（`baseline/`）、実行から外すテスト（`exclude/`） |
| `.github/workflows/` | GitHub Actions のワークフロー |
| `docs/` | 文書 |

## 2. スクリプト

すべて、リポジトリの直下から実行します。作業用のディレクトリは既定で `work/`（git の管理外）です。

| スクリプト | 内容 |
|---|---|
| `scripts/fetch-sources.sh <出力先>` | 上流のリリースファイルを取得し、署名とハッシュの両方で検証する |
| `scripts/build-ubuntu.sh [作業先]` | Ubuntu 用のエンジンをビルドする（ライブラリの後にコネクタ） |
| `scripts/build-crs.sh [作業先]` | CRS の rpm と deb を、同じ展開物から1回でビルドする |
| `scripts/build-rhel.sh [作業先]` | AlmaLinux 9 と Amazon Linux 2023 用に、`mod_security`、`libmodsecurity`、`nginx-mod-modsecurity` をビルドする（ライブラリの後にコネクタ） |
| `scripts/make-test-key.sh <GnuPG のディレクトリ>` | テスト用の一時的な鍵を作る |
| `scripts/build-repo.sh <GnuPG のディレクトリ> <鍵> [作業先] [公開済みのサイト]` | 署名付きのリポジトリ（配信サイト）を作る |
| `scripts/test-ubuntu.sh [作業先]` | Ubuntu の導入テスト（Apache と nginx、新規と更新） |
| `scripts/test-rhel.sh [作業先]` | RHEL 系の導入テスト（2 OS の Apache と nginx。Apache は新規と更新、nginx は新規と AlmaLinux 9 の EPEL 版からの更新） |
| `./scripts/regression-test.sh <組み合わせ> [作業先]` | CRS の回帰テスト |
| `scripts/test-published.sh [URL] [作業先]` | 公開済みの配信サイトから、署名の検証を有効にして導入テストを行う |
| `scripts/site-changes.sh <URL> [作業先]` | 今回のビルドを公開すると配信サイトが変わるかを判定する |
| `scripts/check-upstream.sh` | 上流の新しいリリースと、各 OS の nginx の版の変化を検知し、`versions.env` を更新する。CRS の新しい版では、公式のテスト環境のルールが回帰テストの設定に揃っているかも調べる |
| `scripts/start-docker.sh` | クラウド環境で、Docker が動いていなければ起動し、使えるようになるまで待つ |
| `scripts/gen-versions-doc.sh [--check]` | `docs/versions.md` を作る（`--check` は一致の確認だけ） |
| `scripts/lib/fetch-published.py <URL> <出力先>` | 公開済みのパッケージを取得する |

ビルドとテストは、すべて対象 OS と同じ版のコンテナの中で行います（`ubuntu:24.04`、`almalinux:9`、`amazonlinux:2023`）。コンテナは毎回新しく作り、ビルド依存だけを入れます。Amazon Linux 2023 のリポジトリはイメージの版に固定されるため、最新のリリースを見るように切り替えます（`scripts/container/al2023-latest.sh`）。GitHub Actions とクラウド環境は、同じスクリプトを使います。

## 3. 手元での実行

### クラウド環境

セッションの始めに、準備用スクリプトが Docker を起動し、コンテナイメージを取得します。準備用スクリプトが動いていない場合は、Docker を起動します。

```bash
./scripts/start-docker.sh
```

クラウド環境では、通信の中継の CA（`/root/.ccr/ca-bundle.crt`）があれば、スクリプトが自動でコンテナに渡します。

一通り実行する例:

```bash
./scripts/build-ubuntu.sh && ./scripts/build-crs.sh && ./scripts/build-rhel.sh
```

```bash
key=$(./scripts/make-test-key.sh work/gnupg-test) && SITE_BASE_URL=file:///site ./scripts/build-repo.sh work/gnupg-test "$key"
```

```bash
./scripts/test-ubuntu.sh && ./scripts/test-rhel.sh
```

```bash
./scripts/regression-test.sh ubuntu-apache
```

回帰テストは、許可の設定（`.claude/settings.json`）に合わせて、必ず `./scripts/regression-test.sh` の形で呼び出します。

## 4. 設計の要点

### 4.1 版と署名の検証

- 上流のソースは、リリースに添付されたファイルだけを使います。CRS は署名付きの最小構成版を使います。
- 署名は `versions.env` の指紋の鍵で検証し、SHA-256 は `versions.env` の値と直接比べます。
- CRS の最小構成版には上流のハッシュファイルがないため、検知の時点で署名を検証したうえで、計算した値を記録します。

### 4.2 自前の版が選ばれるようにする

- 版の表記は、上流の版が同じ OS のパッケージより新しいと判定されるようにしています（`kkhs` は `amzn`、`el` より後ろに並ぶ）。
- 自前の版が選ばれることは、リポジトリの優先度で保証します。dnf はリポジトリの `priority=5`、apt は対象パッケージだけ `Pin-Priority: 900` です。同じ名前のパッケージがあれば、優先度の低いリポジトリ（OS、EPEL）の版は、番号に関係なく選ばれません。Amazon Linux 2023 の OS のリポジトリは `priority=10` です。
- 版の表記は補助です。OS や EPEL が同じ上流の版で番号を上げても、優先度で自前の版が選ばれ続けます。AlmaLinux 9 の EPEL の `nginx-mod-modsecurity` は、番号が自前の版より大きいため、EPEL の版からは `dnf distro-sync` で入れ替えます。

### 4.3 CRS の読み込み順序

- RHEL 系は、OS の `mod_security.conf` が `modsecurity.d/*.conf`、`activated_rules/*.conf`、`local_rules/*.conf` を順に読み込みます。プラグインの読み込みは、`activated_rules` の中でファイル名の並び順を使い、`000-crs-plugins-before.conf`（数字は大文字より前）と `zzz-crs-plugins-after.conf`（小文字は大文字より後）で行います。OS の設定は変更しません。
- Ubuntu は、`/usr/share/modsecurity-crs/owasp-crs.load` を Apache と nginx で共用します。ModSecurity v3 は `IncludeOptional` を使えないため、`Include` だけで書いています。プラグインのワイルドカードが常に一致するよう、CRS 同梱の `empty-*.conf` を置いています。
- RHEL 系の nginx は、`mod_security_crs-nginx` がルールを `/usr/share/mod_security_crs-nginx/rules/`、設定を `/etc/nginx/modsecurity_crs/` に置き、`/usr/share/mod_security_crs-nginx/owasp-crs.load`（`Include` だけで記述）で読み込みます。Apache 用の `mod_security_crs` とは、ルールも設定も別です。
- サイト固有の設定は、プラグイン用ディレクトリの `site-config.conf`、`site-before.conf`、`site-after.conf` に置きます。導入テストで、3つが順に読み込まれることを確認しています。

### 4.4 nginx の版への依存

nginx 用コネクタは、各 OS の nginx の開発用パッケージ（Ubuntu は `nginx-dev`、RHEL 系は `nginx-mod-devel`）でビルドし、その nginx の版に依存させます（Ubuntu は `nginx-abi-*`、RHEL 系は `nginx(abi)`）。上流の定期の検知（`scripts/check-upstream.sh`）が各 OS の nginx の版の変化を検知すると、コネクタのビルド番号を上げて作り直します。

### 4.5 公開済みのファイルは置き換えない

公開のとき、配信サイトから公開済みのパッケージを取得し、新しいビルドと合わせてリポジトリを作り直します。同じファイル名のものは公開済みのほうを使います。パッケージを変えたときは、ビルド番号を上げます。

### 4.6 テスト

| 確認すること | テスト | 内容 |
|---|---|---|
| 組み合わせ | 全テスト | 6つの組み合わせで行う |
| リポジトリからの導入 | `test-*.sh` | 一時的な鍵で署名したリポジトリから、署名の検証を有効にして導入する |
| 同名のパッケージからの更新 | `test-*.sh` の `upgrade` | OS（AlmaLinux 9 の nginx は EPEL）の同名パッケージを入れてから更新する。Amazon Linux 2023 の nginx は同名のパッケージがないため新規だけ |
| 設定チェックと起動 | `test-*.sh` | `apachectl configtest`、`nginx -t`、起動 |
| 検知と遮断 | `test-*.sh` | 検知のみで通って記録され、遮断で 403、通常の要求は 200 |
| CRS の回帰テスト | `regression-test.sh` | 公式 CI と同じツールと設定、既知の差分の定義、基準との比較 |
| nginx との同居 | `test-rhel.sh` | nginx を入れて停止した状態で Apache 用を導入し、nginx のパッケージ、設定、停止状態が変わらない |
| 自前の版が選ばれる | `test-*.sh` | OS（と EPEL）のリポジトリを有効にしたまま、自前のリポジトリから入る |
| サイト固有のファイル | `test-*.sh` | プラグイン用ディレクトリの `site-*.conf` が順に読み込まれる |
| 署名 | `test-rhel.sh` | 配信の rpm の署名を `rpm -K` で確認する。apt はリポジトリの署名を検証して導入する |

### 4.7 GitHub Actions のセキュリティ

- 利用する Action はコミット ID で固定しています。
- ワークフローの既定の権限はなしにし、ジョブごとに必要な権限だけを与えています。
- 署名と公開は、master だけで、実行環境 `github-pages` の承認の後に動きます。秘密鍵はその実行環境のシークレットからだけ読みます。
- プルリクエストでは、公開のジョブは動かず、シークレットも使いません（`pull_request_target` は使いません）。
