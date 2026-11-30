# 現在の状態

基準日: 2026-11-30

## フェーズ

| フェーズ | 状態 |
|---|---|
| 1 調査 | 完了 |
| 2 Ubuntu | 未着手 |
| 3 RHEL系 | 未着手 |
| 4 配信 | 未着手 |
| 5 文書 | 未着手 |

## 6.3節 環境の確認

| # | 内容 | 結果 | 補足 |
|---|---|---|---|
| 1 | Docker起動と3つのコンテナの実行 | 合格 | `dockerd` は手動起動が必要。Docker Hub は 429（取得回数の制限）が出ることがある。公式ミラー `public.ecr.aws/docker/library/ubuntu:24.04`、`public.ecr.aws/docker/library/almalinux:9`、`public.ecr.aws/amazonlinux/amazonlinux:2023` は Docker Hub と同一のイメージ |
| 2 | コンテナ内から各OSの配布元に届く | 合格 | Ubuntu は http のため追加設定不要。AlmaLinux と Amazon Linux は https のため、中継の CA（`/root/.ccr/ca-bundle.crt`）をコンテナに渡して `update-ca-trust` を実行する必要がある |
| 3 | masterへ直接プッシュ | 合格 | |
| 4 | `.github/workflows` のプッシュ | 合格 | 確認用 `.github/workflows/env-check.yml`（権限なし、Actionなし）を置いている |
| 5 | Actionsの結果の読み取りと手動実行 | 合格 | `gh api` で実行一覧とジョブを読み、`workflow_dispatch` を起動できた。リポジトリは public、既定ブランチは master |

## 上流の最新版（7章の再確認）

`git ls-remote --tags` とリリース添付ファイルで確認した。

| 対象 | 最新 | ハッシュ（sha256） | 署名 |
|---|---|---|---|
| ModSecurity v2 | 2.9.15 | `4fae2d684672a24541607cb0b563d88b88eb4543b88cd090345149bb47309477`（`.sha256` と一致） | 有効（`0B2BA192...149F0F6E`） |
| ModSecurity v3 | 3.0.17 | `f283b33d5c21130fd3a15c84a93a1abe12bd1949edaf44288b12af571b671a50`（`.sha256` と一致） | 有効（同上） |
| nginxコネクタ | 1.0.4 | `6bdc7570911be884c1e43aaf85046137f9fde0cfa0dd4a55b853c81c45a13313`（`.sha256` と一致） | 有効（同上） |
| CRS（4.25系） | 4.25.2（本流の最新は 4.31.0） | `a2d4b2a5bb4f397f7e40d4e22d0346350706a5f17c1cfefc09e8b9740e00d87e`（最小構成版。GitHub のアセット digest と一致） | 有効（`36006F0E...AB8A6E72`） |

7章との差:

- CRS 4.25.2 のリリースには、最小構成版のハッシュファイルがない（添付は `.tar.gz`、`.zip` とそれぞれの `.asc`）。ハッシュは GitHub のアセット digest（REST の `digest` 項目）を版の定義ファイルに記録して直接比較する。
- コネクタの `.sha256` に記載のファイル名は `ModSecurity-nginx-v1.0.4.tar.gz` で、実物と一致していた。なお GitHub のダウンロードURLは大文字小文字を区別しない。
- v2.9.15 には `.asc` のほかに `.sig` もある。

クラウド環境から上流の GitHub について:

- リリースのページと REST API は 403（セッションに指定していないリポジトリのため）。
- `git clone`、`git ls-remote`、`/releases/download/` のURLは使える。

## 15章 確認事項

| # | 結果 | 内容 |
|---|---|---|
| 1 | 合格 | 上記 6.3節のとおり |
| 2 | 可 | Amazon Linux 2023 の OS 定義（2.9.15 用、Fedora 由来）を土台に、AlmaLinux 9 で 2.9.15 をビルドできた。AlmaLinux では CRB の有効化が必要（`yajl-devel`、`lua-devel` など） |
| 3 | 可 | 同じ定義で両OSをビルドできた。差は既存の条件分岐（`%bcond yajl`、`%bcond ssdeep`）と `%{?dist}` で吸収できる。両OSの設定ファイル3つ（`mod_security.conf`、`10-mod_security.conf`、`modsecurity_localrules.conf`）は同一。ssdeep はどちらの OS 版も使っていない |
| 4 | 条件付きで可 | 版の比較では `2.9.15-1.kkhs.amzn2023` が `2.9.15-1.amzn2023.0.1` より新しい。ただし OS のリポジトリが `priority=10` のため、自前のリポジトリに優先度を付けないと OS 版が選ばれ、更新もされない。`priority=5` を付けると新規導入と OS 版からの更新の両方で自前の版が選ばれた |
| 5 | 可 | 試作した `mod_security_crs-4.25.2-1.kkhs.noarch.rpm`（OS名なし）を、両OSで新規導入と OS 版（AlmaLinux 3.3.5、Amazon Linux 4.2.0）からの更新で導入でき、`httpd -t`、起動、通常リクエスト200、攻撃リクエスト403（941xxx、942100で検知）を確認した。nginx を入れて停止した状態で、nginx のパッケージと設定は変わらなかった |
| 6 | 一致 | ModSecurity: OWASP 公式プロジェクトページ（owasp.org/www-project-modsecurity）に `0B2BA1924065B44691202A2AD286E022149F0F6E` の記載があり、keys.openpgp.org と keyserver.ubuntu.com の鍵とも一致。CRS: coreruleset.org/security.asc の鍵が `36006F0E0BA167832158821138EEACA1AB8A6E72` で、鍵サーバとも一致。どちらも RSA 4096、期限なし |
| 7 | 方法のみ調査 | 下記「回帰テストの条件」を参照。この仮想マシンでの事前実行は、外部ツールの取得と実行が許可されず行っていない。フェーズ2と3で実施する |
| 8 | 決定 | 下記「ライセンス」を参照 |
| 9 | 支障なし | 自社サーバ向けの配布で商用利用ではないため、規約上の支障はない（依頼者の判断）。詳細は下記「GitHub Pages」 |
| 10 | 仮定 | Ubuntu 24.04 の配布元では nginx `1.24.0-2ubuntu7.21`、`nginx-abi-1.24.0-1`。実サーバの版は依頼者の確認待ち（OS標準と仮定） |

### OS側の現行パッケージ

| OS | パッケージ | 版 |
|---|---|---|
| AlmaLinux 9.9 | httpd / mod_security / mod_security_crs / nginx | 2.4.62-13.el9_8.9 / 2.9.6-4.el9 / 3.3.5-3.el9_7 / 1.20.1 |
| Amazon Linux 2023 | httpd / mod_security / mod_security_crs / nginx | 2.4.71-1.amzn2023.0.1 / 2.9.15-1.amzn2023.0.1 / 4.2.0-1.amzn2023.0.3 / 1.30.7 |
| Ubuntu 24.04 | apache2 / libapache2-mod-security2 / libmodsecurity3t64 / libnginx-mod-http-modsecurity / modsecurity-crs / nginx | 2.4.58-1ubuntu8.20 / 2.9.7-1build3 / 3.0.12-1.1build2 / 1.0.3-1build3 / 3.3.5-2 / 1.24.0-2ubuntu7.21 |

### OS定義のパッチ（フェーズ2、3で1件ずつ確認する）

- Amazon Linux 2023 `mod_security` 2.9.15: `modsecurity-2.9.3-apulibs.patch`、`mod_security-2.9.3-remote-rules-timeout.patch`、`mod_security-2.9.7-send_error_bucket.patch`、`mod_security-2.9.7-pipedlogs.patch`
- AlmaLinux 9 `mod_security` 2.9.6: 上記の apulibs、remote-rules-timeout のほか、`lua-54`、`move-log-opening`（パイプのログ。pipedlogs と同じ問題）、CVE-2025-47947、CVE-2025-48866（2.9.10 で上流修正済み）
- OS版CRS: AlmaLinux 3.3.5 はルール変更のパッチ3件、Amazon Linux 4.2.0 は CVE のパッチ2件。PKG-7（無改変）のため、自前の版ではどれも当てない
- Ubuntu: `modsecurity-apache` は `debian_log_dir.patch`、`improve_defaults.patch`。`modsecurity` は `disable-network-dependent-tests.patch`、`ftbfs_1034760.patch`。`modsecurity-crs` は `fix_paths`

### 回帰テストの条件（CRS 4.25.2 公式CI）

- ワークフロー: `.github/workflows/test.yml`。対象は `modsec2-apache` と `modsec3-nginx`
- ツール: go-ftw 2.1.0（`ftw check` の後に `ftw run --overrides ... --show-failures-only`）
- 補助サーバ: `ghcr.io/coreruleset/albedo:0.3.0`（digest 固定）
- 公式のWAFイメージ: `owasp/modsecurity-crs:apache` と `owasp/modsecurity-crs:nginx`（digest 固定、nginx は libmodsecurity 3.0.16）
- 主な条件: `MODSEC_RULE_ENGINE=DetectionOnly`、`BLOCKING_PARANOIA=4`、`CRS_ENABLE_TEST_MARKER=1`、応答本文の検査あり、`tx.crs_xml_attr_inspect=1`、ポート8080、エラーログで判定
- 「既知の差分」: `tests/regression/httpd-overrides.yaml`（2件）、`tests/regression/nginx-overrides.yaml`（24件）。テストは320ファイル
- 自前のパッケージで同じ条件にするには、公式イメージの設定テンプレートと同じ値を、OS標準の Apache または nginx に与える設定が要る（フェーズ2、3で作る）

### ライセンス

- 上流: ModSecurity v2、v3、コネクタ、CRS はいずれも Apache-2.0
- RHEL系の定義: Fedora 由来（AlmaLinux、Amazon Linux とも。Amazon Linux の changelog に Fedora 42 の定義を取り込んだ記録がある）
  - spec ファイルは MIT として扱う。FPCA は「Code」に RPM の spec ファイルを含め、ライセンスの明示がない Code の既定のライセンスを MIT License と定めている（FAQ でも spec ファイルが対象と明記）
  - 既定の MIT が及ぶのは Fedora の貢献者が書いた部分だけ。定義に含まれるパッチは上流のコードの修正のため、上流のライセンス（ModSecurity は Apache-2.0）に従う
  - Amazon Linux が独自に加えた部分（`_trivial`、`_buildid` の定義、ssdeep の条件）は、自前の定義では除くか書き換える
  - spec の `License:` 欄は成果物のライセンスを示し、spec 自体のライセンスではない
  - 具体的な表記は DOC-10 としてフェーズ3と5で行う
  - FPCA: https://docs.fedoraproject.org/en-US/legal/fpca/
  - `License:` 欄の意味: https://docs.fedoraproject.org/en-US/legal/license-field/
  - Fedora の `mod_security` の定義: https://src.fedoraproject.org/rpms/mod_security
  - Amazon Linux 2023 の定義は公開の git がなく、配布元の SRPM（`mod_security-2.9.15-1.amzn2023.0.1.src.rpm`）から取り出した
- Ubuntu のエンジンの deb は、Ubuntu の定義（`debian/` 一式）を土台にするため、その `debian/copyright` も一緒に含まれる。土台にした定義のライセンス（`Files: debian/*`）は次のとおり
  - `modsecurity-apache`: ASLv2
  - `modsecurity`（v3）: Apache-2.0
  - `libnginx-mod-http-modsecurity`: Apache
- CRS 4.x 用の deb の定義は存在しない（Ubuntu の配布元の最新は 3.3.9、Debian は 13 でも 3.3.7）。RHEL系の Amazon Linux 4.2.0 用の定義に相当する土台が deb にはない
- 3.3 と 4 では `crs-setup.conf` の書式と変数名が異なる。3.3 の定義どおり設定ファイルを引き継ぐと、利用者が書き換えた 3.3 用の設定が残り、CRS 4 の読み込みが壊れる
- CRS の deb は Ubuntu の定義を使わずに書く（決定）。3系の定義は参照しない。Ubuntu の Apache 用モジュール（エンジンの deb）の設定が `/usr/share/modsecurity-crs/*.load` を読み込むため、この接点に合わせる。OS 版 3.3.5 からの更新の挙動は TST-3 で確認する
- PKG-8 は、検証済みの最小構成版を1回展開し、同じ展開物から rpm と deb を作る手順で満たす
- 3.3 からの移行（DOC-4）: 利用者が `crs-setup.conf` を書き換えている場合、rpm は古い方を残して `.rpmnew` を作り、deb は差し替えを尋ねる。両OSとも移行手順で扱う。フェーズ1の更新テストは書き換えのない状態で通った

### GitHub Pages

GitHub の公式文書（Pages の制限、追加機能の利用規約の Pages の節）による。

- 制限: サイト1GB、帯域は月100GB（緩い上限）、デプロイは10分でタイムアウト。Actions で公開する場合は時間あたりのビルド回数の上限がかからない
- 禁止: オンラインビジネスや電子商取引、商用 SaaS の無料ホスティングとしての利用
- 位置付け: 「個人や組織のプロジェクトの紹介が主目的」で、「帯域を多く使う用途には適さない場合がある」
- パッケージリポジトリの配布について、許可も禁止も書かれていない
- 見込み: 版を3つ残しても数十MBで、自社サーバ向けの少ない通信量のため上限内に収まる。商用の取引やSaaSには当たらないと考えるが、これは解釈であり公式の見解ではない。不明点は GitHub Support に問い合わせられる
- GitHub は `github.io` のサブドメインを回収する権利を持つ。REL-5（独自ドメインに移せる構成）はこの対策にもなる

## 設計への影響

1. 自前リポジトリの定義に優先度を入れる。dnf は `priority=5`（OS は 10 または既定の99）。apt も同様に pin を入れる。DOC-2 と TST-9 はこの設定込みで書く、試験する
2. `mod_security` の共通定義は Amazon Linux 2023 の定義（Fedora 由来、2.9.15用）を土台にする。AlmaLinux の定義は 2.9.6 用で古い。AlmaLinux 用のビルドでは CRB を有効にする
3. CRS の rpm は OS の定義の配置（`/etc/httpd/modsecurity.d/`、`/usr/share/mod_modsecurity_crs/`）に、`plugins/` を加える。OS版の定義はプラグインの読み込みに対応していないため、読み込み順の設計が要る（フェーズ3）
4. OS版の `mod_security.conf` は `SecRuleEngine On`（遮断）。PKG-12 のとおり変更しないため、DOC-3 の「検知のみの設定を先に置く」手順が必須
5. ビルドとテストのスクリプトは、中継の CA があればコンテナへ渡す（クラウド環境用）。GitHub Actions では不要。BLD-9 の同一スクリプトはこの分岐を持つ
6. コンテナイメージは公式ミラー（`public.ecr.aws`）から取得し、Docker Hub の取得制限を避ける
7. 上流の検知（CI-1）は、Actions では REST、クラウド環境では `git ls-remote` を使う。CRS のハッシュは GitHub のアセット digest から取る
8. RHEL系の `debuginfo`、`debugsource` は配信サイトに置かない（PKG-13）
9. mlogc（監査ログの転送プログラム）は OS の標準どおりに扱う。Ubuntu では `libapache2-mod-security2` に `/usr/bin/mlogc` が含まれる。RHEL系では OS と同じく別パッケージ `mod_security-mlogc` を作って配信する（両OSとも OS の標準リポジトリで配布されており、`mod_security` を入れても一緒には入らない）。転送の設定はせず、使わない
10. 回帰テストは `scripts/regression-test.sh` 1本にまとめる。go-ftw の取得、版の定義ファイルに記録したハッシュでの検証、実行までを中で行う。このスクリプトだけを `.claude/settings.json` の `permissions.allow` で許可している（`Bash(./scripts/regression-test.sh *)`）。必ず `./scripts/regression-test.sh` の形で呼び出す

## 未解決事項

- 回帰テストの事前実行（フェーズ2、3で実施）

## 準備用スクリプト

クラウド環境に登録済み（新しく始めるセッションから反映される）。内容は次のとおり。

```bash
#!/bin/bash
set -e
if ! docker info >/dev/null 2>&1; then
  (dockerd >/var/log/dockerd.log 2>&1 &)
  for i in $(seq 1 30); do docker info >/dev/null 2>&1 && break; sleep 1; done
fi
docker pull -q public.ecr.aws/docker/library/ubuntu:24.04
docker pull -q public.ecr.aws/docker/library/almalinux:9
docker pull -q public.ecr.aws/amazonlinux/amazonlinux:2023
docker tag public.ecr.aws/docker/library/ubuntu:24.04 ubuntu:24.04
docker tag public.ecr.aws/docker/library/almalinux:9 almalinux:9
docker tag public.ecr.aws/amazonlinux/amazonlinux:2023 amazonlinux:2023
```

## 次に行う作業

- 依頼者の指示を受けて、フェーズ2（Ubuntu の deb）に着手する
