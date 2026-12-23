# 上流の定期の検知

上流の新しいリリースと、各 OS の nginx の版の変化の検知は、Claude のスケジュール実行で、毎日1回（日本時間 8:37）行います。実行は毎回、検知専用の1つのクラウドのセッション（題名「modsecurity-packages 上流の定期の検知」）で行い、履歴はそのセッションに積まれます。

## 1. 検知の対象

| 対象 | 追う範囲 |
|---|---|
| ModSecurity v2 | 2.9 系 |
| ModSecurity v3 | 3.0 系 |
| nginx 用コネクタ | 1 系 |
| CRS | 4.25 系 |
| 各 OS の nginx の版 | Ubuntu 24.04、AlmaLinux 9、Amazon Linux 2023 の標準の nginx |

上流の新しい版は、署名と SHA-256 の両方を検証できたものだけを採用します。

nginx の版は、検知のたびに各 OS の最新のコンテナイメージを公式ミラーから取得して調べます。Amazon Linux 2023 は、イメージの版に固定されたリポジトリではなく、最新のリリースのリポジトリを見ます（ビルドとテストも同じです）。Docker が使えない、イメージを取得できない、nginx の版を読み取れない場合は、「変更なし」とせずに失敗として終わります。

## 2. セッションが行う手順

1. `master` を最新にする（`git checkout master && git pull --ff-only origin master`）。
2. Docker が動いていなければ起動する（`./scripts/start-docker.sh`）。
3. `./scripts/check-upstream.sh` を実行する。正常に終わったときの最後の行が結果（`changed=true` か `changed=false`）。エラーで終わったときは結果の行が出ない。`TEST_SETTINGS:` の行は、公式のテスト環境が加えているルールが、こちらの回帰テストの設定にないことを示す。
4. 結果で次のとおりにする。

| 結果 | 行うこと | 通知 |
|---|---|---|
| `changed=false` | 何もせずに終わる | しない |
| `changed=true` | `versions.env` と `docs/versions.md` だけをコミットし、`master` にプッシュする。コミットメッセージは1行目を `Update upstream versions` とし、本文にスクリプトの出力のうち `->` を含む行を入れる。末尾は `Co-Authored-By: Claude <noreply@anthropic.com>` の1行だけにし、セッションの URL は入れない。`TEST_SETTINGS:` の行があれば、コミットの前に、そのルールを公式の `tests/docker-compose.yml` のとおり `tests/regression/crs-setup-append.conf` に加え、一緒にコミットする。その後、3章のとおり `build` の結果を確認する | しない（公開の承認待ちと `build` の失敗は GitHub が通知する。3章で止まる場合だけ Claude の通知を送る） |
| 1から4のどれかが失敗した | 接続先の一時的な障害（5xx、時間切れ、認証サービスの不調など）なら、時間を空けて3回まで再試行する。それでも失敗したら、作業ツリーの変更を捨てて終わる（`git checkout -- .`） | Claude の通知で、失敗した手順と、エラーの要点を1行で送る |

5. この手順（3章を含む）以外の作業はしない。`docs/status.md` も更新しない。

## 3. `build` の結果の確認と、失敗したときの対応

プッシュした日は、そのコミットの `build` が、公開の承認待ち（`waiting`）になるか終わる（`completed`）まで確認します。

| `build` の結果 | 行うこと |
|---|---|
| 公開の承認待ち、または成功 | 何もせずに終わる |
| 一時的な障害で失敗した（ネットワーク、取得先、ランナーの不調。ログでテストやビルドの不合格がないことを確認する） | 失敗したジョブだけを再実行し（`gh api -X POST repos/kakehashi-inc/modsecurity-packages/actions/runs/<実行の ID>/rerun-failed-jobs`）、もう一度結果を確認する。1つの `build` につき1回だけとする。再び失敗したら、通知して止まる |
| 回帰テスト（`regression`）だけが失敗した | 下の手順で原因を調べる |
| それ以外の失敗 | 直さずに、通知して止まる |

回帰テストの失敗は、次の手順で対応します。

1. 失敗したジョブのログの `New failures` で、テストの ID を確認する。
2. `CRS_TESTS_COMMIT` の CRS のテストの定義と、公式のテスト環境の設定（`tests/docker-compose.yml`）を調べ、`tests/regression/crs-setup-append.conf` と比べる。
3. 原因が公式のテスト環境との設定の差だと確認できたら、`tests/regression/crs-setup-append.conf` を公式に合わせて直す。
4. 失敗した `build` の成果物 `packages-*` を `work/out` に展開し、テスト用のサイトを作り（[design.md](../development/design.md) の3章）、`./scripts/regression-test.sh <組み合わせ>` を6つの組み合わせすべてで実行する。
5. すべて合格したら、`tests/regression/crs-setup-append.conf` だけをコミットして `master` にプッシュし、もう一度 `build` の結果を確認する。コミットメッセージの末尾は2章と同じにする。直してプッシュするのは、1回の検知につき1回だけとする。

次の場合は、変更をプッシュせずに作業ツリーの変更を捨て、Claude の通知で失敗の内容を1行で送り、原因と対応の案をセッションに書いて止まります。

- 基準（`tests/regression/baseline/`）や実行の除外（`tests/regression/exclude/`）への追加など、失敗を許容する変更が必要なとき
- `tests/regression/crs-setup-append.conf` 以外の変更が必要なとき
- パッケージの不具合が疑われるとき
- 原因を特定できないとき
- 直した後の `build` も失敗したとき

公開の承認は、依頼者が行います。

## 4. 依頼者が見るところ

| 知りたいこと | 見るところ |
|---|---|
| 更新があったか | GitHub Mobile の `build` の通知と、公開の承認の依頼 |
| 検知が失敗したか、`build` の失敗に依頼者の判断が必要か | Claude の通知と、検知専用のセッション |
| 検知が動いているか | Claude のアプリの、検知専用のセッションの最後の実行 |

## 5. 手動で実行する

検知専用のセッションに「上流の定期の検知を、手順どおりに1回実行してください」と送ります。

## 6. スケジュール実行の変更

スケジュール実行の時刻の変更、停止、削除は、Claude のアプリのスケジュール実行の一覧（題名「modsecurity-packages 上流の定期の検知」）で行うか、エージェントに依頼します。
