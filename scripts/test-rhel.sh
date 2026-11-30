#!/bin/bash
# Run the AlmaLinux 9 and Amazon Linux 2023 install tests (Apache and nginx)
# against <work>/site.
# Usage: scripts/test-rhel.sh [work-directory]
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
WORK=$(cd "${1:-$ROOT/work}" && pwd)
rc=0
for target in almalinux9:"$IMAGE_ALMA" amazonlinux2023:"$IMAGE_AL2023"; do
    os=${target%%:*} image=${target#*:}
    for mode in fresh upgrade; do
        echo "===== $os $mode"
        # shellcheck disable=SC2046
        docker run --rm $(ca_mount_args) -v "$ROOT:/repo:ro" -v "$WORK/site:/site:ro" \
            "$image" bash /repo/scripts/container/test-rhel.sh "$os" "$mode" || rc=1
    done
    # nginx: the upgrade case starts from the EPEL packages, which exist for
    # AlmaLinux 9 only.
    modes=(fresh)
    [ "$os" = almalinux9 ] && modes+=(upgrade)
    for mode in "${modes[@]}"; do
        echo "===== $os nginx $mode"
        # shellcheck disable=SC2046
        docker run --rm $(ca_mount_args) -v "$ROOT:/repo:ro" -v "$WORK/site:/site:ro" \
            "$image" bash /repo/scripts/container/test-rhel-nginx.sh "$os" "$mode" || rc=1
    done
done
exit $rc
