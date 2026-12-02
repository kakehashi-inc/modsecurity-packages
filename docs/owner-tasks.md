# 依頼者の作業

このリポジトリの運用のうち、依頼者が行う作業の一覧です。GitHub の管理設定と秘密鍵は、エージェントには扱えないため、依頼者が行います。

## 1. 公開を始めるまで（1回だけ。完了）

上から順に行います。すべて完了し、初回の公開と、配信サイトからの導入の確認まで済んでいます。

| 順 | 作業 | 手順 |
|---|---|---|
| 1 | 署名鍵を生成し、秘密鍵、パスフレーズ、失効証明書をオフラインで保管する | [operations/signing-key.md](operations/signing-key.md) の1章 |
| 2 | Pages を有効にする（Source は GitHub Actions） | [operations/signing-key.md](operations/signing-key.md) の2章 |
| 3 | 実行環境 `github-pages` に、承認者、`master` だけの制限、シークレット（`SIGNING_KEY`、必要なら `SIGNING_KEY_PASSPHRASE`）を設定する | [operations/signing-key.md](operations/signing-key.md) の2章 |
| 4 | `master` の強制プッシュと削除を禁止する（直接プッシュは許可したまま） | [operations/signing-key.md](operations/signing-key.md) の2章 |
| 5 | リポジトリ変数 `PUBLISH_ENABLED` を `true` にする | [operations/signing-key.md](operations/signing-key.md) の2章 |
| 6 | 公開鍵（`modsecurity-packages.asc`）をエージェントに渡す。エージェントが `keys/modsecurity-packages.asc` に置き、`build` を実行して承認待ちまで進むことを確かめる | [operations/signing-key.md](operations/signing-key.md) の3章 |
| 7 | 承認待ちの `build` で、公開を承認する | [operations/publishing.md](operations/publishing.md) の2章 |
| 8 | 公開の後、エージェントに、配信サイトから署名の検証を有効にして導入できるかの確認を依頼する | |

## 2. 検証サーバでの確認（1回だけ）

| 作業 | 手順 |
|---|---|
| 回帰テストの既知の不一致を、基準として認めるか確認する | [development/regression-tests.md](development/regression-tests.md) の3章 |
| 各組み合わせの検証サーバに導入し、確認する。AlmaLinux 9 の nginx は、SELinux が有効な状態で動くことも確認する | [verification/](verification/) の各 OS の手順 |
| 確認した版を本番サーバに適用する | [install/update-and-rollback.md](install/update-and-rollback.md) の3章 |

## 3. 継続して行うこと

| 作業 | いつ | 手順 |
|---|---|---|
| 公開を承認する | 上流の新しい版や nginx の更新で、`build` が承認待ちになったとき（GitHub から通知が来る） | [operations/publishing.md](operations/publishing.md) の2章 |
| 検証サーバで確認してから本番サーバへ適用する | 公開の後 | [install/update-and-rollback.md](install/update-and-rollback.md) |
| nginx を更新する | このリポジトリのコネクタの新しい版が公開されてから、コネクタと一緒に | 各 OS の nginx の導入手順の「nginx の更新との関係」 |
| 失敗した実行への対応をエージェントに依頼する | `build` や `check-upstream` が失敗したとき（GitHub から通知が来る） | [operations/troubleshooting.md](operations/troubleshooting.md) |
| 定期の検知の cron の行を書き換える | エージェントが `.github/workflows/check-upstream.yml` を変更したと知らせてきたとき | GitHub の画面で cron の行（`- cron:` の1行）の分を少し変えてコミットする（例: `'43 1,7,13,19 * * *'` を `'41 1,7,13,19 * * *'` に。毎時0分の前後は避ける）。定期実行は、このファイルを最後に変えた利用者として動くため、エージェントが最後に変えたままだと起動しない |
| 署名鍵の有効期限を延ばす | 期限の1か月前まで（期限は鍵を生成したときに表示される） | [operations/signing-key.md](operations/signing-key.md) の4章 |
