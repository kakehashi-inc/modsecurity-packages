# ライセンス

## 1. 上流のソフトウェア

| 対象 | ライセンス | 配布物での同梱 |
|---|---|---|
| ModSecurity v2 | Apache-2.0 | rpm: `/usr/share/doc/mod_security/LICENSE`、`NOTICE`。deb: `/usr/share/doc/libapache2-mod-security2/copyright`、`NOTICE` |
| ModSecurity v3（libmodsecurity） | Apache-2.0 | deb: `/usr/share/doc/libmodsecurity3t64/copyright` |
| ModSecurity-nginx コネクタ | Apache-2.0 | deb: `/usr/share/doc/libnginx-mod-http-modsecurity/copyright` |
| OWASP CRS | Apache-2.0 | rpm: `/usr/share/licenses/mod_security_crs/LICENSE`。deb: `/usr/share/doc/modsecurity-crs/copyright` |

## 2. 土台にした OS のパッケージ定義

| このリポジトリのパス | 土台 | ライセンス |
|---|---|---|
| `packaging/rpm/mod_security/mod_security.spec`、`packaging/rpm/mod_security_crs/mod_security_crs.spec` | Fedora の定義（Amazon Linux 2023 が取り込んだもの） | spec ファイルは MIT（Fedora Project Contributor Agreement により、ライセンスを明示していない Fedora への貢献は MIT で提供される） |
| `packaging/rpm/mod_security/*.patch` | 同上 | 上流のコードの修正のため、上流のライセンス（Apache-2.0）に従う |
| `packaging/rpm/mod_security/*.conf` | 同上 | MIT（spec ファイルと同じ） |
| `packaging/rpm/libmodsecurity/libmodsecurity.spec`、`packaging/rpm/nginx-mod-modsecurity/` | Fedora の EPEL 9 向けの定義 | MIT（Fedora Project Contributor Agreement による） |
| `packaging/deb/modsecurity-apache/debian/` | Ubuntu の `modsecurity-apache` | `debian/copyright` の `Files: debian/*` のとおり |
| `packaging/deb/modsecurity/debian/` | Ubuntu の `modsecurity` | 同上 |
| `packaging/deb/libnginx-mod-http-modsecurity/debian/` | Ubuntu の `libnginx-mod-http-modsecurity` | 同上 |
| `packaging/deb/modsecurity-crs/debian/` | なし（独自） | Apache-2.0（`debian/copyright` に記載） |

Fedora Project Contributor Agreement: https://docs.fedoraproject.org/en-US/legal/fpca/

土台にした定義の変更点は [development/os-patches.md](development/os-patches.md) にあります。

## 3. このリポジトリのファイル

このリポジトリのファイルは、2章の土台にした定義（元のライセンスの表示を残すもの）を除き、Apache-2.0 です。全文はリポジトリ直下の `LICENSE` にあります。上流のソフトウェアと同じライセンスにそろえています。

Fedora 由来の定義（MIT）は、MIT の条件に従って Apache-2.0 のリポジトリに含めて配布できます。その際、MIT の表示（Fedora Project Contributor Agreement による提供であること）を2章のとおり残します。
