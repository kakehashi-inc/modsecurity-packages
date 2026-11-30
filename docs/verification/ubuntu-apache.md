# 検証サーバでの確認手順（Ubuntu 24.04 の Apache）

新しい版を本番サーバへ適用する前に、検証サーバ1台で導入と動作を確認する手順です。新規の導入と、版の更新のどちらにも使います。コマンドはすべて root で実行します。

## 0. 前提

- 検証サーバは、本番サーバと同じ OS の版、同じ Apache の設定、同じサイト固有の設定（[../install/ubuntu-apache.md](../install/ubuntu-apache.md) の4.2）にします。
- 確認用の要求は、検証サーバの上で `curl` で送ります。外部からの確認が必要な場合は、`127.0.0.1` を検証サーバのアドレスに読み替えます。
- 以下の `Host:` には、確認するサイトの名前を指定します。

## 1. 控えを取る

```bash
tar czf /root/modsecurity-backup-$(date +%Y%m%d).tar.gz /etc/modsecurity /etc/apache2/mods-available/security2.conf
```

```bash
dpkg-query -W libapache2-mod-security2 modsecurity-crs > /root/modsecurity-before.txt
```

## 2. 検知のみにする

更新の場合は、新しい版を読み込む前に検知のみにします。新規の場合、`/etc/modsecurity/modsecurity.conf` はまだなく、エンジンは動いていません。

```bash
test -f /etc/modsecurity/modsecurity.conf && sed -i 's/^SecRuleEngine .*/SecRuleEngine DetectionOnly/' /etc/modsecurity/modsecurity.conf
```

```bash
apache2ctl configtest && systemctl reload apache2
```

## 3. 導入または更新

リポジトリを登録していない場合は、[../install/ubuntu-apache.md](../install/ubuntu-apache.md) の1章のとおり登録します。本番サーバと同じく版を固定している場合は、先に固定を外します。

```bash
apt-mark unhold libapache2-mod-security2 modsecurity-crs
```

```bash
apt update && apt install libapache2-mod-security2 modsecurity-crs
```

新規の場合は、検知のみの推奨の設定から作ります。

```bash
test -f /etc/modsecurity/modsecurity.conf || cp /etc/modsecurity/modsecurity.conf-recommended /etc/modsecurity/modsecurity.conf
```

## 4. 導入後の確認

### 4.1 版と取得元

```bash
apt-cache policy libapache2-mod-security2 modsecurity-crs
```

`Installed:` が `+kkhs` を含む版であることを確認します。表示された版を、本番サーバへ適用する版として記録します。

### 4.2 設定チェックと起動

```bash
apache2ctl configtest
```

```bash
systemctl restart apache2
```

```bash
systemctl is-active apache2
```

### 4.3 検知のみの動作

通常の要求が通ることを確認します（期待: サイト本来の応答。例では 200）。

```bash
curl -s -o /dev/null -w '%{http_code}\n' -H 'Host: localhost' 'http://127.0.0.1/'
```

攻撃を模した要求が通り（期待: サイト本来の応答）、ログに記録されることを確認します。

```bash
curl -s -o /dev/null -w '%{http_code}\n' -H 'Host: localhost' 'http://127.0.0.1/?id=1%27%20OR%201=1--&q=%3Cscript%3Ealert(1)%3C/script%3E'
```

```bash
grep -oE 'id "9[0-9]{5}"' /var/log/apache2/error.log | tail -20 | sort | uniq -c
```

`941xxx`（XSS）、`942xxx`（SQL インジェクション）、`949110`（しきい値超過）などが記録されていれば、CRS が動いています。

### 4.4 遮断の動作

```bash
sed -i 's/^SecRuleEngine .*/SecRuleEngine On/' /etc/modsecurity/modsecurity.conf
```

```bash
apache2ctl configtest && systemctl reload apache2
```

攻撃を模した要求が拒否されることを確認します（期待: 403）。

```bash
curl -s -o /dev/null -w '%{http_code}\n' -H 'Host: localhost' 'http://127.0.0.1/?id=1%27%20OR%201=1--&q=%3Cscript%3Ealert(1)%3C/script%3E'
```

通常の要求が通ることを確認します（期待: サイト本来の応答）。

```bash
curl -s -o /dev/null -w '%{http_code}\n' -H 'Host: localhost' 'http://127.0.0.1/'
```

### 4.5 アプリケーションの確認

サイトの主要な画面と操作（ログイン、フォームの送信、ファイルのアップロードなど）を、遮断のまま一通り試します。拒否された場合は、`/var/log/apache2/error.log` の `[id "..."]` と `[uri "..."]` から原因のルールを特定し、除外ルールを `/etc/modsecurity/crs/plugins/site-before.conf` または `site-after.conf` に追加します。

確認が済んだら、本番サーバの運用に合わせて動作モードを戻します（本番を検知のみで運用している場合は `DetectionOnly`）。

```bash
sed -i 's/^SecRuleEngine .*/SecRuleEngine DetectionOnly/' /etc/modsecurity/modsecurity.conf
```

```bash
apache2ctl configtest && systemctl reload apache2
```

## 5. 切り戻しの確認（任意）

本番サーバで問題が起きたときに備え、検証サーバで切り戻しを試しておきます。手順は [../install/update-and-rollback.md](../install/update-and-rollback.md) の4章です。試した後は、3章から確認し直します。

## 6. 本番サーバへの適用

4.1で記録した版を、[../install/update-and-rollback.md](../install/update-and-rollback.md) の3章のとおり本番サーバに適用します。
