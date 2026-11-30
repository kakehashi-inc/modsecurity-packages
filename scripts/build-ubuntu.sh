#!/bin/bash
# Build all Ubuntu 24.04 engine packages. The library is built before the
# connector because the connector builds against it (BLD-8).
# Usage: scripts/build-ubuntu.sh [work-directory]
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
WORK=$(mkdir -p "${1:-$ROOT/work}" && cd "${1:-$ROOT/work}" && pwd)
export WORK

"$ROOT/scripts/fetch-sources.sh" "$WORK/src"
rm -rf "$WORK/out/deb" "$WORK/deps-modsec3"

run_in_container "$IMAGE_UBUNTU" build-deb.sh modsecurity-apache \
    "modsecurity-v$MODSEC2_VERSION.tar.gz" "modsecurity-v$MODSEC2_VERSION" \
    "$(deb_version "$MODSEC2_VERSION" "$MODSEC2_BUILD")"

run_in_container "$IMAGE_UBUNTU" build-deb.sh modsecurity \
    "modsecurity-v$MODSEC3_VERSION.tar.gz" "modsecurity-v$MODSEC3_VERSION" \
    "$(deb_version "$MODSEC3_VERSION" "$MODSEC3_BUILD")"

mkdir -p "$WORK/deps-modsec3"
cp "$WORK"/out/deb/libmodsecurity3t64_*.deb "$WORK"/out/deb/libmodsecurity-dev_*.deb "$WORK/deps-modsec3/"

run_in_container "$IMAGE_UBUNTU" build-deb.sh libnginx-mod-http-modsecurity \
    "ModSecurity-nginx-v$CONNECTOR_VERSION.tar.gz" "ModSecurity-nginx-v$CONNECTOR_VERSION" \
    "$(deb_version "$CONNECTOR_VERSION" "$CONNECTOR_BUILD")" deps-modsec3
