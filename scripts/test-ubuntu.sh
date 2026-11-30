#!/bin/bash
# Run the Ubuntu install tests against the site in <work>/site.
# Usage: scripts/test-ubuntu.sh [work-directory]
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
WORK=$(cd "${1:-$ROOT/work}" && pwd)
export WORK
rc=0
for server in apache nginx; do
    for mode in fresh upgrade; do
        echo "===== ubuntu $server $mode"
        # shellcheck disable=SC2046
        docker run --rm $(ca_mount_args) -v "$ROOT:/repo:ro" -v "$WORK/site:/site:ro" \
            "$IMAGE_UBUNTU" bash /repo/scripts/container/test-ubuntu.sh "$server" "$mode" || rc=1
    done
done
exit $rc
