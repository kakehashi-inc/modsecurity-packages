# ビルドと公開

パッケージのビルド、テスト、公開の流れと、公開の承認、手動での実行の手順です。

## 1. 仕組みの全体

| ワークフロー | 起動 | 内容 |
|---|---|---|
| `check-upstream`（`.github/workflows/check-upstream.yml`） | 6時間ごと（時刻は `check-upstream.yml` の cron の行のとおり）、手動 | 上流の新しいリリースと、各 OS の nginx の版の変化を検知し、`versions.env` と `docs/versions.md` を master にコミットして、`build` を起動する |
| `build`（`.github/workflows/build.yml`） | master への該当ファイルの変更、プルリクエスト、手動、`check-upstream` から | ビルド、導入テスト、回帰テストの後、公開の承認を待ち、承認されたら署名して配信サイトに公開する |

定期の検知の時刻は、`.github/workflows/check-upstream.yml` の cron の行（`- cron:` の行）で決まります。エージェントがこのファイルを変更したときは、依頼者が GitHub の画面で cron の行を同じ意味の別の書き方に書き換えます（`docs/owner-tasks.md` の3章）。GitHub の定期実行は、cron の行を最後に変えた利用者を実行者として動きます。エージェントのコミットは、このリポジトリに権限のない GitHub のアカウント（`claude`）として扱われるため、エージェントが変えると定期実行が起動しなくなります。

`build` のジョブは次の順に進みます。

1. `build`: Ubuntu 用、CRS（rpm と deb）、RHEL 系用を並行してビルドする
2. `install-test`: 一時的な鍵で署名したリポジトリを作り、Ubuntu と RHEL 系の導入テストを行う
3. `regression-test`: CRS の回帰テストを6つの組み合わせで行う
4. `plan`: 今回のビルドを公開済みの配信サイトと比べ、公開すると配信サイトが変わるかを判定する。変わるのは、サイトにまだないパッケージがあるとき、利用側の設定例やトップページが違うとき、公開鍵（指紋と有効期限）が違うとき
5. `publish`: 4で「変わる」と判定されたときだけ、承認を待つ。承認されると、公開済みのパッケージを取得し、新しいパッケージと合わせて本物の鍵で署名し、配信サイトに公開する

1から3がすべて合格しないと、4以降には進みません。スクリプトやテストだけを直したときなど、配信サイトが変わらない場合は、承認の依頼は来ません。プルリクエストでは4は動かず、シークレットも使いません。

## 2. 公開の承認

`build` が公開の承認待ちになると、GitHub が承認者に通知します。

1. リポジトリの Actions を開き、承認待ちの `build` の実行を開きます。
2. 1から3のジョブがすべて合格していることを確認します。必要なら、`regression-*` の成果物で回帰テストの結果を確認します。
3. 「Review deployments」を押し、`github-pages` を選んで「Approve and deploy」を押します。
4. `publish` が成功したら、配信サイトに載ったことを確認します。

```bash
curl -fsSL https://kakehashi-inc.github.io/modsecurity-packages/ubuntu/dists/noble/Release | head
```

公開した後は、[../install/update-and-rollback.md](../install/update-and-rollback.md) のとおり、検証サーバで確認してから本番サーバに適用します。

承認待ちは、常に最新の実行の1つだけです。承認せずに放置した実行は、次の実行が公開のジョブに進んだ時点で取り消されます。公開しない場合は「Reject」を押します。

## 3. 初回の公開の前に必要なこと

[signing-key.md](signing-key.md) の手順（鍵の生成、実行環境 `github-pages` の設定、Pages の有効化、master の保護、リポジトリ変数 `PUBLISH_ENABLED`）が済んでいる必要があります。済んだら、手動で `build` を実行します（4章）。

## 4. 手動で実行する

### build

1. リポジトリの Actions で `build` を選びます。
2. 「Run workflow」を押し、ブランチに `master` を選んで実行します。

配信サイトが変わらない場合は、公開に進みません。署名し直して公開し直したい場合（たとえば配信サイトを作り直したいとき）は、「Publish even when the site would not change」にチェックを入れて実行します。その場合も、公開済みと同じ版のファイルは置き換えません。

### check-upstream

同じく Actions で `check-upstream` を選び、「Run workflow」を押します。新しい版がなければ何もコミットしません。

## 5. 版の決まり方

版は `versions.env` で決まります。

| 変数 | 意味 |
|---|---|
| `*_VERSION` | 上流の版 |
| `*_SHA256` | 上流のリリースファイルの SHA-256（署名の検証と合わせて確認する） |
| `*_BUILD` | ビルド番号。`mod_security` の rpm は `<版>-<ビルド番号>.kkhs.<OS>`、`mod_security_crs` の rpm は `<版>-<ビルド番号>.kkhs`（OS の名前なし）、deb は `<版>-1+kkhs<ビルド番号>` になる |

- 上流の版が変わると、`check-upstream` がビルド番号を 1 に戻します。
- libmodsecurity の版、または Ubuntu の nginx の ABI が変わると、`check-upstream` がコネクタのビルド番号を上げます。
- パッケージの定義（`packaging/` の下）だけを変えたときは、該当する `*_BUILD` を 1 上げてから `scripts/gen-versions-doc.sh` を実行し、両方をコミットします。ビルド番号を上げないと、公開済みの同じ版のファイルは置き換わりません。

## 6. 定期実行が止まらないようにする仕組み

公開リポジトリの定期実行は、60日間活動がないと GitHub が自動で無効にします。`check-upstream` は実行のたびに自分自身を有効にし直す API を呼び、無効になるのを防ぎます。万一無効になった場合は、Actions の `check-upstream` で「Enable workflow」を押します。

## 7. 配信サイト

- URL: https://kakehashi-inc.github.io/modsecurity-packages/
- 構成: `ubuntu/`（apt）、`almalinux/9/x86_64/`（dnf）、`amazonlinux/2023/x86_64/`（dnf）、`modsecurity-packages.asc`（公開鍵）、`config/`（利用側の設定例）
- 各パッケージの新しい版を3つまで残します。デバッグ情報のパッケージは載せません。
- GitHub Pages の目安は、サイト容量1GB、帯域は月100GBです。

### 独自ドメインに移す場合

1. `.github/workflows/build.yml` の `PAGES_URL` を新しい URL にします。利用側の設定例（`config/`）の URL もこの値から作られます。
2. Settings の Pages で独自ドメインを設定します。
3. 公開を1回実行してから、各サーバのリポジトリの定義と公開鍵の URL を新しいものに替えます。
