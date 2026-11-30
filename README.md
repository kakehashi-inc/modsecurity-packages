# modsecurity-packages

ModSecurity と OWASP CRS を、AlmaLinux 9、Amazon Linux 2023、Ubuntu 24.04 の OS 標準の Apache と nginx 向けにビルドし、署名付きのパッケージリポジトリとして配信します。非公式かつ無保証です。

- 配信サイト: https://kakehashi-inc.github.io/modsecurity-packages/
- 概要と文書の一覧: [docs/README.md](docs/README.md)
- 配布している版: [docs/versions.md](docs/versions.md)

## 対応する OS と Web サーバ、導入手順

| OS | Apache | nginx |
|---|---|---|
| AlmaLinux 9 | [導入手順](docs/install/almalinux9-apache.md) | [導入手順](docs/install/almalinux9-nginx.md)（nginx が稼働しているサーバ） |
| Amazon Linux 2023 | [導入手順](docs/install/amazonlinux2023-apache.md) | [導入手順](docs/install/amazonlinux2023-nginx.md)（nginx が稼働しているサーバ） |
| Ubuntu 24.04 | [導入手順](docs/install/ubuntu-apache.md) | [導入手順](docs/install/ubuntu-nginx.md) |

AlmaLinux 9 と Amazon Linux 2023 で、nginx が入っていても起動していないサーバには、Apache 用だけを入れます。
