# 検証サーバでの確認手順（Amazon Linux 2023 の nginx）

新しい版を本番サーバへ適用する前に、検証サーバ1台で導入と動作を確認する手順です。新規の導入と、版の更新のどちらにも使います。コマンドはすべて root で実行します。

## 0. 前提

- 検証サーバは、本番サーバと同じ OS の版、同じ nginx の設定、同じサイト固有の設定（[../install/amazonlinux2023-nginx.md](../install/amazonlinux2023-nginx.md) の4.2）にします。
- 確認用の要求は、検証サーバの上で `curl` で送ります。外部からの確認が必要な場合は、`127.0.0.1` を検証サーバのアドレスに読み替えます。
- 以下の `Host:` には、確認するサイトの名前を指定します。

## 1. 控えを取る

```bash
tar czf /root/modsecurity-backup-$(date +%Y%m%d).tar.gz /etc/nginx
```

```bash
rpm -qa 'libmodsecurity*' 'nginx-mod-modsecurity*' 'mod_security_crs-nginx*' nginx | sort > /root/modsecurity-before.txt
```

## 2. 検知のみにする

更新の場合は、新しい版を読み込む前に検知のみにします。新規の場合、`/etc/nginx/modsecurity.conf` は導入時に検知のみの設定で置かれます。

```bash
test -f /etc/nginx/modsecurity.conf && sed -i 's/^SecRuleEngine .*/SecRuleEngine DetectionOnly/' /etc/nginx/modsecurity.conf
```

```bash
nginx -t && systemctl reload nginx
```

## 3. 導入または更新

リポジトリを登録していない場合は、[../install/amazonlinux2023-nginx.md](../install/amazonlinux2023-nginx.md) の1章のとおり登録します。本番サーバと同じく版を固定している場合は、先に固定を外します。

```bash
dnf versionlock delete 'libmodsecurity*' 'nginx-mod-modsecurity*' 'mod_security_crs-nginx*'
```

新規の場合:

```bash
dnf install nginx-mod-modsecurity mod_security_crs-nginx
```

続けて、[../install/amazonlinux2023-nginx.md](../install/amazonlinux2023-nginx.md) の2.1と2.2のとおり、サーバ設定での有効化と、エラーログの段階を設定します。

更新の場合:

```bash
dnf upgrade 'libmodsecurity*' nginx-mod-modsecurity mod_security_crs-nginx
```

## 4. 導入後の確認

### 4.1 版と取得元

```bash
dnf list installed 'libmodsecurity*' nginx-mod-modsecurity mod_security_crs-nginx
```

すべて `.kkhs` を含む版で、取得元が `@modsecurity-packages` であることを確認します。表示された版を、本番サーバへ適用する版として記録します。

```bash
find /etc/nginx -name '*.rpmnew' -o -name '*.rpmsave'
```

表示されたファイルがあれば、違いを確認して反映します。

### 4.2 設定チェックと起動

```bash
nginx -t
```

出力の `ModSecurity-nginx v...` と `libmodsecurity3 version ...` の版、`rules loaded inline/local/remote` のルールの数（CRS を読み込んでいれば数百）を確認します。

```bash
systemctl restart nginx
```

```bash
systemctl is-active nginx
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
grep -oE 'id "9[0-9]{5}"' /var/log/nginx/modsec_audit.log | tail -20 | sort | uniq -c
```

`941xxx`（XSS）、`942xxx`（SQL インジェクション）、`949110`（しきい値超過）などが記録されていれば、CRS が動いています。エラーログの段階を `info` にしている場合は、`/var/log/nginx/error.log` にも記録されます。

### 4.4 遮断の動作

```bash
sed -i 's/^SecRuleEngine .*/SecRuleEngine On/' /etc/nginx/modsecurity.conf
```

```bash
nginx -t && systemctl reload nginx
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

サイトの主要な画面と操作（ログイン、フォームの送信、ファイルのアップロードなど）を、遮断のまま一通り試します。拒否された場合は、`/var/log/nginx/modsec_audit.log` から原因のルールを特定し、除外ルールを `/etc/nginx/modsecurity_crs/plugins/site-before.conf` または `site-after.conf` に追加します。

確認が済んだら、本番サーバの運用に合わせて動作モードを戻します（本番を検知のみで運用している場合は `DetectionOnly`）。

```bash
sed -i 's/^SecRuleEngine .*/SecRuleEngine DetectionOnly/' /etc/nginx/modsecurity.conf
```

```bash
nginx -t && systemctl reload nginx
```

## 5. 切り戻しの確認（任意）

本番サーバで問題が起きたときに備え、検証サーバで切り戻しを試しておきます。手順は [../install/update-and-rollback.md](../install/update-and-rollback.md) の4章です。試した後は、3章から確認し直します。

## 6. 本番サーバへの適用

4.1で記録した版を、[../install/update-and-rollback.md](../install/update-and-rollback.md) の3章のとおり本番サーバに適用します。
