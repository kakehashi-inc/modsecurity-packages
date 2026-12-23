# modsecurity-packages 作業規約

このリポジトリは、ModSecurity と OWASP CRS を、AlmaLinux 9、Amazon Linux 2023、Ubuntu 24.04 の OS 標準の Apache と nginx 向けにビルドし、テスト、署名、配信する。OS 別の導入と設定の文書も管理する。Apache と nginx の本体は扱わない。

## 最初に読むファイル

- 現在の状態と決まっていること: `docs/status.md`
- 構成、スクリプト、手元での実行方法: `docs/development/design.md`
- 依頼者の作業: `docs/owner-tasks.md`

セッションは毎回新しい仮想マシンで始まり、前回の記憶を持たない。作業の前提と現在の状態は上のファイルから読み取り、作業の区切りごとに `docs/status.md` を現在の内容へ更新する。

## ブランチとコミット

- 変更は `master` へ直接コミットしてプッシュする。プルリクエストと作業用ブランチは作らない。
- 区切りごとにコミットしてプッシュする。プッシュしていない作業は仮想マシンの回収で失われる。
- コミットメッセージにセッションの URL を含めない（`.claude/settings.json` で設定済み）。

## してはいけないこと

- 秘密鍵やトークンの値を扱う、表示する
- クラウド環境の環境変数に秘密情報を置くよう求める
- リポジトリの管理設定を変更する
- 公開の承認を自分で通す
- 強制プッシュや履歴の書き換えをする
- 判断が必要な点を推測で進める（報告して止まる）

## 共通規約

- 文書は日本語で書く。
- 文書とコードコメントは現在の内容だけを書き、変更履歴は書かない。
- コードとコメントに、絵文字や環境依存文字を使わない。
- 文書の版の記載は、`versions.env`（と生成した `docs/versions.md`）と一致させる。
- 公開される場所に、メールアドレス、非公開のリポジトリ名、セッションの URL を書かない。
- 依頼者への報告では、要件や作業の番号ではなく、内容を言葉で書く。

## リポジトリの構成とスクリプト

- 版は `versions.env` だけで定義する。変えたら `scripts/gen-versions-doc.sh` で `docs/versions.md` を作り直し、両方をコミットする。
- パッケージの定義を変えたら、該当する `*_BUILD` を上げる。公開済みの同じ版のファイルは置き換わらない。
- 回帰テストは必ず `./scripts/regression-test.sh <組み合わせ>` の形で呼び出す（`.claude/settings.json` の許可ルールに合わせるため）。
- 作業用の出力は `work/`（git の管理外）に置く。
- 上流の定期の検知は、Claude のスケジュール実行で、検知専用のセッションが行う。手順は `docs/operations/upstream-check.md`。そのセッションは、手順以外の作業をしない。

## クラウド環境での注意

- 上流のソースはリリース添付ファイルか `git clone` で取得する。`/archive/` や `codeload.github.com` の URL は使わない。
- git のタグはプッシュできない。リリースの識別にタグを使わない。
- GitHub の操作は REST（`gh api`）を使う。`gh pr` と `gh issue` は使えない。
- OS の確認は仮想マシン内のコンテナ（`ubuntu:24.04`、`almalinux:9`、`amazonlinux:2023`）で行う。
- 準備用スクリプトが Docker を起動し、イメージを公式ミラーから取得する。動いていなければ `./scripts/start-docker.sh` で起動する。
- 上流の GitHub のリリースのページと API は使えない（403）。`git ls-remote` と `/releases/download/` の URL は使える。
- コンテナから https の配布元に届くには中継の CA が要る。`scripts/lib/common.sh` が自動でコンテナに渡す。
