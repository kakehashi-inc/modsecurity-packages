# Ubuntu 24.04（Apache）

Ubuntu 24.04 の OS 標準の Apache（apache2）に、このリポジトリの `libapache2-mod-security2` と `modsecurity-crs` を導入する手順です。コマンドはすべて root で実行します。

配布している版は [../versions.md](../versions.md) を参照してください。

## 1. リポジトリの登録

### 公開鍵

```bash
install -d /etc/apt/keyrings
```

```bash
curl -fsSL -o /etc/apt/keyrings/modsecurity-packages.asc https://kakehashi-inc.github.io/modsecurity-packages/modsecurity-packages.asc
```

鍵の指紋を、このリポジトリの `keys/modsecurity-packages.asc` と照合します。

```bash
gpg --show-keys --with-fingerprint /etc/apt/keyrings/modsecurity-packages.asc
```

### リポジトリの定義

```bash
curl -fsSL -o /etc/apt/sources.list.d/modsecurity-packages.sources https://kakehashi-inc.github.io/modsecurity-packages/config/modsecurity-packages.sources
```

```text
Types: deb
URIs: https://kakehashi-inc.github.io/modsecurity-packages/ubuntu
Suites: noble
Components: main
Signed-By: /etc/apt/keyrings/modsecurity-packages.asc
```

`Signed-By` の鍵でリポジトリの署名を検証します。この鍵は、このリポジトリにだけ使われます。

### 自前の版を優先させる設定

```bash
curl -fsSL -o /etc/apt/preferences.d/modsecurity-packages.pref https://kakehashi-inc.github.io/modsecurity-packages/config/modsecurity-packages.pref
```

```text
Package: libapache2-mod-security2 libmodsecurity3t64 libmodsecurity-dev libnginx-mod-http-modsecurity modsecurity-crs
Pin: release o=modsecurity-packages
Pin-Priority: 900
```

対象のパッケージだけ、このリポジトリを OS のリポジトリ（500）より優先させます。OS が同名のパッケージを新しい版で出しても、このリポジトリの版が選ばれます。他のパッケージには影響しません。

### 確認

```bash
apt update
```

```bash
apt-cache policy libapache2-mod-security2 modsecurity-crs
```

`Candidate:` が `+kkhs` を含む版であることを確認します。

## 2. 導入（新規）

Ubuntu では、エンジンの設定ファイル `/etc/modsecurity/modsecurity.conf` がない間、エンジンは動きません。パッケージを入れてから、検知のみの設定ファイルを置きます。

```bash
apt install libapache2-mod-security2 modsecurity-crs
```

```bash
cp /etc/modsecurity/modsecurity.conf-recommended /etc/modsecurity/modsecurity.conf
```

`modsecurity.conf-recommended` は `SecRuleEngine DetectionOnly`（検知のみ）です。

```bash
a2enmod security2
```

```bash
apache2ctl configtest
```

```bash
systemctl restart apache2
```

動作の確認は [../verification/ubuntu-apache.md](../verification/ubuntu-apache.md) を参照してください。

## 3. 既存環境からの移行

OS の `libapache2-mod-security2`（2.9.7）と `modsecurity-crs`（CRS 3.3 系）が入っているサーバの手順です。

### 3.1 遮断で動いている場合は、先に検知のみにする

`/etc/modsecurity/modsecurity.conf` が `SecRuleEngine On` の場合は、`DetectionOnly` に変えます。

```bash
sed -i 's/^SecRuleEngine On/SecRuleEngine DetectionOnly/' /etc/modsecurity/modsecurity.conf
```

```bash
apache2ctl configtest && systemctl reload apache2
```

### 3.2 設定の控えを取る

```bash
tar czf /root/modsecurity-backup-$(date +%Y%m%d).tar.gz /etc/modsecurity /etc/apache2/mods-available/security2.conf
```

### 3.3 リポジトリを登録して更新する

1章のとおりリポジトリを登録してから、更新します。

```bash
apt install libapache2-mod-security2 modsecurity-crs
```

`crs-setup.conf` などを書き換えていた場合は、置き換えるかを尋ねられます。

| ファイル | 答え |
|---|---|
| `/etc/modsecurity/crs/crs-setup.conf` | 新しい版を入れる（`Y`）。CRS 3.3 と 4 では書式と変数名が違い、古い版のままでは CRS 4 が正しく動きません |
| `/etc/modsecurity/crs/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf`、`RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf` | 書き換えた版を残す（`N`）。内容は 3.4 で確認します |

### 3.4 CRS 3.3 の設定を CRS 4 に移す

1. 控えの古い `crs-setup.conf` で変えていた設定（パラノイアレベルなど）を、CRS 4 の書式で `/etc/modsecurity/crs/plugins/site-config.conf` に書きます（4章）。
2. 除外ルールが CRS 4 で廃止や番号変更になったルールを参照していないか確認し、4章の置き場所へ移すことを勧めます。

```bash
apache2ctl configtest && systemctl restart apache2
```

### 3.5 検知のみで様子を見てから遮断に戻す

検知のみで運用しながら、誤検知をログで確認し、必要な除外ルールを4章の置き場所に追加します。問題がなければ、遮断に戻します（4.3）。

## 4. 設定方法

### 4.1 設定ファイルと読み込みの順序

`/etc/apache2/mods-available/security2.conf` が、次の順に読み込みます。

| 順序 | ファイル | 役割 | 管理 |
|---|---|---|---|
| 1 | `/etc/modsecurity/*.conf`（`modsecurity.conf` など） | エンジンの設定（動作モード、本文の検査、監査ログ） | サイト（`modsecurity.conf-recommended` から作る） |
| 2 | `/usr/share/modsecurity-crs/owasp-crs.load` | CRS の読み込み（以下の順） | パッケージ |
| 2-1 | `/etc/modsecurity/crs/crs-setup.conf` | CRS の基本設定 | パッケージ |
| 2-2 | `/etc/modsecurity/crs/plugins/*-config.conf` | プラグインとサイトの CRS 設定 | サイト |
| 2-3 | `/etc/modsecurity/crs/plugins/*-before.conf` | CRS より前に評価するルール | サイト |
| 2-4 | `/etc/modsecurity/crs/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf` | CRS 標準の除外ルールの置き場（前） | パッケージ |
| 2-5 | `/usr/share/modsecurity-crs/rules/*.conf` | CRS のルール本体 | パッケージ |
| 2-6 | `/etc/modsecurity/crs/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf` | CRS 標準の除外ルールの置き場（後） | パッケージ |
| 2-7 | `/etc/modsecurity/crs/plugins/*-after.conf` | CRS より後に評価するルール | サイト |

### 4.2 別管理の設定を置くパス

サイト固有の設定と除外ルールは、パッケージが持たない次のファイルに置きます。更新で上書きされず、構成管理の道具から配布できます。

| ファイル | 置くもの |
|---|---|
| `/etc/modsecurity/modsecurity.conf` | エンジンの設定と動作モード（`SecRuleEngine`） |
| `/etc/modsecurity/crs/plugins/site-config.conf` | CRS の設定（パラノイアレベル、しきい値など。`SecAction` の id 9000xx） |
| `/etc/modsecurity/crs/plugins/site-before.conf` | CRS より前に置く除外ルール（`ctl:ruleRemoveById` などの実行時の除外） |
| `/etc/modsecurity/crs/plugins/site-after.conf` | CRS より後に置く除外ルール（`SecRuleRemoveById`、`SecRuleUpdateTargetById` など） |

`plugins` ディレクトリの `empty-*.conf` はパッケージの一部です。削除しないでください。

### 4.3 動作モードの切り替え

`/etc/modsecurity/modsecurity.conf` の `SecRuleEngine` を変えます。

検知のみ:

```bash
sed -i 's/^SecRuleEngine .*/SecRuleEngine DetectionOnly/' /etc/modsecurity/modsecurity.conf
```

遮断:

```bash
sed -i 's/^SecRuleEngine .*/SecRuleEngine On/' /etc/modsecurity/modsecurity.conf
```

どちらも、反映には次を実行します。

```bash
apache2ctl configtest && systemctl reload apache2
```

パッケージは `/etc/modsecurity/modsecurity.conf` を作りも変更もしません。

### 4.4 ログ

| ファイル | 内容 |
|---|---|
| `/var/log/apache2/error.log` | 検知したルール（`[id "942100"]` など）と遮断 |
| `/var/log/apache2/modsec_audit.log` | 監査ログ（要求と応答の詳細） |

## 関連文書

- [更新と切り戻し](update-and-rollback.md)
- [検証サーバでの確認手順](../verification/ubuntu-apache.md)
