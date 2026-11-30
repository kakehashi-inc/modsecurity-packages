# 現在の状態

## フェーズ

| フェーズ | 状態 |
|---|---|
| 1 調査 | 完了 |
| 2 Ubuntu | 実装とテスト完了。回帰テストの基準は依頼者の確認待ち（H-9） |
| 3 RHEL系 | 実装とテスト完了。回帰テストの基準は依頼者の確認待ち（H-9） |
| 4 配信 | 実装完了。本物の鍵での署名と公開の動作確認は、H-10 から H-13 の後 |
| 5 文書 | 作成済み。依頼者の確認待ち |

配布する版は `versions.env` と、そこから生成する `docs/versions.md` にある。

## 依頼者の作業（未完了）

| 作業 | 内容 | 手順 |
|---|---|---|
| H-9 | 回帰テストの既知の不一致を基準として認める | `docs/development/regression-tests.md` の3章 |
| H-10 | 署名鍵を生成する | `docs/operations/signing-key.md` の1、2章 |
| H-11 | 実行環境 `github-pages` に承認者、ブランチの制限、シークレットを設定する | `docs/operations/signing-key.md` の3章 |
| H-12 | Pages を有効にする（Source は GitHub Actions） | `docs/operations/signing-key.md` の3章 |
| H-13 | master の強制プッシュと削除を禁止する | `docs/operations/signing-key.md` の3章 |
| 公開の有効化 | リポジトリ変数 `PUBLISH_ENABLED` を `true` にする | `docs/operations/signing-key.md` の3章 |
| 公開鍵の控え | `keys/modsecurity-packages.asc` をコミットする（エージェントに依頼可） | `docs/operations/signing-key.md` の4章 |
| H-14 | 公開を承認する | `docs/operations/publishing.md` の2、3章 |
| H-15 | 検証サーバに適用して確認する | `docs/verification/` |

## 未解決事項（依頼者の判断が必要）

- 対象の組み合わせを6つに広げる（依頼者の指示）。AlmaLinux 9 と Amazon Linux 2023 は条件が同じで、nginx が入っていて未起動のサーバ（Apache 用だけを入れる。対応済み）と、nginx が稼働しているサーバ（nginx 用を入れる。未対応）がある。nginx の版は AlmaLinux 9 が 1.20.1、Amazon Linux 2023 が 1.30.7（OS 標準）。要件の文書（8章、9章、12章）はまだ4つの組み合わせのまま。
- RHEL 系の nginx 用の方針: v3 ライブラリとコネクタは Fedora の定義（`libmodsecurity`、`nginx-mod-modsecurity`）を土台にする。CRS は、Apache 用の `mod_security_crs` をいまのまま残し、nginx 用を独立したパッケージ（ルール本体を含み、設定は `/etc/nginx/` の下）として新しく作る。nginx 用の CRS のパッケージ名は依頼者の確認待ち（候補 `nginx-mod-modsecurity-crs`）。
- Ubuntu で Apache と nginx を同時に起動するサーバはない（依頼者による）。Ubuntu の CRS は共用の `modsecurity-crs`（`/usr/share/modsecurity-crs/`、`/etc/modsecurity/crs/`）のままとする。

- リポジトリ自身のファイル（`scripts/`、`.github/`、`tests/`、`site/`、`docs/`）のライセンスを決めていない（`docs/licenses.md` の3章）。
- 独自に書いた CRS の deb の定義（`packaging/deb/modsecurity-crs/debian/`）のライセンスを、上流に合わせて Apache-2.0 とした。これでよいか。
- deb の変更履歴と保守者の欄にはメールアドレスの形式が必要なため、予約済みのドメインの `noreply@kakehashi-inc.invalid` を使っている。土台にした Ubuntu の定義の `debian/copyright` と `debian/changelog` には、上流と Debian の保守者のメールアドレスが含まれる（ライセンス表示のため削除できない）。STD-5 の扱いとしてこれでよいか。
- `check-upstream` が版の更新をコミットするときの作者は、GitHub の標準の `github-actions[bot]`（GitHub の noreply アドレス）である。

## 実装の結果

### ビルド（フェーズ2、3）

- Ubuntu 24.04: `libapache2-mod-security2`、`libmodsecurity3t64`、`libmodsecurity-dev`、`libnginx-mod-http-modsecurity` を Ubuntu の定義を土台にビルドする。依存関係の書き方は OS 版と同じ（コネクタは `nginx-abi-*` に依存）。
- AlmaLinux 9、Amazon Linux 2023: `mod_security`、`mod_security-mlogc` を1つの定義（Amazon Linux 2023 の定義が土台）でビルドする。
- CRS: rpm（OS 名なし、両 OS 共用）と deb を、同じ最小構成版の展開物から1回でビルドする。deb の定義は独自（CRS 4 系の deb の定義は Ubuntu にも Debian にもない）。
- OS の定義のパッチの確認結果は `docs/development/os-patches.md`。
- GitHub Actions の標準ランナーでも、同じスクリプトでビルドできることを確認した。

### テスト（フェーズ2、3）

クラウド環境のコンテナと GitHub Actions の両方で、すべて合格した。

| テスト | Ubuntu Apache | Ubuntu nginx | AlmaLinux 9 | Amazon Linux 2023 |
|---|---|---|---|---|
| 新規導入（TST-2、4、5、9） | 合格 | 合格 | 合格 | 合格 |
| OS 版からの更新（TST-3） | 合格 | 合格 | 合格 | 合格 |
| nginx を停止して同居（TST-8） | 対象外 | 対象外 | 合格 | 合格 |
| サイト固有のファイルの読み込み順序（DOC-5） | 合格 | 合格 | 合格 | 合格 |
| 回帰テスト（TST-6、7）の不一致 | 0件 | 1件（`920100-4`） | 0件 | 0件 |

回帰テストの `920100-4` は、Ubuntu 24.04 の nginx 1.24.0 が CONNECT 要求を CRS より前に 400 で拒否するためで、nginx 本体の版の違いによる（`docs/development/regression-tests.md`）。

### 配信（フェーズ4）

- `.github/workflows/build.yml`: ビルド、導入テスト、回帰テスト、承認の後の署名と公開。
- `.github/workflows/check-upstream.yml`: 毎日の上流の検知、`versions.env` のコミット、`build` の起動、定期実行の無効化の防止。
- CRS の新しい版を検知したときは、その版の公式 CI が使う go-ftw（チェックサムを検証）と albedo の版にも合わせる。
- 署名: rpm はパッケージとリポジトリの情報（`repomd.xml.asc`）の両方、apt はリポジトリ（`InRelease`、`Release.gpg`）に署名する。
- 公開: 公開済みのパッケージを配信サイトから取得し、新しい版と合わせて各パッケージ3つまで残す。公開済みのファイルは置き換えない。デバッグ情報のパッケージは載せない。
- 公開のジョブは、リポジトリ変数 `PUBLISH_ENABLED` が `true` になるまで動かない（保護のない実行環境が自動で作られるのを防ぐため）。
- Action はコミット ID で固定し、権限はジョブごとに最小にした。

### 環境について分かったこと

- Docker Hub は取得回数の制限（429）が出ることがある。準備用スクリプトは公式ミラー（`public.ecr.aws`）から取得する（クラウド環境に登録済み）。
- コンテナから AlmaLinux と Amazon Linux の配布元（https）に届くには、中継の CA が要る。スクリプトが自動でコンテナに渡す。
- 上流の GitHub のリリースのページと API は 403。`git ls-remote`、`git clone`、`/releases/download/` は使える。
- 回帰テストの外部ツールの実行は、`.claude/settings.json` の許可ルール（`./scripts/regression-test.sh`）で通る。

## フェーズ1の確認事項の結果

| # | 結果 |
|---|---|
| 1 | 6.3節の環境の確認はすべて合格 |
| 2、3 | 1つの定義で両 RHEL 系 OS をビルドできる |
| 4 | Amazon Linux 2023 では、自前のリポジトリに `priority=5` が必須（OS は `priority=10`）。付ければ自前の版が選ばれる |
| 5 | 共用の CRS の rpm は両 OS で導入できる |
| 6 | 上流の署名鍵の指紋は、公式の掲載元（OWASP の ModSecurity のページ、coreruleset.org）と一致 |
| 7 | 上の「テスト」の表のとおり（基準は H-9） |
| 8 | ライセンスは `docs/licenses.md`。RHEL 系の spec は Fedora の FPCA により MIT |
| 9 | 自社サーバ向けの配布で、Pages の規約上の支障はない（依頼者の判断） |
| 10 | 実サーバの nginx は OS 標準（依頼者の確認による）。Ubuntu 24.04 は 1.24.0-2ubuntu7.21、AlmaLinux 9 は 1.20.1、Amazon Linux 2023 は 1.30.7 |

フェーズ1で決めたこと:

- mlogc は OS の標準どおり扱う（Ubuntu は `libapache2-mod-security2` に含まれ、RHEL 系は別パッケージ `mod_security-mlogc` を作って配信する）。転送の設定はしない。
- CRS の deb は Ubuntu の定義（CRS 3 系用）を使わずに書く。

## 次に行う作業

1. 依頼者が H-9 を確認する。
2. 依頼者が H-10 から H-13 と `PUBLISH_ENABLED` の設定を行う。
3. エージェントが、公開鍵を `keys/modsecurity-packages.asc` に置き、`build` を手動で実行して、承認待ちまで進むことを確認する。
4. 依頼者が公開を承認し（H-14）、エージェントが配信サイトから署名の検証を有効にして導入できることを確認する（16章の完了条件3）。
5. 依頼者が検証サーバで確認する（H-15）。
