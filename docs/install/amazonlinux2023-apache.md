# Amazon Linux 2023（Apache）

Amazon Linux 2023 の OS 標準の Apache（httpd）に、このリポジトリの `mod_security` と `mod_security_crs` を導入する手順です。コマンドはすべて root で実行します。

配布している版は [../versions.md](../versions.md) を参照してください。

## 1. リポジトリの登録

### 公開鍵

```bash
curl -fsSL -o /tmp/modsecurity-packages.asc https://kakehashi-inc.github.io/modsecurity-packages/modsecurity-packages.asc
```

鍵の指紋を、このリポジトリの `keys/modsecurity-packages.asc` と照合します。

```bash
gpg --show-keys --with-fingerprint /tmp/modsecurity-packages.asc
```

```bash
rpm --import /tmp/modsecurity-packages.asc
```

### リポジトリの定義

```bash
curl -fsSL -o /etc/yum.repos.d/modsecurity-packages.repo https://kakehashi-inc.github.io/modsecurity-packages/config/modsecurity-packages-amazonlinux2023.repo
```

内容は次のとおりです。

```ini
[modsecurity-packages]
name=modsecurity-packages for Amazon Linux 2023
baseurl=https://kakehashi-inc.github.io/modsecurity-packages/amazonlinux/2023/$basearch
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=https://kakehashi-inc.github.io/modsecurity-packages/modsecurity-packages.asc
priority=5
```

- `gpgcheck=1` でパッケージの署名を、`repo_gpgcheck=1` でリポジトリの情報の署名を検証します。
- `priority=5` で、このリポジトリを OS のリポジトリより優先させます。Amazon Linux 2023 の OS のリポジトリは `priority=10` です。dnf は版より先に優先度を見るため、この設定がないと、版が新しくても OS の版が選ばれ、更新もされません。

### 確認

```bash
dnf --refresh list --showduplicates mod_security mod_security_crs
```

`modsecurity-packages` のリポジトリから、`.kkhs` を含む版が表示されることを確認します。

## 2. 導入（新規）

OS の `mod_security` は、既定で遮断（`SecRuleEngine On`）が有効です。導入した瞬間から遮断が始まらないよう、検知のみの設定を先に置いてからパッケージを入れます。

```bash
install -d /etc/httpd/modsecurity.d/local_rules
```

```bash
echo 'SecRuleEngine DetectionOnly' > /etc/httpd/modsecurity.d/local_rules/00-engine-mode.conf
```

```bash
dnf install mod_security mod_security_crs
```

```bash
apachectl configtest
```

```bash
systemctl restart httpd
```

モジュールを新しく読み込むため、`reload` ではなく `restart` にします。動作の確認は [../verification/amazonlinux2023-apache.md](../verification/amazonlinux2023-apache.md) を参照してください。

## 3. 既存環境からの移行

OS の `mod_security` と `mod_security_crs`（CRS 4 系の古い版）が入っているサーバの手順です。

### 3.1 遮断で動いている場合は、先に検知のみにする

OS の設定は既定で遮断です。移行の前に検知のみへ切り替えます。

```bash
echo 'SecRuleEngine DetectionOnly' > /etc/httpd/modsecurity.d/local_rules/00-engine-mode.conf
```

```bash
apachectl configtest && systemctl reload httpd
```

このファイルは OS の `mod_security` でも読み込まれるため、移行前の版でも有効です。

### 3.2 設定の控えを取る

```bash
tar czf /root/modsecurity-backup-$(date +%Y%m%d).tar.gz /etc/httpd/conf.d/mod_security.conf /etc/httpd/modsecurity.d
```

### 3.3 リポジトリを登録して更新する

1章のとおりリポジトリを登録してから、更新します。`'mod_security*'` と指定すると、`mod_security-mlogc` が入っている場合はそれも更新されます。

```bash
dnf upgrade 'mod_security*'
```

### 3.4 CRS の設定を新しい版に移す

OS 版の CRS も 4 系ですが、版の間で `crs-setup.conf` の内容は変わります。`crs-setup.conf` を書き換えていた場合、rpm は書き換えた方を残し、新しい版を `.rpmnew` として置きます。

```bash
find /etc/httpd -name '*.rpmnew' -o -name '*.rpmsave'
```

`crs-setup.conf.rpmnew` がある場合は、次のようにします。

1. 古い `crs-setup.conf` で変えていた設定（パラノイアレベルなど）を書き出しておきます。
2. `crs-setup.conf.rpmnew` を `crs-setup.conf` に置き換えます。
3. 書き出した設定を `/etc/httpd/modsecurity.d/plugins/site-config.conf` に書きます（4章）。

除外ルールのファイル（`REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf`、`RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf`）を書き換えていた場合は、書き換えた方が残ります。新しい版で廃止や番号変更になったルールを参照していないか確認し、4章の置き場所へ移すことを勧めます。

```bash
apachectl configtest && systemctl restart httpd
```

### 3.5 検知のみで様子を見てから遮断に戻す

検知のみで運用しながら、誤検知をログで確認し、必要な除外ルールを4章の置き場所に追加します。問題がなければ、遮断に戻します（4.3）。

## 4. 設定方法

### 4.1 設定ファイルと読み込みの順序

| 順序 | ファイル | 役割 | 管理 |
|---|---|---|---|
| 1 | `/etc/httpd/conf.modules.d/10-mod_security.conf` | モジュールの読み込み | パッケージ |
| 2 | `/etc/httpd/conf.d/mod_security.conf` | エンジンの設定（動作モード、本文の検査、監査ログ）と、以下の読み込み | パッケージ（変更すると `.rpmnew` になる） |
| 3 | `/etc/httpd/modsecurity.d/crs-setup.conf` | CRS の基本設定 | パッケージ |
| 4 | `/etc/httpd/modsecurity.d/plugins/*-config.conf` | プラグインとサイトの CRS 設定 | サイト |
| 5 | `/etc/httpd/modsecurity.d/plugins/*-before.conf` | CRS より前に評価するルール | サイト |
| 6 | `/etc/httpd/modsecurity.d/activated_rules/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf` | CRS 標準の除外ルールの置き場（前） | パッケージ |
| 7 | `/etc/httpd/modsecurity.d/activated_rules/*.conf` | CRS のルール本体（`/usr/share/mod_modsecurity_crs/rules/` へのリンク） | パッケージ |
| 8 | `/etc/httpd/modsecurity.d/activated_rules/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf` | CRS 標準の除外ルールの置き場（後） | パッケージ |
| 9 | `/etc/httpd/modsecurity.d/plugins/*-after.conf` | CRS より後に評価するルール | サイト |
| 10 | `/etc/httpd/modsecurity.d/local_rules/*.conf` | 利用者のルールと設定 | サイト |

`mod_security.conf` は `modsecurity.d/*.conf`、`activated_rules/*.conf`、`local_rules/*.conf` をこの順に、ファイル名の順で読み込みます。4、5 と 9 は、`activated_rules` の中の `000-crs-plugins-before.conf` と `zzz-crs-plugins-after.conf` が読み込みます。

### 4.2 別管理の設定を置くパス

サイト固有の設定と除外ルールは、パッケージが持たない次のファイルに置きます。更新で上書きされず、構成管理の道具から配布できます。

| ファイル | 置くもの |
|---|---|
| `/etc/httpd/modsecurity.d/local_rules/00-engine-mode.conf` | 動作モード（`SecRuleEngine`） |
| `/etc/httpd/modsecurity.d/plugins/site-config.conf` | CRS の設定（パラノイアレベル、しきい値など。`SecAction` の id 9000xx） |
| `/etc/httpd/modsecurity.d/plugins/site-before.conf` | CRS より前に置く除外ルール（`ctl:ruleRemoveById` などの実行時の除外） |
| `/etc/httpd/modsecurity.d/plugins/site-after.conf` | CRS より後に置く除外ルール（`SecRuleRemoveById`、`SecRuleUpdateTargetById` など） |

`plugins` ディレクトリの `empty-*.conf` はパッケージの一部です。削除しないでください。

### 4.3 動作モードの切り替え

検知のみ:

```bash
echo 'SecRuleEngine DetectionOnly' > /etc/httpd/modsecurity.d/local_rules/00-engine-mode.conf
```

遮断:

```bash
echo 'SecRuleEngine On' > /etc/httpd/modsecurity.d/local_rules/00-engine-mode.conf
```

どちらも、反映には次を実行します。

```bash
apachectl configtest && systemctl reload httpd
```

パッケージは `mod_security.conf` の `SecRuleEngine On` を変更しません。`00-engine-mode.conf` が後から読み込まれて上書きします。

### 4.4 ログ

| ファイル | 内容 |
|---|---|
| `/var/log/httpd/error_log` | 検知したルール（`[id "942100"]` など）と遮断 |
| `/var/log/httpd/modsec_audit.log` | 監査ログ（要求と応答の詳細） |
| `/var/log/httpd/modsec_debug.log` | デバッグログ（既定では出力しない） |

## 5. nginx が入っているサーバ

- nginx が入っていて起動していないサーバには、入れるのは `mod_security` と `mod_security_crs` だけです。この2つのパッケージは、nginx のパッケージと設定を変更しません。
- nginx が稼働しているサーバでは、nginx 用のパッケージを [amazonlinux2023-nginx.md](amazonlinux2023-nginx.md) のとおり入れます。Apache 用と nginx 用は、ルールも設定も別の場所に置くため、同じサーバに両方を入れても互いに影響しません。

## 関連文書

- [更新と切り戻し](update-and-rollback.md)
- [検証サーバでの確認手順](../verification/amazonlinux2023-apache.md)
