#!/bin/bash
# Generate docs/versions.md from versions.env (STD-4).
# Usage: scripts/gen-versions-doc.sh [--check]
#   --check  fail when docs/versions.md is not up to date
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
OUT=$ROOT/docs/versions.md
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT
cat > "$TMP" <<DOC
# 配布している版

このファイルは \`versions.env\` から \`scripts/gen-versions-doc.sh\` で生成しています。直接編集しないでください。

## 上流の版

| 対象 | 版 |
|---|---|
| ModSecurity v2 | $MODSEC2_VERSION |
| ModSecurity v3（libmodsecurity） | $MODSEC3_VERSION |
| ModSecurity-nginx コネクタ | $CONNECTOR_VERSION |
| OWASP CRS | $CRS_VERSION |

## パッケージの版

| OS | パッケージ | 版 |
|---|---|---|
| AlmaLinux 9 | \`mod_security\`、\`mod_security-mlogc\` | $MODSEC2_VERSION-$(rpm_release "$MODSEC2_BUILD").el9 |
| Amazon Linux 2023 | \`mod_security\`、\`mod_security-mlogc\` | $MODSEC2_VERSION-$(rpm_release "$MODSEC2_BUILD").amzn2023 |
| AlmaLinux 9、Amazon Linux 2023 | \`mod_security_crs\` | $CRS_VERSION-$(rpm_release "$CRS_BUILD") |
| Ubuntu 24.04 | \`libapache2-mod-security2\` | $(deb_version "$MODSEC2_VERSION" "$MODSEC2_BUILD") |
| Ubuntu 24.04 | \`libmodsecurity3t64\`、\`libmodsecurity-dev\` | $(deb_version "$MODSEC3_VERSION" "$MODSEC3_BUILD") |
| Ubuntu 24.04 | \`libnginx-mod-http-modsecurity\` | $(deb_version "$CONNECTOR_VERSION" "$CONNECTOR_BUILD") |
| Ubuntu 24.04 | \`modsecurity-crs\` | $(deb_version "$CRS_VERSION" "$CRS_BUILD") |

Ubuntu 24.04 のコネクタは \`$UBUNTU_NGINX_ABI\` に依存します。
DOC
if [ "${1:-}" = --check ]; then
    if ! cmp -s "$TMP" "$OUT"; then
        echo "docs/versions.md is out of date; run scripts/gen-versions-doc.sh" >&2
        exit 1
    fi
else
    cp "$TMP" "$OUT"
fi
