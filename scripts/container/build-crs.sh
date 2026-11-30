#!/bin/bash
# Build the CRS rpm and deb from one extracted copy of the verified minimal
# release, inside an ubuntu:24.04 container.
# Usage: build-crs.sh <version> <deb-version> <rpm-release>
set -euo pipefail
. /repo/scripts/container/trust-ca.sh
. /repo/scripts/lib/common.sh
VERSION=$1 DEBVER=$2 RPMREL=$3
export DEBIAN_FRONTEND=noninteractive

apt-get -o Acquire::Retries=5 update -qq
apt-get install -y -qq --no-install-recommends build-essential devscripts debhelper rpm fakeroot >/dev/null

BUILD=/tmp/build
mkdir -p "$BUILD"
TARBALL=/work/src/coreruleset-$VERSION-minimal.tar.gz
tar -xzf "$TARBALL" -C "$BUILD"
SRC=$BUILD/coreruleset-$VERSION

# rpm: the same tarball and tree are used as the rpm source.
TOP=$BUILD/rpmbuild
mkdir -p "$TOP"/{SOURCES,SPECS,BUILD,RPMS,SRPMS}
cp "$TARBALL" /repo/packaging/rpm/mod_security_crs/*.conf /repo/packaging/rpm/mod_security_crs/*.load "$TOP/SOURCES/"
cp /repo/packaging/rpm/mod_security_crs/mod_security_crs.spec "$TOP/SPECS/"
rpmbuild -bb --nodeps \
    --define "_topdir $TOP" \
    --define "dist %{nil}" \
    --define "_docdir_fmt %%{NAME}" \
    --define "_binary_payload w9.gzdio" \
    --define "crs_version $VERSION" \
    --define "crs_release $RPMREL" \
    "$TOP/SPECS/mod_security_crs.spec" > "$BUILD/rpm.log" 2>&1 || { tail -40 "$BUILD/rpm.log"; exit 1; }

# deb
cd "$SRC"
cp -a /repo/packaging/deb/modsecurity-crs/debian .
export DEBFULLNAME="$PACKAGER_NAME" DEBEMAIL="$PACKAGER_EMAIL"
dch --create --package modsecurity-crs --newversion "$DEBVER" --distribution noble \
    --force-distribution "Build from upstream release by modsecurity-packages."
dpkg-buildpackage -b -uc -us > "$BUILD/deb.log" 2>&1 || { tail -40 "$BUILD/deb.log"; exit 1; }

mkdir -p /work/out/deb /work/out/rpm-noarch
cp "$BUILD"/modsecurity-crs_*.deb /work/out/deb/
cp "$TOP"/RPMS/noarch/*.rpm /work/out/rpm-noarch/
ls -1 /work/out/rpm-noarch/ "$BUILD"/modsecurity-crs_*.deb
