# Shared helpers for the build and test scripts.
# Source this file; do not execute it.

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
# shellcheck source=../../versions.env
. "$ROOT/versions.env"

IMAGE_UBUNTU=${IMAGE_UBUNTU:-ubuntu:24.04}
IMAGE_ALMA=${IMAGE_ALMA:-almalinux:9}
IMAGE_AL2023=${IMAGE_AL2023:-amazonlinux:2023}

# Release strings derived from versions.env.
deb_version() { echo "$1-1+kkhs$2"; }
rpm_release() { echo "$1.kkhs"; }

# Packager identity written into generated changelogs. The address uses the
# reserved .invalid domain so that no real mail address is published.
PACKAGER_NAME="modsecurity-packages (kakehashi-inc)"
PACKAGER_EMAIL="noreply@kakehashi-inc.invalid"

# Arguments that make the TLS-intercepting proxy CA of the Claude Code cloud
# environment available inside containers. Empty on GitHub Actions.
ca_mount_args() {
    local ca=/root/.ccr/ca-bundle.crt
    if [ -r "$ca" ]; then
        echo "-v $ca:/usr/local/share/ca-certificates/extra-proxy-ca.crt:ro -v $ca:/etc/pki/ca-trust/source/anchors/extra-proxy-ca.crt:ro -e EXTRA_PROXY_CA=1"
    fi
}

# Run a script from scripts/container inside a fresh container.
# Usage: run_in_container <image> <script> [args...]
# The repository is mounted read-only at /repo, $WORK at /work.
run_in_container() {
    local image=$1 script=$2
    shift 2
    # shellcheck disable=SC2046
    docker run --rm \
        $(ca_mount_args) \
        -v "$ROOT:/repo:ro" \
        -v "$WORK:/work" \
        "$image" bash "/repo/scripts/container/$script" "$@"
}
