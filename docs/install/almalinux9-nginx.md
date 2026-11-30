# AlmaLinux 9（nginx）

AlmaLinux 9 の OS 標準の nginx に、このリポジトリの ModSecurity v3（`libmodsecurity`）、nginx 用コネクタ（`nginx-mod-modsecurity`）、nginx 用の CRS（`mod_security_crs-nginx`）を導入する手順です。nginx が稼働しているサーバが対象です。コマンドはすべて root で実行します。

nginx が入っていても起動していないサーバには、nginx 用は入れず、Apache 用だけを入れます（[almalinux9-apache.md](almalinux9-apache.md)）。

配布している版は [../versions.md](../versions.md) を参照してください。

## 1. リポジトリの登録

[almalinux9-apache.md の1章](almalinux9-apache.md#1-リポジトリの登録) と同じです。公開鍵とリポジトリの定義を置きます。

確認:

```bash
dnf --refresh list --showduplicates libmodsecurity nginx-mod-modsecurity mod_security_crs-nginx
```

`modsecurity-packages` のリポジトリから、`.kkhs` を含む版が表示されることを確認します。

EPEL を有効にしているサーバでは、EPEL にも同じ名前の `libmodsecurity` と `nginx-mod-modsecurity` があります。このリポジトリは `priority=5` で EPEL（既定は 99）より優先されるため、版の番号にかかわらず、このリポジトリの版が選ばれます。

## 2. 導入（新規）

```bash
dnf install nginx-mod-modsecurity mod_security_crs-nginx
```

`libmodsecurity` は依存関係で入ります。Apache（httpd）は入りません。

入れた直後は、ModSecurity は動きません。コネクタのモジュールは `/usr/share/nginx/modules/mod-modsecurity.conf` で読み込まれますが、2.1でサーバ設定に書くまで有効になりません。エンジンの設定 `/etc/nginx/modsecurity.conf` は `SecRuleEngine DetectionOnly`（検知のみ）です。

### 2.1 サーバ設定で有効にする

対象の `server` ブロック（`/etc/nginx/nginx.conf` または `/etc/nginx/conf.d/` の下）に、次の2行を加えます。

```nginx
server {
    ...
    modsecurity on;
    modsecurity_rules_file /etc/nginx/modsecurity_includes.conf;
    ...
}
```

`/etc/nginx/modsecurity_includes.conf` は、エンジンの設定と CRS を順に読み込むファイルです（4.1）。

### 2.2 検知をエラーログに出す

コネクタは、検知を `info` の段階で記録します。OS の `nginx.conf` の `error_log` の段階では記録されないため、検知のみのときの検知はエラーログに出ません。検知をエラーログで見るには、`error_log` の段階を `info` にします。

```nginx
error_log /var/log/nginx/error.log info;
```

監査ログ（`/var/log/nginx/modsec_audit.log`）には、段階の設定にかかわらず記録されます。

### 2.3 反映

```bash
nginx -t
```

出力の `rules loaded inline/local/remote` で、ルールが読み込まれていること（数百）を確認します。

```bash
systemctl restart nginx
```

新しいモジュールを読み込むため、`reload` ではなく `restart` にします。動作の確認は [../verification/almalinux9-nginx.md](../verification/almalinux9-nginx.md) を参照してください。

## 3. 既存環境からの移行

### 3.1 EPEL の libmodsecurity と nginx-mod-modsecurity が入っている場合

1. 遮断で動いている場合は、先に検知のみにします。

    ```bash
    sed -i 's/^SecRuleEngine On/SecRuleEngine DetectionOnly/' /etc/nginx/modsecurity.conf
    ```

    ```bash
    nginx -t && systemctl reload nginx
    ```

2. 設定の控えを取ります。

    ```bash
    tar czf /root/modsecurity-backup-$(date +%Y%m%d).tar.gz /etc/nginx
    ```

3. 1章のとおりリポジトリを登録してから、このリポジトリの版にそろえます。EPEL の `nginx-mod-modsecurity` は版の番号がこのリポジトリより大きいため、`upgrade` ではなく `distro-sync` を使います。`distro-sync` は、優先度の高いこのリポジトリの版に入れ替えます。

    ```bash
    dnf distro-sync libmodsecurity nginx-mod-modsecurity
    ```

    ```bash
    dnf install mod_security_crs-nginx
    ```

4. `/etc/nginx/modsecurity.conf` を書き換えていた場合は、`/etc/nginx/modsecurity.conf.rpmnew` が置かれます。違いを確認して反映します。
5. CRS を手作業で置いて読み込んでいた場合は、その読み込みを削除し、2.1のとおり `/etc/nginx/modsecurity_includes.conf` だけを読み込むようにします。残すとルールが二重に読み込まれ、`nginx -t` がエラーになります。それまでの CRS の設定は、4.2の置き場所に移します。

    ```bash
    nginx -t && systemctl restart nginx
    ```

6. 検知のみで運用しながら、誤検知をログで確認し、必要な除外ルールを4.2の置き場所に追加します。問題がなければ、遮断に戻します（4.3）。

### 3.2 自分でビルドした ModSecurity が入っている場合

パッケージ管理の外で入れた ModSecurity とコネクタは、このリポジトリのパッケージと衝突します。外してから、2章のとおり導入してください。

## 4. 設定方法

### 4.1 設定ファイルと読み込みの順序

`modsecurity_rules_file` に指定した `/etc/nginx/modsecurity_includes.conf` が、次の順に読み込みます。

| 順序 | ファイル | 役割 | 管理 |
|---|---|---|---|
| 1 | `/etc/nginx/modsecurity.conf` | エンジンの設定（動作モード、本文の検査、監査ログ） | パッケージ（`nginx-mod-modsecurity` の設定ファイル） |
| 2 | `/usr/share/mod_security_crs-nginx/owasp-crs.load` | CRS の読み込み（以下の順） | パッケージ |
| 2-1 | `/etc/nginx/modsecurity_crs/crs-setup.conf` | CRS の基本設定 | パッケージ（設定ファイル） |
| 2-2 | `/etc/nginx/modsecurity_crs/plugins/*-config.conf` | プラグインとサイトの CRS 設定 | サイト |
| 2-3 | `/etc/nginx/modsecurity_crs/plugins/*-before.conf` | CRS より前に評価するルール | サイト |
| 2-4 | `/etc/nginx/modsecurity_crs/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf` | CRS 標準の除外ルールの置き場（前） | パッケージ（設定ファイル） |
| 2-5 | `/usr/share/mod_security_crs-nginx/rules/*.conf` | CRS のルール本体 | パッケージ |
| 2-6 | `/etc/nginx/modsecurity_crs/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf` | CRS 標準の除外ルールの置き場（後） | パッケージ（設定ファイル） |
| 2-7 | `/etc/nginx/modsecurity_crs/plugins/*-after.conf` | CRS より後に評価するルール | サイト |

Apache 用の `mod_security_crs`（`/etc/httpd/modsecurity.d/`）とは、ルールも設定も別です。同じサーバに両方が入っていても、互いに影響しません。

### 4.2 別管理の設定を置くパス

サイト固有の設定と除外ルールは、パッケージが持たない次のファイルに置きます。更新で上書きされず、構成管理の道具から配布できます。

| ファイル | 置くもの |
|---|---|
| `/etc/nginx/modsecurity_crs/plugins/site-config.conf` | CRS の設定（パラノイアレベル、しきい値など。`SecAction` の id 9000xx） |
| `/etc/nginx/modsecurity_crs/plugins/site-before.conf` | CRS より前に置く除外ルール（`ctl:ruleRemoveById` などの実行時の除外） |
| `/etc/nginx/modsecurity_crs/plugins/site-after.conf` | CRS より後に置く除外ルール（`SecRuleRemoveById`、`SecRuleUpdateTargetById` など） |

動作モード（`SecRuleEngine`）は `/etc/nginx/modsecurity.conf` にあります。このファイルはパッケージの設定ファイルで、書き換えると更新時に新しい版が `.rpmnew` として置かれます。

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
| `/var/log/nginx/error.log` | 遮断。検知は `error_log` の段階を `info` 以下にしたときだけ（2.2） |
| `/var/log/nginx/modsec_audit.log` | 監査ログ（要求と応答の詳細、検知したルール） |

## 5. nginx での注意

- ModSecurity v3 は `IncludeOptional` を使えません。`Include` で指定したファイルがないと、設定の読み込みがエラーになります。ワイルドカードで1つも一致しない場合も同じです。
- そのため、`/etc/nginx/modsecurity_crs/plugins/` の `empty-config.conf`、`empty-before.conf`、`empty-after.conf` と、`REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf`、`RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf` を削除しないでください。中身を空にするのはかまいません。
- 有効にするのは、`modsecurity on;` と `modsecurity_rules_file` を書いた `server` ブロックだけです。

## 6. nginx の更新との関係

コネクタは、OS の nginx に合わせてビルドし、その nginx の版（`nginx(abi)`）に依存しています。

- OS が nginx の新しい版を出しても、このリポジトリが新しい nginx に合わせたコネクタを公開するまで、nginx は更新できません。dnf は依存関係の問題を報告して、nginx を更新しません（dnf の設定によっては、nginx だけを見送って他のパッケージを更新します）。いま動いている nginx が壊れることはありません。
- このリポジトリは、OS の nginx の版の変化を毎日検知し、コネクタを作り直して公開の承認待ちまで進めます。
- 新しいコネクタが公開されたら、nginx とコネクタを同じ操作で更新します。

```bash
dnf upgrade nginx nginx-mod-modsecurity
```

- AlmaLinux 9 のモジュールで選べる別の版の nginx（1.22、1.24、1.26）は対象外です。OS 標準の nginx（1.20 系）だけに対応しています。

## 関連文書

- [更新と切り戻し](update-and-rollback.md)
- [検証サーバでの確認手順](../verification/almalinux9-nginx.md)
