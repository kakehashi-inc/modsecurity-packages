#!/bin/bash
# Build the CRS rpm (shared by AlmaLinux 9 and Amazon Linux 2023) and the CRS
# deb (Ubuntu 24.04) in one build.
# Usage: scripts/build-crs.sh [work-directory]
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
WORK=$(mkdir -p "${1:-$ROOT/work}" && cd "${1:-$ROOT/work}" && pwd)
export WORK

"$ROOT/scripts/fetch-sources.sh" "$WORK/src"
rm -rf "$WORK/out/rpm-noarch"
rm -f "$WORK"/out/deb/modsecurity-crs_*.deb

run_in_container "$IMAGE_UBUNTU" build-crs.sh "$CRS_VERSION" \
    "$(deb_version "$CRS_VERSION" "$CRS_BUILD")" "$(rpm_release "$CRS_BUILD")"
