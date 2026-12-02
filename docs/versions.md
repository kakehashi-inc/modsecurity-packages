# 配布している版

このファイルは `versions.env` から `scripts/gen-versions-doc.sh` で生成しています。直接編集しないでください。

## 上流の版

| 対象 | 版 |
|---|---|
| ModSecurity v2 | 2.9.15 |
| ModSecurity v3（libmodsecurity） | 3.0.17 |
| ModSecurity-nginx コネクタ | 1.0.4 |
| OWASP CRS | 4.25.2 |

## パッケージの版

| OS | パッケージ | 版 |
|---|---|---|
| AlmaLinux 9 | `mod_security`、`mod_security-mlogc` | 2.9.15-1.kkhs.el9 |
| Amazon Linux 2023 | `mod_security`、`mod_security-mlogc` | 2.9.15-1.kkhs.amzn2023 |
| AlmaLinux 9 | `libmodsecurity`、`libmodsecurity-devel`、`libmodsecurity-static` | 3.0.17-1.kkhs.el9 |
| Amazon Linux 2023 | `libmodsecurity`、`libmodsecurity-devel`、`libmodsecurity-static` | 3.0.17-1.kkhs.amzn2023 |
| AlmaLinux 9 | `nginx-mod-modsecurity` | 1.0.4-2.kkhs.el9 |
| Amazon Linux 2023 | `nginx-mod-modsecurity` | 1.0.4-2.kkhs.amzn2023 |
| AlmaLinux 9、Amazon Linux 2023 | `mod_security_crs`、`mod_security_crs-nginx` | 4.25.2-1.kkhs |
| Ubuntu 24.04 | `libapache2-mod-security2` | 2.9.15-1+kkhs1 |
| Ubuntu 24.04 | `libmodsecurity3t64`、`libmodsecurity-dev` | 3.0.17-1+kkhs1 |
| Ubuntu 24.04 | `libnginx-mod-http-modsecurity` | 1.0.4-1+kkhs2 |
| Ubuntu 24.04 | `modsecurity-crs` | 4.25.2-1+kkhs1 |

## nginx の版への依存

nginx 用コネクタは、各 OS の nginx に合わせてビルドし、次の値に依存します。

| OS | 依存 |
|---|---|
| Ubuntu 24.04 | `nginx-abi-1.24.0-1` |
| AlmaLinux 9 | `nginx(abi) = 1.20.1` |
| Amazon Linux 2023 | `nginx(abi) = 1.30.7` |
