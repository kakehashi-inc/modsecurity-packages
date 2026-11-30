# Ubuntu 24.04（nginx）

Ubuntu 24.04 の OS 標準の nginx に、このリポジトリの ModSecurity v3（`libmodsecurity3t64`）、nginx 用コネクタ（`libnginx-mod-http-modsecurity`）、`modsecurity-crs` を導入する手順です。コマンドはすべて root で実行します。

配布している版は [../versions.md](../versions.md) を参照してください。

## 1. リポジトリの登録

[ubuntu-apache.md の1章](ubuntu-apache.md#1-リポジトリの登録) と同じです。公開鍵、リポジトリの定義、自前の版を優先させる設定の3つを置き、`apt update` を実行します。

確認:

```bash
apt-cache policy libnginx-mod-http-modsecurity libmodsecurity3t64 modsecurity-crs
```

3つとも `Candidate:` が `+kkhs` を含む版であることを確認します。

コネクタは、Ubuntu の nginx が提供する `nginx-abi-*` に依存します。OS の nginx の更新でこの値が変わると、このリポジトリで再ビルドした版が出るまでコネクタは入れられません（nginx の更新も保留されます）。

## 2. 導入（新規）

```bash
apt install libnginx-mod-http-modsecurity modsecurity-crs
```

モジュールは `/etc/nginx/modules-enabled/50-mod-http-modsecurity.conf` で自動的に読み込まれます。エンジンの設定 `/etc/nginx/modsecurity.conf` は `SecRuleEngine DetectionOnly`（検知のみ）です。

### 2.1 CRS を読み込む

`/etc/nginx/modsecurity_includes.conf` の CRS の行を有効にします。

```bash
sed -i 's|^#include /usr/share/modsecurity-crs/owasp-crs.load|include /usr/share/modsecurity-crs/owasp-crs.load|' /etc/nginx/modsecurity_includes.conf
```

有効にした後の内容は次のとおりです。

```text
include modsecurity.conf
include /usr/share/modsecurity-crs/owasp-crs.load
```

### 2.2 サーバ設定で有効にする

対象の `server` ブロックに、次の2行を加えます。

```nginx
server {
    ...
    modsecurity on;
    modsecurity_rules_file /etc/nginx/modsecurity_includes.conf;
    ...
}
```

`/etc/nginx/sites-available/default-modsecurity.conf` に記入例があります。

### 2.3 検知をエラーログに出す

nginx のエラーログは、既定では `error` 以上だけを記録します。コネクタは検知を `info` の段階で記録するため、検知のみのときの検知は記録されません（遮断は `error` で記録されます）。検知をエラーログで見るには、`http` または `server` ブロックの `error_log` の段階を `info` にします。

```nginx
error_log /var/log/nginx/error.log info;
```

`info` にすると、nginx 自身の情報の記録も増えます。

監査ログ（`/var/log/nginx/modsec_audit.log`）には、段階の設定にかかわらず記録されます。

```bash
nginx -t
```

```bash
systemctl restart nginx
```

動作の確認は [../verification/ubuntu-nginx.md](../verification/ubuntu-nginx.md) を参照してください。

## 3. 既存環境からの移行

OS の `libmodsecurity3t64`（3.0.12）、`libnginx-mod-http-modsecurity`（1.0.3）、`modsecurity-crs`（CRS 3.3 系）が入っているサーバの手順です。

OS のライブラリ 3.0.12 では CRS 4 を読み込めません。ライブラリ、コネクタ、CRS の3つを同じ操作で更新します。このリポジトリの `modsecurity-crs` は、古いライブラリと一緒には入らないよう依存関係を設定しています。

### 3.1 遮断で動いている場合は、先に検知のみにする

```bash
sed -i 's/^SecRuleEngine On/SecRuleEngine DetectionOnly/' /etc/nginx/modsecurity.conf
```

```bash
nginx -t && systemctl reload nginx
```

### 3.2 設定の控えを取る

```bash
tar czf /root/modsecurity-backup-$(date +%Y%m%d).tar.gz /etc/nginx /etc/modsecurity
```

### 3.3 リポジトリを登録して更新する

1章のとおりリポジトリを登録してから、更新します。

```bash
apt install libnginx-mod-http-modsecurity libmodsecurity3t64 libmodsecurity-dev modsecurity-crs
```

設定ファイルを書き換えていた場合は、置き換えるかを尋ねられます。

| ファイル | 答え |
|---|---|
| `/etc/modsecurity/crs/crs-setup.conf` | 新しい版を入れる（`Y`）。CRS 3.3 と 4 では書式と変数名が違います |
| `/etc/modsecurity/crs/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf`、`RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf` | 書き換えた版を残す（`N`）。内容は 3.4 で確認します |
| `/etc/nginx/modsecurity.conf`、`/etc/nginx/modsecurity_includes.conf` | 書き換えた版を残す（`N`） |

### 3.4 CRS 3.3 の設定を CRS 4 に移す

1. 控えの古い `crs-setup.conf` で変えていた設定を、CRS 4 の書式で `/etc/modsecurity/crs/plugins/site-config.conf` に書きます（4章）。
2. 除外ルールが CRS 4 で廃止や番号変更になったルールを参照していないか確認し、4章の置き場所へ移すことを勧めます。
3. `modsecurity_includes.conf` の CRS の読み込みを、`include /usr/share/modsecurity-crs/owasp-crs.load` の1行だけにします。OS の CRS 3.3 の `owasp-crs.load` は ModSecurity v3 で読めない `IncludeOptional` を含むため、`crs-setup.conf` や `rules/*.conf` を直接読み込む行を書いていた場合は、削除します。残すとルールが二重に読み込まれ、`nginx -t` がエラーになります。

```bash
nginx -t && systemctl restart nginx
```

### 3.5 検知のみで様子を見てから遮断に戻す

検知のみで運用しながら、誤検知をログで確認し、必要な除外ルールを4章の置き場所に追加します。問題がなければ、遮断に戻します（4.3）。

## 4. 設定方法

### 4.1 設定ファイルと読み込みの順序

`modsecurity_rules_file` に指定した `/etc/nginx/modsecurity_includes.conf` が、次の順に読み込みます。

| 順序 | ファイル | 役割 | 管理 |
|---|---|---|---|
| 1 | `/etc/nginx/modsecurity.conf` | エンジンの設定（動作モード、本文の検査、監査ログ） | パッケージ（設定ファイル） |
| 2 | `/usr/share/modsecurity-crs/owasp-crs.load` | CRS の読み込み（以下の順） | パッケージ |
| 2-1 | `/etc/modsecurity/crs/crs-setup.conf` | CRS の基本設定 | パッケージ |
| 2-2 | `/etc/modsecurity/crs/plugins/*-config.conf` | プラグインとサイトの CRS 設定 | サイト |
| 2-3 | `/etc/modsecurity/crs/plugins/*-before.conf` | CRS より前に評価するルール | サイト |
| 2-4 | `/etc/modsecurity/crs/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf` | CRS 標準の除外ルールの置き場（前） | パッケージ |
| 2-5 | `/usr/share/modsecurity-crs/rules/*.conf` | CRS のルール本体 | パッケージ |
| 2-6 | `/etc/modsecurity/crs/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf` | CRS 標準の除外ルールの置き場（後） | パッケージ |
| 2-7 | `/etc/modsecurity/crs/plugins/*-after.conf` | CRS より後に評価するルール | サイト |

`owasp-crs.load` は Apache と共用のファイルで、`Include` だけで書いています。

### 4.2 別管理の設定を置くパス

| ファイル | 置くもの |
|---|---|
| `/etc/nginx/modsecurity.conf` | エンジンの設定と動作モード（`SecRuleEngine`） |
| `/etc/modsecurity/crs/plugins/site-config.conf` | CRS の設定（パラノイアレベル、しきい値など。`SecAction` の id 9000xx） |
| `/etc/modsecurity/crs/plugins/site-before.conf` | CRS より前に置く除外ルール（`ctl:ruleRemoveById` などの実行時の除外） |
| `/etc/modsecurity/crs/plugins/site-after.conf` | CRS より後に置く除外ルール（`SecRuleRemoveById`、`SecRuleUpdateTargetById` など） |

`/etc/nginx/modsecurity.conf` はパッケージの設定ファイルです。書き換えた場合、更新時に置き換えるかを尋ねられます（書き換えた版を残します）。

### 4.3 動作モードの切り替え

検知のみ:

```bash
sed -i 's/^SecRuleEngine .*/SecRuleEngine DetectionOnly/' /etc/nginx/modsecurity.conf
```

遮断:

```bash
sed -i 's/^SecRuleEngine .*/SecRuleEngine On/' /etc/nginx/modsecurity.conf
```

どちらも、反映には次を実行します。

```bash
nginx -t && systemctl reload nginx
```

### 4.4 ログ

| ファイル | 内容 |
|---|---|
| `/var/log/nginx/error.log` | 遮断。検知は `error_log` の段階を `info` 以下にしたときだけ（2.3） |
| `/var/log/nginx/modsec_audit.log` | 監査ログ（要求と応答の詳細、検知したルール） |

## 5. nginx での注意

- ModSecurity v3 は `IncludeOptional` を使えません。`Include`（`include`）で指定したファイルがないと、設定の読み込みがエラーになります。ワイルドカードで1つも一致しない場合も同じです。
- そのため、`/etc/modsecurity/crs/plugins/` の `empty-config.conf`、`empty-before.conf`、`empty-after.conf` を削除しないでください。`owasp-crs.load` のワイルドカードが常に一致するよう、パッケージが置いているファイルです。
- `REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf` と `RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf` も削除しないでください。中身を空にするのはかまいません。
- 有効にするのは、`modsecurity on;` と `modsecurity_rules_file` を書いた `server` ブロックだけです。複数の `server` ブロックで有効にする場合は、それぞれに2行を書きます。
- 設定を変えたら、`nginx -t` で確認してから反映します。ルールの数は、`nginx -t` の出力の `rules loaded inline/local/remote` で確認できます。

## 関連文書

- [更新と切り戻し](update-and-rollback.md)
- [検証サーバでの確認手順](../verification/ubuntu-nginx.md)
