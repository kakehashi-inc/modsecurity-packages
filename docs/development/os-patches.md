# OS のパッケージ定義のパッチの確認結果

PKG-3 に従い、土台にした OS のパッケージ定義のパッチを1件ずつ確認した結果です。上流の版を更新したときは、この表を見直します。

## mod_security（AlmaLinux 9、Amazon Linux 2023）

土台は Amazon Linux 2023 の `mod_security-2.9.15-1.amzn2023.0.1` の定義です（Fedora の定義から取り込まれたもの）。AlmaLinux 9 の定義（2.9.6 用）は古いため、土台にしていません。

| パッチ | 内容 | 扱い | 理由 |
|---|---|---|---|
| `modsecurity-2.9.3-apulibs.patch` | APR-util の不要なライブラリ（LDAP、DBM）にリンクしない | 当てる | OS 版と同じ依存関係にするため |
| `mod_security-2.9.3-remote-rules-timeout.patch` | `SecRemoteTimeout` 指示子を追加する（外部ルール取得のタイムアウト） | 当てる | OS 版の設定との互換を保つため。上流には取り込まれていない |
| `mod_security-2.9.7-send_error_bucket.patch` | 遮断時の応答コードの扱いの修正（上流 #2849） | 当てる | 2.9.15 にそのまま当たる（上流に取り込まれていない） |
| `mod_security-2.9.7-pipedlogs.patch` | パイプ先への監査ログを開く時期の修正（上流 PR #2823） | 当てる | 2.9.15 にそのまま当たる（上流に取り込まれていない）。AlmaLinux 9 も同じ問題を別のパッチ（`move-log-opening`）で直している |

AlmaLinux 9 の定義だけにあるパッチ:

| パッチ | 扱い | 理由 |
|---|---|---|
| `modsecurity-2.9.3-lua-54.patch` | 当てない | 2.9.15 には当たらない（対象のコードが変わっている）。パッチなしで両 OS の Lua 5.4 に対してビルドできる |
| `mod_security-2.9.6-move-log-opening.patch` | 当てない | 上の `pipedlogs` が同じ問題を直す |
| `mod_security-2.9.6-CVE-2025-47947.patch`、`mod_security-2.9.6-CVE-2025-48866.patch` | 当てない | 上流の 2.9.10 で修正済み（Amazon Linux 2023 の定義の記録による）。2.9.15 には当たらない |

定義の変更点:

- `Version` と `Release` を、ビルドスクリプトから `versions.env` の値で渡す形にした
- Amazon Linux 固有の `_trivial`、`_buildid` の定義を外した
- ssdeep を使わない設定に固定した（どちらの OS の標準リポジトリにも `ssdeep-devel` がなく、両 OS の OS 版も使っていない）

## mod_security_crs（AlmaLinux 9、Amazon Linux 2023）

土台は Amazon Linux 2023 の `mod_security_crs-4.2.0` の定義です。

| パッチ | 扱い | 理由 |
|---|---|---|
| `CVE-2026-21876.patch`、`CVE-2026-33691.patch`（Amazon Linux 2023） | 当てない | ルールは無改変にする（PKG-7）。上流の新しい版で修正済み |
| `mod_security_crs-early-blocking.patch`、`mod_security_crs-rule-913100-req-scanner-detection.patch`、`mod_security_crs-rule-941310-dont-match-japanese-word.patch`（AlmaLinux 9） | 当てない | ルールは無改変にする（PKG-7） |

定義の変更点:

- ソースを最小構成版にした
- プラグイン用ディレクトリと同梱の空ファイルを加え、読み込み用の `000-crs-plugins-before.conf` と `zzz-crs-plugins-after.conf` を加えた（PKG-11）
- OS 名を含まない版表記にした（PKG-9）
- nginx 用の副パッケージ `mod_security_crs-nginx` を加えた。ルールと設定を Apache 用とは別の場所（`/usr/share/mod_security_crs-nginx/`、`/etc/nginx/modsecurity_crs/`）に置き、`Include` だけで書いた読み込み用のファイルと、`/etc/nginx/modsecurity_includes.conf` を持つ

## libmodsecurity、nginx-mod-modsecurity（AlmaLinux 9、Amazon Linux 2023）

両 OS の標準のリポジトリにはありません（AlmaLinux 9 は EPEL にあります）。Fedora の EPEL 9 向けの定義を土台にし、両 OS で同じ定義を使います。どちらの定義にもパッチはありません。

`libmodsecurity` の定義の変更点:

- `Version` と `Release` を、ビルドスクリプトから `versions.env` の値で渡す形にした（Fedora の `%autorelease`、`%autochangelog` は使わない）
- 定義の中での署名の検証を外した（取得のスクリプトで署名と SHA-256 を検証済み）
- ssdeep を使わない（両 OS の標準のリポジトリに `ssdeep-devel` がない）
- Amazon Linux 2023 でも maxminddb を使う条件にした

`nginx-mod-modsecurity` の定義の変更点:

- `Version` と `Release` を同様に渡す形にした
- ソースを上流のリリースファイル（`ModSecurity-nginx-v<版>.tar.gz`）にした
- エンジンの設定のひな形（`modsecurity.conf-recommended`）と `unicode.mapping` を、Fedora の定義が取得する上流の開発中の版ではなく、検証済みの ModSecurity v3 のリリースファイルから取るようにした

## libapache2-mod-security2（Ubuntu 24.04）

土台は Ubuntu の `modsecurity-apache_2.9.7-1build3` の定義です。

| パッチ | 内容 | 扱い | 理由 |
|---|---|---|---|
| `debian_log_dir.patch` | 推奨設定の監査ログを `/var/log/apache2/` に置く | 当てる | OS 版と同じ配置にするため |
| `improve_defaults.patch` | 推奨設定の PCRE の上限と監査ログの項目を変える | 当てる | OS 版と同じ既定値にするため |

## libmodsecurity3t64、libmodsecurity-dev（Ubuntu 24.04）

土台は Ubuntu の `modsecurity_3.0.12-1.1build2` の定義です。

| パッチ | 内容 | 扱い | 理由 |
|---|---|---|---|
| `disable-network-dependent-tests.patch` | ネットワークを使うテストを無効にする | 当てない | 3.0.17 には当たらない（対象のテストの内容が変わっている）。外してビルドできる |
| `ftbfs_1034760.patch` | pcre2 のライブラリ名の検出を直す | 当てない | 3.0.17 には当たらない（対象のコードが変わっている）。外してビルドでき、pcre2 にリンクされる |

## libnginx-mod-http-modsecurity（Ubuntu 24.04）

土台は Ubuntu の `libnginx-mod-http-modsecurity_1.0.3-1build3` の定義です。パッチはありません。

## modsecurity-crs（Ubuntu 24.04）

Ubuntu の定義（CRS 3.3 用）は土台にせず、独自に書いています。CRS 4 系の deb の定義は Ubuntu にも Debian にもありません。OS との接点（パッケージ名、Apache 用モジュールが読み込む `/usr/share/modsecurity-crs/*.load`、`/etc/modsecurity/crs/` の設定ファイル）だけを OS 版に合わせています。パッチはありません。
