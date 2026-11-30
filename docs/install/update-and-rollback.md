# 更新と切り戻し

公開された新しい版を、検証サーバで確認してから本番サーバへ適用する手順と、版の固定、切り戻しの手順です。全 OS 共通の流れと、OS ごとのコマンドを示します。コマンドはすべて root で実行します。

以下の `<...の版>` は、パッケージごとに違う値です。たとえば RHEL 系の `mod_security` の版には OS の名前（`.el9`、`.amzn2023`）が付きますが、`mod_security_crs` の版には付きません。現在の版は [../versions.md](../versions.md) にあります。

## 1. 更新の流れ

1. 上流の新しいリリースは自動で検知され、ビルドとテストの後、公開の承認待ちで止まります（[../operations/publishing.md](../operations/publishing.md)）。
2. 承認すると配信サイトに載ります。
3. 検証サーバで更新し、確認します（[../verification/](../verification/) の各 OS の手順）。
4. 確認した版を記録し、本番サーバでその版を指定して更新します（3章）。

配信サイトには、各パッケージの新しい版が3つまで残ります。検証サーバで確認した版は、その後に新しい版が2回出るまで本番サーバに適用できます。

## 2. 本番サーバで版を固定する

本番サーバでは、OS の通常の更新（`dnf upgrade`、`apt upgrade`、自動更新）で意図せず更新されないよう、版を固定します。

### AlmaLinux 9

```bash
dnf install python3-dnf-plugin-versionlock
```

```bash
dnf versionlock add 'mod_security*'
```

### Amazon Linux 2023

```bash
dnf install 'dnf-command(versionlock)'
```

```bash
dnf versionlock add 'mod_security*'
```

### Ubuntu 24.04（Apache）

```bash
apt-mark hold libapache2-mod-security2 modsecurity-crs
```

### Ubuntu 24.04（nginx）

`libmodsecurity-dev` はライブラリと同じ版でなければならないため、一緒に固定します。

```bash
apt-mark hold libnginx-mod-http-modsecurity libmodsecurity3t64 libmodsecurity-dev modsecurity-crs
```

固定の確認は、`dnf versionlock list` または `apt-mark showhold` で行います。

## 3. 本番サーバに適用する

更新の前に、設定の控えを取ります（各 OS の導入手順の「設定の控えを取る」を参照）。

### AlmaLinux 9、Amazon Linux 2023

検証サーバで `rpm -q mod_security mod_security_crs` が表示した版を指定します。

```bash
dnf versionlock delete 'mod_security*'
```

```bash
dnf upgrade mod_security-<mod_securityの版> mod_security_crs-<mod_security_crsの版>
```

`mod_security-mlogc` が入っている場合は、`mod_security-mlogc-<mod_securityの版>` も指定します。

```bash
apachectl configtest && systemctl restart httpd
```

```bash
dnf versionlock add 'mod_security*'
```

### Ubuntu 24.04（Apache）

検証サーバで `dpkg-query -W libapache2-mod-security2 modsecurity-crs` が表示した版を指定します。

```bash
apt-mark unhold libapache2-mod-security2 modsecurity-crs
```

```bash
apt update && apt install libapache2-mod-security2=<libapache2-mod-security2の版> modsecurity-crs=<modsecurity-crsの版>
```

```bash
apache2ctl configtest && systemctl restart apache2
```

```bash
apt-mark hold libapache2-mod-security2 modsecurity-crs
```

### Ubuntu 24.04（nginx）

検証サーバで `dpkg-query -W libnginx-mod-http-modsecurity libmodsecurity3t64 libmodsecurity-dev modsecurity-crs` が表示した版を指定します。`libmodsecurity-dev` の版は `libmodsecurity3t64` と同じです。

```bash
apt-mark unhold libnginx-mod-http-modsecurity libmodsecurity3t64 libmodsecurity-dev modsecurity-crs
```

```bash
apt update && apt install libnginx-mod-http-modsecurity=<コネクタの版> libmodsecurity3t64=<ライブラリの版> libmodsecurity-dev=<ライブラリの版> modsecurity-crs=<modsecurity-crsの版>
```

```bash
nginx -t && systemctl restart nginx
```

```bash
apt-mark hold libnginx-mod-http-modsecurity libmodsecurity3t64 libmodsecurity-dev modsecurity-crs
```

適用後の確認は、検証サーバの手順のうち「導入後の確認」と同じことを行います。

## 4. 前の版に戻す

配信サイトに残っている前の版へ戻します。CRS の版が変わる場合は、`crs-setup.conf` の内容が戻す先の版と合っているか確認してください。

### AlmaLinux 9、Amazon Linux 2023

利用できる版を確認します。

```bash
dnf --showduplicates list 'mod_security*'
```

```bash
dnf versionlock delete 'mod_security*'
```

```bash
dnf downgrade mod_security-<前のmod_securityの版> mod_security_crs-<前のmod_security_crsの版>
```

`mod_security-mlogc` が入っている場合は、`mod_security-mlogc-<前のmod_securityの版>` も指定します。

```bash
apachectl configtest && systemctl restart httpd
```

```bash
dnf versionlock add 'mod_security*'
```

### Ubuntu 24.04（Apache）

利用できる版を確認します。

```bash
apt-cache madison libapache2-mod-security2 modsecurity-crs
```

```bash
apt-mark unhold libapache2-mod-security2 modsecurity-crs
```

```bash
apt install --allow-downgrades libapache2-mod-security2=<前の版> modsecurity-crs=<前の版>
```

```bash
apache2ctl configtest && systemctl restart apache2
```

```bash
apt-mark hold libapache2-mod-security2 modsecurity-crs
```

### Ubuntu 24.04（nginx）

```bash
apt-cache madison libnginx-mod-http-modsecurity libmodsecurity3t64 libmodsecurity-dev modsecurity-crs
```

```bash
apt-mark unhold libnginx-mod-http-modsecurity libmodsecurity3t64 libmodsecurity-dev modsecurity-crs
```

```bash
apt install --allow-downgrades libnginx-mod-http-modsecurity=<前のコネクタの版> libmodsecurity3t64=<前のライブラリの版> libmodsecurity-dev=<前のライブラリの版> modsecurity-crs=<前のmodsecurity-crsの版>
```

```bash
nginx -t && systemctl restart nginx
```

```bash
apt-mark hold libnginx-mod-http-modsecurity libmodsecurity3t64 libmodsecurity-dev modsecurity-crs
```

## 5. OS の版に戻す

このリポジトリの利用をやめ、OS の版に戻します。OS の版の CRS は古い版（AlmaLinux 9 と Ubuntu は 3.3 系）のため、CRS の設定は戻す先の版の書式に合わせる必要があります。移行の前に取った控えを使ってください。

### AlmaLinux 9、Amazon Linux 2023

```bash
dnf versionlock delete 'mod_security*'
```

`distro-sync` は、有効なリポジトリにある版へそろえます。OS の版が上流の版で同じ場合（Amazon Linux 2023）でも戻せます。

```bash
dnf --disablerepo=modsecurity-packages distro-sync 'mod_security*'
```

```bash
rm /etc/yum.repos.d/modsecurity-packages.repo
```

`find /etc/httpd -name '*.rpmnew' -o -name '*.rpmsave'` で残ったファイルを確認し、`crs-setup.conf` を控えから戻します。OS の設定は遮断（`SecRuleEngine On`）が既定です。`local_rules/00-engine-mode.conf` は OS の版でも有効です。

```bash
apachectl configtest && systemctl restart httpd
```

### Ubuntu 24.04

先に、優先させる設定とリポジトリの定義を外します。

```bash
rm /etc/apt/preferences.d/modsecurity-packages.pref /etc/apt/sources.list.d/modsecurity-packages.sources
```

```bash
apt update
```

OS の版を確認してから、版を指定して入れ直します（Apache の例）。

```bash
apt-cache policy libapache2-mod-security2 modsecurity-crs
```

```bash
apt-mark unhold libapache2-mod-security2 modsecurity-crs
```

```bash
apt install --allow-downgrades libapache2-mod-security2=<OSの版> modsecurity-crs=<OSの版>
```

nginx の場合は、`libnginx-mod-http-modsecurity`、`libmodsecurity3t64`、`libmodsecurity-dev`、`modsecurity-crs` を同じ操作で戻します。設定ファイルの置き換えを尋ねられたら、`crs-setup.conf` は OS の版（`Y`）にします。nginx で `modsecurity_includes.conf` が `/usr/share/modsecurity-crs/owasp-crs.load` を読み込んでいる場合、OS の CRS 3.3 のこのファイルは ModSecurity v3 で読めないため、読み込み方を控えのとおりに戻します。

```bash
rm /etc/apt/keyrings/modsecurity-packages.asc
```

## 6. 公開鍵の更新

署名鍵の有効期限を延ばしたときは、各サーバで公開鍵を取り込み直します。

### AlmaLinux 9、Amazon Linux 2023

同じ鍵 ID の公開鍵が取り込み済みのままだと、新しい期限が反映されないことがあります。古い公開鍵を削除してから取り込みます。

```bash
rpm -q gpg-pubkey --qf '%{NAME}-%{VERSION}-%{RELEASE}\t%{SUMMARY}\n' | grep modsecurity-packages
```

表示された `gpg-pubkey-<ID>-<日付>` を指定して削除します。

```bash
rpm -e gpg-pubkey-<ID>-<日付>
```

```bash
rpm --import https://kakehashi-inc.github.io/modsecurity-packages/modsecurity-packages.asc
```

リポジトリの情報の署名（`repo_gpgcheck=1`）の検証に使う鍵は、dnf がキャッシュに別に持っています。キャッシュを消して取り込み直します。

```bash
dnf clean all && dnf makecache
```

### Ubuntu 24.04

```bash
curl -fsSL -o /etc/apt/keyrings/modsecurity-packages.asc https://kakehashi-inc.github.io/modsecurity-packages/modsecurity-packages.asc
```
