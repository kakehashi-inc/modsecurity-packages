# 失敗したときの対応

GitHub Actions の実行と、上流の定期の検知が失敗したときの確認と対応です。`build` の失敗の通知は GitHub が標準で送るもの（メール、GitHub の通知）、定期の検知の失敗の通知は Claude の通知です。

## 1. まず確認すること

1. リポジトリの Actions で、失敗した実行を開き、失敗したジョブと手順を確認します。
2. 対応をエージェントに頼む場合は、Claude Code のクラウド環境でセッションを始め、失敗した実行の URL か実行 ID を伝えます。エージェントは `gh api` でログを読めます。

## 2. よくある失敗と対応

### 上流の定期の検知

| 症状 | 原因 | 対応 |
|---|---|---|
| 検知専用のセッションで `... found but its release files are not available or not valid yet` と出て、変更がない | 上流のタグはあるが、リリースファイルや署名がまだない | 失敗ではありません。翌日の実行で再確認されます |
| `signature verification failed` | 上流のファイルが署名と合わない、または署名鍵が替わった | 版を更新しません。上流の告知で鍵の変更を確認し、正当な変更なら、新しい鍵を公式の掲載元で確認して `keys/upstream/` と `versions.env` の指紋を更新します。確認できない場合は更新しません |
| `sha256 mismatch` | 上流の `.sha256` と実物が合わない | 版を更新しません。上流の状況を確認します |
| コミットやプッシュに失敗する | master の保護設定で直接プッシュが禁止された | master への直接プッシュを許可します（強制プッシュと削除の禁止はそのまま） |

### build

| 失敗したジョブ | 主な原因 | 対応 |
|---|---|---|
| `build ubuntu`、`build rhel` | 新しい上流の版でパッチが当たらない、ビルド依存が変わった | エージェントに依頼します。パッチを1件ずつ見直し（[../development/os-patches.md](../development/os-patches.md)）、定義を直します |
| `build crs` の `Check docs/versions.md` | `versions.env` を手で変えて、`docs/versions.md` を作り直していない | `scripts/gen-versions-doc.sh` を実行してコミットします |
| `install test` | 導入、更新、起動、検知、遮断のどれかが期待と違う | ログで `FAIL:` の行を確認し、エージェントに依頼します |
| `regression` の `New failures` | 回帰テストで、基準にない不一致が出た | 4章 |
| `regression` で `web server failed to start` | 設定の読み込みに失敗した | 成果物 `regression-*` のログを確認します |
| `publish` の `SIGNING_KEY is not set` | 実行環境 `github-pages` にシークレットがない | [signing-key.md](signing-key.md) の2章 |
| `publish` の署名の失敗 | 鍵の期限切れ、パスフレーズの誤り | [signing-key.md](signing-key.md) の4章 |
| `publish` の Pages の失敗 | Pages が有効でない、Source が GitHub Actions でない | Settings の Pages を確認します |

## 3. 失敗した実行をやり直す

原因が一時的なもの（ネットワーク、ランナーの不調）の場合は、実行の画面で「Re-run failed jobs」を押します。定期の検知でプッシュした `build` は、検知専用のセッションが1回だけ再実行します（[upstream-check.md](upstream-check.md) の3章）。定義を直した場合は、master へのコミットで `build` が自動で動きます。

## 4. 回帰テストの不一致が増えた場合

回帰テストは、`tests/regression/baseline/<組み合わせ>.txt` に記録した既知の不一致より悪化すると不合格になります。

1. 成果物 `regression-<組み合わせ>` の `<組み合わせ>.txt`（不一致の一覧）と `<組み合わせ>.json`（詳細）を確認します。
2. 原因がエンジンやパッケージの不具合なら、直すまで公開しません。
3. 原因が公式のテスト環境との設定の差なら、`tests/regression/crs-setup-append.conf` を公式に合わせて直します。定期の検知の更新で起きた場合は、検知専用のセッションが対応します（[upstream-check.md](upstream-check.md) の3章）。
4. 原因が上流の変更による正当な違い（OS の Web サーバの挙動の違いなど）なら、理由を添えて基準に追加することを依頼者が承認し、基準のファイルを更新します。

`Tests that now pass` と表示された項目は、基準から削除できます。

## 5. 定期の検知が動いていない場合

Claude のアプリで、スケジュール実行「modsecurity-packages 上流の定期の検知」が有効か、検知専用のセッションの最後の実行が止まっていないかを確認します。止まっていた場合は、エージェントに原因の確認を依頼し、[upstream-check.md](upstream-check.md) の5章のとおり手動で1回実行します。
