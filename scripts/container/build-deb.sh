#!/bin/bash
# Build one Debian source package inside an ubuntu:24.04 container.
# Usage: build-deb.sh <component> <tarball> <top-directory> <version> [dependency-dir]
#   component      directory name under packaging/deb
#   tarball        upstream archive under /work/src
#   top-directory  directory name inside the archive
#   version        full Debian version
#   dependency-dir optional directory under /work holding .deb files to
#                  install before resolving build dependencies
set -euo pipefail
. /repo/scripts/container/trust-ca.sh
COMP=$1 TARBALL=$2 TOPDIR=$3 VERSION=$4 DEPS=${5:-}
export DEBIAN_FRONTEND=noninteractive

apt-get -o Acquire::Retries=5 update -qq
apt-get install -y -qq --no-install-recommends build-essential devscripts equivs fakeroot >/dev/null

if [ -n "$DEPS" ]; then
    apt-get install -y -qq --no-install-recommends /work/"$DEPS"/*.deb >/dev/null
fi

BUILD=/tmp/build
mkdir -p "$BUILD"
tar -xzf "/work/src/$TARBALL" -C "$BUILD"
cd "$BUILD/$TOPDIR"
cp -a "/repo/packaging/deb/$COMP/debian" .

. /repo/scripts/lib/common.sh
export DEBFULLNAME="$PACKAGER_NAME" DEBEMAIL="$PACKAGER_EMAIL"
dch --newversion "$VERSION" --distribution noble --force-distribution \
    --force-bad-version "Build from upstream release by modsecurity-packages."

mk-build-deps --install --remove --tool 'apt-get -y -qq --no-install-recommends' debian/control >/dev/null
dpkg-buildpackage -b -uc -us -j"$(nproc)" > "$BUILD/build.log" 2>&1 || { tail -60 "$BUILD/build.log"; exit 1; }

mkdir -p /work/out/deb
cp ../*.deb /work/out/deb/
cp ../*.ddeb /work/out/deb/ 2>/dev/null || true
cp "$BUILD/build.log" "/work/out/deb/$COMP.build.log"
ls -1 ../*.deb
