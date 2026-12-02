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

## 2. セッションが行う手順

1. `master` を最新にする（`git checkout master && git pull --ff-only origin master`）。
2. Docker が動いていなければ起動する（`docker info >/dev/null 2>&1 || (dockerd >/tmp/dockerd.log 2>&1 &)`、起動を待つ）。
3. `./scripts/check-upstream.sh` を実行する。最後の行が結果（`changed=true` か `changed=false`）。
4. 結果で次のとおりにする。

| 結果 | 行うこと | 通知 |
|---|---|---|
| `changed=false` | 何もせずに終わる | しない |
| `changed=true` | `versions.env` と `docs/versions.md` だけをコミットし、`master` にプッシュする。コミットメッセージは1行目を `Update upstream versions` とし、本文にスクリプトの出力のうち `->` を含む行を入れる。末尾は `Co-Authored-By: Claude <noreply@anthropic.com>` の1行だけにし、セッションの URL は入れない | しない（プッシュで `build` が動き、結果と公開の承認待ちを GitHub が通知する） |
| スクリプトやプッシュが失敗した | 作業ツリーの変更を捨てて終わる（`git checkout -- .`） | Claude の通知で、失敗した手順と、エラーの要点を1行で送る |

5. この手順以外の作業はしない。`docs/status.md` も更新しない。

## 3. 依頼者が見るところ

| 知りたいこと | 見るところ |
|---|---|
| 更新があったか | GitHub Mobile の `build` の通知と、公開の承認の依頼 |
| 検知が失敗したか | Claude の通知 |
| 検知が動いているか | Claude のアプリの、検知専用のセッションの最後の実行 |

## 4. 手動で実行する

検知専用のセッションに「上流の定期の検知を、手順どおりに1回実行してください」と送ります。

## 5. スケジュール実行の変更

スケジュール実行の時刻の変更、停止、削除は、Claude のアプリのスケジュール実行の一覧（題名「modsecurity-packages 上流の定期の検知」）で行うか、エージェントに依頼します。
