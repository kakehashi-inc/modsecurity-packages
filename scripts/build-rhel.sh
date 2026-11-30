#!/bin/bash
# Build the AlmaLinux 9 and Amazon Linux 2023 packages from one set of spec
# files: mod_security (Apache), then libmodsecurity and the nginx connector.
# The connector is built against the libmodsecurity built just before and
# against the nginx-mod-devel package of each OS.
# Usage: scripts/build-rhel.sh [work-directory]
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
WORK=$(mkdir -p "${1:-$ROOT/work}" && cd "${1:-$ROOT/work}" && pwd)
export WORK

"$ROOT/scripts/fetch-sources.sh" "$WORK/src"
for os in almalinux9 amazonlinux2023; do
    case $os in
        almalinux9) image=$IMAGE_ALMA ;;
        amazonlinux2023) image=$IMAGE_AL2023 ;;
    esac
    rm -rf "$WORK/out/rpm-$os" "$WORK/deps-$os"
    run_in_container "$image" build-rpm.sh "$os" mod_security \
        "$MODSEC2_VERSION" "$(rpm_release "$MODSEC2_BUILD")"
    run_in_container "$image" build-rpm.sh "$os" libmodsecurity \
        "$MODSEC3_VERSION" "$(rpm_release "$MODSEC3_BUILD")"
    mkdir -p "$WORK/deps-$os"
    cp "$WORK"/out/rpm-$os/libmodsecurity-"$MODSEC3_VERSION"-*.rpm \
       "$WORK"/out/rpm-$os/libmodsecurity-devel-"$MODSEC3_VERSION"-*.rpm "$WORK/deps-$os/"
    run_in_container "$image" build-rpm.sh "$os" nginx-mod-modsecurity \
        "$CONNECTOR_VERSION" "$(rpm_release "$CONNECTOR_BUILD")" "deps-$os"
done
