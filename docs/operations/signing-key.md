# 署名鍵の生成と登録

配信するパッケージとリポジトリに署名する鍵（1本）を生成し、GitHub に登録する手順です。公開に必要な GitHub の設定（Pages の有効化、master の保護、公開の有効化）も含みます。依頼者が行います。

秘密鍵は、GitHub の承認付きの実行環境 `github-pages` のシークレットにだけ置きます。リポジトリ全体のシークレット、クラウド環境の環境変数、リポジトリのファイルには置きません。

## 鍵の仕様

| 項目 | 値 |
|---|---|
| 表示名 | `modsecurity-packages (kakehashi-inc)`（メールアドレスは入れない） |
| 方式 | RSA 4096ビット |
| 用途 | 署名 |
| 有効期限 | 2年 |

## 1. 鍵を生成して書き出す

信頼できる手元の端末で、このリポジトリを取得して実行します。クラウド環境の仮想マシンでは行いません。GnuPG 2.2 以降が必要です。

```bash
./scripts/generate-signing-key.sh ~/modsecurity-packages-key
```

途中でパスフレーズの入力を求められます。設定した場合は、2章でシークレット `SIGNING_KEY_PASSPHRASE` に登録します。

最後に指紋と有効期限が表示され、指定したディレクトリに次の3つが書き出されます。

| ファイル | 内容 | 扱い |
|---|---|---|
| `modsecurity-packages-private.asc` | 秘密鍵 | 2章でシークレットに登録し、オフラインの安全な場所に保管する |
| `modsecurity-packages.asc` | 公開鍵 | 3章でリポジトリに置く |
| `revocation.asc` | 失効証明書 | オフラインの安全な場所に保管する（5章で使う） |

パスフレーズも、秘密鍵と同じく安全な場所に保管します。

## 2. GitHub に登録する

1. リポジトリの Settings から Pages を開き、Source を「GitHub Actions」にします。これで実行環境 `github-pages` が作られます。
2. Settings の Environments から `github-pages` を開き、次を設定します。
   - Required reviewers: 公開を承認する人
   - Deployment branches and tags: `master` だけを許可
   - Environment secrets:
     - `SIGNING_KEY`: `modsecurity-packages-private.asc` の内容
     - `SIGNING_KEY_PASSPHRASE`: パスフレーズ（設定した場合だけ）
3. Settings の Rules から、`master` を対象にしたルールを作り、強制プッシュ（Block force pushes）と削除（Restrict deletions）を禁止します。直接プッシュは禁止しません。

4. Settings の Secrets and variables から Actions を開き、Variables タブでリポジトリ変数 `PUBLISH_ENABLED` を値 `true` で作ります。これを作るまで、公開のジョブは動きません。1から3が済む前に公開のジョブが動き、保護のない実行環境が作られるのを防ぐためです。

登録とオフラインの保管が済んだら、手元に残った `modsecurity-packages-private.asc` を削除します。

```bash
shred -u ~/modsecurity-packages-key/modsecurity-packages-private.asc
```

## 3. 公開鍵をリポジトリに置く

`modsecurity-packages.asc`（公開鍵）を、このリポジトリの `keys/modsecurity-packages.asc` としてコミットします。配信サイトにも同じものが載りますが、指紋を照合するための控えとして残します。この作業はエージェントに依頼してもかまいません（公開鍵のファイルを渡してください）。

## 4. 期限前の更新

有効期限の1か月前までに、保管している秘密鍵で期限を延ばします。鍵（指紋）は変わりません。信頼できる手元の端末で行います。

```bash
export GNUPGHOME=$(mktemp -d)
```

```bash
gpg --import modsecurity-packages-private.asc
```

```bash
gpg --quick-set-expire <指紋> 2y
```

```bash
gpg --armor --export-secret-keys <指紋> > modsecurity-packages-private.asc
```

```bash
gpg --armor --export <指紋> > modsecurity-packages.asc
```

1. シークレット `SIGNING_KEY` を新しい `modsecurity-packages-private.asc` の内容で上書きします。
2. `keys/modsecurity-packages.asc` を更新し、公開を1回実行します。配信サイトの公開鍵が新しい期限のものになります。
3. 各サーバで公開鍵を取り込み直します（[更新と切り戻し](../install/update-and-rollback.md) を参照）。

期限が切れると、各サーバで更新ができなくなります。

## 5. 鍵が漏えいした場合

1. 保管している失効証明書（`revocation.asc`）を公開鍵と一緒に取り込み、失効した公開鍵を `keys/modsecurity-packages.asc` に置いて公開します。
2. 新しい鍵を1章から作り直し、シークレットを入れ替えて公開します。
3. 各サーバで、古い鍵を削除して新しい公開鍵を取り込みます。
