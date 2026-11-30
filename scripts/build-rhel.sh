#!/bin/bash
# Build mod_security for AlmaLinux 9 and Amazon Linux 2023 from one spec file.
# Usage: scripts/build-rhel.sh [work-directory]
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
WORK=$(mkdir -p "${1:-$ROOT/work}" && cd "${1:-$ROOT/work}" && pwd)
export WORK

"$ROOT/scripts/fetch-sources.sh" "$WORK/src"
rm -rf "$WORK/out/rpm-almalinux9" "$WORK/out/rpm-amazonlinux2023"
REL=$(rpm_release "$MODSEC2_BUILD")
run_in_container "$IMAGE_ALMA" build-rpm.sh almalinux9 "$MODSEC2_VERSION" "$REL"
run_in_container "$IMAGE_AL2023" build-rpm.sh amazonlinux2023 "$MODSEC2_VERSION" "$REL"
