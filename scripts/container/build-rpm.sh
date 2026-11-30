#!/bin/bash
# Build mod_security inside an almalinux:9 or amazonlinux:2023 container.
# Usage: build-rpm.sh <os-id> <version> <release>
#   os-id is almalinux9 or amazonlinux2023 and names the output directory.
set -euo pipefail
. /repo/scripts/container/trust-ca.sh
OSID=$1 MS_VERSION=$2 MS_RELEASE=$3

OS_ID=$(. /etc/os-release && echo "$ID")
dnf -y -q install rpm-build dnf-plugins-core >/dev/null
if [ "$OS_ID" = almalinux ]; then
    # yajl-devel and lua-devel are in CRB.
    dnf config-manager --set-enabled crb
fi

TOP=/tmp/rpmbuild
mkdir -p "$TOP"/{SOURCES,SPECS,BUILD,RPMS,SRPMS}
cp /repo/packaging/rpm/mod_security/* "$TOP/SOURCES/"
mv "$TOP/SOURCES/mod_security.spec" "$TOP/SPECS/"
cp "/work/src/modsecurity-v$MS_VERSION.tar.gz" "$TOP/SOURCES/"
DEFS=(--define "_topdir $TOP" --define "modsec_version $MS_VERSION" --define "modsec_release $MS_RELEASE")

dnf -y -q builddep "${DEFS[@]}" "$TOP/SPECS/mod_security.spec" >/dev/null
rpmbuild -bb "${DEFS[@]}" "$TOP/SPECS/mod_security.spec" > "$TOP/build.log" 2>&1 || { tail -60 "$TOP/build.log"; exit 1; }

OUT=/work/out/rpm-$OSID
mkdir -p "$OUT"
cp "$TOP"/RPMS/*/*.rpm "$OUT/"
cp "$TOP/build.log" "$OUT/mod_security.build.log"
ls -1 "$OUT"/*.rpm
