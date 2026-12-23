#!/bin/bash
# Build one rpm package inside an almalinux:9 or amazonlinux:2023 container.
# Usage: build-rpm.sh <os-id> <package> <version> <release> [dependency-dir]
#   os-id          almalinux9 or amazonlinux2023; names the output directory
#   package        mod_security, libmodsecurity or nginx-mod-modsecurity
#   dependency-dir optional directory under /work holding rpm files to
#                  install before resolving build dependencies
set -euo pipefail
. /repo/scripts/container/trust-ca.sh
. /repo/scripts/container/al2023-latest.sh
OSID=$1 PKG=$2 PKG_VERSION=$3 PKG_RELEASE=$4 DEPS=${5:-}

OS_ID=$(. /etc/os-release && echo "$ID")
dnf -y -q install rpm-build dnf-plugins-core >/dev/null
if [ "$OS_ID" = almalinux ]; then
    # yajl-devel, lua-devel, lmdb-devel and nginx-mod-devel are in CRB.
    dnf config-manager --set-enabled crb
fi
if [ -n "$DEPS" ]; then
    dnf -y -q install /work/"$DEPS"/*.rpm >/dev/null
fi

TOP=/tmp/rpmbuild
mkdir -p "$TOP"/{SOURCES,SPECS,BUILD,RPMS,SRPMS}
cp /repo/packaging/rpm/"$PKG"/* "$TOP/SOURCES/"
mv "$TOP/SOURCES/$PKG.spec" "$TOP/SPECS/"

case $PKG in
mod_security)
    cp "/work/src/modsecurity-v$PKG_VERSION.tar.gz" "$TOP/SOURCES/"
    DEFS=(--define "modsec_version $PKG_VERSION" --define "modsec_release $PKG_RELEASE")
    ;;
libmodsecurity)
    cp "/work/src/modsecurity-v$PKG_VERSION.tar.gz" "$TOP/SOURCES/"
    DEFS=(--define "modsec3_version $PKG_VERSION" --define "modsec3_release $PKG_RELEASE")
    ;;
nginx-mod-modsecurity)
    cp "/work/src/ModSecurity-nginx-v$PKG_VERSION.tar.gz" "$TOP/SOURCES/"
    # The engine configuration template and the unicode mapping come from the
    # verified ModSecurity v3 release archive.
    v3=$(ls /work/src/modsecurity-v3.*.tar.gz | head -1)
    top=$(basename "$v3" .tar.gz)
    tar -xzf "$v3" -C "$TOP/SOURCES" --strip-components=1 \
        "$top/modsecurity.conf-recommended" "$top/unicode.mapping"
    DEFS=(--define "connector_version $PKG_VERSION" --define "connector_release $PKG_RELEASE")
    ;;
*)
    echo "unknown package: $PKG" >&2
    exit 2
    ;;
esac
DEFS+=(--define "_topdir $TOP")

dnf -y -q builddep "${DEFS[@]}" "$TOP/SPECS/$PKG.spec" >/dev/null
rpmbuild -bb "${DEFS[@]}" "$TOP/SPECS/$PKG.spec" > "$TOP/build.log" 2>&1 || { tail -60 "$TOP/build.log"; exit 1; }

OUT=/work/out/rpm-$OSID
mkdir -p "$OUT"
cp "$TOP"/RPMS/*/*.rpm "$OUT/"
cp "$TOP/build.log" "$OUT/$PKG.build.log"
ls -1 "$TOP"/RPMS/*/*.rpm | xargs -n1 basename
